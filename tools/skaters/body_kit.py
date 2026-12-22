"""Helpers for the character bodies modelled in code (#468, #469; the owner: "Use Claude 3d modeling for these instead of
meshy", "And make that the default for new models"). One script a body (make_<look>.py) describes its parts; this module
turns them into a rigged, painted GLB the skater build takes like any other (assets/characters/<name>_anims.glb).

    blender -b --factory-startup --python tools/skaters/make_<look>.py -- [--preview <dir>] [--draft] [--only a,b]

How: each part (robe, hat, face, beard, hand ...) is a signed distance function over numpy points: soft shapes melted
together (`smin`), with folds, wrinkles and warts as real displacement. `Body.build` meshes each on its own fine grid,
thins it to a triangle budget, weights it to the bones, unwraps it all into one atlas, and paints that atlas texel by
texel in 3D: the part's own colours (its `paint`), the shade in the creases (the distances give it), light from above,
worn bright edges and a brushed unevenness. --preview renders front, three-quarter, side, back and the face.

Space: metres, z up, facing -y, its left is +x (Blender's side of build_skater.py). Arms hang out at a slope, palms down.
"""
import bpy, bmesh, math, os, sys
import numpy as np
from mathutils import Matrix, Vector

F32 = np.float32


def V(*a):
    return np.array(a, dtype=F32)


def unit(v):
    v = np.asarray(v, dtype=F32)
    return v / max(1e-9, float(np.linalg.norm(v)))


# ---------------------------------------------------------------- maths on arrays
def step(a, b, x):
    """0 at a, 1 at b, smooth between (a may be the larger)."""
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    t = np.asarray(t)
    if np.ndim(a) and np.shape(a)[-1] == 3 or np.ndim(b) and np.shape(b)[-1] == 3:
        t = t[..., None] if t.ndim else t
    return a + (b - a) * t


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
    return b + (a - b) * h - k * h * (1 - h)


def smax(a, b, k):
    return -smin(-a, -b, k)


def many(k, *ds):
    out = ds[0]
    for d in ds[1:]:
        out = smin(out, d, k)
    return out


def sym(P):
    """The same on both sides: x folded onto its left (+x)."""
    Q = P.copy()
    Q[:, 0] = np.abs(Q[:, 0])
    return Q


def dot(P, v):
    return P[:, 0] * v[0] + P[:, 1] * v[1] + P[:, 2] * v[2]


# ---------------------------------------------------------------- noise
_rng = np.random.default_rng(7)
_G = _rng.random((32, 32, 32)).astype(F32)


def noise(P, f, seed=0):
    """Smooth value noise, -1..1, `f` lumps a metre (a number or one an axis)."""
    Q = P * np.asarray(f, dtype=F32) + (seed * 7.31 + 100.0)
    i = np.floor(Q).astype(np.int32)
    t = Q - i
    t = t * t * (3 - 2 * t)
    i &= 31
    j = (i + 1) & 31
    x0, y0, z0 = i.T
    x1, y1, z1 = j.T
    u, v, w = t.T
    a = _G[x0, y0, z0] * (1 - u) + _G[x1, y0, z0] * u
    b = _G[x0, y1, z0] * (1 - u) + _G[x1, y1, z0] * u
    c = _G[x0, y0, z1] * (1 - u) + _G[x1, y0, z1] * u
    d = _G[x0, y1, z1] * (1 - u) + _G[x1, y1, z1] * u
    return ((a * (1 - v) + b * v) * (1 - w) + (c * (1 - v) + d * v) * w) * 2 - 1


def fbm(P, f, n=3, seed=0):
    out, amp, tot = 0.0, 1.0, 0.0
    f = np.asarray(f, dtype=F32)
    for i in range(n):
        out = out + noise(P, f * 2.03 ** i, seed + i) * amp
        tot += amp
        amp *= 0.5
    return out / tot


# ---------------------------------------------------------------- shapes (all: points (n, 3) -> distance, negative inside)
def ell(P, c, r, R=None):
    """An ellipsoid of half-widths r about c; R: a 3x3 matrix whose columns are its axes."""
    q = P - V(*c)
    if R is not None:
        q = q @ np.asarray(R, dtype=F32)
    r = V(*r)
    k0 = np.sqrt(((q / r) ** 2).sum(1))
    k1 = np.sqrt(((q / (r * r)) ** 2).sum(1))
    return k0 * (k0 - 1.0) / np.maximum(k1, 1e-6)


def cap(P, a, b, ra, rb=None):
    """A capsule from a to b, its radius going from ra to rb."""
    a, b = V(*a), V(*b)
    ab = b - a
    q = P - a
    t = np.clip((q @ ab) / float(ab @ ab), 0.0, 1.0)
    return np.sqrt(((q - t[:, None] * ab) ** 2).sum(1)) - (ra + ((ra if rb is None else rb) - ra) * t)


def curve(pts, n=8):
    """A smooth line (Catmull-Rom) through points of any width (x, y, z[, radius, ...]) -> array."""
    p = np.asarray(pts, dtype=F32)
    e = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for i in range(1, len(e) - 2):
        a, b, c, d = e[i - 1], e[i], e[i + 1], e[i + 2]
        for k in range(n):
            t = k / n
            out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out + [p[-1]], dtype=F32)


def tube(P, line, flat=None, want_t=False):
    """A tube along `line` (rows x, y, z, radius). flat: (direction, squash): thinner that way. -> distance[, 0..1 along]"""
    best = np.full(len(P), 1e9, dtype=F32)
    bt = np.zeros(len(P), dtype=F32)
    Q, L = P, line[:, :3]
    if flat is not None:
        d = unit(flat[0])
        Q = P + (dot(P, d) * (1 / flat[1] - 1))[:, None] * d
        L = L + (L @ d * (1 / flat[1] - 1))[:, None] * d
    n = len(line) - 1
    for i in range(n):
        a, ab = L[i], L[i + 1] - L[i]
        q = Q - a
        t = np.clip((q @ ab) / max(float(ab @ ab), 1e-12), 0.0, 1.0)
        d = np.sqrt(((q - t[:, None] * ab) ** 2).sum(1)) - (line[i, 3] + (line[i + 1, 3] - line[i, 3]) * t)
        m = d < best
        best = np.where(m, d, best)
        bt = np.where(m, (i + t) / n, bt)
    if flat is not None:
        best = best * (0.5 + 0.5 * flat[1])
    return (best, bt) if want_t else best


class Lathe:
    """A body of slices: at each height z its half-width rx, its depth in front (rf) and behind (rb), and its middle
    (cx, cy); rows (z, rx, rf, rb[, cx, cy]) from the bottom up, smoothed. p: 2 round slices, more squarer."""
    def __init__(self, rows, p=2.0):
        rows = [tuple(r) + (0.0,) * (6 - len(r)) for r in rows]
        c = curve(rows, 10)
        self.z = np.maximum.accumulate(c[:, 0]) + np.arange(len(c)) * 1e-6
        self.c = c
        self.p = p

    def at(self, z):
        return [np.interp(z, self.z, self.c[:, i]).astype(F32) for i in range(1, 6)]

    def polar(self, P):
        """-> (how far out: 1 on the surface, the angle: 0 in front, + toward its left)."""
        rx, rf, rb, cx, cy = self.at(P[:, 2])
        x, y = P[:, 0] - cx, P[:, 1] - cy
        r = np.where(y < 0, rf, rb)
        u, v = np.abs(x) / np.maximum(rx, 1e-4), np.abs(y) / np.maximum(r, 1e-4)
        q = np.sqrt(u * u + v * v) if self.p == 2.0 else (u ** self.p + v ** self.p) ** (1 / self.p)
        return q, np.arctan2(x, -y)

    def side(self, P):
        """The distance to the side alone, its top and bottom open."""
        q, _ = self.polar(P)
        _, _, _, cx, cy = self.at(P[:, 2])
        rho = np.hypot(P[:, 0] - cx, P[:, 1] - cy)
        return np.where(q > 1e-3, rho * (1 - 1 / np.maximum(q, 1e-3)), -0.1) * 0.9

    def __call__(self, P, k=0.03):
        d = self.side(P)
        return smax(smax(d, P[:, 2] - self.z[-1], k), self.z[0] - P[:, 2], k)


def disc(P, c, R, r, height, thick, grow=None):
    """A sheet round c in the axes R (columns: right, back, up): radius r (a number or a function of the angle), lifted by
    height(rho, angle), `thick` half-thick."""
    q = (P - V(*c)) @ np.asarray(R, dtype=F32)
    rho, a = np.hypot(q[:, 0], q[:, 1]), np.arctan2(q[:, 0], -q[:, 1])
    rr = r(a) if callable(r) else r
    h = height(rho, a)
    dz = np.abs(q[:, 2] - h) - thick
    return smax(dz * 0.85, rho - rr, thick * 1.2)


def turn(rx=0.0, ry=0.0, rz=0.0):
    """Axes turned by degrees about x, then y, then z, as columns."""
    M = Matrix.Rotation(math.radians(rz), 3, "Z") @ Matrix.Rotation(math.radians(ry), 3, "Y") @ Matrix.Rotation(math.radians(rx), 3, "X")
    return np.array(M, dtype=F32)


def folds(a, n, sharp=1.6, seed=0.0):
    """Hanging folds round a skirt, -1..1: rounded ridges and narrower valleys, unevenly spaced."""
    w = np.sin(a * n + 1.7 * np.sin(a * 2 + seed) + 0.9 * np.sin(a * 3 + 2.1 * seed) + seed)
    return 1 - 2 * np.abs((1 - w) * 0.5) ** sharp


def hand(P, wrist, f, palm, thumb, L, fat=1.0, digits=4, tips=0.0, web=0.0, stub=.35):
    """An open hand from the wrist along f, its palm facing `palm`, the thumb on the `thumb` side; L long. stub: how far
    (of L) the forearm goes on into the sleeve."""
    w, f, p, th = V(*wrist), unit(f), unit(palm), unit(thumb)
    at = lambda u, s, d=0.0: w + f * u * L + th * s * L + p * d * L
    R = np.stack([f, th, p], 1)
    d = smin(ell(P, at(.30, .0), (.30 * L, .235 * L * fat ** .5, .125 * L * fat), R), cap(P, at(-stub, 0), at(.12, 0), .145 * L * fat, .135 * L * fat), .10 * L)
    d = smin(d, ell(P, at(.20, .13, .06), (.17 * L, .10 * L, .085 * L * fat), R), .06 * L)       # the thumb's ball
    r = .062 * L * fat
    lens = (.92, 1.0, .95, .80) if digits == 4 else (.95, 1.0, .88)
    for i in range(digits):
        s = (.5 - i / (digits - 1)) * (.36 if digits == 4 else .38)
        e = s * (1.45 if digits == 4 else 1.9)
        k, m, t = at(.46, s, -.01), at(.46 + (lens[i] - .46) * .5, (s + e) * .5, .0), at(lens[i], e, .07)
        g = smin(cap(P, k, m, r * 1.08, r), cap(P, m, t, r, r * .86), .02 * L)
        if tips:
            g = smin(g, ell(P, t, (tips * L,) * 3), .03 * L)
        d = smin(d, g, .035 * L)
    if web:
        q = (P - at(.55, 0, .02))
        d = smin(d, smax(np.abs(q @ p) - .018 * L, np.sqrt((q @ f / (.20 * L)) ** 2 + (q @ th / (.27 * L)) ** 2) * .2 * L - .2 * L, .02 * L), .03 * L)
    a, b, c = at(.16, .17, .05), at(.36, .33, .08), at(.52, .40, .10)
    g = smin(cap(P, a, b, r * 1.2, r * 1.1), cap(P, b, c, r * 1.1, r * .92), .02 * L)
    if tips:
        g = smin(g, ell(P, c, (tips * L,) * 3), .03 * L)
    return smin(d, g, .05 * L)


# ---------------------------------------------------------------- colour
def hexc(h):
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)], dtype=F32)


def flat(h, n):
    return np.repeat(hexc(h)[None], n, 0)


def star(u, v, r, points=5, inner=.45):
    """The distance to a star's outline round (0, 0), one point up; negative inside."""
    a = np.arctan2(u, v)
    seg = math.pi / points
    b = np.abs((a + seg) % (2 * seg) - seg)
    rho = np.hypot(u, v)
    x, y = rho * np.cos(b), rho * np.sin(b)
    ax, ay, bx, by = r, 0.0, inner * r * math.cos(seg), inner * r * math.sin(seg)
    nx, ny = (by - ay), -(bx - ax)
    ln = math.hypot(nx, ny)
    return ((x - ax) * nx + (y - ay) * ny) / ln


def rag(u, n, seed=0.0):
    """A torn edge's teeth round u (turns or metres), 0..1: `n` a unit, uneven in width and depth."""
    u = np.asarray(u, dtype=F32)
    x = u * n + .35 * np.sin(u * n * 1.9 + seed) + .2 * np.sin(u * n * 4.3 + 2 * seed)
    i = np.floor(x)
    t = np.abs((x - i) * 2 - 1)
    return t * (.55 + .45 * np.sin(i * 12.9898 + seed * 3.1) ** 2)


def patch(u, v, cu, cv, w, h, ang=0.0):
    """A sewn-on patch about (cu, cv) in metres, w x h (halves), turned: -> (how far outside it, its stitches 0..1)."""
    c, s = math.cos(math.radians(ang)), math.sin(math.radians(ang))
    x, y = (u - cu) * c + (v - cv) * s, -(u - cu) * s + (v - cv) * c
    x = x + .004 * np.sin(y * 90)
    y = y + .004 * np.sin(x * 80)
    d = np.maximum(np.abs(x) - w, np.abs(y) - h)
    along = np.where(np.abs(x) - w > np.abs(y) - h, y, x)
    st = step(.0032, .0018, np.abs(np.mod(along, .022) - .011)) * step(.0125, .0105, np.abs(d))
    return d, st


def warts(P, spots, k=.012):
    """Bumps to melt into a skin: spots are (x, y, z, r). -> their distance."""
    d = np.full(len(P), 1.0, dtype=F32)
    for x, y, z, r in spots:
        d = np.minimum(d, np.sqrt((P[:, 0] - x) ** 2 + (P[:, 1] - y) ** 2 + (P[:, 2] - z) ** 2) - r)
    return d


# ---------------------------------------------------------------- the skeleton
class Joints:
    """The body's joints (its left side; the right is its mirror) and the weights of points on them."""
    def __init__(self, hips, spine2, spine1, spine, neck, head, top, shoulder, elbow, wrist, thigh, knee, ankle, toe, face_y=-.2):
        self.__dict__.update({k: V(*v) if not np.isscalar(v) else v for k, v in locals().items() if k != "self"})

    def mirrored(self, name, side):
        p = getattr(self, name).copy()
        p[0] *= side
        return p

    # each returns {bone: weight array}; blend() mixes two of them
    def torso(self, P, soft=.10):
        names = ["Hips", "Spine02", "Spine01", "Spine", "neck", "Head"]
        zs = [getattr(self, n)[2] for n in ("spine2", "spine1", "spine", "neck", "head")]
        left = np.ones(len(P), dtype=F32)
        out = {}
        for i, n in enumerate(names):
            up = step(zs[i] - soft * (.5 if i > 2 else 1), zs[i] + soft * (.5 if i > 2 else 1), P[:, 2]) if i < 5 else 0 * left
            out[n] = left * (1 - up)
            left = left * up
        return out

    def arm(self, P, reach=.30, start=-.05, end=.10, wrist=(-.03, .012)):
        """-> (arm weights, how much the point belongs to the arm 0..1). reach: how far off the arm's line it still does."""
        s = np.where(P[:, 0] >= 0, 1.0, -1.0)
        Q = sym(P)
        sh, el, wr = self.shoulder, self.elbow, self.wrist
        d = unit(wr - sh)
        t = (Q - sh) @ d
        off = np.sqrt(np.maximum(((Q - sh) ** 2).sum(1) - t * t, 0))
        on = step(start, end, t) * step(reach, reach * .62, off)
        te, tw = float((el - sh) @ d), float((wr - sh) @ d)
        lo = step(te - .07, te + .07, t)
        ha = step(tw + wrist[0], tw + wrist[1], t)
        w = {}
        for side, m in (("Left", s > 0), ("Right", s < 0)):
            m = m.astype(F32)
            w[side + "Arm"] = (1 - lo) * m
            w[side + "ForeArm"] = lo * (1 - ha) * m
            w[side + "Hand"] = lo * ha * m
        return w, on

    def leg(self, P, foot=True):
        s = P[:, 0] >= 0
        z = P[:, 2]
        kz, az = self.knee[2], self.ankle[2]
        lo = step(kz + .05, kz - .05, z)
        ft = step(az + .05, az - .02, z) if foot else 0 * z
        to = step(self.toe[1] + .03, self.toe[1] - .02, P[:, 1]) * ft if foot else 0 * z
        w = {}
        for side, m in (("Left", s), ("Right", ~s)):
            m = m.astype(F32)
            w[side + "UpLeg"] = (1 - lo) * m
            w[side + "Leg"] = lo * (1 - ft) * m
            w[side + "Foot"] = lo * (ft - to) * m
            w[side + "ToeBase"] = lo * to * m
        return w

    def skirt(self, P, top, bottom, most=.75, shin=.3, soft=.12):
        """Cloth hanging from the hips: more and more of it goes with the thigh (and a little the shin) on its side."""
        z = P[:, 2]
        k = step(top, bottom, z) * most
        l = step(-soft, soft, P[:, 0])
        sh = step(self.knee[2] + .10, self.knee[2] - .12, z) * shin
        return {"Hips": 1 - k, "LeftUpLeg": k * l * (1 - sh), "RightUpLeg": k * (1 - l) * (1 - sh),
                "LeftLeg": k * l * sh, "RightLeg": k * (1 - l) * sh}


def blend(a, b, t):
    """Weights a where t is 0, b where it is 1."""
    out = {k: v * (1 - t) for k, v in a.items()}
    for k, v in b.items():
        out[k] = out.get(k, 0) + v * t
    return out


def on(bone):
    return lambda P: {bone: np.ones(len(P), dtype=F32)}


# ---------------------------------------------------------------- parts
class Part:
    """fn(P) -> distance; box: (lo, hi) it lies in; res: the grid's step; tris: its budget; paint(c) -> colours (c: Ctx);
    weights(P) -> {bone: w}; dense: texture detail against the others; ao: how strongly creases darken."""
    def __init__(self, name, fn, box, res, tris, paint, weights, dense=1.0, ao=1.0, rough_edge=1.0, shade=1.0):
        self.__dict__.update({k: v for k, v in locals().items() if k != "self"})


class Ctx:
    """What a paint function gets: P the points, N the surface's normals, D the fine ones (folds), n how many, and
    cave (+ in creases, - on edges)."""


def chunked(fn, P, size=400000):
    if len(P) <= size:
        return fn(P)
    return np.concatenate([fn(P[i:i + size]) for i in range(0, len(P), size)])


def grad(fn, P, e):
    g = np.zeros_like(P)
    for i in range(3):
        d = np.zeros(3, dtype=F32)
        d[i] = e
        g[:, i] = chunked(fn, P + d) - chunked(fn, P - d)
    return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)


def mesh_part(part, draft):
    import openvdb
    h = part.res * (1.4 if draft else 1.0)
    lo, hi = V(*part.box[0]) - 2 * h, V(*part.box[1]) + 2 * h
    n = np.ceil((hi - lo) / h).astype(int) + 1
    ax = [lo[i] + np.arange(n[i], dtype=F32) * h for i in range(3)]
    A = np.empty(n, dtype=F32)
    yz = np.stack(np.meshgrid(ax[1], ax[2], indexing="ij"), -1).reshape(-1, 2)
    per = max(1, 500000 // len(yz))
    for i in range(0, n[0], per):
        xs = ax[0][i:i + per]
        P = np.empty((len(xs) * len(yz), 3), dtype=F32)
        P[:, 0] = np.repeat(xs, len(yz))
        P[:, 1:] = np.tile(yz, (len(xs), 1))
        A[i:i + per] = part.fn(P).reshape(len(xs), n[1], n[2])
    if min(A[0].min(), A[-1].min(), A[:, 0].min(), A[:, -1].min(), A[:, :, 0].min(), A[:, :, -1].min()) < 0:
        print("PART %s: cut off by its box" % part.name)
    g = openvdb.FloatGrid(10.0)
    g.copyFromArray(np.clip(A, -4 * h, 4 * h))
    pts, tri, quad = g.convertToPolygons(0.0, 0.0)
    pts = pts.astype(F32) * h + lo
    me = bpy.data.meshes.new(part.name)
    me.from_pydata(pts.tolist(), [], quad.tolist() + tri.tolist())
    bm = bmesh.new()
    bm.from_mesh(me)
    # crumbs the grid left loose go (anything under a hundredth of the biggest piece)
    seen, isl = set(), []
    for v in bm.verts:
        if v in seen:
            continue
        stack, got = [v], []
        seen.add(v)
        while stack:
            a = stack.pop()
            got.append(a)
            for e in a.link_edges:
                b = e.other_vert(a)
                if b not in seen:
                    seen.add(b)
                    stack.append(b)
        isl.append(got)
    big = max(len(i) for i in isl)
    crumbs = [v for i in isl if len(i) < big * .01 for v in i]
    bmesh.ops.delete(bm, geom=crumbs, context="VERTS")
    bmesh.ops.triangulate(bm, faces=bm.faces)
    if bm.calc_volume(signed=True) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(part.name, me)
    bpy.context.scene.collection.objects.link(ob)
    full = len(me.polygons)
    if full > part.tris:
        m = ob.modifiers.new("d", "DECIMATE")
        m.ratio = part.tris / full
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.modifier_apply(modifier="d")
    me = ob.data
    co = np.empty(len(me.vertices) * 3, dtype=F32)
    me.vertices.foreach_get("co", co)
    P = co.reshape(-1, 3)
    for _ in range(2):          # the thinned corners back onto the shape
        d = part.fn(P)
        P = P - grad(part.fn, P, h * .5) * np.clip(d, -h, h)[:, None] * .7
    me.vertices.foreach_set("co", P.reshape(-1).astype(F32))
    me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), dtype=bool))
    me.update()
    print("PART %-10s grid %s  %d -> %d triangles" % (part.name, "x".join(map(str, n)), full, len(me.polygons)), flush=True)
    return ob


def weigh(ob, part):
    me = ob.data
    P = np.empty(len(me.vertices) * 3, dtype=F32)
    me.vertices.foreach_get("co", P)
    w = part.weights(P.reshape(-1, 3))
    names = list(w)
    W = np.stack([np.broadcast_to(np.asarray(w[n], dtype=F32), (len(me.vertices),)) for n in names], 1).copy()
    if W.shape[1] > 4:
        cut = np.sort(W, 1)[:, -4][:, None]
        W[W < cut] = 0
    W[W < .01] = 0
    W /= np.maximum(W.sum(1, keepdims=True), 1e-6)
    for j, n in enumerate(names):
        idx = np.nonzero(W[:, j])[0]
        if len(idx):
            g = ob.vertex_groups.new(name=n)
            for i in idx.tolist():
                g.add([i], float(W[i, j]), "REPLACE")


def unwrap(ob, part):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.0, area_weight=0.3)
    bpy.ops.uv.average_islands_scale()
    bpy.ops.object.mode_set(mode="OBJECT")
    me = ob.data
    uv = np.empty(len(me.loops) * 2, dtype=F32)
    me.uv_layers.active.data.foreach_get("uv", uv)
    t = uv.reshape(-1, 3, 2)
    a, b = t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]
    au = np.abs(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]).sum() * .5
    area = sum(p.area for p in me.polygons)
    me.uv_layers.active.data.foreach_set("uv", uv * math.sqrt(area / max(au, 1e-9)) * part.dense)
    print("AREA %-10s %.2f m2 x%.1f" % (part.name, area, part.dense ** 2))


def texels(me, size):
    """Which triangle covers each texel and where: (rows, cols, triangle, barycentrics)."""
    uv = np.empty(len(me.loops) * 2, dtype=F32)
    me.uv_layers.active.data.foreach_get("uv", uv)
    T = uv.reshape(-1, 3, 2) * size - .5
    own = np.full((size, size), -1, dtype=np.int32)
    B = np.zeros((size, size, 2), dtype=F32)
    lo = np.clip(np.floor(T.min(1)).astype(int), 0, size - 1)
    hi = np.clip(np.ceil(T.max(1)).astype(int), 0, size - 1)
    for grow in (.75, 0.0):          # first a rim round every piece, then the triangles themselves over it
        for i in range(len(T)):
            (x0, y0), (x1, y1), (x2, y2) = T[i].tolist()
            den = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
            if abs(den) < 1e-9:
                continue
            a0, b0, a1, b1 = lo[i, 0], lo[i, 1], hi[i, 0], hi[i, 1]
            if grow:
                a0, b0, a1, b1 = max(a0 - 1, 0), max(b0 - 1, 0), min(a1 + 1, size - 1), min(b1 + 1, size - 1)
            X, Y = np.meshgrid(np.arange(a0, a1 + 1), np.arange(b0, b1 + 1))
            u = ((y1 - y2) * (X - x2) + (x2 - x1) * (Y - y2)) / den
            v = ((y2 - y0) * (X - x2) + (x0 - x2) * (Y - y2)) / den
            e = 1e-4 + grow * 2 / max(1.0, abs(den) ** .5)
            m = (u >= -e) & (v >= -e) & (u + v <= 1 + e)
            if m.any():
                r, c = Y[m], X[m]
                own[r, c] = i
                B[r, c, 0] = u[m]
                B[r, c, 1] = v[m]
    r, c = np.nonzero(own >= 0)
    return r, c, own[r, c], B[r, c]


class Body:
    def __init__(self, name, joints, parts, ground=0.0):
        self.name, self.j, self.parts = name, joints, parts

    def scene(self, P):
        d = np.full(len(P), 1e3, dtype=F32)
        for p in self.parts:
            lo, hi = V(*p.box[0]) - .25, V(*p.box[1]) + .25
            m = np.all((P > lo) & (P < hi), 1)
            if m.any():
                d[m] = np.minimum(d[m], p.fn(P[m]))
        return d

    def coarse(self, h=.0125):
        """The whole body's distances on one grid, for the shade in its creases (quick to look up)."""
        lo = np.min([p.box[0] for p in self.parts], 0).astype(F32) - .28
        n = np.ceil((np.max([p.box[1] for p in self.parts], 0) + .28 - lo) / h).astype(int) + 2
        ax = [lo[i] + np.arange(n[i], dtype=F32) * h for i in range(3)]
        P = np.stack(np.meshgrid(*ax, indexing="ij"), -1).reshape(-1, 3)
        A = np.minimum(chunked(self.scene, P), .3).reshape(n)

        def look(Q):
            q = np.clip((Q - lo) / h, 0, n - 1.001)
            i = q.astype(np.int32)
            t = q - i
            out = 0
            for dx in (0, 1):
                for dy in (0, 1):
                    for dz in (0, 1):
                        k = (t[:, 0] if dx else 1 - t[:, 0]) * (t[:, 1] if dy else 1 - t[:, 1]) * (t[:, 2] if dz else 1 - t[:, 2])
                        out = out + k * A[i[:, 0] + dx, i[:, 1] + dy, i[:, 2] + dz]
            return out
        return look

    def build(self, argv):
        opt = lambda n, d="": argv[argv.index(n) + 1] if n in argv else d
        draft = "--draft" in argv
        only = [x for x in opt("--only").split(",") if x]
        if only:
            self.parts = [p for p in self.parts if p.name in only]
        for o in list(bpy.data.objects):
            bpy.data.objects.remove(o, do_unlink=True)
        obs = []
        for p in self.parts:
            ob = mesh_part(p, draft)
            weigh(ob, p)
            unwrap(ob, p)
            obs.append(ob)
        ids = np.concatenate([np.full(len(o.data.polygons), i) for i, o in enumerate(obs)])
        bpy.ops.object.select_all(action="DESELECT")
        for o in obs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = obs[0]
        bpy.ops.object.join()
        ob = obs[0]
        ob.name = ob.data.name = "char1"
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.select_all(action="SELECT")
        bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method="FRACTION", margin=.0025)
        bpy.ops.object.mode_set(mode="OBJECT")
        img = self.paint(ob, ids, 1024 if draft else 2048)
        self.material(ob, img)
        rig = self.rig(ob)
        print("BODY %s: %d triangles, %d vertices" % (self.name, len(ob.data.polygons), len(ob.data.vertices)))
        if "--preview" in argv:
            self.preview(ob, opt("--preview"))
        if not only and "--dry" not in argv:
            self.export(ob, rig, opt("--out"))

    # ------------------------------------------------------------ paint
    def paint(self, ob, ids, size):
        me = ob.data
        r, c, tri, b = texels(me, size)
        print("ATLAS %d px: %.0f%% covered" % (size, 100 * len(r) / size ** 2), flush=True)
        co = np.empty(len(me.vertices) * 3, dtype=F32)
        me.vertices.foreach_get("co", co)
        co = co.reshape(-1, 3)
        no = np.empty(len(me.vertices) * 3, dtype=F32)
        me.vertices.foreach_get("normal", no)
        no = no.reshape(-1, 3)
        li = np.empty(len(me.loops), dtype=np.int32)
        me.loops.foreach_get("vertex_index", li)
        li = li.reshape(-1, 3)[tri]
        w = np.stack([b[:, 0], b[:, 1], 1 - b[:, 0] - b[:, 1]], 1)
        P = (co[li] * w[..., None]).sum(1)
        N = (no[li] * w[..., None]).sum(1)
        N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
        out = np.zeros((len(P), 3), dtype=F32)
        sun = unit((.30, -.45, .84))
        shade = self.coarse()
        for i, part in enumerate(self.parts):
            m = np.nonzero(ids[tri] == i)[0]
            if not len(m):
                continue
            x = Ctx()
            x.P, x.N, x.n = P[m], N[m], len(m)
            d0 = chunked(part.fn, x.P)          # the thinned mesh is a little off the shape: paint the shape itself
            x.D = grad(part.fn, x.P, .004)
            x.P = x.P - x.D * np.clip(d0, -.01, .01)[:, None]
            # creases and edges: the mean distance a little way off along the surface, against the surface's own
            t1 = np.cross(x.D, V(.31, .52, .79))
            t1 /= np.maximum(np.linalg.norm(t1, axis=1, keepdims=True), 1e-6)
            t2 = np.cross(x.D, t1)
            x.cave = 0
            for e, k in ((.006, .5), (.016, .5)):
                s = sum(chunked(part.fn, x.P + t * e) for t in (t1, -t1, t2, -t2)) * .25
                x.cave = x.cave + k * np.clip(-s / e * 3.0, -1, 1)
            occ = np.zeros(len(m), dtype=F32)
            for h, k in ((.02, .9), (.05, .8), (.11, .6), (.22, .45)):
                occ += k * np.clip((h - shade(x.P + x.D * h)) / h, 0, 1)
            occ = np.clip(1 - occ * .5, 0, 1) ** 1.1
            col = part.paint(x)
            bare = getattr(x, "bare", np.zeros(len(m), dtype=F32))       # 1: no shading here (an eye's glint)
            q = part.shade
            lit = 1 + q * (.17 * (x.N[:, 2] * .6 + x.D[:, 2] * .4) + .55 * ((x.D - x.N) @ sun) - .03)
            lit += q * .05 * fbm(x.P, (14, 14, 5), 2, 3) + q * .03 * noise(x.P, 45, 5)
            lit *= 1 - part.ao * .52 * (1 - occ)
            lit *= 1 - .30 * q * np.clip(x.cave, 0, 1)
            edge = np.clip(-x.cave - .12, 0, 1) * part.rough_edge * (.75 + .5 * fbm(x.P, 22, 2, 9))
            c0 = col * mix(lit, 1.0, bare)[:, None]
            dark = np.clip(1 - lit, 0, .7)[:, None] * (1 - bare)[:, None]
            grey = c0.mean(1, keepdims=True)
            c0 = grey + (c0 - grey) * (1 + .45 * dark)            # shade stays rich, not grey
            c0 = c0 * (1 + dark * V(-.06, -.03, .10))
            c0 = c0 + (1 - c0) * (np.clip(edge, 0, 1) * .34 * (1 - bare))[:, None] * (.35 + .65 * col)
            out[m] = np.clip(c0, 0, 1)
        A = np.zeros((size, size, 3), dtype=F32)
        have = np.zeros((size, size), dtype=bool)
        A[r, c], have[r, c] = out, True
        for _ in range(6 * size // 1024):       # colour runs on past every piece's rim
            S, K = np.zeros_like(A), np.zeros((size, size), dtype=F32)
            for ax, d in ((0, 1), (0, -1), (1, 1), (1, -1)):
                h = np.roll(have, d, ax)
                S += np.roll(A, d, ax) * h[..., None]
                K += h
            new = ~have & (K > 0)
            A[new] = S[new] / K[new][:, None]
            have |= new
        A[~have] = A[have].mean(0)
        if size == 2048:
            A = A.reshape(1024, 2, 1024, 2, 3).mean((1, 3))
        n = A.shape[0]
        img = bpy.data.images.new("Image_0", n, n)
        px = np.ones((n, n, 4), dtype=F32)
        px[..., :3] = A
        img.pixels.foreach_set(px.reshape(-1))
        img.file_format = "PNG"
        img.pack()
        return img

    def material(self, ob, img):
        m = bpy.data.materials.new("Material_0")
        m.use_nodes = True
        b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        t = m.node_tree.nodes.new("ShaderNodeTexImage")
        t.image = img
        m.node_tree.links.new(t.outputs[0], b.inputs["Base Color"])
        b.inputs["Roughness"].default_value = .85
        b.inputs["Metallic"].default_value = 0
        ob.data.materials.clear()
        ob.data.materials.append(m)

    # ------------------------------------------------------------ rig
    def rig(self, ob):
        """The Meshy bodies' skeleton (names, parents, how each bone is rolled), at this body's joints."""
        j = self.j
        arm = bpy.data.armatures.new("Armature")
        rig = bpy.data.objects.new("Armature", arm)
        bpy.context.scene.collection.objects.link(rig)
        bpy.context.view_layer.objects.active = rig
        bpy.ops.object.mode_set(mode="EDIT")
        E = arm.edit_bones

        def bone(n, a, b, par, z):
            e = E.new(n)
            e.head, e.tail = Vector(a), Vector(b)
            e.parent = E[par] if par else None
            e.align_roll(Vector(z))
            return e
        F, B, U = (0, -1, 0), (0, 1, 0), (0, 0, 1)
        bone("Hips", j.hips, j.spine2, None, F)
        bone("Spine02", j.spine2, j.spine1, "Hips", F)
        bone("Spine01", j.spine1, j.spine, "Spine02", F)
        bone("Spine", j.spine, j.neck, "Spine01", F)
        bone("neck", j.neck, j.head, "Spine", F)
        bone("Head", j.head, j.top, "neck", F)
        bone("head_end", j.top, j.top + V(0, 0, .1), "Head", F)
        # (out at the face, not in the neck: the ragdoll reads which way he looks off where it starts)
        bone("headfront", V(j.head[0], j.face_y, j.head[2]), V(j.head[0], j.face_y - .1, j.head[2]), "Head", U)
        for s, side in ((1, "Left"), (-1, "Right")):
            g = lambda n: j.mirrored(n, s)
            bone(side + "Shoulder", V(.05 * s, g("shoulder")[1], g("shoulder")[2]), g("shoulder"), "Spine", F)
            bone(side + "Arm", g("shoulder"), g("elbow"), side + "Shoulder", F)
            bone(side + "ForeArm", g("elbow"), g("wrist"), side + "Arm", F)
            bone(side + "Hand", g("wrist"), g("wrist") + (g("wrist") - g("elbow")) * .4, side + "ForeArm", F)
            bone(side + "UpLeg", g("thigh"), g("knee"), "Hips", B)
            bone(side + "Leg", g("knee"), g("ankle"), side + "UpLeg", B)
            bone(side + "Foot", g("ankle"), g("toe"), side + "Leg", (0, .4, -1))
            bone(side + "ToeBase", g("toe"), g("toe") + V(0, -.1, 0), side + "Foot", U)
        bpy.ops.object.mode_set(mode="OBJECT")
        # centimetres under a hundredth, as Meshy's rigs are (the view reads bone poses in the rig's own units)
        M = Matrix.Scale(100, 4)
        arm.transform(M)
        ob.data.transform(M)
        ob.parent = rig
        rig.scale = (.01, .01, .01)
        md = ob.modifiers.new("Armature", "ARMATURE")
        md.object = rig
        bpy.context.view_layer.update()
        return rig

    def export(self, ob, rig, out):
        path = out or os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))),
                                   "assets", "characters", self.name + "_anims.glb")
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True)
        rig.select_set(True)
        bpy.context.view_layer.objects.active = rig
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_animations=False,
                                  export_image_format="JPEG", export_jpeg_quality=92)
        import glb_jpeg_fix
        glb_jpeg_fix.fix(path)
        print("SAVED %s %d kB" % (os.path.basename(path), os.path.getsize(path) // 1024))

    # ------------------------------------------------------------ pictures
    def preview(self, ob, folder):
        os.makedirs(folder, exist_ok=True)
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
        w = bpy.data.worlds.new("w")
        w.use_nodes = True
        bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
        bg.inputs[0].default_value = (.60, .63, .68, 1)
        bg.inputs[1].default_value = .75
        sc.world = w
        sc.view_settings.view_transform = "Standard"
        cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
        cam.data.type = "ORTHO"
        sc.collection.objects.link(cam)
        sc.camera = cam
        H = max((ob.matrix_world @ Vector(c)).z for c in ob.bound_box)
        hz = float(self.j.head[2]) + .1
        for n, d, z, size, res in (("front", (0, -1, .05), H * .5, H * 1.06, (560, 720)), ("three", (.75, -1, .25), H * .5, H * 1.06, (560, 720)),
                                   ("side", (1, 0, .05), H * .5, H * 1.06, (560, 720)), ("back", (-.3, 1, .35), H * .5, H * 1.06, (560, 720)),
                                   ("face", (.25, -1, .05), hz, H * .34, (720, 720))):
            v = Vector(d).normalized()
            cam.location = v * 6 + Vector((0, 0, z))
            cam.rotation_euler = (-v).to_track_quat("-Z", "Y").to_euler()
            cam.data.ortho_scale = size
            sc.render.resolution_x, sc.render.resolution_y = res
            sc.render.filepath = os.path.join(folder, "%s_%s.png" % (self.name, n))
            bpy.ops.render.render(write_still=True)


def args():
    return sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
