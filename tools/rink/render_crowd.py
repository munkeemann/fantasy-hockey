"""The crowd sprites for the Rowdy Alehouse (#51), in background Blender: each patron GLB drawn flat from the front
(orthographic, a little from above, transparent), two frames (arms up in its cheer, arms down), into <out_dir>/<name>_<frame>.png.
tools/rink/tavern_assets.py --crowd runs this and packs the cells into assets/rink/tavern/crowd.png.

  blender -b --factory-startup --python tools/rink/render_crowd.py -- <out_dir> <patron.glb>[@clip:frame,clip:frame] ...

A patron given as <patron.glb>@clip:frame,clip:frame is drawn at those two moments instead (the elven arena's
lantern bearers, #203: @lantern:1,lantern:16); its cells are named after the file as before.

Every cell is the same 1.25 x 2.5 m of the world (128 x 256 px), its bottom on the feet, so the sprites keep the
characters' sizes (a gnome is small in its cell). The light is soft and from the front: the game lights them again.
"""
import bpy, math, os, sys
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
OUT = argv[0]
FRAMES = [("cheer", 9), ("idle_b", 12)]   # arms up, arms down
W, H = 1.25, 2.5

scene = bpy.context.scene
engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else "BLENDER_EEVEE"
scene.render.resolution_x = 256
scene.render.resolution_y = 512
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
cam.location = Vector((0.0, -10.0 * math.cos(el), H * 0.5 + 10.0 * math.sin(el)))
cam.rotation_euler = (Vector((0.0, 0.0, H * 0.5)) - cam.location).to_track_quat("-Z", "Y").to_euler()

for spec in argv[1:]:
    glb, _, fr = spec.partition("@")
    frames = [(c.split(":")[0], int(c.split(":")[1])) for c in fr.split(",")] if fr else FRAMES
    keep = {sun, cam}
    for o in list(bpy.data.objects):
        if o not in keep:
            bpy.data.objects.remove(o, do_unlink=True)
    for a in list(bpy.data.actions):
        bpy.data.actions.remove(a)
    bpy.ops.import_scene.gltf(filepath=glb)
    rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    name = os.path.splitext(os.path.basename(glb))[0]
    for k, (clip, frame) in enumerate(frames):
        act = bpy.data.actions[clip]
        rig.animation_data.action = act
        if hasattr(rig.animation_data, "action_slot") and len(act.slots) > 0:
            rig.animation_data.action_slot = act.slots[0]
        scene.frame_set(frame)
        scene.render.filepath = os.path.join(OUT, "%s_%d.png" % (name, k))
        bpy.ops.render.render(write_still=True)
    print("CROWD", name)
