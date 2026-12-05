-- Cinematique: MY machine pull as a locked show (MachineClient.playWorld calls Begin / Tick / Suspense / Pop /
-- RareShow / Finish).
--  * the camera flies to the reveal above my machine; every ScreenGui, CoreGui, BillboardGui, SurfaceGui and
--    ProximityPrompt is hidden, every character disappears, my character cannot move: the show can't be skipped
--  * each flicked item goes "tic" (faster and higher as it slows down), each real item POPs (FxKit burst in MachineClient)
--  * Bandeau (top of the screen, text only): "1 SUR 50" / CHANCE / rarity. The odds are the REAL odds of that rarity
--    for the floors you built (same weights as MachineService.draw)
--  * Suspense: Épique = the camera looks up at the meteor falling on the machine (Spectacle.Meteor, MachineClient)
--  * RareShow (Légendaire / Mythique): the floor cracks, a stud dragon (Mythique: two) bursts out (Spectacle.Dragons),
--    grabs the item, spirals up around the machine, roars and breathes fire at the top, dives and slams into the floor;
--    the item bounces out of the crater, my character runs to it, grabs it and pumps it over the head in a pillar of light
-- ONE snapshot of the screen state is shared by every show (refcount): a pull that starts while the previous show
-- is still ending can never save "frozen" values (that was the "can't move after the machine" bug).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local StarterGui = game:GetService("StarterGui")
local PPS = game:GetService("ProximityPromptService")
local Lighting = game:GetService("Lighting")

local UI = require(RS:WaitForChild("StudUI"))
local Motion = require(RS:WaitForChild("StudMotion"))
local C = require(RS:WaitForChild("Shared"):WaitForChild("TowerConfig"))
local T = require(RS.Shared:WaitForChild("TirageConfig"))
local FxKit = require(RS.Shared:WaitForChild("FxKit"))
local Wow = require(script.Parent:WaitForChild("Wow"))
local Spectacle = require(script.Parent:WaitForChild("Spectacle"))
local Objets = RS.Shared:WaitForChild("Objets")

local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local CORE = { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Chat, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.EmotesMenu, Enum.CoreGuiType.Health }
local ACCENTS = { ["é"] = "É", ["è"] = "È", ["ê"] = "Ê", ["à"] = "À", ["ç"] = "Ç" }
local function upper(s) s = string.upper(s); for lo, up in ACCENTS do s = s:gsub(lo, up) end; return s end
local R = math.rad

local M = {}

-- ---------------------------------------------------------------- real odds
local function oddsOf(rarity)
	local floors = math.clamp(player:GetAttribute("Floors") or 1, 1, #C.FLOORS)
	local total, part = 0, 0
	for fi = 1, floors do
		for _, it in C.FLOORS[fi].Items do
			local w = C.MACHINE.RarityWeight[it.Rarity] * C.MACHINE.FloorBias ^ (fi - 1)
			total += w
			if it.Rarity == rarity then part += w end
		end
	end
	if part <= 0 then return nil end
	return math.max(1, math.floor(total / part + 0.5))
end
local function spaced(n)
	local s = tostring(n)
	return (s:reverse():gsub("(%d%d%d)", "%1 "):reverse():gsub("^ ", ""))
end

-- ---------------------------------------------------------------- sounds
local soundFolder
local function play(name, pitchMul, volMul)
	local def = T.Sons and T.Sons[name]
	if not def then return end
	local s = Instance.new("Sound")
	s.SoundId = def[1]; s.Volume = (def[2] or 0.6) * (volMul or 1); s.PlaybackSpeed = (def[3] or 1) * (pitchMul or 1)
	s.Parent = soundFolder or workspace
	s:Play()
	s.Ended:Once(function() s:Destroy() end)
	task.delay(6, function() if s.Parent then s:Destroy() end end)
end

-- ---------------------------------------------------------------- banner (text only)
local banner
local function buildBanner()
	if banner then return banner end
	local gui = Instance.new("ScreenGui")
	gui.Name = "BandeauTirage"; gui.DisplayOrder = 70; gui.IgnoreGuiInset = true; gui.ResetOnSpawn = false; gui.Enabled = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling; gui.Parent = pg
	soundFolder = Instance.new("Folder"); soundFolder.Name = "Sons"; soundFolder.Parent = gui
	local root = Instance.new("Frame")
	root.Name = "Bandeau"; root.BackgroundTransparency = 1; root.AnchorPoint = Vector2.new(0.5, 0); root.Position = UDim2.new(0.5, 0, 0, 26)
	root.Size = UDim2.fromOffset(760, 210); root.Parent = gui
	local scale = Instance.new("UIScale"); scale.Name = "WindowScale"; scale.Parent = root
	Motion.BindResponsive(scale, 1)
	local punch = Instance.new("Frame"); punch.Name = "Punch"; punch.BackgroundTransparency = 1; punch.Size = UDim2.fromScale(1, 1); punch.Parent = root
	local pscale = Instance.new("UIScale"); pscale.Parent = punch
	local gros = UI.ShadowText(punch, "", { Name = "Gros", ShadowName = "GrosOmbre", Size = UDim2.fromOffset(760, 96), Position = UDim2.fromOffset(380, 56),
		Max = 88, Font = "Heavy", Stroke = Color3.fromRGB(20, 12, 30), Thickness = 5, Offset = 5, Gradient = ColorSequence.new(Color3.new(1, 1, 1)), ZIndex = 5 })
	UI.Text(punch, "CHANCE", { Name = "Chance", Size = UDim2.fromOffset(300, 30), Position = UDim2.fromOffset(380, 114), Max = 28,
		Font = "Gotham", Stroke = Color3.fromRGB(10, 10, 16), Thickness = 3, ZIndex = 6 })
	local rare = UI.ShadowText(punch, "", { Name = "Rarete", ShadowName = "RareteOmbre", Size = UDim2.fromOffset(700, 60), Position = UDim2.fromOffset(380, 162),
		Max = 54, Font = "Heavy", Stroke = Color3.fromRGB(20, 12, 30), Thickness = 4, Offset = 4, Gradient = ColorSequence.new(Color3.new(1, 1, 1)), ZIndex = 5 })
	local nouveau = UI.Text(punch, "NOUVEAU !", { Name = "Nouveau", Size = UDim2.fromOffset(220, 34), Position = UDim2.fromOffset(640, 118), Max = 30,
		Color = UI.Colors.Selection, Stroke = Color3.fromRGB(16, 40, 0), Thickness = 3.5, Rotation = 8, ZIndex = 8 })
	nouveau.Visible = false
	banner = { gui = gui, punch = pscale, gros = gros, rare = rare, nouveau = nouveau }
	return banner
end

local function setPair(label, text, seq, stroke)
	label.Text = text
	local g = label:FindFirstChildOfClass("UIGradient"); if g and seq then g.Color = seq end
	local st = label:FindFirstChildOfClass("UIStroke"); if st and stroke then st.Color = stroke end
	local ombre = label.Parent:FindFirstChild(label.Name .. "Ombre")
	if ombre then
		ombre.Text = text
		if stroke then ombre.TextColor3 = stroke; local os2 = ombre:FindFirstChildOfClass("UIStroke"); if os2 then os2.Color = stroke end end
	end
end

local function rarityLook(r)
	local def = C.RARITIES[r] or C.RARITIES[1]
	local col = def.Color
	local seq = r >= 5 and T.Rainbow or ColorSequence.new({ ColorSequenceKeypoint.new(0, col:Lerp(Color3.new(1, 1, 1), 0.65)), ColorSequenceKeypoint.new(1, col) })
	return def, seq, col:Lerp(Color3.new(0, 0, 0), 0.78)
end

local function showRarity(r, big)
	local b = buildBanner()
	local def, seq, dark = rarityLook(r)
	local n = oddsOf(r)
	setPair(b.gros, n and ("1 SUR " .. spaced(n)) or "???", seq, dark)
	setPair(b.rare, upper(def.Name), seq, dark)
	b.punch.Scale = big and 1.45 or 1.1
	TweenService:Create(b.punch, TweenInfo.new(big and 0.45 or 0.12, big and Enum.EasingStyle.Back or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

-- ---------------------------------------------------------------- shared screen snapshot (refcounted)
local snap, active = nil, 0
local function hideWorld()
	snap = { guis = {}, core = {}, bills = {}, parts = {}, lights = {} }
	local b = buildBanner()
	for _, g in pg:GetChildren() do
		if (g:IsA("ScreenGui") or g:IsA("SurfaceGui") or g:IsA("BillboardGui")) and g ~= b.gui and g.Enabled then
			g.Enabled = false; table.insert(snap.guis, g)
		end
	end
	for _, c in CORE do
		local ok, v = pcall(StarterGui.GetCoreGuiEnabled, StarterGui, c)
		snap.core[c] = ok and v
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, c, false)
	end
	snap.prompts = PPS.Enabled; PPS.Enabled = false
	for _, d in workspace:GetDescendants() do
		if (d:IsA("BillboardGui") or d:IsA("SurfaceGui")) and d.Enabled and not d:FindFirstAncestor("TirageMachine") then
			d.Enabled = false; table.insert(snap.bills, d)
		end
	end
	for _, p in Players:GetPlayers() do
		local char = p.Character
		if char then
			for _, d in char:GetDescendants() do
				if d:IsA("BasePart") or d:IsA("Decal") then
					if d.LocalTransparencyModifier < 1 then d.LocalTransparencyModifier = 1; table.insert(snap.parts, d) end
				elseif d:IsA("Highlight") and d.Enabled then d.Enabled = false; table.insert(snap.lights, d) end
			end
		end
	end
	-- the upgrade boards of the bases are solid blocks: the camera must see through them during the show
	local island = workspace:FindFirstChild("MicrowaveIsland")
	local bases = island and island:FindFirstChild("05_Bases")
	if bases then
		for _, m in bases:GetDescendants() do
			if m:IsA("Model") and (m.Name == "Tableau" or m.Name == "TableauConstruire" or m.Name == "TableauMicroOndes") then
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") and d.LocalTransparencyModifier < 1 then d.LocalTransparencyModifier = 1; table.insert(snap.parts, d) end
				end
			end
		end
	end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		snap.hum = hum; snap.walk = hum.WalkSpeed; snap.jump = hum.JumpPower; snap.jumpH = hum.JumpHeight
		hum.WalkSpeed = 0; hum.JumpPower = 0; hum.JumpHeight = 0
	end
	local cam = workspace.CurrentCamera
	snap.camType, snap.camCf, snap.fov = cam.CameraType, cam.CFrame, cam.FieldOfView
end

local function restoreWorld()
	local s = snap
	snap = nil
	if not s then return end
	local cam = workspace.CurrentCamera
	local back = TweenService:Create(cam, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), { CFrame = s.camCf, FieldOfView = s.fov })
	back:Play()
	back.Completed:Once(function() if not snap then cam.CameraType = s.camType == Enum.CameraType.Scriptable and Enum.CameraType.Custom or s.camType end end)
	for _, g in s.guis do if g.Parent then g.Enabled = true end end
	for c, v in s.core do pcall(StarterGui.SetCoreGuiEnabled, StarterGui, c, v ~= false) end
	PPS.Enabled = s.prompts ~= false
	for _, d in s.bills do if d.Parent then d.Enabled = true end end
	for _, d in s.parts do if d.Parent then d.LocalTransparencyModifier = 0 end end
	for _, d in s.lights do if d.Parent then d.Enabled = true end end
	local hum = s.hum
	if hum and hum.Parent then
		-- never give back a frozen value
		hum.WalkSpeed = (s.walk and s.walk > 0) and s.walk or 16
		hum.JumpPower = (s.jump and s.jump > 0) and s.jump or 50
		hum.JumpHeight = (s.jumpH and s.jumpH > 0) and s.jumpH or 7.2
	end
end

-- ---------------------------------------------------------------- poses (rare show: arms up, pumping)
local function writeJoint(char, partName, jointName, pose)
	local part = char:FindFirstChild(partName)
	local joint = part and part:FindFirstChild(jointName)
	local rest = joint and ((joint:IsA("Motor6D") and joint.C0) or (joint:IsA("AnimationConstraint") and joint.Attachment0 and joint.Attachment0.CFrame))
	if rest then local r = rest.Rotation; joint.Transform = r:Inverse() * pose * r end
end
local function liftPose(char, pump)
	local up = 150 + 30 * pump -- 150 = elbows bent (item low), 180 = arms straight up
	local elbow = 70 * (1 - pump)
	if char:FindFirstChild("UpperTorso") then
		writeJoint(char, "RightUpperArm", "RightShoulder", CFrame.Angles(R(up), 0, R(-12)))
		writeJoint(char, "LeftUpperArm", "LeftShoulder", CFrame.Angles(R(up), 0, R(12)))
		writeJoint(char, "RightLowerArm", "RightElbow", CFrame.Angles(R(elbow), 0, 0))
		writeJoint(char, "LeftLowerArm", "LeftElbow", CFrame.Angles(R(elbow), 0, 0))
		writeJoint(char, "UpperTorso", "Waist", CFrame.Angles(R(6 * pump), 0, 0))
	else
		writeJoint(char, "Torso", "Right Shoulder", CFrame.Angles(R(up), 0, 0))
		writeJoint(char, "Torso", "Left Shoulder", CFrame.Angles(R(up), 0, 0))
	end
end

local function itemModel(key, size)
	local tpl = Objets:FindFirstChild(key)
	if not tpl then return nil end
	local m = tpl:Clone()
	m.Name = "ObjetRare"
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false end
	end
	local cf, s = m:GetBoundingBox()
	m.WorldPivot = cf
	m:ScaleTo(m:GetScale() * (size / math.max(s.X, s.Y, s.Z, 0.1)))
	m.Parent = workspace
	return m
end

local function flash(color, strength)
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "FlashTirage"; cc.Brightness = strength; cc.Saturation = 0.45; cc.TintColor = color:Lerp(Color3.new(1, 1, 1), 0.5)
	cc.Parent = Lighting
	-- short: a long flash hides the coloured ring of the rarity
	local tw = TweenService:Create(cc, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) })
	tw:Play()
	tw.Completed:Once(function() cc:Destroy() end)
end

-- ---------------------------------------------------------------- one show
function M.New(keys)
	local self = {}
	local began, finished = false, false
	local best = 1
	for _, k in keys do local it = C.ItemByKey[k]; if it and it.Rarity > best then best = it.Rarity end end
	local camConn, screen
	local anchorRef, dirRef
	local camDist = 7.2
	self.Best = best

	-- camera shake: rotation only, smooth noise, in degrees. shake = a hit that fades (squared), rumble = a build-up
	local shakes = {}
	local seed = math.random() * 100
	local function shake(t, deg) table.insert(shakes, { t0 = os.clock(), dur = t, amp = deg }) end
	local function rumble(t, fromDeg, toDeg) table.insert(shakes, { t0 = os.clock(), dur = t, amp = fromDeg, to = toDeg }) end
	local function shaken(cf)
		local now, amp = os.clock(), 0
		for i = #shakes, 1, -1 do
			local s = shakes[i]
			local k = (now - s.t0) / s.dur
			if k >= 1 then table.remove(shakes, i)
			elseif s.to then amp += s.amp + (s.to - s.amp) * k * k
			else amp += s.amp * (1 - k) ^ 2 end
		end
		if amp <= 0 then return cf end
		local t = now * 14
		return cf * CFrame.Angles(math.rad(amp * math.noise(t, seed)), math.rad(amp * math.noise(seed, t)), math.rad(amp * 0.6 * math.noise(t, t + seed)))
	end
	-- FOV punch: snaps past the default, then settles with a little overshoot
	local function fovPunch(past)
		local cam = workspace.CurrentCamera
		local snapTw = TweenService:Create(cam, TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FieldOfView = 52 - past })
		snapTw:Play()
		snapTw.Completed:Once(function()
			if not finished then TweenService:Create(cam, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { FieldOfView = 52 }):Play() end
		end)
	end
	local function setCamera(fn) -- fn() -> CFrame, every frame
		if camConn then camConn:Disconnect() end
		local cam = workspace.CurrentCamera
		cam.CameraType = Enum.CameraType.Scriptable
		camConn = RunService.RenderStepped:Connect(function() cam.CFrame = shaken(fn()) end)
	end

	function self.Begin(anchor, count)
		if began then return end
		began = true
		if active == 0 or not snap then hideWorld() end
		active += 1
		local b = buildBanner()
		screen = Wow.Screen(b.gui)
		local cam = workspace.CurrentCamera
		local machine = anchor.Parent
		local base = machine and machine.Parent
		local sol = base and base:FindFirstChild("Sol")
		local dir = anchor.CFrame.LookVector * Vector3.new(1, 0, 1)
		dir = dir.Magnitude > 0.1 and dir.Unit or Vector3.new(0, 0, -1)
		if sol and dir:Dot(sol.Position - anchor.Position) < 0 then dir = -dir end
		anchorRef, dirRef = anchor, dir
		local target = anchor.Position
		local dist = 7.2 + ((count or 1) - 1) * 2.3
		camDist = dist
		local camBase = CFrame.lookAt(target + dir * dist + Vector3.new(0, 2.2, 0), target)
		if camConn then camConn:Disconnect(); camConn = nil end
		cam.CameraType = Enum.CameraType.Scriptable
		TweenService:Create(cam, TweenInfo.new(0.55, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { CFrame = camBase, FieldOfView = 52 }):Play()
		local t0 = os.clock()
		task.delay(0.56, function()
			if finished or camConn then return end
			setCamera(function() return camBase * CFrame.new(0, 0, -math.min((os.clock() - t0) * 0.12, 1.4)) end)
		end)
		b.nouveau.Visible = false
		setPair(b.gros, "...", ColorSequence.new(Color3.new(1, 1, 1)), Color3.fromRGB(20, 12, 30))
		setPair(b.rare, "TIRAGE", ColorSequence.new(Color3.new(1, 1, 1)), Color3.fromRGB(20, 12, 30))
		b.gui.Enabled = true
		b.punch.Scale = 0.3
		TweenService:Create(b.punch, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		play("Ouvrir", 1, 1)
	end

	function self.Tick(key, progress)
		local it = C.ItemByKey[key]
		if not it then return end
		showRarity(it.Rarity, false)
		play("Tic", 0.9 + (progress or 0) * 0.9, 1.4)
	end

	-- the build-up before the POP (duration grows with the rarity: MachineClient.CHARGE): the camera widens and
	-- rumbles harder and harder, the screen darkens, dark speed lines close in, the banner beats faster and faster
	function self.Suspense(duration, meteor)
		duration = duration or 0.3
		local b = buildBanner()
		-- Épique: the camera drops lower and looks up, between the item and the meteor coming down on it
		if meteor and anchorRef then
			local item = anchorRef.Position + Vector3.new(0, 1, 0)
			local sideV = Vector3.new(-dirRef.Z, 0, dirRef.X)
			local camAt = item + dirRef * (camDist + 8) - sideV * 4 + Vector3.new(0, -1, 0)
			local start, t1 = workspace.CurrentCamera.CFrame, os.clock()
			setCamera(function()
				local e = TweenService:GetValue(math.min((os.clock() - t1) / 0.35, 1), Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
				return start:Lerp(CFrame.lookAt(camAt, item:Lerp(meteor.Position(), 0.45)), e)
			end)
		end
		setPair(b.gros, "???", T.Rainbow, Color3.fromRGB(20, 12, 30))
		setPair(b.rare, best >= 4 and "C'EST RARE..." or "...", ColorSequence.new(Color3.new(1, 1, 1)), Color3.fromRGB(20, 12, 30))
		play("Charge", 1, best >= 4 and 1.2 or 0.7)
		if best >= 3 then play("Whoosh", 0.55, 0.9) end
		rumble(duration, 0.1, ({ 0.4, 0.6, 1.4, 2.2, 3 })[best] or 0.5)
		TweenService:Create(workspace.CurrentCamera, TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.In),
			{ FieldOfView = 52 + (({ 3, 4, 10, 14, 18 })[best] or 3) }):Play()
		if screen then screen.Charge(best, duration) end
		if best >= 3 then
			task.spawn(function()
				local t0, beat = os.clock(), 0.3
				while os.clock() - t0 < duration - 0.06 and not finished do
					b.punch.Scale = 1.12
					TweenService:Create(b.punch, TweenInfo.new(beat * 0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
					play("Tic", 1.3 + (os.clock() - t0) / duration, 1.2)
					task.wait(beat)
					beat = math.max(0.07, beat * 0.78)
				end
			end)
		end
	end

	local popped, impacted = 0, false
	function self.Pop(key, isNew, last)
		local it = C.ItemByKey[key]
		if not it then return end
		popped += 1
		showRarity(last and best or it.Rarity, true)
		local b = buildBanner()
		b.nouveau.Visible = isNew == true
		if isNew then Motion.PopIn(b.nouveau) end
		play("Ding", 1 + popped * 0.08, 1.3)
		local snd = (it.Rarity >= 5 and "Mythique") or (it.Rarity == 4 and "Fanfare") or (it.Rarity == 3 and "Epique") or (it.Rarity == 2 and "Rare") or "Commun"
		play(snd, 1, 1)
		if it.Rarity >= 4 then play("GrosImpact", 1, 1) elseif it.Rarity >= 3 then play("Impact", 1, 1) end
		-- the best item of the pull is THE hit: impact frames, FOV punch, heavy shake, the banner rocks
		local r = it.Rarity
		local main = not impacted and r == best
		if main then impacted = true end
		shake(({ 0.25, 0.3, 0.6, 0.9, 1.2 })[r] or 0.3, main and (({ 0.6, 1, 2.5, 3.5, 4.5 })[r] or 1) or 0.5)
		if main then
			fovPunch(({ 2, 3, 6, 7, 8 })[r] or 3)
			if screen then screen.Impact(r) end
			if r >= 3 then
				local frame = b.punch.Parent
				frame.Rotation = (math.random() < 0.5 and -1 or 1) * (3 + r)
				TweenService:Create(frame, TweenInfo.new(0.7, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { Rotation = 0 }):Play()
			end
		end
		-- Rare+: the camera is thrown back, so the whole ring of the rarity (Rare: the ice crystals) fits on screen
		if it.Rarity >= 2 and anchorRef then
			local from, t1 = workspace.CurrentCamera.CFrame, os.clock()
			local target = anchorRef.Position + Vector3.new(0, 1, 0)
			local back = it.Rarity == 2 and 7 or 5 + (it.Rarity - 3) * 1.5
			local far = CFrame.lookAt(target + dirRef * (camDist + back) + Vector3.new(0, it.Rarity == 2 and 4 or 1.4, 0), target)
			setCamera(function()
				local e = os.clock() - t1
				return from:Lerp(far, TweenService:GetValue(math.min(e / 0.3, 1), Enum.EasingStyle.Quart, Enum.EasingDirection.Out)) * CFrame.new(0, 0, -math.min(e * 0.25, 1))
			end)
		end
		if r >= 3 and not main then flash(C.RARITIES[r].Color, 0.12) end
	end

	-- Légendaire / Mythique: the item rockets up, crashes down in front of the machine, I run and lift it
	function self.RareShow(key, from)
		if finished or not anchorRef then return end
		local it = C.ItemByKey[key]
		if not it then return end
		local color = C.RARITIES[it.Rarity].Color
		local cam = workspace.CurrentCamera
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local item = itemModel(key, 3.2)
		if not item then return end
		local core = item.PrimaryPart or item:FindFirstChildWhichIsA("BasePart", true)
		local rar = it.Rarity
		local sol = anchorRef.Parent and anchorRef.Parent.Parent and anchorRef.Parent.Parent:FindFirstChild("Sol")
		local groundY = sol and (sol.Position.Y + sol.Size.Y / 2) or (anchorRef.Position.Y - 4.5)
		local aura = core and FxKit.Aura(core, color, 5, rar)
		local itemAura = core and rar >= 3 and FxKit.ItemAura(core, rar, 3.2) or nil
		-- trail
		local trailPart = Instance.new("Part")
		trailPart.Anchored = true; trailPart.CanCollide = false; trailPart.CanQuery = false; trailPart.CanTouch = false; trailPart.Transparency = 1
		trailPart.Size = Vector3.new(0.2, 0.2, 0.2); trailPart.Parent = workspace
		local a0 = Instance.new("Attachment"); a0.Position = Vector3.new(-1.2, 0, 0); a0.Parent = trailPart
		local a1 = Instance.new("Attachment"); a1.Position = Vector3.new(1.2, 0, 0); a1.Parent = trailPart
		local trail = Instance.new("Trail")
		trail.Attachment0 = a0; trail.Attachment1 = a1; trail.FaceCamera = true; trail.Lifetime = 0.45; trail.LightEmission = 1
		trail.Texture = FxKit.Tex.Streak; trail.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
		trail.Transparency = NumberSequence.new(0, 1); trail.WidthScale = NumberSequence.new(1, 0); trail.Parent = trailPart

		local side = Spectacle.FreeSide(anchorRef, dirRef) -- away from the tower: the camera always has an open view
		local Ag = Vector3.new(anchorRef.Position.X, groundY, anchorRef.Position.Z)
		local divePt = Ag + dirRef * 9 -- where the dragon slams the floor
		local land = Ag + dirRef * 16 + Vector3.new(0, 2.2, 0) -- where the item lands after bouncing out of the crater
		local function place(p, spin) item:PivotTo(CFrame.new(p) * CFrame.Angles(0, spin, 0)); trailPart.CFrame = CFrame.new(p) end

		-- 1-3) the dragon(s): the floor cracks, it bursts out, grabs the item, spirals up around the machine, roars and
		--      breathes fire at the top, dives and slams into the floor; the item bounces out of the crater
		place(from, 0)
		trail.Enabled = false
		local spin = 0
		local camPos, camLook = cam.CFrame.Position, cam.CFrame.Position + cam.CFrame.LookVector * 20
		setCamera(function() return CFrame.lookAt(camPos, camLook) end)
		TweenService:Create(cam, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { FieldOfView = 62 }):Play()
		-- anything of the map between the camera and the dragon (lamp posts, trees, walls) fades out for the shot.
		-- The decor has CanQuery off (AmbianceClient), so no raycast: the parts around the base are tested against the
		-- line of sight (bounding sphere vs segment) a few times per second
		local faded, fadedOld, nearby = {}, {}, {}
		local island = anchorRef:FindFirstAncestor("MicrowaveIsland") or workspace
		local machineModel = anchorRef.Parent
		for _, d in island:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 and d.Size.Magnitude < 60 and not d:IsDescendantOf(machineModel) then
				if ((d.Position - Ag) * Vector3.new(1, 0, 1)).Magnitude < 90 then table.insert(nearby, d) end
			end
		end
		local function fadePart(p)
			if fadedOld[p] then return end
			fadedOld[p] = p.LocalTransparencyModifier
			table.insert(faded, p)
			p.LocalTransparencyModifier = 0.8
		end
		local function clearView(target)
			local seg = target - camPos
			local len2 = seg:Dot(seg)
			if len2 < 4 then return end
			for _, p in nearby do
				if not fadedOld[p] and p.Parent then
					local c = p.Position
					local t = math.clamp((c - camPos):Dot(seg) / len2, 0, 0.9)
					if (camPos + seg * t - c).Magnitude < p.Size.Magnitude * 0.5 + 1.5 then
						local m = p.Parent
						if m:IsA("Model") and m ~= workspace and #m:GetChildren() <= 20 then
							for _, d in m:GetDescendants() do if d:IsA("BasePart") then fadePart(d) end end
						else
							fadePart(p)
						end
					end
				end
			end
		end
		local clearAt = 0
		local endPillar
		local landed = false
		local function landItem()
			if landed then return end
			landed = true
			place(land, 0)
			trail.Enabled = false
			local crash = FxKit.Burst(land, color, 4, { ground = Vector3.new(land.X, groundY + 0.1, land.Z), rarity = rar, scale = rar >= 5 and 0.45 or 0.6 })
			Wow.Hitstop(crash, 0.1)
			if rar == 4 then Wow.CoinRain(land, 2.5, 9) end
			endPillar = FxKit.Pillar(Vector3.new(land.X, groundY, land.Z), color, 4.5, 7)
			fovPunch(5); shake(0.7, 3)
			play("GrosImpact", 1.1, 0.9); play("Choeur", 1.05, 0.9)
			if rar >= 5 then task.delay(0.15, function() play("Eclair", 0.9, 1.2) end) end
		end
		Spectacle.Dragons({
			anchor = anchorRef.Position, groundY = groundY, dir = dirRef, side = side, from = from, dive = divePt, rarity = rar,
			sound = function(name, pitch, vol) play(name, pitch, vol) end,
			carry = function(cf) spin += 0.3; place(cf.Position, spin) end,
			onFrame = function(st, dt)
				local head = st.head.Position
				local wantPos, wantLook
				-- always from the open side of the base (the tower is on the other side)
				if st.phase == "rumble" then
					wantPos = Ag + side * 36 + dirRef * 14 + Vector3.new(0, 12, 0); wantLook = from:Lerp(st.emerge, 0.55)
				elseif st.phase == "emerge" then
					wantPos = Ag + side * 40 + dirRef * 16 + Vector3.new(0, 13, 0); wantLook = from:Lerp(head, 0.5)
				elseif st.phase == "spiral" then
					wantPos = Ag + side * 46 + dirRef * 18 + Vector3.new(0, 16, 0); wantLook = (Ag + Vector3.new(0, 18, 0)):Lerp(head, 0.6)
				elseif st.phase == "apex" then
					wantPos = Ag + side * 38 + dirRef * 20 + Vector3.new(0, 11, 0); wantLook = head
				elseif st.phase == "dive" then
					wantPos = divePt + side * 30 + dirRef * 14 + Vector3.new(0, 16, 0); wantLook = head:Lerp(divePt, 0.35)
				else
					wantPos = land + side * 28 + dirRef * 14 + Vector3.new(0, 11, 0); wantLook = item:GetPivot().Position:Lerp(divePt, 0.3)
				end
				wantLook = Vector3.new(wantLook.X, math.max(wantLook.Y, groundY + 1), wantLook.Z)
				if os.clock() > clearAt then
					clearAt = os.clock() + 0.1
					clearView(camLook); clearView(head)
				end
				camPos = camPos:Lerp(wantPos, 1 - math.exp(-dt * 2.2))
				camLook = camLook:Lerp(wantLook, 1 - math.exp(-dt * 6))
			end,
			onEvent = function(name, pos)
				if finished then return end
				if name == "rumble" then
					rumble(0.8, 0.3, 1.8)
				elseif name == "emerge" or name == "emerge2" then
					shake(0.9, 4); fovPunch(6)
					if screen then screen.Frames({ { "black", 0.03 }, { "white", 0.03 } }, color, 0.3) end
				elseif name == "grab" then
					trail.Enabled = true
					FxKit.Burst(from, color, 4, { rarity = rar, scale = 0.6, smoke = false })
					Wow.Coins(from, rar >= 5 and 14 or 22)
					shake(0.4, 2)
					if rar >= 5 then Wow.Strike(Vector3.new(from.X, groundY, from.Z), Color3.fromHex("ff4fd8")); play("Eclair", 1.1, 1) end
				elseif name == "roar" or name == "roar2" then
					shake(1.3, 3.5); fovPunch(7)
					if screen then screen.Frames({ { "white", 0.04 } }, color, 0.4) end
					if rar >= 5 then
						for i = 1, 3 do
							task.delay(i * 0.25, function()
								local a = math.random() * math.pi * 2
								Wow.Strike(Ag + Vector3.new(math.cos(a), 0, math.sin(a)) * math.random(14, 30), Color3.fromHex(({ "ff4fd8", "36d1ff", "b45cff" })[i]), 2)
								play("Eclair", 1 + i * 0.1, 0.8)
							end)
						end
					else
						play("Choeur", 1, 0.8)
					end
				elseif name == "impact2" then
					shake(0.7, 3)
				elseif name == "impact" then
					shake(1.2, 6); fovPunch(9)
					if screen then screen.Impact(rar) else flash(color, 0.2) end
					FxKit.Explosion(pos + Vector3.new(0, 1, 0), color, 1.1)
					Wow.Impact(pos + Vector3.new(0, 2, 0), groundY, rar, true)
					trail.Enabled = true
					local p0 = item:GetPivot().Position
					local t2 = os.clock()
					while os.clock() - t2 < 0.55 and not landed do
						local kk = (os.clock() - t2) / 0.55
						place(p0:Lerp(land, kk) + Vector3.new(0, math.sin(kk * math.pi) * 10, 0), kk * 16)
						RunService.RenderStepped:Wait()
					end
					landItem()
				end
			end,
		})
		local tw = os.clock()
		while not landed and os.clock() - tw < 1.5 do RunService.RenderStepped:Wait() end
		landItem()
		for _, p in faded do
			if p.Parent then p.LocalTransparencyModifier = fadedOld[p] end
		end
		local bobbing = true
		task.spawn(function()
			local tb = os.clock()
			while bobbing and item.Parent do place(land + Vector3.new(0, math.sin((os.clock() - tb) * 3) * 0.3, 0), (os.clock() - tb) * 1.5); RunService.RenderStepped:Wait() end
		end)
		-- 4) I appear and run to it
		if char and hrp and hum and snap then
			for _, d in snap.parts do
				if d.Parent and d:IsDescendantOf(char) and not d:FindFirstAncestor("ObjetEnMain") then d.LocalTransparencyModifier = 0 end
			end
			hum.WalkSpeed = 30
			local flat = (hrp.Position - land) * Vector3.new(1, 0, 1)
			local stand = Vector3.new(land.X, hrp.Position.Y, land.Z) + (flat.Magnitude > 0.1 and flat.Unit or dirRef) * 2.2
			setCamera(function()
				local p = hrp.Position
				return CFrame.lookAt(p + dirRef * 10 + side * 7 + Vector3.new(0, 5, 0), p:Lerp(land, 0.5))
			end)
			local controls
			-- this game has no default PlayerModule: never wait for it
			local ps = player:FindFirstChild("PlayerScripts")
			local pm = ps and ps:FindFirstChild("PlayerModule")
			if pm then pcall(function() controls = require(pm):GetControls() end) end
			if controls then controls:Disable() end
			hum:MoveTo(stand)
			local t3 = os.clock()
			while os.clock() - t3 < 2.6 and (hrp.Position * Vector3.new(1, 0, 1) - stand * Vector3.new(1, 0, 1)).Magnitude > 1.2 do RunService.Heartbeat:Wait() end
			hum:Move(Vector3.zero)
			hum.WalkSpeed = 0
			if controls then controls:Enable() end
			hrp.CFrame = CFrame.lookAt(hrp.Position, Vector3.new(land.X, hrp.Position.Y, land.Z))
			-- 5) grab it and pump it over the head
			bobbing = false
			char:SetAttribute("Lancer", true)
			local head = char:FindFirstChild("Head")
			local tl = os.clock()
			local poseConn = RunService.PreSimulation:Connect(function()
				local t = os.clock() - tl
				local pump = 0.5 + 0.5 * math.sin(t * 7 - math.pi / 2)
				liftPose(char, math.min(1, t * 3) * pump + (1 - math.min(1, t * 3)) * 0)
			end)
			local itemConn = RunService.RenderStepped:Connect(function()
				local t = os.clock() - tl
				local pump = 0.5 + 0.5 * math.sin(t * 7 - math.pi / 2)
				local top = (head and head.Position or hrp.Position + Vector3.new(0, 1.5, 0)) + Vector3.new(0, 2.4 + pump * 1.4, 0)
				item:PivotTo(CFrame.new(top) * CFrame.Angles(0, t * 2, 0))
			end)
			setCamera(function()
				local p = hrp.Position
				return CFrame.lookAt(p + hrp.CFrame.LookVector * 14 + Vector3.new(0, 3.5, 0), p + Vector3.new(0, 3.6, 0))
			end)
			play("Fanfare", 1, 1.2); play("Foule", 1, 1)
			-- the column moves BEHIND me: in front of the camera it hid both the item and my character
			endPillar()
			local dos = hrp.Position - hrp.CFrame.LookVector * 5
			FxKit.Pillar(Vector3.new(dos.X, groundY, dos.Z), color, 2.2, 5)
			FxKit.Burst(hrp.Position + Vector3.new(0, 5, 0), color, 4, { rarity = rar, scale = 0.45, smoke = false })
			for i = 1, 3 do
				task.wait(0.6)
				FxKit.Burst(hrp.Position + Vector3.new(0, 6, 0), color, 3, { smoke = false, scale = 0.55 })
				FxKit.GroundRing(Vector3.new(hrp.Position.X, groundY + 0.1, hrp.Position.Z), color, 16 + i * 4, 0.7)
				play("Ding", 1 + i * 0.12, 1.2)
				if rar >= 5 then
					-- lightning around me at every pump
					local ang = math.random() * math.pi * 2
					Wow.Strike(Vector3.new(hrp.Position.X + math.cos(ang) * 8, groundY, hrp.Position.Z + math.sin(ang) * 8), Color3.fromHex(({ "ff4fd8", "36d1ff", "b45cff" })[i]))
					play("Eclair", 1 + i * 0.1, 0.8)
				else
					Wow.Coins(hrp.Position + Vector3.new(0, 6, 0), 14)
				end
				shake(0.4, 1.2)
			end
			task.wait(0.4)
			poseConn:Disconnect(); itemConn:Disconnect()
			char:SetAttribute("Lancer", nil)
		else
			task.wait(1.5)
			bobbing = false
		end
		-- 6) the item pops into me
		FxKit.Burst(item:GetPivot().Position, color, 3, { smoke = false, scale = 0.55 })
		play("Achat", 1, 1)
		if aura then aura.Destroy() end
		if itemAura then itemAura.Destroy() end
		item:Destroy(); trailPart:Destroy()
	end

	function self.Finish()
		if finished then return end
		finished = true
		if camConn then camConn:Disconnect(); camConn = nil end
		if screen then screen.Clear(); screen = nil end
		if not began then return end
		active = math.max(0, active - 1)
		if active > 0 then return end -- another show still owns the screen
		local b = buildBanner()
		local tw = TweenService:Create(b.punch, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0 })
		tw:Play()
		tw.Completed:Once(function() if active == 0 then b.gui.Enabled = false end end)
		restoreWorld()
	end

	return self
end

return M
