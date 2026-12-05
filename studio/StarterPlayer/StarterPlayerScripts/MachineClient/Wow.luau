-- Wow: the "WOW" layers of a machine pull, on top of FxKit (CLIENT ONLY).
-- Textures drawn in Blender with the roblox-vfx-animation skill (repo: assets/vfx/wow/job.py), uploaded to the group
-- on 2026-12-05. Skill rules followed: build-up before the hit, intensity only goes down after the hit while the mass
-- keeps growing, layers a few hundredths of a second apart, the biggest flash is gone by 0.15 s, dark twins so the
-- effects read against the bright daylight sky (additive layers vanish there).
--   World (everybody near the machine):
--     Wow.Charge(pos, groundY, rarity, duration) -> energy sucked into the item, rings closing on it, swelling core over a
--                                                   dark void (3+), crackling lightning + arcs to the floor + glowing
--                                                   cracks + rising motes (4+). Returns stop()
--     Wow.Impact(pos, groundY, rarity, big)      -> crisp star flash + flung stars, dust thrown along the floor and
--                                                   burning cracks (3+), coin fountain (4+), lightning from the sky (5)
--     Wow.Strike(groundPos, color, scale)        -> one flickering lightning bolt from the sky (neon segments);
--                                                   scale 3 for the Mythique show seen from far away
--     Wow.Coins(pos, n, speed) / Wow.CoinRain(pos, seconds, radius)
--     Wow.Hitstop(instance, seconds)             -> freezes every emitter under it (TimeScale 0), then plays on
--   Screen (MY pull only: a layer under the banner, so hiding the other guis never hides it):
--     Wow.Screen(gui) -> { Charge(rarity, duration), Impact(rarity), Frames(list, color, fade), Clear() }
--                        manga speed lines, vignette, world darkening, black / white impact frames, blur
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local RS = game:GetService("ReplicatedStorage")

local FxKit = require(RS:WaitForChild("Shared"):WaitForChild("FxKit"))
local C = require(RS.Shared:WaitForChild("TowerConfig"))

local Wow = {}
local TEX = {
	SpeedLines = "rbxassetid://104654173132948",
	Vignette = "rbxassetid://132365457402546",
	Streak = "rbxassetid://76975812272391",
	LightningStrip = "rbxassetid://101776037774849",
	Cracks = "rbxassetid://85402461993645",
	Implosion = "rbxassetid://70954488798981", -- v2: clear background (v1 101904506208989 had a half-opaque square)
	Star = "rbxassetid://90970543482382",
	Lightning = "rbxassetid://102470821175895", -- 4x4 flipbook, OneShot
	Coin = "rbxassetid://125990617957283", -- 4x4 flipbook, Loop, 20 fps
}
Wow.Tex = TEX
-- warm the textures at start: a cold texture makes the first burst invisible
task.spawn(function()
	local list = {}
	for _, id in TEX do local img = Instance.new("ImageLabel"); img.Image = id; table.insert(list, img) end
	pcall(function() game:GetService("ContentProvider"):PreloadAsync(list) end)
end)

local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local GOLD = Color3.fromHex("ffd24a")
local MYTH = { Color3.fromHex("ff4fd8"), Color3.fromHex("36d1ff"), Color3.fromHex("b45cff"), Color3.fromHex("ffd43b") }
local NK = NumberSequenceKeypoint.new
local function ns(...) local k, a = {}, { ... }; for i = 1, #a, 2 do table.insert(k, NK(a[i], a[i + 1])) end; return NumberSequence.new(k) end
local function hot(c) return c:Lerp(WHITE, 0.55) end
local function colorOf(r) local d = C.RARITIES[r]; return d and d.Color or WHITE end
local function seqOf(r) local c = colorOf(r); return r >= 5 and FxKit.Rainbow or ColorSequence.new(hot(c), c) end
local function tween(o, t, props, style, dir)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function holder(cf, name, size)
	local p = Instance.new("Part")
	p.Name = name; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.Transparency = 1; p.Size = size or Vector3.new(0.2, 0.2, 0.2); p.CFrame = typeof(cf) == "Vector3" and CFrame.new(cf) or cf
	p.Parent = workspace
	return p
end
-- a ParticleEmitter from a table of real property names (Rate 0, no light influence, no speed by default)
local function em(parent, props)
	local e = Instance.new("ParticleEmitter")
	e.Rate = 0; e.LightInfluence = 0; e.Speed = NumberRange.new(0); e.SpreadAngle = Vector2.zero
	for k, v in props do e[k] = v end
	e.Parent = parent
	return e
end
local function flipbook(e, mode, fps)
	e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
	e.FlipbookMode = mode or Enum.ParticleFlipbookMode.OneShot
	e.FlipbookFramerate = NumberRange.new(fps or 30)
	return e
end
-- a flat picture on the floor (Decal on top of an invisible thin part)
local function floorDecal(pos, size, tex, color, transparency, name)
	local p = holder(CFrame.new(pos), name or "WowSol", Vector3.new(size, 0.05, size))
	local d = Instance.new("Decal"); d.Face = Enum.NormalId.Top; d.Texture = tex; d.Color3 = color; d.Transparency = transparency or 0; d.Parent = p
	return p, d
end

-- ---------------------------------------------------------------- hitstop
function Wow.Hitstop(inst, seconds)
	if not inst then return end
	local list = {}
	for _, d in inst:GetDescendants() do
		if d:IsA("ParticleEmitter") then d.TimeScale = 0; table.insert(list, d) end
	end
	task.delay(seconds or 0.09, function()
		for _, e in list do if e.Parent then e.TimeScale = 1 end end
	end)
end

-- ---------------------------------------------------------------- coins
local function coinEmitter(parent, props)
	local base = { Texture = TEX.Coin, Color = ColorSequence.new(GOLD), LightEmission = 0, Brightness = 1.7, Size = ns(0, 0.75, 1, 0.75),
		Rotation = NumberRange.new(-30, 30), RotSpeed = NumberRange.new(-160, 160), FlipbookStartRandom = true }
	for k, v in props do base[k] = v end
	return flipbook(em(parent, base), Enum.ParticleFlipbookMode.Loop, 20)
end

-- speed < 1: a lower, wider fountain that stays on screen when the camera is close (machine reveal)
function Wow.Coins(pos, n, speed)
	speed = speed or 1
	local h = holder(pos, "WowPieces")
	local a = Instance.new("Attachment"); a.Parent = h
	coinEmitter(a, { Transparency = ns(0, 0, 0.85, 0, 1, 1), Lifetime = NumberRange.new(1.1, 1.5), Speed = NumberRange.new(20 * speed, 32 * speed),
		SpreadAngle = Vector2.new(speed < 1 and 75 or 40, speed < 1 and 75 or 40), EmissionDirection = Enum.NormalId.Top,
		Acceleration = Vector3.new(0, -50 * speed, 0), Drag = 0.4, Size = ns(0, 0.75 * math.max(speed, 0.6), 1, 0.75 * math.max(speed, 0.6)) }):Emit(n or 24)
	Debris:AddItem(h, 2)
end

function Wow.CoinRain(pos, seconds, radius)
	radius = radius or 10
	seconds = seconds or 1.5
	local h = holder(CFrame.new(pos + Vector3.new(0, 18, 0)), "WowPluie", Vector3.new(radius * 2, 1, radius * 2))
	local e = coinEmitter(h, { Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		EmissionDirection = Enum.NormalId.Bottom, Speed = NumberRange.new(4, 8), Acceleration = Vector3.new(0, -40, 0),
		Lifetime = NumberRange.new(0.8, 0.9), Transparency = ns(0, 1, 0.1, 0, 0.9, 0, 1, 1) })
	e.Rate = 60
	task.delay(seconds, function() if e.Parent then e.Rate = 0 end end)
	Debris:AddItem(h, seconds + 1.2)
end

-- ---------------------------------------------------------------- lightning from the sky
-- scale > 1 for shows seen from far away (the Mythique giant at the centre)
function Wow.Strike(ground, color, scale)
	color = color or WHITE
	local k = scale or 1
	local model = Instance.new("Model"); model.Name = "WowEclair"; model.Parent = workspace
	local function seg(p0, p1, w, c, tr)
		local s = Instance.new("Part")
		s.Anchored = true; s.CanCollide = false; s.CanQuery = false; s.CanTouch = false; s.CastShadow = false
		s.Material = Enum.Material.Neon; s.Color = c; s.Transparency = tr
		s.Size = Vector3.new(w, w, (p1 - p0).Magnitude + w * 0.5); s.CFrame = CFrame.lookAt((p0 + p1) / 2, p1); s.Parent = model
	end
	local top = ground + Vector3.new(math.random(-10, 10), 120, math.random(-10, 10))
	local function bolt()
		model:ClearAllChildren()
		local n, pts = 9, {}
		for i = 0, n do
			local t = i / n
			local p = top:Lerp(ground, t)
			if i > 0 and i < n then p += Vector3.new(math.random(-32, 32) / 10, 0, math.random(-32, 32) / 10) * (1 - t * 0.5) * k end
			pts[i + 1] = p
		end
		for i = 1, n do seg(pts[i], pts[i + 1], 0.45 * k, WHITE, 0); seg(pts[i], pts[i + 1], 1.5 * k, color, 0.55) end
		for _ = 1, 2 do -- forks
			local p0 = pts[math.random(3, n - 2)]
			local p1 = p0 + Vector3.new(math.random(-60, 60) / 10, -math.random(40, 90) / 10, math.random(-60, 60) / 10) * k
			seg(p0, p1, 0.25 * k, WHITE, 0); seg(p0, p1, 0.9 * k, color, 0.6)
		end
	end
	bolt()
	-- where it lands: crackle, ring, light that widens while it fades
	local h = holder(ground + Vector3.new(0, 1.2, 0), "WowImpactEclair")
	local a = Instance.new("Attachment"); a.Parent = h
	flipbook(em(a, { Texture = TEX.Lightning, Color = ColorSequence.new(hot(color)), LightEmission = 0.5, Brightness = 4, Size = ns(0, 3 * k, 1, 5 * k),
		Transparency = ns(0, 0, 0.8, 0.1, 1, 1), Lifetime = NumberRange.new(0.3), Rotation = NumberRange.new(0, 360), ZOffset = 1 }), nil, 40):Emit(2)
	em(a, { Texture = TEX.Star, Color = ColorSequence.new(WHITE, color), LightEmission = 0.3, Brightness = 2.5, Size = ns(0, 0, 0.1, 0.5, 1, 0),
		Lifetime = NumberRange.new(0.3, 0.6), Speed = NumberRange.new(10, 20), Drag = 4, SpreadAngle = Vector2.new(70, 70),
		Acceleration = Vector3.new(0, -20, 0) }):Emit(10)
	FxKit.GroundRing(ground + Vector3.new(0, 0.12, 0), color, 14 * k, 0.5)
	local lt = Instance.new("PointLight"); lt.Color = hot(color); lt.Brightness = 10; lt.Range = 10; lt.Shadows = false; lt.Parent = h
	tween(lt, 0.45, { Brightness = 0, Range = math.min(28 * k, 60) })
	Debris:AddItem(h, 1)
	Debris:AddItem(model, 1)
	task.spawn(function()
		task.wait(0.06); if model.Parent then bolt() end
		task.wait(0.07); if model.Parent then bolt() end
		task.wait(0.05)
		for _, s in model:GetChildren() do tween(s, 0.18, { Transparency = 1 }) end
	end)
end

-- ---------------------------------------------------------------- charge (anticipation)
function Wow.Charge(pos, groundY, rarity, duration)
	rarity = rarity or 1
	duration = math.max(duration or 0.5, 0.1)
	local col, seq = colorOf(rarity), seqOf(rarity)
	local big = rarity >= 3
	local radius = big and 4 or 2.6
	local h = holder(CFrame.new(pos), "WowCharge", Vector3.one * radius * 2)
	local made = { h }
	-- 1) energy streaks sucked into the item from a sphere around it
	local suck = em(h, { Texture = TEX.Streak, Color = seq, LightEmission = 0.5, Brightness = 2.5,
		Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward, Speed = NumberRange.new(radius / 0.3),
		Lifetime = NumberRange.new(0.26, 0.29), Orientation = Enum.ParticleOrientation.VelocityParallel,
		Size = ns(0, 0.15, 0.4, big and 0.6 or 0.32, 1, 0.1), Squash = ns(0, 1.2, 1, 2), Transparency = ns(0, 1, 0.2, 0, 1, 0.2) })
	suck.LightEmission = 0.3; suck.Brightness = 4
	local a = Instance.new("Attachment"); a.Parent = h
	-- 2) rings closing on the item, faster and faster (Épique+)
	local rings = big and em(a, { Texture = TEX.Implosion, Color = seq, LightEmission = 0.4, Brightness = 2, LockedToPart = true,
		Size = ns(0, radius * 2.6, 0.6, radius * 1.5, 1, 0.2), Transparency = ns(0, 1, 0.3, 0.15, 0.85, 0, 1, 1),
		Lifetime = NumberRange.new(0.42), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-90, 90), ZOffset = 1 }) or nil
	-- 3) core: a neon energy ball swelling inside a shimmering force-field shell. The item's black silhouette
	--    (Highlight, always on top) stays drawn over it: black shape on a glowing orb
	local function ball(name, material, color, tr)
		local b = Instance.new("Part")
		b.Name = name; b.Shape = Enum.PartType.Ball; b.Material = material; b.Color = color; b.Transparency = tr
		b.Anchored = true; b.CanCollide = false; b.CanQuery = false; b.CanTouch = false; b.CastShadow = false
		b.Size = Vector3.one * 0.3; b.CFrame = CFrame.new(pos); b.Parent = h
		return b
	end
	local orb = ball("WowOrbe", Enum.Material.Neon, hot(col), 0.35)
	local shell = big and ball("WowCoque", Enum.Material.ForceField, col, 0) or nil
	-- 4) lightning crackling around it (Légendaire+)
	local zap = rarity >= 4 and flipbook(em(h, { Texture = TEX.Lightning, Color = rarity >= 5 and FxKit.Rainbow or ColorSequence.new(hot(col)),
		LightEmission = 0.7, Brightness = 4, Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		Size = ns(0, 2.2, 1, 3.2), Transparency = ns(0, 0, 0.8, 0.1, 1, 1), Lifetime = NumberRange.new(0.25, 0.4),
		Rotation = NumberRange.new(0, 360), ZOffset = 1.5 }), nil, 40) or nil
	-- 5) floor (Légendaire+): arcs from the item to the floor, cracks glowing more and more, motes rising
	local arcs, floorD, motes = {}, nil, nil
	if rarity >= 4 and groundY then
		local g = Vector3.new(pos.X, groundY + 0.06, pos.Z)
		local fp
		fp, floorD = floorDecal(g, 10 + rarity * 3, TEX.Cracks, hot(col), 1, "WowFissures")
		table.insert(made, fp)
		local m = holder(CFrame.new(g + Vector3.new(0, 0.3, 0)), "WowPoussiere", Vector3.new(14, 0.2, 14))
		table.insert(made, m)
		motes = em(m, { Texture = FxKit.Tex.Glint, Color = seq, LightEmission = 0.6, Brightness = 3, Shape = Enum.ParticleEmitterShape.Box,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, EmissionDirection = Enum.NormalId.Top, Speed = NumberRange.new(2, 5),
			Acceleration = Vector3.new(0, 6, 0), Size = ns(0, 0, 0.3, 0.35, 1, 0), Lifetime = NumberRange.new(0.8, 1.3), RotSpeed = NumberRange.new(-90, 90) })
		for i = 1, 3 do
			local foot = holder(g, "WowArc")
			table.insert(made, foot)
			local a1 = Instance.new("Attachment"); a1.Parent = foot
			local b = Instance.new("Beam")
			b.Attachment0 = a; b.Attachment1 = a1; b.Texture = TEX.LightningStrip; b.TextureMode = Enum.TextureMode.Stretch
			b.FaceCamera = true; b.Width0 = 0.3; b.Width1 = 0.75; b.LightEmission = 0.6; b.LightInfluence = 0; b.Brightness = 3; b.Segments = 10
			b.Color = ColorSequence.new(rarity >= 5 and MYTH[i] or hot(col)); b.Transparency = NumberSequence.new(1); b.Parent = a
			arcs[i] = { beam = b, foot = foot }
		end
	end
	local lt = Instance.new("PointLight"); lt.Color = col; lt.Range = 6; lt.Brightness = 0; lt.Shadows = false; lt.Parent = h
	for _, x in made do Debris:AddItem(x, duration + 6) end -- safety net

	local t0, nextRing, nextArc, alive = os.clock(), 0, 0, true
	local conn = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local k = math.clamp((now - t0) / duration, 0, 1)
		local e = k * k -- builds slowly, rushes at the end
		suck.Rate = (big and 30 or 12) + (big and 110 or 30) * e
		local pulse = 1 + 0.08 * math.sin(now * (10 + 30 * e))
		orb.Size = Vector3.one * (0.3 + (big and 2.6 or 1.1) * e) * pulse
		if rarity >= 5 then orb.Color = MYTH[math.floor(now * 8) % #MYTH + 1]:Lerp(WHITE, 0.4) end
		if shell then shell.Size = Vector3.one * (0.5 + 4 * e) end
		lt.Brightness = 4 * e; lt.Range = 6 + 14 * e
		if zap then zap.Rate = 4 + 26 * e end
		if motes then motes.Rate = 10 + 50 * e end
		if floorD then floorD.Transparency = 1 - 0.85 * e end
		if rings and now >= nextRing then
			rings:Emit(1)
			nextRing = now + (0.42 - 0.27 * e)
		end
		if #arcs > 0 and now >= nextArc then
			nextArc = now + 0.06
			for _, arc in arcs do
				local ang, r = math.random() * math.pi * 2, 3 + math.random() * 3.5
				arc.foot.CFrame = CFrame.new(Vector3.new(pos.X + math.cos(ang) * r, groundY + 0.1, pos.Z + math.sin(ang) * r))
				arc.beam.CurveSize0 = math.random(-30, 30) / 10; arc.beam.CurveSize1 = math.random(-30, 30) / 10
				arc.beam.Transparency = NumberSequence.new(math.random() < 0.25 + 0.6 * e and 0.05 or 1)
			end
		end
	end)
	return function()
		if not alive then return end
		alive = false
		conn:Disconnect()
		for _, x in { suck, zap, motes } do if x then x.Rate = 0 end end
		-- the orb bursts with the hit: swells and vanishes in 0.12 s
		for _, b in { orb, shell } do
			if b then tween(b, 0.12, { Size = b.Size * 1.8, Transparency = 1 }) end
		end
		for _, arc in arcs do arc.beam:Destroy() end
		lt:Destroy()
		if floorD then tween(floorD, 0.3, { Transparency = 1 }) end
		for _, x in made do Debris:AddItem(x, 1.4) end
	end
end

-- ---------------------------------------------------------------- impact (the hit)
function Wow.Impact(pos, groundY, rarity, big)
	rarity = rarity or 1
	local col, seq = colorOf(rarity), seqOf(rarity)
	local k = big and 1.6 or 1
	local h = holder(pos, "WowImpact")
	local a = Instance.new("Attachment"); a.Parent = h
	-- 1) crisp four-point star flash, gone by 0.15 s (the biggest shape is the shortest), coloured twin turned 45°
	em(a, { Texture = TEX.Star, Color = ColorSequence.new(WHITE), LightEmission = 0.2, Brightness = 3, Size = ns(0, 2 * k, 0.35, (5 + rarity) * k, 1, 0),
		Transparency = ns(0, 0, 0.7, 0, 1, 1), Lifetime = NumberRange.new(0.14), Rotation = NumberRange.new(-8, 8), ZOffset = 4 }):Emit(1)
	local twin = em(a, { Texture = TEX.Star, Color = ColorSequence.new(rarity >= 5 and MYTH[1] or col), LightEmission = 0.1, Brightness = 2.5,
		Size = ns(0, 1.5 * k, 0.3, (3.5 + rarity) * k, 1, 0), Transparency = ns(0, 0, 0.7, 0, 1, 1), Lifetime = NumberRange.new(0.2),
		Rotation = NumberRange.new(40, 50), ZOffset = 3.8 })
	task.delay(0.03, function() if twin.Parent then twin:Emit(1) end end)
	-- 2) stars flung out: fast, hanging, shrinking
	em(a, { Texture = TEX.Star, Color = seq, LightEmission = 0.3, Brightness = 2.5, Size = ns(0, 0, 0.12, (0.45 + rarity * 0.12) * k, 1, 0),
		Lifetime = NumberRange.new(0.5, 1), Speed = NumberRange.new(12 * k, 26 * k), Drag = 5, SpreadAngle = Vector2.new(180, 180),
		Rotation = NumberRange.new(-20, 20), RotSpeed = NumberRange.new(-120, 120), Acceleration = Vector3.new(0, -4, 0), ZOffset = 2 }):Emit(4 + rarity * 5)
	if groundY and rarity >= 3 then
		local g = Vector3.new(pos.X, groundY + 0.07, pos.Z)
		-- 3) dust thrown along the floor (dark layer: reads on the bright island)
		local dustH = holder(g + Vector3.new(0, 0.4, 0), "WowPoussiere")
		for i = 1, 10 do
			local at = Instance.new("Attachment"); at.CFrame = CFrame.Angles(0, i / 10 * math.pi * 2, 0); at.Parent = dustH
			em(at, { Texture = FxKit.Tex.Smoke, Color = ColorSequence.new(Color3.fromHex("d8cbb4"):Lerp(col, 0.15), Color3.fromHex("8c8072")),
				LightEmission = 0, Brightness = 1, LightInfluence = 0.6, EmissionDirection = Enum.NormalId.Front, SpreadAngle = Vector2.new(12, 6),
				Speed = NumberRange.new(14 * k, 26 * k), Drag = 4, Size = ns(0, 1 * k, 1, 3.2 * k), Transparency = ns(0, 0.3, 0.6, 0.55, 1, 1),
				Lifetime = NumberRange.new(0.7, 1.1), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-40, 40),
				Acceleration = Vector3.new(0, 2, 0) }):Emit(2)
		end
		Debris:AddItem(dustH, 1.6)
		-- 4) cracks: burning in the rarity colour, over a dark scar that stays a bit longer
		local size = (12 + (rarity - 3) * 5) * k
		local scar, sd = floorDecal(g, size * 0.6, TEX.Cracks, Color3.fromHex("1a1420"), 0.15, "WowCicatrice")
		local burn, bd = floorDecal(g + Vector3.new(0, 0.02, 0), size * 0.6, TEX.Cracks, hot(col), 0, "WowFissures")
		for _, p in { scar, burn } do tween(p, 0.12, { Size = Vector3.new(size, 0.05, size) }, Enum.EasingStyle.Quart) end
		tween(bd, 1.1, { Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(1.6, function() if sd.Parent then tween(sd, 1, { Transparency = 1 }) end end)
		Debris:AddItem(burn, 1.3); Debris:AddItem(scar, 2.8)
	end
	-- 5) coins (Légendaire+): a jackpot fountain
	if rarity >= 4 then Wow.Coins(pos, big and 40 or 24, big and 1 or 0.55) end
	-- 6) lightning from the sky (Mythique)
	if rarity >= 5 and groundY then
		for i = 1, big and 5 or 3 do
			task.delay(0.05 + i * 0.09, function()
				local ang, r = math.random() * math.pi * 2, (4 + math.random() * 8) * k
				Wow.Strike(Vector3.new(pos.X + math.cos(ang) * r, groundY, pos.Z + math.sin(ang) * r), MYTH[(i - 1) % #MYTH + 1])
			end)
		end
	end
	-- 7) light: the range grows while the brightness falls
	local lt = Instance.new("PointLight"); lt.Color = col; lt.Brightness = 3 + rarity * 2; lt.Range = 8; lt.Shadows = false; lt.Parent = h
	tween(lt, 0.7, { Brightness = 0, Range = 16 + rarity * 5 })
	Debris:AddItem(h, 1.4)
	return h
end

-- ---------------------------------------------------------------- screen layer (my pull)
local FRAMES = {
	black = { Brightness = -0.1, Contrast = 3, Saturation = -1, TintColor = WHITE },
	white = { Brightness = 0.9, Contrast = 0, Saturation = -1, TintColor = WHITE },
}

function Wow.Screen(gui)
	local s = {}
	local layer = Instance.new("Frame")
	layer.Name = "WowEcran"; layer.BackgroundTransparency = 1; layer.Size = UDim2.fromScale(1, 1); layer.ZIndex = 0; layer.Parent = gui
	local function image(name, tex, z)
		local i = Instance.new("ImageLabel")
		i.Name = name; i.BackgroundTransparency = 1; i.Image = tex; i.ImageTransparency = 1; i.ZIndex = z; i.Parent = layer
		return i
	end
	local vig = image("Vignette", TEX.Vignette, 1)
	vig.Size = UDim2.fromScale(1, 1); vig.ImageColor3 = BLACK
	-- square, sized on the screen width: covers the whole screen, the clear centre stays on the item
	local lines = image("Lignes", TEX.SpeedLines, 2)
	lines.AnchorPoint = Vector2.new(0.5, 0.5); lines.Position = UDim2.fromScale(0.5, 0.5)
	lines.SizeConstraint = Enum.SizeConstraint.RelativeXX; lines.Size = UDim2.fromScale(1.15, 1.15)
	local cc = Instance.new("ColorCorrectionEffect"); cc.Name = "WowImpact"; cc.Enabled = false; cc.Parent = Lighting
	local dim = Instance.new("ColorCorrectionEffect"); dim.Name = "WowSombre"; dim.Parent = Lighting
	local blur = Instance.new("BlurEffect"); blur.Name = "WowFlou"; blur.Size = 0; blur.Parent = Lighting
	-- the lines flicker: a new quarter turn (+ a few degrees) every 45 ms
	local flick = 0
	local conn = RunService.RenderStepped:Connect(function(dt)
		if lines.ImageTransparency < 0.99 then
			flick -= dt
			if flick <= 0 then flick = 0.045; lines.Rotation = math.random(0, 3) * 90 + math.random(-5, 5) end
		end
	end)

	function s.Charge(rarity, duration)
		if rarity < 3 then return end
		local deep = rarity - 2 -- 1..3
		tween(vig, duration, { ImageTransparency = 0.55 - deep * 0.13 }, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
		lines.ImageColor3 = BLACK; lines.ImageTransparency = 1; lines.Size = UDim2.fromScale(1.35, 1.35)
		-- dark lines closing in on the item
		tween(lines, duration, { ImageTransparency = 0.72 - deep * 0.12, Size = UDim2.fromScale(1.1, 1.1) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		tween(dim, duration, { Brightness = -0.05 * deep, Contrast = 0.08 * deep, Saturation = -0.18 * deep,
			TintColor = rarity >= 5 and Color3.fromRGB(225, 205, 255) or WHITE }, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
	end

	local gen = 0
	function s.Frames(list, color, fade)
		gen += 1
		local mine = gen
		task.spawn(function()
			cc.Enabled = true
			for _, f in list do
				if mine ~= gen or not cc.Parent then return end
				for key, v in FRAMES[f[1]] do cc[key] = v end
				task.wait(f[2])
			end
			if mine ~= gen or not cc.Parent then return end
			-- release: a short flash tinted by the rarity, fading
			cc.Brightness = 0.25; cc.Contrast = 0.1; cc.Saturation = 0.3; cc.TintColor = (color or WHITE):Lerp(WHITE, 0.4)
			tween(cc, fade or 0.3, { Brightness = 0, Contrast = 0, Saturation = 0, TintColor = WHITE })
		end)
	end

	function s.Impact(rarity)
		local col = colorOf(rarity)
		-- the darkness snaps off: the hit lands in full light
		tween(dim, 0.12, { Brightness = 0, Contrast = 0, Saturation = 0, TintColor = WHITE })
		tween(vig, 0.6, { ImageTransparency = 1 })
		if rarity >= 3 then
			lines.ImageColor3 = rarity >= 5 and WHITE or hot(col)
			lines.ImageTransparency = 0.05; lines.Size = UDim2.fromScale(1.05, 1.05)
			tween(lines, 0.5, { ImageTransparency = 1, Size = UDim2.fromScale(1.5, 1.5) })
			blur.Size = 8 + (rarity - 3) * 4
			tween(blur, 0.35, { Size = 0 })
		elseif rarity == 2 then
			blur.Size = 4; tween(blur, 0.25, { Size = 0 })
		end
		if rarity >= 5 then s.Frames({ { "black", 0.06 }, { "white", 0.05 }, { "black", 0.04 }, { "white", 0.04 } }, MYTH[1], 0.45)
		elseif rarity == 4 then s.Frames({ { "black", 0.06 }, { "white", 0.05 } }, col, 0.35)
		elseif rarity == 3 then s.Frames({ { "white", 0.05 } }, col, 0.3) end
	end

	function s.Clear()
		gen += 1
		conn:Disconnect()
		for _, x in { cc, dim, blur, layer } do x:Destroy() end
	end
	return s
end

return Wow
