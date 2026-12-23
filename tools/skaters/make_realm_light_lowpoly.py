"""The Realm's light, low poly (#503): a half-elf scout with his black hair in a knot, charcoal leathers, a big cowl and a cape in the
team's colour, a belt of pouches with a dagger at each hip, turned-down boots. He keeps the built wooden stick. How: lowpoly_people.py.

    blender -b --factory-startup --python tools/skaters/make_realm_light_lowpoly.py
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lowpoly_people import *

P = Person("realm_light", "hero_rogue")
COAL, COAL2, COAL3, HAIR, HAIR2 = "4a4648", "5b5654", "363335", "2b2526", "3d3434"
FAIR, FLUSH, MUD, MUD2 = "f0bd98", "e0a081", "6f6152", "8d7a63"

P.legs(COAL3, thigh=.096, knee=.070, calf=.070, low=.5)
P.knees(COAL2)
P.boots(MUD, top=.32, r=.078, cuff=("fold", MUD2))
P.trunk([(.1, .118, .098), (1, .146, .114), (2, .126, .100)], COAL3)
P.trunk([(1.6, .138, .108), (2.4, .138, .112), (3.3, .160, .126), (4.2, .170, .118), (4.8, .128, .086), (5.05, .062, .058)], [COAL, COAL2, COAL, COAL, COAL])
P.neck(FAIR)
P.flap([(4.6, .034, .112), (3.4, .040, .137), (2.4, .036, .124), (1.7, .030, .120)], COAL3, COAL3, tip=0, thick=.010)      # the jerkin's front, three clasps on it
for lv, o in ((2.2, .128), (2.9, .137), (3.6, .142)):
    P.strap((lv, -.062), (lv + .02, .062), (o - .012, o, o + .002, o, o - .012), LEATHER, .011)
    P.gem(P.at(lv, 0, o + .004), V(.011, .006, .011) * P.k, STEEL, P.torso, 4)
P.skirt([(1.7, .144, .112), (.8, .176, .146), (-1.0, .204, .176)], lambda r, c: (COAL if (c // 2) % 2 else COAL2) if r == 0 else (COAL2 if (c // 2) % 2 else COAL), COAL3, points=.045)
P.belt(1.35, .168, .134, LEATHER, STEEL, wide=.056, big=1.15)
for x, f in ((.098, .124), (-.098, .124)):
    P.pouch(.9, x, f, MUD, MUD2, .95)
for s in (1, -1):                                                    # a dagger at each hip, point down
    w = P.hang(1.4, -1.2, .8)
    a, b = P.at(1.35, .192 * s, .030), P.at(-1.9, .236 * s, .030)
    d = lambda t: a + (b - a) * t
    k = P.k
    P.tube([tuple(d(-.26)) + (.016 * k,), tuple(d(.06)) + (.013 * k,)], LEATHER, w, 5)
    P.gem(d(-.30), (.018 * k, .018 * k, .018 * k), STEEL, w, 5)
    P.tube([tuple(d(.05)) + (.040 * k, .014 * k), tuple(d(.10)) + (.040 * k, .014 * k)], STEEL, w, 4)
    P.tube([tuple(d(.10)) + (.026 * k, .014 * k), tuple(d(.80)) + (.022 * k, .012 * k), tuple(d(1.0)) + (.004 * k, .004 * k)], [DARK, STEEL], w, 4, 0)

P.arms(COAL2, up=.060, mid=.072, elbow=.056, low=.054, to=.30)
P.pauldrons(COAL, COAL2, r=.100, layers=2)
P.bracers(LEATHER, TAN, r=.064)
P.hands(LEATHER, FAIR)

P.cape(bottom=-3.0, wide=.300, start=.160, off=.140)
P.mantle(.290, .190, .180, points=.040, top=5.1, low=3.55, col=lambda r, c: CLOTH if (r + c) % 2 else "2b67b8")
cowl_w = lambda p: mix({"Spine": 1.0}, {"neck": 1.0}, step(P.z(4.7), P.z(5.4), p[2]) * .7)
rows = []                                                           # the cowl: thick folds, low at the throat, high at the nape
for i, (z, rx, ry) in enumerate(((4.85, .120, .110), (5.06, .184, .166), (5.24, .160, .148), (5.40, .166, .154), (5.66, .138, .136), (5.52, .110, .112), (5.05, .080, .080))):
    R = P.ring(z, rx, ry, 10, .5 * (i % 2))
    rows.append([p + V(0, 0, .30 * (p[1] - P.y(5))) for p in R])
P.loft(rows, [CLOTH, PALE, CLOTH, PALE, DEEP, DEEP], cowl_w, rough=1.4)

P.head(FAIR, FLUSH, jaw=.92, cheek=.96, chin=.014, nose=1.35)
P.eyes("6f8f4a", HAIR, size=.88, angry=.012, brow_big=1.35)
P.mouth("a8604c", wide=1.05, smile=.002, z=1.506)
P.ears("elf", FAIR, FLUSH, size=.52)
P.cap(HAIR, z=1.640, out=1.06, nape=1.50)
for r, m, t, w, c in (((.030, -.120, 1.752), (.066, -.150, 1.722), (.108, -.118, 1.655), .030, HAIR), ((-.030, -.120, 1.752), (-.066, -.150, 1.722), (-.108, -.118, 1.655), .030, HAIR2),
                      ((.004, -.130, 1.748), (-.014, -.166, 1.712), (-.046, -.166, 1.660), .013, HAIR)):
    P.lock(r, m, t, w, c)
for s in (1, -1):
    P.lock((.100 * s, -.082, 1.715), (.118 * s, -.096, 1.640), (.114 * s, -.104, 1.555), .026, HAIR)
P.hat([(0, .034, 1.768, .036, .036), (0, .040, 1.790, .034, .034)], LEATHER, n=6)      # the knot
P.hat([(0, .040, 1.786, .032, .032), (0, .046, 1.806, .054, .056), (0, .050, 1.838, .058, .060), (0, .052, 1.866, .040, .042), (0, .052, 1.876, .014, .014)], [HAIR, HAIR2, HAIR, HAIR2], n=7)
P.lock((.020, .080, 1.840), (.050, .120, 1.846), (.072, .142, 1.800), .018, HAIR)
P.done()
