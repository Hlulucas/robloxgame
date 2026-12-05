-- Run in Studio (Edit mode), in the order of the numbers.
local F = workspace.MicrowaveIsland["13_Flottants"]
local out = {}
for i = 1, 4 do
	local m = F["Montgolfiere" .. i]
	local a = math.rad(i * 90 + 20)
	m:PivotTo(CFrame.new(174 * math.sin(a), 84 + (i % 2) * 14, 174 * math.cos(a)) * CFrame.Angles(0, i, 0))
	m:SetAttribute("Orbite", 0.011) -- same speed and same ring: they never meet
end
for i = 1, 10 do
	local m = F["Nuage" .. i]
	local p = m:GetPivot()
	m:PivotTo(p + Vector3.new(0, math.max(0, 142 + (i % 4) * 9 - p.Position.Y), 0))
end
-- closest distance between the balloon ring and every floating island (radius + half width)
for i = 1, 5 do
	local cf, s = F["Ile" .. i]:GetBoundingBox()
	table.insert(out, string.format("ile %d : bord a %.0f studs du centre", i, (cf.Position * Vector3.new(1, 0, 1)).Magnitude - math.max(s.X, s.Z) / 2))
end
-- nothing of mine left over, old scenery archived
table.insert(out, "ImportDecor " .. tostring(game.ServerStorage:FindFirstChild("ImportDecor") ~= nil) .. ", archives " .. #game.ServerStorage.AncienDecorMap:GetChildren())
return table.concat(out, "\n")
