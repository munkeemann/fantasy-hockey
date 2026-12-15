"""The Rogues' sticks from Meshy (#174): fits a raw Meshy model to the STICK_MODELS contract and saves it next to it,
ready for build_skater.fit_stick_model (the way tools/skaters/prep_paladin_stick.py fits the Paladins' hammer-sticks).

blender -b --factory-startup --python tools/skaters/prep_rogue_stick.py -- [realm|greenskins ...] [--preview <dir>]

In:  assets/sticks/<faction>_rogue_stick_meshy.glb   (Meshy image-to-3D of the owner's pick, docs/concept/rogue.jpg;
     its texture cut to 1024 px by tools/skaters/shrink_glb_texture.py)
Out: assets/sticks/<faction>_rogue_stick.glb

- The Realm's (the halfling's): a plain wooden shaft, a blue-wrapped grip, a knife blade on the end. Meshy laid it on
  its side (the shaft along +X, the grip at +X), so it is first stood up (a quarter turn about Y). The knife's long
  cutting edge is the hockey blade's bottom: it leaves the shaft about 125 degrees from it, a hockey blade's lie.
- The Greenskins' (the goblin's): a crooked branch ending in an iron hook. Its hook's outer curve lies on the ice as a
  usable blade, the curl rising from the toe (fitted like a hockey blade, the lead's brief).
Then, as the Paladin's: turned so the blade bends toward +X, leaned in X-Z so the top hand stands straight above the
heel, on x = 0, standing on z = 0; landmarks named as glTF extras (fb_hand_z, fb_bend_z, fb_shaft_x/y, fb_fit_ice:
sized whole to touch the ice, nothing stretched); the texture a JPEG.
"""
import bpy, math, os, sys
from mathutils import Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
HERE = os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("--python") + 1])) if "--python" in sys.argv else os.getcwd()
ROOT = os.path.dirname(os.path.dirname(HERE))
PREVIEW = argv[argv.index("--preview") + 1] if "--preview" in argv else ""

# per model, measured off the raw model (1.0 wide, centred on the origin) after `stand` (degrees about Y; -90 takes +X
# up): hand  the top hand's grip (x, z)   heel  where the shaft meets the blade (x, z)   bend  z the blade starts
# flip  the blade bends toward -X there (turned half round about Z)
MODELS = {
    # the grip's blue wrap 0.32..0.47 along the shaft, the knife's ferrule at -0.21, its edge to -0.50
    "realm": dict(stand=-90, hand=(0.012, 0.42), heel=(0.012, -0.215), bend=-0.225, flip=True),
    # the grip near the top end (0.48, 0.35), the wood meeting the iron hook at (-0.22, -0.34)
    "greenskins": dict(stand=0, hand=(0.40, 0.29), heel=(-0.215, -0.33), bend=-0.31, flip=True),
}


def load(name):
    src = os.path.join(ROOT, "assets", "sticks", "%s_rogue_stick_meshy.glb" % name)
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


def prep(name):
    cfg = MODELS[name]
    out = os.path.join(ROOT, "assets", "sticks", "%s_rogue_stick.glb" % name)
    ob = load(name)
    me = ob.data
    if cfg["stand"]:
        me.transform(Matrix.Rotation(math.radians(cfg["stand"]), 4, "Y"))
    hx, hz = cfg["hand"]
    ex, ez = cfg["heel"]
    if cfg["flip"]:
        me.transform(Matrix.Rotation(math.pi, 4, "Z"))     # the blade toward +X
        hx, ex = -hx, -ex
    ang = math.atan2(hx - ex, hz - ez)                 # the shaft's lean toward +X
    R = Matrix.Rotation(-ang, 4, "Y")
    hand = R @ Vector((hx, 0, hz))
    me.transform(R)
    zmin = min(v.co.z for v in me.vertices)
    me.transform(Matrix.Translation((-hand.x, 0, -zmin)))
    lift = -zmin

    def z_of(z):     # a raw height on the line from the heel to the hand, in the stood-up model
        return (R @ Vector((ex + (hx - ex) * (z - ez) / (hz - ez), 0, z))).z + lift
    mid = [v.co for v in me.vertices if z_of(ez) + 0.1 < v.co.z < z_of(hz) - 0.1 and abs(v.co.x) < 0.04]
    ob["fb_hand_z"] = z_of(hz)
    ob["fb_bend_z"] = z_of(cfg["bend"])
    ob["fb_guard_w"] = 0.12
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
    low = [v.co for v in me.vertices if v.co.z < 0.03]
    print("ROGUEPREP %s: %d verts; stood up %.1f deg; %.3f tall; hand %.3f, bend %.3f, shaft y %+.3f; on the ice x "
          "%.3f..%.3f -> %s" % (name, len(me.vertices), math.degrees(ang), max(zs) - min(zs), ob["fb_hand_z"],
                                ob["fb_bend_z"], ob["fb_shaft_y"], min(v.x for v in low), max(v.x for v in low), out))
    if PREVIEW:
        preview(ob, os.path.join(PREVIEW, "prep_rogue_%s.png" % name))


def preview(ob, path):
    """Front (the blade's profile, toward +X) and edge on, flat-lit with the texture; marks at the hand and the bend."""
    sc = bpy.context.scene
    ob2 = ob.copy()
    sc.collection.objects.link(ob2)
    ob2.rotation_mode = "XYZ"
    ob2.location.x = 0.75
    ob2.rotation_euler.z = math.radians(90)
    marks = []
    for z in (ob["fb_hand_z"], ob["fb_bend_z"]):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(0.3, 0.2, z))
        m = bpy.context.active_object
        m.scale = (1.2, 0.002, 0.004)
        marks.append(m)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 1.3
    cam.location = (0.3, -5, 0.6)
    cam.rotation_euler = (math.radians(90), 0, 0)
    sc.camera = cam
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "STUDIO"
    sc.display.shading.color_type = "TEXTURE"
    sc.render.resolution_x, sc.render.resolution_y = 1000, 1000
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    for o in [ob2, cam] + marks:
        bpy.data.objects.remove(o, do_unlink=True)
    print("PREVIEW", path)


for nm in [a for a in argv if a in MODELS] or list(MODELS):
    if PREVIEW:
        os.makedirs(PREVIEW, exist_ok=True)
    prep(nm)
