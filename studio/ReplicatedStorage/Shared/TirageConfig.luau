-- TirageConfig: assets and timings of the item machine reveal (MachineClient > Ecran / Monde / Mythique).
-- Textures are WHITE masks with alpha (made by scratchpad/vfx/make_vfx.py, kept in the repo under assets/vfx):
-- every effect tints them (ImageColor3, ParticleEmitter.Color, Beam.Color). An empty id falls back below.
-- Sounds: { id, volume, speed }. Swap any id here, nothing else needs to change.
local T = {}

T.Textures = {
	glow = "", etoile = "", anneau = "", onde = "", soleil = "", rayons = "", entaille = "", trainee = "",
	faisceau = "", eclair_a = "", eclair_b = "", eclair_c = "", eclair_beam = "", vitesse = "", fissure = "",
	orbe = "", vignette = "", confetti = "", point = "",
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
	Ouvrir = { "rbxassetid://3690790613", 0.7, 1 }, -- microwave door shut
	Bip = { "rbxassetid://3690600068", 0.35, 1 }, -- countdown beep
	Tic = { "rbxassetid://103866342467024", 0.3, 1.5 }, -- reel tick (Stud UI click)
	Ding = { "rbxassetid://106123953900389", 0.9, 1 }, -- microwave done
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
