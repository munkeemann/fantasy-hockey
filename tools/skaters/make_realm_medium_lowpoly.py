"""The Realm's knight (medium), low poly (#503): a young brown-haired man in steel plate, his head bare; the team's tabard edged
in white and a plain cape. No stick of his own (he carries the built wooden one) and no sword. How: lowpoly_people.py.

    blender -b --factory-startup --python tools/skaters/make_realm_medium_lowpoly.py
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lowpoly_plate import *

P = Person("realm_medium", "hero_fighter", head=1.10)
PLATE, PLATE2, EDGE, HAIR, HAIR2 = "939aa4", "767d88", "ccd1d7", "6e4128", "85522f"

P.legs(PLATE2, thigh=.104, knee=.076, calf=.070)
P.boots(PLATE2, sole=DARK, top=.55, r=.074, strap=None, toe=PLATE)
greaves(P, PLATE, EDGE, r=.082, knee=.084)
P.trunk([(.1, .130, .108), (1, .158, .124), (2, .140, .108)], PLATE2)
P.trunk([(1.75, .150, .116), (2.5, .166, .128), (3.4, .194, .144), (4.2, .198, .134), (4.75, .150, .104), (5.0, .090, .080)], [PLATE2, PLATE, PLATE, PLATE, PLATE2], 12)
P.trunk([(4.65, .108, .096), (5.1, .092, .086), (5.45, .098, .092)], [PLATE, EDGE], 9)                     # the gorget
P.neck(SKIN, .058)
P.arms([DEEP, "6b4a34"], up=.066, mid=.074, elbow=.060, low=.056, to=.5)
P.bracers(PLATE, EDGE, r=.080, a=.06, b=.88)
elbows(P, PLATE2, .066)
P.pauldrons(PLATE, EDGE, r=.132, layers=3)
P.hands("6b4630")
tassets(P, [(1.55, .166, .130), (.9, .190, .152), (.1, .206, .170), (-.9, .216, .182)], [PLATE, PLATE2], EDGE, a0=-56)
P.cape(bottom=-3.0, wide=.27, start=.150, off=.158, ragged=.02, col=None)
tabard(P, [(4.55, .084, .134), (4.1, .088, .148), (3.3, .088, .156), (2.5, .084, .142), (1.8, .080, .130)], edge=EDGE, tip=0)
tabard(P, [(1.7, .080, .140), (.6, .086, .182), (-1.2, .092, .224), (-2.8, .094, .238), (-3.2, .092, .238)], edge=EDGE, tip=.06, most=.88)
P.belt(1.75, .160, .130, LEATHER, GOLD, wide=.055)
for s in (1, -1):                                                   # the cape's studs
    P.gem(P.at(4.55, .112 * s, .118), (.024 * P.k, .012 * P.k, .024 * P.k), GOLD, "Spine", 6)

P.head(SKIN, "e8a884", jaw=1.17, chin=.010, nose=1.25, nose_wide=1.15)
P.eyes("5a3a22", "4e2c1a", size=.80, angry=.010, brow_big=1.35)
P.mouth(wide=1.25, z=1.507, col="a5574a")
P.ears("human")
P.cap(HAIR, z=1.640, out=1.07, tall=.95, nape=1.535)
for r, m, t, w, c in (((-.030, -.120, 1.745), (.020, -.172, 1.752), (.086, -.150, 1.712), .034, HAIR2), ((.040, -.110, 1.752), (.082, -.130, 1.735), (.118, -.108, 1.680), .030, HAIR),
                      ((-.050, -.110, 1.745), (-.066, -.158, 1.728), (-.052, -.160, 1.680), .030, HAIR), ((-.075, -.095, 1.735), (-.108, -.118, 1.695), (-.112, -.108, 1.640), .028, HAIR2),
                      ((-.010, -.070, 1.768), (.030, -.122, 1.768), (.080, -.140, 1.738), .040, HAIR), ((.020, .010, 1.765), (.050, .050, 1.748), (.066, .088, 1.690), .040, HAIR2),
                      ((-.040, -.010, 1.765), (-.066, .040, 1.746), (-.070, .086, 1.690), .040, HAIR)):
    P.lock(r, m, t, w, c)
P.done()
