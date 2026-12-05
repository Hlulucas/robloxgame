-- Run in Studio (Edit mode), in the order of the numbers.
-- imported meshes D_<name>_C_<hex> -> clean templates in ServerStorage.DecorStud (pivot on the ground, front on -Z)
local import = game.ServerStorage.ImportDecor
local old = game.ServerStorage:FindFirstChild("DecorStud"); if old then old:Destroy() end
local lib = Instance.new("Folder"); lib.Name = "DecorStud"; lib.Parent = game.ServerStorage
local NEON = { ffe14b = true, ["19e6ff"] = true }
local groups = {}
for _, d in import:GetDescendants() do
	if d:IsA("MeshPart") then
		local k = d.Name:match("^D_(.+)_C_%x+$")
		if k then groups[k] = groups[k] or {}; table.insert(groups[k], d) end
	end
end
local out = {}
for k, parts in groups do
	local m = Instance.new("Model"); m.Name = k
	local R, biggest = parts[1].CFrame.Rotation, nil
	for _, d in parts do
		local hex = d.Name:match("_C_(%x+)$")
		local c = d:Clone(); c:ClearAllChildren()
		c.CFrame = R:Inverse() * d.CFrame
		c.Name = hex; c.Color = Color3.fromHex(hex); c.TextureID = ""
		if NEON[hex] then c.Material = Enum.Material.Neon; c.MaterialVariant = "" else c.Material = Enum.Material.Plastic; c.MaterialVariant = "Universal" end
		c.Anchored = true; c.CanCollide = false; c.CanQuery = false; c.CanTouch = false; c.CastShadow = true
		c.Parent = m
		if not biggest or c.Size.Magnitude > biggest.Size.Magnitude then biggest = c end
	end
	local cf, s = m:GetBoundingBox()
	m.PrimaryPart = biggest
	biggest.PivotOffset = biggest.CFrame:ToObjectSpace(CFrame.new(cf.Position - Vector3.new(0, s.Y / 2, 0)))
	m:PivotTo(CFrame.new())
	m.Parent = lib
	table.insert(out, string.format("%s %d pieces %.0fx%.0fx%.0f", k, #parts, s.X, s.Y, s.Z))
end
import:Destroy()
table.sort(out)
return table.concat(out, "\n")
