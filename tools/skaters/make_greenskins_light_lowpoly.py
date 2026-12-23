"""The Greenskins' goblin (light), low poly (#503): huge ears, a black topknot, a crooked grin; a stitched jerkin over a torn shirt,
baggy trousers and fold-top boots, a team-coloured neckerchief and hem. How: lowpoly_people.py.

    blender -b --factory-startup --python tools/skaters/make_greenskins_light_lowpoly.py
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lowpoly_people import *

P = Person("greenskins_light", "mon_goblin", size=1.18)
SHIRT, SHIRT2, HAIR, HAIR2, TROUSER = "e6d6b4", "cdb98f", "2c2628", "443a3c", "8f7f58"

P.legs(TROUSER, thigh=.110, knee=.084, calf=.080, low=.5)
P.boots(LEATHER, top=.30, r=.080, cuff=("fold", TAN))
P.trunk([(.1, .120, .100), (1, .146, .118), (2, .126, .102)], TROUSER)
P.trunk([(1.7, .130, .104), (2.6, .134, .108), (3.4, .150, .116), (4.2, .152, .108), (4.8, .110, .080), (5.05, .062, .058)], SHIRT)
P.neck(GREEN3, .050)
# the jerkin: open down the front over the shirt, laced
P.trunk([(1.6, .142, .114), (2.5, .144, .117), (3.4, .162, .126), (4.25, .164, .116), (4.7, .126, .092)], [LEATHER, "8a5430", LEATHER, "8a5430"])
P.flap([(4.5, .040, .112), (3.2, .036, .134), (1.7, .030, .124)], SHIRT, SHIRT2, tip=0, thick=.006)
for lv in (2.1, 2.7, 3.3):
    for a in (1, -1):
        P.strap((lv - .22, -.040 * a), (lv + .22, .040 * a), .138 if lv < 3 else .146, TAN, .006)
P.skirt([(1.8, .146, .116), (.8, .172, .142), (-.9, .196, .164)], lambda r, c: (CLOTH if c % 2 else PALE) if r == 1 else SHIRT, SHIRT2, points=.05)
P.belt(1.7, .150, .120, DARK, GOLD)
P.pouch(1.1, .130, .100)
P.mantle(.200, .160, .150, points=.045, top=5.15, low=3.7, C=10)        # the neckerchief, the team's
P.arms(GREEN, up=.052, mid=.056, elbow=.046, low=.050, to=.98)
for side in ("Left", "Right"):                                      # torn short sleeves
    sh, el = P.al[side][:2]
    P.tube(P.limb(sh, el, [(-.34, .052), (.05, .072), (.50, .084), (.46, .058)]), [SHIRT, SHIRT2, SHIRT2], P.arm(side), 7)
P.bracers(LEATHER, TAN, r=.062, a=.35, b=.95)
P.hands(GREEN, size=1.06)

P.head(GREEN, GREEN2, jaw=.86, cheek=1.06, brow=1.04, chin=.022, nose=2.3, nose_col=GREEN2, nose_drop=.016, nose_wide=1.3)
P.eyes("e8b21c", HAIR, size=1.14, angry=.012, brow_big=1.3)
P.patch([(-.052, 1.522), (-.026, 1.516), (.026, 1.514), (.060, 1.528), (.034, 1.500), (-.024, 1.500)], .0045, "3a1a18")       # the grin
for x, z in ((-.030, 1.516), (.006, 1.514), (.036, 1.517)):
    P.patch([(x - .008, z), (x + .008, z), (x, z - .013)], .0085, EYE)
P.ears("goblin", GREEN, "c98a5e", size=1.12)
P.gem(P.h(.190, -.018, 1.560), (.020 * P.hs, .006 * P.hs, .018 * P.hs), GOLD, "Head", 6, (0, 0, 1))
P.cap(HAIR, z=1.665, out=1.05, nape=1.53)
P.hat([(0, .000, 1.752, .040, .040), (0, .002, 1.775, .040, .040)], "b5542c", n=6)               # the topknot's cord
for r, m, t, w, c in (((0, 0, 1.772), (0, -.040, 1.830), (.012, -.100, 1.860), .026, HAIR2), ((.012, .012, 1.772), (.050, .030, 1.835), (.112, .040, 1.850), .026, HAIR),
                      ((-.012, .012, 1.772), (-.046, .030, 1.840), (-.100, .046, 1.868), .026, HAIR), ((0, .020, 1.772), (0, .080, 1.838), (0, .160, 1.828), .030, HAIR2)):
    P.lock(r, m, t, w, c)
for s in (1, -1):
    P.lock((.096 * s, -.080, 1.690), (.122 * s, -.092, 1.640), (.106 * s, -.112, 1.560), .020, HAIR)
P.done()
