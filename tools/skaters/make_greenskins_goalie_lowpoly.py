"""The Greenskins' goalie, low poly (#503): the huge shaggy troll, bog green, a pale mane and beard, tusks, fur on forearms and
shins; a ragged team-coloured cloth over his shoulders, a sash and a loincloth over the furs. No stick, pads or gloves: the build
makes a goalie's. How: lowpoly_people.py.

    blender -b --factory-startup --python tools/skaters/make_greenskins_goalie_lowpoly.py
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lowpoly_plate import *

P = Person("greenskins_goalie", "mon_troll")
BOG, BOG2, BOG3, MANE, MANE2, HIDE, HIDE2 = "6f8a4a", "8aa35c", "566e3a", "e6e2cc", "cbc6a8", "c9b893", "a89570"


def fur(a, b, rows, w, n=8):
    """Shaggy tufts round a limb from a to b, in overlapping rows of (from, to, radius, colour), each tuft's point standing off."""
    d = unit(b - a)
    u = unit(np.cross(d, V(0, 1, 0)))
    v = np.cross(d, u)
    for i, (t0, t1, r, col) in enumerate(rows):
        for j in range(n):
            t = 2 * math.pi * (j + .5 * (i % 2)) / n
            o, q = u * math.cos(t) + v * math.sin(t), v * math.cos(t) - u * math.sin(t)
            c, e = a + (b - a) * t0, a + (b - a) * (t1 + (.05 if j % 2 else -.02))
            m = c + (e - c) * .45
            r_, wide = r * P.k, r * P.k * math.tan(math.pi / n) * 1.25
            P.add([c + o * r_ - q * wide, c + o * r_ + q * wide, m + o * (r_ + .030 * P.k), e + o * (r_ + .022 * P.k), c + o * r_ * .55, m + o * r_ - q * wide * .9, m + o * r_ + q * wide * .9],
                  [(0, 1, 2), (0, 2, 5), (1, 6, 2), (5, 2, 3), (2, 6, 3), (0, 5, 4), (1, 4, 6), (4, 5, 3), (4, 3, 6), (0, 4, 1)], col, w, rough=1.6)


P.legs(BOG, thigh=.146, knee=.108, calf=.098)
for side in ("Left", "Right"):
    kn, an = P.J[side + "Leg"], P.J[side + "Foot"]
    fur(kn, an, [(.62, .98, .094, MANE2), (.36, .72, .100, MANE), (.10, .46, .098, MANE2)], P.leg(side))
P.boots(BOG, sole=None, top=.6, r=.080, strap=None, toe=BOG2, foot=1.05)
for side, s in (("Left", 1), ("Right", -1)):                       # toes
    an, to = P.J[side + "Foot"], P.J[side + "ToeBase"]
    for i in range(3):
        c = V(to[0] + (.026 * i - .026) * 1.5 * P.k * .9 + .008 * s, an[1] - .205 * P.k, .030 * P.k)
        P.gem(c, (.030 * P.k, .034 * P.k, .021 * P.k), BOG2, P.leg(side), 6)
P.trunk([(.05, .160, .130), (1, .204, .164), (2, .216, .178), (3, .246, .190), (3.8, .280, .196), (4.5, .254, .168), (5.0, .160, .120)], [BOG, BOG, BOG, BOG2, BOG, BOG], 12)
P.flap([(4.2, .120, .186), (3.7, .150, .204), (3.0, .130, .204), (2.2, .100, .192)], BOG2, BOG2, tip=0, thick=.03)               # a paler chest and belly
P.neck(BOG3, .085)
P.arms(BOG, up=.104, mid=.116, elbow=.086, low=.086, to=.98)
for side in ("Left", "Right"):
    el, wr = P.al[side][1:3]
    fur(el, wr, [(.48, .86, .080, MANE2), (.26, .62, .088, MANE), (.02, .38, .088, MANE2)], P.arm(side))
P.hands(BOG, BOG2, size=1.28)
for side in ("Left", "Right"):                                      # shoulder fur, out from under the cloth
    sh, el = P.al[side][:2]
    fur(sh, el, [(.24, .62, .112, MANE2), (.02, .42, .106, MANE)], P.arm(side))
# the furs, the team's cloths over them, the belt
P.skirt([(1.7, .226, .188), (.7, .250, .212), (-.9, .268, .232)], lambda r, c: HIDE if c % 2 else HIDE2, DARK, points=.05, n=14, most=.8)
for f in (True, False):
    P.flap([(1.6, .124, .202), (.6, .140, .234), (-1.0, .136, .260), (-2.0, .096, .268)], CLOTH, DEEP, front=f, tip=.075, n=5, most=.8)
P.belt(1.75, .230, .194, LEATHER, BONE, wide=.080, big=1.5)
P.mantle(.345, .250, .260, points=.085, top=5.0, low=3.3, C=14)
g = P.strap
for f in (1, -1):                                                   # the sash, from the left shoulder to the right hip, before and behind
    P.strap((4.2, .150), (1.9, -.150), [f * x for x in (.192, .214, .214, .208, .188)] if f > 0 else [f * x - .02 for x in (.190, .210, .210, .204, .186)], PALE, .052)
P.gem(P.at(3.2, .046, .226), (.036 * P.k, .012 * P.k, .036 * P.k), BONE, P.torso, 6)

# ---------------------------------------------------------------- the head
P.head(BOG, BOG2, jaw=1.24, cheek=1.12, brow=1.02, chin=.034, nose=1.5, nose_col=BOG3, nose_drop=.004, nose_wide=1.8)
P.eyes("f0b428", MANE, size=.66, angry=.018, brow_big=2.2)
P.patch([(-.066, 1.516), (-.034, 1.524), (.034, 1.524), (.066, 1.516), (.036, 1.506), (-.036, 1.506)], .005, "33201a")
TUSK = "ecd08a"
for s in (1, -1):
    a = P.on_face(.050 * s, 1.500, -.004)
    P.cone(a, a + V(.030 * s, -.040, .088) * P.hs, .021 * P.hs, TUSK, "Head", 5, a + V(.022 * s, -.040, .034) * P.hs)
P.tusks(TUSK, x=.022, z=1.510, long=.032, r=.009)
P.ears("goblin", BOG, BOG3, size=.62)
for i, (x, z) in enumerate(((.108, 1.530), (.078, 1.494), (.040, 1.476), (0, 1.470))):       # the beard, under the tusks
    for s in ((1, -1) if x else (1,)):
        y = -.118 - .056 * (1 - x / .16)
        P.lock((x * s * 1.2, y, z + .010), (x * s * 1.12, y - .018, z - .045), (x * s * .80, y - .004, z - .105), .040, MANE2 if i % 2 else MANE)
P.cap(MANE, z=1.640, out=1.12, tall=1.1, nape=1.47)
for r, m, t, w, c in (((0, -.100, 1.755), (0, -.090, 1.795), (.010, .020, 1.812), .044, MANE2), ((.050, -.095, 1.750), (.090, -.080, 1.785), (.120, .010, 1.780), .038, MANE),
                      ((-.050, -.095, 1.750), (-.090, -.080, 1.785), (-.120, .010, 1.780), .038, MANE), ((0, .020, 1.775), (0, .100, 1.785), (0, .185, 1.690), .054, MANE),
                      ((.060, .040, 1.740), (.110, .110, 1.700), (.130, .160, 1.580), .050, MANE2), ((-.060, .040, 1.740), (-.110, .110, 1.700), (-.130, .160, 1.580), .050, MANE2),
                      ((0, .100, 1.690), (0, .180, 1.600), (0, .215, 1.440), .060, MANE2), ((.060, .100, 1.640), (.085, .165, 1.560), (.080, .200, 1.420), .046, MANE),
                      ((-.060, .100, 1.640), (-.085, .165, 1.560), (-.080, .200, 1.420), .046, MANE)):
    P.lock(r, m, t, w, c)
for s in (1, -1):
    for r, m, t, w, c in (((.112, -.070, 1.720), (.155, -.085, 1.640), (.170, -.095, 1.520), .038, MANE), ((.120, -.020, 1.690), (.175, -.010, 1.600), (.200, -.010, 1.470), .046, MANE2),
                          ((.105, .050, 1.660), (.160, .080, 1.560), (.185, .100, 1.440), .048, MANE)):
        P.lock(*[(p[0] * s, p[1], p[2]) for p in (r, m, t)], w, c)
P.done()
