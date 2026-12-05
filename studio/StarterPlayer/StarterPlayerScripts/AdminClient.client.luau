-- AdminClient: Stud UI admin panel (F2, or the round crown button of the top bar). Only for players with IsAdmin.
-- Pick a player on the left, then a tab: Argent, Objets, Progrès, Joueur, VFX, Serveur. Every button sends an intent to
-- AdminService (Remotes.Admin), which re-checks admin rights and every value.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")

local UI = require(RS:WaitForChild("StudUI"))
local Motion = require(RS:WaitForChild("StudMotion"))
local C = require(RS:WaitForChild("Shared"):WaitForChild("TowerConfig"))
local Remote = RS.Shared:WaitForChild("Remotes"):WaitForChild("Admin")

local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
if player:GetAttribute("IsAdmin") == nil then player:GetAttributeChangedSignal("IsAdmin"):Wait() end
if player:GetAttribute("IsAdmin") ~= true then return end

local gui = UI.ScreenGui("MenuAdmin", 30, { Parent = pg })
local win = UI.Window(gui, { Size = Vector2.new(820, 540), Title = "Admin", Header = "purple", Icon = "rbxassetid://96112047202196" })
local W, H, Hh = win.Width, win.Height, win.HeaderHeight
local sounds = Motion.CreateSounds(gui.Sons) or gui.Sons
local menu = Motion.Window(gui, win.Fenetre, { Keep = { Notifs = true } })
local corps = win.Corps
local function bind(b, fn) Motion.BindButton(b, 1.05, sounds, fn) end
bind(win.Fermer, function() menu.Close() end)

-- the panel opens with F2, or with a round crown button next to Inventaire / Stats / Paramètres (admins only:
-- this script stops above for everybody else, so nobody else ever gets the button)
UIS.InputBegan:Connect(function(input, gp) if not gp and input.KeyCode == Enum.KeyCode.F2 then menu.Toggle() end end)
task.spawn(function()
	local barre = pg:WaitForChild("BarreRoblox", 20)
	local boutons = barre and barre:WaitForChild("Boutons", 20)
	local model = boutons and (boutons:WaitForChild("Parametres", 20) or boutons:FindFirstChildWhichIsA("GuiButton"))
	if not model or boutons:FindFirstChild("Admin") then return end
	local b = model:Clone()
	b.Name = "Admin"; b.LayoutOrder = 99
	local ic = b:FindFirstChild("Icone"); if ic then ic.Image = "rbxassetid://84416175764675" end -- Crown White (Stud UI icons)
	b.Parent = boutons
	local hover = false
	local function look() b.BackgroundTransparency = menu.IsOpen and 0 or (hover and 0.15 or 0.3) end
	b.MouseEnter:Connect(function() hover = true; look() end)
	b.MouseLeave:Connect(function() hover = false; look() end)
	b.Activated:Connect(function() menu.Toggle(); Motion.Play(sounds, "Clic", 1) end)
	win.Fenetre:GetPropertyChangedSignal("Visible"):Connect(look)
	look()
end)

-- ---------------------------------------------------------------- target player (left column)
local targetId = player.UserId
local function target() return Players:GetPlayerByUserId(targetId) end
local function send(action, v, q, r) Remote:FireServer(action, targetId, v, q, r) end

UI.Text(corps, "JOUEURS", { Name = "TitreJoueurs", Size = UDim2.fromOffset(190, 26), Position = UDim2.fromOffset(108, 22), Max = 22, ZIndex = 6 })
local liste = UI.ScrollList(corps, { Name = "Joueurs", Size = UDim2.new(0, 206, 1, -50), Position = UDim2.fromOffset(6, 40), Padding = 8, PadTop = 6, PadLeft = 8 })
local cible = UI.Pill(corps, "", { Name = "Cible", Width = 560, Height = 32, TextSize = 18, Position = UDim2.fromOffset(510, 24), ZIndex = 6 })
local rows = {}
local refreshPages -- forward
local function refreshTarget()
	if not target() then targetId = player.UserId end
	local t = target()
	cible.Texte.Text = 'Cible : <font color="#FFD23F">' .. t.DisplayName .. '</font>  ·  ' .. C.Format(t:GetAttribute("Cash") or 0)
		.. '  ·  ' .. (t:GetAttribute("Floors") or 1) .. ' étage(s)  ·  ' .. (t:GetAttribute("Rebirths") or 0) .. ' rebirth(s)'
	for uid, r in rows do UI.Recolor(r, uid == targetId and "green" or "gray") end
	if refreshPages then refreshPages() end
end
local function addRow(p)
	if rows[p.UserId] then return end
	local r = UI.Button(liste, { Name = "J_" .. p.UserId, Style = "Chunky", Theme = "gray", Size = Vector2.new(182, 44), Text = p.DisplayName, TextSize = 20 })
	rows[p.UserId] = r
	bind(r, function() targetId = p.UserId; refreshTarget() end)
	for _, a in { "Cash", "Floors", "Rebirths", "Machine", "TiragesGratuits" } do
		p:GetAttributeChangedSignal(a):Connect(function() if p.UserId == targetId then refreshTarget() end end)
	end
end
for _, p in Players:GetPlayers() do addRow(p) end
Players.PlayerAdded:Connect(addRow)
Players.PlayerRemoving:Connect(function(p) if rows[p.UserId] then rows[p.UserId]:Destroy(); rows[p.UserId] = nil end; refreshTarget() end)

-- ---------------------------------------------------------------- tabs
local X0, PW = 222, W - 232 -- page area
local TABS = { { "Argent", "green" }, { "Objets", "yellow" }, { "Progres", "blue" }, { "Joueur", "orange" }, { "VFX", "red" }, { "Serveur", "purple" } }
local LABELS = { Argent = "ARGENT", Objets = "OBJETS", Progres = "PROGRÈS", Joueur = "JOUEUR", VFX = "VFX", Serveur = "SERVEUR" }
local pages, tabBtns = {}, {}
local function showTab(name)
	for n, b in tabBtns do UI.SetDisabled(b, n ~= name) end
	for n, f in pages do f.Visible = n == name end
end
for i, t in TABS do
	local b = UI.Button(corps, { Name = "Tab_" .. t[1], Style = "Chunky", Theme = t[2], Size = Vector2.new(92, 46),
		Position = UDim2.fromOffset(X0 + 48 + (i - 1) * 98, 74), Text = LABELS[t[1]], TextSize = 17, ZIndex = 4 })
	tabBtns[t[1]] = b
	bind(b, function() showTab(t[1]) end)
	local f = Instance.new("Frame"); f.Name = "Page_" .. t[1]; f.BackgroundTransparency = 1; f.Size = UDim2.fromOffset(PW, H - Hh - 120)
	f.Position = UDim2.fromOffset(X0, 106); f.Visible = false; f.Parent = corps
	pages[t[1]] = f
end

-- helpers for pages
local function btn(page, text, theme, x, y, w, fn, h)
	local b = UI.Button(page, { Style = "Chunky", Theme = theme, Size = Vector2.new(w or 132, h or 50), Position = UDim2.fromOffset(x, y),
		AnchorPoint = Vector2.zero, Text = text, TextSize = 20, ZIndex = 4 })
	bind(b, function() fn(b) end)
	return b
end
local function label(page, text, x, y, w)
	return UI.Text(page, text, { Size = UDim2.fromOffset(w or 200, 30), Position = UDim2.fromOffset(x, y), AnchorPoint = Vector2.zero,
		AlignX = Enum.TextXAlignment.Left, Max = 22, ZIndex = 4 })
end
local function box(page, placeholder, x, y, w)
	local f = UI.InsetBox(page, { Size = UDim2.fromOffset(w, 46), Position = UDim2.fromOffset(x, y), ZIndex = 4 })
	local tb = Instance.new("TextBox")
	tb.BackgroundTransparency = 1; tb.Size = UDim2.new(1, -16, 1, 0); tb.Position = UDim2.fromOffset(8, 0); tb.ZIndex = 6
	tb.FontFace = UI.Fonts.Heavy; tb.TextSize = 22; tb.TextColor3 = Color3.new(1, 1, 1); tb.PlaceholderText = placeholder
	tb.PlaceholderColor3 = Color3.fromRGB(150, 160, 175); tb.Text = ""; tb.ClearTextOnFocus = false; tb.TextXAlignment = Enum.TextXAlignment.Left
	tb.Parent = f
	return tb
end
local function amount(text)
	text = (text or ""):upper():gsub("[%s,$]", "")
	local n, suf = text:match("^([%d%.]+)([KMBT]?)$")
	n = tonumber(n)
	if not n then return nil end
	return n * (({ K = 1e3, M = 1e6, B = 1e9, T = 1e12 })[suf] or 1)
end
local function confirm(b, text, fn) -- dangerous buttons: click twice
	if b:GetAttribute("Arme") then b:SetAttribute("Arme", nil); UI.SetButtonText(b, text); fn(); return end
	b:SetAttribute("Arme", true); UI.SetButtonText(b, "SÛR ?")
	task.delay(2.5, function() if b.Parent and b:GetAttribute("Arme") then b:SetAttribute("Arme", nil); UI.SetButtonText(b, text) end end)
end

-- ---------------------------------------------------------------- ARGENT
do
	local p = pages.Argent
	label(p, "Donner vite", 20, 6)
	for i, v in { { "+1K", 1e3 }, { "+1M", 1e6 }, { "+1B", 1e9 }, { "+1T", 1e12 } } do
		btn(p, v[1], "green", 20 + (i - 1) * 142, 40, 132, function() send("cash", v[2]) end)
	end
	label(p, "Montant (ex : 250K, 3.5B)", 20, 112, 400)
	local tb = box(p, "Montant…", 20, 146, 270)
	btn(p, "DONNER", "green", 302, 144, 130, function(b) local n = amount(tb.Text); if n then send("cash", n) else Motion.Shake(b) end end)
	btn(p, "DÉFINIR", "blue", 442, 144, 130, function(b) local n = amount(tb.Text); if n then send("setcash", n) else Motion.Shake(b) end end)
	btn(p, "METTRE À 0", "red", 20, 222, 200, function(b) confirm(b, "METTRE À 0", function() send("setcash", 0) end) end)
end

-- ---------------------------------------------------------------- OBJETS
do
	local p = pages.Objets
	local qty, cooked, mut = 1, false, 1
	local qBtns, mBtns = {}, {}
	local function refreshSel()
		for q, b in qBtns do UI.SetDisabled(b, q ~= qty) end
		for m, b in mBtns do UI.SetDisabled(b, not cooked or m ~= mut) end
	end
	for i, q in { 1, 10, 100 } do qBtns[q] = btn(p, "x" .. q, "yellow", 6 + (i - 1) * 74, 0, 68, function() qty = q; refreshSel() end, 40) end
	local modeBtn
	modeBtn = btn(p, "MODE : BRUT", "gray", 236, 0, 170, function()
		cooked = not cooked
		UI.SetButtonText(modeBtn, cooked and "MODE : CUIT" or "MODE : BRUT")
		UI.Recolor(modeBtn, cooked and "orange" or "gray")
		refreshSel()
	end, 40)
	btn(p, "TOUS", "green", 414, 0, 88, function() send("allitems", qty) end, 40)
	btn(p, "VIDER", "red", 508, 0, 76, function(b) confirm(b, "VIDER", function() send("clearinv") end) end, 40)
	for i, m in C.MUTATIONS do
		local b = UI.Button(p, { Style = "Chunky", Theme = "gray", Size = Vector2.new(80, 30), Position = UDim2.fromOffset(6 + (i - 1) * 84, 48),
			AnchorPoint = Vector2.zero, Text = m.Name, TextSize = 14, ZIndex = 4 })
		local t = b:FindFirstChild("Texte"); if t then t.TextColor3 = m.Color end
		mBtns[i] = b
		bind(b, function() if cooked then mut = i; refreshSel() end end)
	end
	local grid = UI.ScrollList(p, { Name = "Grille", Size = UDim2.new(1, 0, 1, -90), Position = UDim2.fromOffset(0, 88), Grid = Vector2.new(110, 42), GridGap = 6, PadTop = 4, PadLeft = 4 })
	local n = 0
	for _, f in C.FLOORS do
		for _, it in f.Items do
			n += 1
			local r = C.RARITIES[it.Rarity]
			local b = UI.Button(grid, { Name = it.Key, Style = "Chunky", Theme = it.Rarity >= 5 and "purple" or it.Rarity >= 4 and "yellow" or it.Rarity >= 3 and "purple" or it.Rarity >= 2 and "blue" or "gray",
				Size = Vector2.new(110, 42), Text = it.Name, TextSize = 14, LayoutOrder = n })
			local t = b:FindFirstChild("Texte"); if t and r then t.TextColor3 = Color3.new(1, 1, 1) end
			bind(b, function()
				if cooked then for _ = 1, math.min(qty, 10) do send("cooked", it.Key, mut, 1 + (mut - 1) * 1.5) end
				else send("item", it.Key, qty) end
			end)
		end
	end
	refreshSel()
end

-- ---------------------------------------------------------------- PROGRÈS
local progressRows = {}
do
	local p = pages.Progres
	local function row(y, name, attr, action, lo, hi)
		label(p, name, 10, y + 10, 190)
		local val = UI.Text(p, "", { Size = UDim2.fromOffset(90, 34), Position = UDim2.fromOffset(250, y + 8), AnchorPoint = Vector2.zero, Max = 26, Color = Color3.fromHex("ffd43b"), ZIndex = 4 })
		local function cur() local t = target(); return (t and t:GetAttribute(attr)) or lo end
		btn(p, "−", "red", 196, y, 50, function() send(action, math.clamp(cur() - 1, lo, hi)) end, 46)
		btn(p, "+", "green", 344, y, 50, function() send(action, math.clamp(cur() + 1, lo, hi)) end, 46)
		btn(p, "MAX", "yellow", 402, y, 80, function() send(action, hi) end, 46)
		table.insert(progressRows, function() val.Text = tostring(cur()) end)
	end
	row(0, "Étages", "Floors", "floors", 1, C.MAX_FLOORS)
	row(50, "Rebirths", "Rebirths", "rebirths", 0, 100)
	row(100, "Machine Nv.", "Machine", "machine", 1, #C.MACHINE.Levels)
	row(150, "Tirages gratuits", "TiragesGratuits", "freerolls", 0, 999)
	label(p, "Micro-ondes", 10, 206, 190)
	local tier, lvl = 1, 1
	local tierLbl = UI.Text(p, "", { Size = UDim2.fromOffset(300, 30), Position = UDim2.fromOffset(196, 206), AnchorPoint = Vector2.zero, AlignX = Enum.TextXAlignment.Left, Max = 22, Color = Color3.fromHex("8ff6ff"), ZIndex = 4 })
	local function setMw() tierLbl.Text = C.FLOORS[tier].Microwave .. " Nv." .. lvl end
	btn(p, "LIGNE −", "red", 10, 240, 110, function() tier = math.max(1, tier - 1); setMw() end, 42)
	btn(p, "LIGNE +", "green", 126, 240, 110, function() tier = math.min(C.MAX_FLOORS, tier + 1); setMw() end, 42)
	btn(p, "NV −", "red", 250, 240, 84, function() lvl = math.max(1, lvl - 1); setMw() end, 42)
	btn(p, "NV +", "green", 340, 240, 84, function() lvl = math.min(C.MAX_LEVEL, lvl + 1); setMw() end, 42)
	btn(p, "APPLIQUER", "blue", 430, 240, 140, function() send("microwave", tier, lvl) end, 42)
	setMw()
	btn(p, "LÉGENDAIRE GARANTI", "yellow", 10, 292, 250, function() send("guarantee") end, 46)
	btn(p, "RESET PROGRESSION", "red", 270, 292, 250, function(b) confirm(b, "RESET PROGRESSION", function() send("reset") end) end, 46)
end
refreshPages = function() for _, f in progressRows do f() end end

-- ---------------------------------------------------------------- JOUEUR
do
	local p = pages.Joueur
	btn(p, "ALLER VERS", "blue", 20, 10, 250, function() send("tpto") end, 56)
	btn(p, "AMENER ICI", "orange", 290, 10, 250, function() send("bring") end, 56)
	btn(p, "ALLER À SA BASE", "green", 20, 80, 250, function() send("base") end, 56)
	btn(p, "KICK", "red", 290, 80, 250, function(b) confirm(b, "KICK", function() send("kick") end) end, 56)
	-- replays the new-player tutorial from step 1 (progress is kept); the panel closes so the card is visible
	btn(p, "REJOUER LE TUTO", "yellow", 20, 150, 250, function() send("tuto"); menu.Close() end, 56)
end

-- ---------------------------------------------------------------- VFX (test every show without waiting for luck)
do
	local p = pages.VFX
	local function run(action, v) -- the panel closes first, so the whole screen shows the animation
		menu.Close()
		task.wait(0.4)
		send(action, v)
	end
	label(p, "Tirer un objet, avec son animation", 10, 6, 500)
	local themes = { "gray", "blue", "purple", "yellow", "red" }
	for i, name in { "COMMUN", "RARE", "ÉPIQUE", "LÉGENDAIRE", "MYTHIQUE" } do
		btn(p, name, themes[i], 10 + (i - 1) * 115, 42, 108, function() run("testpull", i) end, 64)
	end
	label(p, "L'objet est donné pour de vrai, gratuitement.", 10, 112, 560).TextColor3 = Color3.fromHex("8ff6ff")
	label(p, "Un effet seul", 10, 166, 400)
	btn(p, "TÊTE GÉANTE AU CENTRE", "purple", 10, 202, 280, function() run("mythique") end, 56)
	btn(p, "EXPLOSION MICRO-ONDES", "orange", 300, 202, 280, function() run("testboom") end, 56)
end

-- ---------------------------------------------------------------- SERVEUR
do
	local p = pages.Serveur
	label(p, "Annonce à tout le serveur", 20, 6, 400)
	local tb = box(p, "Ton message…", 20, 40, 420)
	btn(p, "ENVOYER", "green", 452, 38, 130, function() if tb.Text ~= "" then Remote:FireServer("announce", nil, tb.Text); tb.Text = "" end end)
	btn(p, "ÉVÉNEMENT MYTHIQUE", "purple", 20, 120, 300, function() send("mythique") end, 56)
end

showTab("Argent")
refreshTarget()
Motion.SpinSunbursts(gui)
