"""Renders a sheet exported by tools/skaters/scene_shot.gd, in background Blender (no window): one picture per
skater (the others hidden), from the same direction, pasted into a grid with each cell's label.

blender -b --factory-startup --python tools/skaters/render_shot.py -- <shot.glb> <shot.json> <out.jpg|png> [--frames=<dir>]
(--frames: also keeps every cell as <dir>/000.png, 001.png ...: the frames of a clip, tools/skaters/carry_strip.gd;
--frame0=N numbers them from N: a long clip is rendered a dozen frames a run, many skinned characters in one scene
render slowly)

Ice under everything (a 0.25 m grid on it), a sun and a fill light, an orthographic camera per cell (json: dir from
the skater toward the camera in Godot axes, h = the height it looks at, ortho = metres across), the label in the
cell's bottom-left corner. Everything the game draws in the team colour comes through glTF as it is.
"""
import bpy, json, math, os, sys
import numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
FRAMES = next((a.split("=", 1)[1] for a in argv if a.startswith("--frames=")), "")
FRAME0 = int(next((a.split("=", 1)[1] for a in argv if a.startswith("--frame0=")), "0"))
glb, info_path, out = [a for a in argv if not a.startswith("--")]
info = json.load(open(info_path))
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
bpy.ops.import_scene.gltf(filepath=os.path.abspath(glb))


def conv(v):
    """glTF y-up (x, y, z) -> Blender (x, -z, y)."""
    return Vector((v[0], -v[2], v[1]))


scene = bpy.context.scene
for o in list(bpy.data.objects):
    if o.type in ("CAMERA", "LIGHT"):
        bpy.data.objects.remove(o, do_unlink=True)


def material(name, col, rough=0.5):
    m = bpy.data.materials.new(name)
    try:
        m.use_nodes = True
    except (AttributeError, TypeError):
        pass
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Roughness"].default_value = rough
    return m


# which objects belong to which cell
cells = info["cells"]
owner = {}
for o in bpy.data.objects:
    p = o
    while p is not None:
        n = p.name.split(".")[0]
        if n.startswith("cell_") or n.startswith("puck_"):
            owner[o] = int(n.split("_")[1])
            break
        p = p.parent

bpy.ops.mesh.primitive_plane_add(size=400, location=(0, 0, -0.003))
ice = bpy.context.active_object
ice.data.materials.append(material("ice", (0.80, 0.85, 0.91), 0.3))
grid_m = material("grid", (0.55, 0.65, 0.8), 0.6)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scene.collection.objects.link(cam)
cam.data.type = "ORTHO"
cam.data.ortho_scale = info["ortho"]
cam.data.clip_end = 200
scene.camera = cam
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
sun.data.energy = 3.0
sun.data.angle = math.radians(4)
sun.rotation_euler = (math.radians(38), math.radians(8), math.radians(-30))
scene.collection.objects.link(sun)
fill = bpy.data.objects.new("fill", bpy.data.lights.new("fill", "SUN"))
fill.data.energy = 1.1
fill.data.use_shadow = False
fill.rotation_euler = (math.radians(65), 0, math.radians(160))
scene.collection.objects.link(fill)
w = bpy.data.worlds.new("w")
w.use_nodes = True
bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs[0].default_value = (0.42, 0.47, 0.55, 1)
bg.inputs[1].default_value = 0.8
scene.world = w
eng = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in eng else "BLENDER_EEVEE"
cw, ch = info["res"]
scene.render.resolution_x, scene.render.resolution_y = cw, ch
try:
    scene.view_settings.view_transform = "AgX"
except TypeError:
    pass
if hasattr(scene.eevee, "taa_render_samples"):
    scene.eevee.taa_render_samples = 16
d = conv(info["dir"]).normalized()
txt_mat = material("label", (0.04, 0.05, 0.08), 0.8)
tmp = os.path.splitext(os.path.abspath(out))[0] + "_cells"
os.makedirs(tmp, exist_ok=True)
paths = []
for i, c in enumerate(cells):
    centre = conv(c["pos"])
    for o, k in owner.items():
        o.hide_render = k != i
    look = centre + Vector((0, 0, info["h"]))
    cam.location = look + d * 30.0
    cam.rotation_euler = (look - cam.location).to_track_quat("-Z", "Y").to_euler()
    # a 0.25 m grid under this one (to see the skates slide or sink)
    lines = []
    for j in range(-6, 7):
        for axis in (0, 1):
            bpy.ops.mesh.primitive_cube_add(size=1, location=(centre.x + (j * 0.25 if axis == 0 else 0),
                                                              centre.y + (j * 0.25 if axis == 1 else 0), -0.002))
            ln = bpy.context.active_object
            ln.scale = (0.008, 3.0, 0.001) if axis == 0 else (3.0, 0.008, 0.001)
            ln.data.materials.append(grid_m)
            lines.append(ln)
    # the label, in the camera's plane at the bottom left
    cu = bpy.data.curves.new("lbl", "FONT")
    cu.body = c["text"]
    cu.size = info["ortho"] * 0.055
    tob = bpy.data.objects.new("lbl", cu)
    tob.data.materials.append(txt_mat)
    scene.collection.objects.link(tob)
    tob.rotation_euler = cam.rotation_euler
    bpy.context.view_layer.update()
    R = cam.matrix_world.to_3x3()
    hw = info["ortho"] * 0.5 * min(1.0, cw / ch)         # the ortho size spans the longer side
    hh = info["ortho"] * 0.5 * min(1.0, ch / cw)
    tob.location = cam.location + R @ Vector((-hw * 0.96, -hh * 0.93, -5.0))
    scene.render.filepath = os.path.join(tmp, "%02d.png" % i)
    bpy.ops.render.render(write_still=True)
    paths.append(scene.render.filepath)
    bpy.data.objects.remove(tob, do_unlink=True)
    for ln in lines:
        bpy.data.objects.remove(ln, do_unlink=True)

cols = info["cols"]
rows = (len(cells) + cols - 1) // cols
sheet = np.ones((rows * ch, cols * cw, 4), dtype=np.float32)
sheet[..., :3] = 0.25
for i, p in enumerate(paths):
    img = bpy.data.images.load(p)
    px = np.array(img.pixels[:], dtype=np.float32).reshape(ch, cw, 4)
    r, c = divmod(i, cols)
    rr = rows - 1 - r
    sheet[rr * ch:(rr + 1) * ch, c * cw:(c + 1) * cw] = px
    sheet[rr * ch:(rr + 1) * ch, c * cw:c * cw + 1, :3] = 0.25      # cell borders
    sheet[rr * ch:rr * ch + 1, c * cw:(c + 1) * cw, :3] = 0.25
    bpy.data.images.remove(img)
    if FRAMES:
        os.makedirs(FRAMES, exist_ok=True)
        os.replace(p, os.path.join(FRAMES, "%03d.png" % (FRAME0 + i)))
    else:
        os.remove(p)
os.rmdir(tmp)
im = bpy.data.images.new("sheet", cols * cw, rows * ch, alpha=True)
im.pixels = sheet.ravel()
im.filepath_raw = os.path.abspath(out)
if out.lower().endswith(".jpg"):           # the sheets kept in docs/: JPEG, a tenth the size
    scene.render.image_settings.file_format = "JPEG"
    scene.render.image_settings.quality = 86
    scene.view_settings.view_transform = "Standard"     # the cells already went through AgX
    scene.view_settings.look = "None"
    im.save_render(os.path.abspath(out), scene=scene)
else:
    im.file_format = "PNG"
    im.save()
print("RENDERED", out)
