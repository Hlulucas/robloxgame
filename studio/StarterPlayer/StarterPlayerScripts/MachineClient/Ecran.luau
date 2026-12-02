-- Ecran: the on-screen reveal of MY machine pulls (Remotes.MachineRoll with ownerId == me).
-- A big Stud-UI microwave rises, black item silhouettes spin on its turntable while the countdown beeps. When the pull
-- holds an Épique or better the light inside "tells" it (rarity colour, flicker, shaking, sparks, lightning). DING:
-- the door flies open and the reveal grows with the rarity:
--   Commun / Rare  pop + sparkles + light ring
--   Épique         white flash, purple rays, shockwave, confetti, camera shake, "ÉPIQUE !" slam
--   Légendaire     impact frames (black/white/gold), slashes, golden rays, letters one by one, fanfare
--   Mythique       black-out, charging orb + lightning + particles sucked in, implosion, explosion, inverted impact
--                  frames, cracked screen, rainbow rays and title, then the camera flies to the giant avatar at the
--                  centre of the map (Mythique module)
-- Odds and the guarantee bar stay on screen. ENCORE pulls again (Remotes.MachineEncore) without leaving the screen,
-- a tap skips the animation (not the Mythique), OK sends the cards to the hotbar.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")

local UI = require(RS:WaitForChild("StudUI"))
local Motion = require(RS:WaitForChild("StudMotion"))
local Shared = RS:WaitForChild("Shared")
local C = require(Shared:WaitForChild("TowerConfig"))
local T = require(Shared:WaitForChild("TirageConfig"))
local Fx = require(script.Parent.Fx)
local Mythique = require(script.Parent.Mythique)
local Objets = Shared:WaitForChild("Objets")
local Remotes = Shared:WaitForChild("Remotes")

local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")

local Ecran = {}

local W, H = 1000, 600 -- design canvas of the scene, scaled to the screen
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local TITRES = { "COMMUN", "RARE !", "ÉPIQUE !", "LÉGENDAIRE !", "MYTHIQUE !!" }
local VUE = { Speed = 2.4, Zoom = 1.05, Height = 0.32, LookY = -0.2 } -- item on the turntable

local R -- every element of the gui, built once
local state = "idle" -- idle | playing | results | closing
local pending = nil
local skip, skippable = false, false
local rollT0 = 0
local current = nil
local spinning = {} -- [ViewportFrame] = { m, p0, a, speed }
local rainbows = {} -- UIGradients scrolling through the rainbow
local hidden, blur = {}, nil
local sounds = Motion.CreateSounds((function()
	local f = Instance.new("Folder"); f.Name = "SonsEcranTirage"; f.Parent = pg; return f
end)())

-- ------------------------------------------------------------------ small builders
local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in props do o[k] = v end
	if parent then o.Parent = parent end
	return o
end
local function corner(o, px) return new("UICorner", { CornerRadius = UDim.new(0, px) }, o) end
local function stroke(o, color, th, tr)
	return new("UIStroke", { Color = color, Thickness = th, Transparency = tr or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o)
end
local function grad(o, seq, rot)
	return new("UIGradient", { Color = typeof(seq) == "ColorSequence" and seq or ColorSequence.new(seq), Rotation = rot or 90 }, o)
end
local function img(parent, tex, props)
	local i = new("ImageLabel", { BackgroundTransparency = 1, Image = T.Tex(tex), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), ScaleType = Enum.ScaleType.Stretch }, nil)
	for k, v in props or {} do i[k] = v end
	i.Parent = parent
	return i
end

-- string.upper keeps French accents lowercase ("Légendaire" -> "LéGENDAIRE")
local ACCENTS = { ["é"] = "É", ["è"] = "È", ["ê"] = "Ê", ["ë"] = "Ë", ["à"] = "À", ["â"] = "Â", ["î"] = "Î", ["ï"] = "Ï",
	["ô"] = "Ô", ["ù"] = "Ù", ["û"] = "Û", ["ç"] = "Ç" }
local function upper(s)
	s = string.upper(s)
	for lo, up in ACCENTS do s = s:gsub(lo, up) end
	return s
end

-- scene pixels -> pixels inside the particle layer
local function toFx(x, y)
	return R.scene.AbsolutePosition - R.fx.AbsolutePosition + Vector2.new(x, y) * R.scale.Scale
end
local function centreFx() return R.fx.AbsoluteSize / 2 end

-- ------------------------------------------------------------------ item in a ViewportFrame, spinning
local function showItem(vp, key, opts)
	opts = opts or {}
	spinning[vp] = nil
	vp:ClearAllChildren()
	local tpl = Objets:FindFirstChild(key)
	if not tpl then return nil end
	local m = tpl:Clone()
	local cf, s = m:GetBoundingBox()
	local p0 = cf:Inverse() * m:GetPivot() -- the bounding box centre sits on the origin
	m:PivotTo(p0)
	m.Parent = vp
	local r = math.max(s.X, s.Y, s.Z)
	local cam = new("Camera", { FieldOfView = 32 }, vp)
	local dist = (r * 0.62) / math.tan(math.rad(16)) * (opts.Zoom or 1)
	cam.CFrame = CFrame.lookAt(Vector3.new(0, r * (opts.Height or 0.12), dist), Vector3.new(0, r * (opts.LookY or 0), 0))
	vp.CurrentCamera = cam
	local e = { m = m, p0 = p0, a = math.random() * 6, speed = opts.Speed or 1.2 }
	spinning[vp] = e
	return e
end

RunService.RenderStepped:Connect(function(dt)
	for vp, e in spinning do
		if not e.m.Parent then
			spinning[vp] = nil
		elseif e.speed ~= 0 then
			e.a += dt * e.speed
			e.m:PivotTo(CFrame.Angles(0, e.a, 0) * e.p0)
		end
	end
	local off = (os.clock() * 0.6) % 2 - 1
	for i = #rainbows, 1, -1 do
		local g = rainbows[i]
		if g.Parent then g.Offset = Vector2.new(off, 0) else table.remove(rainbows, i) end
	end
end)

-- ------------------------------------------------------------------ build the gui (once)
local function build()
	R = {}
	local g = new("ScreenGui", { Name = "TirageEcran", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 40,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = false }, pg)
	R.gui = g
	R.fond = new("Frame", { Name = "Fond", BackgroundColor3 = BLACK, BackgroundTransparency = 1, BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1), ZIndex = 1 }, g)
	R.vignette = img(g, "vignette", { Name = "Vignette", Size = UDim2.fromScale(1, 1), ImageColor3 = BLACK, ImageTransparency = 1, ZIndex = 2 })
	R.rayons = img(g, "rayons", { Name = "Rayons", Size = UDim2.fromScale(1.7, 1.7), SizeConstraint = Enum.SizeConstraint.RelativeXX,
		ImageTransparency = 1, ZIndex = 3 })
	R.rayGrad = grad(R.rayons, T.Rainbow, 0)
	R.rayGrad.Enabled = false
	R.soleil = img(g, "soleil", { Name = "Soleil", Size = UDim2.fromScale(1.15, 1.15), SizeConstraint = Enum.SizeConstraint.RelativeYY,
		ImageTransparency = 1, ZIndex = 4 })
	R.orbe = img(g, "orbe", { Name = "Orbe", Size = UDim2.fromOffset(0, 0), ImageTransparency = 1, ZIndex = 5 })

	R.scene = new("Frame", { Name = "Scene", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, H), ZIndex = 10 }, g)
	R.scale = new("UIScale", { Scale = 1 }, R.scene)
	R.fx = new("Frame", { Name = "Particules", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 50 }, g)

	R.impact = new("Frame", { Name = "Impact", BackgroundColor3 = BLACK, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1),
		Visible = false, ZIndex = 70 }, g)
	R.impactLines = img(R.impact, "vitesse", { Size = UDim2.fromScale(1.4, 1.4), SizeConstraint = Enum.SizeConstraint.RelativeXX, ZIndex = 2 })
	R.impactVue = new("ViewportFrame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.75, 0.75), SizeConstraint = Enum.SizeConstraint.RelativeYY, Ambient = WHITE, LightColor = WHITE, ZIndex = 3 }, R.impact)
	R.fissure = img(g, "fissure", { Name = "Fissure", Size = UDim2.fromScale(1.15, 1.15), SizeConstraint = Enum.SizeConstraint.RelativeXX,
		ImageTransparency = 1, ZIndex = 75 })
	R.flash = new("Frame", { Name = "Flash", BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1), ZIndex = 80 }, g)
	R.catcher = new("TextButton", { Name = "Passer", BackgroundTransparency = 1, Text = "", Size = UDim2.fromScale(1, 1),
		ZIndex = 90, Visible = false, AutoButtonColor = false }, g)
	R.catcher.Activated:Connect(function()
		if state == "playing" and skippable then skip = true end
	end)

	-- ---------------- the microwave (container "Four" scales and shakes as one)
	R.fourBase = UDim2.fromOffset(500, 292)
	R.four = new("Frame", { Name = "Four", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = R.fourBase,
		Size = UDim2.fromOffset(600, 380), ZIndex = 12 }, R.scene)
	R.fourScale = new("UIScale", { Scale = 1 }, R.four)
	R.halo = img(R.four, "glow", { Name = "Halo", Size = UDim2.fromOffset(900, 900), ImageTransparency = 1, ZIndex = 1 })
	local ombre = new("Frame", { Name = "Ombre", BackgroundColor3 = BLACK, BackgroundTransparency = 0.55, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(306, 202), Size = UDim2.fromOffset(560, 330), ZIndex = 2 }, R.four)
	corner(ombre, 34)
	for _, x in { 150, 450 } do
		local pied = new("Frame", { Name = "Pied", BackgroundColor3 = Color3.fromRGB(40, 42, 50), AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromOffset(x, 352), Size = UDim2.fromOffset(70, 18), ZIndex = 2 }, R.four)
		corner(pied, 6)
	end
	local micro = new("Frame", { Name = "Micro", BackgroundColor3 = WHITE, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(300, 190), Size = UDim2.fromOffset(560, 330), ZIndex = 3 }, R.four)
	corner(micro, 34)
	grad(micro, ColorSequence.new(Color3.fromRGB(252, 250, 246), Color3.fromRGB(190, 194, 204)), 90)
	stroke(micro, Color3.fromRGB(22, 24, 32), 5)
	local lis = new("Frame", { Name = "Lisere", BackgroundTransparency = 1, Position = UDim2.fromOffset(7, 7), Size = UDim2.new(1, -14, 1, -14), ZIndex = 2 }, micro)
	corner(lis, 28); stroke(lis, WHITE, 2, 0.35)

	-- cavity behind the door: light, turntable, the item
	R.cavite = new("Frame", { Name = "Cavite", BackgroundColor3 = BLACK, Position = UDim2.fromOffset(36, 38), Size = UDim2.fromOffset(332, 254),
		ClipsDescendants = true, ZIndex = 3 }, micro)
	corner(R.cavite, 16)
	R.caviteFond = new("Frame", { Name = "Fond", BackgroundColor3 = T.Lumiere:Lerp(BLACK, 0.55), BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 1 }, R.cavite)
	R.lumiere = img(R.cavite, "glow", { Name = "Lumiere", Size = UDim2.fromOffset(560, 560), ImageColor3 = T.Lumiere, ImageTransparency = 0.1, ZIndex = 2 })
	local plateau = new("Frame", { Name = "Plateau", BackgroundColor3 = Color3.fromRGB(236, 240, 248), BackgroundTransparency = 0.25,
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(250, 44), ZIndex = 3 }, R.cavite)
	corner(plateau, 22); stroke(plateau, WHITE, 2, 0.4)
	R.vue = new("ViewportFrame", { Name = "Vue", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ImageColor3 = BLACK,
		Ambient = Color3.fromRGB(190, 190, 190), LightColor = WHITE, LightDirection = Vector3.new(-0.6, -1, -0.8), ZIndex = 4 }, R.cavite)

	-- the door: hinge on the left, squashed to 0 to "open"
	R.porte = new("Frame", { Name = "Porte", BackgroundTransparency = 1, Position = UDim2.fromOffset(22, 24), Size = UDim2.fromOffset(360, 282),
		ZIndex = 5 }, micro)
	local cadre = new("Frame", { Name = "Cadre", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -24, 1, -24), ZIndex = 1 }, R.porte)
	corner(cadre, 16); stroke(cadre, Color3.fromRGB(50, 54, 66), 13)
	local vitre = new("Frame", { Name = "Vitre", BackgroundColor3 = Color3.fromRGB(8, 10, 16), BackgroundTransparency = 0.45,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -24, 1, -24), ZIndex = 2 }, R.porte)
	corner(vitre, 16)
	UI.StudsFlat(vitre, 3, 0.9)
	local reflet = new("Frame", { Name = "Reflet", BackgroundColor3 = WHITE, BackgroundTransparency = 0, Size = UDim2.fromScale(1, 1), ZIndex = 4 }, vitre)
	corner(reflet, 16)
	new("UIGradient", { Rotation = 35, Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 1), NumberSequenceKeypoint.new(0.36, 0.78),
		NumberSequenceKeypoint.new(0.44, 1), NumberSequenceKeypoint.new(0.5, 0.86), NumberSequenceKeypoint.new(0.54, 1),
		NumberSequenceKeypoint.new(1, 1) }) }, reflet)
	local poignee = new("Frame", { Name = "Poignee", BackgroundColor3 = Color3.fromRGB(214, 218, 228), AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -4, 0.5, 0), Size = UDim2.fromOffset(12, 170), ZIndex = 6 }, R.porte)
	corner(poignee, 6); stroke(poignee, Color3.fromRGB(22, 24, 32), 3)

	-- control panel with the countdown
	local panneau = new("Frame", { Name = "Panneau", BackgroundColor3 = WHITE, Position = UDim2.fromOffset(392, 24), Size = UDim2.fromOffset(146, 282), ZIndex = 4 }, micro)
	corner(panneau, 18)
	grad(panneau, ColorSequence.new(Color3.fromRGB(78, 84, 98), Color3.fromRGB(46, 50, 60)), 90)
	stroke(panneau, Color3.fromRGB(20, 22, 28), 4)
	R.niveau = UI.Text(panneau, "MACHINE", { Size = UDim2.fromOffset(130, 22), Position = UDim2.fromOffset(73, 22), Max = 17, ZIndex = 5 })
	local lcd = new("Frame", { Name = "Ecran", BackgroundColor3 = Color3.fromRGB(10, 18, 12), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(73, 70), Size = UDim2.fromOffset(122, 58), ZIndex = 5 }, panneau)
	corner(lcd, 10); stroke(lcd, BLACK, 3)
	R.chiffres = new("TextLabel", { Name = "Chiffres", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "0:00",
		FontFace = Font.fromEnum(Enum.Font.Arcade), TextSize = 36, TextColor3 = Color3.fromRGB(120, 255, 150), ZIndex = 6 }, lcd)
	new("UIStroke", { Color = Color3.fromRGB(120, 255, 150), Thickness = 1.5, Transparency = 0.65 }, R.chiffres)
	for row = 0, 2 do
		for col = 0, 2 do
			local key = new("Frame", { Name = "Touche", BackgroundColor3 = Color3.fromRGB(214, 218, 228), AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(33 + col * 40, 124 + row * 30), Size = UDim2.fromOffset(32, 21), ZIndex = 5 }, panneau)
			corner(key, 5); stroke(key, Color3.fromRGB(20, 22, 28), 2)
		end
	end
	R.go = new("Frame", { Name = "Go", BackgroundColor3 = WHITE, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(73, 236),
		Size = UDim2.fromOffset(60, 60), ZIndex = 5 }, panneau)
	corner(R.go, 30); grad(R.go, UI.ButtonThemes.green.fond, 90); stroke(R.go, Color3.fromRGB(15, 51, 4), 3)
	R.goScale = new("UIScale", { Scale = 1 }, R.go)
	UI.Text(R.go, "GO", { Size = UDim2.fromScale(0.8, 0.6), Max = 22, Stroke = Color3.fromRGB(15, 51, 4), ZIndex = 6 })

	-- ---------------- results, big title, bottom bar
	R.cartes = new("Frame", { Name = "Cartes", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 20 }, R.scene)
	R.titre = new("Frame", { Name = "Titre", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(500, 86),
		Size = UDim2.fromOffset(940, 120), ZIndex = 30 }, R.scene)
	R.bas = new("Frame", { Name = "Bas", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(500, 478),
		Size = UDim2.fromOffset(1000, 130), ZIndex = 25 }, R.scene)
	R.garantie = UI.ProgressBar(R.bas, { Name = "Garantie", Size = UDim2.fromOffset(440, 28), Position = UDim2.fromOffset(500, 14),
		AnchorPoint = Vector2.new(0.5, 0.5), Progress = 0, Text = "", Max = 17, ZIndex = 26 })
	local odds, parts = C.MachineOdds(), {}
	for i, r in C.RARITIES do
		table.insert(parts, string.format('<font color="#%s">%s %s %%</font>', r.Color:ToHex(), r.Name, string.format("%g", odds[i])))
	end
	R.chances = UI.Text(R.bas, "Chances : " .. table.concat(parts, "   "), { Name = "Chances", Rich = true, Font = "Bold",
		Size = UDim2.fromOffset(980, 22), Position = UDim2.fromOffset(500, 44), TextSize = 16, Thickness = 2, ZIndex = 26 })
	R.indice = UI.Text(R.bas, "Touche l'écran pour passer", { Name = "Indice", Font = "Bold", Size = UDim2.fromOffset(500, 22),
		Position = UDim2.fromOffset(500, 96), TextSize = 17, Color = Color3.fromRGB(220, 224, 232), ZIndex = 26 })
	R.message = UI.Text(R.bas, "", { Name = "Message", Size = UDim2.fromOffset(980, 40), Position = UDim2.fromOffset(500, 96), Max = 34,
		ZIndex = 27, Visible = false })
	R.message.Visible = false
	R.boutons = new("Frame", { Name = "Boutons", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(500, 62),
		Size = UDim2.fromOffset(460, 76), Visible = false, ZIndex = 27 }, R.bas)
	R.boutonsScale = new("UIScale", { Scale = 1 }, R.boutons)
	R.encore = UI.Button(R.boutons, { Name = "Encore", Theme = "green", Size = Vector2.new(250, 64), Position = UDim2.fromOffset(150, 40),
		Text = "ENCORE !", TextSize = 30, ZIndex = 28 })
	R.prix = UI.Pill(R.boutons, "", { Name = "Prix", Width = 150, Height = 26, TextSize = 17, Position = UDim2.fromOffset(150, 4), ZIndex = 40 })
	R.ok = UI.Button(R.boutons, { Name = "Ok", Theme = "gray", Size = Vector2.new(150, 64), Position = UDim2.fromOffset(372, 40),
		Text = "OK", TextSize = 30, ZIndex = 28 })
	Motion.BindButton(R.encore, 1.06, sounds)
	Motion.BindButton(R.ok, 1.06, sounds)

	local function fit() -- like the other menus, with room at the bottom on very wide screens
		R.scale.Scale = math.min(Motion.ScreenScale(), workspace.CurrentCamera.ViewportSize.Y / 650)
	end
	fit()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

	R.encore.Activated:Connect(function()
		if state ~= "results" or R.encoreBusy or not R.encoreReady then
			if state == "results" then Motion.Shake(R.encore) end
			return
		end
		R.encoreBusy = true
		UI.SetDisabled(R.encore, true)
		Remotes.MachineEncore:FireServer()
		task.delay(1.6, function() -- no roll came back (not enough money, too far): give the button back
			if R.encoreBusy and state == "results" then
				R.encoreBusy = false
				UI.SetDisabled(R.encore, false)
				Motion.Shake(R.encore)
			end
		end)
	end)
	R.ok.Activated:Connect(function() Ecran.Close() end)
end

-- ------------------------------------------------------------------ helpers of the show
local function pause(t)
	local t0 = os.clock()
	while os.clock() - t0 < t do
		if skip and skippable then return end
		RunService.Heartbeat:Wait()
	end
end

local function setWorldHidden(on)
	if on then
		for _, g in pg:GetChildren() do
			if g:IsA("ScreenGui") and g.Enabled and g ~= R.gui and g.Name ~= "Notifs" and g.Name ~= "AnnonceMythique" then
				g.Enabled = false
				table.insert(hidden, g)
			end
		end
		if not blur then blur = new("BlurEffect", { Name = "FlouTirage", Size = 0 }, Lighting) end
		Fx.Tween(blur, 0.3, { Size = 16 })
	else
		for _, g in hidden do if g.Parent then g.Enabled = true end end
		table.clear(hidden)
		if blur then
			local b = blur
			blur = nil
			Fx.Tween(b, 0.25, { Size = 0 }).Completed:Connect(function() b:Destroy() end)
		end
	end
end

local function flash(color, t, from)
	R.flash.BackgroundColor3 = color
	R.flash.BackgroundTransparency = from or 0
	Fx.Tween(R.flash, t, { BackgroundTransparency = 1 })
end

local function ring(color, size, t, tex)
	local r = img(R.fx, tex or "anneau", { Name = "Onde", Size = UDim2.fromOffset(60, 60), ImageColor3 = color, ZIndex = 45 })
	Fx.Tween(r, t, { Size = UDim2.fromOffset(size, size), ImageTransparency = 1 }, Enum.EasingStyle.Quart)
	task.delay(t + 0.05, function() r:Destroy() end)
end

local function showRays(color, transparency, speed, rainbow)
	R.rayons.ImageColor3 = color
	R.rayGrad.Enabled = rainbow == true
	if rainbow then table.insert(rainbows, R.rayGrad) end
	R.rayons.ImageTransparency = 1
	Fx.Tween(R.rayons, 0.35, { ImageTransparency = transparency })
	Motion.Spin(R.rayons, speed)
	R.soleil.ImageColor3 = color
	Fx.Tween(R.soleil, 0.35, { ImageTransparency = math.min(1, transparency + 0.25) })
	Motion.Spin(R.soleil, -speed * 0.6)
end

local function lightning(color, around, spread, size)
	local names = { "eclair_a", "eclair_b", "eclair_c" }
	local b = img(R.fx, names[math.random(1, 3)], { Name = "Eclair", ImageColor3 = color, ZIndex = 47,
		Size = UDim2.fromOffset(size or 260, (size or 260) * 1.3), Rotation = math.random(0, 360),
		Position = UDim2.fromOffset(around.X + math.random(-spread, spread), around.Y + math.random(-spread, spread)) })
	Fx.Tween(b, 0.16, { ImageTransparency = 1 })
	task.delay(0.2, function() b:Destroy() end)
end

local function slashes(color, n)
	for i = 1, n do
		local rot = (i % 2 == 0 and -1 or 1) * math.random(18, 42)
		local s = img(R.fx, "entaille", { Name = "Entaille", Size = UDim2.fromScale(0.5, 0.25), SizeConstraint = Enum.SizeConstraint.RelativeXX,
			ImageColor3 = color, Rotation = rot, ZIndex = 46,
			Position = UDim2.fromScale(0.5 + math.random(-12, 12) / 100, 0.5 + math.random(-10, 10) / 100) })
		Fx.Tween(s, 0.18, { Size = UDim2.fromScale(1.35, 0.6) }, Enum.EasingStyle.Quint)
		Fx.Tween(s, 0.32, { ImageTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(0.35, function() s:Destroy() end)
		Fx.Sound("Whoosh", 0.7, 0.9 + i * 0.12)
		task.wait(0.09)
	end
end

local function impactFrames(roll, frames)
	showItem(R.impactVue, roll.keys[roll.bestIndex], { Speed = 0, Zoom = 0.9 })
	R.impact.Visible = true
	for _, f in frames do
		R.impact.BackgroundColor3 = f[1]
		R.impactLines.ImageColor3 = f[2]
		R.impactLines.Rotation = math.random(0, 360)
		R.impactVue.ImageColor3 = f[3]
		task.wait(f[4] or 0.06)
	end
	R.impact.Visible = false
	spinning[R.impactVue] = nil
	R.impactVue:ClearAllChildren()
end

-- big rarity title: slam (Épique), letters one by one (Légendaire), chromatic rainbow (Mythique)
local function bigTitle(best)
	for _, d in R.titre:GetDescendants() do Motion.StopIdle(d) end
	R.titre:ClearAllChildren()
	local r = C.RARITIES[best]
	local kit = UI.Rarities[r.Kit] or UI.Rarities.Common
	local sc = new("UIScale", { Scale = 1 }, R.titre)
	local txt = TITRES[best]
	local p = { Name = "Texte", Size = UDim2.fromOffset(940, 120), Position = UDim2.fromScale(0.5, 0.5), Max = best >= 4 and 104 or 88,
		Gradient = kit.text, Stroke = kit.tab.bord, Thickness = 5, Offset = 5, ZIndex = 5 }
	if best == 5 then
		for i, col in { Color3.fromRGB(255, 40, 90), Color3.fromRGB(40, 230, 255) } do -- chromatic split, converging
			local ghost = UI.Text(R.titre, txt, { Name = "Fantome", Size = p.Size, Position = UDim2.new(0.5, i == 1 and -26 or 26, 0.5, 0),
				Max = p.Max, Color = col, Stroke = col, Thickness = 1, ZIndex = 2 })
			ghost.TextTransparency = 0.15
			Fx.Tween(ghost, 0.55, { Position = UDim2.fromScale(0.5, 0.5), TextTransparency = 1 }, Enum.EasingStyle.Quint)
		end
		p.Gradient = T.Rainbow
		p.Stroke = Color3.fromRGB(50, 0, 30)
	end
	local texte, ombre = UI.ShadowText(R.titre, txt, p)
	if best == 5 then
		local g = texte:FindFirstChildOfClass("UIGradient")
		if g then g.Rotation = 0; table.insert(rainbows, g) end
	end
	if best == 4 then
		-- letters one by one, each one bumps the title
		local n = utf8.len(txt) or #txt
		texte.MaxVisibleGraphemes = 0; ombre.MaxVisibleGraphemes = 0
		task.spawn(function()
			for k = 1, n do
				texte.MaxVisibleGraphemes = k; ombre.MaxVisibleGraphemes = k
				sc.Scale = 1.14
				Fx.Tween(sc, 0.08, { Scale = 1 })
				Fx.Sound("Tic", 1.2, 0.8 + k * 0.05)
				task.wait(0.055)
			end
			texte.MaxVisibleGraphemes = -1; ombre.MaxVisibleGraphemes = -1
		end)
	else
		sc.Scale = best >= 3 and 2.8 or 1.6
		R.titre.Rotation = best >= 3 and -7 or 0
		Fx.Tween(sc, 0.32, { Scale = 1 }, Enum.EasingStyle.Back)
		Fx.Tween(R.titre, 0.32, { Rotation = 0 }, Enum.EasingStyle.Back)
	end
	if best >= 3 then Motion.PulseScale(sc, 0.03, 3) end
end

-- one result card
local function makeCard(i, n, key, isNew)
	local it = C.ItemByKey[key]
	local r = C.RARITIES[it.Rarity]
	local kit = UI.Rarities[r.Kit] or UI.Rarities.Common
	local x = 500 + (i - (n + 1) / 2) * 262
	local holder = new("Frame", { Name = "Carte" .. i, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(x, 292), Size = UDim2.fromOffset(236, 304), ZIndex = 22 }, R.cartes)
	holder:SetAttribute("Slot", x)
	local sc = new("UIScale", { Scale = 0 }, holder)
	local halo = img(holder, "soleil", { Name = "Halo", Size = UDim2.fromOffset(480, 480), ImageColor3 = r.Color,
		ImageTransparency = it.Rarity >= 3 and 0.1 or 0.45, ZIndex = 1 })
	Motion.Spin(halo, it.Rarity >= 4 and 40 or 22)
	local card = new("Frame", { Name = "Corps", BackgroundColor3 = WHITE, Size = UDim2.fromScale(1, 1), ZIndex = 2 }, holder)
	corner(card, 22); grad(card, kit.tab.fond, 90); stroke(card, kit.tab.bord, 5)
	UI.StudsFlat(card, 3, 0.86)
	local win = new("Frame", { Name = "Fenetre", BackgroundColor3 = Color3.fromRGB(14, 16, 22), BackgroundTransparency = 0.12,
		Position = UDim2.fromOffset(13, 13), Size = UDim2.fromOffset(210, 176), ClipsDescendants = true, ZIndex = 4 }, card)
	corner(win, 16); stroke(win, kit.tab.bord, 3)
	img(win, "glow", { Name = "Lueur", Size = UDim2.fromOffset(320, 320), ImageColor3 = r.Color, ImageTransparency = 0.2, ZIndex = 1 })
	local vp = new("ViewportFrame", { Name = "Vue", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Ambient = Color3.fromRGB(200, 200, 200),
		LightColor = WHITE, LightDirection = Vector3.new(-0.6, -1, -0.8), ZIndex = 2 }, win)
	showItem(vp, key, { Speed = 1.1, Height = 0.18 })
	UI.ShadowText(card, upper(r.Name), { Name = "Rarete", Size = UDim2.fromOffset(222, 40), Position = UDim2.fromOffset(118, 214), Max = 34,
		Gradient = kit.text, Stroke = kit.tab.bord, Thickness = 3, ZIndex = 8 })
	UI.Text(card, it.Name, { Name = "Nom", Size = UDim2.fromOffset(222, 26), Position = UDim2.fromOffset(118, 248), Max = 22, ZIndex = 8 })
	local pill = UI.Pill(card, C.Format(it.Price), { Name = "Valeur", Width = 132, Height = 28, TextSize = 19, Position = UDim2.fromOffset(118, 282), ZIndex = 9 })
	local t = pill:FindFirstChild("Texte")
	if t then UI.Gradient(t, UI.TextGradients.Money, 90) end
	if isNew then
		local b = new("Frame", { Name = "Nouveau", BackgroundColor3 = Color3.fromRGB(255, 52, 92), AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(40, 8), Size = UDim2.fromOffset(118, 32), Rotation = -12, ZIndex = 12 }, card)
		corner(b, 10); stroke(b, Color3.fromRGB(60, 0, 16), 3)
		UI.Text(b, "NOUVEAU !", { Size = UDim2.new(1, -8, 1, -4), Max = 19, ZIndex = 13 })
		Motion.PulseScale(new("UIScale", { Scale = 1 }, b), 0.08, 5)
	end
	return holder, sc, it, r
end

local function cardsOut(roll)
	Fx.Tween(R.fourScale, 0.22, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	local n = #roll.keys
	local order = {}
	for i = 1, n do if i ~= roll.bestIndex then table.insert(order, i) end end
	table.insert(order, roll.bestIndex) -- the best card lands last
	for _, i in order do
		local key = roll.keys[i]
		local holder, sc, it, r = makeCard(i, n, key, roll.info.New and roll.info.New[i])
		local slot = holder.Position
		holder.Position = UDim2.fromOffset(500, 292)
		Fx.Tween(holder, 0.45, { Position = slot }, Enum.EasingStyle.Back)
		Fx.Tween(sc, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
		Fx.Sound(it.Rarity >= 2 and "Rare" or "Commun", 0.8, 1 + i * 0.06)
		task.delay(0.25, function()
			if not R.cartes.Parent then return end
			Fx.Burst(R.fx, toFx(holder:GetAttribute("Slot"), 292), 8 + it.Rarity * 5,
				{ Image = T.Tex("etoile"), Color = { r.Color, WHITE }, Size = 30, Speed = 560, Life = 0.9, Drag = 2.5 })
		end)
		pause(n > 1 and 0.16 or 0.05)
	end
end

local function rewardText()
	local free = player:GetAttribute("TiragesGratuits") or 0
	if free > 0 then return "GRATUIT x" .. free end
	local lvl = C.MACHINE.Levels[player:GetAttribute("Machine") or 1] or C.MACHINE.Levels[1]
	return C.Format(C.MachineCost(player:GetAttribute("Floors") or 1) * lvl.Count)
end

local function updateGarantie(pity)
	local left = math.max(1, C.MACHINE.Pity - pity)
	local fill = R.garantie:FindFirstChild("Remplissage")
	if fill then Fx.Tween(fill, 0.5, { Size = UDim2.new(math.clamp(pity / C.MACHINE.Pity, 0, 1), 0, 1, 0) }) end
	local v = R.garantie:FindFirstChild("Valeur")
	if v then v.Text = string.format('<font color="#FFD23F">Légendaire</font> garanti dans <b>%d</b> objet%s', left, left > 1 and "s" or "") end
end

local function setBottom(mode)
	if mode == "play" then
		R.boutons.Visible = false
		R.message.Visible = false
		R.indice.Visible = skippable
	else
		R.indice.Visible = false
		R.boutons.Visible = true
		R.boutonsScale.Scale = 0.4
		Fx.Tween(R.boutonsScale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	end
end

local function stopIdleIn(root)
	for _, d in root:GetDescendants() do Motion.StopIdle(d) end
end

local function resetScene()
	Fx.StopShakeGui(R.four)
	R.porte.Size = UDim2.fromOffset(360, 282)
	R.porte.Visible = true
	R.fourScale.Scale = 1
	R.four.Position = R.fourBase
	R.four.Visible = true
	R.halo.ImageTransparency = 1
	R.lumiere.ImageColor3 = T.Lumiere
	R.lumiere.ImageTransparency = 0.1
	R.caviteFond.BackgroundColor3 = T.Lumiere:Lerp(BLACK, 0.55)
	R.vue.ImageColor3 = BLACK
	R.chiffres.Text = "0:00"
	R.chiffres.TextColor3 = Color3.fromRGB(120, 255, 150)
	stopIdleIn(R.titre)
	R.titre:ClearAllChildren()
	R.titre.Rotation = 0
	stopIdleIn(R.cartes)
	for _, c in R.cartes:GetChildren() do c:Destroy() end
	for _, o in { R.rayons, R.soleil, R.orbe } do Motion.StopIdle(o); o.ImageTransparency = 1 end
	R.rayGrad.Enabled = false
	R.fissure.ImageTransparency = 1
	R.impact.Visible = false
	Fx.Tween(R.fond, 0.2, { BackgroundTransparency = 0.35 })
	if current then R.niveau.Text = "MACHINE NV." .. (player:GetAttribute("Machine") or 1) end
end

-- ------------------------------------------------------------------ phases
local function tell(roll, rem)
	local best = roll.best
	local col = T.Glow[best]
	Fx.Tween(R.lumiere, 0.25, { ImageColor3 = col })
	Fx.Tween(R.caviteFond, 0.25, { BackgroundColor3 = col:Lerp(BLACK, 0.45) })
	R.halo.ImageColor3 = col
	Fx.Tween(R.halo, rem, { ImageTransparency = best >= 4 and 0.15 or 0.45 })
	Fx.ShakeGui(R.four, best == 3 and 3 or (best == 4 and 6 or 10), rem + 0.25)
	if best >= 4 then Fx.Sound("Eclair", 0.6) end
	if best == 5 then
		Fx.Sound("Charge")
		Fx.Shake(1.2, rem + 0.4)
		Fx.Tween(R.fond, rem, { BackgroundTransparency = 0.08 })
		R.chiffres.TextColor3 = Color3.fromRGB(255, 80, 120)
	end
	local glitch = { "ERR", "!!!", "?!?", "0:0?", "MYTH" }
	local t0 = os.clock()
	while os.clock() - t0 < rem and state == "playing" do
		if skip and skippable then break end
		R.lumiere.ImageTransparency = math.random() < 0.22 and 0.65 or 0.02
		local cav = R.cavite.AbsolutePosition + R.cavite.AbsoluteSize / 2 - R.fx.AbsolutePosition
		Fx.Burst(R.fx, cav + Vector2.new(math.random(-130, 130), math.random(-100, 100)), best == 3 and 1 or 2,
			{ Image = T.Tex("etoile"), Color = { col, WHITE }, Size = 24, Speed = 460, Life = 0.6, Drag = 1.5 })
		if best >= 4 and math.random() < 0.3 then
			lightning(best == 5 and WHITE or col, cav, 220, 220)
		end
		if best == 5 then
			R.lumiere.ImageColor3 = T.Glow[math.random(2, 5)]
			R.chiffres.Text = glitch[math.random(1, #glitch)]
			if math.random() < 0.06 then
				R.fissure.ImageTransparency = 0.55
				Fx.Tween(R.fissure, 0.2, { ImageTransparency = 1 })
			end
		end
		task.wait(0.05)
	end
end

local function spin(roll)
	local best = roll.best
	local dur = T.Spin[best]
	local tellAt = best >= 3 and (dur - T.Tell[best]) or math.huge
	R.goScale.Scale = 0.8
	Fx.Tween(R.goScale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
	local t0 = os.clock()
	local gap, lastSec, told = 0.06, -1, false
	while true do
		local el = os.clock() - t0
		if el >= dur or (skip and skippable) then break end
		if #roll.pool > 0 then showItem(R.vue, roll.pool[math.random(1, #roll.pool)], VUE) end
		Fx.Sound("Tic", 1, 0.9 + el * 0.25)
		local sec = math.ceil(math.max(0, dur - el))
		if sec ~= lastSec and not told then
			lastSec = sec
			R.chiffres.Text = "0:0" .. sec
			Fx.Sound("Bip")
		end
		if not told and el >= tellAt then
			told = true
			task.spawn(tell, roll, dur - el)
		end
		local w0 = os.clock()
		while os.clock() - w0 < gap do
			if skip and skippable then break end
			if not told then R.lumiere.ImageTransparency = 0.1 + math.sin(os.clock() * 14) * 0.06 end
			RunService.Heartbeat:Wait()
		end
		gap = math.min(gap * 1.17, 0.3)
	end
	showItem(R.vue, roll.keys[roll.bestIndex], VUE)
	if best < 5 then R.chiffres.Text = "0:00" end
end

local function openDoor(fast)
	Fx.Sound("Ding")
	R.chiffres.Text = "DING!"
	Fx.StopShakeGui(R.four)
	Fx.Tween(R.porte, fast and 0.12 or 0.2, { Size = UDim2.fromOffset(0, 282) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	Fx.Tween(R.lumiere, 0.15, { ImageTransparency = 0 })
	R.vue.ImageColor3 = WHITE
end

local function revealSimple(roll)
	openDoor(false)
	pause(0.22)
	local col = T.Glow[roll.best]
	flash(col, 0.3, 0.55)
	ring(col, 900, 0.55)
	if roll.best == 2 then
		ring(WHITE, 600, 0.45, "onde")
		showRays(col, 0.6, 18)
	end
	bigTitle(roll.best)
	cardsOut(roll)
end

local function revealEpic(roll)
	openDoor(false)
	pause(0.14)
	flash(WHITE, 0.45)
	Fx.Sound("Impact")
	Fx.Sound("Epique")
	Fx.Shake(1.4, 0.5)
	Fx.ShakeGui(R.scene, 10, 0.4)
	ring(T.Glow[3], 1500, 0.7)
	ring(WHITE, 950, 0.5, "onde")
	showRays(T.Glow[3], 0.3, 30)
	bigTitle(3)
	Fx.Confetti(R.fx, 70, { T.Glow[3], Color3.fromRGB(255, 120, 220), WHITE, Color3.fromRGB(120, 200, 255) })
	cardsOut(roll)
end

local function revealLegendary(roll)
	openDoor(true)
	pause(0.1)
	Fx.Sound("GrosImpact")
	Fx.Shake(2.6, 0.7)
	impactFrames(roll, {
		{ BLACK, WHITE, WHITE, 0.07 },
		{ WHITE, BLACK, BLACK, 0.07 },
		{ Color3.fromRGB(255, 190, 40), WHITE, BLACK, 0.06 },
	})
	flash(Color3.fromRGB(255, 232, 160), 0.55)
	Fx.Tween(R.fourScale, 0.18, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	task.spawn(slashes, Color3.fromRGB(255, 224, 120), 3)
	ring(T.Glow[4], 1700, 0.8)
	ring(WHITE, 1100, 0.6, "onde")
	showRays(T.Glow[4], 0.2, 24)
	Fx.ShakeGui(R.scene, 14, 0.5)
	bigTitle(4)
	Fx.Sound("Fanfare")
	local w = R.fx.AbsoluteSize.X
	for _ = 1, 46 do -- golden star rain
		Fx.Particle(R.fx, { Image = T.Tex("etoile"), Color = math.random() < 0.7 and T.Glow[4] or WHITE, Size = math.random(22, 44),
			Pos = Vector2.new(math.random() * w, -40 - math.random() * 300), Vel = Vector2.new(math.random(-40, 40), math.random(220, 420)),
			Grav = 120, RotVel = math.random(-180, 180), Life = 2.6, Z = 44 })
	end
	pause(0.35)
	cardsOut(roll)
end

local function revealMythic(roll)
	skippable = false
	R.indice.Visible = false
	local pink = T.Glow[5]
	-- black-out: the microwave gets sucked into an orb
	Fx.Tween(R.fond, 0.2, { BackgroundTransparency = 0 })
	Fx.Tween(R.vignette, 0.2, { ImageTransparency = 0 })
	Fx.Tween(R.fourScale, 0.35, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	R.orbe.ImageColor3 = pink
	R.orbe.ImageTransparency = 0
	R.orbe.Size = UDim2.fromOffset(40, 40)
	Fx.Tween(R.orbe, 1.15, { Size = UDim2.fromOffset(320, 320) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	Motion.Spin(R.orbe, 280)
	local t0 = os.clock()
	while os.clock() - t0 < 1.2 do
		local c = centreFx()
		for _ = 1, 3 do
			local ang = math.random() * math.pi * 2
			local from = c + Vector2.new(math.cos(ang), math.sin(ang)) * math.random(380, 700)
			Fx.Particle(R.fx, { Image = T.Tex("etoile"), Color = math.random() < 0.5 and pink or WHITE, Size = math.random(14, 32),
				Pos = from, Vel = (c - from) * 2.1, Life = 0.46, Z = 46 })
		end
		if math.random() < 0.5 then lightning(math.random() < 0.5 and pink or WHITE, c, 170, 300) end
		if math.random() < 0.08 then
			R.fissure.ImageTransparency = 0.5
			Fx.Tween(R.fissure, 0.2, { ImageTransparency = 1 })
		end
		Fx.Shake(0.45, 0.15)
		task.wait(0.05)
	end
	-- implosion
	Fx.Tween(R.orbe, 0.14, { Size = UDim2.fromOffset(26, 26) }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	task.wait(0.16)
	-- EXPLOSION
	Motion.StopIdle(R.orbe)
	R.orbe.ImageTransparency = 1
	flash(WHITE, 0.8)
	Fx.Sound("Mythique")
	Fx.Sound("Eclair")
	task.delay(0.2, function() Fx.Sound("Choeur") end)
	Fx.Shake(4, 1.1)
	Fx.ShakeGui(R.scene, 18, 0.7)
	impactFrames(roll, {
		{ BLACK, WHITE, WHITE, 0.06 },
		{ WHITE, BLACK, BLACK, 0.06 },
		{ pink, WHITE, BLACK, 0.05 },
		{ BLACK, pink, WHITE, 0.06 },
	})
	R.fissure.ImageColor3 = WHITE
	R.fissure.ImageTransparency = 0.1
	Fx.Tween(R.fissure, 1.4, { ImageTransparency = 1 })
	for k, col in { pink, WHITE, Color3.fromRGB(90, 230, 255) } do
		task.delay(k * 0.09, function() ring(col, 2600, 0.85) end)
	end
	ring(WHITE, 1600, 0.6, "onde")
	Fx.Tween(R.fond, 0.4, { BackgroundTransparency = 0.25 })
	showRays(WHITE, 0.12, 36, true)
	bigTitle(5)
	local rainbow = {}
	for _, kp in T.Rainbow.Keypoints do table.insert(rainbow, kp.Value) end
	Fx.Confetti(R.fx, 150, rainbow)
	Fx.Burst(R.fx, centreFx(), 60, { Image = T.Tex("etoile"), Color = { pink, WHITE, Color3.fromRGB(255, 230, 90) }, Size = 40, Speed = 900, Life = 1.3, Drag = 1.8 })
	cardsOut(roll)
	-- then the giant avatar at the centre of the map
	task.wait(1.2)
	R.message.Text = "TON AVATAR APPARAÎT AU CENTRE DE LA MAP !"
	R.message.Visible = true
	local g = R.message:FindFirstChildOfClass("UIGradient") or grad(R.message, T.Rainbow, 0)
	table.insert(rainbows, g)
	local msc = R.message:FindFirstChildOfClass("UIScale") or new("UIScale", { Scale = 1 }, R.message)
	Motion.PulseScale(msc, 0.06, 6)
	local ev = Mythique.WaitMine(6)
	if ev then
		R.gui.Enabled = false
		if blur then blur.Size = 0 end
		Mythique.Cinematic(ev)
		if blur then Fx.Tween(blur, 0.3, { Size = 16 }) end
		R.gui.Enabled = true
	end
	R.message.Visible = false
	Motion.StopIdle(msc)
end

-- ------------------------------------------------------------------ main flow
local function results(roll)
	if current ~= roll then return end
	state = "results"
	R.catcher.Visible = false
	skip = false
	updateGarantie(roll.info.Pity or 0)
	local tx = R.prix:FindFirstChild("Texte")
	if tx then tx.Text = rewardText() end
	R.encoreReady = false
	UI.SetDisabled(R.encore, true)
	setBottom("results")
	local ready = rollT0 + (C.MACHINE.Reveal[roll.best] or 3) + 0.15
	task.spawn(function()
		while os.clock() < ready and current == roll and state == "results" do task.wait(0.05) end
		if current == roll and state == "results" then
			R.encoreReady = true
			UI.SetDisabled(R.encore, false)
		end
	end)
	task.delay(roll.best >= 4 and 14 or 8, function() -- nobody touches anything: close by itself
		if current == roll and state == "results" and not R.encoreBusy then Ecran.Close() end
	end)
end

local function run(roll)
	current = roll
	state = "playing"
	skip = false
	skippable = roll.best <= 4
	rollT0 = os.clock()
	R.encoreBusy = false
	local first = not R.gui.Enabled
	resetScene()
	setBottom("play")
	updateGarantie(math.max(0, (roll.info.Pity or 0) - #roll.keys))
	R.gui.Enabled = true
	R.catcher.Visible = true
	if first then
		setWorldHidden(true)
		R.fond.BackgroundTransparency = 1
		Fx.Tween(R.fond, 0.3, { BackgroundTransparency = 0.35 })
		Fx.Tween(R.vignette, 0.3, { ImageTransparency = 0.2 })
		R.fourScale.Scale = 0.3
		R.four.Position = R.fourBase + UDim2.fromOffset(0, 420)
		Fx.Tween(R.four, 0.42, { Position = R.fourBase }, Enum.EasingStyle.Back)
		Fx.Tween(R.fourScale, 0.42, { Scale = 1 }, Enum.EasingStyle.Back)
		Motion.Play(sounds, "Ouverture")
	else
		R.fourScale.Scale = 0
		Fx.Tween(R.fourScale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	end
	Fx.Sound("Ouvrir")
	pause(first and 0.4 or 0.25)
	spin(roll)
	if roll.best == 5 then
		revealMythic(roll)
	elseif roll.best == 4 then
		revealLegendary(roll)
	elseif roll.best == 3 then
		revealEpic(roll)
	else
		revealSimple(roll)
	end
	results(roll)
end

function Ecran.Play(keys, pool, info)
	if not R then build() end
	local roll = { keys = keys, pool = pool, info = info or {}, best = 1, bestIndex = 1 }
	for i, k in keys do
		local it = C.ItemByKey[k]
		if it and it.Rarity > roll.best then roll.best = it.Rarity; roll.bestIndex = i end
	end
	if state == "idle" or state == "results" then
		task.spawn(run, roll)
	else
		pending = roll
	end
end

function Ecran.Close()
	if state ~= "results" then return end
	state = "closing"
	current = nil
	for _, c in R.cartes:GetChildren() do
		if c:IsA("Frame") then
			Fx.Tween(c, 0.35, { Position = UDim2.fromOffset(500, 760) }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
			local sc = c:FindFirstChildOfClass("UIScale")
			if sc then Fx.Tween(sc, 0.35, { Scale = 0.25 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In) end
		end
	end
	Fx.Sound("Whoosh", 0.6)
	local tsc = R.titre:FindFirstChildOfClass("UIScale")
	if tsc then Motion.StopIdle(tsc); Fx.Tween(tsc, 0.25, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In) end
	Fx.Tween(R.boutonsScale, 0.2, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	Fx.Tween(R.fond, 0.35, { BackgroundTransparency = 1 })
	Fx.Tween(R.vignette, 0.35, { ImageTransparency = 1 })
	Fx.Tween(R.rayons, 0.3, { ImageTransparency = 1 })
	Fx.Tween(R.soleil, 0.3, { ImageTransparency = 1 })
	setWorldHidden(false)
	task.wait(0.38)
	R.gui.Enabled = false
	stopIdleIn(R.cartes)
	stopIdleIn(R.titre)
	for _, c in R.cartes:GetChildren() do c:Destroy() end
	for vp in spinning do if vp ~= R.vue then spinning[vp] = nil end end
	state = "idle"
	if pending then
		local p = pending
		pending = nil
		task.spawn(run, p)
	end
end

function Ecran.IsOpen() return state ~= "idle" end

return Ecran
