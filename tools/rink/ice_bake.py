"""The ice looks of #185 for background Blender (tools/rink/render_shot.py imports this): assets/rink/ice.gdshader,
worked out on the CPU for one camera (numpy, which Blender has) into textures a Principled BSDF draws. Godot's glTF
export can't carry a shader, so render_shot.py swaps the ice's material for this one when the shot's json says a look.

The shader's twin: the same layers (ice_marks, ice_layers, ice_snow), the same order and numbers (RinkView.ICE_LOOKS,
passed in the json). The parts that depend on the eye (the lake's depth, the boards' reflection, Fresnel) are worked
out for the render's camera, so they are right from there. The lighting (sun, braziers, clear coat, the sky's sheen)
is Blender's own. Not the same as the game: texture filtering (the bake is 2048 x 4096 over the ice, about 1.5 cm a
texel, the layers pre-shrunk to match), and the sky's reflection (Blender lights reflections with the flat night fill).
"""
import math, os
import numpy as np
import bpy

BW, BH = 2048, 4096          # the bake, as ice.jpg: u across (x), v along (z = -HALF_L at v = 0)
TEXEL_M = None               # set from the rink


def _load(path, srgb):
    img = bpy.data.images.load(path, check_existing=True)
    img.colorspace_settings.name = "sRGB" if srgb else "Non-Color"
    w, h = img.size
    a = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(a)          # a PNG's own values (still sRGB-encoded for a colour picture)
    a = a.reshape(h, w, 4)[::-1].copy()         # row 0 = v 0, as Godot's UV
    if srgb:                                    # as Godot's source_color: to linear
        c = a[..., :3]
        a[..., :3] = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    return a


def _shrink(t, factor):
    """Box-filters a tiling texture down by 2**factor (a mip level), so the bake doesn't alias fine scratches."""
    for _ in range(factor):
        h, w = t.shape[:2]
        t = t.reshape(h // 2, 2, w // 2, 2, -1).mean(axis=(1, 3))
    return t


def _sample(t, u, v, wrap=True):
    """Bilinear lookup; u, v arrays in texture space (0..1 a tile)."""
    h, w = t.shape[:2]
    x = u * w - 0.5
    y = v * h - 0.5
    x0 = np.floor(x).astype(np.int64)
    y0 = np.floor(y).astype(np.int64)
    fx = (x - x0)[..., None].astype(np.float32)
    fy = (y - y0)[..., None].astype(np.float32)
    if wrap:
        x0 %= w; y0 %= h
        x1 = (x0 + 1) % w; y1 = (y0 + 1) % h
    else:
        x1 = np.clip(x0 + 1, 0, w - 1); y1 = np.clip(y0 + 1, 0, h - 1)
        x0 = np.clip(x0, 0, w - 1); y0 = np.clip(y0, 0, h - 1)
    a = t[y0, x0] * (1 - fx) + t[y0, x1] * fx
    b = t[y1, x0] * (1 - fx) + t[y1, x1] * fx
    return a * (1 - fy) + b * fy


def _mix(a, b, k):
    return a + (b - a) * k


def _smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


class IceBake:
    def __init__(self, info):
        self.p = dict(DEFAULTS)
        self.p.update(info["params"])
        tex = info["tex"]
        self.marks = _load(os.path.join(tex, "ice_marks.png"), True)
        self.layers = _load(os.path.join(tex, "ice_layers.png"), False)
        self.snow = _load(os.path.join(tex, "ice_snow.png"), False)
        hw, hl = self.p["rink"][0], self.p["rink"][1]
        u = (np.arange(BW, dtype=np.float32) + 0.5) / BW
        v = (np.arange(BH, dtype=np.float32) + 0.5) / BH
        self.U, self.V = np.meshgrid(u, v)
        self.X = (self.U * 2 - 1) * hw
        self.Z = (self.V * 2 - 1) * hl
        self.texel = 2 * hw / BW
        if self.marks.shape[:2] != (BH, BW):
            self.mk = _sample(self.marks, self.U, self.V, False)
        else:
            self.mk = self.marks
        self.sn_raw = _sample(self.snow, self.U, self.V, False)[..., 0]
        self.albedo = bpy.data.images.new("ice_bake_albedo", BW, BH, alpha=False, float_buffer=True)
        self.albedo.colorspace_settings.name = "Non-Color"
        self.rough = bpy.data.images.new("ice_bake_rough", BW, BH, alpha=False, float_buffer=True)
        self.rough.colorspace_settings.name = "Non-Color"

    def _layer(self, metres):
        """ice_layers shrunk for a tile of `metres` against the bake's texel."""
        px_per_texel = self.layers.shape[1] / metres * self.texel
        lvl = max(0, int(round(math.log2(max(px_per_texel, 1.0)))))
        return _shrink(self.layers, lvl)

    def bake(self, cam):
        """cam: the camera's position in Godot's coordinates. Fills the albedo and roughness images."""
        p = self.p
        X, Z = self.X, self.Z
        dx, dy, dz = cam[0] - X, np.full_like(X, cam[1]), cam[2] - Z
        n = np.sqrt(dx * dx + dy * dy + dz * dz)
        Vx, Vy, Vz = dx / n, dy / n, dz / n
        lm, sm = p["layer_m"], p["scratch_m"]
        Lt = self._layer(lm)
        L = _sample(Lt, X / lm, Z / lm)
        s1 = _sample(self._layer(sm), X / sm, Z / sm)[..., 0]
        s2m = sm * 0.43
        s2 = _sample(self._layer(s2m), X / s2m + 0.37, Z / s2m + 0.71)[..., 0]
        scr = np.maximum(s1, s2 * 0.7)
        c = lambda k: np.array(p[k], dtype=np.float32)
        col = _mix(c("ice_col"), c("cloud_col"), L[..., 3:4])
        if p["depth_amt"] > 0:
            k = p["depth_m"] * 0.75 / np.maximum(Vy, 0.2)
            ox, oz = -Vx * k, -Vz * k
            crack = _sample(Lt, (X + ox) / lm, (Z + oz) / lm)[..., 1:2]
            bm = lm * 0.5
            bub = _sample(self._layer(bm), (X + ox * 0.5) / bm, (Z + oz * 0.5) / bm)[..., 2:3]
            dm = lm * 2.3
            shade = _sample(self._layer(dm), (X + ox * 2) / dm, (Z + oz * 2) / dm)[..., 3:4]
            deep = _mix(c("deep_col"), c("deep_light"), shade)
            deep = _mix(deep, np.array([0.8, 0.95, 1.0], np.float32), np.clip(crack * p["crack_amt"], 0, 1))
            deep = _mix(deep, np.array([0.92, 0.98, 1.0], np.float32), np.clip(bub * p["bubble_amt"], 0, 1))
            col = _mix(col, deep, p["depth_amt"])
        sk = p["scratch_amt"] * _mix(1.0, 0.2 + 1.6 * L[..., 3], p["scratch_patch"])
        col = _mix(col, c("scratch_col"), np.clip(scr * sk, 0, 1)[..., None])
        sn = _smooth(0.2, 0.75, self.sn_raw + (L[..., 3] - 0.5) * 0.6) * p["snow_amt"]
        col = _mix(col, c("snow_col"), sn[..., None])
        mk = self.mk
        col = _mix(col, mk[..., :3], mk[..., 3:4] * p["marks_amt"])
        if p["refl_amt"] > 0:
            hw, hl, bh, kh = p["rink"]
            Rx, Ry, Rz = -Vx, Vy, -Vz
            tx = (hw - np.sign(Rx) * X) / np.maximum(np.abs(Rx), 1e-4)
            tz = (hl - np.sign(Rz) * Z) / np.maximum(np.abs(Rz), 1e-4)
            t = np.minimum(tx, tz)
            h = Ry * t
            kick = np.where((Z + Rz * t < 0)[..., None], c("kick0"), c("kick1"))
            rc = np.where((h < kh)[..., None], kick, c("board_col"))
            rc = _mix(rc, c("cap_col"), _smooth(bh - 0.12, bh - 0.08, h)[..., None])
            soft = 0.04 + t * (0.01 + p["rough"] * 0.1)
            on = 1.0 - _smooth(bh - soft, bh + soft, h)
            fres = 0.04 + 0.96 * (1.0 - np.clip(Vy, 0, 1)) ** 5
            k = p["refl_amt"] * _mix(0.3, 1.0, fres) * (1.0 - sn)
            if p["stands_amt"] > 0:
                hx, hz = X + Rx * t, Z + Rz * t
                mott = _sample(self._layer(2.5), (hx + hz) / 2.5, h / 2.5)[..., 3]
                sc = c("stands_col") * (0.5 + mott)[..., None]
                col = _mix(col, sc, (k * p["stands_amt"] * (1.0 - on) * (1.0 - _smooth(3.0, 8.0, h)))[..., None])
            col = _mix(col, rc, (k * on)[..., None])
        rough = np.clip(p["rough"] + scr * p["scratch_rough"] * sk + sn * p["snow_rough"], 0, 1)
        coat = p["coat"] * (1.0 - sn)
        coat_r = np.clip(p["coat_rough"] + scr * sk * 0.3, 0, 1)
        out = np.ones((BH, BW, 4), np.float32)
        out[..., :3] = col
        self.albedo.pixels.foreach_set(out[::-1].ravel())
        out[..., 0], out[..., 1], out[..., 2] = rough, coat, coat_r
        self.rough.pixels.foreach_set(out[::-1].ravel())
        self.albedo.update()
        self.rough.update()

    def material(self, uv_name):
        """A Principled BSDF drawing the bake (the clear coat as Blender's coat)."""
        m = bpy.data.materials.new("IceLook")
        m.use_nodes = True
        nt = m.node_tree
        bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        uvn = nt.nodes.new("ShaderNodeUVMap")
        uvn.uv_map = uv_name
        ta = nt.nodes.new("ShaderNodeTexImage")
        ta.image = self.albedo
        tr = nt.nodes.new("ShaderNodeTexImage")
        tr.image = self.rough
        for t in (ta, tr):
            t.interpolation = "Cubic"
            nt.links.new(uvn.outputs[0], t.inputs[0])
        sep = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(tr.outputs[0], sep.inputs[0])
        pool = nt.nodes.new("ShaderNodeVertexColor")          # the light pool in the ice's vertex colours
        mul = nt.nodes.new("ShaderNodeVectorMath")
        mul.operation = "MULTIPLY"
        nt.links.new(ta.outputs[0], mul.inputs[0])
        amt = nt.nodes.new("ShaderNodeVectorMath")
        amt.operation = "MULTIPLY_ADD"                        # 1 - pool_amt + pool_amt * the pool
        k = float(self.p.get("pool_amt", 1.0))
        amt.inputs[1].default_value = (k, k, k)
        amt.inputs[2].default_value = (1 - k, 1 - k, 1 - k)
        nt.links.new(pool.outputs[0], amt.inputs[0])
        nt.links.new(amt.outputs[0], mul.inputs[1])
        nt.links.new(mul.outputs[0], bsdf.inputs["Base Color"])
        nt.links.new(sep.outputs[0], bsdf.inputs["Roughness"])
        if "Coat Weight" in bsdf.inputs:
            nt.links.new(sep.outputs[1], bsdf.inputs["Coat Weight"])
            nt.links.new(sep.outputs[2], bsdf.inputs["Coat Roughness"])
        if "Specular IOR Level" in bsdf.inputs:
            bsdf.inputs["Specular IOR Level"].default_value = float(self.p["spec"])
        return m


# ice.gdshader's defaults (linear colours), for the parameters a look leaves out.
def _lin(c):
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]


DEFAULTS = {"ice_col": _lin([0.93, 0.96, 0.99]), "cloud_col": _lin([0.86, 0.9, 0.95]), "layer_m": 7.0, "scratch_m": 3.0,
            "scratch_amt": 0.2, "scratch_patch": 0.0, "scratch_col": _lin([0.8, 0.84, 0.88]), "snow_amt": 0.0,
            "snow_col": _lin([0.97, 0.98, 1.0]), "depth_amt": 0.0, "depth_m": 0.25, "deep_col": _lin([0.02, 0.16, 0.2]),
            "deep_light": _lin([0.1, 0.36, 0.4]), "crack_amt": 0.0, "bubble_amt": 0.0, "marks_amt": 1.0, "pool_amt": 1.0, "rough": 0.2,
            "scratch_rough": 0.2, "snow_rough": 0.6, "coat": 0.0, "coat_rough": 0.05, "spec": 0.5, "refl_amt": 0.0,
            "board_col": _lin([0.3, 0.2, 0.12]), "cap_col": _lin([0.12, 0.1, 0.09]), "stands_col": _lin([0.3, 0.22, 0.3]), "stands_amt": 0.0, "kick0": _lin([0.18, 0.5, 0.9]),
            "kick1": _lin([0.9, 0.4, 0.09])}
