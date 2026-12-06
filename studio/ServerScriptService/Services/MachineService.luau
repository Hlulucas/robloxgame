-- MachineService: the item machine of every base (replaces the plaza shop).
--  * floor button (E): pay (or use a free pull) and get Count random items of the floors you built
--  * board next to the machine (AMÉLIORER, Remotes.Tableau "machine"): 1 -> 2 -> 3 items per pull, needs rebirths AND money
--  * clicking the cube also pulls, and the ENCORE button of the reveal (Remotes.MachineEncore) pulls again from up to
--    C.MACHINE.EncoreRange studs away
--  * guarantee: a Légendaire or better at least once every C.MACHINE.Pity items (Data.Pity, attribute "Garantie")
--  * a Mythique starts the giant-avatar event at the centre of the map (MythiqueService)
-- The draw happens here; clients only play the reveal (Remotes.MachineRoll). Items reach the inventory
-- (attribute "Inventaire") when the reveal ends, so the hotbar never spoils the surprise.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")

local C = require(RS.Shared.TowerConfig)
local DataService = require(script.Parent.DataService)
local PlotService = require(script.Parent.PlotService)
local MythiqueService = require(script.Parent.MythiqueService)
local TableauBuilder = require(game:GetService("ServerStorage"):WaitForChild("TableauBuilder"))
local Remotes = RS.Shared.Remotes

local MachineService = {}
local rolledCallbacks = {}
function MachineService.OnRolled(fn) table.insert(rolledCallbacks, fn) end

local basesFolder = workspace:WaitForChild("MicrowaveIsland"):WaitForChild("05_Bases")
local busy = {} -- [player] = os.clock() when the next pull is allowed
local rng = Random.new()

local function notify(player, kind, text) Remotes.Notify:FireClient(player, kind, text) end

-- one item, weighted by rarity and by floor (higher floors a bit more likely); minRarity = guarantee
local function draw(floors, minRarity)
	local list, total = {}, 0
	for fi = 1, math.clamp(floors, 1, #C.FLOORS) do
		for _, it in C.FLOORS[fi].Items do
			if it.Rarity >= (minRarity or 1) then
				local w = C.MACHINE.RarityWeight[it.Rarity] * C.MACHINE.FloorBias ^ (fi - 1)
				total += w
				table.insert(list, { it, w })
			end
		end
	end
	local r = rng:NextNumber() * total
	for _, e in list do
		r -= e[2]
		if r <= 0 then return e[1] end
	end
	return list[#list][1]
end

-- icon above the machine, one per level (Boîte / Boîte dorée / Coffre)
local LEVEL_ICONS = { "rbxassetid://83533863003498", "rbxassetid://139143761498395", "rbxassetid://96112047202196" }
MachineService.LevelIcons = LEVEL_ICONS
local function setBadge(machine, level)
	local holder = machine:FindFirstChild("Icone")
	local bb = holder and holder:FindFirstChild("Badge")
	if not bb then return end
	bb.Image.Image = LEVEL_ICONS[level or 1] or LEVEL_ICONS[1]
	bb.Texte.Text = level and ("MACHINE NV." .. level) or "MACHINE"
end

-- the stud cabinet (Machine.Visuel, ServerStorage.MachinesStud.Machine) carries the screen; the old cube is only a click box now
local function screen(machine)
	local host = machine:FindFirstChild("PanneauEcran", true) or machine:FindFirstChild("Caisson")
	return host and host:FindFirstChild("Ecran")
end

-- level 2 adds the second capsule globe, level 3 the marquee arch (models Visuel.Nv2 / Visuel.Nv3)
local function showLevel(machine, level)
	local v = machine:FindFirstChild("Visuel")
	if not v then return end
	for _, sub in v:GetChildren() do
		local n = tonumber(sub.Name:match("^Nv(%d)$"))
		if n and sub:IsA("Model") then
			local on = level >= n
			for _, p in sub:GetDescendants() do
				if p:IsA("BasePart") then
					-- a Glass part still draws its outline at Transparency 1: hidden parts become plastic
					local m0 = p:GetAttribute("M0")
					if not m0 then m0 = p.Material.Name; p:SetAttribute("M0", m0) end
					p.Material = on and Enum.Material[m0] or Enum.Material.SmoothPlastic
					p.Transparency = on and (p:GetAttribute("T0") or 0) or 1
					p.CastShadow = on and m0 ~= "Neon" and m0 ~= "Glass"
				end
			end
		end
	end
end

-- texts of the screen + prompts, for the owner (or a free base)
local function refresh(base)
	local machine = base:FindFirstChild("Machine")
	if not machine then return end
	local owner = PlotService.OwnerOf(base)
	local profile = owner and DataService.Profiles[owner]
	local gui = screen(machine)
	local pull = machine.Bouton:FindFirstChild("Tirer")
	local up = machine.Caisson:FindFirstChild("Ameliorer")
	showLevel(machine, profile and profile.Data.Machine or 1)
	if not profile then
		setBadge(machine, nil)
		if gui then gui.Niveau.Text = "BASE LIBRE"; gui.Prix.Text = "—"; gui.Aide.Text = "Réclame la base !" end
		if pull then pull.Enabled = false end
		if up then up.Enabled = false end
		return
	end
	local d = profile.Data
	setBadge(machine, d.Machine)
	local lvl = C.MACHINE.Levels[d.Machine]
	local cost = C.MachineCost(d.Floors) * lvl.Count
	local free = d.FreeRolls > 0
	if gui then
		gui.Niveau.Text = "NV." .. d.Machine .. " · " .. lvl.Count .. (lvl.Count > 1 and " objets" or " objet")
		gui.Prix.Text = free and ("GRATUIT x" .. d.FreeRolls) or C.Format(cost)
		gui.Aide.Text = "Légendaire garanti dans " .. math.max(1, C.MACHINE.Pity - d.Pity) .. " objets"
	end
	if pull then
		pull.Enabled = true
		pull.ActionText = free and ("Tirer · GRATUIT (" .. d.FreeRolls .. ")") or ("Tirer · " .. C.Format(cost))
		pull.ObjectText = "Machine Nv." .. d.Machine .. " · " .. lvl.Count .. (lvl.Count > 1 and " objets" or " objet")
	end
	if up then
		local nxt = C.MACHINE.Levels[d.Machine + 1]
		up.Enabled = nxt ~= nil
		if nxt then
			up.ActionText = "Améliorer · " .. C.Format(nxt.Cost)
			up.ObjectText = "Nv." .. (d.Machine + 1) .. " : " .. nxt.Count .. " objets · " .. nxt.Rebirths .. " rebirth" .. (nxt.Rebirths > 1 and "s" or "") .. " requis"
		end
	end
end

function MachineService.Refresh(player)
	local base = PlotService.Get(player)
	if base then refresh(base) end
end

-- gives the drawn items to the player and starts the show on every client
local SHOW = { [4] = 17, [5] = 20.5 } -- seconds the Légendaire / Mythique cinematic (with the dragons) really lasts: no new pull meanwhile (measured 2026-12-05: 16.4 s / 20.3 s)
local function deliver(player, base, items)
	local d = DataService.Profiles[player].Data
	-- old saves: everything already owned counts as seen (no fake "NOUVEAU !")
	if next(d.Seen) == nil then
		for k in d.Inv do d.Seen[k] = true end
		for _, list in d.Shelf do if type(list) == "table" then for _, e in list do if type(e) == "table" and e.k then d.Seen[e.k] = true end end end end
	end
	local keys, news, best, mythic = {}, {}, 1, nil
	for i, it in items do
		if it.Rarity > best then best = it.Rarity end
		if it.Rarity == 5 then mythic = it.Key end
		keys[i] = it.Key
		news[i] = not d.Seen[it.Key]
		d.Seen[it.Key] = true
		d.Inv[it.Key] = (d.Inv[it.Key] or 0) + 1 -- owned now (saved), shown after the reveal
	end
	local reveal = C.MACHINE.Reveal[best] or C.MACHINE.Duration
	busy[player] = os.clock() + (SHOW[best] or reveal)
	DataService.MarkDirty(player)
	DataService.SyncProgress(player)
	local pool = {}
	for fi = 1, d.Floors do for _, it in C.FLOORS[fi].Items do table.insert(pool, it.Key) end end
	Remotes.MachineRoll:FireAllClients(base.Machine, keys, pool, player.UserId, { New = news, Best = best, Pity = d.Pity })
	refresh(base)
	if mythic then MythiqueService.Trigger(player, mythic) end
	task.delay(reveal - 0.2, function()
		if player.Parent then DataService.SyncInv(player) end
	end)
end

-- admin panel (VFX tab): one free pull of an exact rarity. Real item and real show; money, guarantee and quests untouched.
function MachineService.TestPull(player, rarity)
	local base = PlotService.Get(player)
	local machine = base and base:FindFirstChild("Machine")
	local profile = DataService.Profiles[player]
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not machine or not profile or not root then return false, "Il faut une base et un personnage" end
	if busy[player] and os.clock() < busy[player] then return false, "Attends la fin de l'animation" end
	local list = {}
	for fi = 1, profile.Data.Floors do
		for _, it in C.FLOORS[fi].Items do if it.Rarity == rarity then table.insert(list, it) end end
	end
	if #list == 0 then return false, "Aucun objet de cette rareté" end
	-- the show ends with the player running to the item: start next to the machine
	if (root.Position - machine.Bouton.Position).Magnitude > 14 then
		local away = (base.Sol.Position - machine.Caisson.Position) * Vector3.new(1, 0, 1)
		local at = machine.Bouton.Position + away.Unit * 4
		at = Vector3.new(at.X, base.Sol.Position.Y + 3.4, at.Z)
		player.Character:PivotTo(CFrame.lookAt(at, Vector3.new(machine.Caisson.Position.X, at.Y, machine.Caisson.Position.Z)))
	end
	deliver(player, base, { list[rng:NextInteger(1, #list)] })
	return true
end

local function pullFor(player, base)
	if PlotService.Get(player) ~= base then notify(player, "error", "Ce n'est pas ta machine !"); return end
	if busy[player] and os.clock() < busy[player] then return end
	local profile = DataService.Profiles[player]
	if not profile then return end
	local d = profile.Data
	local count = C.MACHINE.Levels[d.Machine].Count
	local cost = C.MachineCost(d.Floors) * count
	if d.FreeRolls > 0 then
		d.FreeRolls -= 1
	elseif not DataService.AddCash(player, -cost) then
		notify(player, "error", "Il te manque " .. C.Format(cost - d.Cash) .. " pour tirer")
		return
	end
	local items = {}
	for i = 1, count do
		d.Pity += 1
		local it = draw(d.Floors, d.Pity >= C.MACHINE.Pity and 4 or 1)
		if it.Rarity >= 4 then d.Pity = 0 end
		items[i] = it
	end
	deliver(player, base, items)
	for _, fn in rolledCallbacks do task.spawn(fn, player, count) end
end

local function upgradeFor(player, base)
	if PlotService.Get(player) ~= base then notify(player, "error", "Ce n'est pas ta machine !"); return end
	local profile = DataService.Profiles[player]
	if not profile then return end
	local d = profile.Data
	local nxt = C.MACHINE.Levels[d.Machine + 1]
	if not nxt then return end
	if d.Rebirths < nxt.Rebirths then
		notify(player, "error", "Il faut " .. nxt.Rebirths .. " rebirth" .. (nxt.Rebirths > 1 and "s" or "") .. " pour la machine Nv." .. (d.Machine + 1))
		return
	end
	if not DataService.AddCash(player, -nxt.Cost) then
		notify(player, "error", "Il te manque " .. C.Format(nxt.Cost - d.Cash))
		return
	end
	d.Machine += 1
	DataService.MarkDirty(player)
	DataService.SyncProgress(player)
	notify(player, "upgrade", "Machine Nv." .. d.Machine .. " : " .. nxt.Count .. " objets par tirage !")
	refresh(base)
end

local function prompt(parent, name, action, key, hold, dist)
	local p = parent:FindFirstChild(name) or Instance.new("ProximityPrompt")
	p.Name = name; p.ActionText = action; p.ObjectText = ""
	p.KeyboardKeyCode = key; p.HoldDuration = hold; p.MaxActivationDistance = dist; p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

function MachineService.Start()
	for _, base in basesFolder:GetChildren() do
		local machine = base:FindFirstChild("Machine")
		if machine then
			prompt(machine.Bouton, "Tirer", "Tirer", Enum.KeyCode.E, 0, 8).Triggered:Connect(function(p) pullFor(p, base) end)
			-- no floating "MACHINE NV.x" badge + logo above the machine any more
			local icone = machine:FindFirstChild("Icone")
			local badge = icone and icone:FindFirstChild("Badge"); if badge then badge:Destroy() end
			-- upgrade = the clickable board next to the machine (TableauxClient), no more F prompt
			local oldUp = machine.Caisson:FindFirstChild("Ameliorer"); if oldUp then oldUp:Destroy() end
			local oldBoard = machine:FindFirstChild("Tableau"); if oldBoard then oldBoard:Destroy() end
			local board = TableauBuilder.Build("Tableau", base.Sol.CFrame * CFrame.new(12, 4.2, -21.2) * CFrame.Angles(0, math.rad(180), 0), Color3.fromHex("b45cff"))
			board.Parent = machine
			local click = machine.Caisson:FindFirstChild("Clic") or Instance.new("ClickDetector")
			click.Name = "Clic"; click.MaxActivationDistance = 24; click.Parent = machine.Caisson
			click.MouseClick:Connect(function(p) pullFor(p, base) end)
			refresh(base)
		end
	end
	PlotService.OnClaimed(function(player, base) refresh(base) end)
	-- the machine board's AMÉLIORER button
	local lastClick = {}
	Remotes.Tableau.OnServerEvent:Connect(function(player, action)
		if action ~= "machine" then return end
		if lastClick[player] and os.clock() - lastClick[player] < 0.5 then return end
		lastClick[player] = os.clock()
		local base = PlotService.Get(player)
		if base then upgradeFor(player, base) end
	end)
	-- ENCORE button of the reveal: pull again without walking back to the button
	Remotes.MachineEncore.OnServerEvent:Connect(function(player)
		local base = PlotService.Get(player)
		local machine = base and base:FindFirstChild("Machine")
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not machine or not root then return end
		if (root.Position - machine.Bouton.Position).Magnitude > C.MACHINE.EncoreRange then
			notify(player, "error", "Retourne près de ta machine pour tirer !")
			return
		end
		pullFor(player, base)
	end)
	local function watch(player)
		for _, a in { "Floors", "Machine", "TiragesGratuits", "Rebirths", "Garantie" } do
			player:GetAttributeChangedSignal(a):Connect(function() MachineService.Refresh(player) end)
		end
	end
	for _, p in Players:GetPlayers() do watch(p) end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
		task.wait(0.2)
		for _, base in basesFolder:GetChildren() do refresh(base) end
	end)
end

return MachineService
