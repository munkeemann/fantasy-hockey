"""The goalies' waterskin (#533, scripts/view/water_skin.gd), modelled in background Blender:

    blender -b --factory-startup --python tools/rink/waterskin.py -- assets/rink/waterskin.glb

A plump leather skin slumped on its side, laced down its seam, a cord round its neck and a horn spout; its wooden stopper is
an object of its own (it pops out as the skin flies). Vertex colours only, no texture. It lies along x with the spout at +x
and its lowest point at z 0 (Godot: y 0); about 0.62 m long (drawn bigger still: WaterSkin.SIZE).
"""
import bpy, math, os, sys
from mathutils import Vector

OUT = os.path.abspath(sys.argv[sys.argv.index("--") + 1:][0])
LEATHER, DARK, LACE = (.44, .175, .055), (.15, .055, .022), (.86, .72, .48)
HORN, WOOD = (.20, .115, .06), (.60, .38, .17)


def mix(a, b, k):
    k = min(max(k, 0.0), 1.0)
    return tuple(x + (y - x) * k for x, y in zip(a, b))


class Mesh:
    def __init__(self):
        self.v, self.f, self.c = [], [], []

    def grid(self, P, nu, nv, colour):
        """P(i, j): nu points round (closed), nv + 1 along; colour(i, j)."""
        b = len(self.v)
        for j in range(nv + 1):
            for i in range(nu):
                self.v.append(Vector(P(i, j)))
                self.c.append(colour(i, j))
        for j in range(nv):
            for i in range(nu):
                a, d = b + j * nu, b + (j + 1) * nu
                self.f.append((a + i, a + (i + 1) % nu, d + (i + 1) % nu, d + i))

    def tube(self, path, r, col, n=6):
        path = [Vector(p) for p in path]
        rows = []
        for k, p in enumerate(path):
            d = (path[min(k + 1, len(path) - 1)] - path[max(k - 1, 0)]).normalized()
            x = (Vector((0, 0, 1)) if abs(d.z) < .9 else Vector((1, 0, 0))).cross(d).normalized()
            rows.append((x, d.cross(x)))
        self.grid(lambda i, j: path[j] + (rows[j][0] * math.cos(math.tau * i / n) + rows[j][1] * math.sin(math.tau * i / n)) * r,
                  n, len(path) - 1, lambda i, j: col)

    def lathe(self, prof, at, col, n=14):
        """prof: [(along x, radius)] round the line through `at` along x; col: one or one a row."""
        self.grid(lambda i, j: (at[0] + prof[j][0], at[1] + math.cos(math.tau * i / n) * prof[j][1],
                                at[2] + math.sin(math.tau * i / n) * prof[j][1]), n, len(prof) - 1,
                  lambda i, j: col[j] if isinstance(col, list) else col)

    def save(self, name, mat):
        me = bpy.data.meshes.new(name)
        me.from_pydata(self.v, [], self.f)
        ca = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        for i, c in enumerate(self.c):
            ca.data[i].color = (*c, 1.0)
        me.color_attributes.active_color = ca
        me.materials.append(mat)
        for p in me.polygons:
            p.use_smooth = True
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        bpy.context.view_layer.objects.active = ob
        ob.select_set(True)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.normals_make_consistent(inside=False)
        bpy.ops.object.mode_set(mode="OBJECT")
        return ob


bpy.ops.wm.read_factory_settings(use_empty=True)
mat = bpy.data.materials.new("Waterskin")
mat.use_nodes = True
bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
bsdf.inputs["Roughness"].default_value = .62
vc = mat.node_tree.nodes.new("ShaderNodeVertexColor")
vc.layer_name = "Color"
mat.node_tree.links.new(vc.outputs["Color"], bsdf.inputs["Base Color"])

# The skin: rings along x. t 0 the fat foot, 1 the neck; half width (y) and half height (z) by t.
N, R = 30, 26
RING = [(0.0, .02, .02), (.02, .10, .07), (.06, .16, .105), (.14, .205, .135), (.28, .225, .152), (.45, .222, .148), (.60, .205, .135),
        (.70, .165, .112), (.77, .105, .078), (.83, .058, .050), (.89, .043, .040), (.95, .052, .047), (1.0, .046, .042)]
LONG = .52


def ring(t):
    for a, b in zip(RING, RING[1:]):
        if t <= b[0]:
            k = (t - a[0]) / (b[0] - a[0])
            k = k if a[0] == 0 else k * k * (3 - 2 * k) * .35 + k * .65
            return a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k
    return RING[-1][1:]


def middle(t):
    """The line through it: it slumps on its belly and lifts its neck."""
    return .15 - .02 * math.sin(math.pi * min(t / .8, 1)) + .13 * max(t - .55, 0) ** 1.4 * 2.2


def skin(i, j, out=0.0):
    t = (j / R) ** 1.25 if j < R else 1.0
    a = math.tau * i / N
    w, h = ring(t)
    c, s = math.cos(a), math.sin(a)
    creases = 1 + .035 * math.sin(a * 7 + 1.3) * max(t - .5, 0) * 2 + .02 * math.sin(a * 3 + t * 9)
    pinch = 1 - .06 * math.exp(-((abs(c) - 1) / .02) ** 2)      # drawn in along the seam at each side
    y, z = c * w * creases * pinch, s * h * creases
    p = Vector((-.27 + t * LONG, y + (out * c), middle(t) + z + out * s))
    p.z = max(p.z, .012 * (1 - c * c) * 0 + 0.0) if p.z > 0 else p.z * .12      # flat where it lies
    return p


def leather(i, j):
    t, a = (j / R) ** 1.25, math.tau * i / N
    c = mix(DARK, LEATHER, .55 + .5 * math.sin(a) + .12 * math.sin(a * 5 + t * 14))
    c = mix(c, (.62, .30, .11), .55 * max(math.sin(a), 0) ** 2 * math.exp(-((t - .33) / .2) ** 2))      # worn on its back
    c = mix(c, DARK, .75 * math.exp(-((abs(math.cos(a)) - 1) / .03) ** 2))      # the seam
    return mix(c, DARK, .6 * max(t - .72, 0) / .28)


m = Mesh()
m.grid(skin, N, R, leather)
low = min(v.z for v in m.v)
# the lacing over the seam at both sides: short stitches across it
for side in (0, N // 2):
    for j in range(5, 19, 3):
        for j0, j1 in ((j, j + 2), (j + 2, j)):       # (crossed)
            path = [skin((side + 2 - k) % N, j0 + (j1 - j0) * k / 4, .007 + .006 * math.sin(math.pi * k / 4)) for k in range(5)]
            m.tube(path, .0075, LACE, 5)
# the strap it is carried by: a flat thong from the neck in a loose bow over its back to the foot
bow = []
for k in range(23):
    u = k / 22
    x = .19 - .43 * u
    t = (x + .27) / LONG
    bow.append(Vector((x, .10 * math.sin(math.pi * u) - .06 * math.sin(math.tau * u), middle(t) + ring(t)[1] * .93 + .012 + .035 * math.sin(math.pi * u) ** 3)))
for k in range(22):
    d, e = ((bow[min(q + 1, 22)] - bow[max(q - 1, 0)]).cross(Vector((0, 0, 1))).normalized() * .017 for q in (k, k + 1))
    b = len(m.v)
    for p in (bow[k] + d, bow[k] - d, bow[k + 1] - e, bow[k + 1] + e):
        for dz in (0, .009):
            m.v.append(p + Vector((0, 0, dz)))
            m.c.append((.10, .045, .025) if dz == 0 else (.17, .075, .035))
    m.f += [(b + 1, b + 3, b + 5, b + 7), (b, b + 6, b + 4, b + 2), (b, b + 1, b + 7, b + 6), (b + 2, b + 4, b + 5, b + 3)]
# the cord round the neck, two turns, and its loose end
neck = -.27 + .91 * LONG
for dx in (-.008, .012):
    m.tube([(neck + dx, math.cos(math.tau * k / 14) * .05, middle(.91) + math.sin(math.tau * k / 14) * .046) for k in range(15)], .010, LACE, 6)
m.tube([(neck, .05, middle(.91)), (neck - .02, .085, middle(.91) - .03), (neck - .05, .115, middle(.91) - .10), (neck - .03, .14, .02 + low)], .009, LACE, 6)
# the horn spout
z = middle(1.0)
end = -.27 + LONG
m.lathe([(-.01, .036), (.02, .034), (.055, .027), (.075, .034), (.09, .034), (.09, .022), (.05, .018)], (end, 0, z),
        [mix(HORN, DARK, .45), HORN, HORN, (.55, .42, .25), HORN, DARK, DARK])
for i, v in enumerate(m.v):
    m.v[i] = v - Vector((0, 0, low))
body = m.save("Skin", mat)
# the stopper, a thing of its own: its origin at its middle
s = Mesh()
s.lathe([(-.045, .001), (-.045, .019), (.0, .022), (.004, .033), (.03, .035), (.042, .026), (.045, .001)], (0, 0, 0),
        [WOOD, WOOD, mix(WOOD, DARK, .5), WOOD, WOOD, mix(WOOD, (.8, .55, .3), .4), mix(WOOD, (.8, .55, .3), .4)], 12)
st = s.save("Stopper", mat)
st.location = (end + .088 + .002, 0, z - low)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_yup=True, export_vertex_color="ACTIVE",
                          export_all_vertex_colors=False, export_animations=False)
lo = [min(v[k] for v in m.v) for k in range(3)]
hi = [max(v[k] for v in m.v) for k in range(3)]
print("WATERSKIN", [round(b - a, 3) for a, b in zip(lo, hi)], "lowest", round(lo[2], 4), "stopper", [round(x, 3) for x in st.location],
      "tris", sum(len(f) - 2 for f in m.f + s.f))
if "--look" in sys.argv:       # --look <png>: a picture of it (never needed by the game)
    png = os.path.abspath(sys.argv[sys.argv.index("--look") + 1])
    sc = bpy.context.scene
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    next(n for n in w.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (.35, .42, .55, 1)
    sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN")); sun.data.energy = 3.2; sun.rotation_euler = (.7, .2, .5)
    sc.collection.objects.link(sun)
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
    cam.location = (.45, -1.05, .75); cam.data.lens = 55
    cam.rotation_euler = (Vector((0, 0, .14)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.engine = "CYCLES"; sc.cycles.samples = 24; sc.cycles.device = "CPU"
    sc.render.resolution_x, sc.render.resolution_y = 760, 560
    sc.render.filepath = png
    bpy.ops.render.render(write_still=True)
