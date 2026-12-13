"""The UV islands of a built skater's body (the character's own painted texture), for tools/skaters/team_shade.py:
each island's area, where it sits on the body in the rest pose (centre, mean normal) and its triangles in UV space.
A Meshy texture keeps one piece of the model per island, so a piece whose colour alone can't be told from the skin
(the barbarian's fur cape) can still be picked out whole by its island's average colour.

  blender -b --factory-startup --python tools/skaters/uv_islands.py -- <look.glb> <out.json>
"""
import sys, json
import bpy, bmesh
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
glb, out = argv[0], argv[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=glb)
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
arm.data.pose_position = "REST"
body = None
for o in bpy.data.objects:
    if o.type == "MESH" and any(m and not m.name.startswith("fb_") for m in o.data.materials):
        body = o
bm = bmesh.new()
bm.from_mesh(body.data)
bm.faces.ensure_lookup_table()
uv = bm.loops.layers.uv.active
mw = body.matrix_world
# the body's own material (the gear the build adds is all fb_*)
body_mi = [i for i, m in enumerate(body.data.materials) if m and not m.name.startswith("fb_")]
faces = [f for f in bm.faces if f.material_index in body_mi]
# union-find over faces sharing an edge with the same UVs on both sides
parent = {f.index: f.index for f in faces}
def find(a):
    while parent[a] != a:
        parent[a] = parent[parent[a]]
        a = parent[a]
    return a
fset = set(parent)
for f in faces:
    for l in f.loops:
        e = l.edge
        for l2 in e.link_loops:
            g = l2.face
            if g.index == f.index or g.index not in fset:
                continue
            # same UVs at both ends of the edge?
            a1, b1 = l[uv].uv, l.link_loop_next[uv].uv
            a2, b2 = l2.link_loop_next[uv].uv, l2[uv].uv
            if (a1 - a2).length < 1e-4 and (b1 - b2).length < 1e-4:
                ra, rb = find(f.index), find(g.index)
                if ra != rb:
                    parent[ra] = rb
islands = {}
for f in faces:
    islands.setdefault(find(f.index), []).append(f)
res = {"islands": []}
for k, fs in islands.items():
    area = sum(f.calc_area() for f in fs)
    c = sum((mw @ f.calc_center_median() * f.calc_area() for f in fs), Vector()) / max(area, 1e-9)
    n = sum((mw.to_3x3() @ f.normal * f.calc_area() for f in fs), Vector()) / max(area, 1e-9)
    tris = []
    for f in fs:
        uvs = [list(l[uv].uv) for l in f.loops]
        for i in range(1, len(uvs) - 1):
            tris.append([uvs[0], uvs[i], uvs[i + 1]])
    res["islands"].append({"area": area, "c": list(c), "n": list(n), "faces": len(fs), "tris": tris})
res["islands"].sort(key=lambda d: -d["area"])
json.dump(res, open(out, "w"))
print("ISLANDS", len(res["islands"]))
