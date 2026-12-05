# Textures for the WOW pass of the machine reveal. Run through SKILL_DIR/scripts/blender_job.py
import numpy

RNG = numpy.random.default_rng(31)
NOISE = fx.tex_noise(256, scale=6, seed=4)

# Anime speed lines for the screen: thin uneven wedges from the edge toward the centre, clear middle
LINES = [(RNG.uniform(0, 2 * numpy.pi), RNG.uniform(0.42, 0.72), RNG.uniform(0.004, 0.016)) for _ in range(70)]
def speedlines(size):
    x, y = fx.tex_coords(size)
    r, a = fx.tex_polar(x, y)
    field = numpy.zeros_like(x)
    for ang, start, width in LINES:
        d = numpy.abs(numpy.angle(numpy.exp(1j * (a - ang))))
        w = width * numpy.clip((r - start) / 0.9, 0, 1)                # thin at the inner tip, wider out
        field = numpy.maximum(field, (d < w) * numpy.clip((r - start) * 6, 0, 1))
    return numpy.clip(field, 0, 1)

# Vignette: dark corners only
def vignette(size):
    x, y = fx.tex_coords(size)
    r = numpy.hypot(x * 0.9, y)
    return numpy.clip((r - 0.62) / 0.55, 0, 1) ** 1.6

# Streak: a tapered energy line drawn vertically (head at the top)
def streak(size):
    x, y = fx.tex_coords(size)
    u = (y + 1) / 2
    w = 0.02 + 0.16 * u ** 2
    return fx.tex_edge(w - numpy.abs(x), soft=0.02) * numpy.clip(u * 1.6, 0, 1)

# Lightning: forked bolts that flicker, flipbook
def bolt_path(rng, n=9, reach=0.72):
    ys = numpy.linspace(reach, -reach, n)
    xs = numpy.cumsum(rng.uniform(-0.22, 0.22, n)) * 0.6
    xs = numpy.clip(xs - xs.mean(), -0.4, 0.4)
    return numpy.stack([xs, ys], 1)
def lightning(t, size):
    rng = numpy.random.default_rng(int(t * 15) + 3)                     # a new bolt every frame
    x, y = fx.tex_coords(size)
    field = numpy.full_like(x, -1.0)
    main = bolt_path(rng)
    w = 0.11 * (1 - t * 0.5)
    field = numpy.maximum(field, fx.tex_stroke(x, y, main, [w, w * 0.8, w * 0.35]))
    for _ in range(2):
        k = rng.integers(2, 6)
        start = main[k]
        tip = numpy.clip(start + numpy.array([rng.choice([-1, 1]) * rng.uniform(0.2, 0.38), -rng.uniform(0.15, 0.35)]), -0.7, 0.7)
        mid = (start + tip) / 2 + rng.uniform(-0.08, 0.08, 2)
        field = numpy.maximum(field, fx.tex_stroke(x, y, numpy.stack([start, mid, tip]), [w * 0.6, 0.0]))
    halo = fx.tex_stroke(x, y, main, w * 2.2)
    glow = 0.3 * fx.tex_edge(halo, soft=0.06)
    return numpy.clip(fx.tex_edge(field, soft=0.006) + glow, 0, 1) * (1 - numpy.clip((t - 0.7) * 3.3, 0, 1))

# Lightning for a Beam: one long jagged bolt drawn vertically
def lightning_strip(size):
    rng = numpy.random.default_rng(9)
    x, y = fx.tex_coords(size)
    path = bolt_path(rng, 14, 0.97)
    path[:, 0] *= 0.55
    core = fx.tex_stroke(x, y, path, 0.08)
    glow = fx.tex_stroke(x, y, path, 0.26)
    return numpy.clip(fx.tex_edge(core, soft=0.006) + 0.35 * fx.tex_edge(glow, soft=0.08), 0, 1)

# Spinning coin: a disc that narrows and widens, rim darker, a lit band and a dollar-like mark
def coin(t, size):
    x, y = fx.tex_coords(size)
    c = numpy.cos(t * 2 * numpy.pi)
    sx = max(abs(c), 0.12)
    xr = x / sx
    r = numpy.hypot(xr, y)
    alpha = fx.tex_edge(0.78 - r, soft=0.01)
    rim = fx.tex_edge(r - 0.62, soft=0.01)
    band = numpy.exp(-((x - 0.35 * c * 0.8) / (0.12 * sx + 0.02)) ** 2)
    mark = fx.tex_edge(0.08 - numpy.abs(xr), soft=0.01) * fx.tex_edge(0.42 - numpy.abs(y), soft=0.01) * (abs(c) > 0.35)
    value = 0.78 - 0.28 * rim + 0.22 * band - 0.3 * mark
    return alpha, numpy.clip(value, 0.2, 1)

# Ground cracks, jagged, forking once
def cracks(size):
    x, y = fx.tex_coords(size)
    rng = numpy.random.default_rng(4)
    field = numpy.full_like(x, -1.0)
    for i in range(7):
        angle = i / 7 * 2 * numpy.pi + rng.uniform(-0.4, 0.4)
        steps = numpy.linspace(0.05, rng.uniform(0.55, 0.95), 7)
        wander = numpy.cumsum(rng.uniform(-0.35, 0.35, 7)) * 0.25
        pts = numpy.stack([numpy.cos(angle + wander) * steps, numpy.sin(angle + wander) * steps], 1)
        root = rng.uniform(0.05, 0.08)
        field = numpy.maximum(field, fx.tex_stroke(x, y, pts, [root, root * 0.6, 0.0]))
        fork = pts[rng.integers(2, 4)]
        turn = angle + rng.choice([-1, 1]) * rng.uniform(0.5, 0.9)
        tip = fork + numpy.array([numpy.cos(turn), numpy.sin(turn)]) * rng.uniform(0.15, 0.3)
        field = numpy.maximum(field, fx.tex_stroke(x, y, numpy.stack([fork, (fork + tip) / 2 + rng.uniform(-0.04, 0.04, 2), tip]), [root * 0.5, 0.0]))
    return fx.tex_edge(field, soft=0.004)

# Implosion: a ring whose spikes point inward, uneven
SPK = [(i * 2 * numpy.pi / 17 + RNG.uniform(-0.15, 0.15), RNG.uniform(0.25, 0.5), RNG.uniform(0.08, 0.16)) for i in range(17)]
def implosion(size):
    x, y = fx.tex_coords(size)
    r, a = fx.tex_polar(x, y)
    field = 0.05 - numpy.abs(r - 0.86)
    for ang, depth, width in SPK:
        d = numpy.abs(numpy.angle(numpy.exp(1j * (a - ang))))
        tip = 0.86 - depth * numpy.clip(1 - d / width, 0, 1) ** 1.4
        # outside the spike the field must be negative (0 would come out half transparent)
        field = numpy.maximum(field, numpy.where(d < width, numpy.minimum(r - tip, 0.86 - r + 0.04), -1.0))
    return fx.tex_edge(field, soft=0.006)

# Crisp four-point star for sparkles
def star(size):
    x, y = fx.tex_coords(size)
    p = 0.42
    return fx.tex_edge(0.92 - (numpy.abs(x) ** p + numpy.abs(y * 1.08) ** p) ** (1 / p), soft=0.006)

fx.draw_texture("SpeedLines", speedlines, size=1024)
fx.draw_texture("Vignette", vignette, size=512)
fx.draw_texture("Streak", streak, size=256)
fx.draw_flipbook("Lightning", lightning, grid=4, fps=30)
fx.draw_texture("LightningStrip", lightning_strip, size=512)
fx.draw_flipbook("Coin", coin, grid=4, fps=20, loop=True)
fx.draw_texture("Cracks", cracks, size=512)
fx.draw_texture("Implosion", implosion, size=512)
fx.draw_texture("Star", star, size=512)
