"""The Greenskins' tavern lass, low poly (#503): a long black braid, gold earrings, a white blouse and a laced leather corset, a white
apron over a full ragged skirt in the team's colour, a shawl of the same, bracers, tall buckled fur-topped boots. She plays with the
cutpurse's crooked branch. How: lowpoly_people.py, lowpoly_goblins.py.

    blender -b --factory-startup --python tools/skaters/make_greenskins_rogue_lass_lowpoly.py
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lowpoly_goblins import *

P = Person("greenskins_rogue_lass", "greenskins_rogue_lass", size=1.04, head=1.18)
SKIN_, CHEEK, HAIR, HAIR2, LINEN, LINEN2, CORSET, CORSET2 = "8cba52", "a9bf62", "2b2730", "413a44", "f1ebdd", "d9d0bd", "6e4129", "7f4d31"

sit_low(P)
P.legs("5a4a42", thigh=.108, knee=.084, calf=.076, low=.5)
P.boots("5e3a26", top=.20, r=.084, cuff="fur", strap=DARK)
for side in ("Left", "Right"):                                      # a second buckled strap, up the boot
    kn, an = P.J[side + "Leg"], P.J[side + "Foot"]
    P.tube(P.limb(kn, an, [(.40, .086, .082), (.48, .085, .081)]), DARK, P.leg(side), 7)
    P.gem(kn + (an - kn) * .44 + V(0, -.088 * P.k, 0), (.017 * P.k, .010 * P.k, .017 * P.k), GOLD, P.leg(side), 4)
body = [(1.2, .150, .122), (1.9, .128, .104), (2.8, .138, .114), (3.6, .156, .126), (4.3, .160, .118), (4.75, .120, .090), (5.15, .062, .060)]
P.trunk(body[2:], [LINEN, LINEN, LINEN2, LINEN])
corset = [(1.2, .156, .128), (1.9, .134, .110), (2.8, .145, .121), (3.45, .160, .134)]
P.trunk(corset, [CORSET, CORSET2, CORSET])
P.trunk([(3.38, .163, .136), (3.55, .165, .137)], TAN)
for lv in (2.1, 2.6, 3.1):
    for a in (1, -1):
        P.strap((lv - .20, -.030 * a), (lv + .20, .030 * a), front(corset, lv, 0) + .008, LINEN, .006)
skirt = [(1.5, .150, .124), (.7, .235, .205), (-.8, .290, .262), (-2.4, .318, .292), (-3.7, .335, .308)]
P.skirt(skirt, lambda r, c: CLOTH if c % 2 else ("3a7ad0" if r < 3 else PALE), points=.045, n=16, most=.93)
P.flap([(1.45, .075, .150), (.7, .120, .222), (-.7, .140, .284), (-2.1, .130, .316), (-2.6, .095, .322)], LINEN, LINEN2, tip=.035, most=.93, n=5, thick=.010)
P.belt(1.45, .158, .132, DARK, GOLD, wide=.050)
P.pouch(.75, .215, .120, LEATHER, TAN, 1.1)
P.neck(SKIN_, .047)
P.mantle(.205, .172, .172, lambda r, c: PALE if (c + r) % 2 else CLOTH, points=.050, top=5.15, low=3.75, C=12)
P.gem(P.at(3.95, 0, .176), (.020 * P.k, .010 * P.k, .020 * P.k), GOLD, "Spine", 5)                                    # its pin
P.arms(SKIN_, up=.054, mid=.060, elbow=.049, low=.050, to=.98)
for side in ("Left", "Right"):                                      # short puffed sleeves
    sh, el = P.al[side][:2]
    P.tube(P.limb(sh, el, [(-.34, .058), (-.02, .088), (.32, .102), (.58, .090), (.68, .064)]), [LINEN, LINEN, LINEN2, LINEN2], P.arm(side), 8)
    P.tube(P.limb(sh, el, [(.64, .069), (.74, .080)]), LINEN, P.arm(side), 8)
P.bracers(LEATHER, TAN, r=.064, a=.28, b=.92)
P.hands(SKIN_, size=1.08)

P.head(SKIN_, CHEEK, jaw=.88, cheek=.98, brow=.98, nose=0)
nose(P, [(.004, 1.630, .010), (.018, 1.595, .014), (.038, 1.560, .020), (.006, 1.543, .016)], SKIN_)
P.eyes("d79a1e", None, size=1.10, lash="1e1618", dx=.001)
for s in (1, -1):
    P.patch([(.020 * s, 1.644), (.023 * s, 1.654), (.062 * s, 1.673), (.100 * s, 1.660), (.062 * s, 1.660)], .010, HAIR)
    P.patch([(.088 * s, 1.612), (.112 * s, 1.632), (.092 * s, 1.598)], .0045, "1e1618")                                  # lashes
P.patch([(-.034, 1.512), (-.010, 1.514), (0, 1.511), (.010, 1.514), (.046, 1.522), (.020, 1.501), (-.012, 1.500)], .0045, "9c3d38")      # a knowing smile
ears(P, [(.100, .000, 1.595, .038, .042, .012), (.160, .012, 1.622, .042, .038, .018), (.225, .030, 1.650, .028, .026, .014), (.300, .055, 1.690, .004, .004, .002)], SKIN_, "bb8d5a")
earring(P, .155, -.004, 1.560, .024)
# parted in the middle, drawn back, the braid over her right shoulder
P.cap(HAIR, z=1.650, out=1.09, tall=1.1, nape=1.49)
for s in (1, -1):
    P.lock((.010 * s, -.110, 1.768), (.062 * s, -.160, 1.728), (.122 * s, -.108, 1.630), .040, HAIR if s > 0 else HAIR2)
    P.lock((.080 * s, -.070, 1.735), (.128 * s, -.080, 1.650), (.112 * s, -.102, 1.505), .026, HAIR2 if s > 0 else HAIR)
for s in (1, -1):
    P.lock((.062 * s, -.098, 1.755), (.112 * s, -.108, 1.700), (.130 * s, -.066, 1.610), .036, HAIR)
P.gem(P.h(-.060, .085, 1.520), (.052 * P.hs, .045 * P.hs, .060 * P.hs), HAIR2, "Head", 6, (1, -.2, .2))
P.braid([(-.112, .050, 1.488, .040), (-.150, -.045, 1.470, .042), (-.158, -.150, 1.430, .043), (-.150, -.222, 1.375, .043), (-.154, -.236, 1.312, .041), (-.146, -.232, 1.252, .038), (-.150, -.222, 1.196, .034), (-.148, -.214, 1.110, .030)], HAIR, HAIR2)
P.done()

crooked_branch("greenskins_rogue_lass")
