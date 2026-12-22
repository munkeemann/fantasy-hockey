"""One camera's view of one skater: joints per frame, cleaned, on a clock.

The file a tracker writes, and the plain way in without one (all pictures sizes and places in pixels, y down):

  {"size": [1920, 1080], "fps": 30, "slow": 1, "moving": false,
   "frames": [{"t": 0.0, "people": [{"l_hip": [x, y, confidence 0..1], ...}, ...]}, ...]}

"t" may be left out (then frame / fps), and "joints": {...} may stand for "people" with one person. A joint that was
not seen is left out or null.
"""
import json
import os

import numpy as np

JOINTS = ["nose", "l_shoulder", "r_shoulder", "l_elbow", "r_elbow", "l_wrist", "r_wrist", "l_hip", "r_hip", "l_knee",
          "r_knee", "l_ankle", "r_ankle", "l_heel", "r_heel", "l_toe", "r_toe"]
J = {n: i for i, n in enumerate(JOINTS)}
SWAP = [J[n.replace("l_", "r_", 1) if n.startswith("l_") else n.replace("r_", "l_", 1) if n.startswith("r_") else n]
        for n in JOINTS]
LEGS = [J[s + p] for p in ("hip", "knee", "ankle", "heel", "toe") for s in ("l_", "r_")]
ARMS = [J[s + p] for p in ("shoulder", "elbow", "wrist") for s in ("l_", "r_")]

MIN_CONF = 0.3        # a joint the tracker is less sure of than this is a gap
WINDOW = 0.085        # s each side: how much of the clip one smoothed moment is worked out from (at least 3 frames)
JUMP = 0.12           # of the body's size: a joint this far off its own path for a moment is a tracker's slip


class FootageError(Exception):
    """Something the person has to put right; the message says what."""


def view_azimuth(name):
    """Where a clip's name says the camera stood: degrees round from straight ahead of the skater toward its left, or
    None. A side or three-quarter view without left / right may be either side: both are returned."""
    n = name.lower().replace("-", "").replace("_", "").replace(" ", "")
    quarter = any(k in n for k in ("34", "quarter", "diag"))
    left, right = "left" in n, "right" in n
    if "front" in n or "back" in n or "behind" in n or "rear" in n:
        base = 0.0 if "front" in n else 180.0
        if not quarter and not left and not right:
            return [base]
        a = 45.0 if base == 0.0 else 135.0
        return [a] if left else [-a] if right else [a, -a]
    if "side" in n or left or right:
        return [90.0] if left and not right else [-90.0] if right and not left else [90.0, -90.0]
    return None


class Clip:
    """One camera's clip. xy (frames, joints, 2) in pixels, NaN where not seen; t in seconds of real time."""

    def __init__(self, name, t, xy, conf, size, slow=1.0, moving=None, fps=30.0):
        self.name, self.t, self.xy, self.conf, self.size = name, np.asarray(t, float), xy, conf, size
        self.slow, self.moving, self.fps = slow, moving, fps
        self.hint = view_azimuth(name)
        self.notes, self.sync = [], None
        self.seen = {}

    @property
    def length(self):
        return self.t[-1] - self.t[0]


def _people(frame):
    p = frame.get("people")
    if p is None:
        p = [frame["joints"]] if frame.get("joints") else []
    return [q.get("joints", q) for q in p]


def _array(person):
    a = np.full((len(JOINTS), 3), np.nan)
    for k, v in person.items():
        if k in J and v is not None and v[0] is not None:
            a[J[k]] = (v[0], v[1], v[2] if len(v) > 2 else 1.0)
    return a


def _bounds(a):
    ok = np.isfinite(a[:, 0])
    if ok.sum() < 4:
        return None
    return np.r_[np.min(a[ok, :2], 0), np.max(a[ok, :2], 0)]


def pick_person(frames, size, box=None):
    """The skater among everybody seen: the one in `box` (x, y, w, h; shares of the picture, or pixels) where the clip
    starts, else the one who is largest and most central over the whole clip; then followed frame to frame. Returns
    (frames, joints, 3)."""
    W, H = size
    arrs = [[_array(p) for p in f] for f in frames]
    tracks = []                       # each: [(frame, array)], last bounds, last frame
    for i, ps in enumerate(arrs):
        items = [(a, _bounds(a)) for a in ps]
        items = [(a, b) for a, b in items if b is not None]
        used = set()
        for tr in sorted(tracks, key=lambda q: -len(q["at"])):
            if i - tr["last"] > 15:
                continue
            best, bd = None, 1e9
            for k, (a, b) in enumerate(items):
                if k in used:
                    continue
                d = np.linalg.norm((b[:2] + b[2:] - tr["b"][:2] - tr["b"][2:]) / 2) / max(np.ptp(tr["b"][1::2]), 1.0)
                grow = abs(np.log(max(b[3] - b[1], 1.0) / max(tr["b"][3] - tr["b"][1], 1.0)))
                if d + 0.5 * grow < bd:
                    best, bd = k, d + 0.5 * grow
            if best is not None and bd < 0.6 + 0.05 * (i - tr["last"]):
                used.add(best)
                tr["at"].append((i, items[best][0]))
                tr["b"], tr["last"] = items[best][1], i
        for k, (a, b) in enumerate(items):
            if k not in used:
                tracks.append({"at": [(i, a)], "b": b, "last": i, "first": b})
    if not tracks:
        raise FootageError("nobody was found in this clip")
    if box is not None:
        bx = np.array(box, float)
        if bx.max() <= 1.0:
            bx = bx * (W, H, W, H)
        c = bx[:2] + bx[2:] / 2

        def score(tr):
            b = tr["first"]
            return -np.linalg.norm((b[:2] + b[2:]) / 2 - c) - tr["at"][0][0] * 5.0
    else:
        def score(tr):
            s = 0.0
            for _, a in tr["at"]:
                b = _bounds(a)
                off = abs((b[0] + b[2]) / 2 / W - 0.5)
                s += (b[3] - b[1]) / H * (1.0 - off)
            return s
    best = max(tracks, key=score)
    out = np.full((len(frames), len(JOINTS), 3), np.nan)
    for i, a in best["at"]:
        out[i] = a
    others = sum(1 for tr in tracks if tr is not best and len(tr["at"]) > 0.2 * len(frames))
    return out, others


def load(path_or_doc, name=None, slow=None, box=None, start=None, end=None, moving=None):
    doc = path_or_doc
    if isinstance(doc, str):
        name = name or os.path.basename(doc).split(".")[0]
        with open(path_or_doc, encoding="utf-8") as f:
            doc = json.load(f)
    fps, size = float(doc.get("fps", 30.0)), doc.get("size")
    frames = doc.get("frames") or []
    if size is None or len(frames) < 5:
        raise FootageError("%s: needs \"size\" and at least 5 \"frames\"" % name)
    slow_known = slow is not None or "slow" in doc
    slow = float(slow or doc.get("slow") or 1.0)
    t = np.array([f.get("t", i / fps) if isinstance(f, dict) else i / fps for i, f in enumerate(frames)], float)
    keep = (t >= (start or -1e9)) & (t <= (end or 1e9))
    if keep.sum() < 5:
        raise FootageError("%s: fewer than 5 frames between start and end" % name)
    frames, t = [f for f, k in zip(frames, keep) if k], t[keep]
    raw, others = pick_person([_people(f) for f in frames], size, box)
    c = Clip(name, t / slow, raw[..., :2].copy(), np.nan_to_num(raw[..., 2]), size, slow,
             doc.get("moving") if moving is None else moving, fps * slow)
    c.slow_known = slow_known
    c.exact = doc.get("source") == "made up"          # the self-test's: joints that mean the same as our bones
    if others:
        c.notes.append("%d other %s in the picture; measured the %s" % (
            others, "person" if others == 1 else "people", "one in the box" if box else "largest, most central one"))
    clean(c)
    return c


# ---------------------------------------------------------------- cleaning
def body_size(xy):
    """The body's size in the picture per frame: how far its joints lie from their middle (NaN where too few)."""
    core = [J[n] for n in ("l_shoulder", "r_shoulder", "l_hip", "r_hip", "l_knee", "r_knee", "l_ankle", "r_ankle")]
    p = xy[:, core]
    ok = np.isfinite(p[..., 0]).sum(1) >= 6
    out = np.full(len(xy), np.nan)
    with np.errstate(all="ignore"):
        q = p[ok] - np.nanmean(p[ok], 1, keepdims=True)
        out[ok] = np.sqrt(np.nanmean((q ** 2).sum(-1), 1))
    return out


def smooth_size(t, xy):
    """body_size as a slow curve: the camera's distance, not the stride."""
    s = body_size(xy)
    ok = np.isfinite(s)
    if ok.sum() < 5:
        raise FootageError("the skater is hardly ever seen whole in this clip")
    deg = 1 if np.ptp(t[ok]) < 1.5 else 2
    m = t[ok].mean()
    return np.exp(np.polyval(np.polyfit(t[ok] - m, np.log(s[ok]), deg), np.clip(t, t[ok][0], t[ok][-1]) - m))


def _unswap(xy, group, size):
    """A tracker sometimes calls the left leg the right one for a few frames. Of the two readings of every frame, the
    path that jumps least wins; staying with the tracker's own is favoured."""
    n = len(xy)
    a = xy[:, group]
    b = xy[:, [SWAP[g] for g in group]]
    opts = [a, b]
    cost = np.zeros((n, 2))
    back = np.zeros((n, 2), int)
    lasts = [np.where(np.isfinite(opts[s][0]), opts[s][0], np.nan) for s in (0, 1)]
    stay = 0.10
    for i in range(1, n):
        new, nl = [], []
        for s in (0, 1):
            c = []
            for p in (0, 1):
                d = np.linalg.norm(opts[s][i] - lasts[p], axis=-1) / size[i]
                d = d[np.isfinite(d)]
                c.append(cost[i - 1, p] + (np.minimum(d, 1.0).sum() if len(d) else 0.0) + stay * s)
            k = int(c[1] < c[0])
            back[i, s] = k
            new.append(c[k])
            nl.append(np.where(np.isfinite(opts[s][i]), opts[s][i], lasts[k]))
        cost[i], lasts = new, nl
    s = int(cost[-1, 1] < cost[-1, 0])
    states = np.zeros(n, int)
    for i in range(n - 1, -1, -1):
        states[i] = s
        s = back[i, s]
    if states.mean() > 0.5:           # mostly "swapped" means the tracker's own reading was the odd one out
        return 0, None
    return int(states.sum()), states.astype(bool)


def _too_long(c):
    """Drops a foot (or a hand) farther from its knee (elbow) than a shin (forearm) is long: a tracker likes to take the
    stick's blade for a foot. The body's scale in the picture is what most of its long bones agree on at their longest.
    Returns the share of the frames in which a leg was read so."""
    def far(a, b):
        return np.linalg.norm(c.xy[:, J[a]] - c.xy[:, J[b]], axis=-1)
    trunk = np.linalg.norm((c.xy[:, J["l_shoulder"]] + c.xy[:, J["r_shoulder"]] - c.xy[:, J["l_hip"]]
                            - c.xy[:, J["r_hip"]]) / 2, axis=-1)
    each = [trunk / 0.57] + [far(s + a, s + b) / n for s in ("l_", "r_") for a, b, n in (
        ("hip", "knee", 0.50), ("knee", "ankle", 0.50), ("shoulder", "elbow", 0.36))]
    tops = [np.nanpercentile(e, 90) for e in each if np.isfinite(e).sum() >= 5]
    if len(tops) < 3:
        return 0.0
    scale = float(np.median(tops))
    bad = np.zeros(len(c.t), bool)
    for s in ("l_", "r_"):
        for a, b, n, more in (("knee", "ankle", 0.50, ("ankle", "heel", "toe")), ("elbow", "wrist", 0.32, ("wrist",)),
                              ("ankle", "toe", 0.24, ("toe",)), ("ankle", "heel", 0.16, ("heel",))):
            with np.errstate(invalid="ignore"):
                off = far(s + a, s + b) > (1.30 if n > 0.3 else 2.0) * n * scale
            for m in more:
                c.xy[off, J[s + m]] = np.nan
            if a == "knee":
                bad |= off
    return float(bad.mean())


def clean(c):
    c.xy[c.conf < MIN_CONF] = np.nan
    # a frozen "not seen" at 0, 0, or far outside the picture
    W, H = c.size
    out = (np.abs(c.xy[..., 0] - W / 2) > W) | (np.abs(c.xy[..., 1] - H / 2) > H) | (np.abs(c.xy).sum(-1) == 0)
    c.xy[out] = np.nan
    c.long = _too_long(c)
    if c.long > 0.03:
        c.notes.append("in %.0f%% of the frames a foot was read farther from its knee than a shin is long (the stick taken "
                       "for a foot?); dropped" % (100 * c.long))
    size = smooth_size(c.t, c.xy)
    for group, what in ((LEGS, "legs"), (ARMS, "arms")):
        n, st = _unswap(c.xy, group, size)
        if n:
            idx = np.where(st)[0]
            c.xy[np.ix_(idx, group)] = c.xy[np.ix_(idx, [SWAP[g] for g in group])]
            c.conf[np.ix_(idx, group)] = c.conf[np.ix_(idx, [SWAP[g] for g in group])]
            c.notes.append("the tracker mixed up left and right %s in %d frames; put back" % (what, n))
    # slips: a joint off the middle of its own neighbours in time, for a moment
    slips = 0
    hip = (c.xy[:, J["l_hip"]] + c.xy[:, J["r_hip"]]) / 2
    ok = np.isfinite(hip[:, 0])
    if ok.sum() < 5:
        raise FootageError("%s: the skater's hips are hardly ever seen" % c.name)
    hip = np.stack([np.interp(c.t, c.t[ok], hip[ok, k]) for k in (0, 1)], -1)
    rel = c.xy - hip[:, None]
    half = max(2, int(round(0.10 / max(np.median(np.diff(c.t)), 1e-4))))
    for j in range(len(JOINTS)):
        for i in range(len(c.t)):
            if not np.isfinite(rel[i, j, 0]):
                continue
            a, b = max(0, i - half), i + half + 1
            w, tt = rel[a:b, j], c.t[a:b] - c.t[i]
            ok = np.isfinite(w[:, 0]) & (tt != 0)
            if ok.sum() < 4:
                continue
            # the median slope through the neighbours, so a fast skate is not taken for a slip
            k = ok.nonzero()[0]
            sl = np.median((w[k[len(k) // 2:]] - w[k[:len(k) - len(k) // 2]])
                           / (tt[k[len(k) // 2:]] - tt[k[:len(k) - len(k) // 2]])[:, None], 0)
            mid = np.median(w[ok] - tt[ok, None] * sl, 0)
            if np.linalg.norm(rel[i, j] - mid) > JUMP * size[i] * 2.0:
                c.xy[i, j] = np.nan
                slips += 1
    if slips:
        c.notes.append("dropped %d joint readings that jumped off their path" % slips)
    c.size_t = size
    c.seen = {n: float(np.isfinite(c.xy[:, j, 0]).mean()) for n, j in J.items()}
    # what a clip was read badly by: feet on the stick, legs hardly seen, or nobody found for a while
    legs = [c.seen[n] for n in ("l_knee", "r_knee", "l_ankle", "r_ankle")]
    c.poor = c.long > 0.15 or min(legs) < 0.35 or float(np.mean(legs)) < 0.55
    if c.poor:
        c.notes.append("read badly: what comes from it is only roughly told. Look for another clip (legs in plain sight, "
                       "the stick clear of the feet)")
    for n in ("l_knee", "r_knee", "l_ankle", "r_ankle"):
        if c.seen[n] < 0.6:
            c.notes.append("the %s is seen only %d%% of the time" % (n.replace("l_", "left ").replace("r_", "right "),
                                                                  round(100 * c.seen[n])))


def sample(c, times, window=None):
    """The joints at any moments: a curve (value, slope, bend) fitted through the frames within `window` seconds of
    each, so it smooths, fills a gap shorter than the window and works between frames. A longer gap stays a gap (NaN).
    Returns (positions, velocities), (times, joints, 2)."""
    times = np.asarray(times, float)
    window = window or max(WINDOW, 3.05 * float(np.median(np.diff(c.t))))
    d = c.t[None, :] - times[:, None]
    w = np.clip(1.0 - (np.abs(d) / window) ** 3, 0.0, None) ** 3
    ok = np.isfinite(c.xy[..., 0])
    xy = np.where(ok[..., None], c.xy, 0.0)
    cw = ok * np.clip(c.conf, 0.05, 1.0)
    pw = np.stack([w * (d / window) ** k for k in range(5)], 0)           # (5, T, F)
    m = np.einsum("ktf,fj->tjk", pw, cw)
    b = np.einsum("ktf,fj,fjd->tjkd", pw[:3], cw, xy)
    A = np.stack([np.stack([m[..., i + k] for k in range(3)], -1) for i in range(3)], -2)
    n = np.einsum("tf,fj->tj", (w > 0.02).astype(float), ok.astype(float))
    before = np.einsum("tf,fj->tj", ((w > 0.02) & (d <= 1e-9)).astype(float), ok.astype(float))
    after = np.einsum("tf,fj->tj", ((w > 0.02) & (d >= -1e-9)).astype(float), ok.astype(float))
    good = (n >= 4) & (before >= 1) & (after >= 1)
    A = A + np.eye(3) * 1e-6 + np.diag([0.0, 0.0, 1.0]) * 0.02 * m[..., :1, None]
    s = np.linalg.solve(A, b)
    pos, vel = s[..., 0, :], s[..., 1, :] / window
    pos = np.where(good[..., None], pos, np.nan)
    vel = np.where(good[..., None], vel, 0.0)
    return pos, vel


# ---------------------------------------------------------------- the cycle, and lining clips up
def shape(c, times):
    """The body against its own hips at `times`, in body sizes (y up), so the camera's place and zoom drop out."""
    pos, _ = sample(c, times)
    size = np.interp(times, c.t, c.size_t)
    hip = (pos[:, J["l_hip"]] + pos[:, J["r_hip"]]) / 2
    q = (pos - hip[:, None]) / size[:, None, None]
    q[..., 1] *= -1
    return q


def period(sig, dt, lo=0.35, hi=2.6):
    """The time after which a (time, channels) signal repeats, and how well it does (1: exactly, 0: not at all)."""
    s = sig - np.nanmean(sig, 0)
    n = len(s)
    var = np.nansum(np.nanmean(s ** 2, 0))
    lags = np.arange(int(lo / dt), min(int(hi / dt), n - max(int(0.25 / dt), 4)))
    if len(lags) < 3 or var < 1e-9:
        return None, 0.0
    d = np.array([np.nansum(np.nanmean((s[k:] - s[:-k]) ** 2, 0)) for k in lags]) / (2 * var)
    dips = [i for i in range(1, len(d) - 1) if d[i] <= d[i - 1] and d[i] <= d[i + 1]]
    if not dips:
        return None, 0.0
    best = min(d[i] for i in dips)
    i = next(i for i in dips if d[i] <= best * 1.3 + 0.12)       # the first good one: two cycles repeat as well as one
    den = d[i - 1] - 2 * d[i] + d[i + 1]
    off = 0.5 * (d[i - 1] - d[i + 1]) / den if den > 1e-12 else 0.0
    return (lags[i] + off) * dt, float(np.clip(1.0 - d[i], 0.0, 1.0))


UPS = [J[n] for n in ("l_knee", "r_knee", "l_ankle", "r_ankle", "l_heel", "r_heel", "l_toe", "r_toe", "l_shoulder",
                      "r_shoulder", "l_wrist", "r_wrist")]


def ups(c, times):
    """What every level camera sees alike, wherever it stands: how high each joint is against the hips."""
    return shape(c, times)[:, UPS, 1]


def clip_period(c):
    dt = 1.0 / 60.0
    ts = np.arange(c.t[0], c.t[-1], dt)
    ok = np.where(np.isfinite(c.xy[:, [J["l_ankle"], J["r_ankle"]], 0]).any(1))[0]
    if len(ok) < 10:
        return None, 0.0
    ts = ts[(ts >= c.t[ok[0]]) & (ts <= c.t[ok[-1]])]
    return period(shape(c, ts)[:, UPS[:8], 1], dt, hi=min(10.0, (ts[-1] - ts[0]) * 0.8))


def _corr(a, b):
    ok = np.isfinite(a) & np.isfinite(b)
    num, da, db = 0.0, 0.0, 0.0
    for k in range(a.shape[1]):
        o = ok[:, k]
        if o.sum() < 6:
            continue
        x, y = a[o, k] - a[o, k].mean(), b[o, k] - b[o, k].mean()
        num, da, db = num + x @ y, da + x @ x, db + y @ y
    return num / np.sqrt(da * db) if da > 0 and db > 0 else -1.0


def line_up(ref, c, least=0.5, several=False):
    """How many seconds to add to `ref`'s clock to get `c`'s, from how high the joints ride in each, and how alike the
    two are there (1: the same). several: up to 4 likely answers, a whole cycle apart, the likeliest first."""
    dt = 1.0 / 60.0
    ta, tb = np.arange(ref.t[0], ref.t[-1], dt), np.arange(c.t[0], c.t[-1], dt)
    a, b = ups(ref, ta), ups(c, tb)
    need = max(int(least / dt), int(0.45 * min(len(a), len(b))))
    score = {}
    for k in range(-(len(a) - need), len(b) - need + 1):          # a[i] goes with b[i + k]
        i0, i1 = max(0, -k), min(len(a), len(b) - k)
        if i1 - i0 >= need:
            score[k] = _corr(a[i0:i1], b[i0 + k:i1 + k]) + 0.02 * (i1 - i0) / min(len(a), len(b))
    if not score:
        return ([0.0], 0.0) if several else (0.0, 0.0)
    peaks = [k for k in score if score[k] >= score.get(k - 1, -9) and score[k] >= score.get(k + 1, -9)]
    peaks.sort(key=lambda k: -score[k])
    top = score[peaks[0]]

    def seconds(k):
        off = 0.0
        if k - 1 in score and k + 1 in score:
            l, m, r = score[k - 1], score[k], score[k + 1]
            off = 0.5 * (l - r) / (l - 2 * m + r) if l - 2 * m + r < 0 else 0.0
        return float((k + off) * dt + tb[0] - ta[0])
    if several:
        return [seconds(k) for k in peaks if score[k] > top - 0.30][:4], float(top)
    return seconds(peaks[0]), float(top)


def guess_azimuth(c, times=None):
    """Where the camera stands round the skater, from the body: which shoulder is on which side of the picture, and
    which way the skates and the face point. Good to about 20 degrees."""
    ts = np.linspace(c.t[0], c.t[-1], 60) if times is None else times
    q = shape(c, ts)
    with np.errstate(all="ignore"):
        across = np.nanmean([np.nanmean(q[:, J["l_shoulder"], 0] - q[:, J["r_shoulder"], 0]),
                             np.nanmean(q[:, J["l_hip"], 0] - q[:, J["r_hip"], 0])])
        feet = np.nanmean([np.nanmean(q[:, J[s + "toe"], 0] - q[:, J[s + "heel"], 0]) for s in ("l_", "r_")])
        head = np.nanmean(q[:, J["nose"], 0] - (q[:, J["l_shoulder"], 0] + q[:, J["r_shoulder"], 0]) / 2)
    ahead = np.nan_to_num(feet) / 0.45 + np.nan_to_num(head) / 0.45
    return float(np.degrees(np.arctan2(-ahead / 2, np.nan_to_num(across) / 0.6)))


def turn(a, b):
    """a - b in degrees, the short way round."""
    return (a - b + 180.0) % 360.0 - 180.0


def start_azimuth(c, times=None):
    """(degrees, how sure): the clip's name when it says, with the body picking the side; else the body."""
    g = guess_azimuth(c, times)
    if not c.hint:
        c.notes.append("the name does not say where the camera stood; from the body, about %d degrees round from the "
                       "front" % round(g))
        return g, 25.0
    a = min(c.hint, key=lambda h: abs(turn(h, g)))
    if abs(turn(a, g)) > 65:
        c.notes.append("the name says %s, but the body reads as %d degrees round from the front: check the name" % (
            c.name, round(g)))
    return a, 12.0
