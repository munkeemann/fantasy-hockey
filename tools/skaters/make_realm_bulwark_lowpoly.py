"""The Realm's Bulwark, low poly (#503): a huge fat old wizard, a white beard to his belt, rosy cheeks, the team's robe with gold stars at
the hem and cuffs, a sash and a tall bent hat; and his stick, a crystal in gold claws. The body's slices, the sleeves and the beard's
locks are make_realm_bulwark.py's. How: lowpoly_people.py, lowpoly_round.py.

    blender -b --factory-startup --python tools/skaters/make_realm_bulwark_lowpoly.py
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lowpoly_round import *

BODY = [(.20, .450, .405, .365), (.30, .430, .385, .345), (.40, .420, .385, .330), (.50, .450, .440, .330), (.62, .500, .525, .340), (.76, .525, .570, .350),
        (.90, .505, .540, .345), (1.02, .445, .450, .325), (1.13, .378, .345, .305), (1.26, .375, .325, .305), (1.38, .335, .285, .275), (1.47, .25, .215, .22),
        (1.55, .15, .15, .16), (1.62, .12, .13, .13)]
P = Round("realm_bulwark", "realm_bulwark", BODY, up=.068, ahead=.004)
NAVY, ROSY, SNOW, SNOW2 = "1f4a94", "ea8069", "f6f3ec", "dcdcdc"

P.legs(DARK, thigh=.125, knee=.105, calf=.095)
P.boots(LEATHER, top=.18, r=.098, foot=1.28, strap=None, cuff=("fold", TAN))

# the robe: a starred band between gold cords at the hem
P.shell([(.20, 0), (.385, 0), (.50, 0), (.62, 0), (.76, 0), (.90, 0), (1.02, 0), (1.13, 0), (1.26, 0), (1.38, 0), (1.47, 0), (1.55, 0), (1.62, 0)],
        lambda b, i: NAVY if b == 0 else CLOTH, n=18, wall=.030, inside=NAVY)
P.band(.400, .016, .012, GOLD, n=18)
P.band(.212, .012, .008, GOLD, n=18)
for i in range(12):
    a = (i + .5) * PI / 6
    q = P.out(a, .305, .006)
    P.star(q, (P.out(a, .305, 1) - q) * V(1, 1, 0), (0, 0, 1), .062)
# the sash, its knot and its end down the belly (on the blade's side: on the other it hides the hands)
P.shell([(1.055, .006), (1.080, .034), (1.140, .046), (1.200, .034), (1.222, .004)], [DEEP, PALE, DEEP, DEEP], P.torso, 18)
P.strip([(1.12, .115, .060, .060), (.98, .118, .064, .034), (.76, .125, .074, .026), (.55, .140, .082, .034), (.38, .152, .088, .046), (.25, .158, .092, .044)],
        lambda r, c: GOLD if r == 4 else PALE, NAVY, tip=.05)
P.gem(P.front(.115, 1.14, .062), (.050, .034, .062), PALE, P.torso, 6, (1, 0, 0))

# the sleeves, starred at the cuff too
J = P.J
FORE = unit(J["LeftHand"] - J["LeftForeArm"])
CUFF = J["LeftHand"] - FORE * .015
SL = [(.17, .02, 1.40, .185), (.32, .02, 1.40, .176), (.45, .03, 1.325, .152), (.58, .035, 1.215, .150)] + [tuple(CUFF - FORE * d) + (r,) for d, r in ((.17, .150), (.128, .152), (0, .160))]
P.sleeve(SL, [CLOTH] * 4 + [CLOTH, NAVY], NAVY, 10)
for side, s in (("Left", 1), ("Right", -1)):
    m = V(s, 1, 1)
    for d, r in ((.128, .163), (.006, .168)):
        a, b = CUFF - FORE * (d + .011), CUFF - FORE * (d - .011)
        P.tube([tuple(a * m) + (r,), tuple(b * m) + (r,)], GOLD, P.arm(side), 10, caps=(False, False))
    e1 = V(0, -1, 0)
    e1 = unit(e1 - FORE * float(e1 @ FORE))
    e2 = np.cross(FORE, e1)
    for i in range(5):
        o = e1 * math.cos(i * 2 * PI / 5) + e2 * math.sin(i * 2 * PI / 5)
        P.star((CUFF - FORE * .066 + o * .152) * m, o * m, FORE * m, .046, GOLD, P.arm(side))
    el, wr = P.al[side][1:3]
    P.tube(P.limb(el, wr, [(.6, .066), (1.0, .052)]), SKIN, P.arm(side), 7)
P.hands(SKIN, size=1.38)

# the head: round, red-nosed, the eyes merry under heavy white brows
P.head(SKIN, ROSY, jaw=1.12, cheek=1.16, brow=1.08, nose=0)
P.eyes("7a4a26", None, size=1.02)
P.ears("human", SKIN, ROSY, size=1.15)
P.ball(P.h(0, -.180, 1.560), (.050, .046, .044), "e2705a", n=7, m=4, rough=.4)
for s in (1, -1):
    P.ball(P.h(.078 * s, -.136, 1.553), (.044, .034, .036), ROSY, n=7, m=4, rough=.4)
P.strand([(.022, -.196, 1.816, .013), (.066, -.200, 1.850, .025), (.116, -.176, 1.852, .023), (.172, -.130, 1.820, .006)], SNOW, both=True)
# hair behind, then the beard: big locks, each to its own tip
P.ball((0, .035, 1.74), (.180, .160, .150), SNOW2, n=9)
for i, r in enumerate(([(.16, .02, 1.80, .040), (.205, .04, 1.69, .050), (.222, .05, 1.60, .036), (.268, .05, 1.53, .004)],
                       [(.11, .10, 1.80, .060), (.150, .120, 1.68, .066), (.165, .13, 1.57, .044), (.210, .14, 1.48, .004)],
                       [(.04, .14, 1.80, .060), (.055, .170, 1.67, .072), (.060, .190, 1.56, .048), (.070, .22, 1.44, .004)])):
    P.strand(r, SNOW if i % 2 else SNOW2, both=True)
for r, c, two in (([(.15, .03, 1.68, .05), (.178, .010, 1.58, .056), (.180, -.020, 1.49, .038), (.196, -.035, 1.42, .003)], SNOW2, True),
                  ([(.155, -.04, 1.73, .036), (.225, -.075, 1.61, .060), (.256, -.090, 1.53, .040), (.322, -.066, 1.45, .003)], SNOW, True),
                  ([(.13, -.09, 1.64, .06), (.190, -.155, 1.53, .080), (.206, -.180, 1.44, .054), (.176, -.205, 1.31, .003)], SNOW2, True),
                  ([(.07, -.14, 1.60, .075), (.105, -.225, 1.50, .092), (.112, -.260, 1.39, .068), (.062, -.280, 1.22, .003)], SNOW, True),
                  ([(0, -.14, 1.605, .070), (0, -.245, 1.50, .105), (-.010, -.290, 1.37, .084), (.004, -.300, 1.26, .044), (.022, -.290, 1.155, .003)], SNOW2, False)):
    P.strand(r, c, both=two, n=6)
P.strand([(.006, -.232, 1.662, .024), (.050, -.240, 1.655, .040), (.105, -.216, 1.632, .034), (.150, -.186, 1.640, .020), (.196, -.150, 1.684, .003)], "ffffff", both=True)

# the hat: a wavy brim, up in front and down at the back, the point bent over to his left
P.disc((0, 0, 1.868), (1, 0, -.12), (0, 1, -.19), lambda a: .345 + .018 * math.sin(2 * a + 1), lambda q, a: .012 - .38 * q * q + q * .13 * math.cos(2 * a + .5) * step(.1, .34, q),
       (.35, .62, 1), CLOTH, DEEP, n=16, thick=.022)
P.tube([(0, .005, 1.835, .184), (.002, .012, 1.915, .158), (.012, .03, 2.00, .122), (.040, .04, 2.085, .088), (.100, .036, 2.150, .062), (.175, .02, 2.165, .044), (.235, 0, 2.115, .028),
        (.262, -.01, 2.030, .004)], CLOTH, "Head", 9)
P.tube([(0, .002, 1.868, .181), (.004, .012, 1.922, .163)], GOLD, "Head", 9)
P.star(V(.004, -.128, 1.985), (0, -1, .42), (0, .4, 1), .048, GOLD, "Head", .014)
P.done()

K = Stick("realm_bulwark", "realm_bulwark_stick")
K.end(.062)
ICE, ICE2, PEARL = "67e6da", "a4f4ea", "efe7d4"
K.shaft([(.838, .0165), (.664, .0165)], TEAM)
for z in (.80, .765, .73, .695):
    K.wrap(z - .005, z + .005, .0185, PEARL)
K.shaft([(.664, .0155), (.45, .0155), (.33, .0165)], [PEARL, TEAM])
K.shaft([(.345, .019, .016), (.24, .025, .016), (.13, .030, .0155, .004), (.052, .028, .013, .012)], GOLD)
K.shaft([(.318, .0125, .0190), (.24, .0175, .0190), (.13, .0215, .0185, .006), (.080, .020, .0160, .012)], TEAM)
for z0, z1, r in ((.655, .673, .021), (.440, .458, .0195), (.335, .352, .022), (.832, .850, .024)):
    K.wrap(z0, z1, r, GOLD)
K.lay([(-.018, .046, .140, .0125), (.022, .014, .114, .0125), (.070, .002, .090, .0110), (.115, .000, .076, .0095), (.147, .010, .060, .0070)], 35)      # (#512: flat on the ice)
K.blade([(-.018, .046, .140, .0125), (.022, .014, .114, .0125), (.070, .002, .090, .0110), (.115, .000, .076, .0095), (.147, .010, .060, .0070)], GOLD)
K.blade([(.004, .044, .110, .0150), (.030, .026, .096, .0150), (.070, .014, .078, .0135), (.112, .012, .064, .0120), (.130, .017, .055, .0100)], TEAM)
K.gem((.068, 0, .046), (.018, .020, .018), GOLD, NONE, 4)
K.lay(None)
K.gem((0, 0, .898), (.052, .036, .036), lambda f, m, n: ICE2 if f % 2 else ICE, NONE, 6)
for i in range(4):
    a = i * PI / 2 + PI / 4
    K.tube([(math.cos(a) * r, math.sin(a) * r, z, w) for r, z, w in ((.012, .842, .010), (.036, .866, .009), (.040, .892, .006), (.030, .914, .002))], GOLD, NONE, 4)
K.done()
