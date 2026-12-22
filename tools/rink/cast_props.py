"""The things the arenas' own characters have (#487, scripts/view/arena_cast.gd), modelled in background Blender:

    blender -b --factory-startup --python tools/rink/cast_props.py -- <paint.png> <out folder>

Run by tools/rink/cast_assets.py, which paints paint.png (PAINT below says what is where on it). Writes
  drum.glb     the castle's war drum: a great hide drum in a cradle, tipped toward the ice, on a timber stage two steps of
               the stands deep. The drummer stands at the origin and faces the drum (+z in Godot)
  src/mallet.glb   one of his two mallets (skinned to his hands by build_patron.py --cast=drummer)
  src/staff.glb    the elven bearers' staff: a silver crook with a lantern hanging from it (--cast=bearer)
  dragon.glb   the dragon over the castle: vertex colours, wings flat; the game's shader beats them (ArenaCast.DRAGON_SHADER)
Characters face -y in Blender, z is up.
"""
import bpy, math, os, sys
from mathutils import Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:]
PAINT_PNG, OUT = os.path.abspath(argv[0]), os.path.abspath(argv[1])
# regions of paint.png, 0..1 from its top left: x0, y0, x1, y1
PAINT = {"wood": (0, 0, .5, .5), "hide": (.5, 0, 1, .5), "rope": (0, .5, .25, .75), "iron": (.25, .5, .5, .75),
         "glass": (.5, .5, .75, .75), "silver": (.75, .5, 1, .75), "band": (0, .75, .5, 1), "plank": (.5, .75, 1, 1)}
# the drum, shared with build_patron.py's drummer poses: the head's middle, its radius, its tip toward the ice (degrees)
DRUM_AT, DRUM_R, DRUM_TIP = Vector((0, -1.62, 1.22)), 0.98, 24.0


class Mesh:
    def __init__(self):
        self.v, self.f, self.uv, self.col = [], [], [], []

    def quad(self, pts, uvs=None, col=None):
        i = len(self.v)
        self.v.extend(Vector(p) for p in pts)
        self.f.append(tuple(range(i, i + len(pts))))
        self.uv.append(uvs or [(0, 0)] * len(pts))
        self.col.append(col or (1, 1, 1))

    def grid(self, P, nu, nv, tex, M=None, col=None):
        """P(i, j) over nu x nv cells, smooth: the corners are shared. tex: a PAINT region or a function (i, j) -> uv."""
        b = len(self.v)
        for j in range(nv + 1):
            for i in range(nu + 1):
                p = Vector(P(i, j))
                self.v.append(M @ p if M else p)

        def t(i, j):
            if callable(tex):
                return tex(i, j)
            return at(tex, 1 - abs(1 - 2 * (i / nu * 2 % 1)) if nu > 6 else i / nu, j / nv)

        for j in range(nv):
            for i in range(nu):
                q = (i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)
                self.f.append(tuple(b + y * (nu + 1) + x for x, y in q))
                self.uv.append([t(*c) for c in q])
                self.col.append(col(i, j) if callable(col) else (col or (1, 1, 1)))

    def lathe(self, prof, tex, M=None, n=20, col=None):
        """prof: [(radius, z)] from the bottom up, round z."""
        self.grid(lambda i, j: (math.cos(math.tau * i / n) * prof[j][0], math.sin(math.tau * i / n) * prof[j][0], prof[j][1]),
                  n, len(prof) - 1, tex, M, col)

    def tube(self, path, r, tex, n=8, col=None):
        """A round bar along a path of points; r: one radius or one a point."""
        path = [Vector(p) for p in path]
        rs = r if isinstance(r, (list, tuple)) else [r] * len(path)
        fr = []
        for k, p in enumerate(path):
            d = (path[min(k + 1, len(path) - 1)] - path[max(k - 1, 0)]).normalized()
            x = (Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))).cross(d).normalized()
            if fr and x.dot(fr[-1][0]) < 0:
                x = -x
            fr.append((x, d.cross(x)))
        self.grid(lambda i, j: path[j] + (fr[j][0] * math.cos(math.tau * i / n) + fr[j][1] * math.sin(math.tau * i / n)) * rs[j],
                  n, len(path) - 1, tex, None, col)

    def box(self, lo, hi, tex, M=None, col=None, scale=1.0):
        lo, hi = Vector(lo), Vector(hi)
        for a in range(3):
            b, c = (a + 1) % 3, (a + 2) % 3
            if hi[b] - lo[b] < hi[c] - lo[c]:
                b, c = c, b
            for s in (0, 1):
                pts, uvs = [], []
                for x, y in ((0, 0), (1, 0), (1, 1), (0, 1)):
                    p = Vector((0, 0, 0))
                    p[a] = (lo, hi)[s][a]
                    p[b] = (lo, hi)[x][b]
                    p[c] = (lo, hi)[y][c]
                    pts.append(M @ p if M else p)
                    uvs.append(at(tex, min(y * (hi[c] - lo[c]) * scale, 1), min(x * (hi[b] - lo[b]) * 0.5 * scale, 1)))
                self.quad(pts, uvs, col)

    def save(self, name, mat, colours=False):
        me = bpy.data.meshes.new(name)
        me.from_pydata(self.v, [], self.f)
        lay = me.uv_layers.new(name="UVMap")
        for p, t in zip(me.polygons, self.uv):
            p.use_smooth = True
            for li, uv in zip(p.loop_indices, t):
                lay.data[li].uv = uv
        if colours:
            ca = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
            for p, c in zip(me.polygons, self.col):
                for li in p.loop_indices:
                    ca.data[li].color = (*c, 1.0)
            me.color_attributes.active_color = ca
        me.materials.append(mat)
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        bpy.context.view_layer.objects.active = ob
        ob.select_set(True)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.remove_doubles(threshold=1e-5, use_sharp_edge_from_normals=False)
        if not colours:                         # (the dragon's wings are one skin, seen from both sides)
            bpy.ops.mesh.normals_make_consistent(inside=False)
        bpy.ops.object.mode_set(mode="OBJECT")
        me.shade_auto_smooth(angle=math.radians(40)) if hasattr(me, "shade_auto_smooth") else None
        if hasattr(bpy.ops.object, "shade_smooth_by_angle"):
            bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40))
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", use_selection=True,
                                  export_animations=False, export_image_format="JPEG", export_jpeg_quality=88,
                                  export_vertex_color="ACTIVE" if colours else "NONE", export_all_vertex_colors=False)
        print("PROP %s: %d triangles" % (name, sum(len(p.vertices) - 2 for p in me.polygons)))
        bpy.data.objects.remove(ob, do_unlink=True)


def at(region, u, v):
    x0, y0, x1, y1 = PAINT[region]
    m = 0.012
    return (x0 + m + (x1 - x0 - 2 * m) * u, 1 - (y0 + m + (y1 - y0 - 2 * m) * v))


def material(name, png=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Roughness"].default_value = 0.85
    if png:
        t = m.node_tree.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(png, check_existing=True)
        m.node_tree.links.new(t.outputs["Color"], b.inputs["Base Color"])
    else:
        c = m.node_tree.nodes.new("ShaderNodeVertexColor")
        c.layer_name = "Color"
        m.node_tree.links.new(c.outputs["Color"], b.inputs["Base Color"])
    return m


def drum():
    g = Mesh()
    M = Matrix.Translation(DRUM_AT) @ Matrix.Rotation(math.radians(DRUM_TIP), 4, "X")     # tipped toward -y, the ice
    R = DRUM_R
    # the head: its emblem's middle on the axis
    g.grid(lambda i, j: (math.cos(math.tau * i / 28) * R * j / 4, math.sin(math.tau * i / 28) * R * j / 4, -0.015 * (1 - j / 4)),
           28, 4, lambda i, j: at("hide", .5 + .47 * j / 4 * math.cos(math.tau * i / 28), .5 - .47 * j / 4 * math.sin(math.tau * i / 28)), M)
    g.lathe([(R, -.02), (R + .07, -.03), (R + .085, .01), (R + .05, .05), (R - .015, .035), (R - .03, -.01)], "rope", M, 28)
    # the shell: a deep belly drawn in to its foot, a painted band round its shoulder
    g.lathe([(.42, -1.02), (.62, -.94), (.83, -.72), (.95, -.46)], "wood", M, 28)
    g.lathe([(.95, -.46), (1.0, -.33), (R + .015, -.16)], "band", M, 28)
    g.lathe([(R + .015, -.16), (R, 0)], "wood", M, 28)
    # the ropes that hold the head: a zigzag down the shell
    n = 14
    for k in range(n):
        a, b, c = (math.tau * (k + d) / n for d in (0, .5, 1))
        for p, q in ((a, b), (b, c)):
            hi, lo = (p, q) if p in (a, c) else (q, p)
            pts = [(math.cos(hi) * (R + .06), math.sin(hi) * (R + .06), -.02), None, (math.cos(lo) * .97, math.sin(lo) * .97, -.5)]
            m = (hi + lo) / 2
            pts[1] = (math.cos(m) * 1.035, math.sin(m) * 1.035, -.27)
            g.tube([M @ Vector(x) for x in pts], .017, "rope", 4)
    # the cradle: two crossed frames either side
    for s in (-1, 1):
        for d in (-1, 1):
            g.tube([(s * .98, DRUM_AT.y - d * .72, 0), (s * 1.03, DRUM_AT.y, .52), (s * 1.0, DRUM_AT.y + d * .62, .95)], .075, "wood", 6)
        g.box((s * 1.06 - .1, DRUM_AT.y - .9, 0), (s * 1.06 + .1, DRUM_AT.y + .8, .13), "wood")
    g.box((-1.0, DRUM_AT.y - .1, .1), (1.0, DRUM_AT.y + .12, .26), "wood")
    # the stage: planks along the ice, a boarded front, corner posts (it stands on the stands' steps)
    w, y0, y1 = 1.9, -2.85, .75
    n = 9
    for k in range(n):
        a = y0 + (y1 - y0) * k / n
        g.box((-w, a + .012, -.09), (w, a + (y1 - y0) / n - .012, 0), "plank")
    for k in range(10):
        a = -w + 2 * w * k / 10
        g.box((a + .012, y0 + .05, -1.35), (a + 2 * w / 10 - .012, y0 + .11, -.1), "plank")
    for s in (-1, 1):
        g.box((s * w - .02, y0 + .06, -1.35), (s * w + .02, y1, -.1), "wood")
        g.box((s * (w - .06) - .1, y0 - .04, -1.35), (s * (w - .06) + .1, y0 + .16, .2), "wood")
    g.box((-w, y0 - .02, -.2), (w, y0 + .06, -.02), "wood")
    g.save("drum", material("paint", PAINT_PNG))


def mallet():
    g = Mesh()
    g.lathe([(0, -.42), (.035, -.41), (.04, -.36), (.026, -.33), (.024, .24)], "wood", None, 8)
    g.lathe([(.03, .2), (.12, .24), (.165, .33), (.16, .43), (.1, .51), (0, .54)], "silver", None, 12)
    g.lathe([(.034, .18), (.05, .2), (.034, .24)], "band", None, 8)
    g.save("src/mallet", material("paint", PAINT_PNG))


STAFF_H = 2.5


def staff():
    g = Mesh()
    H = STAFF_H
    # up from its foot, then a crook over toward -y (the way the bearer walks) curling in
    g.tube([(0, 0, 0), (0, 0, .9), (0, 0, 1.7), (0, 0, H - .32)], [.02, .024, .022, .02], "silver", 7)
    crook = []
    for k in range(13):
        a = math.radians(180 - 235 * k / 12)
        r = .24 - .05 * k / 12
        crook.append((0, -.24 - math.cos(a) * r, H - .3 + math.sin(a) * r * 1.15))
    g.tube(crook, [.02 - .009 * k / 12 for k in range(13)], "silver", 6)
    g.lathe([(.02, 0), (.045, .03), (.02, .07)], "silver", Matrix.Translation((0, 0, H - .42)), 8)
    g.lathe([(.02, 0), (.04, .02), (.02, .05)], "silver", Matrix.Translation((0, 0, 1.0)), 8)
    # the lantern: a six-sided glass drop in silver leaves, hanging from the crook
    y, top = -.36, H - .2
    L = Matrix.Translation((0, y, top - .62))
    g.tube([(0, y, top + .04), (0, y, top - .1)], .007, "silver", 4)
    g.lathe([(.0, .53), (.03, .5), (.05, .46), (.16, .40), (.175, .375)], "silver", L, 6)
    g.lathe([(.13, .38), (.15, .26), (.12, .12), (.07, .05)], "glass", L, 6)
    g.lathe([(.08, .06), (.05, .02), (.0, -.05)], "silver", L, 6)
    for k in range(6):
        a = math.tau * k / 6
        c, s = math.cos(a), math.sin(a)
        g.tube([L @ Vector((c * r, s * r, z)) for r, z in ((.17, .38), (.165, .26), (.133, .12), (.07, .03))], .011, "silver", 4)
    g.save("src/staff", material("paint", PAINT_PNG))


def dragon():
    g = Mesh()
    back, belly = (.030, .026, .040), (.085, .060, .058)
    skin, bone = (.105, .040, .040), (.040, .028, .036)
    horn = (.15, .12, .11)

    def loft(rings, n=10):
        """rings: (y, z, half width, half height); a slightly keeled section."""
        def P(i, j):
            y, z, w, h = rings[j]
            a = math.tau * i / n
            s = math.sin(a)
            return (math.cos(a) * w, y, z + s * h * (1.12 if s > 0 else .9))
        g.grid(P, n, len(rings) - 1, "iron", None, lambda i, j: belly if math.sin(math.tau * (i + .5) / n) < -.45 else back)

    # neck in a long low S, deep chest, waist, and a tail as long as the rest of it
    loft([(-8.9, 1.55, .30, .34), (-8.2, 1.55, .36, .42), (-7.2, 1.25, .40, .46), (-6.0, .85, .48, .55), (-4.8, .5, .66, .75),
          (-3.6, .3, .95, 1.05), (-2.2, .2, 1.18, 1.3), (-.6, .15, 1.12, 1.2), (1.0, .1, .92, .98), (2.6, .1, .74, .76),
          (4.4, .1, .54, .55), (6.6, .05, .38, .38), (9.0, .0, .25, .25), (11.4, .0, .14, .14), (13.2, .0, .05, .05)])
    # the head: a long wedge, the brow stepped up from the snout; the jaw under it
    loft([(-11.4, 1.32, .06, .06), (-11.2, 1.36, .20, .15), (-10.5, 1.45, .26, .19), (-9.9, 1.58, .36, .30), (-9.3, 1.62, .42, .38),
          (-8.7, 1.58, .32, .34)], 8)
    loft([(-11.0, 1.15, .05, .04), (-10.8, 1.15, .14, .08), (-9.9, 1.2, .24, .13), (-9.0, 1.35, .28, .2)], 6)
    for s in (-1, 1):
        # two horns swept back, and a fan of three spines at the jaw: its own outline from below
        g.tube([(s * .25, -9.2, 1.9), (s * .42, -8.4, 2.25), (s * .52, -7.5, 2.35), (s * .5, -6.7, 2.2)], [.13, .11, .07, .015], "iron", 6, horn)
        for k, (dx, dy) in enumerate(((.95, 1.0), (.8, 1.55), (.45, 1.9))):
            a, b = Vector((s * .32, -9.3 + .15 * k, 1.35)), Vector((s * (.32 + dx), -9.3 + dy, 1.3 - .1 * k))
            g.tube([a, b], [.05, .01], "iron", 4, horn)
            if k:
                g.quad([a, was, b, b], None, skin)
            was = b
        # the legs drawn up: thigh along the belly, foot trailing by the tail; the arms under the chest
        g.tube([(s * .75, 1.2, -.3), (s * 1.05, 2.3, -.75), (s * .7, 3.6, -.55), (s * .62, 4.9, -.75)], [.42, .36, .2, .1], "iron", 7, back)
        g.tube([(s * .62, 4.8, -.72), (s * .75, 5.6, -.9)], [.17, .03], "iron", 5, horn)
        g.tube([(s * .85, -3.0, -.5), (s * 1.05, -2.0, -1.05), (s * .8, -3.1, -1.25), (s * .75, -3.7, -1.35)], [.3, .22, .14, .04], "iron", 6, back)
        # the tail's fin: a swallow's fork
        t = Vector((0, 10.6, .02))
        for tip, notch in ((Vector((s * 1.75, 14.6, 0)), Vector((0, 12.9, 0))),):
            g.tube([t, t.lerp(tip, .5) + Vector((s * .22, -.25, 0)), tip], [.09, .06, .01], "iron", 4, bone)
            g.quad([t, t.lerp(tip, .5) + Vector((s * .22, -.25, 0)), tip, notch], None, skin)
        # the wing: shoulder, elbow, wrist, four long fingers, the skin between them cut in deep scallops
        S, E, W = Vector((s * .8, -2.6, .85)), Vector((s * 3.7, -1.5, 1.25)), Vector((s * 6.0, -4.3, 1.35))
        tips = [Vector((s * 13.0, -2.0, .8)), Vector((s * 11.6, 2.3, .7)), Vector((s * 8.4, 4.4, .75)), Vector((s * 5.0, 4.5, .85))]
        root = Vector((s * .75, 2.6, .55))
        g.tube([S, S.lerp(E, .5) + Vector((0, .1, .05)), E], [.42, .33, .24], "iron", 7, back)
        g.tube([E, E.lerp(W, .5), W], [.24, .2, .17], "iron", 7, back)
        g.tube([W, W + Vector((s * .15, -.6, .1)), W + Vector((s * -.1, -1.1, 0))], [.12, .08, .01], "iron", 5, horn)
        for k, T in enumerate(tips):
            bow = Vector((s * .35, -.55 + .12 * k, .12)) * (1 - .15 * k)
            g.tube([W, W.lerp(T, .35) + bow, W.lerp(T, .7) + bow * .8, T], [.15, .11, .07, .015], "iron", 5, bone)

        def patch(A, B, C, D, cut, nu=5, nv=5):
            """The skin between the edges A->B and C->D, its far side (B to D) scalloped."""
            def P(i, j):
                r, q = i / nu, j / nv
                a, c = A.lerp(B, q), C.lerp(D, q)
                m = a.lerp(c, r)
                back_ = (A.lerp(C, r) - m)
                return m + back_ * (cut * 4 * r * (1 - r) * q * q)
            g.grid(P, nu, nv, "iron", None, lambda i, j: tuple(x * (1.0 - .25 * j / nv) for x in skin))

        for k in range(3):
            patch(W, tips[k], W, tips[k + 1], .3)
        patch(E, root, W, tips[3], .2)
        g.quad([S, E, root, root], None, skin)
        g.quad([S, S.lerp(W, .5) + Vector((0, .35, 0)), W, E], None, skin)
    # a ridge of spines down the neck and back
    for k in range(17):
        y = -8.4 + k * .82
        rows = [(-8.9, 1.55 + .38), (-7.2, 1.25 + .5), (-4.8, .5 + .84), (-2.2, .2 + 1.45), (1.0, .1 + 1.1), (4.4, .1 + .6), (6.6, .47)]
        for (a, za), (b, zb) in zip(rows, rows[1:]):
            if a <= y <= b:
                z = za + (zb - za) * (y - a) / (b - a) - .08
        h = .62 * math.sin(math.pi * (k + 2) / 20)
        g.quad([(0, y - .3, z), (0, y + .35, z - .02), (0, y + .6, z + h), (0, y + .6, z + h)], None, bone)
    g.save("dragon", material("dragon"), True)


if __name__ == "__main__":
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    os.makedirs(OUT, exist_ok=True)
    drum()
    mallet()
    staff()
    dragon()
