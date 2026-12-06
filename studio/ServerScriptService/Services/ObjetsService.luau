-- ObjetsService: the "Mes objets" menu (ObjetsClient, button on the right of the screen).
-- A cooked item is either ÉQUIPÉ (on a pedestal of the tower: it earns $/s) or RANGÉ (Data.Reserve: kept, earns nothing).
-- Remotes.Objets:FireServer(action, ...) — the client only sends the intent, every index is re-checked here:
--   "equiper", i, key           -> Reserve[i] goes on a free pedestal (its own floor first, else any built floor)
--   "desequiper", floor, s, key -> Shelf[floor][s] goes back to the Reserve
--   "equiper_brut", key         -> one RAW item of the inventory goes on a pedestal (no need to cook it first)
--   "meilleur"                  -> the most valuable items (cooked + raw) fill every pedestal, the rest is rangé
-- A raw item taken off a pedestal goes back to the inventory (hotbar); a cooked one goes to the Reserve.
local RS = game:GetService("ReplicatedStorage")

local C = require(RS.Shared.TowerConfig)
local DataService = require(script.Parent.DataService)
local TowerService = require(script.Parent.TowerService)
local Remotes = RS.Shared.Remotes

local ObjetsService = {}
local last = {}

local function notify(player, kind, text) Remotes.Notify:FireClient(player, kind, text) end
local function itemName(e) local it = C.ItemByKey[e.k]; return it and it.Name or "Objet" end

local function shelfList(d, f)
	local list = d.Shelf[tostring(f)]
	if not list then list = {}; d.Shelf[tostring(f)] = list end
	return list
end

-- the floor where an entry goes: its own floor if built and not full, else the first built floor with room
local function freeFloor(d, e)
	local it = C.ItemByKey[e.k]
	local own = it and it.Floor
	if own and own <= d.Floors and #shelfList(d, own) < C.ShelfSlots(own) then return own end
	for f = 1, d.Floors do
		if #shelfList(d, f) < C.ShelfSlots(f) then return f end
	end
	return nil
end

local function done(player, floors)
	DataService.MarkDirty(player)
	DataService.SyncMenus(player)
	for f in floors do TowerService.RenderFloor(player, f) end
	TowerService.RefreshIncome(player)
end

local function equip(player, d, i, key)
	local e = type(i) == "number" and d.Reserve[i]
	if not e or e.k ~= key then return end
	local f = freeFloor(d, e)
	if not f then notify(player, "error", "Tous tes socles sont pris : déséquipe un objet ou construis un étage"); return end
	table.remove(d.Reserve, i)
	table.insert(shelfList(d, f), e)
	notify(player, "buy", itemName(e) .. " équipé : +" .. C.FormatRate(C.ShelfRate(e.v or 0)) .. "/s")
	done(player, { [f] = true })
end

-- raw = never cooked: no mutation, x1 AND worth exactly its shop price (a cook stopped at x1.00 in an upgraded
-- microwave is worth more than the raw item: it must go to the reserve, not back to the inventory)
local function isRaw(e)
	local it = C.ItemByKey[e.k]
	return (e.m or 1) == 1 and (e.x or 1) <= 1.001 and it ~= nil and (e.v or 0) <= it.Price + 0.001
end

local function equipRaw(player, d, key)
	local it = type(key) == "string" and C.ItemByKey[key]
	if not it or (d.Inv[key] or 0) <= 0 then return end
	local e = { k = key, m = 1, x = 1, v = it.Price }
	local f = freeFloor(d, e)
	if not f then notify(player, "error", "Tous tes socles sont pris : déséquipe un objet ou construis un étage"); return end
	if not DataService.AddItem(player, key, -1) then return end
	table.insert(shelfList(d, f), e)
	notify(player, "buy", it.Name .. " équipé : +" .. C.FormatRate(C.ShelfRate(e.v)) .. "/s")
	done(player, { [f] = true })
end

local function unequip(player, d, f, s, key)
	if type(f) ~= "number" or type(s) ~= "number" then return end
	local list = d.Shelf[tostring(f)]
	local e = list and list[s]
	if not e or e.k ~= key then return end
	table.remove(list, s)
	if isRaw(e) and C.ItemByKey[e.k] then
		DataService.AddItem(player, e.k, 1)
		notify(player, "info", itemName(e) .. " remis dans ton inventaire")
	else
		TowerService.AddReserve(player, e)
		notify(player, "info", itemName(e) .. " rangé dans tes objets")
	end
	done(player, { [f] = true })
end

local function best(player, d)
	local all = {}
	for f = 1, C.MAX_FLOORS do
		local list = d.Shelf[tostring(f)]
		if list then for _, e in list do table.insert(all, e) end end
		d.Shelf[tostring(f)] = {}
	end
	for _, e in d.Reserve do table.insert(all, e) end
	d.Reserve = {}
	-- raw items of the inventory compete too (one entry per item owned)
	for key, n in d.Inv do
		local it = C.ItemByKey[key]
		if it then for _ = 1, math.min(n, 40) do table.insert(all, { k = key, m = 1, x = 1, v = it.Price, raw = true }) end end
	end
	table.sort(all, function(a, b) return (a.v or 0) > (b.v or 0) end)
	local placed = 0
	for _, e in all do
		local f = freeFloor(d, e)
		if f then
			if e.raw then
				if DataService.AddItem(player, e.k, -1) then e.raw = nil; table.insert(shelfList(d, f), e); placed += 1 end
			else
				table.insert(shelfList(d, f), e); placed += 1
			end
		elseif not e.raw then
			if isRaw(e) and C.ItemByKey[e.k] then DataService.AddItem(player, e.k, 1) else table.insert(d.Reserve, e) end
		end
	end
	notify(player, "upgrade", placed .. " meilleurs objets équipés !")
	local floors = {}
	for f = 1, d.Floors do floors[f] = true end
	done(player, floors)
end

function ObjetsService.Start()
	Remotes.Objets.OnServerEvent:Connect(function(player, action, a, b, c)
		if last[player] and os.clock() - last[player] < 0.15 then return end
		last[player] = os.clock()
		local profile = DataService.Profiles[player]
		if not profile then return end
		local d = profile.Data
		d.Reserve = d.Reserve or {}
		if action == "equiper" then equip(player, d, a, b)
		elseif action == "equiper_brut" then equipRaw(player, d, a)
		elseif action == "desequiper" then unequip(player, d, a, b, c)
		elseif action == "meilleur" then best(player, d) end
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(p) last[p] = nil end)
	-- the menu needs the Reserve attribute from the start
	DataService.OnLoaded(function(player) DataService.SyncMenus(player) end)
end

return ObjetsService
