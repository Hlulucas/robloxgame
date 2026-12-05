# Blender 5.x, headless:  blender --background --python objets_stud.py -- <out folder> [key key ...]
# Toolbox shared by the stud models: simple closed shapes, then cut into cubes.
# Units: 1 unit = 1 cube, about 30 cubes for the biggest side. Z up, the front looks at -Y.
# Every part is a closed mesh with a mode: add (solid colour), sub (hole), paint (recolours what is already there).
import bpy, sys, os, math
import numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, ONLY = argv[0], set(argv[1:])
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)

G, GD, GL = "ffc81e", "e0900c", "fff0a0"            # gold, dark gold, pale gold
S, SD, K, BL = "b9c6d8", "7486a3", "3a3a46", "20202a"  # silver, steel, dark, black
W, R, B, C, GR = "f4f6fa", "e8222a", "2f7bff", "5ac8ff", "2ed34a"
P, O, Y, BR, BRD = "9b30e0", "ff8a1e", "ffd21e", "a8642f", "6b4230"
FEU = "ffe14b"                                     # becomes Neon in Roblox (installer)

parts = []
COL = None


def mat(hx):
    m = bpy.data.materials.get(hx)
    if not m:
        m = bpy.data.materials.new(hx)
        c = [int(hx[i:i + 2], 16) / 255 for i in (0, 2, 4)]
        m.diffuse_color = (*[x ** 2.2 for x in c], 1)
    return m


def reg(verts, faces, col, mode):
    me = bpy.data.meshes.new("m")
    me.from_pydata([tuple(v) for v in verts], [], faces)
    me.validate()
    ob = bpy.data.objects.new("%s_%02d_%s" % (COL.name, len(parts), mode), me)
    COL.objects.link(ob)
    if col:
        me.materials.append(mat(col))
    if mode == "sub":
        ob.display_type = "WIRE"; ob.hide_render = True
    parts.append((ob, col, mode))
    return ob


AX = {"z": Matrix.Identity(3), "y": Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0))), "x": Matrix(((0, 0, 1), (0, 1, 0), (-1, 0, 0)))}


def box(x0, x1, y0, y1, z0, z1, col=None, mode="add", b=0.0):
    """box, b = corner cut seen from the front (chamfer in the XZ plane)"""
    if b:
        return prism([(x0 + b, z0), (x1 - b, z0), (x1, z0 + b), (x1, z1 - b), (x1 - b, z1), (x0 + b, z1), (x0, z1 - b), (x0, z0 + b)], y0, y1, col, mode)
    return prism([(x0, z0), (x1, z0), (x1, z1), (x0, z1)], y0, y1, col, mode)


def prism(pts, y0, y1, col=None, mode="add"):
    """2D outline in the XZ plane, extruded along Y"""
    n = len(pts)
    v = [(x, y0, z) for x, z in pts] + [(x, y1, z) for x, z in pts]
    f = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))] + [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)]
    return reg(v, f, col, mode)


def lathe(prof, col=None, mode="add", loc=(0, 0, 0), axis="z", seg=40, a0=0.0):
    """closed outline (radius, height) turned around an axis"""
    v, f, n = [], [], len(prof)
    M, L = AX[axis], Vector(loc)
    for s in range(seg):
        a = 2 * math.pi * s / seg + a0
        for r, h in prof:
            v.append(M @ Vector((max(r, 1e-4) * math.cos(a), max(r, 1e-4) * math.sin(a), h)) + L)
    for s in range(seg):
        t = (s + 1) % seg
        for i in range(n):
            j = (i + 1) % n
            f.append((s * n + i, t * n + i, t * n + j, s * n + j))
    return reg(v, f, col, mode)


def cyl(r, h0, h1, col=None, mode="add", loc=(0, 0, 0), axis="z", r2=None, seg=40, a0=0.0):
    return lathe([(0, h0), (r, h0), (r if r2 is None else r2, h1), (0, h1)], col, mode, loc, axis, seg, a0)


def ball(r, loc, col=None, mode="add", sc=(1, 1, 1)):
    ob = lathe([(r * math.sin(math.pi * i / 16), -r * math.cos(math.pi * i / 16)) for i in range(17)], col, mode)
    for v in ob.data.vertices:
        v.co = Vector((v.co.x * sc[0], v.co.y * sc[1], v.co.z * sc[2])) + Vector(loc)
    return ob


def ring(Rr, r, loc, axis, col=None, mode="add"):
    return lathe([(Rr + r * math.cos(2 * math.pi * i / 14), r * math.sin(2 * math.pi * i / 14)) for i in range(14)], col, mode, loc, axis)


def tube(pts, r, col=None, mode="add", seg=12):
    """round tube along a list of points (r: number, or one radius per point), closed at both ends"""
    pts = [Vector(p) for p in pts]
    rad = r if isinstance(r, (list, tuple)) else [r] * len(pts)
    v, f = [], []
    up = None
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        if up is None:
            up = t.orthogonal().normalized()
        up = (up - t * up.dot(t)).normalized()
        sd = t.cross(up)
        for s in range(seg):
            a = 2 * math.pi * s / seg
            v.append(p + (up * math.cos(a) + sd * math.sin(a)) * rad[i])
    for i in range(len(pts) - 1):
        for s in range(seg):
            t = (s + 1) % seg
            f.append((i * seg + s, i * seg + t, (i + 1) * seg + t, (i + 1) * seg + s))
    f += [tuple(range(seg - 1, -1, -1)), tuple(range((len(pts) - 1) * seg, len(pts) * seg))]
    return reg(v, f, col, mode)


def arc(cx, cz, r, a0, a1, n=20):
    return [(cx + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cz + r * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]


def star(cx, cz, r, k=0.45, n=5):
    return [(cx + math.sin(i * math.pi / n) * r * (1 if i % 2 == 0 else k), cz + math.cos(i * math.pi / n) * r * (1 if i % 2 == 0 else k)) for i in range(2 * n)]


def bolt(cx, cz, r):
    return [(cx + x * r, cz + z * r) for x, z in ((0.25, 1), (-0.6, -0.1), (-0.05, -0.1), (-0.25, -1), (0.6, 0.15), (0.05, 0.15))]



def inside(bvh, p, d):
    n, o = 0, p
    for _ in range(24):
        loc, nor, idx, dist = bvh.ray_cast(o, d)
        if loc is None:
            break
        n += 1
        o = loc + d * 1e-4
    return n % 2 == 1


DIR = Vector((0.0131, 0.0217, 1)).normalized()


def voxels():
    lo, hi = Vector((1e9,) * 3), Vector((-1e9,) * 3)
    for ob, c, m in parts:
        if m == "add":
            for v in ob.data.vertices:
                for i in range(3):
                    lo[i] = min(lo[i], v.co[i]); hi[i] = max(hi[i], v.co[i])
    lo = [math.floor(x + 0.02) for x in lo]; hi = [math.ceil(x - 0.02) for x in hi]
    dim = [hi[i] - lo[i] for i in range(3)]
    g = np.full(dim, -1, np.int16)
    pal = []
    for ob, c, m in parts:
        me = ob.data
        bvh = BVHTree.FromPolygons([v.co for v in me.vertices], [tuple(p.vertices) for p in me.polygons])
        a = [max(0, math.floor(min(v.co[i] for v in me.vertices)) - lo[i]) for i in range(3)]
        b = [min(dim[i], math.ceil(max(v.co[i] for v in me.vertices)) - lo[i]) for i in range(3)]
        if c and c not in pal:
            pal.append(c)
        mid = Vector([(min(v.co[i] for v in me.vertices) + max(v.co[i] for v in me.vertices)) / 2 for i in range(3)])
        for x in range(a[0], b[0]):
            for y in range(a[1], b[1]):
                for z in range(a[2], b[2]):
                    cur = g[x, y, z]
                    if m != "add" and cur < 0:
                        continue
                    q = Vector((x + lo[0] + 0.5, y + lo[1] + 0.5, z + lo[2] + 0.5))
                    q += Vector([(0.03 if mid[i] > q[i] + 1e-6 else -0.03 if mid[i] < q[i] - 1e-6 else 0.004) for i in range(3)])
                    if inside(bvh, q, DIR):
                        g[x, y, z] = -1 if m == "sub" else pal.index(c)
    # Blender (x, y, z up, front -y)  ->  (x, y up, z front)
    return np.transpose(g, (0, 2, 1))[:, :, ::-1], pal



def shade(g, pal, rules):
    """soft cartoon light: cubes with air above take the light colour, cubes with air below take the dark one"""
    pal = list(pal)
    air = np.pad(g < 0, ((0, 0), (1, 1), (0, 0)), constant_values=True)
    up, dn = air[:, 2:, :], air[:, :-2, :]
    up2 = np.pad(g < 0, ((0, 0), (0, 2), (0, 0)), constant_values=True)[:, 2:, :]
    out = g.copy()
    for base, (light, dark) in rules.items():
        if base not in pal:
            continue
        b = g == pal.index(base)
        for c in (light, dark):
            if c not in pal:
                pal.append(c)
        out[b & dn] = pal.index(dark)
        out[b & (up | up2)] = pal.index(light)
    return out, pal


def leaf(o, ang, length, width, col, lift=2.6, drop=6.0, th=0.9, n=9):
    """palm leaf: a curved, tapered strip"""
    o, d = Vector(o), Vector((math.cos(ang), math.sin(ang), 0))
    sd = Vector((-d.y, d.x, 0))
    v, f = [], []
    for i in range(n + 1):
        t = i / n
        c = o + d * (length * t) + Vector((0, 0, lift * math.sin(math.pi * min(t * 1.1, 1)) - drop * t * t))
        w = width * (0.35 + 0.65 * math.sin(math.pi * (0.12 + 0.80 * t)))
        v += [c + sd * w - Vector((0, 0, th)), c - sd * w - Vector((0, 0, th)), c - sd * w * 0.7 + Vector((0, 0, th)), c + sd * w * 0.7 + Vector((0, 0, th))]
    for i in range(n):
        for k in range(4):
            q = (k + 1) % 4
            f.append((i * 4 + k, i * 4 + q, i * 4 + 4 + q, i * 4 + 4 + k))
    f += [(3, 2, 1, 0), (n * 4, n * 4 + 1, n * 4 + 2, n * 4 + 3)]
    return reg(v, f, col, "add")


def slab(ang, half, length, z0, z1, col, mode="paint"):
    """thin vertical slab through the middle, turned by ang (stripes)"""
    ob = box(-length, length, -half, half, z0, z1, col, mode)
    M = Matrix.Rotation(ang, 3, "Z")
    for p in ob.data.vertices:
        p.co = M @ p.co
    return ob


def run(items, name):
    global COL, parts
    for i, (key, (fn, size, rules)) in enumerate(items.items()):
        if ONLY and key not in ONLY:
            continue
        COL = bpy.data.collections.new(key); bpy.context.scene.collection.children.link(COL)
        parts = []
        fn()
        g, pal = voxels()
        g, pal = shade(g, pal, rules)
        np.savez_compressed(os.path.join(OUT, key + ".npz"), g=g, pal=np.array(pal), name=key, size=size)
        print("DECOR", key, g.shape, int((g >= 0).sum()), "studs %.0fx%.0fx%.0f" % tuple(d * size for d in g.shape), flush=True)
        for ob, c, m in parts:
            ob.location = ((i % 6) * 60, (i // 6) * 60, 0)
    if not ONLY:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, name + ".blend"), compress=True)
