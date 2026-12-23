"""The Greenskins' Dragon-Knight, low poly (#503): a green crocodile of a dragonborn, dark horns and yellow eyes, spiked plate enamelled in
the team's colour with steel rims, a skull on his tabard, claws, a thick ridged tail; the dragon-skull axe of a stick. On
greenskins_dragon's skeleton. How: lowpoly_people.py, lowpoly_brutes.py.

The tail lies where the original's does: dragon_tail.py (--tail own) takes it by position, down the four joints it knows, and by reach over
the skin from the tip: so the tail is one skin, and each spine of its ridge stands on points of it.

    blender -b --factory-startup --python tools/skaters/make_greenskins_dragon_lowpoly.py
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lowpoly_brutes import *

P = Person("greenskins_dragon", "greenskins_dragon")
G1, G2, G3, BELLY = "5d8f34", "78ab42", "42702a", "c9b870"
RIM, HIDE, TROUSER, CLAW, SPINE, HORN = "a4a7ad", "6a4128", "5a4632", "4a3c30", "38522a", "6b5140"
k = P.k

P.legs(TROUSER, thigh=.120, knee=.088, calf=.080, low=.6)
P.boots(HIDE, top=.40, r=.080, cuff=("fold", TAN), foot=1.22, strap=DARK, buckle=None, toe=G1)
P.knees(CLOTH, .086)
for side in ("Left", "Right"):
    c = P.J[side + "Leg"] + V(0, -.120, .012) * k
    P.cone(c, c + V(0, -.060, .035) * k, .020 * k, RIM, P.leg(side))
    an, to = P.J[side + "Foot"], P.J[side + "ToeBase"]
    for x in (-.040, 0, .040):                                      # claws out of the boots
        a = V(to[0] + x * k, an[1] - (.236 if x else .250) * k, .034 * k)
        P.cone(a, a + V(x * .3, -.055, -.024) * k, .016 * k, CLAW, P.leg(side), 5)
BODY = [(.1, .160, .140), (1, .186, .160), (2, .182, .156), (3, .204, .172), (3.8, .234, .178), (4.5, .228, .155), (4.95, .160, .118), (5.3, .100, .100)]
S = surface(BODY)
P.trunk(BODY, [TROUSER, HIDE, HIDE, HIDE, HIDE, HIDE, RIM], 12)
P.tube([tuple(P.at(4.6, 0, 0)) + (.110 * k,), tuple(P.h(0, .035, 1.50)) + (.098 * k,), tuple(P.h(0, .000, 1.60)) + (.090 * k,)], G1, P.torso, 8)
# the skirt of leather and cloth (open behind for the tail), the breast and back plates of cloth over leather
tassets(P, [(1.5, .200, .172), (.3, .236, .212), (-1.3, .262, .240)], (-28, 208, 8, 172, 44, 136), 17, [CLOTH, PALE], RIM)
tabard(P, S, [(4.6, .095), (3.8, .122), (2.8, .120), (1.8, .108)], CLOTH, off=.020)
tabard(P, S, [(1.8, .090, .186), (.4, .092, .222), (-1.6, .084, .262), (-3.6, .060, .275)], lambda r, c: CLOTH if r else PALE, tip=.09, ragged=.03)
tabard(P, S, [(4.7, .110), (3.8, .142), (2.8, .138), (1.9, .124)], CLOTH, side=-1, off=.024)
for u in (-.10, .06):
    decal(P, S, 3.3, [(-.135, u + .018), (.135, u + .018), (.130, u - .010), (-.130, u - .010)], .042, RIM, -1)
# the skull: horned, two sockets, three teeth
decal(P, S, 3.35, [(-.052, .044), (0, .062), (.052, .044), (.048, .000), (.026, -.032), (-.026, -.032), (-.048, .000)], .026, BONE)
for x in (-.020, 0, .020):
    decal(P, S, 3.35, [(x - .008, -.026), (x + .008, -.026), (x, -.064)], .026, BONE)
for s in (1, -1):
    decal(P, S, 3.35, [(.044 * s, .046), (.088 * s, .096), (.078 * s, .036), (.050 * s, .018)], .026, BONE)
    decal(P, S, 3.35, [(.010 * s, .006), (.036 * s, .026), (.036 * s, .000), (.018 * s, -.010)], .031, INK)
P.belt(1.75, .194, .168, DARK, RIM, wide=.065, big=1.4)
P.arms([G1, G2, G1], up=.088, mid=.094, elbow=.068, low=.074, to=.98)
spots = shoulders(P, [(-.085, .146, .085, .158, CLOTH), (.055, .146, .160, .144, CLOTH)], RIM, flange=.040)
for side in ("Left", "Right"):
    at, w = spots[side]
    P.cone(at(-.01, .1, .140), at(.05, .25, .275), .034 * k, RIM, w, 5)
    P.cone(at(.02, -.85, .145), at(.03, -.90, .195), .026 * k, RIM, w, 5)
P.bracers(CLOTH, RIM, r=.096, a=.24, b=.92)
for s, side in ((1, "Left"), (-1, "Right")):
    sh, el, wr, U, U2 = P.al[side]
    c = el + (wr - el) * .55 + V(0, 0, .072) * k
    P.cone(c, c + V(-.020 * s, 0, .070) * k, .020 * k, RIM, P.arm(side))
P.hands(G1, size=1.14)

# ---------------------------------------------------------------- the head: skull and snout along y, (y, half-width, bottom, top) from the back
O = P.J["Head"]
D = lambda x, y, z: O + V(x, y, z)


def box(rows, col, crown=.62):
    P.loft([[D(-w, y, lo + (hi - lo) * .35), D(-w * .72, y, lo), D(w * .72, y, lo), D(w, y, lo + (hi - lo) * .35), D(w * .92, y, lo + (hi - lo) * .72), D(w * crown, y, hi), D(-w * crown, y, hi), D(-w * .92, y, lo + (hi - lo) * .72)]
            for y, w, lo, hi in rows], col, "Head", rough=.7)


TOP = [(.095, .070, .010, .130), (.040, .112, -.020, .185), (-.050, .124, -.030, .196), (-.120, .112, -.018, .168), (-.165, .088, -.004, .122), (-.250, .074, -.004, .100), (-.320, .070, -.004, .096), (-.352, .046, .006, .072)]
box(TOP, lambda f, m, n: G2 if n[2] > .55 else G1)
LOW = [(.050, .096, -.095, -.010), (-.080, .102, -.100, -.026), (-.180, .078, -.084, -.030), (-.270, .064, -.070, -.028), (-.325, .044, -.056, -.026)]
box(LOW, lambda f, m, n: BELLY, .9)
box([(-.060, .096, -.034, -.010), (-.330, .050, -.032, -.006)], "4a1f1c")                      # the mouth's dark
for s in (1, -1):
    for y, w, l in ((-.120, .096, .036), (-.170, .082, .030), (-.215, .076, .030), (-.260, .074, .034), (-.305, .068, .042)):      # teeth down from the upper jaw
        a = D(w * .96 * s, y, .004)
        P.cone(a, a + V(.002 * s, -.004, -l), .0105, BONE, "Head", 4)
    for y, w, l in ((-.145, .090, .034), (-.285, .062, .046)):                             # ... and up from the lower
        a = D(w * s, y, -.036)
        P.cone(a, a + V(.008 * s, -.004, l), .0115, BONE, "Head", 4)
    # the eyes: big, slanted, under a ridge that runs into the snout
    q = [D(x * s, y, z) for x, y, z in ((.060, -.188, .106), (.086, -.174, .142), (.124, -.130, .152), (.130, -.116, .118), (.098, -.160, .088))]
    n = unit(np.cross(q[1] - q[0], q[2] - q[0]))
    n = n if n[0] * s > 0 else -n
    c = sum(q) / 5
    for f, o, col in ((1.18, .005, INK), (.94, .012, "f2b51d")):
        ps = [c + (p - c) * f + n * o for p in q]
        P.add(ps + [p - n * .035 for p in ps] + [c + n * (o + .004)], [(i, (i + 1) % 5, 10) for i in range(5)] + [(i, (i + 1) % 5, 5 + (i + 1) % 5, 5 + i) for i in range(5)] + [(5, 6, 7, 8, 9)], col, "Head", rough=0)
    up = unit((q[1] + q[2]) / 2 - (q[4] + q[0]) / 2)
    al = unit(np.cross(up, n))
    ps = [c + n * .021 + up * .024, c + n * .021 + al * .0075, c + n * .021 - up * .024, c + n * .021 - al * .0075]
    P.add(ps + [p - n * .02 for p in ps], [(0, 1, 2, 3), (4, 5, 6, 7)] + [(i, (i + 1) % 4, 4 + (i + 1) % 4, 4 + i) for i in range(4)], INK, "Head", rough=0)
    rows = [[D(x * s, y, z), D((x + .026) * s, y - .012, z - .004), D((x + .016) * s, y, z + .026), D((x - .024) * s, y + .012, z + .020), D((x - .034) * s, y + .034, z - .030)]
            for x, y, z in ((.040, -.212, .114), (.080, -.186, .156), (.122, -.138, .172), (.116, -.040, .180))]
    P.loft(rows, G3, "Head")
    P.gem(D(.036 * s, -.335, .094), (.012, .016, .016), G3, "Head", 5)                          # nostrils
    # dark horns up and back, a frill of spikes behind the jaw
    horn(P, [D(x * s, y, z) for x, y, z in ((.068, -.005, .165), (.104, .030, .206), (.136, .078, .232), (.142, .100, .284))], .036, HORN)
    for y, z, l in ((.040, .110, .078), (.030, .050, .082), (.010, -.020, .070)):
        a = D(.106 * s, y, z)
        P.cone(a, a + V(l * .72 * s, l * .75, (z - .04) * .35), .022, G3, "Head", 4)
for y, z, h in ((-.090, .192, .034), (-.030, .192, .044), (.035, .180, .046), (.085, .130, .040)):       # a low crest
    a = D(0, y, z)
    P.cone(a - V(0, 0, .012), a + V(0, .034, h), .018, SPINE, "Head", 4)

# ---------------------------------------------------------------- the tail
F, LIFT = 2.1 / 1.95, .075 * 2.1 / 1.8                              # the build's size of him, and how far it lifts him: dragon_tail.py's joints are after both
J = [V(x / F, y / F, (z - LIFT) / F) for x, y, z in ((.03, -.10, 1.02), (.15, .17, .62), (.42, .38, .36), (.70, .565, .49))]
J[3] = V(J[3][0], min(J[3][1], .527), J[3][2])
way = [V(0, -.200, 1.010)] + J + [J[3] + (J[3] - J[2])]
path = []
for i in range(3):                                                  # a curve through the joints
    a, b, c, d = way[i], way[i + 1], way[i + 2], way[i + 3]
    for t in ((0, .25, .5, .75) if i else (0, .33, .66)):
        path.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
path = [way[0]] + path + [J[3]]
far = np.cumsum([0] + [np.linalg.norm(path[i + 1] - path[i]) for i in range(len(path) - 1)])
N, rings = 8, []
for i, p in enumerate(path):
    d = unit(path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)])
    up = unit(V(0, 0, 1) - d * d[2]) if abs(d[2]) < .9 else unit(V(.25, 1, 0) - d * (d @ V(.25, 1, 0)))
    u = far[i] / far[-1]
    r = float(np.interp(u, (0, .15, .42, .70, .88, 1), (.110, .128, .104, .076, .044, .006)))
    rings.append(ring(p, up, np.cross(d, up), r, r * .92, N, 0))
bones = lambda p: P.torso(p) if p[2] > .8 else {"Hips": 1.0}
P.loft(rings, lambda f, m, n: (G1, G2, BELLY, BELLY, BELLY, BELLY, G2, G1)[f % N] if f // N < len(path) - 1 else G1, bones, rough=.8)
for i in range(1, len(path) - 2):                                   # its ridge
    a, b = rings[i][0], rings[i + 1][0]
    out, side = unit(a - path[i]), unit(rings[i][2] - rings[i][6])
    m, h = a + (b - a) * .5, .070 * (1 - .55 * i / len(path))
    P.add([a, m + side * .016 - out * .010, b, m - side * .016 - out * .010, a + (b - a) * .85 + out * h], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (0, 1, 2, 3)], SPINE, bones)
finish(P, 1.95, 1.85)

# ---------------------------------------------------------------- the stick: a horned dragon's skull biting half an iron axe
K = Stick("greenskins_dragon", "greenskins_dragon_stick")
WOOD, METAL, METAL2, EDGE, BONE2, HORN = "5b3722", "55545c", "6d6c74", "b2b4ba", "cdbd94", "4a342a"
K.shaft([(.86, .016), (.60, .016), (.36, .0175)], WOOD)
for i in range(7):
    K.wrap(.632 + i * .0285, .656 + i * .0285, .0195, TEAM)
for z in (.612, .836):
    K.wrap(z - .012, z + .012, .0255, METAL2)
for z in (.442, .512):
    K.wrap(z - .013, z + .013, .0225, METAL2)
    for s in (1, -1):
        K.leaf((.020 * s, z), (.042 * s, z), .009, EDGE, .009)
K.leaf((0, .845), (0, .952), .018, METAL2, .018)
for x, y in ((1, 0), (-1, 0), (0, 1), (0, -1)):                     # three claws and one more round a spike
    K.tube([(.018 * x, .018 * y, .846, .009), (.046 * x, .046 * y, .866, .0075), (.050 * x, .050 * y, .894, .0055), (.038 * x, .038 * y, .925, .001)], BONE, NONE, 5)
rows = [((-.028, .235), (-.096, .186)), ((.018, .240), (-.064, .106)), ((.066, .206), (.000, .047)), ((.088, .118), (.075, .014)), ((.146, .022), (.155, .000))]
R = []
for b, e in rows:
    b, e = V(b[0], 0, b[1]), V(e[0], 0, e[1])
    m, t = b + (e - b) * .74, .0088
    R.append([b + V(0, -t, 0), m + V(0, -t, 0), e + V(0, -.0012, 0), e + V(0, .0012, 0), m + V(0, t, 0), b + V(0, t, 0)])
K.loft(R, lambda f, m, n: EDGE if f < 24 and f % 6 in (1, 2, 3) else METAL, NONE)
for s in (1, -1):                                                   # claw marks in the team's colour
    for x0, z0, x1, z1 in ((.030, .185, .020, .085), (.052, .170, .054, .060), (.070, .140, .090, .042)):
        a, b = V(x0, -.0088 * s, z0), V(x1, -.0088 * s, z1)
        K.gem((a + b) / 2, (np.linalg.norm(b - a) / 2, .0035, .0065), TEAM, NONE, 4, b - a, (0, 1, 0))
# the skull, from its crown down along the snout; the lower jaw behind the iron
sk = lambda rows, col: K.loft([[V(x - w, -t * .6, z), V(x - w * .4, -t, z), V(x + w * .5, -t, z), V(x + w, -t * .5, z), V(x + w, t * .5, z), V(x + w * .5, t, z), V(x - w * .4, t, z), V(x - w, t * .6, z)] for x, z, w, t in rows], col, NONE)
sk([(.000, .402, .024, .022), (.002, .372, .044, .036), (.008, .322, .050, .040), (.026, .280, .036, .034), (.042, .235, .026, .026), (.050, .200, .018, .020)], [BONE, BONE, BONE, BONE2, BONE])
sk([(-.034, .322, .020, .028), (-.044, .270, .015, .022), (-.034, .222, .012, .018), (-.022, .200, .007, .012)], BONE2)
for s in (1, -1):
    K.gem((.026, -.039 * s, .318), (.017, .006, .013), INK, NONE, 6, (.3, 0, 1), (0, 1, 0))
    K.gem((.028, -.044 * s, .318), (.007, .004, .006), TEAM, NONE, 5, (0, 0, 1), (0, 1, 0))
    K.gem((.052, -.019 * s, .216), (.007, .004, .005), INK, NONE, 4, (0, 0, 1), (0, 1, 0))
    K.tube([(.030, -.022 * s, .360, .013), (.058, -.032 * s, .378, .011), (.070, -.036 * s, .408, .007), (.064, -.036 * s, .440, .001)], HORN, NONE, 5)
    K.tube([(-.034, -.020 * s, .352, .010), (-.060, -.028 * s, .358, .008), (-.078, -.030 * s, .384, .001)], HORN, NONE, 5)
K.done()
