# Microwave Anything! -- voxel props built in Blender, exported as greedy-merged boxes for Roblox Parts.
# 1 Blender unit = 1 stud. Every model sits on z=0 (Blender Z up), centred on x=y=0.
import bpy, bmesh, math, json, os, random
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

OUT = os.environ.get("MWA_OUT", r"C:\\tmp\\mwa")
os.makedirs(OUT, exist_ok=True)
rng = random.Random(7)

# ------------------------------------------------------------------ scene reset
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
for c in list(bpy.data.collections):
    bpy.data.collections.remove(c)
scene = bpy.context.scene

def coll(name):
    c = bpy.data.collections.get(name) or bpy.data.collections.new(name)
    if c.name not in scene.collection.children:
        scene.collection.children.link(c)
    return c

_mats = {}
def mat(hexs):
    m = _mats.get(hexs)
    if m:
        return m
    m = bpy.data.materials.new("C_" + hexs)
    m.use_nodes = True
    r, g, b = (int(hexs[i:i + 2], 16) / 255 for i in (0, 2, 4))
    lin = lambda c: c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (lin(r), lin(g), lin(b), 1)
    bsdf.inputs["Roughness"].default_value = 0.65
    m.diffuse_color = (lin(r), lin(g), lin(b), 1)
    _mats[hexs] = m
    return m

def _fix_normals(me):
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()

def mesh_obj(name, verts, faces, color, collection, solid=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    me.update()
    _fix_normals(me)
    o = bpy.data.objects.new(name, me)
    collection.objects.link(o)
    o.data.materials.append(mat(color))
    o["solid"] = solid
    o["color"] = color
    return o

def bm_obj(name, bm, color, collection, solid=True, matrix=None):
    if matrix is not None:
        bmesh.ops.transform(bm, matrix=matrix, verts=bm.verts)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    collection.objects.link(o)
    o.data.materials.append(mat(color))
    o["solid"] = solid
    o["color"] = color
    return o

def sphere(name, c, r, color, col, scale=(1, 1, 1), noise=0.0, seg=16):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=seg // 2 + 2, radius=r)
    for v in bm.verts:
        if noise:
            v.co *= 1 + rng.uniform(-noise, noise)
        v.co = Vector((v.co.x * scale[0], v.co.y * scale[1], v.co.z * scale[2])) + Vector(c)
    return bm_obj(name, bm, color, col)

def box(name, c, s, color, col, rot=None):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    m = Matrix.Translation(Vector(c)) @ (rot or Matrix.Identity(4)) @ Matrix.Diagonal((s[0], s[1], s[2], 1))
    return bm_obj(name, bm, color, col, matrix=m)

def cyl(name, c, r1, r2, h, color, col, seg=16, rot=None, caps=True):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=caps, cap_tris=False, segments=seg, radius1=r1, radius2=r2, depth=h)
    m = Matrix.Translation(Vector(c)) @ (rot or Matrix.Identity(4)) @ Matrix.Translation((0, 0, h / 2))
    return bm_obj(name, bm, color, col, matrix=m, solid=caps)

def tube(name, pts, radii, color, col, seg=10):
    """closed tube along a polyline (trunks, ropes, handles)."""
    verts, faces = [], []
    n = len(pts)
    for i, p in enumerate(pts):
        p = Vector(p)
        t = (Vector(pts[min(i + 1, n - 1)]) - Vector(pts[max(i - 1, 0)])).normalized()
        a = t.orthogonal().normalized()
        b = t.cross(a).normalized()
        for k in range(seg):
            ang = 2 * math.pi * k / seg
            verts.append(p + (a * math.cos(ang) + b * math.sin(ang)) * radii[i])
    for i in range(n - 1):
        for k in range(seg):
            k2 = (k + 1) % seg
            faces.append((i * seg + k, i * seg + k2, (i + 1) * seg + k2, (i + 1) * seg + k))
    verts.append(Vector(pts[0])); verts.append(Vector(pts[-1]))
    c0, c1 = len(verts) - 2, len(verts) - 1
    for k in range(seg):
        k2 = (k + 1) % seg
        faces.append((c0, k2, k))
        faces.append((c1, (n - 1) * seg + k, (n - 1) * seg + k2))
    return mesh_obj(name, verts, faces, color, col, solid=True)

def ribbon(name, pts, widths, color, col, fold=0.25, thick=0.35):
    """thick leaf strip along a path (palm fronds). width is horizontal, perpendicular to the path."""
    verts, faces = [], []
    n = len(pts)
    for i, p in enumerate(pts):
        p = Vector(p)
        t = (Vector(pts[min(i + 1, n - 1)]) - Vector(pts[max(i - 1, 0)])).normalized()
        side = t.cross(Vector((0, 0, 1)))
        side = side.normalized() if side.length > 1e-4 else Vector((1, 0, 0))
        up = side.cross(t).normalized()
        w = widths[i]
        for sgn in (-1, 1):
            for dz in (-thick / 2, thick / 2):
                verts.append(p + side * sgn * w / 2 - up * fold * w + up * dz)
        verts.append(p + up * thick / 2)
        verts.append(p - up * thick / 2)
    # 6 verts per slice: [-side low, -side high, +side low, +side high, ridge high, ridge low]
    for i in range(n - 1):
        a, b = i * 6, (i + 1) * 6
        for (p0, p1) in ((1, 4), (4, 3), (2, 5), (5, 0), (0, 1), (3, 2)):
            faces.append((a + p0, a + p1, b + p1, b + p0))
    faces.append(tuple(range(5, -1, -1)))
    faces.append(tuple((n - 1) * 6 + k for k in range(6)))
    return mesh_obj(name, verts, faces, color, col, solid=False)

def bezier(p0, p1, p2, p3, n):
    out = []
    for i in range(n):
        t = i / (n - 1)
        u = 1 - t
        out.append(tuple(u ** 3 * Vector(p0) + 3 * u * u * t * Vector(p1) + 3 * u * t * t * Vector(p2) + t ** 3 * Vector(p3)))
    return out

# ------------------------------------------------------------------ voxeliser + greedy merge
RAY_DIR = Vector((1.0, 0.0137, 0.0071)).normalized()
def voxelize(objs, v, color_fn=None):
    """objs drawn in order (later wins). returns {(i,j,k): hex} with k = up (Blender Z)."""
    dg = bpy.context.evaluated_depsgraph_get()
    grid = {}
    for o in objs:
        bvh = BVHTree.FromObject(o, dg)
        mn = Vector((min(c[0] for c in o.bound_box), min(c[1] for c in o.bound_box), min(c[2] for c in o.bound_box)))
        mx = Vector((max(c[0] for c in o.bound_box), max(c[1] for c in o.bound_box), max(c[2] for c in o.bound_box)))
        mn = o.matrix_world @ mn; mx = o.matrix_world @ mx
        lo = [math.floor(min(mn[a], mx[a]) / v) - 1 for a in range(3)]
        hi = [math.ceil(max(mn[a], mx[a]) / v) + 1 for a in range(3)]
        solid = bool(o.get("solid", True))
        thr = v * (0.38 if solid else 0.62)
        for i in range(lo[0], hi[0] + 1):
            for j in range(lo[1], hi[1] + 1):
                for k in range(max(lo[2], 0), hi[2] + 1):
                    p = Vector(((i + 0.5) * v, (j + 0.5) * v, (k + 0.5) * v))
                    loc, nor, idx, dist = bvh.find_nearest(p)
                    if loc is None:
                        continue
                    inside = False
                    if solid and dist > thr:
                        # ray parity: odd number of crossings along a skewed ray = inside
                        cnt, origin = 0, p.copy()
                        for _ in range(32):
                            hit = bvh.ray_cast(origin, RAY_DIR, 1e4)
                            if hit[0] is None:
                                break
                            cnt += 1
                            origin = hit[0] + RAY_DIR * 1e-4
                        inside = (cnt % 2) == 1
                    if inside or dist <= thr:
                        col = o["color"]
                        if color_fn:
                            col = color_fn(o, i, j, k, col) or col
                        grid[(i, j, k)] = col
    return grid

def greedy(grid):
    left = dict(grid)
    boxes = []
    for key in sorted(grid.keys(), key=lambda t: (t[2], t[1], t[0])):
        if key not in left:
            continue
        c = left[key]
        i0, j0, k0 = key
        i1 = i0
        while (i1 + 1, j0, k0) in left and left[(i1 + 1, j0, k0)] == c:
            i1 += 1
        j1 = j0
        while all((i, j1 + 1, k0) in left and left[(i, j1 + 1, k0)] == c for i in range(i0, i1 + 1)):
            j1 += 1
        k1 = k0
        while all((i, j, k1 + 1) in left and left[(i, j, k1 + 1)] == c for i in range(i0, i1 + 1) for j in range(j0, j1 + 1)):
            k1 += 1
        for i in range(i0, i1 + 1):
            for j in range(j0, j1 + 1):
                for k in range(k0, k1 + 1):
                    del left[(i, j, k)]
        boxes.append((i0, j0, k0, i1 - i0 + 1, j1 - j0 + 1, k1 - k0 + 1, c))
    return boxes

ALPHA = "0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ-_"
EXPORT = {}
PREVIEW = []

def export(name, objs, v, color_fn=None):
    grid = voxelize(objs, v, color_fn)
    boxes = greedy(grid)
    imin = min(b[0] for b in boxes); jmin = min(b[1] for b in boxes); kmin = min(b[2] for b in boxes)
    palette = []
    enc = []
    for (i, j, k, si, sj, sk, c) in boxes:
        if c not in palette:
            palette.append(c)
        vals = (i - imin, j - jmin, k - kmin, si - 1, sj - 1, sk - 1, palette.index(c))
        assert all(0 <= x < 64 for x in vals), (name, vals)
        enc.append("".join(ALPHA[x] for x in vals))
    EXPORT[name] = {"v": v, "o": [imin, jmin, kmin], "p": palette, "b": "".join(enc), "n": len(boxes), "vox": len(grid)}
    PREVIEW.append((name, v, boxes))
    return len(boxes)

# ------------------------------------------------------------------ models
SRC = coll("Sources_Lisses")

def palm(name, h, lean, n_fronds, seed, trunk_cols=("a0703c", "7d522a"), leaf_cols=("3fbf3a", "2f9e34", "5ad64a")):
    r = random.Random(seed)
    top = Vector((lean, lean * 0.35, h))
    pts = bezier((0, 0, 0), (0, 0, h * 0.4), (lean * 0.6, lean * 0.2, h * 0.8), tuple(top), 14)
    radii = [1.25 - 0.45 * (i / 13) for i in range(14)]
    objs = [tube(name + "_Tronc", pts, radii, trunk_cols[0], SRC)]
    objs[-1]["bands"] = 1
    objs.append(sphere(name + "_Coeur", tuple(top + Vector((0, 0, 0.4))), 1.3, leaf_cols[1], SRC))
    for k in range(n_fronds):
        a = 2 * math.pi * k / n_fronds + r.uniform(-0.25, 0.25)
        d = Vector((math.cos(a), math.sin(a), 0))
        L = r.uniform(7.5, 10.0)
        rise = r.uniform(1.0, 2.5)
        p0 = top + Vector((0, 0, 0.3))
        p1 = p0 + d * L * 0.35 + Vector((0, 0, rise))
        p2 = p0 + d * L * 0.75 + Vector((0, 0, rise * 0.4))
        p3 = p0 + d * L + Vector((0, 0, -r.uniform(2.5, 4.5)))
        path = bezier(tuple(p0), tuple(p1), tuple(p2), tuple(p3), 12)
        widths = [0.6 + 2.6 * math.sin(math.pi * min(1, (i / 11) * 1.15)) for i in range(12)]
        objs.append(ribbon(name + "_Palme%d" % k, path, widths, leaf_cols[k % len(leaf_cols)], SRC))
    for k in range(3):
        a = 2 * math.pi * k / 3 + 0.5
        objs.append(sphere(name + "_Coco%d" % k, tuple(top + Vector((math.cos(a) * 0.9, math.sin(a) * 0.9, -0.6))), 0.62, "6b4a2b", SRC))
    def bands(o, i, j, k, c):
        if o.get("bands"):
            return trunk_cols[(k // 1) % 2]
    return objs, bands

def parasol(name, cols):
    objs = [cyl(name + "_Mat", (0, 0, 0), 0.3, 0.3, 9.0, "f4f4f8", SRC, seg=8)]
    toile = cyl(name + "_Toile", (0, 0, 7.4), 5.6, 0.15, 2.2, cols[0], SRC, seg=32, caps=False)
    toile["stripes"] = 1
    objs.append(toile)
    objs.append(sphere(name + "_Pointe", (0, 0, 9.8), 0.45, cols[0], SRC, seg=8))
    def stripes(o, i, j, k, c):
        if o.get("stripes"):
            a = math.atan2((j + 0.5), (i + 0.5))
            return cols[int((a + math.pi) / (2 * math.pi) * 8) % 2]
    return objs, stripes

def transat(name, col):
    objs = []
    rot = Matrix.Rotation(math.radians(-32), 4, 'Y')
    objs.append(box(name + "_Dossier", (-2.1, 0, 1.5), (0.35, 2.4, 3.0), col, SRC, rot=rot))
    objs.append(box(name + "_Assise", (0.6, 0, 0.95), (4.2, 2.4, 0.35), col, SRC))
    for x in (-1.2, 2.4):
        for y in (-1.0, 1.0):
            objs.append(box(name + "_Pied", (x, y, 0.4), (0.3, 0.3, 0.8), "f4f4f8", SRC))
    def stripes(o, i, j, k, c):
        if "Pied" in o.name:
            return None
        return col if (i % 2 == 0) else "fafafc"
    return objs, stripes

def rock(name, size, seed):
    r = random.Random(seed)
    objs = []
    for k in range(3):
        c = (r.uniform(-size * .3, size * .3), r.uniform(-size * .3, size * .3), size * 0.35)
        objs.append(sphere(name + "_%d" % k, c, size * r.uniform(0.45, 0.7), "8f96a3", SRC, scale=(1, 0.85, 0.75), noise=0.18, seg=12))
    def shade(o, i, j, k, c):
        return "a6adb9" if (k > 2 and (i + j) % 3 == 0) else ("7a8190" if k == 0 else "8f96a3")
    return objs, shade

def lifeguard(name):
    objs = []
    for x in (-2.4, 2.4):
        for y in (-2.4, 2.4):
            objs.append(box(name + "_Pied", (x, y, 3.5), (0.5, 0.5, 7.0), "f4f4f8", SRC))
    objs.append(box(name + "_Plateforme", (0, 0, 7.2), (6.4, 6.4, 0.5), "c98d5a", SRC))
    objs.append(box(name + "_Cabine", (0, 0.6, 9.2), (5.4, 4.6, 3.6), "e8453c", SRC))
    objs.append(box(name + "_Fenetre", (0, -1.75, 9.6), (3.6, 0.3, 1.6), "bfe8ff", SRC))
    objs.append(box(name + "_Toit", (0, 0.4, 11.4), (7.0, 6.6, 0.6), "fafafc", SRC))
    objs.append(box(name + "_Toit2", (0, 0.4, 11.9), (4.6, 4.4, 0.5), "e8453c", SRC))
    for k in range(7):
        objs.append(box(name + "_Echelon", (0, -4.2 + 0.0, 0.6 + k * 1.0), (1.8, 0.3, 0.25), "c98d5a", SRC, rot=Matrix.Rotation(math.radians(0), 4, 'X')))
    for x in (-0.9, 0.9):
        objs.append(box(name + "_Montant", (x, -4.2, 3.6), (0.3, 0.3, 7.2), "c98d5a", SRC))
    objs.append(box(name + "_Drapeau", (2.6, 2.6, 13.6), (0.2, 0.2, 3.4), "f4f4f8", SRC))
    objs.append(box(name + "_Fanion", (2.6, 3.4, 14.6), (0.2, 1.6, 1.0), "ffd43b", SRC))
    def stripes(o, i, j, k, c):
        if "Cabine" in o.name:
            return "e8453c" if (k % 2 == 0) else "fafafc"
    return objs, stripes

def buoy(name):
    objs = [cyl(name + "_Corps", (0, 0, 0), 1.6, 1.2, 2.4, "e8453c", SRC), cyl(name + "_Mat", (0, 0, 2.4), 0.25, 0.25, 2.4, "fafafc", SRC),
            sphere(name + "_Lampe", (0, 0, 5.1), 0.5, "ffd43b", SRC)]
    def stripes(o, i, j, k, c):
        if "Corps" in o.name:
            return "fafafc" if (k % 2 == 1) else "e8453c"
    return objs, stripes

def boat(name):
    objs = []
    hull = []
    L, Wd = 12.0, 4.6
    for s in range(9):
        t = s / 8
        x = -L / 2 + L * t
        w = Wd / 2 * (1 - (2 * t - 1) ** 4) + 0.05
        hull.append((x, w))
    verts = []
    for (x, w) in hull:
        verts += [Vector((x, -w, 2.2)), Vector((x, w, 2.2)), Vector((x, w * 0.6, 0.0)), Vector((x, -w * 0.6, 0.0))]
    faces = []
    for s in range(len(hull) - 1):
        a, b = s * 4, (s + 1) * 4
        for (p, q) in ((0, 1), (1, 2), (2, 3), (3, 0)):
            faces.append((a + p, a + q, b + q, b + p))
    faces.append((3, 2, 1, 0)); n = len(hull) - 1
    faces.append((n * 4, n * 4 + 1, n * 4 + 2, n * 4 + 3))
    objs.append(mesh_obj(name + "_Coque", verts, faces, "2f6fd6", SRC))
    objs.append(box(name + "_Pont", (0, 0, 2.0), (10.0, 3.6, 0.4), "c98d5a", SRC))
    objs.append(box(name + "_Banc", (1.5, 0, 2.6), (1.0, 3.4, 0.6), "8a5a32", SRC))
    objs.append(box(name + "_Mat", (-1.0, 0, 6.2), (0.4, 0.4, 8.0), "8a5a32", SRC))
    sail = [Vector((-0.8, 0, 3.0)), Vector((-0.8, 0, 9.8)), Vector((3.6, 0, 3.2))]
    sv = sail + [p + Vector((0, 0.4, 0)) for p in sail]
    objs.append(mesh_obj(name + "_Voile", sv, [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)], "fafafc", SRC))
    def stripe(o, i, j, k, c):
        if "Coque" in o.name and k == 3:
            return "fafafc"
    return objs, stripe

def sandcastle(name):
    sand, dark = "e9c886", "d4ab68"
    objs = [box(name + "_Base", (0, 0, 0.6), (6.4, 6.4, 1.2), dark, SRC), box(name + "_Mur", (0, 0, 1.8), (5.2, 5.2, 1.4), sand, SRC)]
    for (x, y) in ((-2.6, -2.6), (2.6, -2.6), (-2.6, 2.6), (2.6, 2.6)):
        objs.append(box(name + "_Tour", (x, y, 2.4), (1.8, 1.8, 3.6), sand, SRC))
        for (dx, dy) in ((-0.6, -0.6), (0.6, -0.6), (-0.6, 0.6), (0.6, 0.6)):
            objs.append(box(name + "_Creneau", (x + dx, y + dy, 4.45), (0.5, 0.5, 0.5), dark, SRC))
    objs.append(box(name + "_Donjon", (0, 0, 3.6), (2.4, 2.4, 3.6), sand, SRC))
    objs.append(box(name + "_Porte", (0, -2.62, 1.6), (1.2, 0.2, 1.6), "a07840", SRC))
    objs.append(box(name + "_Drapeau", (0, 0, 6.6), (0.2, 0.2, 2.4), "fafafc", SRC))
    objs.append(box(name + "_Fanion", (0, 0.6, 7.4), (0.2, 1.0, 0.8), "e8453c", SRC))
    return objs, None

def round_tree(name, h, crown, seed, cols):
    r = random.Random(seed)
    objs = [tube(name + "_Tronc", [(0, 0, 0), (0.3, 0.1, h * 0.5), (0.1, 0.2, h * 0.8)], [1.0, 0.85, 0.7], "7a4a2a", SRC, seg=8)]
    for k in range(4):
        c = (r.uniform(-crown * .35, crown * .35), r.uniform(-crown * .35, crown * .35), h * 0.8 + r.uniform(0, crown * 0.6))
        objs.append(sphere(name + "_Feuilles%d" % k, c, crown * r.uniform(0.55, 0.75), cols[k % len(cols)], SRC, noise=0.08, seg=14))
    def shade(o, i, j, k, c):
        if "Feuilles" in o.name and (i * 7 + j * 3 + k * 5) % 11 == 0:
            return cols[-1]
    return objs, shade

def bush(name, seed, leaf, flower):
    r = random.Random(seed)
    objs = []
    for k in range(3):
        objs.append(sphere(name + "_%d" % k, (r.uniform(-1.2, 1.2), r.uniform(-1.2, 1.2), 1.4), r.uniform(1.4, 2.0), leaf, SRC, scale=(1, 1, 0.8), noise=0.1, seg=12))
    def dots(o, i, j, k, c):
        if flower and (i * 5 + j * 3 + k * 7) % 9 == 0 and k >= 2:
            return flower
    return objs, dots

# ---- items to cook (CLAUDE.md list), ~2.5 studs, voxel 0.25
def duck(name):
    y = "ffd23f"
    return [sphere(name + "_Corps", (0, 0, 0.9), 0.95, y, SRC, scale=(1.25, 0.95, 0.85)), sphere(name + "_Tete", (0.75, 0, 1.95), 0.6, y, SRC),
            box(name + "_Bec", (1.4, 0, 1.85), (0.55, 0.5, 0.25), "ff8a2a", SRC),
            box(name + "_Oeil1", (1.18, -0.33, 2.12), (0.2, 0.1, 0.25), "1d1a26", SRC), box(name + "_Oeil2", (1.18, 0.33, 2.12), (0.2, 0.1, 0.25), "1d1a26", SRC)], None
def banana(name):
    pts = [(math.cos(a) * 1.3, 0, 0.6 + math.sin(a) * 1.3 + 1.3) for a in [math.radians(d) for d in range(200, 341, 14)]]
    rad = [0.12 + 0.38 * math.sin(math.pi * i / (len(pts) - 1)) for i in range(len(pts))]
    o = tube(name + "_Corps", pts, rad, "ffd84a", SRC, seg=10)
    def tips(ob, i, j, k, c):
        return None
    return [o, box(name + "_Bout", (pts[0][0], 0, pts[0][2]), (0.2, 0.2, 0.2), "5a3a1a", SRC)], tips
def cubecat(name):
    o = "ff9a3c"
    return [box(name + "_Corps", (0, 0, 0.9), (1.8, 1.6, 1.6), o, SRC),
            box(name + "_Oreille1", (-0.5, 0, 1.95), (0.5, 0.4, 0.5), o, SRC), box(name + "_Oreille2", (0.5, 0, 1.95), (0.5, 0.4, 0.5), o, SRC),
            box(name + "_Oeil1", (-0.4, -0.82, 1.1), (0.25, 0.1, 0.35), "1d1a26", SRC), box(name + "_Oeil2", (0.4, -0.82, 1.1), (0.25, 0.1, 0.35), "1d1a26", SRC),
            box(name + "_Nez", (0, -0.82, 0.8), (0.2, 0.1, 0.15), "ff5a8a", SRC),
            box(name + "_Queue", (0, 0.95, 1.4), (0.3, 0.6, 1.2), "e07b2a", SRC)], None
def cheese(name):
    verts = [Vector((-1.2, -0.8, 0)), Vector((1.2, -0.8, 0)), Vector((-1.2, 0.8, 0)), Vector((-1.2, -0.8, 1.6)), Vector((1.2, -0.8, 0.25)), Vector((-1.2, 0.8, 1.6))]
    faces = [(0, 2, 1), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)]
    ob = mesh_obj(name + "_Part", verts, faces, "ffc93c", SRC)
    def holes(o, i, j, k, c):
        if (i * 3 + j * 5 + k * 7) % 13 == 0:
            return "e8a320"
    return [ob], holes
def toaster(name):
    return [box(name + "_Corps", (0, 0, 0.75), (2.2, 1.3, 1.5), "ff6b6b", SRC), box(name + "_Pain1", (-0.45, 0, 1.6), (0.7, 0.9, 0.5), "d9a05b", SRC),
            box(name + "_Pain2", (0.45, 0, 1.6), (0.7, 0.9, 0.5), "d9a05b", SRC), box(name + "_Levier", (1.2, 0, 1.0), (0.25, 0.3, 0.3), "e3e7f0", SRC),
            box(name + "_Pied", (0, 0, 0.05), (2.3, 1.4, 0.1), "c9ccd6", SRC)], None

MODELS = [
    ("Palmier_A", lambda: palm("Palmier_A", 20, 4.0, 8, 1), 1.0),
    ("Palmier_B", lambda: palm("Palmier_B", 25, 6.5, 9, 2, leaf_cols=("49c43e", "2c9a3a", "6ee05a")), 1.0),
    ("Palmier_C", lambda: palm("Palmier_C", 15, 2.5, 7, 3), 1.0),
    ("Parasol_Rouge", lambda: parasol("Parasol_Rouge", ("e8453c", "fafafc")), 0.6),
    ("Parasol_Bleu", lambda: parasol("Parasol_Bleu", ("2fb7d6", "fafafc")), 0.6),
    ("Transat_Rose", lambda: transat("Transat_Rose", "ff5a96"), 0.4),
    ("Transat_Jaune", lambda: transat("Transat_Jaune", "ffc83c"), 0.4),
    ("Rocher_A", lambda: rock("Rocher_A", 7, 11), 1.0),
    ("Rocher_B", lambda: rock("Rocher_B", 4.5, 12), 0.8),
    ("Rocher_C", lambda: rock("Rocher_C", 10, 13), 1.2),
    ("TourSauveteur", lambda: lifeguard("TourSauveteur"), 0.6),
    ("Bouee", lambda: buoy("Bouee"), 0.4),
    ("Bateau", lambda: boat("Bateau"), 0.6),
    ("ChateauDeSable", lambda: sandcastle("ChateauDeSable"), 0.4),
    ("Arbre_Vert", lambda: round_tree("Arbre_Vert", 9, 5.2, 21, ("3fa34d", "4fb35a", "62c25a", "2f8a3e")), 1.0),
    ("Arbre_Clair", lambda: round_tree("Arbre_Clair", 8, 4.6, 22, ("62c25a", "7ad35e", "4fb35a", "a0e070")), 1.0),
    ("Arbre_Rose", lambda: round_tree("Arbre_Rose", 9, 5.0, 23, ("ff8fc8", "ff6eb4", "ffa8d6", "ffffff")), 1.0),
    ("Buisson_Fleurs", lambda: bush("Buisson_Fleurs", 31, "3fa34d", "ff6eb4"), 0.6),
    ("Buisson_Jaune", lambda: bush("Buisson_Jaune", 32, "4fb35a", "ffd43b"), 0.6),
    ("Item_Canard", lambda: duck("Item_Canard"), 0.2),
    ("Item_Banane", lambda: banana("Item_Banane"), 0.2),
    ("Item_ChatCubique", lambda: cubecat("Item_ChatCubique"), 0.2),
    ("Item_Fromage", lambda: cheese("Item_Fromage"), 0.2),
    ("Item_GrillePain", lambda: toaster("Item_GrillePain"), 0.2),
]

stats = {}
for (name, build, v) in MODELS:
    res = build()
    objs, fn = res if isinstance(res, tuple) else (res, None)
    stats[name] = export(name, objs, v, fn)

with open(os.path.join(OUT, "voxel_props.json"), "w") as fh:
    json.dump(EXPORT, fh, separators=(",", ":"))

# ------------------------------------------------------------------ voxel preview objects (real cubes) laid out on a grid
PREV = coll("Apercu_Voxels")
SRC.hide_render = True
SRC.hide_viewport = True
def build_preview(name, v, boxes, origin):
    for (i, j, k, si, sj, sk, c) in boxes:
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1)
        ctr = Vector(((i + si / 2) * v, (j + sj / 2) * v, (k + sk / 2) * v)) + origin
        m = Matrix.Translation(ctr) @ Matrix.Diagonal((si * v * 0.985, sj * v * 0.985, sk * v * 0.985, 1))
        bm_obj(name + "_vx", bm, c, PREV, matrix=m)

layout = {
    "Item_Canard": (-8, -46), "Item_Banane": (-3, -46), "Item_ChatCubique": (2, -46), "Item_Fromage": (7, -46), "Item_GrillePain": (12, -46),
    "Transat_Rose": (-30, -30), "Transat_Jaune": (-22, -30), "ChateauDeSable": (-10, -30), "Bouee": (0, -30), "Rocher_B": (10, -30), "Rocher_A": (22, -30), "Rocher_C": (38, -30),
    "Parasol_Rouge": (-36, -8), "Parasol_Bleu": (-20, -8), "TourSauveteur": (-2, -8), "Bateau": (22, -8),
    "Palmier_A": (-36, 18), "Palmier_C": (-14, 18), "Palmier_B": (8, 18),
    "Arbre_Vert": (30, 18), "Arbre_Clair": (44, 18), "Arbre_Rose": (58, 18), "Buisson_Fleurs": (30, 36), "Buisson_Jaune": (40, 36),
}
for (name, v, boxes) in PREVIEW:
    x, y = layout.get(name, (0, 40))
    build_preview(name, v, boxes, Vector((x, y, 0)))

# ground + water for the preview
bm = bmesh.new(); bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=110)
bm_obj("Sol", bm, "f1dca0", PREV, matrix=Matrix.Translation((10, 0, 0)))

# camera, light, world
cam_data = bpy.data.cameras.new("Cam"); cam_data.lens = 30
cam = bpy.data.objects.new("Cam", cam_data); scene.collection.objects.link(cam)
cam.location = (11, -112, 74)
cam.rotation_euler = (math.radians(55), 0, 0)
scene.camera = cam
sun_data = bpy.data.lights.new("Soleil", "SUN"); sun_data.energy = 3.2; sun_data.angle = math.radians(8)
sun = bpy.data.objects.new("Soleil", sun_data); scene.collection.objects.link(sun)
sun.rotation_euler = (math.radians(50), math.radians(10), math.radians(35))
world = scene.world or bpy.data.worlds.new("World"); scene.world = world
world.use_nodes = True
bg = world.node_tree.nodes.get("Background")
bg.inputs[0].default_value = (0.55, 0.78, 1.0, 1); bg.inputs[1].default_value = 0.9
engine = None
for e in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
    try:
        scene.render.engine = e; engine = e; break
    except Exception:
        pass
try:
    scene.eevee.taa_render_samples = 32
except Exception:
    pass
scene.render.resolution_x = 1920; scene.render.resolution_y = 1080
scene.render.filepath = os.path.join(OUT, "apercu_props.png")
try:
    scene.view_settings.view_transform = "Standard"
except Exception:
    pass
render_ok = True
try:
    bpy.ops.render.render(write_still=True)
except Exception as ex:
    render_ok = str(ex)
    try:
        scene.render.engine = "BLENDER_WORKBENCH"
        scene.display.shading.color_type = "MATERIAL"
        scene.display.shading.light = "STUDIO"
        scene.display.shading.show_shadows = True
        bpy.ops.render.render(write_still=True)
        render_ok = "workbench"
    except Exception as ex2:
        render_ok = "fail: " + str(ex2)

# close-up of the items to cook
try:
    cam.location = (2, -69, 7.0)
    cam.rotation_euler = (math.radians(75), 0, 0)
    cam_data.lens = 35
    scene.render.filepath = os.path.join(OUT, "apercu_objets.png")
    bpy.ops.render.render(write_still=True)
except Exception as ex:
    render_ok = "items: " + str(ex)

bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "microwave_props.blend"))
result = {"boxes": stats, "total": sum(stats.values()), "engine": engine, "render": render_ok, "out": OUT}
print("MWA_RESULT", json.dumps(result))
