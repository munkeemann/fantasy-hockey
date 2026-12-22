"""What the light falls on, for tools/rink/light_shot.py: background Blender (no window) draws an exported moment
(tools/match_shot.gd or rink_shot.gd: match.glb and a json per camera) as data, not as a lit picture. One render a
camera gives every pixel's colour, normal, place, roughness, glow and which thing it is, whether the sun reaches it,
and how closed in it is; light_shot.py then lights those with Godot's own sums. Because the lighting happens there, one
run of this serves any number of lighting tries (only a new sun direction needs a new run).

blender -b --factory-startup --python tools/rink/light_gbuffer.py -- <match.glb> <out_dir> <cam.json> [...]
    [--cam=name:px,py,pz:lx,ly,lz:fov] [--tag=]

Writes <out_dir>/<cam>.npz. LIGHT_RES (1920x1080) in the environment sets the size (light_shot.py halves it: 2 x 2
samples a pixel). Two renders a camera: the solid things, then what is blended over them (glass, flames, the puck's
shadow, the rings, the skate tracks) with the solid things cut out.
"""
import bpy, json, math, os, re, sys
import numpy as np
from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
argv = sys.argv[sys.argv.index("--") + 1:]
extra = [a[6:] for a in argv if a.startswith("--cam=")]
argv = [a for a in argv if not a.startswith("--")]
glb, out_dir, cams = argv[0], argv[1], argv[2:]
os.makedirs(out_dir, exist_ok=True)
infos = {os.path.splitext(os.path.basename(c))[0]: json.load(open(c)) for c in cams}
first = next(iter(infos.values()))
for e in extra:
    n, p, l, f = e.split(":")
    d = dict(first)
    d.pop("hide", None)
    d.update(cam_pos=[float(x) for x in p.split(",")], cam_look=[float(x) for x in l.split(",")], fov=float(f))
    infos[n] = d

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
bpy.ops.import_scene.gltf(filepath=glb)
scene = bpy.context.scene
vl = bpy.context.view_layer


def conv(v):
    return Vector((v[0], -v[2], v[1]))


def _base(name):
    return re.sub(r"\d+$", "", re.sub(r"\.\d{3}$", "", name))


# what each thing is: 1 the ice, 2 the boards and their trim, 3 the nets, 4 what the key light leaves out
# (RinkView.SHADE_LAYER), 5 the puck, 10 + n a skater, 0 the rest
def kind(o):
    p = o
    while p is not None:
        m = re.match(r"Skater(\d+)", p.name)
        if m:
            return 10 + int(m.group(1)[:1])
        if p.name.startswith("Puck"):
            return 5
        p = p.parent
    n = _base(o.name)
    if n == "Ice":
        return 1
    if n in ("Boards", "BoardTrim"):
        return 2
    if n.startswith("Net"):
        return 3
    return 4 if n in shade else 0


env = first["env"]
shade = {_base(n) for n in env.get("shade", [])}
no_shadow = {_base(n) for n in env.get("no_shadow", [])}
for o in list(bpy.data.objects):
    if o.type in ("CAMERA", "LIGHT"):
        bpy.data.objects.remove(o, do_unlink=True)
        continue
    if o.type == "MESH":
        o.pass_index = kind(o)
        if _base(o.name) in no_shadow:
            o.visible_shadow = False

ice_bake = None
if (env.get("ice") or {}).get("look", "classic") != "classic":
    import ice_bake as _ib
    ice_bake = _ib.IceBake(env["ice"])
    for o in bpy.data.objects:
        if o.type == "MESH" and _base(o.name) == "Ice":
            m = ice_bake.material(o.data.uv_layers[0].name)
            o.data.materials.clear()
            o.data.materials.append(m)

AOVS = ["albedo", "normal", "place", "misc", "glow", "sun", "ident", "misc2"]
for a in AOVS:
    v = vl.aovs.add()
    v.name = a
    v.type = "COLOR"


def blended(mat):
    """Drawn over the rest: an alpha that is neither 1 nor cut out (glTF BLEND), or added."""
    return mat.get("_blend", False)


for mat in bpy.data.materials:
    if not mat.use_nodes:
        continue
    nt = mat.node_tree
    pr = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
    rm = getattr(mat, "surface_render_method", "DITHERED")
    clip = any(n.type == "MATH" and n.operation in ("GREATER_THAN", "LESS_THAN", "ROUND") for n in nt.nodes)
    # no material of the skaters is see-through in the game; the importer marks some with an alpha channel as blended
    mat["_blend"] = (rm == "BLENDED") and not clip
    if mat["_blend"]:
        continue

    def aov(name, sock=None, val=None):
        n = nt.nodes.new("ShaderNodeOutputAOV")
        n.aov_name = name
        if sock is not None:
            nt.links.new(sock, n.inputs[0])
        elif val is not None:
            n.inputs[0].default_value = val
        return n

    def comb(vals):
        c = nt.nodes.new("ShaderNodeCombineXYZ")
        for i, v in enumerate(vals):
            if hasattr(v, "links"):
                nt.links.new(v, c.inputs[i])
            else:
                c.inputs[i].default_value = float(v)
        return c.outputs[0]

    def src(name, default):
        if pr is None or name not in pr.inputs:
            return default
        i = pr.inputs[name]
        return i.links[0].from_socket if i.is_linked else i.default_value

    unlit = 0.0
    if pr is not None:
        c = src("Base Color", (1, 1, 1, 1))
        rough, metal, spec = src("Roughness", 0.5), src("Metallic", 0.0), src("Specular IOR Level", 0.5)
        coat, coat_r = src("Coat Weight", 0.0), src("Coat Roughness", 0.03)
        em, es = src("Emission Color", (0, 0, 0, 1)), src("Emission Strength", 0.0)
    else:                                    # unlit (KHR_materials_unlit): its colour is what you see
        e = next((n for n in nt.nodes if n.type == "EMISSION"), None)
        bg = next((n for n in nt.nodes if n.type == "BACKGROUND"), None)
        e = e or bg
        c, unlit = (0, 0, 0, 1), 1.0
        rough, metal, spec, coat, coat_r = 1.0, 0.0, 0.0, 0.0, 0.0
        em = (0, 0, 0, 1)
        es = 1.0
        if e is not None:
            i = e.inputs["Color"]
            em = i.links[0].from_socket if i.is_linked else i.default_value
    for nm, s in (("albedo", c), ("glow", None)):
        if nm == "albedo":
            if hasattr(s, "links"):
                aov(nm, s)
            else:
                aov(nm, None, tuple(s)[:3] + (1.0,))
    g = nt.nodes.new("ShaderNodeVectorMath")
    g.operation = "SCALE"
    if hasattr(em, "links"):
        nt.links.new(em, g.inputs[0])
    else:
        g.inputs[0].default_value = tuple(em)[:3]
    if hasattr(es, "links"):
        nt.links.new(es, g.inputs["Scale"])
    else:
        g.inputs["Scale"].default_value = float(es)
    aov("glow", g.outputs[0])
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    nsock = geo.outputs["Normal"]
    if pr is not None and pr.inputs["Normal"].is_linked:
        nsock = pr.inputs["Normal"].links[0].from_socket
    aov("normal", nsock)
    aov("place", geo.outputs["Position"])
    aov("misc", comb([rough, metal, spec]))
    aov("misc2", comb([coat, coat_r, 0.0]))
    oi = nt.nodes.new("ShaderNodeObjectInfo")
    ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
    ao.inputs["Distance"].default_value = 1.0
    ao.samples = 16
    aov("ident", comb([oi.outputs["Object Index"], ao.outputs["AO"], unlit]))
    # whether the sun gets there: a white matt surface under the sun alone (the world is black), its colour read back
    df = nt.nodes.new("ShaderNodeBsdfDiffuse")
    df.inputs["Color"].default_value = (1, 1, 1, 1)
    if pr is not None and pr.inputs["Normal"].is_linked:
        nt.links.new(nsock, df.inputs["Normal"])
    s2 = nt.nodes.new("ShaderNodeShaderToRGB")
    nt.links.new(df.outputs[0], s2.inputs[0])
    aov("sun", s2.outputs["Color"])

w = bpy.data.worlds.new("dark")
w.use_nodes = True
next(n for n in w.node_tree.nodes if n.type == "BACKGROUND").inputs[1].default_value = 0.0
scene.world = w
sun_info = next(L for L in first["lights"] if L["type"] == "sun" and not L.get("skaters"))
sd = bpy.data.lights.new("sun", "SUN")
sd.energy = math.pi
sd.angle = math.radians(1.0)
for a, v in (("use_shadow_jitter", True), ("shadow_maximum_resolution", 0.002)):
    if hasattr(sd, a):
        setattr(sd, a, v)
sun = bpy.data.objects.new("sun", sd)
sun.rotation_euler = conv(sun_info["dir"]).to_track_quat("-Z", "Y").to_euler()
scene.collection.objects.link(sun)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scene.collection.objects.link(cam)
cam.data.clip_start = 0.05
cam.data.clip_end = 500.0
scene.camera = cam

for e in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
    try:
        scene.render.engine = e
        break
    except TypeError:
        pass
rx, ry = (int(x) for x in os.environ.get("LIGHT_RES", "1920x1080").split("x"))
scene.render.resolution_x, scene.render.resolution_y = rx, ry
scene.render.film_transparent = True
scene.render.filter_size = 0.01          # every sample at the pixel's middle: the data must not be mixed across an edge
for a, v in (("taa_render_samples", 24), ("shadow_pool_size", "1024"), ("shadow_ray_count", 2), ("shadow_step_count", 8)):
    if hasattr(scene.eevee, a):
        try:
            setattr(scene.eevee, a, v)
        except (TypeError, ValueError):
            pass
scene.view_settings.view_transform = "Raw" if "Raw" in [i.identifier for i in type(scene.view_settings).bl_rna.properties["view_transform"].enum_items] else "Standard"
try:
    scene.render.image_settings.media_type = "MULTI_LAYER_IMAGE"
except (AttributeError, TypeError):
    pass
scene.render.image_settings.file_format = "OPEN_EXR_MULTILAYER"
scene.render.image_settings.color_depth = "32"


def read_exr(path):
    import OpenImageIO as oiio
    f = oiio.ImageInput.open(path)
    out, part = {}, 0
    while f.seek_subimage(part, 0):
        sp = f.spec()
        px = np.asarray(f.read_image(part, 0, 0, sp.nchannels, "float")).reshape(sp.height, sp.width, sp.nchannels)
        for i, c in enumerate(sp.channelnames):
            out[c] = px[..., i]
        part += 1
    f.close()
    return out


def grab(ch, name, axes):
    keys = [k for k in ch if ("." + name + ".") in ("." + k)]
    got = {k.split(".")[-1]: ch[k] for k in keys}
    return np.stack([got[a] for a in axes if a in got], axis=-1)


meshes = [o for o in bpy.data.objects if o.type == "MESH"]
slots = [(o, i, s.material) for o in meshes for i, s in enumerate(o.material_slots) if s.material]
clear = bpy.data.materials.new("Clear")
clear.use_nodes = True
cn = clear.node_tree
cn.links.new(cn.nodes.new("ShaderNodeBsdfTransparent").outputs[0], next(n for n in cn.nodes if n.type == "OUTPUT_MATERIAL").inputs[0])
hold = bpy.data.materials.new("Hold")
hold.use_nodes = True
hn = hold.node_tree
hn.links.new(hn.nodes.new("ShaderNodeHoldout").outputs[0], next(n for n in hn.nodes if n.type == "OUTPUT_MATERIAL").inputs[0])
print("BLENDED", sorted({m.name for _, _, m in slots if blended(m)}))
tmp = os.path.join(out_dir, "_tmp.exr")
for name, info in infos.items():
    hide = {_base(n) for n in info.get("hide", [])}
    for o in meshes:
        o.hide_render = _base(o.name) in hide
    if ice_bake is not None:
        ice_bake.bake(info["cam_pos"])
    cam.location = conv(info["cam_pos"])
    cam.rotation_euler = (conv(info["cam_look"]) - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.sensor_fit = "VERTICAL"
    fov = math.radians(info["fov"])
    if name in ("player", "replay", "goalcam"):        # match_shot.gd writes these across the picture, the others up it
        fov = 2.0 * math.atan(math.tan(fov / 2) * ry / rx)
    cam.data.angle = fov
    data = {}
    for over in (False, True):
        for o, i, m in slots:
            o.material_slots[i].material = (m if blended(m) else hold) if over else (clear if blended(m) else m)
        # the overlay: the glass and the like, lit by the sun and a little fill (it is thin: its light hardly shows)
        next(n for n in w.node_tree.nodes if n.type == "BACKGROUND").inputs[1].default_value = 0.25 if over else 0.0
        scene.render.filepath = tmp
        bpy.ops.render.render(write_still=True)
        ch = read_exr(tmp)
        if over:
            data["over"] = grab(ch, "Combined", "RGBA")
        else:
            data["alpha"] = grab(ch, "Combined", "A")[..., 0]
            for a in AOVS:
                try:
                    data[a] = grab(ch, a, "RGB")
                except (KeyError, ValueError):
                    print("NO PASS", a, list(ch)[:60])
                    raise
    for o, i, m in slots:
        o.material_slots[i].material = m
    q = cam.rotation_euler.to_matrix()
    # Blender's x, y, z to Godot's: (x, z, -y)
    data["place"] = np.stack([data["place"][..., 0], data["place"][..., 2], -data["place"][..., 1]], -1)
    data["normal"] = np.stack([data["normal"][..., 0], data["normal"][..., 2], -data["normal"][..., 1]], -1)
    right, up, back = (q @ Vector(v) for v in ((1, 0, 0), (0, 1, 0), (0, 0, 1)))
    data["cam_axes"] = np.array([[v.x, v.z, -v.y] for v in (right, up, back)], np.float32)
    data["cam_tan"] = np.array(math.tan(fov / 2), np.float32)
    np.savez(os.path.join(out_dir, name + ".npz"), **{k: np.asarray(v, np.float32) for k, v in data.items()})
    json.dump(info, open(os.path.join(out_dir, name + ".cam.json"), "w"))
    print("GBUFFER", name)
os.remove(tmp)
