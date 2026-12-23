"""The Greenskins' Defender (medium), low poly (#503): a bald, bare-chested orc, studded leather on big shoulders, chest straps on an iron
plate, brown trousers, fur-cuffed boots; the team's sash, loincloth and the cloth under his shoulder pieces. On mon_orc's skeleton. How:
lowpoly_people.py, lowpoly_brutes.py.

    blender -b --factory-startup --python tools/skaters/make_greenskins_medium_lowpoly.py
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lowpoly_brutes import *

P = Person("greenskins_medium", "mon_orc", head=1.34)
G1, G2, G3 = "649a3c", "7bb04c", "4a7a30"
TROUSER, TROUSER2, HIDE, STUD, FURRY = "6e4a34", "5b3b2a", "5a3828", "a9a6a8", "9a8468"

P.legs(TROUSER, thigh=.134, knee=.104, calf=.100, low=.7)
P.boots(DARK, sole="241712", top=.42, r=.100, cuff=("fur", FURRY), foot=1.28, strap=HIDE, buckle=None)
P.trunk([(.1, .180, .150), (1, .208, .172), (1.9, .196, .160)], [TROUSER2, TROUSER], 12)
BODY = [(1.5, .194, .158), (2.2, .196, .158), (3, .236, .182), (3.8, .272, .194), (4.5, .268, .168), (4.95, .200, .122), (5.5, .100, .092)]
S = surface(BODY)
P.trunk(BODY, G1, 12)
chest(P, S, G2, G1, wide=.225)
P.neck(G3, .088)
# straps crossing on an iron plate, front and back
for side in (1, -1):
    for s in (1, -1):
        for a, b in (((4.55, .160 * s), (3.55, 0)), ((3.55, 0), (2.7, .200 * s))):
            pts = []
            for t in (0, .5, 1):
                l, x = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
                for dl, o in ((-.14, .024), (.14, .024), (.14, .0), (-.14, .0)):
                    pts.append(P.at(l + dl, x, (S(l + dl, x, side) + o) * side))
            P.loft([pts[i:i + 4] for i in (0, 4, 8)], HIDE, P.torso)
    decal(P, S, 3.55, [(-.034, .070), (.034, .070), (.036, -.070), (-.036, -.070)], .034, "77747a", side, bulge=.006)
    for u in (.045, -.045):
        c = P.at(level(P, P.z(3.55) + u * P.k), 0, (S(3.55, 0, side) + .036) * side)
        P.gem(c, (.012 * P.k, .012 * P.k, .012 * P.k), STUD, P.torso, 5, (0, 1, 0), (1, 0, 0))
# the sash, knotted at his side, and the loincloth before and behind
P.belt(1.35, .216, .180, CLOTH, None, wide=.130)
P.belt(1.30, .222, .186, HIDE, STUD, wide=.045, big=1.4)
for side in (1, -1):
    tabard(P, S, [(1.5, .110, .190), (.4, .122, .226), (-1.4, .124, .262), (-3.2, .104, .276)], lambda r, c: PALE if r == 1 else CLOTH, side=side, tip=.06, ragged=.04, n=5)
P.gem(P.at(1.35, .205, .080), (.040 * P.k, .036 * P.k, .036 * P.k), PALE, P.torso, 6)
for dx, dl in ((-.020, 1.9), (.030, 1.4)):
    a = P.at(1.25, .215 + dx * .3, .095)
    b = P.at(1.25 - dl, .250 + dx, .120)
    P.add([a + V(-.022, 0, 0) * P.k, a + V(.022, 0, 0) * P.k, a + V(0, .02, 0) * P.k, b + V(-.034, 0, 0) * P.k, b + V(.034, 0, -.02) * P.k, b + V(0, .02, .01) * P.k],
          [(0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5), (0, 1, 2), (3, 4, 5)], CLOTH, P.hang(1.4, -1.5, .7))
P.arms([G1, G2, G1], up=.112, mid=.118, elbow=.086, low=.096, to=.98)
P.bracers(HIDE, STUD, r=.124, a=.52, b=.94)
P.hands(G1, size=1.30)
# the shoulders: a cloth in the team's colour hangs out under thick leather plates with iron rims and studs
spots = shoulders(P, [(-.105, .172, .105, .190, HIDE), (.080, .168, .200, .170, CLOTH)], STUD, lean=.75, ang=1.42, flange=.022)
for side in ("Left", "Right"):
    at, w = spots[side]
    for u, a in ((-.02, -.85), (-.01, 0), (-.02, .85)):
        P.cone(at(u, a, .170), at(u + .01, a, .262), .032 * P.k, STUD, w, 5)
    g = [[at(u, 1.42 * (2 * i / 8 - 1), r) + V(0, 0, 0 if u < .2 else -.030 * (i % 2)) for i in range(9)] for u, r in ((.10, .150), (.19, .166), (.275, .160))]
    P.cloth(g, lambda r, c: V(0, 0, -.010), lambda r, c: PALE if (c + r) % 2 else CLOTH, DEEP, w)

P.head(G1, G2, jaw=1.26, cheek=1.12, brow=1.08, chin=.018, nose=.8, nose_wide=1.8, nose_col=G2)
glare(P, "d9731e")
brow_ridge(P, G3, wide=.118, cross=.018)
underjaw(P, G2, wide=.100, out=.044, long=.064, r=.019, tx=.064)
for x in (-.036, -.012, .012, .036):                                             # teeth between the tusks
    a = P.on_face(x, 1.512, .028)
    P.cone(a, a + V(0, -.004, .028) * P.hs, .012 * P.hs, BONE, "Head", 4)
P.ears("elf", G1, G3, size=.52)
P.patch([(-.080, 1.700), (-.064, 1.704), (-.044, 1.668), (-.056, 1.662)], .006, G3)              # an old scar over one eye
finish(P, 2.0, 1.85)
