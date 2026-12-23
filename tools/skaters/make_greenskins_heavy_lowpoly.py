"""The Greenskins' Barbarian, low poly (#503): the orc warlord in dark steel plate and a horned helm, tusks up out of a heavy jaw; the
team's tabard, cape and enamelled bands on his plates; the war cleaver. On mon_orc_warlord's skeleton. How: lowpoly_people.py, lowpoly_brutes.py.

    blender -b --factory-startup --python tools/skaters/make_greenskins_heavy_lowpoly.py
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lowpoly_brutes import *

P = Person("greenskins_heavy", "mon_orc_warlord")
PLATE, PLATE2, RIM = "5d6068", "4a4c54", "9a9da4"

P.legs(PLATE2, thigh=.122, knee=.092, calf=.092, low=.6)
P.boots(PLATE, sole="2c2a2e", top=.14, r=.098, cuff=("fold", RIM), foot=1.22, strap=CLOTH, buckle=None, toe=RIM)
P.knees(CLOTH, .092)
BODY = [(.1, .165, .140), (1, .196, .160), (2, .194, .158), (3, .236, .182), (3.8, .264, .192), (4.5, .262, .165), (4.95, .185, .122), (5.2, .105, .100)]
S = surface(BODY)
P.trunk(BODY, [PLATE2, PLATE2, PLATE, PLATE, PLATE, PLATE, RIM], 12)
P.neck(OLIVE3, .080)
P.cape(bottom=-4.6, wide=.300, top=4.6, start=.190, off=.200, ragged=.05)
tassets(P, [(1.5, .208, .172), (.6, .234, .198), (-.4, .258, .222), (-1.5, .272, .240)], (-38, -142, 0, 180, 45, 135), 19, [PLATE, PLATE2], RIM)
TAB = [(4.45, .088), (3.6, .110), (2.6, .108), (1.7, .100)]
tabard(P, S, TAB, CLOTH, off=.020)
tabard(P, S, [(1.7, .098, .186), (.4, .104, .222), (-1.4, .110, .262), (-3.0, .112, .280), (-3.5, .112, .282)], CLOTH, trim=GOLD, tip=.08)
# an axe-jawed skull on it
decal(P, S, 3.35, [(-.052, .046), (0, .062), (.052, .046), (.046, -.004), (.026, -.044), (-.026, -.044), (-.046, -.004)], .026, BONE)
for s in (1, -1):
    decal(P, S, 3.35, [(.012 * s, .010), (.036 * s, .024), (.034 * s, -.002), (.018 * s, -.008)], .031, INK)
    decal(P, S, 3.35, [(.044 * s, .050), (.084 * s, .088), (.066 * s, .034), (.050 * s, .024)], .026, BONE)
P.belt(1.75, .204, .170, DARK, GOLD, wide=.070, big=1.5)
P.arms([PLATE2, OLIVE, OLIVE2, OLIVE], up=.100, mid=.108, elbow=.084, low=.090, to=.98)
shoulders(P, [(-.095, .176, .075, .186, PLATE), (.045, .176, .150, .176, CLOTH), (.120, .162, .222, .160, PLATE)], RIM, flange=.034)
P.bracers(PLATE, CLOTH, r=.116, a=.26, b=.94)
P.hands(OLIVE, size=1.22)

P.head(OLIVE, OLIVE2, jaw=1.22, cheek=1.02, brow=1.0, chin=.012, nose=.9, nose_wide=1.7, nose_col=OLIVE2)
glare(P, "e2902a")
brow_ridge(P, OLIVE3)
underjaw(P, OLIVE2, wide=.092, long=.076, r=.019)
P.cap(PLATE2, z=1.60, out=1.10, nape=1.47)
c0 = -.028
P.hat([(0, c0, 1.652, .140, .146), (0, c0, 1.682, .142, .148), (0, c0, 1.735, .118, .124), (0, c0, 1.775, .064, .070), (0, c0, 1.786, .014, .014)], [RIM, PLATE, PLATE, PLATE2], n=10)
for s in (1, -1):                                                   # cheek plates
    P.loft([[P.h(x * s, y, z) for x, y in ((a, -.118), (a + .022, -.122), (a + .026, -.015), (a, -.015))] for z, a in ((1.665, .118), (1.585, .126), (1.490, .112))], PLATE, "Head")
rows = []                                                           # a crest over it and a nose guard
for y, z in ((-.196, 1.655), (-.176, 1.715), (-.110, 1.774), (-.028, 1.800), (.060, 1.778), (.120, 1.715), (.138, 1.640)):
    c, n = V(0, y, z), unit(V(0, y - c0, z - 1.60))
    rows.append([P.h(c + V(-.017, 0, 0) - n * .030), P.h(c + V(-.014, 0, 0)), P.h(c + V(.014, 0, 0)), P.h(c + V(.017, 0, 0) - n * .030)])
P.loft(rows, CLOTH, "Head")
P.loft([[P.h(x * w, y, z) for x, y in ((-1, -.150), (-1, y0), (1, y0), (1, -.150))] for z, w, y0 in ((1.672, .017, -.188), (1.620, .015, -.186), (1.566, .010, -.200))], RIM, "Head")
for s in (1, -1):                                                   # horns out of iron sockets
    P.gem(P.h(.132 * s, c0, 1.690), (.030 * P.hs, .040 * P.hs, .040 * P.hs), PLATE2, "Head", 6, (1, 0, 0))
    horn(P, [P.h(x * s, y, z) for x, y, z in ((.130, c0, 1.690), (.185, c0 - .006, 1.700), (.212, c0 - .012, 1.742), (.196, c0 - .022, 1.796))], .044 * P.hs, BONE)
finish(P, 2.2, 2.0)
cleaver("greenskins_heavy")
