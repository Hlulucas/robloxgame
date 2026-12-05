-- Run in Studio (Edit mode), in the order of the numbers.
local F = workspace.MicrowaveIsland["13_Flottants"]
local mg = F.MicroGeant
for _, p in mg:GetChildren() do if p.Name:match("b$") and #p.Name == 7 then p:Destroy() end end
local body = mg:FindFirstChild("ff4f64")
local axis = CFrame.new(body.Position.X, 0, body.Position.Z)
for _, p in mg:GetChildren() do
	if p:IsA("BasePart") and not ({ ff4f64 = 1, ["3a3a46"] = 1, ffc81e = 1 })[p.Name] then
		local c = p:Clone(); c.CFrame = axis * CFrame.Angles(0, math.pi, 0) * axis:Inverse() * p.CFrame; c.Name = p.Name .. "b"; c.Parent = mg
	end
end
-- turns around the middle of its body, exactly above the fountain
local y = mg:GetPivot().Y
mg.PrimaryPart = body
body.PivotOffset = body.CFrame:ToObjectSpace(CFrame.new(body.Position.X, y, body.Position.Z))
mg:PivotTo(CFrame.new(0, y, 0))
local at = game.Lighting:FindFirstChildOfClass("Atmosphere")
at.Density = 0.3; at.Color = Color3.fromHex("c4e9ff"); at.Decay = Color3.fromHex("8fd0ff"); at.Haze = 0.9; at.Glare = 0
return "ok"
