"""What the big low-poly fighters share (#503: the Barbarians, the Greenskins' Paladin, Defender and Dragon-Knight): an orc's heavy brow,
jaw and tusks, muscles, marks laid on a chest or a tabard, tabards that follow the body, plate skirts, fur, horns; and the two Barbarians'
one war cleaver. On top of lowpoly_people.py; used by make_<look>_lowpoly.py."""
from lowpoly_people import *


def horn(P, pts, r, col, w="Head", n=6, tip=.06):
    """A horn, spike or plume through points (metres), r thick at its root; r may also be a radius a point."""
    m = len(pts) - 1
    rs = r if isinstance(r, (list, tuple)) else [r * (1 - (1 - tip) * (i / m) ** 1.3) for i in range(m + 1)]
    d = unit(V(*pts[-1]) - V(*pts[0]))
    P.tube([tuple(p) + (q,) for p, q in zip(pts, rs)], col, w, n, .5, (0, -1, 0) if abs(d[1]) < .85 else (1, 0, 0))


def finish(P, top, above):
    """Done, the model exactly `top` metres tall (the build sizes a body by its height: the original's), what is over `above` fitted to it."""
    hi = max(p[2] for p in P.co)
    f = (top - above) / (hi - above)
    print("TALL %.3f, wanted %.3f: over %.2f times %.3f" % (hi, top, above, f))
    if not .8 < f < 1.25:
        raise SystemExit("too far off the original's height")
    P.co = [(x, y, above + (z - above) * f if z > above else z) for x, y, z in P.co]
    P.done()


# ---------------------------------------------------------------- the body's surface
def surface(rows):
    """The front of a trunk of these rows: S(level, x) -> how far ahead of the body's middle it is there (the back: S(level, x, -1))."""
    lv = [r[0] for r in rows]

    def S(level, x=0.0, side=1):
        rx, ry, dy = (float(np.interp(level, lv, [r[i] if len(r) > i else 0 for r in rows])) for i in (1, 2, 3))
        return ry * math.sqrt(max(.08, 1 - (x / rx) ** 2)) * .985 - dy * side
    return S


def level(P, z):
    """The level at a height in metres."""
    return (z - P.lz[0]) / (.1 * P.k) if z < P.lz[0] else (5 + (z - P.lz[5]) / (.1 * P.k) if z > P.lz[5] else float(np.interp(z, P.lz, range(6))))


def decal(P, S, at, outline, out, col, side=1, bulge=.0015, w=None, sink=.012):
    """A flat shape on the body: outline (x, up) from the level `at` (the Ranger's metres), `out` proud of the surface S; bulge: its middle
    further out, for a muscle. side -1: on the back."""
    z0, n = P.z(at), len(outline)

    def put(x, u, o):
        l = level(P, z0 + u * P.k)
        return P.at(l, x, (S(l, x, side) + o) * side)
    cx, cu = (sum(p[i] for p in outline) / n for i in (0, 1))
    pts = [put(x, u, out) for x, u in outline] + [put(x, u, -sink) for x, u in outline] + [put(cx, cu, out + bulge)]
    P.add(pts, [(i, (i + 1) % n, 2 * n) for i in range(n)] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)] + [tuple(range(n, 2 * n))], col, w or P.torso, rough=.4)


def muscle(P, S, at, outline, out, col, inner=.62):
    """A muscle: a shape on the body with a flat top."""
    z0, n = P.z(at), len(outline)
    cx, cu = (sum(p[i] for p in outline) / n for i in (0, 1))

    def put(x, u, o):
        l = level(P, z0 + u * P.k)
        return P.at(l, x, S(l, x) + o)
    pts = [put(x, u, -.010) for x, u in outline] + [put(cx + (x - cx) * inner, cu + (u - cu) * inner, out) for x, u in outline]
    P.add(pts, [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)] + [tuple(range(n, 2 * n)), tuple(range(n))], col, P.torso, rough=.35)


def chest(P, S, col, shade, wide=.23, at=3.9, abs_=True):
    """A bare chest: two slabs of muscle and four on the belly."""
    f = wide / .23
    for s in (1, -1):
        muscle(P, S, at, [(x * s * f, u * f) for x, u in ((.008, .075), (.110, .090), (.185, .040), (.165, -.045), (.095, -.075), (.012, -.052))], .020, col, .72)
        if abs_:
            for u, h, x1 in ((-.125, .034, .088), (-.205, .034, .080)):
                muscle(P, S, at, [(x * s * f, (u + y) * f) for x, y in ((.008, h), (x1, h * .8), (x1 * .95, -h * .8), (.008, -h))], .010, shade if u < -.2 else col, .66)


def tabard(P, S, rows, col, lining=DEEP, side=1, trim=None, tip=.05, n=5, off=.016, ragged=0.0, most=.8):
    """Cloth down the body's front (side -1: back), rows (level, half-width[, how far out where it hangs free]), top down; trim: its last
    band's colour (and, a hem's, only there)."""
    k, g = P.k, []
    for i, r in enumerate(rows):
        lv, hw = r[:2]
        row = []
        for j in range(n):
            u = 2 * j / (n - 1) - 1
            o = (r[2] - abs(u) ** 2 * .022) if len(r) > 2 else S(lv, hw * u, side) + off
            dz = 0
            if i == len(rows) - 1:
                dz = -(tip * (1 - abs(u))) - (ragged if j % 2 else 0)
            row.append(P.at(lv, hw * u, o * side) + V(0, 0, dz * k))
        g.append(row)
    d = V(0, .010 * k * side, 0)
    out = (lambda r, c: trim if r == len(rows) - 2 else (col(r, c) if callable(col) else col)) if trim else col
    P.cloth(g, lambda r, c: d, out, lining, P.hang(1.4, rows[-1][0], most) if rows[-1][0] < 1 else P.torso)


def tassets(P, rows, angles, half, col, trim=None, most=.8, thick=.016):
    """A skirt of separate plates in lames: rows (level, half-width, half-depth) top down; angles in degrees round him (-90 the front)."""
    for a in angles:
        w = P.hang(rows[0][0], rows[-1][0], most)
        for i in range(len(rows) - 1):
            g = []
            for j, (lv, rx, ry) in enumerate((rows[i], rows[i + 1])):
                f = 1 + .05 * j
                g.append([V(rx * f * math.cos(b) * P.k, P.y(lv) + ry * f * math.sin(b) * P.k, P.z(lv) - (.014 * j * P.k if q == 1 else 0)) for q, b in enumerate(math.radians(a + d) for d in (-half, 0, half))])
            c = col[i % len(col)] if isinstance(col, (list, tuple)) else col
            P.cloth(g, lambda r, c_: unit(V(0, P.y(1), g[r][c_][2]) - g[r][c_]) * thick * P.k, trim if trim and i == len(rows) - 2 else c, DARK, w)


def fur(P, rx, front, back, col, col2, top=6.0, low=3.6, C=16, jag=.060, gap=38):
    """A thick fur collar in two coats of tufts, over the shoulders and high behind the neck, open `gap` degrees either side of the front."""
    k, zt, zl, zs = P.k, P.z(top), P.z(low), P.J["LeftArm"][2]
    for q, (o, c) in enumerate(((1.0, col2), (.82, col))):
        rows = []
        for i in range(C + 1):
            t = math.radians(-90 + gap + (360 - 2 * gap) * i / C)
            x, y = math.cos(t), math.sin(t)
            up = zt - (.075 * k if y < -.2 else 0) * min(1, (-y - .2) / .5)          # lower at the throat
            lo = zl * (1 - abs(x) ** 1.6) + (zs + .040 * k) * abs(x) ** 1.6 + q * .055 * k
            row = []
            for f, h, j in ((.36, .72, 0), (.42, 1.0, 0), (.62, 1.05, 0), (.88, .92, .2), (1.0, .0, 1), (.84, .04, .6), (.60, .55, 0)):
                g = 1 + (.05 if (i + q) % 2 else -.03) * (f > .7)
                r = V(rx * o * x, (back if y > 0 else front) * o * y, 0) * f * g * k
                row.append(V(r[0], P.y(4.5) + r[1], lo + (up + .02 * q * k - lo) * h - (jag if (i + q) % 2 else -jag * .3) * k * j))
            rows.append(row)
        P.loft(rows, c, P.draped, (True, True), None, 1.7)


def shoulders(P, lames, rim=None, lean=.55, ang=1.55, flange=0.0, n=7, thick=.018):
    """Big shoulder plates: arched lames (from, radius, to, radius, colour) out along the shoulder, the lowest given last; rim: each one's outer
    edge; flange: a guard standing up at the neck's side. lean: how level they lie on a hanging arm. Gives {side: (a point of it, weights)}."""
    k, Y, got = P.k, V(0, 1, 0), {}
    for s, side in ((1, "Left"), (-1, "Right")):
        sh, _, _, U, _ = P.al[side]
        A = unit(U * (1 - lean) + V(s, 0, 0) * lean)
        Z = unit(np.cross(A, Y) * s)

        def at(u, a, r, sh=sh, A=A, Z=Z):
            return sh + (A * u + Y * math.sin(a) * r * .95 + Z * math.cos(a) * r) * k

        def w(p, side=side):
            return {side + "Arm": .48, side + "Shoulder": .52}
        arch = lambda u, r, a=ang: [at(u, a * (2 * i / (n - 1) - 1), r) for i in range(n)]
        for u0, r0, u1, r1, c in reversed(lames):
            m = u1 - .026
            g = [arch(u0, r0), arch((u0 + m) / 2, (r0 + r1) / 2 + .010), arch(m, r1)] + [arch(u1, r1 + .004)]
            P.cloth(g, lambda r, q: -Z * thick * k, lambda r, q, c=c: rim if rim and r == 2 else c, DARK, w)
        if flange:
            u0, r0 = lames[0][:2]
            g = [arch(u0 + .012, r0 - .004, ang * .92), [at(u0 - .012, a, r0 + flange * math.cos(a) ** .5) for a in (ang * .92 * (2 * i / (n - 1) - 1) for i in range(n))]]
            P.cloth(g, lambda r, q: A * .020 * k, rim or lames[0][4], rim or DARK, w)
        got[side] = at, w
    return got


# ---------------------------------------------------------------- an orc's face
def glare(P, iris, size=.74, white="ecdca6", dx=.002):
    """An orc's small deep eyes (the ridge comes down over them)."""
    P.eyes(iris, None, size=size, white=white, dx=dx)


def brow_ridge(P, col, z=1.631, wide=.110, out=.034, tall=.026, cross=.014):
    """A heavy brow over the eyes, its middle lower."""
    rows = []
    for u in (-1, -.55, -.12, .12, .55, 1):
        x, zz, o = wide * u, z - cross * (1 - abs(u)) + .004 * abs(u), out * (1 - .45 * abs(u) ** 2)
        rows.append([P.on_face(x, zz + tall, .000), P.on_face(x, zz + tall * .35, o), P.on_face(x, zz - tall * .5, o * .92), P.on_face(x, zz - tall * .75, -.004), P.on_face(x, zz, -.012)])
    P.loft(rows, col, "Head", rough=.6)


def underjaw(P, col, wide=.082, out=.038, lo=1.452, hi=1.518, mouth="3a1a18", tusk=BONE, tx=.046, long=.066, r=.018, lean=.010):
    """A jaw that juts under the mouth, two tusks up out of it."""
    rows = []
    for u in (-1, -.6, 0, .6, 1):
        x, o = wide * u, out * (1 - .5 * u * u)
        rows.append([P.on_face(x, hi, -.006), P.on_face(x, hi, o * .75), P.on_face(x, (lo + hi) / 2, o), P.on_face(x, lo, o * .55), P.on_face(x, lo, -.012)])
    P.loft(rows, col, "Head", rough=.6)
    P.patch([(-wide * .92, hi + .004), (-wide * .4, hi + .014), (wide * .4, hi + .014), (wide * .92, hi + .004), (wide * .6, hi - .004), (-wide * .6, hi - .004)], .006, mouth)
    for s in (1, -1):
        a = P.on_face(tx * s, hi - .008, out * .45)
        h = P.hs
        P.cone(a, a + V(lean * s, -.010, long) * h, r * h, tusk, "Head", 5, a + V(lean * 1.2 * s, -.020, long * .5) * h)


# ---------------------------------------------------------------- the Barbarians' stick
def cleaver(look):
    """The war cleaver both Barbarians carry (war_cleaver_meshy's plan: hilt, crossguard, a broad blade that bends into a hockey blade; it lies
    centred, z -.476 to .476). Its landmarks are what build_skater.py finds on the original by itself: it is fitted the same."""
    K = Stick(look, "war_cleaver_meshy")
    K.marks = {"fb_hand_z": .3692, "fb_guard_w": .1924, "fb_bend_z": -.2695, "fb_shaft_x": -.047, "fb_shaft_y": 0.0}
    X, BLACK, EDGE, IRON2 = -.047, "44434a", "b4b7bd", "77767c"
    # the hilt: a studded pommel, a wrapped grip, the guard
    K.shaft([(.400, .016, .016, X), (.23, .0165, .0165, X)], "6b3a24")
    for z in (.262, .312, .362):
        K.wrap(z, z + .026, .0195, TEAM, X)
    K.gem((X, 0, .432), (.030, .030, .030), IRON2, NONE, 6)
    K.leaf((X, .445), (X, .476), .012, EDGE)
    for s in (1, -1):
        K.leaf((X + .018 * s, .432), (X + .050 * s, .432), .011, EDGE, .011)
        K.leaf((X, -.018 * s, .432), (X, -.046 * s, .432), .011, EDGE, .011)
    g = [(X - .096, .222, .030), (X - .080, .214, .020), (X - .03, .209, .017), (X + .03, .209, .017), (X + .080, .214, .020), (X + .096, .222, .030)]
    K.loft([[V(x, -h * .85, z - h * .6), V(x, h * .85, z - h * .6), V(x, h * .85, z + h * .6), V(x, -h * .85, z + h * .6)] for x, z, h in g], EDGE, NONE)
    # the blade: (its back, its edge) down to the toe
    rows = [((-.013, .200), (-.081, .200)), ((-.013, .060), (-.084, .060)), ((-.013, -.060), (-.078, -.066)), ((-.013, -.180), (-.084, -.180)), ((-.011, -.262), (-.086, -.285)),
            ((.004, -.302), (-.080, -.336)), ((.040, -.334), (-.052, -.380)), ((.088, -.372), (.010, -.430)), ((.143, -.408), (.108, -.476))]
    ring_ = []
    for b, e in rows:
        b, e = V(b[0], 0, b[1]), V(e[0], 0, e[1])
        m, t = b + (e - b) * .66, .0145
        ring_.append([b + V(0, -t, 0), m + V(0, -t, 0), e + V(0, -.002, 0), e + V(0, .002, 0), m + V(0, t, 0), b + V(0, t, 0)])
    K.loft(ring_, lambda f, m, n: EDGE if f < 48 and f % 6 in (1, 2, 3) else BLACK, NONE)
    # the team's cloth round its root, two riveted iron bands lower down
    box = lambda z0, z1, o, col, lean=0: K.loft([[V(-.010 + o * .6, -.0145 - o, z + lean), V(-.010 + o * .6, .0145 + o, z + lean), V(-.086 - o * .6, .0145 + o, z), V(-.086 - o * .6, -.0145 - o, z)] for z in (z0, z1)], col, NONE)
    box(.140, .176, .006, TEAM, .012)
    box(.092, .128, .006, TEAM, -.012)
    for z in (-.196, -.252):
        box(z, z + .030, .008, IRON2)
        for s in (1, -1):
            K.gem((X, -.0225 * s, z + .015), (.005, .008, .008), EDGE, NONE, 4, (0, 1, 0), (1, 0, 0))
    K.done()
