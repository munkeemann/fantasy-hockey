"""The Realm's Barbarian, low poly (#503): a broad tanned man with a black topknot, dark war tattoos and a great fur collar; the team's
kilt, sash and cape under the fur; hide boots, and the war cleaver. On hero_barbarian's skeleton. How: lowpoly_people.py, lowpoly_brutes.py.

    blender -b --factory-startup --python tools/skaters/make_realm_heavy_lowpoly.py
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lowpoly_brutes import *

P = Person("realm_heavy", "hero_barbarian")
TANNED, LIT, DIM, INKED, HAIR, HAIR2 = "cf9468", "dba57a", "b87d55", "54301f", "26222a", "3a343e"
FUR1, FUR2, HIDE = "a8763f", "7f5429", "6b4529"

P.legs(TANNED, thigh=.128, knee=.098, calf=.104, low=.8, under=DEEP)
P.boots(HIDE, top=.42, r=.100, cuff=("fur", FUR1), foot=1.25, strap=DARK, buckle=None)
BODY = [(.1, .180, .150), (1, .215, .172), (2, .208, .168), (3, .240, .184), (3.8, .270, .192), (4.5, .262, .165), (4.9, .180, .118), (5.12, .092, .086)]
S = surface(BODY)
P.trunk(BODY, TANNED, 12)
chest(P, S, LIT, TANNED)
P.neck(DIM, .084)
# tattoos: a bold hook on each breast, bars at the ribs
for s in (1, -1):
    decal(P, S, 3.9, [(x * s, u) for x, u in ((.040, .060), (.150, .062), (.168, .030), (.060, .036))], .026, INKED, bulge=.004)
    decal(P, S, 3.9, [(x * s, u) for x, u in ((.040, .040), (.062, .036), (.066, -.035), (.044, -.030))], .029, INKED, bulge=.003)
    for u in (-.115, -.160, -.205):
        decal(P, S, 3.9, [(x * s, u + y) for x, y in ((.112, .010), (.185, .022), (.190, .002), (.112, -.010))], .007, INKED)
# the cape under the fur, the kilt, the sash
P.cape(bottom=-4.2, wide=.330, top=4.5, start=.210, off=.200, ragged=.07)
P.skirt([(1.5, .232, .190), (.6, .262, .222), (-1.0, .290, .262), (-2.3, .305, .282)], lambda r, c: DEEP if r == 2 else (CLOTH if (c // 2) % 2 else PALE), points=.035, n=14, most=.88)
tabard(P, S, [(1.5, .070, .205), (.4, .078, .240), (-1.2, .086, .285), (-3.2, .080, .305)], HIDE, DARK, trim=FUR1, tip=.06, n=3)
P.belt(1.75, .226, .186, CLOTH, None, wide=.125)
P.belt(1.70, .232, .192, DARK, GOLD, wide=.050, big=1.35)
P.strap((4.7, .190), (2.0, -.190), (.150, .206, .222, .206, .160), HIDE, .026)
fur(P, .430, .270, .330, FUR1, FUR2)
P.arms([TANNED, LIT, TANNED], up=.108, mid=.114, elbow=.082, low=.088, to=.98)
for side in ("Left", "Right"):                                      # two inked bands on the arm
    sh, el = P.al[side][:2]
    for t, r in ((.62, .1130), (.80, .103)):
        P.tube(P.limb(sh, el, [(t - .045, r), (t + .045, r - .004)]), INKED, P.arm(side), 8)
P.bracers(HIDE, FUR1, r=.114, a=.30, b=.92)
P.hands(TANNED, size=1.28)

P.head(TANNED, "c4835c", jaw=1.24, cheek=1.06, brow=1.04, chin=.020, nose=1.0, nose_wide=1.5, nose_col=LIT)
P.eyes("4a3220", None, size=.78, angry=.012)
brow_ridge(P, HAIR, z=1.627, out=.024, tall=.018, cross=.016)
P.mouth("7c3f30", wide=1.3, z=1.506)
P.patch([(-.050, 1.478), (0, 1.484), (.050, 1.478), (.030, 1.462), (-.030, 1.462)], .010, LIT)              # a square chin
for s in (1, -1):                                                   # the tattoo on his cheeks, over the brow
    P.patch([(x * s, z) for x, z in ((.058, 1.575), (.094, 1.560), (.076, 1.525), (.066, 1.530), (.078, 1.555))], .004, INKED)
P.patch([(.040, 1.725), (.058, 1.720), (.066, 1.665), (.054, 1.668)], .005, INKED)
P.ears("human", TANNED, DIM, size=1.1)
# shaved sides, a black ridge over the top into a tied topknot that falls back
H = lambda y, z: P.h(0, y, z)
rows = []
for y, z, w in ((-.140, 1.722, .022), (-.105, 1.772, .034), (-.040, 1.798, .040), (.030, 1.790, .040), (.090, 1.735, .034), (.116, 1.640, .022)):
    c, n = V(0, y, z), unit(V(0, y + .02, z - 1.62))
    rows.append([P.h(V(-w, 0, 0) + c - n * .050), P.h(V(-w * .7, 0, 0) + c), P.h(V(w * .7, 0, 0) + c), P.h(V(w, 0, 0) + c - n * .050)])
P.loft(rows, HAIR, "Head", rough=1.4)
P.tube([tuple(H(.010, 1.785)) + (.036 * P.hs,), tuple(H(.016, 1.822)) + (.034 * P.hs,)], GOLD, "Head", 6)
horn(P, [H(.012, 1.80), H(.022, 1.850), H(.060, 1.880), H(.118, 1.862), H(.160, 1.790), H(.166, 1.690)], [r * P.hs for r in (.026, .036, .046, .046, .034, .004)], lambda f, m, n: HAIR2 if n[2] > .3 else HAIR)
finish(P, 1.95, 1.83)
cleaver("realm_heavy")
