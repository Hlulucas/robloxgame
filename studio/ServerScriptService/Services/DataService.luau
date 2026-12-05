-- DataService: the ONLY writer of player data. Session-locked profiles (lease + token checked inside UpdateAsync),
-- retries with backoff, autosave of dirty profiles, release on leave, flush on BindToClose.
-- Same API shape as ProfileStore's PlayerDataManager (Get(player) -> profile with .Data) so it can be swapped later.
-- GUARDRAILS: a failed load KICKS the player (never play on defaults over a real save); a lost lease KICKS too.
local Players = game:GetService("Players")
local DSS = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local C = require(game.ReplicatedStorage.Shared.TowerConfig)

local DataService = {}
DataService.Profiles = {} -- [player] = profile

local STORE_NAME = RunService:IsStudio() and "MWA_Tour_STUDIO_v1" or "MWA_Tour_v1"
local LEASE = 150        -- seconds a server owns a profile without refreshing it
local AUTOSAVE = 60      -- seconds between saves of changed profiles

-- Only ADD keys here; reconcile() backfills them for existing saves. Never rename a key.
local TEMPLATE = {
	v = 1,
	Cash = C.START_CASH,
	Floors = 1,            -- floors built (RDC is free)
	MwTier = 1,            -- line of the single microwave (1 Classique .. 6 Quantique); its level is Stations["1-1"].l
	Stations = {},         -- ["floor-slot"] = { h = true/false (worker hired), l = microwave level, i = item chosen }
	Inv = {},              -- ["floor-index"] = count of raw items bought at the shop
	Shelf = {},            -- ["floor"] = { { k = item key, m = mutation stage, x = multiplier, v = value }, ... }
	Reserve = {},          -- cooked items NOT on a pedestal ("Mes objets" menu): same entries as Shelf, earn nothing
	Stock = { e = -1, s = {} }, -- shop stock of the current restock epoch
	Rebirths = 0,
	Stats = { Earned = 0, Spent = 0, Robux = 0, BestX = 1, Booms = 0, Cooks = 0, Time = 0, Joins = 0 },
	Machine = 1,           -- item machine level (1..3 items per pull)
	FreeRolls = 0,         -- free machine pulls (starter pack, weekly quests)
	Pity = 0,              -- items pulled since the last Légendaire+ (machine guarantee, C.MACHINE.Pity)
	Seen = {},             -- [item key] = true: items already pulled once ("NOUVEAU !" badge of the reveal)
	Quests = {},           -- { d = day, w = week, dp/dc = daily progress/claimed, wp/wc = weekly }
	LastSeen = 0,          -- os.time() of the last save: how long the player was away (offline earnings)
	StarterPack = false,
	CashLevel = 0,         -- bought permanent x2 levels (C.SHOP.CashLevels)
	BoostUntil = 0,        -- os.time() until which the x2 potion is active
	GroupReward = false,   -- group reward claimed (also gives the permanent +10 % money bonus)
	Receipts = {},         -- [receiptId] = true, last purchases already granted (idempotent ProcessReceipt)
	Tuto = 0,              -- new-player tutorial step (TutorielService): 1..6 in progress, 0 = done / skipped / older save
}

local function deepCopy(t)
	local r = {}
	for k, v in t do r[k] = type(v) == "table" and deepCopy(v) or v end
	return r
end
-- collections owned by the player: never backfill INSIDE them (it would refill spent items)
local NO_DEEP = { Stations = true, Inv = true, Shelf = true, Stock = true, Quests = true, Receipts = true, Seen = true }
local function reconcile(d, tpl)
	for k, v in tpl do
		if d[k] == nil then d[k] = type(v) == "table" and deepCopy(v) or v
		elseif type(v) == "table" and type(d[k]) == "table" and next(v) ~= nil and not NO_DEEP[k] then reconcile(d[k], v) end
	end
	return d
end
local function sanitize(d)
	if type(d.Cash) ~= "number" or d.Cash ~= d.Cash or d.Cash < 0 then d.Cash = 0 end
	d.Floors = math.clamp(math.floor(tonumber(d.Floors) or 1), 1, C.MAX_FLOORS)
	d.Machine = math.clamp(math.floor(tonumber(d.Machine) or 1), 1, #C.MACHINE.Levels)
	d.FreeRolls = math.max(0, math.floor(tonumber(d.FreeRolls) or 0))
	d.Pity = math.max(0, math.floor(tonumber(d.Pity) or 0))
	d.CashLevel = math.clamp(math.floor(tonumber(d.CashLevel) or 0), 0, #C.SHOP.CashLevels)
	d.BoostUntil = math.max(0, math.floor(tonumber(d.BoostUntil) or 0))
	if type(d.Seen) ~= "table" then d.Seen = {} end
	if type(d.Quests) ~= "table" then d.Quests = {} end
	if type(d.Receipts) ~= "table" then d.Receipts = {} end
	d.MwTier = math.clamp(math.floor(tonumber(d.MwTier) or 1), 1, C.MAX_FLOORS)
	if type(d.Stations) ~= "table" then d.Stations = {} end
	for key, s in d.Stations do
		if type(s) ~= "table" then d.Stations[key] = nil
		else s.l = math.clamp(math.floor(tonumber(s.l) or 1), 1, C.MAX_LEVEL); s.h = s.h == true end
	end
	if type(d.Inv) ~= "table" then d.Inv = {} end
	for k, n in d.Inv do
		if not C.ItemByKey[k] or type(n) ~= "number" or n <= 0 then d.Inv[k] = nil else d.Inv[k] = math.floor(n) end
	end
	if type(d.Shelf) ~= "table" then d.Shelf = {} end
	for f, list in d.Shelf do
		if type(list) ~= "table" then d.Shelf[f] = nil
		else
			for i = #list, 1, -1 do local e = list[i]; if type(e) ~= "table" or not C.ItemByKey[e.k] then table.remove(list, i) end end
			-- fewer display slots than before: the extra items are sold, never lost
			while #list > C.SHELF_SLOTS do
				local e = table.remove(list)
				if type(e) == "table" and type(e.v) == "number" and e.v > 0 then d.Cash += e.v end
			end
		end
	end
	if type(d.Stock) ~= "table" or type(d.Stock.s) ~= "table" then d.Stock = { e = -1, s = {} } end
	return d
end

-- ------------------------------------------------------------ store (real DataStore, or an in-memory mock in Studio)
local store
local mockData = {}
local usingMock = false
do
	local ok, res = pcall(function() return DSS:GetDataStore(STORE_NAME) end)
	if ok then store = res end
	if RunService:IsStudio() then
		-- probe: Studio without "API Services" access cannot use DataStores at all
		local probeOk = ok and pcall(function() store:GetAsync("__probe") end)
		if not probeOk then
			usingMock = true
			warn("[Data] DataStores unavailable in Studio: using an in-memory store, nothing will be saved")
		end
	end
end
local function updateAsync(key, fn)
	if usingMock then
		local new = fn(mockData[key] and HttpService:JSONDecode(mockData[key]) or nil)
		if new ~= nil then mockData[key] = HttpService:JSONEncode(new) end
		return new
	end
	return store:UpdateAsync(key, fn)
end

-- ------------------------------------------------------------ load / save
local function load(player)
	local key, token = "u_" .. player.UserId, HttpService:GenerateGUID(false)
	for attempt = 1, 8 do
		local locked = false
		local ok, result = pcall(updateAsync, key, function(old)
			old = old or {}
			if old.lock and old.lock.job ~= game.JobId and (old.lock.exp or 0) > os.time() then locked = true; return nil end
			old.lock = { job = game.JobId, token = token, exp = os.time() + LEASE }
			return old
		end)
		if ok and not locked and result then
			local raw = result.data
			local fresh = raw == nil or raw.Inv == nil -- new player (or a save from before the shop): starter items
			local data = sanitize(reconcile(raw or deepCopy(TEMPLATE), TEMPLATE))
			if fresh then
				for k, n in C.STARTER_ITEMS do data.Inv[k] = (data.Inv[k] or 0) + n end
				data.Tuto = 1 -- only new players get the tutorial
			end
			return { key = key, token = token, Data = data, dirty = false }
		end
		if not ok then warn("[Data] load failed for " .. player.UserId .. ": " .. tostring(result)) end
		if player.Parent ~= Players then return nil end
		task.wait(locked and 6 or math.min(2 ^ attempt, 8))
	end
	return nil
end

local function save(profile, release)
	profile.Data.LastSeen = os.time()
	local copy, stolen = deepCopy(profile.Data), false
	for attempt = 1, 4 do
		local ok, err = pcall(updateAsync, profile.key, function(old)
			old = old or {}
			if old.lock and old.lock.token ~= profile.token then stolen = true; return nil end
			old.data = copy
			old.lock = if release then nil else { job = game.JobId, token = profile.token, exp = os.time() + LEASE }
			return old
		end)
		if ok then
			if stolen then return false, "stolen" end
			profile.dirty = false
			return true
		end
		warn("[Data] save failed (" .. attempt .. "): " .. tostring(err))
		task.wait(math.min(2 ^ attempt, 8))
	end
	return false
end

-- ------------------------------------------------------------ public API
local loadedCallbacks = {}
function DataService.OnLoaded(fn) table.insert(loadedCallbacks, fn) end

-- yields until the player's profile is ready; nil if they left or the load failed
function DataService:Get(player)
	while player.Parent == Players and DataService.Profiles[player] == nil and not player:GetAttribute("DataFailed") do task.wait() end
	return DataService.Profiles[player]
end

-- save right now (purchases): true if the save went through
function DataService.SaveNow(player)
	local p = DataService.Profiles[player]
	return p ~= nil and (save(p, false))
end

function DataService.MarkDirty(player)
	local p = DataService.Profiles[player]
	if p then p.dirty = true end
end

-- money: the only place Cash changes. Returns false if the player can't afford it.
-- Every positive amount is an earning and gets the rebirth bonus, unless raw = true (purchases, refunds, rewards).
local earnCallbacks = {}
function DataService.OnEarned(fn) table.insert(earnCallbacks, fn) end
function DataService.AddCash(player, amount, raw)
	local p = DataService.Profiles[player]
	if not p then return false end
	if amount < 0 and p.Data.Cash < -amount then return false end
	if amount > 0 and not raw then
		-- the cents are kept for the next payout: an item at $0.70/s used to pay $0 forever
		local exact = amount * C.RebirthMult(p.Data.Rebirths) * (p.Data.GroupReward and (1 + C.GROUP.Bonus) or 1) * C.CashLevelMult(p.Data.CashLevel) * ((p.passes and p.passes.DoubleCash) and 2 or 1) * ((p.Data.BoostUntil or 0) > os.time() and 2 or 1) + (p.cents or 0)
		amount = math.floor(exact)
		p.cents = exact - amount
	end
	p.Data.Cash += amount
	if amount > 0 then
		p.Data.Stats.Earned += amount
		if not raw then for _, fn in earnCallbacks do task.spawn(fn, player, amount) end end
	else
		p.Data.Stats.Spent -= amount
	end
	p.dirty = true
	player:SetAttribute("Cash", p.Data.Cash)
	local ls = player:FindFirstChild("leaderstats")
	if ls and ls:FindFirstChild("Argent") then ls.Argent.Value = p.Data.Cash end
	return true
end

-- inventory of raw items: the client reads it from the "Inventaire" attribute (JSON), the server owns it
local invCallbacks = {}
function DataService.OnInvChanged(fn) table.insert(invCallbacks, fn) end
function DataService.SyncInv(player)
	local p = DataService.Profiles[player]
	if not p then return end
	player:SetAttribute("Inventaire", HttpService:JSONEncode(p.Data.Inv))
	for _, fn in invCallbacks do task.spawn(fn, player) end
end
function DataService.AddItem(player, key, n)
	local p = DataService.Profiles[player]
	if not p then return false end
	local have = p.Data.Inv[key] or 0
	if have + n < 0 then return false end
	p.Data.Inv[key] = (have + n > 0) and (have + n) or nil
	p.dirty = true
	DataService.SyncInv(player)
	return true
end

-- small progress mirrors read by the HUD / menus
function DataService.SyncProgress(player)
	local p = DataService.Profiles[player]
	if not p then return end
	player:SetAttribute("Rebirths", p.Data.Rebirths)
	player:SetAttribute("Machine", p.Data.Machine)
	player:SetAttribute("TiragesGratuits", p.Data.FreeRolls)
	player:SetAttribute("Garantie", p.Data.Pity)
	player:SetAttribute("StarterPack", p.Data.StarterPack)
	player:SetAttribute("CashLevel", p.Data.CashLevel)
	player:SetAttribute("BoostUntil", p.Data.BoostUntil)
	player:SetAttribute("RecompenseGroupe", p.Data.GroupReward)
	player:SetAttribute("Cash", p.Data.Cash)
end

-- read-only mirrors for the menus (Stats window, Showcase window): JSON attributes, rewritten only when they change
local lastSync = {} -- [player] = { stats = json, shelf = json }
function DataService.SyncMenus(player)
	local p = DataService.Profiles[player]
	if not p then return end
	local d = p.Data
	local s = d.Stats
	local stats = HttpService:JSONEncode({
		Time = s.Time, Earned = s.Earned, Cash = d.Cash, Cooks = s.Cooks, BestX = s.BestX, Booms = s.Booms,
		Rebirths = d.Rebirths, Robux = s.Robux, Joins = s.Joins, Floors = d.Floors,
	})
	local shelf = HttpService:JSONEncode(d.Shelf)
	local reserve = HttpService:JSONEncode(d.Reserve or {})
	local last = lastSync[player] or {}
	if last.stats ~= stats then player:SetAttribute("Stats", stats) end
	if last.shelf ~= shelf then player:SetAttribute("Vitrine", shelf) end
	if last.reserve ~= reserve then player:SetAttribute("Reserve", reserve) end
	lastSync[player] = { stats = stats, shelf = shelf, reserve = reserve }
end

local pendingSaves = 0
local function onPlayerAdded(player)
	local ls = Instance.new("Folder"); ls.Name = "leaderstats"; ls.Parent = player
	local cash = Instance.new("NumberValue"); cash.Name = "Argent"; cash.Parent = ls
	local profile = load(player)
	if not profile then
		player:SetAttribute("DataFailed", true)
		if player.Parent == Players then player:Kick("Tes données n'ont pas pu être chargées. Reconnecte-toi.") end
		return
	end
	if player.Parent ~= Players then save(profile, true); return end
	if RunService:IsStudio() and C.DEV_CASH_IN_STUDIO and profile.Data.Cash < C.DEV_CASH_IN_STUDIO then
		profile.Data.Cash = C.DEV_CASH_IN_STUDIO -- test money, Studio only
	end
	DataService.Profiles[player] = profile
	player:SetAttribute("Inventaire", HttpService:JSONEncode(profile.Data.Inv))
	player:SetAttribute("Cash", profile.Data.Cash)
	DataService.SyncProgress(player)
	cash.Value = profile.Data.Cash
	profile.Data.Stats.Joins += 1
	profile.joinedAt = os.clock()
	DataService.SyncMenus(player)
	print(string.format("[Data] %s chargé | Cash=%s Etages=%d%s", player.Name, C.Format(profile.Data.Cash), profile.Data.Floors, usingMock and " (mémoire Studio)" or ""))
	for _, fn in loadedCallbacks do task.spawn(fn, player, profile) end
end

local function release(player)
	local profile = DataService.Profiles[player]
	if not profile then return end
	DataService.Profiles[player] = nil
	lastSync[player] = nil
	if profile.joinedAt then profile.Data.Stats.Time += math.floor(os.clock() - profile.joinedAt); profile.joinedAt = nil end
	pendingSaves += 1
	save(profile, true)
	pendingSaves -= 1
end

function DataService.Start()
	for _, p in Players:GetPlayers() do task.spawn(onPlayerAdded, p) end
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(release)
	-- menus mirror + play time (counted in whole seconds into Stats.Time)
	task.spawn(function()
		while true do
			task.wait(2)
			for player, profile in DataService.Profiles do
				if profile.joinedAt then
					local dt = math.floor(os.clock() - profile.joinedAt)
					if dt > 0 then profile.Data.Stats.Time += dt; profile.joinedAt += dt end
				end
				DataService.SyncMenus(player)
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE)
			for player, profile in DataService.Profiles do
				-- refresh the lease even when nothing changed, so another server never steals a live session
				local ok, why = save(profile, false)
				if not ok and why == "stolen" then
					DataService.Profiles[player] = nil
					player:Kick("Tes données sont actives sur un autre serveur. Reconnecte-toi.")
				end
			end
		end
	end)
	game:BindToClose(function()
		for _, player in Players:GetPlayers() do task.spawn(release, player) end
		local t0 = os.clock()
		task.wait(0.5)
		while (pendingSaves > 0 or next(DataService.Profiles)) and os.clock() - t0 < 25 do task.wait(0.2) end
	end)
end

return DataService
