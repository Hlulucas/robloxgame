-- CookService: the crash cook. Put an item of the floor (bought at the shop) in YOUR microwave, the multiplier climbs,
-- STOP before it explodes. The blast time is rolled here and never leaves the server; the client only gets CookStart.
--   value  = price x VALUE_SCALE x (floor microwave line x level) x multiplier  (x3 if Clutch: STOP < 1 s before the blast)
--   STOP   -> the cooked item goes on that floor's shelf (CookService.OnCooked, set by TowerService) and earns $/s
--   blast  = the item is lost, nearby players are knocked back
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local C = require(game.ReplicatedStorage.Shared.TowerConfig)
local DataService = require(script.Parent.DataService)
local Remotes = game.ReplicatedStorage.Shared.Remotes

local CookService = {}
CookService.OnCooked = nil -- function(player, floor, itemKey, stage, x, value) -> message
CookService.ExternalStop = nil -- function(player) -> true if another system (the Méga round) took the STOP
CookService.ExternalBusy = nil -- function(player) -> true while the player is in the Méga round
local active = {} -- [player] = { station, floor, level, item, price, start, crash, screen }
local resultCallbacks = {}
function CookService.OnResult(fn) table.insert(resultCallbacks, fn) end -- fn(player, x, clutch) after a successful STOP
local rng = Random.new()

local function now() return workspace:GetServerTimeNow() end
local function notify(player, kind, text) Remotes.Notify:FireClient(player, kind, text) end

local function screenLabel(station)
	local mw = station:FindFirstChild("MicroOndes")
	local ecran = mw and mw:FindFirstChild("Ecran")
	local sg = ecran and ecran:FindFirstChildWhichIsA("SurfaceGui")
	return sg and sg:FindFirstChild("Valeur")
end
local function cavity(station)
	local mw = station:FindFirstChild("MicroOndes")
	return mw and mw:FindFirstChild("Cavite")
end

local function stationRef(player)
	local ref = player:FindFirstChild("CuissonEnCours")
	if not ref then ref = Instance.new("ObjectValue"); ref.Name = "CuissonEnCours"; ref.Parent = player end
	return ref
end

local function finish(player, cook, text, color)
	active[player] = nil
	local st = cook.station
	if st.Parent then
		st:SetAttribute("Cooking", nil); st:SetAttribute("CookOwner", nil); st:SetAttribute("CookStart", nil)
		local lbl = screenLabel(st)
		if lbl then lbl.Text = text; lbl.TextColor3 = color end
		local cav = cavity(st); if cav and cook.cavColor then cav.Color = cook.cavColor end
		task.delay(2.5, function()
			if st.Parent and not st:GetAttribute("Cooking") and lbl then lbl.Text = "NV." .. cook.level; lbl.TextColor3 = Color3.fromHex("36f1ff") end
		end)
	end
	if player.Parent then stationRef(player).Value = nil end
	local prompt = cook.prompt
	if prompt and prompt.Parent then prompt.Enabled = true end
end

function CookService.IsCooking(player) return active[player] ~= nil end

-- called by TowerService when the owner uses "Cuisiner" on one of their player stations
-- tier = the microwave line (1..6) and level (1..5) of the player's single microwave; itemKey = "floor-index"
function CookService.Start(player, station, floor, level, itemKey, prompt, delay)
	if active[player] then notify(player, "error", "Tu cuisines déjà !"); return false end
	if CookService.ExternalBusy and CookService.ExternalBusy(player) then notify(player, "error", "Tu es dans la manche du Méga Micro-ondes !"); return false end
	local item = itemKey and C.ItemByKey[itemKey]
	if not item then notify(player, "error", "Aucun objet : tire-en à la machine de ta base"); return false end
	if not DataService.AddItem(player, item.Key, -1) then
		notify(player, "error", "Plus de " .. item.Name .. " : tire-en à la machine de ta base")
		return false
	end
	local t0 = now() + (delay or 0) -- delay = the throw animation (C.THROW_TIME)
	local boost = (player:GetAttribute("Lucky") and C.SHOP.LuckyDurability or 1) * ((workspace:GetAttribute("SurgeUntil") or 0) > os.time() and C.SHOP.SurgeBoost or 1)
	local crash = C.RollCrash(floor, level, rng, boost)
	local cav = cavity(station)
	active[player] = { station = station, floor = floor, level = level, item = item, price = item.Price, start = t0, crash = crash, prompt = prompt, cavColor = cav and cav.Color, lastStage = 0 }
	station:SetAttribute("Cooking", true); station:SetAttribute("CookOwner", player.UserId); station:SetAttribute("CookStart", t0)
	station:SetAttribute("CookItem", item.Name); station:SetAttribute("CookPrice", item.Price); station:SetAttribute("CookKey", item.Key)
	station:SetAttribute("CookFloor", floor); station:SetAttribute("CookLevel", level)
	stationRef(player).Value = station
	if prompt then prompt.Enabled = false end
	local profile = DataService.Profiles[player]
	if profile then profile.Data.Stats.Cooks += 1; DataService.MarkDirty(player) end
	return true
end

function CookService.Stop(player)
	local cook = active[player]
	if not cook then return end
	local t = now() - cook.start
	if t < 0 then return end -- the item is still flying
	if t > cook.crash + C.STOP_GRACE then return end -- too late: the blast loop handles it
	t = math.min(t, cook.crash)
	local x = C.ValueAt(t)
	local clutch = (cook.crash - t) <= C.CLUTCH_WINDOW
	local value = C.CookValue(cook.price, cook.floor, cook.level, x, clutch)
	local profile = DataService.Profiles[player]
	if profile and x > profile.Data.Stats.BestX then profile.Data.Stats.BestX = math.floor(x * 100) / 100 end
	local stage = C.StageAt(t)
	local mut = C.MUTATIONS[stage]
	finish(player, cook, "DING " .. C.FormatX(x), Color3.fromHex("ffd43b"))
	local where = CookService.OnCooked and CookService.OnCooked(player, cook.item.Floor, cook.item.Key, stage, x, value) or ""
	if not CookService.OnCooked then DataService.AddCash(player, value) end
	Remotes.CookFx:FireClient(player, "result", { value = value, x = x, clutch = clutch, item = cook.item.Name, mutation = mut.Name })
	if clutch then Remotes.CookFx:FireAllClients("clutch", player.UserId) end
	for _, fn in resultCallbacks do task.spawn(fn, player, x, clutch) end
	notify(player, "reward", cook.item.Name .. " " .. mut.Name .. " " .. C.FormatX(x) .. (clutch and " CLUTCH x3" or "") .. " → " .. where)
end

-- the station disappeared (tower rebuilt) or the player left: give the item back
function CookService.Cancel(player, refund)
	local cook = active[player]
	if not cook then return end
	if refund and player.Parent then DataService.AddItem(player, cook.item.Key, 1) end
	finish(player, cook, "NV." .. cook.level, Color3.fromHex("36f1ff"))
end

local function explode(player, cook)
	local st = cook.station
	local mw = st:FindFirstChild("MicroOndes")
	local pos = mw and mw:GetPivot().Position + Vector3.new(0, 1.2, 0) or st:GetPivot().Position
	local profile = DataService.Profiles[player]
	if profile then profile.Data.Stats.Booms += 1; DataService.MarkDirty(player) end
	finish(player, cook, "BOUM !", Color3.fromHex("ff3b4f"))
	-- visual blast only (no damage, no destroyed joints); the real VFX come later
	local e = Instance.new("Explosion")
	e.Position = pos; e.BlastPressure = 0; e.BlastRadius = C.BLAST_RADIUS; e.DestroyJointRadiusPercent = 0; e.ExplosionType = Enum.ExplosionType.NoCraters
	e.Parent = workspace
	Remotes.CookFx:FireAllClients("boom", pos)
	for _, p in Players:GetPlayers() do
		local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if hrp then
			local d = hrp.Position - pos
			if d.Magnitude < C.BLAST_RADIUS then
				local dir = (d * Vector3.new(1, 0, 1)).Magnitude > 0.1 and (d * Vector3.new(1, 0, 1)).Unit or Vector3.new(0, 0, -1)
				local power = 1 - d.Magnitude / C.BLAST_RADIUS
				Remotes.CookFx:FireClient(p, "knock", dir * (40 + 50 * power) + Vector3.new(0, 45 + 35 * power, 0))
			end
		end
	end
	Remotes.CookFx:FireClient(player, "result", { value = 0, x = C.ValueAt(cook.crash), boom = true, item = cook.item.Name })
	notify(player, "error", "BOUM ! Explosion à " .. C.FormatX(C.ValueAt(cook.crash)) .. ", objet perdu : " .. cook.item.Name)
end

function CookService.Init()
	Remotes.Cook.OnServerEvent:Connect(function(player, action)
		if action == "stop" then
			if CookService.ExternalStop and CookService.ExternalStop(player) then return end
			CookService.Stop(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		local cook = active[player]
		if cook then finish(player, cook, "NV." .. cook.level, Color3.fromHex("36f1ff")) end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		local t = now()
		for player, cook in active do
			if not cook.station.Parent then
				CookService.Cancel(player, true)
			elseif t - cook.start >= cook.crash + C.STOP_GRACE then
				explode(player, cook)
			end
		end
		if acc < 0.15 then return end
		acc = 0
		-- the microwave screen + cavity colour, seen by everyone
		for _, cook in active do
			local el = math.max(0, t - cook.start)
			local lbl = screenLabel(cook.station)
			local stage = C.StageAt(el)
			local mut = C.MUTATIONS[stage]
			if lbl then lbl.Text = C.FormatX(C.ValueAt(el)); lbl.TextColor3 = mut.Color end
			if stage ~= cook.lastStage then
				cook.lastStage = stage
				local cav = cavity(cook.station); if cav then cav.Color = mut.Color end
			end
		end
	end)
end

return CookService
