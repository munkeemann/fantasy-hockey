"""The Realm's Paladin, low poly (#503): an older, short-bearded knight in white steel trimmed with gold, his visor up; the team's
tabard before and behind with a gold sun. And his warhammer stick: white and gold, a sun on the hammer's head above the blade.
How: lowpoly_people.py.

    blender -b --factory-startup --python tools/skaters/make_realm_paladin_lowpoly.py
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lowpoly_plate import *

P = Person("realm_paladin", "paladin_knight")
PLATE, PLATE2, DULL, BEARD, BEARD2 = "ecebe6", "cfcfcc", "8d8c8a", "4b3324", "62452f"

P.legs(PLATE2, thigh=.118, knee=.084, calf=.078)
P.boots(PLATE2, sole=DULL, top=.55, r=.080, strap=None, toe=PLATE, foot=1.12)
greaves(P, PLATE, GOLD, r=.088, knee=.094)
P.trunk([(.1, .150, .120), (1, .180, .142), (2, .158, .124)], PLATE2)
P.trunk([(1.75, .168, .134), (2.4, .186, .150), (3.3, .216, .166), (4.1, .222, .154), (4.7, .168, .120), (5.0, .100, .090)], [PLATE2, PLATE, PLATE, PLATE, PLATE2], 12)
P.trunk([(4.65, .122, .108), (5.0, .108, .098), (5.25, .114, .104)], [PLATE, GOLD], 9)
P.neck(BEARD, .060)
P.arms([CLOTH, DEEP], up=.074, mid=.086, elbow=.066, low=.060, to=.5)
P.bracers(PLATE, GOLD, r=.086, a=.10, b=.90)
elbows(P, PLATE2, .072)
P.pauldrons(PLATE, GOLD, r=.158, layers=3)
P.hands(PLATE2, size=1.02)
tassets(P, [(1.6, .186, .148), (.9, .214, .176), (-.2, .238, .202), (-1.0, .247, .211), (-1.5, .252, .216)], PLATE, GOLD, a0=-60, a1=60)
for f in (True, False):
    tabard(P, [(4.6, .096, .138), (4.1, .100, .168), (3.3, .100, .176), (2.5, .096, .164), (1.8, .090, .150)], front=f, tip=0)
    tabard(P, [(1.7, .088, .156), (.6, .094, .200), (-1.2, .100, .232), (-3.3, .104, .240), (-3.8, .102, .240)], front=f, tip=.07)
P.belt(1.75, .180, .148, PLATE, None, wide=.070)
P.belt(1.95, .180, .148, GOLD, None, wide=.018)
P.belt(1.50, .182, .152, GOLD, None, wide=.018)
sun(P, P.at(3.35, 0, .194), .092, P.torso)
for s in (1, -1):                                                   # the tabard's studs
    P.gem(P.at(4.55, .100 * s, .150), (.024 * P.k, .014 * P.k, .024 * P.k), GOLD, "Spine", 6)

P.head("dba27c", "c4835f", jaw=1.10, brow=.98, nose=1.35, nose_wide=1.15)
P.eyes("4f6b4a", "3a261a", size=.86, angry=.014, brow_big=1.5)
P.mouth(z=1.510, wide=.8, col="8a4a3c")
P.beard(BEARD, BEARD2, long=.050, wide=1.0)
# the helmet: open in front, a gold edge round the face, a ridge, the visor up
g = shell(P, [(1.452, .150, .150, 58), (1.52, .142, .152, 46), (1.60, .142, .158, 42), (1.672, .140, .160, 42)], 42, PLATE, DULL)
P.hat([(0, -.03, 1.664, .142, .162), (0, -.03, 1.725, .132, .150), (0, -.03, 1.780, .098, .114), (0, -.03, 1.812, .040, .056)], [PLATE, PLATE, PLATE2], n=10)
for c in (0, -1):
    P.tube([tuple(r[c]) + (.010 * P.hs,) for r in g], GOLD, "Head", 4)
bar(P, [(-.104, -.148, 1.672), (-.060, -.184, 1.672), (0, -.198, 1.668), (.060, -.184, 1.672), (.104, -.148, 1.672)], .011, GOLD)
bar(P, [(0, -.150, 1.770), (0, -.110, 1.800), (0, -.03, 1.826), (0, .065, 1.795), (0, .128, 1.725), (0, .140, 1.62)], .012, GOLD, r2=.010)
half = [((.150, -.045, 1.668), (.150, -.050, 1.712)), ((.120, -.150, 1.708), (.112, -.128, 1.768)), ((.062, -.212, 1.740), (.056, -.176, 1.812)), ((0, -.246, 1.752), (0, -.200, 1.846))]
top = [[P.h(*(p[i] if s > 0 else (-p[i][0],) + p[i][1:])) for s, p in [(1, q) for q in half] + [(-1, q) for q in reversed(half[:-1])]] for i in (1, 0)]
P.cloth(top, lambda r, c: V(0, .012, -.010) * P.hs, PLATE2, DULL, "Head")
P.tube([tuple(p) + (.008 * P.hs,) for p in top[1]], GOLD, "Head", 4)
for s in (1, -1):
    bar(P, [(.012 * s, -.232, 1.800), (.052 * s, -.208, 1.782), (.092 * s, -.166, 1.756)], .007, "2a2627")            # its slits
    P.gem(P.h(.150 * s, -.045, 1.690), (.022 * P.hs, .022 * P.hs, .012 * P.hs), GOLD, "Head", 6)
P.done()

K = Stick("realm_paladin", "realm_paladin_stick")
WHITE_, SILVER = "f1efe8", "c4c6c8"
K.shaft([(.954, .010), (.945, .0165), (.900, .0165), (.895, .0135), (.30, .0135), (.25, .015), (.13, .016, .012), (.10, .014, .008, .004)], [GOLD, GOLD, GOLD, WHITE_, WHITE_, WHITE_, WHITE_])
K.wrap(.700, .892, .0165, TEAM)
for z, r in ((.895, .0205), (.694, .0200), (.385, .0185), (.262, .0200)):
    K.wrap(z - .008, z + .008, r, GOLD)
K.leaf((0, .690), (0, .615), .015, GOLD, .017)
K.wrap(.300, .336, .0195, TEAM)                                      # a ribbon knotted round it
for a, b, c in (((-.012, .322), (-.080, .345), (-.160, .392)), ((-.012, .312), (-.070, .300), (-.120, .236))):
    pts = [V(a[0], 0, a[1]), V(b[0], .006, b[1])]
    n = unit(V(b[1] - a[1], 0, a[0] - b[0])) * .012
    K.loft([[pts[0] - n * .6 + V(0, .003, 0), pts[0] + n * .6 + V(0, .003, 0), pts[0] + n * .6 - V(0, .003, 0), pts[0] - n * .6 - V(0, .003, 0)],
            [pts[1] - n + V(0, .003, 0), pts[1] + n + V(0, .003, 0), pts[1] + n - V(0, .003, 0), pts[1] - n - V(0, .003, 0)],
            [V(c[0], 0, c[1]) + n * f + V(0, d, 0) for f, d in ((-.2, .002), (.2, .002), (.2, -.002), (-.2, -.002))]], TEAM, NONE)
box = lambda x, hy, hz: [V(x, -hy, .200 - hz), V(x, hy, .200 - hz), V(x, hy, .200 + hz), V(x, -hy, .200 + hz)]
K.loft([box(-.030, .026, .034), box(.034, .026, .034)], SILVER, NONE)
for s, e in ((-1, -.030), (1, .034)):                               # the hammer's two faces, gold behind them
    K.loft([box(e, .021, .026), box(e + .014 * s, .021, .026)], GOLD, NONE)
    K.loft([box(e + .013 * s, .028, .036), box(e + .022 * s, .034, .043), box(e + .036 * s, .034, .043), box(e + .042 * s, .028, .037)], WHITE_, NONE)
for s in (1, -1):
    K.gem((.002, -.026 * s, .200), (.016, .008, .016), GOLD, NONE, 8)
    for i in range(8):
        a = math.pi * (i + .5) / 4
        d, q = V(math.cos(a), 0, math.sin(a)), V(-math.sin(a), 0, math.cos(a)) * .004
        b = V(.002, -.0265 * s, .200) + d * .015
        K.add([b - q, b + q, b + V(0, -.004 * s, 0), b + V(0, .003 * s, 0), b + d * .011], [(0, 2, 4), (2, 1, 4), (1, 3, 4), (3, 0, 4), (0, 3, 1, 2)], GOLD, NONE)
slab = [(-.014, .066, .160, .0085), (.026, .032, .124, .0085), (.080, .006, .090, .0075), (.130, .000, .076, .0070), (.146, .008, .066, .0060)]
K.blade(slab, GOLD)
K.blade([(x, lo + .010, hi - .010, t + .0022) for x, lo, hi, t in slab[:-1]] + [(.138, .012, .062, .0085)], WHITE_)
K.done()
