# Tripo GLB -> voxels -> one mesh per colour (GLB), ready for the "Universal" stud material in Roblox.
# usage: python -I voxeliser.py in.glb out.glb preview.png [--n 26] [--k 5] [--yaw 0] [--sat 1.25]
import argparse, io, json, os, struct, sys, site
sys.path.append(site.getusersitepackages())
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image, ImageDraw

CT = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


class Glb:
    def __init__(self, path):
        d = open(path, "rb").read()
        assert d[:4] == b"glTF", "not a GLB file"
        n = struct.unpack("<I", d[12:16])[0]
        self.j = json.loads(d[20:20 + n])
        p = 20 + n
        self.bin = d[p + 8:p + 8 + struct.unpack("<I", d[p:p + 4])[0]]
        self.cache = {}

    def view(self, i):
        if i in self.cache:
            return self.cache[i]
        v = self.j["bufferViews"][i]
        ext = v.get("extensions", {}).get("EXT_meshopt_compression") or v.get("extensions", {}).get("KHR_meshopt_compression")
        if ext:
            import meshopt
            src = self.bin[ext.get("byteOffset", 0):ext.get("byteOffset", 0) + ext["byteLength"]]
            out = meshopt.decode(src, ext["count"], ext["byteStride"], ext["mode"], ext.get("filter", "NONE"))
        else:
            o = v.get("byteOffset", 0)
            out = self.bin[o:o + v["byteLength"]]
        self.cache[i] = out
        return out

    def acc(self, i):
        a = self.j["accessors"][i]
        v = self.j["bufferViews"][a["bufferView"]]
        ext = v.get("extensions", {}).get("EXT_meshopt_compression") or v.get("extensions", {}).get("KHR_meshopt_compression")
        t, c = CT[a["componentType"]], NC[a["type"]]
        raw = self.view(a["bufferView"])
        item = np.dtype(t).itemsize * c
        stride = (ext["byteStride"] if ext else v.get("byteStride")) or item
        b = np.frombuffer(raw, np.uint8)[a.get("byteOffset", 0):]
        idx = np.arange(a["count"])[:, None] * stride + np.arange(item)[None]
        x = b[idx].copy().view(t).reshape(a["count"], c)
        if a.get("normalized") and t is not np.float32:
            m = np.iinfo(t).max
            x = np.maximum(x.astype(np.float32) / m, -1)
        return x

    def image(self, i):
        im = self.j["images"][i]
        return Image.open(io.BytesIO(self.view(im["bufferView"]))).convert("RGB")


def node_matrix(n):
    if "matrix" in n:
        return np.array(n["matrix"], float).reshape(4, 4).T
    M = np.eye(4)
    x, y, z, w = n.get("rotation", [0, 0, 0, 1])
    R = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                  [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                  [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
    M[:3, :3] = R * np.array(n.get("scale", [1, 1, 1]))[None]
    M[:3, 3] = n.get("translation", [0, 0, 0])
    return M


def load(path):
    """-> triangles (T,3,3), sampler(tri index, barycentric) -> rgb 0..1"""
    g = Glb(path)
    tris, uvs, mats, imgs = [], [], [], []

    def walk(i, M):
        n = g.j["nodes"][i]
        M = M @ node_matrix(n)
        if "mesh" in n:
            for p in g.j["meshes"][n["mesh"]]["primitives"]:
                at = p["attributes"]
                pos = g.acc(at["POSITION"]).astype(float)
                pos = pos @ M[:3, :3].T + M[:3, 3]
                ix = g.acc(p["indices"]).reshape(-1, 3).astype(int) if "indices" in p else np.arange(len(pos)).reshape(-1, 3)
                uv = g.acc(at["TEXCOORD_0"]).astype(float) if "TEXCOORD_0" in at else np.zeros((len(pos), 2))
                m = g.j.get("materials", [{}])[p.get("material", 0)] if g.j.get("materials") else {}
                pb = m.get("pbrMetallicRoughness", {})
                bt = pb.get("baseColorTexture")
                if bt:
                    tr = bt.get("extensions", {}).get("KHR_texture_transform")
                    if tr:
                        uv = uv * np.array(tr.get("scale", [1, 1])) + np.array(tr.get("offset", [0, 0]))
                    tx = g.j["textures"][bt["index"]]
                    src = tx.get("source", tx.get("extensions", {}).get("EXT_texture_webp", {}).get("source"))
                    img = np.asarray(g.image(src), np.float32) / 255
                else:
                    img = np.ones((1, 1, 3), np.float32) * np.array(pb.get("baseColorFactor", [0.8, 0.8, 0.8, 1])[:3], np.float32)
                tris.append(pos[ix]); uvs.append(uv[ix]); mats.append(np.full(len(ix), len(imgs))); imgs.append(img)
        for c in n.get("children", []):
            walk(c, M)

    for r in g.j["scenes"][g.j.get("scene", 0)]["nodes"]:
        walk(r, np.eye(4))
    return np.concatenate(tris), np.concatenate(uvs), np.concatenate(mats), imgs


def rgb2lab(c):
    c = np.where(c > 0.04045, ((c + 0.055) / 1.055) ** 2.4, c / 12.92)
    x = c @ np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]]).T / np.array([0.9505, 1, 1.089])
    f = np.where(x > 0.008856, np.cbrt(x), 7.787 * x + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


def voxelise(tri, uv, mat, imgs, n):
    lo, hi = tri.reshape(-1, 3).min(0), tri.reshape(-1, 3).max(0)
    h = (hi - lo).max() / n
    dim = np.maximum(np.ceil((hi - lo) / h - 1e-6).astype(int), 1)
    off = (dim * h - (hi - lo)) / 2          # centred, so a symmetric model stays symmetric
    area = np.linalg.norm(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]), axis=1) / 2
    k = np.clip(np.ceil(area / (h * h) * 90).astype(int), 6, 60000)
    ti = np.repeat(np.arange(len(tri)), k)
    rng = np.random.default_rng(1)
    r1, r2 = np.sqrt(rng.random(len(ti))), rng.random(len(ti))
    b = np.stack([1 - r1, r1 * (1 - r2), r1 * r2], -1)
    pts = (tri[ti] * b[..., None]).sum(1)
    uvp = (uv[ti] * b[..., None]).sum(1) % 1.0
    col = np.zeros((len(ti), 3), np.float32)
    for m, img in enumerate(imgs):
        s = mat[ti] == m
        H, W = img.shape[:2]
        col[s] = img[np.minimum((uvp[s, 1] * H).astype(int), H - 1), np.minimum((uvp[s, 0] * W).astype(int), W - 1)]
    ijk = np.clip(((pts - lo + off) / h).astype(int), 0, dim - 1)
    flat = np.ravel_multi_index(ijk.T, dim)
    cnt = np.bincount(flat, minlength=dim.prod())
    # a voxel needs enough surface in it (removes the thin crust of barely touched voxels)
    surf = (cnt > 22).reshape(dim)
    return surf, flat, col, dim, cnt


def solid(surf):
    """everything the outside cannot reach"""
    p = np.pad(surf, 1)
    out = np.zeros_like(p); out[0, 0, 0] = True
    while True:
        g = out.copy()
        for ax in range(3):
            g |= np.roll(out, 1, ax) | np.roll(out, -1, ax)
        g &= ~p
        # no wrap-around
        g[0] &= ~p[0]
        if (g == out).all():
            break
        out = g
    return ~out[1:-1, 1:-1, 1:-1]


def kmeans(x, w, k, it=40):
    rng = np.random.default_rng(3)
    c = [x[np.argmax(w)]]
    for _ in range(k - 1):           # farthest point start: small accent colours survive
        d = np.min([((x - q) ** 2).sum(1) for q in c], 0)
        c.append(x[np.argmax(d * np.sqrt(w))])
    c = np.array(c)
    for _ in range(it):
        l = np.argmin(((x[:, None] - c[None]) ** 2).sum(-1), 1)
        for i in range(k):
            s = l == i
            if s.any():
                c[i] = np.average(x[s], axis=0, weights=w[s])
    return l, c


def palette(surf, flat, col, dim, k, sat, forced):
    n = dim.prod()
    lab = rgb2lab(col.astype(float))
    if forced:
        pal = np.array([[int(f[i:i + 2], 16) / 255 for i in (0, 2, 4)] for f in forced])
        pl = rgb2lab(pal)
        q = np.argmin(((lab[:, None, :] - pl[None]) ** 2 * np.array([0.5, 1, 1])).sum(-1), 1)
        k = len(pal)
    else:
        sub = np.random.default_rng(0).choice(len(lab), min(40000, len(lab)), False)
        _, c = kmeans(lab[sub] * np.array([0.6, 1, 1]), np.ones(len(sub)), k)
        q = np.argmin(((lab * np.array([0.6, 1, 1]))[:, None, :] - c[None]) ** 2 @ np.ones(3), 1)
        pal = np.array([np.median(col[q == i], 0) if (q == i).any() else [0, 0, 0] for i in range(k)])
        g = pal.mean(1, keepdims=True)
        pal = np.clip(g + (pal - g) * sat, 0, 1)
    votes = np.stack([np.bincount(flat[q == i], minlength=n) for i in range(k)], -1).reshape(*dim, k)
    lbl = votes.argmax(-1)
    # majority filter: no lonely coloured voxel
    for _ in range(2):
        s = np.zeros((*dim, k))
        oh = np.eye(k)[lbl] * surf[..., None]
        p = np.pad(oh, ((1, 1), (1, 1), (1, 1), (0, 0)))
        for ax in range(3):
            for d in (-1, 1):
                s += np.roll(p, d, ax)[1:-1, 1:-1, 1:-1]
        own = np.take_along_axis(s, lbl[..., None], -1)[..., 0]
        best = s.argmax(-1)
        lbl = np.where((own == 0) & (s.max(-1) >= 2), best, lbl)
    return lbl, pal


def spread(lbl, surf, sol):
    """colour of filled voxels = colour of the nearest surface voxel"""
    done, l = surf.copy(), lbl.copy()
    while (sol & ~done).any():
        ch = False
        for ax in range(3):
            for d in (-1, 1):
                nd, nl = np.roll(done, d, ax), np.roll(l, d, ax)
                s = sol & ~done & nd
                if s.any():
                    l[s] = nl[s]; done |= s; ch = True
        if not ch:
            break
    return l


def greedy(sol, lbl, k):
    """exposed faces merged in rectangles -> {colour: (verts, normals, tris)}"""
    out = {i: ([], [], []) for i in range(k)}
    D = sol.shape
    p = np.pad(sol, 1)
    for ax in range(3):
        u, v = (ax + 1) % 3, (ax + 2) % 3
        for sg in (1, -1):
            nb = np.roll(p, -sg, ax)[1:-1, 1:-1, 1:-1]
            face = sol & ~nb
            for s in range(D[ax]):
                m = np.where(np.take(face, s, ax), np.take(lbl, s, ax), -1)
                if ax == 1:
                    m = m.T          # np.take keeps (x, z) for ax=1; we want (u, v) = (z, x)
                m = m.copy()
                for a in range(m.shape[0]):
                    b = 0
                    while b < m.shape[1]:
                        c = m[a, b]
                        if c < 0:
                            b += 1; continue
                        w = 1
                        while b + w < m.shape[1] and m[a, b + w] == c:
                            w += 1
                        t = 1
                        while a + t < m.shape[0] and (m[a + t, b:b + w] == c).all():
                            t += 1
                        m[a:a + t, b:b + w] = -1
                        q = np.zeros((4, 3))
                        q[:, ax] = s + (1 if sg > 0 else 0)
                        q[:, u] = [a, a + t, a + t, a]
                        q[:, v] = [b, b, b + w, b + w]
                        nrm = np.zeros(3); nrm[ax] = sg
                        V, N, F = out[c]
                        o = len(V)
                        V.extend(q); N.extend([nrm] * 4)
                        F.extend([[o, o + 1, o + 2], [o, o + 2, o + 3]] if sg > 0 else [[o, o + 2, o + 1], [o, o + 3, o + 2]])
                        b += w
    return {c: (np.array(V, np.float32), np.array(N, np.float32), np.array(F, np.uint32)) for c, (V, N, F) in out.items() if len(V)}


def write_glb(path, meshes, pal, centre, scale):
    j = {"asset": {"version": "2.0", "generator": "voxeliser"}, "scene": 0, "scenes": [{"nodes": []}], "nodes": [], "meshes": [],
         "materials": [], "accessors": [], "bufferViews": [], "buffers": []}
    blob = b""

    def add(arr, typ, target, mm=False):
        nonlocal blob
        raw = arr.tobytes()
        j["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(raw), "target": target})
        blob += raw + b"\0" * (-len(raw) % 4)
        a = {"bufferView": len(j["bufferViews"]) - 1, "componentType": 5125 if arr.dtype == np.uint32 else 5126, "count": arr.size if typ == "SCALAR" else len(arr), "type": typ}
        if mm:
            a["min"], a["max"] = arr.min(0).tolist(), arr.max(0).tolist()
        j["accessors"].append(a)
        return len(j["accessors"]) - 1

    for c, (V, N, F) in sorted(meshes.items(), key=lambda e: -len(e[1][0])):
        hx = "".join("%02x" % int(round(x * 255)) for x in pal[c])
        P = ((V - centre) * scale).astype(np.float32)
        ax = np.abs(N).argmax(1)                       # planar uv, so importers never complain
        uv = np.stack([np.where(ax == 0, P[:, 2], P[:, 0]), np.where(ax == 1, P[:, 2], P[:, 1])], -1).astype(np.float32)
        at = {"POSITION": add(P, "VEC3", 34962, True), "NORMAL": add(N, "VEC3", 34962), "TEXCOORD_0": add(uv, "VEC2", 34962)}
        ix = add(F.reshape(-1), "SCALAR", 34963)
        j["materials"].append({"name": "C_" + hx, "pbrMetallicRoughness": {"baseColorFactor": [*map(float, pal[c] ** 2.2), 1], "metallicFactor": 0, "roughnessFactor": 0.8}})
        j["meshes"].append({"name": "C_" + hx, "primitives": [{"attributes": at, "indices": ix, "material": len(j["materials"]) - 1}]})
        j["nodes"].append({"name": "C_" + hx, "mesh": len(j["meshes"]) - 1})
        j["scenes"][0]["nodes"].append(len(j["nodes"]) - 1)
    j["buffers"].append({"byteLength": len(blob)})
    js = json.dumps(j, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    with open(path, "wb") as f:
        f.write(b"glTF" + struct.pack("<II", 2, 12 + 8 + len(js) + 8 + len(blob)) + struct.pack("<I", len(js)) + b"JSON" + js + struct.pack("<I", len(blob)) + b"BIN\0" + blob)


def preview(path, meshes, pal, views=((30, 20), (-60, 20), (150, 20), (0, 0)), size=420):
    sheet = Image.new("RGB", (size * len(views), size), (70, 120, 170))
    allv = np.concatenate([m[0] for m in meshes.values()])
    c, r = (allv.min(0) + allv.max(0)) / 2, np.linalg.norm(allv.max(0) - allv.min(0)) / 2
    for i, (yaw, pitch) in enumerate(views):
        a, b = np.radians(yaw), np.radians(pitch)
        Ry = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])
        Rx = np.array([[1, 0, 0], [0, np.cos(b), -np.sin(b)], [0, np.sin(b), np.cos(b)]])
        R = Rx @ Ry
        im = Image.new("RGB", (size, size), (70, 120, 170)); d = ImageDraw.Draw(im)
        # z-buffer at low cost: draw every unit triangle pair sorted by depth
        polys = []
        for k, (V, N, F) in meshes.items():
            P = (V - c) @ R.T
            Nn = N @ R.T
            for q in range(0, len(V), 4):
                if Nn[q, 2] <= 0.001:
                    continue
                sh = 0.62 + 0.38 * max(0, Nn[q] @ np.array([0.35, 0.8, 0.48]))
                polys.append((P[q:q + 4], tuple(int(255 * min(1, x * sh)) for x in pal[k])))
        zb = np.full((size, size), -1e9); px = np.asarray(im).copy()
        for p, colr in polys:
            s = p[:, :2] / r * size * 0.48 * np.array([1, -1]) + size / 2
            x0, y0 = np.floor(s.min(0)).astype(int); x1, y1 = np.ceil(s.max(0)).astype(int)
            x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, size - 1), min(y1, size - 1)
            if x1 < x0 or y1 < y0:
                continue
            X, Y = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
            e1, e2 = s[1] - s[0], s[3] - s[0]
            det = e1[0] * e2[1] - e1[1] * e2[0]
            if abs(det) < 1e-6:
                continue
            dx, dy = X - s[0, 0], Y - s[0, 1]
            a1 = (dx * e2[1] - dy * e2[0]) / det; a2 = (e1[0] * dy - e1[1] * dx) / det
            z = p[0, 2] + a1 * (p[1, 2] - p[0, 2]) + a2 * (p[3, 2] - p[0, 2])
            zz = zb[y0:y1 + 1, x0:x1 + 1]
            ok = (a1 >= -0.001) & (a1 <= 1.001) & (a2 >= -0.001) & (a2 <= 1.001) & (z > zz)
            zz[ok] = z[ok]
            px[y0:y1 + 1, x0:x1 + 1][ok] = colr
        sheet.paste(Image.fromarray(px), (i * size, 0))
    sheet.save(path)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("src"); ap.add_argument("out"); ap.add_argument("png")
    ap.add_argument("--n", type=int, default=26); ap.add_argument("--k", type=int, default=5)
    ap.add_argument("--sat", type=float, default=1.2); ap.add_argument("--yaw", type=float, default=0)
    ap.add_argument("--size", type=float, default=2.9); ap.add_argument("--pal", default=""); ap.add_argument("--smooth", type=int, default=1); ap.add_argument("--decal", action="append", default=[]); ap.add_argument("--plat", action="store_true"); ap.add_argument("--roll", type=float, default=0); ap.add_argument("--op", action="append", default=[]); ap.add_argument("--ressort", default=""); ap.add_argument("--zone", action="append", default=[])
    o = ap.parse_args()
    tri, uv, mat, imgs = load(o.src)
    if o.yaw:
        a = np.radians(o.yaw)
        tri = tri @ np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]]).T
    if o.plat:                       # flat object: its thin side faces the front, upright
        c = tri.mean(1); w = np.linalg.norm(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]), axis=1)
        m0 = np.average(c, axis=0, weights=w)
        ev, E = np.linalg.eigh(((c - m0) * w[:, None]).T @ (c - m0))
        nz = E[:, 0] * (1 if E[2, 0] >= 0 else -1)
        up = np.array([0, 1, 0]) - nz * nz[1]; up /= np.linalg.norm(up)
        a = np.radians(o.roll); rx = np.cross(up, nz)
        up, rx = up * np.cos(a) - rx * np.sin(a), rx * np.cos(a) + up * np.sin(a)
        print("redresse : normale", nz.round(2))
        tri = (tri - m0) @ np.stack([rx, up, nz]).T
    surf, flat, col, dim, cnt = voxelise(tri, uv, mat, imgs, o.n)
    lbl, pal = palette(surf, flat, col, dim, o.k, o.sat, [p for p in o.pal.split(",") if p])
    sol = solid(surf)
    for _ in range(o.smooth):        # majority of the 26 neighbours: no bumps, no pits
        q = np.pad(sol, 1).astype(int)
        cnt = sum(np.roll(q, (a, b, c), (0, 1, 2)) for a in (-1, 0, 1) for b in (-1, 0, 1) for c in (-1, 0, 1))[1:-1, 1:-1, 1:-1]
        sol = np.where(cnt >= 16, True, np.where(cnt <= 8, False, sol))
    lbl = spread(lbl, surf & sol, sol)
    def rng3(b):
        b = [float(x) for x in b[:6]]
        return tuple(slice(int(round(b[2 * i] * dim[i])), int(round(b[2 * i + 1] * dim[i]))) for i in range(3))
    for q in o.op:                   # flip:y0,y1 | del:x0,x1,y0,y1,z0,z1 | box:x0,x1,y0,y1,z0,z1,hex | mir (right half = mirror of the left half)
        kind, a = q.split(":")
        a = a.split(",")
        if kind == "flip":
            y = slice(int(round(float(a[0]) * dim[1])), int(round(float(a[1]) * dim[1])))
            sol[:, y] = sol[:, y][:, ::-1].copy(); lbl[:, y] = lbl[:, y][:, ::-1].copy()
        elif kind == "del":
            sol[rng3(a)] = False
        elif kind == "delc":         # remove one colour inside a box
            h = ["".join("%02x" % int(round(x * 255)) for x in c) for c in pal]
            r = rng3(a); sol[r] &= lbl[r] != h.index(a[6])
        elif kind == "fente":        # slot through the whole depth: x0,y0,x1,y1,width(voxels)
            A, B, wd = np.array([float(a[0]) * dim[0], float(a[1]) * dim[1]]), np.array([float(a[2]) * dim[0], float(a[3]) * dim[1]]), float(a[4])
            P = np.stack(np.meshgrid(np.arange(dim[0]) + 0.5, np.arange(dim[1]) + 0.5, indexing="ij"), -1)
            t = np.clip(((P - A) @ (B - A)) / ((B - A) @ (B - A)), 0, 1)
            sol[np.linalg.norm(P - (A + t[..., None] * (B - A)), axis=-1) <= wd / 2] = False
        elif kind == "mir":
            h = dim[0] // 2
            src = slice(0, h) if a[0] == "g" else slice(dim[0] - h, dim[0])
            dst = slice(dim[0] - h, dim[0]) if a[0] == "g" else slice(0, h)
            sol[dst] = sol[src][::-1].copy(); lbl[dst] = lbl[src][::-1].copy()
        else:
            pal = np.vstack([pal, [int(a[6][i:i + 2], 16) / 255 for i in (0, 2, 4)]])
            sol[rng3(a)] = True; lbl[rng3(a)] = len(pal) - 1
    for z in o.zone:
        cols, box = z.split(":")
        frm, to = cols.split(">")
        b = [float(x) for x in box.split(",")]
        g = np.stack(np.meshgrid(*[(np.arange(d) + 0.5) / d for d in dim], indexing="ij"), -1)
        ins = np.all([(g[..., i] >= b[2 * i]) & (g[..., i] <= b[2 * i + 1]) for i in range(3)], 0)
        hx = ["".join("%02x" % int(round(x * 255)) for x in c) for c in pal]
        if to not in hx:
            pal = np.vstack([pal, [int(to[i:i + 2], 16) / 255 for i in (0, 2, 4)]]); hx.append(to)
        lbl[ins & ((lbl == hx.index(frm)) if frm != "*" else True)] = hx.index(to)
    if o.ressort:                    # y0,y1,turns,thickness(voxels),hex : clean coil instead of a filled one
        y0, y1, turns, th, hx = o.ressort.split(",")
        y0, y1, turns, th = int(float(y0) * dim[1]), int(float(y1) * dim[1]), float(turns), float(th)
        c = [int(hx[i:i + 2], 16) / 255 for i in (0, 2, 4)]
        pal = np.vstack([pal, c]); ci = len(pal) - 1
        X, Z = np.meshgrid(np.arange(dim[0]) + 0.5 - dim[0] / 2, np.arange(dim[2]) + 0.5 - dim[2] / 2, indexing="ij")
        rad, ang = np.hypot(X, Z), (np.arctan2(Z, X) / (2 * np.pi)) % 1
        R = min(dim[0], dim[2]) / 2 - th / 2
        pitch = (y1 - y0) / turns
        for y in range(y0, y1):
            h = (y + 0.5 - y0) - ang * pitch
            dv = np.abs(h - np.round(h / pitch) * pitch)
            on = (np.abs(rad - R) <= th / 2 + 0.2) & (dv <= th / 2)
            sol[:, y, :] = on; lbl[:, y, :] = ci
    for d in o.decal:                # star|bolt:cx,cy,r,hex,relief  drawn on the front (+Z) of the model
        kind, a = d.split(":")
        cx, cy, r, hx, rel = a.split(",")
        cx, cy, r, rel = float(cx) * dim[0], float(cy) * dim[1], float(r) * dim[1], int(rel)
        if kind == "star":
            poly = [(np.sin(i * np.pi / 5) * (1 if i % 2 == 0 else 0.45), np.cos(i * np.pi / 5) * (1 if i % 2 == 0 else 0.45)) for i in range(10)]
        elif kind == "rond":
            poly = [(np.cos(i * np.pi / 12), np.sin(i * np.pi / 12)) for i in range(24)]
        elif kind == "bouche":       # big open smile
            poly = [(-1, 0.35), (1, 0.35)] + [(np.cos(i * np.pi / 10), 0.35 - 0.95 * np.sin(i * np.pi / 10)) for i in range(11)]
        elif kind == "rect":
            poly = [(-1, -0.28), (1, -0.28), (1, 0.28), (-1, 0.28)]
        elif kind == "coeur":
            poly = [(0, -1), (1, 0.1), (1, 0.6), (0.6, 0.9), (0.2, 0.8), (0, 0.5), (-0.2, 0.8), (-0.6, 0.9), (-1, 0.6), (-1, 0.1)]
        else:
            poly = [(0.25, 1), (-0.6, -0.1), (-0.05, -0.1), (-0.25, -1), (0.6, 0.15), (0.05, 0.15)]
        im = Image.new("L", (dim[0] * 8, dim[1] * 8)); ImageDraw.Draw(im).polygon([((cx + x * r) * 8, (cy + y * r) * 8) for x, y in poly], fill=255)
        msk = (np.asarray(im, float).reshape(dim[1], 8, dim[0], 8).mean((1, 3)) > 110).T & sol.any(2)
        pal = np.vstack([pal, [int(hx[i:i + 2], 16) / 255 for i in (0, 2, 4)]])
        front = dim[2] - 1 - sol[:, :, ::-1].argmax(2)
        if rel and msk.any():        # flat plate in front of the model
            z = int(np.median(front[msk]))
            if z + rel >= dim[2]:
                e = z + rel + 1 - dim[2]; dim = dim + np.array([0, 0, e])
                sol = np.pad(sol, ((0, 0), (0, 0), (0, e))); lbl = np.pad(lbl, ((0, 0), (0, 0), (0, e)))
            for x, y in np.argwhere(msk):
                sol[x, y, min(front[x, y], z):z + rel + 1] = True; lbl[x, y, min(front[x, y], z):z + rel + 1] = len(pal) - 1
                sol[x, y, z + rel + 1:] = False
        else:
            for x, y in np.argwhere(msk):
                lbl[x, y, front[x, y]] = len(pal) - 1
    hx = ["".join("%02x" % int(round(x * 255)) for x in c) for c in pal]
    lbl = np.array([hx.index(h) for h in hx])[lbl]      # same colour = same mesh
    meshes = greedy(sol, lbl, len(pal))
    write_glb(o.out, meshes, pal, np.array(dim) / 2, o.size / max(dim))
    preview(o.png, meshes, pal)
    print("source", len(tri), "triangles | voxels", tuple(int(d) for d in dim), "->", int(sol.sum()), "| triangles", sum(len(m[2]) for m in meshes.values()))
    for c, m in sorted(meshes.items(), key=lambda e: -len(e[1][0])):
        print("  #" + "".join("%02x" % int(round(x * 255)) for x in pal[c]), len(m[2]), "triangles")
