"""The Greenskins' Riftweaver, low poly (#503): a goblin deep in a ragged brown hood with his ears out through it, eyes that glow violet,
rift cracks of the same light in his cloak; the robe and the cloak's torn hem are the team's. His stick: a horned skull on black
wood with violet runes, plates on the heel. How: lowpoly_people.py.

    blender -b --factory-startup --python tools/skaters/make_greenskins_riftweaver_lowpoly.py
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lowpoly_people import *

P = Person("greenskins_riftweaver", "greenskins_riftweaver")
HIDE, HIDE2, HIDE3, BRASS, RIFT, RIFT2, GLOOM = "6e4527", "7f5431", "553420", "b08a4a", "a94dff", "ecd6ff", "3f2160"
k = P.k
kept = []                                                            # (the cloths' grids, to lay the cracks on)
P.cloth = lambda grid, thick, out, lining, w, **more: (kept.append((grid, w)), Low.cloth(P, grid, thick, out, lining, w, **more))


def crack(which, r, c, a, b, bend=.25, wide=.007):
    """A crack of rift light on a kept cloth's cell: from a to b, each (across, down) in it."""
    G, w = kept[which]
    q = [V(*G[r + i][(c + j) % len(G[0])]) for i in (0, 1) for j in (0, 1)]
    at = lambda u, v: (q[0] * (1 - u) + q[1] * u) * (1 - v) + (q[2] * (1 - u) + q[3] * u) * v
    a, b, m = at(*a), at(*b), at((a[0] + b[0]) / 2 + bend, (a[1] + b[1]) / 2)
    n = unit(np.cross(q[1] - q[0], q[2] - q[0])) * .009 * k
    t = unit(np.cross(b - a, n)) * wide * k
    pts = [a, m - t, m + t, b]
    P.add([p + n for p in pts] + [p - n for p in pts], [(0, 1, 2), (1, 3, 2), (4, 6, 5), (5, 6, 7), (0, 1, 5, 4), (1, 3, 7, 5), (3, 2, 6, 7), (2, 0, 4, 6)], RIFT, w, rough=.3)


def sway(p):
    """The long robe goes with the thighs all the way from the middle of them down, each half with its own, or they come through it."""
    t, l = step(P.z(1.0), P.z(-.7), p[2]) * .97, step(-.06 * k, .06 * k, p[0])
    return mix(P.torso(p), {"LeftUpLeg": l, "RightUpLeg": 1 - l}, t)


P.hang = lambda *a: sway
P.legs("54452f", thigh=.092, knee=.070, calf=.068)
P.boots(HIDE, top=.55, r=.080, cuff=("fold", TAN))
P.trunk([(.1, .118, .098), (1, .146, .114), (2, .126, .102)], HIDE3)
P.trunk([(1.6, .138, .110), (2.4, .136, .110), (3.3, .158, .126), (4.2, .168, .118), (4.8, .128, .086), (5.05, .062, .058)], [CLOTH, CLOTH, PALE, CLOTH, CLOTH])
P.neck(GREEN3, .052)
P.strap((4.8, -.110), (2.0, .100), (.100, .134, .142, .138, .114), HIDE3, .022)
g = P.skirt([(1.7, .144, .114), (.5, .186, .156), (-1.6, .228, .208), (-3.3, .260, .246)], lambda r, c: (CLOTH if (c // 2) % 2 else PALE) if r < 2 else (CLOTH if c % 2 else DEEP), DEEP, points=.075, most=.86, n=16, gap=2)
P.flap([(1.6, .056, .154), (.3, .062, .196), (-1.6, .068, .246), (-2.5, .064, .264), (-2.9, .060, .270)], PALE, DEEP, tip=.10, most=.86, trim=BRASS)
P.belt(1.75, .158, .130, HIDE, None, wide=.085)
P.belt(1.75, .164, .136, HIDE3, None, wide=.030)
P.gem(P.at(1.75, 0, .146), V(.050, .018, .046) * k, BRASS, P.torso, 8)
P.gem(P.at(1.75, 0, .164), V(.022, .010, .018) * k, RIFT, P.torso, 4)
P.pouch(1.1, .150, .100)
P.arms([CLOTH, CLOTH, CLOTH, GREEN, GREEN], up=.056, mid=.062, elbow=.050, low=.050, to=.98)
for side in ("Left", "Right"):                                       # torn short sleeves
    sh, el = P.al[side][:2]
    P.tube(P.limb(sh, el, [(-.20, .060), (.20, .080), (.72, .088), (.66, .060)]), [CLOTH, PALE, DEEP], P.arm(side), 7)
P.bracers(HIDE, BRASS, r=.066, a=.30, b=.95)
P.hands(GREEN, size=1.04)
P.pauldrons(HIDE2, BRASS, r=.108, layers=2)

BACK = len(kept)
P.cape(bottom=-4.0, wide=.360, start=.170, off=.150, ragged=.105, C=11, col=lambda r, c: (CLOTH if c % 2 else PALE) if r == 4 else (HIDE if c % 2 else HIDE2))
P.mantle(.230, .185, .190, points=.055, top=5.2, low=3.7, C=12, col=lambda r, c: HIDE2 if (r + c) % 2 else HIDE)
for r, c, a, b, bend in ((2, 2, (.2, .1), (.9, .9), .3), (3, 7, (.8, .0), (.2, .9), -.3), (3, 3, (.3, .2), (.8, .9), .3), (1, 6, (.7, .1), (.3, .9), -.25)):
    crack(BACK, r, c, a, b, bend, .010)
for r, c, a, b, bend in ((1, 1, (.3, .1), (.8, .8), .3), (1, 12, (.7, .2), (.2, .9), -.3), (2, 0, (.3, .1), (.7, .8), .3)):
    crack(0, r, c, a, b, bend)

P.head(GREEN, GREEN2, jaw=.84, cheek=1.02, brow=1.0, chin=.026, nose=2.2, nose_col=GREEN2, nose_drop=.020, nose_wide=1.2)
P.eyes(RIFT2, "2f3f1c", size=1.12, angry=.014, white=RIFT, lash=GLOOM, brow_big=1.3)
P.patch([(-.044, 1.512), (0, 1.518), (.050, 1.510), (.030, 1.502), (-.026, 1.503)], .0045, "2c1a24")
for x in (-.024, .026):
    P.patch([(x - .007, 1.504), (x + .007, 1.504), (x, 1.520)], .0085, BONE)
P.ears("goblin", GREEN, "b98a72", size=1.15)
P.hood(HIDE, "7440b8", GLOOM, point=(0, .270, 1.700), size=1.06, low=.012)
P.tube([tuple(P.h(p)) + (r * P.hs,) for p, r in (((0, .190, 1.690), .066), ((.004, .285, 1.672), .046), ((.012, .345, 1.600), .034), ((.026, .352, 1.510), .024), ((.036, .330, 1.440), .006))], [HIDE, HIDE2, HIDE, HIDE3], "Head", 6)      # its long tail
for x0, z0, x1, z1, dz, y in ((-.155, 1.690, -.095, 1.745, .050, -.168), (-.070, 1.762, -.012, 1.786, .040, -.196), (.040, 1.776, .110, 1.738, .056, -.182)):       # its edge torn: rags over the brow
    m = V((x0 + x1) / 2, y - .010, (z0 + z1) / 2 - dz)
    q = [V(x0, y + .012, z0), V(x1, y + .012, z1), m]
    P.add([P.h(p + V(0, d, 0)) for d in (-.006, .010) for p in q], [(0, 1, 2), (3, 5, 4), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)], HIDE2, "Head")
P.done()

K = Stick("greenskins_riftweaver", "greenskins_riftweaver_stick")
K.end(.062)
WOOD, WOOD2 = "352b33", "463a42"
K.shaft([(.880, .015), (.780, .0165, .0155, .002), (.690, .0150, .0150, -.003), (.560, .0170, .0160, .004), (.430, .0160, .0160, -.003), (.300, .0180, .0165, .002), (.190, .021, .0165, -.002),
         (.105, .027, .0155, .006), (.060, .024, .0130, .018)], [WOOD, WOOD2, WOOD, WOOD2, WOOD, WOOD2, WOOD, WOOD2])
K.wrap(.700, .800, .0190, TEAM, 0)                                   # the grip
for x, z, t in ((.016, .640, .036), (-.016, .485, -.034), (.016, .360, .034)):        # thorns
    K.leaf((x * .6, z), (t, z + .030), .010, WOOD2, .008)
# the skull, looking along the blade
S = lambda y, z, w, h, x=0: [V(x + a * w, y, z + b * h) for a, b in ((-1, -.5), (-.6, -1), (.6, -1), (1, -.5), (1, .5), (.55, 1), (-.55, 1), (-1, .5))]
K.loft([[V(p[1], p[0], p[2]) for p in S(x, z, w, h)] for x, z, w, h in ((-.034, .912, .018, .020), (-.018, .914, .031, .035), (.010, .912, .033, .036), (.026, .902, .026, .027), (.044, .888, .017, .017), (.054, .884, .011, .010))], BONE, NONE)
for s in (1, -1):
    K.gem((.022, .027 * s, .908), (.011, .008, .010), GLOOM, NONE, 6)
    K.gem((.023, .033 * s, .908), (.005, .004, .005), RIFT, NONE, 4)
    K.tube([(-.004, .024 * s, .932, .010), (-.026, .050 * s, .942, .008), (-.002, .062 * s, .972, .001)], ["5a4a40", HIDE3], NONE, 5)
K.shaft([(.884, .021), (.858, .021)], HIDE2)
for i in range(6):                                                   # the runes, violet
    z, s = .625 - i * .056, 1 if i % 2 else -1
    for y in (-.0190, .0190):
        K.add([V(-.008 * s, y, z + .018), V(.009 * s, y, z + .004), V(-.003 * s, y, z - .018), V(0, y * .6, z), V(-.001, y * 1.12, z)], [(0, 1, 4), (1, 2, 4), (2, 0, 4), (0, 1, 3), (1, 2, 3), (2, 0, 3)], RIFT, NONE, rough=0)
K.shaft([(.215, .0245, .0205, -.002), (.120, .0310, .0195, .004)], TEAM)      # plates
slab = [(.004, .046, .114, .0135), (.050, .024, .096, .0125), (.110, .004, .072, .0105), (.153, .000, .054, .0070)]
K.lay(slab, 34)      # (#512: flat on the ice)
K.blade(slab, WOOD)
K.tape([(.030, .0336, .1038, .0129), (.112, .0038, .0712, .0103)], TEAM, .003)
for x in (.050, .096):
    for y in (-.0168, .0168):
        K.gem((x, y, .080 if x < .07 else .058), (.006, .004, .006), BRASS, NONE, 4)
for y in (-.0165, .0165):
    K.add([V(.058, y, .064), V(.070, y, .026), V(.088, y, .052), V(.072, y, .042), V(.072, y * .6, .044)], [(0, 1, 3), (1, 2, 3), (0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], RIFT, NONE, rough=0)
K.done()
