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
| MO (micro-ondes) | −21..21, −16..14, 0..36 | 0.125, puis ScaleTo(2) dans la tour | corps 7 × 5.5 × 5 studs |
| SOCLE (vitrine) | −9..9, −9..9, 0..13 | 0.2 | 3.6 × 2.6 × 3.6 studs |
| MACH (machine) | −24..24, −9..10, 0..40 | 0.3 | 14.4 × 12 × 5.7 studs avec l'arche |

## Micro-ondes : un modèle par palier, des ajouts par niveau
Chaque palier = `corps` + `porte` (toujours), `nv3` (visible à partir du niveau 3), `nv5` (niveau 5 = max).
1 Classique (crème/rouge, chrome) : bonbonne de gaz → cloche dorée. 2 Givré (glace/bleu, neige, glaçons) : cuve cryo → cristaux.
3 Labo (blanc/vert, éprouvettes) : grosse fiole → bobine Tesla. 4 Cendres (fonte/orange, fissures de lave, cheminée) : seau de charbon → brasero.
5 Bunker (kaki blindé, chenilles, hublot) : bonbonnes → radar. 6 Quantique (violet nuit, étoiles, planète) : orbe en cage → trou noir.

Contrat gardé pour les scripts : Vitre (verre), Cavite (fond néon), Panneau (porte le prompt, pastilles de niveau dessus),
Ecran (SurfaceGui « Valeur »), pièces de porte nommées PorteG (pivot du côté opposé au panneau).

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
| machines_mo_a.glb | MO1, MO2, MO3 | 74727233681224 |
| machines_mo_b.glb | MO4, MO5, MO6 | 138483119764363 |
| machines_table.glb | SOCLE + MACH | 113003615843029 |

## Déduit (non fourni par une référence)
Aucune image de référence : formes, couleurs et accessoires inventés à partir des noms de paliers et du style stud du jeu.
