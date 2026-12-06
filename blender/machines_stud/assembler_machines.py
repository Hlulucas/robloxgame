# Cubes made by machines.py (.npz + fonctions.json) -> contact sheets, GLB files and a Luau metadata table
# usage: python assembler_machines.py <npz folder> <voxeliser.py folder> <sheet folder> [<glb folder> <installer.luau>]
#
# Frames (studs, s = family size):
#   Blender  x right, y back, z up (front of every model on -y)
#   glTF     X = x*s, Y = z*s, Z = -y*s          (what the GLB stores, one mesh per colour named D_<key>_C_<hex>)
#   final    X = -x*s, Y = z*s, Z = y*s          (Roblox: front on -Z, the viewer's right on -X) = glTF turned 180 degrees about Y
# The installer gets two reference meshes per GLB (centre in the final frame) to undo the importer's offset,
# plus the functional parts of every family in the final frame.
import glob, json, os, struct, sys, site
sys.path.append(site.getusersitepackages())
src, vox, sheets = sys.argv[1:4]
out = sys.argv[4] if len(sys.argv) > 4 else None
meta_path = sys.argv[5] if len(sys.argv) > 5 else None
sys.path.insert(0, vox)
import numpy as np
from PIL import Image, ImageDraw, ImageFont
import voxeliser as V

info = json.load(open(os.path.join(src, "fonctions.json")))
FAM = info["families"]

grids = {}
for f in sorted(glob.glob(os.path.join(src, "*.npz"))):
    d = np.load(f)
    g, pal = d["g"].astype(int), [str(p) for p in d["pal"]]
    sol = g >= 0
    p = np.pad(sol, 1).astype(int)                     # drop crumbs: cubes with no neighbour at all
    nb = sum(np.roll(p, s, a) for a in range(3) for s in (-1, 1))[1:-1, 1:-1, 1:-1]
    g = np.where(sol & (nb > 0), g, -1)
    grids[str(d["name"])] = (g, pal, str(d["fam"]))


def merged(keys):
    """overlay several grids of one family (later keys win) with a shared palette"""
    pal, g = [], None
    for k in keys:
        gk, pk, _ = grids[k]
        if g is None:
            g = np.full(gk.shape, -1, int)
        for i, h in enumerate(pk):
            if h not in pal:
                pal.append(h)
            g[gk == i] = pal.index(h)
    return g, pal


def mesh(g, pal):
    sol = g >= 0
    m = V.greedy(sol, np.where(sol, g, 0), len(pal))
    rgb = np.array([[int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)] for h in pal])
    return m, rgb


def to_gltf(P, fam):
    F = FAM[fam]
    lo, hi, s = F["lo"], F["hi"], F["size"]
    xb, zb, yb = P[:, 0] + lo[0], P[:, 1] + lo[2], hi[1] - P[:, 2]
    return np.stack([xb * s, zb * s, -yb * s], -1)


# ------------------------------------------------------------------ contact sheets
os.makedirs(sheets, exist_ok=True)
font = ImageFont.truetype("C:/Windows/Fonts/arialbd.ttf", 19)
tmp = os.path.join(sheets, "_v.png")


def sheet(path, cells, cols, W=320):
    rows = -(-len(cells) // cols)
    o = Image.new("RGB", (W * cols, (W + 30) * rows), (70, 120, 170)); dr = ImageDraw.Draw(o)
    for i, (label, keys, view) in enumerate(cells):
        g, pal = merged(keys)
        m, rgb = mesh(g, pal)
        V.preview(tmp, m, rgb, views=(view,), size=W)
        x, y = i % cols * W, i // cols * (W + 30)
        o.paste(Image.open(tmp), (x, y))
        dr.text((x + W / 2, y + W + 14), label, font=font, fill="white", anchor="mm")
    o.save(path)
    os.remove(tmp)
    print("planche", path)


NAMES = {1: "Diner 1955", 2: "Glacier", 3: "Savant fou", 4: "Volcan", 5: "Meca-Tank", 6: "Portail cosmique"}
ANIM = info.get("anim", {})


def upto(g, lv):
    """keys of microwave g as seen at level lv (decorations + moving pieces)"""
    keys = [g + "_corps", g + "_porte"] + [g + "_nv%d" % n for n in (3, 5) if n <= lv]
    return keys + [a["key"] for a in ANIM.get(g, []) if a["level"] <= lv]


cells = []
for t in range(1, 7):
    g = "MO%d" % t
    cells += [("%d %s nv1" % (t, NAMES[t]), upto(g, 1), (28, 16)), ("nv3", upto(g, 3), (28, 16)),
              ("nv5", upto(g, 5), (28, 16)), ("nv5 dos", upto(g, 5), (-140, 22))]
sheet(os.path.join(sheets, "planche_microondes.png"), cells, 4)
sheet(os.path.join(sheets, "planche_table.png"), [
    ("socle", ["SOCLE"], (28, 24)), ("machine nv1", ["MACH_corps"], (24, 14)),
    ("machine nv2", ["MACH_corps", "MACH_nv2"], (24, 14)), ("machine nv3", ["MACH_corps", "MACH_nv2", "MACH_nv3"], (24, 14)),
    ("machine nv3 face", ["MACH_corps", "MACH_nv2", "MACH_nv3"], (0, 6)), ("machine nv3 dos", ["MACH_corps", "MACH_nv2", "MACH_nv3"], (-150, 20)),
], 3, 400)

if not out:
    sys.exit()

# ------------------------------------------------------------------ GLB files + metadata
os.makedirs(out, exist_ok=True)
FILES = {"machines_mo_a": ["MO1", "MO2", "MO3"], "machines_mo_b": ["MO4", "MO5", "MO6"], "machines_table": ["SOCLE", "MACH"]}
meta, refs = {}, {}
for fname, groups in FILES.items():
    keys = [k for k in grids if any(k == gname or k.startswith(gname + "_") for gname in groups)]
    j = {"asset": {"version": "2.0", "generator": "assembler_machines"}, "scene": 0, "scenes": [{"nodes": []}], "nodes": [], "meshes": [],
         "materials": [], "accessors": [], "bufferViews": [], "buffers": []}
    blob = bytearray()

    def add(arr, typ, target, mm=False):
        raw = arr.tobytes()
        j["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(raw), "target": target})
        blob.extend(raw + b"\0" * (-len(raw) % 4))
        a = {"bufferView": len(j["bufferViews"]) - 1, "componentType": 5125 if arr.dtype == np.uint32 else 5126,
             "count": arr.size if typ == "SCALAR" else len(arr), "type": typ}
        if mm:
            a["min"], a["max"] = arr.min(0).tolist(), arr.max(0).tolist()
        j["accessors"].append(a)
        return len(j["accessors"]) - 1

    tris = 0
    refs[fname] = []
    for key in keys:
        g, pal, fam = grids[key]
        m, rgb = mesh(g, pal)
        uvf = FAM[fam]["uv"]
        for c, (P, N, Fc) in m.items():
            q = to_gltf(P, fam).astype(np.float32)
            n = N.astype(np.float32)                                   # grid axes run the same way as glTF X, Y, Z
            ax = np.abs(n).argmax(1)
            uv = (np.stack([np.where(ax == 0, q[:, 2], q[:, 0]), np.where(ax == 1, q[:, 2], q[:, 1])], -1) * uvf).astype(np.float32)
            at = {"POSITION": add(q, "VEC3", 34962, True), "NORMAL": add(n, "VEC3", 34962), "TEXCOORD_0": add(uv, "VEC2", 34962)}
            ix = add(Fc.reshape(-1), "SCALAR", 34963)
            nm = "D_%s_C_%s" % (key, pal[c])
            j["materials"].append({"name": nm, "pbrMetallicRoughness": {"baseColorFactor": [*map(float, rgb[c] ** 2.2), 1], "metallicFactor": 0, "roughnessFactor": 0.8}})
            j["meshes"].append({"name": nm, "primitives": [{"attributes": at, "indices": ix, "material": len(j["materials"]) - 1}]})
            j["nodes"].append({"name": nm, "mesh": len(j["meshes"]) - 1})
            j["scenes"][0]["nodes"].append(len(j["nodes"]) - 1)
            mn, mx = q.min(0), q.max(0)
            cen = (mn + mx) / 2
            meta[nm] = {"c": [float(-cen[0]), float(cen[1]), float(-cen[2])], "s": [float(x) for x in mx - mn]}
            if key in (keys[0], keys[-1]) and not any(r[0].startswith("D_%s_" % key) for r in refs[fname]):
                refs[fname].append((nm, meta[nm]["c"]))
            tris += len(Fc)
    j["buffers"].append({"byteLength": len(blob)})
    js = json.dumps(j, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    f = os.path.join(out, fname + ".glb")
    with open(f, "wb") as h:
        h.write(b"glTF" + struct.pack("<II", 2, 28 + len(js) + len(blob)) + struct.pack("<I", len(js)) + b"JSON" + js + struct.pack("<I", len(blob)) + b"BIN\0" + bytes(blob))
    print(f, os.path.getsize(f), "octets", len(j["meshes"]), "pieces", tris, "triangles")


def fin(box, s):
    x0, x1, y0, y1, z0, z1 = box
    return [-(x0 + x1) / 2 * s, (z0 + z1) / 2 * s, (y0 + y1) / 2 * s], [abs(x1 - x0) * s, abs(z1 - z0) * s, abs(y1 - y0) * s]


def lua(v):
    if isinstance(v, dict):
        return "{" + ", ".join("%s = %s" % (k if k.isidentifier() else '["%s"]' % k, lua(x)) for k, x in v.items()) + "}"
    if isinstance(v, (list, tuple)):
        if len(v) == 3 and all(isinstance(x, (int, float)) for x in v):
            return "Vector3.new(%s)" % ", ".join("%.4f" % x for x in v)
        return "{" + ", ".join(lua(x) for x in v) + "}"
    if isinstance(v, str):
        return '"%s"' % v
    if isinstance(v, bool):
        return "true" if v else "false"
    return "%g" % v


func = {}
for group, lst in info["func"].items():
    fam = "MO" if group.startswith("MO") else group
    s = FAM[fam]["size"]
    func[group] = []
    for p in lst:
        c, sz = fin(p["box"], s)
        e = {"name": p["name"], "c": c, "s": sz}
        if "shape" in p:
            e["shape"] = p["shape"]
        for k in ("level", "kind", "color"):
            if k in p:
                e[k] = p[k]
        func[group].append(e)


def pt(p, s):
    return [-p[0] * s, p[2] * s, p[1] * s]


anim, fxs = {}, {}                                   # moving pieces and effects of the microwaves, in the final frame
SMO = FAM["MO"]["size"]
for group, lst in ANIM.items():
    anim[group] = []
    for a in lst:
        e = {"key": a["key"], "name": a["name"], "level": a["level"], "pivot": pt(a["pivot"], SMO),
             "axis": [-a["axis"][0], a["axis"][2], a["axis"][1]], "spin": a["spin"], "bob": a["bob"] * SMO,
             "period": a["period"], "hue": a["hue"], "rock": a["rock"]}
        if "spot" in a:
            e["spot"] = a["spot"]
        anim[group].append(e)
for group, lst in info.get("fx", {}).items():
    fxs[group] = []
    for f in lst:
        e = dict(f)
        e["pos"] = pt(f["pos"], SMO)
        e["size"] = [abs(f["size"][0]) * SMO, abs(f["size"][2]) * SMO, abs(f["size"][1]) * SMO]
        if "b" in f:
            e["b"] = pt(f["b"], SMO)
        fxs[group].append(e)
if meta_path:
    # meta_path = the installer to write; its template (installer_modele.luau, same folder) gets the data block
    data = "local DONNEES = " + lua({"refs": refs, "func": func, "neon": info["neon"], "anim": anim, "fx": fxs}) + "\n"
    tpl = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "installer_modele.luau"), encoding="utf-8").read()
    assert "--@@DONNEES@@" in tpl
    with open(meta_path, "w", encoding="utf-8", newline="\n") as h:
        h.write(tpl.replace("--@@DONNEES@@\n", data))
    print(meta_path, os.path.getsize(meta_path), "octets", len(meta), "meshes")
