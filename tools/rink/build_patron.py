"""One tavern patron for the Rowdy Alehouse (#51), in background Blender: a Spoken Realms character made lean for a
crowd (about 3000 triangles, a 512 px texture, only the clips the tavern plays), optionally holding a prop with a
clip of its own:

  blender -b --factory-startup --python tools/rink/build_patron.py -- <src_anims.glb> <out.glb>
      [--tris=3000] [--tex=512] [--keep=idle,cheer,...] [--tray=<tray.glb>] [--lute=<lute.glb>]
      [--lantern=<lantern.glb>]

--tray adds the clip "tray": the idle with the right hand up by the shoulder, palm up, a tray of tankards on it (a
serving maid). --lute adds "lute": the idle with a lute held across the belly, the left hand on its neck, the right
strumming. --lantern adds "lantern" (the elven arena, #203): the idle with the right hand held out in front at
head height, a lantern hanging from it, bobbing a little. The prop is part of the mesh (a second material), skinned to one bone, so it costs no node of its own.
tools/rink/tavern_assets.py runs this for every patron. The characters face -y in Blender, their left is +x.
"""
import bpy, math, os, sys
from mathutils import Matrix, Vector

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


W = rig.matrix_world
W_INV = W.inverted()


def world_head(name):
    return W @ rig.pose.bones[name].head


def bone_world(name):
    """The posed bone's matrix in world space (without the armature's 0.01 scale on its axes)."""
    M = W @ rig.pose.bones[name].matrix
    loc, q, _ = M.decompose()
    return Matrix.Translation(loc) @ q.to_matrix().to_4x4()


def rest_world(name):
    M = W @ rig.data.bones[name].matrix_local
    loc, q, _ = M.decompose()
    return Matrix.Translation(loc) @ q.to_matrix().to_4x4()


def aim(name, d_world):
    """Turns a posed bone about its head so its length (y axis) points along d_world; children follow."""
    pb = rig.pose.bones[name]
    cur = pb.matrix.copy()
    head = cur.translation.copy()
    y = (cur.to_3x3() @ Vector((0, 1, 0))).normalized()
    d = (W_INV.to_3x3() @ d_world).normalized()
    q = y.rotation_difference(d)
    pb.matrix = Matrix.Translation(head) @ q.to_matrix().to_4x4() @ Matrix.Translation(-head) @ cur
    view.update()


def rest_len(a, b):
    return ((W @ rig.data.bones[b].head_local) - (W @ rig.data.bones[a].head_local)).length


def reach(side, target, pole):
    """Two-bone IK in world space: the upper arm and forearm of `side` ("Left"/"Right") put the hand's root on
    `target`, the elbow bent toward `pole`."""
    up, lo, hand = side + "Arm", side + "ForeArm", side + "Hand"
    a, b = rest_len(up, lo), rest_len(lo, hand)
    S = world_head(up)
    t = target - S
    d = min(t.length, (a + b) * 0.999)
    u = t.normalized()
    v = (pole - u * pole.dot(u)).normalized()
    ca = (a * a + d * d - b * b) / (2.0 * a * d)
    ang = math.acos(max(-1.0, min(1.0, ca)))
    E = S + (u * math.cos(ang) + v * math.sin(ang)) * a
    aim(up, E - S)
    aim(lo, (S + u * d) - E)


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
    lo = Vector((1e9,) * 3)
    hi = Vector((-1e9,) * 3)
    for vx in me.vertices:
        lo = Vector(map(min, lo, vx.co))
        hi = Vector(map(max, hi, vx.co))
    k = length / max(hi - lo)
    ctr = (lo + hi) * 0.5
    # rest placement: where the bone's rest puts what the pose at frame 0 puts at place_world
    R = rest_world(bone) @ bone_world(bone).inverted() @ place_world
    for vx in me.vertices:
        vx.co = R @ ((vx.co - ctr) * k)
    prop.matrix_world = Matrix.Identity(4)
    vg = prop.vertex_groups.new(name=bone)
    vg.add(list(range(len(me.vertices))), 1.0, "REPLACE")
    select_only(body)
    prop.select_set(True)
    view.objects.active = body
    bpy.ops.object.join()


def bake(name, pose_fn, src="idle", setup=None):
    """A new clip `name`: `src` with pose_fn(frame_fraction) laid over each frame (arms aimed and reached)."""
    act = bpy.data.actions[src]
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    set_action(act)
    frames = {}
    for f in range(f0, f1 + 1):
        bpy.context.scene.frame_set(f)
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


RIGHT = Vector((-1, 0, 0))   # the character's right, forward, up in Blender
FWD = Vector((0, -1, 0))
UP = Vector((0, 0, 1))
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

for img in bpy.data.images:     # the body's texture TEX, a held prop's half that (it is a hand's size)
    size = TEX if img in BODY_IMAGES else TEX // 2
    if img.size[0] > size:
        img.scale(size, size * img.size[1] // img.size[0])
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
