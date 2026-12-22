"""Renders the rink exported by tools/rink/rink_shot.gd from its cameras, in background Blender (no window). Adapted
from Slampipe's tools/render_shot.py: one Blender session renders every camera given (the scene is imported once).

blender -b --factory-startup --python tools/rink/render_shot.py -- <rink.glb> <cam.json> <out.png> [<cam.json> <out.png> ...]

Rebuilds the game's lights from the json (sun, floodlight spots, little omnis; as in the game only the sun casts
shadows) and the night: with an "env" (ArenaView.shot_info) the camera sees the arena's sky panorama while the scene
is lit by the old flat night fill, every material gets the game's fog (Godot's formula: exponential with distance,
plus height fog below env.fog.height, mixed toward the fog colour), the far plane is the game's, and the meshes the game
draws without a shadow cast none here either. Lights marked "skaters" (the skater fill, #327: in the game only what is on
SkaterView.LIGHT_LAYER) light only the meshes under a node whose name has "Skater" in it (Blender's light linking).
The lighting is Blender's and so is the tone curve (AgX): to judge the arena's light itself use tools/rink/light_shot.py
(#472), which works it out with Godot's own sums. Emissive materials come through glTF; materials named FireAdd_<k %>_ (the Dragon-Knight's fire, #439) are added, as the
game draws them. Not reproduced: glow/bloom, decals
(the ball's shadow), labels, particles. The ice's shader looks (#185, RinkView.ICE_LOOKS) come through ice_bake.py.
"""
import bpy, json, math, os, re, sys
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
glb = argv[0]
jobs = list(zip(argv[1::2], argv[2::2]))
info = json.load(open(jobs[0][0]))
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
bpy.ops.import_scene.gltf(filepath=glb)


def conv(v):
    """glTF y-up (x, y, z) -> Blender (x, -z, y)."""
    return Vector((v[0], -v[2], v[1]))


def lin(c):
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c[:3])


env = info.get("env") or {}
def _base(name):
    """A node's name without Blender's .001 or the digits Godot's glTF export adds to repeated names (PuckBody2)."""
    return re.sub(r"\d+$", "", re.sub(r"\.\d{3}$", "", name))


no_shadow = {_base(n) for n in env.get("no_shadow", [])}
for o in list(bpy.data.objects):
    if o.type in ("CAMERA", "LIGHT"):
        bpy.data.objects.remove(o, do_unlink=True)
    elif _base(o.name) in no_shadow:
        # glTF has no cast-shadow flag: what the game draws without a shadow casts none here (the haze sheets would
        # shade the whole city, the light masts would stripe the pitch).
        o.visible_shadow = False
# what the key light leaves out (RinkView.SHADE_LAYER, #472: the stands) is left out here too
shade = {_base(n) for n in env.get("shade", [])}
scene = bpy.context.scene
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scene.collection.objects.link(cam)
cam.data.sensor_fit = "VERTICAL"
cam.data.clip_start = 0.05
cam.data.clip_end = max(500.0, float(env.get("far", 500.0)))
scene.camera = cam

for L in info["lights"]:
    kind = L["type"]
    if kind == "sun":
        lt = bpy.data.lights.new("sun", "SUN")
        lt.energy = math.pi * L["energy"] * 0.9
        lt.angle = math.radians(2.0)
        ob = bpy.data.objects.new("sun", lt)
        ob.rotation_euler = conv(L["dir"]).to_track_quat("-Z", "Y").to_euler()
    elif kind == "spot":
        lt = bpy.data.lights.new("spot", "SPOT")
        lt.energy = L["energy"] * 2500.0
        lt.spot_size = math.radians(L["angle"] * 2.0)
        lt.spot_blend = 0.4
        ob = bpy.data.objects.new("spot", lt)
        ob.location = conv(L["pos"])
        ob.rotation_euler = conv(L["dir"]).to_track_quat("-Z", "Y").to_euler()
    else:
        lt = bpy.data.lights.new("omni", "POINT")
        r = max(float(L["range"]), 0.5)
        lt.energy = L["energy"] * 40.0 * r
        try:
            lt.use_custom_distance = True
            lt.cutoff_distance = r * 1.5
        except AttributeError:
            pass
        ob = bpy.data.objects.new("omni", lt)
        ob.location = conv(L["pos"])
    lt.color = lin(L["color"])
    if kind != "sun" or L.get("skaters"):
        lt.use_shadow = False   # as in the game, where only the sun casts shadows
    scene.collection.objects.link(ob)
    if kind == "sun" and shade and not L.get("skaters"):
        sunc = bpy.data.collections.new("sunlit")
        for o in bpy.data.objects:
            if o.type == "MESH" and _base(o.name) not in shade:
                sunc.objects.link(o)
        ob.light_linking.receiver_collection = sunc
    if L.get("skaters"):
        if "skater_fill" not in bpy.data.collections:
            skc = bpy.data.collections.new("skater_fill")
            for o in bpy.data.objects:
                p = o
                while p is not None and "Skater" not in p.name:
                    p = p.parent
                if o.type == "MESH" and p is not None:
                    skc.objects.link(o)
        ob.light_linking.receiver_collection = bpy.data.collections["skater_fill"]

# Night sky and a little fill, like the game's ambient light. With the arena's sky picture the camera sees that
# (turned to match Godot's panorama: Godot's u = atan2(x, z), Blender's mirrored and a quarter turn round) while the
# fill still does the lighting.
w = bpy.data.worlds.new("night")
w.use_nodes = True
wt = w.node_tree
bg = next(n for n in wt.nodes if n.type == "BACKGROUND")
amb = env.get("ambient", [0.02, 0.025, 0.05, 3.0])
bg.inputs[0].default_value = lin(amb[:3]) + (1.0,)
bg.inputs[1].default_value = float(amb[3]) * 1.6
sky_path = env.get("sky", "")
if sky_path and os.path.exists(sky_path):
    wout = next(n for n in wt.nodes if n.type == "OUTPUT_WORLD")
    coord = wt.nodes.new("ShaderNodeTexCoord")
    mp = wt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (1.0, -1.0, 1.0)
    mp.inputs["Rotation"].default_value = (0.0, 0.0, math.pi / 2.0)
    etex = wt.nodes.new("ShaderNodeTexEnvironment")
    etex.image = bpy.data.images.load(sky_path)
    sky_bg = wt.nodes.new("ShaderNodeBackground")
    sky_bg.inputs[1].default_value = float(env.get("look", {}).get("sky", 1.0))
    lp = wt.nodes.new("ShaderNodeLightPath")
    mix = wt.nodes.new("ShaderNodeMixShader")
    wt.links.new(coord.outputs["Generated"], mp.inputs["Vector"])
    wt.links.new(mp.outputs["Vector"], etex.inputs["Vector"])
    wt.links.new(etex.outputs["Color"], sky_bg.inputs["Color"])
    wt.links.new(lp.outputs["Is Camera Ray"], mix.inputs[0])
    wt.links.new(bg.outputs[0], mix.inputs[1])
    wt.links.new(sky_bg.outputs[0], mix.inputs[2])
    wt.links.new(mix.outputs[0], wout.inputs["Surface"])
scene.world = w


def alpha_of(nt):
    """The material's alpha: a socket to link from, a number, or None (opaque)."""
    for n in nt.nodes:
        if n.type == "BSDF_PRINCIPLED":
            a = n.inputs["Alpha"]
            if a.is_linked:
                return a.links[0].from_socket
            return a.default_value if a.default_value < 0.999 else None
    for n in nt.nodes:
        if n.type == "MIX_SHADER" and any(l.from_node.type == "BSDF_TRANSPARENT" for i in n.inputs[1:] for l in i.links):
            f = n.inputs[0]
            return f.links[0].from_socket if f.is_linked else f.default_value
    return None


# The ice's look (#185): a look other than the classic ice.jpg is ice.gdshader, which glTF can't carry; ice_bake.py works
# it out for each camera and the ice gets a material drawing that (swapped in before the fog, so the fog covers it too).
ice_bake = None
ice_info = env.get("ice") or {}
if ice_info.get("look", "classic") != "classic":
    sys.dont_write_bytecode = True     # no __pycache__ in the repo
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import ice_bake as _ib
    ice_bake = _ib.IceBake(ice_info)
    ice_objs = [o for o in bpy.data.objects if o.type == "MESH" and _base(o.name) == "Ice"]
    for o in ice_objs:
        mat = ice_bake.material(o.data.uv_layers[0].name)
        o.data.materials.clear()
        o.data.materials.append(mat)
    print("ICE LOOK", ice_info["look"], "on", [o.name for o in ice_objs])

fog = env.get("fog")
if fog:
    # Godot: amount = max(1 - exp(-distance * density), 1 - exp(min(0, (y - height) * height_density))), and the
    # colour goes that far toward the fog colour (emission and all). glTF y is Blender z.
    fog_col = lin(fog["color"]) + (1.0,)
    for mat in bpy.data.materials:
        if not mat.use_nodes:
            continue
        nt = mat.node_tree
        outs = [n for n in nt.nodes if n.type == "OUTPUT_MATERIAL"]
        mout = next((n for n in outs if n.is_active_output), outs[0] if outs else None)
        if mout is None or not mout.inputs["Surface"].is_linked:
            continue
        src = mout.inputs["Surface"].links[0].from_socket

        def math_node(op, a, b):
            m = nt.nodes.new("ShaderNodeMath")
            m.operation = op
            for k, v in enumerate((a, b)):
                if v is None:
                    continue
                if isinstance(v, (int, float)):
                    m.inputs[k].default_value = v
                else:
                    nt.links.new(v, m.inputs[k])
            return m.outputs[0]

        geo = nt.nodes.new("ShaderNodeNewGeometry")
        sep = nt.nodes.new("ShaderNodeSeparateXYZ")
        nt.links.new(geo.outputs["Position"], sep.inputs[0])
        camd = nt.nodes.new("ShaderNodeCameraData")
        d_fog = math_node("SUBTRACT", 1.0, math_node("EXPONENT", math_node("MULTIPLY", camd.outputs["View Distance"],
                                                                              -float(fog["density"])), None))
        y_fog = math_node("SUBTRACT", 1.0, math_node("EXPONENT", math_node("MINIMUM", math_node(
            "MULTIPLY", math_node("SUBTRACT", sep.outputs["Z"], float(fog["height"])), float(fog["height_density"])),
            0.0), None))
        amount = math_node("MAXIMUM", d_fog, y_fog)
        em = nt.nodes.new("ShaderNodeEmission")
        em.inputs["Color"].default_value = fog_col
        em.inputs["Strength"].default_value = 1.0
        fog_shader = em.outputs[0]
        alpha = alpha_of(nt)
        if alpha is not None:
            # See-through stays see-through: the fog only covers as much as the surface does.
            tr = nt.nodes.new("ShaderNodeBsdfTransparent")
            fm = nt.nodes.new("ShaderNodeMixShader")
            if isinstance(alpha, (int, float)):
                fm.inputs[0].default_value = alpha
            else:
                nt.links.new(alpha, fm.inputs[0])
            nt.links.new(tr.outputs[0], fm.inputs[1])
            nt.links.new(em.outputs[0], fm.inputs[2])
            fog_shader = fm.outputs[0]
        mix = nt.nodes.new("ShaderNodeMixShader")
        nt.links.new(amount, mix.inputs[0])
        nt.links.new(src, mix.inputs[1])
        nt.links.new(fog_shader, mix.inputs[2])
        nt.links.new(mix.outputs[0], mout.inputs["Surface"])

# The game's added (glowing) fire (#439, DragonFire.bake: materials named FireAdd_<strength %>_): glTF only blends, so it is
# rebuilt here as the game draws it, its texture's colour times its alpha times the strength added to what is behind.
for mat in bpy.data.materials:
    mm = re.match(r"FireAdd_(\d+)_", mat.name)
    if not mm or not mat.use_nodes:
        continue
    nt = mat.node_tree
    tex = next((n for n in nt.nodes if n.type == "TEX_IMAGE"), None)
    mout = next((n for n in nt.nodes if n.type == "OUTPUT_MATERIAL" and n.is_active_output), None)
    if tex is None or mout is None:
        continue
    mul = nt.nodes.new("ShaderNodeMix")
    mul.data_type = "RGBA"
    mul.blend_type = "MULTIPLY"
    mul.inputs["Factor"].default_value = 1.0
    nt.links.new(tex.outputs["Color"], mul.inputs[6])
    nt.links.new(tex.outputs["Alpha"], mul.inputs[7])
    em = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(mul.outputs[2], em.inputs["Color"])
    em.inputs["Strength"].default_value = float(mm.group(1)) / 100.0
    tr = nt.nodes.new("ShaderNodeBsdfTransparent")
    add = nt.nodes.new("ShaderNodeAddShader")
    nt.links.new(em.outputs[0], add.inputs[0])
    nt.links.new(tr.outputs[0], add.inputs[1])
    nt.links.new(add.outputs[0], mout.inputs["Surface"])
    for attr, val in (("surface_render_method", "BLENDED"), ("blend_method", "BLEND")):
        try:
            setattr(mat, attr, val)
        except (AttributeError, TypeError):
            pass

engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else ("BLENDER_EEVEE" if "BLENDER_EEVEE" in engines else engines[0])
scene.render.resolution_x = 1600
scene.render.resolution_y = 900
if os.environ.get("RINK_SMALL"):
    scene.render.resolution_percentage = 50
try:
    scene.view_settings.view_transform = "AgX"
except TypeError:
    scene.view_settings.view_transform = "Filmic"
for attr, val in (("taa_render_samples", 32), ("use_bloom", True), ("use_gtao", True), ("shadow_pool_size", "1024")):
    if hasattr(scene.eevee, attr):
        try:
            setattr(scene.eevee, attr, val)
        except (TypeError, ValueError):
            pass
for info_path, out in jobs:
    info = json.load(open(info_path))
    # what the game hides from this camera (the tavern's near roof timbers from a camera outside the hall)
    hide = {_base(n) for n in info.get("hide", [])}
    for o in bpy.data.objects:
        if o.type == "MESH":
            o.hide_render = _base(o.name) in hide
    if ice_bake is not None:
        ice_bake.bake(info["cam_pos"])
    cam.location = conv(info["cam_pos"])
    cam.rotation_euler = (conv(info["cam_look"]) - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.angle = info["fov"] * math.pi / 180.0
    scene.render.resolution_x, scene.render.resolution_y = info.get("res", [1600, 900])
    scene.render.film_transparent = bool(info.get("clear"))   # the compendium's figure, on nothing (#286)
    scene.render.filepath = out
    bpy.ops.render.render(write_still=True)
    print("RENDERED", out)
