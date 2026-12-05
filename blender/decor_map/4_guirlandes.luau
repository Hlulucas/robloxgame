-- Run in Studio (Edit mode), in the order of the numbers.
-- string lights all around the plaza ring, from lamp post to lamp post
local I = workspace.MicrowaveIsland
local dest = I["10_DecorIle"]
local old = dest:FindFirstChild("Guirlandes"); if old then old:Destroy() end
local G = Instance.new("Folder"); G.Name = "Guirlandes"
local lamps = {}
for _, m in dest:GetChildren() do if m.Name == "lampadaire" then local p = m:GetPivot().Position; table.insert(lamps, { p = p + Vector3.new(0, 11.6, 0), a = math.atan2(p.X, p.Z), r = (p * Vector3.new(1, 0, 1)).Magnitude }) end end
table.sort(lamps, function(a, b) return a.a < b.a end)
local COL = { "ff5a6e", "ffe14b", "5dff8a", "36d1ff", "ff9fd2" }
local bulbs, segs, rs = 0, 0, {}
for i, l in lamps do table.insert(rs, string.format("%.0f@%.0f", l.r, math.deg(l.a))) end
for i, l in lamps do
	local q = lamps[i % #lamps + 1]
	local len = (q.p - l.p).Magnitude
	if len < 70 then
		local sag = math.min(len * 0.14, 4.2)
		local h = Instance.new("Part"); h.Name = "Fil"; h.Anchored = true; h.CanCollide = false; h.CanQuery = false; h.CanTouch = false; h.CastShadow = false; h.Transparency = 1; h.Size = Vector3.new(0.2, 0.2, 0.2); h.Position = l.p; h.Parent = G
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment"); a0.Parent = h; a1.Parent = h
		local dir = (q.p - l.p).Unit
		a0.WorldCFrame = CFrame.fromMatrix(l.p, Vector3.new(0, -1, 0), dir); a1.WorldCFrame = CFrame.fromMatrix(q.p, Vector3.new(0, 1, 0), dir)
		local b = Instance.new("Beam"); b.Attachment0 = a0; b.Attachment1 = a1; b.CurveSize0 = sag; b.CurveSize1 = sag; b.Width0 = 0.14; b.Width1 = 0.14; b.FaceCamera = true; b.Segments = 12
		b.Color = ColorSequence.new(Color3.fromHex("2a2340")); b.LightInfluence = 1; b.Parent = h
		local c0, c1 = l.p - Vector3.new(0, sag, 0), q.p - Vector3.new(0, sag, 0)
		local n = math.max(3, math.floor(len / 4.2))
		for k = 1, n - 1 do
			local t = k / n; local u = 1 - t
			local pos = l.p * u ^ 3 + c0 * 3 * u * u * t + c1 * 3 * u * t * t + q.p * t ^ 3
			local s = Instance.new("Part"); s.Name = "Ampoule"; s.Shape = Enum.PartType.Block; s.Anchored = true; s.CanCollide = false; s.CanQuery = false; s.CanTouch = false; s.CastShadow = false
			s.Material = Enum.Material.Neon; s.Color = Color3.fromHex(COL[bulbs % #COL + 1]); s.Size = Vector3.new(0.6, 0.75, 0.6); s.Position = pos - Vector3.new(0, 0.45, 0); s.Parent = G
			bulbs += 1
		end
		segs += 1
	end
end
G.Parent = dest
return segs .. " guirlandes, " .. bulbs .. " ampoules | lampes " .. table.concat(rs, " ")
