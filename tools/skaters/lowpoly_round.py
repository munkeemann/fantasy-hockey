"""What the round low-poly characters share beyond lowpoly_people.py (#503): the fat Bulwarks, the frog Druid and the penguins,
whose bodies are their own slices rather than a person's trunk. Round is a Person with a body in metres: rows (z, half-width, depth in
front, depth behind[, its middle's y]) from the bottom up, as the originals' Lathes are (make_realm_bulwark.py), and pieces laid on it:

    P = Round("realm_bulwark", "realm_bulwark", BODY, up=.07)      # up, ahead: the kit's head moved (metres)
    P.shell([(z, grow) ...], col); P.band(z, h, grow, col); P.wrap(...); P.star(P.out(angle, z), ...)

Angles go round the body: 0 in front, + toward its left. Everything here is in this body's own metres, not the Ranger's.
"""
from lowpoly_people import *

PI = math.pi


def bez(rows, n=3):
    """A smooth run through rows of numbers (Catmull-Rom), n steps between each two."""
    R = [V(*r) for r in rows]
    R = [2 * R[0] - R[1]] + R + [2 * R[-1] - R[-2]]
    out = []
    for i in range(1, len(R) - 2):
        a, b, c, d = R[i - 1:i + 3]
        for t in (j / n for j in range(n)):
            out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out + [R[-2]]


class Round(Person):
    def __init__(self, look, source, body, up=0.0, ahead=0.0, p=2.15, drape=(.86, .54, .94, .5), **more):
        """drape: cloth under the hips: from where to where it takes to the thighs, how much of it, and how much of that to the shins."""
        super().__init__(look, source, **more)
        self.body, self.up, self.ahead, self.p, self.dr = body, up, ahead, p, drape

    def h(self, x, y=None, z=None):
        return super().h(x, y, z) + V(0, -self.ahead, self.up)

    # ------------------------------------------------------------ the body's surface
    def out(self, a, z, grow=0.0, body=None):
        """The point of the body's side at angle a and height z, `grow` proud of it."""
        B = body or self.body
        rx, rf, rb, cy = (float(np.interp(z, [r[0] for r in B], [r[i] if i < len(r) else 0.0 for r in B])) for i in range(1, 5))
        s, c = math.sin(a), math.cos(a)
        r = (abs(s) ** self.p + abs(c) ** self.p) ** (-1 / self.p)
        return V(s * r * (rx + grow), cy - c * r * ((rf if c > 0 else rb) + grow), z)

    def front(self, x, z, grow=0.0, body=None, back=False):
        """The point of its front (or back) at x."""
        lo, hi = 0.0, PI / 2
        for _ in range(24):
            m = (lo + hi) / 2
            if self.out(m, z, grow, body)[0] < abs(x):
                lo = m
            else:
                hi = m
        q = self.out(PI - lo if back else lo, z, grow, body)
        return V(x, q[1], z)

    def drape(self, p):
        """The robe's weights: the torso above the hips, more and more the thighs' (and a little the shins') below."""
        top, low, most, shin = self.dr
        k, l = step(top, low, p[2]) * most, step(-.12, .12, p[0])
        kn = self.J["LeftLeg"][2]
        sh = step(kn + .10, kn - .12, p[2]) * shin
        s = {"Hips": 1 - k, "LeftUpLeg": k * l * (1 - sh), "RightUpLeg": k * (1 - l) * (1 - sh), "LeftLeg": k * l * sh, "RightLeg": k * (1 - l) * sh}
        return mix(self.torso(p), s, step(top + .14, top, p[2]))

    def shell(self, rows, col, w=None, n=16, wall=0.0, jag=None, body=None, inside=DEEP, turn=0.0, deep=.16):
        """A skin round the body, rows (z, grow) from the bottom up. col: a colour, a list (one a band) or (band, column) -> one.
        wall: hollow underneath, that thick; jag: how far each column's hem hangs down."""
        R = lambda z, g, j=False: [self.out((i + turn) * 2 * PI / n, z, g, body) - V(0, 0, jag(i) if j and jag else 0) for i in range(n)]
        rings = [R(z, g, i == 0) for i, (z, g) in enumerate(rows)]
        c = (lambda b, i: col[min(b, len(col) - 1)]) if isinstance(col, (list, tuple)) else col if callable(col) else (lambda b, i: col)
        inn = 0
        if wall:
            z, g = rows[0]
            rings = [R(z + deep, g - wall - .01), R(z, g - wall, True)] + rings
            inn = 2
        N = (len(rings) - 1) * n
        self.loft(rings, lambda f, m, nn: inside if (f // n < inn and wall) or f == N else c(min(f // n, len(rings) - 2) - inn, f % n), w or self.drape)

    def band(self, z, half, grow, col, w=None, n=16, body=None, turn=0.0):
        """A belt, cord or sash round it."""
        self.shell([(z - half, grow - .014), (z - half * .6, grow), (z + half * .6, grow), (z + half, grow - .014)], col, w, n, body=body, turn=turn)

    def wrap(self, a0, a1, rows, col, lining=DEEP, w=None, n=13, thick=.016, jag=None, body=None):
        """An open sheet on it from angle a0 to a1 (numbers, or height -> one): rows (z, grow) from the top down."""
        A = lambda e, z: e(z) if callable(e) else e
        g = [[self.out(A(a0, z) + (A(a1, z) - A(a0, z)) * j / (n - 1), z, gr, body) - V(0, 0, jag(j) if jag and i == len(rows) - 1 else 0) for j in range(n)]
             for i, (z, gr) in enumerate(rows)]
        self.cloth(g, lambda r, c: unit(V(0, 0, g[r][c][2]) - g[r][c]) * thick, col, lining, w or self.drape)

    def strip(self, rows, col, lining=DEEP, w=None, back=False, tip=0.0, thick=.012, body=None):
        """A sash's end or a tabard down it: rows (z, middle x, half-width, grow) from the top."""
        g = []
        for i, (z, x, hw, gr) in enumerate(rows):
            g.append([self.front(x + hw * u, z, gr, body, back) - V(0, 0, tip * (1 - abs(u)) * (i == len(rows) - 1)) for u in (-1, 0, 1)])
        self.cloth(g, lambda r, c: V(0, -thick if back else thick, 0), col, lining, w or self.drape)

    def decal(self, outline, out, col, w="Head"):
        """A flat shape laid on its front: outline (x, z)."""
        n = len(outline)
        cx, cz = (sum(p[i] for p in outline) / n for i in (0, 1))
        pts = [self.front(x, z, out) for x, z in outline] + [self.front(x, z, -.012) for x, z in outline] + [self.front(cx, cz, out + .0015)]
        self.add(pts, [(i, (i + 1) % n, 2 * n) for i in range(n)] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)] + [tuple(range(n, 2 * n))], col, w, rough=0)

    # ------------------------------------------------------------ pieces
    def star(self, c, face, up, r, col=GOLD, w=None, thick=.010):
        """A five-pointed star at c looking along `face`."""
        f = unit(face)
        u = unit(V(*up) - f * float(V(*up) @ f))
        s = np.cross(f, u)
        pts = [c + (u * math.cos(i * PI / 5) + s * math.sin(i * PI / 5)) * r * (.45 if i % 2 else 1) for i in range(10)] + [c + f * thick, c - f * thick]
        self.add(pts, [(i, (i + 1) % 10, 10) for i in range(10)] + [(i, (i + 1) % 10, 11) for i in range(10)], col, w or self.drape, rough=.5)

    def sleeve(self, rows, col, inside=DARK, n=9, jag=0.0, thick=.018, deep=.12):
        """A wide sleeve on both arms: rows (x, y, z, r) of the left one from the shoulder out; open at its end."""
        for side, m in (("Left", V(1, 1, 1)), ("Right", V(-1, 1, 1))):
            P, rings = [V(*r[:3]) for r in rows], []
            for i, r in enumerate(rows):
                d = unit(P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)])
                u = unit(V(0, -1, 0) - d * -d[1])
                q = ring(P[i], u, np.cross(d, u), r[3], r[3], n, .5)
                if i == len(rows) - 1:
                    end = [p + d * (jag if j % 2 else -jag * .5) for j, p in enumerate(q)]
                    c, inn = P[i], [P[i] + (p - P[i]) * (1 - thick / r[3]) for p in end]
                    q = end
                    tail = [inn, [c + (p - c) * .72 - d * deep for p in ring(c, u, np.cross(d, u), r[3], r[3], n, .5)]]
                rings.append(q)
            cols = list(col) if isinstance(col, (list, tuple)) else [col]
            cols = [cols[min(i, len(cols) - 1)] for i in range(len(rings) - 1)] + [inside, inside]
            self.loft([[p * m for p in q] for q in rings + tail], cols, self.arm(side))

    def strand(self, rows, col, w="Head", n=5, both=False, flat=1.0, side=(0, -1, 0)):
        """A lock, horn, branch: a tube down rows (x, y, z, r); both: the other side's too."""
        for m in ((1, -1) if both else (1,)):
            self.tube([(r[0] * m, r[1], r[2], r[3], r[3] * flat) for r in rows], col, w, n, .5, side, rough=1.2)

    def ball(self, c, r, col, w="Head", n=8, m=5, rough=.6):
        """A round thing, half-widths r."""
        c, rows = V(*c), []
        for i in range(m):
            t = PI * (i + .35) / (m - .3)
            rows.append([c + V(math.cos(a) * math.sin(t) * r[0], math.sin(a) * math.sin(t) * r[1], -math.cos(t) * r[2]) for a in ((j + .5 * (i % 2)) * 2 * PI / n for j in range(n))])
        self.loft(rows, col, w, rough=rough)

    def leaf(self, a, b, wide, col, w="Head", face=(0, -1, 0), thick=.010, at=.42):
        """A pointed leaf or feather from a to b, its flat side toward `face`."""
        a, b = V(*a), V(*b)
        d = b - a
        s = unit(np.cross(d, V(*face))) * wide
        f = unit(np.cross(s, d))
        m = a + d * at
        self.add([a, m - s, b, m + s, m + f * thick, m - f * thick], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (0, 1, 5), (1, 2, 5), (2, 3, 5), (3, 0, 5)], col, w, rough=1.2)

    def disc(self, c, X, Y, r, lift, rhos, col, lining, w="Head", n=16, thick=.018):
        """A brim or a lily pad: a sheet round c in the axes X (a = pi/2) and -Y (a = 0). r(a): its radius; lift(rho, a): its height; rhos: its
        rows as parts of r."""
        c, X, Y = V(*c), unit(X), unit(Y)
        Z = np.cross(X, Y)
        g = []
        for t in rhos:
            row = []
            for j in range(n):
                a = 2 * PI * j / n
                q = r(a) * t
                row.append(c + X * math.sin(a) * q - Y * math.cos(a) * q + Z * lift(q, a))
            g.append(row)
        self.cloth(g, lambda i, j: -Z * thick, col, lining, w, wrap=True)

    def shroom(self, c, r, cap, stem=CREAM, w="Head", lean=(0, 0, 1)):
        """A mushroom standing at c."""
        c, d = V(*c), unit(lean)
        s = (0, -1, 0)
        self.tube([tuple(c - d * r * .3) + (r * .34,), tuple(c + d * r * 1.2) + (r * .28,)], stem, w, 5)
        self.tube([tuple(c + d * r * x) + (r * q,) for x, q in ((.95, .75), (1.1, 1.0), (1.45, .82), (1.75, .35))], [stem, cap, cap], w, 7, .5, s)
