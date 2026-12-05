-- TirageConfig: assets and timings of the item machine reveal (MachineClient > Ecran / Monde / Mythique).
-- Textures are WHITE masks with alpha (made by scratchpad/vfx/make_vfx.py, kept in the repo under assets/vfx):
-- every effect tints them (ImageColor3, ParticleEmitter.Color, Beam.Color). An empty id falls back below.
-- Sounds: { id, volume, speed }. Swap any id here, nothing else needs to change.
local T = {}

T.Textures = {
	-- public textures of the VFX pack in Workspace (this experience can load them), used by the Mythique show
	glow = "rbxassetid://1075864321", etoile = "rbxassetid://10598374841", anneau = "rbxassetid://6862984716",
	faisceau = "rbxassetid://12130244331", eclair_beam = "rbxassetid://12781800668",
	onde = "", soleil = "", rayons = "", entaille = "", trainee = "",
	eclair_a = "", eclair_b = "", eclair_c = "", vitesse = "", fissure = "",
	orbe = "", vignette = "", point = "",
	confetti = "rbxassetid://126876638905529", -- uploaded to the group on 2026-12-04
}

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local KIT_SUNBURST = "rbxassetid://130563114903838" -- Stud UI sunburst
T.Fallback = {
	glow = SPARKLE, etoile = SPARKLE, point = SPARKLE, confetti = SPARKLE, orbe = SPARKLE,
	soleil = KIT_SUNBURST, rayons = KIT_SUNBURST,
}

function T.Tex(name: string): string
	local id = T.Textures[name]
	if id and id ~= "" then return id end
	return T.Fallback[name] or ""
end

T.Sons = {
	Ouvrir = { "rbxassetid://109359226723492", 0.6, 0.85 }, -- soft pop as the reveal opens (no microwave door)
	Bip = { "rbxassetid://6895079853", 0.35, 1.3 }, -- light tick each second (no microwave beep)
	Tic = { "rbxassetid://103866342467024", 0.3, 1.5 }, -- reel tick (Stud UI click)
	Ding = { "rbxassetid://9126073001", 0.8, 1.25 }, -- sparkle chime when the item is revealed (no microwave ding)
	Commun = { "rbxassetid://109359226723492", 0.5, 1.15 }, -- pop
	Rare = { "rbxassetid://9126073001", 0.7, 1 }, -- sparkle bell (Pro Sound Effects)
	Epique = { "rbxassetid://9126072697", 0.85, 0.9 }, -- long sparkle bell (Pro Sound Effects)
	Impact = { "rbxassetid://1843023670", 0.9, 1 }, -- Rumble Slam (APM)
	GrosImpact = { "rbxassetid://1843025542", 1, 1 }, -- Deep Impact (APM)
	Fanfare = { "rbxassetid://9047100306", 0.6, 1 }, -- brass sting (APM)
	Charge = { "rbxassetid://86487440907995", 0.8, 1 }, -- energy charge
	Mythique = { "rbxassetid://119977062667102", 1, 1 }, -- cinematic boom
	Choeur = { "rbxassetid://121538758381608", 0.8, 1 }, -- choir
	Eclair = { "rbxassetid://138132512434499", 0.6, 1 }, -- lightning impact
	Whoosh = { "rbxassetid://127438224839678", 0.6, 1 }, -- cartoon whoosh
	Foule = { "rbxassetid://105154404054447", 0.6, 1 }, -- crowd cheering
	Achat = { "rbxassetid://1319346243", 0.55, 1 }, -- reward (Stud UI)
	-- set pieces (MachineClient.Spectacle), free Creator Store sounds checked on 2026-12-05
	Rugissement = { "rbxassetid://109312518223078", 1, 1 }, -- dragon roar
	Rugissement2 = { "rbxassetid://122225901664901", 0.9, 1 }, -- 2nd dragon roar (Mythique)
	Grondement = { "rbxassetid://9113980319", 0.8, 0.8 }, -- creature growl layer (Pro Sound Effects)
	Souffle = { "rbxassetid://111384109778455", 0.9, 1 }, -- dragon fire breath
	Terrier = { "rbxassetid://77833732541920", 1, 1 }, -- burrowing rumble before the dragon comes out
	Rochers = { "rbxassetid://9118690959", 1, 1 }, -- rocks thrown out of the floor (Pro Sound Effects)
	Meteore = { "rbxassetid://73497918690760", 1, 1 }, -- meteor impact (Épique)
	Cristal = { "rbxassetid://134429275459040", 0.7, 1.1 }, -- crystals shattering (Rare)
}

-- seconds of the microwave spin by best rarity of the pull, and how long before its end the light "tells" the rarity
T.Spin = { 1.35, 1.45, 2.05, 2.45, 2.85 }
T.Tell = { 0, 0, 0.7, 1.05, 1.45 }

-- light inside the microwave while it spins, then by rarity once it tells
T.Lumiere = Color3.fromRGB(255, 214, 140)
T.Glow = {
	Color3.fromRGB(235, 240, 255), Color3.fromRGB(90, 175, 255), Color3.fromRGB(190, 110, 255),
	Color3.fromRGB(255, 200, 50), Color3.fromRGB(255, 70, 170),
}

T.Rainbow = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 70, 170)),
	ColorSequenceKeypoint.new(0.2, Color3.fromRGB(255, 160, 60)),
	ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 240, 80)),
	ColorSequenceKeypoint.new(0.6, Color3.fromRGB(80, 255, 170)),
	ColorSequenceKeypoint.new(0.8, Color3.fromRGB(80, 170, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 70, 170)),
})

return T
