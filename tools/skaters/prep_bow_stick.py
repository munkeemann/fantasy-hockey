"""The Rangers' hunter's-yew bow-sticks from Meshy (#122): fits a raw Meshy model of a bow-stick to the STICK_MODELS
contract and saves it next to it, ready for build_skater.fit_stick_model.

blender -b --factory-startup --python tools/skaters/prep_bow_stick.py -- [orc|elf ...] [--preview <dir>]

In:  assets/sticks/<name>_bow_stick_meshy.glb   (Meshy image-to-3D of docs/concept/ranger_bow_<faction>.jpg)
Out: assets/sticks/<name>_bow_stick.glb

Each model is one piece: the stick is the bow (its upper limb above the bow grip, its lower limb the shaft down to
the hockey blade) and Meshy baked a straight string into it, on the side away from the blade ("the bow string beneath
the stick rather than above it", the owner). The game draws its own string, so this
- stands the model up: Z up, the blade bending toward +X, turned in X-Z so the line from the top hand's grip to the
  heel is straight up (the shaft the hands slide along);
- deletes the baked string and the knots wrapped on it (the thin pieces along the string's line, clear of the ties
  that bind it to the bow) and puts a plain string in its place, material fb_bow_string, between the upper limb's tie
  and the lower tie, with many rings so build_skater can bend it at the nock (the fb_string bone);
- names its landmarks (glTF extras): fb_hand_z (the top hand), fb_bend_z (the shaft bends into the blade below it),
  fb_shaft_x/y (the shaft's line), fb_grip_z (the bow hand on the bow grip; the arrow rests just above it) and
  fb_fit_ice (size the whole model so its blade lies on the ice, rather than stretching a sword's middle);
- halves the 2K texture (the build would anyway: --tex 1024) and embeds it as a JPEG, so the repo stays small.
"""
import bpy, bmesh, math, os, sys
from mathutils import Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
HERE = os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("--python") + 1])) if "--python" in sys.argv else os.getcwd()
ROOT = os.path.dirname(os.path.dirname(HERE))
PREVIEW = argv[argv.index("--preview") + 1] if "--preview" in argv else ""

# per model, in the raw model's units (about 0.95 tall, centred on the origin), measured off it:
#   hand  the top hand's grip on the upper limb (x, z)      heel  where the shaft meets the blade (x, z)
#   bend  z the shaft bends into the blade below            grip  z of the bow grip's middle (the bow hand)
#   top / low  where the string is tied: the upper limb's tie and the lower tie (x, z)
#   colour  the string's (linear RGB)
MODELS = {
    "orc": dict(hand=(0.000, 0.30), heel=(-0.040, -0.37), bend=-0.345, grip=0.010,
                top=(-0.082, 0.352), low=(-0.104, -0.318), colour=(0.30, 0.22, 0.13)),
    "elf": dict(hand=(-0.020, 0.25), heel=(-0.036, -0.36), bend=-0.345, grip=-0.035,
                top=(-0.110, 0.338), low=(-0.058, -0.324), colour=(0.07, 0.17, 0.32)),
}
STRING_R = 0.0028        # the string's radius (model units; the build scales the model by about 1.6)
KNOT_R = 0.030           # pieces wholly this close to the string's line, between the ties, are the string and its knots
TIE_CLEAR = -0.008       # ... and wholly between the ties, give or take (the ties themselves reach off the line: they stay)


def prep(name):
    cfg = MODELS[name]
    src = os.path.join(ROOT, "assets", "sticks", "%s_bow_stick_meshy.glb" % name)
    out = os.path.join(ROOT, "assets", "sticks", "%s_bow_stick.glb" % name)
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    bpy.ops.import_scene.gltf(filepath=src)
    ob = next(o for o in bpy.data.objects if o.type == "MESH")
    ob.data.transform(ob.matrix_world)
    ob.matrix_world = Matrix()
    for o in list(bpy.data.objects):
        if o is not ob:
            bpy.data.objects.remove(o, do_unlink=True)
    me = ob.data

    # the baked string and its knots: whole pieces (islands) close to the line between the ties
    a, b = Vector((cfg["low"][0], 0, cfg["low"][1])), Vector((cfg["top"][0], 0, cfg["top"][1]))
    ab = b - a

    def near(p):
        t = (p - a).dot(ab) / ab.length_squared
        q = a + ab * max(0.0, min(1.0, t))
        dy = p.y
        return (Vector((p.x - q.x, 0, p.z - q.z)).length ** 2 + dy * dy) ** 0.5 <= KNOT_R and \
            a.z + TIE_CLEAR <= p.z <= b.z - TIE_CLEAR

    bm = bmesh.new()
    bm.from_mesh(me)
    bm.verts.ensure_lookup_table()
    seen, gone = set(), []
    for v in bm.verts:
        if v.index in seen:
            continue
        stack, isl = [v], []
        seen.add(v.index)
        while stack:
            x = stack.pop()
            isl.append(x)
            for e in x.link_edges:
                y = e.other_vert(x)
                if y.index not in seen:
                    seen.add(y.index)
                    stack.append(y)
        if all(near(x.co) for x in isl):
            gone.extend(isl)
    n_gone = len(gone)
    bmesh.ops.delete(bm, geom=gone, context="VERTS")

    # a plain string between the ties (material fb_bow_string), 25 rings
    smat = bpy.data.materials.new("fb_bow_string")
    smat.use_nodes = True
    bsdf = next(n for n in smat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*cfg["colour"], 1.0)
    bsdf.inputs["Roughness"].default_value = 0.75
    me.materials.append(smat)
    si = len(me.materials) - 1
    d = ab.normalized()
    xa = Vector((0, 1, 0)).cross(d).normalized()
    ya = d.cross(xa)
    rings, seg = [], 6
    for i in range(25):
        c = a.lerp(b, i / 24)
        rings.append([bm.verts.new(c + (xa * math.cos(2 * math.pi * j / seg) + ya * math.sin(2 * math.pi * j / seg))
                                   * STRING_R) for j in range(seg)])
    faces = []
    for r0, r1 in zip(rings, rings[1:]):
        for j in range(seg):
            faces.append(bm.faces.new((r0[j], r0[(j + 1) % seg], r1[(j + 1) % seg], r1[j])))
    faces += [bm.faces.new(list(reversed(rings[0]))), bm.faces.new(rings[-1])]
    for f in faces:
        f.material_index = si
        f.smooth = True
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()

    # stand it up: the top hand straight above the heel
    hx, hz = cfg["hand"]
    ex, ez = cfg["heel"]
    ang = math.atan2(hx - ex, hz - ez)               # the shaft's lean toward +X
    R = Matrix.Rotation(-ang, 4, "Y")                # turned about Y to stand it straight
    hand = R @ Vector((hx, 0, hz))
    heel = R @ Vector((ex, 0, ez))
    assert abs(hand.x - heel.x) < 1e-4, (hand, heel)
    me.transform(R)
    zmin = min(v.co.z for v in me.vertices)
    me.transform(Matrix.Translation((-hand.x, 0, -zmin)))     # the shaft's line on x = 0, standing on the ice at z = 0
    lift = -zmin

    def z_of(z):     # a raw z on the shaft's line, in the stood-up model
        return (R @ Vector((hx, 0, z))).z + lift

    ob["fb_hand_z"] = z_of(hz)
    ob["fb_bend_z"] = z_of(cfg["bend"])
    ob["fb_grip_z"] = z_of(cfg["grip"])
    ob["fb_guard_w"] = 0.25
    ob["fb_shaft_x"] = 0.0
    ob["fb_shaft_y"] = 0.0
    ob["fb_fit_ice"] = 1.0
    # the texture: halved, embedded as a JPEG
    for img in bpy.data.images:
        if img.size[0] > 1024:
            img.scale(1024, 1024)
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_extras=True,
                              export_image_format="JPEG", export_jpeg_quality=88)
    zs = [v.co.z for v in me.vertices]
    print("BOWPREP %s: %d verts, %d faces; the baked string and its knots: %d verts gone; stood up %.1f deg; "
          "%.3f tall; hand %.3f, grip %.3f, bend %.3f; string %.3f -> %s" % (
              name, len(me.vertices), len(me.polygons), n_gone, math.degrees(ang), max(zs) - min(zs),
              ob["fb_hand_z"], ob["fb_grip_z"], ob["fb_bend_z"], ab.length, out))
    if PREVIEW:
        preview(ob, os.path.join(PREVIEW, "prep_%s.png" % name))


def preview(ob, path):
    """Front (the bow's profile) and edge on, flat-lit with the texture."""
    sc = bpy.context.scene
    ob2 = ob.copy()
    sc.collection.objects.link(ob2)
    ob2.rotation_mode = "XYZ"
    ob2.location.x = 0.45
    ob2.rotation_euler.z = math.radians(90)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 1.05
    cam.location = (0.22, -5, 0.48)
    cam.rotation_euler = (math.radians(90), 0, 0)
    sc.camera = cam
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "STUDIO"
    sc.display.shading.color_type = "TEXTURE"
    sc.render.resolution_x, sc.render.resolution_y = 900, 1000
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(ob2, do_unlink=True)
    bpy.data.objects.remove(cam, do_unlink=True)
    print("PREVIEW", path)


for nm in [a for i, a in enumerate(argv) if a in MODELS] or list(MODELS):
    prep(nm)
