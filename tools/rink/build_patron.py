"""One tavern patron for the Rowdy Alehouse (#51), in background Blender: a Spoken Realms character made lean for a
crowd (about 3000 triangles, a 512 px texture, only the clips the tavern plays), optionally holding a prop with a
clip of its own:

  blender -b --factory-startup --python tools/rink/build_patron.py -- <src_anims.glb> <out.glb>
      [--tris=3000] [--tex=512] [--keep=idle,cheer,...] [--tray=<tray.glb>] [--lute=<lute.glb>]
      [--lantern=<lantern.glb>] [--fan=<painted.jpg> --scarf=u,v,u,v] [--cast=drummer|maid|bearer --prop=<glb> --skin=<jpg>]

--tray adds the clip "tray": the idle with the right hand up by the shoulder, palm up, a tray of tankards on it (a
serving maid). --lute adds "lute": the idle with a lute held across the belly, the left hand on its neck, the right
strumming. --lantern adds "lantern" (the elven arena, #203): the idle with the right hand held out in front at
head height, a lantern hanging from it, bobbing a little. The prop is part of the mesh (a second material), skinned to one bone, so it costs no node of its own.
--fan (#483, fan_assets.py) puts a team's colours on the character and a scarf round its neck, and adds the clips "roar"
(hopping, fists in the air), "slump" (hands on the head) and "bang" (fists on the glass in front).
--cast (#487, cast_assets.py) makes one of the arenas' own characters, with what it holds and clips of its own; its CAST line says
how fast its walk goes over the ground (ArenaCast.STRIDE: the feet slide when they differ).
tools/rink/tavern_assets.py runs this for every patron. The characters face -y in Blender, their left is +x.
"""
import bpy, math, os, sys
from mathutils import Matrix, Vector

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fan_pose                                 # noqa: E402
from fan_pose import RIGHT, FWD, UP             # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT = argv[0], argv[1]


def opt(name, default=""):
    for a in argv[2:]:
        if a.startswith("--" + name + "="):
            return a.split("=", 1)[1]
    return default


TRIS = int(opt("tris", "3000"))
TEX = int(opt("tex", "512"))
KEEP = opt("keep", "idle,idle_b,cheer,drink,talk,wave,sit,interact").split(",")
TRAY = opt("tray")
LUTE = opt("lute")
LANTERN = opt("lantern")
FAN = opt("fan")
SCARF = opt("scarf")
CAST = opt("cast")
PROP = opt("prop")
SKIN = opt("skin") or FAN

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
bpy.ops.import_scene.gltf(filepath=os.path.abspath(SRC))
rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
body = None
for o in list(bpy.data.objects):
    if o.type == "MESH":
        if o.find_armature() == rig and body is None:
            body = o
        else:
            bpy.data.objects.remove(o, do_unlink=True)   # (a stray icosphere in some files)
view = bpy.context.view_layer


def select_only(o):
    for x in bpy.context.selected_objects:
        x.select_set(False)
    o.select_set(True)
    view.objects.active = o


# --- lean: fewer triangles, a small texture ---------------------------------------------------------------------------
tris0 = sum(len(p.vertices) - 2 for p in body.data.polygons)
if tris0 > TRIS:
    select_only(body)
    m = body.modifiers.new("lean", "DECIMATE")
    m.ratio = TRIS / tris0
    body.modifiers.move(len(body.modifiers) - 1, 0)
    bpy.ops.object.modifier_apply(modifier=m.name)
tris1 = sum(len(p.vertices) - 2 for p in body.data.polygons)
if SKIN:                         # a team's colours: the character's texture painted (fan_assets.py), and a scarf
    img = bpy.data.images.load(os.path.abspath(SKIN))
    img.name = os.path.splitext(os.path.basename(OUT))[0]
    for mat in body.data.materials:
        for n in mat.node_tree.nodes:
            if n.type == "TEX_IMAGE":
                n.image = img
    for i in list(bpy.data.images):
        if i is not img:
            bpy.data.images.remove(i)
BODY_IMAGES = set(bpy.data.images)

# --- clips -------------------------------------------------------------------------------------------------------------
for a in list(bpy.data.actions):
    if a.name not in KEEP and a.name != "idle":
        bpy.data.actions.remove(a)
for pb in rig.pose.bones:
    pb.rotation_mode = "QUATERNION"


def set_action(act):
    if rig.animation_data is None:
        rig.animation_data_create()
    rig.animation_data.action = act
    if act is not None and hasattr(rig.animation_data, "action_slot") and len(getattr(act, "slots", [])) > 0:
        rig.animation_data.action_slot = act.slots[0]


R = fan_pose.Rig(rig, body)
aim, reach, world_head, bone_world, rest_world = R.aim, R.reach, R.world_head, R.bone_world, R.rest_world


def add_prop(path, bone, place_world, length):
    """The prop model (normalised: 1 m along its longest side after `length`), placed at place_world for the pose
    at the clip's first frame, skinned wholly to `bone`, joined into the body."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(path))
    new = [o for o in bpy.data.objects if o not in before]
    prop = next(o for o in new if o.type == "MESH")
    for o in new:
        if o is not prop:
            bpy.data.objects.remove(o, do_unlink=True)
    prop.parent = None
    me = prop.data
    for i, mat in enumerate(me.materials):          # a second one of the same prop (#487: a mallet in each fist): one material
        for has in list(body.data.materials)[1:]:
            if has.name.split(".")[0] == mat.name.split(".")[0]:
                me.materials[i] = has
    lo = Vector((1e9,) * 3)
    hi = Vector((-1e9,) * 3)
    for vx in me.vertices:
        lo = Vector(map(min, lo, vx.co))
        hi = Vector(map(max, hi, vx.co))
    k = length / max(hi - lo)
    ctr = (lo + hi) * 0.5
    # rest placement: where the bone's rest puts what the pose at frame 0 puts at place_world
    rest = rest_world(bone) @ bone_world(bone).inverted() @ place_world
    for vx in me.vertices:
        vx.co = rest @ ((vx.co - ctr) * k)
    prop.matrix_world = Matrix.Identity(4)
    vg = prop.vertex_groups.new(name=bone)
    vg.add(list(range(len(me.vertices))), 1.0, "REPLACE")
    select_only(body)
    prop.select_set(True)
    view.objects.active = body
    bpy.ops.object.join()


def bake(name, pose_fn, src="idle", setup=None, frames_=0):
    """A new clip `name`: `src` with pose_fn(frame_fraction) laid over each frame (arms aimed and reached). frames_: this
    many frames long, `src` once through under them."""
    act = bpy.data.actions[src]
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    was = f1 - f0
    if frames_:
        f1 = f0 + frames_
    set_action(act)
    frames = {}
    for f in range(f0, f1 + 1):
        at = f0 + (f - f0) * was / (f1 - f0)
        bpy.context.scene.frame_set(int(at), subframe=at - int(at))
        view.update()
        if f == f0 and setup is not None:
            setup()
        pose_fn((f - f0) / max(f1 - f0, 1))
        frames[f] = {pb.name: (pb.location.copy(), pb.rotation_quaternion.copy()) for pb in rig.pose.bones}
    new = bpy.data.actions.new(name)
    set_action(new)
    for f, pose in frames.items():
        for pb in rig.pose.bones:
            loc, q = pose[pb.name]
            pb.location = loc
            pb.rotation_quaternion = q
            pb.keyframe_insert("rotation_quaternion", frame=f)
            if pb.parent is None:
                pb.keyframe_insert("location", frame=f)
    set_action(bpy.data.actions[src])
    return new


made = []

if TRAY:
    def tray_pose(_t):
        S = world_head("RightArm")
        reach("Right", S + RIGHT * 0.17 + FWD * 0.08 + UP * 0.10, RIGHT * 0.5 - FWD * 0.3 - UP)
        aim("RightHand", RIGHT * 0.25 + UP)

    def tray_setup():
        tray_pose(0.0)
        H = world_head("RightHand")
        place = Matrix.Translation(H + UP * 0.11 + RIGHT * 0.03)
        add_prop(TRAY, "RightHand", place, 0.5)

    made.append(bake("tray", tray_pose, setup=tray_setup).name)

if LUTE:
    NECK = (RIGHT * -math.cos(math.radians(32)) + UP * math.sin(math.radians(32))).normalized()   # up to its left
    lute_at = {}

    def lute_frame():
        """The lute's world placement now: carried by Spine01 (it breathes with the chest)."""
        return bone_world("Spine01") @ lute_at["local"]

    def lute_pose(t):
        L = lute_frame()
        c = L.translation
        n = L.to_3x3() @ Vector((0, 0, 1))      # the model's long axis (Blender z) after placing
        reach("Left", c + n * 0.27 + FWD * 0.04, -RIGHT - UP * 0.8 - FWD * 0.2)
        strum = math.sin(t * math.tau * 2.0) * 0.045
        reach("Right", c - n * 0.13 + FWD * 0.07 + UP * strum, RIGHT - UP * 0.5 + FWD * 0.2)

    def lute_setup():
        hips = world_head("Hips")
        body_c = hips + FWD * 0.2 + UP * 0.2 + RIGHT * 0.06
        rot = Matrix.Rotation(math.radians(58), 4, "Y")      # the neck (model +z) tips toward its left
        rot = Matrix.Rotation(math.radians(-12), 4, "X") @ rot  # the face a little up
        place = Matrix.Translation(body_c + NECK * 0.2) @ rot
        lute_at["local"] = bone_world("Spine01").inverted() @ place
        add_prop(LUTE, "Spine01", place, 0.8)
        lute_pose(0.0)

    made.append(bake("lute", lute_pose, setup=lute_setup).name)

if LANTERN:
    def lantern_pose(t):
        S = world_head("RightArm")
        bob = math.sin(t * math.tau) * 0.025
        reach("Right", S + RIGHT * 0.16 + FWD * 0.3 + UP * (0.22 + bob), RIGHT * 0.5 - UP - FWD * 0.1)
        aim("RightHand", FWD * 0.3 + UP)

    def lantern_setup():
        lantern_pose(0.0)
        H = world_head("RightHand")
        place = Matrix.Translation(H - UP * 0.2 + FWD * 0.03)
        add_prop(LANTERN, "RightHand", place, 0.34)

    made.append(bake("lantern", lantern_pose, setup=lantern_setup).name)

if FAN:
    if SCARF:
        at = [float(x) for x in SCARF.split(",")]
        rig.data.pose_position = "REST"
        view.update()
        fan_pose.scarf(R, body, at[:2], at[2:])
        rig.data.pose_position = "POSE"
        view.update()

    def hop(z):
        """The whole body z metres up, now."""
        pb = rig.pose.bones["Hips"]
        m = pb.matrix.copy()
        m.translation += R.W_INV.to_3x3() @ (UP * z)
        pb.matrix = m
        view.update()

    def roar_pose(t):
        p = t * 4.0 % 1.0                        # four hops a loop, the fists pumping with them
        hop(0.2 * math.sin(math.pi * min(p / 0.7, 1.0)))
        k = math.sin(math.tau * p)
        R.up(0.86 + 0.1 * k, 0.86 - 0.1 * k)

    def slump_pose(t):
        R.on_head()
        R.bow(0.05 * math.sin(math.tau * t))

    made.append(bake("roar", roar_pose).name)
    made.append(bake("slump", slump_pose).name)
    made.append(bake("bang", R.bang).name)

DROP = []                        # clips only used to make others
if CAST:
    import cast_pose                            # noqa: E402
    cast_pose.make(CAST, R, bake, add_prop, os.path.abspath(PROP), DROP)

for img in bpy.data.images:     # the body's texture TEX, a held prop's half that (it is a hand's size)
    size = TEX if img in BODY_IMAGES else TEX // 2
    if img.size[0] > size:
        img.scale(size, size * img.size[1] // img.size[0])
for a in list(bpy.data.actions):
    if a.name in DROP:
        bpy.data.actions.remove(a)
if "idle" not in KEEP:
    bpy.data.actions.remove(bpy.data.actions["idle"])
set_action(bpy.data.actions[0] if bpy.data.actions else None)
os.makedirs(os.path.dirname(os.path.abspath(OUT)), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=os.path.abspath(OUT), export_format="GLB", export_animations=True,
                          export_animation_mode="ACTIONS", export_force_sampling=True, export_frame_range=False,
                          export_def_bones=False, export_optimize_animation_size=True,
                          export_image_format="JPEG", export_jpeg_quality=84)
print("PATRON %s: %d -> %d triangles, clips %s" % (os.path.basename(OUT), tris0, tris1,
                                                     ",".join(sorted(a.name for a in bpy.data.actions))))
