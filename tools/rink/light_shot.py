"""Lights a moment with Godot's own sums (#472), on what tools/rink/light_gbuffer.py drew: the way to judge a change to
the arenas' lights without opening the game. tools/rink/render_shot.py lets Blender do the lighting, with Blender's
tone curve and its own light strengths, so a change to the ambient light, the tone curve or a lamp's reach shows wrong
there; this follows Godot 4.7's Forward+ shader: Burley diffuse, GGX shine, omni falloff, flat ambient, the sky's sheen
by roughness, the fog, the glow (blurred, before the tone curve) and the tone curve (Filmic or AgX) with the colour
adjustments after it.

python tools/rink/light_shot.py <gbuffer dir> <cam> <out.png> [--set=key=value ...] [--json=<cam.json>] [--stats]
  --set    tries a change without touching the game: ambient=r,g,b,e  sun=e  suncol=r,g,b  fill=e  fillcol=r,g,b
           lamp=<share of its strength>  edge=<amount>,<power>,<team>,r,g,b  tone=filmic|agx  white=6  expo=1  ssao=<intensity>  foot=<alpha>
           ice=<roughness>,<specular>  shaded=<0..1: how much of the sun's shadow falls on the skaters>
           fog=<density>  fogcol=r,g,b  glow=<intensity>  sat=1  con=1  bri=1  skysheen=1
  --json   the lights of another export of the same moment (the game after a change) on the same pixels
  --stats  prints what docs/rink/README.md "Lighting" quotes: the puck, the skaters and the teams against what is
           round them, the ice's evenness, what is clipped

Not the game: the game's shadow filter and MSAA (Blender's soft sun, 2 x 2 samples here), the ambient occlusion's exact
pattern (Blender's, 1 m), the glass's own shine, particles, the crowd's and the flames' movement, the HUD. What it can't say is how
the look holds up in motion, or what it costs.
"""
import json, math, os, sys
import numpy as np
from PIL import Image

PI = math.pi
BLUE = [10, 11, 12, 16]              # light_gbuffer.py's numbers for team 0's skaters and goalie


def lin(c):
    c = np.asarray(c, np.float32)
    return np.where(c <= 0.04045, c / 12.92, ((np.maximum(c, 0) + 0.055) / 1.055) ** 2.4).astype(np.float32)


def srgb(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.maximum(c, 1e-9) ** (1 / 2.4) - 0.055)


def dot(a, b):
    return np.sum(a * b, -1, keepdims=True)


def norm(a):
    return a / np.maximum(np.sqrt(dot(a, a)), 1e-6)


def blur(img, r):
    """A soft blur r pixels wide (three box passes)."""
    r = max(int(r), 1)
    for _ in range(3):
        for ax in (0, 1):
            p = np.pad(img, [(r + 1, r) if a == ax else (0, 0) for a in range(img.ndim)], mode="edge").cumsum(ax, dtype=np.float64)
            hi = np.take(p, range(2 * r + 1, p.shape[ax]), ax)
            lo = np.take(p, range(0, p.shape[ax] - 2 * r - 1), ax)
            img = ((hi - lo) / (2 * r + 1)).astype(np.float32)
    return img


def filmic(x, white):
    a, b, c, d, e, f = 0.22 * 4.0, 0.30 * 2.0, 0.10, 0.20, 0.01, 0.30
    g = lambda v: (v * (a * v + c * b) + d * e) / (v * (a * v + b) + d * f) - e / f
    return g(np.maximum(x, 0)) / g(white)


def agx(x, white):
    """Godot's AgX (tonemap.glsl): in a narrower set of colours, its curve, and back (white 16.29 as it comes)."""
    m = np.array([[0.544814746488245, 0.140416948464053, 0.0888104196149096],
                  [0.373787398372697, 0.754137554567394, 0.178871756420858],
                  [0.0813978551390581, 0.105445496968552, 0.732317823964232]], np.float32)
    o = np.array([[1.96488741169489, -0.299313364904742, -0.164352742528393],
                  [-0.855988495690215, 1.32639796461980, -0.238183969428088],
                  [-0.108898916004672, -0.0270845997150571, 1.40253671195648]], np.float32)
    c, k = 1.25, 0.18                       # its contrast as it comes, middle grey
    a = k ** c / k - k ** c
    slope = a * c * k ** (c - 1) / (k ** c + a) ** 2
    m1 = 1 - k
    w = (slope * (max(white, 1.01) - k)) ** 2 / m1
    v = np.maximum(np.maximum(x, 0) @ m, 1e-10)
    s = slope * (v - k)
    s = s * (1 + s / w) / (1 + s / m1) + k
    t = v ** c
    v = np.minimum(np.where(v < k, t / (t + a), s), 1)
    return np.maximum(v @ o, 0)


class Shot:
    def __init__(self, folder, cam):
        z = np.load(os.path.join(folder, cam + ".npz"))
        self.d = {k: z[k] for k in z.files}
        self.info = json.load(open(os.path.join(folder, cam + ".cam.json")))
        h, w = self.d["alpha"].shape
        self.h, self.w = h, w
        ax, t = self.d["cam_axes"], float(self.d["cam_tan"])
        yy, xx = np.meshgrid((0.5 - (np.arange(h) + 0.5) / h) * 2 * t, ((np.arange(w) + 0.5) / w - 0.5) * 2 * t * w / h, indexing="ij")
        self.ray = norm((xx[..., None] * ax[0] + yy[..., None] * ax[1] - ax[2]).astype(np.float32))
        self.V = -self.ray
        self.eye = np.array(self.info["cam_pos"], np.float32)
        self.N = norm(self.d["normal"])
        back = dot(self.N, self.V) < 0          # two-sided things face the eye, as in Godot
        self.N = np.where(back, -self.N, self.N)
        self.kind = np.rint(self.d["ident"][..., 0]).astype(int)
        self.solid = self.d["alpha"][..., None] > 0.5
        self.skies = None
        self.sky_e = float(self.info["env"].get("look", {}).get("sky", 1.0))

    def sky(self, dirs, level):
        """The sky picture that way, blurred by the shine's roughness (0..1)."""
        path = self.info["env"].get("sky", "")
        if not path or not os.path.exists(path):
            return None
        if self.skies is None:
            im = Image.open(path).convert("RGB").resize((1024, 512), Image.LANCZOS)
            a = lin(np.asarray(im, np.float32) / 255.0)
            self.skies = [a]
            for r in (6, 18, 40, 80):
                t = np.concatenate([a[:, -256:], a, a[:, :256]], 1)
                self.skies.append(blur(t, r)[:, 256:-256])
        u = np.arctan2(dirs[..., 0], -dirs[..., 2]) / (2 * PI)
        v = np.arccos(np.clip(dirs[..., 1], -1, 1)) / PI
        x = (u * 1024).astype(int) % 1024
        y = np.clip((v * 512).astype(int), 0, 511)
        lv = np.clip(level, 0, 1) * (len(self.skies) - 1)
        lo = np.floor(lv).astype(int)
        f = (lv - lo)[..., None]
        st = np.stack(self.skies)
        return (st[lo, y, x] * (1 - f) + st[np.minimum(lo + 1, len(self.skies) - 1), y, x] * f) * self.sky_e


def light(shot, info, o):
    d, N, V = shot.d, shot.N, shot.V
    P, env = d["place"], info["env"]
    look = env.get("look", {})
    alb = np.clip(d["albedo"], 0, None)
    rough = np.clip(d["misc"][..., 0:1], 0.02, 1)
    metal, spec = d["misc"][..., 1:2], d["misc"][..., 2:3]
    coat, coat_r = d["misc2"][..., 0:1], np.clip(d["misc2"][..., 1:2], 0.02, 1)
    if "ice" in o:
        on = (shot.kind == 1)[..., None]
        rough, spec = np.where(on, o["ice"][0], rough), np.where(on, o["ice"][1], spec)
    unlit = d["ident"][..., 2:3] > 0.5
    ao = np.clip(d["ident"][..., 1:2], 0, 1)
    skater = (shot.kind >= 10)[..., None]
    f0 = 0.16 * spec ** 2 * (1 - metal) + alb * metal
    nv = np.clip(dot(N, V), 1e-4, 1)
    diff = np.zeros_like(P)
    shine = np.zeros_like(P)

    def ggx(L, nl, r, f):
        H = norm(L + V)
        nh, lh = np.clip(dot(N, H), 0, 1), np.clip(dot(L, H), 0, 1)
        a = r * r
        k = nh * nh * (a * a - 1) + 1
        D = a * a / (PI * k * k)
        G = 0.5 / np.maximum(nl * (nv * (1 - a) + a) + nv * (nl * (1 - a) + a), 1e-4)
        return D * G * (f + (np.clip(50 * f[..., 1:2], 0, 1) - f) * (1 - lh) ** 5), lh

    def add(L, col, e, sp, vis):
        nonlocal diff, shine
        nl = np.clip(dot(N, L), 0, 1)
        g, lh = ggx(L, nl, rough, f0)
        fd = 2 * lh * lh * rough - 0.5
        burley = (1 + fd * (1 - nl) ** 5) * (1 + fd * (1 - nv) ** 5)
        c = lin(col)[None, None] * e * vis * nl
        diff = diff + c * burley
        s = g
        if coat.max() > 0:
            cg, _ = ggx(L, nl, coat_r, np.full_like(f0, 0.04))
            s = s + cg * coat * 0.25
        shine = shine + c * s * PI * sp

    for L in info["lights"]:
        col, e, sp = L["color"], L["energy"], L.get("specular", 1.0)
        if L["type"] == "sun":
            to = -np.array(L["dir"], np.float32)[None, None]
            if L.get("skaters"):
                add(to, o.get("fillcol", col), o.get("fill", e), sp, skater.astype(np.float32))
            else:
                nl = np.clip(dot(N, to), 0, 1)
                vis = np.clip(d["sun"].mean(-1, keepdims=True) / np.maximum(nl, 0.03), 0, 1)
                vis = 1 - (1 - vis) * L.get("shadow_opacity", 1.0)
                vis = np.where(skater, 1 - (1 - vis) * o.get("shaded", look.get("shaded", 1.0)), vis)      # (#517)
                vis = np.where((shot.kind == 4)[..., None], 0, vis)
                add(to, o.get("suncol", col), o.get("sun", e), sp, vis)
        elif L["type"] == "omni":
            v = np.array(L["pos"], np.float32)[None, None] - P
            r = np.sqrt(dot(v, v))
            nd = (r / L["range"]) ** 4
            att = np.maximum(1 - nd, 0) ** 2 * np.maximum(r, 1e-4) ** -L.get("decay", 1.0)
            add(v / np.maximum(r, 1e-4), col, e * o.get("lamp", 1.0), sp, att)
    amb = env["ambient"]
    amb = o.get("ambient", amb)
    ambient = lin(amb[:3])[None, None] * amb[3]
    # the sky's sheen (Godot's split sum, Karis' fit)
    R = norm(2 * nv * N - V)
    sky = shot.sky(R, rough[..., 0])
    if sky is None:
        sky = np.broadcast_to(lin(env.get("back", [0.05, 0.035, 0.03]))[None, None], P.shape)
    ra = rough * np.array([-1, -0.0275, -0.572, 0.022], np.float32) + np.array([1, 0.0425, 1.04, -0.04], np.float32)
    a004 = np.minimum(ra[..., 0:1] ** 2, 2 ** (-9.28 * nv)) * ra[..., 0:1] + ra[..., 1:2]
    A, B = -1.04 * a004 + ra[..., 2:3], 1.04 * a004 + ra[..., 3:4]
    sheen = sky * (f0 * A + B * np.clip(50 * f0[..., 1:2], 0, 1)) * o.get("skysheen", look.get("sheen", 1.0))
    ss = o.get("ssao", look.get("ssao", 0.0))
    if ss > 0:
        k = np.clip(ao, 0, 1) ** (0.75 * ss)
        ambient = ambient * k
        sheen = sheen * k
        la = look.get("ssao_light", 0.0)
        diff = diff * (1 - la + la * k)
    out = alb * (1 - metal) * (diff + ambient) + shine + sheen + d["glow"]
    out = np.where(unlit, d["glow"], out)
    # the skaters' edge light (SkaterLight's EDGE_SHADER, drawn over them): brighter where the surface turns from the
    # eye, more so where it faces up, in the arena's colour with some of the team's in it
    edge = look.get("edge")
    if "edge" in o:
        edge = o["edge"]                    # amount, power, share of the team's colour, r, g, b
    if edge:
        up = np.clip(0.5 + 0.5 * N[..., 1:2], 0, 1)
        team = np.where((np.isin(shot.kind, BLUE))[..., None], np.float32([0.2, 0.55, 1.0]), np.float32([1.0, 0.45, 0.1]))
        e_col = lin(np.float32(edge[3:6]) * (1 - edge[2]) + team * edge[2])
        out = out + np.where(skater, edge[0] * (1 - nv) ** edge[1] * up * e_col, 0)
    fog = env.get("fog")
    if fog:
        dist = np.sqrt(dot(P - shot.eye, P - shot.eye))
        dens = o.get("fog", fog["density"])
        out = out + (lin(o.get("fogcol", fog["color"]))[None, None] - out) * (1 - np.exp(-dist * dens))
    if "foot" in o:
        out = feet(shot, out, o["foot"])
    bg = shot.sky(shot.ray, np.zeros(shot.kind.shape))
    if bg is None:
        bg = np.broadcast_to(lin(env.get("back", [0.05, 0.035, 0.03]))[None, None], P.shape)
    out = np.where(shot.solid, out, bg)
    ov = d["over"]
    out = out * (1 - np.clip(ov[..., 3:4], 0, 1)) + ov[..., :3]
    # 2 x 2 samples to a pixel, as the game's MSAA joins them, before the glow and the tone curve
    out = np.minimum(out, 60).reshape(shot.h // 2, 2, shot.w // 2, 2, 3).mean((1, 3))
    gi = o.get("glow", look.get("glow", 0.5))
    if gi > 0:
        lum = out.max(-1, keepdims=True)
        th, bl = look.get("glow_threshold", 1.1), look.get("glow_bloom", 0.03)
        k = np.clip((lum - th) / 2.0, 0, 1)
        src = np.minimum(out * np.maximum(k * k * (3 - 2 * k), bl), 12)
        s = shot.w / 2 / 1600.0
        g = np.minimum(gi * sum(blur(src, r * s) for r in (6, 14, 30)) / 3, 6)
        out = out + g - out * g / 6
    out = out * o.get("expo", look.get("exposure", 1.0))
    tone, white = o.get("tone", look.get("tone", "filmic")), o.get("white", look.get("white", 6.0))
    out = agx(out, white) if tone == "agx" else filmic(out, white)
    out = srgb(out)
    bri, con, sat = (o.get(k, look.get(k2, 1.0)) for k, k2 in (("bri", "brightness"), ("con", "contrast"), ("sat", "saturation")))
    out = out * bri
    out = 0.5 + (out - 0.5) * con
    g = out.mean(-1, keepdims=True)
    return np.clip(g + (out - g) * sat, 0, 1).astype(np.float32)


def feet(shot, out, k):
    """A try of the soft shadow under each skater (SkaterLight's FootShade): darker ice round where it stands."""
    for s in sorted(set(shot.kind[shot.kind >= 10])):
        P = shot.d["place"]
        m = (shot.kind == s) & (P[..., 1] < 0.35)
        if m.sum() < 5:
            continue
        c = np.median(P[m], 0)
        r = np.sqrt((P[..., 0] - c[0]) ** 2 + (P[..., 2] - c[2]) ** 2) / 0.75
        a = np.where(shot.kind == 1, np.clip(1 - r, 0, 1) ** 1.3 * k, 0)[..., None]
        out = out * (1 - a) + np.array([0.0, 0.004, 0.02], np.float32) * a
    return out


def stats(shot, img):
    """What the eye has to tell apart, in the picture's own lightness (L*, 0..100)."""
    kind = shot.kind[::2, ::2]
    solid = shot.solid[::2, ::2, 0]
    over = shot.d["over"][::2, ::2, 3]
    y = lin(img) @ np.array([0.2126, 0.7152, 0.0722])
    L = np.where(y > 0.008856, 116 * np.cbrt(y) - 16, 903.3 * y)
    P = shot.d["place"][::2, ::2]
    ice = (kind == 1) & (over < 0.05)
    out = {}
    r = {}
    r["ice L"] = float(np.median(L[ice])) if ice.any() else 0
    # evenness: the ice in 3 m squares, the spread of their middles (no lines: the middle of each square)
    if ice.any():
        cell = (np.floor(P[..., 0] / 3) * 100 + np.floor(P[..., 2] / 3))[ice]
        li = L[ice]
        md = [np.median(li[cell == c]) for c in np.unique(cell) if (cell == c).sum() > 60]
        r["ice p10-p90"] = float(np.percentile(md, 90) - np.percentile(md, 10))
        r["ice darkest square"] = float(min(md))
    pk = kind == 5
    if pk.sum() > 3:
        ys, xs = np.nonzero(pk)
        q = 25
        box = np.zeros_like(pk)
        box[max(ys.min() - q, 0):ys.max() + q, max(xs.min() - q, 0):xs.max() + q] = True
        near = box & ice
        r["puck v ice"] = float(np.median(L[near]) - np.median(L[pk])) if near.any() else 0
        r["puck L"] = float(np.median(L[pk]))
    lab = to_lab(lin(img))
    rows, chroma = [], []
    for s in range(10, 18):
        m = kind == s
        if m.sum() < 150:
            continue
        ys, xs = np.nonzero(m)
        ring = np.zeros_like(m)
        for dy, dx in ((0, 5), (0, -5), (5, 0), (-5, 0), (4, 4), (-4, -4), (4, -4), (-4, 4)):
            ring |= np.roll(np.roll(m, dy, 0), dx, 1)
        ring &= ~m & (kind < 10)
        e = lab[m].mean(0) - lab[ring].mean(0)
        rows.append(float(np.sqrt((e ** 2).sum())))
        chroma.append(float(np.hypot(lab[m][:, 1], lab[m][:, 2]).mean()))
        r.setdefault("parts", {})[s - 10] = [round(float(np.percentile(L[m], p)), 1) for p in (5, 50, 95)]
    if rows:
        r["skater v behind"] = float(np.mean(rows))
        r["least of them"] = float(min(rows))
        r["skater colour"] = float(np.mean(chroma))
    blue = np.isin(kind, BLUE)
    org = np.isin(kind, [13, 14, 15, 17])
    if blue.sum() > 150 and org.sum() > 150:
        e = lab[blue].mean(0) - lab[org].mean(0)
        r["blue v orange"] = float(np.sqrt((e ** 2).sum()))
    rest = solid & np.isin(kind, (0, 4))
    if rest.any():
        r["stands L"] = float(np.median(L[rest]))
    r["clipped %"] = float((img.min(-1) > 0.985).mean() * 100)
    r["crushed %"] = float((L < 3).mean() * 100)
    return r


def to_lab(c):
    m = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]])
    x = c @ m.T / np.array([0.9505, 1.0, 1.089])
    f = np.where(x > 0.008856, np.cbrt(x), 7.787 * x + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


def parse(sets):
    o = {}
    for s in sets:
        k, v = s.split("=", 1)
        if k in ("tone",):
            o[k] = v
        else:
            v = [float(x) for x in v.split(",")]
            o[k] = v if len(v) > 1 else v[0]
    return o


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    opts = [a for a in sys.argv[1:] if a.startswith("--")]
    shot = Shot(args[0], args[1])
    info = dict(shot.info)
    for a in opts:
        if a.startswith("--json="):
            info = json.load(open(a[7:]))
    img = light(shot, info, parse([a[6:] for a in opts if a.startswith("--set=")]))
    Image.fromarray((img * 255 + 0.5).astype(np.uint8)).save(args[2], quality=93)
    print("LIT", args[2])
    if "--stats" in opts:
        print(json.dumps(stats(shot, img), indent=None, default=float))
