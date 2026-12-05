-- Mythique: the server-wide show of a Mythique pull, played by every client (Remotes.Mythique).
--  * a banner for everyone (avatar headshot, rainbow "MYTHIQUE", "<name> a sorti <item> !") + a chat system message
--  * at the centre of the map, around the giant avatar built by the server (MythiqueService): lightning strike from
--    the sky, shockwave rings on the ground, a pillar of light, orbiting halos, rising stars, a glow aura, confetti,
--    a rainbow name plate, the item spinning above the giant's head, a pink colour flash; it all dissolves into light
--  * Cinematic(ev): the puller's camera flies around the giant (called by the Ecran reveal), with letterbox bars
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local TextChatService = game:GetService("TextChatService")

local UI = require(RS:WaitForChild("StudUI"))
local Motion = require(RS:WaitForChild("StudMotion"))
local Shared = RS:WaitForChild("Shared")
local C = require(Shared:WaitForChild("TowerConfig"))
local T = require(Shared:WaitForChild("TirageConfig"))
local FxKit = require(Shared:WaitForChild("FxKit"))
local Wow = require(script.Parent:WaitForChild("Wow"))
local Fx = require(script.Parent.Fx)

local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")

local Mythique = {}

local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local PINK = T.Glow[5]
local rainbows = {}
local mineSignal = Instance.new("BindableEvent")
local lastMine = nil

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in props do o[k] = v end
	if parent then o.Parent = parent end
	return o
end
local function corner(o, px) return new("UICorner", { CornerRadius = UDim.new(0, px) }, o) end
local function stroke(o, color, th) return new("UIStroke", { Color = color, Thickness = th, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o) end
local function rainbow(parent, rot)
	local g = new("UIGradient", { Color = T.Rainbow, Rotation = rot or 0 }, parent)
	table.insert(rainbows, g)
	return g
end
local function esc(s) return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")) end

RunService.RenderStepped:Connect(function()
	local off = (os.clock() * 0.55) % 2 - 1
	for i = #rainbows, 1, -1 do
		local g = rainbows[i]
		if g.Parent then g.Offset = Vector2.new(off, 0) else table.remove(rainbows, i) end
	end
end)

local function itemName(info)
	local it = info.Key and C.ItemByKey[info.Key]
	return it and it.Name or "un objet"
end

-- ------------------------------------------------------------------ banner + chat (everyone)
local function banner(info)
	local old = pg:FindFirstChild("AnnonceMythique")
	if old then old:Destroy() end
	local g = new("ScreenGui", { Name = "AnnonceMythique", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 60,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, pg)
	local root = new("Frame", { Name = "Banniere", BackgroundColor3 = Color3.fromRGB(16, 8, 26), BackgroundTransparency = 0.06,
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -200), Size = UDim2.fromOffset(640, 132) }, g)
	corner(root, 24)
	rainbow(stroke(root, WHITE, 5), 0)
	new("UIScale", { Scale = math.max(0.7, Motion.ScreenScale()) }, root)
	UI.StudsFlat(root, 1, 0.92)
	local sun = UI.Sunburst(root, 220, { Position = UDim2.fromOffset(66, 66), Transparency = 0.2, ZIndex = 2 })
	sun.ImageColor3 = PINK
	Motion.Spin(sun, 40)
	local av = new("ImageLabel", { Name = "Avatar", BackgroundColor3 = Color3.fromRGB(60, 24, 70), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(66, 66), Size = UDim2.fromOffset(104, 104), ZIndex = 3 }, root)
	corner(av, 52)
	rainbow(stroke(av, WHITE, 4), 45)
	task.spawn(function()
		local ok, url = pcall(Players.GetUserThumbnailAsync, Players, info.UserId or 1, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
		if ok and url then av.Image = url end
	end)
	local titre = UI.ShadowText(root, "★ MYTHIQUE ★", { Name = "Titre", Size = UDim2.fromOffset(480, 54), Position = UDim2.fromOffset(384, 38),
		Max = 48, Gradient = T.Rainbow, Stroke = Color3.fromRGB(50, 0, 30), Thickness = 4, ZIndex = 5 })
	local tg = titre:FindFirstChildOfClass("UIGradient")
	if tg then tg.Rotation = 0; table.insert(rainbows, tg) end
	UI.Text(root, esc(info.Name or "?") .. ' a sorti <font color="#FF8AD0">' .. esc(itemName(info)) .. "</font> !", { Rich = true,
		Size = UDim2.fromOffset(490, 30), Position = UDim2.fromOffset(384, 84), Max = 26, ZIndex = 5 })
	if (info.Duration or 0) > 0 then
		UI.Text(root, "Regarde au centre de la map !", { Font = "Bold", Size = UDim2.fromOffset(400, 20), Position = UDim2.fromOffset(384, 112),
			Max = 17, Color = Color3.fromRGB(255, 220, 245), ZIndex = 5 })
	end
	if info.UserId ~= player.UserId then Fx.Sound("Fanfare", 0.8) end
	Fx.Tween(root, 0.55, { Position = UDim2.new(0.5, 0, 0, 18) }, Enum.EasingStyle.Back)
	task.wait(7.5)
	Fx.Tween(root, 0.35, { Position = UDim2.new(0.5, 0, 0, -220) }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	task.wait(0.4)
	Motion.StopIdle(sun)
	g:Destroy()
end

local function chat(info)
	local channels = TextChatService:FindFirstChild("TextChannels")
	local sys = channels and channels:FindFirstChild("RBXSystem")
	if sys then
		pcall(sys.DisplaySystemMessage, sys, string.format('<font color="#FF46A0"><b>[MYTHIQUE]</b></font> %s a sorti <b>%s</b> !',
			esc(info.Name or "?"), esc(itemName(info))))
	end
end

-- ------------------------------------------------------------------ the show at the centre (everyone)
local function part(props, parent)
	local p = new("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
		Transparency = 1, Size = Vector3.new(1, 1, 1) })
	for k, v in props do p[k] = v end
	p.Parent = parent
	return p
end

local function world(ev, info)
	local ancre = ev:WaitForChild("Ancre", 6)
	if not ancre then return end
	local tete = ev:WaitForChild("Tete", 3)
	local h = ev:GetAttribute("Hauteur") or 40
	local dur = ev:GetAttribute("Duree") or info.Duration or 16
	local base = ancre.Position
	local look = ancre.CFrame.LookVector
	local folder = new("Folder", { Name = "VfxMythique" }, workspace)
	local conns = {}
	local alive = true
	local t0 = os.clock()

	local sol = part({ Name = "Sol", Position = base }, folder)
	local aSol = new("Attachment", {}, sol)

	-- 1) lightning strike from the sky + flash + boom
	local sky = part({ Name = "Ciel", Position = base + Vector3.new(0, 300, 0) }, folder)
	local aSky = new("Attachment", {}, sky)
	local bolt = new("Beam", { Attachment0 = aSky, Attachment1 = aSol, Texture = T.Tex("eclair_beam"), TextureMode = Enum.TextureMode.Stretch,
		TextureLength = 1, Width0 = 16, Width1 = 12, LightEmission = 1, LightInfluence = 0, Brightness = 6, FaceCamera = true,
		Color = ColorSequence.new(WHITE, PINK), Segments = 12 }, sky)
	local cc = new("ColorCorrectionEffect", { Name = "FlashMythique", TintColor = Color3.fromRGB(255, 190, 230), Brightness = 0.35, Contrast = 0.2,
		Saturation = 0.3 }, Lighting)
	Fx.Tween(cc, 1.1, { TintColor = WHITE, Brightness = 0, Contrast = 0, Saturation = 0 })
	task.delay(1.2, function() cc:Destroy() end)
	local boom = Fx.Sound("Mythique", 1, 1, sol)
	local zap = Fx.Sound("Eclair", 1, 1, sol)
	for _, s in { boom, zap } do
		if s then s.RollOffMode = Enum.RollOffMode.Linear; s.RollOffMinDistance = 80; s.RollOffMaxDistance = 900 end
	end
	task.delay(0.35, function()
		local ch = Fx.Sound("Choeur", 1, 1, sol)
		if ch then ch.RollOffMode = Enum.RollOffMode.Linear; ch.RollOffMinDistance = 80; ch.RollOffMaxDistance = 700 end
		local crowd = Fx.Sound("Foule", 1, 1, sol)
		if crowd then crowd.RollOffMode = Enum.RollOffMode.Linear; crowd.RollOffMinDistance = 60; crowd.RollOffMaxDistance = 500 end
	end)
	Fx.Shake(1.6, 0.8)
	task.spawn(function()
		local s0 = os.clock()
		while os.clock() - s0 < 0.55 do
			bolt.Enabled = math.random() < 0.8
			bolt.CurveSize0 = math.random(-40, 40); bolt.CurveSize1 = math.random(-40, 40)
			bolt.Width0 = math.random(10, 22)
			task.wait(0.04)
		end
		bolt.Enabled = false
	end)

	-- 2) shockwaves on the ground
	local function wave(delay, color, size, t)
		task.delay(delay, function()
			if not alive then return end
			local disc = part({ Name = "Onde", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = color, Transparency = 0.35,
				Size = Vector3.new(0.3, 6, 6), CFrame = CFrame.new(base + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90)) }, folder)
			Fx.Tween(disc, t, { Size = Vector3.new(0.3, size, size), Transparency = 1 }, Enum.EasingStyle.Quart)
			local tex = T.Tex("anneau")
			if tex ~= "" then
				local flat = part({ Name = "Anneau", Size = Vector3.new(6, 0.1, 6), CFrame = CFrame.new(base + Vector3.new(0, 0.5, 0)) }, folder)
				local d = new("Decal", { Texture = tex, Face = Enum.NormalId.Top, Color3 = color }, flat)
				Fx.Tween(flat, t, { Size = Vector3.new(size * 1.1, 0.1, size * 1.1) }, Enum.EasingStyle.Quart)
				Fx.Tween(d, t, { Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				task.delay(t + 0.1, function() flat:Destroy() end)
			end
			task.delay(t + 0.1, function() disc:Destroy() end)
		end)
	end
	wave(0.05, PINK, 260, 1.2)
	wave(0.25, WHITE, 200, 1.0)
	wave(0.5, Color3.fromRGB(110, 220, 255), 300, 1.5)

	-- 2b) WOW layers: cracks, dust, coins, a crown of rainbow lightning around the platform, then a strike every
	--     few seconds while the giant is there
	local ECLAIRS = { Color3.fromHex("ff4fd8"), Color3.fromHex("36d1ff"), Color3.fromHex("b45cff"), Color3.fromHex("ffd43b") }
	Wow.Impact(base + Vector3.new(0, 4, 0), base.Y, 5, true)
	Wow.CoinRain(base, 3, 26)
	for i = 1, 6 do
		task.delay(0.1 + i * 0.12, function()
			if not alive then return end
			local a = i / 6 * math.pi * 2
			Wow.Strike(base + Vector3.new(math.cos(a) * 30, 0, math.sin(a) * 30), ECLAIRS[i % #ECLAIRS + 1], 3)
		end)
	end
	task.spawn(function()
		while alive and os.clock() - t0 < dur - 2.5 do
			task.wait(2.2 + math.random())
			if not alive then break end
			local a, r = math.random() * math.pi * 2, 18 + math.random() * 20
			Wow.Strike(base + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r), ECLAIRS[math.random(1, #ECLAIRS)], 3)
			local z = Fx.Sound("Eclair", 0.9 + math.random() * 0.3, 0.6, sol)
			if z then z.RollOffMode = Enum.RollOffMode.Linear; z.RollOffMinDistance = 60; z.RollOffMaxDistance = 600 end
		end
	end)

	-- 3) pillar of light from above the item up to the sky (outer pink, inner white); the giant stays clear
	local headY = tete and tete.Position.Y or (base.Y + h)
	local pied = part({ Name = "PiedPilier", Position = Vector3.new(base.X, headY + 18, base.Z) }, folder)
	local aPied = new("Attachment", {}, pied)
	local top = part({ Name = "Haut", Position = base + Vector3.new(0, 460, 0) }, folder)
	local aTop = new("Attachment", {}, top)
	local fade = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.06, 0.2),
		NumberSequenceKeypoint.new(0.6, 0.55), NumberSequenceKeypoint.new(1, 1) })
	local pillar = new("Beam", { Attachment0 = aPied, Attachment1 = aTop, Texture = T.Tex("faisceau"), TextureMode = Enum.TextureMode.Stretch,
		Width0 = 30, Width1 = 44, LightEmission = 1, LightInfluence = 0, Brightness = 3, FaceCamera = true,
		Color = ColorSequence.new(PINK, Color3.fromRGB(255, 200, 240)), Transparency = fade }, sol)
	local core = new("Beam", { Attachment0 = aPied, Attachment1 = aTop, Texture = T.Tex("faisceau"), TextureMode = Enum.TextureMode.Stretch,
		Width0 = 9, Width1 = 14, LightEmission = 1, LightInfluence = 0, Brightness = 5, FaceCamera = true,
		Color = ColorSequence.new(WHITE), Transparency = fade }, sol)
	local light = new("PointLight", { Color = PINK, Brightness = 2.5, Range = 50, Shadows = false }, sol)

	-- 4) particles: rising stars, aura, confetti
	local zone = part({ Name = "Etoiles", Size = Vector3.new(26, 1, 26), Position = base }, folder)
	local stars = new("ParticleEmitter", { Texture = T.Tex("etoile"), Color = ColorSequence.new(PINK, WHITE), LightEmission = 1, LightInfluence = 0,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.2), NumberSequenceKeypoint.new(1, 0) }), Lifetime = NumberRange.new(2, 3.4),
		Rate = 40, Speed = NumberRange.new(8, 20), EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(22, 22),
		Acceleration = Vector3.new(0, 5, 0), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-90, 90) }, zone)
	local auraPart = part({ Name = "Aura", Size = Vector3.new(6, h * 0.8, 6), Position = base + Vector3.new(0, h * 0.45, 0) }, folder)
	local aura = new("ParticleEmitter", { Texture = T.Tex("glow"), Color = ColorSequence.new(PINK, Color3.fromRGB(180, 90, 255)), LightEmission = 1,
		LightInfluence = 0, Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, h * 0.35), NumberSequenceKeypoint.new(1, h * 0.55) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.82), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(1.4, 2), Rate = 4, Speed = NumberRange.new(0, 1), ZOffset = -8 }, auraPart)
	local sky2 = part({ Name = "Confettis", Size = Vector3.new(60, 1, 60), Position = base + Vector3.new(0, h + 40, 0) }, folder)
	local confetti = new("ParticleEmitter", { Texture = T.Tex("confetti"), Color = T.Rainbow, LightInfluence = 0.3,
		Size = NumberSequence.new(0.9), Lifetime = NumberRange.new(4, 6), Rate = 0, Speed = NumberRange.new(4, 18),
		EmissionDirection = Enum.NormalId.Bottom, SpreadAngle = Vector2.new(70, 70), Acceleration = Vector3.new(0, -10, 0), Drag = 0.8,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-260, 260) }, sky2)
	-- one emitter per colour, so the confetti is mixed (a Color sequence only changes with age)
	local couleurs = {}
	for i, hex in { "ff46aa", "ffd43b", "50ffaa", "50aaff", "b45cff" } do
		couleurs[i] = i == 1 and confetti or confetti:Clone()
		couleurs[i].Color = ColorSequence.new(Color3.fromHex(hex)); couleurs[i].Parent = sky2
	end
	local function pluie(n) if alive then for _, e in couleurs do e:Emit(n) end end end
	task.delay(0.3, pluie, 44)
	task.delay(4, pluie, 24)

	-- 5) halos orbiting the giant
	local halos = {}
	local ringTex = T.Tex("anneau")
	if ringTex ~= "" then
		for i, hh in { 0.35, 0.78 } do
			local p = part({ Name = "Halo", Size = Vector3.new(h * 0.95, 0.1, h * 0.95), Position = base + Vector3.new(0, h * hh, 0) }, folder)
			new("Decal", { Texture = ringTex, Face = Enum.NormalId.Top, Color3 = i == 1 and PINK or WHITE, Transparency = 0.15 }, p)
			new("Decal", { Texture = ringTex, Face = Enum.NormalId.Bottom, Color3 = i == 1 and PINK or WHITE, Transparency = 0.15 }, p)
			table.insert(halos, { p = p, y = h * hh, tilt = i == 1 and 0.35 or -0.25, speed = i == 1 and 1.4 or -1.1 })
		end
	end

	-- 5b) magic circle on the ground, and two flame novas turning opposite ways behind the giant head
	local cercle = FxKit.Halo(CFrame.new(base - Vector3.new(0, 2, 0)), PINK, 64) -- under the platform: on top of it, it burned it white
	cercle.SetIntensity(0.5)
	local novas = {}
	do
		local d = h * 0.6 -- size of the giant head (its centre is at half the height of the show)
		local milieu = part({ Name = "CentreTete", Position = base + Vector3.new(0, h * 0.52, 0) }, folder)
		for i, k in { 3.1, 2.3 } do
			local bb = new("BillboardGui", { Name = "Nova", Size = UDim2.new(d * k, 0, d * k, 0), StudsOffset = Vector3.new(0, 0, -d * 0.75 - i), LightInfluence = 0,
				MaxDistance = 2000, Adornee = milieu, Brightness = 1.15 }, folder)
			local img = new("ImageLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.1, 0.1), Image = FxKit.Tex.MythNova, ImageTransparency = i == 1 and 0.25 or 0 }, bb)
			Fx.Tween(img, 0.7 + i * 0.2, { Size = UDim2.fromScale(0.96, 0.96) }, Enum.EasingStyle.Back)
			table.insert(novas, { img = img, speed = i == 1 and 40 or -65 })
		end
	end

	-- 6) name plate
	if tete then
		local bb = new("BillboardGui", { Name = "PlaqueMythique", Size = UDim2.new(34, 0, 9, 0), StudsOffsetWorldSpace = Vector3.new(0, 22, 0),
			AlwaysOnTop = true, LightInfluence = 0, MaxDistance = 2000, Adornee = tete }, folder)
		local n = UI.ShadowText(bb, "★ " .. esc(info.Name or "?") .. " ★", { Size = UDim2.fromScale(1, 0.6), Position = UDim2.fromScale(0.5, 0.32),
			Max = 120, Gradient = T.Rainbow, Stroke = Color3.fromRGB(50, 0, 30), Thickness = 4, ZIndex = 3 })
		local ng = n:FindFirstChildOfClass("UIGradient")
		if ng then ng.Rotation = 0; table.insert(rainbows, ng) end
		UI.Text(bb, "MYTHIQUE · " .. esc(itemName(info)), { Size = UDim2.fromScale(0.9, 0.34), Position = UDim2.fromScale(0.5, 0.8), Max = 70,
			Color = Color3.fromRGB(255, 220, 245), ZIndex = 3 })
	end

	-- 7) per frame: spinning item, halos, pulsing pillar
	local item = ev:FindFirstChild("Objet")
	local itemPivot = item and item:GetPivot()
	table.insert(conns, RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		if item and item.Parent and itemPivot then
			item:PivotTo(CFrame.new(itemPivot.Position + Vector3.new(0, math.sin(t * 2) * 1.2, 0)) * CFrame.Angles(0.25, t * 1.6, 0))
		end
		for _, hl in halos do
			hl.p.CFrame = CFrame.new(base + Vector3.new(0, hl.y + math.sin(t * 1.3 + hl.y) * 1.5, 0)) * CFrame.Angles(hl.tilt, t * hl.speed, 0)
		end
		for _, nv in novas do nv.img.Rotation = t * nv.speed end
		local pulse = 1 + math.sin(t * 5) * 0.12
		pillar.Width0 = 30 * pulse; pillar.Width1 = 44 * pulse
		light.Brightness = 2.5 + math.sin(t * 7) * 0.8
	end))

	-- 8) dissolve into light at the end
	task.delay(math.max(1, dur - 1.5), function()
		if not alive then return end
		Fx.Sound("Whoosh", 1, 0.7, sol)
		stars.Rate = 0
		aura.Rate = 0
		stars:Emit(140)
		local parts = {}
		for _, d in ev:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 then table.insert(parts, d)
			elseif d:IsA("Decal") then Fx.Tween(d, 1.2, { Transparency = 1 }) end
		end
		for _, p in parts do Fx.Tween(p, 1.2, { Transparency = 1 }) end
		for _, hl in halos do for _, d in hl.p:GetChildren() do Fx.Tween(d, 1, { Transparency = 1 }) end end
		for _, nv in novas do Fx.Tween(nv.img, 1.2, { Size = UDim2.fromScale(0.05, 0.05), ImageTransparency = 1 }) end
		cercle.SetIntensity(0)
		Fx.Tween(pillar, 1.2, { Width0 = 0, Width1 = 0 })
		Fx.Tween(core, 1.2, { Width0 = 0, Width1 = 0 })
		Fx.Tween(light, 1.2, { Brightness = 0 })
	end)

	local function cleanup()
		if not alive then return end
		alive = false
		for _, c in conns do c:Disconnect() end
		cercle.Destroy()
		task.delay(2, function() folder:Destroy() end)
	end
	ev.Destroying:Connect(cleanup)
	task.delay(dur + 3, cleanup)
end

-- ------------------------------------------------------------------ API
function Mythique.Start(ev, info)
	info = info or {}
	if info.UserId ~= player.UserId then task.spawn(banner, info) end -- the puller gets the cinematic instead
	task.spawn(chat, info)
	if typeof(ev) ~= "Instance" and (info.Duration or 0) > 0 then
		-- with streaming, the event model can reach this client a moment after the remote: wait for it
		local island = workspace:FindFirstChild("MicrowaveIsland")
		local centre = island and island:FindFirstChild("06_Centre")
		local t0 = os.clock()
		while centre and os.clock() - t0 < 6 and typeof(ev) ~= "Instance" do
			for _, c in centre:GetChildren() do
				if c.Name == "EvenementMythique" and c:GetAttribute("UserId") == info.UserId
					and (c:GetAttribute("Debut") or 0) > workspace:GetServerTimeNow() - 6 then
					ev = c
					break
				end
			end
			if typeof(ev) ~= "Instance" then task.wait(0.1) end
		end
	end
	if typeof(ev) == "Instance" then
		task.spawn(world, ev, info)
		if info.UserId == player.UserId then
			lastMine = { ev = ev, t = os.clock() }
			mineSignal:Fire(ev)
		end
	end
end

-- the event of MY Mythique (waits for it up to `timeout` seconds)
function Mythique.WaitMine(timeout: number)
	if lastMine and os.clock() - lastMine.t < 4 and lastMine.ev.Parent then return lastMine.ev end
	local got = nil
	local conn = mineSignal.Event:Connect(function(ev) got = ev end)
	local t0 = os.clock()
	while not got and os.clock() - t0 < timeout do task.wait(0.05) end
	conn:Disconnect()
	return got
end

-- camera flight around the giant (yields ~5.5 s)
function Mythique.Cinematic(ev)
	local ancre = ev:FindFirstChild("Ancre")
	if not ancre then return end
	local cam = workspace.CurrentCamera
	local h = ev:GetAttribute("Hauteur") or 40
	local base = ancre.Position
	local look = ancre.CFrame.LookVector
	local focus = base + Vector3.new(0, h * 0.6, 0)
	local dist = h * 1.65
	local startCF = cam.CFrame
	local prevType = cam.CameraType
	cam.CameraType = Enum.CameraType.Scriptable

	local g = new("ScreenGui", { Name = "Cinematique", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 55 }, pg)
	local barTop = new("Frame", { BackgroundColor3 = BLACK, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 0) }, g)
	local barBot = new("Frame", { BackgroundColor3 = BLACK, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 0) }, g)
	Fx.Tween(barTop, 0.45, { Size = UDim2.new(1, 0, 0.12, 0) })
	Fx.Tween(barBot, 0.45, { Size = UDim2.new(1, 0, 0.12, 0) })
	local cap = UI.ShadowText(barBot, "★ " .. esc(player.DisplayName) .. " ★  " .. esc(ev:GetAttribute("NomObjet") or "") .. " · MYTHIQUE !", { Size = UDim2.fromScale(0.9, 0.7),
		Position = UDim2.fromScale(0.5, 0.5), Max = 46, Gradient = T.Rainbow, Stroke = Color3.fromRGB(50, 0, 30), Thickness = 4, ZIndex = 3 })
	local cg = cap:FindFirstChildOfClass("UIGradient")
	if cg then cg.Rotation = 0; table.insert(rainbows, cg) end

	local function shot(a, k)
		local dir = CFrame.Angles(0, a, 0) * look
		local pos = base + dir * dist + Vector3.new(0, h * (0.22 + 0.38 * k), 0)
		return CFrame.lookAt(pos, focus)
	end
	local FLY, ORBIT = 1.0, 4.0
	local t0 = os.clock()
	local done = false
	RunService:BindToRenderStep("CinematiqueMythique", Enum.RenderPriority.Camera.Value + 1, function()
		local t = os.clock() - t0
		if t < FLY then
			cam.CFrame = startCF:Lerp(shot(-0.7, 0), TweenService:GetValue(t / FLY, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut))
		elseif t < FLY + ORBIT then
			local e = TweenService:GetValue((t - FLY) / ORBIT, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
			cam.CFrame = shot(-0.7 + 1.4 * e, e)
		else
			done = true
		end
	end)
	while not done do task.wait() end
	RunService:UnbindFromRenderStep("CinematiqueMythique")
	-- back to the player
	local fromCF = cam.CFrame
	local t1 = os.clock()
	RunService:BindToRenderStep("CinematiqueRetour", Enum.RenderPriority.Camera.Value + 1, function()
		local k = math.clamp((os.clock() - t1) / 0.7, 0, 1)
		cam.CFrame = fromCF:Lerp(startCF, TweenService:GetValue(k, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut))
	end)
	Fx.Tween(barTop, 0.5, { Size = UDim2.new(1, 0, 0, 0) })
	Fx.Tween(barBot, 0.5, { Size = UDim2.new(1, 0, 0, 0) })
	task.wait(0.72)
	RunService:UnbindFromRenderStep("CinematiqueRetour")
	cam.CameraType = prevType == Enum.CameraType.Scriptable and Enum.CameraType.Custom or prevType
	g:Destroy()
end

return Mythique
