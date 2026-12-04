# Cleans the ForgeGUI VFX sprites for Roblox: removes the green key spill, turns white-on-black art into an alpha mask,
# centres the effect in a square, bleeds the colours under the transparent pixels (no dark fringe) and resizes to 512.
# usage: python clean_forgegui.py <input folder> <output folder>
import os, site, sys
sys.path.append(site.getusersitepackages())
import numpy as np
from PIL import Image, ImageFilter

SRC, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)
SIZE = 512
WHITE_MASK = {"impact"}      # white effect on a green key: keep only the white, as alpha
BLACK_KEY = {"runes"}        # white art on black: luminance becomes alpha


def square(rgb, a, margin=0.03):
    ys, xs = np.where(a > 0.04)
    x0, x1, y0, y1 = xs.min(), xs.max(), ys.min(), ys.max()
    cx, cy, half = (x0 + x1) / 2, (y0 + y1) / 2, max(x1 - x0, y1 - y0) / 2 * (1 + margin)
    n = int(half * 2) + 1
    R, A = np.zeros((n, n, 3), np.float32), np.zeros((n, n), np.float32)
    ox, oy = int(round(cx - half)), int(round(cy - half))
    h, w = a.shape
    sx0, sy0 = max(ox, 0), max(oy, 0)
    sx1, sy1 = min(ox + n, w), min(oy + n, h)
    R[sy0 - oy:sy1 - oy, sx0 - ox:sx1 - ox] = rgb[sy0:sy1, sx0:sx1]
    A[sy0 - oy:sy1 - oy, sx0 - ox:sx1 - ox] = a[sy0:sy1, sx0:sx1]
    return R, A


for f in sorted(os.listdir(SRC)):
    name, ext = os.path.splitext(f)
    if ext.lower() != ".png":
        continue
    px = np.asarray(Image.open(os.path.join(SRC, f)).convert("RGBA"), np.float32) / 255
    rgb, a = px[..., :3].copy(), px[..., 3].copy()
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    if name in BLACK_KEY:
        lum = rgb.max(axis=2)
        a = np.clip((lum - 0.06) / 0.9, 0, 1) * a
        line = Image.fromarray((a * 255).astype(np.uint8))
        bold = np.asarray(line.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(0.6)), np.float32) / 255
        halo = np.asarray(line.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(9)), np.float32) / 255
        a = np.clip(bold + halo * 0.4, 0, 1)
        rgb[:] = 1
    elif name in WHITE_MASK:
        a = np.clip((np.minimum(r, b) - 0.12) / 0.85, 0, 1) * a
        rgb[:] = 1
    else:
        spill = np.clip(g - np.maximum(r, b), 0, 1)
        rgb[..., 1] = g - spill
        a = a * np.clip(1 - spill * 2.6, 0, 1)
        if name == "orbe_epique":       # keep violet and white only
            violet = np.clip(((r + b) / 2 - g) * 3.2 - 0.25, 0, 1)
            white = np.clip((rgb.min(axis=2) - 0.62) / 0.25, 0, 1)
            keep = np.maximum(violet, white)
            a = a * keep
            rgb = rgb * 0.75 + np.array([0.72, 0.36, 1.0], np.float32) * 0.25 + white[..., None] * 0.2
        elif name == "soleil_legendaire":   # dark olive outline out, yellow pushed to gold
            a = a * np.clip((r - 0.62) / 0.28, 0, 1)
            rgb[..., 1] = np.minimum(rgb[..., 1], 0.80 * r + 0.20 * b)
        a[a < 0.03] = 0
    rgb, a = square(rgb, a)
    # colour bleed: blurred premultiplied colours fill the transparent area
    pm = Image.fromarray((np.dstack([rgb * a[..., None], a]) * 255).astype(np.uint8), "RGBA").filter(ImageFilter.GaussianBlur(12))
    bl = np.asarray(pm, np.float32) / 255
    fill = bl[..., :3] / np.maximum(bl[..., 3:4], 1e-3)
    rgb = np.where(a[..., None] > 0.02, rgb, np.clip(fill, 0, 1))
    out = Image.fromarray((np.clip(np.dstack([rgb, a]), 0, 1) * 255).astype(np.uint8), "RGBA").resize((SIZE, SIZE), Image.LANCZOS)
    out.save(os.path.join(OUT, name + ".png"), optimize=True)
    print(name, "alpha moyen %.3f" % (np.asarray(out)[..., 3].mean() / 255))
