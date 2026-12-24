"""The Greenskins' Cleric, low poly (#503): a grinning goblin temple monk, bald and wide of jaw, in layered high-collared robes of the
team's colour trimmed with gold, a broad belt with a round buckle, wrapped shins and sandals; his staff has paper prayer strips tied
on and a wrapped blade. How: lowpoly_people.py, lowpoly_goblins.py.

    blender -b --factory-startup --python tools/skaters/make_greenskins_cleric_lowpoly.py
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lowpoly_goblins import *

P = Person("greenskins_cleric", "greenskins_cleric", size=1.08, head=1.08)
SKIN_, SKIN2, FOLD, TROUSER, WRAP, WRAP2, SUN, OCHRE, OCHRE2 = "72a052", "8db35e", "4c7038", "5b4a3a", "e2d3b2", "bfae8a", "f7d26a", "d9a83f", "c08d2f"

sit_low(P)
P.legs(TROUSER, thigh=.098, knee=.084, calf=.080, low=.32)
for side in ("Left", "Right"):
    kn, an = P.J[side + "Leg"], P.J[side + "Foot"]
    P.tube(P.limb(kn, an, [(.24, .070), (.50, .069), (.76, .067), (1.02, .066)]), [WRAP, WRAP2, WRAP], P.leg(side), 7)
P.boots(SKIN_, sole=DARK, top=.94, r=.060, strap=LEATHER, buckle=None)
for side, s in (("Left", 1), ("Right", -1)):                        # the sandals' straps
    an, to = P.J[side + "Foot"], P.J[side + "ToeBase"]
    for y, hw, h in ((-.035, .066, .136), (-.120, .068, .092)):
        cx, k, hz = an[0] + (to[0] - an[0]) * min(1.2, -y / .101) + .004 * s * P.k, P.k, an[2] / .136
        h = ((h - .07) * hz + .07 * min(hz, P.k)) if h > .07 else h * min(hz, P.k)
        P.loft([[V(cx + x * hw * k, an[1] + (y + d) * k, z * h) for x, z in ((-1, .05), (-1, .60), (-.60, 1.08), (.60, 1.08), (1, .60), (1, .05))] for d in (.020, -.020)], LEATHER, P.leg(side))
body = [(1.0, .164, .132), (1.9, .156, .126), (3.0, .172, .134), (4.0, .188, .132), (4.7, .146, .106), (5.0, .100, .090)]
P.trunk(body, [CLOTH, CLOTH, "3a7ad0", CLOTH, CLOTH])
skirt = [(1.7, .160, .130), (.5, .234, .184), (-1.3, .288, .230), (-2.2, .306, .244), (-2.9, .318, .252)]
P.skirt(skirt, lambda r, c: (OCHRE if (c // 2) % 2 else OCHRE2) if r == 3 else (CLOTH if (c // 2) % 2 else "3a7ad0"), points=.012, most=.93)
P.flap([(1.6, .058, .152), (.5, .070, .202), (-1.3, .086, .250), (-2.9, .092, .274), (-3.3, .092, .276)], CLOTH, DEEP, tip=.075, most=.93)
P.flap([(1.6, .040, .166), (.5, .050, .216), (-1.3, .064, .264), (-2.8, .068, .288), (-3.2, .068, .290)], OCHRE, OCHRE2, tip=.055, most=.93, thick=.008)
P.gem(P.at(-2.2, 0, .294), (.040 * P.k, .010 * P.k, .026 * P.k), CLOTH, P.hang(1.5, -3.2, .93), 4)
# the robe's front: gold edges crossing to a V, his sun between them
for s in (1, -1):
    P.strap((4.95, .088 * s), (1.9, .030 * s), (.100, .138, .152, .150, .138), GOLD, .022)
patch(P, body, [(4.55, -.052), (4.55, .052), (2.1, .014), (2.1, -.014)], OCHRE, P.torso, .020)
P.gem(P.at(3.45, 0, .160), (.036 * P.k, .012 * P.k, .030 * P.k), CLOTH, P.torso, 8)
P.belt(1.85, .168, .138, LEATHER, None, wide=.105)
for lv in (1.55, 2.15):
    P.belt(lv, .172, .142, DARK, None, wide=.016)
c = P.at(1.85, 0, .150)
P.gem(c, (.014 * P.k, .058 * P.k, .058 * P.k), GOLD, P.torso, 10, (0, 1, 0), (0, 0, 1))
P.gem(c - V(0, .006, 0) * P.k, (.014 * P.k, .034 * P.k, .034 * P.k), DARK, P.torso, 8, (0, 1, 0), (0, 0, 1))
for x in (-.130, -.092, .092, .130):
    P.gem(P.at(1.85, x, front([(1, .172, .142), (3, .172, .142)], 1.85, x) + .002), (.011 * P.k,) * 3, GOLD, P.torso, 4)
P.neck(SKIN_, .050)
# the high collar, open at the throat, and the hood lying behind
g = []
for lv, r, back, fr in ((4.45, .128, 0, 0), (5.15, .134, .022, -.040), (5.80, .176, .055, -.085)):
    g.append([p + V(0, 0, (back * step(-.02, .10, p[1] - P.y(5)) + fr * step(.02, .11, P.y(5) - p[1])) * P.k) for p in P.ring(lv, r, r, 12, 0, .024 * (lv > 5))])
P.cloth(g, lambda r, c: unit(V(0, P.y(5), g[r][c][2]) - g[r][c]) * .013, lambda r, c: GOLD if r == 1 else CLOTH, DEEP, P.torso, wrap=True)
P.tube([tuple(P.at(lv, x, -y)) + (r * P.k, r * .8 * P.k) for x, lv, y, r in ((-.150, 4.75, .030, .026), (-.105, 4.40, .110, .042), (0, 3.95, .150, .056), (.105, 4.40, .110, .042), (.150, 4.75, .030, .026))], PALE, P.torso, 7, .5, (0, 0, 1))
P.arms([OCHRE, OCHRE, OCHRE2], up=.074, mid=.084, elbow=.078, low=.076, to=.40)
P.cuffs(OCHRE, CLOTH, r=.100, a=.60, b=.92)
for side in ("Left", "Right"):
    el, wr = P.al[side][1:3]
    P.tube(P.limb(el, wr, [(.55, .046), (1.0, .042)]), SKIN_, P.arm(side), 7)
    sh = P.al[side][0]
    P.tube(P.limb(sh, el, [(-.42, .066), (-.04, .090), (.26, .100), (.24, .078)]), [CLOTH, CLOTH, GOLD], P.arm(side), 8)       # the outer robe's shoulder
P.hands(SKIN_, size=1.22)

P.head(SKIN_, SKIN2, jaw=1.10, cheek=1.06, brow=.98, chin=.006, nose=0)
nose(P, [(.004, 1.630, .014), (.022, 1.598, .020), (.052, 1.576, .036), (.048, 1.554, .035), (.010, 1.543, .020)], SKIN_, "b58a58")
P.eyes("e3b524", None, size=1.04, angry=0, lash="26351c", dx=.004)
for s in (1, -1):
    X = lambda pts: [(x * s, z) for x, z in pts]
    P.patch(X([(.022, 1.624), (.026, 1.640), (.066, 1.668), (.106, 1.662), (.068, 1.648)]), .012, FOLD)                       # brows up at the ends: delighted
    P.patch(X([(.070, 1.560), (.094, 1.572), (.104, 1.556), (.092, 1.530), (.082, 1.538)]), .006, SKIN2)                       # cheeks pushed up
top = lambda x: 1.520 + 3.6 * x * x                                  # the grin, ear to ear, and a wall of teeth in it
P.patch([(x, top(x) + .003) for x in (-.086, -.050, 0, .050, .086)] + [(.062, 1.506), (.030, 1.488), (-.030, 1.488), (-.062, 1.506)], .0045, "3a1a18")
for x in (-.062, -.0375, -.0125, .0125, .0375, .062):
    f = abs(abs(x) - .0375) < .01                                    # (two of them fangs)
    P.patch([(x - .0112, top(x - .0112) - .001), (x + .0112, top(x + .0112) - .001), (x + (.003 if f else .0100), top(x) - (.027 if f else .017)), (x - (.003 if f else .0100), top(x) - (.027 if f else .017))], .0085, EYE)
ears(P, [(.108, .000, 1.590, .042, .044, .012), (.165, .010, 1.615, .046, .046, .020), (.220, .026, 1.645, .032, .026, .016), (.275, .045, 1.690, .004, .004, .002)], SKIN_, "a9774f")
earring(P, .160, -.002, 1.556, .019)
P.done()

K = Stick("greenskins_cleric", "greenskins_cleric_stick")
K.end(.075)
WOOD, WOOD2, PAPER, PAPER2, INKED = "7a6a4c", "61543c", "ead9b4", "d3bf94", "8a3f2c"
C = lambda z: float(np.interp(z, (.2, .5, .8, 1.06), (-.032, -.027, -.012, -.002)))
K.shaft([(z, r, r, C(z)) for z, r in ((1.066, .015), (1.050, .019), (1.010, .0165), (.90, .0155), (.72, .0155), (.56, .0165), (.40, .0165), (.28, .018), (.18, .022))], [WOOD2, WOOD, WOOD, WOOD2, WOOD, WOOD, WOOD2, WOOD])
wrap = lambda z0, z1, r, col: K.shaft([(z0, r, r, C(z0)), (z1, r, r, C(z1))], col)
for z in (.885, .930):
    wrap(z, z + .038, .0215, PAPER)
wrap(.968, 1.000, .0195, TEAM)
wrap(.460, .535, .0200, TEAM)
wrap(.385, .420, .0215, PAPER)
wrap(.262, .335, .0225, TEAM)


def strip(z, x1, z1, w, bend):
    """A paper strip blown back from the shaft, a swallowtail at its end, signs down the middle."""
    a, b = V(C(z) - .010, 0, z), V(x1, 0, z1)
    s = unit(np.cross(b - a, V(0, 1, 0))) * w
    q = [a + (b - a) * t + V(0, bend * math.sin(t * 5.5), 0) for t in (0, .35, .7, 1)]
    t = V(0, .003, 0)
    K.loft([[p - s * f - t, p + s * f - t, p + s * f + t, p - s * f + t] for p, f in zip(q, (.6, .9, 1, 1.1))], [PAPER, PAPER2, PAPER], NONE)
    d = unit(b - a) * .026
    for e in (1, -1):
        K.add([q[3] - t, q[3] + s * 1.1 * e - t, q[3] + s * 1.15 * e + d - t, q[3] + t, q[3] + s * 1.1 * e + t, q[3] + s * 1.15 * e + d + t], [(0, 1, 2), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)], PAPER, NONE)
    for i in (1, 2):
        for y in (1, -1):
            c = (q[i] + q[i + 1]) / 2 + V(0, .0045 * y, 0)
            K.gem(c, (.016, .003, .008), INKED, NONE, 4, b - a)


strip(.948, -.205, .902, .021, .008)
strip(.900, -.190, .800, .021, -.008)
strip(.402, -.155, .335, .019, .008)
slab = [(-.056, .130, .262, .0100), (-.030, .070, .250, .0110), (.004, .032, .200, .0105), (.045, .010, .152, .0100), (.095, .000, .122, .0090), (.138, .006, .104, .0080), (.160, .030, .086, .0065)]
K.shaft([(.200, .0215, .0165, -.032), (.075, .0230, .0110, -.030)], WOOD)
K.lay(slab, 33, long=.225, tall=.092, at=(-.030, .02))      # (#512: flat on the ice)
K.blade(slab, "5f7f68")
K.tape([(.040, .0125, .157, .0102), (.078, .0045, .132, .0095)], PAPER)
K.tape([(.082, .0035, .130, .0095), (.122, .0045, .110, .0085)], TEAM)
K.done()
