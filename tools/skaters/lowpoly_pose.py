"""A built low-poly skater (assets/skaters/<look>_lowpoly.glb) in its clips, in Blender alone (#503): front three-quarter above, from
behind below, the last two in the other side's colour. For looking at a body while modelling it: do sleeves, skirt and hands hold up?

    blender -b --factory-startup --python tools/skaters/lowpoly_pose.py -- <look> <out.jpg> [clip@part ...]
"""
import bpy, math, os, sys
import numpy as np
from mathutils import Vector
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
a = sys.argv[sys.argv.index("--") + 1:]
look, out, W = a[0], os.path.abspath(a[1]), 400
goalie = look.endswith("goalie")
SHOTS = a[2:] or (["goalie_idle@0", "goalie_save@.5", "goalie_cover@.5"] if goalie else []) or ["skate_glide@0", "skate_stride@.3", "shoot_windup@1", "check@.5", "celebrate@.5", "skate_glide@0"]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "skaters", look + "_lowpoly.glb"))
rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
names = {x.name.split("|")[-1].replace("_Armature", ""): x for x in bpy.data.actions}
print("CLIPS", sorted(names))
sc = bpy.context.scene
eng = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
sc.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in eng else "BLENDER_EEVEE"
sc.render.resolution_x = sc.render.resolution_y = W
sc.view_settings.view_transform = "Standard"
w = sc.world = bpy.data.worlds.new("w")
w.use_nodes = True
b = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
b.inputs[0].default_value, b.inputs[1].default_value = (.42, .5, .62, 1), .8
sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN"))
sun.data.energy, sun.rotation_euler = 3, (.8, .15, .5)
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
cam.data.type = "ORTHO"
for o in (sun, cam):
    sc.collection.objects.link(o)
sc.camera = cam
tall = max(1.2, (rig.matrix_world @ rig.data.bones["head_end"].head_local).z)
cam.data.ortho_scale = tall * 1.42


def team(t):
    im = bpy.data.images.load(os.path.join(ROOT, "assets", "skaters", "%s_lowpoly_team%d.jpg" % (look, t)))
    for m in bpy.data.materials:
        if not m.node_tree:
            continue
        for n in m.node_tree.nodes:
            if m.name.startswith("fb_team") and n.type == "BSDF_PRINCIPLED":
                n.inputs["Base Color"].default_value = ((.03, .26, 1, 1), (1, .17, .01, 1))[t]
            elif not m.name.startswith("fb_") and n.type == "TEX_IMAGE":
                n.image = im


cols = []
for i, s in enumerate(SHOTS):
    clip, part = s.split("@")
    team(1 if i >= len(SHOTS) - 2 else 0)
    act = names.get(clip) or next((v for k, v in sorted(names.items()) if k.startswith(clip)), None)
    if act is None:
        print("no clip", clip)
        continue
    rig.animation_data_create()
    for t in list(rig.animation_data.nla_tracks):
        rig.animation_data.nla_tracks.remove(t)
    rig.animation_data.action = act
    if getattr(act, "slots", None):
        rig.animation_data.action_slot = act.slots[0]
    f0, f1 = act.frame_range
    f = f0 + (f1 - f0) * float(part)
    sc.frame_set(int(f), subframe=f % 1)
    h = rig.matrix_world @ rig.pose.bones["Hips"].head
    col = []
    for ang in (180 - 215, 145):
        r = math.radians(ang)
        d = Vector((math.sin(r), -math.cos(r), .30)).normalized()
        cam.location = Vector((h.x, h.y, tall * .52)) + d * 10
        cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = out + "_t.png"
        bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(sc.render.filepath)
        col.append(np.array(im.pixels[:], dtype=np.float32).reshape(W, W, 4))
        bpy.data.images.remove(im)
    cols.append(np.concatenate(col[::-1], 0))
os.remove(out + "_t.png")
sheet = np.concatenate(cols, 1)
im = bpy.data.images.new("sheet", sheet.shape[1], sheet.shape[0])
im.pixels = sheet.ravel()
im.filepath_raw, im.file_format = out, "JPEG"
im.save()
print("POSED", out)
