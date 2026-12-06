--!strict
-- TowerConfig (shared, display-safe): the floors of the Tour Micro-ondes, their microwave lines and workers.
-- All numbers are first guesses, to balance with a simulation before release (see CLAUDE.md).
local C = {}

C.START_CASH = 600          -- enough to hire the first cook
C.MAX_PLOTS = 8
C.INCOME_TICK = 1           -- seconds between passive income payouts
-- Studio only: start with test money so every floor / upgrade can be tried without cooking
C.DEV_CASH_IN_STUDIO = 1e10

-- Every microwave goes from level 1 to level 5 (4 upgrades). Each level multiplies what that station earns.
C.LEVEL_MULT = { 1, 1.5, 2.2, 3.2, 4.5 }
C.MAX_LEVEL = #C.LEVEL_MULT
-- upgrade price to reach level 2..5, as a multiple of the line's cost base (Hire)
C.UPGRADE_COST = { 0.6, 1.6, 4, 10 }
-- price to evolve from level 5 of line t to level 1 of line t + 1
function C.EvolveCost(tier: number): number?
	local nxt = C.FLOORS and C.FLOORS[tier + 1]
	if not nxt then return nil end
	return nxt.Hire * 2
end

-- One entry per floor, bottom to top. The tower only DISPLAYS cooked items: there is ONE microwave, on the ground
-- floor. Each entry is also a microwave line (Microwave, Mult) the microwave evolves into; building floor k needs line k.
-- Items = the themed objects of that floor's zone (prices built below from ItemBase). Hire = cost base of the upgrades
-- (the NPC workers are gone; Job / Rate are kept only so old saves still load).
C.FLOORS = {
	{ Key = "Cuisine", Name = "Cuisine", Badge = "RDC", Price = 0, Slots = 4,
		Microwave = "Classique", Mult = 1, Job = "Cuistot", Hire = 500, Rate = 40, ItemBase = 20,
		Items = { "Fourchette", "Cuillère", "Canette", "Clé", "Couverts jumeaux" } },
	{ Key = "ChambreFroide", Name = "Chambre froide", Badge = "Étage 1", Price = 25000, Slots = 4,
		Microwave = "Acier givré", Mult = 3, Job = "Frigoriste", Hire = 5000, Rate = 350, ItemBase = 400,
		Items = { "Boulon", "Pièce", "Ressort", "Clé à molette", "Canette rebondissante" } },
	{ Key = "LaboFusion", Name = "Labo de fusion", Badge = "Étage 2", Price = 250000, Slots = 4,
		Microwave = "Or fusion", Mult = 8, Job = "Chimiste", Hire = 50000, Rate = 3000, ItemBase = 6000,
		Items = { "Marteau", "Fer à cheval", "Poêle", "Porte-bonheur", "Cadenas" } },
	{ Key = "SalleCendres", Name = "Salle des cendres", Badge = "Étage 3", Price = 2500000, Slots = 4,
		Microwave = "Plasma", Mult = 20, Job = "Pompier", Hire = 500000, Rate = 28000, ItemBase = 80000,
		Items = { "Cloche", "Coffre-fort", "Aimant", "Engrenage", "Fourchette aimantée" } },
	{ Key = "Bunker", Name = "Bunker anti-souffle", Badge = "Étage 4", Price = 25000000, Slots = 4,
		Microwave = "Nucléaire", Mult = 50, Job = "Technicien", Hire = 5000000, Rate = 260000, ItemBase = 1000000,
		Items = { "Bouilloire", "Robot grille-pain", "Lanterne", "Cuisine folle", "Trophée" } },
	{ Key = "Observatoire", Name = "Observatoire Trou Noir", Badge = "Toit", Price = 250000000, Slots = 2,
		Microwave = "Quantique", Mult = 150, Job = "Astronaute", Hire = 50000000, Rate = 2400000, ItemBase = 15000000,
		Items = { "Lampe magique", "Enclume", "Couronne", "Marteau de Thor", "Trône cosmique" } },
}
C.MAX_FLOORS = #C.FLOORS

-- items: the 5 of a floor cost ItemBase x 1 / 1.6 / 2.5 / 4 / 6 and get rarer (shop stock + restock odds)
C.ITEM_PRICE_MULT = { 1, 1.6, 2.5, 4, 6 }
-- Kit = rarity key of the Stud UI kit (colours); Chance = odds of being in stock at a restock
C.RARITIES = {
	{ Name = "Commun", Kit = "Common", Chance = 1, Min = 3, Max = 6, Color = Color3.fromRGB(200, 205, 215) },
	{ Name = "Rare", Kit = "Rare", Chance = 0.8, Min = 2, Max = 4, Color = Color3.fromRGB(70, 160, 255) },
	{ Name = "Épique", Kit = "Epic", Chance = 0.55, Min = 1, Max = 3, Color = Color3.fromRGB(180, 110, 255) },
	{ Name = "Légendaire", Kit = "Legendary", Chance = 0.3, Min = 1, Max = 2, Color = Color3.fromRGB(255, 200, 40) },
	{ Name = "Mythique", Kit = "Mythic", Chance = 0.12, Min = 1, Max = 1, Color = Color3.fromRGB(255, 70, 160) },
}
C.ItemByKey = {} -- ["floor-index"] = item
for fi, f in C.FLOORS do
	local list = {}
	for k, name in f.Items do
		local key = fi .. "-" .. k
		list[k] = { Key = key, Floor = fi, Index = k, Name = name, Rarity = k, Price = math.floor(f.ItemBase * C.ITEM_PRICE_MULT[k] / 5 + 0.5) * 5 }
		C.ItemByKey[key] = list[k]
	end
	f.Items = list
end

-- shop + shelves
C.RESTOCK_INTERVAL = 300   -- seconds; every server restocks on the same UTC boundary
C.STARTER_ITEMS = { ["1-1"] = 3 }
C.SHELF_SLOTS = 4          -- cooked items displayed on one floor: one per pedestal (no wall shelf)
function C.ShelfSlots(_floor: number): number return C.SHELF_SLOTS end
C.SHELF_INCOME = 1 / 30    -- a displayed item earns its value every 30 s
-- the base keeps earning while the player is away, at the rate shown when they leave, up to MaxHours
C.OFFLINE = { MaxHours = 8, MinSeconds = 120 }
function C.RestockEpoch(t: number): number return math.floor(t / C.RESTOCK_INTERVAL) end
function C.ShelfRate(value: number): number return value * C.SHELF_INCOME end

-- ------------------------------------------------------------ item machine (one per base, replaces the shop)
-- Each pull gives Count items (machine level). Items come from the floors built, rarer = less likely,
-- higher floors more likely (FloorBias ^ (floor - 1)). Upgrades need rebirths AND money.
C.MACHINE = {
	Levels = {
		{ Count = 1 },
		{ Count = 2, Rebirths = 1, Cost = 500000 },
		{ Count = 3, Rebirths = 3, Cost = 10000000 },
	},
	RarityWeight = { 50, 28, 14, 6, 2 },
	FloorBias = 1.6,
	Duration = 3.2, -- (old) fixed cooldown; the reveal now lasts Reveal[best rarity of the pull]
	Pity = 40, -- a Légendaire or better is guaranteed at least once every Pity items (Data.Pity counts them)
	Reveal = { 2.9, 3.1, 4.5, 6.0, 9.4 }, -- seconds of the on-screen reveal, by best rarity of the pull (server cooldown + inventory sync)
	MythicDelay = 20.1, -- seconds between a Mythique pull and the giant head at the centre: right when the puller's show (dragons included) ends
	MythicDuration = 16, -- seconds the giant avatar stays there
	EncoreRange = 45, -- studs: the ENCORE button of the reveal works this close to your machine
}
function C.MachineCost(floors: number): number -- price of ONE item pull
	return math.floor(C.FLOORS[math.clamp(floors, 1, #C.FLOORS)].ItemBase * 1.5 / 5 + 0.5) * 5
end
-- odds of each rarity in % (the reveal always shows them: random items must show their odds)
function C.MachineOdds(): { number }
	local total = 0
	for _, w in C.MACHINE.RarityWeight do total += w end
	local r = {}
	for i, w in C.MACHINE.RarityWeight do r[i] = math.floor(w / total * 1000 + 0.5) / 10 end
	return r
end

-- ------------------------------------------------------------ sell shop (plaza): raw items bought back at 75 % of their value
-- (a Common of the ground floor sells for $15-$24, under the $30 a machine pull costs)
C.SELL_RATE = 0.75
function C.SellPrice(key: string): number
	local it = C.ItemByKey[key]
	return it and math.max(1, math.floor(it.Price * C.SELL_RATE)) or 0
end

-- ------------------------------------------------------------ rebirth
C.REBIRTH_BASE = 1000000
C.REBIRTH_GROWTH = 3
function C.RebirthCost(n: number): number return C.REBIRTH_BASE * C.REBIRTH_GROWTH ^ (n or 0) end
function C.RebirthMult(n: number): number return 1 + 0.5 * (n or 0) end -- multiplies every $ earned

-- ------------------------------------------------------------ group reward (once per player): join the group (+ favorite the game)
-- Cash = CashBase x ItemBase of the highest floor built; Bonus = +10 % on every $ earned, forever
C.GROUP = { Id = 230414465, Rolls = 10, CashBase = 500, Bonus = 0.1 }
function C.GroupCash(floors: number): number return C.GROUP.CashBase * C.FLOORS[math.clamp(floors or 1, 1, #C.FLOORS)].ItemBase end

-- ------------------------------------------------------------ Robux starter pack (one purchase per player)
-- ProductId = the Developer Product id (Creator Hub > Monetization > Developer Products). 0 = not on sale yet.
-- money + the cutlery only: no free machine pulls (selling random pulls for Robux falls under Roblox's paid random items rules)
C.STARTER_PACK = { ProductId = 3740148931, Robux = 49, Cash = 50000, Rolls = 0, Item = "1-5" }

-- ------------------------------------------------------------ crash cook (STOP before it explodes)
-- Value curve (seconds, x): log-linear between points, then +CURVE_TAIL per second after the last one.
C.CURVE = { { 0, 1 }, { 2.5, 1.5 }, { 5, 2 }, { 8.5, 5 }, { 12.5, 12 }, { 17, 25 }, { 23, 100 } }
C.CURVE_TAIL = 1.2
-- one mutation per curve point (same index)
C.MUTATIONS = {
	{ Name = "Normal", Color = Color3.fromRGB(255, 236, 190) },
	{ Name = "Croustillant", Color = Color3.fromRGB(255, 160, 40) },
	{ Name = "Surchargé", Color = Color3.fromRGB(70, 190, 255) },
	{ Name = "Radioactif", Color = Color3.fromRGB(110, 255, 40) },
	{ Name = "Plasma", Color = Color3.fromRGB(255, 60, 220) },
	{ Name = "Glitché", Color = Color3.fromRGB(0, 255, 230) },
	{ Name = "Trou Noir", Color = Color3.fromRGB(150, 70, 255) },
}
C.CRASH_SHAPE = 0.85   -- P(survive to x) = (Durability / x) ^ shape
C.MAX_COOK = 40        -- seconds, hard cap
C.STOP_GRACE = 0.12    -- latency forgiven on a STOP
C.CLUTCH_WINDOW = 1.0  -- STOP less than this before the blast = Clutch Cook
C.CLUTCH_MULT = 3
C.VALUE_SCALE = 0.8    -- global payout scale (break-even around x1.25 on a level-1 Classique)
C.DANGER_FULL = 23     -- seconds at which the danger effects are at full strength
C.BLAST_RADIUS = 14

-- Durability = the x a microwave always survives. Grows with the floor AND the level (30 steps).
function C.Durability(floor: number, level: number): number
	local step = (floor - 1) * C.MAX_LEVEL + level
	return 1.35 * 1.09 ^ (step - 1)
end

function C.ValueAt(t: number): number
	local c = C.CURVE
	if t <= 0 then return 1 end
	for k = 2, #c do
		local a, b = c[k - 1], c[k]
		if t < b[1] then
			local u = (t - a[1]) / (b[1] - a[1])
			return math.exp(math.log(a[2]) + (math.log(b[2]) - math.log(a[2])) * u)
		end
	end
	local last = c[#c]
	return last[2] * C.CURVE_TAIL ^ (t - last[1])
end
function C.TimeFor(x: number): number
	local c = C.CURVE
	if x <= 1 then return 0 end
	for k = 2, #c do
		local a, b = c[k - 1], c[k]
		if x < b[2] then
			local u = (math.log(x) - math.log(a[2])) / (math.log(b[2]) - math.log(a[2]))
			return a[1] + (b[1] - a[1]) * u
		end
	end
	local last = c[#c]
	return last[1] + math.log(x / last[2]) / math.log(C.CURVE_TAIL)
end
function C.StageAt(t: number): number
	local s = 1
	for k = 2, #C.CURVE do if t >= C.CURVE[k][1] then s = k end end
	return s
end
-- server only: secret blast time for one cook (boost = Surtension globale later)
function C.RollCrash(floor: number, level: number, rng: Random, boost: number?): number
	local u = math.max(rng:NextNumber(), 1e-6)
	local x = C.Durability(floor, level) * (boost or 1) * u ^ (-1 / C.CRASH_SHAPE)
	return math.min(C.TimeFor(x), C.MAX_COOK)
end
-- what you get when you STOP at x
function C.CookValue(price: number, floor: number, level: number, x: number, clutch: boolean?): number
	return math.max(1, math.floor(price * C.VALUE_SCALE * C.CookMult(floor, level) * x * (clutch and C.CLUTCH_MULT or 1)))
end
-- ------------------------------------------------------------ Méga Micro-ondes: multiplayer crash round (PROTOTYPE)
-- Everyone puts an item in, one multiplier for the whole server, each player pulls out (STOP) when they want.
-- The last one out before the blast is the King of the Mega (x2). One round every 10 minutes.
C.MEGA = {
	PAUSE = 600,         -- seconds between two rounds (10 min)
	FIRST_IN_STUDIO = 60, -- Studio only: first round 60 s after start, to test without waiting
	WARN = 10,           -- warning before it opens
	OPEN = 25,           -- seconds to put an item in
	END = 7,             -- results shown after the blast
	DURABILITY = 1.8,    -- the x it always survives (median blast around x4)
	MULT = 2,            -- payout multiplier of the mega microwave
	KING_BONUS = 1,      -- the King of the Mega gets +100 % of their value
	MIN_FOR_KING = 2,    -- players needed in the round for the King bonus
	KNOCK_RADIUS = 30,
}
function C.MegaValue(price: number, x: number): number
	return math.max(1, math.floor(price * C.VALUE_SCALE * C.MEGA.MULT * x))
end
function C.MegaRollCrash(rng: Random): number
	local u = math.max(rng:NextNumber(), 1e-6)
	return math.min(C.TimeFor(C.MEGA.DURABILITY * u ^ (-1 / C.CRASH_SHAPE)), C.MAX_COOK)
end

-- "12.50" -> "12,5", "80.0" -> "80": French decimal comma, no useless trailing zeros
local function decimals(s: string): string
	s = s:gsub("%.", ",")
	if s:find(",") then s = s:gsub("0+$", ""):gsub(",$", "") end
	return s
end

-- $/s with decimals while small: "$0,72", "$12,5", "$80", then like Format
function C.FormatRate(r: number): string
	if r < 10 then return "$" .. decimals(string.format("%.2f", r)) end
	if r < 100 then return "$" .. decimals(string.format("%.1f", r)) end
	return C.Format(r)
end

function C.FormatX(x: number): string
	if x >= 100 then return "x" .. math.floor(x) end
	return "x" .. decimals(string.format(x >= 10 and "%.1f" or "%.2f", x))
end

function C.UpgradeCost(floor: number, level: number): number? -- cost to go from `level` to `level + 1`
	local k = C.UPGRADE_COST[level]
	if not k then return nil end
	return math.floor(C.FLOORS[floor].Hire * k / 10 + 0.5) * 10
end

-- $/s of a hired worker on `floor` whose microwave is at `level`
function C.WorkerRate(floor: number, level: number): number
	return C.FLOORS[floor].Rate * C.LEVEL_MULT[level]
end

-- multiplier applied to what the player cooks on that station (used by CookService later)
function C.CookMult(floor: number, level: number): number
	return C.FLOORS[floor].Mult * C.LEVEL_MULT[level]
end

function C.Format(n: number): string
	n = math.floor(n)
	for _, u in { { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } } do
		if n >= u[1] then
			local v = n / u[1]
			return "$" .. (v >= 100 and string.format("%d", v) or (string.format("%.1f", v):gsub("%.0$", ""))) .. u[2]
		end
	end
	return "$" .. n
end

-- the throw into the microwave (LancerClient): the cook starts this many seconds after "Cuisiner"
C.THROW_TIME = 1.2

-- ------------------------------------------------------------ Robux shop (ids = Creator Hub > Monetization)
C.SHOP = {
	-- cash packs, same order as the shop (Pack1..Pack5)
	Packs = {
		{ Id = 3737870396, Amount = 5000 }, { Id = 3737870432, Amount = 50000 }, { Id = 3737870453, Amount = 500000 },
		{ Id = 3737870527, Amount = 5000000 }, { Id = 3740148979, Amount = 50000000 },
	},
	-- permanent x2 levels: each purchase doubles all earnings (x2 .. x1024), the price goes up every level
	CashLevels = {
		{ Id = 3740149034, Robux = 4 }, { Id = 3740149041, Robux = 9 }, { Id = 3740149049, Robux = 19 }, { Id = 3740149054, Robux = 35 },
		{ Id = 3740149063, Robux = 59 }, { Id = 3740149073, Robux = 99 }, { Id = 3740149079, Robux = 149 }, { Id = 3740149090, Robux = 249 },
		{ Id = 3740149103, Robux = 399 }, { Id = 3740149111, Robux = 699 },
	},
	-- x2 money potions: the time stacks and is saved
	Potions = {
		{ Id = 3740149122, Minutes = 5 }, { Id = 3740149128, Minutes = 10 }, { Id = 3740149134, Minutes = 30 },
		{ Id = 3740149143, Minutes = 60 }, { Id = 3740149150, Minutes = 1440 },
	},
	-- Surtension generale: x3 odds of rare mutations for the WHOLE server
	Surge = { Id = 3737890721, Seconds = 600 },
	SurgeBoost = 3 ^ (1 / C.CRASH_SHAPE),
	-- game passes
	Passes = { DoubleCash = 2108798003, Lucky = 2110480211, Scanner = 2099900552 },
	LuckyDurability = 1.5, -- Lucky pass: the blast comes later
}
function C.CashLevelMult(level: number?): number return 2 ^ (level or 0) end

return C
