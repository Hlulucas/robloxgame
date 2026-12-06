# Micro-ondes, socles et machine à objets en style stud (2026-12-06)

Demande de Lucas : « la table d'items elle est super moche… et les micro-ondes, c'est juste des changements de couleur ».
« Table d'items » = la machine à objets de chaque base **et** les socles de la vitrine (réponse « Les deux »).

## Pipeline
`machines.py` (Blender, formes voxlib) → cubes `.npz` + `fonctions.json` → `assembler_machines.py`
(fusion gloutonne `assets/tripo/voxeliser.py`, planches de contrôle, GLB avec un mesh par couleur `D_<clé>_C_<hex>`,
`installer.luau` = `installer_modele.luau` + bloc `DONNEES` : 2 repères par GLB et les pièces fonctionnelles dans le repère final)
→ envoi en Model (groupe 230414465) → insertion dans ServerStorage sous `ImportMO_A`, `ImportMO_B`, `ImportTable` → `installer.luau` dans Studio (mode Edit).

```
"C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --factory-startup --python machines.py -- <npz>
python assembler_machines.py <npz> ../../assets/tripo <planches> <dossier glb> installer.luau
```

Repères : Blender x droite, y arrière, z haut (face en −y). GLB X = x·s, Y = z·s, Z = −y·s.
Final Roblox X = −x·s, Y = z·s, Z = y·s (face en −Z, droite du spectateur en −X) ; l'installateur place lui-même chaque pièce.

## Familles (grille fixe, s = studs par cube)
| Famille | Grille (x, y, z) | s | Taille finale |
| --- | --- | --- | --- |
| MO (micro-ondes) | −27..27, −23..24, 0..64 | 0.125, puis ScaleTo(2) dans la tour | corps 7 × 5 × 5 studs, jusqu'à 14.8 studs de haut au niveau 5 |
| SOCLE (vitrine) | −9..9, −9..9, 0..13 | 0.2 | 3.6 × 2.6 × 3.6 studs |
| MACH (machine) | −24..24, −9..10, 0..40 | 0.3 | 14.4 × 12 × 5.7 studs avec l'arche |

## Micro-ondes v2 (2026-12-06) : une silhouette par palier, des pièces qui bougent, des effets
Lucas trouvait la v1 « toujours un peu banale » : chaque palier a maintenant sa propre forme, le micro-ondes (porte,
panneau, écran) restant reconnaissable au milieu. Les noms de paliers du jeu ne changent pas (TowerConfig).
| Palier | Thème | Niveau 1 | Niveau 3 | Niveau 5 |
| --- | --- | --- | --- | --- |
| 1 Classique | Diner 1955 : rouge cerise et crème, pieds chromés, ailerons Cadillac, antenne | — | arche juke-box néon (couleurs qui défilent) | enseigne étoile Googie qui tourne, paillettes |
| 2 Givré | Glacier : couronne de cristaux, stalactites, congères, pingouin qui se dandine | brume, neige légère | pics de glace sur les côtés + brume | gros cristal qui flotte et tourne, neige |
| 3 Labo | Savant fou : cloche en verre, liquide vert, cerveau qui flotte, tuyaux, interrupteur | bulles | bocal avec un œil qui regarde partout | 2 bobines Tesla, arcs électriques qui crépitent |
| 4 Cendres | Volcan : cône de basalte, rivières de lave, lac de lave fumant | fumée, braises | cascade de lave dans un bassin | éruption (flammes) + 3 boules de feu en orbite |
| 5 Bunker | Méca-Tank : chenilles, garde-boue, chasse-neige à bandes, gyrophare rouge qui tourne | échappements qui fument | lance-missiles | tourelle double canon + radar qui tourne |
| 6 Quantique | Portail cosmique : plate-forme hexagonale en lévitation, colonne de lumière, anneau doré qui tourne | étoiles | 3 planètes en orbite | trou noir + disque d'accrétion incliné qui tourne, vortex, étincelles aspirées |

Chaque palier = `corps` + `porte` (toujours), `nv3` (visible à partir du niveau 3), `nv5` (niveau 5 = max),
plus des pièces animées `aN_<nom>` (visibles à partir du niveau N).
- Pièces animées : sous-modèle `Anim_<nom>` (tag `AnimMO`) avec une pièce `Axe` (pivot, axe = son haut) et les attributs
  `Spin` (°/s), `Bob` (studs à l'échelle 1), `Periode` (s), `Teinte` (tours de couleur/s), `Roulis` (°).
  `StarterPlayerScripts/MicroOndesAnim` les bouge sur chaque client (BulkMoveTo, rien côté serveur), jusqu'à 170 studs de la caméra.
- Effets : pièces invisibles `FX_<type>` (ParticleEmitter, PointLight `FX_lumiere`, arc `FX_eclair` = Beam tag `EclairMO`
  que MicroOndesAnim fait crépiter). Préréglages dans `installer_modele.luau` (PRESETS, textures FxKit).
- Pièces fonctionnelles en plus : `Bocal` (verre), `Bocal2` (liquide), `Faisceau` (néon), via `kind` dans `machines.py`.
- `ScaleTo` agrandit particules et faisceaux mais PAS la portée des lumières : TowerService (placeMicrowave) la multiplie.
- Contraintes de forme : rien devant à gauche (la porte s'ouvre à 110°), rien sur le haut du panneau (pastilles de niveau).
- L'installateur prend une copie neuve de TowerBuilder : un `require` mis en cache par un ancien passage garde l'ancien
  dossier MachinesStud et reconstruirait les micro-ondes « boîte ».

Contrat gardé pour les scripts : Vitre (verre), Cavite (fond néon), Panneau (porte le prompt, pastilles de niveau dessus),
Ecran (SurfaceGui « Valeur »), pièces de porte nommées PorteG (pivot du côté opposé au panneau), Collision.

## Socle (vitrine)
Socle octogonal (base sombre, bandeaux rouges, anneau néon, pièce dorée en façade), creux carré en haut ;
`Plaque` = pièce fonctionnelle colorée selon l'étage, posée dans le creux.

## Machine à objets
Console violette à écran (PanneauEcran = support du SurfaceGui), pas de lancement doré au centre,
tour rouge à capsules (globe en verre Globe1) avec fente à pièces et manivelle, tour bleue avec levier.
Niveau 2 : capsules + globe à droite (Globe2). Niveau 3 : arche à ampoules et étoile.
Caisson (13.6 × 4.6 × 4.2) reste invisible pour le clic et la collision.

## Identifiants Roblox (Models, groupe 230414465)
| Fichier | Contenu | Asset |
| --- | --- | --- |
| machines_mo_a.glb | MO1, MO2, MO3 (v2) | 78376448906486 |
| machines_mo_b.glb | MO4, MO5, MO6 (v2) | 83235403627838 |
| machines_table.glb | SOCLE + MACH | 113003615843029 |

v1 (remplacée) : machines_mo_a 74727233681224, machines_mo_b 138483119764363.

## Déduit (non fourni par une référence)
Aucune image de référence : formes, couleurs et accessoires inventés à partir des noms de paliers et du style stud du jeu.
