# Microwave Anything! — jeu Roblox

Contexte complet du projet, repris des premières conversations avec Claude (sessions cloud).
À lire en entier avant de travailler sur le dépôt.

## Qui et comment

- Projet de Lucas (GitHub `Hlulucas`), développé avec un coéquipier.
- **Toujours répondre en français et tutoyer.**
- Lucas ne peut pas laisser son PC allumé en permanence : tout le travail doit être commité et poussé sur GitHub (`Hlulucas/robloxgame`).
- Le travail récent est sur la branche **`main-412c9f`** (la branche `main` est restée à l'ancien commit `c8f0dff`). Faire `git checkout main-412c9f` avant de commencer, ou fusionner cette branche dans `main` si Lucas le demande.

## État au 1er décembre 2026 (Roblox Studio)

Le jeu se construit directement dans la place Studio « Faites chauffer n'importe quoi au micro-ondes ! » (placeId `112838916897101`, groupe `230414465`). **Le code vit dans la place** (pas encore de Rojo) : ce qui suit dit où trouver chaque chose.

**Map (fidèle à `map-serveur.html`, style voxel)** — `Workspace.MicrowaveIsland`
- Île ronde en blocs de 12 studs (herbe en damier, falaise de terre), plage, lagon turquoise, 3 îlots, océan jusqu'à ±2400. **Murs invisibles** qui suivent le contour de l'herbe : plage, palmiers et îlots sont inaccessibles (testé).
- Place centrale : Méga Micro-ondes (piédestal néon, canard géant), spawn, arche « MICROWAVE ANYTHING ! », boutique (vendeur, 5 présentoirs), kiosque Commande du jour, **4 classements** (Argent gagné, Robux dépensés, Rebirths, Record multiplicateur — encore vides).
- 8 bases (`05_Bases/Base1..8`) : couleur d'accent, panneau, pad « Réclamer », contour fantôme du RDC, `TowerAnchor`.
- **Texture** : tous les blocs = Plastic + MaterialVariant `Universal` (la texture stud de Lucas), y compris les modèles Blender.

**Modèles 3D (Blender → voxels → blocs Studio)** — dossier `blender/` de ce dépôt
- `voxel_props.py` (palmiers, parasols, transats, tour de sauveteur, bateau, bouée, château de sable, rochers, arbres, buissons, objets à cuire) et `tower_props.py` (mobilier des étages + chapeaux des PNJ) : modèles lisses → voxelisés → fusionnés en boîtes, exportés en JSON (`*.json`), reconstruits en Parts dans Studio puis fusionnés en CSG (≈2 000 pièces pour toute la map).
- Lancer : `"C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" --background --python blender/voxel_props.py` avec `MWA_OUT` = dossier de sortie (le serveur MCP Blender ne trouve pas `blender.exe`).
- Dans Studio : données dans `ServerStorage.VoxelLibraryData` / `TowerPropsData`, modèles dans `ServerStorage.VoxelProps`, constructeurs `ServerStorage.MapBuilder` et `ServerStorage.TowerBuilder` (étages modèles dans `ServerStorage.TowerFloors`, rig PNJ `ServerStorage.PNJ_Base`).

**Gameplay codé (testé en jeu)**
- `ServerScriptService.Main` démarre `Services/` : **DataService** (DataStore à verrou de session, sauvegarde auto, BindToClose ; ProfileStore n'a pas pu être installé car `raw.githubusercontent.com` n'est pas dans la liste blanche HTTP de l'Assistant Studio — même API, on pourra basculer), **PlotService** (une base par joueur à l'arrivée), **TowerService** (micro-ondes unique, étages vitrines, ascenseur, revenus), **CookService** (cuisson à risque), **ShopService** (boutique de la place), **MegaService** (manche du Méga).
- **Boucle de jeu** : on achète les objets à la boutique (stock par joueur, restock toutes les 5 min sur une horloge UTC commune, raretés Commun → Mythique, la zone d'un étage se débloque quand on le construit) → on les cuit dans **l'unique micro-ondes du RDC** (E cuisiner, R changer d'objet parmi tout ce qu'on possède, F améliorer / évoluer) → STOP : l'objet cuit va dans **la vitrine de l'étage de sa zone** (étagère murale 6 places + socles : 9 places au RDC, 10 aux étages ; rapporte sa valeur toutes les 30 s ; vitrine pleine = le moins bon est vendu, ou le nouveau s'il est moins bon). Nouveaux joueurs : 3 fourchettes offertes.
- **Micro-ondes** : Nv.1 → Nv.5 dans une gamme, puis il **évolue** dans la gamme suivante (Classique → Acier givré → Or fusion → Plasma → Nucléaire → Quantique) et change de modèle. **Construire l'étage k demande la gamme k.** Les étages ne contiennent plus aucun four, seulement la vitrine.
- **Manche du Méga Micro-ondes** (`Services/MegaService`, réglages `TowerConfig.MEGA`) : **toutes les 10 min** (60 s après le lancement en Studio pour tester), le Méga s'ouvre 25 s, chacun y met son meilleur objet, un seul multiplicateur pour tout le serveur, chacun retire avec STOP ; BOUM = objets perdus + projection ; le dernier sorti avant le BOUM est **Roi du Méga** (+100 %, à partir de 2 joueurs). Tableau en direct au-dessus du Méga. Sert à tester le concept v2 (doc « Concept v2 (pour le call) »).
- Les 30 objets sont des modèles Blender voxel (`blender/items_props.py`) rangés dans `ReplicatedStorage.Shared.Objets` (icônes 3D de la boutique + étagères). Fenêtre Boutique : `StarterGui.MenuBoutique` (kit Stud UI) + son `Controleur`.
- Config partagée : `ReplicatedStorage.Shared.TowerConfig` (+ `Remotes`). Client : `StarterPlayerScripts.HudClient` (argent, revenu, notifications) et `CookClient` (interface de cuisson Stud UI : x en direct, valeur, mutation, STOP).
- En Studio uniquement, le joueur démarre avec 10 milliards pour tout tester (`DEV_CASH_IN_STUDIO`).
- L'ancien gameplay (arène voxel, vendeur, vitrine…) est **désactivé et rangé** dans `ServerStorage.AncienneMap` (rien n'est supprimé). **Ne pas publier** tant que la boutique / les objets cuits ne sont pas refaits.

**Décisions de Lucas (1er décembre)**
- **Fin du côté « tycoon »** (après discussion avec MAZE) : **la tour sert uniquement à exposer les objets cuits**, **un seul micro-ondes au RDC** pour l'instant (peut-être plus tard), **plus de PNJ ni d'embauche**.
- **Le micro-ondes s'améliore** : 4 améliorations par gamme (Nv.1 → Nv.5 : gains ×1 → ×4,5, il explose plus tard), puis évolution vers une gamme plus forte.
- **Chaque zone débloque ses propres objets**, sur le thème de la zone (5 objets par étage dans `TowerConfig`, ex. Chambre froide : glaçon géant, poisson surgelé, bâtonnet glacé, pingouin en peluche, boule de neige).
- **Manche du Méga Micro-ondes espacée** : une toutes les 10 minutes.
- Les **VFX** sont gardés pour la fin : Lucas fournira une ressource.

## État au 2 décembre 2026 : machine à objets et tirage

La place a beaucoup avancé directement dans Studio (hors de ce dépôt) : la boutique de la place est remplacée par **une machine à objets dans chaque base** (`Services/MachineService`), et il y a maintenant des quêtes, des rebirths, un inventaire en main avec une hotbar, un pack de départ en Robux, des classements, et beaucoup de menus Stud UI (`MenuGauche`, `MenuIndex`, `MenuVitrine`, `MenuQuetes`, `MenuRebirth`, `MenuRobux`…). La place est la référence : la lire avant de coder.

**Tirage d'objets (demande de Lucas du 2 décembre)** : une révélation à l'écran de plus en plus spectaculaire avec la rareté, et pour un Mythique, l'avatar du joueur en géant au centre de la map. Les scripts sont copiés dans `studio/` (instantané, la place reste la référence).
- **Machine** (`MachineService`) : E sur le bouton au sol, **clic sur le cube**, ou le bouton **ENCORE** de l'écran (`Remotes.MachineEncore`, à moins de `MACHINE.EncoreRange` = 45 studs de sa machine). Le serveur tire, garde l'objet et envoie `MachineRoll(machine, keys, pool, userId, { New, Best, Pity })`.
- **Garantie** : un Légendaire ou mieux au moins une fois tous les 40 objets (`MACHINE.Pity`, `Data.Pity`, attribut joueur `Garantie`). `Data.Seen` retient les objets déjà tirés (badge « NOUVEAU ! »). Les **chances** (`C.MachineOdds()`) sont toujours affichées sur l'écran du tirage.
- **Durées** : `MACHINE.Reveal = { 2.9, 3.1, 4.5, 6.0, 9.4 }` secondes selon la meilleure rareté (délai serveur + moment où l'inventaire se met à jour). Le client suit `TirageConfig.Spin` / `Tell`.
- **Écran du tirage** (`StarterPlayerScripts.MachineClient` > `Ecran`) : un micro-ondes Stud UI monte, des silhouettes noires tournent sur le plateau, le compte à rebours bipe ; à partir d'Épique la lumière **trahit la rareté** (couleur, scintillement, tremblement, étincelles, éclairs). DING, la porte s'ouvre :
  - Commun / Rare : pop, étincelles, onde ;
  - Épique : flash blanc, rayons violets, onde de choc, confettis, caméra qui tremble, « ÉPIQUE ! » ;
  - Légendaire : images d'impact noir / blanc / or, entailles, rayons dorés, titre lettre par lettre, fanfare, pluie d'étoiles ;
  - Mythique : écran noir, le micro-ondes est aspiré dans un orbe qui se charge (éclairs, particules aspirées), implosion, explosion, images d'impact inversées, écran fissuré, rayons et titre arc-en-ciel, puis cinématique.
  - Une touche passe l'animation (pas le Mythique). Les cartes s'affichent avec rareté, nom, valeur et « NOUVEAU ! », puis ENCORE (prix ou tirages gratuits) / OK. Fermeture automatique après 8 s (14 s pour Légendaire et plus).
- **Mythique** (`Services/MythiqueService` + `MachineClient.Mythique`) : 7,8 s après le tirage (`MACHINE.MythicDelay`), l'avatar du joueur (`CreateHumanoidModelFromUserId`, ×7,5, environ 43 studs) apparaît sur un disque lumineux au-dessus de la fontaine, tourné vers sa base, avec l'objet qui tourne au-dessus de sa tête. Il fait l'emote cheer puis danse pendant 16 s (`MythicDuration`). Tous les joueurs voient l'éclair tombé du ciel, les ondes au sol, le pilier de lumière, les étoiles, les confettis, la plaque arc-en-ciel, la bannière et le message dans le chat. Le joueur qui a tiré a droit à une **cinématique** caméra avec bandes noires. Un seul géant à la fois (file de 3).
- Les autres joueurs près d'une machine voient la révélation 3D au-dessus du cube, avec un pilier de lumière pour Légendaire et plus.
- **Assets** : `ReplicatedStorage.Shared.TirageConfig`. Textures VFX = masques blancs faits en Python (`tools/vfx/make_vfx.py` → `assets/vfx/*.png`), **pas encore envoyées sur Roblox** : Studio refuse tant que le dossier d'envoi n'est pas autorisé (Assistant → Settings → MCP Permissions). En attendant, `T.Tex()` utilise des textures intégrées (étincelles Roblox, soleil Stud UI), et les éclairs, anneaux, fissures et vitesse restent invisibles. Une fois les ids obtenus, il suffit de remplir `T.Textures`.
- **Sons** : ForgeGUI refuse la génération de sons avec l'abonnement actuel (`paid_generation_required`). Ce sont donc des sons gratuits de la bibliothèque Roblox (APM, Pro Sound Effects et quelques uploads publics), choisis sur leur description, à écouter et changer dans `T.Sons`.
- **Testé en jeu dans Studio** : tirage réel (Commun), Épique, Légendaire à 2 objets, Mythique complet (écran, géant, cinématique, retour à la normale), sans erreur dans la console.

**Pièges Studio MCP vus ce jour-là**
- `execute_luau` charge **sa propre copie** des ModuleScripts : appeler `PlotService.Assign` depuis l'outil ne change pas l'état du vrai jeu. Pour tester, passer par les RemoteEvents (ils sont partagés).
- `execute_luau` remet `CameraType` sur Custom après chaque appel.
- Streaming activé : un modèle créé puis envoyé tout de suite dans un RemoteEvent arrive à `nil` chez le client. Attendre un peu côté serveur, et faire attendre le modèle côté client.
- Un personnage hors du workspace n'a pas ses articulations calculées : sa boîte englobante est fausse. Le mesurer dans le workspace.

## État au 4 décembre 2026 : liste de refonte de Lucas

La plupart des points étaient déjà faits dans la place (par une autre session ou MAZE). Contrôle point par point, en jeu :
- **Déjà en place** : machine grise de 12 × 3 × 3,5 (texture Universal), micro-ondes dans les bases, objets qui flottent 1 à 1,4 stud au-dessus des plots, icône $ du stand de vente, Mythique = seulement la tête du joueur qui tourne avec l'objet, sons de micro-ondes remplacés, `+$/s` en bas à gauche, contour des icônes (`Shared.ContourObjet`), polices Stud UI partout, panneau « TA BASE RAPPORTE » (`QuitterClient`), bouton doré masqué après la récompense de groupe (lu dans le code, pas testé).
- **Corrigé le 4 décembre** :
  - **VFX invisibles** : les 20 textures de `Shared.FxKit` appartiennent au compte `xdyzzerde` et le jeu (groupe 230414465) n'a pas le droit de les charger. `FxKit` utilise maintenant des textures publiques du paquet VFX posé dans le Workspace. Si `xdyzzerde` partage l'accès avec l'expérience : `USE_ORIGINALS = true` en haut du module.
  - Intensité des effets réglée (`GAIN`, couches passées derrière l'objet quand la caméra est proche) ; les panneaux d'amélioration sont cachés pendant la cinématique du tirage.
  - **Gains hors-ligne** : ils n'étaient pas payés. Maintenant `Data.LastSeen` + `TowerService.payOffline`, au taux affiché en quittant, plafond 8 h (`C.OFFLINE`).
  - **Petits revenus à $0** : l'arrondi par seconde mangeait les centimes (un objet à $0,70/s rapportait $0). `DataService.AddCash` les reporte.
  - Menu de gauche bloqué à 30 % au lancement (`MenusClient`, fonction `fit`).
  - Starter Pack : argent + Couverts jumeaux, 49 Robux, plus de tirages gratuits.
  - Faces superposées : murets des bases, pieds des classements, barreaux de l'arène, panneaux du micro-ondes (`TowerBuilder.microwave`). Étiquettes des objets remontées.
- **Tester les effets** : panneau Admin (F2 ou la tuile Admin), onglet **VFX** : un bouton par rareté fait un vrai tirage gratuit avec son animation complète (`MachineService.TestPull`), plus « TÊTE GÉANTE AU CENTRE » et « EXPLOSION MICRO-ONDES ». Un nouveau tirage est refusé tant que le spectacle d'un Légendaire ou d'un Mythique n'est pas fini.
- **VFX sur mesure (ForgeGUI)**, envoyés au nom du groupe, images et script de nettoyage dans `assets/vfx/forgegui/` :
  - une signature par rareté dans `FxKit.Burst` : Épique = anneau d'éclairs violets, Légendaire = soleil doré, Mythique = flammes rose / violet / cyan. Les couches blanches sont baissées pour laisser voir ces couleurs (`COLOURED`, `Raw`) ;
  - `Cinematique` : la caméra recule d'un coup à partir d'Épique, le flash est plus court, la colonne de lumière passe derrière le joueur qui porte l'objet ;
  - `Mythique` : couronne de flammes derrière la tête géante, cercle de runes au sol, confettis de cinq couleurs. La tête arrive après le spectacle (`TowerConfig.MACHINE.MythicDelay` = 14,6 s) ;
  - `FxKit` précharge ses textures au lancement, sinon le premier effet d'un joueur est invisible.
- **Objets 3D Tripo (8 modèles, environ 200 crédits)** : les « objets collés » (deux objets posés l'un sur l'autre) les plus rares ont un vrai modèle : Trône cosmique `6-5`, Marteau de Thor `6-4`, Canette rebondissante `2-5`, Fourchette aimantée `4-5`, Couverts jumeaux `1-5`, Porte-bonheur `3-4`, Cuisine folle `5-4`, Robot grille-pain `5-2`.
  - Méthode (dossier `assets/tripo/`) : Tripo texte → 3D (HD v3.1, texture 2K, environ 25 crédits) → `voxeliser.py` (cubes, une pièce par couleur, retouches dans `recettes.sh`) → envoi du GLB sur Roblox au nom du groupe → `installer.luau` dans Studio (Plastic + texture stud `Universal`, face vers -Z, pivot au centre).
  - Les anciens objets sont dans `ServerStorage.AnciensObjets_Collages`.
- **Objets 3D Blender (les 22 autres, 5 décembre)** : tous les objets restants sont refaits en cubes avec la texture stud, pour aller avec ceux de Tripo. Les 30 objets ont maintenant le même style.
  - Dossier `blender/objets_stud/` : `objets_stud.py` (formes simples, 1 unité = 1 cube, face vers -Y ; `blender --background --python objets_stud.py -- <dossier> [clés]`), puis `assembler.py` (planche de contrôle et GLB), envoi au nom du groupe, puis `installer_blender.luau` dans Studio.
  - La couleur `ffe14b` devient du Neon (Lanterne, métal chaud de l'Enclume). Les anciens objets sont dans `ServerStorage.AnciensObjets_Metal`.
- **Map du lobby refaite (5 décembre)** : 17 modèles Blender en cubes stud (`blender/decor_map/`), placés dans `Workspace.MicrowaveIsland`.
  - `10_DecorIle` : nouveaux arbres (dont cerisiers et arbres à pop-corn), palmiers, lampadaires, arches, guirlandes, champignons, fleurs, herbe. `04_PlaceEtChemins.MosaiqueSoleil` : sol de la place.
  - `13_Flottants` : micro-ondes géant au-dessus de la fontaine, îles flottantes avec un objet rare géant, montgolfières, nuages. Attributs `Amp`, `Vit`, `Tour`, `Orbite` lus par `AmbianceClient` (copie dans `studio/`), qui fait aussi tourner les objets rares autour du micro-ondes et le fait monter pendant un spectacle Mythique.
  - Particules légères : étiquette `VfxAmbiance`, coupées à plus de 130 studs. Modèles de base dans `ServerStorage.DecorStud`.
  - Mesuré dans Studio depuis une base : 537 000 triangles et 1 021 dessins, contre 648 000 et 1 147 avec l'ancien décor (archivé dans `ServerStorage.AncienDecorMap`). Anciens réglages de lumière : attribut `AncienneLumiere` de `Lighting`.
- **Envoyer une image sur Roblox** : `open_cloud_invoke` POST `/assets/v1/assets`, créateur `groupId` 230414465, fichier dans le dossier autorisé dans Studio (Assistant > MCP Permissions), puis lire l'opération pour avoir l'identifiant.
- **ForgeGUI, leçons** : appeler `generation_image` sans `run_id` ni `game_style`. `type: mixed` donne un fond transparent avec un liseré vert (à nettoyer avec `clean_forgegui.py`). Pour un dessin blanc lumineux : `type: icon_gfx` sur fond noir, puis la luminosité devient la transparence.
- **À savoir** : le paquet VFX du Workspace (239 pièces, 300 émetteurs actifs, sous l'île) tourne en permanence. À ranger dans `ServerStorage` si Lucas est d'accord.
- Le dossier `studio/` date du 2 décembre, sauf `MachineClient`, `Cinematique`, `Spectacle`, `Mythique`, `Wow`, `TirageConfig`, `TutorielService`, `TutorielClient`, `DataService`, `AdminService`, `AdminClient` et `Main` (copiés le 5 décembre). `MythiqueService` et `Ecran` ont changé depuis dans la place, et `FxKit` n'y est pas. La place Studio fait référence.

## État au 5 décembre 2026 : tirages « WOW »

Demande de Lucas : les animations de tirage manquaient d'un effet « WOW » qui fait rester les gens. Refaites avec la méthode du skill `roblox-vfx-animation` (montée en tension, impact, retombée). La durée totale de chaque tirage ne change pas : la charge est prise sur la rotation, donc `MACHINE.Reveal`, `MythicDelay` et les délais de `MachineService` restent les mêmes.
- **Nouveau module `MachineClient.Wow`** (client), au-dessus de `FxKit` :
  - `Wow.Charge` : avant le POP, l'énergie est aspirée dans l'objet. Durée selon la rareté (`CHARGE = { 0.25, 0.35, 0.9, 1.4, 2 }` dans `MachineClient`). À partir d'Épique : anneaux qui se referment, orbe néon qui gonfle dans une coque ForceField. À partir de Légendaire : éclairs autour, arcs jusqu'au sol, fissures qui s'allument, poussière qui monte.
  - `Wow.Impact` : flash en étoile (fini en 0,15 s), étoiles projetées. À partir d'Épique : poussière au sol et fissures brûlantes. À partir de Légendaire : fontaine de pièces. Mythique : éclairs tombés du ciel.
  - `Wow.Strike` (éclair en segments néon, paramètre `scale`), `Wow.Coins`, `Wow.CoinRain`, `Wow.Hitstop` (les particules se figent quelques centièmes au moment du coup).
  - `Wow.Screen` (seulement pour mon tirage) : vignette, lignes de vitesse manga, monde assombri pendant la charge, puis images d'impact noir / blanc, flou et lignes colorées au coup.
- **`Cinematique`** : tremblement de caméra par bruit (rotation seulement), la caméra s'élargit pendant la charge puis revient d'un coup au POP (`fovPunch`), le bandeau bat de plus en plus vite et penche au coup. RareShow : pièces et éclairs au décollage, cratère, pluie de pièces (Légendaire) ou éclairs (Mythique), pièces ou éclairs à chaque fois que le joueur lève l'objet.
- **`Mythique`** (tête géante au centre) : impact géant, pluie de pièces, couronne de 6 éclairs autour de la plateforme, puis un éclair toutes les 2 à 3 s pendant le spectacle (éclairs ×3 pour se voir de loin).
- **Textures** : 9 textures dessinées dans Blender par script (`assets/vfx/wow/job.py`, à lancer avec `blender_job.py` du skill), envoyées au nom du groupe. Identifiants dans `assets/vfx/wow/ids.txt`. Piège : dans ces scripts, un champ à 0 donne une transparence de 50 % (`tex_edge(0)` = 0,5) ; il faut un champ négatif hors des formes.
- **Tester** : panneau Admin, onglet VFX, un bouton par rareté. Testé en jeu dans Studio pour les 5 raretés et le spectacle central ; après chaque tirage, plus aucun objet `Wow*`, caméra et FOV revenus à la normale.
- **Vérifier une animation image par image** : `video_capture` de Studio MCP (mp4), puis `tools/vfx/video_frames.py` dans Blender (`blender -b --factory-startup --python tools/vfx/video_frames.py -- video.mp4 dossier premiere derniere pas colonnes`) donne les images et une planche. Studio en arrière-plan tourne à 15 images/s.
- **Pièges** : une image tout juste envoyée peut rester illisible plusieurs minutes (« Asset content representation is being generated »). La commande admin du spectacle central attend l'identifiant du joueur : `Admin:FireServer("mythique", userId)`.

## État au 5 décembre 2026 (suite) : dragons, météore, cristaux

Demande de Lucas : « toujours pas ce WOW… fais sortir des dragons du sol, invente des trucs de fou », et le panneau admin avait disparu.
- **Nouveau module `MachineClient.Spectacle`** (client, tout en blocs stud ancrés déplacés avec `BulkMoveTo`, rien à envoyer sur Roblox) :
  - **Rare** : `Spectacle.Crystals`, un anneau de cristaux de glace sort du sol autour de la machine l'un après l'autre, puis éclate en éclats de verre.
  - **Épique** : `Spectacle.Meteor`, une météorite en feu tombe du ciel sur l'objet pendant la charge et explose au POP ; la caméra se baisse et regarde en l'air (`Cinematique.Suspense`). `CHARGE` d'Épique passe à 1,3 s (prise sur la rotation, durée totale inchangée).
  - **Légendaire** : un dragon doré. **Mythique** : un dragon arc-en-ciel + un dragon de nuit en miroir, avec des éclairs. Le sol tremble et se fissure, le dragon sort avec des rochers, attrape l'objet, fait un tour en spirale autour de la machine, rugit et crache du feu en haut, plonge et s'écrase devant la machine ; l'objet rebondit hors du cratère, le joueur court le ramasser et le lève (suite de `Cinematique.RareShow`). Chemin Catmull-Rom avec vitesses par portion, mâchoire articulée, moustaches animées, pattes qui bougent.
  - `Spectacle.FreeSide` : le dragon et la caméra passent toujours du côté de la base **sans la tour**. Pendant le vol, les décors entre la caméra et le dragon (lampadaires, arbres…) deviennent transparents (`LocalTransparencyModifier`, remis après). Les décors ont `CanQuery` coupé par `AmbianceClient` : pas de raycast, un test sphère / segment sur les pièces à moins de 90 studs.
  - Les autres joueurs près de la machine voient aussi les cristaux, la météorite et les dragons (sans la caméra).
- **Sons** ajoutés dans `TirageConfig.Sons` : `Rugissement`, `Rugissement2`, `Grondement`, `Souffle`, `Terrier`, `Rochers`, `Meteore`, `Cristal`.
- **Durées serveur mesurées en jeu** (le dragon rallonge le spectacle) : Légendaire 16,4 s, Mythique 20,3 s jusqu'au retour de la caméra. `MachineService` : `SHOW = { [4] = 17, [5] = 20.5 }` (pas de nouveau tirage pendant ce temps). `TowerConfig.MACHINE.MythicDelay` = 20,1 s : la tête géante arrive 0,5 s après la fin du spectacle du joueur.
- **Panneau admin** : la tuile Admin avait été retirée. `AdminClient` ajoute un bouton rond **couronne** dans la barre du haut (copie du bouton Paramètres), en plus de F2. `AdminService.ADMINS` contient le compte de Lucas (478686713) : le groupe propriétaire appartient à un autre compte, donc sans cette liste personne n'est admin en serveur public. Ajouter MAZE ici si besoin.
- **Tester vite un dragon** (Client `execute_luau`) : `local Cine = require(player.PlayerScripts.MachineClient.Cinematique); local cine = Cine.New({ key }); cine.Begin(anchor, 1); task.wait(0.6); cine.RareShow(key, anchor.Position + Vector3.new(0, 1.6, 0)); cine.Finish()` avec `anchor` = `Machine.Affichage` de la base du joueur (`PlotId` = attribut `Base`).
- **Piège vidéo** : si la fenêtre Studio est réduite, `video_capture` et les captures sont grises ; la restaurer avant de filmer.

## État au 5 décembre 2026 (suite) : tutoriel des nouveaux joueurs

Demande de Lucas : « est-ce que t'as mis en place un tutoriel ? » (il n'y en avait pas), puis « Oui, fais-le ».
- **Qui le voit** : seulement un profil neuf. `DataService.load` met `Data.Tuto = 1` quand la sauvegarde est neuve (même test que les objets de départ). `0` = fini, passé, ou ancienne sauvegarde : un joueur qui a déjà une partie ne le voit jamais. L'étape est sauvegardée : un joueur qui part au milieu reprend là où il en était (une cuisson en cours est perdue, il revient à « prends un objet »).
- **Les 6 étapes** (`ServerScriptService.Services.TutorielService`, le serveur décide de tout) :
  1. **Prends un objet** : tenir un objet (attribut `EnMain`, clic dans la barre du bas ou touche 1).
  2. **Va au micro-ondes** : lancer une cuisson (E sur le micro-ondes).
  3. **Stop avant le boum** : cliquer STOP (ou E). Si l'objet explose : retour à l'étape 1/2 avec le message « BOUM ! RÉESSAIE » (ou « PLUS D'OBJETS » s'il n'en reste aucun, et on passe à la machine).
  4. **Ton objet rapporte** : le socle où l'objet cuit vient d'être posé est montré ; bouton SUIVANT. Si tous les socles sont pleins, l'objet va dans « Mes objets » et on passe à l'étape 5.
  5. **Tire à la machine** : le premier tirage est offert (+1 `FreeRolls`, une seule fois par joueur).
  6. **À toi de jouer** : ce qu'il reste à faire ; bouton « C'EST PARTI ! », notification « Tutoriel terminé ! ».
  - Bouton PASSER à toutes les étapes sauf la dernière (il faut cliquer deux fois, « SÛR ? »).
- **Ce que voit le joueur** (`StarterPlayerScripts.TutorielClient`) : une carte Stud UI sous la barre du haut (icône, 6 pastilles, consigne, aide), une épingle qui rebondit + un contour jaune (`Highlight`) + un rayon lumineux depuis ses pieds vers la cible 3D (micro-ondes, socle, machine), un halo + un curseur sur la case de la barre du bas (étape 1) et sur le bouton STOP (étape 3), une flèche au bord de l'écran quand la cible n'est pas visible. Tout se cache pendant les cinématiques de tirage (caméra `Scriptable`).
- **Échanges** : attributs joueur `Tuto` (1 à 6, nil = pas de tuto), `TutoMsg` (`boom`, `boomvide`, `reserve`, `encore`), `TutoCible` (position du socle, étape 4). RemoteEvent `Shared.Remotes.Tuto` (client → serveur) : `"suivant"` (étapes 4 et 6) et `"passer"`. `Main` lance `TutorielService.Start()` avant `DataService.Start()`.
- **Rejouer le tuto** : panneau admin (F2) → onglet JOUEUR → **REJOUER LE TUTO** (action `tuto` d'`AdminService`, garde la progression). Depuis un `execute_luau` Client : `Remotes.Admin:FireServer("tuto", userId)`.
- **Tester dans Studio** : Studio utilise le vrai DataStore de test (`MWA_Tour_STUDIO_v1`), donc la sauvegarde de Lucas est chargée et le tuto ne démarre pas tout seul : le relancer par le panneau admin. Testé de bout en bout (les 6 étapes, l'explosion, PASSER, SUIVANT ignoré aux mauvaises étapes, le tirage gratuit) ; le démarrage automatique d'un vrai nouveau joueur n'a pas pu être testé dans Studio.
- **Pièges rencontrés** :
  - `CookService` crée `CuissonEnCours` et lui donne sa valeur dans la même image : avec les signaux différés, `ChildAdded` arrive après, donc il faut aussi lire `Value` tout de suite (sinon l'étape 3 ne démarre pas à la première cuisson).
  - Les `BillboardGui` en `AlwaysOnTop` ne s'affichaient pas du tout (au moins dans les captures) : l'épingle est en `AlwaysOnTop = false`.
  - `AbsolutePosition` est compté sous la barre Roblox : retirer `gui.AbsolutePosition.Y` pour placer la carte sous le bouton « Base ».
  - La barre du bas est en `ZIndexBehavior.Sibling` : un curseur mis dans une case est caché par la case suivante, il est donc dessiné dans le gui du tuto et déplacé à chaque image.
  - `execute_luau` (MCP) remet le type de caméra qu'il a trouvé avant l'appel : si un tirage tourne pendant le test, la caméra peut rester bloquée en `Scriptable` (pas un bug du jeu).

## État au 6 décembre 2026 : micro-ondes, socles et machine refaits (style stud)

Demande de Lucas : « la table d'items elle est super moche… et les micro-ondes, c'est juste des changements de couleur ». « Table d'items » = la machine à objets **et** les socles (réponse « Les deux »).
- **Pipeline** (`blender/machines_stud/`, détails dans `brief.md`) : `machines.py` (Blender, cubes) → `assembler_machines.py` (fusion gloutonne, planches `planche_*.png`, 3 GLB, `installer.luau`) → Models du groupe : `machines_mo_a2` 78376448906486 (MO1-3), `machines_mo_b2` 83235403627838 (MO4-6), `machines_table` 113003615843029 (socle + machine). Rejouer : insérer les 3 Models dans ServerStorage (`ImportMO_A`, `ImportMO_B`, `ImportTable`), lancer `installer.luau` en Edit, supprimer les imports.
- **Modèles** : `ServerStorage.MachinesStud` = `MO1`..`MO6`, `Socle`, `Machine`. Repère : face en −Z, pivot au centre du sol.
- **Micro-ondes** (v2, 6 décembre) : une silhouette par palier — Diner 1955 (Classique), Glacier (Givré), Savant fou (Labo), Volcan (Cendres), Méca-Tank (Bunker), Portail cosmique (Quantique) — plus des décorations `Nv3` (dès le niveau 3) et `Nv5` (niveau 5). Pièces qui bougent : sous-modèles `Anim_<nom>` (tag `AnimMO`, pièce `Axe`, attributs `Spin`/`Bob`/`Periode`/`Teinte`/`Roulis`) animés côté client par `StarterPlayerScripts.MicroOndesAnim` (qui fait aussi crépiter les arcs `Beam` tagués `EclairMO`). Effets : pièces invisibles `FX_<type>` (particules, `FX_lumiere`, `FX_eclair`). `ScaleTo` ne touche pas la portée des lumières : `TowerService.placeMicrowave` la multiplie. Le contrat des scripts est gardé : `Vitre`, `Cavite` (couleur de cuisson), `Ecran` (SurfaceGui « Valeur »), `Panneau` invisible (prompt Cuisiner, pastilles de niveau dessus), pièces `PorteG` (la porte s'ouvre), `Collision`. `TowerBuilder.microwave(st, cook, text, tier, level)` clone `MO<tier>` et enlève les `Nv` pas encore atteints ; `TowerService.setupMicrowave` reconstruit quand l'attribut `Look` change (palier × 10 + 0/1/2). Sans `MachinesStud`, l'ancien modèle en boîtes reste utilisé.
- **Socles** : `TowerService.renderShelf` clone `Socle` par emplacement ; pièces `Role = "trim"` (+ `Shade` −1/0/+1) → couleur `trim` de l'étage, `Role = "light"` → couleur `light`. La plaque (2.36 × 2.36) est posée dans le creux, 0.21 sous `PED_Y` ; l'objet flotte toujours à `PED_Y`.
- **Machine à objets** : dans chaque base, `Machine.Visuel` = clone de `MachinesStud.Machine` ; l'ancien `Caisson` reste, invisible (13.6 × 4.6 × 4.2), pour le clic et la collision. Attribut `SolMachine` = sol d'origine (l'installateur peut être relancé). Le SurfaceGui `Ecran` est déplacé sur `Visuel.PanneauEcran` (`PixelsPerStud = 100`) ; `MachineService.screen()` le cherche là d'abord. Niveaux : `Nv2` (capsules + `Globe2`) et `Nv3` (arche) affichés par `MachineService.showLevel` ; une pièce cachée passe en SmoothPlastic + transparence 1 (attributs `T0` = transparence, `M0` = matériau d'origine), sinon le verre garde un contour.
- **Tour de démo** (`11_TourDemo`) et `TowerFloors.Etage0_Cuisine.Postes.Poste1.MicroOndes` : remplacés par les nouveaux modèles.
- **Piège** : l'importeur Roblox donne la même rotation à tous les meshes d'un GLB et un décalage commun ; l'installateur l'annule avec 2 meshes repères par fichier (`DONNEES.refs`).
- **Testé en Play** : paliers 1, 5 et 6, porte, cuisson visible derrière la vitre, socles colorés par étage, machine niveaux 1 à 3, tirage. Pas vérifié : le texte du tableau de la machine (« NV.1 → NV.2 Classique ») ne se met pas à jour après un changement de micro-ondes par le panneau admin (sans doute déjà le cas avant).

## Le concept du jeu

**Microwave Anything!** est un « crash game » humoristique : on met des objets absurdes au micro-ondes, un multiplicateur monte pendant la cuisson, et il faut appuyer sur STOP avant l'explosion.

- **Cuisson à risque** : plus on attend, plus le multiplicateur grimpe (x1,0 → x46…), mais le micro-ondes peut exploser à tout moment. Explosion = objet perdu, ragdoll, cicatrices sur la base.
- **Mutations** obtenues en cuisant : Croustillant, Surchargé, Radioactif, Plasma, Glitché, Trou Noir ; Cristal en congelant avant de cuire (Chambre froide).
- **Paliers de micro-ondes** : Carton → Acier → Or → Nucléaire → Quantique. Certains étages de la base demandent un palier minimum.
- **Objets** (exemples des maquettes) : fourchette, Brique-phone, boule d'alu, chat cubique, PC gamer, mini-lune, banane, canard, batterie, fromage, grille-pain, barre d'uranium, figurine Noob.
- **Économie passive** : objets cuits exposés sur des étagères + cuistots PNJ qui cuisinent pour toi → argent par seconde.
- **Boutique** commune au serveur avec restock (raretés Commun, Rare, Épique, Légendaire, Mythique).
- **Commande du jour** : un PNJ demande un objet muté précis contre une prime.
- **Surtension globale** : événement serveur, le méga micro-ondes de la place centrale sonne et tout le serveur passe à x2 pendant 60 s.
- **Rebirth** : remet l'argent à zéro mais garde les étages.
- **Monétisation prévue** : Panic Save (sauver un objet qui explose), Scanner de Danger (voir le risque), Surtension Globale achetable.

## La base du joueur : la Tour Micro-ondes (`tour-micro-ondes.html`, v2)

Une tour par joueur, un étage acheté à la fois. Chaque étage est un étage de bâtiment normal (pas un micro-ondes géant) avec **4 postes de cuisson** (plan de travail + micro-ondes de taille normale). Le toit a 2 postes.

| Étage | Nom | Prix (indicatif) | Requis | PNJ embauchable | Embauche | Gain PNJ |
|---|---|---|---|---|---|---|
| RDC | Cuisine | Gratuit | — | Cuistot (toque, tablier) | 500 | 40 $/s |
| 1 | Chambre froide | 25 K | — | Frigoriste (bonnet) | 5 K | 350 $/s |
| 2 | Labo de fusion | 250 K | Acier | Chimiste (lunettes) | 50 K | 3 K $/s |
| 3 | Salle des cendres | 2,5 M | Or | Pompier (casque) | 500 K | 28 K $/s |
| 4 | Bunker anti-souffle | 25 M | Nucléaire | Technicien (combinaison) | 5 M | 260 K $/s |
| Toit | Observatoire Trou Noir | 250 M | Quantique | Astronaute | 50 M | 2,4 M $/s |

- Au RDC, le premier poste est celui du joueur ; les autres postes s'embauchent.
- Un poste libre = rond jaune au sol + ProximityPrompt « E Embaucher ».
- Au-dessus de chaque PNJ, une BillboardGui avec son niveau et son gain par seconde.
- Cycle d'un poste : mettre l'objet → porte fermée, multiplicateur qui monte → DING → pièce « +X » qui s'envole.
- **Tous les chiffres sont à équilibrer** (script de simulation économique prévu avant de les figer).
- **Remplacé le 1er décembre** : plus de PNJ ni de postes par étage (voir « Décisions de Lucas » plus haut) ; la tour est une vitrine.

## La map du serveur (`map-serveur.html`)

Serveur de **8 joueurs max**, une base chacun, attribuée à l'arrivée par PlotService. Île ronde (rayon ~172 studs) :

- **Place centrale** (rayon 46) : spawn sous une arche au logo, méga micro-ondes (Surtension globale) sur un piédestal, boutique à restock, deux panneaux de classement (revenus, explosions du jour), kiosque de la commande du jour.
- **Anneau de chemins** (rayons 62 à 72) relié à la place par 4 passages et à chaque base par un chemin.
- **8 parcelles** de 50 × 46 studs en cercle (rayon 116), face à la place ; la tour (32 × 20 studs, 13 studs par étage) est au fond de la parcelle, panneau « Base de … » à l'entrée.
- Une base libre affiche le contour du RDC et un ProximityPrompt « Réclamer cette base ».
- **Décisions ouvertes** : rythme de la Surtension globale (10 ou 30 min ?) ; placer les grosses tours au fond pour qu'elles se voient depuis le spawn ?

## Style : ça doit rester faisable dans Roblox

- Uniquement des Parts simples (blocs, cylindres), matériaux SmoothPlastic, Neon et Glass, ciel de jour, baseplate à picots.
- Échelle en studs : avatar R6 de 5 studs, plan de travail de 3 studs.
- BillboardGui pour les étiquettes, ProximityPrompt pour les interactions, une base = un Model.

## Architecture technique prévue (Luau)

Services côté serveur : **CookService** (cuisson à risque, mutations), **DataService** (ProfileStore), **PlotService** (attribution des bases), **ShopService** (restock), **EconomyService** (argent passif, PNJ), **EventService** (Surtension globale, explosions, social), **MonetizationService** (Panic Save, Scanner, Surtension). Anti-triche : toute la logique de cuisson et d'argent côté serveur.

Planning initial : 4 semaines, travail réparti entre les deux développeurs. Un document « Plan technique Roblox (Luau) » avait été rédigé dans la toute première conversation, mais il n'est pas dans le dépôt.

## ForgeGUI (génération d'assets)

ForgeGUI est un serveur MCP en ligne qui génère des assets pour Roblox : images et GUI, modèles 3D (avec rig et animation), effets sonores, musique, et publication directe sur Roblox.

- Il est déclaré dans `.mcp.json` à la racine du dépôt. **La clé n'est jamais écrite dans le dépôt.** Le fichier envoie `Bearer ${FORGEGUI_API_KEY:-proxy-injected}`.
- **Sessions cloud** (environnement « RobloxGame ») : la clé est enregistrée comme secret réseau pour l'hôte `azyjlkhpdgafuobyxoax.supabase.co`. Le proxy remplace l'en-tête `Authorization` tout seul, rien d'autre à faire.
- **Session sur le PC de Lucas** : définir la variable d'environnement `FORGEGUI_API_KEY` avec la clé avant de lancer Claude Code. Autre option : le plugin officiel (`claude plugin marketplace add elwinhe/forgegui-plugins`, `claude plugin install mcp@forgegui`, puis `/plugin configure mcp@forgegui`), mais il faut alors retirer le serveur `forgegui` de `.mcp.json` pour ne pas l'avoir en double.
- Les clés se créent sur https://forgegui.com (Profil → MCP API keys).
- **Coûts** : `library_search`, `generation_status`, `generation_list`, `project_list` et les lectures sont gratuits. Les outils `generation_*`, `remove_background`, `enhance_prompt`, etc. **dépensent des crédits ForgeGUI** : demander l'accord de Lucas avant chaque génération payante. En cas de `insufficient_credits`, le dire en une phrase avec le lien https://forgegui.com/plans et arrêter.
- ForgeGUI ne pilote pas Roblox Studio : c'est une connexion séparée (serveur MCP de Studio).
- État au 2 décembre : l'abonnement actuel bloque la **génération de sons** (`paid_generation_required`), et aucune connexion de publication Roblox n'est configurée (`publication_connections_list` vide). Les assets passent donc par Studio (`open_cloud_invoke` sur `/assets/v1/assets`, au nom du **groupe 230414465**, propriétaire du jeu : une image envoyée par un compte personnel est refusée par l'expérience), à condition que le dossier soit autorisé dans les permissions MCP de l'Assistant.

## Fichiers du dépôt

- `map-serveur.html` — maquette 3D (three.js) de la map du serveur. Publiée : https://claude.ai/artifact/LqCEkKdaqpiV4hA1c3miYz
- `tour-micro-ondes.html` — maquette 3D de la Tour Micro-ondes v2. Publiée : https://claude.ai/artifact/3e8sdgBHiMGXm3uf9TPGtf
- `map-microwave-anything.html` — toute première maquette (rue de 8 bases autour d'un méga micro-ondes), gardée pour l'historique. Publiée : https://claude.ai/artifact/96SCa9BshmVPmG2nF3akEQ
- Captures PNG : `map-serveur*.png`, `tour-micro-ondes*.png`, `microwave-anything-*.png`, `captures/tirage-*.jpg` (le tirage en jeu).
- `studio/` — copie de scripts tels qu'ils sont dans la place : le tirage (`MythiqueService`, `TirageConfig`, `MachineClient` et ses modules `Fx`, `Ecran`, `Mythique`, `Cinematique`, `Wow`, `Spectacle`), le tutoriel (`TutorielService`, `TutorielClient`) et les scripts qu'il a modifiés (`DataService`, `AdminService`, `AdminClient`, `Main`), les scripts des nouveaux modèles (`MachineService`, `TowerService`, `ServerStorage/TowerBuilder`).
- `blender/machines_stud/` — micro-ondes, socle et machine à objets en style stud (6 décembre) : scripts Blender et Python, installateur Studio, planches de contrôle.
- `assets/vfx/*.png` — les 19 textures VFX (masques blancs) ; `tools/vfx/make_vfx.py` les régénère (`python tools/vfx/make_vfx.py assets/vfx`, numpy + Pillow).
- `assets/vfx/wow/` — les 9 textures du 5 décembre (script Blender `job.py`, identifiants Roblox dans `ids.txt`) ; `tools/vfx/video_frames.py` découpe une vidéo de test en images.

Les maquettes HTML sont des références visuelles, pas du code Roblox. Pour les republier depuis une autre conversation, passer l'URL de l'artifact au publish.

## Prochaines étapes

Fait le 1er décembre : Claude relié à Studio (MCP), map + tours modélisées, DataService, PlotService, TowerService (étages, embauche, améliorations, ascenseur, revenus), CookService (cuisson à risque, mutations, Clutch x3, explosion), ShopService + étagères (objets par zone, raretés, restock, revenu passif).

1. **Sauvegarder la place** (Ctrl+S dans Studio) après chaque session : c'est elle qui contient le code et la map.
1. **Tirage** :
   - pour de nouvelles textures (ForgeGUI ou `assets/vfx`) : autoriser le dossier d'envoi dans Studio et envoyer au nom du groupe 230414465 ;
   - écouter les sons et remplacer ceux qui ne vont pas (`TirageConfig.Sons`) ;
   - ne pas revendre de tirages contre des Robux : c'est un objet aléatoire payant au sens des règles Roblox (retiré du Starter Pack le 4 décembre).
2. **Index** des objets × mutations découverts, et un moyen de **vendre** les objets de l'étagère à la main.
3. Remplir les **4 classements** (OrderedDataStore) et la **Commande du jour**.
4. **Surtension globale** du Méga Micro-ondes (EventService) + Rebirth.
5. Monétisation (Panic Save, Scanner, Surtension) — les produits existent déjà dans l'ancien jeu archivé.
6. Mettre le code sous **Rojo** (`src/server`, `src/client`, `src/shared`) pour qu'il soit versionné ici.
7. Script de simulation pour équilibrer l'économie avant de figer les prix.
8. VFX (avec la ressource de Lucas), puis marketing : miniatures, icône, clips TikTok de 12 s.
