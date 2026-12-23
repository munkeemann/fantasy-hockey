"""The Realm's goalie, low poly (#503): the big horned black knight, violet-black plate, his face a dark slot with two lit eyes; the
plates' edges, the tabard before and behind and the hip plates are the team's. No stick, pads or gloves: the build makes a goalie's.
How: lowpoly_people.py.

    blender -b --factory-startup --python tools/skaters/make_realm_goalie_lowpoly.py
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lowpoly_plate import *

P = Person("realm_goalie", "mon_dark_knight")
PLATE, PLATE2, HORN, HORN2, GLOW = "3a3244", "2b2533", "6d5a80", "a897b8", "c86cf0"

P.legs(PLATE2, thigh=.116, knee=.084, calf=.078)
P.boots(PLATE, sole="1d1922", top=.55, r=.080, strap=None, toe=PLATE2, foot=1.08)
greaves(P, PLATE, CLOTH, r=.086, knee=.092, kcol=CLOTH)
P.trunk([(.1, .144, .118), (1, .172, .136), (2, .150, .118)], PLATE2)
P.trunk([(1.75, .160, .128), (2.4, .178, .142), (3.3, .220, .168), (4.1, .228, .156), (4.75, .172, .120), (5.05, .100, .090)], [PLATE2, PLATE, PLATE, PLATE, PLATE2], 12)
P.trunk([(4.7, .130, .124), (5.1, .138, .150), (5.5, .150, .170)], [PLATE, CLOTH], 9)
P.neck(PLATE2, .064)
P.arms(PLATE2, up=.074, mid=.084, elbow=.066, low=.060, to=.98)
P.bracers(PLATE, CLOTH, r=.086, a=.08, b=.90)
elbows(P, CLOTH, .074)
P.pauldrons(PLATE, CLOTH, r=.164, layers=3)
P.hands(PLATE, size=1.0)
tassets(P, [(1.5, .184, .148), (.9, .206, .168), (-.1, .226, .190), (-1.2, .236, .202)], [CLOTH, PALE], PLATE, a0=-60, a1=64)
for f in (True, False):
    tabard(P, [(4.6, .104, .140), (4.1, .112, .170), (3.3, .110, .178), (2.5, .100, .158), (1.8, .094, .142)], edge=HORN, front=f, tip=0)
    tabard(P, [(1.7, .092, .150), (.6, .098, .194), (-1.2, .106, .226), (-3.0, .112, .236), (-3.5, .110, .236)], edge=HORN, front=f, tip=.09)
P.belt(1.75, .174, .144, PLATE2, HORN2, wide=.075, big=1.3)
# his mark: a horned skull's plain shape on the chest
c = P.at(3.35, 0, .190)
m = lambda pts, col, out=0: P.add([c + V(x, -.010 - out, z) * P.k for x, z in pts] + [c + V(x, .006, z) * P.k for x, z in pts],
                                  [tuple(range(len(pts))), tuple(reversed(range(len(pts), 2 * len(pts))))] + [(i, (i + 1) % len(pts), (i + 1) % len(pts) + len(pts), i + len(pts)) for i in range(len(pts))], col, P.torso)
m([(-.034, .020), (.034, .020), (.030, -.016), (.014, -.050), (-.014, -.050), (-.030, -.016)], HORN2)
for s in (1, -1):
    m([(.030 * s, .018), (.060 * s, .030), (.066 * s, .078), (.046 * s, .046), (.018 * s, .034)], HORN2)
    m([(.008 * s, -.008), (.024 * s, .002), (.022 * s, -.014)], PLATE2, .004)

# ---------------------------------------------------------------- the helm: closed, a keel down the front
H = [(1.440, .104, .128), (1.500, .124, .158), (1.600, .136, .172), (1.690, .134, .164), (1.750, .110, .134), (1.795, .060, .076)]
P.hat([(0, -.03, z, a, b) for z, a, b in H], [PLATE, PLATE, PLATE, PLATE2, PLATE2], n=8, turn=0)


def front(x, z, out):
    a, b = (float(np.interp(z, [r[0] for r in H], [r[i] for r in H])) for i in (1, 2))
    return P.h(x, -.03 - b + abs(x) / (a * .7071) * b * .2929 - out, z)


def plate(pts, out, col):
    n = len(pts)
    P.add([front(x, z, out) for x, z in pts] + [front(x, z, -.012) for x, z in pts], [tuple(range(n)), tuple(reversed(range(n, 2 * n)))] +
          [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)], col, "Head", rough=.4)


for s in (1, -1):
    q = lambda pts: [(x * s, z) for x, z in pts]
    plate(q([(0, 1.668), (.090, 1.656), (.090, 1.584), (.030, 1.572), (.030, 1.470), (0, 1.462)]), .006, CLOTH)       # the slot's frame
    plate(q([(0, 1.642), (.078, 1.636), (.078, 1.602), (.015, 1.592), (.015, 1.486), (0, 1.480)]), .009, "120e16")
    plate(q([(.024, 1.604), (.066, 1.626), (.068, 1.612), (.040, 1.603)]), .013, GLOW)
    horn(P, [(.100 * s, -.03, 1.690, .040), (.176 * s, -.035, 1.700, .037), (.232 * s, -.045, 1.752, .031), (.238 * s, -.050, 1.830, .024), (.206 * s, -.050, 1.900, .015), (.190 * s, -.050, 1.962, .003)],
         [HORN, "5c4b6e"], tip=HORN2)
    P.tube([tuple(P.h(.122 * s, -.031, 1.692)) + (.048 * P.hs,), tuple(P.h(.146 * s, -.032, 1.696)) + (.046 * P.hs,)], CLOTH, "Head", 6)
bar(P, [(0, -.200, 1.660), (0, -.172, 1.752), (0, -.090, 1.808), (0, -.03, 1.814), (0, .060, 1.790), (0, .120, 1.720), (0, .148, 1.600)], .013, CLOTH, r2=.012)
P.done()
