"""The scenes behind Frostbreak's pictures in Steam (#492), rendered in background Blender: the castle at a goal (the
crowd up, the drummer, the dragon over the wall) with skaters posed on the ice in front. tools/deck/make_art.py cuts the
pictures out of these.

    blender -b --factory-startup --python tools/deck/poster.py -- <work> <scene.json> <out.png> [percent]

<work> holds what the game exports (every line one Godot run, see make_art.py): arena/rink.glb and arena/wall.json from
tools/rink/rink_shot.gd, sk/<name>/poses_<look>.glb from tools/skaters/scene_shot.gd. The scene: {"cam": [x, y, z],
"look": [x, y, z], "fov": degrees up and down, "res": [w, h], "skaters": [[name, cell, x, z, yaw], ...], "hide": [...],
"key": strength,
"dragon": [x, y, z, size, yaw], "puck": [x, z]}, in the game's axes (y up; yaw 0 faces +z). The lights, the sky and the fog are tools/rink/render_shot.py's own.
"""
import glob, json, math, os, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
argv = sys.argv[sys.argv.index("--") + 1:]
work, scene_path, out = argv[:3]
percent = int(argv[3]) if len(argv) > 3 else 100
S = json.load(open(scene_path))

info = json.load(open(os.path.join(work, "arena", "wall.json")))
info.update(cam_pos=S["cam"], cam_look=S["look"], fov=S["fov"], res=[r * percent // 100 for r in S["res"]])
info["hide"] = info.get("hide", []) + S.get("hide", [])
cam_json = os.path.join(tempfile.mkdtemp(), "cam.json")
json.dump(info, open(cam_json, "w"))

PLACE = '''
import mathutils
for _name, _cell, _x, _z, _yaw in S["skaters"]:
    _glb = glob.glob(os.path.join(work, "sk", _name, "*.glb"))[0]
    _cells = json.load(open(_glb[:-4] + ".json"))["cells"]
    _was = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=_glb)
    _new = [o for o in bpy.data.objects if o not in _was]
    _root = next(o for o in _new if o.name.split(".")[0] == "cell_%d" % _cell)
    _keep = {_root} | set(_root.children_recursive)
    _hold = bpy.data.objects.new("Skater_" + _name, None)
    bpy.context.scene.collection.objects.link(_hold)
    for o in _new:
        if o not in _keep:
            bpy.data.objects.remove(o, do_unlink=True)
    _p = _cells[_cell]["pos"]
    _m = mathutils.Matrix.Translation(conv((_x, 0.0, _z))) @ mathutils.Matrix.Rotation(math.radians(_yaw), 4, "Z") \\
            @ mathutils.Matrix.Translation(-conv(_p))
    bpy.context.view_layer.update()
    _w = _root.matrix_world.copy()
    _root.parent = _hold
    _root.matrix_parent_inverse = mathutils.Matrix.Identity(4)
    _hold.matrix_world = _m
    _root.matrix_local = _w
'''
KEY = '''
if S.get("dragon"):      # where it is, its size, how far it is turned from how it flies
    _d = next(o for o in bpy.data.objects if o.name.split(".")[0] == "Dragon")
    bpy.context.view_layer.update()
    _x, _y, _z, _s, _yaw = S["dragon"]
    _dm = _d.matrix_world.to_3x3().to_4x4()
    _d.matrix_world = mathutils.Matrix.Translation(conv((_x, _y, _z))) @ mathutils.Matrix.Rotation(math.radians(_yaw), 4, "Z") \\
            @ _dm @ mathutils.Matrix.Scale(_s, 4)
if S.get("puck"):
    bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=0.095, depth=0.06, location=conv((S["puck"][0], 0.03, S["puck"][1])))
    _pm = bpy.data.materials.new("poster_puck")
    _pm.use_nodes = True
    _pb = next(n for n in _pm.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    _pb.inputs["Base Color"].default_value = (0.01, 0.01, 0.013, 1.0)
    _pb.inputs["Roughness"].default_value = 0.45
    bpy.context.object.data.materials.append(_pm)
if S.get("key"):
    for _dir, _col, _e in (((0.5, -0.45, -0.75), (1.0, 0.86, 0.68), 1.0), ((-0.75, -0.25, 0.7), (0.45, 0.6, 1.0), 1.3)):
        _l = bpy.data.lights.new("poster", "SUN")
        _l.energy, _l.color, _l.angle = S["key"] * _e, _col, math.radians(3.0)
        _l.use_shadow = False
        _o = bpy.data.objects.new("poster", _l)
        _o.rotation_euler = conv(_dir).to_track_quat("-Z", "Y").to_euler()
        scene.collection.objects.link(_o)
        if "skater_fill" in bpy.data.collections:
            _o.light_linking.receiver_collection = bpy.data.collections["skater_fill"]
'''
src = open(os.path.join(HERE, "..", "rink", "render_shot.py"), encoding="utf-8").read()
a = "\n\ndef lin(c):"
assert src.count(a) == 1
src = src.replace(a, "\n\n" + PLACE + a)
b = "\nengines = ["
assert src.count(b) == 1
src = src.replace(b, KEY + b).replace('etex.image = ', 'etex.interpolation = "Cubic"; etex.image = ').replace('"taa_render_samples", 32', '"taa_render_samples", 64')
sys.argv = ["blender", "--", os.path.join(work, "arena", "rink.glb"), cam_json, os.path.abspath(out)]
exec(compile(src, "render_shot.py", "exec"), {"__name__": "__main__", "__file__": os.path.join(HERE, "..", "rink", "render_shot.py"),
        "S": S, "work": work, "glob": glob})
