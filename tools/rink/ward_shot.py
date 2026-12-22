"""Pictures of the magic walls over the glass (#484) without opening the game: the picture exports can't carry a shader, so
this works out assets/rink/ward_wall.gdshader's own sums for every pixel and adds them to a moment lit by
tools/rink/light_shot.py. Change the two together.

python tools/rink/ward_shot.py <gbuffer dir> <cam> <out.png> --look=castle|tavern|elven
    [--hit=x,y,z,speed,age ...]   a puck that hit there at that many m/s, so many seconds ago (WardWall.force, LIFE)
    [--puck=x,y,z[,glow]]         the puck's place (nothing covers it) and how much the wall by it glows
    [--off]                       the same picture without the walls, to compare

<gbuffer dir>: tools/rink/light_gbuffer.py's, of a tools/match_shot.gd export. Not the game: see light_shot.py.
"""
import math, os, re, sys
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from light_shot import Shot, light, lin   # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def number(path, name):
    """A constant out of the game's own file."""
    text = open(os.path.join(ROOT, *path.split("/")), encoding="utf-8").read()
    return float(re.search(r"^const %s := ([\d.]+)" % name, text, re.M).group(1))


RINK, WARD = "scripts/sim/rink.gd", "scripts/view/ward_wall.gd"
SCALE = number(RINK, "SCALE")
GLASS_H, OFF = number(RINK, "GLASS_H"), number("scripts/view/rink_view.gd", "GLASS_O")
R = number(RINK, "CORNER_R") * SCALE
HX, HZ, RR = number(RINK, "HALF_W") * SCALE - R, number(RINK, "HALF_L") * SCALE - R, R + OFF
AROUND = 4 * (HX + HZ) + 2 * math.pi * RR
LIFE, CELL, SOFT, HARD, REACH_SOFT, REACH_HARD = (number(WARD, n) for n in ("LIFE", "CELL", "SOFT", "HARD", "REACH_SOFT", "REACH_HARD"))
CELLS = round(AROUND / CELL)
GLOW_R, BEHIND = 1.7, 0.3


def look_of(name):
    text = open(os.path.join(ROOT, *WARD.split("/")), encoding="utf-8").read()
    row = re.search(r'"%s": \{(.*)\}' % name, text).group(1)
    col = lambda k: lin(np.float32([float(v) for v in re.search(r'"%s": Color\(([^)]*)\)' % k, row).group(1).split(",")]))
    num = lambda k: float(re.search(r'"%s": ([\d.]+)' % k, row).group(1))
    return {"tint": col("tint"), "hot": col("hot"), "gaps": num("gaps"), "rest": num("rest")}


def fract(v):
    return v - np.floor(v)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def hash2(x, y):
    q = np.stack([fract(x * 0.1031), fract(y * 0.1031), fract(x * 0.1031)], -1)
    q = q + (q * (q[..., [1, 2, 0]] + 33.33)).sum(-1, keepdims=True)
    return fract((q[..., 0] + q[..., 1]) * q[..., 2])


def pyramid(look):
    a = np.asarray(Image.open(os.path.join(ROOT, "assets", "rink", "ward_%s.png" % look)).convert("RGB"), np.float32)[..., :2] / 255
    out = [a]
    while min(out[-1].shape[:2]) > 2:
        b = out[-1]
        out.append((b[::2, ::2] + b[1::2, ::2] + b[::2, 1::2] + b[1::2, 1::2]) / 4)
    return out


def sample(pyr, u, v, lod):
    """The picture at (u, v), 0..1, smoothly between its pixels and its smaller copies."""
    def at(l):
        res = np.zeros(u.shape + (2,), np.float32)
        for k in np.unique(l):
            m, p = l == k, pyr[k]
            h, w = p.shape[:2]
            x, y = u[m] * w - 0.5, v[m] * h - 0.5
            x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
            fx, fy = (x - x0)[:, None], (y - y0)[:, None]
            c = lambda i, j: p[np.clip(j, 0, h - 1), np.clip(i, 0, w - 1)]
            res[m] = (c(x0, y0) * (1 - fx) + c(x0 + 1, y0) * fx) * (1 - fy) + (c(x0, y0 + 1) * (1 - fx) + c(x0 + 1, y0 + 1) * fx) * fy
        return res
    lod = np.clip(lod, 0, len(pyr) - 1.001)
    lo = np.floor(lod).astype(int)
    f = (lod - lo)[..., None]
    return at(lo) * (1 - f) + at(lo + 1) * f


def crossings(eye, ray):
    """Where each ray crosses the walls: (t, normal x, normal z, m round the rink) of every stretch it could."""
    ox, oz, dx, dz = eye[0], eye[2], ray[..., 0], ray[..., 2]
    side = lambda v: np.where(np.abs(v) < 1e-7, 1e-7, v)
    q = RR * math.pi / 2
    out = []
    for nx, nz, s0 in ((1, 0, 0), (0, 1, 2 * HZ + q), (-1, 0, 2 * HZ + 2 * HX + 2 * q), (0, -1, 4 * HZ + 2 * HX + 3 * q)):
        t = ((HX + RR) * nx - ox) / side(dx) if nx else ((HZ + RR) * nz - oz) / side(dz)
        along = (oz + dz * t) * nx if nx else -(ox + dx * t) * nz
        half = HZ if nx else HX
        out.append((np.where(np.abs(along) <= half, t, -1), np.full_like(t, nx), np.full_like(t, nz), s0 + along + half))
    for k, (cx, cz) in enumerate(((HX, HZ), (-HX, HZ), (-HX, -HZ), (HX, -HZ))):
        a, b = dx * dx + dz * dz, (ox - cx) * dx + (oz - cz) * dz
        c = (ox - cx) ** 2 + (oz - cz) ** 2 - RR * RR
        disc = b * b - a * c
        root = np.sqrt(np.maximum(disc, 0))
        s0 = [2 * HZ, 2 * HZ + q + 2 * HX, 4 * HZ + 2 * q + 2 * HX, 4 * HZ + 3 * q + 4 * HX][k]
        for sg in (-1, 1):
            t = (-b + sg * root) / np.maximum(a, 1e-9)
            nx, nz = (ox + dx * t - cx) / RR, (oz + dz * t - cz) / RR
            ang = np.mod(np.arctan2(nz, nx) - k * math.pi / 2, 2 * math.pi)
            out.append((np.where((disc > 0) & (ang < math.pi / 2), t, -1), nx, nz, s0 + ang * RR))
    return out


def walls(shot, look, hits, puck, glow, time=0.0):
    """The light the walls add to every pixel (the shader's fragment(), a pixel at a time)."""
    L, pyr = look_of(look), pyramid(look)
    depth = np.where(shot.solid[..., 0], np.sqrt(((shot.d["place"] - shot.eye) ** 2).sum(-1)), 1e9)
    add = np.zeros(shot.ray.shape, np.float32)
    pix = 2 * float(shot.d["cam_tan"]) / shot.h * 2      # a finished pixel's angle (two samples across)
    w = AROUND / CELLS
    P = np.float32(puck)
    for t, nx, nz, s in crossings(shot.eye, shot.ray):
        y = shot.eye[1] + shot.ray[..., 1] * t
        m = (t > 0.05) & (t < depth) & (y >= GLASS_H) & (y < GLASS_H + 40)
        if not m.any():
            continue
        t, nx, nz, s, ray = t[m], nx[m], nz[m], s[m], shot.ray[m]
        wp = shot.eye + ray * t[:, None]
        gx, gy = s / w, (wp[:, 1] - GLASS_H) / CELL
        gx = gx + 0.5 * np.mod(np.floor(gy), 2)
        ix, iy = np.floor(gx), np.floor(gy)
        fx, fy = gx - ix, gy - iy
        low = (iy < 0.5).astype(np.float32)
        g = np.floor(hash2(ix + 71, iy + 71) * 16)
        u, v = (np.mod(g, 8) + fx) / 8, (np.floor(g / 8) + 1 - fy) / 2
        face = np.maximum(np.abs(ray[:, 0] * nx + ray[:, 2] * nz), 0.12)
        ink = sample(pyr, u, v, np.log2(np.maximum(t * pix / CELL * 128 / np.sqrt(face), 1e-3)))
        ink *= (np.maximum(low, hash2(ix + 7, iy + 7) >= L["gaps"]) * (0.75 + 0.25 * hash2(ix + 19, iy + 19)))[:, None]
        mid = wp + np.stack([-nz * (0.5 - fx) * w, (0.5 - fy) * CELL, nx * (0.5 - fx) * w], -1)
        lit = low * L["rest"] * (0.7 + 0.3 * np.sin(s / AROUND * 6.2831853 * 9 - time * 0.7))
        ring = np.zeros_like(lit)
        for hx, hy, hz, speed, age in hits:
            f = min(max((speed - SOFT) / (HARD - SOFT), 0), 1)
            r, a = REACH_SOFT + (REACH_HARD - REACH_SOFT) * f, age / LIFE
            if not 0 <= a < 1:
                continue
            k = (0.4 + 0.6 * f) * (1 - a) * (1 - a * a)
            front = r * (1 - (1 - a) ** 2) + 0.15
            at = np.float32([hx, hy, hz])
            d, dp = np.sqrt(((mid - at) ** 2).sum(-1)), np.sqrt(((wp - at) ** 2).sum(-1))
            lit += k * 2.6 * (1 - smooth(front - 0.15, front + 0.2, d)) * np.exp(-np.maximum(front - d, 0) * 1.1) * (1 - smooth(r * 0.5, r + 0.4, d))
            ring += k * (0.5 * np.exp(-((dp - front) / 0.05) ** 2) + 1.2 * np.exp(-dp * dp * 9) * max(1 - a * 3.5, 0))
        if glow > 0:
            lit += glow * 0.55 * (1 - smooth(0.2, GLOW_R, np.sqrt(((mid - P) ** 2).sum(-1))))
        amount = lit * (ink[:, 0] + 0.35 * ink[:, 1]) + ring
        k = 1 - (1 - BEHIND) * smooth(-0.2, 0.5, -(ray[:, 0] * nx + ray[:, 2] * nz) * t)
        k = k * smooth(1.2, 4.0, t)
        pd = P - shot.eye
        far = np.sqrt((pd ** 2).sum())
        near = np.sqrt((np.cross(ray * t[:, None], pd / far) ** 2).sum(-1))
        k = np.where(far > t, k * smooth(0.12, 0.45, near), k)
        h = np.clip((lit * ink[:, 0] + ring) * 0.55 - 0.15, 0, 1)[:, None]
        add[m] += (L["tint"] * (1 - h) + L["hot"] * h) * (amount * k)[:, None]
    return add


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    opt = lambda n, d="": next((a[len(n) + 3:] for a in sys.argv[1:] if a.startswith("--%s=" % n)), d)
    nums = lambda t: [float(x) for x in t.split(",")]
    shot = Shot(args[0], args[1])
    hits = [nums(a[6:]) for a in sys.argv[1:] if a.startswith("--hit=")]
    puck = nums(opt("puck", "0,-9,0"))
    if "--off" not in sys.argv:
        shot.d["over"][..., :3] += walls(shot, opt("look", "castle"), hits, puck[:3], puck[3] if len(puck) > 3 else 0.0)
    img = light(shot, shot.info, {})
    Image.fromarray((img * 255 + 0.5).astype(np.uint8)).save(args[2], quality=93)
    print("WARD", args[2])
