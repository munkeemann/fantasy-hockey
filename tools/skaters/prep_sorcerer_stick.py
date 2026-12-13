"""The Sorcerers' staff-sticks from Meshy (#126): fits a raw Meshy model of a staff-stick to the STICK_MODELS contract
and saves it next to it, ready for build_skater.fit_stick_model.

blender -b --factory-startup --python tools/skaters/prep_sorcerer_stick.py -- [realm|greenskins ...] [--preview <dir>]

In:  assets/sticks/<faction>_sorcerer_stick_meshy.glb   (Meshy image-to-3D of docs/concept/sorcerer_stick_<faction>.jpg,
     its texture cut to 1024 px by tools/skaters/shrink_glb_texture.py)
Out: assets/sticks/<faction>_sorcerer_stick.glb

Each is one piece: a staff head (the Realm's ice orb in brass coils, the Greenskins' green ice shard lashed to
crooked wood) over a shaft that bends into an ice hockey blade. A staff's head is wider than its grip, so the build
would take it for a sword's crossguard; this names the landmarks instead, measured off each model (MODELS: the top
hand just under the head, the heel where the shaft meets the blade, where the bend starts), and
- stands the model up: Z up, the blade bending toward +X (the Realm's came bending toward -X: turned half round),
  turned in X-Z so the line from the top hand to the heel is straight up (the shaft the hands slide along);
- names its landmarks (glTF extras): fb_hand_z, fb_bend_z, fb_shaft_x/y, fb_guard_w and fb_fit_ice (size the whole
  model so its blade lies on the ice, rather than stretching a sword's middle);
- keeps the texture at 1024 px, a JPEG.
"""
import bpy, math, os, sys
from mathutils import Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
HERE = os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("--python") + 1])) if "--python" in sys.argv else os.getcwd()
ROOT = os.path.dirname(os.path.dirname(HERE))
PREVIEW = argv[argv.index("--preview") + 1] if "--preview" in argv else ""

# raw model units (x, z) as Meshy made it, measured by slicing the model along z (before any turn):
# flip: the blade bends toward -X (turn half round about Z first; the numbers below are before the flip)
MODELS = {
    "realm": dict(flip=True, hand=(0.035, 0.215), heel=(0.040, -0.415), bend=-0.33),
    "greenskins": dict(flip=False, hand=(-0.045, 0.200), heel=(-0.020, -0.400), bend=-0.37),
}


def prep(name):
    cfg = MODELS[name]
    src = os.path.join(ROOT, "assets", "sticks", "%s_sorcerer_stick_meshy.glb" % name)
    out = os.path.join(ROOT, "assets", "sticks", "%s_sorcerer_stick.glb" % name)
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
    hx, hz = cfg["hand"]
    ex, ez = cfg["heel"]
    if cfg["flip"]:
        me.transform(Matrix.Rotation(math.pi, 4, "Z"))
        hx, ex = -hx, -ex
    ang = math.atan2(hx - ex, hz - ez)               # the shaft's lean toward +X
    R = Matrix.Rotation(-ang, 4, "Y")                # turned about Y to stand it straight
    hand = R @ Vector((hx, 0, hz))
    me.transform(R)
    zmin = min(v.co.z for v in me.vertices)
    me.transform(Matrix.Translation((-hand.x, 0, -zmin)))     # the shaft's line on x = 0, standing on the ice at z = 0
    lift = -zmin

    def z_of(z):     # a raw z on the shaft's line, in the stood-up model
        return (R @ Vector((hx, 0, z))).z + lift

    ob["fb_hand_z"] = z_of(hz)
    ob["fb_bend_z"] = z_of(cfg["bend"])
    ob["fb_guard_w"] = 0.12
    ob["fb_shaft_x"] = 0.0
    ob["fb_shaft_y"] = 0.0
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
    low = [v.co for v in me.vertices if v.co.z < 0.04]
    print("SORCPREP %s: %d verts; %s stood up %.1f deg; %.3f tall; hand %.3f, bend %.3f; blade toward x %.3f..%.3f -> %s" % (
        name, len(me.vertices), "turned half round," if cfg["flip"] else "", math.degrees(ang), max(zs) - min(zs),
        ob["fb_hand_z"], ob["fb_bend_z"], min(v.x for v in low), max(v.x for v in low), out))
    if PREVIEW:
        _preview(ob, os.path.join(PREVIEW, "sorcerer_stick_%s.png" % name))


def _preview(ob, path):
    """A front (X-Z) and a side (Y-Z) look at the stood-up stick, with the hand height marked."""
    scn = bpy.context.scene
    try:
        scn.render.engine = "BLENDER_EEVEE_NEXT"
    except TypeError:
        scn.render.engine = "BLENDER_EEVEE"
    scn.render.resolution_x, scn.render.resolution_y = 600, 900
    w = bpy.data.worlds.new("w")
    w.color = (0.6, 0.6, 0.62)
    scn.world = w
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.rotation_euler = (0.6, 0.2, 0.8)
    scn.collection.objects.link(sun)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, ob["fb_hand_z"]))
    mk = bpy.context.active_object
    mk.scale = (0.25, 0.01, 0.005)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 1.1
    scn.collection.objects.link(cam)
    scn.camera = cam
    for tag, loc, rot in (("front", (0, -3, 0.48), (math.pi / 2, 0, 0)), ("side", (3, 0, 0.48), (math.pi / 2, 0, math.pi / 2))):
        cam.location, cam.rotation_euler = loc, rot
        scn.render.filepath = path.replace(".png", "_%s.png" % tag)
        bpy.ops.render.render(write_still=True)


for n in [a for a in argv if a in MODELS] or list(MODELS):
    if PREVIEW:
        os.makedirs(PREVIEW, exist_ok=True)
    prep(n)
