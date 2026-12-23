"""The Realm Sorceress, low poly (#503): a gnome, big head, long pink-tipped ears, white braids, a pointed blue hood, a buttoned
robe-coat with gold stars and gears at the belt, big brown gloves and boots; and her orb staff with its ice blade.
How: lowpoly_people.py.

    blender -b --factory-startup --python tools/skaters/make_realm_sorcerer_lowpoly.py
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lowpoly_people import *

P = Person("realm_sorcerer", "gnome_sorceress", head=.93, size=1.25)
k, hs = P.k, P.hs
FAIR, ROSY, PINK, HAIR, HAIR2 = "f6c9aa", "ee9f8a", "ea8078", "f0eae8", "d3cbcb"
GLOVE, GLOVE2, HOSE, FOLD = "8a5430", "a56a3e", "43312c", "2b67b8"

P.legs(HOSE, thigh=.092, knee=.078, calf=.076, low=.6)
P.boots(LEATHER, top=.36, r=.090, cuff=("fold", GLOVE2), foot=1.12)
P.trunk([(.1, .150, .120), (1, .170, .135), (2, .145, .118), (3, .150, .120), (4, .168, .118), (4.7, .125, .090), (5.05, .062, .060)], CLOTH)
P.skirt([(1.7, .152, .124), (.2, .215, .180), (-2.45, .305, .260), (-3.0, .322, .276)], lambda r, c: PALE if r == 2 else (CLOTH if c % 2 else FOLD), points=.006, most=.88)
P.mantle(.262, .185, .165, points=.012, low=3.5, top=5.1, col=lambda r, c: (CLOTH if c % 2 else FOLD) if r == 0 else PALE)
P.flap([(1.55, .012, .134), (.2, .014, .194), (-2.8, .020, .286)], PALE, tip=0, thick=.010, most=.88)          # the coat's edge
for lv, out in ((2.0, .126), (2.75, .126)):                         # its buttons, in pairs on a cord
    P.strap((lv, -.040), (lv, .040), out + .006, GOLD, .008)
    for x in (.046, -.046):
        P.gem(P.at(lv, x, out + .006), (.020 * k, .016 * k, .020 * k), GOLD, P.torso, 6)
P.belt(1.55, .170, .142, LEATHER, GOLD, wide=.05, big=.8)


def wheel(lv, x, front, r, teeth, inner, hole=None):
    """A star, or a gear with its hole, hung from the belt by a cord."""
    c, w = P.at(lv, x, front), P.hang(1.7, -3.0, .88)
    top = P.at(1.5, x * .88, .118 * math.sqrt(max(.2, 1 - (x / .17) ** 2)) + .012)
    P.tube([tuple(top) + (.007 * k,), tuple(c) + (.007 * k,)], TAN, w, 4)
    u, q = unit(V(1, x * 2.0, 0)), []
    out = unit(np.cross(u, V(0, 0, 1)))
    out = out if out[1] < 0 else -out
    turns = 2 * teeth if inner < .6 else 4 * teeth
    for i in range(turns):
        a = math.pi / 2 + 2 * math.pi * i / turns
        rr = r * k * ((1 if i % 2 == 0 else inner) if inner < .6 else (1 if i % 4 < 2 else inner))
        q.append(c + u * rr * math.cos(a) + V(0, 0, 1) * rr * math.sin(a))
    t = out * .010 * k
    P.add([p + t for p in q] + [p - t for p in q] + [c + t * 2.4], [(i, (i + 1) % turns, 2 * turns) for i in range(turns)] +
          [(i, (i + 1) % turns, turns + (i + 1) % turns, turns + i) for i in range(turns)] + [tuple(range(turns, 2 * turns))], GOLD, w, rough=.6)
    if hole:
        P.gem(c + t * 2, (.012 * k, r * .42 * k, r * .42 * k), hole, w, 6, out, (0, 0, 1))


wheel(-.35, -.185, .180, .058, 5, .45)
wheel(.45, -.110, .195, .040, 5, .45)
wheel(-.30, .180, .185, .058, 6, .74, DARK)
wheel(.45, .100, .198, .042, 6, .74, DARK)

P.arms(CLOTH, up=.066, mid=.074, elbow=.066, low=.064, to=.70)
for side in ("Left", "Right"):                                      # gauntlets, wide at the elbow's end
    el, wr = P.al[side][1:3]
    P.tube(P.limb(el, wr, [(.30, .070), (.32, .096), (.46, .098), (.80, .076), (1.02, .062)]), [GLOVE2, GLOVE2, GLOVE, GLOVE], P.arm(side), 8)
P.hands(GLOVE, size=1.12)

P.neck(FAIR, .050)
P.head(FAIR, ROSY, jaw=.96, cheek=1.02, nose=.85, nose_col=ROSY)
P.eyes("7f98a3", "b9adb0", size=1.26, angry=-.006)
P.mouth(smile=.004, z=1.510)
for s in (1, -1):                                                    # her ears: broad, long, pink inside and at the tip
    rows = [((.104, -.010, 1.590), ((-.010, .052), (.030, .008), (0, -.054), (-.026, 0))), ((.180, .004, 1.622), ((-.002, .056), (.020, .004), (.002, -.052), (.004, 0))),
            ((.258, .022, 1.658), ((0, .026), (.012, .002), (.002, -.028), (0, 0))), ((.330, .044, 1.692), ((0, .002), (.002, 0), (0, -.002), (-.002, 0)))]
    P.loft([[P.h((x + (.014 if j == 3 and i == 0 else 0)) * s, y + dy, z + dz) for j, (dy, dz) in enumerate(q)] for i, ((x, y, z), q) in enumerate(rows)],
           lambda f, m, n: PINK if f % 4 > 1 or f > 7 else FAIR, "Head", rough=.5)
P.cap(HAIR, z=1.64, out=1.02, tall=.2)
for a in (((.015, -.122, 1.722), (-.045, -.152, 1.700), (-.098, -.146, 1.640), .036, HAIR), ((.030, -.120, 1.720), (.066, -.150, 1.698), (.104, -.140, 1.645), .034, HAIR2),
          ((-.090, -.110, 1.700), (-.116, -.126, 1.630), (-.114, -.130, 1.540), .022, HAIR2), ((.090, -.110, 1.700), (.116, -.126, 1.630), (.114, -.130, 1.540), .022, HAIR)):
    P.lock(*a)
for s in (1, -1):
    for i, (y, z, r) in enumerate(((-.134, 1.530, .026), (-.146, 1.500, .030), (-.153, 1.468, .031), (-.156, 1.436, .031), (-.156, 1.404, .029), (-.154, 1.374, .026))):
        P.gem(P.h((.119 + (.007 if i % 2 else -.007)) * s, y, z), (r * 1.25 * hs, r * .85 * hs, r * .80 * hs), HAIR2 if i % 2 else HAIR,
              (lambda p: {"Head": .5, "Spine": .5}) if i < 2 else "Spine", 6, (.9 if i % 2 else -.9, 0, 1))
    P.tube([tuple(P.h(.119 * s, -.153, z)) + (.021 * hs,) for z in (1.356, 1.340)], LEATHER, "Spine", 6)
    P.gem(P.h(.119 * s, -.153, 1.314), (.040 * hs, .022 * hs, .024 * hs), HAIR, "Spine", 5)
P.hood(CLOTH, PALE, point=(0, .200, 1.650), size=.92)
P.loft([[P.h(q) for q in ring(c, u, v, rx, ry, 7, .5)] for c, u, v, rx, ry in (                                   # its peak
    ((0, .010, 1.738), (1, 0, 0), (0, 1, 0), .112, .118), ((.004, .030, 1.800), (1, 0, -.1), (0, 1, -.2), .062, .066), ((.026, .062, 1.838), (1, 0, -.5), (0, 1, -.5), .034, .036),
    ((.066, .096, 1.862), (1, 0, -.9), (0, 1, -.6), .006, .006))], [CLOTH, FOLD, CLOTH], "Head")
P.done()

K = Stick("realm_sorcerer", "realm_sorcerer_stick")
WOOD, WOOD2, WIRE, ORB, ICE, ICE2 = "cdb7a0", "ae9682", "d9a034", "b9e4e4", "a9e0e2", "d3f1f0"
K.shaft([(.800, .013, .013, .004), (.72, .0155, .014, -.006), (.62, .0165, .015, .002), (.50, .0150, .014, .005), (.38, .0155, .015, -.003), (.20, .0165, .015, 0)], [WOOD, WOOD2, WOOD, WOOD, WOOD2])
for s in (1, -1):                                                    # two roots twist up it and hold the orb
    K.tube([(.004 * s, -.012 * s, .600, .006), (.020 * s, 0, .680, .008), (.004 * s, .014 * s, .745, .009), (-.026 * s, .006, .800, .009), (-.052 * s, 0, .838, .005)], WOOD2 if s > 0 else WOOD, NONE, 5)
c = V(0, 0, .874)
rows = [[c + V(math.cos(a) * math.cos(t), math.sin(a) * math.cos(t), math.sin(t)) * .072 for a in ((i + .5 * (j % 2)) * math.pi / 4 for i in range(8))] for j, t in enumerate((-1.25, -.7, 0, .7, 1.25))]
K.loft(rows, [ORB, "9ed6d8", ORB, "dcf4f3"], NONE)
for turn in (.5, 1.57, 2.64):                                         # the wire: three hoops round it from below
    u = V(math.cos(turn), math.sin(turn), 0)
    K.tube([tuple(c + u * .084 * math.cos(a) + V(0, 0, .080 * math.sin(a))) + (.0055,) for a in np.linspace(-math.pi - .55, .55, 11)], WIRE, NONE, 4, .5, (-u[1], u[0], 0))
K.tube([(.080 * math.cos(a), .080 * math.sin(a), .868 + .018 * math.sin(2 * a), .0060) for a in np.linspace(0, 2 * math.pi, 13)], WIRE, NONE, 4, .5, (0, 0, 1))
K.gem((0, 0, .790), (.020, .024, .024), WIRE, NONE, 6)
for z in (.375, .332, .289, .246):
    K.wrap(z - .013, z + .013, .0205, TEAM)
for z in (.402, .222):
    K.wrap(z - .007, z + .007, .0225, WIRE)
K.blade([(-.026, .092, .215, .0160), (.018, .046, .190, .0165), (.062, .014, .122, .0150)], WIRE)
K.tape([(-.008, .098, .176, .0205), (.040, .046, .128, .0195)], TEAM)
K.blade([(.052, .010, .108, .0115), (.090, .001, .094, .0110), (.135, .000, .083, .0095), (.166, .013, .070, .0060)], [ICE, ICE2, ICE])
K.done()
