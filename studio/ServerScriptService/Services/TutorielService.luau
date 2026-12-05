-- TutorielService: the new-player tutorial. Only a NEW profile starts it (Data.Tuto = 1, set by DataService.load);
-- 0 = finished or skipped, so players who already have a save never see it. The server owns the step and mirrors it
-- in the player attribute "Tuto" (nil = no tutorial); TutorielClient draws the card, the 3D pin and the highlights.
--   1 MAIN     hold an item (hotbar -> attribute "EnMain")
--   2 CUISINE  E on the microwave (player.CuissonEnCours gets a value)
--   3 STOP     STOP before the blast (CookService.OnResult). A blast sends you back to 1/2 with "TutoMsg" = "boom"
--   4 VITRINE  the cooked item on its pedestal ("TutoCible" = its position); the client sends "suivant"
--   5 MACHINE  a pull at the item machine (MachineService.OnRolled); the first one is free (+1 FreeRolls, once)
--   6 FIN      what to do next; the client sends "suivant" -> Tuto = 0
-- Remotes.Tuto (client -> server): "suivant" (steps 4 and 6 only), "passer" (skip, any step).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")

local C = require(RS.Shared.TowerConfig)
local DataService = require(script.Parent.DataService)
local PlotService = require(script.Parent.PlotService)
local CookService = require(script.Parent.CookService)
local MachineService = require(script.Parent.MachineService)
local Remotes = RS.Shared.Remotes

local TutorielService = {}
local session = {} -- [player] = { cooked, gifted, booms, shelf = { [floor] = count } }
local wired = {}   -- [player] = true once the listeners are connected

local function dataOf(player) local p = DataService.Profiles[player]; return p and p.Data end
local function stepOf(player) local d = dataOf(player); return d and d.Tuto or 0 end
local function notify(player, kind, text) Remotes.Notify:FireClient(player, kind, text) end

local function set(player, n, msg)
	local d = dataOf(player)
	if not d then return end
	local s = session[player]
	if n == 5 and s and not s.gifted then
		s.gifted = true
		d.FreeRolls += 1 -- the first pull is on the house
		DataService.SyncProgress(player)
		MachineService.Refresh(player)
	end
	d.Tuto = n
	DataService.MarkDirty(player)
	if n ~= 4 then player:SetAttribute("TutoCible", nil) end
	player:SetAttribute("TutoMsg", msg)
	player:SetAttribute("Tuto", n > 0 and n or nil)
end

-- where the cooking part starts again (after a blast, a cancel, or a pull made before any successful cook)
local function cookStep(player)
	local d = dataOf(player)
	if not d then return 0 end
	for _, n in d.Inv do
		if n > 0 then return player:GetAttribute("EnMain") and 2 or 1 end
	end
	return 5 -- nothing left to cook: the machine gives more
end

local function shelfCounts(d)
	local t = {}
	for f, list in d.Shelf do t[f] = #list end
	return t
end

-- position of the pedestal item the last STOP just placed (nil if it went to "Mes objets")
local function newPedestal(player, before)
	local d, base = dataOf(player), PlotService.Get(player)
	local tower = base and base:FindFirstChild("Tour")
	if not d or not tower then return nil end
	for f, list in d.Shelf do
		local fi = tonumber(f)
		if fi and C.FLOORS[fi] and #list > (before[f] or 0) then
			local floorModel = tower:FindFirstChild("Etage" .. (fi - 1) .. "_" .. C.FLOORS[fi].Key)
			local shelf = floorModel and floorModel:FindFirstChild("Etagere")
			local obj = shelf and shelf:FindFirstChild("Objet" .. #list)
			if obj then return obj:GetPivot().Position end
		end
	end
	return nil
end

function TutorielService.Finish(player, skipped)
	if stepOf(player) == 0 then return end
	set(player, 0)
	session[player] = nil
	if not skipped then notify(player, "reward", "Tutoriel terminé ! À toi de jouer") end
end

local function watchCook(player, ref)
	local function changed(v)
		local s, n = session[player], stepOf(player)
		if not s then return end
		if v then
			if n >= 1 and n <= 3 then
				local d = dataOf(player)
				s.booms = d.Stats.Booms
				s.shelf = shelfCounts(d)
				set(player, 3)
			end
		elseif n == 3 then
			-- the cook ended: a STOP moves to step 4 through OnResult right away; otherwise it blew up (or was cancelled)
			task.delay(0.4, function()
				if not player.Parent or stepOf(player) ~= 3 then return end
				local d = dataOf(player)
				local boom = d ~= nil and d.Stats.Booms > (s.booms or 0)
				local nxt = cookStep(player)
				set(player, nxt, boom and (nxt == 5 and "boomvide" or "boom") or nil)
			end)
		end
	end
	ref.Changed:Connect(changed)
	-- CookService creates the value and fills it in the same frame: the first cook is already running when we see it
	if ref.Value then changed(ref.Value) end
end

local function wire(player)
	if wired[player] then return end
	wired[player] = true
	local ref = player:FindFirstChild("CuissonEnCours")
	if ref then watchCook(player, ref) end
	player.ChildAdded:Connect(function(c)
		if c.Name == "CuissonEnCours" and c:IsA("ObjectValue") then watchCook(player, c) end
	end)
	player:GetAttributeChangedSignal("EnMain"):Connect(function()
		local n = stepOf(player)
		if n == 1 and player:GetAttribute("EnMain") then
			set(player, 2)
		elseif n == 2 and not player:GetAttribute("EnMain") and not CookService.IsCooking(player) then
			set(player, 1)
		end
	end)
end

-- (re)starts the tutorial of a loaded player at their saved step
local function begin(player)
	local d = dataOf(player)
	if not d or (d.Tuto or 0) <= 0 then return end
	session[player] = { cooked = d.Tuto >= 4, gifted = d.Tuto >= 5, booms = d.Stats.Booms, shelf = shelfCounts(d) }
	-- the guide points at things of the player's base: wait until PlotService gave one
	local t0 = os.clock()
	while player.Parent == Players and not PlotService.Get(player) and os.clock() - t0 < 30 do task.wait(0.25) end
	if player.Parent ~= Players or not session[player] then return end
	wire(player)
	local n = d.Tuto
	if n <= 3 then n = cookStep(player) elseif n == 4 then n = 5 end -- a cook in progress is lost on leave
	set(player, n)
end

-- admin panel: play it again from the start (keeps the player's progress)
function TutorielService.Restart(player)
	local d = dataOf(player)
	if not d then return end
	d.Tuto = 1
	task.spawn(begin, player)
end

function TutorielService.Start()
	DataService.OnLoaded(function(player) begin(player) end)
	CookService.OnResult(function(player)
		local s, n = session[player], stepOf(player)
		if not s or n < 1 or n > 3 then return end
		s.cooked = true
		local at = newPedestal(player, s.shelf or {})
		if at then
			player:SetAttribute("TutoCible", at)
			set(player, 4)
		else
			set(player, 5, "reserve") -- every pedestal was full: the item went to "Mes objets"
		end
	end)
	MachineService.OnRolled(function(player)
		local s = session[player]
		if not s or stepOf(player) ~= 5 then return end
		if s.cooked then set(player, 6) else set(player, 1, "encore") end
	end)
	Remotes.Tuto.OnServerEvent:Connect(function(player, action)
		local n = stepOf(player)
		if n == 0 or not session[player] then return end
		if action == "passer" then
			TutorielService.Finish(player, true)
		elseif action == "suivant" then
			if n == 4 then set(player, 5)
			elseif n == 6 then TutorielService.Finish(player, false) end
		end
	end)
	Players.PlayerRemoving:Connect(function(player) session[player] = nil; wired[player] = nil end)
end

return TutorielService
