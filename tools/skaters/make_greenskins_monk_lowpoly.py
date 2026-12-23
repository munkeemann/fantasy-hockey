"""The Greenskins' Monk, low poly (#503): a grey-green orc ascetic, a topknot, great round prayer beads, a robe over one shoulder and
baggy trousers in the team's cloth, wrapped forearms and shins; and his bamboo stick. How: lowpoly_people.py.

    blender -b --factory-startup --python tools/skaters/make_greenskins_monk_lowpoly.py
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lowpoly_people import *

P = Person("greenskins_monk", "greenskins_monk", head=.86, size=1.12)
k, hs = P.k, P.hs
HIDE, HIDE2, HIDE3, HAIR, HAIR2 = "8a9c84", "a2b298", "6c7e68", "2e2825", "473d38"
WRAP, WRAP2, BEAD, BEAD2, FOLD = "5b4334", "46332a", "6e3f26", "57301d", "2b67b8"

P.legs(DEEP, thigh=.118, knee=.108, calf=.112, low=.26, n=8)
for side in ("Left", "Right"):                                      # the trousers gathered under the knee, the shins wrapped
    kn, an = P.J[side + "Leg"], P.J[side + "Foot"]
    w = P.leg(side)
    P.tube(P.limb(kn, an, [(.18, .112), (.30, .106), (.38, .070)]), [DEEP, DEEP], w, 8)
    P.tube(P.limb(kn, an, [(.30, .070), (.46, .069), (.60, .065), (.74, .061), (1.0, .056)]), [WRAP, WRAP2, WRAP, WRAP2], w, 7)
    for t in (.48, .68):
        P.tube(P.limb(kn, an, [(t - .03, .073 - .008 * t), (t + .03, .072 - .008 * t)]), PALE, w, 7)
P.boots("5e4638", top=.82, r=.070, cuff=("fold", "a39a8c"), strap=WRAP2, buckle=None)
P.trunk([(.1, .135, .115), (1, .165, .132), (2, .145, .118)], CLOTH)
BODY = [(1.6, .142, .114), (2.6, .160, .126), (3.4, .186, .142), (4.1, .192, .136), (4.7, .146, .100), (5.05, .076, .070)]
P.trunk(BODY, [HIDE, HIDE, HIDE2, HIDE, HIDE])
for s in (1, -1):                                                    # the chest's two slabs
    c = P.at(3.75, .078 * s, .108)
    P.gem(c, (.046 * k, .046 * k, .082 * k), HIDE2, P.torso, 6, (0, -.25, 1))


def wrapped(lv, a, out):
    """On his body at a level and an angle (0 his left, a quarter turn his front), `out` off the skin."""
    x, y = (float(np.interp(lv, [r[0] for r in BODY], [r[i] for r in BODY])) for i in (1, 2))
    return P.at(lv, (x + out) * math.cos(a), (y + out * 1.3) * math.sin(a))


# the robe: up over his left shoulder, under his right arm, in folds that run that way
C, grid = 16, []
for r in range(6):
    row = []
    for c in range(C):
        a = 2 * math.pi * (c + .5) / C
        top = 4.10 + .88 * math.copysign(abs(math.cos(a)) ** .8, math.cos(a)) + (.12 if math.sin(a) > 0 else .2)
        row.append(wrapped(1.6 + (top - 1.6) * r / 5, a, .016 + (.010 if (c + r) % 2 else 0) + (.026 if math.sin(a) > .3 and r > 1 else 0)))
    grid.append(row)
P.cloth(grid, lambda r, c: unit(V(0, P.y(3), grid[r][c][2]) - grid[r][c]) * .010 * k, lambda r, c: PALE if r == 4 else (CLOTH if (c + r) % 3 else FOLD), DEEP, P.torso, wrap=True)
sh, el = P.al["Left"][:2]                                             # and over the shoulder's cap
P.tube(P.limb(sh, el, [(-.52, .070), (-.20, .094), (.10, .096), (.20, .092), (.16, .066)]), [CLOTH, FOLD, PALE, DEEP], P.arm("Left"), 8)

P.skirt([(1.8, .160, .132), (.6, .190, .160), (-1.1, .214, .184)], lambda r, c: CLOTH if (c // 2) % 2 else FOLD, points=.030, most=.85)
P.flap([(1.7, .064, .164), (.4, .072, .192), (-1.4, .080, .216), (-2.9, .074, .222)], PALE, tip=.06, most=.85)
P.flap([(1.7, .090, .150), (.2, .100, .182), (-1.6, .090, .206)], CLOTH, front=False, tip=.05, most=.85)
P.belt(2.0, .186, .172, PALE, None, wide=.070)
P.belt(1.72, .192, .178, WRAP2, None, wide=.060)
c = P.at(1.70, -.095, .172)                                          # its knot, two ends hanging
P.gem(c, (.034 * k, .026 * k, .034 * k), WRAP, P.torso, 6)
for dx, lv in ((-.030, -.9), (.012, -1.4)):
    b = P.at(lv, -.100 + dx, .205)
    P.tube([tuple(c) + (.010 * k, .016 * k), tuple(P.at(.6, -.096 + dx * .6, .194)) + (.008 * k, .017 * k), tuple(b) + (.007 * k, .020 * k)], WRAP2, P.hang(1.8, -1.1, .85), 4)

P.arms(HIDE, up=.078, mid=.086, elbow=.064, low=.066, to=.98)
P.bracers(WRAP, PALE, r=.074, a=.28, b=.94)
for side in ("Left", "Right"):
    el, wr = P.al[side][1:3]
    for t in (.46, .64):
        P.tube(P.limb(el, wr, [(t - .03, .073 - .010 * t), (t + .03, .072 - .010 * t)]), WRAP2, P.arm(side), 7)
P.hands(HIDE, size=1.06)

P.neck(HIDE, .070)
def ball(c, r, col, w, n=6):
    """A round bead, or a curl."""
    P.loft([[c + V(math.cos(t) * math.cos(a), math.cos(t) * math.sin(a), math.sin(t)) * r for a in ((i + .5 * j) * 2 * math.pi / n for i in range(n))] for j, t in enumerate((-.95, 0, .95))], col, w)


n = 15                                                               # the prayer beads
for i in range(n):
    a = 2 * math.pi * (i + .5) / n - math.pi / 2
    f = (1 - math.sin(a)) / 2                                         # 1 in front, 0 behind
    r = (.032 + .008 * f) * k
    lv, x = 5.0 - 1.35 * max(0, (f - .4) / .6) ** 1.1, .142 * math.cos(a)            # over the shoulders, then down on the chest
    rx, ry = (float(np.interp(lv, [q[0] for q in BODY], [q[i] for q in BODY])) for i in (1, 2))
    y = (ry + .052) * math.sqrt(max(.06, 1 - (x / (rx + .05)) ** 2)) * (1 if math.sin(a) < 0 else -1)
    p = P.at(lv, x, y) + V(0, 0, .012 * k)
    ball(p, r, BEAD if i % 2 else BEAD2, "Spine", 7)

P.head(HIDE, HIDE3, jaw=1.12, cheek=1.0, brow=.94, chin=.016, nose=.85, nose_wide=1.7, nose_col=HIDE2)
P.eyes("d9b23a", HAIR, size=.90, angry=.014, brow_big=1.5)
P.patch([(-.040, 1.510), (0, 1.518), (.040, 1.510), (.030, 1.503), (0, 1.508), (-.030, 1.503)], .0045, "3b2a26")
P.tusks(x=.036, z=1.500, long=.044, r=.012)
P.ears("elf", HIDE, HIDE3, size=.52)
P.hat([(0, .010, 1.756, .050, .050), (0, .010, 1.788, .036, .036)], "b8863c", n=7)                # the topknot, tied
P.hat([(0, .010, 1.780, .030, .030), (0, .012, 1.815, .056, .058), (.004, .018, 1.848, .050, .054), (.010, .030, 1.872, .020, .022)], [HAIR, HAIR2, HAIR], n=7)
for a in (((.006, .034, 1.852), (.020, .076, 1.850), (.026, .112, 1.800), .024, HAIR2), ((-.030, .010, 1.846), (-.062, .014, 1.850), (-.092, .020, 1.812), .020, HAIR),
          ((.034, .010, 1.846), (.062, .012, 1.856), (.088, .014, 1.822), .018, HAIR)):
    P.lock(*a)
P.done()

K = Stick("greenskins_monk", "greenskins_monk_stick")
CANE, CANE2, PITH, HOOP = "8c9a3e", "a8b152", "dcca86", "7b4630"
z = [1.094, .985, .860, .735, .610, .485, .360, .255]
for i, (a, b) in enumerate(zip(z, z[1:])):                            # a cane of joints
    x = [0, .004, -.003, .004, -.002, .003, 0, 0]
    K.shaft([(a, .0125, .0125, x[i]), (a - .012, .0165, .0165, x[i]), ((a + b) / 2, .0145, .0145, (x[i] + x[i + 1]) / 2), (b + .010, .0165, .0165, x[i + 1]), (b, .0125, .0125, x[i + 1])], CANE2 if i % 2 else CANE)
for q in (.955, .915, .875):
    K.wrap(q - .014, q + .014, .0190, TEAM)
K.wrap(.470, .500, .0205, HOOP, .003)
K.wrap(.350, .372, .0215, HOOP)
K.shaft([(.262, .017, .019, 0), (.225, .024, .028, 0), (.165, .032, .034, .004)], [CANE, CANE2])
slab = [(-.030, .112, .205, .026), (.004, .058, .182, .034), (.060, .020, .138, .037), (.125, .004, .108, .036), (.190, .000, .090, .032), (.234, .014, .072, .022)]
K.blade(slab, [CANE2, CANE2, PITH, PITH, PITH])
K.tape([(.030, .042, .160, .0360), (.062, .020, .138, .0375)], HOOP)
K.tape([(.120, .006, .111, .0365), (.150, .003, .102, .0350)], TEAM)
K.done()
