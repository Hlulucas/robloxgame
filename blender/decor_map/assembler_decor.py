# Cubes made by decor_map.py (.npz) -> contact sheet + GLB files at real size (meshes named D_<name>_C_<hex>, origin on the ground)
# usage: python assembler.py <npz folder> <voxeliser.py folder> <sheet.png> [<glb folder>]
import glob, json, os, struct, sys, site
sys.path.append(site.getusersitepackages())
src, vox, sheet = sys.argv[1:4]
out = sys.argv[4] if len(sys.argv) > 4 else None
sys.path.insert(0, vox)
import numpy as np
from PIL import Image, ImageDraw, ImageFont
import voxeliser as V

items = []
for f in sorted(glob.glob(os.path.join(src, "*.npz"))):
    d = np.load(f)
    g, pal = d["g"], [str(p) for p in d["pal"]]
    sol = g >= 0
    # drop crumbs: cubes with no neighbour at all
    p = np.pad(sol, 1).astype(int)
    nb = sum(np.roll(p, s, a) for a in range(3) for s in (-1, 1))[1:-1, 1:-1, 1:-1]
    sol &= nb > 0
    m = V.greedy(sol, np.where(sol, g, 0).astype(int), len(pal))
    items.append((os.path.basename(f)[:-4], float(d["size"]), m, np.array([[int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)] for h in pal]), pal, sol.shape))

W = 330
cols = 6
rows = -(-len(items) // cols)
o = Image.new("RGB", (W * cols, (W + 34) * rows), (70, 120, 170)); dr = ImageDraw.Draw(o)
font = ImageFont.truetype("C:/Windows/Fonts/arialbd.ttf", 20)
tmp = os.path.join(src, "_v.png")
for i, (key, name, m, pal, hx, dim) in enumerate(items):
    V.preview(tmp, m, pal, views=((28, 18),), size=W)
    x, y = i % cols * W, i // cols * (W + 34)
    o.paste(Image.open(tmp), (x, y))
    tris = sum(len(a[2]) for a in m.values())
    dr.text((x + W / 2, y + W + 12), "%s  %dx%d studs (%d)" % (key, dim[0] * name, dim[1] * name, tris), font=font, fill="white", anchor="mm")
o.save(sheet)
print(len(items), "objets", sum(sum(len(a[2]) for a in it[2].values()) for it in items), "triangles")

if out:
    os.makedirs(out, exist_ok=True)
    half = -(-len(items) // 2)
    for part in range(2):
        j = {"asset": {"version": "2.0", "generator": "assembler"}, "scene": 0, "scenes": [{"nodes": []}], "nodes": [], "meshes": [], "materials": [],
             "accessors": [], "bufferViews": [], "buffers": []}
        blob = b""

        def add(arr, typ, target, mm=False):
            global blob
            raw = arr.tobytes()
            j["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(raw), "target": target})
            blob += raw + b"\0" * (-len(raw) % 4)
            a = {"bufferView": len(j["bufferViews"]) - 1, "componentType": 5125 if arr.dtype == np.uint32 else 5126,
                 "count": arr.size if typ == "SCALAR" else len(arr), "type": typ}
            if mm:
                a["min"], a["max"] = arr.min(0).tolist(), arr.max(0).tolist()
            j["accessors"].append(a)
            return len(j["accessors"]) - 1

        for n, (key, name, m, pal, hx, dim) in enumerate(items[part * half:(part + 1) * half]):
            sc = name
            off = np.array([(n % 4) * 60.0, 0, (n // 4) * 60.0])
            for c, (P, N, F) in m.items():
                q = ((P - np.array([dim[0] / 2, 0, dim[2] / 2])) * sc + off).astype(np.float32)
                ax = np.abs(N).argmax(1)
                uv = np.stack([np.where(ax == 0, q[:, 2], q[:, 0]), np.where(ax == 1, q[:, 2], q[:, 1])], -1).astype(np.float32)
                at = {"POSITION": add(q, "VEC3", 34962, True), "NORMAL": add(N, "VEC3", 34962), "TEXCOORD_0": add(uv, "VEC2", 34962)}
                ix = add(F.reshape(-1), "SCALAR", 34963)
                nm = "D_%s_C_%s" % (key, hx[c])
                j["materials"].append({"name": nm, "pbrMetallicRoughness": {"baseColorFactor": [*map(float, pal[c] ** 2.2), 1], "metallicFactor": 0, "roughnessFactor": 0.8}})
                j["meshes"].append({"name": nm, "primitives": [{"attributes": at, "indices": ix, "material": len(j["materials"]) - 1}]})
                j["nodes"].append({"name": nm, "mesh": len(j["meshes"]) - 1})
                j["scenes"][0]["nodes"].append(len(j["nodes"]) - 1)
        j["buffers"].append({"byteLength": len(blob)})
        js = json.dumps(j, separators=(",", ":")).encode()
        js += b" " * (-len(js) % 4)
        f = os.path.join(out, "decor_%d.glb" % (part + 1))
        with open(f, "wb") as h:
            h.write(b"glTF" + struct.pack("<II", 2, 28 + len(js) + len(blob)) + struct.pack("<I", len(js)) + b"JSON" + js + struct.pack("<I", len(blob)) + b"BIN\0" + blob)
        print(f, os.path.getsize(f), "octets", len(j["meshes"]), "pieces")
