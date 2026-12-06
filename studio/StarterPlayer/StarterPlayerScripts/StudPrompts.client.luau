-- StudPrompts: every ProximityPrompt drawn as one big Stud UI button.
-- The WHOLE button is tappable (no tiny key to aim for on mobile); hold prompts fill the button while held.
-- Billboards stay light: CanvasGroups are flattened into Frames (CanvasGroups are costly in world space).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local PPS = game:GetService("ProximityPromptService")

local UI = require(RS:WaitForChild("StudUI"))
local Motion = require(RS:WaitForChild("StudMotion"))
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")

local holder = Instance.new("Folder"); holder.Name = "StudPrompts"; holder.Parent = pg
local sounds = Instance.new("Folder"); sounds.Name = "Sons"; sounds.Parent = holder
Motion.CreateSounds(sounds)

-- colour by action (instance name of the prompt), green by default
local THEME = { ThrowPrompt = "red", UpgradePrompt = "orange", UnlockPrompt = "purple", TalkPrompt = "blue", BuyPrompt = "green", StandPrompt = "blue" }
local TAP_ICON = "rbxassetid://103221199549707" -- cursor (mobile)
local W, H = 320, 112

-- one prompt per key at a time (the closest): neighbouring prompts never stack their buttons on top of each other
local function adopt(d)
	if d:IsA("ProximityPrompt") then
		d.Style = Enum.ProximityPromptStyle.Custom; d.ClickablePrompt = true
		d.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
	end
end
for _, d in workspace:GetDescendants() do adopt(d) end
workspace.DescendantAdded:Connect(adopt)

local function flatten(btn)
	local cg = btn:FindFirstChild("Face")
	if not (cg and cg:IsA("CanvasGroup")) then return end
	local f = Instance.new("Frame")
	for _, prop in { "Name", "Size", "Position", "AnchorPoint", "ZIndex", "BackgroundTransparency", "BackgroundColor3" } do f[prop] = cg[prop] end
	f.BorderSizePixel = 0; f.ClipsDescendants = true
	for _, c in cg:GetChildren() do c.Parent = f end
	f.Parent = btn; cg:Destroy()
end

local function keyText(prompt, inputType)
	if inputType == Enum.ProximityPromptInputType.Gamepad then
		return (prompt.GamepadKeyCode.Name:gsub("^Button", ""))
	end
	local s = UserInputService:GetStringForKeyCode(prompt.KeyboardKeyCode)
	return (s ~= nil and s ~= "") and s:upper() or prompt.KeyboardKeyCode.Name
end

local live = {} -- [prompt] = view

local function build(prompt, inputType)
	local touch = inputType == Enum.ProximityPromptInputType.Touch
	local themeName = THEME[prompt.Name] or "green"
	local th = UI.ButtonThemes[themeName]
	local bb = Instance.new("BillboardGui"); bb.Name = "Prompt_" .. prompt.Name
	bb.Size = UDim2.fromOffset(W, H); bb.AlwaysOnTop = true; bb.LightInfluence = 0; bb.ResetOnSpawn = false; bb.Active = true
	bb.Adornee = prompt.Parent; bb.ClipsDescendants = false
	bb.SizeOffset = Vector2.new(prompt.UIOffset.X / W, -prompt.UIOffset.Y / H * 1.25) -- stack prompts that share a part
	bb.MaxDistance = prompt.MaxActivationDistance + 30

	local root = UI.new("Frame", { Name = "Racine", BackgroundTransparency = 1, Size = UDim2.fromOffset(W, H), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5) }, bb)
	local scale = UI.new("UIScale", { Name = "WindowScale" }, root)
	local anim = Instance.new("NumberValue"); anim.Value = 0.4
	Motion.BindResponsive(scale, touch and 1.05 or 0.85, anim)

	local action, price = prompt.ActionText:match("^(.-)%s*%((.+)%)$")
	action = action or prompt.ActionText

	-- object name in a small pill on top
	if prompt.ObjectText ~= "" then
		UI.Pill(root, prompt.ObjectText, { Name = "Objet", Height = 28, TextSize = 16, Position = UDim2.new(0.5, 0, 0, 16), ZIndex = 12 })
	end

	-- the big button: everything is the hit area
	local btn = UI.Button(root, { Name = "Bouton", Style = "Stud", Theme = themeName, Size = Vector2.new(W - 16, 72), Position = UDim2.new(0.5, 0, 0, 68),
		Text = action, TextSize = 30, ZIndex = 2 })
	flatten(btn)
	local texte, ombre = btn:FindFirstChild("Texte"), btn:FindFirstChild("Ombre")
	for _, t in { texte, ombre } do if t then t.Size = UDim2.fromOffset(W - 110, 44); t.Position = t.Position + UDim2.fromOffset(30, 0) end end

	-- key cap (PC / gamepad) or finger (mobile) on the left of the button
	local cap = UI.new("Frame", { Name = "Touche", BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Size = UDim2.fromOffset(50, 50),
		Position = UDim2.new(0, 40, 0.5, -3), AnchorPoint = Vector2.new(0.5, 0.5), Rotation = -6, ZIndex = 14 }, btn)
	UI.Corner(cap, 10); UI.Stroke(cap, th.bord, 3)
	UI.Gradient(cap, UI.seq(Color3.new(1, 1, 1), Color3.fromRGB(214, 220, 230)), 90)
	if touch then
		UI.Image(cap, TAP_ICON, { Name = "Icone", Size = UDim2.fromOffset(40, 40), ZIndex = 15 })
	else
		local k = keyText(prompt, inputType)
		UI.Text(cap, k, { Name = "Lettre", Font = "Gotham", TextSize = #k > 2 and 14 or 30, Color = th.texte, Stroke = Color3.new(1, 1, 1), Thickness = 0.01, ZIndex = 15 })
	end

	-- price chip over the top-right corner
	if price then
		local chip = UI.new("Frame", { Name = "Prix", BackgroundColor3 = Color3.fromRGB(14, 26, 10), BorderSizePixel = 0,
			Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X, Position = UDim2.new(1, -6, 0, 40), AnchorPoint = Vector2.new(1, 0.5), Rotation = 4, ZIndex = 16 }, root)
		UI.Corner(chip, 15); UI.Stroke(chip, Color3.fromRGB(43, 52, 0), 2.5)
		UI.new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }, chip)
		UI.Text(chip, price, { Name = "Valeur", Font = "Gotham", TextSize = 20, AutoX = true, Size = UDim2.fromOffset(0, 30), Position = UDim2.new(), AnchorPoint = Vector2.zero,
			Gradient = UI.TextGradients.Money, Stroke = Color3.fromRGB(15, 51, 0), Thickness = 2.4, ZIndex = 17 })
	end

	-- hold fill: a light sweep inside the button face
	local face = btn:FindFirstChild("Face")
	local fill = UI.new("Frame", { Name = "Remplissage", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.45, BorderSizePixel = 0,
		Size = UDim2.fromScale(0, 1), ZIndex = 4 }, face)

	-- the whole button is the hit area (touch and mouse)
	-- a quick tap/click is enough: if the prompt needs a hold, the hold is completed automatically
	local holding, t0 = false, 0
	local function release()
		if not holding then return end
		holding = false
		local left = prompt.HoldDuration - (os.clock() - t0)
		if left > 0 then task.delay(left + 0.05, function() prompt:InputHoldEnd() end) else prompt:InputHoldEnd() end
	end
	btn.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if (t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1) and not holding then holding = true; t0 = os.clock(); prompt:InputHoldBegin() end
	end)
	btn.InputEnded:Connect(function(input)
		local t = input.UserInputType
		if t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1 then release() end
	end)
	btn.MouseLeave:Connect(release)

	bb.Parent = holder
	Motion.Play(sounds, "Carte", 1.6)
	TweenService:Create(anim, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Value = 1 }):Play()
	local t0 = os.clock()
	local view = { bb = bb, anim = anim, fill = fill, btnScale = btn:FindFirstChild("ButtonScale"), tween = nil }
	view.idle = RunService.RenderStepped:Connect(function()
		if cap.Parent then cap.Rotation = -6 + math.sin((os.clock() - t0) * 2.4) * 4 end
	end)
	return view
end

local function destroy(prompt)
	local v = live[prompt]; if not v then return end
	live[prompt] = nil
	if v.idle then v.idle:Disconnect() end
	local tw = TweenService:Create(v.anim, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Value = 0.3 })
	tw:Play()
	tw.Completed:Connect(function() v.bb:Destroy() end)
end

PPS.PromptShown:Connect(function(prompt, inputType)
	if prompt.Style ~= Enum.ProximityPromptStyle.Custom then return end
	if live[prompt] then live[prompt].bb:Destroy(); if live[prompt].idle then live[prompt].idle:Disconnect() end end
	live[prompt] = build(prompt, inputType)
	local conns = {}
	local function cleanup() for _, c in conns do c:Disconnect() end; destroy(prompt) end
	table.insert(conns, prompt.PromptButtonHoldBegan:Connect(function()
		local v = live[prompt]; if not v then return end
		TweenService:Create(v.btnScale, Motion.PRESS, { Scale = 0.94 }):Play()
		v.fill.Size = UDim2.fromScale(0, 1)
		v.tween = TweenService:Create(v.fill, TweenInfo.new(prompt.HoldDuration, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 1) })
		v.tween:Play()
		Motion.Play(sounds, "Clic", 1)
	end))
	table.insert(conns, prompt.PromptButtonHoldEnded:Connect(function()
		local v = live[prompt]; if not v then return end
		if v.tween then v.tween:Cancel() end
		TweenService:Create(v.fill, TweenInfo.new(0.15), { Size = UDim2.fromScale(0, 1) }):Play()
		TweenService:Create(v.btnScale, Motion.RELEASE, { Scale = 1 }):Play()
	end))
	table.insert(conns, prompt.Triggered:Connect(function()
		local v = live[prompt]; if not v then return end
		if prompt.HoldDuration <= 0 then Motion.Play(sounds, "Clic", 1.1) end
		v.btnScale.Scale = 1.12
		TweenService:Create(v.btnScale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		v.fill.Size = UDim2.fromScale(0, 1)
	end))
	-- texts can change while shown (prices after an upgrade): rebuild on change
	for _, prop in { "ActionText", "ObjectText" } do
		table.insert(conns, prompt:GetPropertyChangedSignal(prop):Connect(function()
			local v = live[prompt]
			if v then v.bb:Destroy(); if v.idle then v.idle:Disconnect() end; live[prompt] = build(prompt, inputType) end
		end))
	end
	table.insert(conns, prompt.PromptHidden:Connect(cleanup))
	table.insert(conns, prompt.AncestryChanged:Connect(function() if not prompt:IsDescendantOf(workspace) then cleanup() end end))
end)

-- a prompt seen through a translucent menu window reads as part of the menu: hide the buttons while a menu is open
local function menuOpen()
	for _, g in pg:GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled then
			local f = g:FindFirstChild("Fenetre")
			if f and f:IsA("GuiObject") and f.Visible then return true end
		end
	end
	return false
end
task.spawn(function()
	while true do
		task.wait(0.2)
		local show = not menuOpen()
		for _, v in live do if v.bb and v.bb.Parent then v.bb.Enabled = show end end
	end
end)
