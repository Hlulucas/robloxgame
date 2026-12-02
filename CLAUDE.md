# Microwave Anything! — jeu Roblox

Contexte complet du projet, repris des premières conversations avec Claude (sessions cloud).
À lire en entier avant de travailler sur le dépôt.

## Qui et comment

- Projet de Lucas (GitHub `Hlulucas`), développé avec un coéquipier.
- **Toujours répondre en français et tutoyer.**
- Lucas ne peut pas laisser son PC allumé en permanence : tout le travail doit être commité et poussé sur GitHub (`Hlulucas/robloxgame`).
- Le travail récent est sur la branche **`main-412c9f`** (la branche `main` est restée à l'ancien commit `c8f0dff`). Faire `git checkout main-412c9f` avant de commencer, ou fusionner cette branche dans `main` si Lucas le demande.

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
- **Décision ouverte** : PNJ payés une fois à l'embauche, ou salaire en continu ?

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

## Fichiers du dépôt

- `map-serveur.html` — maquette 3D (three.js) de la map du serveur. Publiée : https://claude.ai/artifact/LqCEkKdaqpiV4hA1c3miYz
- `tour-micro-ondes.html` — maquette 3D de la Tour Micro-ondes v2. Publiée : https://claude.ai/artifact/3e8sdgBHiMGXm3uf9TPGtf
- `map-microwave-anything.html` — toute première maquette (rue de 8 bases autour d'un méga micro-ondes), gardée pour l'historique. Publiée : https://claude.ai/artifact/96SCa9BshmVPmG2nF3akEQ
- Captures PNG : `map-serveur*.png`, `tour-micro-ondes*.png`, `microwave-anything-*.png`.

Les maquettes HTML sont des références visuelles, pas du code Roblox. Pour les republier depuis une autre conversation, passer l'URL de l'artifact au publish.

## Prochaines étapes

1. **Relier Claude à Roblox Studio**, depuis une session qui tourne sur le PC de Lucas (pas dans le cloud) : installer le serveur MCP officiel de Roblox pour Studio (vérifier la procédure à jour), et/ou Rojo pour synchroniser le code du dépôt dans Studio.
2. Créer la structure du projet Rojo : `default.project.json`, `src/server`, `src/client`, `src/shared` (config des étages, objets, mutations, prix).
3. Coder le MVP dans l'ordre : CookService + prototype de cuisson → DataService → PlotService → ShopService → EconomyService (PNJ) → EventService → MonetizationService.
4. Script de simulation pour équilibrer l'économie avant de figer les prix.
5. Modélisation : micro-ondes, objets, tour et map (Parts dans Studio, Blender ou Creator Store).
6. Marketing : miniatures, icône, clips TikTok de 12 s.
