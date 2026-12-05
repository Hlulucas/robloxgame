-- Run in Studio (Edit mode) after inserting the two "Stud Items" models in ServerStorage.ImportTripo.
-- Every mesh is named O<key>_C_<hex>: one item per key, one MeshPart per colour, Plastic + "Universal" studs,
-- front on -Z, pivot in the middle. The colour ffe14b glows (Neon). The old items go to ServerStorage.AnciensObjets_Metal.
local import = game.ServerStorage.ImportTripo
local Objets = game.ReplicatedStorage.Shared.Objets
local arch = game.ServerStorage:FindFirstChild("AnciensObjets_Metal") or Instance.new("Folder")
arch.Name = "AnciensObjets_Metal"; arch.Parent = game.ServerStorage
local groups = {}
for _, d in import:GetDescendants() do
	local key = d:IsA("MeshPart") and d.Name:match("^O(%d%-%d)_C_")
	if key then groups[key] = groups[key] or {}; table.insert(groups[key], d) end
end
local out, n = {}, 0
for key, parts in groups do
	local m = Instance.new("Model")
	local R = parts[1].CFrame.Rotation
	local biggest
	for _, d in parts do
		local hex = d.Name:match("_C_(%x+)")
		local c = d:Clone(); c:ClearAllChildren()
		c.CFrame = R:Inverse() * d.CFrame
		c.Name = "Mesh"; c.Color = Color3.fromHex(hex); c.TextureID = ""
		if hex == "ffe14b" then c.Material = Enum.Material.Neon; c.MaterialVariant = ""
		else c.Material = Enum.Material.Plastic; c.MaterialVariant = "Universal" end
		c.Anchored = true; c.CanCollide = false; c.CanQuery = false; c.CanTouch = false; c.Parent = m
		if not biggest or c.Size.Magnitude > biggest.Size.Magnitude then biggest = c end
	end
	local _, s = m:GetBoundingBox()
	m:ScaleTo(2.9 / math.max(s.X, s.Y, s.Z))
	local cf = m:GetBoundingBox()
	m.PrimaryPart = biggest
	biggest.PivotOffset = biggest.CFrame:ToObjectSpace(CFrame.new(cf.Position))
	m:PivotTo(CFrame.new(0, select(2, m:GetBoundingBox()).Y / 2, 0))
	m.Name = key
	local old = Objets:FindFirstChild(key)
	if old then
		for k, v in old:GetAttributes() do m:SetAttribute(k, v) end
		for _, t in old:GetTags() do m:AddTag(t) end
		if arch:FindFirstChild(key) then old:Destroy() else old.Parent = arch end
	end
	m:SetAttribute("Blender", true)
	m.Parent = Objets
	n += 1
	table.insert(out, key .. ":" .. #parts)
end
table.sort(out)
return n .. " objets installes (" .. table.concat(out, " ") .. "), total " .. #Objets:GetChildren()
