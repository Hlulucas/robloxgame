-- TutorielClient: draws the new-player tutorial. The server owns the step (player attribute "Tuto" 1..6, nil = none,
-- see TutorielService); this script only shows it:
--  * a Stud UI card under the top bar: sticker icon, step pips, instruction + hint, PASSER (2 clicks) and SUIVANT
--  * a bouncing pin, a Highlight and a glowing beam (light pulses flowing forward) from your feet to the 3D target
--    (step 2 the microwave, 4 the pedestal of the cooked item, 5 the item machine)
--  * a pulsing halo + a pointing cursor on the hotbar slot (step 1) and on the STOP button (step 3)
--  * an arrow on the edge of the screen when the 3D target is out of view
-- Everything hides while a cinematic owns the camera (machine reveals).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")

local UI = require(RS:WaitForChild("StudUI"))
local Motion = require(RS:WaitForChild("StudMotion"))
local C = require(RS:WaitForChild("Shared"):WaitForChild("TowerConfig"))
local Remote = RS.Shared:WaitForChild("Remotes"):WaitForChild("Tuto")

local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")

local LAST = 6
local YELLOW = Color3.fromHex("FFD23F")
local ICONS = {
	"rbxassetid://103221199549707", -- Cursor 1st Outline
	"rbxassetid://125727545883099", -- Location Pin 1st Outline
	"rbxassetid://113143163773771", -- Exclamation Mark 1st Outline
	"rbxassetid://105103627769338", -- Golden Star 1st Outline
	"rbxassetid://104176064095987", -- Purple Gift 1st Outline
	"rbxassetid://85191169051998",  -- Golden Trophy 1st Outline
}
local PIN, CURSOR = ICONS[2], ICONS[1]
local function hl(s) return '<font color="#FFD23F">' .. s .. "</font>" end

-- [step] = { instruction, hint }; a server message (attribute "TutoMsg") replaces them until the next step
local TEXTS = {
	{ "PRENDS UN OBJET", "Clique sur ta %s en bas de l'écran (ou touche " .. hl("1") .. ")" },
	{ "VA AU MICRO-ONDES", "Suis la flèche jusqu'à ton micro-ondes et appuie sur " .. hl("E") .. " pour cuisiner" },
	{ "STOP AVANT LE BOUM !", "Le multiplicateur monte... clique " .. hl("STOP") .. " (ou " .. hl("E") .. ") avant que ça explose !" },
	{ "TON OBJET RAPPORTE !", "Il est posé sur un socle de ta vitrine : il te gagne de l'argent " .. '<font color="#7DFF4D">chaque seconde</font>' },
	{ "TIRE À LA MACHINE", "Il te faut plus d'objets ! Ton premier tirage est " .. hl("GRATUIT") .. " : appuie sur " .. hl("E") },
	{ "À TOI DE JOUER !", "Remplis tes socles, améliore ton micro-ondes, construis des étages... et vise les " .. '<font color="#FF5AD7">Mythiques</font>' .. " !" },
}
local MESSAGES = {
	boom = { "BOUM ! RÉESSAIE", "Trop tard, l'objet a explosé ! Recommence et clique " .. hl("STOP") .. " plus tôt" },
	boomvide = { "BOUM ! PLUS D'OBJETS", "Tout a explosé ! Tire de nouveaux objets à la machine : le premier est " .. hl("GRATUIT") },
	reserve = { "SOCLES PLEINS", "Ton objet est rangé dans " .. hl("Mes objets") .. ". Tire de nouveaux objets à la machine !" },
	encore = { "PRENDS UN NOUVEL OBJET", "Clique sur un objet en bas de l'écran pour le prendre en main" },
}
local LABELS = { [2] = "MICRO-ONDES", [4] = "TON OBJET", [5] = "MACHINE" }

-- ---------------------------------------------------------------- the card
local gui = UI.ScreenGui("Tutoriel", 8, { Parent = pg })
local sounds = Motion.CreateSounds(gui:WaitForChild("Sons"))
local topBar = pg:WaitForChild("BarreHaut", 10)
if topBar then gui.IgnoreGuiInset = topBar.IgnoreGuiInset end

local root = Instance.new("Frame")
root.Name = "Racine"; root.BackgroundTransparency = 1; root.Size = UDim2.fromOffset(480, 200)
root.AnchorPoint = Vector2.new(0.5, 0); root.Position = UDim2.new(0.5, 0, 0, 100); root.Visible = false; root.Parent = gui
local windowScale = Instance.new("UIScale"); windowScale.Name = "WindowScale"; windowScale.Parent = root
Motion.BindResponsive(windowScale, 0.85)

local card = Instance.new("Frame")
card.Name = "Carte"; card.BackgroundTransparency = 1; card.Size = UDim2.fromScale(1, 1)
card.AnchorPoint = Vector2.new(0.5, 0.5); card.Position = UDim2.fromScale(0.5, 0.5); card.Parent = root
local pop = Instance.new("UIScale"); pop.Name = "Pop"; pop.Parent = card

local body = Instance.new("Frame")
body.Name = "Corps"; body.BackgroundColor3 = Color3.new(0, 0, 0); body.BackgroundTransparency = 0.4; body.BorderSizePixel = 0
body.Size = UDim2.fromOffset(480, 108); body.Position = UDim2.fromOffset(0, 36); body.ZIndex = 2; body.Parent = card
UI.Corner(body, 8)
UI.Stroke(body, UI.Colors.StrokeDark, 3)
UI.InnerLine(body, "Lisere", 6, Color3.new(1, 1, 1), 1.2, 0.7, 6, 3)

local HEADER_INK = Color3.fromRGB(64, 34, 0)
local header = UI.StudPanel(card, { Name = "Entete", Size = UDim2.fromOffset(480, 44), Gradient = "amber", ZIndex = 4 })
UI.ShadowText(header, "TUTORIEL", { Name = "Titre", ShadowName = "TitreOmbre", Size = UDim2.fromOffset(150, 30), Position = UDim2.new(0, 98, 0.5, 1),
	AnchorPoint = Vector2.new(0, 0.5), AlignX = Enum.TextXAlignment.Left, TextSize = 24, Stroke = HEADER_INK, Thickness = 3, ZIndex = 8 })

local pips = Instance.new("Frame")
pips.Name = "Etapes"; pips.BackgroundTransparency = 1; pips.Size = UDim2.fromOffset(LAST * 20, 16); pips.AnchorPoint = Vector2.new(0, 0.5)
pips.Position = UDim2.new(0, 236, 0.5, 0); pips.ZIndex = 8; pips.Parent = header
local layout = Instance.new("UIListLayout")
layout.FillDirection = Enum.FillDirection.Horizontal; layout.Padding = UDim.new(0, 5)
layout.VerticalAlignment = Enum.VerticalAlignment.Center; layout.SortOrder = Enum.SortOrder.LayoutOrder; layout.Parent = pips
local pipList = {}
for i = 1, LAST do
	local p = Instance.new("Frame")
	p.Name = "Etape" .. i; p.Size = UDim2.fromOffset(15, 15); p.BorderSizePixel = 0; p.LayoutOrder = i; p.ZIndex = 8; p.Parent = pips
	UI.Corner(p, 4); UI.Stroke(p, HEADER_INK, 2.2)
	pipList[i] = p
end

local skip = UI.Button(card, { Name = "Passer", Style = "Chunky", Theme = "gray", Size = Vector2.new(104, 36), Position = UDim2.new(1, -60, 0, 22),
	Text = "PASSER", FixedTextSize = 17, ZIndex = 10 })
local icon = UI.Image(card, ICONS[1], { Name = "Icone", Size = UDim2.fromOffset(92, 92), Position = UDim2.fromOffset(48, 46), Rotation = -10, ZIndex = 12 })
local title, titleShadow = UI.ShadowText(card, "", { Name = "Consigne", ShadowName = "ConsigneOmbre", Size = UDim2.fromOffset(366, 34),
	Position = UDim2.fromOffset(100, 72), AnchorPoint = Vector2.new(0, 0.5), AlignX = Enum.TextXAlignment.Left, Max = 30, ZIndex = 8 })
local hint = UI.Text(card, "", { Name = "Indice", Font = "Bold", Rich = true, Size = UDim2.fromOffset(366, 46), Position = UDim2.fromOffset(100, 116),
	AnchorPoint = Vector2.new(0, 0.5), AlignX = Enum.TextXAlignment.Left, Max = 18, Thickness = 2, ZIndex = 8 })
hint.TextWrapped = true
local action = UI.Button(card, { Name = "Action", Theme = "green", Size = Vector2.new(236, 58), Position = UDim2.new(0.5, 0, 0, 162),
	Text = "SUIVANT", TextSize = 28, ZIndex = 10 })
action.Visible = false

local skipArmed = 0
local function resetSkip() skipArmed = 0; UI.SetButtonText(skip, "PASSER"); UI.Recolor(skip, "gray") end
Motion.BindButton(skip, 1.05, sounds, function()
	if os.clock() < skipArmed then
		Remote:FireServer("passer")
		return
	end
	-- first click only arms it: skipping by accident would lose the whole tutorial
	skipArmed = os.clock() + 3
	UI.SetButtonText(skip, "SÛR ?"); UI.Recolor(skip, "red")
	task.delay(3.05, function() if skipArmed ~= 0 and os.clock() >= skipArmed then resetSkip() end end)
end)
local actionLock = 0
Motion.BindButton(action, 1.05, sounds, function()
	if os.clock() < actionLock then return end
	actionLock = os.clock() + 0.6
	Remote:FireServer("suivant")
end)

-- right under the top bar (and its big "Base" button), whatever the screen size
local function place()
	local bottom = 0
	local barre = topBar and topBar:FindFirstChild("Barre")
	if barre then
		for _, g in { barre, barre:FindFirstChild("Base") } do
			if g and g.Visible then bottom = math.max(bottom, g.AbsolutePosition.Y + g.AbsoluteSize.Y) end
		end
	end
	-- AbsolutePosition is measured below the Roblox top bar: convert it to this gui's own space
	root.Position = UDim2.new(0.5, 0, 0, (bottom > 0 and bottom - gui.AbsolutePosition.Y or 90) + 6)
end

-- ---------------------------------------------------------------- 3D guide (local instances only)
local guideFolder = Instance.new("Folder"); guideFolder.Name = "GuideTuto"
local anchor = Instance.new("Part")
anchor.Name = "Repere"; anchor.Anchored = true; anchor.CanCollide = false; anchor.CanQuery = false; anchor.CanTouch = false
anchor.Transparency = 1; anchor.Size = Vector3.new(0.2, 0.2, 0.2); anchor.Parent = guideFolder
local pinGui = Instance.new("BillboardGui")
-- not AlwaysOnTop: in Studio (captures at least) always-on-top billboards were not drawn at all; the pin floats
-- above its target anyway
pinGui.Name = "Epingle"; pinGui.Size = UDim2.fromOffset(160, 130); pinGui.AlwaysOnTop = false; pinGui.LightInfluence = 0
pinGui.MaxDistance = 10000; pinGui.Adornee = anchor; pinGui.Enabled = false; pinGui.Parent = anchor
UI.Image(pinGui, PIN, { Name = "Icone", Size = UDim2.fromOffset(80, 80), Position = UDim2.new(0.5, 0, 0, 42), ZIndex = 2 })
local pinText = UI.Text(pinGui, "", { Name = "Nom", Size = UDim2.fromOffset(160, 26), Position = UDim2.new(0.5, 0, 1, -14), Max = 22, ZIndex = 3 })
local halo3d = Instance.new("Highlight")
halo3d.Name = "HaloTuto"; halo3d.FillColor = YELLOW; halo3d.OutlineColor = YELLOW; halo3d.FillTransparency = 0.8
halo3d.OutlineTransparency = 0; halo3d.DepthMode = Enum.HighlightDepthMode.Occluded; halo3d.Enabled = false; halo3d.Parent = guideFolder

local endAtt = Instance.new("Attachment"); endAtt.Name = "FinGuideTuto"; endAtt.Parent = workspace.Terrain
local beam = Instance.new("Beam")
beam.Name = "GuideTuto"; beam.Attachment1 = endAtt; beam.FaceCamera = true; beam.LightEmission = 1; beam.LightInfluence = 0
beam.Width0 = 1.1; beam.Width1 = 1.1; beam.Segments = 24; beam.Color = ColorSequence.new(YELLOW)
beam.Enabled = false; beam.Parent = workspace.Terrain
local startAtt

-- 4 bright bands travelling from the player (t = 0) to the target (t = 1) on a faint line
local BAND, DIM = 0.045, 0.62
local function beamPulse(now)
	local kp = { NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.04, DIM) }
	local u = (now * 0.45) % 0.25
	for k = 0, 3 do
		local c = u + k * 0.25
		if c - BAND > 0.05 and c + BAND < 0.95 then
			table.insert(kp, NumberSequenceKeypoint.new(c - BAND, DIM))
			table.insert(kp, NumberSequenceKeypoint.new(c, 0))
			table.insert(kp, NumberSequenceKeypoint.new(c + BAND, DIM))
		end
	end
	table.insert(kp, NumberSequenceKeypoint.new(0.96, DIM))
	table.insert(kp, NumberSequenceKeypoint.new(1, 1))
	beam.Transparency = NumberSequence.new(kp)
end

local function myBase()
	local island = workspace:FindFirstChild("MicrowaveIsland")
	local bases = island and island:FindFirstChild("05_Bases")
	if not bases then return nil end
	local id = player:GetAttribute("Base")
	for _, b in bases:GetChildren() do
		if (id ~= nil and b:GetAttribute("PlotId") == id) or b:GetAttribute("Owner") == player.UserId then return b end
	end
	return nil
end

-- model to highlight, point above it (pin), point on the ground (end of the beam)
local function resolve(n)
	local base = myBase()
	if not base then return nil end
	if n == 2 then
		local mw = base:FindFirstChild("MicroOndes", true)
		if mw and mw:IsA("Model") then
			local cf, size = mw:GetBoundingBox()
			return mw, cf.Position + Vector3.new(0, size.Y / 2 + 2.5, 0), cf.Position - Vector3.new(0, size.Y / 2, 0)
		end
	elseif n == 4 then
		local at = player:GetAttribute("TutoCible")
		if typeof(at) ~= "Vector3" then return nil end
		local tower = base:FindFirstChild("Tour")
		local best, bd = nil, 4
		if tower then
			for _, d in tower:GetDescendants() do
				if d:IsA("Model") and d.Name:match("^Objet%d+$") then
					local dist = (d:GetPivot().Position - at).Magnitude
					if dist < bd then best, bd = d, dist end
				end
			end
		end
		return best, at + Vector3.new(0, 7.5, 0), at
	elseif n == 5 then
		local m = base:FindFirstChild("Machine")
		local caisson = m and m:FindFirstChild("Caisson")
		if caisson and caisson:IsA("BasePart") then
			local bouton = m:FindFirstChild("Bouton")
			return m, caisson.Position + Vector3.new(0, caisson.Size.Y / 2 + 3, 0), bouton and bouton.Position or caisson.Position
		end
	end
	return nil
end

local function ensureStart()
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not hrp then return nil end
	if not startAtt or startAtt.Parent ~= hrp then
		startAtt = Instance.new("Attachment"); startAtt.Name = "DebutGuideTuto"; startAtt.Position = Vector3.new(0, -2.6, 0); startAtt.Parent = hrp
		beam.Attachment0 = startAtt
	end
	return hrp
end

-- ---------------------------------------------------------------- 2D pointer (hotbar slot, STOP button)
-- drawn in this gui (above the hotbar and the cook panel) and moved onto the element every frame: inside the
-- element itself the next hotbar slot would cover the cursor
local pointed = nil
local halo2d = Instance.new("Frame")
halo2d.Name = "HaloTuto"; halo2d.BackgroundTransparency = 1; halo2d.AnchorPoint = Vector2.new(0.5, 0.5); halo2d.Visible = false; halo2d.ZIndex = 20
UI.Corner(halo2d, 10)
Motion.PulseStroke(UI.Stroke(halo2d, YELLOW, 3.5, 0, Enum.ApplyStrokeMode.Border), 3.5, 1.6, 7)
-- above the top-right corner, turned to point down-left at the element (the hotbar sits at the bottom of the screen)
local cursor = UI.Image(halo2d, CURSOR, { Name = "Curseur", Size = UDim2.fromOffset(58, 58), AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(1, -10, 0, 10), Rotation = -90, ZIndex = 22 })
halo2d.Parent = gui
local function pointAt(el) pointed = el end

-- target out of view: the cursor sticker on the screen edge, pointing towards it
local edge = UI.Image(gui, CURSOR, { Name = "FlecheBord", Size = UDim2.fromOffset(66, 66), ZIndex = 25 })
edge.Visible = false
local function edgeArrow(camera, worldPos, now)
	local v, onScreen = camera:WorldToViewportPoint(worldPos)
	local vp = camera.ViewportSize
	if onScreen and v.X > 40 and v.X < vp.X - 40 and v.Y > 40 and v.Y < vp.Y - 40 then
		edge.Visible = false
		return
	end
	local c = vp / 2
	local d = Vector2.new(v.X, v.Y) - c
	if v.Z < 0 then d = -d end -- behind the camera: the projection is mirrored
	if d.Magnitude < 1 then d = Vector2.new(0, 1) end
	-- kept inside the HUD: side menus, top bar and hotbar stay clear
	local mx, my = vp.X * 0.14, vp.Y * 0.2
	local k = math.min((c.X - mx) / math.max(math.abs(d.X), 1e-3), (c.Y - my) / math.max(math.abs(d.Y), 1e-3))
	local at = c + d * k - (gui.IgnoreGuiInset and Vector2.zero or GuiService:GetGuiInset())
	local s = 66 * (1 + 0.12 * math.abs(math.sin(now * 5)))
	edge.Position = UDim2.fromOffset(at.X, at.Y)
	edge.Size = UDim2.fromOffset(s, s)
	edge.Rotation = math.deg(math.atan2(d.Y, d.X)) + 135 -- the sticker's tip points up-left (-135 degrees)
	edge.Visible = true
end

local function hotbarSlot()
	local hotbar = pg:FindFirstChild("Hotbar")
	local bar = hotbar and hotbar:FindFirstChild("Barre")
	local best
	if bar and bar.Visible then
		for _, s in bar:GetChildren() do
			if s:IsA("GuiButton") and s.Name:sub(1, 5) == "Case_" and (not best or s.LayoutOrder < best.LayoutOrder) then best = s end
		end
	end
	return best
end

-- ---------------------------------------------------------------- render a step
local step, shownKey, closingUntil = nil, nil, 0
local function render()
	local n = player:GetAttribute("Tuto")
	local msg = player:GetAttribute("TutoMsg")
	if not n or not TEXTS[n] then
		if step then
			local was = step
			step, shownKey = nil, nil
			Motion.Play(sounds, was == LAST and "Achat" or "Fermeture")
			closingUntil = os.clock() + 0.18
			TweenService:Create(pop, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0 }):Play()
		end
		return
	end
	step = n
	local m = msg and MESSAGES[msg]
	local t = m or TEXTS[n]
	local text2 = t[2]
	if n == 1 and not m then
		local slot = hotbarSlot()
		local it = slot and C.ItemByKey[slot.Name:sub(6)]
		text2 = text2:format(hl(it and it.Name or "objet"))
	end
	title.Text = t[1]; titleShadow.Text = t[1]
	hint.Text = text2
	icon.Image = (msg == "boom" or msg == "boomvide") and ICONS[3] or ICONS[n]
	for i, p in pipList do
		p.BackgroundColor3 = i < n and Color3.new(1, 1, 1) or (i == n and YELLOW or Color3.fromRGB(70, 45, 10))
		p.BackgroundTransparency = i > n and 0.35 or 0
	end
	action.Visible = n == 4 or n == LAST
	UI.SetButtonText(action, n == LAST and "C'EST PARTI !" or "SUIVANT")
	skip.Visible = n ~= LAST
	-- pop only when the step (or its message) changed, not when the item name is refreshed
	local key = n .. "|" .. tostring(msg)
	if key ~= shownKey then
		shownKey = key
		resetSkip()
		pop.Scale = 0.6
		TweenService:Create(pop, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		Motion.Play(sounds, "Ouverture")
		if msg == "boom" or msg == "boomvide" then Motion.Shake(card) end
	end
end

local queued = false
local function queue()
	if queued then return end
	queued = true
	task.defer(function() queued = false; render() end)
end
player:GetAttributeChangedSignal("Tuto"):Connect(queue)
player:GetAttributeChangedSignal("TutoMsg"):Connect(queue)
player:GetAttributeChangedSignal("Inventaire"):Connect(function() if step == 1 then task.delay(0.1, queue) end end)
queue()

-- ---------------------------------------------------------------- every frame
local tgt = { step = nil, t = 0 }
local lastSlow = 0
RunService.RenderStepped:Connect(function()
	local now = os.clock()
	local camera = workspace.CurrentCamera
	local cinematic = camera.CameraType == Enum.CameraType.Scriptable
	root.Visible = (step ~= nil or now < closingUntil) and not cinematic
	if now - lastSlow > 0.25 then
		lastSlow = now
		place()
		local el = nil
		if step == 1 then
			el = hotbarSlot()
		elseif step == 3 then
			local cuisson = pg:FindFirstChild("Cuisson")
			local panel = cuisson and cuisson:FindFirstChild("Panneau")
			if panel and panel.Visible then el = panel:FindFirstChild("Stop", true) end
		end
		pointAt((not cinematic) and el or nil)
		if step ~= tgt.step or ((tgt.model == nil or tgt.model.Parent == nil) and now - tgt.t > 0.5) or now - tgt.t > 2 then
			tgt.step, tgt.t = step, now
			if step and LABELS[step] then tgt.model, tgt.top, tgt.ground = resolve(step) else tgt.model, tgt.top, tgt.ground = nil, nil, nil end
		end
	end
	if pointed and pointed.Parent and pointed.AbsoluteSize.X > 0 then
		local at = pointed.AbsolutePosition + pointed.AbsoluteSize / 2 - gui.AbsolutePosition
		halo2d.Position = UDim2.fromOffset(at.X, at.Y)
		halo2d.Size = UDim2.fromOffset(pointed.AbsoluteSize.X + 14, pointed.AbsoluteSize.Y + 14)
		local b = math.abs(math.sin(now * 5)) * 8
		cursor.Position = UDim2.new(1, -10 + b, 0, 10 - b)
		halo2d.Visible = true
	else
		halo2d.Visible = false
	end
	if step ~= nil and tgt.top ~= nil and not cinematic then
		guideFolder.Parent = camera
		anchor.Position = tgt.top + Vector3.new(0, math.abs(math.sin(now * 3.2)) * 1.6, 0)
		pinText.Text = LABELS[step] or ""
		pinGui.Enabled = true
		endAtt.WorldPosition = tgt.ground + Vector3.new(0, 0.3, 0)
		local hrp = ensureStart()
		beam.Enabled = hrp ~= nil and (hrp.Position - tgt.ground).Magnitude > 8
		if beam.Enabled then beamPulse(now) end
		halo3d.Adornee = tgt.model
		halo3d.Enabled = tgt.model ~= nil
		halo3d.FillTransparency = 0.78 + 0.12 * math.sin(now * 5)
		edgeArrow(camera, tgt.top, now)
	else
		pinGui.Enabled = false; beam.Enabled = false; halo3d.Enabled = false; edge.Visible = false
	end
end)
