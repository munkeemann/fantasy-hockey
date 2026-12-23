"""A low-poly character (or its stick) beside the original, in one picture (#503): the original above, the new one below, from the
front, three-quarter, side and back, and the face.

    blender -b --factory-startup --python tools/skaters/lowpoly_look.py -- <look> <out.jpg> [--stick]
"""
import bpy, math, os, sys
import numpy as np
from mathutils import Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_all as B

look, out = sys.argv[sys.argv.index("--") + 1:][:2]
STICK = "--stick" in sys.argv
if STICK:
    files = [os.path.join(B.ROOT, "assets", "sticks", f) for f in (B.STICK_MODELS.get(look), look + "_lowpoly_stick.glb") if f]
    views, W, HI = ((0, None), (40, None), (180, None)), 300, 640
else:
    files = [os.path.join(B.SR, n + "_anims.glb") for n in (B.LOOKS[look][0], look + "_lowpoly")]
    views, W, HI = ((0, None), (40, None), (90, None), (180, None), (0, 1), (35, 1)), 460, 460
rows, box = [], None
for f in files:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=f)
    head = None
    for o in bpy.data.objects:
        if o.type == "ARMATURE":
            o.data.pose_position = "REST"
            head = [o.matrix_world @ o.data.bones[n].head_local for n in ("Head", "head_end")]
    bpy.context.view_layer.update()
    obs = [o for o in bpy.data.objects if o.type == "MESH" and not o.name.startswith("Ico")]
    P = np.array([o.matrix_world @ v.co for o in obs for v in o.data.vertices])
    if box is None:                      # both at the original's scale
        box = P.min(0), P.max(0)
    print("LOOK %s: %d triangles, %s to %s" % (os.path.basename(f), sum(len(o.data.polygons) for o in obs), P.min(0).round(2), P.max(0).round(2)))
    sc = bpy.context.scene
    eng = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
    sc.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in eng else "BLENDER_EEVEE"
    sc.render.resolution_x, sc.render.resolution_y = W, HI
    sc.view_settings.view_transform = "Standard"
    w = sc.world = bpy.data.worlds.new("w")
    w.use_nodes = True
    b = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    b.inputs[0].default_value, b.inputs[1].default_value = (.42, .5, .62, 1), .8
    sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN"))
    sun.data.energy, sun.rotation_euler = 3, (.8, .15, .5)
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    cam.data.type = "ORTHO"
    sc.collection.objects.link(sun)
    sc.collection.objects.link(cam)
    sc.camera = cam
    lo, hi = box
    row = []
    for i, (a, face) in enumerate(views):
        mid, size = Vector((lo + hi) / 2), float(max(hi - lo)) * 1.06
        if face:
            n = (head[1] - head[0]).length
            mid, size = (head[0] + head[1]) / 2 + Vector((0, -.2 * n, .05 * n)), n * 2.4
        r = math.radians(a)
        d = Vector((math.sin(r), -math.cos(r), .12)).normalized()
        cam.data.ortho_scale = size
        cam.location = mid + d * 8
        cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.abspath(out) + "_%d.png" % i
        bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(sc.render.filepath)
        row.append(np.array(im.pixels[:], dtype=np.float32).reshape(HI, W, 4))
        bpy.data.images.remove(im)
        os.remove(sc.render.filepath)
    rows.append(np.concatenate(row, 1))
sheet = np.concatenate(rows[::-1], 0) if not STICK else np.concatenate(rows, 1)
im = bpy.data.images.new("sheet", sheet.shape[1], sheet.shape[0])
im.pixels = sheet.ravel()
im.filepath_raw, im.file_format = os.path.abspath(out), "JPEG"
im.save()
print("LOOKED", out)
