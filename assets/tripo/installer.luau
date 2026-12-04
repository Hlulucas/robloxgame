-- Run in Studio (Edit mode). Turns models imported from voxeliser.py (ServerStorage.ImportTripo.<name>) into game items:
-- one MeshPart per colour, Plastic + "Universal" studs, front on -Z, pivot in the middle (like every other item).
-- The item it replaces goes to ServerStorage.AnciensObjets_Collages (nothing is deleted).
local LISTE = { -- [imported model] = { item key, biggest side in studs, glow colour }
	Trone = { "6-5", 3, "b46eff" }, Marteau = { "6-4", 3, "19e6ff" }, Canette = { "2-5", 3.1, "ff5a5a" },
	Fourchette = { "4-5", 3.1, "ff5a5a" }, Couverts = { "1-5", 3, "ffd24a" }, PorteBonheur = { "3-4", 3, "7dff4d" },
	Cuisine = { "5-4", 3, "ffb420" }, Robot = { "5-2", 3, "5ad1ff" },
}
local import = game.ServerStorage.ImportTripo
local Objets = game.ReplicatedStorage.Shared.Objets
local arch = game.ServerStorage:FindFirstChild("AnciensObjets_Collages") or Instance.new("Folder")
arch.Name = "AnciensObjets_Collages"; arch.Parent = game.ServerStorage
local out = {}
for name, def in LISTE do
	local src = import:FindFirstChild(name)
	if not src then table.insert(out, name .. " ABSENT"); continue end
	local key, size, glow = def[1], def[2], def[3]
	local m = Instance.new("Model")
	local parts, biggest = {}, nil
	for _, d in src:GetDescendants() do if d:IsA("MeshPart") then table.insert(parts, d) end end
	local R = parts[1].CFrame.Rotation -- the import is turned towards the Studio camera
	for _, d in parts do
		local c = d:Clone(); c:ClearAllChildren()
		c.CFrame = R:Inverse() * d.CFrame
		c.Name = "Mesh"; c.Color = Color3.fromHex(d.Name:match("C_(%x+)") or "ffffff"); c.TextureID = ""
		c.Material = Enum.Material.Plastic; c.MaterialVariant = "Universal"
		c.Anchored = true; c.CanCollide = false; c.CanQuery = false; c.CanTouch = false; c.Parent = m
		if not biggest or c.Size.Magnitude > biggest.Size.Magnitude then biggest = c end
	end
	local _, s = m:GetBoundingBox()
	m:ScaleTo(size / math.max(s.X, s.Y, s.Z))
	local cf = m:GetBoundingBox()
	m.PrimaryPart = biggest
	biggest.PivotOffset = biggest.CFrame:ToObjectSpace(CFrame.new(cf.Position))
	m:PivotTo(CFrame.new(0, select(2, m:GetBoundingBox()).Y / 2, 0))
	local l = Instance.new("PointLight"); l.Color = Color3.fromHex(glow); l.Range = 6; l.Brightness = 1; l.Shadows = false; l.Parent = biggest
	m.Name = key
	local old = Objets:FindFirstChild(key)
	if old then
		for k, v in old:GetAttributes() do m:SetAttribute(k, v) end
		for _, t in old:GetTags() do m:AddTag(t) end
		if arch:FindFirstChild(key) then old:Destroy() else old.Parent = arch end
	end
	m:SetAttribute("Tripo", true)
	m.Parent = Objets
	table.insert(out, name .. " -> " .. key .. " size " .. tostring(select(2, m:GetBoundingBox())) .. " parts " .. #parts)
end
return table.concat(out, "\n")
