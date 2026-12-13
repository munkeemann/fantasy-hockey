"""The Paladins' hammer-sticks from Meshy (#123): fits a raw Meshy model to the STICK_MODELS contract and saves it next
to it, ready for build_skater.fit_stick_model.

blender -b --factory-startup --python tools/skaters/prep_paladin_stick.py -- [realm|greenskins ...] [--profile]
        [--preview <dir>]

In:  assets/sticks/<faction>_paladin_stick_meshy.glb   (Meshy image-to-3D of docs/concept/paladin_stick_<faction>.jpg;
     its texture cut to 1024 px by tools/skaters/shrink_glb_texture.py)
Out: assets/sticks/<faction>_paladin_stick.glb

A hammer is not a sword: the build would take the widest slice of the upper part for a crossguard and put the top hand
above it, and lengthen the straight middle (the Realm's hammer head sits just above the blade; the Greenskins' on top,
above the top hand). So this
- turns the model so its blade bends toward +X (Meshy's bend toward -X: half round about Z) and leans it in X-Z so the
  top hand's grip stands straight above the heel (the shaft the hands slide along), on x = 0, standing on z = 0;
- names its landmarks (glTF extras): fb_hand_z (the top hand, on the grip's wrap below any hammer head), fb_bend_z (the
  shaft bends into the blade below it), fb_shaft_x/y (the shaft's line) and fb_fit_ice (size the whole model so the
  blade lies on the ice, nothing stretched), fb_guard_w (unused with fb_fit_ice);
- embeds the texture as a JPEG.
--profile prints the raw model's slices (z, the middle and width in x) to measure MODELS from.
"""
import bpy, math, os, sys
from mathutils import Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
HERE = os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("--python") + 1])) if "--python" in sys.argv else os.getcwd()
ROOT = os.path.dirname(os.path.dirname(HERE))
PREVIEW = argv[argv.index("--preview") + 1] if "--preview" in argv else ""

# per model, in the raw model's units (0.95 tall, centred on the origin, the blade toward -X), measured off it
# (--profile and pictures):  hand  the top hand's grip (x, z)   heel  where the shaft meets the blade (x, z)
#                            bend  z the shaft bends into the blade below
MODELS = {
    # white steel and gold, a blue-wrapped grip at the top, a sun-marked warhammer head just above the blade
    "realm": dict(hand=(-0.009, 0.38), heel=(-0.030, -0.35), bend=-0.35),
    # a bronze-plated shaft, a red-wrapped grip under a war hammer on top, an iron-plated blade
    "greenskins": dict(hand=(0.055, 0.30), heel=(0.062, -0.30), bend=-0.30),
}


def load(name):
    src = os.path.join(ROOT, "assets", "sticks", "%s_paladin_stick_meshy.glb" % name)
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    bpy.ops.import_scene.gltf(filepath=src)
    ms = [o for o in bpy.data.objects if o.type == "MESH"]
    for o in ms:
        o.data.transform(o.matrix_world)
        o.matrix_world = Matrix()
    if len(ms) > 1:
        bpy.ops.object.select_all(action="DESELECT")
        for o in ms:
            o.select_set(True)
        bpy.context.view_layer.objects.active = ms[0]
        bpy.ops.object.join()
    ob = ms[0]
    for o in list(bpy.data.objects):
        if o is not ob:
            bpy.data.objects.remove(o, do_unlink=True)
    return ob


def profile(name):
    ob = load(name)
    vs = [v.co for v in ob.data.vertices]
    for i in range(48):
        z0 = -0.475 + i * 0.95 / 48
        sl = [v for v in vs if z0 <= v.z < z0 + 0.95 / 48]
        if sl:
            x0, x1 = min(v.x for v in sl), max(v.x for v in sl)
            y0, y1 = min(v.y for v in sl), max(v.y for v in sl)
            print("PROFILE %s z %+.3f  x %+.3f..%+.3f (mid %+.3f, w %.3f)  y %+.3f..%+.3f" % (
                name, z0, x0, x1, (x0 + x1) / 2, x1 - x0, y0, y1))


def prep(name):
    cfg = MODELS[name]
    out = os.path.join(ROOT, "assets", "sticks", "%s_paladin_stick.glb" % name)
    ob = load(name)
    me = ob.data
    me.transform(Matrix.Rotation(math.pi, 4, "Z"))     # the blade toward +X
    hx, hz = -cfg["hand"][0], cfg["hand"][1]
    ex, ez = -cfg["heel"][0], cfg["heel"][1]
    ang = math.atan2(hx - ex, hz - ez)                 # the shaft's lean toward +X
    R = Matrix.Rotation(-ang, 4, "Y")
    hand = R @ Vector((hx, 0, hz))
    me.transform(R)
    zmin = min(v.co.z for v in me.vertices)
    me.transform(Matrix.Translation((-hand.x, 0, -zmin)))
    lift = -zmin

    def z_of(z):
        return (R @ Vector((hx, 0, z))).z + lift
    # the shaft's middle in y, from the straight part between the heel and the hand
    mid = [v.co for v in me.vertices if z_of(ez) + 0.1 < v.co.z < z_of(hz) - 0.1 and abs(v.co.x) < 0.03]
    ob["fb_hand_z"] = z_of(hz)
    ob["fb_bend_z"] = z_of(cfg["bend"])
    ob["fb_guard_w"] = 0.25
    ob["fb_shaft_x"] = 0.0
    ob["fb_shaft_y"] = (min(v.y for v in mid) + max(v.y for v in mid)) * 0.5 if mid else 0.0
    ob["fb_fit_ice"] = 1.0
    for img in bpy.data.images:
        if img.size[0] > 1024:
            img.scale(1024, 1024)
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_extras=True,
                              export_image_format="JPEG", export_jpeg_quality=88)
    zs = [v.co.z for v in me.vertices]
    print("PALADINPREP %s: %d verts; stood up %.1f deg; %.3f tall; hand %.3f, bend %.3f, shaft y %+.3f -> %s" % (
        name, len(me.vertices), math.degrees(ang), max(zs) - min(zs), ob["fb_hand_z"], ob["fb_bend_z"],
        ob["fb_shaft_y"], out))
    if PREVIEW:
        preview(ob, os.path.join(PREVIEW, "prep_paladin_%s.png" % name))


def preview(ob, path):
    """Front (the blade's profile, toward +X) and edge on, flat-lit with the texture; marks at the hand and the bend."""
    sc = bpy.context.scene
    ob2 = ob.copy()
    sc.collection.objects.link(ob2)
    ob2.rotation_mode = "XYZ"
    ob2.location.x = 0.55
    ob2.rotation_euler.z = math.radians(90)
    marks = []
    for z in (ob["fb_hand_z"], ob["fb_bend_z"]):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(0.2, 0.2, z))
        m = bpy.context.active_object
        m.scale = (0.9, 0.002, 0.004)
        marks.append(m)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 1.05
    cam.location = (0.25, -5, 0.48)
    cam.rotation_euler = (math.radians(90), 0, 0)
    sc.camera = cam
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "STUDIO"
    sc.display.shading.color_type = "TEXTURE"
    sc.render.resolution_x, sc.render.resolution_y = 900, 1000
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    for o in [ob2, cam] + marks:
        bpy.data.objects.remove(o, do_unlink=True)
    print("PREVIEW", path)


for nm in [a for a in argv if a in MODELS] or list(MODELS):
    profile(nm) if "--profile" in argv else prep(nm)
