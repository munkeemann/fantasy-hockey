"""Low-poly bodies and sticks modelled in code (#501, Sean: "a whole new model for her that is a fantasy, a bit cartoony, and
low poly"): hard flat facets in solid colours, the opposite of body_kit.py's soft painted shapes. One script a model
(make_<name>_lowpoly.py) puts pieces into a Low; this module colours, weights and saves them.

    blender -b --factory-startup --python tools/skaters/make_<name>_lowpoly.py

How: a piece is points and faces with a colour a face and bone weights a point. Every triangle ends up one flat colour
(its piece's, a touch lighter facing up and a hair uneven, so the facets read), kept as one square of a small texture its
three corners all point into: so team_shade.py's uniforms and the skater build take it like any painted body.
`on_rig` puts the pieces on another character's own skeleton (its GLB in assets/characters), so a new model keeps that
one's size, joints and clips.

Space: metres, z up, facing -y, its left is +x (Blender's side of build_skater.py).
"""
import bpy, bmesh, math, os, sys
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
TEAM = "fb_team"              # a stick's colour that is the team's own: that material, which the game tints (#503)
CELL, SIDE = 16, 1024        # a colour's square and the texture, in pixels (a JPEG's blocks are 16 wide: no bleeding)


def V(*a):
    return np.array(a, dtype=float)


def unit(v):
    v = np.asarray(v, dtype=float)
    return v / max(1e-9, float(np.linalg.norm(v)))


def step(a, b, x):
    """0 at a, 1 at b, smooth between (a may be the larger)."""
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def rgb(h):
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])


def ring(c, u, v, ru, rv, n, turn=0.0):
    """n points round c in the plane of u and v, half-widths ru and rv; turn: the first one's angle, in steps."""
    c, u, v = V(*c), unit(u), unit(v)
    return [c + u * ru * math.cos(a) + v * rv * math.sin(a) for a in ((i + turn) * 2 * math.pi / n for i in range(n))]


class Low:
    def __init__(self, name, seed=3):
        self.name = name
        self.co, self.w, self.tris, self.cols, self.string, self.team = [], [], [], [], [], []
        self.rng = np.random.default_rng(seed)

    # ------------------------------------------------------------ pieces
    def add(self, pts, faces, col, w, away=None, rough=1.0):
        """col: a hex colour or a function (face number, middle, normal) -> one. w: a bone, or a function point -> {bone: w}.
        away: for an open piece, the point its faces look away from (a closed one sorts its own out). rough: how uneven its facets are."""
        bm = bmesh.new()
        vs = [bm.verts.new(p) for p in pts]
        tag = bm.faces.layers.int.new("f")
        for i, f in enumerate(faces):
            f = [vs[j] for k, j in enumerate(f) if j != f[k - 1]]
            if len(f) > 2:
                bm.faces.new(f)[tag] = i
        if away is None:
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            if bm.calc_volume(signed=True) < 0:
                bmesh.ops.reverse_faces(bm, faces=bm.faces)
        bm.normal_update()
        if away is not None:
            a = Vector(away)
            bmesh.ops.reverse_faces(bm, faces=[f for f in bm.faces if f.normal.dot(f.calc_center_median() - a) < 0])
        bmesh.ops.triangulate(bm, faces=bm.faces, quad_method="BEAUTY")
        bm.normal_update()
        bm.verts.index_update()
        at = len(self.co)
        for v in bm.verts:
            self.co.append(tuple(v.co))
            self.w.append({w: 1.0} if isinstance(w, str) else w(V(*v.co)))
        for f in bm.faces:
            m, n = f.calc_center_median(), f.normal
            c = col if isinstance(col, str) else col(f[tag], V(*m), V(*n))
            self.team.append(c == TEAM)
            c = rgb("ffffff" if c == TEAM else c)
            k = 1 + .13 * n.z - .03 + rough * .055 * self.rng.uniform(-1, 1)      # light from above, no two facets quite alike
            c = c * k * (V(1, 1, 1) if k >= 1 else V(.98, .99, 1.03))
            self.tris.append(tuple(at + v.index for v in f.verts))
            self.cols.append(np.clip(c, 0, 1))
            self.string.append(False)
        bm.free()

    def loft(self, rings, col, w, caps=(True, True), away=None, rough=1.0):
        """A skin over rings of as many points each. col may also be a list, one colour a band (the caps take the ends')."""
        n = len(rings[0])
        pts = [p for r in rings for p in r]
        faces, band = [], []
        for i in range(len(rings) - 1):
            for j in range(n):
                k = (j + 1) % n
                faces.append((i * n + j, i * n + k, (i + 1) * n + k, (i + 1) * n + j))
                band.append(i)
        if caps[0]:
            faces.append(tuple(range(n)))
            band.append(0)
        if caps[1]:
            faces.append(tuple(range((len(rings) - 1) * n, len(rings) * n)))
            band.append(len(rings) - 2)
        c = col if not isinstance(col, (list, tuple)) else (lambda f, m, nn: col[band[f]])
        self.add(pts, faces, c, w, away, rough)

    def tube(self, path, col, w, n=6, turn=0.5, side=(0, -1, 0), caps=(True, True), rough=1.0):
        """A tube along rows (x, y, z, r[, r2]): r along `side`, r2 across it."""
        rings = []
        P = [V(*p[:3]) for p in path]
        for i, p in enumerate(path):
            d = unit(P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)])
            u = unit(V(*side) - d * float(V(*side) @ d))
            rings.append(ring(P[i], u, np.cross(d, u), p[3], p[4] if len(p) > 4 else p[3], n, turn))
        self.loft(rings, col, w, caps, None, rough)

    def cloth(self, grid, thick, out, lining, w, wrap=False, rough=1.0):
        """A sheet with two sides: grid[row][column] the outside, thick(row, column) -> the way to its inside."""
        R, C = len(grid), len(grid[0])
        top = [V(*p) for r in grid for p in r]
        pts = top + [top[r * C + c] + V(*thick(r, c)) for r in range(R) for c in range(C)]
        faces, kind = [], []
        span = C if wrap else C - 1
        for r in range(R - 1):
            for c in range(span):
                d = (c + 1) % C
                q = (r * C + c, r * C + d, (r + 1) * C + d, (r + 1) * C + c)
                faces += [q, tuple(i + R * C for i in reversed(q))]
                kind += [(0, r, c), (1, r, c)]
        rim = [(0, c, 0, (c + 1) % C) for c in range(span)] + [(R - 1, c, R - 1, (c + 1) % C) for c in range(span)]
        rim += [] if wrap else [(r, k, r + 1, k) for r in range(R - 1) for k in (0, C - 1)]
        for a, b, c, d in rim:
            i, j = a * C + b, c * C + d
            faces.append((i, j, j + R * C, i + R * C))
            kind.append((2, a, b))
        col = lambda f, m, n: lining if kind[f][0] == 1 else (out if isinstance(out, str) else out(*kind[f][1:]))
        self.add(pts, faces, col, w, None, rough)

    def gem(self, c, r, col, w, n=5, axis=(0, 0, 1), side=(0, -1, 0)):
        """A bead: two points and a ring between them; r: (along the axis, along `side`, across)."""
        c, d = V(*c), unit(axis)
        u = unit(V(*side) - d * float(V(*side) @ d))
        pts = [c + d * r[0], c - d * r[0]] + ring(c, u, np.cross(d, u), r[1], r[2], n, .5)
        self.add(pts, [(0, 2 + i, 2 + (i + 1) % n) for i in range(n)] + [(1, 2 + i, 2 + (i + 1) % n) for i in range(n)], col, w)

    # ------------------------------------------------------------ the mesh
    def mesh(self):
        me = bpy.data.meshes.new(self.name)
        me.from_pydata(self.co, [], self.tris)
        # like colours side by side, one square each
        keys = [tuple(int(round(x * 63)) for x in c) for c in self.cols]
        uniq = sorted(set(keys))
        per = SIDE // CELL
        if len(uniq) > per * per:
            raise SystemExit("too many colours: %d" % len(uniq))
        where = {k: i for i, k in enumerate(uniq)}
        A = np.zeros((SIDE, SIDE, 4), dtype=np.float32)
        A[..., 3] = 1
        for k, i in where.items():
            r, c = divmod(i, per)
            A[r * CELL:(r + 1) * CELL, c * CELL:(c + 1) * CELL, :3] = np.array(k) / 63
        img = bpy.data.images.new("Image_0", SIDE, SIDE)
        img.pixels.foreach_set(A.reshape(-1))
        img.file_format = "PNG"
        img.pack()
        uv = me.uv_layers.new(name="UVMap").data
        for p, k in zip(me.polygons, keys):
            r, c = divmod(where[k], per)
            for li, (du, dv) in zip(p.loop_indices, ((-1, -1), (1, -1), (0, 1))):       # (a speck, not a point: tangents need an area)
                uv[li].uv = (((c + .5) * CELL + du) / SIDE, ((r + .5) * CELL + dv) / SIDE)
            p.use_smooth = False
        m = bpy.data.materials.new("Material_0")
        m.use_nodes = True
        b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        t = m.node_tree.nodes.new("ShaderNodeTexImage")
        t.image = img
        m.node_tree.links.new(t.outputs[0], b.inputs["Base Color"])
        b.inputs["Roughness"].default_value = .85
        b.inputs["Metallic"].default_value = 0
        me.materials.append(m)
        if any(self.string):          # a bow's string: a material of its own (build_skater.py --bow)
            s = bpy.data.materials.new("fb_bow_string")
            s.use_nodes = True
            next(n for n in s.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (.75, .85, .95, 1)
            me.materials.append(s)
            for p, x in zip(me.polygons, self.string):
                p.material_index = int(x)
        if any(self.team):
            t = bpy.data.materials.new("fb_team")
            t.use_nodes = True
            b = next(n for n in t.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
            b.inputs["Base Color"].default_value = (.92, .92, .92, 1)
            b.inputs["Roughness"].default_value = .55
            me.materials.append(t)
            for p, x in zip(me.polygons, self.team):
                if x:
                    p.material_index = len(me.materials) - 1
        me.update()
        print("LOW %s: %d triangles, %d colours" % (self.name, len(self.tris), len(uniq)))
        return me

    def on_rig(self, source, out):
        """The pieces on the skeleton of assets/characters/<source>.glb, saved as assets/characters/<out>.glb."""
        rig = load_rig(source)
        ob = bpy.data.objects.new("char1", self.mesh())
        bpy.context.scene.collection.objects.link(ob)
        ob.data.transform(rig.matrix_world.inverted())      # (the rig is in centimetres under a hundredth)
        ob.parent = rig
        groups = {}
        for i, w in enumerate(self.w):
            top = sorted(((k, x) for k, x in w.items() if x > .01), key=lambda e: -e[1])[:4]
            tot = sum(x for _, x in top)
            for k, x in top:
                if k not in rig.data.bones:
                    raise SystemExit("no bone " + k)
                groups.setdefault(k, ob.vertex_groups.get(k) or ob.vertex_groups.new(name=k)).add([i], x / tot, "REPLACE")
        ob.modifiers.new("Armature", "ARMATURE").object = rig
        save([ob, rig], os.path.join(ROOT, "assets", "characters", out + ".glb"))

    def stick(self, out, marks):
        """The pieces as a stick for STICK_MODELS, its landmarks (fb_*) named as prep_stick.py does."""
        for o in list(bpy.data.objects):
            bpy.data.objects.remove(o, do_unlink=True)
        ob = bpy.data.objects.new("geometry_0", self.mesh())
        bpy.context.scene.collection.objects.link(ob)
        for k, v in marks.items():
            ob[k] = float(v)
        save([ob], os.path.join(ROOT, "assets", "sticks", out + ".glb"), export_extras=True)


def load_rig(source):
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "characters", source + ".glb"))
    rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    for o in list(bpy.data.objects):
        if o != rig:
            bpy.data.objects.remove(o, do_unlink=True)
    rig.animation_data_clear()
    for a in list(bpy.data.actions):
        bpy.data.actions.remove(a)
    for b in rig.pose.bones:
        b.matrix_basis = Matrix()
        b.custom_shape = None
    bpy.context.view_layer.update()
    return rig


def joints(source):
    """{bone: where it starts} of a character's skeleton, in metres."""
    rig = load_rig(source)
    return {b.name: V(*(rig.matrix_world @ b.head_local)) for b in rig.data.bones}


def save(obs, path, **more):
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[-1]
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_animations=False,
                              export_image_format="JPEG", export_jpeg_quality=92, **more)
    import glb_jpeg_fix
    glb_jpeg_fix.fix(path)
    print("SAVED %s %d kB" % (os.path.basename(path), os.path.getsize(path) // 1024))
