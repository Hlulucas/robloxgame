# Procedural VFX textures for the item machine reveal (Microwave Anything!).
# Every texture is WHITE with an alpha mask, so Roblox tints it (ImageColor3 / ParticleEmitter.Color / Beam.Color).
import math, os, random, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = sys.argv[1] if len(sys.argv) > 1 else "out"
os.makedirs(OUT, exist_ok=True)
random.seed(7); np.random.seed(7)


def save(name, alpha, rgb=None):
    a = np.clip(alpha, 0, 1)
    h, w = a.shape
    img = np.zeros((h, w, 4), np.uint8)
    if rgb is None:
        img[..., :3] = 255
    else:
        img[..., :3] = (np.clip(rgb, 0, 1) * 255).astype(np.uint8)
    img[..., 3] = (a * 255 + 0.5).astype(np.uint8)
    Image.fromarray(img, "RGBA").save(os.path.join(OUT, name + ".png"), optimize=True)


def grid(n, m=None):
    m = m or n
    y, x = np.mgrid[0:m, 0:n].astype(np.float32)
    x = (x + 0.5) / n * 2 - 1
    y = (y + 0.5) / m * 2 - 1
    return x, y


def edge_fade(r, start=0.85, end=1.0):
    return np.clip((end - r) / (end - start), 0, 1)


# 1) soft glow
x, y = grid(256)
r = np.hypot(x, y)
save("glow", np.exp(-(r / 0.42) ** 2 * 2.2) * edge_fade(r, 0.8, 1.0))

# 2) four-point sparkle star (+ thin diagonals)
def star(n, diag=0.45):
    x, y = grid(n)
    r = np.hypot(x, y)
    core = np.exp(-(r / 0.12) ** 2)
    spike = lambda u, v: np.exp(-(np.abs(v) / (0.018 + 0.05 * np.clip(1 - np.abs(u), 0, 1) ** 3)) ** 1.3) * np.clip(1 - np.abs(u), 0, 1) ** 1.6
    a = spike(x, y) + spike(y, x)
    xd, yd = (x + y) / math.sqrt(2), (x - y) / math.sqrt(2)
    a += diag * (spike(xd * 1.6, yd) + spike(yd * 1.6, xd))
    halo = 0.35 * np.exp(-(r / 0.3) ** 2)
    return np.clip(a + core + halo, 0, 1) * edge_fade(r, 0.9, 1.0)
save("etoile", star(256))

# 3) thin ring (shockwave edge)
x, y = grid(512)
r = np.hypot(x, y)
save("anneau", np.exp(-((r - 0.86) / 0.035) ** 2) + 0.25 * np.exp(-((r - 0.86) / 0.11) ** 2))

# 4) thick shockwave (filled towards the edge)
inner = np.clip(r / 0.9, 0, 1) ** 5
edge = np.exp(-((r - 0.9) / 0.03) ** 2)
save("onde", np.clip(np.where(r < 0.9, inner * 0.8, 0) + edge, 0, 1) * edge_fade(r, 0.95, 1.0))

# 5) sunburst (12 clean rays) for behind the revealed item
th = np.arctan2(y, x)
rays = np.clip(np.cos(th * 12) * 1.6 - 0.35, 0, 1)
fade = np.clip(1 - r, 0, 1) ** 1.2
save("soleil", np.clip(rays * fade + 0.55 * np.exp(-(r / 0.35) ** 2), 0, 1))

# 6) god rays: many rays of random width and strength
a = np.zeros_like(r)
for _ in range(34):
    ang = random.uniform(-math.pi, math.pi)
    width = random.uniform(0.02, 0.09)
    strength = random.uniform(0.35, 1.0)
    d = np.angle(np.exp(1j * (th - ang)))
    a = np.maximum(a, strength * np.exp(-(d / width) ** 2))
save("rayons", np.clip(a * np.clip(1 - r, 0, 1) ** 0.9 + 0.5 * np.exp(-(r / 0.28) ** 2), 0, 1))

# 7) crescent slash (anime cut)
x, y = grid(512)
c1 = np.hypot(x, y + 0.15)
c2 = np.hypot(x, y + 0.42)
band = np.clip((0.82 - c1) / 0.02, 0, 1) * np.clip((c2 - 0.95) / 0.05, 0, 1)
taper = np.clip(1 - np.abs(x) / 0.85, 0, 1) ** 0.8
bright = np.exp(-((c1 - 0.80) / 0.03) ** 2) * np.clip((c2 - 0.9) / 0.08, 0, 1)
save("entaille", np.clip((band * 0.85 + bright) * taper, 0, 1))

# 8) speed streak (particles / flares)
x, y = grid(256, 64)
save("trainee", np.exp(-(y / 0.18) ** 2) * np.clip(1 - np.abs(x), 0, 1) ** 1.5 + 0.0)

# 9) soft beam profile (light pillars): bright centre line across V
x, y = grid(128, 128)
save("faisceau", np.exp(-(y / 0.42) ** 2) * 0.75 + np.exp(-(y / 0.08) ** 2) * 0.5)


# 10) lightning bolts (vertical, branching) + a horizontal one for Beams
def bolt_points(p0, p1, rough, depth):
    pts = [p0, p1]
    for _ in range(depth):
        new = [pts[0]]
        for a_, b_ in zip(pts, pts[1:]):
            mx, my = (a_[0] + b_[0]) / 2, (a_[1] + b_[1]) / 2
            dx, dy = b_[0] - a_[0], b_[1] - a_[1]
            L = math.hypot(dx, dy)
            nx, ny = -dy / (L + 1e-6), dx / (L + 1e-6)
            off = random.uniform(-1, 1) * rough * L
            new += [(mx + nx * off, my + ny * off), b_]
        pts = new
    return pts


def draw_bolt(size, p0, p1, branches, seed, width=5, rough=0.32):
    random.seed(seed)
    W, H = size
    core = Image.new("L", size, 0)
    d = ImageDraw.Draw(core)
    main = bolt_points(p0, p1, rough, 7)
    d.line(main, fill=255, width=width, joint="curve")
    for _ in range(branches):
        i = random.randint(len(main) // 6, len(main) * 4 // 5)
        sx, sy = main[i]
        ang = math.atan2(p1[1] - p0[1], p1[0] - p0[0]) + random.choice([-1, 1]) * random.uniform(0.35, 0.9)
        L = random.uniform(0.12, 0.3) * math.hypot(W, H)
        ex, ey = sx + math.cos(ang) * L, sy + math.sin(ang) * L
        d.line(bolt_points((sx, sy), (ex, ey), 0.35, 5), fill=200, width=max(1, width - 2), joint="curve")
    glow = core.filter(ImageFilter.GaussianBlur(width * 2.2))
    glow2 = core.filter(ImageFilter.GaussianBlur(width * 6))
    a = np.asarray(core, np.float32) / 255 + np.asarray(glow, np.float32) / 255 * 1.4 + np.asarray(glow2, np.float32) / 255 * 0.9
    return np.clip(a, 0, 1)


save("eclair_a", draw_bolt((512, 512), (250, 0), (270, 512), 4, 11))
save("eclair_b", draw_bolt((512, 512), (200, 0), (320, 512), 6, 23))
save("eclair_c", draw_bolt((512, 512), (300, 0), (190, 512), 3, 37))
save("eclair_beam", draw_bolt((512, 128), (0, 64), (512, 64), 1, 51, width=4, rough=0.09))

# 11) anime speed lines (full screen, empty centre)
S = 1024
img = Image.new("L", (S, S), 0)
d = ImageDraw.Draw(img)
cx = cy = S / 2
for _ in range(150):
    ang = random.uniform(0, math.tau)
    r0 = random.uniform(0.42, 0.7) * S * 0.72
    half = random.uniform(0.002, 0.011)
    R = S
    pts = [(cx + math.cos(ang) * r0, cy + math.sin(ang) * r0),
           (cx + math.cos(ang - half) * R, cy + math.sin(ang - half) * R),
           (cx + math.cos(ang + half) * R, cy + math.sin(ang + half) * R)]
    d.polygon(pts, fill=random.randint(170, 255))
a = np.asarray(img.filter(ImageFilter.GaussianBlur(1.2)), np.float32) / 255
save("vitesse", a)

# 12) glass crack (mythic glitch)
S = 1024
img = Image.new("L", (S, S), 0)
d = ImageDraw.Draw(img)
cx, cy = S * 0.52, S * 0.47
spokes = []
for k in range(13):
    ang = k / 13 * math.tau + random.uniform(-0.18, 0.18)
    pts = [(cx, cy)]
    rr = 0
    a_ = ang
    while rr < S * 0.75:
        rr += random.uniform(25, 60)
        a_ += random.uniform(-0.12, 0.12)
        pts.append((cx + math.cos(a_) * rr, cy + math.sin(a_) * rr))
    spokes.append(pts)
    d.line(pts, fill=255, width=3)
for ring_r in (70, 150, 250, 370):
    for k in range(len(spokes)):
        A, B = spokes[k], spokes[(k + 1) % len(spokes)]
        ia = min(range(len(A)), key=lambda i: abs(math.hypot(A[i][0] - cx, A[i][1] - cy) - ring_r * random.uniform(0.85, 1.15)))
        ib = min(range(len(B)), key=lambda i: abs(math.hypot(B[i][0] - cx, B[i][1] - cy) - ring_r * random.uniform(0.85, 1.15)))
        if random.random() < 0.8:
            mid = ((A[ia][0] + B[ib][0]) / 2 + random.uniform(-12, 12), (A[ia][1] + B[ib][1]) / 2 + random.uniform(-12, 12))
            d.line([A[ia], mid, B[ib]], fill=210, width=2)
core = np.asarray(img, np.float32) / 255
glow = np.asarray(img.filter(ImageFilter.GaussianBlur(4)), np.float32) / 255
save("fissure", np.clip(core + glow * 0.9, 0, 1))

# 13) energy orb with swirl
x, y = grid(512)
r = np.hypot(x, y)
th = np.arctan2(y, x)
swirl = 0.5 + 0.5 * np.sin(5 * th + 14 * r) * np.sin(3 * th - 9 * r + 1.3)
body = np.clip(1 - (r / 0.62) ** 2, 0, 1)
rim = np.exp(-((r - 0.6) / 0.06) ** 2)
corona = 0.45 * np.exp(-((r - 0.6) / 0.25) ** 2) * (0.6 + 0.4 * swirl)
save("orbe", np.clip(body * (0.55 + 0.45 * swirl) + rim + corona + np.exp(-(r / 0.2) ** 2), 0, 1) * edge_fade(r, 0.92, 1.0))

# 14) vignette (alpha only at the edges)
x, y = grid(512)
r = np.hypot(x * 0.9, y)
save("vignette", np.clip((r - 0.45) / 0.75, 0, 1) ** 1.6)

# 15) confetti (rounded rectangle) and a plain dot
x, y = grid(64, 64)
save("confetti", np.clip((0.92 - np.maximum(np.abs(x), np.abs(y) * 1.9)) / 0.08, 0, 1))
save("point", np.clip((0.95 - np.hypot(x, y)) / 0.12, 0, 1))

print("ok", sorted(os.listdir(OUT)))
