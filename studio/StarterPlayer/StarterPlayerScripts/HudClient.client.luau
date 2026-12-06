-- HudClient: money + income on the Stud UI HUD, and the notification bubble. Display only (the server owns the money).
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local TextService = game:GetService("TextService")
local RS = game:GetService("ReplicatedStorage")

local C = require(RS:WaitForChild("Shared"):WaitForChild("TowerConfig"))
local Notify = RS.Shared:WaitForChild("Remotes"):WaitForChild("Notify")
local player = Players.LocalPlayer
local gui = player:WaitForChild("PlayerGui")
local hud = gui:WaitForChild("HudArgent"):WaitForChild("Hud")
local notifs = gui:WaitForChild("Notifs")
local Motion = require(RS:WaitForChild("StudMotion"))
Motion.BindResponsive(hud:WaitForChild("WindowScale"))
Motion.BindResponsive(notifs:WaitForChild("Haut"):WaitForChild("WindowScale"))

-- ---------------------------------------------------------------- money
local row = hud:WaitForChild("Argent")
local function setMoney(v)
	for _, n in { "Texte", "Ombre" } do local t = row:FindFirstChild(n); if t then t.Text = C.Format(v) end end
end
local shown = player:GetAttribute("Cash") or 0
setMoney(shown)
local tweenNum
player:GetAttributeChangedSignal("Cash"):Connect(function()
	local v = player:GetAttribute("Cash") or 0
	if tweenNum then tweenNum:Destroy() end
	local num = Instance.new("NumberValue"); num.Value = shown; tweenNum = num
	num.Changed:Connect(function(x) shown = x; setMoney(x) end)
	TweenService:Create(num, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Value = v }):Play()
	if v < shown then -- spending: little pop
		local sc = row:FindFirstChild("Pop") or Instance.new("UIScale"); sc.Name = "Pop"; sc.Parent = row
		sc.Scale = 1.15; TweenService:Create(sc, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
end)

local function setIncome()
	local r = player:GetAttribute("Revenu") or 0
	for _, n in { "Revenu", "RevenuOmbre" } do local t = hud:FindFirstChild(n); if t then t.Text = "+" .. C.FormatRate(r) .. "/s" end end
end
setIncome()
player:GetAttributeChangedSignal("Revenu"):Connect(setIncome)

-- ---------------------------------------------------------------- notifications
local msg = notifs:WaitForChild("Haut"):WaitForChild("Message")
msg.Visible = false
local COLORS = { error = Color3.fromHex("ff5a6a"), buy = Color3.fromHex("7dff4d"), upgrade = Color3.fromHex("ffd43b"), info = Color3.fromHex("36f1ff"), reward = Color3.fromHex("ffd43b") }
local token = 0
local BASE_W, MAX_W = msg.Size.X.Offset, 980

-- the label does not wrap: a long message widens the bubble instead of spilling out of it. During the tutorial
-- its card sits at the top of the screen: the bubble goes just under the card instead of hiding its title.
local function fit(text)
	local params = Instance.new("GetTextBoundsParams")
	params.Text = text; params.Font = msg.Texte.FontFace; params.Size = msg.Texte.TextSize
	params.RichText = msg.Texte.RichText; params.Width = 4000
	local ok, bounds = pcall(TextService.GetTextBoundsAsync, TextService, params)
	local w = ok and bounds.X + 44 or BASE_W
	msg.Size = UDim2.fromOffset(math.clamp(w, BASE_W, MAX_W), msg.Size.Y.Offset)
	local y = 20
	local tuto = gui:FindFirstChild("Tutoriel")
	local card = tuto and tuto.Enabled and tuto:FindFirstChild("Racine")
	if card and card.Visible and player:GetAttribute("Tuto") then
		local haut = msg.Parent
		local scale = haut:FindFirstChild("WindowScale")
		local k = scale and scale.Scale or 1
		y = math.max(20, (card.AbsolutePosition.Y + card.AbsoluteSize.Y - haut.AbsolutePosition.Y) / k + msg.Size.Y.Offset / 2 + 6)
	end
	msg.Position = UDim2.new(0.5, 0, 0, y)
end

Notify.OnClientEvent:Connect(function(kind, text)
	token += 1
	local my = token
	msg.Texte.Text = text
	msg.Texte.TextColor3 = COLORS[kind] or Color3.new(1, 1, 1)
	fit(text)
	if my ~= token then return end -- a newer message arrived while measuring
	msg.Visible = true
	local sc = msg:FindFirstChild("Pop") or Instance.new("UIScale"); sc.Name = "Pop"; sc.Parent = msg
	sc.Scale = 0.7; TweenService:Create(sc, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(2.6, function() if my == token then msg.Visible = false end end)
end)
