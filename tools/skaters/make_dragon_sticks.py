"""The Dragon-Knights' battle-axe sticks (#386), modelled in code: "blade is half of a battle axe".
A gold dragon (Realm) / a horned dragon skull (Greenskins) bites the axe head, whose cutting edge lies on the ice.

blender -b --factory-startup --python make_dragon_sticks.py -- <realm|greenskins|all> [--out <dir>]
(or plain python with the bpy module). Writes <faction>_dragon_stick.glb, already fitted: standing on z = 0, the
shaft on x = 0, the blade toward +X, the fb_ landmarks set as tools/skaters/prep_stick.py sets them. One mesh, one
1024 px painted texture. Needs cairocffi for the painted panels."""
import bpy, bmesh, math, os, random, sys, tempfile
import cairocffi as cairo
from mathutils import Vector, geometry, noise

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
OUT = argv[argv.index("--out") + 1] if "--out" in argv else os.getcwd()
TMP = tempfile.mkdtemp()
WHO = [f for f in ("realm", "greenskins") if f in argv or "all" in argv] or ["realm", "greenskins"]
R = 0.0165                              # shaft radius
SL = math.radians(39)                   # the ice's slope in the standing frame
E_, N_ = Vector((math.cos(SL), -math.sin(SL))), Vector((math.sin(SL), math.cos(SL)))
O_ = Vector((0.031, 0.255)) - E_ * .005 - N_ * .18
PARTS, MATS = [], {}


def ice(s, h): return O_ + E_ * s + N_ * h


def smooth(pts, n=6, closed=True):
    """Catmull-Rom through (x, y[, 'c']) points; 'c' marks a sharp corner."""
    P = [Vector(p[:2]) for p in pts]; C = [len(p) > 2 for p in pts]; out = []; m = len(P)
    for i in range(m if closed else m - 1):
        p1, p2 = P[i], P[(i + 1) % m]
        p0 = p1 if C[i] or (not closed and i == 0) else P[i - 1]
        p3 = p2 if C[(i + 1) % m] or (not closed and i == m - 2) else P[(i + 2) % m]
        for k in range(n):
            t = k / n
            out.append(.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
    if not closed: out.append(P[-1])
    return out


def segd(p, a, b):
    ab = b - a; t = max(0, min(1, (p - a).dot(ab) / max(ab.length_squared, 1e-12)))
    return (p - a - ab * t).length


def polyd(p, L, closed=True): return min(segd(p, L[i], L[(i + 1) % len(L)]) for i in range(len(L) if closed else len(L) - 1))


def inside(p, L):
    c = False
    for i in range(len(L)):
        a, b = L[i - 1], L[i]
        if (a.y > p.y) != (b.y > p.y) and p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x: c = not c
    return c


# ---------------------------------------------------------------- meshes
def add(verts, faces, mat, flat=False):
    me = bpy.data.meshes.new("p"); me.from_pydata([tuple(v) for v in verts], [], faces); me.validate()
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = not flat
    ob = bpy.data.objects.new("p", me); bpy.context.scene.collection.objects.link(ob); me.materials.append(MATS[mat]); PARTS.append(ob)
    return ob


def pillow(L, height, mat, step, extra=(), y0=0.0):
    """A flat shape in x-z made solid: height(p) is half its thickness at p."""
    pts = list(L); edges = [(i, (i + 1) % len(L)) for i in range(len(L))]
    for ln in extra:
        k = len(pts); q = [p for p in ln if inside(p, L) and polyd(p, L) > step * .25]
        pts += q; edges += [(k + i, k + i + 1) for i in range(len(q) - 1)]
    xs, ys = [p.x for p in L], [p.y for p in L]; j = 0; y = min(ys)
    while y < max(ys):
        x = min(xs) + (j % 2) * step / 2
        while x < max(xs):
            p = Vector((x, y))
            if inside(p, L) and polyd(p, L) > step * .55 and all(polyd(p, e, False) > step * .5 for e in extra): pts.append(p)
            x += step
        y += step * .87; j += 1
    vo, _, fo, *_ = geometry.delaunay_2d_cdt(pts, edges, [], 0, 1e-6)
    fo = [f for f in fo if inside(sum((vo[i] for i in f), Vector((0, 0))) / 3, L)]
    n = len(vo); H = [height(p) for p in vo]
    V = [(p.x, y0 - h, p.y) for p, h in zip(vo, H)] + [(p.x, y0 + h, p.y) for p, h in zip(vo, H)]
    F = [tuple(f) for f in fo] + [tuple(i + n for i in reversed(f)) for f in fo]
    from collections import Counter
    c = Counter(tuple(sorted((f[i], f[(i + 1) % 3]))) for f in fo for i in range(3))
    F += [(a, b, b + n, a + n) for (a, b), k in c.items() if k == 1]
    return add(V, F, mat)


def tube(path, rad, mat, seg=8, flat=False, tip=True):
    """A tapering tube along 3D points; rad a function of 0..1."""
    P = [Vector(p) for p in path]; V, F = [], []; m = len(P); u = None
    for i, p in enumerate(P):
        d = (P[min(i + 1, m - 1)] - P[max(i - 1, 0)]).normalized()
        u = (Vector((0, 1, 0)) if u is None else u); u = (u - d * u.dot(d))
        u = u.normalized() if u.length > 1e-3 else d.orthogonal().normalized(); w = d.cross(u); r = rad(i / (m - 1))
        V += [p + (u * math.cos(2 * math.pi * k / seg) + w * math.sin(2 * math.pi * k / seg)) * r for k in range(seg)]
    for i in range(m - 1): F += [(i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k) for k in range(seg)]
    F += [tuple(range(seg)), tuple((m - 1) * seg + k for k in range(seg))]
    return add(V, F, mat, flat)


def bez(a, b, c, n=8):
    a, b, c = map(Vector, (a, b, c)); return [a * (1 - t) ** 2 + b * 2 * t * (1 - t) + c * t * t for t in (i / n for i in range(n + 1))]


def lathe(prof, mat, seg=14, fn=None, flat=False, cx=None):
    """prof: (radius, z); fn(r, angle, z) shapes it; cx(z) moves the middle in x."""
    V, F = [], []; m = len(prof)
    for r, z in prof:
        for k in range(seg):
            a = 2 * math.pi * k / seg; q = fn(r, a, z) if fn else r
            V.append(((cx(z) if cx else 0) + q * math.cos(a), q * math.sin(a), z))
    for i in range(m - 1): F += [(i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k) for k in range(seg)]
    F += [tuple(range(seg)), tuple((m - 1) * seg + k for k in range(seg))]
    return add(V, F, mat, flat)


def collar(z, r, h, mat, seg=14, cx=None):
    return lathe([(r * .86, z - h), (r, z - h * .6), (r * 1.06, z), (r, z + h * .6), (r * .86, z + h)], mat, seg, cx=cx)


def wrap(z0, z1, r, turns, mat, bump=.10, cx=None, rough=0.0, n=None):
    """A leather strap wound round the shaft: a saw-toothed spiral, each turn lapping the one below."""
    n = n or int(turns * 6)
    def f(q, a, z):
        t = ((z - z0) / (z1 - z0) * turns + a / (2 * math.pi)) % 1
        return q * (1 + bump * (t if t < .86 else (1 - t) / .14 * .86) + rough * noise.noise(Vector((math.cos(a) * 2, math.sin(a) * 2, z * 60))))
    return lathe([(r, z0 + (z1 - z0) * i / n) for i in range(n + 1)], mat, 14, f, cx=cx)


def ball(c, r, mat, sub=2, flat=False, sc=(1, 1, 1)):
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1)
    V = [(c[0] + v.co.x * r * sc[0], c[1] + v.co.y * r * sc[1], c[2] + v.co.z * r * sc[2]) for v in bm.verts]
    F = [tuple(v.index for v in f.verts) for f in bm.faces]; bm.free(); return add(V, F, mat, flat)


# ---------------------------------------------------------------- paint
def lin(h):
    h = h or "888888"
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]; return tuple(v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4 for v in c) + (1,)


def paint(name, dark, base, light, scale=40, stretch=(1, 1, .25), img=None, glow=None, edge=.8, ao=.75, seam=None):
    m = bpy.data.materials.new(name); m.use_nodes = True; T = m.node_tree; N = T.nodes; N.clear(); L = T.links.new
    def nd(t, **k):
        n = N.new(t)
        for a, v in k.items(): setattr(n, a, v)
        return n
    def mix(f, a, b, mode="MIX"):
        n = nd("ShaderNodeMix", data_type="RGBA", blend_type=mode)
        for s, v in ((n.inputs[0], f), (n.inputs[6], a), (n.inputs[7], b)):
            if hasattr(v, "is_output"): L(v, s)
            else: s.default_value = v
        return n.outputs[2]
    def mr(v, a, b, c, d):
        n = nd("ShaderNodeMapRange"); L(v, n.inputs[0])
        for i, x in enumerate((a, b, c, d)): n.inputs[i + 1].default_value = x
        return n.outputs[0]
    tc = nd("ShaderNodeTexCoord"); mp = nd("ShaderNodeMapping"); mp.inputs["Scale"].default_value = stretch; L(tc.outputs["Object"], mp.inputs[0])
    nz = nd("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = scale; nz.inputs["Detail"].default_value = 3; nz.inputs["Distortion"].default_value = .6; L(mp.outputs[0], nz.inputs["Vector"])
    if img:
        sx = nd("ShaderNodeSeparateXYZ"); L(tc.outputs["Object"], sx.inputs[0]); cb = nd("ShaderNodeCombineXYZ")
        L(mr(sx.outputs[0], AX0, AX0 + AS, 0, 1), cb.inputs[0]); L(mr(sx.outputs[2], AZ0, AZ0 + AS, 0, 1), cb.inputs[1])
        im = nd("ShaderNodeTexImage"); im.image = bpy.data.images.load(img); L(cb.outputs[0], im.inputs[0]); col = im.outputs[0]
    else:
        col = mix(mr(nz.outputs[0], .38, .56, 0, 1), lin(dark), lin(base)); col = mix(mr(nz.outputs[0], .60, .72, 0, .55), col, lin(light))
    if seam:                                    # the strap's lapped edge, painted dark (z0, height of a turn)
        sp = nd("ShaderNodeSeparateXYZ"); L(tc.outputs["Object"], sp.inputs[0])
        def ma(op, a, b=0):
            n = nd("ShaderNodeMath", operation=op)
            for i, v in enumerate((a, b)):
                if hasattr(v, "is_output"): L(v, n.inputs[i])
                else: n.inputs[i].default_value = v
            return n.outputs[0]
        fr = ma("FRACT", ma("ADD", ma("DIVIDE", ma("SUBTRACT", sp.outputs[2], seam[0]), seam[1]), ma("ADD", ma("DIVIDE", ma("ARCTAN2", sp.outputs[1], sp.outputs[0]), 2 * math.pi), 3)))
        col = mix(mr(fr, .04, .22, 1, 0), col, lin(dark)); col = mix(mr(fr, .62, .80, 0, .45), col, lin(light)); col = mix(mr(fr, .86, .95, 0, 1), col, mix(.6, lin(dark), (.01, .008, .015, 1)))
    if not glow:
        g = nd("ShaderNodeNewGeometry"); sn = nd("ShaderNodeSeparateXYZ"); L(g.outputs["Normal"], sn.inputs[0])
        col = mix(1.0, col, mix(mr(sn.outputs[2], -.9, .9, 0, 1), (.62, .62, .72, 1), (1.12, 1.10, 1.04, 1)), "MULTIPLY")
        a = nd("ShaderNodeAmbientOcclusion", samples=16); a.inputs["Distance"].default_value = .022
        col = mix(mr(a.outputs["AO"], .25, .85, ao, 0), col, mix(1.0, col, (.20, .17, .24, 1), "MULTIPLY"))
        bv = nd("ShaderNodeBevel", samples=8); bv.inputs["Radius"].default_value = .0022
        dt = nd("ShaderNodeVectorMath", operation="DOT_PRODUCT"); L(bv.outputs[0], dt.inputs[0]); L(g.outputs["Normal"], dt.inputs[1])
        ex = nd("ShaderNodeMath", operation="MULTIPLY"); L(mr(dt.outputs["Value"], .995, .90, 0, edge), ex.inputs[0]); L(mr(a.outputs["AO"], .55, .85, 0, 1), ex.inputs[1])
        col = mix(ex.outputs[0], col, lin(light))
    em = nd("ShaderNodeEmission"); L(col, em.inputs[0]); o = nd("ShaderNodeOutputMaterial"); L(em.outputs[0], o.inputs[0])
    MATS[name] = m; return m


AX0, AZ0, AS, PX = -0.13, -0.02, 0.36, 2048           # the painted panel's window in x-z


class Art:
    def __init__(s, base):
        s.f = cairo.ImageSurface(cairo.FORMAT_RGB24, PX, PX); s.c = c = cairo.Context(s.f); s.col(base); c.paint()
        c.translate(-AX0 / AS * PX, PX + AZ0 / AS * PX); c.scale(PX / AS, -PX / AS); c.set_line_cap(1); c.set_line_join(1)
    def col(s, h, a=1): s.c.set_source_rgba(*[int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)], a)
    def path(s, L, close=True):
        s.c.new_path(); [s.c.line_to(p[0], p[1]) for p in L]
        if close: s.c.close_path()
    def fill(s, L, h, a=1): s.path(L); s.col(h, a); s.c.fill()
    def line(s, L, w, h, a=1): s.path(L, False); s.col(h, a); s.c.set_line_width(w); s.c.stroke()
    def strokes(s, L, cols, n, ln, w, ang, a=.35, seed=1):
        """Brush marks clipped to a shape."""
        r = random.Random(seed); s.c.save(); s.path(L); s.c.clip()
        x0, x1 = min(p[0] for p in L), max(p[0] for p in L); y0, y1 = min(p[1] for p in L), max(p[1] for p in L)
        for _ in range(n):
            x, y = r.uniform(x0, x1), r.uniform(y0, y1); t = ang + r.gauss(0, .22); l = ln * r.uniform(.4, 1.3); b = r.uniform(-.2, .2) * l
            d, q = Vector((math.cos(t), math.sin(t))), Vector((-math.sin(t), math.cos(t))); p = Vector((x, y))
            m = p + q * b; s.path([p - d * l / 2 + q * w * .1, m + q * w * r.uniform(.4, 1) , p + d * l / 2, m - q * w * .5]); s.col(r.choice(cols), a * r.uniform(.5, 1)); s.c.fill()
        s.c.restore()
    def save(s, n): p = os.path.join(TMP, n + ".png"); s.f.write_to_png(p); return p


# ---------------------------------------------------------------- the shared shapes
def axe(chips):
    cut = [ice(*p) for p in bez((-.050, .046), (.075, -.040), (.262, .060), 44)]
    top = smooth([(*ice(.262, .060), 1), ice(.205, .062), ice(.150, .083), ice(.100, .120), (*ice(.052, .178), 1),
                  (*ice(-.044, .188), 1), ice(-.040, .125), ice(-.041, .080), (*ice(-.050, .046), 1)], 7, False)
    for t, w, d in chips:                       # bites out of the cutting edge
        for i, p in enumerate(cut):
            k = 1 - abs(i / 44 - t) / w
            if k > 0: cut[i] = p + N_ * d * k
    return cut + top[1:-1], cut, top


def band(cut, d):          # the cutting bevel's inner line
    m = len(cut) - 1
    return [p + N_ * d * math.sin(math.pi * min(1, max(0, i / m))) ** .55 for i, p in enumerate(cut)]


HEAD = [(-.40, .20, 1), (-.16, .27), (.0, .37), (.13, .37), (.22, .25), (.40, .215), (.56, .23), (.68, .27), (.80, .20), (.86, .07), (.83, -.09, 1), (.76, .015, 1),
        (.66, -.005), (.60, -.075, 1), (.54, .0), (.40, -.02), (.34, -.08, 1), (.28, -.035), (.14, -.10), (.28, -.20), (.40, -.215), (.47, -.13, 1), (.51, -.24), (.60, -.26), (.68, -.16, 1),
        (.72, -.28), (.66, -.37), (.45, -.375), (.20, -.38), (.10, -.48, 1), (.03, -.36), (-.12, -.44, 1), (-.16, -.27), (-.40, -.20, 1)]
HA = math.radians(-74); HS = .150
A_, B_ = Vector((math.cos(HA), math.sin(HA))), Vector((-math.sin(HA), math.cos(HA)))
HO = Vector((0, .285))


def hd(a, b): return HO + (A_ * a + B_ * b) * HS


def head(mat, art_y=.027):
    L = smooth([(*hd(p[0], p[1]), 1) if len(p) > 2 else tuple(hd(*p[:2])) for p in HEAD], 3)
    return L, pillow(L, lambda p: .004 + art_y * (1 - (1 - min(1, polyd(p, L) / .022)) ** 2) ** .5, mat, .0075)


def horn3(a, b, c, r, mat, n=8, seg=8):
    return tube(bez(a, b, c, n), lambda t: r * (1 - t) ** .8 + .0006, mat, seg)


def h3(a, b, y): p = hd(a, b); return (p.x, y, p.y)


# ---------------------------------------------------------------- Realm
def realm():
    L, cut, top = axe([]); bv = band(cut, .036)
    a = Art("8fa0b8"); a.strokes(L, ["6f819c", "b9c8da", "7d8fab", "a7b8ce"], 260, .06, .006, -SL, .45, 3)
    inner = [p for p in smooth([ice(.012, .150), ice(.050, .150), ice(.092, .108), ice(.150, .070), ice(.200, .052), ice(.150, .036), ice(.075, .026), ice(.020, .040), ice(.004, .080)], 8)]
    a.fill(inner, "1f4fa0"); a.strokes(inner, ["17408a", "2f6cc4", "2459b0", "3b7fd6"], 160, .04, .005, -SL, .5, 5)
    for p0, p1, p2, w in (((.022, .160), (.004, .085), (.036, .044), .010), ((.036, .160), (.040, .085), (.088, .034), .012), ((.050, .150), (.070, .078), (.150, .044), .011),
                          ((.034, .112), (.046, .066), (.060, .038), .006), ((.066, .104), (.084, .068), (.118, .038), .006)):      # tongues of dragonfire from its mouth
        m = [ice(*q) for q in bez(p0, p1, p2, 24)]
        def tongue(k, u0=0): 
            U, D = [], []
            for i in range(u0, 25):
                d = (m[min(i + 1, 24)] - m[max(i - 1, 0)]).normalized(); n = Vector((-d.y, d.x)); t = i / 24; h = w * k * (math.sin(math.pi * min(1, t * .62 + .32)) ** 1.3)
                q = m[i] + n * .0045 * math.sin(t * 7); U.append(q + n * h); D.append(q - n * h)
            return U + D[::-1]
        a.fill(tongue(1.0), "7d4711"); a.fill(tongue(.80), "e09a30"); a.fill(tongue(.42, 3), "ffe486")
    a.line(inner + inner[:1], .0085, "7a4c17"); a.line(inner + inner[:1], .0058, "d99c37"); a.line([p + N_ * .0012 for p in inner], .0016, "ffe08c", .9)
    e = cut + bv[::-1]; a.fill(e, "c9d6e4"); a.strokes(e, ["ffffff", "a9bacd", "dfe8f1"], 150, .03, .004, math.pi / 2 - SL, .6, 8)
    a.line(bv, .0028, "56657e"); a.line([p - N_ * .0024 for p in bv], .0016, "ffffff", .9); a.line(cut, .0050, "ffffff", .95)
    a.line(top, .010, "8b5a1d"); a.line(top, .0065, "e0a63e")
    paint("blade", "", "888888", "ffffff", img=a.save("rb"), edge=.55, ao=.7)
    paint("gold", "a8691f", "d99b36", "ffe79a", 45, (1, 1, .6)); paint("steel", "7688a4", "a3b3c9", "eef5fb", 60, (1, 1, .12))
    paint("blue", "17397c", "2558ab", "6ea3e6", 60, (1, 1, .5)); paint("white", "b9bfcc", "e4e7ec", "ffffff", 50, (1, 1, .12))
    paint("grip", "17397c", "2a5fb6", "78abea", 60, (1, 1, .5), seam=(.674, .164 / 8)); paint("horn", "a98a5c", "e0cda0", "fff6da", 80, (1, 1, 1)); paint("orb", "0f4fae", "2f8df0", "bdeaff", 30, (1, 1, 1), ao=.35)
    paint("eye", "", "", "", glow=1); nt = MATS["eye"].node_tree
    # head art: scales, mouth, brow
    hL, _ = [smooth([(*hd(p[0], p[1]), 1) if len(p) > 2 else tuple(hd(*p[:2])) for p in HEAD], 3), 0]
    g = Art("d3952f"); g.strokes(hL, ["b87722", "eab850", "c78628"], 220, .03, .005, HA, .5, 11); headart(g, hL, "8a5319", "ffe695", "a86a1d")
    for w, c in ((1.0, "7a4614"), (.80, "2a140a")): g.fill([hd(.135 + .080 * w * math.cos(t / 3), .165 + .056 * w * math.sin(t / 3)) for t in range(19)], c)
    paint("head", "", "888888", "ffe79a", img=g.save("rh"), edge=.6, ao=.8)
    # build
    pillow(L, lambda p: max(.0011, min(.0085, .0011 + polyd(p, cut, False) * .20, .0040 + polyd(p, top, False) * .6)), "blade", .0125, [bv])
    head("head"); extras("gold", "horn")
    lathe([(R * .98, .30), (R * .98, .56)], "blue", 14)
    for i in range(9):                                         # a dragon's neck of scales, lapping down to the head
        z = .325 + i * .0262
        for k in range(6):
            t = 2 * math.pi * (k + .5 * (i % 2)) / 6; d = Vector((math.cos(t), math.sin(t), 0)); s = Vector((-d.y, d.x, 0)); c = Vector((0, 0, z)); u = Vector((0, 0, 1))
            add([c + d * R * 1.02 + u * .017, c + d * R * 1.04 + s * .0098 + u * .008, c + d * (R * 1.12) + s * .0075 - u * .006, c + d * (R * 1.30) - u * .017,
                 c + d * (R * 1.12) - s * .0075 - u * .006, c + d * R * 1.04 - s * .0098 + u * .008, c + d * R * 1.26],
                [(6, i_, (i_ + 1) % 6) for i_ in range(6)], "gold" if i % 4 == 0 else "blue", True)
    collar(.572, R * 1.42, .012, "gold"); collar(.306, R * 1.5, .012, "gold")
    lathe([(R * 1.0, .58), (R * .98, .66)], "steel", 14); collar(.664, R * 1.42, .011, "gold")
    wrap(.674, .838, R * 1.10, 8, "grip", .17); collar(.846, R * 1.48, .011, "gold")
    lathe([(R * 1.05, .852), (R * .85, .862), (R * 1.35, .874), (R * 1.1, .884)], "gold", 12)   # a dragon's foot
    ball((0, 0, .911), .0265, "orb", 2)
    for k in range(4):
        t = math.pi / 4 + k * math.pi / 2; d = Vector((math.cos(t), math.sin(t), 0)); z = Vector((0, 0, 1))
        tube(bez(d * .014 + z * .872, d * .054 + z * .895, d * .021 + z * .944, 8), lambda q: .0078 * (1 - q) ** .7 + .0008, "gold", 7)
        ball(d * .0335 + z * .899, .0072, "gold", 1)
    return .815


def headart(g, L, dk, lt, mid, skull=False):
    if not skull:
        for i in range(9):
            for j in range(9):                                # rows of scales on the neck and cheek
                p = (-.42 + i * .068, -.36 + j * .085 + (.042 if i % 2 else 0))
                if p[0] > .1 or p[1] > .28: continue
                q = [hd(p[0] + .05 * math.cos(t), p[1] + .046 * math.sin(t)) for t in [-1.7 + 3.4 * k / 10 for k in range(11)]]; g.line(q, .0015, dk, .85); g.line([v - A_ * .0014 for v in q], .0009, lt, .7)
    for a0, a1, b in ((.30, .62, .16), (.34, .56, .10)): g.line([hd(a0 + (a1 - a0) * t / 8, b + .02 * math.sin(t / 8 * 3.1)) for t in range(9)], .0015, dk, .8)
    g.line([hd(*p) for p in smooth([(.84, .06), (.66, .035), (.50, .035), (.30, .015), (.10, -.07), (-.02, -.12)], 6, False)], .0024, dk, .95)
    g.line([hd(*p) for p in smooth([(.70, -.31), (.45, -.27), (.25, -.255), (.08, -.17)], 6, False)], .0018, dk, .9)
    g.fill([hd(.72 + .030 * math.cos(t / 3), .165 + .022 * math.sin(t / 3)) for t in range(19)], "2a130c")
    for a0, b0 in ((.80, -.02), (.60, -.03), (.34, -.045), (.47, -.175), (.68, -.205)):       # teeth
        g.fill([hd(a0 + .040 * math.cos(t / 3), b0 + .055 * math.sin(t / 3)) for t in range(19)], "fff3d2", .95 if not skull else .35)


def extras(ridge, hornm, r=.0125, eye=True):
    for s in (-1, 1):
        horn3(h3(.02, .24, s * .017), h3(-.22, .62, s * .036), h3(-.78, .60, s * .040), r, hornm, 10)      # the great horns, swept back up the shaft
        horn3(h3(.02, -.24, s * .020), h3(-.12, -.42, s * .034), h3(-.36, -.44, s * .036), r * .62, hornm, 6, 7)
        tube(bez(h3(.22, .20, s * .024), h3(.10, .285, s * .032), h3(-.04, .27, s * .026), 6), lambda t: .0052 * math.sin(math.pi * (.15 + .8 * t)) + .001, ridge, 7)   # the brow
        if eye: ball(h3(.135, .175, s * .0262), .0074, "eye", 2, sc=(1, .7, 1))


# ---------------------------------------------------------------- Greenskins
def greenskins():
    L, cut, top = axe([(.17, .035, .013), (.36, .03, .008), (.60, .045, .016), (.81, .03, .010)]); bv = band(cut, .034)
    a = Art("4d4f52"); a.strokes(L, ["383a3e", "6b6e70", "5b5a55", "2f3236"], 300, .05, .007, -SL + .4, .5, 3); a.strokes(L, ["7a4424", "8d5530"], 60, .03, .007, 1.2, .35, 4)
    r = random.Random(6)
    for _ in range(34):                                        # hammer dents
        p = ice(r.uniform(-.01, .21), r.uniform(.03, .15)); q = r.uniform(.004, .009); C = [p + Vector((math.cos(t / 3), .8 * math.sin(t / 3))) * q for t in range(19)]
        a.fill(C, "2c2e31", .35); a.line(C[11:19], .0014, "8b8f90", .5)
    for s0, h0, s1, h1 in ((.030, .135, .088, .040), (.056, .140, .118, .042), (.084, .118, .148, .044)):       # three claw marks, glowing like his breath
        m = [ice(s0 + (s1 - s0) * t / 10 + .008 * math.sin(t / 10 * 3.1), h0 + (h1 - h0) * t / 10) for t in range(11)]
        def slash(w): return [p + E_ * w * math.sin(math.pi * (i + .15) / 10.3) for i, p in enumerate(m)] + [p - E_ * w * math.sin(math.pi * (i + .15) / 10.3) for i, p in reversed(list(enumerate(m)))]
        a.fill(slash(.0085), "1c1210"); a.fill(slash(.0062), "e2561a"); a.fill(slash(.0032), "ffc24a")
    e = cut + bv[::-1]; a.fill(e, "9a9fa1"); a.strokes(e, ["d5d9d8", "7c8183", "b9bdbc", "6d6f70"], 170, .03, .005, math.pi / 2 - SL, .6, 8)
    a.line(bv, .0032, "26282b"); a.line([p - N_ * .0026 for p in bv], .0015, "e4e8e6", .8); a.line(cut, .0048, "eceeec", .9)
    a.line(top, .0065, "2b2c2f"); a.line(top, .0022, "85898a", .8)
    paint("blade", "", "888888", "dfe3e2", img=a.save("gb"), edge=.6, ao=.8)
    paint("iron", "35373b", "55585c", "aeb3b4", 55, (1, 1, .5)); paint("wood", "3b2417", "68422a", "9a6b42", 60, (1, 1, .10))
    paint("rag", "8d3c14", "cc5f1d", "f39a4a", 55, (1, 1, .5)); paint("grip", "7d3410", "cc5f1d", "f7a557", 55, (1, 1, .5), seam=(.645, .193 / 8.5)); paint("leather", "3a2418", "5e3b26", "94633c", 60, (1, 1, .5))
    paint("bone", "a8926a", "dccba0", "fff8e0", 70, (1, 1, .6)); paint("horn", "2e2523", "54443d", "a28d78", 70, (1, 1, .4)); paint("green", "33521f", "567d2f", "9bc055", 60, (1, 1, .5))
    paint("eye", "", "", "", glow=1)
    hL = smooth([(*hd(p[0], p[1]), 1) if len(p) > 2 else tuple(hd(*p[:2])) for p in HEAD], 3)
    g = Art("d3c193"); g.strokes(hL, ["b39c6c", "efe3bf", "c2ac7c", "a08a5e"], 240, .03, .005, HA, .5, 11); headart(g, hL, "5a4327", "fffbe6", "b39c6c", True)
    for w, c in ((1.0, "4a3118"), (.78, "150d0c")): g.fill([hd(.135 + .085 * w * math.cos(t / 3), .165 + .068 * w * math.sin(t / 3)) for t in range(19)], c)       # the eye socket
    for k in ([(-.05, .30), (-.02, .20), (-.08, .12), (-.03, .03)], [(-.30, -.02), (-.18, .02), (-.12, -.05), (-.02, -.03)], [(.38, .20), (.40, .12), (.46, .08)]): g.line([hd(*p) for p in k], .0014, "4a3118", .9)
    paint("head", "", "888888", "fffbe6", img=g.save("gh"), edge=.6, ao=.85)
    pillow(L, lambda p: max(.0012, min(.0095, .0012 + polyd(p, cut, False) * .22, .0045 + polyd(p, top, False) * .6)), "blade", .0125, [bv])
    head("head"); extras("bone", "horn", .0135)
    bend = lambda z: .0048 * math.sin((z - .30) * 13) * (1 if .30 < z < .62 else 0)
    knot = lambda q, t, z: q * (1 + .13 * noise.noise(Vector((math.cos(t) * 1.3, math.sin(t) * 1.3, z * 16))))
    lathe([(R * 1.05, .28 + .36 * i / 22) for i in range(23)], "wood", 12, knot, cx=bend)
    wrap(.287, .342, R * 1.25, 4, "leather", .16, rough=.1, cx=bend)
    for z in (.372, .515):                                       # spiked iron bands
        c = bend(z); lathe([(R * 1.2, z - .015), (R * 1.36, z - .012), (R * 1.36, z + .012), (R * 1.2, z + .015)], "iron", 12, cx=bend)
        for k in range(5):
            t = 2 * math.pi * k / 5 + .3; d = Vector((math.cos(t), math.sin(t), 0)); o = Vector((c, 0, z)); tube([o + d * R * 1.2, o + d * R * 1.65, o + d * R * 2.25], lambda q: .0062 * (1 - q) + .0005, "iron", 6, True)
    wrap(.432, .462, R * 1.18, 2, "green", .16, rough=.1, cx=bend)
    collar(.634, R * 1.45, .012, "iron"); wrap(.645, .838, R * 1.12, 8.5, "grip", .20, rough=.08)
    collar(.846, R * 1.55, .013, "iron")
    # the butt: a fist of horns round an iron spike
    lathe([(R * 1.25, .855), (R * 1.5, .872), (R * .9, .888), (R * .55, .92), (.0008, .952)], "iron", 6, flat=True)
    for k in range(4):
        t = k * math.pi / 2; d = Vector((math.cos(t), math.sin(t), 0)); z = Vector((0, 0, 1)); horn3(d * .017 + z * .868, d * .062 + z * .868, d * .044 + z * .926, .0092, "bone", 8, 7)
    # fangs on a cord from the grip's collar
    for x, y, l in ((-.030, .012, .085), (-.024, -.017, .058)):
        tube([(-.017, y * .5, .637), (x, y, .622), (x - .002, y, .637 - l)], lambda q: .0022, "leather", 5); z0 = .637 - l
        ball((x - .002, y, z0), .0052, "green", 1); horn3((x - .002, y, z0 + .002), (x - .012, y, z0 - .022), (x + .006, y, z0 - .046), .0082, "bone", 7, 7)
    return .815


# ---------------------------------------------------------------- bake and save
def finish(key, hand):
    sc = bpy.context.scene
    eye = MATS["eye"].node_tree; em = next(n for n in eye.nodes if n.type == "EMISSION")
    for l in list(em.inputs[0].links): eye.links.remove(l)
    em.inputs[0].default_value = lin("ff7a12" if key == "greenskins" else "5fd0ff")
    bpy.ops.object.select_all(action="DESELECT")
    for o in PARTS: o.select_set(True)
    ob = bpy.context.view_layer.objects.active = PARTS[0]; bpy.ops.object.join(); me = ob.data
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.quads_convert_to_tris()
    bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=.003, area_weight=.3); bpy.ops.object.mode_set(mode="OBJECT")
    img = bpy.data.images.new("Image_0", 1024, 1024)
    for m in me.materials:
        n = m.node_tree.nodes.new("ShaderNodeTexImage"); n.image = img; m.node_tree.nodes.active = n
    sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 24; sc.render.bake.margin = 6
    sc.view_settings.view_transform = "Standard"; bpy.ops.object.bake(type="EMIT")
    img.filepath_raw = os.path.join(TMP, key + ".png"); img.file_format = "PNG"; img.save()
    im2 = bpy.data.images.load(img.filepath_raw)
    f = bpy.data.materials.new("Material_0"); f.use_nodes = True; b = next(n for n in f.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    t = f.node_tree.nodes.new("ShaderNodeTexImage"); t.image = im2; f.node_tree.links.new(t.outputs[0], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = .8; b.inputs["Metallic"].default_value = 0
    me.materials.clear(); me.materials.append(f)
    for p in me.polygons: p.material_index = 0
    z0 = min(v.co.z for v in me.vertices)
    for v in me.vertices: v.co.z -= z0
    ob.name = me.name = "geometry_0"
    for k, v in dict(fb_hand_z=hand - z0, fb_bend_z=.175 - z0, fb_guard_w=.25, fb_shaft_x=0., fb_shaft_y=0., fb_fit_ice=1.).items(): ob[k] = float(v)
    path = os.path.join(OUT, key + "_dragon_stick.glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_extras=True, export_image_format="JPEG", export_jpeg_quality=90)
    sys.path.insert(0, os.path.join(os.getcwd(), "tools", "skaters"))
    try:
        import glb_jpeg_fix; glb_jpeg_fix.fix(path)      # Blender 5.3's colour profile, which Godot 4.7 can't read (#102)
    except ImportError: print("glb_jpeg_fix not found: run from the repo root")
    print("STICK", path, len(me.polygons), "triangles", os.path.getsize(path), "bytes")


for who in WHO:
    bpy.ops.wm.read_factory_settings(use_empty=True); PARTS.clear(); MATS.clear()
    finish(who, {"realm": realm, "greenskins": greenskins}[who]())
