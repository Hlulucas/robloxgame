-- MachineClient: everything a machine pull shows (Remotes.MachineRoll, Remotes.Mythique).
--  * MY pull                 -> Cinematique: the camera zooms on the reveal above my machine, every UI, billboard,
--                               prompt and character is hidden, each flicked item goes "ding", the top banner shows
--                               the rarity and its REAL odds (Bandeau), and the show cannot be skipped
--                               (the old full-screen Ecran reveal is no longer used)
--  * a pull near me          -> the 3D reveal above that machine (silhouettes flick by, slow down, POP: real colours,
--                               rarity outline + label; Légendaire+ also shoot a pillar of light into the sky)
--  * a Mythique, anywhere    -> Mythique: banner for everyone + the giant-avatar show at the centre of the map
--  * set pieces (Spectacle), seen by everybody near the machine: Rare = ice crystals out of the floor, Épique = a meteor
--    falls on the item during the build-up, Légendaire / Mythique = stud dragon(s) out of the floor (for the puller it
--    is part of Cinematique.RareShow, with the camera)
-- The server owns the draw (MachineService); clients only play it back.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local UI = require(RS:WaitForChild("StudUI"))
local Shared = RS:WaitForChild("Shared")
local C = require(Shared:WaitForChild("TowerConfig"))
local T = require(Shared:WaitForChild("TirageConfig"))
local Objets = Shared:WaitForChild("Objets")
local Remotes = Shared:WaitForChild("Remotes")
local Fx = require(script:WaitForChild("Fx"))
local _Ecran = script:WaitForChild("Ecran") -- old full-screen reveal, kept but unused
local Mythique = require(script:WaitForChild("Mythique"))
local Cinematique = require(script:WaitForChild("Cinematique"))
local FxKit = require(Shared:WaitForChild("FxKit"))
local Wow = require(script:WaitForChild("Wow"))
local Spectacle = require(script:WaitForChild("Spectacle"))

local player = Players.LocalPlayer

local SIZE = 2.8 -- studs, biggest side of a displayed item
local SPACING = 2.9 -- between items when the machine gives 2 or 3
local HOLD = 1.25 -- how long the result stays above the machine
-- build-up before the POP, by best rarity (energy sucked in, camera widening, darker screen). Taken from the spin, so
-- the whole reveal still lasts C.MACHINE.Reveal (the server timings and MythicDelay do not move)
local CHARGE = { 0.25, 0.35, 1.3, 1.4, 2 } -- Épique: long enough to see the meteor fall

local ACCENTS = { ["é"] = "É", ["è"] = "È", ["ê"] = "Ê", ["à"] = "À", ["ç"] = "Ç" }
local function upper(s) -- string.upper keeps French accents lowercase
	s = string.upper(s)
	for lo, up in ACCENTS do s = s:gsub(lo, up) end
	return s
end

local function rarityOf(key)
	local it = C.ItemByKey[key]
	return it, it and C.RARITIES[it.Rarity]
end

-- a client-only copy of the item, scaled to SIZE, as a black silhouette with a white outline
local function makeItem(key, parent)
	local tpl = Objets:FindFirstChild(key)
	if not tpl then return nil end
	local m = tpl:Clone()
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false end
	end
	local _, s = m:GetBoundingBox()
	m:ScaleTo(m:GetScale() * (SIZE / math.max(s.X, s.Y, s.Z)))
	local cf = m:GetBoundingBox()
	m.WorldPivot = cf
	local h = Instance.new("Highlight")
	h.Name = "Silhouette"; h.FillColor = Color3.new(0, 0, 0); h.FillTransparency = 0; h.OutlineColor = Color3.new(1, 1, 1); h.OutlineTransparency = 0
	h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop; h.Parent = m
	m.Parent = parent
	return m
end

local function pop(m, from, to, t)
	local v = Instance.new("NumberValue")
	v.Value = from
	local base = m:GetScale()
	v.Changed:Connect(function(x) if m.Parent then m:ScaleTo(base * math.max(x, 0.02)) end end)
	local shrink = to < from
	local tw = TweenService:Create(v, TweenInfo.new(t or 0.22, shrink and Enum.EasingStyle.Quad or Enum.EasingStyle.Back,
		shrink and Enum.EasingDirection.In or Enum.EasingDirection.Out), { Value = to })
	tw:Play()
	tw.Completed:Connect(function() v:Destroy() end)
	return tw
end

-- the result pill above an item: rarity (coloured, extruded) + name + value
local function label(adornee, key)
	local it, r = rarityOf(key)
	local bb = Instance.new("BillboardGui")
	bb.Name = "Resultat"; bb.Size = UDim2.fromOffset(230, 96); bb.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
	bb.AlwaysOnTop = true; bb.LightInfluence = 0; bb.MaxDistance = 90; bb.Adornee = adornee
	local root = Instance.new("Frame"); root.Name = "Racine"; root.BackgroundTransparency = 1; root.Size = UDim2.fromScale(1, 1); root.Parent = bb
	local sc = Instance.new("UIScale"); sc.Scale = 0.2; sc.Parent = root
	local dark = r and r.Color:Lerp(Color3.new(0, 0, 0), 0.75) or Color3.new(0, 0, 0)
	UI.ShadowText(root, upper(r and r.Name or "?"), { Size = UDim2.fromOffset(230, 36), Position = UDim2.fromOffset(115, 20), Max = 32,
		Color = r and r.Color or Color3.new(1, 1, 1), Stroke = dark, Thickness = 3, ZIndex = 4 })
	UI.Text(root, it and it.Name or "", { Name = "Nom", Size = UDim2.fromOffset(230, 24), Position = UDim2.fromOffset(115, 48), Max = 20, ZIndex = 4 })
	local pill = UI.Pill(root, C.Format(it and it.Price or 0), { Name = "Valeur", Width = 120, Height = 26, TextSize = 18, Position = UDim2.fromOffset(115, 78), ZIndex = 6 })
	local t = pill:FindFirstChild("Texte")
	if t then UI.Gradient(t, UI.TextGradients.Money, 90) end
	bb.Parent = adornee
	TweenService:Create(sc, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	return bb
end

local function burst(at, color, n)
	local p = Instance.new("Part")
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2); p.CFrame = CFrame.new(at)
	local e = Instance.new("ParticleEmitter")
	e.Texture = T.Tex("etoile"); e.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0) }); e.Lifetime = NumberRange.new(0.4, 0.9)
	e.Speed = NumberRange.new(8, 16); e.SpreadAngle = Vector2.new(180, 180); e.LightEmission = 1; e.Rate = 0; e.Parent = p
	p.Parent = workspace
	e:Emit(n or 30)
	task.delay(1.4, function() p:Destroy() end)
end

-- Légendaire / Mythique near me: a pillar of light out of the machine for a few seconds
local function pillar(at, color, t)
	local a = Instance.new("Part")
	a.Anchored = true; a.CanCollide = false; a.CanQuery = false; a.CanTouch = false; a.Transparency = 1; a.Size = Vector3.new(1, 1, 1)
	a.CFrame = CFrame.new(at)
	local b = a:Clone(); b.CFrame = CFrame.new(at + Vector3.new(0, 160, 0))
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Parent = a; a1.Parent = b
	local beam = Instance.new("Beam")
	beam.Attachment0 = a0; beam.Attachment1 = a1; beam.Texture = T.Tex("faisceau"); beam.FaceCamera = true
	beam.Width0 = 0; beam.Width1 = 0; beam.LightEmission = 1; beam.LightInfluence = 0; beam.Brightness = 3
	beam.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	beam.Parent = a
	a.Parent = workspace; b.Parent = workspace
	Fx.Tween(beam, 0.3, { Width0 = 7, Width1 = 12 }, Enum.EasingStyle.Back)
	task.delay(t, function()
		Fx.Tween(beam, 0.5, { Width0 = 0, Width1 = 0 })
		task.wait(0.55)
		a:Destroy(); b:Destroy()
	end)
end

local function playWorld(machine, keys, pool, info, cine)
	local anchor = machine and machine:FindFirstChild("Affichage")
	if not anchor then return end
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not cine and hrp and (hrp.Position - anchor.Position).Magnitude > 120 then return end
	local best = (info and info.Best) or 1
	local charge = CHARGE[best] or 0.3
	local spinTime = math.max(1.2, (C.MACHINE.Reveal[best] or 3) - 1.2 - charge)
	local base = machine.Parent
	local sol = base and base:FindFirstChild("Sol")
	local groundY = sol and (sol.Position.Y + sol.Size.Y / 2) or (anchor.Position.Y - 5)
	-- the side of the machine that faces its base (same as Cinematique)
	local facing = anchor.CFrame.LookVector * Vector3.new(1, 0, 1)
	facing = facing.Magnitude > 0.1 and facing.Unit or Vector3.new(0, 0, -1)
	if sol and facing:Dot(sol.Position - anchor.Position) < 0 then facing = -facing end
	local folder = Instance.new("Folder")
	folder.Name = "TirageMachine"
	folder.Parent = workspace
	local n = #keys
	local slots = {}
	for i = 1, n do
		local off = (i - (n + 1) / 2) * SPACING
		slots[i] = { cf = anchor.CFrame * CFrame.new(off, 0.6, 0), model = nil } -- just above the block, even for the biggest items
	end
	local t0 = os.clock()
	local conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		for i, s in slots do
			if s.model and s.model.Parent then
				local spin = s.done and (t * 1.6) or (t * 9)
				s.model:PivotTo(s.cf * CFrame.new(0, math.sin(t * 4 + i) * 0.12, 0) * CFrame.Angles(0, spin + i, 0) * (s.shake or CFrame.identity))
			end
		end
	end)
	local function show(s, key, popFrom)
		if s.model then s.model:Destroy() end
		s.model = makeItem(key, folder)
		if s.model then pop(s.model, popFrom or 0.7, 1, 0.12) end
	end
	if cine then cine.Begin(anchor, n) end
	-- 1) slot-machine spin, slowing down
	local elapsed, gap = 0, 0.05
	while elapsed < spinTime do
		local shown
		for _, s in slots do shown = pool[math.random(1, #pool)]; show(s, shown) end
		if cine then cine.Tick(shown, elapsed / spinTime) end
		task.wait(gap)
		elapsed += gap
		gap = math.min(gap * 1.22, 0.32)
	end
	-- 2) the real items, still dark, shivering harder and harder while the energy is sucked in (longer when rare)
	for i, s in slots do show(s, keys[i], 0.5) end
	local stopCharge = Wow.Charge(anchor.Position + Vector3.new(0, 0.6, 0), groundY, best, charge)
	local bestSlot = 1
	for i, k in keys do local it = C.ItemByKey[k]; if it and it.Rarity == best then bestSlot = i; break end end
	local meteor
	if best == 3 then
		meteor = Spectacle.Meteor({ target = slots[bestSlot].cf.Position, groundY = groundY, dir = facing, color = C.RARITIES[3].Color, duration = charge })
	end
	if cine then cine.Suspense(charge, meteor) end
	local shakeT0 = os.clock()
	local amp0 = best >= 4 and 22 or 10
	while os.clock() - shakeT0 < charge do
		local amp = math.max(1, math.floor(amp0 * (0.4 + 0.9 * (os.clock() - shakeT0) / charge)))
		for _, s in slots do s.shake = CFrame.new(math.random(-amp, amp) / 100, 0, math.random(-amp, amp) / 100) end
		task.wait()
	end
	stopCharge()
	-- 3) POP
	local labels = {}
	for i, s in slots do
		s.shake = nil
		s.done = true
		local it, r = rarityOf(keys[i])
		local color = r and r.Color or Color3.new(1, 1, 1)
		-- a rare item ends up bigger: lift it so it never sinks into the block
		local big = it and (it.Rarity >= 4 and 1.45 or it.Rarity == 3 and 1.25) or 1
		local rise = (big - 1) * SIZE / 2 + (big > 1 and 0.35 or 0)
		s.cf = s.cf * CFrame.new(0, rise, 0)
		if cine then cine.Pop(keys[i], info.New and info.New[i], i == n) end
		if s.model then
			local h = s.model:FindFirstChild("Silhouette")
			if h then
				h.OutlineColor = color
				TweenService:Create(h, TweenInfo.new(0.25), { FillTransparency = 1 }):Play()
			end
			local rare = it and it.Rarity or 1
			-- rarer = bigger pop, bigger burst, light pillar + ground wave + colour flash from Épique
			pop(s.model, rare >= 3 and 2.2 or 1.45, rare >= 4 and 1.45 or (rare >= 3 and 1.25 or 1), rare >= 3 and 0.5 or 0.35)
			local holder = s.model.PrimaryPart or s.model:FindFirstChildWhichIsA("BasePart", true)
			if holder then table.insert(labels, (label(holder, keys[i]))) end
			burst(s.cf.Position, color, rare >= 4 and 60 or (rare >= 3 and 35 or 15))
			local hit = FxKit.Burst(s.cf.Position, color, math.min(5, rare + 1), { ground = s.cf.Position - Vector3.new(0, 5.6 + rise, 0), smoke = rare >= 2, rarity = rare, scale = 0.45 })
			Wow.Impact(s.cf.Position, groundY, rare)
			if rare == 2 and best == 2 and i == bestSlot then
				Spectacle.Crystals(anchor.Position, groundY, color, { dir = facing, radius = 6.5, across = 9.5, hold = 1.05 })
			end
			-- hitstop: the burst freezes a few frames on the hit, then flies (Épique+)
			if rare >= 3 then Wow.Hitstop(hit, rare >= 5 and 0.12 or rare == 4 and 0.1 or 0.08) end
			if holder then
				FxKit.Aura(holder, color, math.min(5, rare + 1), rare) -- dies with the model
				if rare >= 3 then FxKit.ItemAura(holder, rare, SIZE) end
			end
			if rare >= 3 then
				FxKit.Pillar(s.cf.Position, color, rare >= 4 and 3 or 2, rare >= 4 and 7 or 4.5)
				local ground = s.cf.Position - Vector3.new(0, 5.7 + rise, 0)
				local wave = Instance.new("Part")
				wave.Anchored = true; wave.CanCollide = false; wave.CanQuery = false; wave.CanTouch = false; wave.CastShadow = false
				wave.Shape = Enum.PartType.Cylinder; wave.Material = Enum.Material.Neon; wave.Color = color; wave.Transparency = 0.2
				wave.Size = Vector3.new(0.2, 2, 2); wave.CFrame = CFrame.new(ground) * CFrame.Angles(0, 0, math.rad(90)); wave.Parent = folder
				TweenService:Create(wave, TweenInfo.new(0.9, Enum.EasingStyle.Quart), { Size = Vector3.new(0.2, rare >= 4 and 40 or 26, rare >= 4 and 40 or 26), Transparency = 1 }):Play()
				local glow = Instance.new("PointLight"); glow.Color = color; glow.Range = 24; glow.Brightness = 6; glow.Parent = holder
				TweenService:Create(glow, TweenInfo.new(1.2), { Brightness = 1.2 }):Play()
			end
		end
		task.wait(0.12)
	end
	task.wait(HOLD)
	-- 3b) my Légendaire / Mythique: the big show (rockets up, crashes, I run and lift it)
	if cine and (info.Best or 1) >= 4 then
		local bi, br = 1, 0
		for i, k in keys do local it = C.ItemByKey[k]; if it and it.Rarity > br then bi, br = i, it.Rarity end end
		local s = slots[bi]
		if s.model then s.model:Destroy(); s.model = nil end
		cine.RareShow(keys[bi], s.cf.Position)
	elseif not cine and best >= 4 then
		-- somebody else's Légendaire / Mythique near me: I see the dragon(s) too (no camera, sounds in 3D)
		local from = slots[bestSlot].cf.Position
		local s = slots[bestSlot]
		if s.model then pop(s.model, 1, 0.05, 0.2) end
		local ag = Vector3.new(anchor.Position.X, groundY, anchor.Position.Z)
		task.spawn(Spectacle.Dragons, { anchor = anchor.Position, groundY = groundY, dir = facing, side = Spectacle.FreeSide(anchor, facing),
			from = from, dive = ag + facing * 9, rarity = best })
	end
	-- 4) away
	for _, s in slots do if s.model then pop(s.model, 1, 0.05, 0.2) end end
	for _, bb in labels do
		local sc = bb:FindFirstChild("Racine") and bb.Racine:FindFirstChildOfClass("UIScale")
		if sc then TweenService:Create(sc, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0 }):Play() end
	end
	task.wait(0.22)
	conn:Disconnect()
	folder:Destroy()
	if cine then cine.Finish() end
end

Remotes:WaitForChild("MachineRoll").OnClientEvent:Connect(function(machine, keys, pool, ownerId, info)
	if typeof(machine) ~= "Instance" or type(keys) ~= "table" or type(pool) ~= "table" or #pool == 0 then return end
	if type(info) ~= "table" then info = {} end
	-- the 3D reveal on top of the machine block, for everybody; for the owner it becomes the cinematic
	local mine = ownerId == player.UserId
	task.spawn(function()
		local cine = mine and Cinematique.New(keys) or nil
		-- safety net: whatever happens, the screen and the controls come back
		if cine then task.delay(34, function() cine.Finish() end) end
		local ok, err = pcall(playWorld, machine, keys, pool, info, cine)
		if not ok then warn("[MachineClient] " .. tostring(err)) end
		if cine then cine.Finish() end -- always give the screen back, even after an error
	end)
end)

Remotes:WaitForChild("Mythique").OnClientEvent:Connect(function(ev, info)
	Mythique.Start(ev, type(info) == "table" and info or {})
end)
