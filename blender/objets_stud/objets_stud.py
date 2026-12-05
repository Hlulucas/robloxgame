# Blender 5.x, headless:  blender --background --python objets_stud.py -- <out folder> [key key ...]
# The 22 remaining items of Microwave Anything, chunky and colourful, then cut into cubes (one .npz per item).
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


# ------------------------------------------------------------------ the items
def fourchette():
    box(-2.5, 2.5, -2, 2, 0, 12, C, b=1.5)
    box(-1.5, 1.5, -1.5, 1.5, 12, 16, S)
    prism([(-2, 14), (2, 14), (7, 18), (7, 20), (-7, 20), (-7, 18)], -2, 2, S)
    for x0, x1 in ((-7, -4), (-1.5, 1.5), (4, 7)):
        box(x0, x1, -2, 2, 19, 30, S)


def cuillere():
    box(-2.5, 2.5, -2, 2, 0, 12, GR, b=1.5)
    box(-1.5, 1.5, -1.5, 1.5, 12, 18, S)
    ball(1, (0, 0, 22), S, sc=(7, 3, 8.2))
    ball(1, (0, -2.2, 22), SD, "paint", sc=(5.6, 2.2, 6.8))
    ball(1, (0, -3.4, 22), None, "sub", sc=(5.2, 2.2, 6.4))


def canette():
    cyl(7, 0, 2, S, r2=8)
    cyl(8, 2, 25, R)
    cyl(8, 25, 28, S, r2=6.5)
    cyl(5, 27, 29, None, "sub")
    box(-1.5, 1.5, -3, 2, 27, 28.6, SD)
    prism(bolt(0, 13.5, 9), -9, -3, W, "paint")
    prism(bolt(0, 13.5, 9), 3, 9, W, "paint")


def cle():
    cyl(8, -2.5, 2.5, G, loc=(0, 0, 22), axis="y")
    cyl(3.6, -4, 4, None, "sub", loc=(0, 0, 22), axis="y")
    box(-2, 2, -2, 2, 0, 15, G)
    box(2, 7, -2, 2, 0, 3, G); box(2, 6, -2, 2, 5, 8, G)
    box(-3.5, 3.5, -3, 3, 12, 15, GD)
    ball(2.4, (0, -2.6, 28.6 - 1), R); ball(2.4, (0, 2.6, 28.6 - 1), R)


def boulon():
    cyl(5, 1, 20, S); cyl(3.5, 0, 1, S)
    for z in (2, 5.5, 9, 12.5):
        cyl(6.3, z, z + 1.6, SD)
    cyl(9, 17, 19, Y)
    cyl(10, 19, 25, B, seg=6)
    cyl(10, 25, 27, B, r2=7.5, seg=6)
    cyl(4.5, 25.5, 27.2, W, "paint")


def piece():
    cyl(14, -3, 3, G, axis="y")
    cyl(11.3, -4, -2, None, "sub", axis="y"); cyl(11.3, 2, 4, None, "sub", axis="y")
    cyl(11.3, -2.1, 2.1, GD, "paint", axis="y")
    prism(star(0, 0, 9, 0.5), -3, 3, GL)


def ressort():
    cyl(8.5, 0, 3, O); cyl(8.5, 27, 30, O)
    n = 150
    tube([(6.6 * math.cos(2 * math.pi * 3.5 * i / n), 6.6 * math.sin(2 * math.pi * 3.5 * i / n), 2.5 + 25 * i / n) for i in range(n + 1)], 1.75, S)


def cle_molette():
    box(-3, 3, -2.5, 2.5, 0, 17, R, b=1.5)
    cyl(1.4, -4, 4, None, "sub", loc=(0, 0, 3.5), axis="y")
    box(-1, 1, -3.4, 3.4, 7, 15, W)
    cyl(8, -2.5, 2.5, S, loc=(0, 0, 22), axis="y")
    prism([(-2.6, 21), (2.6, 21), (4.2, 32), (-4.2, 32)], -4, 4, None, "sub")
    cyl(1.8, -3.5, 3.5, Y, loc=(0, 0, 17.8), axis="y")


def marteau():
    box(-2, 2, -2, 2, 0, 24, BR)
    box(-2.6, 2.6, -2.6, 2.6, 0, 9, R, b=1)
    box(-5, 5, -4, 4, 20, 28, S, b=1)
    cyl(3, 5, 8, SD, loc=(0, 0, 24), axis="x"); cyl(4.6, 8, 12, S, loc=(0, 0, 24), axis="x")
    prism([(-5, 27.5), (-5, 21.5), (-9, 22), (-13, 19), (-14, 20.5), (-10, 26)], -3.5, 3.5, S)
    box(-15, -8, -0.9, 0.9, 17, 28, None, "sub")


def fer_a_cheval():
    prism(arc(0, 13, 13, -235, 55, 34) + arc(0, 13, 7.6, 55, -235, 34), -2.5, 2.5, SD)
    for a in (-200, -165, -130, -50, -15, 20):
        x, z = 10.4 * math.cos(math.radians(a)), 13 + 10.4 * math.sin(math.radians(a))
        cyl(1.3, -3, 3, BL, "paint", loc=(x, 0, z), axis="y")
    for s in (-1, 1):
        box(s * 8.2 - 2.8, s * 8.2 + 2.8, -3, 3, 21, 25.5, R)


def poele():
    cyl(11, -3, 3, K, loc=(0, 0, 19), axis="y")
    cyl(9.2, -4, -0.6, None, "sub", loc=(0, 0, 19), axis="y")
    ball(1, (-1, -1, 19.5), W, sc=(6.2, 1.9, 5)); ball(1, (2.5, -1, 16.5), W, sc=(4.4, 1.9, 3.8)); ball(1, (1.5, -1, 22), W, sc=(3.8, 1.9, 3.6))
    ball(2.9, (0, -2, 19.2), Y)
    box(-1.8, 1.8, -1.8, 1.8, 0, 9, R, b=1)
    box(-1.4, 1.4, -1.4, 1.4, 8, 10, S)


def cadenas():
    box(-10.5, 10.5, -5, 5, 0, 17, G, b=2)
    box(-8, 8, -6, -4, 2.5, 14.5, P, b=1.5); box(-8, 8, 4, 6, 2.5, 14.5, P, b=1.5)
    cyl(4.6, -7, 7, G, loc=(0, 0, 8.6), axis="y")
    cyl(1.9, -8, 8, BL, "paint", loc=(0, 0, 9.8), axis="y"); box(-1, 1, -8, 8, 5.4, 9, BL, "paint")
    tube([(-6.6, 0, 15), (-6.6, 0, 22)] + [(x, 0, z) for x, z in arc(0, 22.5, 6.6, 180, 0, 18)] + [(6.6, 0, 22), (6.6, 0, 15)], 2.2, S)
    for x in (-8.6, 8.6):
        for y in (-5, 5):
            ball(1.7, (x, y, 15.2), C)


def cloche():
    lathe([(0, 4), (11, 4), (11.5, 6), (8.6, 10), (7.2, 17), (5.6, 23), (3, 25.5), (0, 25.5)], G)
    cyl(9.4, 4, 9, None, "sub", r2=6)
    cyl(12, 9.6, 11.4, GD, "paint"); cyl(13, 4, 5.6, GD, "paint")
    ball(3, (0, 0, 3.2), K); cyl(1, 4, 12, K)
    ring(2.6, 1.2, (0, 0, 27), "y", GD)
    for s in (-1, 1):
        prism([(0, 21.5), (s * 7, 25), (s * 7, 18)], -7.4, -4.4, R)
    ball(2, (0, -6.4, 21.5), R)


def coffre():
    F, FL = "4773b8", "78a4e6"
    box(-12, 12, -9, 9, 2, 26, F, b=1.5)
    for x in (-9, 9):
        for y in (-6, 6):
            box(x - 2, x + 2, y - 2, y + 2, 0, 2.5, K)
    box(-10, 10, -10.5, -8, 4, 24, FL, b=1.5)
    ring(4.6, 1.2, (-1, -12.2, 13.5), "y", G)
    for a in (45, 135):
        d = Vector((math.cos(math.radians(a)), 0, math.sin(math.radians(a)))) * 6.6
        tube([Vector((-1, -12.2, 13.5)) - d, Vector((-1, -12.2, 13.5)) + d], 1.05, G)
    cyl(1.6, 9, 12.5, GD, loc=(-1, 0, 13.5), axis="y") if False else tube([(-1, -9, 13.5), (-1, -13.4, 13.5)], 2, R)
    for z in (7, 18):
        box(9, 12.6, -11, -8, z, z + 3.5, G)
    box(-8, -4, -11.4, -10, 20, 22, GR)


def aimant():
    prism(arc(0, 18, 12, 0, 180, 26) + [(-12, 0), (-5, 0)] + arc(0, 18, 5, 180, 0, 18) + [(5, 0), (12, 0)], -3.5, 3.5, R)
    box(-13, -4, -5, 5, 0, 6, W, "paint"); box(4, 13, -5, 5, 0, 6, W, "paint")
    prism(bolt(0, 7, 6), -1.5, 1.5, Y)


def engrenage():
    pts, n = [], 8
    for i in range(n):
        a = 2 * math.pi * i / n
        for da, r in ((-0.30, 11), (-0.19, 15), (0.19, 15), (0.30, 11)):
            pts.append((math.sin(a + da) * r, math.cos(a + da) * r))
    prism(pts, -3, 3, G)
    cyl(8, -4, 4, B, axis="y")
    cyl(5.4, -5, 5, G, axis="y")
    cyl(2.6, -6, 6, None, "sub", axis="y")


def bouilloire():
    T = "16b8a6"
    lathe([(0, 0), (9, 0), (11, 4), (10.4, 10), (7.4, 16), (5, 18), (0, 18)], T)
    cyl(12, 0, 2, K, "paint")
    cyl(5.6, 17.5, 19.5, K); ball(2.3, (0, 0, 21), R)
    tube([(8, 0, 6), (12, 0, 10), (14.5, 0, 16)], [3, 2.6, 2], T); tube([(14.2, 0, 15.5), (14.9, 0, 17.5)], 2.4, K)
    tube([(-8.5, 0, 13)] + [(x, 0, z) for x, z in arc(0, 17, 9.5, 170, 10, 18)] + [(8.5, 0, 13)], 1.6, K)


def lanterne():
    cyl(8.5, 0, 3, K, seg=8, a0=math.pi / 8); cyl(7, 3, 4.5, G, seg=8, a0=math.pi / 8)
    cyl(5.6, 4, 19, FEU, seg=8, a0=math.pi / 8)
    for a in range(4):
        x, y = 6 * math.cos(math.pi / 4 + a * math.pi / 2), 6 * math.sin(math.pi / 4 + a * math.pi / 2)
        box(x - 1.1, x + 1.1, y - 1.1, y + 1.1, 4, 19.5, K)
    cyl(7, 18.5, 20, G, seg=8, a0=math.pi / 8)
    cyl(9, 20, 25, K, r2=3, seg=8, a0=math.pi / 8)
    ring(2.8, 1.1, (0, 0, 27), "y", G)


def trophee():
    box(-7.5, 7.5, -6, 6, 0, 4, BRD, b=1); box(-5.5, 5.5, -4.5, 4.5, 4, 6, G)
    box(-3.5, 3.5, -7, -5, 1, 3.2, G)
    lathe([(0, 6), (4, 6), (2, 8.5), (2, 11), (6, 13), (9.6, 18), (10.6, 28), (8.6, 28), (7.8, 19), (4.5, 15), (0, 14.5)], G)
    lathe([(9, 26), (12, 26), (12, 28), (9, 28)], GL)
    for s in (-1, 1):
        ring(4.2, 1.5, (s * 11.2, 0, 21), "y", GD)
    prism(star(0, 21.5, 7.5, 0.48), -12, -6, W)
    lathe([(0, 14), (6.6, 17), (8.4, 24), (0, 24)], P)


def lampe():
    lathe([(0, 0), (6, 0), (5, 1.6), (2.6, 3), (3.4, 5), (0, 5)], GD)
    ball(1, (0, 0, 9), G, sc=(10, 6.5, 5.2))
    cyl(12, 8.2, 9.8, GD, "paint")
    lathe([(0, 13), (4.6, 13), (2.4, 16), (0, 16)], G); ball(1.7, (0, 0, 17), R)
    tube([(7, 0, 8.5), (11, 0, 10), (14, 0, 13.5)], [3.2, 2.5, 2], G)
    ring(3.6, 1.3, (-11.6, 0, 9.5), "y", GD)
    for x, z, r in ((14, 16.5, 2.3), (14.6, 19, 2.8), (12.4, 22, 3.4)):
        ball(r, (x, 0, z), P)
    ball(1, (8, 0, 26.5), P, sc=(6.6, 5, 5.6))
    for x in (5.8, 10):
        ball(1.9, (x, -4.2, 27.4), W); ball(1, (x + 0.2, -5.9, 27.2), BL)


def enclume():
    A, AL = "4e5a74", "8494b4"
    box(-9, 9, -6, 6, 0, 4, A, b=1); prism([(-8, 4), (8, 4), (4.5, 8), (4.5, 12), (9, 15), (-9, 15), (-4.5, 12), (-4.5, 8)], -4.5, 4.5, A)
    box(-9, 12, -5.5, 5.5, 14, 21, A)
    cyl(5, 0, 8.5, A, loc=(-8, 0, 17.6), axis="x", r2=0.6) if False else tube([(-7, 0, 17.4), (-12, 0, 18.4), (-17, 0, 19.6)], [4.4, 3.2, 1], A)
    box(-9, 12, -5.5, 5.5, 19.4, 21, AL, "paint")
    box(-6, 9, -1.8, 1.8, 21, 24, FEU); box(5, 9, -1.8, 1.8, 21, 24, O)


def couronne():
    lathe([(9, 0), (12, 0), (12, 10), (9, 10)], G)
    lathe([(9, 0), (12.8, 0), (12.8, 3), (9, 3)], GD)
    cyl(9.4, 1, 8, P)
    for i in range(8):
        a = 2 * math.pi * i / 8 + math.pi / 2
        x, y = 10.5 * math.cos(a), 10.5 * math.sin(a)
        cyl(4, 7, 17 if i % 2 == 0 else 14.5, G, loc=(x, y, 0), r2=0.8, seg=14)
        ball(1.9, (x, y, 18 if i % 2 == 0 else 15.5), [R, B][i % 2])
    for i in range(8):
        a = 2 * math.pi * i / 8 + math.pi / 2
        ball(1.7, (12 * math.cos(a), 12 * math.sin(a), 6.4), [C, R][i % 2])


ITEMS = {"1-1": fourchette, "1-2": cuillere, "1-3": canette, "1-4": cle, "2-1": boulon, "2-2": piece, "2-3": ressort, "2-4": cle_molette,
         "3-1": marteau, "3-2": fer_a_cheval, "3-3": poele, "3-5": cadenas, "4-1": cloche, "4-2": coffre, "4-3": aimant, "4-4": engrenage,
         "5-1": bouilloire, "5-3": lanterne, "5-5": trophee, "6-1": lampe, "6-2": enclume, "6-3": couronne}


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


for i, (key, fn) in enumerate(ITEMS.items()):
    if ONLY and key not in ONLY:
        continue
    COL = bpy.data.collections.new("%s %s" % (key, fn.__name__)); bpy.context.scene.collection.children.link(COL)
    parts = []
    fn()
    g, pal = voxels()
    np.savez_compressed(os.path.join(OUT, key + ".npz"), g=g, pal=np.array(pal), name=fn.__name__)
    print("OBJET", key, fn.__name__, g.shape, int((g >= 0).sum()))
    for ob, c, m in parts:          # laid out on a grid in the master file
        ob.location = ((i % 6) * 40, (i // 6) * 40, 0)
if not ONLY:
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "objets_stud.blend"), compress=True)
