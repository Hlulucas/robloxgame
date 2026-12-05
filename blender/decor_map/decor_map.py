# Blender 5.x, headless:  blender --background --python decor_map.py -- <out folder> [name ...]
# Scenery of the Microwave Anything island. Each entry: (function, studs per cube, shading rules).
import os, sys
exec(open(os.path.join(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("--python") + 1])), "voxlib.py"), encoding="utf-8").read())
import random

V, VL, VD = "3fc24d", "7be65a", "249a4e"            # leaves: mid, light, dark
RO, ROL, ROD = "ff9fd2", "ffd3ec", "e868b0"         # cherry blossom
PC, PCL, PCD = "ffefc4", "fffbef", "f7c95a"         # popcorn
TR, TRD = "9c6238", "744526"                        # trunk
TE, TED = "a06a3e", "7a4c2c"                        # earth
PI, PID = "9fb0c8", "7486a3"                        # stone
CY = "19e6ff"                                       # Neon in Roblox, like FEU
FEUILLE = {V: (VL, VD)}
TRONC = {}


def lobes(col, *l):
    for r, loc, *sc in l:
        ball(r, loc, col, sc=sc[0] if sc else (1, 1, 0.86))


def racines(r=2.6, col=TR):
    for a in (0.4, 2.3, 4.2):
        ball(1.7, (math.cos(a) * r, math.sin(a) * r, 0.9), col)


def arbre_boule():
    tube([(0, 0, 0), (0.8, 0, 5), (0, 0, 11)], [2.5, 2, 2], TR); racines()
    tube([(0.4, 0, 6), (4.5, 1, 10)], 1.1, TR)
    lobes(V, (7.6, (0, 0, 15.5)), (5.2, (5.4, 1.6, 13.2)), (5.2, (-5.2, -1.4, 13.6)), (5, (0.6, -5.2, 12.8)), (4.8, (-0.8, 5.2, 13)), (5, (0.6, 0.4, 20.2)))


def arbre_etages():
    tube([(0, 0, 0), (-0.6, 0, 7), (0, 0, 22)], [2.4, 1.8, 1.3], TR); racines()
    ball(1, (0, 0, 11.5), V, sc=(8.8, 8.8, 3.9)); ball(1, (0.6, -0.4, 17), V, sc=(6.8, 6.8, 3.6)); ball(1, (0, 0.2, 22), V, sc=(4.6, 4.6, 3.6))


def cerisier():
    tube([(0, 0, 0), (0, 0, 5), (-4, 0, 11)], [2.5, 2.1, 1.4], TR); tube([(0, 0, 5), (4.5, 1, 12)], [2, 1.3], TR); racines()
    lobes(RO, (1, (-5.4, 0, 14), (7, 6.2, 4.2)), (1, (5.6, 1.2, 15.4), (7.2, 6.4, 4.4)), (1, (0, -3, 17.6), (6.4, 5.6, 4.2)), (1, (0.4, 3.6, 17), (5.8, 5, 4)))
    for x, y, z in ((-9, 2, 10.4), (-3, -4.4, 10), (9.4, 3, 11.2), (4, -3.4, 10.8), (1, 6, 12)):
        box(x - 0.5, x + 0.5, y - 0.5, y + 0.5, z - 2, z + 1.5, ROD)


def arbre_popcorn():
    cyl(2.6, 0, 12, W)
    for z in (0, 4, 8):
        cyl(5, z, z + 2, R, "paint")
    ball(5.6, (0, 0, 16.5), PC)
    n = 30
    for i in range(n):
        y = 1 - 2 * (i + 0.5) / n
        a = i * 2.39996
        q = math.sqrt(1 - y * y)
        ball(2.7 + (i % 3) * 0.35, (q * math.cos(a) * 6.6, q * math.sin(a) * 6.6, 16.5 + y * 5.9), PC)
    for i in range(0, n, 4):
        y = 1 - 2 * (i + 0.5) / n; a = i * 2.39996 + 0.3; q = math.sqrt(1 - y * y)
        ball(1.3, (q * math.cos(a) * 9.3, q * math.sin(a) * 9.3, 16.5 + y * 8.4), Y)


def palmier():
    tube([(0, 0, 0), (0.8, 0, 6), (2.8, 0, 13), (6.2, 0, 20), (7.4, 0, 22)], [2.7, 2.1, 1.8, 1.6, 1.6], TR)
    for z in range(2, 22, 3):
        cyl(30, z, z + 1, TRD, "paint")
    for i in range(8):
        leaf((7.4, 0, 22), i * math.pi / 4 + 0.2, 12.5 if i % 2 else 11, 2.5, V, lift=3.4 if i % 2 else 2.2, drop=7.5)
    ball(2.2, (7.4, 0, 22.4), V)
    for a in (0.6, 2.8, 4.8):
        ball(1.5, (7.4 + 2.2 * math.cos(a), 2.2 * math.sin(a), 19.8), TRD)


def ile(r, h, seed):
    rnd = random.Random(seed)
    lathe([(0, 0), (r * 0.12, 1), (r * 0.3, h * 0.3), (r * 0.62, h * 0.62), (r * 0.9, h * 0.9), (r, h), (0, h)], TE)
    for i in range(9):
        a = rnd.random() * 6.28; k = rnd.uniform(0.25, 0.85)
        ball(rnd.uniform(1.8, 3.2), (math.cos(a) * r * k * 0.9, math.sin(a) * r * k * 0.9, h * k * 0.94), PI if i % 2 else TE)
    cyl(r + 0.8, h - 0.5, h + 2.5, V)
    for i in range(16):
        a = i * 6.283 / 16 + rnd.random() * 0.2
        ball(rnd.uniform(1.8, 3), (math.cos(a) * r * 0.97, math.sin(a) * r * 0.97, h + 0.4), V)
    cyl(r + 6, h + 2.5, h + 8, None, "sub")


def ile_a(): ile(15, 17, 4)
def ile_b(): ile(10, 12, 9)


def wedge(a0, a1, r, z0, z1, col):
    """pie slice used to paint clean stripes"""
    n = 6
    pts = [(0, 0)] + [(r * math.cos(a0 + (a1 - a0) * i / n), r * math.sin(a0 + (a1 - a0) * i / n)) for i in range(n + 1)]
    k = len(pts)
    v = [(x, y, z0) for x, y in pts] + [(x, y, z1) for x, y in pts]
    return reg(v, [tuple(range(k - 1, -1, -1)), tuple(range(k, 2 * k))] + [(i, (i + 1) % k, (i + 1) % k + k, i + k) for i in range(k)], col, "paint")


def montgolfiere():
    lathe([(0, 13), (3, 13), (6, 16), (9.8, 22), (10.4, 27), (8.4, 32), (4.4, 35), (0, 35.6)], R)
    for i in range(6):
        a = i * math.pi / 3 + 0.02
        wedge(a, a + math.pi / 6, 16, 12, 37, W)
    cyl(14, 21.5, 24, Y, "paint")
    box(-3, 3, -3, 3, 0, 4.6, BR); box(-3.5, 3.5, -3.5, 3.5, 4, 5.4, TRD); box(-2, 2, -2, 2, 2, 7, None, "sub")
    for x in (-2.8, 2.8):
        for y in (-2.8, 2.8):
            tube([(x, y, 4), (x * 0.9, y * 0.9, 14)], 0.62, TRD)
    ball(1.5, (0, 0, 9), FEU, sc=(1, 1, 1.4))


def nuage():
    for r, x, y, z in ((4.6, 0, 0, 4), (3.6, 5.4, 0.6, 3), (3.8, -5.4, -0.4, 3.2), (2.6, 9.4, 0, 2), (2.6, -9.6, 0.4, 2), (3.4, 2, 2.6, 3), (3.2, -2, -2.8, 2.8)):
        ball(r, (x, y, z), W)
    box(-20, 20, -20, 20, -8, 0.4, None, "sub")


def micro_geant():
    A, AL = "ff4f64", "fff3ea"
    box(-17, 17, -10, 10, 2, 22, A, b=2)
    box(-18, 18, -11, 11, 10.8, 12.6, AL, "paint")
    for x in (-12, 12):
        for y in (-7, 7):
            box(x - 2, x + 2, y - 2, y + 2, 0, 2.5, K)
    box(-15, 7.5, -11.5, -9, 4, 20, AL, b=1.5)
    box(-13.5, 6, -12.5, -9, 5.5, 18.5, "2b2340", b=1.5)
    for x in (-8, 0):                                  # the happy face on the glass
        cyl(1.9, -13.6, -12, FEU, loc=(x, 0, 14), axis="y")
    prism(arc(-4, 10.8, 4.4, 180, 360, 16) + arc(-4, 10.8, 2.6, 360, 180, 12), -13.6, -12, FEU)
    tube([(8.8, -10, 6), (8.8, -13, 7), (8.8, -13, 17), (8.8, -10, 18)], 0.95, S)
    box(10.5, 15.5, -11, -9, 15, 19, CY)
    for i, c in enumerate((Y, GR, C, O, P, W)):
        x, z = 11 + (i % 3) * 1.9, 11.4 - (i // 3) * 2.4
        box(x - 0.6, x + 1, -11, -9, z, z + 1.6, c)
    cyl(1.9, -12, -9, Y, loc=(13, 0, 6), axis="y")
    lathe([(3.6, 22), (5.6, 22), (5.6, 26), (3.6, 26)], G)   # crown
    cyl(3.8, 21.5, 24.5, P)
    for i in range(6):
        a = i * math.pi / 3 + math.pi / 2
        cyl(1.8, 24, 29.5, G, loc=(4.7 * math.cos(a), 4.7 * math.sin(a), 0), r2=0.5, seg=10)
        ball(1.05, (4.7 * math.cos(a), 4.7 * math.sin(a), 30), [R, C][i % 2])


def arche():
    for s in (-1, 1):
        box(s * 10.5 - 2.5, s * 10.5 + 2.5, -2.5, 2.5, 0, 2, PID); box(s * 10.5 - 1.5, s * 10.5 + 1.5, -1.5, 1.5, 2, 13, "fff3ea")
        for z in (3, 7, 11):
            box(s * 10.5 - 2, s * 10.5 + 2, -2, 2, z, z + 1, "ff4f64", "paint")
    prism(arc(0, 13, 12, 0, 180, 30) + arc(0, 13, 9, 180, 0, 24), -1.5, 1.5, "ff4f64")
    for i in range(9):
        a = math.radians(10 + i * 20)
        ball(1.15, (10.5 * math.cos(a), -1.8, 13 + 10.5 * math.sin(a)), FEU); ball(1.15, (10.5 * math.cos(a), 1.8, 13 + 10.5 * math.sin(a)), FEU)
    prism(star(0, 27, 4.4, 0.48), -1.5, 1.5, G)


def lampadaire():
    cyl(3, 0, 2, K); cyl(2, 2, 4, G); cyl(1, 4, 22, K)
    box(-3, 3, -3, 3, 21, 22.4, G)
    box(-3, 3, -3, 3, 22, 28, FEU)
    for x in (-2.5, 2.5):
        for y in (-2.5, 2.5):
            box(x - 0.5, x + 0.5, y - 0.5, y + 0.5, 22, 28, K, "paint")
    box(-4, 4, -4, 4, 28, 29.4, K); box(-2.6, 2.6, -2.6, 2.6, 29, 31, K); box(-1, 1, -1, 1, 31, 32.5, G)


def champignon():
    lathe([(0, 0), (3, 0), (2.2, 3), (2, 8), (0, 8)], "fff3ea")
    lathe([(0, 6.5), (5.6, 5.5), (7.2, 6.5), (6.8, 9), (4.8, 11.6), (0, 13)], R)
    cyl(9, 5, 6.6, "ffd6c8", "paint")
    for a, k, z in ((0.3, 5.9, 9.6), (1.6, 6.1, 9), (2.9, 5.7, 10), (4.2, 6.2, 9), (5.3, 5.8, 9.8), (0, 0, 12.6), (2.2, 3.2, 12)):
        ball(1.5, (k * math.cos(a), k * math.sin(a), z), W)


def fleurs():
    for i, (x, y, h) in enumerate(((0, 0, 7), (4, 1, 5), (-4, 2, 6), (1, -4, 5), (-2, -3, 4), (2, 4, 4))):
        box(x - 0.5, x + 0.5, y - 0.5, y + 0.5, 0, h, VD)
        c = (RO, W, "ffb347", "b79bff")[i % 4]
        box(x - 1.5, x + 1.5, y - 0.5, y + 0.5, h, h + 1, c); box(x - 0.5, x + 0.5, y - 1.5, y + 1.5, h, h + 1, c)
        box(x - 0.5, x + 0.5, y - 0.5, y + 0.5, h, h + 2, Y)
    for x, y in ((2, -1), (-2, 1), (-1, -2), (3, 3), (-5, 0)):
        box(x - 0.5, x + 0.5, y - 0.5, y + 0.5, 0, 2, V)


def buisson():
    lobes(V, (4.4, (0, 0, 2.6)), (3.4, (4.4, 0.6, 2)), (3.4, (-4.2, -0.6, 2.2)), (3, (0.6, 3.4, 2)), (3, (0, -3.6, 1.8)))
    for x, y, z in ((1, -3.4, 5), (4.4, 1, 4.9), (-4, -1, 5), (-1, 2.4, 6), (0.4, -0.6, 6.6), (-3, -3.4, 3)):
        box(x - 0.5, x + 0.5, y - 0.5, y + 0.5, z - 1, z + 1, RO)
    box(-20, 20, -20, 20, -8, 0, None, "sub")


def herbe():
    for x, y, h in ((0, 0, 5), (1, 1, 3), (-2, 0, 4), (2, -1, 4), (-1, -2, 3), (0, 2, 3)):
        box(x - 0.5, x + 0.5, y - 0.5, y + 0.5, 0, h, V)


DECOR = {
    "arbre_boule": (arbre_boule, 0.8, FEUILLE), "arbre_etages": (arbre_etages, 0.8, FEUILLE), "cerisier": (cerisier, 0.85, {RO: (ROL, ROD)}),
    "arbre_popcorn": (arbre_popcorn, 0.8, {PC: (PCL, PCD)}), "palmier": (palmier, 1.0, FEUILLE), "ile_a": (ile_a, 1.2, FEUILLE), "ile_b": (ile_b, 1.2, FEUILLE),
    "montgolfiere": (montgolfiere, 1.1, {}), "nuage": (nuage, 2.2, {W: ("ffffff", "dce8ff")}), "micro_geant": (micro_geant, 0.8, {}), "arche": (arche, 0.75, {}),
    "lampadaire": (lampadaire, 0.42, {}), "champignon": (champignon, 0.5, {}), "fleurs": (fleurs, 0.4, {}), "buisson": (buisson, 0.5, FEUILLE), "herbe": (herbe, 0.35, {V: (VL, V)}),
}
run(DECOR, "decor_map")
