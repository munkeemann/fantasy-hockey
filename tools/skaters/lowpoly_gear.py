"""The low-poly goalies' pads, knee caps, catching glove, blocker and stick paddle (#570; the owner: "but keep the whole low poly
look"): the same gear as goalie_gear.py's, piece for piece, in the facets of their bodies (lowpoly_kit.py): flat colours from
the bodies' own palette, no painted picture. The Realm's: leather pads with a roll down each side and steel lames between; a
bowed steel shield; a laced leather mitt with lames on its back. The Greenskins': hide, lashed with ribs and bones.

build_skater.py calls `make` for a low-poly goalie with the sizes and places the old gear has (they match what the sim's goalie
covers), and gets one skinned mesh (`fb_gear`) and the team's bands as plain faces for `fb_team`. Each piece stands in a space
of its own as there: metres, x across, z up (a hand's fingers up), -y out of its front (a glove's palm is +y).
"""
import math, os, sys

import bpy, bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lowpoly_kit as LK
from lowpoly_kit import V, unit, TEAM

FLAT = True                 # build_skater.py: the team's bands in facets too
TO_LOCAL = Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, -1, 0, 0), (0, 0, 0, 1)))       # a piece's space -> build_skater.py's frame()
MIRROR = Matrix.Scale(-1, 4, (1, 0, 0))

STEEL, STEEL2, STEEL3, IRON = "868c9a", "6e7482", "989eab", "55535f"
LEATHER, LEATHER2, DARK, TAN, GOLD = "643b23", "774629", "4a2c1e", "b27c46", "e6ab3a"
HIDE, HIDE2, HIDE3, THONG, BONE, BONE2 = "6b573e", "7e694a", "4f3f2d", "cdb98c", "eadfbf", "d3c49c"


def frac(x):
    return x - math.floor(x)


def rough(i, j=0):
    """-1 to 1, the same every time: the unevenness of a torn edge."""
    return 2 * frac(math.sin(i * 12.9898 + j * 78.233) * 43758.5453) - 1


class Gear(LK.Low):
    def __init__(self, name):
        super().__init__(name, 5)
        self.at, self.bands = [], []

    def add(self, pts, faces, col, w=None, away=None, rough=1.0):
        """A closed piece, once at each place the gear's piece goes. col: a colour, or a list of one a face."""
        for bone, T in self.at:
            q = [T @ Vector([float(x) for x in p]) for p in pts]
            if isinstance(col, str) and col == TEAM:
                bm = bmesh.new()
                vs = [bm.verts.new(p) for p in q]
                for f in faces:
                    bm.faces.new([vs[i] for i in f])
                bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
                if bm.calc_volume(signed=True) < 0:
                    bmesh.ops.reverse_faces(bm, faces=bm.faces)
                bmesh.ops.triangulate(bm, faces=bm.faces, quad_method="BEAUTY")
                bm.verts.index_update()
                self.bands.append(([v.co.copy() for v in bm.verts], [tuple(v.index for v in f.verts) for f in bm.faces], bone))
                bm.free()
            else:
                super().add(q, faces, (lambda f, m, n: col[f]) if isinstance(col, list) else col, bone, None, rough)

    def skin(self, rings, col, rough=1.0):
        """A closed skin over rings; col: a colour, one a band, or a function (band, side) -> one."""
        n, faces, cols = len(rings[0]), [], []
        c = col if callable(col) else (lambda i, j: col) if isinstance(col, str) else (lambda i, j: col[i])
        for i in range(len(rings) - 1):
            for j in range(n):
                faces.append((i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j))
                cols.append(c(i, j))
        faces += [tuple(range(n)), tuple(range((len(rings) - 1) * n, len(rings) * n))]
        cols += [c(0, 0), c(len(rings) - 2, 0)]
        self.add([p for r in rings for p in r], faces, col if col == TEAM else cols, rough=rough)

    def sheet(self, grid, back, col, rough=1.0):
        """A plate: grid[row][column] its front, `back` the way to its back; col: a colour or a function (row, column) -> one."""
        R, C = len(grid), len(grid[0])
        n = R * C
        pts = [V(*p) for r in grid for p in r]
        pts += [p + V(*back) for p in pts]
        c = (lambda i, j: col) if isinstance(col, str) else col
        faces, cols = [], []
        for i in range(R - 1):
            for j in range(C - 1):
                q = (i * C + j, i * C + j + 1, (i + 1) * C + j + 1, (i + 1) * C + j)
                faces += [q, tuple(k + n for k in reversed(q))]
                cols += [c(i, j)] * 2
        rim = [(j, j + 1) for j in range(C - 1)] + [(n - C + j, n - C + j + 1) for j in range(C - 1)] + \
              [(i * C, (i + 1) * C) for i in range(R - 1)] + [(i * C + C - 1, (i + 1) * C + C - 1) for i in range(R - 1)]
        for a, b in rim:
            faces.append((a, b, b + n, a + n))
            cols.append(c(min(a // C, R - 2), min(a % C, C - 2)))
        self.add(pts, faces, col if col == TEAM else cols, rough=rough)

    def rod(self, path, r, col, n=5, side=(0, -1, 0), turn=.5):
        """A tube along points, its radius (one or one a point)."""
        P = [V(*p) for p in path]
        rings = []
        for i, p in enumerate(P):
            d = unit(P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)])
            u = unit(V(*side) - d * float(V(*side) @ d))
            w = V(d[1] * u[2] - d[2] * u[1], d[2] * u[0] - d[0] * u[2], d[0] * u[1] - d[1] * u[0])
            k = r[i] if isinstance(r, (list, tuple)) else r
            rings.append(LK.ring(p, u, w, k, k, n, turn))
        self.skin(rings, col)

    def stud(self, p, r, col, out=(0, -1, 0)):
        """A rivet: a four-sided point, standing `out`."""
        p, d = V(*p), unit(out)
        u = V(1, 0, 0) if abs(d[0]) < .7 else V(0, 1, 0)
        w = unit(V(d[1] * u[2] - d[2] * u[1], d[2] * u[0] - d[0] * u[2], d[0] * u[1] - d[1] * u[0]))
        self.add([p + u * r, p + w * r, p - u * r, p - w * r, p + d * r * .8], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (0, 1, 2, 3)], col)

    def bone(self, a, b, r, col=BONE):
        """A long bone from a to b: a shaft that widens to two knuckles at each end."""
        a, b = V(*a), V(*b)
        d = unit(b - a)
        s = unit(V(-d[2], 0, d[0]))
        self.rod([a, a + (b - a) * .16, a + (b - a) * .84, b], [r, r * .72, r * .72, r], [col, BONE2 if col == BONE else col, col])
        for e, k in ((a, 1), (b, -1)):
            for t in (-1, 1):
                c = e + s * t * r * .72
                self.add([c - d * k * r * 1.0, c + d * k * r] + LK.ring(c, V(0, -1, 0), s, r * 1.12, r * .95, 4, .5),
                         [(0, 2 + i, 2 + (i + 1) % 4) for i in range(4)] + [(1, 2 + i, 2 + (i + 1) % 4) for i in range(4)], col)


def slab(X, y0, y1, c, grow=0.0):
    """A pad's outline seen from its top: back corners square, front ones cut by c (x, y)."""
    X, y0, y1 = X + grow, y0 - grow, y1 + grow
    return [(-X, y1), (-X, y0 + c), (-X + c, y0), (X - c, y0), (X, y0 + c), (X, y1)]


def narrow(z, Z, foot=.90):
    """A pad's width at z: its shin is narrower."""
    return foot + (1 - foot) * LK.step(-Z, Z * .5, z)


def realm_pad(g, size, zs, hh):
    X, Y, Z = (s * .5 for s in size)
    roll = .034
    # the leather: flat behind, its front set back to leave room for the rolls and the lames
    at = [(-Z, .93), (-Z + .025, 1), (0, 1), (Z - .025, 1), (Z, .93)]
    g.skin([[(x * k * narrow(z, Z), y, z) for x, y in slab(X, -Y * .45, Y, .03)] for z, k in at], [LEATHER, LEATHER2, LEATHER2, LEATHER])
    # a roll down each side, drawn in under every band
    stops = [(-Z + .012, .74), (-Z + .035, 1)]
    for a, b in zip([-Z + .035] + list(zs), list(zs) + [Z - .035]):
        stops += [((a + b) * .5, 1.10)] + ([(b, .86)] if b in zs else [])
    stops += [(Z - .035, 1), (Z - .012, .74)]
    for s in (-1, 1):
        g.rod([(s * (X - roll) * narrow(z, Z), -Y + roll + .010, z) for z, _ in stops], [roll * k for _, k in stops], LEATHER2, 6)
    # the lames, each lapping over the one below, a ridge down their middle
    edges = [-Z + .02] + list(zs) + [Z - .02]
    for i in range(len(edges) - 1):
        lo, hi = edges[i] - .012, edges[i + 1] + .010
        rows = []
        for z, y in ((lo, -Y - .008), (hi, -Y + .020)):
            w = (X - .046) * narrow(z, Z)
            rows.append([(-w, y + .030, z), (-w * .55, y + .008, z), (0, y - .006, z), (w * .55, y + .008, z), (w, y + .030, z)])
        g.sheet(rows, (0, .030, 0), lambda r, c: (STEEL2, STEEL, STEEL, STEEL2)[c])
    for z in zs:            # the team's bands, all the way round, and a buckle on each
        k = narrow(z, Z)
        g.skin([[(x * k, y, z + h) for x, y in [(-X, Y), (-X, -Y + .034), (-X + .034, -Y - .006), (0, -Y - .018), (X - .034, -Y - .006), (X, -Y + .034), (X, Y)]
                 for x, y in [(x * (1 + .008 / X), y + (.007 if y > 0 else -.002))]] for h in (-hh, hh)], TEAM)
        for s in (-1, 1):
            g.stud((s * (X - .056) * k, -Y - .009, z), .013, GOLD)


def realm_knee(g, size):
    X, Y, Z = (s * .5 for s in size)
    g.skin([[(x * k, y, z) for x, y in slab(X, -Y * .35, Y, .03)] for z, k in ((-Z, .90), (-Z + .03, 1), (Z - .03, 1), (Z, .90))], [LEATHER, LEATHER2, LEATHER])
    oval = lambda k, y, lift=0: [(X * k * math.cos(t), y - lift * abs(math.sin(t)), Z * k * math.sin(t)) for t in ((i + .5) * math.tau / 10 for i in range(10))]
    g.skin([oval(.97, Y * .05), oval(.97, -Y * .42), oval(.80, -Y * .62)], [IRON, STEEL2])           # the rolled rim
    g.skin([oval(.80, -Y * .30), oval(.78, -Y * .66), oval(.52, -Y * .98), [(x * (.22 if abs(x) > X * .05 else 1), y, z * 1.25) for x, y, z in oval(.42, -Y * 1.16)]],
           lambda i, j: STEEL if j % 2 or i == 2 else STEEL2)
    for t in (.6, math.pi - .6, -.6, math.pi + .6):
        g.stud((math.cos(t) * X * .90, -Y * .50, math.sin(t) * Z * .90), .012, GOLD)


# the glove's outline: (degrees from the fingers' way toward the thumb's side, how far out, how deep the cut between thumb and fingers goes)
MITT = ((2, 1.0, 1), (8, .99, .60), (23, 1.0, .50), (39, .99, .60), (46, 1.0, 1), (68, 1.0, 1), (92, .97, 1), (120, 1.0, 1), (150, .97, 1), (180, .97, 1),
        (210, .97, 1), (238, 1.0, 1), (262, .94, 1), (282, 1.02, 1), (300, .94, 1), (318, 1.02, 1), (334, .94, 1), (348, 1.02, 1))


def mitt(g, size, out, out2, rim, inside, pocket):
    """The catching glove: a round mitt, its palm scooped to a pocket, thumb and fingers with a cut between."""
    X, Y, Z = (s * .5 for s in size)

    def row(k, y):
        r = []
        for a, far, cut in MITT:
            q, t = min(k * far, cut), math.radians(a)
            r.append((math.sin(t) * q * X * .96, y * Y, -Z * .06 + math.cos(t) * q * Z * .94))
        return r
    g.skin([row(.46, -1.0), row(.80, -.76), row(1.0, -.18), row(1.03, .42), row(.93, .88), row(.74, .84), row(.62, .30), row(.34, .06)],
           lambda i, j: ((out, out2)[j % 2], (out2, out)[j % 2], out, rim, rim, inside, inside, pocket)[i] if i < 7 else pocket)


def rim_at(a, k, y, size):
    X, Y, Z = (s * .5 for s in size)
    t = math.radians(a)
    return (math.sin(t) * k * X * .96, y * Y, -Z * .06 + math.cos(t) * k * Z * .94)


def dress(g, size, lace, web, r):
    """The laces over a mitt's rim, and the net between its thumb and fingers."""
    X, Y, Z = (s * .5 for s in size)
    for a, far, _ in MITT[5:-1]:                # (along its edges: between them they would stand off it)
        g.rod([rim_at(a, far * k, y, size) for k, y in ((.985, -.20), (1.022, .42), (.927, .88), (.78, .855))], .0075, lace, 3, side=(.3, .2, .9))
    c, s = math.cos(.45), math.sin(.45)
    w, h = X * .34, Z * .43
    at = lambda u, v, y=0.0: (X * .35 + u * c + v * s, Y * .10 + y, Z * .56 - u * s + v * c)
    lo, hi = -.42 * h, .86 * h
    for m in (1, -1):                           # crossed cords, those one way over those the other
        for c0 in (-.13, -.02, .09, .20):
            c0 *= Z / .34
            us = sorted(((lo - c0) / (m * 1.15), (hi - c0) / (m * 1.15)))
            u0, u1 = max(-w, us[0]), min(w, us[1])
            if u1 - u0 > .03:
                g.rod([at(u, m * 1.15 * u + c0, m * .006) for u in (u0, u1)], r * .9, web, 4)
    g.rod([at(-w, lo), at(-w, hi), at(-w * .55, h), at(w * .55, h), at(w, hi), at(w, lo)], r * 1.3, web, 4)


def cuff(g, size, hh, col, edge, torn=0.0):
    X, Y, Z = (s * .5 for s in size)
    row = lambda k, z, e=0.0: [(X * k * math.cos(t), Y * k * math.sin(t), z + e * rough(i, int(z * 1000))) for i, t in enumerate((i + .5) * math.tau / 9 for i in range(9))]
    g.skin([row(1.0, -Z, torn), row(1.03, -Z + .018), row(.96, 0), row(.91, Z - .018), row(.90, Z, torn)], [edge, col, col, edge])
    g.skin([row(1.07, -hh, torn), row(1.02, hh, torn)], TEAM)


def realm_glove(g, size):
    X, Y, Z = (s * .5 for s in size)
    mitt(g, size, LEATHER, DARK, LEATHER2, TAN, "c89159")
    dress(g, size, "d9b67c", DARK, .0125)
    back = lambda x, z: -Y * (.05 + .95 * math.sqrt(max(.04, 1 - (x / (X * .96)) ** 2 - ((z + Z * .06) / (Z * .94)) ** 2)))
    for i in range(4):                          # four lames down its back
        z0 = -Z * .62 + i * Z * .33
        w = X * (.66 - .06 * i)
        rows = [[(-X * .06 + w * f, back(-X * .06 + w * f, z) - o, z) for f in (-1, -.5, 0, .5, 1)] for z, o in ((z0, .010), (z0 + Z * .36, .022))]
        g.sheet(rows, (0, .022, 0), lambda r, c: (STEEL2, STEEL, STEEL3, STEEL)[c])


def board(X, Z, c, y, bow, cols=(-1, -.5, 0, .5, 1)):
    """A plate's front with its corners cut: rows of points, bowed about its middle."""
    rows = []
    for z, w in ((-Z, X - c), (-Z + c, X), (Z - c, X), (Z, X - c)):
        rows.append([(f * w, y + bow(f * w, z), z) for f in cols])
    return rows


def realm_blocker(g, size, hh):
    X, Y, Z = (s * .5 for s in size)
    bow = lambda x, z: .046 * abs(x / X) ** 1.4 + .010 * (z / Z) ** 2 - .020
    shade = lambda r, c: (STEEL2, STEEL, STEEL3, STEEL)[c]
    g.sheet(board(X, Z, .050, -.010, bow), (0, .034, 0), LEATHER2)                       # leather, a hand's breadth of it round the steel
    g.sheet(board(X - .030, Z - .030, .040, -.024, bow), (0, .020, 0), shade)
    g.sheet(board(X - .045, Z - .045, .034, .016, bow), (0, .018, 0), shade)            # a second plate inside: the shooter sees that side
    cols = (-1, -.5, 0, .5, 1)
    g.sheet([[(f * (X + .006), -.032 + bow(f * X, 0), z) for f in cols] for z in (-hh, hh)], (0, .074, 0), TEAM)
    for s in (-1, 1):
        for z in (-Z + .066, -Z * .40, Z * .40, Z - .066):
            x = s * (X - .058)
            g.stud((x, -.024 + bow(x, z), z), .012, GOLD)
            g.stud((s * (X - .072), .034 + bow(X - .072, z), z), .012, GOLD, (0, 1, 0))


def paddle(g, size, a, b, ends, n, slant):
    """The stick's wide part, bound round in two colours, a cap at each end."""
    X, Y, Z = (s * .5 for s in size)
    sq = lambda k, z, t=0.0: [(x * X * k, y * Y * (1 + (k - 1) * .3), z + t * y) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    zs = [-Z + .012 + (2 * Z - .024) * i / n for i in range(n + 1)]
    g.skin([sq(1.0 if i % 2 else 1.14, z, slant if 0 < i < n else 0) for i, z in enumerate(zs)], [(a, b)[i % 2] for i in range(n)])
    for s in (-1, 1):
        g.skin([sq(1.35, s * (Z - .030)), sq(1.35, s * Z)], ends)


def green_pad(g, size, zs, hh):
    X, Y, Z = (s * .5 for s in size)
    edges = [-Z + .02] + list(zs) + [Z - .02]
    mids = [(a + b) * .5 for a, b in zip(edges, edges[1:])]
    # the hide: thick between the bands, its ends torn
    stops = [(-Z + .020, .92, .010)]
    for i, m in enumerate(mids):
        stops += [(m, 1.0 + .02 * rough(i, 3), .006)] + ([(zs[i], .95, 0)] if i < len(zs) else [])
    stops += [(Z - .020, .92, .010)]
    rings = []
    for i, (z, k, e) in enumerate(stops):
        w = k * narrow(z, Z)
        rings.append([(x * w, y * (1 if y > 0 else k), z + e * rough(i, j) * 1.3) for j, (x, y) in
                      enumerate([(-X, Y), (-X, -Y * .35), (-X * .78, -Y * .86), (0, -Y * .94), (X * .78, -Y * .86), (X, -Y * .35), (X, Y), (0, Y)])])
    g.skin(rings, lambda i, j: (HIDE, HIDE2, HIDE)[(i + 2 * j) % 3])
    for i, z in enumerate(mids):                # a rib lashed across each
        k = narrow(z, Z)
        g.rod([(x * X * k, y * Y, z + h) for x, y, h in ((-.90, -.66, .014), (-.50, -1.0, -.004), (0, -1.10, -.012), (.50, -1.0, -.004), (.90, -.66, .014))],
              [.027, .019, .021, .019, .027], [BONE, BONE2, BONE, BONE2], 5)
        for s in (-1, 1):
            g.rod([(s * .030, -Y * 1.02, z - .046), (s * .012, -Y * 1.10 - .022, z - .012), (-s * .020, -Y * 1.02, z + .024)], .0078, THONG, 3)
    for i, z in enumerate(zs):
        k = narrow(z, Z) * (1 + .010 / X)
        ring = [(-X, Y + .009), (-X, -Y * .36), (-X * .78, -Y * .93), (0, -Y * 1.01), (X * .78, -Y * .93), (X, -Y * .36), (X, Y + .009)]
        g.skin([[(x * k, y, z + s * (hh + .007 * rough(j, i + s))) for j, (x, y) in enumerate(ring)] for s in (-1, 1)], TEAM)


def green_knee(g, size):
    X, Y, Z = (s * .5 for s in size)
    g.skin([[(x * k * .97, y, z + .010 * rough(j, i)) for j, (x, y) in enumerate(slab(X, -Y * .45, Y, .04))] for i, (z, k) in
            enumerate(((-Z + .012, .88), (-Z + .035, 1), (Z - .035, 1), (Z - .012, .88)))], [HIDE3, HIDE, HIDE2])
    # some big beast's brow: wide and heavy above, narrow below
    outline = ((-.30, -.78), (.30, -.78), (.58, -.34), (.74, .22), (.58, .74), (0, .88), (-.58, .74), (-.74, .22), (-.58, -.34))
    row = lambda k, y, up=0.0: [(x * X * k, y * Y, z * Z * k + up) for x, z in outline]
    g.skin([row(1, -.30), row(1, -.62), row(.72, -1.02, .012), row(.34, -1.16, .016)], lambda i, j: BONE if (i + j) % 3 else BONE2)
    g.rod([(-X * .62, -Y * .78, Z * .30), (-X * .28, -Y * 1.16, Z * .44), (X * .28, -Y * 1.16, Z * .44), (X * .62, -Y * .78, Z * .30)], [.016, .024, .024, .016], BONE, 5)
    for a, b in (((.00, .30), (.05, .02)), ((.05, .02), (-.03, -.20)), ((-.03, -.20), (.03, -.52))):        # the crack down it
        y = lambda z: -Y * (1.17 if z > -.25 else .98)
        g.rod([(a[0] * X, y(a[1]), a[1] * Z), (b[0] * X, y(b[1]), b[1] * Z)], .006, "54432f", 3)
    for s in (-1, 1):                           # a tusk either side
        g.rod([(s * X * .62, -Y * .45, -Z * .36), (s * X * .84, -Y * .95, -Z * .12), (s * X * .90, -Y * 1.16, Z * .36)], [.029, .024, .004], [BONE2, BONE], 5)


def green_glove(g, size):
    X, Y, Z = (s * .5 for s in size)
    mitt(g, size, HIDE, HIDE3, HIDE, HIDE2, "ab9269")
    dress(g, size, THONG, "b7a47b", .0125)
    for i, x in enumerate((-.52, -.20, .12)):   # finger bones down its back
        y = lambda f: -Y * (.98 * math.sqrt(max(.05, 1 - x * x - f * f)) + .06)
        for f0, f1 in ((-.50, -.04), (.08, (.50, .58, .46)[i])):
            g.bone((X * x, y(f0), Z * f0), (X * x * 1.04, y(f1), Z * f1), .021)


def green_blocker(g, size, hh):
    X, Y, Z = (s * .5 for s in size)
    f = .022
    x, z = X - f, Z - f
    sag = lambda a, b: .012 * math.cos(a / X * 1.5) * math.cos(b / Z * 1.5)
    rows = [[(u * (x - .010), -.012 + sag(u * X, v * Z) + .005 * rough(i, j), v * (z - .010)) for j, u in enumerate((-1, -.5, 0, .5, 1))] for i, v in enumerate((-1, -.5, 0, .5, 1))]
    g.sheet(rows, (0, .020, 0), lambda r, c: (HIDE, HIDE2, HIDE, HIDE3)[(r * 3 + c * 2 + r * c) % 4], rough=1.6)
    for s in (-1, 1):
        g.bone((s * x, .002, -z * .95), (s * x, .002, z * .95), f * 1.30)
        g.bone((-x * .84, -.004, s * z), (x * .84, -.004, s * z), f * 1.30)
        for q in (-.66, -.36, .36, .66):        # laced into the frame, over it and round
            g.rod([(s * (x - .050), -.016, q * z), (s * x, -.026, q * z + .007), (s * (x + .024), .002, q * z + .010), (s * x, .029, q * z + .012), (s * (x - .046), .014, q * z + .014)], .0078, THONG, 3, side=(0, 0, 1))
        for q in (-.45, 0, .45):
            g.rod([(q * x, -.016, s * (z - .050)), (q * x + .007, -.032, s * z), (q * x + .010, -.004, s * (z + .024)), (q * x + .012, .023, s * z), (q * x + .014, .014, s * (z - .046))], .0078, THONG, 3, side=(1, 0, 0))
    cols = (-1.0, -.90, -.45, 0, .45, .90, 1.0)
    front = lambda u: (-.008, -.036, -.022, -.016, -.022, -.036, -.008)[cols.index(u)]
    grid = [[(u * (X + .007), front(u), s * (hh + .007 * rough(j, s))) for j, u in enumerate(cols)] for s in (-1, 1)]
    back = [[(u * (X + .007), (.008, .026, .030, .034, .030, .026, .008)[j], p[2]) for j, (u, p) in enumerate(zip(cols, r))] for r in grid]
    g.skin([grid[0] + back[0][::-1][1:-1], grid[1] + back[1][::-1][1:-1]], TEAM)


def make(style, d, places):
    """The gear on a body. places: {piece: [(bone, the frame() matrix of its middle, mirrored?)]}.
    -> (the mesh object in world space with a vertex group a bone, [(points, faces, bone)] of the team's bands)."""
    g = Gear("GoalieGear")
    realm = style == "realm"
    for name, at in places.items():
        g.at = [(bone, M @ TO_LOCAL @ (MIRROR if flip else Matrix())) for bone, M, flip in at]
        n, t = len(g.tris), sum(len(b[1]) for b in g.bands)
        if name == "pad":
            (realm_pad if realm else green_pad)(g, d["pad"], d["bands"], d["band_h"])
        elif name == "knee":
            (realm_knee if realm else green_knee)(g, d["knee"])
        elif name == "glove":
            (realm_glove if realm else green_glove)(g, d["glove"])
        elif name == "cuff":
            cuff(g, d["cuff"], d["band_h"], *((STEEL2, STEEL) if realm else (HIDE, HIDE2, .008)))
        elif name == "blocker":
            (realm_blocker if realm else green_blocker)(g, d["blocker"], d["band_h"])
        elif name == "paddle":
            paddle(g, d["paddle"], *((LEATHER, DARK, STEEL, 10, .010) if realm else (HIDE, THONG, BONE2, 9, .016)))
        print("GEAR %s %s: %d triangles, %d in the team's bands" % (style, name, len(g.tris) - n, sum(len(b[1]) for b in g.bands) - t))
    was, LK.SIDE = LK.SIDE, 512
    me = g.mesh()
    LK.SIDE = was
    m = me.materials[0]
    m.name = "fb_gear"
    next(x for x in m.node_tree.nodes if x.type == "TEX_IMAGE").image.name = "fb_gear"
    ob = bpy.data.objects.new("GoalieGear", me)
    bpy.context.scene.collection.objects.link(ob)
    bone_of = [next(iter(w)) for w in g.w]
    for b in dict.fromkeys(bone_of):
        ob.vertex_groups.new(name=b).add([i for i, n in enumerate(bone_of) if n == b], 1.0, "REPLACE")
    print("GEAR %s: %d triangles, %d in the team's bands" % (style, len(g.tris), sum(len(t[1]) for t in g.bands)))
    return ob, g.bands
