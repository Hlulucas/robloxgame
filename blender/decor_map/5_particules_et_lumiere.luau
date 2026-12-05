-- Run in Studio (Edit mode), in the order of the numbers.
local CS = game:GetService("CollectionService")
local I = workspace.MicrowaveIsland
local F = I["13_Flottants"]
local ns = function(...) local k, a = {}, { ... }; for i = 1, #a, 2 do table.insert(k, NumberSequenceKeypoint.new(a[i], a[i + 1])) end; return NumberSequence.new(k) end
-- 1) a face on both sides of the giant microwave
local mg = F.MicroGeant
if not mg:GetAttribute("Double") then
	local cf = mg:GetBoundingBox()
	local axis = CFrame.new(mg:GetPivot().Position)
	for _, p in mg:GetChildren() do
		if p:IsA("BasePart") and not ({ ff4f64 = 1, ["3a3a46"] = 1, ffc81e = 1 })[p.Name] then
			local c = p:Clone(); c.CFrame = axis * CFrame.Angles(0, math.pi, 0) * axis:Inverse() * p.CFrame; c.Name = p.Name .. "b"; c.Parent = mg
		end
	end
	mg:SetAttribute("Double", true)
end
-- 2) floating islands a bit further out, so they never touch the palms
for i = 1, 5 do
	local m = F["Ile" .. i]
	if not m:GetAttribute("Loin") then
		local p = m:GetPivot(); local d = (p.Position * Vector3.new(1, 0, 1)).Unit
		m:PivotTo(p + d * 34 + Vector3.new(0, 4, 0)); m:SetAttribute("Loin", true)
	end
end
-- 3) light particles
local function emit(part, name, props, dist)
	local o = part:FindFirstChild(name); if o then o:Destroy() end
	local e = Instance.new("ParticleEmitter"); e.Name = name
	for k, v in props do e[k] = v end
	if dist then e:SetAttribute("Dist", dist) end
	e.Parent = part; CS:AddTag(e, "VfxAmbiance")
	return e
end
local n = 0
for _, m in I["10_DecorIle"]:GetChildren() do
	if m.Name == "cerisier" then
		emit(m:FindFirstChild("ff9fd2") or m.PrimaryPart, "Petales", { Texture = "rbxassetid://132737843230665", Color = ColorSequence.new(Color3.fromHex("ffc2e3"), Color3.fromHex("ff9fd2")), Size = ns(0, 0.45, 1, 0.4),
			Transparency = ns(0, 0, 0.8, 0.1, 1, 1), Lifetime = NumberRange.new(5, 7), Rate = 2.2, Speed = NumberRange.new(0.6, 1.4), EmissionDirection = Enum.NormalId.Bottom, SpreadAngle = Vector2.new(30, 30),
			Acceleration = Vector3.new(0.5, -0.7, 0.3), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-120, 120), LightInfluence = 0.6, LightEmission = 0.1 }); n += 1
	elseif m.Name == "arbre_popcorn" then
		emit(m:FindFirstChild("ffefc4") or m.PrimaryPart, "Popcorn", { Texture = "rbxassetid://120274002474017", Size = ns(0, 0.5, 0.1, 1.1, 1, 1), Transparency = ns(0, 0, 0.9, 0, 1, 1), Lifetime = NumberRange.new(1.5, 2.1),
			Rate = 1.6, Speed = NumberRange.new(10, 16), EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(42, 42), Acceleration = Vector3.new(0, -26, 0), Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-220, 220), LightInfluence = 0.5, LightEmission = 0.15 }); n += 1
	end
end
-- magic dust rising over the plaza + a soft column of light between the fountain and the microwave
local old = I["10_DecorIle"]:FindFirstChild("AmbianceCentre"); if old then old:Destroy() end
local a = Instance.new("Part"); a.Name = "AmbianceCentre"; a.Anchored = true; a.CanCollide = false; a.CanQuery = false; a.CanTouch = false; a.CastShadow = false; a.Transparency = 1
a.Size = Vector3.new(84, 1, 84); a.Position = Vector3.new(0, 6, 0); a.Parent = I["10_DecorIle"]
emit(a, "Poussiere", { Texture = "rbxassetid://10598374841", Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromHex("ffe27a")), ColorSequenceKeypoint.new(0.5, Color3.fromHex("ff9fd2")), ColorSequenceKeypoint.new(1, Color3.fromHex("8fe3ff")) }),
	Size = ns(0, 0, 0.3, 0.75, 1, 0), Lifetime = NumberRange.new(4, 7), Rate = 9, Speed = NumberRange.new(1.5, 3.5), EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(12, 12), RotSpeed = NumberRange.new(-40, 40), LightEmission = 0.8, LightInfluence = 0 }, 220)
local f0, f1 = Instance.new("Attachment"), Instance.new("Attachment"); f0.Parent = a; f1.Parent = a; f0.WorldPosition = Vector3.new(0, 18.4, 0); f1.WorldPosition = Vector3.new(0, 27, 0)
local b = Instance.new("Beam"); b.Name = "Rayon"; b.Attachment0 = f0; b.Attachment1 = f1; b.Texture = "rbxassetid://12130244331"; b.FaceCamera = true; b.Width0 = 3; b.Width1 = 13; b.LightEmission = 0.9; b.LightInfluence = 0
b.Color = ColorSequence.new(Color3.fromHex("8fe3ff"), Color3.fromHex("ffe27a")); b.Transparency = ns(0, 0.45, 1, 0.8); b.Brightness = 1; b.Parent = a
-- 4) light: less haze, deeper colours, warmer sun (old values kept as attributes on Lighting)
local L = game.Lighting
local at, cc, bl, df, sr = L:FindFirstChildOfClass("Atmosphere"), L:FindFirstChildOfClass("ColorCorrectionEffect"), L:FindFirstChildOfClass("BloomEffect"), L:FindFirstChildOfClass("DepthOfFieldEffect"), L:FindFirstChildOfClass("SunRaysEffect")
if not L:GetAttribute("AncienneLumiere") then
	L:SetAttribute("AncienneLumiere", string.format("clock %.2f bright %.2f amb %s out %s exp %.2f | atm %.3f %s %s haze %.2f | cc c%.2f s%.2f %s | bloom %.2f %d %.1f | dof %.2f | rays %.3f", L.ClockTime, L.Brightness, L.Ambient:ToHex(), L.OutdoorAmbient:ToHex(), L.ExposureCompensation,
		at.Density, at.Color:ToHex(), at.Decay:ToHex(), at.Haze, cc.Contrast, cc.Saturation, cc.TintColor:ToHex(), bl.Intensity, bl.Size, bl.Threshold, df.FarIntensity, sr.Intensity))
end
at.Density = 0.24; at.Color = Color3.fromHex("d9ecff"); at.Decay = Color3.fromHex("ffd9b0"); at.Haze = 0.6; at.Glare = 0.15
cc.Contrast = 0.14; cc.Saturation = 0.2; cc.TintColor = Color3.fromHex("fff6ea")
L.ClockTime = 15.1; L.Brightness = 2.6; L.ExposureCompensation = -0.12
bl.Intensity = 0.35; bl.Size = 24; bl.Threshold = 1.9; df.FarIntensity = 0.04; sr.Intensity = 0.05
return n .. " arbres animes"
