-- TowerService: builds each player's Tour Micro-ondes from their data and runs it.
--  * ONE microwave, on the ground floor: "Cuisiner" (E). "Ameliorer" / "Evoluer" = the clickable board
--    "TableauMicroOndes" beside it (TableauxClient), so no F prompt pops over the item being cooked.
--    Level 1 to 5 inside a line, then it evolves into the next line (Classique -> ... -> Quantique) and changes look.
--  * the floors are DISPLAY floors: cooked items stand on a wall shelf + pedestals and earn $/s.
--    A cooked item goes to the floor of its zone. Building floor k needs microwave line k.
--  * floors are bought one at a time (ghost of the next floor + the clickable "Construire" board), elevator on every floor.
--  * the microwave stands OUTSIDE, big, on a plinth at the front right of the base (placeMicrowave).
--    "Cuisiner" starts the cook C.THROW_TIME later: every client plays the throw first (LancerClient).
-- Everything is server-authoritative: prompts only send the intent, this module checks owner + money.
local Players = game:GetService("Players")
local SS = game:GetService("ServerStorage")

local C = require(game.ReplicatedStorage.Shared.TowerConfig)
local T = require(SS.TowerBuilder)
local DataService = require(script.Parent.DataService)
local PlotService = require(script.Parent.PlotService)
local CookService = require(script.Parent.CookService)
local Notify = game.ReplicatedStorage.Shared.Remotes.Notify
local Remotes = game.ReplicatedStorage.Shared.Remotes
local TableauBuilder = require(SS:WaitForChild("TableauBuilder"))

local TowerService = {}
local templates = SS:WaitForChild("TowerFloors")
local Objets = game.ReplicatedStorage.Shared:WaitForChild("Objets")
local H = T.H
local CYAN = Color3.fromHex("36f1ff")

local function notify(player, kind, text) Notify:FireClient(player, kind, text) end
local function fmt(n) return C.Format(n) end

local function floorTemplate(i) return templates:FindFirstChild("Etage" .. (i - 1) .. "_" .. C.FLOORS[i].Key) end
local function towerOrigin(base) return base.TowerAnchor.CFrame * CFrame.new(0, 1, 0) end
local function floorCFrame(base, i) return towerOrigin(base) * CFrame.new(0, (i - 1) * H, 0) end

local function ownerCheck(player, base)
	if PlotService.Get(player) ~= base then notify(player, "error", "Ce n'est pas ta base !"); return false end
	return true
end

local function prompt(parent, name, action, object, key, hold)
	local p = parent:FindFirstChild(name) or Instance.new("ProximityPrompt")
	p.Name = name; p.ActionText = action; p.ObjectText = object
	p.KeyboardKeyCode = key or Enum.KeyCode.E; p.HoldDuration = hold or 0.3
	p.MaxActivationDistance = 9; p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

local rebuild -- forward

-- ------------------------------------------------------------ the single microwave
-- returns line (tier), the station record (level in .l, chosen item in .k)
local function mwState(data)
	local s = data.Stations["1-1"]
	if not s then s = { h = false, l = 1 }; data.Stations["1-1"] = s end
	data.MwTier = math.clamp(data.MwTier or 1, 1, C.MAX_FLOORS)
	return data.MwTier, s
end

-- the items the player owns, in shop order
local function ownedKeys(data)
	local list = {}
	for _, f in C.FLOORS do
		for _, it in f.Items do if (data.Inv[it.Key] or 0) > 0 then table.insert(list, it.Key) end end
	end
	return list
end
local function selectedKey(data, s)
	if s.k and (data.Inv[s.k] or 0) > 0 then return s.k end
	s.k = ownedKeys(data)[1]
	return s.k
end

local function setScreen(mw, text, color)
	local screen = mw:FindFirstChild("Ecran")
	local sg = screen and screen:FindFirstChildWhichIsA("SurfaceGui")
	local lbl = sg and sg:FindFirstChild("Valeur")
	if lbl then lbl.Text = text; lbl.TextColor3 = color end
end

-- "Cuisiner · Banane (x3)" / a hint to go to the shop
function TowerService.CookText(player, cook)
	local profile = DataService.Profiles[player]
	if not profile or not cook then return end
	local _, s = mwState(profile.Data)
	local key = selectedKey(profile.Data, s)
	local item = key and C.ItemByKey[key]
	cook.ActionText = item and ("Cuisiner · " .. item.Name .. " (x" .. profile.Data.Inv[key] .. ")") or "Aucun objet : tire-en à la machine"
end

-- big microwave on a plinth, front right of the base (where the old blue "Construire" pad was)
local MW_SCALE = 2
local MW_SPOT = Vector3.new(-13.5, 0.3, -11) -- centre of the right half of the base
local MW_BOARD = CFrame.new(-7, 4.2, -5.6) -- base.Sol space: the microwave's upgrade board (faces the entrance, -z)
local MW_FACE = Vector3.new(1, 0, 0)          -- base.Sol space: the door faces the central path (turned 90° right) -- base.Sol space: x < 0 = right of the entrance, -z = towards the entrance
local function placeMicrowave(base, station, mw)
	if mw:GetAttribute("Dehors") then return end
	mw:SetAttribute("Dehors", true)
	local sol = base.Sol.CFrame
	local plot = station:FindFirstChild("PlotMicroOndes")
	if not plot then
		plot = Instance.new("Model"); plot.Name = "PlotMicroOndes"
		local function p(name, size, y, color, mat)
			local x = Instance.new("Part")
			x.Name = name; x.Anchored = true; x.Size = size; x.Color = Color3.fromHex(color); x.Material = mat or Enum.Material.SmoothPlastic
			x.TopSurface = Enum.SurfaceType.Smooth; x.CFrame = sol * CFrame.new(MW_SPOT + Vector3.new(0, y, 0)); x.Parent = plot
			return x
		end
		p("Socle", Vector3.new(6.8, 1, 8.6), 0.5, "2b2550")
		p("Dessus", Vector3.new(7.2, 0.25, 9), 1.12, "3a3270")
		local n = p("Neon", Vector3.new(7.3, 0.12, 9.1), 0.94, "36f1ff", Enum.Material.Neon)
		n.CanCollide = false; n.CastShadow = false
		plot.Parent = station
	end
	if math.abs(mw:GetScale() - MW_SCALE) > 0.01 then
		local k = MW_SCALE / mw:GetScale()
		mw:ScaleTo(MW_SCALE)
		-- ScaleTo scales particles and beams but not the range of the lights (effects of the stud microwaves)
		for _, l in mw:GetDescendants() do if l:IsA("Light") then l.Range = math.min(l.Range * k, 60) end end
	end
	-- turn it so the door faces MW_FACE (idempotent: measured from the door itself)
	local vitre, cav = mw:FindFirstChild("Vitre"), mw:FindFirstChild("Cavite")
	if vitre and cav then
		local front = (vitre.Position - cav.Position) * Vector3.new(1, 0, 1)
		local want = sol:VectorToWorldSpace(MW_FACE)
		if front.Magnitude > 0.01 then
			front = front.Unit
			local yaw = math.atan2(front.X * want.Z - front.Z * want.X, front.X * want.X + front.Z * want.Z)
			local pv = mw:GetPivot()
			mw:PivotTo(CFrame.new(pv.Position) * CFrame.Angles(0, -yaw, 0) * pv.Rotation)
		end
	end
	-- the pivot is the bottom centre of the body: on the plinth, whatever decorations stick out
	local pv = mw:GetPivot()
	mw:PivotTo(pv.Rotation + (sol * CFrame.new(MW_SPOT + Vector3.new(0, 1.25, 0))).Position)
end

local function setupMicrowave(player, base, station)
	local profile = DataService.Profiles[player]
	if not profile then return end
	local data = profile.Data
	local tier, s = mwState(data)
	local f, style = C.FLOORS[tier], T.FLOORS[tier]
	station:SetAttribute("Floor", 1); station:SetAttribute("Slot", 1)
	-- a new line = a new microwave model (its own colours, neon, rivets, hazard stripes...)
	-- and the stud models gain decorations at level 3 and 5 ("Look" = line + decoration step)
	local mw = station:FindFirstChild("MicroOndes")
	local look = tier * 10 + (s.l >= 5 and 2 or s.l >= 3 and 1 or 0)
	if mw and (station:GetAttribute("Tier") ~= tier or station:GetAttribute("Look") ~= look) then
		local pivot = mw:GetPivot()
		mw:Destroy()
		mw = T.microwave(style.mw, style.cook, "NV." .. s.l, tier, s.l)
		mw:PivotTo(pivot)
		mw:SetAttribute("Dehors", nil)
		mw.Parent = station
		station:SetAttribute("Tier", tier)
		station:SetAttribute("Look", look)
	end
	if not mw then return end
	placeMicrowave(base, station, mw)
	local panel = mw:FindFirstChild("Panneau")
	if not panel then return end
	setScreen(mw, "NV." .. s.l, CYAN)

	-- cook (E)
	local cook = prompt(panel, "Cuisiner", "", f.Microwave .. " Nv." .. s.l .. " · gains x" .. (math.floor(C.CookMult(tier, s.l) * 10) / 10), Enum.KeyCode.E, 0.2)
	cook.MaxActivationDistance = 12
	cook.Enabled = not CookService.IsCooking(player)
	TowerService.CookText(player, cook)
	if not cook:GetAttribute("Wired") then
		cook:SetAttribute("Wired", true)
		cook.Triggered:Connect(function(who)
			if not ownerCheck(who, base) then return end
			local d = DataService.Profiles[who].Data
			local t, st = mwState(d)
			local key = selectedKey(d, st)
			if CookService.Start(who, station, t, st.l, key, cook, C.THROW_TIME) then
				-- turn to face the microwave, then every client plays the throw (LancerClient)
				local hrp = who.Character and who.Character:FindFirstChild("HumanoidRootPart")
				local m = station:FindFirstChild("MicroOndes")
				if hrp and m then
					local at = m:GetPivot().Position
					hrp.CFrame = CFrame.lookAt(hrp.Position, Vector3.new(at.X, hrp.Position.Y, at.Z))
				end
				Remotes.CookFx:FireAllClients("lancer", { uid = who.UserId, key = key, station = station, start = station:GetAttribute("CookStart") })
			end
		end)
	end
	-- what to cook = the item in hand (hotbar); the old "Changer d'objet" prompt is gone
	local pick = panel:FindFirstChild("ChangerObjet"); if pick then pick:Destroy() end
	-- upgrade: moved to the "TableauMicroOndes" board (TowerService.UpgradeMicrowave); the old F prompt is removed
	local oldUp = panel:FindFirstChild("Ameliorer"); if oldUp then oldUp:Destroy() end
	player:SetAttribute("MwTier", tier); player:SetAttribute("MwLevel", s.l) -- read by the board (TableauxClient)
	-- level pips on top of the microwave (1 to 5)
	local pips = mw:FindFirstChild("Niveau"); if pips then pips:Destroy() end
	pips = Instance.new("Model"); pips.Name = "Niveau"; pips.Parent = mw
	local top = panel.CFrame * CFrame.new(0, panel.Size.Y / 2 + 0.06, 0)
	for k = 1, C.MAX_LEVEL do
		local p = Instance.new("Part")
		p.Name = "Pip"; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CastShadow = false
		local sc = mw:GetScale()
		p.Size = Vector3.new(0.14, 0.1, 0.14) * sc; p.CFrame = top * CFrame.new(0, 0, (-0.9 + (k - 1) * 0.45) * sc)
		p.Material = k <= s.l and Enum.Material.Neon or Enum.Material.SmoothPlastic
		p.Color = k <= s.l and Color3.fromHex("ffd43b") or Color3.fromHex("3a3550")
		p.Parent = pips
	end
end

-- ------------------------------------------------------------ display floors: wall shelf + pedestals
local function part(parent, name, size, cf, color, extra)
	local p = Instance.new("Part")
	p.Name = name; p.Anchored = true; p.Size = size; p.CFrame = cf; p.Color = typeof(color) == "string" and Color3.fromHex(color) or color
	p.Material = Enum.Material.Plastic; p.MaterialVariant = "Universal"; p.TopSurface = Enum.SurfaceType.Smooth
	for k, v in extra or {} do p[k] = v end
	if p.Material ~= Enum.Material.Plastic then p.MaterialVariant = "" end
	p.Parent = parent
	return p
end

-- cooked items are shown ONLY on the 4 pedestals of each floor (the ground floor's microwave is at the back wall)
local PED_Y = 2.4
local PED_XS = { -10.5, -3.5, 3.5, 10.5 }
local function pedestalZ(i) return i == 1 and 0.5 or 2.5 end
-- floor-local CFrame of every display slot; #slots = C.ShelfSlots(i)
local function slotFrames(i)
	local list = {}
	for _, x in PED_XS do table.insert(list, CFrame.new(x, PED_Y + 0.05, pedestalZ(i))) end
	return list
end
local CollectionService = game:GetService("CollectionService")
local function SOCLE()
	local lib = SS:FindFirstChild("MachinesStud")
	return lib and lib:FindFirstChild("Socle")
end

local renderShelf -- forward

renderShelf = function(player, base, floorModel, i)
	local profile = DataService.Profiles[player]
	if not profile or not floorModel then return end
	local old = floorModel:FindFirstChild("Etagere"); if old then old:Destroy() end
	local list = profile.Data.Shelf[tostring(i)] or {}
	local m = Instance.new("Model"); m.Name = "Etagere"
	local origin = floorCFrame(base, i)
	local style = T.FLOORS[i]
	local trim = style.trim
	local socle = SOCLE()
	for _, x in PED_XS do
		if socle then
			-- stud pedestal (ServerStorage.MachinesStud.Socle): its bands take the floor's trim, its neon ring the floor's light
			local sc = socle:Clone()
			for _, p in sc:GetChildren() do
				local role = p:GetAttribute("Role")
				if role then
					local c = Color3.fromHex(role == "light" and style.light or trim)
					local sh = p:GetAttribute("Shade") or 0
					p.Color = sh > 0 and c:Lerp(Color3.new(1, 1, 1), 0.18) or sh < 0 and c:Lerp(Color3.new(0, 0, 0), 0.22) or c
				end
			end
			sc:PivotTo(origin * CFrame.new(x, 0, pedestalZ(i)))
			sc.Parent = m
		else
			part(m, "Socle", Vector3.new(2.6, PED_Y - 0.3, 2.6), origin * CFrame.new(x, (PED_Y - 0.3) / 2, pedestalZ(i)), "2b2550")
			part(m, "SocleHaut", Vector3.new(3, 0.3, 3), origin * CFrame.new(x, PED_Y - 0.15, pedestalZ(i)), trim)
		end
	end
	local frames = slotFrames(i)
	for s = 1, C.ShelfSlots(i) do
		local e = list[s]
		-- the plate lies in the square hollow of the stud pedestal (its top is PED_Y); the item still floats at PED_Y
		local slotCf = origin * frames[s]
		local plateSize = socle and Vector3.new(2.36, 0.08, 2.36) or Vector3.new(2.6, 0.08, 2.6)
		local plateCf = socle and slotCf * CFrame.new(0, -0.21, 0) or slotCf
		if e then
			local item = C.ItemByKey[e.k]
			local mut = C.MUTATIONS[e.m] or C.MUTATIONS[1]
			local plate = part(m, "Plaque" .. s, plateSize, plateCf, mut.Color,
				{ Material = (e.m or 1) >= 2 and Enum.Material.Neon or Enum.Material.Plastic, CanCollide = false, CastShadow = false })
			local tpl = Objets:FindFirstChild(e.k)
			if tpl then
				local obj = tpl:Clone()
				obj.Name = "Objet" .. s
				obj:PivotTo(slotCf * CFrame.new(0, 0.05, 0) * CFrame.Angles(0, math.pi, 0))
				CollectionService:AddTag(obj, "ObjetFlottant") -- floats + spins on every client (FlottementClient)
				obj:SetAttribute("Cle", e.k); obj:SetAttribute("Mutation", e.m or 1) -- auras by rarity + mutation (VfxClient)
				obj.Parent = m
			end
			-- the label sits on the plate: it does NOT move with the floating item
			local bb = Instance.new("BillboardGui"); bb.Name = "Etiquette"; bb.Size = UDim2.fromScale(4.2, 1.3); bb.StudsOffset = Vector3.new(0, 5.9, 0)
			bb.MaxDistance = 40; bb.LightInfluence = 0; bb.Adornee = plate; bb.Parent = plate
			local function lbl(t, y, h, col, font)
				local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Size = UDim2.fromScale(1, h); l.Position = UDim2.fromScale(0, y)
				l.TextScaled = true; l.Font = font; l.Text = t; l.TextColor3 = col
				local st = Instance.new("UIStroke"); st.Thickness = 2; st.Color = Color3.fromHex("0b0820"); st.Parent = l
				l.Parent = bb
			end
			lbl((item and item.Name or "?") .. ((e.m or 1) > 1 and (" " .. mut.Name) or ""), 0, 0.42, (e.m or 1) > 1 and mut.Color or Color3.new(1, 1, 1), Enum.Font.FredokaOne)
			lbl("+" .. C.FormatRate(C.ShelfRate(e.v)) .. "/s", 0.42, 0.58, Color3.fromHex("7dff4d"), Enum.Font.GothamBlack)
		else
			part(m, "Plaque" .. s, plateSize, plateCf, "3a3550", { CanCollide = false, CastShadow = false, Transparency = 0.3 })
		end
	end
	m.Parent = floorModel
end

local function floorModelOf(base, i)
	local tower = base and base:FindFirstChild("Tour")
	return tower and tower:FindFirstChild("Etage" .. (i - 1) .. "_" .. C.FLOORS[i].Key)
end

-- a cooked item that is not on a pedestal (kept in Data.Reserve). Over RESERVE_MAX, the cheapest one is sold.
local RESERVE_MAX = 250
function TowerService.AddReserve(player, entry)
	local profile = DataService.Profiles[player]
	if not profile then return end
	local r = profile.Data.Reserve
	table.insert(r, entry)
	if #r > RESERVE_MAX then
		local worst = 1
		for i, e in r do if (e.v or 0) < (r[worst].v or 0) then worst = i end end
		local sold = table.remove(r, worst)
		DataService.AddCash(player, sold.v or 0, true)
	end
	DataService.MarkDirty(player)
	DataService.SyncMenus(player)
end

-- redraw the pedestals of one floor (ObjetsService after equip / unequip)
function TowerService.RenderFloor(player, i)
	local base = PlotService.Get(player)
	if base then renderShelf(player, base, floorModelOf(base, i), i) end
end

-- called after a successful STOP (own microwave or Mega round). Returns a short text for the notification.
function TowerService.PlaceCooked(player, floor, key, stage, x, value)
	local profile = DataService.Profiles[player]
	if not profile then return "" end
	local d = profile.Data
	local list = d.Shelf[tostring(floor)] or {}
	d.Shelf[tostring(floor)] = list
	local entry = { k = key, m = stage, x = math.floor(x * 100) / 100, v = value }
	local where = C.FLOORS[floor] and C.FLOORS[floor].Name or "?"
	local msg
	if floor <= d.Floors and #list < C.ShelfSlots(floor) then
		table.insert(list, entry)
		msg = "vitrine " .. where .. " : +" .. C.FormatRate(C.ShelfRate(value)) .. "/s"
	else
		-- nothing is sold any more: a full floor keeps the item in "Mes objets" (button on the right)
		TowerService.AddReserve(player, entry)
		msg = "socles pleins : rangé dans Mes objets"
	end
	DataService.MarkDirty(player)
	DataService.SyncMenus(player)
	local base = PlotService.Get(player)
	renderShelf(player, base, floorModelOf(base, floor), floor)
	TowerService.RefreshIncome(player)
	return msg
end

-- ------------------------------------------------------------ elevator calls on every floor
local function elevatorSpot(base, i) return floorCFrame(base, i) * CFrame.new(-12.6, 3, -5.4) * CFrame.Angles(0, math.rad(-90), 0) end
local function addElevatorCalls(player, base, tower, floors)
	for i = 1, floors do
		local call = Instance.new("Part")
		call.Name = "AppelAscenseur" .. i; call.Anchored = true; call.CanCollide = false; call.Transparency = 1
		call.Size = Vector3.new(1, 4, 4); call.CFrame = floorCFrame(base, i) * CFrame.new(-14.6, 2.5, -5.4); call.Parent = tower
		if i < floors then
			local up = prompt(call, "Monter", "Monter", "Ascenseur → " .. C.FLOORS[i + 1].Name, Enum.KeyCode.E, 0.15)
			up.Triggered:Connect(function(who)
				local hrp = who.Character and who.Character:FindFirstChild("HumanoidRootPart")
				if hrp then hrp.CFrame = elevatorSpot(base, i + 1) end
			end)
		end
		if i > 1 then
			local down = prompt(call, "Descendre", "Descendre", "Ascenseur → " .. C.FLOORS[i - 1].Name, Enum.KeyCode.F, 0.15)
			down.Triggered:Connect(function(who)
				local hrp = who.Character and who.Character:FindFirstChild("HumanoidRootPart")
				if hrp then hrp.CFrame = elevatorSpot(base, i - 1) end
			end)
		end
	end
end

-- ------------------------------------------------------------ next floor: ghost + buy pad (needs microwave line k)
local function addBuild(player, base, tower, floors)
	-- the board stays even when the tower is complete (it then says so)
	local board = TableauBuilder.Build("TableauConstruire", base.Sol.CFrame * CFrame.new(-9.5, 4.2, -27.5), CYAN)
	board.Parent = tower
	-- the microwave's upgrade board: beside the plinth, on the side opposite the microwave's control panel
	local mwBoard = TableauBuilder.Build("TableauMicroOndes", base.Sol.CFrame * MW_BOARD, Color3.fromHex("ffd43b"))
	mwBoard.Parent = tower
	_ = player; _ = floors
end

-- the board's AMÉLIORER / ÉVOLUER button (Remotes.Tableau "microondes"): level 1 -> 5, then evolve into the next line
local lastUp = {}
function TowerService.UpgradeMicrowave(who)
	if lastUp[who] and os.clock() - lastUp[who] < 0.4 then return end
	lastUp[who] = os.clock()
	local profile = DataService.Profiles[who]
	local base = PlotService.Get(who)
	if not profile or not base then return end
	if CookService.IsCooking(who) then notify(who, "error", "Attends la fin de la cuisson !"); return end
	local d = profile.Data
	local t, st = mwState(d)
	local c = C.UpgradeCost(t, st.l)
	local ev = not c and C.EvolveCost(t)
	local price = c or ev
	if not price then notify(who, "info", "Ton micro-ondes est au maximum !"); return end
	if not DataService.AddCash(who, -price) then
		notify(who, "error", "Il te manque " .. fmt(price - d.Cash))
		return
	end
	if c then
		st.l += 1
		notify(who, "upgrade", C.FLOORS[t].Microwave .. " Nv." .. st.l .. " !")
		DataService.MarkDirty(who)
		local station = base:FindFirstChild("Tour") and base.Tour:FindFirstChild("Etage0_Cuisine")
			and base.Tour.Etage0_Cuisine.Postes:FindFirstChild("Poste1")
		if station then setupMicrowave(who, base, station) end
	else
		d.MwTier = t + 1; st.l = 1
		notify(who, "upgrade", "Ton micro-ondes évolue : " .. C.FLOORS[t + 1].Microwave .. " !")
		DataService.MarkDirty(who)
		rebuild(who) -- new look + the next floor may now be buildable
	end
end

-- the board's CONSTRUIRE button (Remotes.Tableau "construire"): buys the next floor
local lastBuild = {}
function TowerService.BuyFloor(who)
	if lastBuild[who] and os.clock() - lastBuild[who] < 0.6 then return end
	lastBuild[who] = os.clock()
	local profile = DataService.Profiles[who]
	if not profile or not PlotService.Get(who) then return end
	local d = profile.Data
	if d.Floors >= C.MAX_FLOORS then notify(who, "info", "Ta tour est terminée !"); return end
	local f = C.FLOORS[d.Floors + 1]
	if not DataService.AddCash(who, -f.Price) then
		notify(who, "error", "Il te manque " .. fmt(f.Price - d.Cash) .. " pour construire")
		return
	end
	d.Floors += 1
	DataService.MarkDirty(who)
	notify(who, "buy", f.Name .. " construit ! " .. #f.Items .. " nouveaux objets dans ta machine")
	rebuild(who)
end

-- ------------------------------------------------------------ whole tower
function TowerService.Build(player)
	local base = PlotService.Get(player)
	local profile = DataService.Profiles[player]
	if not base or not profile then return end
	local old = base:FindFirstChild("Tour"); if old then old:Destroy() end
	local tower = Instance.new("Model"); tower.Name = "Tour"
	local floors = profile.Data.Floors
	for i = 1, floors do
		local tpl = floorTemplate(i)
		if tpl then
			local fl = tpl:Clone()
			fl:PivotTo(floorCFrame(base, i))
			fl.Parent = tower
			local station = fl.Postes:FindFirstChild("Poste1")
			if i == 1 and station then setupMicrowave(player, base, station) end
			renderShelf(player, base, fl, i)
		end
	end
	if floors < C.MAX_FLOORS then
		local cap = templates.ToitProvisoire:Clone()
		cap:PivotTo(floorCFrame(base, floors + 1))
		cap.Parent = tower
	end
	local el = T.elevator(floors, floors >= C.MAX_FLOORS)
	for _, d in el:GetDescendants() do if d:IsA("ProximityPrompt") then d:Destroy() end end
	el:PivotTo(towerOrigin(base))
	el.Parent = tower
	addElevatorCalls(player, base, tower, floors)
	addBuild(player, base, tower, floors)
	tower.Parent = base
	player:SetAttribute("Floors", floors)
	player:SetAttribute("MicroOndes", C.FLOORS[profile.Data.MwTier].Microwave)
	TowerService.RefreshIncome(player)
end
rebuild = TowerService.Build

-- ------------------------------------------------------------ passive income = the display
local incomes = {}
-- offline earnings: what the displayed items made while the player was away (same rate as the "leaving" panel)
local function payOffline(player, profile)
	local d = profile.Data
	local last = tonumber(d.LastSeen) or 0
	if last <= 0 then return end
	local away = math.clamp(os.time() - last, 0, C.OFFLINE.MaxHours * 3600)
	if away < C.OFFLINE.MinSeconds then return end
	local rate = 0
	for f, list in d.Shelf do
		if (tonumber(f) or 99) <= d.Floors then for _, e in list do rate += C.ShelfRate(e.v) end end
	end
	local gain = math.floor(rate * away * C.RebirthMult(d.Rebirths) * (d.GroupReward and (1 + C.GROUP.Bonus) or 1))
	if gain < 1 then return end
	DataService.AddCash(player, gain, true)
	task.delay(5, function()
		if player.Parent then Remotes.Notify:FireClient(player, "reward", "Pendant ton absence : +" .. C.Format(gain)) end
	end)
end

function TowerService.RefreshIncome(player)
	local profile = DataService.Profiles[player]
	if not profile then return end
	local d = profile.Data
	local total = 0
	for f, list in d.Shelf do
		if (tonumber(f) or 99) <= d.Floors then
			for _, e in list do total += C.ShelfRate(e.v) end
		end
	end
	incomes[player] = total
	player:SetAttribute("Revenu", total)
end

function TowerService.Start()
	PlotService.OnClaimed(function(player) TowerService.Build(player) end)
	CookService.OnCooked = TowerService.PlaceCooked
	Remotes.Tableau.OnServerEvent:Connect(function(player, action)
		if action == "construire" then TowerService.BuyFloor(player)
		elseif action == "microondes" then TowerService.UpgradeMicrowave(player) end
	end)
	-- inventory changed (shop, cook, Mega): refresh the microwave's prompts
	DataService.OnInvChanged(function(player)
		local base = PlotService.Get(player)
		local station = base and base:FindFirstChild("Tour") and base.Tour:FindFirstChild("Etage0_Cuisine")
			and base.Tour.Etage0_Cuisine.Postes:FindFirstChild("Poste1")
		if station then setupMicrowave(player, base, station) end
	end)
	DataService.OnLoaded(function(player, profile) payOffline(player, profile); PlotService.Assign(player) end)
	Players.PlayerRemoving:Connect(function(player) incomes[player] = nil; lastBuild[player] = nil; lastUp[player] = nil end)
	task.spawn(function()
		while true do
			task.wait(C.INCOME_TICK)
			for player, rate in incomes do
				if rate > 0 and player.Parent then DataService.AddCash(player, rate * C.INCOME_TICK) end
			end
		end
	end)
end

return TowerService
