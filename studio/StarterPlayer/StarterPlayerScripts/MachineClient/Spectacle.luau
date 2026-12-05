-- Spectacle: the big set pieces of a machine pull (CLIENT ONLY), on top of FxKit and Wow. Everything is made of
-- anchored blocks in the game's stud style (Plastic + MaterialVariant "Universal", Neon for the glowing bits) and moved
-- with BulkMoveTo, so nothing has to be uploaded.
--   Spectacle.Crystals(center, groundY, color, o) -> Rare: a ring of ice crystals bursts out of the floor around the
--                                                   machine, one after the other, then shatters (o.hold seconds later)
--   Spectacle.Meteor(o)                           -> Épique: a burning meteor falls from the sky onto o.target and explodes
--                                                   after o.duration seconds. Returns { Position() }
--   Spectacle.Dragons(o)                          -> Légendaire: a golden stud dragon / Mythique: a rainbow dragon + a night
--                                                   dragon. The floor cracks and shakes, the dragon bursts out with rocks,
--                                                   grabs the item (o.from), spirals up around the machine, roars and
--                                                   breathes fire at the top, dives and slams into the floor in front of
--                                                   the machine (o.dive), then pours back into its hole. YIELDS until gone.
--        o = { anchor, groundY, dir, side?, from, dive, rarity, carry(cf)?, onFrame(state, dt)?, onEvent(name, pos)?,
--              sound(name, pitch, volume, pos)? }   (side: Spectacle.FreeSide, the dragon comes out on that side)
--   Spectacle.FreeSide(anchorPart, dir)          -> the side of the machine AWAY from the base's tower (open view)
--        events: rumble, emerge, grab, roar, impact (dragon 1) and emerge2, roar2, impact2 (the Mythique night dragon)
--        state = { head = CFrame, phase = "rumble"|"emerge"|"spiral"|"apex"|"dive"|"drain", emerge = Vector3 }
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local RS = game:GetService("ReplicatedStorage")

local FxKit = require(RS:WaitForChild("Shared"):WaitForChild("FxKit"))
local T = require(RS.Shared:WaitForChild("TirageConfig"))
local Wow = require(script.Parent:WaitForChild("Wow"))

local Spectacle = {}
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local NK = NumberSequenceKeypoint.new
local function ns(...) local k, a = {}, { ... }; for i = 1, #a, 2 do table.insert(k, NK(a[i], a[i + 1])) end; return NumberSequence.new(k) end
local function cs(...) local k, a = {}, { ... }; for i = 1, #a, 2 do table.insert(k, ColorSequenceKeypoint.new(a[i], a[i + 1])) end; return ColorSequence.new(k) end
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local function rnd(a, b) return a + math.random() * (b - a) end
local function hot(c) return c:Lerp(WHITE, 0.55) end
local function tween(o, t, props, style, dir)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end
local function sampleSeq(seq, t)
	local kp = seq.Keypoints
	for i = 1, #kp - 1 do
		if t <= kp[i + 1].Time then return kp[i].Value:Lerp(kp[i + 1].Value, (t - kp[i].Time) / (kp[i + 1].Time - kp[i].Time)) end
	end
	return kp[#kp].Value
end

-- ---------------------------------------------------------------- helpers
local function sound(name, pitch, vol, pos)
	local def = T.Sons and T.Sons[name]
	if not def then return end
	local s = Instance.new("Sound")
	s.SoundId = def[1]; s.Volume = (def[2] or 0.6) * (vol or 1); s.PlaybackSpeed = (def[3] or 1) * (pitch or 1)
	s.RollOffMinDistance = 40; s.RollOffMaxDistance = 500
	local holder
	if pos then
		holder = Instance.new("Attachment"); holder.Name = "SpectacleSon"; holder.WorldPosition = pos; holder.Parent = workspace.Terrain
		s.Parent = holder
	else
		s.Parent = workspace
	end
	s:Play()
	task.delay(8, function() if holder then holder:Destroy() else s:Destroy() end end)
end

local function block(size, color, material, parent)
	local p = Instance.new("Part")
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.Size = size; p.Color = color
	p.Material = material or Enum.Material.Plastic
	if p.Material == Enum.Material.Plastic then p.MaterialVariant = "Universal" end
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function holderAt(pos, name)
	local h = block(Vector3.new(0.2, 0.2, 0.2), WHITE, Enum.Material.SmoothPlastic, workspace)
	h.Name = name or "SpectacleFx"; h.Transparency = 1; h.CFrame = typeof(pos) == "CFrame" and pos or CFrame.new(pos)
	return h
end

local function floorDecal(pos, size, tex, color, transparency, name)
	local p = holderAt(pos, name or "SpectacleSol")
	p.Size = Vector3.new(size, 0.05, size)
	local d = Instance.new("Decal"); d.Face = Enum.NormalId.Top; d.Texture = tex; d.Color3 = color; d.Transparency = transparency or 0; d.Parent = p
	return p, d
end

-- real floor height under a point (grass outside the bases is lower than their floor)
local function groundAt(pos, fallback)
	local hit = workspace:Raycast(pos + UP * 40, -UP * 90)
	return hit and Vector3.new(pos.X, hit.Position.Y, pos.Z) or Vector3.new(pos.X, fallback, pos.Z)
end

-- rocks (or ice shards) thrown out of a point, bouncing on the floor, then shrinking away
local ROCK = { rgb(112, 98, 88), rgb(138, 120, 100), rgb(92, 82, 78), rgb(160, 140, 115) }
local function rocks(at, groundY, n, k, accent, hSpeed, vSpeed, palette, material)
	local folder = Instance.new("Folder"); folder.Name = "SpectacleRochers"; folder.Parent = workspace
	local parts, vel, rot = {}, {}, {}
	palette = palette or ROCK
	for i = 1, n do
		local s = rnd(0.7, 1.8) * k
		local glow = accent and i % 5 == 0
		local p = block(Vector3.new(s, s * rnd(0.6, 1.1), s * rnd(0.8, 1.2)), glow and accent or palette[math.random(#palette)], glow and Enum.Material.Neon or material, folder)
		if material == Enum.Material.Glass then p.Transparency = 0.25 end
		p.CastShadow = true
		local a = rnd(0, math.pi * 2)
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		p.CFrame = CFrame.new(at + out * rnd(0.3, 2) * k + UP * 0.5) * CFrame.Angles(rnd(0, 6), rnd(0, 6), rnd(0, 6))
		vel[i] = out * rnd(hSpeed * 0.35, hSpeed) + UP * rnd(vSpeed * 0.45, vSpeed)
		rot[i] = Vector3.new(rnd(-9, 9), rnd(-9, 9), rnd(-9, 9))
		parts[i] = p
	end
	local t0 = os.clock()
	local conn
	conn = RunService.Heartbeat:Connect(function(dt)
		local cfs = table.create(n)
		for i, p in parts do
			local v = vel[i] - UP * 110 * dt
			local cf = p.CFrame
			local pos = cf.Position + v * dt
			local floor = groundY + p.Size.Y * 0.5
			if pos.Y < floor and v.Y < 0 then
				pos = Vector3.new(pos.X, floor, pos.Z); v = Vector3.new(v.X * 0.45, -v.Y * 0.3, v.Z * 0.45); rot[i] *= 0.4
			end
			vel[i] = v
			local r = rot[i] * dt
			cfs[i] = CFrame.new(pos) * cf.Rotation * CFrame.Angles(r.X, r.Y, r.Z)
		end
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		if os.clock() - t0 > 1.5 then
			conn:Disconnect()
			for _, p in parts do tween(p, 0.35, { Size = p.Size * 0.05 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In) end
			Debris:AddItem(folder, 0.4)
		end
	end)
	Debris:AddItem(folder, 3)
end

local function dust(at, k, n, color)
	local h = holderAt(at, "SpectaclePoussiere")
	local a = Instance.new("Attachment"); a.Parent = h
	local e = Instance.new("ParticleEmitter")
	e.Texture = FxKit.Tex.Smoke; e.Rate = 0; e.LightInfluence = 1; e.LightEmission = 0
	e.Color = ColorSequence.new(color or rgb(200, 182, 156)); e.Size = ns(0, 3 * k, 1, 10 * k); e.Transparency = ns(0, 0.2, 0.6, 0.5, 1, 1)
	e.Lifetime = NumberRange.new(1, 1.8); e.Speed = NumberRange.new(14 * k, 30 * k); e.SpreadAngle = Vector2.new(85, 85); e.Drag = 2.5
	e.Acceleration = UP * 4; e.Rotation = NumberRange.new(0, 360); e.RotSpeed = NumberRange.new(-40, 40)
	e.Parent = a
	e:Emit(n or 26)
	Debris:AddItem(h, 2.2)
end

-- the floor opens: dark hole + glowing cracks, rocks, dust, shock ring. Returns close(after) to fade the hole
local function eruption(ground, color, k, nRocks)
	local hole, holeD = floorDecal(ground + UP * 0.07, 12 * k, FxKit.Tex.GroundHalo, BLACK, 0, "SpectacleTrou")
	local crack, crackD = floorDecal(ground + UP * 0.09, 24 * k, Wow.Tex.Cracks, hot(color), 0, "SpectacleFissures")
	rocks(ground, ground.Y, nRocks or 16, k, color, 34, 58)
	dust(ground + UP, k, 28)
	FxKit.GroundRing(ground + UP * 0.12, color, 32 * k, 0.6)
	Debris:AddItem(hole, 12); Debris:AddItem(crack, 12)
	return function(after)
		task.delay(after or 1.5, function()
			tween(holeD, 1.2, { Transparency = 1 }); tween(crackD, 1.2, { Transparency = 1 })
			Debris:AddItem(hole, 1.3); Debris:AddItem(crack, 1.3)
		end)
	end
end

-- ---------------------------------------------------------------- Rare: ice crystals out of the floor
function Spectacle.Crystals(center, groundY, color, o)
	o = o or {}
	local n, r = o.count or 12, o.radius or 7.5
	-- with o.dir the ring is an ellipse around the (wide) machine: o.radius along it, o.across across it
	local ax = o.dir and Vector3.new(-o.dir.Z, 0, o.dir.X) or Vector3.xAxis
	local az = o.dir or Vector3.zAxis
	local rx, rz = o.across or r, r
	local folder = Instance.new("Folder"); folder.Name = "SpectacleCristaux"; folder.Parent = workspace
	local ice = color:Lerp(WHITE, 0.5)
	local list, allParts = {}, {}
	for i = 1, n do
		local a = (i / n) * math.pi * 2 + rnd(-0.12, 0.12)
		local off = ax * math.cos(a) * rx + az * math.sin(a) * rz
		local dir = off.Unit
		local g = groundAt(Vector3.new(center.X, groundY, center.Z) + off + dir * rnd(-0.8, 0.8), groundY)
		local h, w = rnd(5, 9.5) * (o.scale or 1), rnd(1.3, 2.1) * (o.scale or 1)
		local axis = CFrame.new(g) * CFrame.fromAxisAngle(Vector3.new(-dir.Z, 0, dir.X), -rnd(0.2, 0.45)) * CFrame.Angles(0, rnd(0, 6), 0)
		local c = { axis = axis, h = h, delay = (i - 1) * 0.028, parts = {}, offs = {} }
		local function add(size, off, col, mat, tr)
			local p = block(size, col, mat, folder)
			p.Transparency = tr or 0
			if mat == Enum.Material.Glass then p.Reflectance = 0.15 end
			table.insert(c.parts, p); table.insert(c.offs, off); table.insert(allParts, p)
		end
		add(Vector3.new(w, h, w), CFrame.new(0, h / 2, 0) * CFrame.Angles(0, math.pi / 4, 0), ice, Enum.Material.Glass, 0.3)
		add(Vector3.new(w * 0.72, w * 0.72, w * 0.72), CFrame.new(0, h, 0) * CFrame.Angles(math.pi / 4, 0, math.pi / 4), ice, Enum.Material.Glass, 0.3)
		add(Vector3.new(w * 0.42, h * 0.85, w * 0.42), CFrame.new(0, h * 0.45, 0), hot(color), Enum.Material.Neon, 0)
		table.insert(list, c)
	end
	local function cframes(t)
		local cfs = {}
		for _, c in list do
			local e = math.clamp((t - c.delay) / 0.2, 0, 1)
			local y = -(c.h + 0.6) * (1 - TweenService:GetValue(e, Enum.EasingStyle.Back, Enum.EasingDirection.Out))
			for j, off in c.offs do table.insert(cfs, c.axis * CFrame.new(0, y, 0) * off) end
		end
		return cfs
	end
	workspace:BulkMoveTo(allParts, cframes(0), Enum.BulkMoveMode.FireCFrameChanged)
	sound("Cristal", 1.15, 0.7, center)
	local t0 = os.clock()
	local popped = {}
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		workspace:BulkMoveTo(allParts, cframes(t), Enum.BulkMoveMode.FireCFrameChanged)
		for i, c in list do
			if not popped[i] and t >= c.delay then
				popped[i] = true
				dust(c.axis.Position + UP * 0.5, 0.35, 5, rgb(225, 240, 255))
			end
		end
		if t > 0.6 then conn:Disconnect() end
	end)
	-- shatter
	task.delay(o.hold or 1.1, function()
		sound("Cristal", 0.9, 1, center)
		for i, c in list do
			if i % 2 == 1 then
				rocks(c.axis.Position + UP * c.h * 0.5, groundY, 4, 0.55, nil, 16, 22, { ice, hot(color), WHITE }, Enum.Material.Glass)
			end
			for _, p in c.parts do tween(p, 0.16, { Size = p.Size * 0.1, Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In) end
		end
		FxKit.GroundRing(Vector3.new(center.X, groundY + 0.12, center.Z), color, r * 3.2, 0.45)
		Debris:AddItem(folder, 0.25)
	end)
	Debris:AddItem(folder, (o.hold or 1.1) + 1)
end

-- ---------------------------------------------------------------- Épique: a meteor falls on the item
function Spectacle.Meteor(o)
	local D = o.dir
	local S = Vector3.new(-D.Z, 0, D.X)
	local target, col, duration = o.target, o.color, o.duration or 1.2
	local start = o.start or (target - D * 46 + S * 24 + UP * 70)
	local model = Instance.new("Model"); model.Name = "SpectacleMeteore"
	local core = block(Vector3.new(3.4, 3.4, 3.4), rgb(58, 44, 62), nil, model); core.Name = "Coeur"
	model.PrimaryPart = core
	for i, off in { Vector3.new(1.5, 0.6, 0.2), Vector3.new(-1.3, 1.1, -0.6), Vector3.new(0.3, -1.5, 1.0), Vector3.new(-0.7, -0.5, -1.6), Vector3.new(0.9, 1.4, 1.2) } do
		local b = block(Vector3.new(rnd(1.6, 2.4), rnd(1.6, 2.4), rnd(1.6, 2.4)), i % 2 == 0 and rgb(86, 64, 82) or rgb(44, 34, 52), nil, model)
		b.CFrame = CFrame.new(off) * CFrame.Angles(rnd(0, 3), rnd(0, 3), rnd(0, 3))
	end
	for i = 1, 4 do
		local b = block(Vector3.new(0.3, rnd(2, 2.8), rnd(2, 2.8)), hot(col), Enum.Material.Neon, model)
		b.CFrame = CFrame.Angles(0, i * math.pi / 2, rnd(-0.5, 0.5)) * CFrame.new(1.55, 0, 0)
	end
	core.CFrame = CFrame.new()
	model:PivotTo(CFrame.new(start))
	local a0 = Instance.new("Attachment"); a0.Position = Vector3.new(0, 2.2, 0); a0.Parent = core
	local a1 = Instance.new("Attachment"); a1.Position = Vector3.new(0, -2.2, 0); a1.Parent = core
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0; trail.Attachment1 = a1; trail.FaceCamera = true; trail.Lifetime = 0.45; trail.LightEmission = 0.6
	trail.Texture = Wow.Tex.Streak; trail.Color = ColorSequence.new(WHITE, col); trail.Transparency = ns(0, 0, 1, 1)
	trail.WidthScale = ns(0, 1.6, 1, 0.2); trail.Parent = core
	local fire = Instance.new("ParticleEmitter")
	fire.Texture = FxKit.Tex.Fire; fire.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4; fire.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	fire.FlipbookFramerate = NumberRange.new(30); fire.Rate = 140; fire.Lifetime = NumberRange.new(0.3, 0.55)
	fire.Speed = NumberRange.new(2, 6); fire.SpreadAngle = Vector2.new(180, 180); fire.Size = ns(0, 5.5, 1, 1.5)
	fire.Color = cs(0, WHITE, 0.3, hot(col), 0.7, col, 1, rgb(60, 20, 80)); fire.LightEmission = 0.35; fire.Brightness = 3
	fire.LightInfluence = 0; fire.Rotation = NumberRange.new(0, 360); fire.RotSpeed = NumberRange.new(-90, 90); fire.ZOffset = 1
	fire.Parent = core
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = FxKit.Tex.Smoke; smoke.Rate = 50; smoke.Lifetime = NumberRange.new(0.9, 1.5); smoke.Speed = NumberRange.new(0, 2)
	smoke.SpreadAngle = Vector2.new(180, 180); smoke.Size = ns(0, 3, 1, 9); smoke.Transparency = ns(0, 0.35, 1, 1)
	smoke.Color = ColorSequence.new(rgb(70, 50, 80)); smoke.LightInfluence = 1; smoke.Rotation = NumberRange.new(0, 360)
	smoke.Parent = core
	local light = Instance.new("PointLight"); light.Color = hot(col); light.Range = 40; light.Brightness = 6; light.Shadows = false; light.Parent = core
	model.Parent = workspace
	sound("Whoosh", 0.45, 1.4, start:Lerp(target, 0.6))
	local ctl = {}
	local pos = start
	function ctl.Position() return pos end
	task.spawn(function()
		local t0 = os.clock()
		while true do
			local f = math.min((os.clock() - t0) / duration, 1)
			pos = start:Lerp(target, f * f)
			model:PivotTo(CFrame.new(pos) * CFrame.Angles(f * 9, f * 6, 0))
			if f >= 1 then break end
			RunService.RenderStepped:Wait()
		end
		-- boom
		fire.Enabled = false; smoke.Enabled = false; trail.Enabled = false
		for _, p in model:GetDescendants() do if p:IsA("BasePart") then p.Transparency = 1 end end
		light.Enabled = false
		Debris:AddItem(model, 1.6)
		local g = groundAt(target, o.groundY or target.Y - 5)
		FxKit.Explosion(target, col, 1.3)
		rocks(target, g.Y, 14, 1, col, 30, 40, { rgb(58, 44, 62), rgb(86, 64, 82), rgb(44, 34, 52) })
		dust(g + UP, 1, 22, rgb(150, 120, 170))
		sound("Meteore", 1, 1.3, target)
		if o.onImpact then o.onImpact() end
	end)
	return ctl
end

-- ---------------------------------------------------------------- dragons
local PALETTES = {
	Or = { body = rgb(255, 184, 36), dark = rgb(222, 120, 22), belly = rgb(255, 238, 170), fin = rgb(232, 48, 38), horn = rgb(255, 248, 225),
		eye = rgb(255, 246, 140), glow = rgb(255, 196, 70), fire = cs(0, rgb(255, 252, 214), 0.35, rgb(255, 176, 40), 1, rgb(214, 40, 20)) },
	Arc = { rainbow = true, belly = rgb(255, 246, 255), fin = rgb(255, 255, 255), finNeon = true, horn = rgb(255, 214, 80),
		eye = rgb(255, 255, 255), glow = rgb(255, 120, 220), fire = cs(0, WHITE, 0.3, rgb(255, 79, 216), 0.65, rgb(54, 209, 255), 1, rgb(180, 92, 255)) },
	Nuit = { body = rgb(66, 40, 136), dark = rgb(38, 22, 86), belly = rgb(150, 122, 255), fin = rgb(54, 209, 255), finNeon = true, horn = rgb(225, 240, 255),
		eye = rgb(54, 209, 255), glow = rgb(54, 209, 255), fire = cs(0, WHITE, 0.35, rgb(54, 209, 255), 1, rgb(120, 60, 255)) },
}
local N_SEG = 22

local function at(x, y, z, rx, ry, rz) return CFrame.new(x, y, z) * CFrame.Angles(rx or 0, ry or 0, rz or 0) end

local function newDragon(pal, k, name)
	local d = { k = k, pieces = {}, parts = {}, gap = 2.25 * k, headBack = 1.4 * k }
	d.len = d.headBack + N_SEG * d.gap
	local model = Instance.new("Model"); model.Name = name or "Dragon"
	d.model = model
	local function add(group, size, off, color, mat, extra)
		local p = block(size * k, color, mat, model)
		local e = { p = p, g = group, off = CFrame.new(off.Position * k) * off.Rotation }
		if extra then for key, v in extra do e[key] = v end end
		table.insert(d.pieces, e); table.insert(d.parts, p)
		return p
	end
	local finMat = pal.finNeon and Enum.Material.Neon or nil
	local glints = {}
	-- body: 22 rings, the last half tapers to the tail
	for i = 1, N_SEG do
		local f = i / N_SEG
		local s = f < 0.5 and 1 or 1 - (f - 0.5) / 0.5 * 0.66
		local body = pal.rainbow and sampleSeq(T.Rainbow, (i - 1) / N_SEG) or pal.body
		local dark = pal.rainbow and body:Lerp(BLACK, 0.22) or pal.dark
		local core = add(i, Vector3.new(3, 2.6, 2.7) * s, at(0, 0, 0), body)
		core.CastShadow = true
		add(i, Vector3.new(2.2, 0.6, 2.5) * s, at(0, -1.3 * s, 0), pal.belly)
		add(i, Vector3.new(0.5, 1.5, 1.5) * s, at(0, 1.45 * s, 0.25 * s, math.pi / 4, 0, 0), pal.fin, finMat)
		if i % 2 == 0 then
			add(i, Vector3.new(0.35, 1.5, 1.9) * s, at(1.55 * s, 0.25 * s, 0), dark)
			add(i, Vector3.new(0.35, 1.5, 1.9) * s, at(-1.55 * s, 0.25 * s, 0), dark)
		end
		if i == 3 or i == 12 then -- legs with claws, swinging
			for side = -1, 1, 2 do
				local ex = { hip = Vector3.new(1.4 * side, -0.6, 0) * k, phase = i + (side > 0 and 0 or math.pi) }
				add(i, Vector3.new(1.0, 2.2, 1.0), at(2.0 * side, -1.4, 0, 0, 0, 0.5 * side), body, nil, ex)
				add(i, Vector3.new(1.5, 0.6, 1.9), at(2.6 * side, -2.6, -0.4), dark, nil, ex)
				for c = -1, 1 do add(i, Vector3.new(0.3, 0.3, 0.8), at(2.6 * side + c * 0.5, -2.7, -1.6), pal.horn, nil, ex) end
			end
		end
		if i % 4 == 1 then table.insert(glints, core) end
		if i == N_SEG then -- flaming tail tuft
			for j = -1, 1 do add(i, Vector3.new(0.5, 2.6, 0.5) * 0.8, at(j * 0.5, 0.5, 1.3, 0.9, 0, j * 0.4), pal.fin, finMat) end
			d.tail = core
		end
	end
	-- head (local frame: -Z forward, origin at the neck)
	local H, J = "head", "jaw"
	local hb = pal.rainbow and sampleSeq(T.Rainbow, 0) or pal.body
	local hd = pal.rainbow and hb:Lerp(BLACK, 0.22) or pal.dark
	add(H, Vector3.new(3.8, 3.0, 3.6), at(0, 0.3, -1.3), hb).CastShadow = true -- skull
	add(H, Vector3.new(3.0, 1.6, 3.4), at(0, -0.1, -4.4), hb) -- snout
	add(H, Vector3.new(2.2, 0.6, 3.2), at(0, 0.9, -4.1), hd) -- bridge
	add(H, Vector3.new(3.2, 1.3, 1.1), at(0, 0.25, -6.5), hb) -- nose
	add(H, Vector3.new(2.4, 0.3, 4.0), at(0, -0.95, -4.5), rgb(90, 20, 30)) -- inside of the mouth
	for sx = -1, 1, 2 do
		add(H, Vector3.new(0.6, 0.45, 0.2), at(0.8 * sx, 0.55, -7.1), BLACK) -- nostril
		add(H, Vector3.new(1.6, 0.7, 2.1), at(1.15 * sx, 2.0, -1.9, 0, 0, 0.28 * sx), hd) -- angry brow
		add(H, Vector3.new(0.3, 0.85, 1.1), at(1.93 * sx, 1.0, -2.3), pal.eye, Enum.Material.Neon) -- eye
		add(H, Vector3.new(0.12, 0.65, 0.35), at(2.1 * sx, 1.0, -2.45), BLACK) -- pupil
		add(H, Vector3.new(0.4, 1.9, 2.3), at(2.05 * sx, -0.3, -0.6, 0, 0, -0.45 * sx), pal.fin, finMat) -- cheek fin
		add(H, Vector3.new(0.7, 0.7, 3.4), at(1.2 * sx, 2.7, 0.9, -0.55, 0.22 * sx, 0), pal.horn) -- antler
		add(H, Vector3.new(0.5, 0.5, 2.0), at(1.6 * sx, 3.9, 3.0, -0.95, 0.25 * sx, 0), pal.horn)
		add(H, Vector3.new(0.45, 1.6, 0.45), at(1.3 * sx, 3.6, 0.6, 0.3, 0, 0.2 * sx), pal.horn)
		for z = 0, 3 do add(H, Vector3.new(0.35, 0.7, 0.35), at(1.25 * sx, -1.15, -3.1 - z), WHITE) end -- teeth
		add(H, Vector3.new(0.45, 1.2, 0.45), at(1.15 * sx, -1.4, -6.7), WHITE) -- fang
	end
	for j = 0, 6 do -- mane
		local a = math.rad(-105 + j * 35)
		add(H, Vector3.new(0.6, 2.4, 0.6), at(math.sin(a) * 2.0, 0.3 + math.cos(a) * 1.9, 0.7) * CFrame.Angles(0, 0, -a) * CFrame.Angles(0.7, 0, 0), pal.fin, finMat)
	end
	d.hinge = Vector3.new(0, -0.9, -1.8) * k
	add(J, Vector3.new(2.7, 0.8, 4.8), at(0, -1.55, -4.6), hb) -- lower jaw
	add(J, Vector3.new(2.0, 0.5, 4.2), at(0, -2.05, -4.3), pal.belly)
	add(J, Vector3.new(1.1, 0.25, 3.2), at(0, -1.1, -4.2), rgb(210, 50, 70)) -- tongue
	for sx = -1, 1, 2 do for z = 0, 2 do add(J, Vector3.new(0.35, 0.6, 0.35), at(1.05 * sx, -0.95, -3.6 - z * 1.1), WHITE) end end
	for z = 0, 2 do add(J, Vector3.new(0.5, 1.7, 0.5), at(0, -2.6, -3.0 - z, 0.5, 0, 0), pal.belly) end -- beard
	-- whiskers (beams that wave), fire breath, lights
	local wh = add(H, Vector3.new(0.2, 0.2, 0.2), at(0, 0, 0), WHITE)
	wh.Transparency = 1; wh.Name = "Moustaches"
	d.whiskers = {}
	for sx = -1, 1, 2 do
		local a0 = Instance.new("Attachment"); a0.Position = Vector3.new(1.5 * sx, 0.2, -6.6) * k; a0.Parent = wh
		local a1 = Instance.new("Attachment"); a1.Position = Vector3.new(7.5 * sx, -3, -1.5) * k; a1.Parent = wh
		local b = Instance.new("Beam")
		b.Attachment0 = a0; b.Attachment1 = a1; b.FaceCamera = true; b.Segments = 12
		b.Width0 = 0.4 * k; b.Width1 = 0.08 * k; b.Color = ColorSequence.new(pal.fin, pal.horn)
		b.LightEmission = pal.finNeon and 0.6 or 0; b.LightInfluence = pal.finNeon and 0 or 1; b.Transparency = NumberSequence.new(0)
		b.Parent = wh
		table.insert(d.whiskers, b)
	end
	local breath = add(H, Vector3.new(0.3, 0.3, 0.3), at(0, -0.6, -7.4), WHITE)
	breath.Transparency = 1; breath.Name = "Souffle"
	local fe = Instance.new("ParticleEmitter")
	fe.Texture = FxKit.Tex.Fire; fe.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4; fe.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	fe.FlipbookFramerate = NumberRange.new(24); fe.EmissionDirection = Enum.NormalId.Front; fe.Rate = 0
	fe.Speed = NumberRange.new(60, 90); fe.SpreadAngle = Vector2.new(11, 11); fe.Lifetime = NumberRange.new(0.45, 0.7)
	fe.Size = ns(0, 1.2 * k, 0.35, 5 * k, 1, 9 * k); fe.Transparency = ns(0, 0.05, 0.7, 0.35, 1, 1); fe.Color = pal.fire
	fe.LightEmission = 0.35; fe.Brightness = 2.5; fe.LightInfluence = 0; fe.Drag = 1.2; fe.Acceleration = UP * 10
	fe.Rotation = NumberRange.new(0, 360); fe.RotSpeed = NumberRange.new(-120, 120); fe.ZOffset = 1
	fe.Parent = breath
	d.breath = fe
	local bl = Instance.new("PointLight"); bl.Color = pal.glow; bl.Range = 0; bl.Brightness = 8; bl.Shadows = false; bl.Parent = breath
	d.breathLight = bl
	local hl = Instance.new("PointLight"); hl.Color = pal.glow; hl.Range = 18; hl.Brightness = 2; hl.Shadows = false; hl.Parent = wh
	local tf = Instance.new("ParticleEmitter")
	tf.Texture = FxKit.Tex.Fire; tf.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4; tf.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	tf.FlipbookFramerate = NumberRange.new(30); tf.EmissionDirection = Enum.NormalId.Back; tf.Rate = 30
	tf.Speed = NumberRange.new(3, 7); tf.SpreadAngle = Vector2.new(25, 25); tf.Lifetime = NumberRange.new(0.3, 0.45)
	tf.Size = ns(0, 1.8 * k, 1, 0.4 * k); tf.Color = pal.fire; tf.LightEmission = 0.3; tf.Brightness = 2; tf.LightInfluence = 0
	tf.Rotation = NumberRange.new(0, 360); tf.Parent = d.tail
	for _, g in glints do
		local e = Instance.new("ParticleEmitter")
		e.Texture = FxKit.Tex.Glint; e.Rate = 6; e.Lifetime = NumberRange.new(0.6, 1.1); e.Speed = NumberRange.new(0, 2)
		e.SpreadAngle = Vector2.new(180, 180); e.Size = ns(0, 1.1 * k, 1, 0); e.Color = ColorSequence.new(WHITE, pal.glow)
		e.LightEmission = 0.6; e.Brightness = 2; e.LightInfluence = 0; e.Rotation = NumberRange.new(0, 360); e.Parent = g
	end
	d.mouth = CFrame.new(Vector3.new(0, -1.5, -7.9) * k)
	return d
end

-- one position of the whole dragon along a path; returns the head CFrame
local function placeDragon(d, path, uHead, t, jaw)
	local k = d.k
	local function frame(u)
		local pos, tg, up = path.at(u)
		local right = tg:Cross(up)
		pos += right * math.sin(u * 0.15 - t * 5) * 0.5 * k
		return CFrame.fromMatrix(pos, right, up, -tg)
	end
	local headCF = frame(uHead)
	local jawCF = headCF * CFrame.new(d.hinge) * CFrame.Angles(-jaw, 0, 0) * CFrame.new(-d.hinge)
	local frames, cfs = {}, table.create(#d.pieces)
	for idx, e in d.pieces do
		local g = e.g
		local base
		if g == "head" then base = headCF
		elseif g == "jaw" then base = jawCF
		else
			base = frames[g]
			if not base then base = frame(uHead - d.headBack - (g - 0.5) * d.gap); frames[g] = base end
		end
		if e.hip then base = base * CFrame.new(e.hip) * CFrame.Angles(math.sin(t * 7 + e.phase) * 0.6, 0, 0) * CFrame.new(-e.hip) end
		cfs[idx] = base * e.off
	end
	workspace:BulkMoveTo(d.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	local w = math.sin(t * 5)
	for i, b in d.whiskers do b.CurveSize0 = 2.5 * k * w * (i == 1 and 1 or -1); b.CurveSize1 = -2 * k * math.sin(t * 5 + 1.2) end
	return headCF
end

-- centripetal Catmull-Rom through the points, sampled every ~0.6 stud: arc length + smooth "up" (banks towards axis)
local function buildPath(points, upHint, axis)
	local n = #points
	local P = { points[1] * 2 - points[2] }
	for _, p in points do table.insert(P, p) end
	table.insert(P, points[n] * 2 - points[n - 1])
	local pos, knots = {}, {}
	for i = 2, #P - 2 do
		local p0, p1, p2, p3 = P[i - 1], P[i], P[i + 1], P[i + 2]
		local t0 = 0
		local t1 = t0 + math.max((p1 - p0).Magnitude ^ 0.5, 1e-3)
		local t2 = t1 + math.max((p2 - p1).Magnitude ^ 0.5, 1e-3)
		local t3 = t2 + math.max((p3 - p2).Magnitude ^ 0.5, 1e-3)
		knots[i - 1] = #pos + 1
		local m = math.max(2, math.ceil((p2 - p1).Magnitude / 0.6))
		for j = 0, m - 1 do
			local t = t1 + (t2 - t1) * j / m
			local A1 = p0 * ((t1 - t) / (t1 - t0)) + p1 * ((t - t0) / (t1 - t0))
			local A2 = p1 * ((t2 - t) / (t2 - t1)) + p2 * ((t - t1) / (t2 - t1))
			local A3 = p2 * ((t3 - t) / (t3 - t2)) + p3 * ((t - t2) / (t3 - t2))
			local B1 = A1 * ((t2 - t) / (t2 - t0)) + A2 * ((t - t0) / (t2 - t0))
			local B2 = A2 * ((t3 - t) / (t3 - t1)) + A3 * ((t - t1) / (t3 - t1))
			table.insert(pos, B1 * ((t2 - t) / (t2 - t1)) + B2 * ((t - t1) / (t2 - t1)))
		end
	end
	knots[n] = #pos + 1
	table.insert(pos, points[n])
	local cum = { 0 }
	for i = 2, #pos do cum[i] = cum[i - 1] + (pos[i] - pos[i - 1]).Magnitude end
	local tan, up = {}, {}
	local prev = upHint
	for i = 1, #pos do
		local tg = pos[math.min(#pos, i + 1)] - pos[math.max(1, i - 1)]
		tg = tg.Magnitude > 1e-4 and tg.Unit or (tan[i - 1] or UP)
		tan[i] = tg
		local want = UP
		if axis then
			local inward = (axis - pos[i]) * FLAT
			if inward.Magnitude > 2 then want = (UP + inward.Unit * 0.8 * (1 - math.abs(tg.Y))).Unit end
		end
		local w = want - tg * want:Dot(tg)
		local p = prev - tg * prev:Dot(tg)
		p = p.Magnitude > 1e-3 and p.Unit or (w.Magnitude > 1e-3 and w.Unit or tg:Cross(Vector3.xAxis).Unit)
		local target = w.Magnitude > 0.3 and w.Unit or p
		local u = p:Lerp(target, 0.08)
		u -= tg * u:Dot(tg)
		u = u.Magnitude > 1e-4 and u.Unit or p
		up[i] = u; prev = u
	end
	local path = { length = cum[#cum], knotU = {} }
	for i, si in knots do path.knotU[i] = cum[si] end
	function path.at(u)
		u = math.clamp(u, 0, path.length)
		local lo, hi = 1, #cum
		while hi - lo > 1 do local mid = (lo + hi) // 2; if cum[mid] <= u then lo = mid else hi = mid end end
		local seg = cum[hi] - cum[lo]
		local a = seg > 0 and (u - cum[lo]) / seg or 0
		local tg = tan[lo]:Lerp(tan[hi], a)
		tg = tg.Magnitude > 1e-4 and tg.Unit or tan[lo]
		local uv = up[lo]:Lerp(up[hi], a)
		uv -= tg * uv:Dot(tg)
		uv = uv.Magnitude > 1e-4 and uv.Unit or up[lo]
		return pos[lo]:Lerp(pos[hi], a), tg, uv
	end
	return path
end

-- speed (studs/s) along the path: linear between keys { u, speed }
local function speedAt(keys, u)
	if u <= keys[1][1] then return keys[1][2] end
	for i = 1, #keys - 1 do
		local a, b = keys[i], keys[i + 1]
		if u <= b[1] then return a[2] + (b[2] - a[2]) * (u - a[1]) / math.max(b[1] - a[1], 1e-3) end
	end
	return keys[#keys][2]
end

function Spectacle.FreeSide(anchor, dir)
	local side = Vector3.new(-dir.Z, 0, dir.X)
	local base = anchor and anchor.Parent and anchor.Parent.Parent
	local tower = base and base:FindFirstChild("TowerAnchor")
	if tower and tower:IsA("BasePart") and (tower.Position - anchor.Position):Dot(side) > 0 then side = -side end
	return side
end

function Spectacle.Dragons(o)
	local rar = o.rarity or 4
	local mythic = rar >= 5
	local k = mythic and 1.35 or 1.5
	local D = o.dir
	local S = o.side or Vector3.new(-D.Z, 0, D.X)
	local Ag = Vector3.new(o.anchor.X, o.groundY, o.anchor.Z)
	local Cc = Ag + D * 2 + S * 3
	local from = o.from
	local diveAt = o.dive or (Ag + D * 9)
	local function snd(name, pitch, vol, pos) if o.sound then o.sound(name, pitch, vol, pos) else sound(name, pitch, vol, pos) end end
	local function event(name, pos) if o.onEvent then task.spawn(o.onEvent, name, pos) end end

	-- route: up out of the floor beside the machine, through the item, 1 turn around the machine while climbing,
	-- apex behind it, over the top, straight down in front of it, and back under the floor
	local function route(mirror, len)
		local function m(p) if not mirror then return p end; local r = p - Cc; return Cc + Vector3.new(-r.X, r.Y, -r.Z) end
		local E = groundAt(m(Ag + S * 17 + D * 5), o.groundY)
		local dv = mirror and groundAt(m(diveAt), o.groundY) or diveAt
		local pts, idx = {}, {}
		local function add(p, name) table.insert(pts, p); if name then idx[name] = #pts end end
		add(E - UP * (len + 14)); add(E - UP * 6, "under")
		add(E + UP * 8 + m(Ag + D * 0.5) - m(Ag)); add(E + UP * 15 + (m(Ag - S * 4 + D) - m(Ag)))
		if not mirror then
			add(from + S * 6 + UP * 3); add(from + UP * 1.5 * k, "grab"); add(from - S * 8 - D * 2 + UP * 3)
		else
			add(m(from + S * 6 + UP * 6)); add(m(from + UP * 5), "grab"); add(m(from - S * 8 - D * 2 + UP * 6))
		end
		for j = 1, 9 do
			local a = math.pi + j * math.pi / 4
			add(m(Cc + (S * math.cos(a) + D * math.sin(a)) * 18 + UP * (10 + j * 4.2)))
		end
		add(m(Cc - D * 13 + UP * 56), "apex"); add(m(Cc - D * 2 + UP * 61)); add(m(Cc + D * 6 + UP * 46))
		add(dv + UP * 20 - (m(Ag + D) - m(Ag))); add(dv + UP * 6); add(dv, "impact")
		add(dv - UP * 7 + (m(Ag + D * 1.5) - m(Ag))); add(dv - UP * (len + 24) + (m(Ag + D * 3) - m(Ag)))
		local path = buildPath(pts, (m(Ag + D) - m(Ag)), Cc)
		local U = path.knotU
		path.E, path.dive = E, dv
		path.u = {}
		for name, i in idx do path.u[name] = U[i] end
		path.keys = {
			{ 0, 90 }, { path.u.under, 70 }, { path.u.grab - 8, 38 }, { path.u.grab + 10, 64 },
			{ path.u.apex - 26, 64 }, { path.u.apex - 5, 20 }, { path.u.apex + 9, 20 }, { path.u.apex + 34, 72 },
			{ path.u.impact - 12, 130 }, { path.length, 130 },
		}
		return path
	end

	local dragons = {}
	local function spawn(pal, mirror, delay, tag)
		local d = newDragon(pal, k, "Dragon" .. tag)
		d.path = route(mirror, d.len)
		d.u = d.path.u.under - 8.5 * k -- the snout just under the floor, the body deep below
		d.delay, d.tag, d.jaw, d.fx = delay, tag, 0.1, {}
		placeDragon(d, d.path, d.u, 0, d.jaw)
		d.model.Parent = workspace
		table.insert(dragons, d)
		return d
	end
	local main = spawn(mythic and PALETTES.Arc or PALETTES.Or, false, 0, "")
	if mythic then spawn(PALETTES.Nuit, true, 0.45, "2") end
	local color = mythic and rgb(255, 79, 216) or rgb(255, 200, 50)

	-- 0) the floor shakes and cracks where it will come out
	local cracks = {}
	for _, d in dragons do
		local p, dec = floorDecal(d.path.E + UP * 0.1, 4, Wow.Tex.Cracks, hot(color), 0.6, "SpectacleFissuresAvant")
		tween(p, 0.8, { Size = Vector3.new(20 * k, 0.05, 20 * k) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		tween(dec, 0.8, { Transparency = 0 })
		table.insert(cracks, p)
		dust(d.path.E + UP, 0.5, 8)
	end
	event("rumble", main.path.E)
	if o.onFrame then o.onFrame({ head = CFrame.new(main.path.E), phase = "rumble", emerge = main.path.E }, 0) end
	snd("Terrier", 0.8, 1.3, main.path.E)
	local tw0 = os.clock()
	while os.clock() - tw0 < 0.8 do
		local dt = RunService.RenderStepped:Wait()
		if o.onFrame then o.onFrame({ head = CFrame.new(main.path.E), phase = "rumble", emerge = main.path.E }, dt) end
	end
	for _, p in cracks do Debris:AddItem(p, 0.05) end

	-- 1) flight
	local t0 = os.clock()
	local carrying = false
	while true do
		local dt = RunService.RenderStepped:Wait()
		local t = os.clock() - t0
		local alive = false
		for _, d in dragons do
			if not d.gone then
				alive = true
				local pu = d.path.u
				if t >= d.delay then d.u += speedAt(d.path.keys, d.u) * dt end
				-- jaw: slow breathing, wide open while roaring
				local want = d.fx.roarUntil and t < d.fx.roarUntil and 0.8 or (d == main and carrying and 0.12 or 0.12 + 0.1 * math.sin(t * 3))
				d.jaw += (want - d.jaw) * math.min(1, dt * 14)
				local head = placeDragon(d, d.path, d.u, t, d.jaw)
				d.headCF = head
				local tag = d.tag
				if not d.fx.emerged and head.Position.Y > d.path.E.Y - 2 then
					d.fx.emerged = true
					d.fx.closeHole = eruption(d.path.E, color, k, 18)
					snd("Rochers", 1, 1.4, d.path.E); snd(tag == "" and "Rugissement" or "Rugissement2", 1, 1.1, d.path.E)
					event("emerge" .. tag, d.path.E)
				end
				if d == main and not d.fx.grabbed and d.u >= pu.grab - 7.9 * k then
					d.fx.grabbed = true; carrying = true
					snd("Grondement", 1.2, 0.8, from)
					event("grab", from)
				end
				if not d.fx.roared and d.u >= pu.apex - 8 then
					d.fx.roared = true; d.fx.roarUntil = t + 1.15
					d.breath.Rate = 160; d.breathLight.Range = 34
					snd(tag == "" and "Rugissement" or "Rugissement2", 0.85, 1.5, head.Position); snd("Grondement", 0.7, 1, head.Position)
					snd("Souffle", 1, 1.2, head.Position)
					event("roar" .. tag, head.Position)
					task.delay(1.05, function() d.breath.Rate = 0; tween(d.breathLight, 0.3, { Range = 0 }) end)
				end
				if not d.fx.impacted and d.u >= pu.impact - 6 * k then
					d.fx.impacted = true
					local close = eruption(d.path.dive, color, k * 1.15, 22)
					close(2.2)
					snd("Rochers", 0.85, 1.6, d.path.dive); snd("GrosImpact", 0.75, 1.3, d.path.dive)
					if d == main then carrying = false end
					event("impact" .. tag, d.path.dive)
				end
				if d == main and carrying and o.carry then o.carry(head * d.mouth) end
				if d.u - d.len > pu.impact + 3 then
					d.gone = true
					if d.fx.closeHole then d.fx.closeHole(0.2) end
					d.model:Destroy()
				end
			end
		end
		if o.onFrame and main.headCF then
			local pu, u = main.path.u, main.u
			local phase = u < pu.grab and "emerge" or u < pu.apex - 12 and "spiral" or u < pu.apex + 14 and "apex" or u < pu.impact - 6 * k and "dive" or "drain"
			o.onFrame({ head = main.headCF, phase = phase, emerge = main.path.E, dive = main.path.dive }, dt)
		end
		if not alive or t > 14 then break end
	end
	for _, d in dragons do if d.model.Parent then d.model:Destroy() end end
	event("gone")
end

-- previews in Edit mode (execute_luau): build a dragon and pose it along a path
Spectacle.Debug = { NewDragon = newDragon, Place = placeDragon, Path = buildPath, Palettes = PALETTES }

return Spectacle
