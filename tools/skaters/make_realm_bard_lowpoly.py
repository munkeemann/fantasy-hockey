"""The Realm Bard, low poly (#503): a halfling dandy, a big blue beret with a pale feather and a gold brooch, a white collar cape over a
gold-frogged doublet, a short gold-hemmed cloak, striped puffed sleeves and breeches, white hose and buckled shoes; and his lute, its
body running into the blade. How: lowpoly_people.py.

    blender -b --factory-startup --python tools/skaters/make_realm_bard_lowpoly.py
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lowpoly_people import *

P = Person("realm_bard", "realm_bard", head=.97, size=1.18)
k, hs = P.k, P.hs
HAIR, HAIR2, FAIR, HOSE, HOSE2, SHOE = "8a5a2c", "6b421e", "f2c09a", "f0ece2", "dcd6c8", "5a3420"
FOLD = "2b67b8"
stripes = lambda f, m, n: CLOTH if f % 10 % 2 else WHITE

for side in ("Left", "Right"):                                      # puffed breeches, then the hose
    th, kn, an = (P.J[side + x] for x in ("UpLeg", "Leg", "Foot"))
    w = P.leg(side)
    P.tube(P.limb(th, kn, [(-.30, .070, .080), (-.05, .100, .100), (.40, .122, .118), (.80, .126, .122), (1.12, .104, .100), (1.24, .078, .076)]), stripes, w, 10)
    P.tube(P.limb(th, kn, [(1.16, .086), (1.30, .084)]), GOLD, w, 8)
    P.tube(P.limb(kn, an, [(.05, .066), (.38, .068), (.70, .058), (1.0, .052)]), [HOSE, HOSE, HOSE2], w, 7)
P.boots(SHOE, top=.90, r=.066, strap=None)
for side, s in (("Left", 1), ("Right", -1)):                       # a buckle on each shoe
    an, to = P.J[side + "Foot"], P.J[side + "ToeBase"]
    c = V(an[0] + (to[0] - an[0]) * .8, an[1] - .092 * k, .098 * k * 1.25)
    P.gem(c, (.012 * k, .032 * k, .036 * k), GOLD, P.leg(side), 4, (0, -.6, 1), (0, -1, 0))
P.trunk([(.1, .135, .110), (1, .158, .126), (2, .138, .112)], DEEP)
P.trunk([(1.6, .146, .118), (2.6, .146, .120), (3.4, .168, .130), (4.2, .172, .118), (4.75, .130, .090), (5.05, .070, .066)], [CLOTH, FOLD, CLOTH, FOLD, CLOTH])
P.skirt([(1.75, .150, .122), (.5, .208, .176), (-.45, .246, .212), (-.85, .258, .222)], lambda r, c: GOLD if r == 2 else (CLOTH if c % 2 else FOLD), points=.022, gap=2, n=14)
P.flap([(4.4, .026, .124), (3.2, .024, .138), (1.8, .020, .126)], GOLD, GOLD, tip=0, thick=.006)                   # the frogging
for lv, wd in ((2.15, .050), (2.65, .058), (3.15, .066)):
    P.strap((lv, -wd), (lv, wd), .134 if lv < 2.5 else .142, GOLD, .009)
    P.gem(P.at(lv, 0, .138 if lv < 2.5 else .146), (.018 * k, .012 * k, .018 * k), "f4cd6a", P.torso, 6)
P.belt(1.65, .168, .142, LEATHER, STEEL, wide=.055, big=1.15)

for side in ("Left", "Right"):                                      # striped puffs, gold bands, blue sleeves to the wrist
    sh, el, wr = P.al[side][:3]
    w = P.arm(side)
    P.tube(P.limb(sh, el, [(-.30, .050), (.0, .078), (.30, .098), (.62, .098), (.86, .070)]), stripes, w, 10)
    P.tube(P.limb(sh, el, [(.82, .074), (.96, .074)]), GOLD, w, 8)
    P.tube(P.limb(sh, el, [(.90, .060), (1.02, .060)]) + P.limb(el, wr, [(.25, .064), (.60, .054), (.92, .050)]), [CLOTH, CLOTH, FOLD, CLOTH], w, 8)
    P.tube(P.limb(el, wr, [(.80, .060), (.94, .064)]), GOLD, w, 8)
P.hands(FAIR)

P.cape(bottom=-1.7, wide=.33, top=4.5, start=.175, off=.150, ragged=.012, col=None, hem=GOLD, lining=WHITE)
P.mantle(.262, .196, .228, points=.034, low=3.35, top=5.1, col=GOLD, lining="d9a23a")                          # the white collar cape, gold beneath
P.mantle(.254, .192, .223, points=.034, low=3.62, top=5.15, col=lambda r, c: WHITE if (c + r) % 2 else "ddd8cc", lining=HOSE2)
for s in (1, -1):
    P.gem(P.at(4.35, .042 * s, .172), (.022 * k, .014 * k, .022 * k), GOLD, "Spine", 6)
P.loft([P.ring(lv, rx, ry, 10, .5, dy) for lv, rx, ry, dy in ((4.6, .094, .086, 0), (5.05, .104, .098, .008), (5.30, .116, .108, .014), (5.42, .118, .110, .016), (4.9, .070, .068, .004))],
       [CLOTH, CLOTH, GOLD, DEEP], P.torso, caps=(False, False), away=P.at(5.0, 0, 0))                                  # its standing collar

P.neck(FAIR, .054)
P.head(FAIR, BLUSH, jaw=.98, cheek=.98, chin=.004, nose=1.0)
P.eyes("7a8f86", HAIR2, size=1.08, brow_big=1.15, angry=-.005)
P.patch([(-.034, 1.514), (0, 1.507), (.034, 1.514), (.018, 1.499), (-.018, 1.499)], .0042, "9c4a3c")                 # a showman's smile
P.patch([(-.020, 1.510), (.020, 1.510), (.014, 1.505), (-.014, 1.505)], .0065, EYE)
P.ears("human", FAIR, BLUSH)
P.cap(HAIR, z=1.62, out=1.05, nape=1.52)
for a in (((.030, -.128, 1.706), (.066, -.156, 1.676), (.106, -.136, 1.622), .030, HAIR), ((.0, -.130, 1.706), (-.020, -.164, 1.678), (-.054, -.156, 1.640), .026, HAIR2),
          ((-.060, -.120, 1.700), (-.096, -.138, 1.664), (-.114, -.122, 1.600), .026, HAIR), ((.108, -.070, 1.670), (.124, -.088, 1.610), (.116, -.108, 1.548), .022, HAIR2),
          ((-.108, -.070, 1.670), (-.124, -.088, 1.610), (-.116, -.108, 1.548), .022, HAIR2)):
    P.lock(*a)
# the beret: a leather band and a big soft crown falling to his left
P.hat([(0, -.026, 1.676, .132, .144), (0, -.026, 1.704, .134, .146)], LEATHER, n=10)
P.loft([[P.h(p) for p in ring((x, y, z), (1, 0, -tilt), (0, 1, -.10), rx, ry, 11, .5)] for x, y, z, rx, ry, tilt in (
    (.002, -.024, 1.704, .132, .144, 0), (.044, -.008, 1.708, .186, .186, .30), (.052, .002, 1.742, .194, .194, .34), (.030, 0, 1.788, .150, .156, .30), (.004, .002, 1.816, .062, .070, .2))],
    [DEEP, FOLD, CLOTH, PALE], "Head")
c = P.h(-.066, -.166, 1.706)
P.gem(c, (.034 * hs, .012 * hs, .030 * hs), GOLD, "Head", 4)
P.gem(c + V(0, -.012, 0) * hs, (.016 * hs, .008 * hs, .014 * hs), "b5482f", "Head", 4)
rows, path = [], [(-.072, -.150, 1.712, .008), (-.110, -.140, 1.772, .030), (-.152, -.130, 1.822, .038), (-.206, -.118, 1.838, .036), (-.250, -.108, 1.812, .026), (-.272, -.104, 1.768, .003)]
for i, (x, y, z, r) in enumerate(path):                            # the feather
    d = unit(V(*path[min(i + 1, 5)][:3]) - V(*path[max(i - 1, 0)][:3]))
    a, m = unit(np.cross(d, V(0, 1, 0))), V(x, y, z)
    rows.append([P.h(q) for q in (m + a * r, m - V(0, .010, 0), m - a * r, m + V(0, .010, 0))])
P.loft(rows, lambda f, m, n: "f3f1ea" if f % 4 in (0, 3) else "cfdcdc", "Head", rough=1.4)
P.done()

K = Stick("realm_bard", "realm_bard_stick")
K.end(.062)
MAPLE, MAPLE2, ROSE, STRING = "e0b878", "c8995a", "7d4a2a", "f4ead0"
flat = lambda rows, col, y=0.0: K.loft([[V(x - w, y - d, z), V(x + w, y - d, z), V(x + w * 1.12, y, z), V(x + w, y + d, z), V(x - w, y + d, z), V(x - w * 1.12, y, z)] for z, w, d, x in rows], col, NONE)
flat([(.952, .010, .006, 0), (.940, .022, .009, 0), (.905, .024, .010, 0), (.850, .017, .011, 0), (.835, .014, .012, 0)], [GOLD, MAPLE2, MAPLE2, MAPLE2])   # the pegbox
for z in (.925, .897, .869):
    for s in (1, -1):
        K.tube([(.014 * s, 0, z, .0032), (.040 * s, 0, z + .004, .0032)], GOLD, NONE, 4, .5, (0, 0, 1))
        K.gem((.044 * s, 0, z + .005), (.010, .005, .009), GOLD, NONE, 4, (0, 0, 1))
K.shaft([(.840, .0140, .013), (.70, .0140, .013), (.55, .0150, .014), (.46, .0165, .015)], [MAPLE, MAPLE2, MAPLE])
K.wrap(.832, .846, .0185, GOLD)
for z in (.775, .735, .695, .655):
    K.wrap(z - .013, z + .013, .0170, TEAM)
flat([(.480, .015, .012, 0), (.430, .028, .017, 0), (.360, .046, .022, 0), (.300, .051, .023, 0), (.245, .042, .021, 0), (.205, .026, .017, 0), (.180, .022, .015, .002)], [MAPLE2, MAPLE, MAPLE, MAPLE, MAPLE2, MAPLE2])
for s in (1, -1):                                                    # both its faces: the rose, the strings, the bridge
    K.gem((0, -.0215 * s, .335), (.004, .023, .023), GOLD, NONE, 8, (0, 1, 0), (0, 0, 1))
    K.gem((0, -.0240 * s, .335), (.003, .017, .017), "3a2216", NONE, 8, (0, 1, 0), (0, 0, 1))
    for x in (-.007, .007):
        K.tube([(x, -.0145 * s, .640, .0013), (x, -.0285 * s, .335, .0013), (x, -.0250 * s, .238, .0013)], STRING, NONE, 3)
    K.add([V(x, -y * s, z) for z in (.228, .242) for x, y in ((-.022, .018), (.022, .018), (.022, .0265), (-.022, .0265))], [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], ROSE, NONE)
slab = [(-.024, .118, .190, .0140), (.010, .046, .180, .0145), (.050, .012, .124, .0130), (.100, .000, .094, .0110), (.140, .006, .078, .0090), (.157, .020, .064, .0060)]
K.shaft([(.200, .0215, .0145, .001), (.062, .0215, .0125, 0)], MAPLE2)
K.lay(slab, 32)      # (#512: flat on the ice)
K.blade(slab, GOLD)
K.tape([(-.014, .116, .176, .0170), (.014, .058, .164, .0175), (.052, .024, .112, .0160), (.100, .012, .082, .0136), (.142, .019, .064, .0112)], TEAM)
for s in (1, -1):
    K.gem((.030, -.0195 * s, .100), (.0035, .016, .016), GOLD, NONE, 6, (0, 1, 0), (0, 0, 1))
K.done()
