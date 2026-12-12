"""A quick look at a built skater's clips straight from its GLB (background Blender): one row of frames per clip.
For iterating on skate_poses.py; the real check goes through the game's view (scene_shot.gd + render_shot.py).

blender -b --factory-startup --python tools/skaters/quick_sheet.py -- <skater.glb> <out.png> [--clips a,b] [--n 5]
        [--view side|front|three]
"""
import bpy, math, os, sys
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]


def opt(name, default=""):
    return argv[argv.index(name) + 1] if name in argv else default


GLB, OUT = argv[0], argv[1]
N = int(opt("--n", "5"))
VIEW = opt("--view", "three")
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
bpy.ops.import_scene.gltf(filepath=os.path.abspath(GLB))
rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
acts = [a.name for a in bpy.data.actions]
want = [c for c in opt("--clips").split(",") if c] or acts
want = [c for c in want if c in acts]
tops = [o for o in bpy.data.objects if o.parent is None]

# one copy of the character per cell: row = clip, column = moment
rows = []
H = 2.2
for r, clip in enumerate(want):
    act = bpy.data.actions[clip]
    f0, f1 = act.frame_range
    for c in range(N):
        f = f0 + (f1 - f0) * (c / max(1, N - 1))
        rows.append((r, c, clip, f))

scene = bpy.context.scene
eng = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in eng else "BLENDER_EEVEE"
scene.render.resolution_x, scene.render.resolution_y = 300, 300
scene.render.film_transparent = False
try:
    scene.view_settings.view_transform = "Standard"
except TypeError:
    pass
w = bpy.data.worlds.new("w")
w.use_nodes = True
next(n for n in w.node_tree.nodes if n.type == "BACKGROUND").inputs["Color"].default_value = (0.35, 0.38, 0.42, 1)
scene.world = w
bpy.ops.mesh.primitive_plane_add(size=12, location=(0, 0, 0))
ice = bpy.context.active_object
im = bpy.data.materials.new("ice")
im.use_nodes = True
next(n for n in im.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.55, 0.6, 0.66, 1)
ice.data.materials.append(im)
# the puck where Skater.blade() puts it, and a grid of 0.25 m lines
bpy.ops.mesh.primitive_cylinder_add(radius=0.038, depth=0.025, location=(0.35, -0.85, 0.0127))
puck = bpy.context.active_object
pm = bpy.data.materials.new("puck")
pm.use_nodes = True
next(n for n in pm.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.02, 0.02, 0.02, 1)
puck.data.materials.append(pm)
lm = bpy.data.materials.new("line")
lm.use_nodes = True
next(n for n in lm.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.3, 0.45, 0.8, 1)
for i in range(-8, 9):
    for axis in (0, 1):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(i * 0.25 if axis == 0 else 0, i * 0.25 if axis == 1 else 0, 0.001))
        ln = bpy.context.active_object
        ln.scale = (0.006, 4.0, 0.001) if axis == 0 else (4.0, 0.006, 0.001)
        ln.data.materials.append(lm)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scene.collection.objects.link(cam)
cam.data.type = "ORTHO"
cam.data.ortho_scale = H * 1.25
pos = {"side": Vector((-6, 0, 0.95)), "front": Vector((0, -6, 0.95)), "three": Vector((-4.2, -4.2, 2.6)),
       "back": Vector((0.5, 6, 1.6)), "top": Vector((0, -0.4, 6))}[VIEW]
cam.location = pos
look = Vector((0, -0.25, 0.8)) if VIEW != "top" else Vector((0, -0.4, 0))
cam.rotation_euler = (look - cam.location).to_track_quat("-Z", "Y").to_euler()
scene.camera = cam
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
sun.rotation_euler = (0.6, 0.15, -0.9)
sun.data.energy = 1.6
scene.collection.objects.link(sun)
tmp = os.path.splitext(OUT)[0] + "_cells"
os.makedirs(tmp, exist_ok=True)
paths = []
for r, c, clip, f in rows:
    rig.animation_data.action = bpy.data.actions[clip]
    if hasattr(rig.animation_data, "action_slot") and len(bpy.data.actions[clip].slots) > 0:
        rig.animation_data.action_slot = bpy.data.actions[clip].slots[0]
    scene.frame_set(int(round(f)))
    p = os.path.join(tmp, "%s_%d.png" % (clip, c))
    scene.render.filepath = p
    bpy.ops.render.render(write_still=True)
    paths.append((r, c, p))

# paste the cells into one sheet
import numpy as np
cw, chh = 300, 300
sheet = np.ones(((len(want)) * chh, N * cw, 4), dtype=np.float32)
for r, c, p in paths:
    img = bpy.data.images.load(p)
    px = np.array(img.pixels[:], dtype=np.float32).reshape(chh, cw, 4)
    rr = len(want) - 1 - r
    sheet[rr * chh:(rr + 1) * chh, c * cw:(c + 1) * cw] = px
    bpy.data.images.remove(img)
out = bpy.data.images.new("sheet", N * cw, len(want) * chh, alpha=True)
out.pixels = sheet.ravel()
out.filepath_raw = OUT
out.file_format = "PNG"
out.save()
for _, _, p in paths:
    os.remove(p)
os.rmdir(tmp)
print("SHEET", OUT, want)
