"""The Greenskins' Bulwark, low poly (#503): a fat old goblin warlock, his belly bare in the team's torn robe, moss on his shoulders, a long
nose over a grey beard, a rope belt, a battered hat with a skull at its tip; and his stick, a green crystal on crooked wood, the blade shod
with iron. The body's slices are make_greenskins_bulwark.py's. How: lowpoly_people.py, lowpoly_round.py.

    blender -b --factory-startup --python tools/skaters/make_greenskins_bulwark_lowpoly.py
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lowpoly_round import *

BELLY = [(.86, .36, .33, .30), (.93, .43, .43, .325), (1.03, .505, .545, .345), (1.16, .535, .590, .355), (1.29, .515, .540, .35), (1.41, .460, .445, .33),
         (1.52, .375, .335, .30), (1.61, .24, .215, .22), (1.68, .14, .15, .16)]
SKIRT = [(.30, .50, .44, .44), (.45, .47, .42, .41), (.65, .445, .405, .375), (.84, .43, .40, .345), (.96, .435, .425, .335), (1.03, .44, .43, .335)]
P = Round("greenskins_bulwark", "greenskins_bulwark", BELLY, up=.085, ahead=.012, drape=(.94, .60, .94, .5))
MOSS, MOSS2, UMBER, HEMP, HEMP2, GREY, GREY2 = "6f7a30", "8a9440", "6b5536", "cba96a", "a5834a", "b4b4ac", "8f9089"
PALEG = "b4cc84"

P.legs(UMBER, thigh=.125, knee=.110, calf=.095)
P.boots("6b4a2c", top=.32, r=.094, foot=1.28, strap=None, cuff=("fur", MOSS))

# his great bare belly, paler in front, a fold and a navel
N = 20
P.shell([(z, 0) for z in (.90, .97, 1.05, 1.16, 1.27, 1.38, 1.48, 1.57, 1.68)], lambda b, i: PALEG if (i < 4 or i > N - 5) and 0 < b < 5 else GREEN, P.torso, N)
P.gem(P.front(0, 1.085, -.004), (.010, .016, .030), GREEN3, P.torso, 6, (0, 0, 1))
for s in (1, -1):
    P.tube([tuple(P.front(x * s, z, .001)) + (r,) for x, z, r in ((.02, 1.375, .003), (.10, 1.352, .009), (.20, 1.362, .008), (.27, 1.395, .003))], GREEN, P.torso, 4)

# the skirt of rags, the coat open over the belly
rag = lambda j: (.075, -.02, .035, -.035)[j % 4]
P.shell([(.36, 0), (.58, .004), (.80, .004), (1.0, 0)], lambda b, i: {0: UMBER, 1: CLOTH}.get(i % 5, DEEP if i % 5 == 3 else CLOTH), n=20, wall=.026, jag=rag, body=SKIRT, inside="1e3f78", deep=.22)
gap = lambda z: float(np.interp(z, (.90, 1.10, 1.30, 1.45, 1.58, 1.70), (.92, 1.06, 1.02, .86, .62, .50)))
P.wrap(gap, lambda z: 2 * PI - gap(z), [(1.67, .030), (1.58, .030), (1.46, .028), (1.32, .026), (1.16, .026), (1.03, .026), (.955, .028)], lambda r, c: CLOTH if (c + r // 2) % 5 else DEEP, "1e3f78", n=17, thick=.022)
for a, z, g in ((2.3, 1.22, .034), (-1.35, 1.14, .034)):                              # patches sewn on
    q = [P.out(a + da, z + dz, g) for da, dz in ((-.13, -.06), (.12, -.075), (.14, .06), (-.11, .07))]
    c = sum(q) / 4
    P.add(q + [x * V(.95, .95, 1) for x in q], [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], UMBER, P.torso)
J = P.J
FORE = unit(J["LeftHand"] - J["LeftForeArm"])
CUFF = J["LeftHand"] - FORE * .03
P.sleeve([(.18, .02, 1.49, .19), (.34, .02, 1.49, .180), (.48, .03, 1.40, .156), (.616, .035, 1.295, .152)] + [tuple(CUFF - FORE * d) + (r,) for d, r in ((.16, .158), (.05, .168), (0, .176))],
         [CLOTH, CLOTH, CLOTH, CLOTH, PALE, DEEP], "1e3f78", 10, jag=.035)
P.arms(GREEN, up=.07, mid=.07, elbow=.068, low=.062, to=.98)
P.hands(GREEN, size=1.36)

# the mossy fur over his shoulders, open at the beard
M, C = [], 17
for k, (rx, zs, zf, zb, g) in enumerate(((.19, 1.73, 1.70, 1.76, -9), (.36, 1.745, 1.60, 1.69, .05), (.49, 1.655, 1.50, 1.56, .065), (.520, 1.545, 1.40, 1.42, .055))):
    row = []
    for j in range(C):
        a = .40 + (2 * PI - .80) * j / (C - 1)
        s, c = math.sin(a), math.cos(a)
        z = (zf if c > 0 else zb) + (zs - (zf if c > 0 else zb)) * abs(s) ** 1.6
        b = P.out(a, min(z, 1.68), max(g, 0))
        f = V(s * rx, -c * (.17 if k == 0 else rx * .72), 0)
        q = f if k == 0 or np.linalg.norm(f) > np.linalg.norm(b[:2]) else V(b[0], b[1], 0)
        row.append(V(q[0], q[1], z + ((-.050 if j % 2 else .022) if k == 3 else (.012 if (j + k) % 2 else -.010))))
    M.append(row)
P.cloth(M, lambda r, c: V(0, 0, -.026) + unit(V(0, 0, 0) - M[r][c] * V(1, 1, 0)) * .012, lambda r, c: MOSS2 if (r * 2 + c) % 3 == 0 else MOSS, "4c5522", P.draped, rough=1.8)

# the rope belt, two turns, its ends hanging, a wooden bead
for z, k in ((.925, 0), (.962, 1)):
    P.shell([(z - .022, .012), (z, .040), (z + .022, .012)], lambda b, i, k=k: HEMP if (i + k + b) % 2 else HEMP2, P.torso, 24)
for e in ([(-.13, .94, .024), (-.15, .84, .019), (-.150, .72, .018), (-.155, .64, .022), (-.156, .585, .032)], [(-.11, .94, .024), (-.085, .87, .019), (-.075, .78, .018), (-.078, .72, .022), (-.078, .665, .030)]):
    P.tube([tuple(P.front(x, z, .040, SKIRT if z < .9 else None)) + (r,) for x, z, r in e], [HEMP, HEMP2, HEMP, HEMP2], P.drape, 5)
P.gem(P.front(-.122, .945, .050), (.040, .032, .044), HEMP, P.torso, 6)

# the head: a scowl, a long drooping nose, big ears
P.head(GREEN, GREEN2, jaw=1.0, cheek=1.06, brow=.98, chin=.010, nose=0)
P.strand([(0, -.165, 1.915, .018), (0, -.208, 1.878, .025), (.004, -.256, 1.835, .036), (.006, -.266, 1.795, .029), (.006, -.258, 1.774, .012)], GREEN2, n=6)
for x in (.036, -.028):
    P.ball((x, -.220, 1.822), (.020, .024, .018), GREEN2, n=6, m=3)
P.eyes("e0a020", None, size=1.08, dx=.004)
P.ears("goblin", GREEN, "9a8a52", size=.86)
P.ball((.024, -.284, 1.845), (.012, .012, .012), "c9b67c", n=5, m=3)
P.strand([(.020, -.200, 1.926, .011), (.062, -.198, 1.952, .019), (.112, -.172, 1.976, .017), (.176, -.125, 1.996, .004)], GREY, both=True)
P.ball((0, .040, 1.86), (.165, .150, .130), GREY2, n=9)
for i, r in enumerate(([(.125, .02, 1.94, .040), (.172, .03, 1.81, .046), (.196, .02, 1.71, .036), (.250, -.01, 1.60, .004)], [(.10, .10, 1.92, .060), (.140, .12, 1.80, .060), (.165, .14, 1.68, .040), (.235, .17, 1.58, .004)],
                       [(.03, .14, 1.92, .060), (.045, .18, 1.79, .066), (.055, .22, 1.66, .048), (.075, .275, 1.53, .004)])):
    P.strand(r, GREY if i % 2 else GREY2, both=True)
for r, c, two in (([(.10, -.08, 1.76, .044), (.140, -.175, 1.65, .056), (.158, -.270, 1.55, .042), (.160, -.340, 1.46, .003)], GREY2, True),
                  ([(.05, -.13, 1.71, .050), (.078, -.240, 1.61, .068), (.090, -.350, 1.50, .056), (.080, -.440, 1.38, .003)], GREY, True),
                  ([(0, -.15, 1.70, .050), (0, -.270, 1.61, .082), (-.010, -.385, 1.49, .070), (.004, -.460, 1.39, .042), (.024, -.520, 1.28, .003)], GREY2, False)):
    P.strand(r, c, both=two, n=6)
P.strand([(.006, -.226, 1.776, .016), (.045, -.222, 1.768, .028), (.094, -.200, 1.725, .025), (.126, -.215, 1.64, .004)], "cfcfc7", both=True)

# the hat: ragged, patched, a rope round it, the point hanging with a little skull
tear = lambda a: .400 + .018 * math.sin(2 * a + 1) - (.055 if int(round(a / (2 * PI / 18))) % 3 == 1 else 0)
P.disc((0, 0, 2.010), (1, 0, -.10), (0, 1, -.176), tear, lambda q, a: .010 - .32 * q * q + q * .16 * math.cos(2 * a + .4) * step(.1, .38, q), (.32, .62, 1), lambda r, c: DEEP if r == 1 and c % 3 == 1 else CLOTH,
       DEEP, n=18, thick=.022)
P.tube([(0, .005, 1.995, .180), (.003, .015, 2.06, .158), (.020, .03, 2.15, .124), (.058, .04, 2.235, .092), (.115, .035, 2.295, .068), (.188, .015, 2.295, .050), (.240, -.005, 2.235, .036),
        (.270, -.028, 2.125, .010)], [CLOTH, CLOTH, DEEP, CLOTH, CLOTH, DEEP, CLOTH], "Head", 9)
for z, r, c in ((2.028, .186, HEMP), (2.056, .177, HEMP2)):
    P.tube([(0, .006, z - .013, r - .006), (0, .008, z, r + .010), (0, .012, z + .013, r - .010)], c, "Head", 9)
q = [(-.105, -.110, 2.10), (-.035, -.142, 2.09), (-.028, -.112, 2.17), (-.088, -.088, 2.175)]
P.add([V(*x) for x in q] + [V(*x) + V(.01, .03, -.01) for x in q], [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], MOSS, "Head")
s = V(.274, -.040, 2.070)
P.ball(s, (.046, .046, .044), BONE, n=8, m=4)
P.tube([tuple(s + V(0, -.020, -.030)) + (.026,), tuple(s + V(0, -.022, -.062)) + (.020,)], BONE, "Head", 5)
for x in (.019, -.019):
    P.gem(s + V(x, -.043, -.006), (.012, .010, .012), INK, "Head", 5)
P.done()

K = Stick("greenskins_bulwark", "greenskins_bulwark_stick")
K.end(.062)
WOOD, WOOD2, GLOW, GLOW2 = "6a472b", "4f3422", "58c94a", "9cf07c"
K.shaft([(.815, .020), (.775, .016), (.70, .0165), (.58, .0165), (.47, .016)], [WOOD2, WOOD, TEAM, TEAM])
K.shaft([(.475, .017), (.42, .018, .017, .012), (.355, .019, .018, -.010), (.30, .020, .018, .004), (.22, .022, .017, .002), (.12, .026, .015, .002), (.055, .027, .013, .010)], [WOOD, WOOD2, WOOD, WOOD2, IRON, IRON])
for z0, z1, r in ((.735, .757, .0195), (.460, .482, .0205), (.560, .575, .0185)):
    K.wrap(z0, z1, r, TAN)
K.shaft([(.305, .023, .021), (.235, .026, .021)], TAN)
K.shaft([(.862, .034, .030), (.835, .037, .032), (.795, .019, .018)], [WOOD, WOOD2])
K.gem((.002, 0, .880), (.063, .034, .030), lambda f, m, n: GLOW2 if f % 3 == 0 else GLOW, NONE, 6, (.08, 0, 1))
for a in (.2, 2.3, 4.2):
    K.tube([(math.cos(a) * r, math.sin(a) * r, z, w) for r, z, w in ((.026, .832, .012), (.044, .862, .010), (.042, .895, .003))], BONE, NONE, 4)
K.lay([(-.022, .040, .135, .0135), (.020, .010, .112, .0140), (.066, .000, .088, .0125), (.108, .002, .078, .0110), (.139, .014, .062, .0080)], 45)      # (#512: flat on the ice)
K.blade([(-.022, .040, .135, .0135), (.020, .010, .112, .0140), (.066, .000, .088, .0125), (.108, .002, .078, .0110), (.139, .014, .062, .0080)], WOOD)
K.blade([(-.024, .072, .140, .0155), (.018, .062, .118, .0160), (.064, .052, .094, .0145), (.104, .048, .084, .0130), (.128, .050, .074, .0105)], IRON)
for x, z, l in ((.060, .088, .040), (.098, .080, .034)):
    K.leaf((x, z), (x + .008, z + l), .011, BONE, .010)
K.lay(None)
for z in (.205, .15):
    K.leaf((-.022, z), (-.050, z + .012), .010, IRON, .010)
K.lay([(-.022, .040, .135, .0135), (.020, .010, .112, .0140), (.066, .000, .088, .0125), (.108, .002, .078, .0110), (.139, .014, .062, .0080)], 45)
for x, z, r in ((.030, .036, .011), (.062, .026, .013), (.094, .026, .010)):
    K.gem((x, 0, z), (r, .030, r), GLOW2, NONE, 4, (.4, 0, 1))
K.done()
