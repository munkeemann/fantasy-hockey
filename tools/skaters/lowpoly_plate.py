"""What the low-poly knights share besides lowpoly_people.py (#503): plate for legs and hips, a tabard with an edge, an open
helmet's shell, a solid bent horn. Every function takes the Person first; sizes as there (the Ranger's metres, levels, head space).

    from lowpoly_plate import *            # (brings lowpoly_people with it)
"""
from lowpoly_people import *


def greaves(P, col, trim=None, r=.080, knee=.086, kcol=None):
    """Shin plates, a knee cop over each, a trimmed edge below the knee and at the ankle."""
    for side in ("Left", "Right"):
        kn, an = P.J[side + "Leg"], P.J[side + "Foot"]
        w = P.leg(side)
        P.tube(P.limb(kn, an, [(.06, r * .95), (.30, r * 1.04), (.70, r * .88), (.96, r * .86)]), col, w, 7)
        if trim:
            for t, q in ((.10, 1.05), (.92, .92)):
                P.tube(P.limb(kn, an, [(t - .035, r * q), (t + .035, r * q)]), trim, w, 7)
    P.knees(kcol or col, r=knee)


def tassets(P, rows, col, trim=None, a0=-58, a1=52, cols=5, most=.8, lining=IRON):
    """Hip plates, one a side: rows (level, half-width, half-depth) from the top down, from a0 (toward the front) to a1 degrees."""
    for s in (1, -1):
        g = []
        for lv, rx, ry in rows:
            r = []
            for j in range(cols):
                t = math.radians(a0 + (a1 - a0) * j / (cols - 1))
                r.append(V(rx * math.cos(t) * s * P.k, P.y(lv) + ry * math.sin(t) * P.k, P.z(lv)))
            g.append(r)
        n = len(rows)
        inn = lambda r, c: unit(V(0, P.y(1), g[r][c][2]) - g[r][c]) * .014 * P.k
        P.cloth(g, inn, (lambda r, c: trim if r == n - 2 and trim else (col[r % len(col)] if isinstance(col, (list, tuple)) else col)), lining, P.hang(1.4, rows[-1][0], most))


def tabard(P, rows, col=CLOTH, edge=GOLD, lining=DEEP, front=True, rim=.012, tip=.05, most=.75):
    """A flap with an edge all round: a wider one in the edge's colour just behind it."""
    P.flap([(l, hw + rim, o - .004) for l, hw, o in rows], edge, lining, front, most, .010, tip + rim * 1.5 if tip else 0)
    P.flap([(l, hw, o + .004) for l, hw, o in rows], col, lining, front, most, .010, tip)


def sun(P, c, r, w, col=GOLD, rays=8):
    """A gold sun facing ahead round c (a point)."""
    c, r = V(*c), r * P.k
    P.gem(c, (r * .52, r * .26, r * .52), col, w, 8)
    for i in range(rays):
        a = 2 * math.pi * (i + .5) / rays
        d, q = V(math.cos(a), 0, math.sin(a)), V(-math.sin(a), 0, math.cos(a)) * r * .17
        b = c + d * r * .58
        P.add([b - q, b + q, b + V(0, -r * .14, 0), b + V(0, r * .10, 0), c + d * r], [(0, 2, 4), (2, 1, 4), (1, 3, 4), (3, 0, 4), (0, 3, 1, 2)], col, w)


def shell(P, rows, gap, col, lining=IRON, n=10, cy=-.03, thick=.010):
    """An open helmet's or a coif's side: rows (z, half-width, half-depth[, gap]) with `gap` degrees each side of the nose open."""
    g = []
    for q in rows:
        a = q[3] if len(q) > 3 else gap
        g.append([P.h(q[1] * math.sin(t), cy - q[2] * math.cos(t), q[0]) for t in (math.radians(a + (360 - 2 * a) * j / (n - 1)) for j in range(n))])
    P.cloth(g, lambda r, c: unit(P.h(0, cy, rows[r][0]) - g[r][c]) * thick * P.hs, col, lining, "Head")
    return g


def bar(P, pts, r, col, w="Head", n=4, r2=None):
    """A strip along points of the head space."""
    P.tube([tuple(P.h(*p)) + (r * P.hs, (r2 or r) * P.hs) for p in pts], col, w, n)


def horn(P, pts, col, w="Head", n=6, tip=None):
    """A horn along rows (x, y, z, r) of the head space, root to point; tip: the last piece's colour."""
    m = len(pts) - 1
    P.tube([tuple(P.h(*p[:3])) + (p[3] * P.hs,) for p in pts], [tip if tip and i == m - 1 else (col if isinstance(col, str) else col[i % len(col)]) for i in range(m)], w, n, .5)


def elbows(P, col, r=.066):
    for side in ("Left", "Right"):
        el = P.al[side][1]
        P.gem(el + V(0, .006, 0) * P.k, (r * P.k, r * 1.02 * P.k, r * 1.02 * P.k), col, P.arm(side), 6, P.al[side][4])
