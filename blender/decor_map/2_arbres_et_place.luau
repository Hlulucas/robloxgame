-- Run in Studio (Edit mode), in the order of the numbers.
local I = workspace.MicrowaveIsland
local lib = game.ServerStorage.DecorStud
local arch = game.ServerStorage:FindFirstChild("AncienDecorMap") or Instance.new("Folder"); arch.Name = "AncienDecorMap"; arch.Parent = game.ServerStorage
for _, m in lib:GetChildren() do for _, p in m:GetChildren() do if p:IsA("MeshPart") then pcall(function() p.CollisionFidelity = Enum.CollisionFidelity.Box end) end end end

-- 1) note where the old scenery stood, then archive it
local spots = {}
local KEEP = { Jardiniere = true, Terreau = true }
local function take(folder, test)
	for _, c in folder:GetChildren() do
		if test(c) and c:IsA("Model") then
			local cf, s = c:GetBoundingBox()
			table.insert(spots, { n = c.Name, x = cf.X, z = cf.Z, y = cf.Y - s.Y / 2 })
			c.Parent = arch
		end
	end
end
take(I["10_DecorIle"], function(c) return not KEEP[c.Name] end)
take(I["07_PlageDecor"], function(c) return c.Name:match("^Palmier") ~= nil end)

-- 2) helpers
local rng = Random.new(11)
local bases = {}
for _, b in I["05_Bases"]:GetChildren() do local s = b:FindFirstChild("Sol"); if s then table.insert(bases, s) end end
local function baseDist(x, z)
	local best = 1e9
	for _, s in bases do
		local p = s.CFrame:PointToObjectSpace(Vector3.new(x, s.Position.Y, z))
		local dx, dz = math.max(math.abs(p.X) - s.Size.X / 2 - 1, 0), math.max(math.abs(p.Z) - s.Size.Z / 2 - 1, 0)
		best = math.min(best, math.sqrt(dx * dx + dz * dz))
	end
	return best
end
local TINTS = {
	{ "3fc24d", "7be65a", "249a4e" }, { "57cf46", "97ee5c", "32a63f" }, { "2fb98c", "66e0b2", "1d8668" }, { "a2d43c", "cdef63", "6fa52b" }, { "ffab3d", "ffd56e", "ea7d24" },
}
local dest = I["10_DecorIle"]
local function put(name, x, y, z, scale, tint, yaw)
	local m = lib[name]:Clone()
	m:ScaleTo(scale)
	if tint then for _, p in m:GetChildren() do for i = 1, 3 do if p.Name == TINTS[1][i] then p.Color = Color3.fromHex(TINTS[tint][i]) end end end end
	m:PivotTo(CFrame.new(x, y, z) * CFrame.Angles(0, yaw or rng:NextNumber(0, 6.28), 0))
	m.Parent = dest
	return m
end
-- 3) popcorn trees go to the clear trees closest to the plaza, where everybody sees them
local clairs = {}
for _, s in spots do if s.n == "Arbre_Clair" then table.insert(clairs, s) end end
table.sort(clairs, function(a, b) return a.x ^ 2 + a.z ^ 2 < b.x ^ 2 + b.z ^ 2 end)
for i, s in clairs do s.pop = i <= 9 end
local count = {}
for _, s in spots do
	local n = s.n
	local name, r, sc, tint
	if n:match("^Arbre") then
		if n == "Arbre_Rose" then name, r, sc = "cerisier", 10, rng:NextNumber(0.85, 1.05)
		elseif s.pop then name, r, sc = "arbre_popcorn", 7.5, rng:NextNumber(0.85, 1)
		else
			name = rng:NextNumber() < 0.58 and "arbre_boule" or "arbre_etages"; r = 8; sc = rng:NextNumber(0.82, 1.08)
			local q = rng:NextNumber(); tint = q < 0.34 and 1 or q < 0.6 and 2 or q < 0.75 and 3 or q < 0.9 and 4 or 5
		end
		sc = math.clamp((baseDist(s.x, s.z) + 1.2) / r, 0.6, sc)
	elseif n:match("^Palmier") then name, sc, tint = "palmier", rng:NextNumber(0.85, 1.1), rng:NextNumber() < 0.5 and 1 or 2
	elseif n:match("^Buisson") then name, sc, tint = (rng:NextNumber() < 0.55) and "buisson" or "fleurs", 1, nil; sc = name == "buisson" and rng:NextNumber(0.6, 0.75) or rng:NextNumber(0.9, 1.1)
	elseif n == "Lampadaire" then name, sc = "lampadaire", 1 end
	if name then
		local m = put(name, s.x, s.y, s.z, sc, tint, name == "lampadaire" and math.atan2(s.x, s.z) or nil)
		count[name] = (count[name] or 0) + 1
		if name == "lampadaire" then
			local l = Instance.new("PointLight"); l.Color = Color3.fromHex("ffd88a"); l.Range = 16; l.Brightness = 0.8; l.Shadows = false; l.Parent = m:FindFirstChild("ffe14b") or m.PrimaryPart
		end
	end
end
-- 4) sun plaza and the four arches
local mo = lib.mosaique:Clone(); mo:PivotTo(CFrame.new(0, 4.51, 0)); mo.Name = "MosaiqueSoleil"; for _, p in mo:GetChildren() do p.CastShadow = false end; mo.Parent = I["04_PlaceEtChemins"]
for i = 0, 3 do
	local d = Vector3.new(math.sin(i * math.pi / 2), 0, math.cos(i * math.pi / 2))
	local a = lib.arche:Clone(); a.Name = "Arche"; a:PivotTo(CFrame.lookAt(d * 55 + Vector3.new(0, 4.1, 0), d * 80 + Vector3.new(0, 4.1, 0))); a.Parent = dest
end
local o = {}; for k, v in count do table.insert(o, k .. " x" .. v) end
return #spots .. " anciens decors archives | " .. table.concat(o, ", ")
