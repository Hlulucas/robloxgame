# Blender 5.x, headless:  blender --background --python machines.py -- <out folder> [model ...]
# The 6 microwaves (one machine per line, + what appears at level 3 and level 5, + moving pieces and effects), the item machine (+ level 2 and 3)
# and the display pedestal of Microwave Anything, in stud cubes like the items and the island scenery.
# Every family is cut on a FIXED grid, so the body, the door and the add-ons of one model line up exactly.
# Units: 1 unit = 1 cube. Z up, the front looks at -Y, the viewer's right is +X (the control panel side).
# Functional parts (glass, cavity glow, screens, hit boxes) are NOT cubes: they are written in <out>/fonctions.json
# and created as Roblox parts by the installer.
import os, sys, json, random
exec(open(os.path.join(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("--python") + 1])), "..", "decor_map", "voxlib.py"), encoding="utf-8").read())

# ------------------------------------------------------------------ grids (cube units, Blender axes) and stud size of a cube
# Microwaves are built at HALF size (the game scales them x2): a cube is 0.125 stud in the template, 0.25 in game.
FAMILIES = {
    "MO": {"lo": (-27, -23, 0), "hi": (27, 24, 64), "size": 0.125, "uv": 2.0},
    "SOCLE": {"lo": (-9, -9, 0), "hi": (9, 9, 13), "size": 0.2, "uv": 1.0},
    "MACH": {"lo": (-24, -9, 0), "hi": (24, 10, 40), "size": 0.3, "uv": 1.0},
}
FUNC = {}      # model family key -> list of functional parts
NEON = set()   # colours that glow in Roblox


def neon(hx):
    NEON.add(hx)
    return hx


def fpart(key, name, b, **extra):
    FUNC.setdefault(key, []).append({"name": name, "box": list(b), **extra})


def xform(ob, M, loc=(0, 0, 0)):
    for v in ob.data.vertices:
        v.co = M @ v.co + Vector(loc)
    return ob


def rotx(a): return Matrix.Rotation(math.radians(a), 3, "X")
def roty(a): return Matrix.Rotation(math.radians(a), 3, "Y")
def rotz(a): return Matrix.Rotation(math.radians(a), 3, "Z")


def side_prism(pts, x0, x1, col=None, mode="add"):
    """2D outline in the YZ plane (a side face), extruded along X"""
    n = len(pts)
    v = [(x0, y, z) for y, z in pts] + [(x1, y, z) for y, z in pts]
    f = [tuple(range(n - 1, -1, -1)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
    return reg(v, f, col, mode)


def octo(r, c, z0, z1, col=None, mode="add", cx=0, cy=0):
    """octagon seen from above (half size r, corners cut by c), extruded along Z"""
    pts = [(r - c, -r), (r, -r + c), (r, r - c), (r - c, r), (-r + c, r), (-r, r - c), (-r, -r + c), (-r + c, -r)]
    n = len(pts)
    v = [(cx + x, cy + y, z0) for x, y in pts] + [(cx + x, cy + y, z1) for x, y in pts]
    f = [tuple(range(n - 1, -1, -1)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
    return reg(v, f, col, mode)


def crystal(loc, r, h, col, tilt=(0, 0), spin=0):
    """hexagonal ice crystal with a pointed tip, standing on loc"""
    ob = lathe([(0, 0), (r, 0), (r, h * 0.72), (0.05, h), (0, h)], col, seg=6, a0=math.radians(spin))
    return xform(ob, rotx(tilt[0]) @ roty(tilt[1]), loc)


def flame(cx, z0, h, w, y0, y1, col):
    n = 10
    left = [(cx - w / 2 * (1 - (k / n) ** 1.6) - 0.6 * math.sin(k / n * math.pi), z0 + h * k / n) for k in range(n + 1)]
    right = [(cx + w / 2 * (1 - (k / n) ** 1.3) + 0.4 * math.sin(k / n * math.pi), z0 + h * 0.86 * k / n) for k in range(n, -1, -1)]
    return prism(left + right[1:], y0, y1, col)


def speckle(seed, n, cols, faces):
    """random 1-cube dots painted on body faces: faces = list of (axis, value, (a0, a1), (b0, b1))"""
    rnd = random.Random(seed)
    for _ in range(n):
        ax, val, ra, rb = rnd.choice(faces)
        a, b = rnd.randrange(*ra), rnd.randrange(*rb)
        c = rnd.choice(cols)
        if ax == "x":
            box(val - 1, val + 1, a, a + 1, b, b + 1, c, "paint")
        elif ax == "y":
            box(a, a + 1, val - 1, val + 1, b, b + 1, c, "paint")
        else:
            box(a, a + 1, b, b + 1, val - 1, val + 1, c, "paint")


SIDES = [("x", -14, (-9, 9), (4, 20)), ("x", 14, (-9, 9), (4, 20)), ("y", 10, (-13, 13), (4, 20))]

# ================================================================== microwaves
# Every line is its own machine, not a recoloured box: a silhouette (legs, ice, volcano, tracks, hover pad...),
# moving pieces (ANIM: own cubes, turned / bobbed on every client by StarterPlayerScripts.MicroOndesAnim)
# and effects (FX: particles, lights, electric arcs, created by the installer).
# Core: body x[-14,14] y[-10,10] z[2+L,22+L] (L = lift of the model), cavity x[-12,4], control panel column x[6,14],
# door x[-14,5] y[-12,-10]. Keep clear: the front-left corner (x < -14, y < -11: the door opens to 110 degrees)
# and the top of the panel column (x 6..14, y -8..8: the level pips stand there).
DK = "2f2f3a"
CHR, CHRL, CHRD = "c9d2de", "f0f4f9", "97a3b6"
ANIM, FX, EXTRA = {}, {}, {}


def animated(group, level, name, pivot, fn, axis=(0, 0, 1), spin=0, bob=0, period=1.6, hue=0, rock=0, spot=None):
    """a piece that moves in game: its own cubes (key <group>_a<level>_<name>), turned about axis / bobbed around pivot.
    spin in degrees/s (positive = counterclockwise seen from above), bob in cubes, hue in colour turns/s, rock in degrees"""
    key = "%s_a%d_%s" % (group, level, name)
    EXTRA[key] = (fn, group)
    e = {"key": key, "name": name, "level": level, "pivot": [float(v) for v in pivot], "axis": [float(v) for v in axis],
         "spin": spin, "bob": bob, "period": period, "hue": hue, "rock": rock}
    if spot:
        e["spot"] = spot
    ANIM.setdefault(group, []).append(e)


def fx(group, kind, level, pos, size=(2, 2, 2), **extra):
    """particles / light / electric arc (presets in installer_modele.luau); pos and size in cubes"""
    e = {"kind": kind, "level": level, "pos": [float(v) for v in pos], "size": [float(v) for v in size]}
    for k, v in extra.items():
        e[k] = [float(x) for x in v] if isinstance(v, (list, tuple)) else v
    FX.setdefault(group, []).append(e)


def chassis(key, body, panel, inside, L=0, round_=1, plate="e9eef5", button="ff3b4f", screen=DK, win=(-11, 2, 6, 18),
            door_y=(-12, -10)):
    box(-14, 14, -10, 10, 2 + L, 22 + L, body, b=round_)
    box(6, 14, -11, -9, 3 + L, 21 + L, panel, "paint")                  # control panel skin
    box(5, 6, -11, -9, 3 + L, 21 + L, DK, "paint")                      # seam between door and panel
    box(-12, 4, -11, 8, 4 + L, 20 + L, None, "sub")                      # cavity
    box(-13, 5, -10.5, 9, 3 + L, 21 + L, inside, "paint")
    cyl(5.5, 4 + L, 4.8 + L, plate, loc=(-4, -1, 0))                    # turntable
    cyl(1.2, 4 + L, 5.4 + L, CHRD, loc=(-4, -1, 0))
    box(7, 13, -11, -9, 16 + L, 20 + L, screen, "paint")                 # behind the Ecran part
    box(8, 12, -11, -10, 4 + L, 6 + L, neon(button))                     # START
    x0, x1, z0, z1 = win
    ym = (door_y[0] + door_y[1]) / 2
    fpart(key, "Vitre", (x0, x1, ym - 0.2, ym + 0.2, z0 + L, z1 + L))
    fpart(key, "Cavite", (-12, 4, 7.6, 8, 4 + L, 20 + L))
    fpart(key, "Ecran", (7, 13, -10.25, -10, 16 + L, 20 + L))
    fpart(key, "Panneau", (6, 14, -10, 10, 2 + L, 22 + L))             # holds the Cuisiner prompt, pips on its top
    fpart(key, "Collision", (-14, 14, -10, 10, 0, 22 + L))


def door(frame, rim, handle, win=(-11, 2, 6, 18), y=(-12, -10), b=1.5, L=0):
    x0, x1, z0, z1 = win
    z0, z1 = z0 + L, z1 + L
    box(-14, 5, y[0], y[1], 3 + L, 21 + L, frame, b=b)
    if rim:
        box(x0 - 1, x1 + 1, y[0] - 1, y[0] + 0.6, z0 - 1, z1 + 1, rim, "paint")
    box(x0, x1, y[0] - 2, y[1] + 2, z0, z1, None, "sub")
    if handle:
        box(3, 4, y[0] - 1, y[0], z0 + 1, z0 + 2, handle); box(3, 4, y[0] - 1, y[0], z1 - 2, z1 - 1, handle)
        box(3, 4, y[0] - 2, y[0] - 1, z0 + 1, z1 - 1, handle)


def dial(x, z, r, base, knob, y=-10):
    cyl(r, y - 1, y, base, loc=(x, 0, z), axis="y")
    cyl(r * 0.6, y - 2, y - 1, knob, loc=(x, 0, z), axis="y")


def flame_pts(c, z0, h, w):
    n = 10
    left = [(c - w / 2 * (1 - (k / n) ** 1.6) - 0.6 * math.sin(k / n * math.pi), z0 + h * k / n) for k in range(n + 1)]
    right = [(c + w / 2 * (1 - (k / n) ** 1.3) + 0.4 * math.sin(k / n * math.pi), z0 + h * 0.86 * k / n) for k in range(n, -1, -1)]
    return left + right[1:]


def sector(r0, r1, a0, a1, h, col, n=6):
    """flat ring sector (radii r0..r1, angles a0..a1 in radians) centred on z = 0, thickness h"""
    pts = [(r1 * math.cos(a0 + (a1 - a0) * i / n), r1 * math.sin(a0 + (a1 - a0) * i / n)) for i in range(n + 1)]
    pts += [(r0 * math.cos(a1 - (a1 - a0) * i / n), r0 * math.sin(a1 - (a1 - a0) * i / n)) for i in range(n + 1)]
    m = len(pts)
    v = [(x, y, -h / 2) for x, y in pts] + [(x, y, h / 2) for x, y in pts]
    f = [tuple(range(m - 1, -1, -1)), tuple(range(m, 2 * m))] + [(i, (i + 1) % m, (i + 1) % m + m, i + m) for i in range(m)]
    return reg(v, f, col, "add")


def side_faces(L):
    return [("x", -14, (-9, 9), (4 + L, 20 + L)), ("x", 14, (-9, 9), (4 + L, 20 + L)), ("y", 10, (-13, 13), (4 + L, 20 + L))]


# ------------------------------------------------------------ 1 Classique -> "Diner 1955"
# cherry red & cream bubble oven on splayed chrome legs, chrome speed lines, Cadillac tail fins with neon lights,
# rabbit-ear antenna.  Level 3: rainbow neon jukebox arch (its colours cycle).  Level 5: a Googie starburst sign turns on a pole.
CR, CRL, CRD = "f3efe4", "fffdf6", "d6cebb"
RD, RDL, RDD = "e23b3b", "ff6a5e", "b02727"
G, GL, GD = "ffc81e", "fff0a0", "e0900c"
L1 = 6


def mo1_corps():
    L = L1
    chassis("MO1", CR, "dfe3ea", "fbf6ea", L=L, round_=4)
    for y0, s in ((-10, 1), (10, -1)):                                    # rounded top edges, front and back
        side_prism([(y0, 22.5 + L), (y0 + s * 2.5, 22.5 + L), (y0, 20 + L)], -15, 15, None, "sub")
    for x0, x1 in ((13, 15), (-15, -13)):                                 # two-tone sides + swept chrome speed lines
        box(x0, x1, -11, 11, 2 + L, 12 + L, RD, "paint")
        box(x0, x1, -11, 11, 12 + L, 13 + L, CHR, "paint")
        for k, z in enumerate((15, 17.5, 20)):
            box(x0, x1, -6 + 3 * k, 11, z + L, z + 1 + L, CHR, "paint")
    box(-15, 15, 9, 11, 2 + L, 12 + L, RD, "paint")
    box(-15, 15, 9, 11, 12 + L, 13 + L, CHR, "paint")
    box(-15, 15, -11, 11, L + 1, L + 2.5, CHR, b=1)                       # chrome bumper all around the bottom
    tube([(-13, -11.8, L + 1.6), (13, -11.8, L + 1.6)], 0.75, CHRL)      # front bumper bar
    for sx in (-1, 1):                                                    # splayed chrome legs, red ball feet
        for sy in (-1, 1):
            tube([(sx * 11, sy * 7, L + 1.5), (sx * 13.5, sy * 9.5, 1.4)], [1.3, 0.8], CHR)
            ball(1.5, (sx * 13.7, sy * 9.7, 1.5), RD)
    for x0, x1, sx in ((13, 15.5, 1), (-15.5, -13, -1)):                  # tail fins with bullet lights
        side_prism([(0, 22 + L), (10.5, 22 + L), (13.5, 31 + L), (11.8, 31.4 + L)], x0, x1, RD)
        tube([(sx * 14.25, 0.6, 22.6 + L), (sx * 14.25, 11.8, 31 + L)], 0.75, CHRL)
        ball(1.25, (sx * 14.25, 12.8, 30.6 + L), neon("ff2d3d"))
    ball(1.8, (-7, 4, 22.6 + L), CHRD, sc=(1, 1, 0.6))                   # rabbit-ear antenna
    tube([(-7, 4, 23 + L), (-14, 8, 35 + L)], 0.7, CHR); ball(1.3, (-14.3, 8.2, 35.7 + L), RD)
    tube([(-7, 4, 23 + L), (-1, 9, 36 + L)], 0.7, CHR); ball(1.3, (-0.8, 9.3, 36.7 + L), RD)
    dial(10, 12.5 + L, 2.6, CHR, RD)
    for x in (8, 12):
        box(x - 1, x + 1, -11, -10, 8.5 + L, 9.5 + L, CHRD)


def mo1_porte():
    door(RD, CHRL, CHR, b=2, L=L1)


def mo1_nv3():                                                            # chrome feet of the jukebox arch
    for sx in (-1, 1):
        box(sx * 17 - 2.6, sx * 17 + 2.6, -2.6, 2.6, 0, 4, CHR, b=1)
        box(sx * 17 - 2, sx * 17 + 2, -2, 2, 4, 5.2, CHRD)


def mo1_arche():                                                          # 3 neon tubes: posts + half circle over the oven
    for r, c in ((18.6, neon("ff4fa3")), (17, neon("ffe14b")), (15.4, neon("36f1ff"))):
        pts = [(-r, 0, 4.5), (-r, 0, 22 + L1)]
        pts += [(r * math.cos(math.radians(a)), 0, 22 + L1 + r * math.sin(math.radians(a))) for a in range(170, 0, -10)]
        pts += [(r, 0, 22 + L1), (r, 0, 4.5)]
        tube(pts, 0.8, c)


def mo1_nv5():                                                            # sign pole
    cyl(1, 22 + L1, 49, CHR, loc=(-4, 3, 0))
    cyl(2.2, 22 + L1, 23.5 + L1, CHRD, loc=(-4, 3, 0))


def mo1_etoile():                                                         # Googie starburst (turns)
    cx, cz = -4, 55
    prism(star(cx, cz, 6.6, 0.42, 8), 2, 4, G)
    cyl(3, 1.6, 4.4, RD, loc=(cx, 0, cz), axis="y")
    prism(star(cx, cz, 2.2, 0.45, 5), 1.2, 4.8, "ffffff")
    for i in range(8):
        a = 2 * math.pi * i / 8
        ball(0.95, (cx + math.sin(a) * 6.8, 3, cz + math.cos(a) * 6.8), neon("fff3a0"))


animated("MO1", 3, "arche", (0, 0, 22 + L1), mo1_arche, hue=0.12)
animated("MO1", 5, "etoile", (-4, 3, 55), mo1_etoile, spin=70)
fx("MO1", "paillettes", 5, (-4, 3, 55), (16, 6, 16))
fx("MO1", "lumiere", 5, (-4, 3, 55), color="ffd23c", range=9, brightness=1.6)
fx("MO1", "lumiere", 3, (0, -2, 40), color="ff4fa3", range=8, brightness=1)


# ------------------------------------------------------------ 2 Givré -> "Glacier"
# the oven frozen under a crown of ice crystals, icicles, snow drifts, and a penguin in a red hat and scarf that waddles.
# Level 3: giant ice spikes burst out of the sides + cold mist.  Level 5: a big glowing crystal floats and turns above, snow falls.
IC, ICL, ICD = "cfeaff", "eef9ff", "a6cfee"
BU, BUL, BUD = "3d8fd1", "62aee6", "2a6ca3"
SN, SND = "ffffff", "dbeeff"
ICE, ICE2 = "a8f0ff", "c9f8ff"
CYG = neon("5ff0ff")
PG, PGW, PGO = "1f2330", "fbfdff", "ff9a1f"
PENG = (19, -4.5)


def mo2_corps():
    chassis("MO2", IC, "a2cbea", "eaf6ff", round_=1, button=CYG)
    for s in (-1, 1):                                                     # snow ledges + icicles on both sides and at the back
        box(s * 15 - 1, s * 15 + 1, -10, 10, 21, 23, SN)
        for i, y in enumerate((-8, -5, -1, 3, 7)):
            cyl(0.15, 21 - (3, 5, 4, 6, 3)[(i + (s > 0)) % 5], 22, ICE, loc=(s * 15, y + 0.5, 0), r2=1.0, seg=8)
    box(-15, 15, 10, 12, 21, 23, SN)
    for i, x in enumerate((-12, -7, -2, 3, 8, 12)):
        cyl(0.15, 21 - (4, 6, 3, 5, 4, 6)[i], 22, ICE, loc=(x + 0.5, 11, 0), r2=1.0, seg=8)
    for x, y, r in ((-9, -4, 4.4), (-2, 3, 4.6), (2, -5, 3.2), (-11, 6, 3.4), (3, 6, 3)):   # snow cap (not on the panel column)
        ball(r, (x, y, 22), SN, sc=(1, 1, 0.5))
    box(-14, 4.5, -10.5, 10.5, 22, 23, SN)
    speckle(2, 40, ("e9f7ff", "ffffff"), SIDES)
    cyl(0.9, 7, 14.5, SN, loc=(12.5, -10.5, 0), seg=10)                  # thermometer
    box(11, 14, -12, -10, 7, 10.5, "3fa9ff", "paint")
    ball(1.3, (12.5, -10.5, 6.6), "3fa9ff")
    box(8, 9, -11, -10, 9, 15, SN); box(6.5, 10.5, -11, -10, 11.5, 12.5, SN)   # snowflake
    for dx, dz in ((-1, -1), (1, 1), (-1, 1), (1, -1)):
        box(8 + dx, 9 + dx, -11, -10, 12 + dz, 13 + dz, SN)
    crystal((-11, 8, 20), 2.8, 15, ICE, tilt=(-26, -16))                 # ice crown, leaning back (away from the pips)
    crystal((-5, 9, 20), 3.2, 19, ICE2, tilt=(-18, 0), spin=15)
    crystal((0.5, 8.5, 20), 2.5, 13, ICE, tilt=(-30, 14), spin=30)
    crystal((-8, 11, 19), 1.5, 10, CYG, tilt=(-38, -6))
    crystal((10, 10.5, 17), 2.2, 11, ICE2, tilt=(-42, 22), spin=10)
    ball(6, (17, -3, 0), SN, sc=(1.3, 1.25, 0.55))                        # snow drifts
    ball(7, (-13, 9, 0), SN, sc=(1.25, 1.1, 0.5))
    ball(5, (4, 13, 0), SN, sc=(1.5, 0.9, 0.45))


def mo2_porte():
    door(BU, "eef9ff", "eef6ff")
    for cx, cz, sx, sz in ((-14, 3, 1, 1), (5, 3, -1, 1), (-14, 21, 1, -1), (5, 21, -1, -1)):   # frost corners
        prism([(cx, cz), (cx + 4 * sx, cz), (cx, cz + 4 * sz)], -13, -11.4, SN, "paint")


def mo2_pingouin():
    cx, cy = PENG
    ball(3.1, (cx, cy, 7.6), PG, sc=(1, 0.92, 1.42))                     # body
    ball(2.5, (cx, cy - 1.3, 7.2), PGW, sc=(0.92, 0.62, 1.3))           # white belly
    ball(2.45, (cx, cy - 0.2, 13.4), PG)                                 # head
    ball(2.0, (cx, cy + 0.4, 15.4), "e23b3b", "paint")                   # red hat
    ball(0.95, (cx, cy + 0.2, 16.6), "ffffff")
    for dx in (-0.95, 0.95):
        ball(1.05, (cx + dx, cy - 2, 13.7), PGW)                         # eye patches + eyes
        box(cx + dx - 0.4, cx + dx + 0.4, cy - 3.3, cy - 2.6, 13.7, 14.6, "111111")
    cyl(0.25, cy - 4.8, cy - 2.2, PGO, loc=(cx, 0, 12.6), axis="y", r2=1.0)   # beak
    ball(1.1, (cx - 3.1, cy, 8), PG, sc=(0.55, 1, 2.3))                  # flippers (the right one waves)
    ball(1.1, (cx + 3.3, cy, 11.8), PG, sc=(0.55, 1, 2.3))
    box(cx - 2.2, cx - 0.3, cy - 3.2, cy + 0.3, 3, 3.9, PGO)             # feet
    box(cx + 0.3, cx + 2.2, cy - 3.2, cy + 0.3, 3, 3.9, PGO)
    cyl(2.75, 10.6, 11.7, "e23b3b", loc=(cx, cy - 0.1, 0))               # scarf
    box(cx + 0.8, cx + 1.9, cy - 3, cy - 2, 7.4, 11, "e23b3b")


def mo2_nv3():                                                            # giant ice spikes out of the sides
    crystal((-14, 3, 3), 3.4, 19, ICE, tilt=(-10, -40))
    crystal((-14, 8, 8), 2.4, 14, ICE2, tilt=(-38, -30), spin=20)
    crystal((-15, -2, 1), 2, 10, CYG, tilt=(6, -55))
    crystal((13, 9, 4), 3, 17, ICE, tilt=(-40, 32))
    crystal((6, 12, 2), 2.2, 12, ICE2, tilt=(-50, 5))


def mo2_nv5():                                                            # glowing halo under the floating crystal
    ring(5.5, 0.9, (-4, 1, 25), "z", CYG)
    for k in range(6):
        a = math.radians(30 + 60 * k)
        crystal((-4 + 5.5 * math.cos(a), 1 + 5.5 * math.sin(a), 24), 0.9, 3.5, ICE2, spin=10 * k)


def mo2_cristal():                                                        # glowing crystal + orbiting shards (turns, floats)
    c = (-4, 1, 40)
    lathe([(0, -9), (4.6, -1.5), (4.6, 1.5), (0, 10)], neon("9ff8ff"), loc=c, seg=6)
    for k in range(4):
        a = math.radians(45 + 90 * k)
        crystal((c[0] + 8 * math.cos(a), c[1] + 8 * math.sin(a), c[2] - 3), 1.2, 6, ICE)


animated("MO2", 1, "pingouin", (PENG[0], PENG[1], 3), mo2_pingouin, bob=0.35, period=1.1, rock=7)
animated("MO2", 5, "cristal", (-4, 1, 40), mo2_cristal, spin=35, bob=1.2, period=3.2)
fx("MO2", "brume", 1, (0, -3, 1.5), (36, 24, 3))
fx("MO2", "neige", 1, (0, 0, 42), (40, 36, 2), rate=0.5)
fx("MO2", "brume", 3, (-15, 3, 4), (10, 14, 6), rate=1.5)
fx("MO2", "lumiere", 3, (-15, 4, 10), color="5ff0ff", range=6, brightness=1.2)
fx("MO2", "neige", 5, (-4, 1, 52), (40, 36, 2), rate=2.5)
fx("MO2", "etoiles", 5, (-4, 1, 40), (18, 18, 20), rate=1.5)
fx("MO2", "lumiere", 5, (-4, 1, 40), color="7ff6ff", range=10, brightness=2)


# ------------------------------------------------------------ 3 Labo -> "Savant fou"
# white & green lab oven with a big glass bell jar on the roof: a pink brain floats over glowing green liquid,
# copper pipes, a Frankenstein knife switch, gauges, a glass coil.  Level 3: specimen jar with an eyeball that looks around.
# Level 5: two Tesla coils behind, with green lightning crackling between them and into the jar.
LB, LBL, LBD = "e4efe7", "f6fbf7", "c3d7ca"
GN, GNL, GND = "2f9e7a", "48c497", "1f7357"
NG = neon("7dff9a")
LQ = neon("7dff4d")
GLA = "e8fff4"
CU, CUL, CUD = "d9853b", "f2a35b", "a8622a"
BR, BRL, BRD = "ff8fb8", "ffb3d0", "e0608f"
DOME = (-4, 0, 30, 8)                                                      # glass sphere: centre x, y, z, radius
JAR = (-21, 7)
TESLA = ((-12, 15), (8, 15))


def mo3_corps():
    chassis("MO3", LB, "2b2840", "f0f7f2", round_=1, button=NG, screen="10251a")
    box(-15, 15, -11, 11, 20, 21, NG, "paint")                            # glowing band under the roof
    box(6, 14, -11, -9, 15, 21, NG, "paint"); box(7, 13, -11, -9, 16, 20, "10251a", "paint")
    for i, c in enumerate((NG, neon("ffe14b"), neon("ff4fd8"))):
        box(7.5 + i * 2, 8.5 + i * 2, -11, -10, 12, 13, c)
    for z in range(6, 11):                                                # level gauge
        box(12, 13, -11, -10, z, z + 1, NG if z < 9 else "3a5a46")
    speckle(3, 20, (LBL,), SIDES)
    x, y, z, r = DOME                                                     # bell jar: copper collar, bolts, glowing liquid
    cyl(7.6, 21.5, 24.5, CU, loc=(x, y, 0))
    cyl(8.2, 21.5, 22.5, CUD, loc=(x, y, 0))
    for k in range(8):
        a = math.radians(22.5 + 45 * k)
        ball(0.75, (x + 7.8 * math.cos(a), y + 7.8 * math.sin(a), 23.6), CHRL)
    ri = r - 0.7
    lathe([(0, 24.4)] + [(math.sqrt(max(0.0, ri * ri - (zz - z) ** 2)), zz) for zz in (24.4, 25.5, 26.5, 27.5, 28.5, 29)] + [(0, 29)],
          LQ, loc=(x, y, 0))
    fpart("MO3", "Bocal", (x - r, x + r, y - r, y + r, z - r, z + r), shape="ball", kind="verre", color="c8ffe0")
    tube([(2, 10.6, 3), (2, 10.6, 19), (2, 8.6, 22.6), (-1.5, 5.5, 23.2)], 0.8, CU)   # copper pipe from the back
    cyl(1.5, 4, 18, GLA, loc=(-16.6, -4, 0))                             # glass coil on the left side
    cyl(1.6, 4, 12, LQ, "paint", loc=(-16.6, -4, 0))
    for zz in (5, 7.5, 10, 12.5, 15):
        cyl(1.95, zz, zz + 0.8, CU, loc=(-16.6, -4, 0))
    cyl(2.1, 3, 4, CUD, loc=(-16.6, -4, 0)); cyl(2.1, 18, 19, CUD, loc=(-16.6, -4, 0))
    tube([(-16.6, -4, 19), (-16.6, -4, 20.5), (-14.4, -3, 20.5)], 0.6, CU)
    for zz in (15, 8.5):                                                  # gauges on the left side
        cyl(2.2, -15, -14, CHR, loc=(0, 6, zz), axis="x")
        cyl(1.7, -15.4, -15, "fbfdf6", loc=(0, 6, zz), axis="x")
        box(-15.7, -15.3, 5.6, 6.4, zz, zz + 1.4, "e23b3b")
    box(14, 15.5, -5, 5, 7, 17, DK)                                       # Frankenstein knife switch, right side
    side_prism(bolt(-2.6, 10, 1.7), 15.4, 16, "ffd21e")
    for yy in (-1.6, 1.6):
        box(15.5, 16.6, yy - 0.6, yy + 0.6, 14.4, 16.2, CHR)
        tube([(16, yy, 9.6), (19.6, yy, 16.2)], 0.7, CU)
    box(15.5, 17, -2.4, 2.4, 9, 10.4, CHRD)
    tube([(19.8, -2.9, 16.6), (19.8, 2.9, 16.6)], 0.95, "e23b3b")


def mo3_porte():
    door(GN, NG, "f6fbf7")


def mo3_cerveau():                                                        # floats, slowly turns
    x, y, z, r = DOME
    for dx in (-1.45, 1.45):
        ball(2.9, (x + dx, y, 32.6), BR, sc=(0.9, 1.3, 0.85))
    box(x - 0.35, x + 0.35, y - 4, y + 4, 33, 36, BRD, "paint")          # middle groove
    for dx in (-1.45, 1.45):                                              # wrinkles
        tube([(x + dx - 1.6, y - 2.8, 34.4), (x + dx, y - 1.4, 35.1), (x + dx + 1.2, y + 0.4, 34.9), (x + dx - 0.6, y + 2.4, 35.0)],
             0.5, BRD, "paint")
        tube([(x + dx * 1.6, y - 3, 33), (x + dx * 1.7, y, 33.6), (x + dx * 1.6, y + 3, 33.1)], 0.5, BRD, "paint")
    cyl(0.9, 27.8, 31, BRD, loc=(x + 0.3, y + 0.8, 0))                    # stem into the liquid


def mo3_nv3():                                                            # specimen jar (the glass is "Bocal2")
    jx, jy = JAR
    cyl(4.2, 0, 2, DK, loc=(jx, jy, 0)); cyl(4.4, 1.2, 2.2, CU, loc=(jx, jy, 0))
    cyl(3.9, 16.5, 18, CU, loc=(jx, jy, 0)); cyl(1.4, 18, 19.5, CUD, loc=(jx, jy, 0))
    tube([(jx, jy, 19.2), (jx, jy, 21.5), (-15.5, 4, 23.5), (-10.8, 2.6, 23.4)], 0.7, CU)


def mo3_oeil():                                                           # eyeball that looks around
    jx, jy = JAR
    ball(2.3, (jx, jy, 9.5), "fbfdf6")
    ball(1.25, (jx, jy - 2.2, 9.5), "3fa9ff", "paint")
    ball(0.8, (jx, jy - 2.5, 9.5), "111111", "paint")
    tube([(jx + 1.9, jy + 0.6, 10.6), (jx + 1.7, jy - 0.8, 10.2), (jx + 1.1, jy - 1.6, 10.4)], 0.4, "e23b3b", "paint")
    tube([(jx - 1.9, jy + 0.4, 8.6), (jx - 1.6, jy - 1, 8.9)], 0.4, "e23b3b", "paint")


def mo3_nv5():                                                            # two Tesla coils behind the oven
    for tx, ty in TESLA:
        cyl(3, 0, 2.5, DK, loc=(tx, ty, 0)); cyl(2.2, 2.5, 4, CU, loc=(tx, ty, 0))
        cyl(1.3, 4, 33, DK, loc=(tx, ty, 0))
        for zz in range(6, 31, 3):
            cyl(2.1, zz, zz + 1.2, CU, loc=(tx, ty, 0))
        ring(3.2, 1.1, (tx, ty, 34.5), "z", CHR)
        ball(2.2, (tx, ty, 37), neon("c6ff6b"))


fpart("MO3", "Bocal2", (JAR[0] - 3.7, JAR[0] + 3.7, JAR[1] - 3.7, JAR[1] + 3.7, 2, 16.5), shape="cylz", kind="liquide",
      color="7dff9a", level=3)
animated("MO3", 1, "cerveau", (DOME[0], DOME[1], 32.5), mo3_cerveau, spin=18, bob=0.7, period=2.4)
animated("MO3", 3, "oeil", (JAR[0], JAR[1], 9.5), mo3_oeil, spin=40, bob=0.8, period=2.8)
fx("MO3", "bulles", 1, (DOME[0], DOME[1], 26.5), (9, 9, 2))
fx("MO3", "lumiere", 1, (DOME[0], DOME[1], 28), color="7dff4d", range=6, brightness=1.5)
fx("MO3", "bulles", 3, (JAR[0], JAR[1], 7), (5, 5, 8), rate=1.5)
fx("MO3", "eclair", 5, (TESLA[0][0], TESLA[0][1], 37), b=(TESLA[1][0], TESLA[1][1], 37))
fx("MO3", "eclair", 5, (TESLA[1][0], TESLA[1][1], 37), b=(DOME[0], DOME[1], 37.5))
for tx, ty in TESLA:
    fx("MO3", "etincelles", 5, (tx, ty, 37), (3, 3, 3))
fx("MO3", "lumiere", 5, (-2, 15, 37), color="9dff5a", range=10, brightness=2)


# ------------------------------------------------------------ 4 Cendres -> "Volcan"
# the oven is dug into a small volcano: faceted basalt cone with lava rivers and glowing cracks, a smoking lava lake
# in the crater, obsidian spikes.  Level 3: a lava fall into a pool on the left + embers.
# Level 5: eruption, flames out of the crater and three fireballs circling it.
FB, FBL, FBD = "3d3945", "56515f", "2a2730"
OR, ORL, ORD = "c95a1f", "e9782f", "8f3d14"
LV = neon("ff7a2a")
EM = neon("ffa13c")
HOT = neon("ffd23c")
IR, IRL, IRD = "6d6b78", "8d8a99", "4d4b56"
SO = "1f1c24"
OB = "2b2235"
VC = (-2, 6)                                                               # cone centre
VPROF = [(17, 0), (15.5, 7), (11, 22), (7.6, 34), (6.6, 38)]              # (radius, height) of the rock cone
POOL = (-19, 2)


def vr(z):
    for (r0, z0), (r1, z1) in zip(VPROF, VPROF[1:]):
        if z <= z1:
            return r0 + (r1 - r0) * (z - z0) / (z1 - z0)
    return VPROF[-1][0]


def on_cone(th, z, out=0.2):
    r = vr(z) + out
    return (VC[0] + r * math.cos(math.radians(th)), VC[1] + r * math.sin(math.radians(th)), z)


def mo4_corps():
    cx, cy = VC
    lathe([(0, 0)] + [(r, z) for r, z in VPROF] + [(0, 38)], FB, loc=(cx, cy, 0), seg=9, a0=0.3)
    lathe([(0, 33.5), (4.6, 35.5), (5.4, 39), (0, 39)], None, "sub", loc=(cx, cy, 0), seg=18)   # crater
    cyl(4.8, 33, 35, LV, loc=(cx, cy, 0), seg=18)                         # lava lake
    box(-15, 15, -30, -10, 0, 23, None, "sub")                            # the oven's front stays free
    chassis("MO4", IRD, "2a2731", "4a3a36", round_=1, button=LV)
    rnd = random.Random(41)
    for th0 in (200, 150, 95, 25):                                        # lava rivers down the cone
        pts, rad = [], []
        for z in (37.5, 33, 28, 23, 18, 13, 8, 3, 0.8):
            pts.append(on_cone(th0 + 9 * math.sin(z * 0.45 + th0), z))
            rad.append(0.9 + 0.6 * (37.5 - z) / 37.5)
        tube(pts, rad, LV)
    for k in range(16):                                                   # glowing cracks (not on the oven front)
        th = rnd.uniform(-15, 230)
        z = rnd.uniform(2, 31)
        pts = []
        for j in range(4):
            pts.append(on_cone(th + j * rnd.uniform(4, 9), z + j * rnd.uniform(-2.5, 2.5), 0))
        tube(pts, 0.6, LV, "paint")
    for x, y, r, sc in ((-17, -7, 3, (1.2, 1, 0.7)), (16.5, -7, 3, (1, 1.2, 0.7)), (-19, 15, 4, (1.1, 1, 0.8)), (14, 16, 3.4, (1, 1.1, 0.8))):
        ball(r, (x, y, 0.5), FBD, sc=sc)                                  # boulders
    crystal((-15, 12, 8), 2, 10, OB, tilt=(-30, -35))                     # obsidian spikes
    crystal((-12, 17, 4), 1.6, 8, OB, tilt=(-45, -10), spin=20)
    crystal((12, 15, 3), 1.8, 9, OB, tilt=(-40, 30))
    cyl(2.8, -10.6, -10, IR, loc=(10, 0, 12), axis="y")                   # pressure gauge
    cyl(2.2, -11.2, -10.6, "f0e8d8", loc=(10, 0, 12), axis="y")
    box(10, 11, -11.6, -11, 12, 14.5, "c0392b")
    for x in (-13, 13):                                                   # rivets on the iron front
        for z in (4, 12, 20):
            box(x - 0.5, x + 0.5, -11, -10, z - 0.5, z + 0.5, IRL)


def mo4_porte():
    door(OR, IRD, IR, b=1)
    for x, z in ((-13, 4), (4, 4), (-13, 20), (4, 20), (-4.5, 4), (-4.5, 20)):
        box(x - 0.5, x + 0.5, -13, -12, z - 0.5, z + 0.5, IRL)


def mo4_nv3():                                                            # lava fall into a pool on the left
    px, py = POOL
    ring(5.4, 1.3, (px, py, 1), "z", FBD)
    cyl(5, 0, 1.7, LV, loc=(px, py, 0))
    ball(2.6, (-13, 6, 23), FBD)
    tube([(-13.5, 6, 24), (-15.5, 5, 18), (-17, 4, 11), (-18, 3, 5), (-18.6, 2.5, 1.5)], [1.6, 1.8, 2, 2.1, 2], LV)
    tube([(-14.6, 4.6, 21), (-16.2, 3.7, 14), (-17.4, 2.8, 7)], 0.9, HOT, "paint")


def mo4_nv5():                                                            # eruption: crossed flames out of the crater
    cx, cy = VC
    for dx, h, w in ((-2.5, 9, 4), (0, 13, 5.5), (2.5, 8, 4)):
        prism(flame_pts(cx + dx, 36, h, w), cy - 1.5, cy + 1.5, LV)
        prism(flame_pts(cx + dx, 36, h * 0.6, w * 0.55), cy - 2.2, cy + 2.2, HOT)
    for dy, h, w in ((-2.2, 8, 4), (2.2, 10, 4.5)):
        side_prism(flame_pts(cy + dy, 36, h, w), cx - 1.5, cx + 1.5, EM)


def mo4_bolides():                                                        # three fireballs circling the crater
    cx, cy = VC
    for k in range(3):
        a = 2 * math.pi * k / 3
        ball(2.1, (cx + 10 * math.cos(a), cy + 10 * math.sin(a), 45), EM)
        tail = [(cx + 10 * math.cos(a - d), cy + 10 * math.sin(a - d), 45) for d in (0.12, 0.3, 0.48, 0.66)]
        tube(tail, [1.7, 1.3, 0.9, 0.5], LV)


animated("MO4", 5, "bolides", (VC[0], VC[1], 45), mo4_bolides, spin=110)
fx("MO4", "fumee", 1, (VC[0], VC[1], 38), (8, 8, 2))
fx("MO4", "braises", 1, (VC[0], VC[1], 36), (8, 8, 2), rate=0.4)
fx("MO4", "lumiere", 1, (VC[0], VC[1], 37), color="ff7a2a", range=7, brightness=2)
fx("MO4", "braises", 3, (POOL[0], POOL[1], 2), (8, 8, 2), rate=1.2)
fx("MO4", "lumiere", 3, (POOL[0], POOL[1], 4), color="ff7a2a", range=7, brightness=2)
fx("MO4", "feu", 5, (VC[0], VC[1], 39), (6, 6, 2))
fx("MO4", "braises", 5, (VC[0], VC[1], 42), (14, 14, 4), rate=1.5)
fx("MO4", "lumiere", 5, (VC[0], VC[1], 44), color="ff8a2a", range=12, brightness=3)


# ------------------------------------------------------------ 5 Bunker -> "Méca-Tank"
# the oven rides on two tank tracks: road wheels, mudguards, a hazard plough, smoking exhausts, headlights,
# camouflage, a spinning siren with a turning red light.  Level 3: missile pods on the mudguards.
# Level 5: twin-cannon turret on the roof + a radar dish that turns.
AG, AGL, AGD = "4b5840", "62724f", "37412f"
AF, AFL, AFD = "262c21", "3a4232", "181c14"
HY, HB = "ffc93c", "1d1a26"
BO = "8d9580"
RB = neon("ff3b3b")
ARM = "3f4a36"
TR, TRL = "2b2a33", "4a4856"
BWIN = (-10, 0, 7, 17)
L5 = 7
SIREN = (-12, 8.5)


def stadium(y0, y1, z0, z1):
    r = (z1 - z0) / 2
    return arc(y0 + r, z0 + r, r, 90, 270, 10) + arc(y1 - r, z0 + r, r, -90, 90, 10)


def mo5_corps():
    L = L5
    chassis("MO5", AG, "3a4532", "59654c", L=L, round_=0, button=RB, win=BWIN, door_y=(-13, -10))
    box(-14, 14, -10, 10, 3, 2 + L, AF)                                   # belly between the tracks
    for s in (-1, 1):                                                     # armour plates + bolts
        box(s * 14.5 - 0.5, s * 14.5 + 0.5, -9, 9, 5 + L, 20 + L, ARM)
        for y in (-8, 7):
            for z in (5, 19):
                box(s * 15 - 0.5, s * 15 + 0.5, y, y + 1, z + L, z + 1 + L, BO)
    box(-13, 5, -9, 9, 22 + L, 23 + L, ARM)                               # roof plate (not on the panel column)
    box(-15, 15, -11, 11, 2 + L, 5 + L, HY, "paint")                      # hazard band
    for k in range(-22, 24, 4):
        prism([(k, 2 + L), (k + 2, 2 + L), (k + 5, 5 + L), (k + 3, 5 + L)], -11, 11, HB, "paint")
    rnd = random.Random(55)                                               # camouflage blobs
    for _ in range(12):
        sx = rnd.choice((-1, 1))
        ball(rnd.uniform(1.6, 2.8), (sx * 14.8, rnd.uniform(-8, 8), rnd.uniform(12, 26)), AGD, "paint", sc=(1, 1.4, 1))
    for _ in range(5):
        ball(rnd.uniform(1.6, 2.6), (rnd.uniform(-12, 12), 10.5, rnd.uniform(12, 26)), AGD, "paint", sc=(1.4, 1, 1))
    for s in (-1, 1):                                                     # tracks
        x0, x1 = sorted((s * 14, s * 21))
        side_prism(stadium(-14, 14, 0, 10), x0, x1, TR)
        pts = stadium(-14, 14, 0, 10)
        for i in range(0, len(pts), 2):                                   # tread pads round the ends and along the bottom
            yy, zz = pts[i]
            if zz < 9:
                box(x0 - 0.3, x1 + 0.3, yy - 0.6, yy + 0.6, zz - 0.5, zz + 0.5, TRL, "paint")
        for yy in range(-9, 10, 3):
            box(x0 - 0.3, x1 + 0.3, yy - 0.6, yy + 0.6, -0.1, 0.8, TRL, "paint")
        for yy in (-9, -3, 3, 9):                                         # road wheels + yellow hubs
            a, b = sorted((s * 20.6, s * 21.6))
            cyl(3.1, a, b, "6d6b78", loc=(0, yy, 5), axis="x")
            a, b = sorted((s * 21.4, s * 22.2))
            cyl(1.3, a, b, HY, loc=(0, yy, 5), axis="x")
        box(x0 - 0.5, x1 + 0.5, -11, 15, 10, 12, AG)                      # mudguard (stops at the door line)
        box(x0 - 0.5, x1 + 0.5, -11.5, -10.5, 10, 12, HY)
        for k in range(3):
            xx = min(x0, x1) + 0.6 + k * 2.6
            box(xx, xx + 1.2, -11.7, -10.3, 10, 12, HB, "paint")
        hx = s * 17.5                                                     # headlights
        box(hx - 1.7, hx + 1.7, -11, -9.6, 12, 14.4, DK)
        cyl(1.05, -11.6, -10.8, neon("fff3c4"), loc=(hx, 0, 13.2), axis="y")
        tube([(s * 11, 10.5, 9), (s * 11, 12.6, 14), (s * 11, 12.6, 31)], 1.15, IRD)   # exhausts
        cyl(1.55, 31, 33, HB, loc=(s * 11, 12.6, 0))
    side_prism([(-10, 3), (-10, L + 2.5), (-14.8, 4.2), (-14.8, 2.2)], -13.5, 13.5, HY)   # plough
    for k in range(-13, 14, 4):
        prism([(k, 1), (k + 2, 1), (k + 4, 10), (k + 2, 10)], -16, -9.5, HB, "paint")
    cyl(2.1, 22 + L, 23.5 + L, HB, loc=(SIREN[0], SIREN[1], 0))           # siren base
    cyl(0.6, 22 + L, 40, BO, loc=(2, 9, 0)); ball(1, (2, 9, 40.6), RB)    # antenna
    for i in range(6):                                                    # keypad
        box(7.5 + (i % 3) * 2, 8.5 + (i % 3) * 2, -11, -10, 9 + L + (i // 3) * 2, 10 + L + (i // 3) * 2, "9aa38c")
    box(6, 14, -11, -9, 13 + L, 14 + L, HY, "paint")


def mo5_porte():
    L = L5
    x0, x1, z0, z1 = BWIN
    door(AF, BO, None, win=BWIN, y=(-13, -10), b=0, L=L)
    for x, z in ((x0 - 1, z0 - 1), (x1, z0 - 1), (x0 - 1, z1), (x1, z1), ((x0 + x1) / 2 - 0.5, z0 - 1), ((x0 + x1) / 2 - 0.5, z1)):
        box(x, x + 1, -14, -13, z + L, z + 1 + L, BO)
    box(-14, 5, -14, -13, 4 + L, 5 + L, HY); box(-14, 5, -14, -13, 19 + L, 20 + L, HY)
    ring(2.1, 0.65, (2.6, -14.2, 12 + L), "y", "d94a2b")                  # valve wheel handle
    box(2.1, 3.1, -14.7, -13.7, 10 + L, 14 + L, "d94a2b"); box(0.6, 4.6, -14.7, -13.7, 11.5 + L, 12.5 + L, "d94a2b")
    box(2.1, 3.1, -13.7, -13, 11.5 + L, 12.5 + L, BO)


def mo5_gyro():                                                           # siren lamp: half bright, half dark (turns fast)
    x, y = SIREN
    ball(1.9, (x, y, 25.3 + L5), RB, sc=(1, 1, 1.1))
    box(x - 2.5, x, y - 2.5, y + 2.5, 23 + L5, 28 + L5, "7a1010", "paint")
    cyl(1.3, 27.2 + L5, 28 + L5, HB, loc=(x, y, 0))


def mo5_nv3():                                                            # missile pods on the mudguards
    for s in (-1, 1):
        x0, x1 = sorted((s * 14.5, s * 21))
        box(x0, x1, -6, 8, 12.5, 19.5, AG, b=0.8)
        box(x0 + 1, x1 - 1, -3, 5, 12, 12.5, AF)
        box(x0, x1, 3, 4, 12.5, 19.5, HY, "paint")
        for xx in (x0 + 1.9, x1 - 1.9):
            for zz in (14.3, 17.7):
                cyl(1.2, -7, -3, None, "sub", loc=(xx, 0, zz), axis="y")
                cyl(0.25, -6.6, -4.6, "e23b3b", loc=(xx, 0, zz), axis="y", r2=1.0)


def mo5_nv5():                                                            # twin-cannon turret + radar mast
    L = L5
    box(-13, 3, -6, 5, 23 + L, 29 + L, AG, b=1.2)
    box(-12, 2, -5, 4, 29 + L, 30 + L, ARM)
    box(-10, 0, -7, -6, 24 + L, 28 + L, AGD)
    for x in (-8, -2):
        tube([(x, -6, 26 + L), (x, -19, 26 + L)], 1.05, AF)
        cyl(1.6, -20.5, -18, AFD, loc=(x, 0, 26 + L), axis="y")
    cyl(0.9, 30 + L, 37 + L, BO, loc=(-4, 1.5, 0))


def mo5_radar():
    dish = lathe([(0, 0), (4.6, 1.8), (4.6, 2.8), (0, 1.0)], "c9ccd6")
    xform(dish, rotx(-50), (-4, 1.5, 37 + L5))
    tube([(-4, 1.5, 37.6 + L5), (-4, -1.2, 40.4 + L5)], 0.6, BO)
    ball(0.85, (-4, -1.4, 40.8 + L5), RB)
    cyl(1.4, 36 + L5, 37.5 + L5, HB, loc=(-4, 1.5, 0))


animated("MO5", 1, "gyro", (SIREN[0], SIREN[1], 25.3 + L5), mo5_gyro, spin=320, spot="ff3b3b")
animated("MO5", 5, "radar", (-4, 1.5, 37 + L5), mo5_radar, spin=90)
for s in (-1, 1):
    fx("MO5", "echappement", 1, (s * 11, 12.6, 33.5), (2, 2, 1))
fx("MO5", "lumiere", 1, (SIREN[0], SIREN[1], 27 + L5), color="ff3b3b", range=5, brightness=1)


# ------------------------------------------------------------ 6 Quantique -> "Portail cosmique"
# the oven floats over a hexagonal hover pad (light column under it), night violet with gold edges and constellations,
# a gem on the roof, a gold gyroscope ring turns around it.  Level 3: three little planets orbit the gem.
# Level 5: a black hole with a turning accretion disc above, sparks get sucked in.
QB, QBL, QBD = "2b2455", "3f3678", "1c1838"
QF, QFL, QFD = "141032", "251e52", "0b081e"
CYN = neon("36f1ff")
PNK = neon("ff4fd8")
PL, PLL, PLD = "8a5cff", "b18cff", "5a35c2"
L6 = 8
BH = (-4, 0, 46)
DISC_T = rotx(22) @ roty(-12)


def mo6_corps():
    L = L6
    chassis("MO6", QB, "211b46", "312a63", L=L, round_=2, button=PNK, screen="0b0820")
    box(-15, 15, -11, 11, 11 + L, 12 + L, CYN, "paint")                   # neon belt
    box(6, 14, -11, -9, 15 + L, 16 + L, CYN, "paint"); box(6, 14, -11, -9, 20 + L, 21 + L, CYN, "paint")
    speckle(6, 60, ("ffffff", "ffffff", "a6f6ff", "ffb3ee"), side_faces(L) + [("z", 22 + L, (-13, 5), (-9, 9))])
    for sx in (-1, 1):                                                    # gold edges
        for sy in (-1, 1):
            box(sx * 14 - 1, sx * 14 + 1, sy * 10 - 1, sy * 10 + 1, 2 + L, 22 + L, G, "paint")
    box(-15, 15, -11, 11, 2 + L, 3 + L, G, "paint")
    for x0, x1, y0, y1 in ((-15, 15, -11, -9), (-15, 15, 9, 11), (-15, -13, -11, 11), (13, 15, -11, 11)):   # gold roof edges
        box(x0, x1, y0, y1, 21 + L, 22 + L, G, "paint")
    cyl(12, 0, 2.6, QFD, seg=6, a0=math.pi / 6)                           # hexagonal hover pad
    cyl(12.4, 1, 1.9, CYN, seg=6, a0=math.pi / 6)
    cyl(8.5, 2.6, 3.2, QFL, seg=24)
    cyl(6.5, 2.8, 3.4, CYN, seg=24)
    for k in range(6):
        a = math.pi / 6 + k * math.pi / 3
        ball(1.1, (11.6 * math.cos(a), 11.6 * math.sin(a), 2.8), G)
    cyl(6, L + 1, L + 2.2, CYN)                                           # emitter under the body
    cyl(7, L + 0.6, L + 1.2, QFL)
    fpart("MO6", "Faisceau", (-5.6, 5.6, -5.6, 5.6, 3.4, L + 0.8), shape="cylz", kind="faisceau", color="7ff6ff")
    lathe([(0, 22.3 + L), (3.4, 25 + L), (0, 31 + L)], PL, loc=(-4, 0, 0), seg=4, a0=math.pi / 4)   # gem
    lathe([(0, 24.5 + L), (2, 25.2 + L), (0, 29.5 + L)], PNK, loc=(-4, 0, 0), seg=4, a0=math.pi / 4 + 0.01)
    ring(1.6, 0.5, (10, -10.6, 12 + L), "y", PNK)                         # orbit emblem on the panel
    box(9.5, 10.5, -11, -10, 11.5 + L, 12.5 + L, "ffffff")


def mo6_porte():
    door(QF, G, "d5dbea", b=2, L=L6)


def mo6_anneau():                                                         # gold gyroscope ring with beads (precesses)
    T = rotx(24)
    c = Vector((0, 0, 12 + L6))
    xform(ring(20.5, 0.9, (0, 0, 0), "z", G), T, c)
    for k in range(10):
        a = 2 * math.pi * k / 10
        p = T @ Vector((20.5 * math.cos(a), 20.5 * math.sin(a), 0)) + c
        ball(1.25 if k % 2 else 0.95, tuple(p), CYN if k % 2 else PNK)


def mo6_nv3():                                                            # halo round the gem
    ring(4.8, 0.5, (-4, 0, 24 + L6), "z", PNK)


def mo6_planetes():
    gx, gy, gz = -4, 0, 36
    for k, (col, r) in enumerate((("6ad1ff", 2.2), ("ffb347", 1.9), (PLL, 1.6))):
        a = 2 * math.pi * k / 3
        p = (gx + 8 * math.cos(a), gy + 8 * math.sin(a), gz + 2 * math.sin(a + 0.6))
        ball(r, p, col)
        if k == 0:
            box(p[0] - 2.4, p[0] + 2.4, p[1] - 2.4, p[1] + 2.4, p[2] - 0.4, p[2] + 0.5, "ffffff", "paint")
        if k == 1:
            xform(ring(3.1, 0.4, (0, 0, 0), "z", "ffe9a8"), rotx(28), p)


def mo6_nv5():                                                            # black hole + photon ring
    ball(3.6, BH, "07040f")
    xform(ring(4.3, 0.45, (0, 0, 0), "z", neon("fff3d6")), DISC_T, BH)


def mo6_disque():                                                         # accretion disc in coloured sectors (turns)
    cols = (PNK, neon("ffb84d"), PL, CYN)
    for k in range(8):
        a0, a1 = 2 * math.pi * k / 8, 2 * math.pi * (k + 1) / 8
        xform(sector(5, 10.5, a0, a1, 1.3, cols[k % 4]), DISC_T, BH)


animated("MO6", 1, "anneau", (0, 0, 12 + L6), mo6_anneau, spin=45)
animated("MO6", 3, "planetes", (-4, 0, 36), mo6_planetes, spin=-50)
animated("MO6", 5, "disque", BH, mo6_disque, axis=tuple(DISC_T @ Vector((0, 0, 1))), spin=120)
fx("MO6", "etoiles", 1, (0, 0, 22), (44, 40, 30), rate=1.5)
fx("MO6", "lumiere", 1, (0, 0, 6), color="36f1ff", range=7, brightness=1.5)
fx("MO6", "lumiere", 3, (-4, 0, 36), color="ff4fd8", range=7, brightness=1.2)
fx("MO6", "vortex", 5, BH, (2, 2, 2))
fx("MO6", "aspiration", 5, BH, (26, 26, 26))
fx("MO6", "lumiere", 5, BH, color="b06bff", range=11, brightness=2.5)


# ================================================================== display pedestal (recoloured per floor in game)
# placeholder colours = roles: SB base, SC body, ST trim, SNE neon (floor light)
SB, SC, ST = "303040", "a0a0a8", "c03030"
SNE = neon("30c0c0")


def socle():
    octo(8, 3, 0, 2, SB)
    octo(7, 2.5, 2, 3, ST)
    octo(6, 2, 3, 9, SC)
    for ang in (0, 90, 180, 270):                                     # grooves on the 4 flat faces
        for off in (-3, 2):
            ob = box(off, off + 1, -7, -5, 4, 8, SB, "paint")
            xform(ob, rotz(ang))
    octo(7, 2.5, 9, 10, SNE)
    octo(8, 3, 10, 12, ST)
    box(-6, 6, -6, 6, 11, 13, None, "sub")                            # square recess for the plate
    box(-6, 6, -6, 6, 10, 11, SB, "paint")
    cyl(2.1, -7.2, -5.6, G, loc=(0, 0, 6), axis="y")                  # gold coin on the front
    cyl(1.2, -7.4, -6.2, GD, "paint", loc=(0, 0, 6), axis="y")
    octo(8, 3, 1, 2, G, "paint")                                   # gold band on top of the plinth


fpart("SOCLE", "Plaque", (-6, 6, -6, 6, 11, 11.4))

# ================================================================== item machine (arcade cabinet with capsule globes)
MP, MPL, MPD = "8a3ffc", "a970ff", "6a24d0"
DKM = "241b3d"
RM, RML, RMD = "e8222a", "ff5a50", "b5161d"
BM, BML, BMD = "2f7bff", "5c9bff", "1f5ad0"
FEU = neon("ffe14b")
CAPS = ("ff6b6b", "ffd21e", "2ed34a", "5ac8ff", "b06bff", "ff8a1e", "f4f6fa", "ff6fd8")


def capsules(cx, seed):
    rnd = random.Random(seed)
    pts = []
    for x in range(-4, 5, 2):
        for y in range(-4, 5, 2):
            for z in range(-4, 2, 2):
                if x * x + y * y + z * z <= 16.5:
                    pts.append((x + rnd.uniform(-0.4, 0.4), y + rnd.uniform(-0.4, 0.4), z))
    for x, y, z in pts:
        ball(1.25, (cx + x, y, 20.5 + z), rnd.choice(CAPS))


def globe_cap(cx):
    lathe([(0, 25.6), (2.6, 25.6), (3.1, 26.6), (2.3, 27.6), (0, 28)], G, loc=(cx, 0, 0))
    ball(1.1, (cx, 0, 28.7), RM)


def tower(cx, col):
    box(cx - 4.5, cx + 4.5, -5, 5, 0, 14, col, b=1)
    box(cx - 5.5, cx + 5.5, -6, 6, 0, 1, GD, "paint")
    box(cx - 5.5, cx + 5.5, -6, 6, 13, 14, G, "paint")
    lathe([(0, 14), (5, 14), (5.3, 15.4), (0, 15.4)], G, loc=(cx, 0, 0))
    box(cx - 2.5, cx + 2.5, -6, -4, 1, 4.5, DKM, "paint")            # prize chute
    box(cx - 3, cx + 3, -6.5, -5, 4, 5, G)


def machine():
    box(-12, 12, -6, 6, 0, 10, MP, b=1)                              # console
    box(-13, 13, -7, 7, 0, 1, GD, "paint")
    box(-13, 13, -7, 7, 9, 10, G, "paint")
    box(-11, 11, -7, -5.4, 1, 9, PNK, "paint")                       # screen frame
    box(-10, 10, -7, -5.4, 2, 8, DKM, "paint")
    for s in (-1, 1):
        cyl(2.4, 11 * s - 1 if s > 0 else -13, 13 if s > 0 else -11, G, loc=(0, 0, 5), axis="x")
        cyl(1.3, 12.6 if s > 0 else -13.2, 13.2 if s > 0 else -12.6, GD, "paint", loc=(0, 0, 5), axis="x")
    lathe([(0, 10), (7, 10), (7, 11), (0, 11)], G)                    # launch pad
    cyl(5.6, 10.5, 11.5, CYN, "paint")
    cyl(4.4, 10.5, 11.5, DKM, "paint")
    cyl(1.4, 10.5, 11.5, G, "paint")
    for a in range(0, 360, 45):                                       # bulbs round the pad
        r = math.radians(a + 22.5)
        box(6.3 * math.cos(r) - 0.5, 6.3 * math.cos(r) + 0.5, 6.3 * math.sin(r) - 0.5, 6.3 * math.sin(r) + 0.5, 11, 12, FEU)
    tower(-16.5, RM)                                                  # left: capsule globe (always)
    capsules(-16.5, 1)
    globe_cap(-16.5)
    box(-18, -15, -6, -5, 9, 11, G)                                   # coin slot + crank
    box(-17, -16, -6.4, -5, 9, 11, DKM, "paint")
    cyl(1.6, -7, -5, G, loc=(-16.5, 0, 6.5), axis="y")
    box(-17, -12.5, -8, -7, 6, 7, G)
    ball(0.9, (-12.8, -8.0, 6.5), RML)
    tower(16.5, BM)                                                   # right: empty seat until level 2
    cyl(3.6, 15.4, 16.2, DKM, loc=(16.5, 0, 0))
    prism(star(16.5, 8.6, 2.8), -6.6, -5, G)
    tube([(21, 0, 8), (22.3, 0, 9), (22.3, 0, 15)], 0.6, CHR)          # slot machine lever
    ball(1.2, (22.3, 0, 15.8), RM)


def machine_nv2():
    capsules(16.5, 2)
    globe_cap(16.5)


def machine_nv3():                                                    # marquee arch with bulbs and a crown
    prism(arc(0, 14, 20, 0, 180, 48) + arc(0, 14, 17, 180, 0, 40), 6, 9, MP)
    prism(arc(0, 14, 20.2, 0, 180, 48) + arc(0, 14, 19.4, 180, 0, 48), 5.6, 9.4, G, "paint")
    for s in (-1, 1):
        box(s * 18.5 - 1.5, s * 18.5 + 1.5, 6, 9, 0, 14, MP)
        box(s * 18.5 - 2, s * 18.5 + 2, 5.5, 9.5, 0, 1.5, G)
    for i in range(15):
        a = math.radians(6 + i * 12)
        ball(0.85, (18.5 * math.cos(a), 5.6, 14 + 18.5 * math.sin(a)), FEU)
    prism(star(0, 35, 4, 0.45), 6, 9, G)
    prism(star(0, 35, 2, 0.45), 5.4, 9.6, RM, "paint")


fpart("MACH", "PanneauEcran", (-10, 10, -7.12, -7.02, 2, 8))   # just in front of the dark screen (y = -7)
fpart("MACH", "Globe1", (-22, -11, -5.5, 5.5, 15, 26), shape="ball")
fpart("MACH", "Globe2", (11, 22, -5.5, 5.5, 15, 26), shape="ball", level=2)

# ================================================================== run
SHADE = {
    "MO1": {CR: (CRL, CRD), RD: (RDL, RDD), G: (GL, GD)}, "MO2": {IC: (ICL, ICD), BU: (BUL, BUD), SN: ("ffffff", SND)},
    "MO3": {LB: (LBL, LBD), GN: (GNL, GND), CU: (CUL, CUD), BR: (BRL, BRD)}, "MO4": {FB: (FBL, FBD), OR: (ORL, ORD), IR: (IRL, IRD)},
    "MO5": {AG: (AGL, AGD), AF: (AFL, AFD)}, "MO6": {QB: (QBL, QBD), QF: (QFL, QFD), PL: (PLL, PLD), G: (GL, GD)},
    "SOCLE": {SC: ("b4b4bc", "8c8c94"), ST: ("d04848", "a02424"), SB: ("404052", "26262f")},
    "MACH": {MP: (MPL, MPD), RM: (RML, RMD), BM: (BML, BMD), G: (GL, GD)},
}
MODELS = {}
for t in range(1, 7):
    for part in ("corps", "porte", "nv3", "nv5"):
        MODELS["MO%d_%s" % (t, part)] = (globals()["mo%d_%s" % (t, part)], "MO", "MO%d" % t)
for key, (fn, group) in EXTRA.items():                                   # the moving pieces (own cubes, own meshes)
    MODELS[key] = (fn, "MO", group)
MODELS["SOCLE"] = (socle, "SOCLE", "SOCLE")
MODELS["MACH_corps"] = (machine, "MACH", "MACH")
MODELS["MACH_nv2"] = (machine_nv2, "MACH", "MACH")
MODELS["MACH_nv3"] = (machine_nv3, "MACH", "MACH")


def voxels_fixed(lo, hi):
    dim = [hi[i] - lo[i] for i in range(3)]
    g = np.full(dim, -1, np.int16)
    pal = []
    for ob, c, m in parts:
        me = ob.data
        vs = [v.co for v in me.vertices]
        mn = [min(v[i] for v in vs) for i in range(3)]; mx = [max(v[i] for v in vs) for i in range(3)]
        if m == "add" and any(mn[i] < lo[i] - 0.01 or mx[i] > hi[i] + 0.01 for i in range(3)):
            print("  !! hors grille", ob.name, [round(x, 1) for x in mn], [round(x, 1) for x in mx])
        bvh = BVHTree.FromPolygons(vs, [tuple(p.vertices) for p in me.polygons])
        a = [max(0, math.floor(mn[i]) - lo[i]) for i in range(3)]
        b = [min(dim[i], math.ceil(mx[i]) - lo[i]) for i in range(3)]
        if c and c not in pal:
            pal.append(c)
        mid = Vector([(mn[i] + mx[i]) / 2 for i in range(3)])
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
    return np.transpose(g, (0, 2, 1))[:, :, ::-1], pal


for i, (key, (fn, fam, group)) in enumerate(MODELS.items()):
    if ONLY and key not in ONLY and group not in ONLY:
        continue
    COL = bpy.data.collections.new(key); bpy.context.scene.collection.children.link(COL)
    parts = []
    fn()
    F = FAMILIES[fam]
    g, pal = voxels_fixed(F["lo"], F["hi"])
    g, pal = shade(g, pal, SHADE.get(group, {}))
    np.savez_compressed(os.path.join(OUT, key + ".npz"), g=g, pal=np.array(pal), name=key, fam=fam, group=group)
    print("MODELE", key, g.shape, int((g >= 0).sum()), flush=True)
    for ob, c, m in parts:
        ob.location = ((i % 6) * 60, (i // 6) * 60, 0)
json.dump({"families": FAMILIES, "func": FUNC, "neon": sorted(NEON), "anim": ANIM, "fx": FX}, open(os.path.join(OUT, "fonctions.json"), "w"), indent=1)
if not ONLY:
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "machines_stud.blend"), compress=True)
