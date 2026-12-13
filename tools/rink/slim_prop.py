"""Makes a prop lighter, in background Blender (#51): every mesh decimated so the model has about N triangles in all,
materials and textures kept. The tavern places most of its props dozens of times and sees them from 5 m or more, so
they don't need Meshy's full count (tools/rink/tavern_assets.py --props runs it for the props given a count).

    blender -b --factory-startup --python tools/rink/slim_prop.py -- <in.glb> <out.glb> <triangles>
"""
import bpy, os, sys

argv = sys.argv[sys.argv.index("--") + 1:]
src, dst, want = argv[0], argv[1], int(argv[2])
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
bpy.ops.import_scene.gltf(filepath=os.path.abspath(src))
meshes = [o for o in bpy.data.objects if o.type == "MESH"]


def tris(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


before = sum(tris(o) for o in meshes)
ratio = min(1.0, want / max(before, 1))
if ratio < 0.98:
    for o in meshes:
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        m = o.modifiers.new("slim", "DECIMATE")
        m.ratio = ratio
        m.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=m.name)
after = sum(tris(o) for o in meshes)
bpy.ops.export_scene.gltf(filepath=os.path.abspath(dst), export_format="GLB", export_animations=False,
                          export_image_format="JPEG", export_jpeg_quality=84)
print("SLIM %s: %d -> %d triangles" % (os.path.basename(dst), before, after))
