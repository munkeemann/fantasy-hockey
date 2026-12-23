"""What the low-poly goblins share beyond lowpoly_people.py (#503): ears cut from an outline, noses in rows, rings, keys and coins,
patches sewn on a tunic, a feather; and the crooked branch both cutpurses play with. Used by make_greenskins_*_lowpoly.py.
"""
from lowpoly_people import *


# ---------------------------------------------------------------- the face
def ears(P, line, skin, inner):
    """A pair of ears along a line of (x, y, z, up, down, dish), the Ranger's head space, root to tip: how far the edge is above and
    below it there, and how deep the shell. Uneven `down` makes a notch."""
    for s in (1, -1):
        rows = []
        for x, y, z, up, down, dish in line:
            p = lambda dy, dz: P.h(x * s, y + dy, z + dz)
            rows.append([p(0, up), p(.002, up * .70), p(dish, 0), p(.002, -down * .70), p(0, -down), p(dish + .010, 0)])
        P.loft(rows, lambda f, m, n: inner if f % 6 in (1, 2) and f < 6 * (len(line) - 1) else skin, "Head", rough=.5)


def nose(P, rows, col, tip=None):
    """Rows (how far out from the face's front, height, half-width), top down; tip: the last band's colour."""
    F = -.146
    R = [[P.h(0, F - o, z), P.h(w * .62, F - o * .62, z), P.h(w, F + .006, z), P.h(-w, F + .006, z), P.h(-w * .62, F - o * .62, z)] for o, z, w in rows]
    P.loft(R, [col] * (len(rows) - 2) + [tip or col], "Head", rough=.4)


def ring_of(P, c, r, thick, col, w, axis=(0, 1, 0), n=8):
    """A ring of wire round c (metres), facing along axis."""
    a = unit(axis)
    u = unit(np.cross(a, V(0, 0, 1)) if abs(a[2]) < .9 else V(1, 0, 0))
    q = ring(c, u, np.cross(a, u), r, r, n, 0)
    P.loft([[p + (a * i + unit(p - V(*c)) * j) * thick for i, j in ((1, 0), (0, 1), (-1, 0), (0, -1))] for p in q + q[:1]], col, w, (False, False))


def earring(P, x, y, z, r, col=GOLD, sides=(1, -1)):
    for s in sides:
        ring_of(P, P.h(x * s, y, z), r * P.hs, .0045 * P.hs, col, "Head", (.35 * s, 1, 0), 7)


# ---------------------------------------------------------------- the outfit
def sit_low(P, top=1.6, bottom=-1.2):
    """For a crouched skater in a skirt: whatever hangs goes with the thighs fully from their upper part on, all layers alike, so
    neither a knee nor an under layer comes through."""
    P.hang = lambda a, b, most=.75: Person.hang(P, top, bottom, most)


def front(rows, level, x):
    """How far ahead of the middle a trunk or skirt of these rows (level, half-width, half-depth) is at x."""
    q = sorted(tuple(r[:3]) for r in rows)
    rx, ry = (float(np.interp(level, [r[0] for r in q], [r[i] for r in q])) for i in (1, 2))
    return ry * math.sqrt(max(.05, 1 - (x / rx) ** 2))


def patch(P, rows, outline, col, w, out=.008, back=False):
    """A flat shape sewn on: outline of (level, x)."""
    s = -1 if back else 1
    at = lambda lv, x, o: P.at(lv, x, (front(rows, lv, x) + o) * s)
    n = len(outline)
    c = [sum(p[i] for p in outline) / n for i in (0, 1)]
    P.add([at(lv, x, out) for lv, x in outline] + [at(lv, x, -.012) for lv, x in outline] + [at(c[0], c[1], out + .002)],
          [(i, (i + 1) % n, 2 * n) for i in range(n)] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)] + [tuple(range(n, 2 * n))], col, w, rough=.4)


def coin(P, c, r, col, w):
    P.gem(c, (.006 * P.k, r * P.k, r * P.k), col, w, 7, (0, 1, 0), (0, 0, 1))


def key(P, c, size, col, w):
    """A key hanging by its ring from c."""
    q = size * P.k
    ring_of(P, V(*c) - V(0, 0, .22 * q), .20 * q, .055 * q, col, w, n=7)
    box = lambda x0, x1, z0, z1: P.loft([[V(*c) + V(x, y, z) * q for x, y in ((x0, -.055), (x1, -.055), (x1, .055), (x0, .055))] for z in (z0, z1)], col, w)
    box(-.05, .05, -1.05, -.42)
    box(.05, .24, -1.03, -.90)
    box(.05, .20, -.82, -.71)


def feather(P, path, cols, w="Head"):
    """A plume along (x, y, z, half-width), the Ranger's head space, bending in the plane it is seen in."""
    q = [P.h(*p[:3]) for p in path]
    rows = []
    for i, p in enumerate(q):
        d = unit(q[min(i + 1, len(q) - 1)] - q[max(i - 1, 0)])
        a = unit(np.cross(d, V(0, 1, 0))) * path[i][3] * P.hs
        rows.append([p - a, p - V(0, .007, 0) * P.hs, p + a, p + V(0, .007, 0) * P.hs])
    P.loft(rows, lambda f, m, n: cols[(f % 4 in (1, 2)) if f < 4 * (len(path) - 1) else 0], w)


def rag_sleeve(P, rows, col, tear=.16, n=10):
    """A short sleeve down the upper arm, rows (t, r), its end torn into points; col: a colour or one a side (by turns)."""
    a, b = (col, col) if isinstance(col, str) else col
    for side in ("Left", "Right"):
        sh, el = P.al[side][:2]
        d, L = unit(el - sh), float(np.linalg.norm(el - sh))
        u = unit(V(0, -1, 0) - d * float(V(0, -1, 0) @ d))
        R = [[p + d * L * (tear * (.6 if j % 2 else -.4)) * (i == len(rows) - 1) for j, p in enumerate(ring(sh + (el - sh) * t, u, np.cross(d, u), r * P.k, r * P.k, n, .5))] for i, (t, r) in enumerate(rows)]
        t, r = rows[-1]
        R.append(ring(sh + (el - sh) * (t - .14), u, np.cross(d, u), r * .70 * P.k, r * .70 * P.k, n, .5))
        P.loft(R, lambda f, m, nn: a if (f % n // 2) % 2 else b, P.arm(side))


# ---------------------------------------------------------------- the cutpurses' stick
def crooked_branch(look):
    """A crooked branch, knobbed at the top, its foot an iron hook whose outer curve lies on the ice."""
    K = Stick(look, like="greenskins_rogue_stick")
    W, W2 = "8a5a34", "6f4527"
    K.shaft([(1.155, .020, .020, -.022), (1.120, .040, .032, -.030), (1.075, .034, .028, -.018), (1.030, .018, .017, -.002), (.90, .0165, .0165, .024), (.78, .017, .017, .038),
             (.68, .0175, .0175, .056), (.60, .019, .018, .081), (.50, .020, .019, .119), (.42, .021, .020, .141), (.355, .026, .022, .155), (.300, .026, .022, .146),
             (.245, .023, .021, .108), (.190, .026, .022, .064), (.130, .026, .022, .040), (.095, .020, .018, .044)], [W2, W, W2, W, W, W2, W, W, W2, W, W2, W, W, W2, W2], 6)
    K.leaf((.160, .335), (.212, .372), .020, W2)                        # stubs of cut twigs
    K.leaf((.055, .175), (-.002, .168), .020, W2)
    path = ((.036, .152, .028), (.046, .097, .031), (.080, .050, .031), (.130, .030, .0295), (.190, .029, .0285), (.245, .048, .027), (.283, .090, .024), (.290, .134, .020), (.270, .168, .015), (.232, .184, .005))
    K.tube([(x, 0, z, r * .80, r) for x, z, r in path], ["77787c", "8f9093", "a3a4a6", "8f9093", "a3a4a6", "b4b5b6", "a3a4a6", "b4b5b6", "c6c6c6"], NONE, 6, 0)
    for z0, z1, r, x0, x1 in ((.945, 1.015, .0195, .017, .000), (.655, .725, .0205, .063, .048)):        # the grips, the team's
        K.shaft([(z0, r, r, x0), (z1, r, r, x1)], TEAM)
    for (x, z), (u, v) in (((.052, .165), (.076, .204)), ((.045, .108), (.040, .148))):                    # cord binds the iron on
        K.tube([(x, 0, z, .031, .035), (u, 0, v, .028, .033)], TEAM if z > .15 else "c9b48a", NONE, 6, 0)
    K.done()
