# Microwave Anything! -- furniture of the Tour Micro-ondes floors + NPC hats, voxelised in Blender.
# Reuses the helpers of voxel_props.py (everything above its "models" section).
import os, re, json, math
from mathutils import Vector, Matrix

HERE = os.environ.get("MWA_OUT")
src = open(os.path.join(HERE, "voxel_props.py"), encoding="utf-8").read()
helpers = src.split("# ------------------------------------------------------------------ models")[0]
# hats and the black hole are modelled around their own centre: do not clip voxels below z=0
helpers = helpers.replace("range(max(lo[2], 0), hi[2] + 1)", "range(lo[2], hi[2] + 1)")
exec(helpers, globals())

# colours rendered as Neon in Roblox
NEON = {"36c8ff", "7dff9a", "ff4fd8", "36f1ff", "ff7a2a", "ff3b4f", "a77bff", "ffd43b", "7dff4d", "fff3d6"}
SRC = coll("Sources_Lisses")

def fridge(name):
    o = [box(name + "_Corps", (0, 0, 2.8), (2.6, 2.4, 5.6), "f4f4f8", SRC),
         box(name + "_Joint", (0, -1.22, 3.6), (2.5, 0.1, 0.15), "c9ccd6", SRC),
         box(name + "_Poignee1", (0.9, -1.35, 4.6), (0.2, 0.25, 1.2), "9aa3b5", SRC),
         box(name + "_Poignee2", (0.9, -1.35, 2.4), (0.2, 0.25, 1.4), "9aa3b5", SRC),
         box(name + "_Aimant", (-0.5, -1.25, 4.9), (0.5, 0.1, 0.5), "ff4fd8", SRC)]
    return o, None

def shelf(name):
    wood = "6b4a2e"
    o = [box(name + "_Fond", (0.8, 0, 3.0), (0.3, 6.0, 6.0), wood, SRC)]
    for sy in (-1, 1):
        o.append(box(name + "_Cote", (0, sy * 2.9, 3.0), (1.6, 0.3, 6.0), wood, SRC))
    for k in range(4):
        o.append(box(name + "_Planche", (0, 0, 0.3 + k * 1.9), (1.6, 6.0, 0.25), "8a5a32", SRC))
    cols = ["ffd23f", "ff9a3c", "2d3d6b", "ffc93c", "ff6b6b", "dfe5ee", "ffd84a", "3fa34d", "262433"]
    k = 0
    for lvl in range(3):
        for j in range(3):
            c = cols[k % len(cols)]; k += 1
            o.append(box(name + "_Obj", (-0.1, -1.8 + j * 1.8, 0.45 + lvl * 1.9 + 0.55), (0.9, 0.9, 1.0), c, SRC))
    return o, None

def freezer(name):
    o = [box(name + "_Corps", (0, 0, 3.0), (2.4, 3.4, 6.0), "ffffff", SRC),
         box(name + "_Vitre", (-1.22, 0, 3.2), (0.15, 2.8, 4.4), "36c8ff", SRC),
         box(name + "_Haut", (0, 0, 6.15), (2.6, 3.6, 0.3), "dff3ff", SRC)]
    return o, None

def ice_block(name):
    o = [box(name + "_Glace", (0, 0, 1.05), (2.1, 2.1, 2.1), "bfefff", SRC),
         sphere(name + "_Canard", (0, 0, 0.9), 0.55, "ffd23f", SRC)]
    return o, None

def fusion_reactor(name):
    o = [cyl(name + "_Socle", (0, 0, 0), 2.3, 2.0, 1.0, "2b2840", SRC, seg=20)]
    o.append(tube(name + "_Anneau", [(0, -1.7 * math.cos(a), 3.2 + 1.7 * math.sin(a)) for a in [2 * math.pi * k / 24 for k in range(25)]], [0.22] * 25, "7dff9a", SRC, seg=8))
    for dy in (-1.7, 1.7):
        o.append(cyl(name + "_Bras", (0, dy, 1.0), 0.25, 0.25, 2.4, "9aa3b5", SRC, seg=8))
    o.append(cyl(name + "_Pile", (0, 0, 2.6), 0.4, 0.4, 1.2, "262433", SRC, seg=10))
    o.append(cyl(name + "_PileBorne", (0, 0, 3.5), 0.42, 0.42, 0.4, "7dff4d", SRC, seg=10))
    return o, None

def tubes(name):
    o = []
    for k, c in enumerate(("7dff9a", "ff4fd8", "36f1ff")):
        o.append(cyl(name + "_Base%d" % k, (0, -1.3 + k * 1.3, 0), 0.55, 0.55, 0.4, "2b2840", SRC, seg=10))
        o.append(cyl(name + "_Liquide%d" % k, (0, -1.3 + k * 1.3, 0.4), 0.42, 0.42, 1.8, c, SRC, seg=10))
        o.append(cyl(name + "_Bouchon%d" % k, (0, -1.3 + k * 1.3, 2.2), 0.5, 0.5, 0.3, "9aa3b5", SRC, seg=10))
    return o, None

def furnace(name):
    o = [box(name + "_Corps", (0, 0, 2.2), (3.4, 4.4, 4.4), "2a2731", SRC),
         box(name + "_Bouche", (-1.72, 0, 1.6), (0.15, 2.4, 1.6), "ff7a2a", SRC),
         box(name + "_Cadre", (-1.75, 0, 2.6), (0.2, 3.0, 0.3), "46424e", SRC),
         cyl(name + "_Cheminee", (0.4, 0, 4.4), 0.55, 0.5, 5.0, "3a3340", SRC, seg=10)]
    return o, None

def ash_pile(name):
    o = [cyl(name + "_Tas", (0, 0, 0), 1.6, 0.25, 1.3, "46424e", SRC, seg=10),
         sphere(name + "_Braise1", (0.4, 0.4, 0.7), 0.25, "ff7a2a", SRC, seg=8),
         sphere(name + "_Braise2", (-0.5, -0.2, 0.45), 0.2, "ff7a2a", SRC, seg=8)]
    return o, None

def sandbags(name):
    o = []
    for (x, y, z) in ((-0.9, 0, 0.45), (0.9, 0, 0.45), (0, 0, 1.25), (-0.9, 1.3, 0.45), (0.9, 1.3, 0.45)):
        o.append(sphere(name + "_Sac", (x, y, z), 0.9, "b8a27a", SRC, scale=(1, 0.75, 0.5), seg=12))
    return o, None

def blast_door(name):
    o = [box(name + "_Cadre", (0, 0, 3.0), (0.5, 7.0, 6.0), "6d6b78", SRC),
         tube(name + "_Porte", [(-0.3, 0, 3.2), (-0.7, 0, 3.2)], [2.0, 2.0], "b9bcc8", SRC, seg=20),
         tube(name + "_Volant", [(-0.75, 0, 3.2), (-0.95, 0, 3.2)], [0.8, 0.8], "ffd43b", SRC, seg=12)]
    return o, None

def beacon(name):
    return [cyl(name + "_Socle", (0, 0, 0), 0.5, 0.5, 0.25, "2a2838", SRC, seg=10), cyl(name + "_Feu", (0, 0, 0.25), 0.45, 0.4, 0.6, "ff3b4f", SRC, seg=10)], None

def telescope(name):
    rot = Matrix.Rotation(math.radians(-40), 4, 'Y')
    o = [cyl(name + "_Socle", (0, 0, 0), 1.8, 1.4, 1.4, "2b2455", SRC, seg=16),
         cyl(name + "_Pied", (0, 0, 1.4), 0.4, 0.4, 1.6, "2d2a40", SRC, seg=8),
         cyl(name + "_Tube", (0, 0, 3.0), 0.75, 1.0, 6.5, "d5dbea", SRC, seg=14, rot=rot),
         cyl(name + "_Bague", (0, 0, 3.0), 1.05, 1.05, 0.5, "ff4fd8", SRC, seg=14, rot=rot)]
    return o, None

def black_hole(name):
    o = [sphere(name + "_Coeur", (0, 0, 0), 2.2, "07040f", SRC, seg=20)]
    for (r, t, tilt, c) in ((4.0, 0.35, -20, "a77bff"), (3.1, 0.18, 14, "ff4fd8")):
        pts = []
        for k in range(49):
            a = 2 * math.pi * k / 48
            p = Vector((math.cos(a) * r, math.sin(a) * r, 0))
            p = Matrix.Rotation(math.radians(tilt), 3, 'X') @ p
            pts.append(tuple(p))
        o.append(tube(name + "_Anneau%s" % c, pts, [t] * len(pts), c, SRC, seg=8))
    return o, None

def ac_unit(name):
    return [box(name + "_Corps", (0, 0, 1.5), (5.0, 4.0, 3.0), "9aa3b5", SRC), cyl(name + "_Ventilo", (0, 0, 3.0), 1.4, 1.4, 0.3, "6d6b78", SRC, seg=16),
            box(name + "_Grille", (0, -2.02, 1.5), (4.2, 0.1, 2.0), "6d6b78", SRC)], None

def antenna(name):
    return [cyl(name + "_Mat", (0, 0, 0), 0.25, 0.2, 8.0, "2d2a40", SRC, seg=8), sphere(name + "_Feu", (0, 0, 8.2), 0.5, "ff3b4f", SRC, seg=10)], None

# NPC hats (sit on a head 1.2 wide whose top is at z=0)
def hat_chef(name):
    return [cyl(name + "_Bande", (0, 0, 0), 0.68, 0.68, 0.35, "ffffff", SRC, seg=16), sphere(name + "_Toque", (0, 0, 0.9), 0.85, "ffffff", SRC, scale=(1, 1, 0.75), seg=16)], None
def hat_beanie(name):
    return [sphere(name + "_Bonnet", (0, 0, 0.0), 0.72, "e8453c", SRC, scale=(1, 1, 0.8), seg=16), cyl(name + "_Revers", (0, 0, -0.15), 0.74, 0.74, 0.3, "ffffff", SRC, seg=16),
            sphere(name + "_Pompon", (0, 0, 0.72), 0.25, "ffffff", SRC, seg=10)], None
def hat_goggles(name):
    return [cyl(name + "_Sangle", (0, 0, -0.55), 0.66, 0.66, 0.3, "2a2838", SRC, seg=16), box(name + "_Verre1", (-0.32, -0.66, -0.4), (0.45, 0.15, 0.35), "7dff9a", SRC),
            box(name + "_Verre2", (0.32, -0.66, -0.4), (0.45, 0.15, 0.35), "7dff9a", SRC)], None
def hat_helmet(name):
    return [sphere(name + "_Casque", (0, 0, 0.05), 0.78, "ffd23f", SRC, scale=(1, 1.15, 0.7), seg=16), box(name + "_Visiere", (0, 0.85, -0.1), (1.2, 0.5, 0.12), "ffd23f", SRC),
            box(name + "_Insigne", (0, -0.75, 0.2), (0.35, 0.1, 0.35), "e8453c", SRC)], None
def hat_hood(name):
    return [box(name + "_Cagoule", (0, 0, -0.55), (1.5, 1.5, 1.6), "ffd23f", SRC), box(name + "_Visiere", (0, -0.76, -0.55), (1.0, 0.12, 0.6), "36f1ff", SRC)], None
def hat_space(name):
    return [sphere(name + "_Bulle", (0, 0, -0.55), 1.0, "cfe8ff", SRC, seg=18), cyl(name + "_Col", (0, 0, -1.35), 0.9, 0.9, 0.3, "d5dbea", SRC, seg=16)], None

MODELS = [
    ("Etage_Frigo", fridge, 0.3), ("Etage_Etagere", shelf, 0.3), ("Etage_Congelateur", freezer, 0.3), ("Etage_BlocGlace", ice_block, 0.2),
    ("Etage_Reacteur", fusion_reactor, 0.25), ("Etage_Tubes", tubes, 0.2), ("Etage_Four", furnace, 0.3), ("Etage_Cendres", ash_pile, 0.25),
    ("Etage_SacsSable", sandbags, 0.25), ("Etage_PorteBlindee", blast_door, 0.25), ("Etage_Gyrophare", beacon, 0.15),
    ("Toit_Telescope", telescope, 0.3), ("Toit_TrouNoir", black_hole, 0.3), ("Toit_Clim", ac_unit, 0.4), ("Toit_Antenne", antenna, 0.25),
    ("Chapeau_Toque", hat_chef, 0.12), ("Chapeau_Bonnet", hat_beanie, 0.12), ("Chapeau_Lunettes", hat_goggles, 0.1), ("Chapeau_Casque", hat_helmet, 0.12),
    ("Chapeau_Cagoule", hat_hood, 0.12), ("Chapeau_Spatial", hat_space, 0.15),
]
stats = {}
for (name, fn, v) in MODELS:
    objs, cfn = fn(name)
    stats[name] = export(name, objs, v, cfn)
    EXPORT[name]["neon"] = [i for i, c in enumerate(EXPORT[name]["p"]) if c in NEON]
    # black hole + hats + glass are built around their own centre (can go below z=0)
with open(os.path.join(HERE, "tower_props.json"), "w") as fh:
    json.dump(EXPORT, fh, separators=(",", ":"))

# ------------------------------------------------------------------ preview
PREV = coll("Apercu_Etages")
SRC.hide_render = True
SRC.hide_viewport = True
_emis = {}
def emis(hexs):
    m = _emis.get(hexs)
    if m:
        return m
    m = mat(hexs).copy(); m.name = "N_" + hexs
    b = m.node_tree.nodes.get("Principled BSDF")
    b.inputs["Emission Color"].default_value = b.inputs["Base Color"].default_value
    b.inputs["Emission Strength"].default_value = 3.0
    _emis[hexs] = m
    return m
x = -40
for (name, v, boxes) in PREVIEW:
    w = max((b[0] + b[3]) for b in boxes) - min(b[0] for b in boxes)
    for (i, j, k, si, sj, sk, c) in boxes:
        bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
        ctr = Vector(((i + si / 2) * v, (j + sj / 2) * v, (k + sk / 2) * v)) + Vector((x, 0, 3))
        o = bm_obj(name + "_vx", bm, c, PREV, matrix=Matrix.Translation(ctr) @ Matrix.Diagonal((si * v * .985, sj * v * .985, sk * v * .985, 1)))
        if c in NEON:
            o.data.materials[0] = emis(c)
    x += w * v + 3
bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=80)
bm_obj("Sol", bm, "3a3550", PREV, matrix=Matrix.Translation(((x - 40) / 2 - 20, 0, 0)))
cam_data = bpy.data.cameras.new("Cam"); cam_data.lens = 24
cam = bpy.data.objects.new("Cam", cam_data); scene.collection.objects.link(cam)
mid = (x - 40) / 2 - 20
cam.location = (mid, -46, 22); cam.rotation_euler = (math.radians(66), 0, 0); scene.camera = cam
sun_data = bpy.data.lights.new("Soleil", "SUN"); sun_data.energy = 2.6
sun = bpy.data.objects.new("Soleil", sun_data); scene.collection.objects.link(sun); sun.rotation_euler = (math.radians(45), 0, math.radians(30))
world = scene.world or bpy.data.worlds.new("World"); scene.world = world; world.use_nodes = True
world.node_tree.nodes.get("Background").inputs[0].default_value = (0.35, 0.4, 0.6, 1)
scene.render.engine = "BLENDER_EEVEE"
scene.render.resolution_x = 1920; scene.render.resolution_y = 900
try:
    scene.eevee.use_bloom = True
except Exception:
    pass
scene.render.filepath = os.path.join(HERE, "apercu_etages.png")
scene.view_settings.view_transform = "Standard"
bpy.ops.render.render(write_still=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "microwave_tower_props.blend"))
print("MWA_RESULT", json.dumps({"boxes": stats, "total": sum(stats.values())}))
