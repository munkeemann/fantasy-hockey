"""A goalie's pads, catching glove, blocker and stick paddle (#486), modelled in code with body_kit.py's shapes and its
painting in 3D: the Realm's in steel plate over leather, the Greenskins' in thick stitched hide and bone. build_skater.py
calls `make` for a --goalie look with the sizes and places the gear has always had (they match what the sim's goalie
covers, scripts/sim/goalie.gd), and gets one skinned mesh with one painted picture (material `fb_gear`) and the team's
bands as plain faces (material `fb_team`, tinted by the view). Alone it draws the pieces for a look at them:

    blender -b --factory-startup --python tools/skaters/goalie_gear.py -- <preview dir> [--draft] [realm|greenskins]

Each piece stands in a space of its own: metres, x across, z up (a hand's fingers up), -y out of its front (a glove's palm
is +y: the hand is held palm to the shooter). One pad is modelled; the other leg wears its mirror, on the same texels.
"""
import math, os, sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import body_kit as K
from body_kit import V, F32, ell, cap, fbm, mix, noise, smax, smin, step

TRIS = {"pad": 1000, "knee": 560, "glove": 1300, "cuff": 300, "blocker": 620, "paddle": 160}
GRID = {"pad": .0085, "knee": .0065, "glove": .0085, "cuff": .0065, "blocker": .0065, "paddle": .006}


def rbox(P, half, r, c=(0, 0, 0)):
    """A box of half-widths `half` (its rounding r counted in) about c."""
    q = np.abs(P - V(*c)) - (V(*half) - r)
    return np.sqrt((np.maximum(q, 0) ** 2).sum(1)) + np.minimum(q.max(1), 0) - r


def dots(P, spots, r):
    """Rivets and knots: balls of radius r (or each spot's own, its fourth number)."""
    d = np.full(len(P), 1.0, dtype=F32)
    for s in spots:
        d = np.minimum(d, np.sqrt(((P - V(*s[:3])) ** 2).sum(1)) - (s[3] if len(s) > 3 else r))
    return d


def bone_bar(P, a, b, r):
    """A long bone from a to b: a shaft and two knuckles at each end."""
    a, b = V(*a), V(*b)
    u = K.unit(b - a)
    side = K.unit(np.cross(u, V(0, 1, 0)))
    d = cap(P, a, b, r)
    for e in (a, b):
        for s in (-1, 1):
            d = smin(d, np.sqrt(((P - e - side * s * r * .75) ** 2).sum(1)) - r * 1.12, r * .6)
    return d


def taper(P, X, Z, foot=.90):
    """The points widened toward the foot, so that a shape made in them is narrower there (a pad's shin)."""
    Q = P.copy()
    Q[:, 0] = P[:, 0] / (foot + (1 - foot) * step(-Z, Z * .5, P[:, 2]))
    return Q


# ---------------------------------------------------------------- paint
def steel(c, dark=1.0):
    col = np.tile(V(.53, .56, .62) * dark, (c.n, 1))
    col = col * (1 + .14 * fbm(c.P, (9, 9, 30), 3, 11))[:, None]
    col = mix(col, V(.70, .73, .78), .5 * step(.55, .95, -c.D[:, 1]) * step(-.3, .5, fbm(c.P, 7, 2, 17)))
    return mix(col, V(.34, .30, .27), .45 * step(.15, .65, fbm(c.P, 11, 3, 4)) + .35 * step(.1, .6, c.cave))


def leather(c, tone=(.40, .235, .12)):
    col = np.tile(V(*tone), (c.n, 1)) * (1 + .20 * fbm(c.P, 12, 3, 21))[:, None]
    return mix(col, V(.58, .39, .22), .35 * step(.2, .7, fbm(c.P, 20, 2, 8)))


def hide(c):
    col = np.tile(V(.43, .36, .27), (c.n, 1)) * (1 + .16 * fbm(c.P, (26, 26, 9), 3, 31))[:, None]
    return mix(col, V(.27, .21, .155), .75 * step(.02, .38, fbm(c.P, 6.5, 2, 14)))


def ivory(c):
    col = np.tile(V(.88, .81, .64), (c.n, 1)) * (1 + .08 * fbm(c.P, 18, 3, 41))[:, None]
    return mix(col, V(.52, .41, .26), .55 * step(.12, .6, fbm(c.P, (16, 16, 16), 3, 6)) + .4 * step(.05, .5, c.cave))


def thong(n):
    return np.tile(V(.80, .70, .50), (n, 1))


# ---------------------------------------------------------------- the pieces: each -> (its shape, its paint, its team bands)
class Piece:
    """fn: its whole shape; paint(c); bands: [(name, fn, box)] in the team's colour; size: full widths (x, y, z)."""
    def __init__(self, name, size, fn, paint, bands=(), box=None):
        self.name, self.size, self.fn, self.paint, self.bands = name, size, fn, paint, bands
        h = V(*size) * .5 + .035
        self.box = box or (-h, h)


def ring(fn, zc, hh, out, box, rough=0.0):
    """A band `out` proud all the way round the shape fn, 2 * hh tall about zc (rough: a torn edge)."""
    def band(P):
        e = rough * (noise(P, (26, 26, 1), 3) + .6 * noise(P, (60, 60, 1), 5)) if rough else 0.0
        return smax(fn(P) - out, np.abs(P[:, 2] - zc) - hh + e, .004)
    lo, hi = V(*box[0]) - .012, V(*box[1]) + .012
    lo[2], hi[2] = zc - hh - .03, zc + hh + .03
    return band, (lo, hi)


def realm_pad(size, zs, hh):
    """A slab of leather with a thick roll down each side, and between the rolls four steel lames, each lapping over the one
    below, a ridge down the middle of all of them."""
    X, Y, Z = V(*size) * .5
    n = len(zs) + 1
    edges = [-Z + .02] + list(zs) + [Z - .02]       # a lame ends under every band
    roll = .034

    def soft(P):
        P = taper(P, X, Z)
        d = rbox(P, (X, Y * .74, Z), .045, (0, Y * .26, 0))
        for s in (-1, 1):
            d = smin(d, cap(P, (s * (X - roll), -Y + roll + .012, -Z + roll + .01), (s * (X - roll), -Y + roll + .012, Z - roll - .01), roll), .012)
        return d

    def plate(P):
        P = taper(P, X, Z)
        d = np.full(len(P), 1.0, dtype=F32)
        ax = np.abs(P[:, 0]) / X
        for i in range(n):
            lo, hi = edges[i] - .012, edges[i + 1] + .010
            t = np.clip((P[:, 2] - lo) / (hi - lo), 0, 1)
            front = -Y - .004 + .026 * t + .030 * ax ** 2 + .014 * np.minimum(ax, .40) / .40     # (its foot stands out)
            q = np.stack([np.abs(P[:, 0]) - (X - .040), np.abs(P[:, 1] - front - .010) - .010, np.abs(P[:, 2] - (lo + hi) * .5) - (hi - lo) * .5], 1)
            d = np.minimum(d, np.sqrt((np.maximum(q + .004, 0) ** 2).sum(1)) + np.minimum((q + .004).max(1), 0) - .004)
        return d
    studs = [(s * (X - .066) * .95, -Y + .022, z + o) for s in (-1, 1) for z in zs for o in (-hh - .020, hh + .022)]

    def fn(P):
        return np.minimum(np.minimum(soft(P), plate(P)), dots(P, studs, .010))

    def paint(c):
        a, b, k = soft(c.P), plate(c.P), dots(c.P, studs, .010)
        col = np.where((np.minimum(b, k) < a)[:, None], steel(c), leather(c))
        seam = (a <= b) & (np.abs(np.abs(c.P[:, 0]) - (X - .004)) < .006) & (np.sin(c.P[:, 2] * 260) > -.2) & (c.P[:, 1] > -Y * .4)
        return mix(np.where((k < np.minimum(a, b))[:, None], V(.80, .66, .36), col), V(.74, .60, .40), .8 * seam)
    bx = (V(-X, -Y - .01, -Z), V(X, Y, Z))
    return Piece("pad", size, fn, paint, [ring(fn, z, hh, .006, bx) for z in zs])


def realm_knee(size):
    """The cop over the knee: a domed plate with a ridge, on leather that shows round it."""
    X, Y, Z = V(*size) * .5

    def soft(P):
        return rbox(P, (X, Y * .7, Z), .045, (0, Y * .3, 0))

    def plate(P):
        d = ell(P, (0, Y * .15, 0), (X * .96, Y * 1.12, Z * .94))
        d = smax(d, P[:, 1] - Y * .1, .01)
        d = np.minimum(d, smax(d - .008, np.abs(np.sqrt((P[:, 0] / X) ** 2 + (P[:, 2] / Z) ** 2) - .78) * Z - .009, .006))    # a rolled rim
        return smin(d, cap(P, (0, -Y * .93, -Z * .62), (0, -Y * .93, Z * .62), .009), .02)
    studs = [(math.cos(a) * X * .90, -Y * .12, math.sin(a) * Z * .88) for a in (.6, math.pi - .6, -.6, math.pi + .6)]

    def fn(P):
        return np.minimum(np.minimum(soft(P), plate(P)), dots(P, studs, .010))

    def paint(c):
        a, b, k = soft(c.P), plate(c.P), dots(c.P, studs, .010)
        col = np.where((b < a)[:, None], steel(c), leather(c))
        return np.where((k < np.minimum(a, b))[:, None], V(.80, .66, .36), col)
    return Piece("knee", size, fn, paint)


def _trap(size):
    """The catching glove without its dress: a round mitt, its palm scooped to a pocket, thumb and fingers with a web
    between their tips. -> (the mitt's shape, the web's)."""
    X, Y, Z = V(*size) * .5

    def mitt(P):
        d = ell(P, (0, -Y * .05, -Z * .06), (X * .96, Y * .95, Z * .94))
        rim = np.sqrt((P[:, 0] / (X * .80)) ** 2 + ((P[:, 2] + Z * .06) / (Z * .78)) ** 2)
        ang = np.arctan2(P[:, 0], P[:, 2] + Z * .06)
        fat = .040 + .010 * np.cos(ang * 9) * step(.35, .1, ang)          # the padded rim, over the fingers a roll for each
        d = smin(d, np.sqrt(((rim - 1) * X * .80) ** 2 + (P[:, 1] - Y * .40) ** 2) - fat, .030)
        d = smax(d, -ell(P, (X * .05, Y * 1.16, Z * .06), (X * .62, Y * 1.0, Z * .62)), .022)          # the pocket
        gap = ell(P, (X * .36, Y * .2, Z * .74), (X * .32, Y * 3, Z * .56), K.turn(0, .45, 0))         # thumb | web | fingers
        return smax(d, -gap, .02)

    def web(P):
        q = P - V(X * .35, Y * .10, Z * .56)
        q = q @ K.turn(0, .45, 0)
        d = rbox(q, (X * .36, .012, Z * .43), .010)
        u, w = q[:, 0] + q[:, 2], q[:, 0] - q[:, 2]
        cord = np.minimum(np.abs((u / .075 + .5) % 1 - .5), np.abs((w / .075 + .5) % 1 - .5)) * .075 * .7
        return np.maximum(d, np.sqrt(cord ** 2 + q[:, 1] ** 2) - .0135)
    return mitt, web


def stitched(c, X, Z):
    """Where the stitches lie that run round a glove's rim."""
    rim = np.sqrt((c.P[:, 0] / (X * .92)) ** 2 + ((c.P[:, 2] + Z * .06) / (Z * .90)) ** 2)
    ang = np.arctan2(c.P[:, 2] + Z * .06, c.P[:, 0])
    return (np.abs(rim - 1) < .06) & (np.abs((ang * 5.4) % 1 - .5) < .14) & (np.abs(c.D[:, 1]) > .2)


def cuff(size, hh, realm):
    """What closes the glove round the forearm (its z: up to the hand): a flared tube, the team's band about it."""
    X, Y, Z = V(*size) * .5

    def fn(P):
        k = 1 - .12 * step(-Z, Z, P[:, 2])
        rr = np.sqrt((P[:, 0] / (X * k)) ** 2 + (P[:, 1] / (Y * k)) ** 2)
        d = np.abs((rr - 1) * min(X, Y) + .009) - .009
        if not realm:
            d = d - .004 * noise(P, 20, 3)
        d = smax(d, np.abs(P[:, 2]) - Z, .010)
        if realm:
            d = smin(d, np.sqrt(((rr - 1) * min(X, Y)) ** 2 + (np.abs(P[:, 2]) - Z + .010) ** 2) - .009, .006)      # rolled edges
        return d
    return Piece("cuff", size, fn, steel if realm else hide, [ring(fn, 0.0, hh, .006, (V(-X, -Y, 0), V(X, Y, 0)), 0 if realm else .008)])


def realm_glove(size):
    """Leather, laced; four steel lames down its back."""
    X, Y, Z = V(*size) * .5
    mitt, web = _trap(size)

    def plate(P):
        d = np.full(len(P), 1.0, dtype=F32)
        for i in range(4):
            z0 = -Z * .62 + i * Z * .33
            q = mitt(P)
            t = np.clip((P[:, 2] - z0) / (Z * .36), 0, 1)
            d = np.minimum(d, smax(smax(q - .006 - .012 * t, np.abs(P[:, 2] - z0 - Z * .18) - Z * .18, .006),
                                   np.maximum(np.abs(P[:, 0] + X * .06) - X * (.66 - .06 * i), P[:, 1] + Y * .30), .008))
        return d

    def fn(P):
        return np.minimum(np.minimum(mitt(P), web(P)), plate(P))

    def paint(c):
        a_, w, p = mitt(c.P), web(c.P), plate(c.P)
        col = leather(c)
        inside = step(Y * .1, Y * .5, c.P[:, 1])
        col = mix(col, leather(c, (.56, .37, .20)), inside)
        col = mix(col, V(.80, .66, .44), stitched(c, X, Z))
        col = np.where((w < a_)[:, None], leather(c, (.25, .145, .08)), col)
        return np.where((p < np.minimum(a_, w))[:, None], steel(c), col)
    return Piece("glove", size, fn, paint, (), (V(-X - .05, -Y - .05, -Z - .05), V(X + .05, Y + .05, Z + .05)))


def realm_blocker(size, hh):
    """A small shield of steel, bowed and creased down its middle, its edge rolled over leather; a second plate inside (the
    shooter sees that side: he carries the board on the back of his hand)."""
    X, Y, Z = V(*size) * .5

    def bow(P):
        Q = P.copy()
        Q[:, 1] = P[:, 1] - .046 * np.abs(P[:, 0] / X) ** 1.4 - .010 * (P[:, 2] / Z) ** 2 + .020      # (creased down its middle)
        return Q

    def back(P):
        return rbox(bow(P), (X * .97, .012, Z * .97), .011, (0, .012, 0))

    def plate(P):
        Q = bow(P)
        d = rbox(Q, (X, .009, Z), .008, (0, -.006, 0))
        # (its roll: the outline of a rounded square)
        q = np.abs(Q[:, [0, 2]]) - (V(X, Z) - .05)
        o = np.sqrt((np.maximum(q, 0) ** 2).sum(1)) + np.minimum(q.max(1), 0) - .05
        d = np.maximum(d, o)
        d = smin(d, np.sqrt((o + .010) ** 2 + (Q[:, 1] + .010) ** 2) - .012, .008)
        return np.minimum(d, rbox(Q, (X - .045, .006, Z - .045), .005, (0, .025, 0)))
    studs = [(s * (X - .040), -.016, z) for s in (-1, 1) for z in (-Z + .05, -Z * .42, Z * .42, Z - .05)] + \
            [(s * (X - .070), .032, z) for s in (-1, 1) for z in (-Z + .075, -Z * .42, Z * .42, Z - .075)]

    def fn(P):
        return np.minimum(np.minimum(back(P), plate(P)), dots(bow(P), studs, .010))

    def paint(c):
        a, b, k = back(c.P), plate(c.P), dots(bow(c.P), studs, .010)
        col = np.where((b < a)[:, None], steel(c), leather(c))
        return np.where((k < np.minimum(a, b))[:, None], V(.80, .66, .36), col)
    bx = (V(-X, -.06, -Z), V(X, .06, Z))
    return Piece("blocker", size, fn, paint, [ring(lambda P: np.minimum(back(P), plate(P)), 0.0, hh, .006, bx)],
                 (V(-X - .03, -.07, -Z - .03), V(X + .03, .08, Z + .03)))


def realm_paddle(size):
    X, Y, Z = V(*size) * .5
    fn = lambda P: np.minimum(rbox(P, (X, Y, Z), .006),
                              np.minimum(rbox(P, (X + .004, Y + .004, .018), .004, (0, 0, Z - .03)), rbox(P, (X + .004, Y + .004, .018), .004, (0, 0, -Z + .03))))

    def paint(c):
        w = c.P[:, 2] + c.P[:, 1] * .5
        col = leather(c) * (1 - .35 * step(.35, .5, np.abs((w / .034) % 1 - .5)))[:, None]
        return np.where((np.abs(np.abs(c.P[:, 2]) - Z + .03) < .019)[:, None], steel(c), col)
    return Piece("paddle", size, fn, paint)


def green_pad(size, zs, hh):
    """A thick lumpy slab of hide, its two halves sewn down the front edges with thongs, ribs lashed across it."""
    X, Y, Z = V(*size) * .5
    edges = [-Z + .02] + list(zs) + [Z - .02]
    mids = [(edges[i] + edges[i + 1]) * .5 for i in range(len(edges) - 1)]

    def soft(P):
        lump = .010 * noise(P, 7, 2) + .005 * noise(P, 18, 4)
        rag = .018 * noise(P, (22, 9, 1), 9)
        d = rbox(taper(P, X, Z), (X, Y * .88, Z), .055, (0, Y * .12, 0)) - lump
        return smax(d, np.abs(P[:, 2]) - Z + .008 + rag, .012)

    def ribs(P):
        P = taper(P, X, Z)
        d = np.full(len(P), 1.0, dtype=F32)
        for i, z in enumerate(mids):
            pts = [(-X * .84, -Y * .80, z + .010), (-X * .45, -Y * 1.02, z - .006), (0, -Y * 1.08, z - .012), (X * .45, -Y * 1.02, z - .006), (X * .84, -Y * .80, z + .010)]
            r = .021
            for a, b in zip(pts, pts[1:]):
                d = smin(d, cap(P, a, b, r), .012)
            for s in (-1, 1):
                for o in (-.014, .016):
                    d = smin(d, np.sqrt(((P - V(s * X * .87, -Y * .78, z + .010 + o)) ** 2).sum(1)) - .021, .012)
        return d

    def fn(P):
        return np.minimum(soft(P), ribs(P))

    def sewn(P):          # crossed thongs round each rib's middle, and stitches down both sides and up the front's edges
        k = np.zeros(len(P), dtype=bool)
        for z in mids:
            q = P[:, 2] - z + .010
            for s in (-1, 1):
                k |= (np.abs(P[:, 0] - s * q * .8) < .0085) & (np.abs(q) < .042) & (P[:, 1] < 0)
        side = (np.abs(((P[:, 2] + P[:, 1] * .45) / .046) % 1 - .5) < .13) & (np.abs(P[:, 1] - Y * .1) < Y * .40) & (np.abs(P[:, 0]) > X * .72)
        return k | side

    def paint(c):
        col = np.where((ribs(c.P) < soft(c.P))[:, None], ivory(c), hide(c))
        return np.where(sewn(c.P)[:, None], thong(c.n), col)
    bx = (V(-X, -Y - .01, -Z), V(X, Y, Z))
    return Piece("pad", size, fn, paint, [ring(soft, z, hh, .010, bx, .010) for z in zs])


def green_knee(size):
    """A cracked plate of bone (some big beast's brow) tied on over the knee, a tusk either side."""
    X, Y, Z = V(*size) * .5

    def soft(P):
        return rbox(P, (X * .96, Y * .75, Z), .05, (0, Y * .25, 0)) - .010 * noise(P, 9, 6)

    def plate(P):
        d = ell(P, (0, Y * .1, Z * .06), (X * .74, Y * 1.12, Z * .80))
        d = smax(d, P[:, 1] - Y * .1, .01)
        d = smin(d, cap(P, (-X * .5, -Y * .72, Z * .38), (X * .5, -Y * .72, Z * .38), .020), .03)          # the brow
        crack = np.abs(P[:, 0] - .02 - .30 * (P[:, 2] - .02) - .016 * np.sin(P[:, 2] * 95)) - .0035
        d = smax(d, -smax(crack, .0 - P[:, 2], .004), .004)
        for s in (-1, 1):
            d = np.minimum(d, K.tube(P, K.curve([(s * X * .60, -Y * .55, -Z * .30, .028), (s * X * .82, -Y * .95, -Z * .12, .023), (s * X * .88, -Y * 1.12, Z * .34, .011)], 5)))
        return d

    def fn(P):
        return np.minimum(soft(P), plate(P))

    def paint(c):
        return np.where((plate(c.P) < soft(c.P))[:, None], ivory(c), hide(c))
    return Piece("knee", size, fn, paint, (), (V(-X - .035, -Y - .045, -Z - .03), V(X + .035, Y + .04, Z + .03)))


def green_glove(size):
    """Hide, its web knotted sinew; finger bones laid down its back."""
    X, Y, Z = V(*size) * .5
    mitt, web = _trap(size)

    def soft(P):
        return mitt(P) - .007 * noise(P, 9, 2)

    def bones(P):
        d = np.full(len(P), 1.0, dtype=F32)
        for i, x in enumerate((-.52, -.20, .12)):
            top = (.50, .58, .46)[i]
            y = lambda f: -Y * (.98 * math.sqrt(max(.05, 1 - x * x - f * f)) + .03)
            for f0, f1 in ((-.50, -.02), (.06, top)):
                d = np.minimum(d, bone_bar(P, (X * x, y(f0), Z * f0), (X * x * 1.04, y(f1), Z * f1), .019))
        return d

    def fn(P):
        return np.minimum(np.minimum(soft(P), web(P)), bones(P))

    def paint(c):
        s, w, p = soft(c.P), web(c.P), bones(c.P)
        col = mix(hide(c), hide(c) * V(1.35, 1.25, 1.12), step(Y * .1, Y * .5, c.P[:, 1]))
        col = mix(col, thong(c.n), stitched(c, X, Z))
        col = np.where((w < s)[:, None], thong(c.n) * .82, col)
        return np.where((p < np.minimum(s, w))[:, None], ivory(c), col)
    return Piece("glove", size, fn, paint, (), (V(-X - .05, -Y - .05, -Z - .05), V(X + .05, Y + .05, Z + .05)))


def green_blocker(size, hh):
    """A hide laced tight in a frame of four long bones."""
    X, Y, Z = V(*size) * .5
    f = .022
    x, z = X - f, Z - f

    def soft(P):
        sag = .006 * noise(P, 10, 5)
        Q = P.copy()
        Q[:, 1] = P[:, 1] - .012 * np.cos(np.clip(P[:, 0] / X, -1, 1) * 1.5) * np.cos(np.clip(P[:, 2] / Z, -1, 1) * 1.5)
        return rbox(Q, (x - .012, .013, z - .012), .012) - sag

    def bones(P):
        d = np.minimum(bone_bar(P, (-x, -.006, -z * .93), (-x, -.006, z * .93), f), bone_bar(P, (x, -.006, -z * .93), (x, -.006, z * .93), f))
        return np.minimum(d, np.minimum(bone_bar(P, (-x * .86, -.014, z), (x * .86, -.014, z), f), bone_bar(P, (-x * .86, -.014, -z), (x * .86, -.014, -z), f)))

    def laces(P):
        d = np.full(len(P), 1.0, dtype=F32)
        for s in (-1, 1):
            for q in (-.66, -.40, .40, .66):
                d = np.minimum(d, cap(P, (s * (x - .045), -.014, q * z), (s * (x + .002), -.030, q * z + .012), .0075))
            for q in (-.45, 0, .45):
                d = np.minimum(d, cap(P, (q * x, -.014, s * (z - .045)), (q * x + .012, -.038, s * (z + .002)), .0075))
        return d

    def fn(P):
        return np.minimum(np.minimum(soft(P), bones(P)), laces(P))

    def paint(c):
        a, b, k = soft(c.P), bones(c.P), laces(c.P)
        col = np.where((b < a)[:, None], ivory(c), hide(c))
        return np.where((k < np.minimum(a, b) + .001)[:, None], thong(c.n), col)
    bx = (V(-X, -.06, -Z), V(X, .06, Z))
    return Piece("blocker", size, fn, paint, [ring(lambda P: np.minimum(soft(P), bones(P)), 0.0, hh, .008, bx, .009)],
                 (V(-X - .03, -.08, -Z - .03), V(X + .03, .07, Z + .03)))


def green_paddle(size):
    X, Y, Z = V(*size) * .5
    fn = lambda P: rbox(P, (X, Y, Z), .008) - .002 * noise(P, 30, 2)

    def paint(c):
        w = c.P[:, 2] - c.P[:, 1] * .7
        k = np.abs((w / .075) % 1 - .5) < .09
        return mix(hide(c), thong(c.n), k)
    return Piece("paddle", size, fn, paint)


def pieces(style, d):
    """The five pieces at the sizes `d` gives (build_skater.py; NOMINAL below for a look at them alone)."""
    realm = style == "realm"
    return [(realm_pad if realm else green_pad)(d["pad"], d["bands"], d["band_h"]), (realm_knee if realm else green_knee)(d["knee"]),
            (realm_glove if realm else green_glove)(d["glove"]), cuff(d["cuff"], d["band_h"], realm),
            (realm_blocker if realm else green_blocker)(d["blocker"], d["band_h"]), (realm_paddle if realm else green_paddle)(d["paddle"])]


# ---------------------------------------------------------------- meshing
def model(style, d, draft=False):
    """-> (one object of the five pieces, painted; which piece each vertex is of; each piece's shift in it, {piece: [(points,
    faces)] of its bands})."""
    ps = pieces(style, d)
    parts, shift, bands, x = [], {}, {}, 0.0
    for p in ps:          # side by side, far enough apart not to shade each other
        x += -p.box[0][0] + .20
        o = V(x, 0, 0)
        x += p.box[1][0] + .20
        shift[p.name] = o
        at = lambda f, o=o: (lambda P: f(P - o))
        pt = lambda c, p=p, o=o: (setattr(c, "P", c.P - o), p.paint(c))[1]
        parts.append(K.Part(p.name, at(p.fn), (V(*p.box[0]) + o, V(*p.box[1]) + o), GRID[p.name], TRIS[p.name], pt, None,
                            dense=.8 if p.name == "paddle" else 1.0))
        bands[p.name] = []
        for fn, box in p.bands:
            b = K.mesh_part(K.Part("band", fn, box, .007, 190 if p.name == "pad" else 130, None, None), draft)
            bands[p.name].append(([v.co.copy() for v in b.data.vertices], [tuple(f.vertices) for f in b.data.polygons]))
            bpy.data.objects.remove(b, do_unlink=True)
    obs = []
    for p in parts:
        ob = K.mesh_part(p, draft)
        K.unwrap(ob, p)
        obs.append(ob)
    ids = np.concatenate([np.full(len(o.data.polygons), i) for i, o in enumerate(obs)])
    of = [p.name for p, o in zip(parts, obs) for _ in o.data.vertices]
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.join()
    ob = obs[0]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method="FRACTION", margin=.003)
    bpy.ops.object.mode_set(mode="OBJECT")
    img = K.Body("gear", None, parts).paint(ob, ids, 1024 if draft else 2048)
    img.name = "fb_gear"
    m = bpy.data.materials.new("fb_gear")
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    t = m.node_tree.nodes.new("ShaderNodeTexImage")
    t.image = img
    m.node_tree.links.new(t.outputs[0], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = .7
    ob.data.materials.clear()
    ob.data.materials.append(m)
    return ob, of, shift, bands


TO_LOCAL = Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, -1, 0, 0), (0, 0, 0, 1)))       # a piece's space -> build_skater.py's frame()
MIRROR = Matrix.Scale(-1, 4, (1, 0, 0))


def make(style, d, places, draft=False):
    """The gear on a body. places: {piece: [(bone, the frame() matrix of its middle, mirrored?)]}.
    -> (the mesh object in world space with a vertex group a bone, [(points, faces, bone)] of the team bands)."""
    src, of, shift, bands = model(style, d, draft)
    me = src.data
    uv = me.uv_layers.active.data
    co, faces, uvs, bone_of, team = [], [], [], [], []
    for name, where in places.items():
        mine = [i for i, n in enumerate(of) if n == name]
        polys = [p for p in me.polygons if of[p.vertices[0]] == name]
        for bone, M, flip in where:
            T = M @ TO_LOCAL @ (MIRROR if flip else Matrix())
            new = {}
            for i in mine:
                new[i] = len(co)
                co.append(T @ (me.vertices[i].co - Vector(shift[name].tolist())))
                bone_of.append(bone)
            for p in polys:
                li = list(p.loop_indices)[::-1 if flip else 1]
                faces.append([new[me.loops[l].vertex_index] for l in li])
                uvs.extend(uv[l].uv.copy() for l in li)
            for pts, fs in bands[name]:
                team.append(([T @ p for p in pts], [f[::-1] if flip else f for f in fs], bone))
    out = bpy.data.meshes.new("GoalieGear")
    out.from_pydata(co, [], faces)
    out.uv_layers.new(name="UVMap").data.foreach_set("uv", [c for u in uvs for c in u])
    out.polygons.foreach_set("use_smooth", [True] * len(out.polygons))
    out.materials.append(me.materials[0])
    ob = bpy.data.objects.new("GoalieGear", out)
    bpy.context.scene.collection.objects.link(ob)
    for b in dict.fromkeys(bone_of):
        ob.vertex_groups.new(name=b).add([i for i, n in enumerate(bone_of) if n == b], 1.0, "REPLACE")
    bpy.data.objects.remove(src, do_unlink=True)
    print("GEAR %s: %d triangles painted, %d in the team's bands" % (style, len(faces), sum(len(t[1]) for t in team)))
    return ob, team


NOMINAL = {"pad": (.342, .194, .66), "bands": (-.15, 0.0, .15), "band_h": .034, "knee": (.3075, .137, .25), "glove": (.59, .16, .68),
           "cuff": (.17, .17, .12), "blocker": (.433, .040, .615), "paddle": (.03, .097, .36)}

if __name__ == "__main__":
    a = K.args()
    draft = "--draft" in a
    a = [x for x in a if x != "--draft"]
    os.makedirs(a[0], exist_ok=True)
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    y = 0.0
    for style, tint in (("realm", (.2, .55, 1.0)), ("greenskins", (1.0, .45, .1))):
        if len(a) > 1 and style not in a[1:]:
            continue
        x, places = 0.0, {}
        for n in ("pad", "knee", "glove", "cuff", "blocker", "paddle"):
            x += .62 if n not in ("paddle", "cuff") else .42
            f = Matrix(((1, 0, 0, x), (0, 0, -1, 0), (0, 1, 0, y), (0, 0, 0, 1)))
            places[n] = [("b", f, False)]
            back = Matrix(((-1, 0, 0, x), (0, 0, 1, 0), (0, 1, 0, y - .80), (0, 0, 0, 1)))
            places[n].append(("b", back, False))
        ob, team = make(style, NOMINAL, places, draft)
        m = bpy.data.materials.new("team")
        m.use_nodes = True
        next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (*(c ** 2.2 for c in tint), 1)
        for pts, fs, _ in team:
            t = bpy.data.meshes.new("t")
            t.from_pydata(pts, [], fs)
            t.polygons.foreach_set("use_smooth", [True] * len(t.polygons))
            t.materials.append(m)
            bpy.context.scene.collection.objects.link(bpy.data.objects.new("t", t))
        y -= 1.65
    sc = bpy.context.scene
    for e in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
        try:
            sc.render.engine = e
            break
        except TypeError:
            pass
    for n, d, k in (("sun", (.45, .6, -.75), 3.0), ("fill", (-.7, .5, -.3), .9)):
        l = bpy.data.objects.new(n, bpy.data.lights.new(n, "SUN"))
        l.data.energy = k
        l.rotation_euler = Vector(d).to_track_quat("-Z", "Y").to_euler()
        sc.collection.objects.link(l)
    sc.world = bpy.data.worlds.new("w")
    sc.world.use_nodes = True
    bg = next(n for n in sc.world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (.60, .63, .68, 1)
    bg.inputs[1].default_value = .75
    sc.view_settings.view_transform = "Standard"
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    cam.data.type = "ORTHO"
    sc.collection.objects.link(cam)
    sc.camera = cam
    mid = (y + 1.65 - .80) * .5
    for n, d in (("front", (0, -1, .08)), ("three", (.7, -1, .3))):
        v = Vector(d).normalized()
        cam.location = v * 8 + Vector((1.85, 0, mid))
        cam.rotation_euler = (-v).to_track_quat("-Z", "Y").to_euler()
        cam.data.ortho_scale = 3.5
        sc.render.resolution_x, sc.render.resolution_y = 1500, int(1500 * (abs(y) + .1) / 3.5)
        sc.render.filepath = os.path.join(a[0], "gear_%s.png" % n)
        bpy.ops.render.render(write_still=True)
