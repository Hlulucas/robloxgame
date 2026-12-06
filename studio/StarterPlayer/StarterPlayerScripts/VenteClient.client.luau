-- VenteClient: the plaza sell shop window (opened by the "Vendre" prompt of 06_Centre.StandVente).
-- One card per owned raw item with its buy-back price; click = sell 1, "Tout vendre" = everything.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local UI = require(RS:WaitForChild("StudUI"))
local Motion = require(RS:WaitForChild("StudMotion"))
local C = require(RS:WaitForChild("Shared"):WaitForChild("TowerConfig"))
local Objets = RS.Shared:WaitForChild("Objets")
local Contour = require(RS.Shared:WaitForChild("ContourObjet"))
local Vendre = RS.Shared:WaitForChild("Remotes"):WaitForChild("Vendre")

local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local gui = pg:WaitForChild("MenuVente")
local fen = gui:WaitForChild("Fenetre")
local sounds = Motion.CreateSounds(gui:WaitForChild("Sons"))
local menu = Motion.Window(gui, fen, { Keep = { Notifs = true, BarreRoblox = true, HoloRobux = true } })
local list, empty, sellAll = fen.Corps.Liste, fen.Corps.Vide, fen.Corps.ToutVendre

local function inventory()
	local ok, inv = pcall(HttpService.JSONDecode, HttpService, player:GetAttribute("Inventaire") or "{}")
	return ok and type(inv) == "table" and inv or {}
end

local function viewport(parent, key, size)
	local tpl = Objets:FindFirstChild(key); if not tpl then return end
	local vp = Instance.new("ViewportFrame"); vp.Name = "Vue"; vp.BackgroundTransparency = 1; vp.Size = UDim2.fromOffset(size, size)
	vp.Position = UDim2.new(0.5, 0, 0.5, -8); vp.AnchorPoint = Vector2.new(0.5, 0.5); vp.ZIndex = parent.ZIndex + 3
	vp.Ambient = Color3.fromRGB(200, 200, 210); vp.LightDirection = Vector3.new(-1, -1, -1)
	local m = tpl:Clone(); m.Parent = vp
	local cf, sz = m:GetBoundingBox()
	local cam = Instance.new("Camera"); cam.FieldOfView = 30; cam.Parent = vp; vp.CurrentCamera = cam
	local r = math.max(sz.X, sz.Y, sz.Z) * 2.2
	cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(r * 0.55, r * 0.35, -r * 0.8), cf.Position)
	Contour.Add(vp, m, cam)
	vp.Parent = parent
end

local function feedback(btn, res)
	if res and res.ok then Motion.Play(sounds, "Achat", 1); Motion.Float(btn, res.msg, UI.Colors.FloatSuccess)
	else Motion.Play(sounds, "Refus"); Motion.Shake(btn); Motion.Float(btn, res and res.msg or "Erreur", UI.Colors.FloatError) end
end

local function rebuild()
	for _, c in list:GetChildren() do if c:IsA("GuiObject") then c:Destroy() end end
	local inv = inventory()
	local keys = {}
	for k, n in inv do if C.ItemByKey[k] and n > 0 then table.insert(keys, k) end end
	table.sort(keys, function(a, b) return C.ItemByKey[a].Price > C.ItemByKey[b].Price end)
	local total = 0
	for i, k in keys do
		local it = C.ItemByKey[k]
		local r = C.RARITIES[it.Rarity]
		local price = C.SellPrice(k)
		total += price * inv[k]
		local s = UI.ItemSlot(list, { Name = "Case_" .. k, LayoutOrder = i, Size = Vector2.new(112, 112), Title = it.Name, Quantity = "x" .. inv[k], TitleMax = 15,
			Top = C.Format(price), TopColor = Color3.fromRGB(125, 255, 77), Tag = r.Name, TagColor = r.Color })
		s.Icone.Visible = false
		local nom = s:FindFirstChild("Nom"); if nom and nom:IsA("TextLabel") then nom.TextWrapped = false end
		viewport(s, k, 80)
		Motion.SpinSunbursts(s)
		Motion.BindButton(s, 1.06, sounds, function()
			feedback(s, Vendre:InvokeServer(k, 1))
		end)
	end
	empty.Visible = #keys == 0
	UI.SetButtonText(sellAll, "Tout vendre · " .. C.Format(total))
	UI.SetDisabled(sellAll, #keys == 0)
end

Motion.BindButton(sellAll, 1.05, sounds, function()
	feedback(sellAll, Vendre:InvokeServer(nil, "tout"))
end)
player:GetAttributeChangedSignal("Inventaire"):Connect(function() if fen.Visible then rebuild() end end)

local stand = workspace:WaitForChild("MicrowaveIsland"):WaitForChild("06_Centre"):WaitForChild("StandVente")
local prompt = stand:WaitForChild("Comptoir"):WaitForChild("Vendre")
prompt.Triggered:Connect(function()
	rebuild()
	menu.Open()
end)
