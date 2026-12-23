"""The Greenskins' Druid, low poly (#503): a stout frog man under a lily pad, bulging amber eyes over a wide mouth, in the team's hood and
woven poncho, gourds and pouches at his reed belt; and his stick, gnarled swamp wood with moss, mushrooms, a glowing eye and a tangle of
roots for a blade (the Greenskins' penguin carries the same: saved for both). The body's slices are make_greenskins_druid.py's.
How: lowpoly_people.py, lowpoly_round.py.

    blender -b --factory-startup --python tools/skaters/make_greenskins_druid_lowpoly.py
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lowpoly_round import *

BODY = [(.70, .37, .335, .285), (.80, .405, .390, .305), (.90, .435, .430, .315), (1.0, .440, .415, .315), (1.09, .415, .355, .30), (1.17, .35, .285, .27),
        (1.25, .25, .215, .22), (1.31, .19, .18, .18)]
SKIRT = [(.36, .405, .365, .345), (.50, .395, .365, .325), (.66, .380, .355, .295), (.80, .385, .365, .295), (.86, .39, .37, .30)]
P = Round("greenskins_druid", "greenskins_druid", BODY, p=2.2, drape=(.72, .50, .90, .4))
FROG, FROG2, THROAT, HIDE, RAG, RAG2, MOSS, REED, REED2 = "86a045", "9bb556", "d3d198", "7a4528", "8a785f", "6f604b", "7f8f34", "d2ae62", "a98242"
AMBER, PAD, PAD2, VEIN = "f0ae28", "5d8c2f", "6e9d38", "b2d060"

P.legs(FROG, thigh=.130, knee=.118, calf=.105, low=.12)
P.boots(LEATHER, top=.02, r=.128, foot=1.50, strap=DARK, buckle=None, cuff=("fold", TAN))

# a skirt of rags, the woven poncho, its point front and back
P.shell([(.42, 0), (.55, 0), (.68, 0), (.84, 0)], lambda b, i: RAG if i % 3 else RAG2, n=18, wall=.024, jag=lambda i: (.055, -.03, .015)[i % 3], body=SKIRT, inside=DARK, deep=.14)
weave = lambda b, i: PALE if (b + i) % 2 else CLOTH
for back in (False, True):
    P.strip([(.82, 0, .200, .030), (.72, 0, .160, .034), (.62, 0, .105, .038), (.52, 0, .040, .040)], lambda r, c: HIDE if r == 2 else (PALE if (r + c) % 2 else CLOTH), DEEP, back=back, tip=.05, body=SKIRT)
P.shell([(.76, .004), (.83, .006), (.90, .008), (.97, .008), (1.04, .008), (1.11, .008), (1.18, .008), (1.27, .004)], weave, P.torso, 20)
# short sleeves, bound with hide
P.sleeve([(.17, .01, 1.10, .180), (.30, .01, 1.105, .172), (.375, .014, 1.055, .160), (.450, .019, 1.000, .158), (.505, .022, .960, .166), (.530, .024, .940, .172)],
         [CLOTH, PALE, CLOTH, PALE, HIDE], "1e3f78", 10, jag=.018, deep=.10)
# the hood's collar, torn, split at the throat and laced (it goes with the arms less than a mantle: its back would come up through the pad)
shoulders = lambda p: mix({"Spine": 1.0}, P.draped(p), .55)
M, C = [], 19
for k, (rx, zs, zf, zb, g) in enumerate(((.19, 1.315, 1.290, 1.33, -9), (.33, 1.300, 1.235, 1.27, .030), (.445, 1.185, 1.130, 1.120, .045))):
    row = []
    for j in range(C):
        a = .03 + (2 * PI - .06) * j / (C - 1)
        s, c = math.sin(a), math.cos(a)
        zm = zf if c > 0 else zb
        z = zm + (zs - zm) * abs(s) ** 1.6
        f, b = V(s * rx, -c * (.18 if k == 0 else rx * .80), 0), P.out(a, z, max(g, 0)) * V(1, 1, 0)
        row.append((f if k == 0 or np.linalg.norm(f) > np.linalg.norm(b) else b) + V(0, 0, z + ((-.055 if j % 2 else .022 if c > 0 else -.020) if k == 2 else 0)))
    M.append(row)
P.cloth(M, lambda r, c: V(0, 0, -.020) + unit(M[r][c] * V(-1, -1, 0)) * .010, lambda r, c: DEEP if (c + r) % 3 else CLOTH, "1e3f78", shoulders)
for z in (1.165, 1.195):
    a, b = P.front(-.055, z - .008, .058), P.front(.055, z + .008, .058)
    P.tube([tuple(a) + (.010,), tuple(b) + (.010,)], REED, "Spine", 5)
for a, z in ((2.5, 1.20), (-2.7, 1.17), (1.0, 1.20)):                                  # moss on it
    q = P.out(a, z, .075)
    P.gem(q, (.018, .050, .040), MOSS, P.draped, 6, q * V(1, 1, 0) + V(0, 0, .12))

# the belt of bound reeds, a sheaf across its front
for z, c in ((.752, HIDE), (.776, REED), (.798, REED2), (.820, REED), (.843, HIDE)):
    P.shell([(z - .013, .020), (z, .036), (z + .013, .020)], c, P.torso, 12)
for i in range(5):
    x = (i - 2) * .019
    q = [P.front(x * f, z, g) for f, z, g in ((1.7, .872 - .008 * (i % 2), .030), (.8, .800, .056), (1.8, .665 + .018 * (i % 3), .050))]
    P.tube([tuple(p) + (.0125,) for p in q], REED if i % 2 else REED2, P.drape, 4)
q = P.front(0, .798, .060)
P.tube([tuple(q + V(x, y, 0)) + (.034, .018) for x, y in ((-.058, .012), (0, 0), (.058, .012))], REED, P.torso, 6, side=(0, 0, 1))
# hung from it: two gourds, two pouches
for x, z, r, c in ((-.285, .610, .060, "cf9536"), (-.190, .560, .054, "b87d2c"), (.200, .600, .052, "7f8f3c"), (.315, .625, .048, "8a4a3a")):
    q = P.front(x, z, .070, SKIRT)
    stiff = lambda p, w=P.drape(q): dict(w)                              # (one weight all over: they swing, not stretch)
    P.ball(q, (r, r * .92, r), c, stiff, 6, 3)
    if x < 0:
        P.tube([tuple(q + V(0, 0, r * .7)) + (r * .58,), tuple(q + V(0, 0, r * 1.45)) + (r * .54,), tuple(q + V(0, 0, r * 2.0)) + (r * .20,)], c, stiff, 6)
    else:
        P.tube([tuple(q + V(0, 0, r * .8)) + (r * .45,), tuple(q + V(0, 0, r * 1.5)) + (r * .80,)], c, stiff, 6)
    P.tube([tuple(q + V(0, 0, r)) + (.009,), tuple(P.front(x * .95, .765, .030)) + (.009,)], DARK, stiff, 4)

# bare warty arms, webbed hands of three round-tipped fingers
P.arms([FROG, FROG, FROG2, FROG, FROG2, FROG], up=.128, mid=.124, elbow=.112, low=.106, to=.98)
for side, s in (("Left", 1), ("Right", -1)):
    sh, el, wr, u1, u2 = P.al[side]
    for t, q in ((.35, -1), (.62, .4), (.85, -.3)):
        P.gem(el + (wr - el) * t + V(0, -.085 * abs(q), .055 if q > 0 else .030), (.016, .016, .016), THROAT, P.arm(side), 5)
P.hands(FROG, FROG2, size=1.80, fingers=3)
qk = P.k * 1.80
for side, s in (("Left", 1), ("Right", -1)):
    wr, U = P.al[side][2], P.al[side][4]
    Y = unit(V(0, 1, 0) - U * U[1])
    for f, y in ((.17, -.0373), (1.5, 0), (2.83, .0373)):
        P.ball(wr + (U * (.088 + float(np.interp(f, range(4), (.092, .104, .098, .080)))) + Y * y) * qk, (.030, .032, .026), "d39a58", P.arm(side), 6, 3)
    for y in (-.0187, .0187):                                          # the webs
        a = [wr + (U * u + Y * (y + d)) * qk for u, d in ((.095, -.014), (.095, .014), (.150, .012), (.138, 0), (.150, -.012))]
        Z = np.cross(U, Y) * .008
        P.add([p + Z for p in a] + [p - Z for p in a], [(0, 1, 2, 3, 4), (5, 6, 7, 8, 9)] + [(i, (i + 1) % 5, 5 + (i + 1) % 5, 5 + i) for i in range(5)], "b9b566", P.arm(side))

# ---------------------------------------------------------------- the frog's head
F = [(1.285, .150, .170, .12, -.05), (1.335, .222, .232, .16, -.05), (1.400, .262, .262, .18, -.05), (1.470, .276, .272, .18, -.05), (1.505, .276, .272, .18, -.05), (1.545, .272, .268, .18, -.05), (1.590, .240, .242, .17, -.05),
     (1.640, .180, .180, .14, -.05), (1.668, .090, .095, .09, -.05)]
lip = lambda a: 1.508 + .020 * math.cos(a * 2.6) + .075 * step(.75, 1.45, abs(a))
N = 20
rows = []
for z, *_ in F:
    rows.append([P.out(i * 2 * PI / N, z, 0, F) for i in range(N)])
P.loft(rows, lambda f, m, n: THROAT if f < 4 * N and (f % N < 5 or f % N > 14) else (FROG2 if m[2] > 1.60 else FROG), "Head", rough=.7)
# the mouth: one long line, a lighter lip under it, the corners up
for dz, h, g, c in ((-.016, .017, .009, "b9ac66"), (.002, .0085, .014, "3f2f1c")):
    A = [-1.30 + 2.6 * i / 14 for i in range(15)]
    pts = []
    for a in A:
        t = h * (1 - .75 * step(1.0, 1.35, abs(a)))
        z = lip(a) + dz
        pts.append([P.out(a, z - t, -.010, F), P.out(a, z - t, g, F), P.out(a, z + t, g, F), P.out(a, z + t, -.010, F)])
    P.loft(pts, c, "Head", rough=.3)
for x in (.034, -.034):
    P.gem(P.front(x, 1.592, .004, F), (.007, .010, .012), "4a4a22", "Head", 5)
for a, z, r in ((.55, 1.425, .013), (-.70, 1.440, .012), (-.45, 1.385, .010), (.95, 1.400, .012), (1.05, 1.585, .013), (-1.1, 1.575, .013)):
    P.gem(P.out(a, z, .003, F), (r, r, r), "c9c47c", "Head", 5)
# the eyes: domes on top of the head, half lidded, a slot for a pupil
for s in (1, -1):
    c = V(.152 * s, -.170, 1.642)
    P.ball(c, (.082, .082, .080), FROG2, n=9, m=5)
    look = unit(V(.18 * s, -1, .02))
    X = unit(np.cross(look, V(0, 0, 1)))
    Z = np.cross(X, look)
    face = lambda u, v, o: c + look * o + X * u + Z * v
    for r, o, col, squash in ((.062, .060, "4a3a1a", 1), (.054, .070, AMBER, 1), (.044, .079, "ffd25a", .9)):
        pts = [face(r * math.cos(i * PI / 5), min(r * math.sin(i * PI / 5) * squash, .030), o) for i in range(10)]
        P.add(pts + [face(0, 0, o + .004)] + [face(r * .9 * math.cos(i * PI / 5), min(r * math.sin(i * PI / 5) * .9 * squash, .028), .02) for i in range(10)],
              [(i, (i + 1) % 10, 10) for i in range(10)] + [(i, (i + 1) % 10, 11 + (i + 1) % 10, 11 + i) for i in range(10)] + [tuple(range(11, 21))], col, "Head", rough=.2)
    P.add([face(*p, .088) for p in ((-.032, 0), (0, -.017), (.032, 0), (0, .017))] + [face(0, 0, .093), face(0, 0, .06)], [(i, (i + 1) % 4, 4) for i in range(4)] + [(i, (i + 1) % 4, 5) for i in range(4)], INK, "Head", rough=0)
    P.add([face(*p, .092) for p in ((-.022, .010), (-.012, .004), (-.006, .014), (-.014, .022))] + [face(-.013, .012, .080)], [(0, 1, 2, 3), (0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], "fffbe8", "Head", rough=0)
    lid = [face(x, z, o) for x, z, o in ((-.070, .018, .050), (-.036, .030, .086), (0, .032, .096), (.036, .030, .086), (.070, .018, .050), (.044, .066, .040), (0, .082, .035), (-.044, .066, .040))]
    P.add(lid + [face(0, .02, .02)], [(0, 1, 7), (1, 2, 6, 7), (2, 3, 5, 6), (3, 4, 5)] + [(i, (i + 1) % 8, 8) for i in range(8)], FROG, "Head", rough=.6)

# ---------------------------------------------------------------- the hood and the lily pad
g, NH = [], 14
hc = V(0, .0, 1.50)
for t in (2.02, 1.75, 1.40, 1.0, .55, .12):
    g.append([V(0, 0, 0) + hc + V(math.sin(b) * math.sin(t) * .322, math.cos(t) * .268, max(-.235, math.cos(b) * math.sin(t) * .276)) for b in ((j + .5) * 2 * PI / NH for j in range(NH))])
c, X, Y = V(0, .085, 1.735), V(1, .0, .05), V(0, math.cos(.87), -math.sin(.87))
Xu, Yu = unit(X), unit(Y)
Zu = np.cross(Xu, Yu)
g = [[p - Zu * max(0, float((p - c) @ Zu) + .050) for p in r] for r in g]                    # nothing of it through the pad
P.cloth(g, lambda r, k: unit(hc - g[r][k]) * .020, lambda r, k: CLOTH if r else PALE, "1e3f78", "Head", wrap=True)
rim = [ring(hc + V(math.sin(b) * .292, -.118, max(-.235, math.cos(b) * .252)), (math.sin(b), 0, math.cos(b)), (0, 1, 0), .024, .024, 5) for b in ((j + .5) * 2 * PI / NH for j in range(NH))]
P.loft(rim + [rim[0]], PALE, "Head", caps=(False, False))
rad = lambda a: .485 - .085 * step(1.3, .3, abs(a - PI)) + .014 * math.sin(3 * a + .5) - (.27 if abs(a - 2 * PI / 22) < .02 else 0) - (.10 if abs(a - 2 * PI * 15 / 22) < .02 else 0)
lift = lambda q, a: .030 - .22 * q * q + step(.12, .47, q) * (.030 * math.sin(3 * a + 1.2) + .014 * math.sin(5 * a)) + .05 * step(.40, .49, q)
P.disc(c, X, Y, rad, lift, (.03, .30, .65, .93, 1), lambda r, i: VEIN if r == 3 else (PAD if (i // 2) % 2 else PAD2), "557d2d", n=22, thick=.020)
for i in range(11):
    a = 2 * PI * i / 11
    pts = [c + (Xu * math.sin(a) - Yu * math.cos(a)) * q + Zu * (lift(q, a) - .010) for q in (.03, .22, rad(a) - .055)]
    P.tube([tuple(p) + (r * .7, r * 2.1) for p, r in zip(pts, (.012, .011, .006))], VEIN, "Head", 4, 0, side=tuple(np.cross(Zu, Xu * math.sin(a) - Yu * math.cos(a))))
P.done()

# ================================================================ the stick, for him and the Greenskins' penguin
WOOD, WOOD2, WOOD3, MOSS1, MOSS3, CAP, GLOW = "5f5a40", "4b4833", "716a4a", "7ea336", "94bb42", "b98a5a", "b6f23c"
for look in ("greenskins_druid", "greenskins_penguin"):
    K = Stick(look, "greenskins_druid_stick")
    y = K.marks.get("fb_shaft_y", 0)
    T = lambda rows, col, n=6: K.tube([(x, y + yy, z, r) for x, yy, z, r in rows], col, NONE, n, .5, (0, -1, 0))
    T([(-.034, .0, 1.030, .013), (-.012, 0, 1.000, .024), (.002, 0, .955, .019), (0, 0, .90, .0165), (0, 0, .78, .0165), (0, 0, .62, .0165), (0, 0, .50, .0175), (.004, 0, .42, .020), (.012, 0, .375, .025),
       (-.002, 0, .32, .021), (-.010, 0, .25, .028), (-.004, 0, .185, .034), (.018, 0, .125, .030), (.050, 0, .085, .022)], [WOOD, WOOD2, WOOD, WOOD, WOOD3, WOOD, WOOD, WOOD2, WOOD, WOOD3, WOOD, WOOD2, WOOD])
    K.shaft([(.945, .0205, .0205), (.862, .0200, .0200)], TEAM)                         # the team's rag at the top, its end hanging
    K.shaft([(.600, .0190, .0190), (.545, .0190, .0190)], TEAM)
    for z in (.862, .945, .545, .600):
        K.wrap(z - .006, z + .006, .0215, WOOD2)
    K.leaf((-.018, .930), (-.055, .800), .012, TEAM, .006)
    # roots for a blade: they run out and curl under, one over another
    K.blade([(-.022, .118, .200, .0120), (.024, .066, .158, .0150), (.078, .026, .110, .0130), (.130, .003, .070, .0110), (.166, .000, .046, .0080)], WOOD2)
    for rows in ([(-.012, -.020, .195, .012), (.040, -.026, .128, .012), (.105, -.024, .078, .010), (.160, -.014, .050, .008), (.184, -.004, .028, .004)],
                 [(-.020, .018, .200, .012), (.030, .026, .145, .012), (.095, .024, .094, .010), (.150, .016, .062, .008), (.178, .006, .046, .004)],
                 [(-.026, -.014, .160, .011), (.018, -.026, .090, .012), (.076, -.024, .044, .010), (.136, -.016, .016, .008), (.168, -.006, .010, .004)],
                 [(-.024, .014, .165, .011), (.020, .026, .095, .012), (.084, .022, .046, .010), (.146, .012, .016, .007)],
                 [(.010, -.010, .175, .011), (.066, -.014, .130, .010), (.120, -.010, .098, .008), (.160, 0, .080, .004)]):
        T(rows, WOOD if rows[0][1] < 0 else WOOD3, 4)
    T([(-.030, 0, .26, .008), (-.046, -.014, .215, .007), (-.044, -.016, .165, .003)], WOOD3, 4)
    # moss, mushrooms, the eye
    for x, yy, z, a, b in ((.018, -.006, .690, .040, .011), (-.016, .006, .455, .036, .012), (.030, -.004, .360, .030, .016), (.026, 0, .215, .050, .018), (.046, -.004, .158, .026, .018), (-.004, 0, 1.020, .012, .018)):
        T([(x * .9, yy, z - a, b * .5), (x, yy, z - a * .4, b * 1.15), (x * 1.05, yy, z + a * .35, b), (x * .9, yy, z + a, b * .4)], [MOSS1, MOSS3, MOSS1], 4)
    for x, z, r, d in ((.022, .735, .015, 1), (.034, .395, .016, 1), (-.026, .335, .013, -1), (.044, .250, .014, 1)):
        c, u = V(x, y, z), unit(V(.8 * d, 0, 1))
        K.tube([tuple(c - u * r * .6) + (r * .3,), tuple(c + u * r * .8) + (r * .3,)], CREAM, NONE, 3)
        K.tube([tuple(c + u * r * t) + (r * q,) for t, q in ((.6, 1.0), (1.1, .8), (1.45, .25))], CAP, NONE, 5)
    K.gem((-.016, y - .022, .205), (.034, .016, .020), WOOD2, NONE, 6)
    K.gem((-.016, y - .032, .205), (.024, .012, .013), GLOW, NONE, 6)
    K.gem((-.016, y - .043, .205), (.017, .004, .004), INK, NONE, 4)
    K.gem((-.016, y + .022, .205), (.024, .016, .013), GLOW, NONE, 6)
    K.done()
