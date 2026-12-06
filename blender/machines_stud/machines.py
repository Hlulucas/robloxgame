# Blender 5.x, headless:  blender --background --python machines.py -- <out folder> [model ...]
# The 6 microwaves (one per line, + what appears at level 3 and level 5), the item machine (+ level 2 and 3)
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
    "MO": {"lo": (-21, -16, 0), "hi": (21, 14, 36), "size": 0.125, "uv": 2.0},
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
# body x[-14,14] y[-10,10] z[2,22]; cavity x[-12,4] y[-10,8] z[4,20]; control panel column x[6,14]; door x[-14,5] y[-12,-10]
DK = "2f2f3a"
CHR, CHRL, CHRD = "c9d2de", "f0f4f9", "97a3b6"


def chassis(key, body, panel, inside, feet=None, round_=1, plate="e9eef5", button="ff3b4f", screen=DK, win=(-11, 2, 6, 18),
            door_y=(-12, -10), cook=None):
    box(-14, 14, -10, 10, 2, 22, body, b=round_)
    box(6, 14, -11, -9, 3, 21, panel, "paint")                       # control panel skin
    box(5, 6, -11, -9, 3, 21, DK, "paint")                          # seam between door and panel
    box(-12, 4, -11, 8, 4, 20, None, "sub")                          # cavity
    box(-13, 5, -10.5, 9, 3, 21, inside, "paint")
    cyl(5.5, 4, 4.8, plate, loc=(-4, -1, 0))                         # turntable
    cyl(1.2, 4, 5.4, CHRD, loc=(-4, -1, 0))
    box(7, 13, -11, -9, 16, 20, screen, "paint")                     # behind the Ecran part
    box(8, 12, -11, -10, 4, 6, neon(button))                         # START
    if feet:
        for x in (-11, 11):
            for y in (-7, 7):
                cyl(1.6, 0, 2.6, feet, loc=(x, y, 0), seg=16)
    x0, x1, z0, z1 = win
    fpart(key, "Vitre", (x0, x1, (door_y[0] + door_y[1]) / 2 - 0.2, (door_y[0] + door_y[1]) / 2 + 0.2, z0, z1))
    fpart(key, "Cavite", (-12, 4, 7.6, 8, 4, 20))
    fpart(key, "Ecran", (7, 13, -10.25, -10, 16, 20))
    fpart(key, "Panneau", (6, 14, -10, 10, 2, 23 if key == "MO5" else 22))   # top = where the level pips stand (MO5 has an armour plate)


def door(frame, rim, handle, win=(-11, 2, 6, 18), y=(-12, -10), b=1.5):
    x0, x1, z0, z1 = win
    box(-14, 5, y[0], y[1], 3, 21, frame, b=b)
    if rim:
        box(x0 - 1, x1 + 1, y[0] - 1, y[0] + 0.6, z0 - 1, z1 + 1, rim, "paint")
    box(x0, x1, y[0] - 2, y[1] + 2, z0, z1, None, "sub")
    if handle:
        box(3, 4, y[0] - 1, y[0], 7, 8, handle); box(3, 4, y[0] - 1, y[0], 16, 17, handle)
        box(3, 4, y[0] - 2, y[0] - 1, 7, 17, handle)


def dial(x, z, r, base, knob, y=-10):
    cyl(r, y - 1, y, base, loc=(x, 0, z), axis="y")
    cyl(r * 0.6, y - 2, y - 1, knob, loc=(x, 0, z), axis="y")


# ------------------------------------------------------------ 1 Classique (Cuisine): retro cream & red, chrome
CR, CRL, CRD = "f3efe4", "fffdf6", "d6cebb"
RD, RDL, RDD = "e23b3b", "ff6a5e", "b02727"
G, GL, GD = "ffc81e", "fff0a0", "e0900c"


def mo1_corps():
    chassis("MO1", CR, "dfe3ea", "fbf6ea", feet=CHR, round_=3)
    box(-15, 15, -11, 11, 2, 4, RD, "paint")                         # red skirt all around
    box(-15, 15, -11, 11, 4, 5, CHR, "paint")
    for z in (9, 12, 15):
        box(13, 15, -6, 6, z, z + 1, DK, "paint")                    # vents on the right side
        box(-15, -13, -6, 6, z, z + 1, DK, "paint")
    dial(10, 12, 2.4, CHR, RD)
    for x in (8, 12):
        box(x - 1, x + 1, -11, -10, 8, 9, CHRD)


def mo1_porte():
    door(RD, CHR, CHR)


def mo1_nv3():                                                       # chrome side tank + gauge
    cyl(2.6, 2, 16, CHR, loc=(-17, 3, 0))
    ball(2.6, (-17, 3, 16), CHR, sc=(1, 1, 0.6))
    for z in (6, 11):
        cyl(2.8, z, z + 1.2, RD, "paint", loc=(-17, 3, 0))
    cyl(1.6, -0.4, 1.2, "ffffff", loc=(-17, 0, 13.5), axis="y")
    box(-17, -16, -1, 0, 13, 15, RD)
    tube([(-15.5, 3, 14), (-13.5, 3, 14)], 0.8, CHR)
    cyl(1.4, 17.5, 19.5, RD, loc=(-17, 3, 0))


def mo1_nv5():                                                       # golden service bell (DING!)
    cyl(5, 22, 23, GD, loc=(-4, 0, 0))
    lathe([(0, 23), (4.4, 23), (4.4, 24), (3.8, 26.5), (2.6, 28.2), (0, 28.8)], G, loc=(-4, 0, 0))
    cyl(0.8, 28.5, 30.5, GD, loc=(-4, 0, 0))
    ball(1.3, (-4, 0, 31), GL)


# ------------------------------------------------------------ 2 Givré (Chambre froide): ice blue, snow, icicles
IC, ICL, ICD = "cfeaff", "eef9ff", "a6cfee"
BU, BUL, BUD = "3d8fd1", "62aee6", "2a6ca3"
SN, SND = "ffffff", "dbeeff"
ICE = "a8f0ff"
CYG = neon("5ff0ff")


def mo2_corps():
    chassis("MO2", IC, "a2cbea", "eaf6ff", feet=None, round_=1, button=CYG)
    for x in (-12, 12):                                              # ice block feet
        for y in (-7, 7):
            box(x - 2, x + 2, y - 2, y + 2, 0, 2.5, ICE)
    for s in (-1, 1):                                                # snow ledges + icicles on both sides and at the back
        box(s * 15 - 1, s * 15 + 1, -10, 10, 21, 23, SN)
        for i, y in enumerate((-8, -5, -1, 3, 7)):
            cyl(0.15, 21 - (3, 5, 4, 6, 3)[(i + (s > 0)) % 5], 22, ICE, loc=(s * 15, y + 0.5, 0), r2=1.0, seg=8)
    box(-15, 15, 10, 12, 21, 23, SN)
    for i, x in enumerate((-12, -7, -2, 3, 8, 12)):
        cyl(0.15, 21 - (4, 6, 3, 5, 4, 6)[i], 22, ICE, loc=(x + 0.5, 11, 0), r2=1.0, seg=8)
    for x, y, r in ((-9, -4, 4.4), (-2, 3, 4.6), (2, -5, 3.2), (-11, 6, 3.4), (3, 6, 3)):  # snow cap (not on the panel column)
        ball(r, (x, y, 22), SN, sc=(1, 1, 0.5))
    box(-14, 4.5, -10.5, 10.5, 22, 23, SN)
    for z in (5, 18):                                                # rivets
        for y in (-7, 7):
            box(14, 15, y, y + 1, z, z + 1, "eef6ff"); box(-15, -14, y, y + 1, z, z + 1, "eef6ff")
    speckle(2, 40, ("e9f7ff", "ffffff"), SIDES)
    cyl(0.9, 7, 14.5, SN, loc=(12.5, -10.5, 0), seg=10)             # thermometer
    box(11, 14, -12, -10, 7, 10.5, "3fa9ff", "paint")
    ball(1.3, (12.5, -10.5, 6.6), "3fa9ff")
    box(8, 9, -11, -10, 9, 15, SN); box(6.5, 10.5, -11, -10, 11.5, 12.5, SN)  # snowflake
    for dx, dz in ((-1, -1), (1, 1), (-1, 1), (1, -1)):
        box(8 + dx, 9 + dx, -11, -10, 12 + dz, 13 + dz, SN)


def mo2_porte():
    door(BU, "eef9ff", "eef6ff")
    for cx, cz, sx, sz in ((-14, 3, 1, 1), (5, 3, -1, 1), (-14, 21, 1, -1), (5, 21, -1, -1)):   # frost corners
        prism([(cx, cz), (cx + 4 * sx, cz), (cx, cz + 4 * sz)], -13, -11.4, SN, "paint")


def mo2_nv3():                                                       # cryo tank
    cyl(2.6, 2, 15, "dff6ff", loc=(-17.5, 3, 0))
    for z in (5, 9, 13):
        cyl(2.8, z, z + 1, CYG, "paint", loc=(-17.5, 3, 0))
    ball(2.6, (-17.5, 3, 15), SN, sc=(1.1, 1.1, 0.7))
    tube([(-15.5, 3, 11), (-13.5, 3, 11)], 0.8, BU)
    tube([(-17.5, 0.6, 6), (-17.5, -1.2, 6), (-17.5, -1.2, 12), (-17.5, 0.6, 12)], 0.55, BU)


def mo2_nv5():                                                       # ice crystal cluster
    crystal((-4, 0, 22), 1.9, 11, "b6f4ff")
    crystal((-4, 0, 22), 0.9, 12.8, CYG)
    crystal((-8, -1, 22), 1.4, 7.5, "c9f8ff", tilt=(0, -22), spin=10)
    crystal((0, 1, 22), 1.4, 8, "c9f8ff", tilt=(0, 24), spin=20)
    crystal((-5, 3.5, 22), 1.2, 6.5, "b6f4ff", tilt=(28, 0), spin=5)
    crystal((-2.5, -3.5, 22), 1.1, 6, "c9f8ff", tilt=(-26, 8))


# ------------------------------------------------------------ 3 Labo de fusion: white & green lab, test tubes, Tesla coil
LB, LBL, LBD = "e4efe7", "f6fbf7", "c3d7ca"
GN, GNL, GND = "2f9e7a", "48c497", "1f7357"
NG = neon("7dff9a")
LQ = neon("7dff4d")
GLA = "e8fff4"
CU, CUL, CUD = "d9853b", "f2a35b", "a8622a"


def mo3_corps():
    chassis("MO3", LB, "2b2840", "f0f7f2", feet=DK, round_=1, button=NG, screen="10251a")
    box(-15, 15, -11, 11, 20, 21, NG, "paint")                        # glowing band under the roof
    box(6, 14, -11, -9, 15, 21, NG, "paint"); box(7, 13, -11, -9, 16, 20, "10251a", "paint")
    for i, c in enumerate((NG, neon("ffe14b"), neon("ff4fd8"))):
        box(7.5 + i * 2, 8.5 + i * 2, -11, -10, 12, 13, c)
    for z in range(6, 11):                                            # level gauge
        box(12, 13, -11, -10, z, z + 1, NG if z < 9 else "3a5a46")
    side_prism([(-5, 7), (5, 7), (0, 16)], 13.5, 15, "ffd21e")       # warning sign, right side
    box(14, 15, -0.5, 0.5, 10, 14, DK); box(14, 15, -0.5, 0.5, 8.5, 9.5, DK)
    box(-13, -2, -3, 3, 22, 23.5, CU)                                 # test tubes rack
    for x in (-11, -7.5, -4):
        cyl(1.2, 22, 29, GLA, loc=(x, 0, 0), seg=12)
        cyl(1.3, 22, 26, LQ, "paint", loc=(x, 0, 0), seg=12)
        cyl(1.4, 28, 29, GLA, loc=(x, 0, 0), seg=12)
    tube([(8, 10.5, 4), (8, 10.5, 18), (8, 6, 23)], 0.8, CU)          # copper pipe at the back
    speckle(3, 20, (LBL,), SIDES)


def mo3_porte():
    door(GN, NG, "f6fbf7")


def mo3_nv3():                                                       # big round flask
    ball(3.9, (-17, 3, 6.6), GLA)
    box(-22, -13, -2, 8, 2, 6.6, LQ, "paint")
    cyl(1.3, 9.5, 14, GLA, loc=(-17.5, 3, 0))
    cyl(1.5, 14, 15.5, CU, loc=(-17.5, 3, 0))
    tube([(-17.5, 3, 15.4), (-17.5, 3, 17), (-13.5, 3, 17)], 0.7, CU)
    for x, z in ((-18.5, 11.5), (-16.5, 16.5)):
        ball(0.9, (x, 0.5, z), LQ)


def mo3_nv5():                                                       # Tesla coil
    cyl(2.6, 22, 24, DK, loc=(-4, 0, 0))
    cyl(1.1, 24, 30.5, DK, loc=(-4, 0, 0))
    for z in (24.5, 26, 27.5, 29):
        cyl(1.9, z, z + 0.8, CU, loc=(-4, 0, 0))
    ball(2.3, (-4, 0, 32.4), neon("c6ff6b"))
    for a in (0, 120, 240):
        r = math.radians(a)
        tube([(-4 + 2 * math.cos(r), 2 * math.sin(r), 32.4), (-4 + 4.2 * math.cos(r + 0.4), 4.2 * math.sin(r + 0.4), 33.4)], 0.5, "c6ff6b")


# ------------------------------------------------------------ 4 Salle des cendres: dark forge, lava cracks, chimney
FB, FBL, FBD = "3d3945", "56515f", "2a2730"
OR, ORL, ORD = "c95a1f", "e9782f", "8f3d14"
LV = neon("ff7a2a")
EM = neon("ffa13c")
IR, IRL, IRD = "6d6b78", "8d8a99", "4d4b56"
SO = "1f1c24"


def mo4_corps():
    chassis("MO4", FB, "2a2731", "4a3a36", feet=None, round_=1, button=LV)
    for y in (-3, 4):
        box(-15, 15, y, y + 1, 2, 23, SO, "paint")                    # plate seams
    box(-15, 15, -11, 11, 12, 13, SO, "paint")
    for y in (-3, 4):
        for z in (5, 12, 19):
            box(14, 15, y - 1, y, z, z + 1, IRL); box(-15, -14, y - 1, y, z, z + 1, IRL)
    for s in (-1, 1):                                                 # lava cracks
        tube([(s * 13.5, -8, 5), (s * 13.5, -6, 8), (s * 13.5, -7, 11), (s * 13.5, -4, 14), (s * 13.5, -5, 17)], 0.7, LV, "paint")
        tube([(s * 13.5, 9, 6), (s * 13.5, 7, 9), (s * 13.5, 8, 13), (s * 13.5, 6, 16)], 0.7, LV, "paint")
    tube([(-9, 9.5, 5), (-5, 9.5, 8), (-7, 9.5, 12), (-1, 9.5, 15), (4, 9.5, 13), (8, 9.5, 18)], 0.7, LV, "paint")
    for x in (-12, 12):                                               # claw feet
        for y in (-7, 7):
            box(x - 2, x + 2, y - 2, y + 2, 0, 3, IRD, b=1)
            box(x - 1, x + 1, y - 3, y - 2, 0, 1, IR)
    box(-12, -7, 2, 7, 22, 31, IR)                                    # chimney
    box(-13, -6, 1, 8, 29, 31, IRD)
    box(-11, -8, 3, 6, 28, 32, None, "sub")
    box(-11, -8, 3, 6, 28, 29, EM)
    box(-13, -6, 1, 8, 22, 23, IRD)
    cyl(2.8, -10.6, -10, IR, loc=(10, 0, 12), axis="y")              # pressure gauge
    cyl(2.2, -11.2, -10.6, "f0e8d8", loc=(10, 0, 12), axis="y")
    box(10, 11, -11.6, -11, 12, 14.5, "c0392b")
    for i, z in enumerate(range(5, 10)):
        box(12, 13, -11, -10, z, z + 1, (LV, LV, EM, EM, "ffd27a")[i])


def mo4_porte():
    door(OR, IRD, IR, b=1)
    for x, z in ((-13, 4), (4, 4), (-13, 20), (4, 20), (-4.5, 4), (-4.5, 20)):
        box(x - 0.5, x + 0.5, -13, -12, z - 0.5, z + 0.5, IRL)


def mo4_nv3():                                                       # coal bin with glowing coals
    box(-20, -14, -3, 8, 2, 9, IR)
    box(-19, -15, -2, 7, 5, 10, None, "sub")
    box(-20, -14, -3, 8, 8, 9, IRD, "paint")
    rnd = random.Random(4)
    for x in (-18, -16.3):
        for y in (-0.5, 1.8, 4.1, 6):
            ball(1.25, (x + rnd.uniform(-0.3, 0.3), y, 6.6 + rnd.uniform(0, 0.8)), rnd.choice((SO, SO, EM, LV)))


def mo4_nv5():                                                       # flaming brazier on the roof
    lathe([(0, 22), (5, 22), (6.2, 24.5), (5.6, 25.5), (0, 25.5)], IR, loc=(-4, 0, 0))
    for cx, h, w in ((-8.5, 7, 4.5), (-4, 10, 6), (0.5, 7.5, 4.5)):
        flame(cx, 25, h, w, -2, 2, LV)
        flame(cx, 25, h * 0.62, w * 0.55, -3, 3, EM)


# ------------------------------------------------------------ 5 Bunker anti-souffle: armoured, hazard stripes, valve wheel
AG, AGL, AGD = "4b5840", "62724f", "37412f"
AF, AFL, AFD = "262c21", "3a4232", "181c14"
HY, HB = "ffc93c", "1d1a26"
BO = "8d9580"
RB = neon("ff3b3b")
ARM = "3f4a36"
BWIN = (-10, 0, 7, 17)


def mo5_corps():
    chassis("MO5", AG, "3a4532", "59654c", feet=None, round_=0, button=RB, win=BWIN, door_y=(-13, -10))
    for s in (-1, 1):                                                 # armour plates
        box(s * 14.5 - 0.5, s * 14.5 + 0.5, -9, 9, 5, 20, ARM)
        for y in (-8, 7):
            for z in (5, 19):
                box(s * 15 - 0.5, s * 15 + 0.5, y, y + 1, z, z + 1, BO)
    box(-13, 13, -9, 9, 22, 23, ARM)
    box(-15, 15, -11, 11, 2, 5, HY, "paint")                         # hazard band
    for k in range(-22, 24, 4):
        prism([(k, 2), (k + 2, 2), (k + 5, 5), (k + 3, 5)], -11, 11, HB, "paint")
    for x in (-10, 10):                                               # tracks
        box(x - 4, x + 4, -10, 10, 0, 2.5, HB)
        for y in (-7, -2, 3, 8):
            box(x - 4.5, x + 4.5, y - 1, y + 1, 0.5, 2, "4a4856", "paint")
    cyl(1.8, 22, 24.5, HB, loc=(-10, 5, 0))                           # warning beacon + antenna
    ball(1.7, (-10, 5, 25.4), RB)
    box(-13, -12, 8, 9, 22, 33, BO)
    box(-13.5, -11.5, 7.5, 9.5, 32, 34, RB)
    for i in range(6):                                                # keypad
        box(7.5 + (i % 3) * 2, 8.5 + (i % 3) * 2, -11, -10, 9 + (i // 3) * 2, 10 + (i // 3) * 2, "9aa38c")
    box(6, 14, -11, -9, 13, 14, HY, "paint")


def mo5_porte():
    x0, x1, z0, z1 = BWIN
    door(AF, BO, None, win=BWIN, y=(-13, -10), b=0)
    for x, z in ((x0 - 1, z0 - 1), (x1, z0 - 1), (x0 - 1, z1), (x1, z1), ((x0 + x1) / 2 - 0.5, z0 - 1), ((x0 + x1) / 2 - 0.5, z1)):
        box(x, x + 1, -14, -13, z, z + 1, BO)
    box(-14, 5, -14, -13, 4, 5, HY); box(-14, 5, -14, -13, 19, 20, HY)
    ring(2.1, 0.65, (2.6, -14.2, 12), "y", "d94a2b")                  # valve wheel handle
    box(2.1, 3.1, -14.7, -13.7, 10, 14, "d94a2b"); box(0.6, 4.6, -14.7, -13.7, 11.5, 12.5, "d94a2b")
    box(2.1, 3.1, -13.7, -13, 11.5, 12.5, BO)


def mo5_nv3():                                                       # gas canisters
    for y, c in ((-0.5, "d9c21e"), (5, "3fa34d")):
        cyl(1.9, 2, 14, c, loc=(-17.2, y, 0))
        ball(1.9, (-17.2, y, 14), c, sc=(1, 1, 0.5))
        cyl(0.8, 14.5, 16.5, HB, loc=(-17.2, y, 0))
        for z in (5, 10):
            cyl(2.05, z, z + 1, HB, "paint", loc=(-17.2, y, 0))
    box(-15.5, -14, -1, 6, 8, 9, HB)


def mo5_nv5():                                                       # radar dish
    cyl(0.9, 22, 28, BO, loc=(-4, 2, 0))
    cyl(2, 22, 23.5, HB, loc=(-4, 2, 0))
    dish = lathe([(0, 0), (4.6, 1.8), (4.6, 2.8), (0, 1.0)], "c9ccd6")
    xform(dish, rotx(-38), (-4, 2, 28))
    tube([(-4, 2, 28.6), (-4, -0.2, 31.6)], 0.45, BO)
    ball(0.8, (-4, -0.4, 32), RB)


# ------------------------------------------------------------ 6 Quantique (Observatoire trou noir): cosmic purple, neon cyan
QB, QBL, QBD = "2b2455", "3f3678", "1c1838"
QF, QFL, QFD = "141032", "251e52", "0b081e"
CYN = neon("36f1ff")
PNK = neon("ff4fd8")
PL, PLL, PLD = "8a5cff", "b18cff", "5a35c2"


def mo6_corps():
    chassis("MO6", QB, "211b46", "312a63", feet=None, round_=2, button=PNK, screen="0b0820")
    box(-15, 15, -11, 11, 11, 12, CYN, "paint")                       # neon belt
    box(6, 14, -11, -9, 15, 16, CYN, "paint"); box(6, 14, -11, -9, 20, 21, CYN, "paint")
    speckle(6, 60, ("ffffff", "ffffff", "a6f6ff", "ffb3ee"), SIDES + [("z", 22, (-13, 5), (-9, 9))])
    for x, y in ((-11, -7), (11, -7), (-11, 7), (11, 7)):            # hover pads
        cyl(2, 0.4, 2.4, QFD, loc=(x, y, 0), seg=16)
        cyl(1.6, 0, 0.8, CYN, loc=(x, y, 0), seg=16)
    ball(2.6, (-9, 3, 26.4), PL)                                      # little planet with a ring
    xform(ring(4.2, 0.55, (0, 0, 0), "z", PNK), rotx(22) @ roty(-12), (-9, 3, 26.4))
    for x, y, z in ((1, -6, 25), (-2, 6, 27.5), (3, 4, 24)):
        box(x, x + 2, y, y + 2, z, z + 2, CYN)
    ring(1.6, 0.5, (10, -10.6, 12), "y", PNK)                         # orbit emblem on the panel
    box(9.5, 10.5, -11, -10, 11.5, 12.5, "ffffff")


def mo6_porte():
    door(QF, CYN, "d5dbea", b=2)


def mo6_nv3():                                                       # gravity orb in a cage
    cyl(2.9, 2, 3.4, QFD, loc=(-17.5, 3, 0)); cyl(2.9, 14, 15.4, QFD, loc=(-17.5, 3, 0))
    for a in (45, 135, 225, 315):
        r = math.radians(a)
        box(-17.5 + 2.2 * math.cos(r) - 0.5, -17.5 + 2.2 * math.cos(r) + 0.5, 3 + 2.2 * math.sin(r) - 0.5, 3 + 2.2 * math.sin(r) + 0.5, 3, 14, QFL)
    ball(1.9, (-17.5, 3, 8.7), PNK)
    xform(ring(2.9, 0.4, (0, 0, 0), "z", CYN), rotx(35), (-17.5, 3, 8.7))
    tube([(-15, 3, 13), (-13.5, 3, 13)], 0.7, QFL)


def mo6_nv5():                                                       # black hole + accretion disc
    ball(3.1, (-4, 0, 29), "07040f")
    disc = lathe([(3.4, -0.45), (7.2, -0.2), (7.2, 0.2), (3.4, 0.45)], PNK)
    xform(disc, rotx(24) @ roty(-10), (-4, 0, 29))
    disc2 = lathe([(3.4, -0.6), (5, -0.5), (5, 0.5), (3.4, 0.6)], CYN)
    xform(disc2, rotx(24) @ roty(-10), (-4, 0, 29))
    cyl(0.7, 22, 26, QFL, loc=(-4, 0, 0))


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
    "MO1": {CR: (CRL, CRD), RD: (RDL, RDD)}, "MO2": {IC: (ICL, ICD), BU: (BUL, BUD), SN: ("ffffff", SND)},
    "MO3": {LB: (LBL, LBD), GN: (GNL, GND), CU: (CUL, CUD)}, "MO4": {FB: (FBL, FBD), OR: (ORL, ORD), IR: (IRL, IRD)},
    "MO5": {AG: (AGL, AGD), AF: (AFL, AFD)}, "MO6": {QB: (QBL, QBD), QF: (QFL, QFD), PL: (PLL, PLD)},
    "SOCLE": {SC: ("b4b4bc", "8c8c94"), ST: ("d04848", "a02424"), SB: ("404052", "26262f")},
    "MACH": {MP: (MPL, MPD), RM: (RML, RMD), BM: (BML, BMD), G: (GL, GD)},
}
MODELS = {}
for t in range(1, 7):
    for part in ("corps", "porte", "nv3", "nv5"):
        MODELS["MO%d_%s" % (t, part)] = (globals()["mo%d_%s" % (t, part)], "MO", "MO%d" % t)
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
json.dump({"families": FAMILIES, "func": FUNC, "neon": sorted(NEON)}, open(os.path.join(OUT, "fonctions.json"), "w"), indent=1)
if not ONLY:
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "machines_stud.blend"), compress=True)
