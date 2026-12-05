# Flat sun mosaic of the plaza (around the fountain) -> GLB, one mesh per colour
import json, math, struct, sys
import numpy as np
T = 0.12
M = {}


def sector(r0, r1, a0, a1, col, step=3.75):
    n = max(1, round(math.degrees(a1 - a0) / step))
    V, N, F = M.setdefault(col, ([], [], []))
    for i in range(n):
        b0, b1 = a0 + (a1 - a0) * i / n, a0 + (a1 - a0) * (i + 1) / n
        q = [(r0, b0), (r1, b0), (r1, b1), (r0, b1)]
        top = [(r * math.cos(a), T, r * math.sin(a)) for r, a in q]
        o = len(V); V += top; N += [(0, 1, 0)] * 4; F += [(o, o + 2, o + 1), (o, o + 3, o + 2)]
        for k in (1, 3):                       # outer and inner edges give the piece its thickness
            a, b = top[k], top[(k + 1) % 4]
            m = (b0 + b1) / 2; s = 1 if k == 1 else -1
            o = len(V); V += [a, b, (b[0], 0, b[2]), (a[0], 0, a[2])]; N += [(s * math.cos(m), 0, s * math.sin(m))] * 4
            F += [(o, o + 1, o + 2), (o, o + 2, o + 3)]


TAU = 2 * math.pi
sector(19.4, 21, 0, TAU, "ffc81e")
for i in range(24):
    sector(21, 35.5, i * TAU / 24, (i + 1) * TAU / 24, ["fff1d8", "ffd08a"][i % 2])
sector(35.5, 37, 0, TAU, "ff6b7a")
for i in range(48):
    sector(37, 43.4, i * TAU / 48, (i + 1) * TAU / 48, ["fff6ec", "8fe3e8"][i % 2])
sector(43.4, 45.6, 0, TAU, "ffc81e")
j = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": []}], "nodes": [], "meshes": [], "materials": [], "accessors": [], "bufferViews": [], "buffers": []}
blob = b""


def add(arr, typ, target, mm=False):
    global blob
    raw = arr.tobytes()
    j["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(raw), "target": target})
    blob += raw + bytes(-len(raw) % 4)
    a = {"bufferView": len(j["bufferViews"]) - 1, "componentType": 5125 if arr.dtype == np.uint32 else 5126, "count": arr.size if typ == "SCALAR" else len(arr), "type": typ}
    if mm: a["min"], a["max"] = arr.min(0).tolist(), arr.max(0).tolist()
    j["accessors"].append(a)
    return len(j["accessors"]) - 1


for c, (V, N, F) in M.items():
    P, N, F = np.array(V, np.float32), np.array(N, np.float32), np.array(F, np.uint32)
    at = {"POSITION": add(P, "VEC3", 34962, True), "NORMAL": add(N, "VEC3", 34962), "TEXCOORD_0": add(P[:, [0, 2]].copy(), "VEC2", 34962)}
    ix = add(F.reshape(-1), "SCALAR", 34963)
    j["materials"].append({"name": "D_mosaique_C_" + c, "pbrMetallicRoughness": {"baseColorFactor": [*[(int(c[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4)], 1]}})
    j["meshes"].append({"name": "D_mosaique_C_" + c, "primitives": [{"attributes": at, "indices": ix, "material": len(j["materials"]) - 1}]})
    j["nodes"].append({"name": "D_mosaique_C_" + c, "mesh": len(j["meshes"]) - 1}); j["scenes"][0]["nodes"].append(len(j["nodes"]) - 1)
    print(c, len(F))
j["buffers"].append({"byteLength": len(blob)})
js = json.dumps(j, separators=(",", ":")).encode(); js += b" " * (-len(js) % 4)
open(sys.argv[1], "wb").write(b"glTF" + struct.pack("<II", 2, 28 + len(js) + len(blob)) + struct.pack("<I", len(js)) + b"JSON" + js + struct.pack("<I", len(blob)) + b"BIN" + bytes(1) + blob)
