"""The Realm Cleric, low poly (#503): a curly-haired halfling in a wide blue robe with gold hems, a cloak, a holy book hanging on his
chest; and his white staff with its censer. How: lowpoly_people.py.

    blender -b --factory-startup --python tools/skaters/make_realm_cleric_lowpoly.py
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lowpoly_people import *

P = Person("realm_cleric", "realm_cleric", head=1.04, size=1.26)
k, hs = P.k, P.hs
FAIR, ROSY, HAIR, HAIR2, HAIR3 = "f3c4a0", "eba088", "8a5428", "6f3f1c", "a3683a"
FOLD, GILT, SASH = "3f7fd2", "d9a23a", "b98a3a"

P.legs(DEEP, thigh=.086, knee=.062, calf=.062, low=.8)
P.boots(LEATHER, top=.45, r=.084, strap=TAN, buckle=None, foot=1.08)
P.trunk([(.1, .150, .125), (1, .175, .145), (2, .156, .128), (3, .162, .130), (4, .176, .126), (4.75, .130, .095), (5.05, .066, .064)], CLOTH)
P.skirt([(1.8, .160, .134), (.4, .222, .205), (-1.4, .284, .290), (-3.05, .312, .312), (-3.45, .320, .320)], lambda r, c: GOLD if r == 3 else (FOLD if c % 2 else CLOTH), points=.004, most=.9)
# the front panel, edged in gold, its gold point at the hem
P.flap([(1.7, .070, .150), (.4, .082, .222), (-1.4, .096, .306), (-3.2, .104, .334)], GOLD, tip=.040, most=.9, thick=.008)
P.flap([(1.7, .054, .160), (.4, .066, .232), (-1.4, .080, .316), (-3.0, .086, .340)], PALE, tip=.036, most=.9, thick=.010)
P.gem(P.at(-2.65, 0, .336), (.050 * k, .010 * k, .030 * k), GOLD, P.hang(1.8, -3.45, .9), 4)
P.belt(1.75, .180, .156, SASH, None, wide=.075)

P.arms(CLOTH, up=.070, mid=.084, elbow=.080, low=.070, to=.5)
for side in ("Left", "Right"):                                      # wide sleeves, a gold hem
    el, wr = P.al[side][1:3]
    P.tube(P.limb(el, wr, [(-.10, .078), (.35, .094), (.72, .110), (.84, .113), (.80, .070)]), [CLOTH, FOLD, GOLD, DEEP], P.arm(side), 8)
P.tube(P.limb(P.al["Left"][1], P.al["Left"][2], [(.5, .044), (1.0, .040)]), FAIR, P.arm("Left"), 7)
P.tube(P.limb(P.al["Right"][1], P.al["Right"][2], [(.5, .044), (1.0, .040)]), FAIR, P.arm("Right"), 7)
P.hands(FAIR)

P.cape(bottom=-3.1, wide=.40, top=4.75, start=.205, off=.215, ragged=.012, hem=PALE)
P.mantle(.272, .205, .292, points=.016, low=3.25, top=5.1, col=GOLD, lining=GILT)
P.mantle(.264, .200, .287, points=.016, low=3.55, top=5.15, col=lambda r, c: PALE if r and c % 2 else (FOLD if r else CLOTH))
def cowl(rows, cols):
    """A hood lying round the neck: rows (level, half-width, half-depth, back, how much higher behind), out, up and in again."""
    g = [[p + V(0, 0, up * k * math.sin(2 * math.pi * (i + .5) / 12)) for i, p in enumerate(P.ring(lv, rx, ry, 12, .5, dy))] for lv, rx, ry, dy, up in rows]
    P.loft(g, cols, P.torso, caps=(False, False), away=P.at(4.9, 0, -.03))


# the hood lying round his neck, gold along the edge
cowl(((4.4, .150, .130, .01, 0), (4.75, .180, .166, .035, .015), (5.35, .172, .164, .045, .050), (5.60, .158, .150, .042, .056), (4.9, .095, .092, .02, 0)), [CLOTH, PALE, GOLD, DEEP])

# the book on its chain
c, w = P.at(2.95, 0, .215), {"Spine01": .5, "Spine": .5}
w = lambda p: {"Spine01": .5, "Spine": .5}
box = lambda hx, hy, hz, o=V(0, 0, 0): [c + o + V(x * hx, y * hy, z * hz) * k for z in (-1, 1) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
SIX = [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
P.add(box(.082, .030, .094), SIX, "efe2c2", w)                                        # its pages, then its boards
for y in (-.034, .034):
    P.add(box(.090, .009, .104, V(0, y, 0) * k), SIX, "7a3c22", w)
for sx in (1, -1):
    for sz in (1, -1):
        q = c + V(.090 * sx, -.046, .104 * sz) * k
        P.add([q, q - V(.040 * sx, 0, 0) * k, q - V(0, 0, .040 * sz) * k, q + V(0, .010, 0) * k], [(0, 1, 2), (0, 1, 3), (1, 2, 3), (2, 0, 3)], GOLD, w)
q = [c + V(0, -.046, 0) * k + V(math.sin(i * math.pi / 8), 0, math.cos(i * math.pi / 8)) * (.054 if i % 2 == 0 else .026) * k for i in range(16)]
P.add(q + [c + V(0, -.062, 0) * k, c + V(0, -.038, 0) * k], [(i, (i + 1) % 16, 16) for i in range(16)] + [(i, (i + 1) % 16, 17) for i in range(16)], GOLD, w, rough=.5)
for s in (1, -1):
    a, b = P.at(4.55, .100 * s, .170), c + V(.070 * s, 0, .100) * k
    for i in range(5):
        t = (i + .5) / 5
        m = a + (b - a) * t + V(0, -.034 * math.sin(math.pi * t), 0) * k
        P.gem(m, (.020 * k, .011 * k, .011 * k), STEEL if i % 2 else "8f949a", P.torso, 4, b - a)

P.neck(FAIR, .054)
P.head(FAIR, ROSY, jaw=1.08, cheek=1.05, nose=1.0, nose_wide=1.3, nose_col=ROSY)
P.eyes("84969f", HAIR2, size=1.12, brow_big=1.1, angry=-.006)
P.mouth(smile=.004, z=1.509)
P.ears("human", FAIR, ROSY, size=1.25)
P.cap(HAIR, z=1.63, out=1.05, nape=1.53, tall=.8)
def ball(c, r, col, w, n=6):
    """A round bead, or a curl."""
    P.loft([[c + V(math.cos(t) * math.cos(a), math.cos(t) * math.sin(a), math.sin(t)) * r for a in ((i + .5 * j) * 2 * math.pi / n for i in range(n))] for j, t in enumerate((-.95, 0, .95))], col, w)


rng = np.random.default_rng(4)                                      # curls all over
for ring_, (n, z, rx, ry, r) in enumerate(((11, 1.700, .122, .128, .038), (9, 1.742, .092, .100, .040), (5, 1.768, .044, .048, .038), (6, 1.645, .122, .118, .034), (5, 1.590, .108, .112, .030))):
    for i in range(n):
        a = 2 * math.pi * (i + .5 * (ring_ % 2)) / n if ring_ < 3 else math.pi * (i + .5) / n
        j = rng.uniform(-1, 1, 3)
        ball(P.h(rx * math.cos(a) + .008 * j[1], -.022 + ry * math.sin(a), z + .010 * j[0]), r * hs, (HAIR, HAIR2, HAIR3)[(i * 2 + ring_) % 3], "Head")
for i, (x, z) in enumerate(((.094, 1.678), (.056, 1.698), (.018, 1.690), (-.022, 1.702), (-.060, 1.692), (-.096, 1.676))):          # the forelocks
    ball(P.h(x, -.128 + abs(x) * .35, z), .031 * hs, (HAIR3, HAIR, HAIR2)[i % 3], "Head")
P.done()

K = Stick("realm_cleric", "realm_cleric_stick")
PALEW, PALEW2, CHAIN, TIN = "efe8d8", "d8cfbb", "8c9096", "b3b7ba"
K.shaft([(1.148, .012), (1.136, .024), (1.112, .024), (1.100, .014), (1.030, .0165), (.80, .0150), (.60, .0150), (.45, .0165), (.33, .0210, .017), (.225, .0200, .013, .004)],
        [PALEW2, PALEW, PALEW2, PALEW2, PALEW, PALEW, PALEW, PALEW, PALEW, PALEW])
for z in (.970, .935, .900, .865):
    K.wrap(z - .013, z + .013, .0190, TEAM)
K.wrap(1.046, 1.062, .0215, GOLD)
# (its edge slants so the build finds it flat on the ice at a small bend: a deeper heel, or the shaft run on below it, made the censer the lowest point)
slab = [(-.022, .172, .336, .0150), (.020, .114, .263, .0150), (.080, .052, .183, .0130), (.150, .009, .127, .0110), (.205, .000, .096, .0095), (.231, .010, .070, .0070)]
K.blade(slab, GOLD)
K.tape([(-.010, .176, .300, .0185), (.026, .126, .236, .0180), (.085, .066, .162, .0158), (.150, .026, .110, .0134), (.206, .016, .081, .0116)], PALEW)
K.tape([(.094, .059, .154, .0168), (.128, .038, .130, .0156)], TEAM)
a, b = V(-.018, 0, 1.054), V(-.262, 0, .900)                          # the censer on its chain
for i in range(9):
    t = (i + .5) / 9
    K.gem(a + (b - a) * t + V(0, 0, -.022 * math.sin(math.pi * t)), (.0185, .0055, .0055), CHAIN if i % 2 else TIN, NONE, 4, b - a)
D = unit(V(-.55, 0, -.85))
c, u, v = V(-.268, 0, .866), V(0, 1, 0), np.cross(D, V(0, 1, 0))
for i in range(3):
    o = u * math.cos(i * 2.094) + v * math.sin(i * 2.094)
    K.tube([tuple(b) + (.003,), tuple(c + D * .012 + o * .040) + (.003,)], CHAIN, NONE, 3)
K.loft([ring(c + D * h, u, v, r, r, 7) for h, r in ((-.030, .006), (-.012, .024), (.006, .044), (.018, .050), (.024, .050), (.048, .036), (.062, .016), (.076, .020))], [GOLD, TIN, TIN, GOLD, TIN, TIN, CHAIN], NONE)
K.done()
