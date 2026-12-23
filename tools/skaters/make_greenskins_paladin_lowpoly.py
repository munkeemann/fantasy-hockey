"""The Greenskins' Paladin, low poly (#503): the orc berserker in black spiked plate, bone spikes on helm and shoulders and a crown of them fanned out behind his head, his green
arms bare; the team's tabard with a crude painted skull, front and back, and the skirt; his war hammer of a stick. On mon_orc_berserker's
skeleton. How: lowpoly_people.py, lowpoly_brutes.py.

    blender -b --factory-startup --python tools/skaters/make_greenskins_paladin_lowpoly.py
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lowpoly_brutes import *

P = Person("greenskins_paladin", "mon_orc_berserker")
BLACK, BLACK2, WORN = "46424a", "35323a", "86828a"
G1, G2, G3 = "4c8a45", "62a354", "38693a"

P.legs(G1, thigh=.128, knee=.100, calf=.096, low=.5)
P.boots(BLACK, sole="211f24", top=.10, r=.104, cuff=("fold", WORN), foot=1.36, strap=None, toe=WORN)
P.knees(BLACK2, .100)
for side in ("Left", "Right"):
    c = P.J[side + "Leg"] + V(0, -.140, .012) * P.k
    P.cone(c, c + V(0, -.085, .030) * P.k, .024 * P.k, BONE, P.leg(side))
BODY = [(.1, .190, .160), (1, .228, .186), (2, .232, .186), (3, .264, .204), (3.9, .290, .204), (4.6, .292, .172), (5.0, .195, .130), (5.5, .110, .110)]
S = surface(BODY)
P.trunk(BODY, [BLACK2, BLACK2, BLACK, BLACK, BLACK, BLACK, WORN], 12)
P.neck(G3, .090)
P.skirt([(1.6, .238, .198), (.4, .270, .235), (-1.0, .296, .268), (-1.9, .306, .280)], lambda r, c: DEEP if c % 2 else CLOTH, points=.045, n=16, most=.88)
tassets(P, [(1.6, .250, .210), (.5, .286, .250), (-.7, .312, .284)], (-20, 200, 20, 160), 15, [BLACK, BLACK2], WORN)
for side in (1, -1):                                                # the tabard, torn at the hem
    tabard(P, S, [(4.7, .115), (3.9, .140), (3.0, .138), (1.8, .128)], CLOTH, side=side, off=.020)
    tabard(P, S, [(1.8, .126, .214), (.3, .130, .262), (-1.6, .136, .302), (-3.4, .138, .318)], lambda r, c: CLOTH if r < 2 else PALE, side=side, tip=.04, ragged=.05, n=7)
    # a skull daubed on it in white: brow, sockets, teeth
    decal(P, S, 3.35, [(-.070, .050), (-.030, .080), (.034, .076), (.072, .046), (.060, -.012), (.034, -.034), (-.036, -.036), (-.064, -.010)], .026, WHITE, side)
    for x in (-.026, .002, .028):
        decal(P, S, 3.35, [(x - .010, -.030), (x + .010, -.030), (x + .008, -.066), (x - .008, -.064)], .026, WHITE, side)
    for s in (1, -1):
        decal(P, S, 3.35, [(.012 * s, .010), (.030 * s, .034), (.050 * s, .020), (.040 * s, -.006), (.018 * s, -.004)], .031, INK, side)
P.belt(1.85, .242, .200, DARK, WORN, wide=.075, big=1.5)
P.arms([BLACK2, G1, G2, G1], up=.108, mid=.118, elbow=.088, low=.094, to=.98)
spots = shoulders(P, [(-.110, .180, .085, .196, BLACK), (.050, .178, .175, .172, BLACK2)], WORN, flange=.030)
for s, side in ((1, "Left"), (-1, "Right")):                        # bone spikes along each shoulder
    at, w = spots[side]
    for u, a, r, tip in ((-.040, -.55, .036, (.040, -.070, .215)), (.000, .60, .040, (.120, .060, .230)), (.055, -.35, .032, (.165, -.050, .150)), (.125, .35, .028, (.170, .020, .075))):
        b = at(u, a, .172)
        P.cone(b, b + V(tip[0] * s, tip[1], tip[2]) * P.k, r * P.k, BONE, w, 5, b + V(tip[0] * s * .62, tip[1] * .5, tip[2] * .42) * P.k)
# the great bones fanned out behind his head, bound to an iron bar on his back
P.loft([[P.at(4.75 + dl, x, -(S(4.7, x, -1) + o)) for dl, o in ((-.30, .0), (-.30, .050), (.30, .050), (.30, .0))] for x in (-.215, -.1, 0, .1, .215)], BLACK2, P.torso)
for x, tx, tz, r in ((.045, .070, 1.965, .044), (.125, .215, 2.100, .058), (.200, .355, 1.960, .050)):
    for s in (1, -1):
        a, b = P.at(4.55, x * s, -(S(4.55, x, -1) + .030)), V(tx * s, P.y(5) + .265, tz)
        P.cone(a, b, r * P.k, BONE, P.torso, 6, a + (b - a) * .5 + V(.022 * s, .040, 0))
P.bracers(BLACK, WORN, r=.122, a=.28, b=.94)
P.hands(G1, size=1.30)

P.head(G1, G2, jaw=1.26, cheek=1.05, brow=1.0, chin=.016, nose=.7, nose_wide=1.9, nose_col=G2, nose_drop=-.004)
glare(P, "d8452a", .72, "f0c070")
brow_ridge(P, G3, out=.038, cross=.020)
underjaw(P, G2, wide=.098, out=.046, long=.086, r=.023, tx=.056, lean=.016)
P.cap(BLACK2, z=1.60, out=1.13, nape=1.46)
c0 = -.028
P.hat([(0, c0, 1.654, .142, .150), (0, c0, 1.690, .146, .152), (0, c0, 1.745, .116, .122), (0, c0, 1.782, .050, .056)], [WORN, BLACK, BLACK2], n=10)
for s in (1, -1):                                                   # cheek plates
    P.loft([[P.h(x * s, y, z) for x, y in ((a, -.120), (a + .020, -.125), (a + .024, -.02), (a, -.02))] for z, a in ((1.665, .118), (1.585, .124), (1.500, .118))], BLACK, "Head")
P.cone(P.h(0, c0, 1.765), P.h(0, c0 + .010, 1.880), .036 * P.hs, BONE, "Head", 6)       # one on the helm, two at its brow
for s in (1, -1):
    a = P.h(.098 * s, -.120, 1.690)
    P.cone(a, a + V(.050 * s, -.040, .110) * P.hs, .024 * P.hs, BONE, "Head", 5, a + V(.042 * s, -.040, .050) * P.hs)
finish(P, 2.1, 1.95)

K = Stick("greenskins_paladin", "greenskins_paladin_stick")
K.marks["fb_shaft_y"] = 0.0
BRONZE, BRONZE2, WOOD, DIRTY, DIRTY2, LIT = "b0793a", "8a5a2a", "5c3a26", "6b6a72", "56555d", "a9abb2"
K.shaft([(.86, .0165), (.62, .0165), (.22, .0175)], WOOD)
for z in (.690, .722, .754, .786):
    K.wrap(z, z + .026, .0195, TEAM)
K.shaft([(.640, .021), (.630, .023), (.255, .024), (.225, .034, .024), (.190, .034, .022)], [BRONZE2, BRONZE, BRONZE2, BRONZE2], 4 + 2)
K.wrap(.395, .465, .0285, TEAM)
for a in range(8):                                                  # a sun of iron points round the middle
    t = math.radians(a * 45 + 22.5)
    c = V(math.cos(t), 0, math.sin(t))
    K.leaf(tuple(V(0, 0, .430) + c * .030), tuple(V(0, 0, .430) + c * .066), .011, BRONZE, .008)
K.gem((0, 0, .430), (.036, .026, .026), BRONZE2, NONE, 6, (0, 1, 0), (1, 0, 0))
# the hammer: a bronze block, a toothed face, a claw behind
B4 = lambda x, h, t: [V(x, -t, .888 - h), V(x, t, .888 - h), V(x, t, .888 + h), V(x, -t, .888 + h)]
K.wrap(.822, .850, .024, BRONZE2)
K.loft([B4(-.036, .040, .028), B4(-.030, .046, .032), B4(.030, .046, .032), B4(.036, .040, .028)], BRONZE, NONE)
K.loft([B4(.034, .026, .022), B4(.066, .032, .026), B4(.076, .052, .034), B4(.092, .052, .034)], [DIRTY2, DIRTY, LIT], NONE)
for z in (.850, .876, .902, .928):
    K.leaf((.090, z), (.108, z), .011, LIT, .020)
K.loft([B4(-.034, .024, .020), B4(-.060, .030, .016), B4(-.083, .044, .004)], [DIRTY2, LIT], NONE)
K.gem((0, 0, .940), (.012, .018, .018), BRONZE2, NONE, 6)
# the iron blade: three bolted plates round the bend; (upper edge, lower edge) from the shaft to the toe
rows = [((.036, .212), (-.036, .212)), ((.038, .165), (-.034, .140)), ((.062, .128), (-.014, .078)), ((.108, .104), (.050, .034)), ((.150, .088), (.112, .010)), ((.192, .072), (.203, .000))]
sec = lambda b, e, t: [b + V(0, -t, 0), e + V(0, -t * .8, 0), e + V(0, t * .8, 0), b + V(0, t, 0)]
pts = [(V(b[0], 0, b[1]), V(e[0], 0, e[1])) for b, e in rows]
K.loft([sec(b, e, .0150) for b, e in pts], [DIRTY, DIRTY2, DIRTY, DIRTY2, DIRTY], NONE)
for i in (1, 3):
    (b, e), (b2, e2) = pts[i], pts[i + 1]
    K.loft([sec(b + (b - e) * .04 + (b2 - b) * t, e + (e - b) * .02 * (i < 3) + (e2 - e) * t, .0185) for t in (0, .24)], LIT, NONE)
K.done()
