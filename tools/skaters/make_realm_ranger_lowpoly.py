"""A low-poly Realm Ranger (#501, Sean: "a whole new model for her that is a fantasy, a bit cartoony, and low poly"; "Keep her
the same size and using the same skeleton"), a try-out picked in the Developer settings: still an elf with a cloak, a quiver
and a bow for a stick (the owner, #115), in flat facets. The design is Claude's: a big pointed hood her long ears come out
through, a thick copper braid over one shoulder, a leaf-cut mantle and cape, a leather corset, fur-topped boots; and a carved
bow-stick to go with her. On hero_ranger's own skeleton, 1.8 m as she is. How: lowpoly_kit.py.

    blender -b --factory-startup --python tools/skaters/make_realm_ranger_lowpoly.py
"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lowpoly_kit import *

J = joints("hero_ranger_anims")
B = Low("realm_ranger_lowpoly")
CLOTH, DEEP, PALE = "2f6fc4", "2557a0", "4a8cdc"               # the uniform: team_shade.py turns these the team's colour
LEATHER, DARK, TAN = "7d4a2a", "4a2c1e", "b27c46"
SKIN, BLUSH, SHADE, HAIR, HAIR2 = "efba92", "e79d7c", "d99a74", "cf5f27", "a94518"
CREAM, FUR, TROUSER, GOLD, STEEL = "e9d9b6", "f1e7d2", "5d4a45", "e6ab3a", "b9bec6"
MID = -.04                    # the middle of her, front to back


# ---------------------------------------------------------------- weights
def torso(p):
    names = ["Hips", "Spine02", "Spine01", "Spine", "neck", "Head"]
    left, out = 1.0, {}
    for i, n in enumerate(names):
        soft = .06 if i < 3 else .025
        up = step(J[names[i + 1]][2] - soft, J[names[i + 1]][2] + soft, p[2]) if i < 5 else 0.0
        out[n] = left * (1 - up)
        left *= up
    return out


def mix(a, b, t):
    out = {k: v * (1 - t) for k, v in a.items()}
    for k, v in b.items():
        out[k] = out.get(k, 0) + v * t
    return out


def arm(side):
    s = 1 if side == "Left" else -1
    sh, el, wr = (abs(J[side + n][0]) for n in ("Arm", "ForeArm", "Hand"))

    def w(p):
        x = p[0] * s
        lo, ha, on = step(el - .05, el + .05, x), step(wr - .02, wr + .015, x), step(sh - .06, sh + .02, x)
        a = {side + "Arm": 1 - lo, side + "ForeArm": lo * (1 - ha), side + "Hand": lo * ha}
        return mix({"Spine": .5, side + "Shoulder": .5}, a, on)
    return w


def leg(side):
    kn, an, to = J[side + "Leg"][2], J[side + "Foot"][2], J[side + "ToeBase"][1]

    def w(p):
        hip, lo, ft = step(.93, .84, p[2]), step(kn + .05, kn - .05, p[2]), step(an + .04, an - .02, p[2])
        t = step(to + .03, to - .02, p[1]) * ft
        return mix({"Hips": 1.0}, {side + "UpLeg": 1 - lo, side + "Leg": lo * (1 - ft), side + "Foot": lo * (ft - t), side + "ToeBase": lo * t}, hip)
    return w


def hang(top, bottom, most):
    """Cloth that goes with the thighs more and more, down from the hips."""
    def w(p):
        k, l = step(top, bottom, p[2]) * most, step(-.12, .12, p[0])
        return mix(torso(p), {"LeftUpLeg": l, "RightUpLeg": 1 - l}, k)
    return w


def draped(p):
    """The mantle: the chest's, and its shoulders go down with the arms."""
    k = step(.15, .30, abs(p[0])) * .92
    return mix({"Spine": 1.0}, {("Left" if p[0] > 0 else "Right") + "Arm": 1.0}, k)


# ---------------------------------------------------------------- legs and boots
for side, s in (("Left", 1), ("Right", -1)):
    th, kn, an, to = (J[side + n] for n in ("UpLeg", "Leg", "Foot", "ToeBase"))
    at = lambda a, b, t, r, r2=None: tuple(a + (b - a) * t) + (r, r2 or r)
    w = leg(side)
    B.tube([(th[0] * .93, MID, .95, .098, .082), at(th, kn, .12, .098, .088), at(th, kn, .55, .080, .076), at(th, kn, .92, .064, .062), at(kn, an, .30, .064, .062)],
           TROUSER, w, 7)
    knee = at(th, kn, .97, 0)                      # a leather guard, one point up and one down
    kc = V(*knee[:3])
    B.add([kc + V(0, -.055, .085), kc + V(.050, -.045, .02), kc + V(.036, -.045, -.05), kc + V(0, -.058, -.085), kc + V(-.036, -.045, -.05),
           kc + V(-.050, -.045, .02), kc + V(0, -.092, .0), kc + V(0, -.02, 0)],
          [(i, (i + 1) % 6, 6) for i in range(6)] + [(i, (i + 1) % 6, 7) for i in range(6)], TAN, w)
    B.tube([at(kn, an, .22, .078, .074), at(kn, an, .40, .074, .070), at(kn, an, .72, .064, .060), at(kn, an, 1.05, .062, .058)], LEATHER, w, 7)
    fur = []                                         # the fur round the top: a ring of uneven points
    for r0, dz, sp in ((.070, .062, 0), (.100, .040, .5), (.106, -.004, 0), (.074, -.035, .5)):
        c = kn + (an - kn) * .25 + V(0, 0, dz)
        fur.append([p + unit(p - c) * (.012 if i % 2 else -.004) for i, p in enumerate(ring(c, (0, -1, 0), (1, 0, 0), r0, r0 * .95, 10, sp))])
    B.loft(fur, FUR, w, rough=1.6)
    strap = kn + (an - kn) * .74
    B.tube([tuple(strap + V(0, 0, .018)) + (.074, .070), tuple(strap - V(0, 0, .018)) + (.073, .069)], DARK, w, 7)
    B.gem(strap + V(0, -.074, 0), (.016, .010, .016), GOLD, w, 4)
    # the foot: big and blunt
    foot = []
    for y, hw, h, lift in ((.082, .038, .070, .012), (.060, .052, .105, 0), (-.010, .058, .150, 0), (-.085, .064, .098, 0), (-.165, .062, .070, 0), (-.212, .040, .046, .010)):
        cx = an[0] + (to[0] - an[0]) * min(1.2, max(0, (.0 - y) / .105)) + .004 * s
        foot.append([V(cx - hw, y, lift), V(cx + hw, y, lift), V(cx + hw, y, h * .55), V(cx + hw * .55, y, h), V(cx - hw * .55, y, h), V(cx - hw, y, h * .55)])
    B.loft(foot, LEATHER, w)
    sole = [[V(cx_[0][0] - .004, cx_[0][1], 0), V(cx_[1][0] + .004, cx_[1][1], 0), V(cx_[1][0] + .004, cx_[1][1], .024), V(cx_[0][0] - .004, cx_[0][1], .024)] for cx_ in foot]
    B.loft(sole, DARK, w)

# ---------------------------------------------------------------- the body: tunic, corset, shirt
R = lambda z, rx, rf, n=10: ring((0, MID, z), (1, 0, 0), (0, 1, 0), rx, rf, n, .5)
B.loft([R(.86, .13, .10), R(.95, .158, .118), R(1.04, .134, .098)], TROUSER, torso)
B.loft([R(1.02, .138, .100), R(1.10, .118, .090), R(1.19, .134, .104), R(1.265, .150, .122)], [LEATHER, LEATHER, "8a5430"], torso)
B.loft([R(1.255, .144, .116), R(1.33, .158, .112), R(1.40, .150, .088), R(1.445, .070, .062)], CREAM, torso)
B.loft([ring((0, MID, z), (1, 0, 0), (0, 1, 0), r, r, 7, .5) for z, r in ((1.42, .056), (1.50, .050))], SHADE, torso)
B.loft([R(1.250, .156, .128), R(1.278, .158, .130)], TAN, torso)                # the corset's edge
for i in range(3):                                                             # its laces
    z = 1.105 + i * .052
    y = MID - np.interp(z, (1.10, 1.19, 1.265), (.090, .104, .122)) - .004
    for a in (-1, 1):
        B.add([V(-.034 * a, y - .004, z - .022), V(-.026 * a, y - .004, z - .030), V(.034 * a, y - .004, z + .022), V(.026 * a, y - .004, z + .030), V(0, y + .02, z)],
              [(0, 1, 2, 3), (0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], CREAM, torso)
# the tunic's skirt: leaves, long and short by turns
C = 12
skirt = []
for z, rx, ry, dip in ((1.055, .143, .108, 0), (.93, .188, .150, 0), (.80, .222, .186, .055)):
    skirt.append([p - V(0, 0, dip if i % 2 else -dip * .4) for i, p in enumerate(ring((0, MID, z), (1, 0, 0), (0, 1, 0), rx, ry, C, 0))])
B.cloth(skirt, lambda r, c: unit(V(0, MID, skirt[r][c][2]) - skirt[r][c]) * .014, lambda r, c: CLOTH if (c // 2) % 2 else PALE, DEEP, hang(1.0, .80, .75), wrap=True)
# belt, buckle, pouches
B.loft([R(1.020, .156, .118), R(1.032, .164, .126), R(1.062, .162, .124), R(1.074, .150, .114)], DARK, torso)
B.add([V(x, y, z) for x, z in ((0, 1.090), (.036, 1.047), (0, 1.004), (-.036, 1.047)) for y in (-.178, -.160)] + [V(0, -.186, 1.047)],
      [(0, 2, 8), (2, 4, 8), (4, 6, 8), (6, 0, 8), (0, 1, 3, 2), (2, 3, 5, 4), (4, 5, 7, 6), (6, 7, 1, 0), (1, 3, 5, 7)], GOLD, torso)
for s in (1, -1):
    c = V(.150 * s, -.085, 1.005)
    B.loft([[c + V(x * k, y * k, z) for x, y in ((-.036, -.032), (.036, -.032), (.036, .032), (-.036, .032))] for z, k in ((-.052, .70), (-.036, 1.0), (.020, 1.0), (.040, .72))],
           [LEATHER, LEATHER, TAN], hang(1.0, .80, .35))
# the quiver's strap, across the chest
a, b = V(-.115, -.128, 1.405), V(.125, -.150, 1.085)
strap = []
for t in (0, .3, .55, .8, 1):
    p = a + (b - a) * t
    p[1] = np.interp(t, (0, .3, .55, .8, 1), (-.120, -.158, -.166, -.146, -.142))
    n = V(.62, 0, .46) * .034
    strap.append([p - n, p + n, p + n + V(0, .02, 0), p - n + V(0, .02, 0)])
B.loft(strap, DARK, torso)
B.gem((.012, -.176, 1.236), (.020, .010, .020), GOLD, torso, 4)

# ---------------------------------------------------------------- arms and hands
for side, s in (("Left", 1), ("Right", -1)):
    sh, el, wr = (J[side + n] for n in ("Arm", "ForeArm", "Hand"))
    w = arm(side)
    at = lambda a, b, t, r, r2=None: tuple(a + (b - a) * t) + (r, r2 or r)
    B.tube([at(sh, el, -.32, .046, .044), at(sh, el, .0, .060, .054), at(sh, el, .45, .078, .074), at(sh, el, .80, .070, .068), at(sh, el, 1.02, .056, .054), at(el, wr, .22, .054, .052)], CREAM, w, 8)
    B.tube([at(el, wr, .14, .060), at(el, wr, .20, .068), at(el, wr, .60, .058), at(el, wr, .90, .050)], LEATHER, w, 7)           # a bracer
    for t, r in ((.17, .071), (.88, .056)):
        B.tube([at(el, wr, t - .04, r), at(el, wr, t + .04, r)], GOLD, w, 7)
    g = V(*at(el, wr, .5, 0)[:3])                                                                                    # a leaf on its back
    B.add([g + V(.075 * s, 0, .052), g + V(0, -.030, .054), g + V(-.065 * s, 0, .058), g + V(0, .030, .054), g + V(0, 0, .076)],
          [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (0, 1, 2, 3)], TAN, w)
    # the hand: a fingerless glove; the fingers in short steps, so the build can close them round the stick
    H = lambda u, y, z: wr + V(u * s, y, z)
    box = lambda u, y0, y1, z0, z1: [H(u, y0, z0), H(u, y1, z0), H(u, y1 * .8 + y0 * .2, z1), H(u, y0 * .8 + y1 * .2, z1)]
    B.loft([box(-.03, -.038, .038, -.032, .034), box(.015, -.044, .044, -.030, .034), box(.04, -.051, .051, -.029, .032), box(.06, -.055, .055, -.028, .031),
            box(.08, -.057, .057, -.027, .029), box(.10, -.057, .057, -.025, .027)], LEATHER, w)
    for i in range(4):
        y, ln, r = -.042 + .0280 * i, (.092, .104, .098, .080)[i], (.0160, .0165, .0160, .0145)[i]
        B.loft([[H(.092 + ln * t, y + a * r * k, b * r * k * 1.05 - .001) for a, b in ((-1, -.8), (1, -.8), (1, .7), (0, 1.15), (-1, .7))]
                for t, k in ((0, 1.0), (.17, 1.0), (.34, 1.02), (.51, 1.0), (.68, .96), (.85, .88), (1, .60))], SKIN, w)
    B.loft([[H(u + a * .012, y + b * .010, z + c * .014) for a, b, c in ((1.2, 1.2, -1.2), (1.2, 1.2, 1.2), (-1.2, -1.2, 1.2), (-1.2, -1.2, -1.2))]
            for u, y, z in ((.030, -.040, -.004), (.052, -.064, -.008), (.074, -.081, -.012), (.094, -.089, -.016))], [LEATHER, SKIN, SKIN], w)

# ---------------------------------------------------------------- the head
FACE = [   # height, then half of her outline from the middle of the face to the back of the head
    (1.450, (0, -.128), (.026, -.124), (.044, -.092), (.046, -.03), (0, .02)),
    (1.487, (0, -.150), (.044, -.139), (.082, -.092), (.088, -.02), (0, .06)),
    (1.545, (0, -.156), (.062, -.144), (.110, -.092), (.118, 0), (0, .09)),
    (1.605, (0, -.148), (.062, -.141), (.114, -.090), (.122, 0), (0, .10)),
    (1.655, (0, -.157), (.066, -.147), (.112, -.088), (.120, 0), (0, .10)),
    (1.725, (0, -.132), (.055, -.120), (.090, -.070), (.095, 0), (0, .08))]
rings = [[V(x, y, z) for x, y in h] + [V(-x, y, z) for x, y in reversed(h[1:-1])] for z, *h in FACE]


def face_col(f, m, n):
    return BLUSH if 1.50 < m[2] < 1.585 and .055 < abs(m[0]) < .105 and m[1] < -.09 else SKIN


B.loft(rings, face_col, "Head", rough=.35)
B.add([V(0, -.152, 1.628), V(.021, -.150, 1.556), V(-.021, -.150, 1.556), V(0, -.188, 1.562), V(0, -.150, 1.545)],
      [(0, 1, 3), (0, 3, 2), (1, 4, 3), (2, 3, 4), (0, 2, 4, 1)], SKIN, "Head", rough=.3)


def on_face(x, z, out):
    """A point of the face, `out` in front of it."""
    zs = [r[0] for r in FACE]
    y = [float(np.interp(z, zs, [np.interp(abs(x), (r[1][0], r[2][0], r[3][0]), (r[1][1], r[2][1], r[3][1])) for r in FACE]))]
    return V(x, y[0] - out, z)


def patch(outline, out, col):
    """A flat shape laid on the face, a little proud of it."""
    c = sum(V(*p) for p in outline) / len(outline)
    pts = [on_face(x, z, out) for x, z in outline] + [on_face(x, z, -.008) for x, z in outline] + [on_face(c[0], c[1], out + .0015)]
    n = len(outline)
    B.add(pts, [(i, (i + 1) % n, 2 * n) for i in range(n)] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)] + [tuple(range(n, 2 * n))], col, "Head", rough=0)


for s in (1, -1):
    BIG = lambda x, z: (.054 + (x - .054) * 1.16, 1.601 + (z - 1.601) * 1.22) if z < 1.630 else (x, z + .003)      # big eyes, the brows over them
    X = lambda pts: [(BIG(x, z)[0] * s, BIG(x, z)[1]) for x, z in pts]
    patch(X([(.022, 1.590), (.030, 1.612), (.052, 1.624), (.074, 1.622), (.088, 1.610), (.072, 1.588), (.046, 1.581)]), .0035, "2c1712")         # lashes
    patch(X([(.027, 1.592), (.036, 1.608), (.054, 1.614), (.072, 1.611), (.078, 1.602), (.068, 1.589), (.046, 1.584)]), .0065, "fbf5ea")
    patch(X([(.043, 1.600), (.047, 1.613), (.058, 1.614), (.063, 1.602), (.058, 1.587), (.047, 1.586)]), .0095, "c07a16")                       # amber
    patch(X([(.048, 1.600), (.053, 1.609), (.058, 1.600), (.053, 1.590)]), .0125, "20120c")
    patch(X([(.020, 1.634), (.024, 1.647), (.062, 1.664), (.096, 1.650), (.062, 1.650)]), .0080, HAIR2)                                           # a stern brow
    # the ear: long, back and up, out through the hood
    r0, tip = V(.108 * s, -.010, 1.590), V(.335 * s, .075, 1.690)
    B.add([r0 + V(0, -.010, .040), r0 + V(0, .030, .010), r0 + V(0, 0, -.044), r0 + V(.02 * s, -.032, -.006), tip,
           V(.225 * s, .020, 1.668), V(.215 * s, .040, 1.606)],
          [(0, 5, 3), (3, 5, 4), (3, 4, 6), (3, 6, 2), (0, 1, 5), (1, 4, 5), (1, 6, 4), (1, 2, 6), (0, 3, 2, 1)],
          lambda f, m, n: BLUSH if f in (1, 2) else SKIN, "Head", rough=.5)
patch([(-.026, 1.508), (0, 1.511), (.026, 1.508), (.012, 1.500), (-.012, 1.500)], .0040, "a8483c")

# hair: a cap under the hood, a swept fringe in big locks, the braid
B.loft([[p * V(1.07, 1.05, 1) + V(0, .008, 0) for p in r] for r in rings[3:]] + [[V(0, -.03, 1.765) + (p - V(0, -.03, 1.725)) * .4 * V(1, 1, 0) for p in rings[5]]],
       HAIR, "Head", away=(0, 0, 1.6))


def lock(root, mid, tip, wide, col=HAIR):
    """A lock of hair: a wedge, wide at the root."""
    r, m, t = V(*root), V(*mid), V(*tip)
    a = unit(np.cross(t - r, V(0, -1, 0))) * wide
    f = V(0, -.016, 0)
    B.add([r - a, r + a, m - a * .8, m + a * .8, r + f, m + f * 1.3, r - f, m - f * .3, t],
          [(0, 4, 5, 2), (4, 1, 3, 5), (0, 2, 7, 6), (6, 7, 3, 1), (2, 5, 8), (5, 3, 8), (3, 7, 8), (7, 2, 8), (0, 6, 1, 4)], col, "Head", rough=1.3)


lock((.020, -.128, 1.755), (-.035, -.162, 1.705), (-.092, -.150, 1.628), .034)
lock((.045, -.120, 1.755), (.052, -.155, 1.705), (.030, -.162, 1.648), .030, HAIR2)
lock((.046, -.108, 1.730), (.092, -.134, 1.685), (.116, -.120, 1.600), .032)
lock((-.056, -.104, 1.725), (-.106, -.118, 1.655), (-.112, -.118, 1.535), .028, HAIR2)
lock((.100, -.080, 1.700), (.122, -.105, 1.600), (.108, -.122, 1.490), .026)
tail = [(.108, -.120, 1.475, .034), (.128, -.172, 1.425, .040), (.120, -.196, 1.366, .041), (.130, -.206, 1.306, .038), (.120, -.208, 1.250, .034), (.128, -.204, 1.200, .028)]
for i, (x, y, z, r) in enumerate(tail):
    ax = V(.35 if i % 2 else -.35, -.1, 1)
    B.gem((x, y, z), (r * 1.18, r * .92, r * 1.12), HAIR if i % 2 else "dd7434", (lambda p: {"Head": .4, "Spine": .6}) if i == 0 else "Spine", 6, ax)
B.tube([(.128, -.204, 1.176, .024), (.128, -.203, 1.156, .024)], GOLD, "Spine", 6)
B.gem((.128, -.202, 1.120), (.048, .020, .024), HAIR2, "Spine", 5)

# ---------------------------------------------------------------- the hood
half = [   # arcs from her chin up over the top, front to back
    [(.108, -.128, 1.425), (.160, -.128, 1.515), (.176, -.122, 1.620), (.118, -.150, 1.730), (0, -.186, 1.786)],
    [(.138, -.020, 1.415), (.190, -.012, 1.515), (.204, -.010, 1.632), (.136, -.020, 1.756), (0, -.040, 1.800)],
    [(.120, .095, 1.415), (.164, .112, 1.510), (.172, .122, 1.620), (.108, .125, 1.725), (0, .110, 1.772)],
    [(.060, .150, 1.415), (.085, .178, 1.500), (.082, .200, 1.590), (.050, .215, 1.660), (0, .218, 1.700)]]
arcs = [h + [(-x, y, z) for x, y, z in reversed(h[:-1])] for h in half]
end = V(0, .275, 1.615)                                                      # its point, hanging back
n = len(arcs[0])
pts = [V(*p) for a in arcs for p in a] + [end]
faces = [(i * n + j, i * n + j + 1, (i + 1) * n + j + 1, (i + 1) * n + j) for i in range(3) for j in range(n - 1)]
faces += [(3 * n + j, 3 * n + j + 1, 4 * n) for j in range(n - 1)] + [(3 * n, 4 * n, 3 * n + n - 1)]
hood_w = lambda p: mix({"neck": .5, "Spine": .5}, {"Head": 1.0}, step(1.40, 1.50, p[2]))
B.add(pts, faces, CLOTH, hood_w, away=(0, 0, 1.58))
rim = [[V(*p) for p in arcs[0]], [V(p[0] * .90, p[1] - .012, 1.58 + (p[2] - 1.58) * .93) for p in arcs[0]], [V(p[0] * .86, p[1] + .03, 1.58 + (p[2] - 1.58) * .88) for p in arcs[0]],
       [V(p[0] * .86, .02, 1.58 + (p[2] - 1.58) * .86) for p in arcs[0]]]
flat = [p for r in rim for p in r]
F = lambda i: [(i * n + j, i * n + j + 1, (i + 1) * n + j + 1, (i + 1) * n + j) for j in range(n - 1)]
B.add(flat, F(0), PALE, hood_w, away=(0, .3, 1.58))
B.add(flat, F(1) + F(2), "1e3f78", hood_w, away=(0, .1, 1.58))

# ---------------------------------------------------------------- the mantle and the cape: leaves
C = 14
mantle = []
for r, (rx, ry, zs, zf, dip) in enumerate(((.105, .100, 1.468, 1.452, 0), (.205, .168, 1.490, 1.412, 0), (.325, .222, 1.474, 1.290, .062))):
    row = []
    for i in range(C):
        a = 2 * math.pi * (i + .5) / C
        c, s = math.cos(a), math.sin(a)
        z = zf + (zs - zf) * abs(c) ** 1.5
        d = (dip if i % 2 else -dip * .3) * (1 - .55 * abs(c))
        row.append(V(rx * c, MID + .01 + ry * s, z - d))
    mantle.append(row)
B.cloth(mantle, lambda r, c: V(0, 0, -.016) + unit(V(0, MID, mantle[r][c][2]) - mantle[r][c]) * .008, lambda r, c: PALE if (c + r) % 2 else CLOTH, DEEP, draped, wrap=True)
cape = []
for r, (z, hw, y, fold) in enumerate(((1.40, .150, .110, .004), (1.24, .185, .158, .014), (1.05, .215, .178, .022), (.86, .245, .192, .028), (.68, .270, .206, .032), (.585, .282, .212, .034))):
    row = []
    for c in range(9):
        u = c / 4 - 1
        dip = 0 if r < 5 else (-.075 if c % 2 else .025)
        row.append(V(hw * u, y - .05 * u * u * (1 if r < 3 else .7) + (fold if c % 2 else -fold), z + dip + .03 * u * u * (r > 3)))
    cape.append(row)


def cape_w(p):
    k, l = step(.95, .60, p[2]) * .30, step(-.15, .15, p[0])
    return mix(torso(p), {"LeftUpLeg": l, "RightUpLeg": 1 - l}, k)


B.cloth(cape, lambda r, c: V(0, -.014, 0), lambda r, c: PALE if r == 4 else (CLOTH if c % 2 else "2b67b8"), DEEP, cape_w)
# the brooch: a gold leaf
B.add([V(0, -.190, 1.468), V(.040, -.186, 1.425), V(0, -.200, 1.362), V(-.040, -.186, 1.425), V(0, -.216, 1.425), V(0, -.165, 1.42)],
      [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (0, 1, 5), (1, 2, 5), (2, 3, 5), (3, 0, 5)], GOLD, "Spine")

# ---------------------------------------------------------------- the quiver, on her back, its arrows over her right shoulder
q0, q1 = V(.105, .238, .985), V(-.165, .238, 1.430)
Q = unit(q1 - q0)
at = lambda t, r: tuple(q0 + (q1 - q0) * t) + (r, r)
B.tube([at(0, .040), at(.06, .056), at(.80, .066), at(1.0, .074)], [DARK, LEATHER, LEATHER], "Spine", 6, 0)
for t, r, col in ((.12, .064, TAN), (.62, .070, TAN), (.97, .081, GOLD)):
    B.tube([at(t - .03, r), at(t + .03, r)], col, "Spine", 6, 0)
side = unit(np.cross(Q, V(0, 1, 0)))
for i, (u, v, ln) in enumerate(((-.030, -.018, .155), (.028, -.022, .185), (.002, .026, .205), (-.034, .026, .125))):
    b = q1 + side * u + V(0, v, 0) - Q * .03
    e = b + Q * ln
    B.tube([tuple(b) + (.0065,), tuple(e) + (.0065,)], CREAM, "Spine", 4)
    for k in range(3):                      # the feathers
        o = side * math.cos(k * 2.094 + i) + V(0, 1, 0) * math.sin(k * 2.094 + i)
        t = np.cross(Q, o) * .004
        f0, f1, f2, f3 = e - Q * .085, e - Q * .070 + o * .028, e + Q * .008 + o * .030, e - Q * .012
        B.add([p + d for p in (f0, f1, f2, f3) for d in (t, -t)], [(0, 2, 4, 6), (1, 3, 5, 7), (0, 1, 3, 2), (2, 3, 5, 4), (4, 5, 7, 6), (6, 7, 1, 0)],
              PALE if i % 2 else FUR, "Spine", rough=.6)
B.on_rig("hero_ranger_anims", "realm_ranger_lowpoly_anims")

# ================================================================ her bow-stick: the elven bow's plan in chunky facets
# standing as elf_bow_stick.glb does: z up, the blade bending toward +x, the string on the other side; the landmarks are the same
K = Low("realm_ranger_lowpoly_stick", 5)
WOOD, WOOD2, ICE, WRAP = "d9a551", "b97f35", "e8eef2", "2f5f9e"
none = lambda p: {}


def limb(rows, col, n=6):
    """rows (x, z, half-width, half-thickness)."""
    K.tube([(x, 0, z, t * 1.15, w * 1.2) for x, z, w, t in rows], col, none, n, 0)


limb([(.004, .470, .013, .012), (.002, .520, .018, .014), (.014, .585, .027, .016), (.004, .635, .016, .013), (.0, .672, .015, .013), (-.020, .690, .013, .011),
      (-.068, .698, .010, .009), (-.104, .712, .009, .008), (-.118, .737, .003, .004)], [WOOD, WOOD, WOOD2, WOOD2, WOOD, WOOD, WOOD, WOOD2])
limb([(.004, .385, .013, .012), (.010, .335, .020, .015), (.024, .265, .024, .016), (.012, .185, .016, .013), (.0, .125, .015, .012), (.002, .070, .020, .011)], [WOOD, WOOD, WOOD2, WOOD, WOOD])
limb([(.002, .372, .017, .015), (.002, .484, .017, .015)], WRAP)
for z in (.376, .428, .480):
    limb([(.002, z - .006, .0205, .018), (.002, z + .006, .0205, .018)], "e6ab3a")
for x, z, dx, dz, w in ((.036, .580, .012, .075, .013), (.040, .272, .020, -.070, .012), (-.012, .560, -.016, -.055, .010), (.016, .110, .040, .030, .010)):       # carved leaves
    p, t = V(x - dx * .5, 0, z - dz * .5), V(x + dx, 0, z + dz)
    a = unit(V(dz, 0, -dx)) * w
    K.add([p - a, p + V(0, -.013, 0), p + a, p + V(0, .013, 0), t], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (0, 1, 2, 3)], WOOD, none)
# the blade: a long slab of pale horn, its edge at the bottom
slab = [(.000, .040, .108, .0105), (.040, .018, .086, .0095), (.095, .004, .072, .0085), (.150, .000, .066, .0080), (.175, .012, .054, .0060)]
K.loft([[V(x, -t, lo), V(x, t, lo), V(x, t * 1.15, (lo + hi) / 2), V(x, t, hi), V(x, -t, hi), V(x, -t * 1.15, (lo + hi) / 2)] for x, lo, hi, t in slab], ICE, none)
K.loft([[V(x, -t * 1.3, lo - .001), V(x, t * 1.3, lo - .001), V(x, t * 1.3, hi + .002), V(x, -t * 1.3, hi + .002)] for x, lo, hi, t in ((.044, .017, .084, .0095), (.066, .011, .079, .0090))], WRAP, none)
for i, (x, z) in enumerate(((-.030, .340), (-.018, .318))):                      # two feathers off the grip
    K.add([V(0, 0, .385), V(x - .014, -.004, z), V(x, .005, z - .045), V(x + .014, -.004, z)], [(0, 1, 2), (0, 2, 3), (0, 1, 3), (1, 2, 3)], ("f1e7d2", "cfd8e2")[i], none)
at = len(K.tris)
K.tube([(-.104, 0, .706, .0028), (-.075, 0, .500, .0028), (-.048, 0, .310, .0028), (-.018, 0, .098, .0028)], "ffffff", none, 4)
K.string[at:] = [True] * (len(K.tris) - at)
K.stick("realm_ranger_lowpoly_stick", dict(fb_hand_z=.6536, fb_bend_z=.1212, fb_grip_z=.4297, fb_guard_w=.25, fb_shaft_x=0, fb_shaft_y=0, fb_fit_ice=1))
