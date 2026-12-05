-- AdminService: the admin panel of the new game (AdminClient, F2 only).
-- Admins = ADMINS below + the game owner (user, or rank 255 of the owning group) + everyone in Studio.
-- Every request is type-checked, clamped and rate limited here; the client panel only sends intents (Remotes.Admin).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")

local C = require(RS.Shared.TowerConfig)
local DataService = require(script.Parent.DataService)
local TowerService = require(script.Parent.TowerService)
local PlotService = require(script.Parent.PlotService)
local MachineService = require(script.Parent.MachineService)
local MythiqueService = require(script.Parent.MythiqueService)
local TutorielService = require(script.Parent.TutorielService)
local Remotes = RS.Shared.Remotes

-- Add the UserIds of your admins here.
-- The owning group (Bug Groupe) belongs to another account, so the devs must be listed here to be admin in live servers.
local ADMINS = {
	[478686713] = true, -- Hlulcas
}

local AdminService = {}
local last = {}

local function isAdmin(p)
	if ADMINS[p.UserId] or RunService:IsStudio() then return true end
	if game.CreatorType == Enum.CreatorType.User then return p.UserId == game.CreatorId end
	local ok, rank = pcall(p.GetRankInGroup, p, game.CreatorId)
	return ok and rank == 255
end

local function num(v, lo, hi)
	if typeof(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then return nil end
	return math.clamp(math.floor(v), lo, hi)
end
local function reply(a, text, ok) Remotes.Notify:FireClient(a, ok == false and "error" or "upgrade", text) end
local function hrp(p) return p and p.Character and p.Character:FindFirstChild("HumanoidRootPart") end
local function dataOf(p) local pr = p and DataService.Profiles[p]; return pr and pr.Data end

local function refreshAll(t)
	DataService.MarkDirty(t)
	DataService.SyncProgress(t)
	DataService.SyncInv(t)
	DataService.SyncMenus(t)
	t:SetAttribute("Floors", dataOf(t).Floors)
	TowerService.Build(t)
	MachineService.Refresh(t)
end

local ACTIONS = {}
-- ---------------------------------------------------------------- money
ACTIONS.cash = function(a, t, v)
	local n = num(v, 1, 1e15); if not n then return reply(a, "Montant invalide", false) end
	DataService.AddCash(t, n, true); reply(a, "+" .. C.Format(n) .. " pour " .. t.DisplayName)
end
ACTIONS.setcash = function(a, t, v)
	local n = num(v, 0, 1e15); local d = dataOf(t); if not n or not d then return reply(a, "Montant invalide", false) end
	DataService.AddCash(t, n - d.Cash, true); reply(a, t.DisplayName .. " a maintenant " .. C.Format(n))
end
-- ---------------------------------------------------------------- items
ACTIONS.item = function(a, t, key, q)
	local n = num(q, 1, 1000)
	if type(key) ~= "string" or not C.ItemByKey[key] or not n then return reply(a, "Objet invalide", false) end
	DataService.AddItem(t, key, n); DataService.MarkDirty(t)
	reply(a, n .. "x " .. C.ItemByKey[key].Name .. " pour " .. t.DisplayName)
end
ACTIONS.cooked = function(a, t, key, stage, x)
	local it = type(key) == "string" and C.ItemByKey[key]
	local m, mult = num(stage, 1, #C.MUTATIONS), typeof(x) == "number" and math.clamp(x, 1, 1e6) or 1
	if not it or not m then return reply(a, "Objet invalide", false) end
	local value = math.floor(C.CookValue(it.Price, it.Floor, 1, mult))
	TowerService.AddReserve(t, { k = key, m = m, x = math.floor(mult * 100) / 100, v = value })
	reply(a, it.Name .. " " .. C.MUTATIONS[m].Name .. " rangé dans les objets de " .. t.DisplayName)
end
ACTIONS.allitems = function(a, t, q)
	local n = num(q, 1, 100) or 1
	for _, f in C.FLOORS do for _, it in f.Items do DataService.AddItem(t, it.Key, n) end end
	DataService.MarkDirty(t); reply(a, "Tous les objets x" .. n .. " pour " .. t.DisplayName)
end
ACTIONS.clearinv = function(a, t)
	local d = dataOf(t); if not d then return end
	d.Inv = {}; DataService.SyncInv(t); DataService.MarkDirty(t); reply(a, "Inventaire vidé")
end
-- ---------------------------------------------------------------- progression
ACTIONS.floors = function(a, t, v)
	local n = num(v, 1, C.MAX_FLOORS); local d = dataOf(t); if not n or not d then return end
	d.Floors = n; refreshAll(t); reply(a, t.DisplayName .. " : " .. n .. " étage(s)")
end
ACTIONS.rebirths = function(a, t, v)
	local n = num(v, 0, 10000); local d = dataOf(t); if not n or not d then return end
	d.Rebirths = n; refreshAll(t); reply(a, t.DisplayName .. " : " .. n .. " rebirth(s)")
end
ACTIONS.machine = function(a, t, v)
	local n = num(v, 1, #C.MACHINE.Levels); local d = dataOf(t); if not n or not d then return end
	d.Machine = n; refreshAll(t); reply(a, "Machine Nv." .. n)
end
ACTIONS.freerolls = function(a, t, v)
	local n = num(v, 0, 10000); local d = dataOf(t); if not n or not d then return end
	d.FreeRolls = n; refreshAll(t); reply(a, n .. " tirages gratuits")
end
ACTIONS.guarantee = function(a, t)
	local d = dataOf(t); if not d then return end
	d.Pity = C.MACHINE.Pity - 1; refreshAll(t); reply(a, "Prochain tirage : Légendaire+ garanti")
end
ACTIONS.microwave = function(a, t, tier, level)
	local tr, lv = num(tier, 1, C.MAX_FLOORS), num(level, 1, C.MAX_LEVEL); local d = dataOf(t); if not tr or not lv or not d then return end
	d.MwTier = tr; d.Stations["1-1"] = d.Stations["1-1"] or { h = false, l = 1 }; d.Stations["1-1"].l = lv
	refreshAll(t); reply(a, C.FLOORS[tr].Microwave .. " Nv." .. lv)
end
ACTIONS.reset = function(a, t)
	local d = dataOf(t); if not d then return end
	d.Cash = C.START_CASH; d.Floors = 1; d.MwTier = 1; d.Stations = {}; d.Inv = {}; d.Shelf = {}; d.Reserve = {}
	d.Rebirths = 0; d.Machine = 1; d.FreeRolls = 0; d.Pity = 0; d.Seen = {}
	t:SetAttribute("EnMain", nil)
	refreshAll(t)
	reply(a, "Progression de " .. t.DisplayName .. " remise à zéro")
	if t ~= a then Remotes.Notify:FireClient(t, "info", "Un admin a remis ta progression à zéro.") end
end
ACTIONS.tuto = function(a, t) -- replay the new-player tutorial (progress is kept)
	TutorielService.Restart(t); reply(a, "Tutoriel relancé pour " .. t.DisplayName)
end
-- ---------------------------------------------------------------- players
ACTIONS.tpto = function(a, t) local f, to = hrp(a), hrp(t); if f and to then f.CFrame = to.CFrame * CFrame.new(0, 0, 4) end end
ACTIONS.bring = function(a, t) local f, to = hrp(t), hrp(a); if f and to then f.CFrame = to.CFrame * CFrame.new(0, 0, -4) end end
ACTIONS.base = function(a, t)
	local base, h = PlotService.Get(t), hrp(a)
	local spawn = base and base:FindFirstChild("PlotSpawn")
	if spawn and h then h.CFrame = spawn.CFrame + Vector3.new(0, 4, 0) else reply(a, "Pas de base", false) end
end
ACTIONS.kick = function(a, t)
	if t == a then return reply(a, "Tu ne peux pas te kick toi-même", false) end
	t:Kick("Tu as été expulsé par un admin."); reply(a, t.DisplayName .. " expulsé")
end
-- ---------------------------------------------------------------- VFX tests
ACTIONS.testpull = function(a, t, v) -- a real pull of an exact rarity, with its whole show
	local r = num(v, 1, #C.RARITIES); if not r then return reply(a, "Rareté invalide", false) end
	local ok, msg = MachineService.TestPull(t, r)
	if not ok then reply(a, msg, false) end
end
ACTIONS.testboom = function(a, t) -- the microwave blast of the player's base, without losing anything
	local base = PlotService.Get(t)
	local mw = base and base:FindFirstChild("MicroOndes", true)
	if not mw then return reply(a, "Pas de micro-ondes", false) end
	Remotes.CookFx:FireAllClients("boom", mw:GetBoundingBox().Position)
end
-- ---------------------------------------------------------------- server
ACTIONS.mythique = function(a, t)
	local list = {}
	for _, f in C.FLOORS do for _, it in f.Items do if it.Rarity == 5 then table.insert(list, it.Key) end end end
	if #list == 0 then return reply(a, "Aucun objet Mythique", false) end
	MythiqueService.Trigger(t, list[math.random(1, #list)], 0.3); reply(a, "Événement Mythique lancé")
end
ACTIONS.announce = function(a, _, v)
	if typeof(v) ~= "string" then return end
	v = v:sub(1, 120)
	if v:gsub("%s", "") == "" then return end
	local ok, filtered = pcall(function() return TextService:FilterStringAsync(v, a.UserId):GetNonChatStringForBroadcastAsync() end)
	if not ok then return reply(a, "Filtrage du texte impossible, réessaie", false) end
	for _, p in Players:GetPlayers() do Remotes.Notify:FireClient(p, "info", "[Admin] " .. filtered) end
end

local NO_TARGET = { announce = true }

function AdminService.Start()
	local function mark(p) p:SetAttribute("IsAdmin", isAdmin(p)) end
	Players.PlayerAdded:Connect(mark)
	for _, p in Players:GetPlayers() do mark(p) end
	Players.PlayerRemoving:Connect(function(p) last[p] = nil end)
	Remotes.Admin.OnServerEvent:Connect(function(admin, action, uid, v, q, r)
		if admin:GetAttribute("IsAdmin") ~= true or not isAdmin(admin) then return end
		if last[admin] and os.clock() - last[admin] < 0.15 then return end
		last[admin] = os.clock()
		local fn = typeof(action) == "string" and ACTIONS[action]
		if not fn then return end
		local t = typeof(uid) == "number" and Players:GetPlayerByUserId(uid) or nil
		if not t and not NO_TARGET[action] then return reply(admin, "Choisis un joueur", false) end
		if t and not NO_TARGET[action] and not dataOf(t) then return reply(admin, "Données pas encore chargées", false) end
		local ok, err = pcall(fn, admin, t, v, q, r)
		if not ok then warn("[Admin] " .. tostring(action) .. ": " .. tostring(err)) end
		print(("[Admin] %s -> %s %s %s %s"):format(admin.Name, tostring(action), tostring(uid), tostring(v), tostring(q)))
	end)
end

return AdminService
