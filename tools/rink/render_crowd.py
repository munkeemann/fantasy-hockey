"""The painted crowds of the three arenas (#51, #203, #483), in background Blender: each fan drawn flat from the front
(orthographic, a little from above, transparent), one picture a pose, into <out>/<name>_<n>.png. tools/rink/fan_assets.py
(the castle), tavern_assets.py and elven_assets.py --crowd write the job, run this and pack the cells into the
arena's crowd.png with crowd_sheet.py.

  blender -b --factory-startup --python tools/rink/render_crowd.py -- <job.json>

The job: {"out": folder, "w": metres, "h": metres, "px": [w, h], "base": metres the feet of a standing fan are above the
cell's bottom, "cells": [{"name", "glb", "poses": [...], and for the castle "tex": a team-coloured texture, "scarf":
[u, v, u, v] (where that texture has the team's cloth and something pale), "banner": [r, g, b] (linear)}]}.

Poses (fan_pose.py): sit (hands on the knees, the seat at `base`), stand (hands clasped), talk, up (both arms high), up2
(one high, one bent), slump (hands on the head); lantern, lantern2, lantern_up, lantern_slump (the elven bearers, the
lantern still in the right hand); or clip:frame as the model has it.

Every cell is the same size in the world, so the sprites keep the characters' sizes (a gnome is small in its cell). The
light is soft and from the front: the game lights them again.
"""
import bpy, json, math, os, sys
from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fan_pose   # noqa: E402

job = json.load(open(sys.argv[sys.argv.index("--") + 1]))
OUT, W, H, BASE = job["out"], job["w"], job["h"], job.get("base", 0.0)

scene = bpy.context.scene
engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else "BLENDER_EEVEE"
scene.render.resolution_x, scene.render.resolution_y = job["px"]
scene.render.film_transparent = True
scene.render.image_settings.color_mode = "RGBA"
try:
    scene.view_settings.view_transform = "Standard"
except TypeError:
    pass
w = bpy.data.worlds.new("w")
w.use_nodes = True
bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs[0].default_value = (0.75, 0.7, 0.65, 1.0)
bg.inputs[1].default_value = 0.9
scene.world = w
sun = bpy.data.objects.new("key", bpy.data.lights.new("key", "SUN"))
sun.data.energy = 2.2
sun.rotation_euler = (math.radians(55), 0.0, math.radians(-20))
scene.collection.objects.link(sun)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
cam.data.type = "ORTHO"
cam.data.ortho_scale = H
cam.data.sensor_fit = "VERTICAL"
scene.collection.objects.link(cam)
scene.camera = cam
el = math.radians(8.0)


def stand_cam(z):
    """The camera with height z of the world in the middle of the cell."""
    cam.location = Vector((0.0, -10.0 * math.cos(el), z + 10.0 * math.sin(el)))
    cam.rotation_euler = (Vector((0.0, 0.0, z)) - cam.location).to_track_quat("-Z", "Y").to_euler()


def clip(rig, name, frame):
    act = bpy.data.actions[name]
    rig.animation_data.action = act
    if hasattr(rig.animation_data, "action_slot") and len(act.slots) > 0:
        rig.animation_data.action_slot = act.slots[0]
    scene.frame_set(frame)
    bpy.context.view_layer.update()
    # the pose kept, the clip let go: a render works the clip out again, and the arms would drop back to it
    pose = [(pb, pb.matrix_basis.copy()) for pb in rig.pose.bones]
    rig.animation_data.action = None
    for pb, m in pose:
        pb.matrix_basis = m
    bpy.context.view_layer.update()


for c in job["cells"]:
    for o in list(bpy.data.objects):
        if o not in (sun, cam):
            bpy.data.objects.remove(o, do_unlink=True)
    for a in list(bpy.data.actions):
        bpy.data.actions.remove(a)
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(c["glb"]))
    rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    body = next(o for o in bpy.data.objects if o.type == "MESH" and o.find_armature() == rig)
    for pb in rig.pose.bones:
        pb.rotation_mode = "QUATERNION"
    R = fan_pose.Rig(rig, body)
    if c.get("tex"):
        img = bpy.data.images.load(os.path.abspath(c["tex"]))
        for m in body.data.materials:
            for n in m.node_tree.nodes:
                if n.type == "TEX_IMAGE":
                    n.image = img
    if c.get("scarf"):
        fan_pose.scarf(R, body, c["scarf"][:2], c["scarf"][2:])
    for k, pose in enumerate(c["poses"]):
        z = H * 0.5 - BASE
        sway = 0.0
        high = 0.5
        if c.get("banner"):         # (it has to fit in the cell)
            high = min(0.6, (H - BASE - 0.9 - R.rest_head("RightArm").z) / R.arm())
        if pose == "sit":
            clip(rig, "sit", 10)
            R.knees()
            z += R.world_head("Hips").z - 0.09 * R.rest_head("Hips").z     # the seat at the feet's line of the others
        elif pose == "stand":
            clip(rig, "idle", 12)
            R.clasp()
        elif pose == "talk":
            clip(rig, "talk", 12)
        elif pose == "up":
            clip(rig, "idle", 5)
            R.up(high if c.get("banner") else 0.96, 0.9)
            sway = 0.12
        elif pose == "up2":
            clip(rig, "idle_b", 12)
            R.up(min(0.5, high) if c.get("banner") else 0.5, 0.96)
            sway = -0.2
        elif pose == "slump":
            clip(rig, "idle", 12)
            R.on_head(("Left",) if c.get("banner") else ("Right", "Left"))
        elif pose.startswith("lantern"):
            clip(rig, "lantern", 16 if pose == "lantern2" else 1)
            if pose == "lantern_up":
                R.reach("Left", R.world_head("LeftArm") + (fan_pose.UP * 0.95 - fan_pose.RIGHT * 0.2) * R.arm(),
                        -fan_pose.RIGHT)
            elif pose == "lantern_slump":
                R.on_head(("Left",))
        else:
            cl, _, fr = pose.partition(":")
            clip(rig, cl, int(fr))
        flag = []
        if c.get("banner"):
            if pose in ("sit", "stand", "talk", "slump"):     # at rest the banner leans on the shoulder
                R.reach("Right", R.world_head("RightArm") + (fan_pose.FWD * 0.35 - fan_pose.UP * 0.35 + fan_pose.RIGHT * 0.3)
                        * R.arm(), fan_pose.RIGHT - fan_pose.UP)
                sway = -0.15
            flag = fan_pose.banner(R, c["banner"], sway)
        stand_cam(z)
        scene.render.filepath = os.path.join(OUT, "%s_%d.png" % (c["name"], k))
        bpy.ops.render.render(write_still=True)
        for o in flag:
            bpy.data.objects.remove(o, do_unlink=True)
        for pb in rig.pose.bones:
            pb.matrix_basis.identity()
    print("CROWD", c["name"])
