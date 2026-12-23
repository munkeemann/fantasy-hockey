"""The Realm Riftweaver, low poly (#503): a young mage in warm white robes edged with gold, a tall-peaked hood, scarf and back panel in
the team's colour, cyan rift light at the clasp, the belt and in cracks on the cloth; his staff-stick has a gold sun over a shaft
written with runes. How: lowpoly_people.py.

    blender -b --factory-startup --python tools/skaters/make_realm_riftweaver_lowpoly.py
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lowpoly_people import *

P = Person("realm_riftweaver", "realm_riftweaver")
ROBE, ROBE2, RIFT, RIFT2, HAIR, HAIR2, ASH, ASH2 = "f3ecdc", "ddd2bd", "4fe3dc", "b4fbf4", "6b4028", "835233", "8d857c", "6b645e"
k = P.k


def crack(a, b, side, wide, w, out):
    """A crack of rift light from a to b on the cloth, kinked to `side`, pushed `out`."""
    a, b, side, out = V(*a), V(*b), V(*side), V(*out)
    m = a * .55 + b * .45 + side
    n = unit(np.cross(b - a, out)) * wide
    pts = [a, m - n, m + n, b]
    P.add([p + out for p in pts] + [p - out for p in pts], [(0, 1, 2), (1, 3, 2), (4, 6, 5), (5, 6, 7), (0, 1, 5, 4), (1, 3, 7, 5), (3, 2, 6, 7), (2, 0, 4, 6)], RIFT, w, rough=.3)


def sway(p):
    """The long robe goes with the thighs all the way from the middle of them down, each half with its own, or they come through it."""
    t, l = step(P.z(1.0), P.z(-.7), p[2]) * .97, step(-.06 * k, .06 * k, p[0])
    return mix(P.torso(p), {"LeftUpLeg": l, "RightUpLeg": 1 - l}, t)


P.hang = lambda *a: sway
P.legs(ASH2, thigh=.090, knee=.066, calf=.066)
P.boots(ASH, sole=ASH2, top=.55, r=.074, strap=GOLD, buckle=RIFT, cuff=("fold", ROBE2))
P.trunk([(.1, .116, .096), (1, .142, .110), (2, .124, .098)], ROBE2)
P.trunk([(1.6, .134, .106), (2.4, .132, .106), (3.3, .154, .120), (4.2, .166, .114), (4.8, .124, .084), (5.05, .062, .058)], lambda f, m, n: ROBE if abs(n[0]) < .75 else CLOTH)
P.neck(SKIN)
P.flap([(4.7, .058, .100), (3.4, .062, .130), (2.1, .044, .116)], ROBE, tip=0, thick=.008)
for s in (1, -1):                                                    # gold down the breast, meeting at the belt
    P.strap((4.7, .092 * s), (2.1, .040 * s), (.106, .130, .138, .136, .122), GOLD, .010)
P.gem(P.at(3.3, 0, .146), V(.034, .014, .022) * k, RIFT, P.torso, 4)
# the robe: open in front, long; the team's panels at the sides, white between
W = lambda r, c: GOLD if r == 3 else ((CLOTH if r else PALE) if c in (2, 3, 10, 11) else (ROBE if c % 2 else ROBE2))
g = P.skirt([(1.7, .138, .110), (.6, .182, .152), (-2.0, .232, .216), (-4.1, .272, .262), (-4.5, .280, .270)], W, DEEP, points=.040, most=.88, n=16, gap=2)
P.flap([(1.7, .054, .150), (.4, .060, .196), (-1.8, .070, .254), (-3.5, .078, .284), (-3.8, .080, .288)], ROBE, ROBE2, tip=.090, trim=GOLD, most=.88)
P.gem(P.at(-2.6, 0, .284), V(.060, .010, .024) * k, RIFT, sway, 4)
for s in (1, -1):
    crack(P.at(.2, .030 * s, .212), P.at(-1.5, .024 * s, .256), (.012 * s, 0, 0), .006 * k, sway, (0, .010, 0))
P.flap([(1.8, .098, .140), (.4, .120, .196), (-1.8, .142, .252), (-3.9, .158, .290), (-4.3, .162, .296)], CLOTH, DEEP, front=False, tip=.10, trim=GOLD, most=.88, n=5)      # behind: a panel like a cape
P.belt(1.85, .150, .122, GOLD, None, wide=.070)
P.belt(1.85, .156, .128, ROBE2, None, wide=.030)
P.gem(P.at(1.85, 0, .144), V(.042, .018, .032) * k, RIFT, P.torso, 4)

P.arms([CLOTH, CLOTH, CLOTH, PALE, ROBE], up=.062, mid=.074, elbow=.060, low=.058, to=.30)
for side in ("Left", "Right"):                                       # wide white cuffs, the team's inside
    el, wr = P.al[side][1:3]
    P.tube(P.limb(el, wr, [(.06, .052), (.50, .068), (.84, .090), (.92, .090), (.88, .054)]), [ROBE, ROBE, GOLD, DEEP], P.arm(side), 8)
P.pauldrons(ROBE, GOLD, r=.112, layers=2)
P.hands(SKIN)
for side, s in (("Left", 1), ("Right", -1)):
    sh, el, wr = P.al[side][:3]
    crack(el + (wr - el) * .42 + V(0, -.074 * k, 0), el + (wr - el) * .80 + V(0, -.092 * k, 0), (0, 0, .014), .006, P.arm(side), (0, .008, 0))

# the scarf, in two rolls
rows = []
for i, (z, rx, ry) in enumerate(((4.35, .176, .140), (4.72, .196, .168), (4.98, .160, .146), (5.12, .164, .152), (5.36, .128, .126), (5.1, .090, .090))):
    rows.append([p + V(0, 0, .34 * (p[1] - P.y(5))) for p in P.ring(z, rx, ry, 10, .5 * (i % 2))])
P.loft(rows, [CLOTH, PALE, DEEP, CLOTH, DEEP], lambda p: {"Spine": .8, "neck": .2}, rough=1.4)
P.gem(P.at(4.35, 0, .188), V(.026, .012, .022) * k, GOLD, "Spine", 6)

P.head(SKIN, BLUSH, jaw=1.0, cheek=.98, chin=.006, nose=1.15)
P.eyes("2fa7a0", HAIR, size=.90, angry=.006, brow_big=1.2)
P.mouth("b0654c")
P.cap(HAIR, z=1.640, out=1.04)
for r, m, t, w, c in (((-.030, -.122, 1.750), (.024, -.160, 1.712), (.084, -.146, 1.650), .030, HAIR), ((-.040, -.118, 1.750), (-.070, -.150, 1.705), (-.092, -.142, 1.650), .026, HAIR2),
                      ((.100, -.084, 1.700), (.118, -.108, 1.620), (.108, -.122, 1.545), .020, HAIR2), ((-.100, -.084, 1.700), (-.118, -.108, 1.620), (-.108, -.122, 1.545), .020, HAIR)):
    P.lock(r, m, t, w, c)
head_space = P.h                                                      # the hood drawn up to a ridge, highest behind the brow
P.h = lambda x, y=None, z=None: (lambda p: head_space(p + V(0, 0, .085 * step(1.66, 1.80, p[2]) * step(.17, 0, abs(p[0])))))(V(*x) if y is None else V(x, y, z))
P.hood(CLOTH, GOLD, "1e3f78", point=(0, .262, 1.640), size=.99)
P.h = head_space
P.done()

K = Stick("realm_riftweaver", "realm_riftweaver_stick")
GILT, GILT2 = "d99a34", "b87a28"
c = V(0, 0, .902)                                                    # the sun
for i in range(8):
    a = i * math.pi / 4 + math.pi / 8
    d, t = V(math.sin(a), 0, math.cos(a)), V(math.cos(a), 0, -math.sin(a))
    r = .060 if i % 2 else .050
    K.add([c + d * .022 - t * .010, c + d * .022 + t * .010, c + d * .022 + V(0, .009, 0), c + d * .022 - V(0, .009, 0), c + d * r], [(0, 3, 4), (3, 1, 4), (1, 2, 4), (2, 0, 4), (0, 2, 1, 3)], GOLD, NONE)
K.gem(c, (.021, .030, .030), "f4c659", NONE, 8, (0, 1, 0), (1, 0, 0))
K.shaft([(.872, .017), (.845, .021), (.825, .015), (.690, .015)], [GOLD, GILT, GILT2])
K.shaft([(.705, .0175), (.690, .0175)], GOLD)
K.shaft([(.690, .0160), (.260, .0165)], TEAM)
K.shaft([(.275, .0190), (.245, .0200)], GOLD)
K.shaft([(.245, .0170), (.160, .021, .0165, .002), (.100, .027, .0155, .008), (.060, .024, .0130, .018)], [GILT2, GILT, GILT2])
for i in range(8):                                                   # the runes
    z, s = .650 - i * .050, 1 if i % 2 else -1
    for y in (-.0185, .0185):
        K.add([V(-.007 * s, y, z + .014), V(.007 * s, y, z + .004), V(-.002 * s, y, z - .014), V(0, y * .7, z), V(-.001, y * 1.12, z)], [(0, 1, 4), (1, 2, 4), (2, 0, 4), (0, 1, 3), (1, 2, 3), (2, 0, 3)], RIFT2 if i % 2 else GOLD, NONE, rough=0)
slab = [(.004, .046, .112, .0140), (.050, .024, .092, .0120), (.110, .004, .068, .0100), (.150, .000, .052, .0070)]
K.blade(slab, GILT)
K.tape([(.034, .0317, .0990, .0128), (.112, .0038, .0672, .0099)], TEAM)
for x, z in ((.052, .060), (.074, .050), (.095, .042)):
    for y in (-.0142, .0142):
        K.gem((x, y, z), (.013, .003, .006), GOLD, NONE, 4)
K.done()
