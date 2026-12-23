"""The Greenskins' Bard, low poly (#503): a goblin jester, a floppy pointed cap with a long feather, a motley of the team's colour and
moss green in ragged points, a laced front, knee patches, a sly lopsided smile; his stick is a patched wooden lute hung with jester's
bells. How: lowpoly_people.py, lowpoly_goblins.py.

    blender -b --factory-startup --python tools/skaters/make_greenskins_bard_lowpoly.py
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lowpoly_goblins import *

P = Person("greenskins_bard", "greenskins_bard", size=1.08, head=.62)      # (the head's bone runs up into the cap)
SKIN_, SKIN2, FOLD, MOSS, MOSS2, HAIR, SUEDE = "5f9d44", "7cb354", "3f6d2e", "3f5636", "506a42", "3b3233", "a07a50"

sit_low(P)
P.legs(MOSS, thigh=.096, knee=.084, calf=.080, low=.42)
for side in ("Left", "Right"):                                      # hose under gathered breeches
    P.tube(P.limb(P.J[side + "Leg"], P.J[side + "Foot"], [(.30, .064), (.9, .056)]), MOSS2, P.leg(side), 7)
for side in ("Left", "Right"):
    P.tube(P.limb(P.J[side + "Leg"], P.J[side + "Foot"], [(.80, .064), (1.25, .064)]), "7a4a2c", P.leg(side), 7)
P.knees(SUEDE, .066)
P.boots("7a4a2c", top=.60, r=.074, cuff=("fold", SUEDE), strap=DARK, buckle=None, toe=MOSS2)
body = [(.8, .150, .120), (1.8, .138, .110), (2.9, .154, .120), (4.0, .176, .122), (4.7, .134, .096), (5.0, .080, .074)]
P.trunk(body, lambda f, m, n: CLOTH if (m[0] > 0) == (m[2] > P.z(2.9)) or m[1] > P.y(3) + .02 else MOSS2)
patch(P, body, [(3.9, .035), (3.8, .100), (3.1, .104), (3.0, .040)], MOSS2, P.torso, back=True)
patch(P, body, [(4.75, -.036), (4.75, .036), (2.1, .018), (2.1, -.018)], SUEDE, P.torso, .005)
for lv in (2.5, 3.1, 3.7, 4.3):
    for a in (1, -1):
        P.strap((lv - .22, -.034 * a), (lv + .22, .034 * a), front(body, lv, 0) + .009, "e6d3a4", .006)
skirt = [(1.6, .144, .116), (.4, .226, .178), (-1.2, .276, .220), (-2.0, .292, .234)]
P.skirt(skirt, lambda r, c: CLOTH if c % 2 else MOSS2, points=.095, most=.93)
P.belt(1.65, .150, .122, DARK, STEEL, wide=.052)
P.neck(SKIN_, .046)
P.mantle(.205, .168, .158, lambda r, c: MOSS2 if c % 2 else CLOTH, points=.060, top=5.05, low=3.95, C=14)
P.trunk([(4.7, .100, .090), (5.35, .088, .082), (5.38, .070, .064)], SUEDE, w=P.torso)                                    # the collar
rag_sleeve(P, [(-.38, .070), (-.02, .096), (.28, .106), (.52, .104)], (CLOTH, PALE), tear=.26)
P.arms(MOSS2, up=.062, mid=.070, elbow=.058, low=.056, to=.40)
P.bracers(SUEDE, "7a4a2c", r=.070, a=.30, b=.96)
P.hands(SKIN_, size=1.22)

P.head(SKIN_, SKIN2, jaw=.80, cheek=1.0, brow=1.0, chin=.026, nose=0)
nose(P, [(.004, 1.628, .011), (.028, 1.596, .015), (.062, 1.558, .019), (.074, 1.532, .015), (.030, 1.534, .012)], SKIN_, "8f9a4a")
P.eyes("f0c02a", None, size=1.08, lash="1f2a18", dx=.002)
for s, up in ((1, .016), (-1, -.006)):                              # one brow up, one down
    P.patch([(.018 * s, 1.630 + up * .3), (.022 * s, 1.645 + up * .3), (.062 * s, 1.664 + up), (.102 * s, 1.652 + up * .5), (.062 * s, 1.649 + up)], .012, HAIR)
P.patch([(-.026, 1.632), (-.024, 1.612), (-.054, 1.614), (-.094, 1.620), (-.092, 1.634), (-.056, 1.634)], .0145, SKIN2)          # that eye half shut
P.patch([(-.044, 1.504), (0, 1.505), (.040, 1.515), (.080, 1.550), (.056, 1.504), (.010, 1.490), (-.030, 1.496)], .0045, "3a1a18")
for x, z in ((.030, 1.512), (.052, 1.523)):
    P.patch([(x - .010, z), (x + .010, z + .006), (x + .001, z - .017)], .0085, EYE)
P.lock((0, -.150, 1.490), (0, -.186, 1.462), (.004, -.180, 1.420), .016, HAIR)                                                    # a tuft on his chin
ears(P, [(.100, .000, 1.585, .040, .046, .012), (.165, .012, 1.600, .044, .050, .020), (.235, .034, 1.622, .030, .030, .016), (.325, .060, 1.665, .004, .004, .002)], SKIN_, "a8784c")
P.cap(HAIR, z=1.640, out=1.06, nape=1.50)
for s in (1, -1):
    P.lock((.106 * s, -.050, 1.690), (.124 * s, -.080, 1.610), (.108 * s, -.106, 1.545), .022, HAIR)
# the cap: motley, its point flopping to his right with a bell; a brim turned up in points; the feather
q = P.hs
hat = [(0, -.022, 1.676, .140), (0, -.016, 1.745, .130), (-.006, .004, 1.815, .098), (-.030, .026, 1.880, .070), (-.082, .046, 1.925, .050), (-.150, .060, 1.900, .035), (-.200, .066, 1.830, .016)]
P.tube([tuple(P.h(x, y, z)) + (r * q, r * q) for x, y, z, r in hat], lambda f, m, n: CLOTH if (f // 8 + f % 8 // 4) % 2 else MOSS2, "Head", 8, .5)
b = []
for z, r in ((1.668, .132), (1.676, .158), (1.722, .186)):
    b.append([P.h(p + V(0, 0, (.018 if i % 2 else -.010) if z > 1.7 else 0)) for i, p in enumerate(ring((0, -.020, z), (1, 0, 0), (0, 1, 0), r, r * 1.02, 14, 0))])
P.cloth(b, lambda r, c: V(0, 0, .010) * q if r == 0 else (P.h(0, -.020, 1.72) - b[r][c]) * V(1, 1, 0) * .07, PALE, DEEP, "Head", wrap=True)
P.gem(P.h(-.208, .067, 1.800), (.024 * q, .022 * q, .022 * q), GOLD, "Head", 6)
feather(P, [(.135, -.040, 1.705, .006), (.180, -.020, 1.790, .024), (.240, .010, 1.860, .034), (.320, .045, 1.890, .036), (.385, .075, 1.860, .026), (.415, .090, 1.800, .003)], ("c9b23c", "8f9a34"))
P.done()

K = Stick("greenskins_bard", "greenskins_bard_stick")
WOOD, WOOD2, FACE, PEG, LEAF, CORD = "7d4527", "5f321d", "c08a50", "a9a49a", "4f7a38", "d9c79c"
K.shaft([(.954, .018, .010, -.004), (.935, .026, .013, -.002), (.835, .025, .013, 0), (.800, .0175, .0155), (.62, .0165, .0155), (.42, .0175, .0160), (.375, .022, .018, -.004)], [WOOD2, WOOD, WOOD2, WOOD, WOOD, WOOD])
K.shaft([(.395, .020, .018, -.004), (.350, .044, .030, -.007), (.290, .070, .042, -.010), (.225, .078, .046, -.011), (.170, .062, .040, -.010), (.128, .030, .022, -.006)], [WOOD, WOOD, WOOD2, WOOD, WOOD2], 8)     # its belly
for y in (1, -1):
    K.add([V(x, (.052 + d) * y, z) for d in (0, -.030) for x, z in ((-.030, .328), (.014, .328), (.050, .270), (.052, .215), (.026, .172), (-.046, .172), (-.074, .215), (-.072, .270))],
          [tuple(range(8)), tuple(range(8, 16))] + [(i, (i + 1) % 8, 8 + (i + 1) % 8, 8 + i) for i in range(8)], FACE, NONE)
    K.gem((-.011, .053 * y, .258), (.004, .022, .022), "2a1810", NONE, 8, (0, 1, 0), (0, 0, 1))
    K.add([V(x, (.054 + d) * y, z) for d in (0, -.01) for x, z in ((.012, .222), (.046, .230), (.040, .186), (.016, .182))], [(0, 1, 2, 3), (4, 5, 6, 7)] + [(i, (i + 1) % 4, 4 + (i + 1) % 4, 4 + i) for i in range(4)], TEAM, NONE)     # a patch
    K.add([V(x, (.056 + d) * y, z) for d in (0, -.01) for x, z in ((-.036, .204), (.012, .204), (.012, .194), (-.036, .194))], [(0, 1, 2, 3), (4, 5, 6, 7)] + [(i, (i + 1) % 4, 4 + (i + 1) % 4, 4 + i) for i in range(4)], WOOD2, NONE)
    for x in (-.018, -.004):
        K.tube([(x, .0575 * y, .200, .0018), (x * .7, .0585 * y, .335, .0018), (x * .5, .0195 * y, .420, .0018), (x * .5, .0170 * y, .930, .0018)], CORD, NONE, 3)
for z in (.858, .890, .922):                                        # pegs
    for s in (1, -1):
        K.gem((.036 * s, 0, z), (.014, .008, .011), PEG, NONE, 5, (1, 0, 0))
K.wrap(.790, .822, .0215, TEAM)
K.wrap(.430, .500, .0205, TEAM)
K.wrap(.700, .722, .0215, LEAF)
for x, z in ((-.054, .672), (.052, .668), (-.030, .640), (.028, .638)):                                                          # the jester's collar and its bells
    K.leaf((x * .22, .714), (x, z), .015, LEAF, .010)
    K.gem((x * 1.05, 0, z - .006), (.0105, .010, .010), GOLD, NONE, 5)
slab = [(-.024, .062, .142, .0165), (.012, .030, .118, .0165), (.055, .010, .092, .0150), (.100, .000, .072, .0125), (.143, .010, .056, .0095)]
K.blade(slab, WOOD)
for a, z in ((-.014, .0), (.034, .0), (.082, .0)):
    r = [np.interp(x, [s[0] for s in slab], [s[i] for s in slab]) for x in (a, a + .026) for i in (1, 2, 3)]
    K.tape([(a, r[0], r[1], r[2] * 1.12), (a + .026, r[3], r[4], r[5] * 1.12)], TEAM if a != .034 else CORD)
K.done()
