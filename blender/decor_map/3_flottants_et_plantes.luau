-- Run in Studio (Edit mode), in the order of the numbers.
local I = workspace.MicrowaveIsland
local lib = game.ServerStorage.DecorStud
local Objets = game.ReplicatedStorage.Shared.Objets
local rng = Random.new(23)
local function folder(name) local f = I:FindFirstChild(name); if f then f:Destroy() end; f = Instance.new("Folder"); f.Name = name; f.Parent = I; return f end
local F = folder("13_Flottants")
local V = { "3fc24d", "7be65a", "249a4e" }
local out = {}
local function noShadow(m) for _, p in m:GetDescendants() do if p:IsA("BasePart") then p.CastShadow = false end end end
local function setup(m, at, amp, vit, tour, orbite)
	m:SetAttribute("Amp", amp); m:SetAttribute("Vit", vit); m:SetAttribute("Tour", tour or 0); m:SetAttribute("Orbite", orbite or 0)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	noShadow(m); m.Parent = F
end
local function P(r, deg, y) return Vector3.new(r * math.sin(math.rad(deg)), y, r * math.cos(math.rad(deg))) end

-- 1) the giant microwave above the fountain
local mg = lib.micro_geant:Clone(); mg.Name = "MicroGeant"; mg:PivotTo(CFrame.new(0, 25, 0)); setup(mg, nil, 1.1, 0.9, 0.22, 0)

-- 2) floating islands: trees, a waterfall and a giant rare item on top
for i, d in { { 190, 30, 56, "a", "6-5" }, { 205, 98, 74, "b", "6-3" }, { 188, 158, 50, "a", "5-5" }, { 212, 218, 78, "a", "6-4" }, { 196, 318, 62, "b", "3-5" } } do
	local big = d[4] == "a"
	local g = Instance.new("Model"); g.Name = "Ile" .. i
	local isl = lib["ile_" .. d[4]]:Clone()
	local top = select(2, isl:GetBoundingBox()).Y
	for _, p in isl:GetChildren() do p.Parent = g end
	local R = big and 14 or 9
	for k, t in (big and { "arbre_boule", "cerisier", "arbre_popcorn" } or { "cerisier", "arbre_etages" }) do
		local a = k * 6.283 / (big and 3 or 2) + i
		local tr = lib[t]:Clone(); tr:ScaleTo(big and 0.62 or 0.5); tr:PivotTo(CFrame.new(math.cos(a) * R * 0.8, top - 0.6, math.sin(a) * R * 0.8) * CFrame.Angles(0, a * 3, 0))
		for _, p in tr:GetChildren() do p.Parent = g end
	end
	local it = Objets[d[5]]:Clone(); local _, s = it:GetBoundingBox(); it:ScaleTo(it:GetScale() * (big and 13 or 10) / math.max(s.X, s.Y, s.Z))
	it:PivotTo(CFrame.new(0, top - 0.4 + select(2, it:GetBoundingBox()).Y / 2, 0))
	for _, p in it:GetDescendants() do if p:IsA("BasePart") then p.Parent = g elseif p:IsA("Light") then p:Destroy() end end
	-- waterfall
	local anchor = g:FindFirstChildWhichIsA("BasePart")
	local rim = big and 17 or 12.5
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Name = "CascadeHaut"; a1.Name = "CascadeBas"; a0.Parent = anchor; a1.Parent = anchor
	a0.WorldPosition = Vector3.new(0, top - 0.4, rim); a1.WorldPosition = Vector3.new(0, top - (big and 34 or 26), rim + 3)
	local b = Instance.new("Beam"); b.Attachment0 = a0; b.Attachment1 = a1; b.Texture = "rbxassetid://12781828706"; b.TextureMode = Enum.TextureMode.Wrap; b.TextureLength = 14; b.TextureSpeed = 1.1
	b.Width0 = 4.5; b.Width1 = 6.5; b.Color = ColorSequence.new(Color3.fromHex("bff3ff"), Color3.fromHex("ffffff")); b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.7, 0.35), NumberSequenceKeypoint.new(1, 1) })
	b.FaceCamera = true; b.LightEmission = 0.4; b.LightInfluence = 0.3; b.Segments = 8; b.Parent = anchor
	g.WorldPivot = CFrame.new(0, top / 2, 0)
	g:PivotTo(CFrame.new(P(d[1], d[2], d[3])) * CFrame.Angles(0, rng:NextNumber(0, 6), 0))
	setup(g, nil, 1.8, 0.45 + i * 0.05, 0.03 * (i % 2 == 0 and 1 or -1), 0)
end
-- 3) hot-air balloons drifting around the island
local BAL = { { "e8222a" }, { "2f7bff" }, { "9b30e0" }, { "ff8a1e" } }
for i, d in { { 232, 12, 52 }, { 250, 125, 70 }, { 228, 195, 46 }, { 246, 285, 66 } } do
	local m = lib.montgolfiere:Clone(); m.Name = "Montgolfiere" .. i
	for _, p in m:GetChildren() do if p.Name == "e8222a" then p.Color = Color3.fromHex(BAL[i][1]) end end
	m:ScaleTo(0.95); m:PivotTo(CFrame.new(P(d[1], d[2], d[3]))); setup(m, nil, 2.4, 0.5 + i * 0.07, 0.08, 0.008 + i * 0.002)
end
-- 4) clouds
for i = 1, 10 do
	local m = lib.nuage:Clone(); m.Name = "Nuage" .. i; m:ScaleTo(rng:NextNumber(0.6, 1.15))
	for _, p in m:GetChildren() do p.Transparency = 0.08 end
	m:PivotTo(CFrame.new(P(rng:NextNumber(190, 330), i * 36 + rng:NextNumber(-9, 9), rng:NextNumber(88, 128))) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0))
	setup(m, nil, 1.2, 0.3, 0, 0.004 + rng:NextNumber(0, 0.004))
end
-- 5) small plants on real grass only
local dest = I["10_DecorIle"]
local old = dest:FindFirstChild("Vegetation"); if old then old:Destroy() end
local veg = Instance.new("Folder"); veg.Name = "Vegetation"
local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include
rp.FilterDescendantsInstances = { I["01_Ile"], I["02_Plage"], I["04_PlaceEtChemins"], I["05_Bases"], I["06_Centre"], I["11_TourDemo"], I["12_AreneMega"] }
local function grass(x, z, r)
	local y
	for _, o in { { 0, 0 }, { r, 0 }, { -r, 0 }, { 0, r }, { 0, -r } } do
		local h = workspace:Raycast(Vector3.new(x + o[1], 60, z + o[2]), Vector3.new(0, -80, 0), rp)
		if not h or h.Instance.Name ~= "Herbe" then return nil end
		y = y or h.Position.Y
	end
	return y
end
local n = { herbe = 0, fleurs = 0, champignon = 0 }
for _, d in { { "herbe", 120, 1.2, 0.9, 1.7 }, { "fleurs", 34, 2.6, 0.75, 1.1 }, { "champignon", 13, 5, 0.5, 1.15 } } do
	local tries = 0
	while n[d[1]] < d[2] and tries < d[2] * 12 do
		tries += 1
		local r, a = math.sqrt(rng:NextNumber()) * 150, rng:NextNumber(0, 6.283)
		local x, z = r * math.cos(a), r * math.sin(a)
		local y = grass(x, z, d[3])
		if y then
			local m = lib[d[1]]:Clone(); m:ScaleTo(rng:NextNumber(d[4], d[5])); m:PivotTo(CFrame.new(x, y - 0.05, z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0))
			if d[1] ~= "champignon" then noShadow(m) end
			m.Parent = veg; n[d[1]] += 1
		end
		if tries % 40 == 0 then task.wait() end
	end
end
veg.Parent = dest
return string.format("flottants %d | herbe %d fleurs %d champignons %d", #F:GetChildren(), n.herbe, n.fleurs, n.champignon)
