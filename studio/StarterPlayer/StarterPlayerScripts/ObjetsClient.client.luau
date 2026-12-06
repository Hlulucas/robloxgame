-- ObjetsClient: "Mes objets" — a small button on the right of the screen opens a Stud UI window with every cooked item.
--  * ÉQUIPÉ = on a pedestal of the tower (earns $/s), shown first, lime frame; RANGÉ = kept, earns nothing;
--    BRUT = raw items of the inventory (hotbar), equippable straight away without cooking them
--  * click a card -> ÉQUIPER / RETIRER appears on it; "ÉQUIPER LE MEILLEUR" fills every pedestal with the best items
-- Reads the "Vitrine" (Data.Shelf) and "Reserve" attributes; the server does the moves (ObjetsService, Remotes.Objets).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local UI = require(RS:WaitForChild("StudUI"))
local Motion = require(RS:WaitForChild("StudMotion"))
local C = require(RS:WaitForChild("Shared"):WaitForChild("TowerConfig"))
local Objets = RS.Shared:WaitForChild("Objets")
local Contour = require(RS.Shared:WaitForChild("ContourObjet"))
local Remote = RS.Shared:WaitForChild("Remotes"):WaitForChild("Objets")

local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local ICON = "rbxassetid://139143761498395"
local CARD = Vector2.new(132, 158)

-- ---------------------------------------------------------------- the button on the right
local hud = UI.ScreenGui("BoutonObjets", 9, { Parent = pg, Menu = false })
local holder = Instance.new("Frame")
holder.Name = "Rail"; holder.BackgroundTransparency = 1; holder.Size = UDim2.fromOffset(106, 106)
holder.AnchorPoint = Vector2.new(1, 0.5); holder.Position = UDim2.new(1, -14, 0.5, 0); holder.Parent = hud
local railScale = Instance.new("UIScale"); railScale.Name = "WindowScale"; railScale.Parent = holder
Motion.BindResponsive(railScale, 0.9)
local bouton = UI.Button(holder, { Name = "Objets", Theme = "yellow", Size = Vector2.new(106, 106), IconLayout = "Big", Icon = ICON,
	Text = "Objets", Position = UDim2.fromScale(0.5, 0.5) })

-- ---------------------------------------------------------------- the window
local gui = UI.ScreenGui("MenuObjets", 12, { Parent = pg })
local win = UI.Window(gui, { Size = Vector2.new(704, 500), Title = "Mes objets", Header = "gold", Icon = ICON })
local W = win.Width
local sounds = Motion.CreateSounds(gui.Sons) or gui.Sons
local menu = Motion.Window(gui, win.Fenetre, { Keep = { Notifs = true, BarreRoblox = true, HoloRobux = true } })
Motion.BindButton(win.Fermer, 1.08, sounds, function() menu.Close() end)
Motion.BindButton(bouton, 1.06, sounds, function() menu.Toggle() end)

local corps = win.Corps
local info = UI.Pill(corps, "", { Name = "Info", Width = 360, Height = 34, TextSize = 19, Position = UDim2.fromOffset(196, 30), ZIndex = 6 })
local meilleur = UI.Button(corps, { Name = "Meilleur", Style = "Chunky", Theme = "green", Size = Vector2.new(250, 52),
	Position = UDim2.fromOffset(W - 145, 30), Text = "ÉQUIPER LE MEILLEUR", TextSize = 22, ZIndex = 6 })
Motion.BindButton(meilleur, 1.05, sounds, function() Remote:FireServer("meilleur") end)
local liste = UI.ScrollList(corps, { Name = "Liste", Size = UDim2.new(1, -8, 1, -66), Position = UDim2.fromOffset(4, 60),
	Grid = CARD, GridGap = 13, PadTop = 16, PadLeft = 14 })
do -- room above each card for the tilted "ÉQUIPÉ" sticker (it used to cover the card of the row above)
	local grid = liste:FindFirstChildWhichIsA("UIGridLayout"); if grid then grid.CellPadding = UDim2.fromOffset(13, 24) end
	local pad = liste:FindFirstChildWhichIsA("UIPadding"); if pad then pad.PaddingTop = UDim.new(0, 24) end
end
local vide = UI.Text(corps, "Cuisine des objets au micro-ondes : ils arrivent ici !", { Name = "Vide", Size = UDim2.fromOffset(560, 40),
	Position = UDim2.new(0.5, 0, 0.55, 0), Max = 26, ZIndex = 6 })

-- ---------------------------------------------------------------- cards
local function decode(attr, default)
	local ok, v = pcall(HttpService.JSONDecode, HttpService, player:GetAttribute(attr) or "")
	return ok and type(v) == "table" and v or default
end

local function viewport(parent, key, size)
	local tpl = Objets:FindFirstChild(key); if not tpl then return end
	local vp = Instance.new("ViewportFrame"); vp.Name = "Vue"; vp.BackgroundTransparency = 1; vp.Size = UDim2.fromOffset(size, size)
	vp.Position = UDim2.new(0.5, 0, 0.5, -14); vp.AnchorPoint = Vector2.new(0.5, 0.5); vp.ZIndex = parent.ZIndex + 3
	vp.Ambient = Color3.fromRGB(200, 200, 210); vp.LightColor = Color3.new(1, 1, 1); vp.LightDirection = Vector3.new(-1, -1, -1)
	local m = tpl:Clone(); m.Parent = vp
	local cf, sz = m:GetBoundingBox()
	local cam = Instance.new("Camera"); cam.FieldOfView = 30; cam.Parent = vp; vp.CurrentCamera = cam
	local r = math.max(sz.X, sz.Y, sz.Z) * 2.2
	cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(r * 0.55, r * 0.35, -r * 0.8), cf.Position)
	Contour.Add(vp, m, cam)
	vp.Parent = parent
end

local selected -- the card showing its action button
local function select(card)
	if selected and selected.Parent then
		local old = selected:FindFirstChild("Action"); if old then old.Visible = false end
	end
	selected = card
	local act = card and card:FindFirstChild("Action")
	if act then act.Visible = true; Motion.PopIn(act) end
end

local function card(e, order, equipped, floor, slot, index, rawCount)
	local it = C.ItemByKey[e.k]
	if not it then return end
	local mut = C.MUTATIONS[e.m or 1] or C.MUTATIONS[1]
	local rar = C.RARITIES[it.Rarity]
	local c = UI.ItemSlot(liste, { Name = "Carte" .. order, Size = CARD, Title = it.Name, TitleMax = 17, LayoutOrder = order,
		Tag = rawCount and "BRUT" or ((e.m or 1) > 1 and mut.Name or nil), TagColor = rawCount and Color3.fromRGB(200, 205, 215) or mut.Color,
		Quantity = rawCount and ("x" .. rawCount) or nil, Selected = equipped, IconScale = 0.01 })
	c.Icone.Visible = false
	-- long names ("Canette rebondissante") shrink on ONE line instead of wrapping onto the +$/s line
	local nom = c:FindFirstChild("Nom"); if nom and nom:IsA("TextLabel") then nom.TextWrapped = false end
	local bord = c:FindFirstChild("Bord"); if bord and rar then bord.Color = rar.Color:Lerp(Color3.new(0, 0, 0), 0.45) end
	viewport(c, e.k, 84)
	UI.Text(c, "+" .. C.FormatRate(C.ShelfRate(e.v or 0)) .. "/s", { Name = "Revenu", Size = UDim2.new(1, -10, 0, 20), Position = UDim2.new(0.5, 0, 1, -34),
		Max = 18, Gradient = UI.TextGradients.Money, Stroke = Color3.fromRGB(15, 51, 0), Thickness = 2.4, ZIndex = c.ZIndex + 5 })
	if equipped then
		UI.Text(c, "ÉQUIPÉ", { Name = "Equipe", Size = UDim2.new(1, 8, 0, 22), Position = UDim2.new(0.5, 0, 0, -10), Max = 19,
			Color = UI.Colors.Selection, Stroke = Color3.fromRGB(16, 40, 0), Thickness = 3, ZIndex = c.ZIndex + 8, Rotation = -4 })
	end
	local act = UI.Button(c, { Name = "Action", Style = "Chunky", Theme = equipped and "red" or "green", Size = Vector2.new(118, 46),
		Position = UDim2.new(0.5, 0, 0.5, -10), Text = equipped and "RETIRER" or "ÉQUIPER", TextSize = 22, ZIndex = c.ZIndex + 10 })
	act.Visible = false
	Motion.BindButton(act, 1.06, sounds, function()
		if equipped then Remote:FireServer("desequiper", floor, slot, e.k)
		elseif rawCount then Remote:FireServer("equiper_brut", e.k)
		else Remote:FireServer("equiper", index, e.k) end
		select(nil)
	end)
	Motion.BindButton(c, 1.04, sounds, function() select(selected ~= c and c or nil) end)
end

local function rebuild()
	selected = nil
	for _, ch in liste:GetChildren() do if ch:IsA("GuiObject") then ch:Destroy() end end
	local shelf = decode("Vitrine", {})
	local reserve = decode("Reserve", {})
	local floors = player:GetAttribute("Floors") or 1
	local on, off = {}, {}
	local slots, rate = 0, 0
	for f = 1, floors do
		slots += C.ShelfSlots(f)
		for s, e in shelf[tostring(f)] or {} do
			table.insert(on, { e = e, f = f, s = s })
			rate += C.ShelfRate(e.v or 0)
		end
	end
	for i, e in reserve do table.insert(off, { e = e, i = i }) end
	table.sort(on, function(a, b) return (a.e.v or 0) > (b.e.v or 0) end)
	table.sort(off, function(a, b) return (a.e.v or 0) > (b.e.v or 0) end)
	local n = 0
	for _, x in on do n += 1; card(x.e, n, true, x.f, x.s, nil) end
	for _, x in off do n += 1; card(x.e, n, false, nil, nil, x.i) end
	-- raw items of the inventory (most valuable first)
	local inv = decode("Inventaire", {})
	local raws = {}
	for key, count in inv do
		local it = C.ItemByKey[key]
		if it and count > 0 then table.insert(raws, { k = key, n = count, v = it.Price }) end
	end
	table.sort(raws, function(a, b) return a.v > b.v end)
	for _, r in raws do n += 1; card({ k = r.k, m = 1, x = 1, v = r.v }, n, false, nil, nil, nil, r.n) end
	info.Texte.Text = string.format('Équipés <font color="#B6FF3B">%d / %d</font>  ·  <font color="#7DFF4D">+%s/s</font>', #on, slots, C.FormatRate(rate))
	vide.Visible = n == 0
	Motion.SpinSunbursts(liste)
end

local dirty = true
local function changed() if win.Fenetre.Visible then rebuild() else dirty = true end end
for _, a in { "Vitrine", "Reserve", "Floors", "Inventaire" } do player:GetAttributeChangedSignal(a):Connect(changed) end
win.Fenetre:GetPropertyChangedSignal("Visible"):Connect(function()
	if win.Fenetre.Visible and dirty then dirty = false; rebuild() end
end)
