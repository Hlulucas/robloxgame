-- TowerBuilder: builds the floors of the Tour Micro-ondes (tour-micro-ondes.html v2) out of Universal-textured Parts.
-- Canonical frame of a floor: origin = centre of the floor surface, front (open side + header sign) = -Z, elevator on -X.
-- Templates are stored in ServerStorage.TowerFloors; gameplay clones a floor and pivots it onto a base's TowerAnchor.
local M = {}
local HS = game:GetService("HttpService")
local GS = game:GetService("GeometryService")

M.W, M.D, M.H = 32, 20, 13
M.CH = 2.8          -- counter height
M.ZC = 6.6          -- counters line (towards the back wall)
M.SLOTX = { 11.2, 3.7, -3.8, -11.3 }
M.ROOF_SLOTX = { 9.5, 2 }

local function hex(h) return Color3.fromHex(h) end
M.FLOORS = {
	{ key = "Cuisine", name = "CUISINE", badge = "RDC", price = 0, req = "", job = "Cuistot", hire = 500, rate = 40,
		light = "ffb347", wall = "fff1d6", floor = "efe4cf", trim = "e8453c", counter = "f6f3ec", top = "9aa3b5",
		mw = { body = "f4f4f4", frame = "d33a3a", panel = "dcdcdc" }, cook = "ffb347", crew = { shirt = "ffffff", pants = "2b2b33", hat = "Chapeau_Toque", apron = "e8453c" } },
	{ key = "ChambreFroide", name = "CHAMBRE FROIDE", badge = "ÉTAGE 1", price = 25000, req = "", job = "Frigoriste", hire = 5000, rate = 350,
		light = "7fd8ff", wall = "dff3ff", floor = "f2faff", trim = "4f9fd6", counter = "cfeaff", top = "ffffff",
		mw = { body = "d4eeff", frame = "4f9fd6", panel = "a9d4f0", rivets = true }, cook = "8fe3ff", crew = { shirt = "4f9fd6", pants = "2b2550", hat = "Chapeau_Bonnet" } },
	{ key = "LaboFusion", name = "LABO DE FUSION", badge = "ÉTAGE 2", price = 250000, req = "Acier", job = "Chimiste", hire = 50000, rate = 3000,
		light = "7dff9a", wall = "e2f2ea", floor = "e9f3ee", trim = "2f9e7a", counter = "2b2840", top = "7dff9a",
		mw = { body = "e6efe8", frame = "2f9e7a", panel = "c3d6ca", neon = "7dff9a" }, cook = "7dff9a", crew = { shirt = "ffffff", pants = "2b2550", hat = "Chapeau_Lunettes" } },
	{ key = "SalleCendres", name = "SALLE DES CENDRES", badge = "ÉTAGE 3", price = 2500000, req = "Or", job = "Pompier", hire = 500000, rate = 28000,
		light = "ff7a2a", wall = "4a4552", floor = "5a5563", trim = "c95a1f", counter = "2c2932", top = "c95a1f",
		mw = { body = "3e3a46", frame = "c95a1f", panel = "2c2932" }, cook = "ff7a2a", crew = { shirt = "e8701f", pants = "3a3340", hat = "Chapeau_Casque" } },
	{ key = "Bunker", name = "BUNKER ANTI-SOUFFLE", badge = "ÉTAGE 4", price = 25000000, req = "Nucléaire", job = "Technicien", hire = 5000000, rate = 260000,
		light = "ff3b4f", wall = "8a8894", floor = "77757f", trim = "4a4856", counter = "4a4856", top = "ffc93c",
		mw = { body = "4b5840", frame = "262c21", panel = "3a4532", hazard = true }, cook = "7dff4d", crew = { shirt = "ffd23f", pants = "ffd23f", hat = "Chapeau_Cagoule" } },
	{ key = "Observatoire", name = "OBSERVATOIRE TROU NOIR", badge = "TOIT", price = 250000000, req = "Quantique", job = "Astronaute", hire = 50000000, rate = 2400000, roof = true,
		light = "8a5cff", wall = "4a4370", floor = "5a5288", trim = "2b2455", counter = "1c1838", top = "8a5cff",
		mw = { body = "2b2455", frame = "141032", panel = "211b46", neon = "36f1ff" }, cook = "b18cff", crew = { shirt = "eceaf5", pants = "eceaf5", hat = "Chapeau_Spatial" } },
}

local function fmt(n)
	if n >= 1e6 then return (string.format("%.1f", n / 1e6):gsub("%.0$", "")) .. " M" end
	if n >= 1e3 then return (string.format("%.1f", n / 1e3):gsub("%.0$", "")) .. " K" end
	return tostring(n)
end
M.fmt = fmt

-- ------------------------------------------------------------ parts
local function P(parent, name, size, cf, color, extra)
	local p = Instance.new("Part")
	p.Name = name; p.Anchored = true; p.Size = size; p.CFrame = cf
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Material = Enum.Material.Plastic; p.MaterialVariant = "Universal"
	p.Color = typeof(color) == "string" and hex(color) or color
	if extra then
		for k, v in extra do p[k] = v end
		if extra.Material and extra.Material ~= Enum.Material.Plastic then p.MaterialVariant = "" end
	end
	p.Parent = parent
	return p
end
local function neon(parent, name, size, cf, color)
	return P(parent, name, size, cf, color, { Material = Enum.Material.Neon, CastShadow = false, CanCollide = false })
end
local function glass(parent, name, size, cf)
	return P(parent, name, size, cf, "bfe8ff", { Material = Enum.Material.Glass, Transparency = 0.6, CastShadow = false })
end
local function at(x, y, z) return CFrame.new(x, y, z) end
local function text(part, face, lines, pps)
	local sg = Instance.new("SurfaceGui"); sg.Face = face; sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; sg.PixelsPerStud = pps or 50
	sg.LightInfluence = 0; sg.Brightness = 1.4; sg.Parent = part
	for _, l in lines do
		local t = Instance.new("TextLabel"); t.Name = l.name or "Texte"; t.BackgroundTransparency = 1; t.TextScaled = true
		t.Font = l.font or Enum.Font.FredokaOne; t.Size = l.size; t.Position = l.pos; t.Text = l.text; t.TextColor3 = l.color
		t.TextXAlignment = l.align or Enum.TextXAlignment.Center
		if l.stroke then local s = Instance.new("UIStroke"); s.Thickness = l.stroke; s.Color = hex("0b0820"); s.Parent = t end
		t.Parent = sg
	end
	return sg
end
M.text = text

local VOX
local function voxel(name)
	VOX = VOX or game.ServerStorage:WaitForChild("VoxelProps")
	return VOX[name]:Clone()
end
local function placeVoxel(parent, name, cf, scale)
	local m = voxel(name)
	if scale and scale ~= 1 then m:ScaleTo(scale) end
	m:PivotTo(cf)
	m.Parent = parent
	return m
end

-- ------------------------------------------------------------ microwave (3.5 x 2.5 x 2.5, origin = bottom centre, door = -Z)
-- tier given: the stud model of that line (ServerStorage.MachinesStud.MO<tier>, repo blender/machines_stud), with the
-- decorations of its level (Nv3 from level 3, Nv5 at level 5). Same contract as the box model below:
-- Vitre, Cavite, Panneau (prompt + pips on top), Ecran (SurfaceGui "Valeur"), door parts named PorteG.
local STUD = game.ServerStorage:FindFirstChild("MachinesStud")
function M.microwave(st, cook, screenText, tier, level)
	local tpl = tier and STUD and STUD:FindFirstChild("MO" .. tier)
	if tpl then
		local m = tpl:Clone(); m.Name = "MicroOndes"
		for _, n in { 3, 5 } do
			local deco = m:FindFirstChild("Nv" .. n)
			if deco and (level or 1) < n then deco:Destroy() end
		end
		m.Cavite.Color = typeof(cook) == "string" and hex(cook) or cook
		text(m.Ecran, Enum.NormalId.Front, { { name = "Valeur", text = screenText or "LIBRE", pos = UDim2.fromScale(0.05, 0.08), size = UDim2.fromScale(0.9, 0.84), color = hex(screenText and "7dff4d" or "ffd43b"), font = Enum.Font.GothamBlack } }, 120)
		m.WorldPivot = CFrame.new()
		return m
	end
	local m = Instance.new("Model"); m.Name = "MicroOndes"
	local W, H, D = 3.5, 2.5, 2.5
	P(m, "Dessus", Vector3.new(W - 0.95, 0.25, D), at(0.475, H - 0.125, 0), st.body)
	P(m, "Dessous", Vector3.new(W - 0.95, 0.25, D), at(0.475, 0.125, 0), st.body)
	-- the panel is full height (the level pips stand on it); top, bottom, side and back are butted together around it:
	-- no two faces share a plane, so nothing flickers
	P(m, "Fond", Vector3.new(W - 1.2, H - 0.5, 0.25), at(0.35, H / 2, D / 2 - 0.125), st.body)
	P(m, "Cote", Vector3.new(0.25, H - 0.5, D), at(W / 2 - 0.125, H / 2, 0), st.body)
	P(m, "Panneau", Vector3.new(0.95, H, D), at(-W / 2 + 0.475, H / 2, 0), st.panel)
	local glow = neon(m, "Cavite", Vector3.new(2.2, 1.9, 0.08), at(0.35, H / 2, D / 2 - 0.3), cook)
	glow.Transparency = 0.45
	P(m, "Sol", Vector3.new(2.2, 0.06, 2.0), at(0.35, 0.28, 0), hex(cook):Lerp(Color3.new(0, 0, 0), 0.55))
	local dz = -D / 2 - 0.05
	local fr = st.frame
	P(m, "PorteH", Vector3.new(2.45, 0.22, 0.14), at(0.35, H - 0.36, dz), fr)
	P(m, "PorteB", Vector3.new(2.45, 0.22, 0.14), at(0.35, 0.36, dz), fr)
	P(m, "PorteG", Vector3.new(0.22, 1.8, 0.14), at(1.47, H / 2, dz), fr)
	P(m, "PorteD", Vector3.new(0.22, 1.8, 0.14), at(-0.77, H / 2, dz), fr)
	P(m, "Vitre", Vector3.new(2.0, 1.56, 0.06), at(0.35, H / 2, dz), "203040", { Material = Enum.Material.Glass, Transparency = 0.55, CastShadow = false })
	P(m, "Poignee", Vector3.new(0.14, 1.1, 0.16), at(-0.6, H / 2, dz - 0.12), "e3e7f0")
	local screen = P(m, "Ecran", Vector3.new(0.72, 0.36, 0.06), at(-W / 2 + 0.475, H - 0.5, -D / 2 - 0.02), "0b120f")
	text(screen, Enum.NormalId.Front, { { name = "Valeur", text = screenText or "LIBRE", pos = UDim2.fromScale(0.05, 0.08), size = UDim2.fromScale(0.9, 0.84), color = hex(screenText and "7dff4d" or "ffd43b"), font = Enum.Font.GothamBlack } }, 120)
	for r = 0, 1 do for c = 0, 1 do
		P(m, "Touche", Vector3.new(0.18, 0.14, 0.05), at(-W / 2 + 0.3 + c * 0.32, H - 1.0 - r * 0.24, -D / 2 - 0.02), "8a8f9c")
	end end
	P(m, "Bouton", Vector3.new(0.34, 0.34, 0.06), at(-W / 2 + 0.475, 0.62, -D / 2 - 0.03), "ff3b4f", { Material = Enum.Material.Neon, CastShadow = false })
	if st.neon then
		for _, sx in { -1, 1 } do neon(m, "Neon", Vector3.new(0.1, H, 0.1), at(sx * W / 2, H / 2, -D / 2), st.neon) end
		neon(m, "Neon", Vector3.new(W, 0.1, 0.1), at(0, H, -D / 2), st.neon)
	end
	if st.hazard then
		for k = 0, 6 do P(m, "Danger", Vector3.new(0.5, 0.26, 0.04), at(-W / 2 + 0.25 + k * 0.5, 0.13, -D / 2 - 0.02), (k % 2 == 0) and "ffc93c" or "1d1a26") end
	end
	if st.rivets then
		for _, sx in { -1, 1 } do for _, sy in { 0.2, H - 0.2 } do P(m, "Rivet", Vector3.new(0.12, 0.12, 0.05), at(sx * (W / 2 - 0.15), sy, -D / 2 - 0.02), "eef1f7") end end
	end
	m.WorldPivot = CFrame.new()
	return m
end

-- ------------------------------------------------------------ NPC (R15 rig + voxel hat), origin = feet, looking -Z
function M.npc(f, title, subtitle)
	local src = game.ServerStorage:FindFirstChild("PNJ_Base")
	local n = src:Clone(); n.Name = "PNJ"
	local bc = n:FindFirstChildOfClass("BodyColors")
	if bc then
		local s, p = hex(f.crew.shirt), hex(f.crew.pants)
		bc.TorsoColor3 = s; bc.LeftArmColor3 = s; bc.RightArmColor3 = s; bc.LeftLegColor3 = p; bc.RightLegColor3 = p
	end
	local _, size = n:GetBoundingBox()
	n:PivotTo(CFrame.new(0, size.Y / 2, 0))
	local head = n:FindFirstChild("Head")
	if head and f.crew.hat then
		local hat = voxel(f.crew.hat)
		hat:PivotTo(head.CFrame * CFrame.new(0, head.Size.Y / 2, 0) * CFrame.Angles(0, math.pi, 0))
		hat.Parent = n
	end
	if f.crew.apron and n:FindFirstChild("UpperTorso") then
		local t = n.UpperTorso
		P(n, "Tablier", Vector3.new(1.5, 2.2, 0.1), t.CFrame * CFrame.new(0, -0.6, -t.Size.Z / 2 - 0.06), f.crew.apron, { CanCollide = false })
	end
	if head then
		local bb = Instance.new("BillboardGui"); bb.Name = "Etiquette"; bb.Adornee = head; bb.Size = UDim2.fromScale(6, 1.8); bb.StudsOffset = Vector3.new(0, 3.1, 0)
		bb.MaxDistance = 70; bb.LightInfluence = 0; bb.Parent = n
		local function lbl(t, y, h, col, font)
			local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Size = UDim2.fromScale(1, h); l.Position = UDim2.fromScale(0, y)
			l.TextScaled = true; l.Font = font; l.Text = t; l.TextColor3 = col
			local s = Instance.new("UIStroke"); s.Thickness = 2.5; s.Color = hex("0b0820"); s.Parent = l; l.Parent = bb
			return l
		end
		lbl(title, 0, 0.55, Color3.new(1, 1, 1), Enum.Font.FredokaOne).Name = "Titre"
		lbl(subtitle, 0.55, 0.45, hex("ffd43b"), Enum.Font.GothamBlack).Name = "Gain"
	end
	for _, d in n:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true end end
	n.WorldPivot = CFrame.new()
	return n
end

-- puts a rig on a spot: facing like `spot`, lowest point (the feet) exactly on spot's height
function M.standOn(rig, spot)
	rig:PivotTo(spot)
	local minY = math.huge
	for _, p in rig:GetDescendants() do
		if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" and p.Transparency < 1 then minY = math.min(minY, p.Position.Y - p.Size.Y / 2) end
	end
	rig:PivotTo(rig:GetPivot() + Vector3.new(0, spot.Y - minY, 0))
end

-- ------------------------------------------------------------ one cooking station
-- kind: "player" (your own microwave), "npc" (hired worker), "hire" (empty slot with the yellow ring)
function M.station(parent, f, idx, x, kind)
	local s = Instance.new("Model"); s.Name = "Poste" .. idx
	s:SetAttribute("Slot", idx); s:SetAttribute("Kind", kind)
	local CH, ZC = M.CH, M.ZC
	P(s, "Comptoir", Vector3.new(6.6, CH, 3.4), at(x, CH / 2, ZC), f.counter)
	P(s, "Plan", Vector3.new(6.8, 0.3, 3.6), at(x, CH + 0.15, ZC), f.top)
	P(s, "Tiroir", Vector3.new(5.6, 0.12, 0.1), at(x, CH - 0.7, ZC - 1.72), hex(f.counter):Lerp(Color3.new(0, 0, 0), 0.25))
	local mw = M.microwave(f.mw, f.cook, kind ~= "hire" and ({ "x2,4", "x1,8", "x5,6", "DING" })[(idx % 4) + 1] or nil)
	mw:PivotTo(at(x + 1.1, CH + 0.3, ZC + 0.2))
	mw.Parent = s
	local spot = CFrame.lookAt(Vector3.new(x - 2.5, 0, ZC - 2.6), Vector3.new(x + 1.1, 0, ZC))
	local pad = P(s, "PlacePNJ", Vector3.new(3.2, 0.1, 3.2), spot * CFrame.new(0, 0.05, 0), "ffd43b", { Transparency = 1, CanCollide = false, CanQuery = false, CastShadow = false })
	if kind == "hire" then
		local ring = P(s, "RondEmbauche", Vector3.new(0.12, 3.2, 3.2), spot * CFrame.new(0, 0.07, 0) * CFrame.Angles(0, 0, math.rad(90)), "ffd43b", { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, CanCollide = false, CastShadow = false, Transparency = 0.15 })
		P(s, "RondCentre", Vector3.new(0.14, 2.6, 2.6), spot * CFrame.new(0, 0.075, 0) * CFrame.Angles(0, 0, math.rad(90)), hex(f.floor):Lerp(hex("ffd43b"), 0.25), { Shape = Enum.PartType.Cylinder, CanCollide = false, CastShadow = false })
		local pr = Instance.new("ProximityPrompt"); pr.Name = "Embaucher"; pr.ActionText = "Embaucher"; pr.ObjectText = f.job .. " · " .. fmt(f.hire) .. " $"
		pr.HoldDuration = 0.4; pr.MaxActivationDistance = 9; pr.RequiresLineOfSight = false; pr.Parent = ring
	elseif kind == "npc" then
		local n = M.npc(f, string.upper(f.job) .. " NV.1", "+" .. fmt(f.rate) .. " $/s")
		M.standOn(n, spot)
		n.Parent = s
	elseif kind == "player" then
		P(s, "RondJoueur", Vector3.new(0.12, 3.2, 3.2), spot * CFrame.new(0, 0.07, 0) * CFrame.Angles(0, 0, math.rad(90)), "36f1ff", { Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, CanCollide = false, CastShadow = false, Transparency = 0.15 })
		local pr = Instance.new("ProximityPrompt"); pr.Name = "Cuisiner"; pr.ActionText = "Cuisiner"; pr.ObjectText = "Ton micro-ondes"; pr.MaxActivationDistance = 9; pr.RequiresLineOfSight = false
		pr.Parent = mw.Panneau
	end
	s.Parent = parent
	return s
end

-- ------------------------------------------------------------ header sign
local function header(parent, f, size, cf)
	local sign = P(parent, "Enseigne", size, cf, "17123d")
	text(sign, Enum.NormalId.Front, {
		{ name = "Badge", text = f.badge, pos = UDim2.fromScale(0.02, 0.1), size = UDim2.fromScale(0.24, 0.8), color = hex(f.light), align = Enum.TextXAlignment.Left },
		{ name = "Nom", text = f.name, pos = UDim2.fromScale(0.27, 0.1), size = UDim2.fromScale(0.71, 0.8), color = hex("fff6e6"), align = Enum.TextXAlignment.Left },
	}, 40)
	return sign
end

-- ------------------------------------------------------------ a full floor (i = 1..6)
function M.floor(i, kinds)
	local f = M.FLOORS[i]
	local W, D, H = M.W, M.D, M.H
	local g = Instance.new("Model"); g.Name = "Etage" .. (i - 1) .. "_" .. f.key
	for k, v in { Index = i - 1, Nom = f.name, Prix = f.price, Requis = f.req, Metier = f.job, PrixEmbauche = f.hire, GainPNJ = f.rate } do g:SetAttribute(k, v) end
	local st = Instance.new("Model"); st.Name = "Structure"; st.Parent = g
	if f.roof then
		P(st, "Dalle", Vector3.new(W + 1, 1, D + 1), at(0, -0.5, 0), f.wall)
		P(st, "Sol", Vector3.new(W, 0.1, D), at(0, 0.05, 0), f.floor)
		for k = 0, 8 do for _, sz in { -1, 1 } do
			P(st, "Barreau", Vector3.new(0.3, 2.6, 0.3), at(-W / 2 + 0.4 + k * (W - 0.8) / 8, 1.3, sz * (D / 2 - 0.15)), "2d2a40")
		end end
		for k = 1, 4 do for _, sx in { -1, 1 } do
			P(st, "Barreau", Vector3.new(0.3, 2.6, 0.3), at(sx * (W / 2 - 0.15), 1.3, -D / 2 + k * D / 5), "2d2a40")
		end end
		for _, sz in { -1, 1 } do neon(st, "Rambarde", Vector3.new(W, 0.25, 0.25), at(0, 2.6, sz * (D / 2 - 0.15)), "36f1ff") end
		for _, sx in { -1, 1 } do neon(st, "Rambarde", Vector3.new(0.25, 0.25, D), at(sx * (W / 2 - 0.15), 2.6, 0), "36f1ff") end
		for _, x in { 13, -1.5 } do P(st, "PoteauEnseigne", Vector3.new(0.5, 9.6, 0.5), at(x, 4.8, D / 2 - 0.8), "2d2a40") end
		header(g, f, Vector3.new(15.6, 2.2, 0.4), at(5.75, 8.5, D / 2 - 0.8))
		placeVoxel(g, "Toit_Telescope", at(-10, 0, -3) * CFrame.Angles(0, math.rad(200), 0), 1)
		local hole = placeVoxel(g, "Toit_TrouNoir", at(-7, 13, 3) * CFrame.Angles(0, math.rad(30), 0), 1)
		hole.Name = "TrouNoir"
	else
		local trim, wall = f.trim, f.wall
		P(st, "Dalle", Vector3.new(W + 1, 1, D + 1), at(0, -0.5, 0), hex(trim):Lerp(hex("cfcbd8"), 0.55))
		if i == 5 then
			for k = 0, 14 do P(st, "SolDanger", Vector3.new((W - 1.6) / 15, 0.1, D - 1.6), at(-W / 2 + 0.8 + (k + 0.5) * (W - 1.6) / 15, 0.05, 0), (k % 2 == 0) and "ffc93c" or "2a2838") end
		else
			P(st, "Sol", Vector3.new(W - 1.6, 0.1, D - 1.6), at(0, 0.05, 0), f.floor)
		end
		P(st, "MurFond", Vector3.new(W, H - 1, 0.8), at(0, (H - 1) / 2, D / 2 - 0.4), wall)
		neon(st, "NeonFond", Vector3.new(W - 4, 0.3, 0.2), at(0, 6.75, D / 2 - 0.9), f.light)
		for _, sx in { -1, 1 } do
			local x = sx * (W / 2 - 0.4)
			P(st, "MurBas", Vector3.new(0.8, 2.2, D), at(x, 1.1, 0), wall)
			P(st, "MurHaut", Vector3.new(0.8, 3.4, D), at(x, H - 4.4 + 1.7, 0), wall)
			glass(g, "Vitre", Vector3.new(0.25, H - 6.6, D - 1.6), at(x, 2.2 + (H - 6.6) / 2, 0))
			for k = -2, 2 do P(st, "Montant", Vector3.new(0.9, H - 6.6, 0.35), at(x, 2.2 + (H - 6.6) / 2, k * 4.2), trim) end
		end
		-- elevator door (-X side)
		P(st, "PorteAscenseur", Vector3.new(0.9, 6, 4.2), at(-W / 2 + 0.4, 3, -5.4), "2a2838")
		P(st, "LinteauAscenseur", Vector3.new(1, 0.5, 4.8), at(-W / 2 + 0.4, 6.25, -5.4), trim)
		-- front: pillars, header beam, railing
		for _, sx in { -1, 1 } do P(st, "Pilier", Vector3.new(1.6, H - 1, 1.6), at(sx * (W / 2 - 0.3), (H - 1) / 2, -(D / 2 - 0.3)), trim) end
		P(st, "Poutre", Vector3.new(W, 1.6, 0.7), at(0, H - 2.6 + 0.8, -(D / 2 - 0.35)), trim)
		header(g, f, Vector3.new(W - 6, 1.3, 0.1), at(0, H - 1.8, -(D / 2 + 0.06)))
		if i > 1 then
			glass(g, "Garde-corps", Vector3.new(W - 3.2, 2.6, 0.2), at(0, 1.3, -(D / 2 - 0.2)))
			P(st, "MainCourante", Vector3.new(W - 3.2, 0.3, 0.5), at(0, 2.75, -(D / 2 - 0.2)), trim)
		else
			for _, sx in { -1, 1 } do P(st, "Muret", Vector3.new(9, 2.6, 0.5), at(sx * 10.5, 1.3, -(D / 2 - 0.3)), trim) end
		end
		for _, x in { -9, 0, 9 } do neon(st, "Plafonnier", Vector3.new(5, 0.2, 2.2), at(x, H - 1.25, 1), "fff3d6") end
		local lamp = Instance.new("PointLight"); lamp.Color = hex(f.light); lamp.Brightness = 1.2; lamp.Range = 24; lamp.Shadows = false
		lamp.Parent = st:FindFirstChild("NeonFond")
		-- theme decor (Blender voxel furniture)
		if f.key == "Cuisine" then
			placeVoxel(g, "Etage_Etagere", at(14.2, 0.1, -4.5), 1)
			placeVoxel(g, "Etage_Frigo", at(-13.4, 0.1, 1.4) * CFrame.Angles(0, math.rad(90), 0), 1)
		elseif f.key == "ChambreFroide" then
			for _, z in { -1.5, -5.5 } do placeVoxel(g, "Etage_Congelateur", at(14, 0.1, z), 1) end
			for _, p in { { 8, -6 }, { -9, -2 }, { -11, -5.5 } } do placeVoxel(g, "Etage_BlocGlace", at(p[1], 0.1, p[2]) * CFrame.Angles(0, math.rad(p[1] * 7), 0), 1) end
			for k = 0, 13 do P(st, "Stalactite", Vector3.new(0.4, 0.5 + (k % 3) * 0.35, 0.4), at(-14 + k * 2.15, H - 3.6 - (k % 3) * 0.17, -(D / 2 - 0.1)), "e8fbff") end
		elseif f.key == "LaboFusion" then
			placeVoxel(g, "Etage_Reacteur", at(12, 0.1, -5) * CFrame.Angles(0, math.rad(90), 0), 1)
			placeVoxel(g, "Etage_Tubes", at(-13.6, 0.1, 0), 1)
		elseif f.key == "SalleCendres" then
			placeVoxel(g, "Etage_Four", at(13.4, 0.1, -4), 1)
			for _, p in { { 7, -6.5, 1.2 }, { -8, -6, 1 }, { -11, -3, 0.85 } } do placeVoxel(g, "Etage_Cendres", at(p[1], 0.1, p[2]), p[3]) end
		elseif f.key == "Bunker" then
			for _, p in { { 11.2, -6.8, 0 }, { -11.8, -6.8, 180 } } do placeVoxel(g, "Etage_SacsSable", at(p[1], 0.1, p[2]) * CFrame.Angles(0, math.rad(p[3]), 0), 1) end
			for _, x in { -8, 8 } do placeVoxel(g, "Etage_Gyrophare", at(x, H - 2.25, -(D / 2 - 1.3)) * CFrame.Angles(math.pi, 0, 0), 1) end
			placeVoxel(g, "Etage_PorteBlindee", at(14.9, 0.1, -3), 1)
		end
	end
	-- cooking stations
	local xs = f.roof and M.ROOF_SLOTX or M.SLOTX
	local stations = Instance.new("Folder"); stations.Name = "Postes"; stations.Parent = g
	for s, x in xs do
		local kind = (kinds and kinds[s]) or ((s == 1) and "player" or "hire")
		if kind ~= "none" then M.station(stations, f, s, x, kind) end -- "none" = no station (display floors)
	end
	g.WorldPivot = CFrame.new()
	return g
end

-- ------------------------------------------------------------ roof cap of an unfinished tower
function M.roofCap()
	local W, D = M.W, M.D
	local g = Instance.new("Model"); g.Name = "ToitProvisoire"
	P(g, "Dalle", Vector3.new(W + 1, 1, D + 1), at(0, -0.5, 0), "cfcbd8")
	for _, sz in { -1, 1 } do P(g, "Parapet", Vector3.new(W + 1, 1, 0.5), at(0, 0.5, sz * (D / 2 + 0.25)), "a3a7b5") end
	for _, sx in { -1, 1 } do P(g, "Parapet", Vector3.new(0.5, 1, D + 1), at(sx * (W / 2 + 0.25), 0.5, 0), "a3a7b5") end
	placeVoxel(g, "Toit_Clim", at(8, 0, 4), 1)
	placeVoxel(g, "Toit_Antenne", at(-10, 0, 5), 1)
	g.WorldPivot = CFrame.new()
	return g
end

-- ------------------------------------------------------------ glass elevator shaft on the -X side, n floors high
function M.elevator(n, roof)
	local g = Instance.new("Model"); g.Name = "Ascenseur"
	local ex, ez = -(M.W / 2 + 3), -5.4
	local top = n * M.H + (roof and 4 or 1)
	for _, sx in { -1, 1 } do for _, sz in { -1, 1 } do P(g, "Poteau", Vector3.new(0.45, top, 0.45), at(ex + sx * 2.3, top / 2 - 1, ez + sz * 2.3), "2d2a40") end end
	for _, sz in { -1, 1 } do glass(g, "VitreCage", Vector3.new(4.6, top, 0.1), at(ex, top / 2 - 1, ez + sz * 2.3)) end
	glass(g, "VitreCage", Vector3.new(0.1, top, 4.6), at(ex - 2.3, top / 2 - 1, ez))
	P(g, "ToitCage", Vector3.new(5.2, 0.5, 5.2), at(ex, top - 0.75, ez), "2d2a40")
	local cab = Instance.new("Model"); cab.Name = "Cabine"; cab.Parent = g
	local floorP = P(cab, "Plancher", Vector3.new(4, 0.4, 4), at(ex, -0.2, ez), "ffb020")
	P(cab, "Plafond", Vector3.new(4, 0.4, 4), at(ex, 6.0, ez), "ffb020")
	for _, sx in { -1, 1 } do for _, sz in { -1, 1 } do P(cab, "Montant", Vector3.new(0.25, 6, 0.25), at(ex + sx * 1.85, 2.9, ez + sz * 1.85), "ffb020") end end
	local pr = Instance.new("ProximityPrompt"); pr.Name = "Ascenseur"; pr.ActionText = "Changer d'étage"; pr.ObjectText = "Ascenseur"; pr.MaxActivationDistance = 8; pr.RequiresLineOfSight = false
	pr.Parent = floorP
	g.WorldPivot = CFrame.new()
	return g
end

-- ------------------------------------------------------------ CSG: merge the static structure of a floor (keeps colours / Universal)
function M.mergeStructure(floorModel)
	local st = floorModel:FindFirstChild("Structure")
	if not st then return end
	local groups = {}
	for _, p in st:GetChildren() do
		if p:IsA("Part") and p.Shape == Enum.PartType.Block then
			local key = p.Material.Name .. tostring(p.Transparency)
			groups[key] = groups[key] or {}
			table.insert(groups[key], p)
		end
	end
	for key, parts in groups do
		if #parts > 1 then
			local first = table.remove(parts, 1)
			local lights = {}
			for _, p in { first, table.unpack(parts) } do for _, c in p:GetChildren() do table.insert(lights, c) end end
			local ok, res = pcall(function() return GS:UnionAsync(first, parts, { SplitApart = false, CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition }) end)
			if ok and res[1] then
				local u = res[1]; u.Name = "Structure_" .. first.Material.Name; u.Anchored = true; u.UsePartColor = false
				u.CastShadow = first.CastShadow; u.CanCollide = first.CanCollide
				u.Parent = st
				for _, c in lights do c.Parent = u end
				first:Destroy(); for _, p in parts do p:Destroy() end
			end
		end
	end
end

-- merge the opaque body of every microwave of a floor (the screen keeps its SurfaceGui, glass and neon stay apart)
function M.mergeMicrowaves(floorModel)
	for _, mw in floorModel:GetDescendants() do
		if mw:IsA("Model") and mw.Name == "MicroOndes" then
			local parts = {}
			for _, p in mw:GetChildren() do
				if p:IsA("Part") and p.Material == Enum.Material.Plastic and p.Transparency == 0 and p.Name ~= "Ecran" and p.Name ~= "Panneau" then table.insert(parts, p) end
			end
			if #parts > 1 then
				local first = table.remove(parts, 1)
				local ok, res = pcall(function() return GS:UnionAsync(first, parts, { SplitApart = false, CollisionFidelity = Enum.CollisionFidelity.Box }) end)
				if ok and res[1] then
					local u = res[1]; u.Name = "Corps"; u.Anchored = true; u.UsePartColor = false; u.Parent = mw
					first:Destroy(); for _, p in parts do p:Destroy() end
				end
			end
		end
	end
end

return M
