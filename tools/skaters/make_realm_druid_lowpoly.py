"""The Realm Druid, low poly (#503): a tanned elf with long dark hair in a hooded cloak of earth-brown cloth, its hem, lining and
shoulder edge the team's, small antlers through the hood; a crossed tunic in the team's colour with bark-tan trim. His stick:
birch with a vine up it and an antler for a blade. How: lowpoly_people.py.

    blender -b --factory-startup --python tools/skaters/make_realm_druid_lowpoly.py
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lowpoly_people import *

P = Person("realm_druid", "body_elf_m")
EARTH, EARTH2, BARK, BARK2, GREY = "74502f", "85603b", "d0b48a", "b3956a", "5c5652"
TANNED, FLUSH, HAIR, HAIR2, LEAF, LEAF2 = "d39b68", "bd7f52", "332826", "463733", "6f9a3a", "547a2c"


def under(drop, *a, **more):
    """A mantle under the one over it, `drop` lower: its edge shows (less at the shoulders, or the sleeves come through)."""
    P.cloth = lambda grid, *b, **c: Low.cloth(P, [[p - V(0, 0, (.012 + drop * max(0, 1 - abs(p[0]) / (a[0] * P.k)) ** .5) * P.k) for p in r] for r in grid], *b, **c)
    P.mantle(*a, **more)
    del P.cloth


P.legs(GREY, thigh=.096, knee=.074, calf=.072, low=.5)
P.boots(LEATHER, top=.30, r=.078, cuff=("fold", DARK))
P.trunk([(.1, .118, .098), (1, .144, .112), (2, .126, .100)], GREY)
P.trunk([(1.6, .138, .108), (2.5, .140, .112), (3.4, .162, .124), (4.2, .170, .116), (4.8, .126, .086), (5.05, .062, .058)], CLOTH)
P.neck(TANNED)
P.strap((4.95, -.070), (3.3, .060), (.080, .120, .134, .138, .134), BARK, .026)             # crossed over, right under left
P.strap((4.95, .070), (2.0, -.096), (.084, .128, .138, .134, .112), BARK, .026)
g = P.skirt([(1.8, .140, .110), (.9, .178, .146), (-.5, .212, .186), (-1.1, .222, .196)], lambda r, c: BARK if r == 2 else (CLOTH if (c // 2) % 2 else PALE), DEEP, points=.012, gap=2)
P.belt(2.0, .150, .120, BARK, None, wide=.120)                                        # the sash, a belt over it
P.belt(2.0, .156, .126, LEATHER, GOLD, wide=.044)
P.flap([(1.6, .034, .158), (.2, .040, .200), (-.9, .044, .212), (-1.0, .044, .212)], BARK2, BARK, tip=.04)
P.arms([CLOTH, CLOTH, CLOTH, CLOTH, TANNED], up=.062, mid=.072, elbow=.052, low=.050, to=.98)
for side in ("Left", "Right"):                                       # wide sleeves to the elbow
    sh, el, wr = P.al[side][:3]
    P.tube(P.limb(sh, el, [(.10, .070), (.60, .086), (.90, .096)]), CLOTH, P.arm(side), 8)
    P.tube(P.limb(sh, el, [(.80, .095), (1.02, .104), (1.00, .070)]), [BARK, DEEP], P.arm(side), 8)
P.bracers(LEATHER, None, r=.056, a=.50, b=.94)
P.hands(TANNED)

# the cloak
P.cape(bottom=-3.9, wide=.330, start=.170, off=.150, col=lambda r, c: (CLOTH if c % 2 else PALE) if r >= 3 else (EARTH if c % 2 else EARTH2), ragged=.055)
P.mantle(.292, .186, .188, points=.050, top=5.2, low=3.75, col=lambda r, c: EARTH if (r + c) % 2 else EARTH2, C=16)
under(.045, .325, .206, .208, points=.055, top=5.1, low=3.35, C=16)
P.gem(P.at(4.45, 0, .172), V(.040, .014, .030) * P.k, LEAF, "Spine", 6)                 # its clasp: a leaf
P.hood(EARTH, CLOTH, "1e3f78", point=(0, .238, 1.640), size=1.04)
for s in (1, -1):                                                    # antlers out of it
    a, b, c = P.h(.074 * s, -.040, 1.780), P.h(.140 * s, -.030, 1.880), P.h(.128 * s, -.050, 1.985)
    q = P.hs
    P.tube([tuple(a) + (.017 * q,), tuple(b) + (.013 * q,), tuple(c) + (.002 * q,)], [BARK2, BONE], "Head", 5)
    P.cone(b, P.h(.212 * s, -.040, 1.930), .011 * q, BONE, "Head", 4)
    P.cone(P.h(.112 * s, -.034, 1.835), P.h(.080 * s, -.080, 1.890), .009 * q, BONE, "Head", 4)
    for dx, dz, col in ((.034, .012, LEAF), (-.012, -.026, LEAF2)):       # and leaves at their foot
        o = V(.078, -.060, 1.776)
        t = o + V(dx * 2.2, -.030, dz * 1.6 + .006)
        P.lock(o * V(s, 1, 1), (o * .5 + t * .5 + V(0, -.012, .012)) * V(s, 1, 1), t * V(s, 1, 1), .018, col)

P.head(TANNED, FLUSH, jaw=.86, cheek=.96, chin=.010, nose=1.5)
P.eyes("5f9a3c", HAIR, size=.86, angry=.006, brow_big=1.5)
P.mouth("9a5238", wide=.95)
P.cap(HAIR, z=1.640, out=1.05)
for s in (1, -1):                                                    # long hair, parted, down out of the hood
    P.lock((.012 * s, -.122, 1.748), (.070 * s, -.148, 1.715), (.114 * s, -.120, 1.630), .030, HAIR if s > 0 else HAIR2)
    P.lock((.106 * s, -.096, 1.680), (.124 * s, -.116, 1.570), (.112 * s, -.130, 1.440), .026, HAIR2)
    P.lock((.108 * s, -.128, 1.470), (.104 * s, -.236, 1.385), (.080 * s, -.272, 1.270), .030, HAIR, lambda p: mix({"Spine": 1.0}, {"Head": 1.0}, step(P.h(0, 0, 1.40)[2], P.h(0, 0, 1.50)[2], p[2])))
P.done()

K = Stick("realm_druid", "realm_druid_stick")
BIRCH, BIRCH2, NICK, ANT, ANT2 = "dcd6c6", "c6bfad", "4b423a", "e6d8b4", "c4b186"
K.shaft([(.952, .020), (.925, .030, .024), (.895, .017)], [BIRCH2, BIRCH])
K.shaft([(.895, .0155), (.62, .0150), (.44, .0165, .0165, .003), (.30, .0170, .0170, -.002), (.17, .022, .017), (.105, .026, .016, .004), (.060, .020, .013, .014)], [BIRCH, BIRCH2, BIRCH, BIRCH2, BIRCH, ANT2])
for z, s in ((.560, 1), (.500, -1), (.385, 1), (.345, -1), (.255, 1)):       # the birch's dark nicks
    K.gem((.006 * s, -.0165 * s, z), (.004, .003, .011), NICK, NONE, 4)
K.wrap(.640, .860, .0185, TEAM)                                      # the grip: cloth
vine = [(.024 * math.cos(t * 5.2), .023 * math.sin(t * 5.2), .905 - .74 * t / 8, .0048) for t in np.arange(0, 8.1, .28)]
K.tube(vine, "5c7d33", NONE, 4)
for a, b in (((.014, .585), (.070, .632)), ((-.014, .560), (-.062, .598)), ((.018, .300), (.066, .338)), ((-.016, .275), (-.060, .322)), ((.020, .165), (.066, .186)), ((-.018, .182), (-.060, .206))):
    a, b = V(a[0], 0, a[1]), V(b[0], 0, b[1])
    K.tube([tuple(a) + (.004,), tuple(a * .5 + b * .5) + (.003,)], "5c7d33", NONE, 4)
    for q, col in ((b, "6f9a3a"), (a * .45 + b * .55 + V(0, 0, .024), "547a2c")):
        K.gem(q, (.026, .004, .013), col, NONE, 4, b - a if q is b else (0, 0, 1))
K.blade([(-.012, .062, .122, .014), (.030, .036, .098, .0130), (.075, .014, .066, .0115), (.125, .001, .042, .0090), (.165, .000, .028, .0065), (.191, .009, .016, .0030)], [ANT2, ANT, ANT, ANT, BONE])
for path in ([(.034, .076, .013), (.070, .104, .009), (.112, .116, .001)], [(.092, .040, .011), (.126, .064, .008), (.164, .070, .001)], [(-.004, .096, .012), (-.036, .112, .009), (-.060, .150, .001)]):
    K.tube([(x, 0, z, r * .8, r) for x, z, r in path], [ANT, BONE], NONE, 5, 0)
K.done()
