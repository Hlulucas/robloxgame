-- GroupeClient: stepping on the golden button of your base opens the group reward window.
-- 1. favorite the game (Roblox prompt)  2. join the group (Roblox prompt)  3. claim (server checks the group)
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local GroupService = game:GetService("GroupService")
local AvatarEditorService = game:GetService("AvatarEditorService")

local UI = require(RS:WaitForChild("StudUI"))
local Motion = require(RS:WaitForChild("StudMotion"))
local C = require(RS:WaitForChild("Shared"):WaitForChild("TowerConfig"))
local Claim = RS.Shared:WaitForChild("Remotes"):WaitForChild("GroupeRecuperer")

local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local gui = pg:WaitForChild("MenuGroupe")
local fen = gui:WaitForChild("Fenetre")
local sounds = Motion.CreateSounds(gui:WaitForChild("Sons"))
local menu = Motion.Window(gui, fen, { Keep = { Notifs = true, BarreRoblox = true, HoloRobux = true } })
Motion.SpinSunbursts(fen)
local corps = fen.Corps
local favBtn, joinBtn, claimBtn = corps.Favori, corps.Rejoindre, corps.Recuperer
local sticker = corps.Recompenses.Bonus:FindFirstChild("Exclusif")
if sticker then Motion.Sway(sticker, 4, 2) end
local cadeau = corps:FindFirstChild("Cadeau")
if cadeau then Motion.Sway(cadeau, 5, 1.4) end

local function refresh()
	local cash = corps.Recompenses.Argent:FindFirstChild("Texte")
	if cash then cash.Text = "+" .. C.Format(C.GroupCash(player:GetAttribute("Floors") or 1)) end
	local done = player:GetAttribute("RecompenseGroupe") == true
	UI.SetButtonText(claimBtn, done and "Déjà récupérée, merci !" or "Récupérer ma récompense !")
	UI.SetDisabled(claimBtn, done)
end
for _, a in { "Floors", "RecompenseGroupe" } do player:GetAttributeChangedSignal(a):Connect(refresh) end
refresh()

Motion.BindButton(favBtn, 1.05, sounds, function()
	local ok = pcall(AvatarEditorService.PromptSetFavorite, AvatarEditorService, game.PlaceId, Enum.AvatarItemType.Asset, true)
	if not ok then Motion.Float(favBtn, "Clique sur l'étoile ⭐ de la page du jeu", UI.Colors.FloatWarn or UI.Colors.Highlight) end
end)
Motion.BindButton(joinBtn, 1.05, sounds, function()
	local ok = pcall(GroupService.PromptJoinAsync, GroupService, C.GROUP.Id)
	if not ok then Motion.Float(joinBtn, "Cherche le groupe sur la page du jeu", UI.Colors.FloatWarn or UI.Colors.Highlight) end
end)
local busy = false
Motion.BindButton(claimBtn, 1.05, sounds, function()
	if busy or player:GetAttribute("RecompenseGroupe") then return end
	busy = true
	local res = Claim:InvokeServer()
	busy = false
	if res and res.ok then
		Motion.Play(sounds, "Achat", 1)
		Motion.Float(claimBtn, res.msg, UI.Colors.FloatSuccess)
		local holo = pg:FindFirstChild("HoloRobux"); if holo then holo.Afficher:Fire(2.5) end
		task.delay(1.2, menu.Close)
	else
		Motion.Play(sounds, "Refus"); Motion.Shake(claimBtn)
		Motion.Float(claimBtn, res and res.msg or "Erreur", UI.Colors.FloatError)
	end
end)

-- the golden button on the floor of YOUR base
local bases = workspace:WaitForChild("MicrowaveIsland"):WaitForChild("05_Bases")
local armed = true -- the button opens the menu once, then again only after my character stepped off it
local function hook(base)
	local m = base:WaitForChild("BoutonGroupe", 10)
	local pad = m and m:FindFirstChild("Bouton")
	if not pad then return end
	pad.CanTouch = true
	pad.Touched:Connect(function(hit)
		local char = player.Character
		if not char or not hit:IsDescendantOf(char) then return end
		if base:GetAttribute("PlotId") ~= player:GetAttribute("Base") then return end
		if menu.IsOpen or not armed then return end
		armed = false
		refresh()
		menu.Open()
		-- closing the menu while still standing on the button must not reopen it a few seconds later
		task.spawn(function()
			local r = math.max(pad.Size.X, pad.Size.Z) / 2 + 3
			repeat
				task.wait(0.3)
				local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				local off = hrp and Vector2.new(hrp.Position.X - pad.Position.X, hrp.Position.Z - pad.Position.Z).Magnitude > r
			until not pad:IsDescendantOf(workspace) or (off and not menu.IsOpen)
			armed = true
		end)
	end)
end
for _, b in bases:GetChildren() do task.spawn(hook, b) end

-- reward claimed: the golden button of my base disappears (for me only)
local function hidePad()
	if player:GetAttribute("RecompenseGroupe") ~= true then return end
	for _, b in bases:GetChildren() do
		if b:GetAttribute("PlotId") == player:GetAttribute("Base") then
			local m = b:FindFirstChild("BoutonGroupe")
			if m then m.Parent = nil end
		end
	end
end
player:GetAttributeChangedSignal("RecompenseGroupe"):Connect(function() task.delay(1.5, hidePad) end)
player:GetAttributeChangedSignal("Base"):Connect(hidePad)
hidePad()
