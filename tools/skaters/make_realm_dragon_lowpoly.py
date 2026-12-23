"""The Realm's Dragon-Knight, low poly (#503): a dragonborn in steel plate trimmed with gold, teal scales, a gold jaw and gold horns;
the team's tabard with a gold crest, a long cape. His tail is the build's (dragon_tail.py). And his stick: a gold dragon's head
biting half a battle axe, the team's colour on the grip and the axe. How: lowpoly_people.py.

    blender -b --factory-startup --python tools/skaters/make_realm_dragon_lowpoly.py
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lowpoly_plate import *

P = Person("realm_dragon", "realm_dragon", head=1.28)
PLATE, PLATE2, SCALE, SCALE2, RIDGE, JAW, JAW2 = "9a9fa8", "777c86", "2f9c8c", "45b5a2", "1f6f66", "dba94e", "b9852f"

P.legs("3d3230", thigh=.100, knee=.076, calf=.072)
P.boots(DARK, sole="2c1a12", top=.62, r=.078, strap=None, toe=LEATHER)
greaves(P, PLATE, GOLD, r=.084, knee=.090)
P.trunk([(.1, .136, .110), (1, .162, .128), (2, .144, .112)], "3d3230")
P.trunk([(1.75, .154, .122), (2.4, .172, .136), (3.3, .200, .152), (4.1, .204, .142), (4.7, .156, .110), (5.0, .100, .088)], [PLATE2, PLATE, PLATE, PLATE, PLATE2], 12)
P.trunk([(4.65, .116, .102), (5.05, .104, .096), (5.35, .112, .104)], [PLATE, GOLD], 9)
P.arms(["3d3230"], up=.068, mid=.078, elbow=.062, low=.056, to=.5)
P.bracers(PLATE, GOLD, r=.082, a=.08, b=.90)
elbows(P, PLATE2, .068)
P.pauldrons(PLATE, GOLD, r=.144, layers=3)
P.hands(PLATE2, size=1.02)
tassets(P, [(1.55, .172, .134), (.9, .204, .172), (-.2, .234, .208), (-1.2, .246, .226), (-1.7, .251, .232)], PLATE, GOLD, a0=-62, a1=26, most=.94)
at = len(P.w)
P.cape(bottom=-6.0, wide=.27, start=.160, off=.196, ragged=.02, hem=GOLD)
for i in range(at, len(P.w)):                                       # so long a cape goes with thighs and shins, as the original's does (the
    p = V(*P.co[i])                                                 # tail needs its hem off the ice when he kneels or stops)
    left, th, sh = step(-.25, .25, p[0]), step(1.10, .75, p[2]) * .55, step(.82, .42, p[2]) * .72
    legs = mix({"LeftUpLeg": left, "RightUpLeg": 1 - left}, {"LeftLeg": left, "RightLeg": 1 - left}, sh)
    P.w[i] = mix(P.torso(p), legs, max(th, sh))
tabard(P, [(4.6, .090, .124), (4.1, .096, .154), (3.3, .096, .162), (2.5, .090, .150), (1.8, .086, .136)], tip=0)
tabard(P, [(1.7, .084, .144), (.6, .092, .186), (-1.2, .100, .218), (-3.6, .106, .230), (-4.2, .104, .230)], tip=.07)
P.belt(1.75, .164, .134, LEATHER, STEEL, wide=.060, big=1.15)
for s in (1, -1):
    P.gem(P.at(4.55, .108 * s, .124), (.026 * P.k, .014 * P.k, .026 * P.k), GOLD, "Spine", 6)
# the crest: a gold crown
c = P.at(3.35, 0, .172)
flat = lambda pts, col: P.add([c + V(x, -.012, z) * P.k for x, z in pts] + [c + V(x, .006, z) * P.k for x, z in pts], [tuple(range(len(pts))), tuple(reversed(range(len(pts), 2 * len(pts))))] +
                              [(i, (i + 1) % len(pts), (i + 1) % len(pts) + len(pts), i + len(pts)) for i in range(len(pts))], col, P.torso)
flat([(-.052, -.046), (.052, -.046), (.056, -.018), (-.056, -.018)], GOLD)
flat([(-.026, -.016), (.026, -.016), (0, .066)], GOLD)
for s in (1, -1):
    flat([(.020 * s, -.016), (.056 * s, -.016), (.070 * s, .052)], GOLD)

# ---------------------------------------------------------------- the neck and the head
H = P.h
nw = lambda p: mix({"neck": .6, "Spine": .4}, {"Head": 1.0}, step(H(0, 0, 1.43)[2], H(0, 0, 1.52)[2], p[2]))
hexa = lambda y, z, w, up, dn: [H(*q) for q in ((0, y, z + up), (w * .62, y, z + up * .80), (w, y, z + up * .10), (w * .74, y, z - dn * .85), (0, y, z - dn),
                                               (-w * .74, y, z - dn * .85), (-w, y, z + up * .10), (-w * .62, y, z + up * .80))]
P.tube([tuple(H(0, .000, 1.380)) + (.090 * P.hs, .092 * P.hs), tuple(H(0, -.005, 1.470)) + (.082 * P.hs, .084 * P.hs), tuple(H(0, -.005, 1.570)) + (.088 * P.hs, .090 * P.hs)], SCALE, nw, 8)
P.tube([tuple(H(0, -.040, 1.380)) + (.062 * P.hs, .058 * P.hs), tuple(H(0, -.046, 1.500)) + (.056 * P.hs, .052 * P.hs)], JAW, nw, 6)
# skull and snout, front to back; the lower jaw under it
P.loft([hexa(-.318, 1.585, .030, .020, .020), hexa(-.296, 1.588, .050, .034, .026), hexa(-.225, 1.596, .056, .038, .032), hexa(-.150, 1.612, .078, .062, .046), hexa(-.090, 1.626, .108, .086, .070),
        hexa(-.010, 1.630, .114, .094, .080), hexa(.070, 1.622, .090, .074, .070), hexa(.110, 1.610, .044, .040, .040)],
       lambda f, m, n: SCALE2 if n[2] > .55 else SCALE, "Head")
P.loft([hexa(-.292, 1.548, .026, .012, .014), hexa(-.262, 1.546, .046, .016, .022), hexa(-.170, 1.544, .060, .020, .030), hexa(-.080, 1.552, .084, .030, .040), hexa(-.010, 1.560, .080, .030, .040)], lambda f, m, n: JAW if n[2] > -.6 else JAW2, "Head")
for s in (1, -1):
    m = lambda *p: H(p[0] * s, p[1], p[2])
    P.cone(m(.036, -.286, 1.572), m(.038, -.292, 1.540), .009 * P.hs, BONE, "Head", 4)                                # fangs
    P.cone(m(.052, -.205, 1.572), m(.054, -.208, 1.546), .008 * P.hs, BONE, "Head", 4)
    P.gem(m(.026, -.306, 1.612), (.009 * P.hs, .010 * P.hs, .012 * P.hs), RIDGE, "Head", 5)                          # nostrils
    # the eye: slanted, amber, a slit, under a heavy brow
    eye = lambda k, out, col: P.add([m(*p) for p in [(.0905 + out - (.030 * (a < -.5)) * 1, -.118 + a * .034 * k, 1.640 + b * .020 * k + a * .006) for a, b in ((-1, -.5), (-.1, .9), (1, .5), (.2, -.9))]] + [m(.050, -.110, 1.640)],
                                      [(0, 1, 2, 3)] + [(i, (i + 1) % 4, 4) for i in range(4)], col, "Head", rough=0)
    eye(1.25, .008, "17211f")
    eye(1.0, .012, "f3b52c")
    eye(.42, .016, INK)
    P.add([m(.040, -.178, 1.655), m(.092, -.140, 1.668), m(.126, -.070, 1.692), m(.112, -.030, 1.722), m(.058, -.140, 1.700), m(.060, -.080, 1.650)], [(0, 1, 4), (1, 2, 3, 4), (0, 5, 1), (1, 5, 2), (2, 5, 3), (3, 5, 4), (4, 5, 0)], RIDGE, "Head")
    horn(P, [(.066 * s, -.050, 1.700, .030), (.100 * s, .000, 1.735, .027), (.136 * s, .056, 1.750, .021), (.152 * s, .090, 1.782, .013), (.146 * s, .096, 1.818, .002)], [JAW, JAW2], tip="f1dca0")
    for z, y, ln, dz in ((1.650, .010, .098, .040), (1.600, .000, .092, .000), (1.556, -.010, .070, -.026)):           # the frill
        P.lock((.096 * s, y - .010, z), (.130 * s, y + .024, z + dz * .5), ((.104 + ln) * s, y + .070, z + dz), .024, SCALE2 if z == 1.600 else SCALE)
    P.cone(m(.074, -.070, 1.530), m(.104, -.030, 1.482), .016 * P.hs, JAW2, "Head", 5)                               # a jaw spike
for y, z, h in ((-.120, 1.690, .030), (-.050, 1.722, .046), (.030, 1.712, .050), (.090, 1.668, .046), (.112, 1.610, .040), (.104, 1.548, .034)):    # the ridge down his neck
    P.add([H(-.012, y, z - .02), H(.012, y, z - .02), H(0, y - .030, z - .012), H(0, y + .026, z - .024), H(0, y + .030 + h * .4, z + h * (1 if z > 1.68 else .35))],
          [(0, 2, 4), (2, 1, 4), (1, 3, 4), (3, 0, 4), (0, 3, 1, 2)], RIDGE if z < 1.7 else JAW2, "Head")
P.done()

# ================================================================ his stick
K = Stick("realm_dragon", "realm_dragon_stick")
SIL, BRIGHT, HORN_ = "9aa2ab", "dfe4e8", "eadfbf"


def flatp(poly, t, col, y=0.0):
    """A plate cut to a line of (x, z), t thick each side."""
    n = len(poly)
    K.add([V(x, y - t, z) for x, z in poly] + [V(x, y + t, z) for x, z in poly],
          [tuple(range(n)), tuple(reversed(range(n, 2 * n)))] + [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)], col, NONE)


K.shaft([(.892, .012), (.880, .0165), (.60, .0150), (.36, .0160)], [GOLD, SIL, SIL])
K.wrap(.708, .868, .0170, TEAM)
for i in range(4):
    K.wrap(.728 + i * .036, .734 + i * .036, .0182, "cfd5dc")
for z in (.874, .700, .600):
    K.wrap(z - .009, z + .009, .0215, GOLD)
K.wrap(.395, .588, .0170, TEAM)
for z in (.560, .468):
    K.wrap(z - .006, z + .006, .0195, GOLD)
K.gem((0, 0, .915), (.024, .020, .020), TEAM, NONE, 6)
for a in range(3):                                                    # claws round the pommel's stone
    t = a * 2.094 + .5
    d = V(math.cos(t), math.sin(t), 0)
    K.tube([tuple(V(0, 0, .888) + d * .014) + (.007,), tuple(V(0, 0, .912) + d * .026) + (.006,), tuple(V(0, 0, .940) + d * .013) + (.001,)], GOLD, NONE, 4)
# the axe: a bright edge, a dark plate, the team's field on it, gold ribs
edge = [(-.096, .186), (-.070, .118), (-.018, .056), (.060, .012), (.155, .000)]
inner = [(.108, .034), (.040, .046), (-.022, .090), (-.058, .142), (-.066, .188)]
flatp(edge + inner, .0050, BRIGHT)
field = [(.108, .034), (.040, .046), (-.022, .090), (-.058, .142), (-.066, .188), (-.040, .230), (.030, .220), (.062, .150), (.090, .090), (.128, .030)]
flatp(field, .0072, TEAM)
flatp([(.062, .176), (.076, .150), (.108, .080), (.155, .000), (.092, .082), (.056, .150)], .0092, GOLD)
for a, b, w in (((.030, .170), (.020, .066), .010), ((.004, .180), (-.024, .098), .010), ((-.020, .190), (-.054, .150), .009), ((.048, .160), (.074, .056), .008)):
    n = unit(V(b[1] - a[1], 0, a[0] - b[0])) * w
    flatp([(a[0] - n[0], a[1] - n[2]), (a[0] + n[0], a[1] + n[2]), b], .0088, GOLD)
# the dragon: his head down the shaft, biting the axe
sec = lambda x, z, w, h, d: [V(x, 0, z) + V(d[2], 0, -d[0]) * a * h + V(0, b * w, 0) for a, b in ((1, .45), (.35, 1), (-.7, .8), (-1, .3), (-1, -.3), (-.7, -.8), (.35, -1), (1, -.45))]
D = lambda a, b: unit(V(b[0] - a[0], 0, b[1] - a[1]))
line = [(.000, .372, .018, .019), (.002, .335, .029, .030), (.012, .290, .034, .036), (.030, .245, .027, .026), (.046, .205, .022, .018), (.058, .172, .018, .016), (.062, .158, .009, .008)]
K.loft([sec(x, z, w, h, D(line[max(0, i - 1)], line[min(6, i + 1)])) for i, (x, z, w, h) in enumerate(line)], [GOLD, GOLD, "d3982f", GOLD, GOLD, "d3982f"], NONE)
low = [(-.012, .300, .022, .020), (-.030, .250, .018, .013), (-.038, .205, .014, .009), (-.036, .186, .005, .004)]
K.loft([sec(x, z, w, h, D(low[max(0, i - 1)], low[min(3, i + 1)])) for i, (x, z, w, h) in enumerate(low)], "d3982f", NONE)
for s in (1, -1):
    K.gem((.026, -.031 * s, .284), (.009, .006, .008), "5fe0d2", NONE, 5)
    K.add([V(.040, .020 * s, .312), V(.046, .032 * s, .286), V(.036, .038 * s, .296), V(.012, .034 * s, .310), V(.026, .018 * s, .322)], [(0, 1, 2), (0, 2, 3, 4), (1, 0, 4, 3), (1, 3, 2)], "b9852f", NONE)
    K.tube([(.018, .018 * s, .320, .010), (.050, .024 * s, .348, .0085), (.064, .026 * s, .392, .006), (.056, .024 * s, .436, .001)], HORN_, NONE, 5)
    K.tube([(-.018, .020 * s, .312, .007), (-.052, .026 * s, .326, .005), (-.072, .026 * s, .356, .001)], HORN_, NONE, 4)
    K.gem((.062, -.010 * s, .172), (.004, .004, .004), "3a2a14", NONE, 4)
K.done()
