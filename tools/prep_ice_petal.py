"""The petal of the Sorcerer's ice flower (#257): Meshy's straight petal (assets/fx/src/ice_petal_meshy.glb, made from a
picture of one petal of the owner's pick, look 2 of docs/concept/freeze_puck.jpg) stood on its foot, 1 m tall, and bowed
like a real petal, its belly out and its tip back in, so seven of them close into a bud.

    $BLENDER -b --factory-startup --python tools/prep_ice_petal.py

Writes assets/fx/ice_petal.glb: its foot at the origin, y up, its outer side toward +z (FrozenPuckView turns and sizes
it). Then --import.
"""
import math
import os

import bpy

BOW = 0.16       # how far the belly stands out, in petal heights
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(HERE, "assets", "fx", "src", "ice_petal_meshy.glb")
OUT = os.path.join(HERE, "assets", "fx", "ice_petal.glb")

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
ob = [o for o in bpy.data.objects if o.type == "MESH"][0]
me = ob.data
me.transform(ob.matrix_world)
lo = min(v.co.z for v in me.vertices)
tall = max(v.co.z for v in me.vertices) - lo
for v in me.vertices:
    x, y, z = v.co.x / tall, v.co.y / tall, (v.co.z - lo) / tall
    v.co = (x, y - BOW * math.sin(math.pi * z), z)      # Blender's -y is glTF's +z: out
me.update()
for o in list(bpy.data.objects):
    if o != ob:
        bpy.data.objects.remove(o)
ob.parent = None
ob.matrix_world.identity()
ob.name = me.name = "IcePetal"
ob.select_set(True)
bpy.context.view_layer.objects.active = ob
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_image_format="JPEG",
                          export_animations=False)
print("PETAL %d triangles, %d bytes" % (len(me.polygons), os.path.getsize(OUT)))
