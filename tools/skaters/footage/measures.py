"""The numbers: bends, leans, reaches and timing, from the body in 3D, over one average cycle (or a move's seconds),
each with how far to trust it. Our own clips and a skater's footage go through the same lines here, so the two compare.
"""
import warnings

import numpy as np

from .tracks import J, JOINTS, SWAP, _corr

STEPS = 100           # points a measure's curve has over the cycle
LIFTED = 0.04         # leg lengths: a skate this far above the other one is off the ice

# key: (words, unit, which ways it has to be seen: x across the skater, y up, z along)
MEASURES = {
    "knee": ("knee (180 is straight)", "deg", "yz"),
    "hip": ("hip, trunk to thigh (180 is straight)", "deg", "yz"),
    "ankle": ("ankle, shin to skate", "deg", "yz"),
    "out": ("skate out to its side of the hips", "leg", "x"),
    "ahead": ("skate ahead of the hips (minus: behind)", "leg", "z"),
    "lift": ("skate above the other one", "leg", "y"),
    "elbow": ("elbow (180 is straight)", "deg", "xyz"),
    "hand_out": ("hand out to its side of the hips", "leg", "x"),
    "hand_ahead": ("hand ahead of the hips", "leg", "z"),
    "hand_up": ("hand above the hips", "leg", "y"),
    "lean": ("trunk lean forward", "deg", "yz"),
    "side_lean": ("trunk lean to its left", "deg", "xy"),
    "hip_height": ("hips above the lower skate", "leg", "y"),
    "sway": ("hips side to side of their path", "leg", "x"),
    "hip_turn": ("hips turned to its left", "deg", "xz"),
    "shoulder_turn": ("shoulders turned to its left", "deg", "xz"),
    "twist": ("shoulders turned against the hips", "deg", "xz"),
    "hip_tilt": ("left hip higher than the right", "deg", "xy"),
    "shoulder_tilt": ("left shoulder higher than the right", "deg", "xy"),
}
SIDED = ("knee", "hip", "ankle", "out", "ahead", "lift", "elbow", "hand_out", "hand_ahead", "hand_up")
KEYS = [s + k for k in SIDED for s in ("l_", "r_")] + [k for k in MEASURES if k not in SIDED]


def kind(key):
    return key[2:] if key[:2] in ("l_", "r_") else key


def words(key):
    w = MEASURES[kind(key)][0]
    return ("left " if key.startswith("l_") else "right ") + w if key[:2] in ("l_", "r_") else w


def unit(key):
    return MEASURES[kind(key)][1]


def _bend(a, b, c):
    u, v = a - b, c - b
    d = (u * v).sum(-1) / (np.linalg.norm(u, axis=-1) * np.linalg.norm(v, axis=-1))
    return np.degrees(np.arccos(np.clip(d, -1, 1)))


def heading(X, clock, cycle, folded):
    """Which way the skater faces, moment by moment (radians round to its left): square to its hips, with the stride's own
    turning to and fro left out of it, so that stays in the numbers; for a one-off move, as it starts."""
    side = X[:, J["l_hip"]] - X[:, J["r_hip"]]
    ok = np.isfinite(side[:, 0])
    a = np.interp(clock, clock[ok], np.unwrap(np.arctan2(-side[ok, 2], side[ok, 0])))
    if folded:
        return np.full(len(X), a.mean())
    if cycle is None:
        n = max(2, int(0.08 * len(X)))
        return np.full(len(X), a[:n].mean())
    return _path_of(clock, a, cycle)[0]


def _path_of(clock, y, cycle):
    """A line (a bend, when there are two cycles to see it in) with the stride's own to and fro taken off it: (that line
    at each moment, the to and fro's four numbers: cos and sin, once and twice a cycle)."""
    ok = np.isfinite(y)
    u = 2 * np.pi * clock / cycle
    x = clock - clock.mean()
    A = [np.ones_like(x), x] + ([x ** 2] if clock[-1] > 1.8 * cycle else [])
    k = len(A)
    for h in (1, 2):
        A += [np.cos(h * u), np.sin(h * u)]
    A = np.stack(A, 1)
    c = np.linalg.lstsq(A[ok], y[ok], rcond=None)[0]
    return A[:, :k] @ c[:k], c[k:]


def curves(X, clock, cycle, folded):
    """Every measure at every moment, {key: array}, from (moments, joints, 3) in leg lengths."""
    h = heading(X, clock, cycle, folded)
    c, s = np.cos(h)[:, None], np.sin(h)[:, None]
    # turned so that x is its left and z ahead (a heading h faces (sin h, cos h))
    x = X[..., 0] * c - X[..., 2] * s
    z = X[..., 0] * s + X[..., 2] * c
    B = np.stack([x, X[..., 1], z], -1)
    p = {n: B[:, i] for n, i in J.items()}
    hips, sho = (p["l_hip"] + p["r_hip"]) / 2, (p["l_shoulder"] + p["r_shoulder"]) / 2
    trunk = sho - hips
    low = np.fmin(p["l_ankle"][:, 1], p["r_ankle"][:, 1])
    out = {}
    for s_, sg in (("l_", 1.0), ("r_", -1.0)):
        hip, knee, ank, toe, heel = (p[s_ + n] for n in ("hip", "knee", "ankle", "toe", "heel"))
        sh, el, wr = (p[s_ + n] for n in ("shoulder", "elbow", "wrist"))
        out[s_ + "knee"] = _bend(hip, knee, ank)
        out[s_ + "hip"] = _bend(hip + trunk, hip, knee)
        out[s_ + "ankle"] = _bend(knee, ank, ank + toe - heel)
        out[s_ + "out"] = sg * (ank - hips)[:, 0]
        out[s_ + "ahead"] = (ank - hips)[:, 2]
        out[s_ + "lift"] = ank[:, 1] - low
        out[s_ + "elbow"] = _bend(sh, el, wr)
        out[s_ + "hand_out"] = sg * (wr - hips)[:, 0]
        out[s_ + "hand_ahead"] = (wr - hips)[:, 2]
        out[s_ + "hand_up"] = (wr - hips)[:, 1]
    out["lean"] = np.degrees(np.arctan2(trunk[:, 2], trunk[:, 1]))
    out["side_lean"] = np.degrees(np.arctan2(trunk[:, 0], trunk[:, 1]))
    out["hip_height"] = hips[:, 1] - low
    for n, w in (("hip", p["l_hip"] - p["r_hip"]), ("shoulder", p["l_shoulder"] - p["r_shoulder"])):
        out[n + "_turn"] = np.degrees(np.arctan2(-w[:, 2], w[:, 0]))
        out[n + "_tilt"] = np.degrees(np.arctan2(w[:, 1], np.hypot(w[:, 0], w[:, 2])))
    t = out["shoulder_turn"] - out["hip_turn"]
    out["twist"] = (t + 180.0) % 360.0 - 180.0
    # the hips against their own path over the ice: only where the path is known (cameras that stood still)
    out["sway"] = np.full(len(X), np.nan)
    return out, B, hips


GAP = 0.08            # of the cycle (or the move): a gap in a measure up to this long is bridged, a longer one stays a gap


def _fill(y, x, cyclic, gap=GAP):
    """y over x (shares), its short gaps bridged with a straight line."""
    ok = np.isfinite(y)
    if ok.sum() < 3:
        return np.full(len(y), np.nan)
    a, v = (np.r_[x[ok] - 1.0, x[ok], x[ok] + 1.0], np.tile(y[ok], 3)) if cyclic else (x[ok], y[ok])
    i = np.clip(np.searchsorted(a, x, "right"), 1, len(a) - 1)
    far = a[i] - a[i - 1]
    return np.where(ok | (far <= gap + 1e-9), np.interp(x, a, v), np.nan)


def onto(x, clock, y, cyclic):
    """y at shares `clock` -> at shares x, gaps kept."""
    y = _fill(y, clock, cyclic)
    ok = np.isfinite(y)
    if ok.sum() < 3:
        return np.full(len(x), np.nan)
    a, v, g = (np.r_[clock, 1.0], np.r_[y, y[0]], np.r_[ok, ok[0]]) if cyclic else (clock, y, ok)
    return np.where(np.interp(x, a, g.astype(float)) > 0.99, np.interp(x, a, np.where(g, v, 0.0)), np.nan)


def fold(clock, y, cycle, n=STEPS):
    """A measure over time -> its average cycle (n points), how much the cycles differ (the middle spread), and the share
    of the cycle that was seen."""
    ph = np.arange(n) / n
    rows = []
    k = 0
    dt = clock[1] - clock[0]
    ok = np.isfinite(y)
    while k * cycle < clock[-1] + dt:
        t = (k + ph) * cycle
        v = np.interp(t, clock[ok], y[ok]) if ok.sum() > 3 else np.full(n, np.nan)
        near = np.abs(t[:, None] - clock[ok][None]).min(1) if ok.any() else np.full(n, 9.0)
        rows.append(np.where((near <= 1.01 * dt) & (t <= clock[-1] + dt / 2), v, np.nan))
        k += 1
    rows = np.array(rows)
    with warnings.catch_warnings():
        warnings.simplefilter("ignore")
        m = np.nanmean(rows, 0)
        d = rows - m
        sp = float(np.sqrt(np.nanmean(d ** 2) * 2)) if (np.isfinite(rows).sum(0) > 1).any() else float("nan")
    return m, sp, float(np.isfinite(m).mean())


def sway_of(clock, across, cycle, n=STEPS):
    """The hips' side to side over the cycle, with the skater's own path (straight, or bending) taken out."""
    c = _path_of(clock, across, cycle)[1]
    v = 2 * np.pi * np.arange(n) / n
    return c[0] * np.cos(v) + c[1] * np.sin(v) + c[2] * np.cos(2 * v) + c[3] * np.sin(2 * v)


def roll(y, share):
    """A cycle's curve started `share` of the cycle later."""
    n = len(y)
    x = np.arange(n) + share * n
    i = np.floor(x).astype(int)
    f = x - i
    return y[i % n] * (1 - f) + y[(i + 1) % n] * f


def _cross(y, lvl, start, step, n):
    """The first point from `start`, going by `step`, where y falls to lvl (in points, between two when it can)."""
    for k in range(n):
        a, b = y[(start + k * step) % n], y[(start + (k + 1) * step) % n]
        if a > lvl >= b:
            return start + step * (k + (a - lvl) / max(a - b, 1e-9))
    return None


def timing(c, cycle):
    """A stride's moments, per leg, as shares of the cycle: the push (from the skate starting out from under the body to
    its farthest out), the skate off the ice, back on it."""
    out = {}
    for s in ("l_", "r_"):
        y, up = c[s + "out"], c[s + "lift"]
        if not np.isfinite(y).all():
            continue
        n = len(y)
        lo, hi = y.min(), y.max()
        if hi - lo < 0.08:
            continue
        pk = int(y.argmax())
        a = _cross(y, lo + 0.10 * (hi - lo), pk, -1, n)
        d = {"push_start": (a / n) % 1.0, "push_end": pk / n, "push": ((pk - a) / n) % 1.0}
        if np.isfinite(up).all() and up.max() > LIFTED:
            t = int(up.argmax())
            off, on = _cross(up, LIFTED, t, -1, n), _cross(up, LIFTED, t, 1, n)
            if off is not None and on is not None:
                d.update({"off_ice": (off / n) % 1.0, "set_down": (on / n) % 1.0, "recovery": ((on - off) / n) % 1.0})
        out[s[0]] = d
    return out


def zero(c):
    """Where the left skate's push starts, as a share of the cycle: from the whole wave of the left skate's going out
    against the right's (behind against ahead when across was not seen), so one noisy point cannot move it."""
    n = STEPS
    e = np.exp(-2j * np.pi * np.arange(n) / n)
    y = c["l_out"] - c["r_out"]
    if np.isfinite(y).all() and np.ptp(y) > 0.10:
        return float((np.angle((y * e).sum()) / (-2 * np.pi)) - 0.42) % 1.0      # farthest out about 0.42 after its start
    y = c["r_ahead"] - c["l_ahead"]
    if np.isfinite(y).all() and np.ptp(y) > 0.06:
        return float((np.angle((y * e).sum()) / (-2 * np.pi)) - 0.45) % 1.0
    return 0.0


class Measured:
    """curve: {key: array of STEPS over the cycle or the move, NaN where not seen}; sure: {key: "good" / "fair" / "rough"
    / "no"}; give: {key: plus or minus}; X: the average body (STEPS, joints, 3), leg lengths, its hips over 0."""


def own(X, secs, cyclic):
    """Our own clip's measures (the truth: nothing to doubt)."""
    n = len(X)
    clock = np.arange(n) / n if cyclic else np.linspace(0, secs, n)
    c, B, hips = curves(X, clock, 1.0 if cyclic else None, cyclic)
    out = Measured()
    x = np.arange(STEPS) / STEPS
    out.curve = {}
    if cyclic:
        c["sway"] = hips[:, 0] - hips[:, 0].mean()
    for k in KEYS:
        out.curve[k] = onto(x, clock if cyclic else clock / secs, c[k], cyclic)
    out.sure = {k: "good" for k in KEYS}
    out.give = {k: 0.0 for k in KEYS}
    out.cyclic, out.seconds, out.kind = cyclic, secs, "own"
    out.shift = zero(out.curve) if cyclic else 0.0
    Y = np.empty((STEPS,) + B.shape[1:])
    for j in range(B.shape[1]):
        for a in range(3):
            v = B[:, j, a] - hips[:, a]
            Y[:, j, a] = np.interp(x, np.r_[clock, 1.0], np.r_[v, v[0]]) if cyclic else np.interp(x, clock / secs, v)
    out.X = Y
    out.timing = timing(out.curve, 1.0) if cyclic else {}
    out.path, out.world = None, True
    if cyclic:
        s = out.shift
        out.shift = 0.0
        out = later(out, s)
        out.shift = s
    return out


def seen_ways(body):
    """How well each way (x across, y up, z along the skater) shows in the cameras there were: 1, straight on; 0, only
    ever along a camera's line of sight."""
    rays = body.solved.rays.reshape(-1, 3)
    h = heading(body.X, body.clock, body.cycle, body.folded)
    H = np.tile(h, body.solved.rays.shape[0])
    ok = np.isfinite(rays[:, 0]) & np.isfinite(H)
    rays, H = rays[ok], H[ok]
    x = rays[:, 0] * np.cos(H) - rays[:, 2] * np.sin(H)
    z = rays[:, 0] * np.sin(H) + rays[:, 2] * np.cos(H)
    r = np.stack([x, rays[:, 1], z], -1)
    M = np.eye(3) - np.einsum("na,nb->ab", r, r) / len(r)
    if body.kind == "c":                       # one camera: how much of each way lies across its line of sight
        return {a: float(np.sqrt(max(M[i, i], 0.0))) for i, a in enumerate("xyz")}
    inv = np.linalg.inv(M * 2.0 + 1e-6 * np.eye(3))      # two cameras square to each other give 1 each way across
    return {a: float(min(1.0, 1.0 / np.sqrt(inv[i, i]))) for i, a in enumerate("xyz")}


BASE = {"a": {"deg": 2.5, "leg": 0.02}, "b": {"deg": 5.0, "leg": 0.04}, "c": {"deg": 7.0, "leg": 0.06}}
# told by two joints close together (the hips' two, a skate's heel and toe), or by the path: a small slip turns it far
SMALL = {"ankle": 2.0, "hip_turn": 1.6, "shoulder_turn": 1.6, "twist": 2.0, "hip_tilt": 1.4, "shoulder_tilt": 1.4,
         "side_lean": 1.4, "sway": 2.0}
GRADE = ["no", "rough", "fair", "good"]
# What a body tracker adds: its hip, knee or wrist is not quite where our bones have theirs, and it slips on skates. How
# far a measure read from pictures was off the true one, on the worse of two of our own bodies striding (the monk, the
# fighter), three cameras, whose joints are known (docs/skaters/footage.md, "The tracker").
OFF = {"knee": 36.0, "hip": 28.0, "ankle": 33.0, "out": 0.09, "ahead": 0.13, "lift": 0.02, "elbow": 10.0, "hand_out": 0.20,
       "hand_ahead": 0.33, "hand_up": 0.06, "lean": 12.0, "side_lean": 13.0, "hip_height": 0.16, "sway": 0.02,
       "hip_turn": 6.0, "shoulder_turn": 20.0, "twist": 20.0, "hip_tilt": 6.0, "shoulder_tilt": 6.0}


def measured(body):
    """A solved Body -> Measured."""
    out = Measured()
    c, B, hips = curves(body.X, body.clock, body.cycle, body.folded)
    x = np.arange(STEPS) / STEPS
    steady = None
    if body.average is not None:
        steady, B2, hips2 = curves(body.average.X, body.average.clock, body.average.cycle, True)
    out.cyclic = bool(body.cycle)
    out.kind, out.world = body.kind, body.world
    out.seconds = body.cycle if body.cycle else float(body.clock[-1])
    out.curve, spread, seen = {}, {}, {}
    for k in KEYS:
        if k == "sway":
            continue
        y = c[k]
        if body.folded:
            out.curve[k], spread[k] = onto(x, body.clock, y, True), np.nan
            seen[k] = float(np.isfinite(out.curve[k]).mean())
        elif body.cycle:
            v, spread[k], seen[k] = fold(body.clock, y, body.cycle)
            out.curve[k] = _fill(v, x, True)
            if steady is not None:
                out.curve[k] = onto(x, body.average.clock, steady[k], True)
        else:
            out.curve[k], spread[k] = onto(x, body.clock / body.clock[-1], y, False), np.nan
            seen[k] = float(np.isfinite(out.curve[k]).mean())
    if body.world and body.cycle and body.clock[-1] > 1.1 * body.cycle:
        out.curve["sway"] = sway_of(body.clock, hips[:, 0], body.cycle)
        spread["sway"], seen["sway"] = np.nan, 1.0
    else:
        out.curve["sway"], spread["sway"], seen["sway"] = np.full(STEPS, np.nan), np.nan, 0.0
    # the average body, for the stick figures
    rel = B - hips[:, None]
    Y = np.full((STEPS,) + B.shape[1:], np.nan)
    for j in range(B.shape[1]):
        for a in range(3):
            y = rel[:, j, a]
            if body.folded:
                Y[:, j, a] = onto(x, body.clock, y, True)
            elif steady is not None:
                Y[:, j, a] = onto(x, body.average.clock, B2[:, j, a] - hips2[:, a], True)
            elif body.cycle:
                Y[:, j, a] = _fill(fold(body.clock, y, body.cycle)[0], x, True)
            else:
                Y[:, j, a] = onto(x, body.clock / body.clock[-1], y, False)
    out.X = Y
    # start the cycle where the left skate starts its push
    if out.cyclic:
        out.shift = zero({k: _fill(v, x, True, 0.5) for k, v in out.curve.items()})
        out.curve = {k: roll(v, out.shift) for k, v in out.curve.items()}
        for j in range(Y.shape[1]):
            for a in range(3):
                Y[:, j, a] = roll(Y[:, j, a], out.shift)
        out.timing = timing(out.curve, body.cycle)
    else:
        out.shift, out.timing = 0.0, {}
    out.ways = seen_ways(body)
    out.sure, out.give, out.seen = {}, {}, seen
    out.tracked = any(not getattr(c, "exact", False) for c in body.clips)
    # a clip the tracker read badly, or cameras that do not agree on one body: nothing in it is better than a hint
    # (one camera has no other to catch a foot read on the stick)
    out.poor = any(getattr(c, "poor", False) for c in body.clips) or (
        out.tracked if body.kind == "c" else body.solved.miss > 0.035)
    for k in KEYS:
        need = MEASURES[kind(k)][2]
        s = min(out.ways[a] for a in need)
        g = {"a": 3, "b": 2, "c": 2}[body.kind]
        if kind(k) in SMALL:
            g = min(g, 2)
        if s < 0.25:
            g = 0
        elif s < 0.5:
            g = min(g, 1)
        elif s < 0.7:
            g = min(g, 2)
        # a bend is told from the bones' lengths where one way is hidden, not seen
        if kind(k) in ("knee", "hip") and s < 0.25 and out.ways["z"] >= 0.5:
            g = 1
        # one camera: what lies along its line of sight is worked out, not seen
        if body.kind == "c" and (s < 0.7 or kind(k) in ("knee", "elbow", "ankle")):
            g = min(g, 1)
        # a move done once, turning, to one camera: nothing else holds the depth down
        if body.kind == "c" and not body.cycle:
            g = min(g, 1)
        if out.poor:
            g = min(g, 1)
        elif out.tracked:
            g = min(g, 2)
        if seen[k] < 0.35:
            g = 0
        elif seen[k] < 0.75:
            g = min(g, 1)
        wide = 12.0 if unit(k) == "deg" else 0.10
        if np.isfinite(spread[k]) and spread[k] > wide:
            g = min(g, 2)
        out.sure[k] = GRADE[g]
        base = BASE[body.kind][unit(k)] * SMALL.get(kind(k), 1.0) / max(min(s * 1.2, 1.0), 0.3)
        sp = spread[k] if np.isfinite(spread[k]) else 0.0
        n = max(body.clock[-1] / body.cycle, 1.0) if body.cycle and not body.folded else 1.0
        out.give[k] = float(np.hypot(base, sp / np.sqrt(n)))
        if out.tracked:
            out.give[k] = float(np.hypot(out.give[k], OFF[kind(k)]))
            if g > 1 and out.give[k] > (10.0 if unit(k) == "deg" else 0.10):
                out.sure[k] = "rough"
        if g == 0:
            out.curve[k] = np.full(STEPS, np.nan)
    # the push is read off the skate's way out to the side: no surer than that is
    out.timing_sure = GRADE[min(GRADE.index(out.sure[s + "_out"]) for s in out.timing)] if out.timing else "no"
    out.path = None
    if body.world:
        P = np.nanmean(body.X[:, [J["l_hip"], J["r_hip"]]], 1)
        ok = np.isfinite(P[:, 0])
        d = np.polyfit(body.clock[ok], P[ok], 1)[0]
        out.path = float(np.hypot(d[0], d[2]))            # leg lengths a second
    return out


FIT = [s + k for k in ("knee", "out", "ahead", "lift", "hip") for s in ("l_", "r_")] + ["lean", "hip_turn", "twist"]


def best_shift(a, b, cyclic, keys=FIT):
    """How far b has to start later (share of the cycle, or of a's length) to look most like a; and how alike."""
    use = [k for k in keys if np.isfinite(a.curve[k]).mean() > 0.6 and np.isfinite(b.curve[k]).mean() > 0.6]
    if not use:
        return 0.0, 0.0

    def stack(m, share=0.0):
        rows = []
        for k in use:
            v = _fill(m.curve[k], np.arange(STEPS) / STEPS, cyclic, 0.5)
            rows.append((roll(v, share) if cyclic else v) / (15.0 if unit(k) == "deg" else 0.10))
        return np.stack(rows, 1)
    A = stack(a)
    best = max(np.arange(0, 1, 0.01), key=lambda s: _corr(A, stack(b, s)))
    fine = max(best + np.arange(-0.01, 0.0101, 0.002), key=lambda s: _corr(A, stack(b, s)))
    return float(fine), float(_corr(A, stack(b, fine)))


def later(m, share):
    """A Measured whose cycle starts `share` later."""
    out = Measured()
    out.__dict__.update(m.__dict__)
    out.curve = {k: roll(v, share) for k, v in m.curve.items()}
    out.X = np.stack([np.stack([roll(m.X[:, j, a], share) for a in range(3)], -1) for j in range(m.X.shape[1])], 1)
    out.timing = {s: {k: ((v - share) % 1.0 if k in ("push_start", "push_end", "off_ice", "set_down") else v)
                      for k, v in d.items()} for s, d in m.timing.items()}
    return out


def mirrored(m):
    """The same move done to the other side."""
    out = Measured()
    out.__dict__.update(m.__dict__)
    c = {}
    for k, v in m.curve.items():
        if k[:2] in ("l_", "r_"):
            c[("r_" if k[0] == "l" else "l_") + k[2:]] = v
        else:
            c[k] = -v if k in ("side_lean", "sway", "hip_turn", "shoulder_turn", "twist", "hip_tilt", "shoulder_tilt") else v
    out.curve = c
    out.X = m.X[:, SWAP] * np.array([-1.0, 1.0, 1.0])
    out.timing = {("r" if s == "l" else "l"): d for s, d in m.timing.items()}
    return out


def in_time(m, own):
    """Our one-off move laid over the skater's in seconds: ({key: curve on m's points}, how long after m's start ours
    begins). Before it begins and after it ends ours holds still."""
    x = np.arange(STEPS) / STEPS * m.seconds
    mine = np.arange(STEPS) / STEPS * own.seconds
    best = None
    for lag in np.arange(-0.3, max(m.seconds - 0.2, 0.0) + 0.3, 0.01):
        c = {k: np.interp(x - lag, mine, own.curve[k]) for k in FIT}
        e = [np.nanmean((m.curve[k] - c[k]) ** 2) / (225.0 if unit(k) == "deg" else 0.01)
             for k in FIT if np.isfinite(m.curve[k]).mean() > 0.3]
        e = np.mean(e) if e else 0.0
        if best is None or e < best[0]:
            best = (e, float(lag))
    lag = best[1]
    return {k: np.interp(x - lag, mine, own.curve[k]) for k in KEYS}, lag, best[0]


def beside(m, own):
    """Our clip ready to stand beside the footage: (it, started where the skater's cycle starts and mirrored if that is
    how it was done; its curves on m's points; how, in words)."""
    if m.cyclic and own.cyclic:
        s, l = best_shift(m, own, True)
        flip = mirrored(own)
        s2, l2 = best_shift(m, flip, True)
        if l2 > l + 0.02:
            own, s, l = flip, s2, l2
        o = later(own, s)
        return o, o.curve, "%sLined up where the two are most alike (%.0f%% alike)." % (
            "Ours is mirrored: the skater does it to the other side. " if own is flip else "", 100 * max(l, 0.0))
    a, b = in_time(m, own), in_time(m, mirrored(own))
    how = ""
    if b[2] < a[2] * 0.9:
        own, a, how = mirrored(own), b, "Ours is mirrored: the skater does it to the other side. "
    o = Measured()
    o.__dict__.update(own.__dict__)
    x = np.arange(STEPS) / STEPS * m.seconds - a[1]
    mine = np.arange(STEPS) / STEPS * own.seconds
    o.X = np.stack([np.stack([np.interp(x, mine, own.X[:, j, k]) for k in range(3)], -1) for j in range(own.X.shape[1])], 1)
    o.curve, o.seconds = a[0], m.seconds
    return o, a[0], how + "Laid over the footage in seconds where the two are most alike: ours starts %.2f s in." % a[1]
