"""The Greenskins' Ranger, low poly (#503): a lean orc huntress with a black mohawk that ends in a braid, small tusks and a white stripe
of warpaint; a jerkin and a cloak in the team's colour, both trimmed with white fur, the hood down round her shoulders, a quiver on
her back; and her bow-stick of dark wood with horns and black feathers at the grip. How: lowpoly_people.py.

    blender -b --factory-startup --python tools/skaters/make_greenskins_ranger_lowpoly.py
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lowpoly_people import *

P = Person("greenskins_ranger", "body_orc_f")
SKIN_, LIGHT, DIM = "6fae4c", "86c262", "578c3a"
HAIR, HAIR2, TROUSER, WRAP, WRAP2 = "2a2427", "40363a", "4a4340", "ece2cc", "d2c4a6"
k = P.k


def under(drop, *a, **more):
    """A mantle under the one over it, `drop` lower: its edge shows (less at the shoulders)."""
    P.cloth = lambda grid, *b, **c: Low.cloth(P, [[p - V(0, 0, (.012 + drop * max(0, 1 - abs(p[0]) / (a[0] * P.k)) ** .5) * P.k) for p in r] for r in grid], *b, **c)
    P.mantle(*a, **more)
    del P.cloth



P.legs(TROUSER, thigh=.110, knee=.080, calf=.078, low=.5)
P.boots("5d3a24", top=.28, r=.086, cuff=("fold", LEATHER))
P.trunk([(.1, .128, .104), (1, .158, .122), (2, .130, .104)], TROUSER)
P.trunk([(1.5, .146, .116), (2.3, .136, .110), (3.3, .164, .136), (4.2, .176, .124), (4.75, .140, .092)], [CLOTH, CLOTH, PALE, CLOTH])
P.trunk([(4.5, .140, .100), (4.9, .104, .080), (5.1, .064, .060)], SKIN_)
P.neck(SKIN_, .056)
for s in (1, -1):                                                    # the white fur at her neck, a V
    P.strap((4.95, .098 * s), (3.75, -.004 * s), (.082, .112, .128, .138, .142), FUR, .020)
P.skirt([(1.7, .150, .118), (.7, .198, .162), (-.9, .224, .194), (-1.4, .232, .202)], lambda r, c: FUR if r == 2 else (CLOTH if (c // 2) % 2 else PALE), DEEP, points=.020)
P.belt(1.55, .174, .140, LEATHER, STEEL, wide=.074, big=1.1)
P.flap([(1.5, .024, .176), (.3, .022, .200), (-.4, .020, .208)], "5d3a24", tip=.03)
P.pouch(.9, -.150, .110)
P.arms(SKIN_, up=.070, mid=.084, elbow=.062, low=.064, to=.98)
P.bracers(WRAP, None, r=.072, a=.40, b=.96)
for side in ("Left", "Right"):
    el, wr = P.al[side][1:3]
    for t, r in ((.56, .073), (.78, .066)):
        P.tube(P.limb(el, wr, [(t - .03, r), (t + .03, r * .98)]), WRAP2, P.arm(side), 7)
P.hands(SKIN_)

# the cloak, its hood down behind her neck
P.cape(bottom=-2.4, wide=.290, start=.165, off=.150, hem=FUR, ragged=.050)
P.mantle(.272, .160, .180, points=.040, top=5.0, low=4.1, col=lambda r, c: CLOTH if (r + c) % 2 else "2b67b8")
under(.040, .305, .182, .200, points=.050, top=4.9, low=3.8, col=FUR, lining=WRAP2, C=16)
rows = []
for i, (z, rx, ry, back) in enumerate(((4.75, .150, .110, .02), (5.05, .176, .120, .10), (5.45, .168, .112, .12), (5.62, .138, .096, .09), (5.30, .110, .080, .05), (4.9, .085, .070, .01))):
    rows.append([p + V(0, back * k * max(0, (p[1] - P.y(5)) / (ry * k)), .42 * (p[1] - P.y(5)) - .012 * k) for p in P.ring(z, rx, ry, 10, .5 * (i % 2))])
P.loft(rows, [CLOTH, PALE, FUR, DEEP, "1e3f78"], lambda p: "Spine" and {"Spine": .8, "neck": .2}, rough=1.4)

# the quiver, its arrows over her right shoulder
m = V(0, P.y(3), 0)
q0, q1 = m + V(.120, .262 * k, P.z(.9)), m + V(-.165, .270 * k, P.z(4.35))
Q = unit(q1 - q0)
at = lambda t, r: tuple(q0 + (q1 - q0) * t) + (r * k, r * k)
P.tube([at(0, .040), at(.06, .056), at(.80, .066), at(1.0, .072)], ["5d3a24", LEATHER, LEATHER], "Spine", 6, 0)
for t, r, col in ((.14, .064, TAN), (.62, .070, TAN), (.97, .082, FUR)):
    P.tube([at(t - .035, r), at(t + .035, r)], col, "Spine", 6, 0)
side = unit(np.cross(Q, V(0, 1, 0)))
for i, (u, v, ln) in enumerate(((-.030, -.018, .130), (.028, -.022, .160), (.002, .026, .185))):
    b = q1 + side * u + V(0, v, 0) - Q * .03
    e = b + Q * ln
    P.tube([tuple(b) + (.0075,), tuple(e) + (.0075,)], TAN, "Spine", 4)
    for j in range(3):                                               # black feathers
        o = side * math.cos(j * 2.094 + i) + V(0, 1, 0) * math.sin(j * 2.094 + i)
        t = np.cross(Q, o) * .004
        F = (e - Q * .090, e - Q * .070 + o * .030, e + Q * .010 + o * .032, e - Q * .012)
        P.add([p + d for p in F for d in (t, -t)], [(0, 2, 4, 6), (1, 3, 5, 7), (0, 1, 3, 2), (2, 3, 5, 4), (4, 5, 7, 6), (6, 7, 1, 0)], HAIR2 if i != 1 else FUR, "Spine", rough=.6)

P.head(SKIN_, LIGHT, jaw=1.14, cheek=1.02, brow=.98, chin=.014, nose=.85, nose_wide=1.35, nose_col=LIGHT)
P.eyes("e8b21c", HAIR, size=.94, angry=.014, brow_big=1.5)
P.mouth("3f5f2c", wide=1.25, z=1.508)
P.tusks(x=.032, z=1.503, long=.044, r=.0125)
P.ears("elf", SKIN_, LIGHT, size=.50)
for s in (1, -1):                                                    # warpaint, a stripe down each cheek
    P.patch([(.058 * s, 1.572), (.078 * s, 1.574), (.072 * s, 1.528), (.062 * s, 1.530)], .004, WHITE)
P.cap(DIM, z=1.690, out=1.012, tall=.92)                              # the sides shaven
crest = []
for i, (y, z, up, wide) in enumerate(((-.150, 1.690, .030, .026), (-.130, 1.735, .062, .044), (-.085, 1.756, .080, .052), (-.035, 1.764, .064, .054), (.015, 1.760, .078, .054), (.060, 1.738, .060, .052), (.098, 1.690, .052, .048), (.108, 1.630, .036, .036))):
    a = min(1.45, max(-.8, (y + .03) * 11))
    d = V(0, math.sin(a), math.cos(a))
    c = V(0, y, z)
    crest.append([P.h(p) for p in (c - d * .03 + V(wide, 0, 0), c + d * up * .6 + V(wide * .8, 0, 0), c + d * up, c + d * up * .6 - V(wide * .8, 0, 0), c - d * .03 - V(wide, 0, 0))])
P.loft(crest, lambda f, m, n: HAIR2 if (f // 5) % 2 else HAIR, "Head", rough=1.6)
loose = lambda p: mix({"Spine": 1.0}, {"Head": 1.0}, step(P.h(0, 0, 1.44)[2], P.h(0, 0, 1.60)[2], p[2]))
P.braid([(0, .140, 1.640, .044), (.006, .172, 1.590, .046), (.004, .200, 1.540, .046), (.012, .226, 1.490, .044), (.028, .250, 1.440, .040), (.044, .268, 1.392, .036), (.056, .280, 1.310, .030)], HAIR, HAIR2, tie=BONE, w=loose)
P.done()

# ================================================================ the bow-stick: the bone and horn of the original on the same plan
K = Stick("greenskins_ranger", "orc_bow_stick")
WOOD, WOOD2, HIDE, HIDE2 = "6b412a", "4d2d1f", "cbb894", "ab9670"


def limb(rows, col, n=6):
    """rows (x, z, half-width, half-thickness)."""
    K.tube([(x, 0, z, t * 1.15, w * 1.2) for x, z, w, t in rows], col, NONE, n, 0)


limb([(.002, .520, .015, .014), (.004, .560, .019, .016), (.018, .605, .024, .018), (.014, .650, .018, .016), (.002, .690, .019, .016), (-.028, .714, .016, .014),
      (-.066, .716, .012, .012), (-.092, .728, .011, .011), (-.107, .747, .004, .005)], [WOOD, WOOD, WOOD2, WOOD, WOOD, WOOD2, WOOD, WOOD2])
limb([(.002, .440, .015, .014), (.004, .385, .019, .016), (.016, .310, .021, .017), (.010, .230, .018, .016), (.0, .155, .021, .016), (.006, .080, .026, .014), (.020, .040, .022, .012)], [WOOD, WOOD2, WOOD, WOOD, WOOD2, WOOD])
limb([(.002, .425, .0175, .0165), (.002, .535, .0175, .0165)], TEAM)
for z in (.430, .478, .528):
    limb([(.002, z - .007, .021, .020), (.002, z + .007, .021, .020)], HIDE)
for z, up in ((.560, .040), (.405, -.036)):                            # two horns, off the front of the grip
    K.tube([(.012, 0, z, .013), (.052, 0, z + up * .15, .010), (.078, 0, z + up, .0012)], [HIDE2, BONE], NONE, 5, 0)
for x, z, c in ((.088, .500, "2f2a2e"), (.094, .474, "453d42"), (.082, .450, "2f2a2e")):      # black feathers between them
    K.leaf((.030, .478 + (z - .474) * .4), (x + .020, z - .020), .020, c, .006)
limb([(.0, .190, .024, .019), (.0, .165, .025, .019)], HIDE)
limb([(-.010, .128, .013, .012), (-.030, .098, .010, .010), (-.034, .062, .002, .002)], [BONE, BONE])      # the spur the string is tied to
slab = [(.004, .030, .104, .0150), (.045, .010, .086, .0135), (.100, .000, .074, .0120), (.140, .006, .066, .0090)]
K.blade(slab, WOOD2)
K.tape([(.026, .0195, .0945, .0143), (.060, .0072, .0825, .0131)], HIDE)
K.tape([(.064, .0066, .0815, .0129), (.092, .0014, .0757, .0122)], TEAM)
K.tape([(.096, .0007, .0748, .0121), (.118, .0027, .0704, .0106)], HIDE2)
at_ = len(K.tris)
K.tube([(-.094, 0, .722, .0030), (-.074, 0, .520, .0030), (-.052, 0, .310, .0030), (-.026, 0, .096, .0030)], "ffffff", NONE, 4)
K.string[at_:] = [True] * (len(K.tris) - at_)
K.done()
