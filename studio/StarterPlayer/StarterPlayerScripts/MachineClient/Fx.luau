-- Fx: helpers shared by the machine reveal (Ecran), the world reveal (Monde) and the Mythique event:
-- one-shot sounds, tweens, camera shake (stacked, decaying), GUI shake, and a tiny 2D particle system for the screen.
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")

local T = require(RS:WaitForChild("Shared"):WaitForChild("TirageConfig"))

local Fx = {}

-- ------------------------------------------------------------------ sounds
local folder = Instance.new("Folder")
folder.Name = "SonsTirage"
folder.Parent = SoundService

-- plays T.Sons[name] once (2D, or 3D when parent is a part/attachment)
function Fx.Sound(name: string, volume: number?, speed: number?, parent: Instance?)
	local s = T.Sons[name]
	if not s then return nil end
	local snd = Instance.new("Sound")
	snd.Name = name
	snd.SoundId = s[1]
	snd.Volume = (volume or 1) * s[2]
	snd.PlaybackSpeed = (speed or 1) * s[3]
	snd.Parent = parent or folder
	snd:Play()
	snd.Ended:Connect(function() snd:Destroy() end)
	task.delay(20, function() if snd.Parent then snd:Destroy() end end)
	return snd
end

task.spawn(function() -- warm the cache so the first reveal is not silent
	local list = {}
	for _, s in T.Sons do
		local snd = Instance.new("Sound")
		snd.SoundId = s[1]
		table.insert(list, snd)
	end
	for name in T.Textures do
		local img = Instance.new("ImageLabel")
		img.Image = T.Tex(name)
		table.insert(list, img)
	end
	pcall(ContentProvider.PreloadAsync, ContentProvider, list)
end)

-- ------------------------------------------------------------------ tweens
function Fx.Tween(obj: Instance, t: number, props, style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
	local tw = TweenService:Create(obj, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

-- ------------------------------------------------------------------ camera shake (added after the camera scripts)
local shakes = {}
function Fx.Shake(intensity: number, duration: number)
	table.insert(shakes, { i = intensity, d = duration, t0 = os.clock() })
end
RunService:BindToRenderStep("TirageSecousse", Enum.RenderPriority.Camera.Value + 2, function()
	if #shakes == 0 then return end
	local now, amp = os.clock(), 0
	for i = #shakes, 1, -1 do
		local s = shakes[i]
		local k = (now - s.t0) / s.d
		if k >= 1 then table.remove(shakes, i) else amp += s.i * (1 - k) ^ 2 end
	end
	if amp <= 0 then return end
	local cam = workspace.CurrentCamera
	local n = now * 38
	cam.CFrame = cam.CFrame * CFrame.Angles(
		math.noise(n, 0.3) * amp * 0.025, math.noise(0.7, n) * amp * 0.025, math.noise(n, n) * amp * 0.012)
end)

-- GUI shake around the element's current position
local guiShakes = {}
function Fx.ShakeGui(obj: GuiObject, amp: number, duration: number)
	local cur = guiShakes[obj]
	if cur then
		cur.amp = math.max(cur.amp, amp); cur.t0 = os.clock(); cur.d = duration
		return
	end
	guiShakes[obj] = { base = obj.Position, amp = amp, d = duration, t0 = os.clock() }
end
function Fx.StopShakeGui(obj: GuiObject)
	local s = guiShakes[obj]
	if s then obj.Position = s.base; guiShakes[obj] = nil end
end

-- ------------------------------------------------------------------ 2D particles (absolute pixels in `parent`)
-- p: Image (or nil = plain square Frame), Color, Size, Aspect, Pos (Vector2), Vel (Vector2 px/s), Grav, Drag,
--    Rot, RotVel, Life, Transp, Grow (size factor at the end), Flutter (rad/s, confetti flip), Z
local parts2d = {}
function Fx.Particle(parent: GuiObject, p)
	local isFrame = p.Image == nil
	local o = Instance.new(isFrame and "Frame" or "ImageLabel")
	o.BackgroundTransparency = isFrame and (p.Transp or 0) or 1
	o.BorderSizePixel = 0
	if isFrame then
		o.BackgroundColor3 = p.Color or Color3.new(1, 1, 1)
	else
		o.Image = p.Image
		o.ImageColor3 = p.Color or Color3.new(1, 1, 1)
		o.ImageTransparency = p.Transp or 0
	end
	o.AnchorPoint = Vector2.new(0.5, 0.5)
	o.Size = UDim2.fromOffset(p.Size, p.Size * (p.Aspect or 1))
	o.Position = UDim2.fromOffset(p.Pos.X, p.Pos.Y)
	o.Rotation = p.Rot or 0
	o.ZIndex = p.Z or 40
	o.Parent = parent
	table.insert(parts2d, {
		o = o, frame = isFrame, pos = p.Pos, vel = p.Vel or Vector2.zero, g = p.Grav or 0, drag = p.Drag or 0,
		rv = p.RotVel or 0, life = p.Life or 1, t = 0, size = p.Size, aspect = p.Aspect or 1, grow = p.Grow or 0,
		transp = p.Transp or 0, flutter = p.Flutter,
	})
	return o
end

RunService.RenderStepped:Connect(function(dt)
	for i = #parts2d, 1, -1 do
		local q = parts2d[i]
		q.t += dt
		if q.t >= q.life or not q.o.Parent then
			q.o:Destroy()
			table.remove(parts2d, i)
		else
			q.vel = q.vel * math.max(0, 1 - q.drag * dt) + Vector2.new(0, q.g * dt)
			q.pos += q.vel * dt
			local k = q.t / q.life
			local s = q.size * (1 + q.grow * k)
			local w = q.flutter and s * math.abs(math.cos(q.t * q.flutter)) or s
			q.o.Position = UDim2.fromOffset(q.pos.X, q.pos.Y)
			q.o.Rotation += q.rv * dt
			q.o.Size = UDim2.fromOffset(w, s * q.aspect)
			local tr = q.transp + (1 - q.transp) * (k ^ 3)
			if q.frame then q.o.BackgroundTransparency = tr else q.o.ImageTransparency = tr end
		end
	end
	local now = os.clock()
	for obj, s in guiShakes do
		local k = (now - s.t0) / s.d
		if k >= 1 or not obj.Parent then
			obj.Position = s.base
			guiShakes[obj] = nil
		else
			local a = s.amp * (1 - k)
			obj.Position = s.base + UDim2.fromOffset(math.random(-100, 100) / 100 * a, math.random(-100, 100) / 100 * a)
		end
	end
end)

-- burst of n particles from `at`, flying outwards
function Fx.Burst(parent: GuiObject, at: Vector2, n: number, p)
	for _ = 1, n do
		local ang = math.random() * math.pi * 2
		local sp = (p.Speed or 500) * (0.4 + math.random() * 0.8)
		local q = table.clone(p)
		q.Pos = at
		q.Vel = Vector2.new(math.cos(ang), math.sin(ang)) * sp
		q.Size = (p.Size or 20) * (0.5 + math.random())
		q.Rot = math.random(0, 360)
		q.RotVel = math.random(-200, 200)
		q.Life = (p.Life or 0.9) * (0.6 + math.random() * 0.7)
		if type(p.Color) == "table" then q.Color = p.Color[math.random(1, #p.Color)] end
		Fx.Particle(parent, q)
	end
end

-- confetti rain from the top of `parent`
function Fx.Confetti(parent: GuiObject, n: number, colors)
	local w = parent.AbsoluteSize.X
	for _ = 1, n do
		Fx.Particle(parent, {
			Color = colors[math.random(1, #colors)], Size = math.random(9, 16), Aspect = 0.55 + math.random() * 0.4,
			Pos = Vector2.new(math.random() * w, -20 - math.random() * 160), Vel = Vector2.new(math.random(-80, 80), math.random(120, 360)),
			Grav = 260, Drag = 0.6, Rot = math.random(0, 360), RotVel = math.random(-260, 260), Life = 2.4 + math.random() * 1.2,
			Flutter = 6 + math.random() * 8, Z = 60,
		})
	end
end

return Fx
