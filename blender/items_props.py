# Microwave Anything! -- the 30 items to cook (5 per zone), voxelised in Blender. ~2.5 studs tall, voxel 0.2.
# Keys "floor-index" match TowerConfig.FLOORS[floor].Items[index].
import os, json, math
from mathutils import Vector, Matrix

HERE = os.environ.get("MWA_OUT")
src = open(os.path.join(HERE, "voxel_props.py"), encoding="utf-8").read()
helpers = src.split("# ------------------------------------------------------------------ models")[0]
helpers = helpers.replace("range(max(lo[2], 0), hi[2] + 1)", "range(lo[2], hi[2] + 1)")
exec(helpers, globals())

NEON = {"7dff4d", "7dff9a", "ff7a2a", "36f1ff", "fff3a0", "ffd43b", "b18cff", "ff4fd8"}
SRC = coll("Sources_Objets")
RX = lambda d: Matrix.Rotation(math.radians(d), 4, 'X')
RY = lambda d: Matrix.Rotation(math.radians(d), 4, 'Y')
RZ = lambda d: Matrix.Rotation(math.radians(d), 4, 'Z')

def fork(n):
    c = "cfd6e2"
    o = [box(n + "_Manche", (0, 0, 0.75), (0.36, 0.2, 1.5), c, SRC), box(n + "_Base", (0, 0, 1.65), (1.2, 0.2, 0.36), c, SRC)]
    for x in (-0.4, 0.0, 0.4):
        o.append(box(n + "_Dent", (x, 0, 2.25), (0.2, 0.2, 0.9), c, SRC))
    return o
def duck(n):
    y = "ffd23f"
    return [sphere(n + "_Corps", (0, 0, 0.9), 0.95, y, SRC, scale=(1.25, 0.95, 0.85)), sphere(n + "_Tete", (0.75, 0, 1.95), 0.6, y, SRC),
            box(n + "_Bec", (1.4, 0, 1.85), (0.55, 0.5, 0.25), "ff8a2a", SRC),
            box(n + "_Oeil1", (1.18, -0.33, 2.12), (0.2, 0.1, 0.25), "1d1a26", SRC), box(n + "_Oeil2", (1.18, 0.33, 2.12), (0.2, 0.1, 0.25), "1d1a26", SRC)]
def banana(n):
    pts = [(math.cos(a) * 1.3, 0, 0.6 + math.sin(a) * 1.3 + 1.3) for a in [math.radians(d) for d in range(200, 341, 14)]]
    rad = [0.12 + 0.38 * math.sin(math.pi * i / (len(pts) - 1)) for i in range(len(pts))]
    return [tube(n + "_Corps", pts, rad, "ffd84a", SRC, seg=10), box(n + "_Bout", (pts[0][0], 0, pts[0][2]), (0.2, 0.2, 0.2), "5a3a1a", SRC)]
def cheese(n):
    v = [Vector((-1.2, -0.8, 0)), Vector((1.2, -0.8, 0)), Vector((-1.2, 0.8, 0)), Vector((-1.2, -0.8, 1.6)), Vector((1.2, -0.8, 0.25)), Vector((-1.2, 0.8, 1.6))]
    return [mesh_obj(n + "_Part", v, [(0, 2, 1), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)], "ffc93c", SRC),
            sphere(n + "_Trou1", (-0.5, -0.82, 0.7), 0.22, "e8a320", SRC), sphere(n + "_Trou2", (0.3, -0.82, 0.35), 0.16, "e8a320", SRC)]
def toaster(n):
    return [box(n + "_Corps", (0, 0, 0.75), (2.2, 1.3, 1.5), "ff6b6b", SRC), box(n + "_Pain1", (-0.45, 0, 1.6), (0.7, 0.9, 0.5), "d9a05b", SRC),
            box(n + "_Pain2", (0.45, 0, 1.6), (0.7, 0.9, 0.5), "d9a05b", SRC), box(n + "_Levier", (1.2, 0, 1.0), (0.25, 0.3, 0.3), "e3e7f0", SRC)]
# ---- chambre froide
def ice(n):
    return [box(n + "_Glace", (0, 0, 1.0), (2.0, 2.0, 2.0), "bfefff", SRC), box(n + "_Reflet", (-0.5, -1.0, 1.5), (0.6, 0.1, 0.6), "ffffff", SRC)]
def fish(n):
    return [sphere(n + "_Corps", (0, 0, 0.9), 0.8, "7fb2d9", SRC, scale=(1.6, 0.55, 0.9)), box(n + "_Queue", (1.5, 0, 0.9), (0.6, 0.15, 1.1), "5a8fbf", SRC, rot=RY(0)),
            box(n + "_Oeil", (-0.95, -0.45, 1.05), (0.2, 0.1, 0.2), "1d1a26", SRC), box(n + "_Givre", (0, -0.45, 1.4), (1.6, 0.1, 0.2), "e8fbff", SRC)]
def popsicle(n):
    return [box(n + "_Glace", (0, 0, 1.55), (1.1, 0.55, 1.6), "ff6eb4", SRC), box(n + "_Bout", (0, 0, 2.4), (1.1, 0.55, 0.3), "ff9ac8", SRC),
            box(n + "_Baton", (0, 0, 0.4), (0.3, 0.2, 1.0), "e0b070", SRC)]
def penguin(n):
    return [sphere(n + "_Corps", (0, 0, 1.0), 0.95, "262433", SRC, scale=(0.9, 0.85, 1.15)), sphere(n + "_Ventre", (0, -0.35, 0.95), 0.75, "ffffff", SRC, scale=(0.8, 0.6, 1.05)),
            sphere(n + "_Tete", (0, 0, 2.15), 0.6, "262433", SRC), box(n + "_Bec", (0, -0.6, 2.05), (0.3, 0.3, 0.2), "ff9a3c", SRC),
            box(n + "_Pied1", (-0.35, -0.3, 0.1), (0.4, 0.5, 0.2), "ff9a3c", SRC), box(n + "_Pied2", (0.35, -0.3, 0.1), (0.4, 0.5, 0.2), "ff9a3c", SRC),
            box(n + "_Oeil1", (-0.22, -0.52, 2.3), (0.14, 0.1, 0.16), "ffffff", SRC), box(n + "_Oeil2", (0.22, -0.52, 2.3), (0.14, 0.1, 0.16), "ffffff", SRC)]
def snowball(n):
    return [sphere(n + "_Boule", (0, 0, 1.1), 1.1, "f4fbff", SRC), sphere(n + "_Bosse", (0.5, -0.5, 1.6), 0.45, "dff3ff", SRC)]
# ---- labo de fusion
def battery(n):
    return [cyl(n + "_Corps", (0, 0, 0), 0.6, 0.6, 2.0, "262433", SRC, seg=12), cyl(n + "_Bande", (0, 0, 1.3), 0.62, 0.62, 0.7, "7dff4d", SRC, seg=12),
            cyl(n + "_Borne", (0, 0, 2.0), 0.22, 0.22, 0.3, "cfd6e2", SRC, seg=8)]
def brickphone(n):
    return [box(n + "_Corps", (0, 0, 1.1), (1.1, 0.6, 2.2), "2d3d6b", SRC), box(n + "_Ecran", (0, -0.31, 1.6), (0.8, 0.1, 0.6), "7dff9a", SRC),
            box(n + "_Clavier", (0, -0.31, 0.7), (0.8, 0.1, 0.7), "c8cfe0", SRC), box(n + "_Antenne", (0.35, 0, 2.5), (0.15, 0.15, 0.7), "262433", SRC)]
def gamingpc(n):
    return [box(n + "_Tour", (0, 0, 1.2), (1.1, 2.0, 2.4), "2a2c3d", SRC), box(n + "_Neon1", (-0.56, -0.5, 1.2), (0.1, 0.12, 1.9), "36f1ff", SRC),
            box(n + "_Neon2", (-0.56, 0.5, 1.2), (0.1, 0.12, 1.9), "ff4fd8", SRC), box(n + "_Grille", (-0.56, 0, 2.0), (0.1, 0.8, 0.4), "6d6b78", SRC)]
def testtube(n):
    return [cyl(n + "_Verre", (0, 0, 0.2), 0.45, 0.45, 2.2, "d9e3dc", SRC, seg=12), cyl(n + "_Liquide", (0, 0, 0.3), 0.36, 0.36, 1.2, "7dff9a", SRC, seg=12),
            cyl(n + "_Bouchon", (0, 0, 2.4), 0.5, 0.5, 0.35, "9aa3b5", SRC, seg=12), cyl(n + "_Pied", (0, 0, 0), 0.7, 0.7, 0.2, "2b2840", SRC, seg=12)]
def bulb(n):
    return [sphere(n + "_Verre", (0, 0, 1.6), 0.85, "fff3a0", SRC), cyl(n + "_Culot", (0, 0, 0.1), 0.42, 0.45, 0.8, "cfd6e2", SRC, seg=12),
            cyl(n + "_Contact", (0, 0, 0), 0.2, 0.2, 0.15, "6d6b78", SRC, seg=8)]
# ---- salle des cendres
def coal(n):
    return [sphere(n + "_Bloc", (0, 0, 0.8), 0.9, "2a2731", SRC, noise=0.18, seg=10), sphere(n + "_Braise", (0.4, -0.5, 0.9), 0.3, "ff7a2a", SRC, seg=8)]
def lighter(n):
    return [box(n + "_Corps", (0, 0, 0.8), (0.9, 0.5, 1.6), "e8453c", SRC), box(n + "_Tete", (0, 0, 1.75), (0.9, 0.5, 0.3), "cfd6e2", SRC),
            sphere(n + "_Flamme", (0.15, 0, 2.3), 0.3, "ff7a2a", SRC, scale=(1, 1, 1.6), seg=8)]
def chili(n):
    pts = [(0.9 * math.sin(t * 1.2), 0, 0.4 + t * 2.0) for t in [i / 8 for i in range(9)]]
    rad = [0.12 + 0.35 * math.sin(math.pi * min(1, i / 8 * 1.1)) for i in range(9)]
    return [tube(n + "_Corps", pts, rad, "e8241c", SRC, seg=10), box(n + "_Queue", (pts[-1][0], 0, pts[-1][2] + 0.2), (0.2, 0.2, 0.4), "3fa34d", SRC)]
def log(n):
    return [tube(n + "_Buche", [(-1.2, 0, 0.6), (1.2, 0, 0.6)], [0.6, 0.6], "8a5a32", SRC, seg=14),
            tube(n + "_Coeur1", [(-1.25, 0, 0.6), (-1.22, 0, 0.6)], [0.48, 0.48], "e0b070", SRC, seg=12),
            tube(n + "_Coeur2", [(1.22, 0, 0.6), (1.25, 0, 0.6)], [0.48, 0.48], "e0b070", SRC, seg=12)]
def marshmallow(n):
    return [box(n + "_Baton", (0, 0, 0.9), (0.15, 0.15, 1.8), "c98d5a", SRC), cyl(n + "_Guimauve", (0, 0, 1.6), 0.5, 0.5, 0.8, "fff0f4", SRC, seg=12),
            cyl(n + "_Grille", (0, 0, 2.15), 0.5, 0.45, 0.25, "c98d5a", SRC, seg=12)]
# ---- bunker
def uranium(n):
    return [cyl(n + "_Barre", (0, 0, 0.2), 0.35, 0.35, 2.1, "7dff4d", SRC, seg=10), cyl(n + "_Bas", (0, 0, 0), 0.45, 0.45, 0.25, "3c4455", SRC, seg=10),
            cyl(n + "_Haut", (0, 0, 2.3), 0.45, 0.45, 0.25, "3c4455", SRC, seg=10)]
def noob(n):
    return [box(n + "_Jambes", (0, 0, 0.45), (0.9, 0.45, 0.9), "3fa34d", SRC), box(n + "_Torse", (0, 0, 1.35), (0.9, 0.45, 0.9), "2f6fd6", SRC),
            box(n + "_BrasG", (-0.68, 0, 1.35), (0.42, 0.42, 0.9), "f5d94a", SRC), box(n + "_BrasD", (0.68, 0, 1.35), (0.42, 0.42, 0.9), "f5d94a", SRC),
            box(n + "_Tete", (0, 0, 2.15), (0.6, 0.6, 0.6), "f5d94a", SRC), box(n + "_Yeux", (0, -0.31, 2.2), (0.35, 0.05, 0.1), "1d1a26", SRC)]
def extinguisher(n):
    return [cyl(n + "_Corps", (0, 0, 0), 0.55, 0.55, 2.0, "e8453c", SRC, seg=12), cyl(n + "_Tete", (0, 0, 2.0), 0.3, 0.25, 0.35, "262433", SRC, seg=8),
            box(n + "_Poignee", (0.3, 0, 2.4), (0.7, 0.15, 0.12), "262433", SRC), box(n + "_Etiquette", (0, -0.56, 1.1), (0.6, 0.05, 0.6), "fafafc", SRC)]
def waterbomb(n):
    return [sphere(n + "_Ballon", (0, 0, 1.0), 1.0, "2fb7d6", SRC, scale=(1, 1, 1.1)), sphere(n + "_Noeud", (0, 0, 2.15), 0.2, "2fb7d6", SRC, seg=8)]
def helmet(n):
    return [sphere(n + "_Coque", (0, 0, 0.3), 1.1, "4b5840", SRC, scale=(1, 1.1, 0.8)), box(n + "_Bord", (0, 0, 0.3), (2.3, 2.5, 0.2), "3a4532", SRC),
            box(n + "_Bande", (0, -1.05, 0.9), (1.0, 0.1, 0.35), "ffc93c", SRC)]
# ---- toit
def moon(n):
    return [sphere(n + "_Lune", (0, 0, 1.2), 1.2, "d9d5c7", SRC), sphere(n + "_Cratere1", (0.5, -1.0, 1.5), 0.35, "aaa292", SRC), sphere(n + "_Cratere2", (-0.6, -0.95, 0.8), 0.28, "aaa292", SRC)]
def meteor(n):
    return [sphere(n + "_Roche", (0, 0, 1.0), 1.0, "5a5563", SRC, noise=0.22, seg=10), sphere(n + "_Lave", (0.5, -0.6, 1.2), 0.35, "ff7a2a", SRC, seg=8),
            sphere(n + "_Lave2", (-0.4, -0.7, 0.6), 0.25, "ff7a2a", SRC, seg=8)]
def satellite(n):
    return [box(n + "_Corps", (0, 0, 1.2), (0.9, 0.9, 1.2), "d5dbea", SRC), box(n + "_PanneauG", (-1.3, 0, 1.2), (1.5, 0.1, 0.9), "2f6fd6", SRC),
            box(n + "_PanneauD", (1.3, 0, 1.2), (1.5, 0.1, 0.9), "2f6fd6", SRC), cyl(n + "_Antenne", (0, 0, 1.8), 0.1, 0.1, 0.6, "9aa3b5", SRC, seg=6),
            sphere(n + "_Feu", (0, 0, 2.5), 0.15, "ff4fd8", SRC, seg=8)]
def cosmicfoil(n):
    return [sphere(n + "_Boule", (0, 0, 1.0), 1.0, "dfe5ee", SRC, noise=0.15, seg=10), sphere(n + "_Eclat", (0.5, -0.6, 1.4), 0.25, "b18cff", SRC, seg=8)]
def star(n):
    pts = []
    for k in range(10):
        r = 1.25 if k % 2 == 0 else 0.55
        a = math.pi / 2 + k * math.pi / 5
        pts.append(Vector((math.cos(a) * r, 0, 1.3 + math.sin(a) * r)))
    verts = [p + Vector((0, -0.3, 0)) for p in pts] + [p + Vector((0, 0.3, 0)) for p in pts]
    faces = [tuple(range(9, -1, -1)), tuple(range(10, 20))] + [(i, (i + 1) % 10, 10 + (i + 1) % 10, 10 + i) for i in range(10)]
    return [mesh_obj(n + "_Etoile", verts, faces, "ffd43b", SRC)]

ITEMS = {
    "1-1": fork, "1-2": banana, "1-3": cheese, "1-4": duck, "1-5": toaster,
    "2-1": ice, "2-2": fish, "2-3": popsicle, "2-4": penguin, "2-5": snowball,
    "3-1": battery, "3-2": brickphone, "3-3": gamingpc, "3-4": testtube, "3-5": bulb,
    "4-1": coal, "4-2": lighter, "4-3": chili, "4-4": log, "4-5": marshmallow,
    "5-1": uranium, "5-2": noob, "5-3": extinguisher, "5-4": waterbomb, "5-5": helmet,
    "6-1": moon, "6-2": meteor, "6-3": satellite, "6-4": cosmicfoil, "6-5": star,
}
stats = {}
for key, fn in ITEMS.items():
    name = "Objet_" + key
    objs = fn(name)
    stats[key] = export(name, objs, 0.2, None)
    EXPORT[name]["neon"] = [i for i, c in enumerate(EXPORT[name]["p"]) if c in NEON]
with open(os.path.join(HERE, "items_props.json"), "w") as fh:
    json.dump(EXPORT, fh, separators=(",", ":"))

# preview: 6 rows (zones) x 5 items
PREV = coll("Apercu_Objets")
SRC.hide_render = True
for (name, v, boxes) in PREVIEW:
    f, k = map(int, name.split("_")[1].split("-"))
    origin = Vector(((k - 3) * 4.0, (f - 3.5) * 4.0, 0))
    for (i, j, kk, si, sj, sk, c) in boxes:
        bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
        ctr = Vector(((i + si / 2) * v, (j + sj / 2) * v, (kk + sk / 2) * v)) + origin
        bm_obj(name + "_vx", bm, c, PREV, matrix=Matrix.Translation(ctr) @ Matrix.Diagonal((si * v * .985, sj * v * .985, sk * v * .985, 1)))
bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=40)
bm_obj("Sol", bm, "3a3550", PREV)
cam_data = bpy.data.cameras.new("Cam"); cam_data.lens = 35
cam = bpy.data.objects.new("Cam", cam_data); scene.collection.objects.link(cam)
cam.location = (0, -34, 26); cam.rotation_euler = (math.radians(52), 0, 0); scene.camera = cam
sun_data = bpy.data.lights.new("Soleil", "SUN"); sun_data.energy = 3.0
sun = bpy.data.objects.new("Soleil", sun_data); scene.collection.objects.link(sun); sun.rotation_euler = (math.radians(40), 0, math.radians(25))
world = scene.world or bpy.data.worlds.new("World"); scene.world = world; world.use_nodes = True
world.node_tree.nodes.get("Background").inputs[0].default_value = (0.45, 0.5, 0.7, 1)
scene.render.engine = "BLENDER_EEVEE"; scene.render.resolution_x = 1600; scene.render.resolution_y = 1200
scene.view_settings.view_transform = "Standard"
scene.render.filepath = os.path.join(HERE, "apercu_objets_zones.png")
bpy.ops.render.render(write_still=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "microwave_items.blend"))
print("MWA_RESULT", json.dumps({"boxes": stats, "total": sum(stats.values())}))
