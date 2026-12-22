"""The tool proved on ourselves: our own clips, whose joints are known exactly, skated past made-up cameras."""
import json
import os
import time
import warnings
from concurrent.futures import ProcessPoolExecutor

import numpy as np

from . import measures as M
from . import report, tracks
from .analyse import analyse
from .tracks import JOINTS, J

HERE = os.path.dirname(os.path.abspath(__file__))
OWN = os.path.join(HERE, "own_clips.json")


def own_clip(doc, move):
    """Our clip as (moments, joints, 3) in leg lengths, its seconds, and whether it repeats."""
    m = doc["moves"][move]
    X = np.stack([np.array(m["joints"][n], float) for n in JOINTS], 1) / doc["leg"]
    return X, m["seconds"], m["cyclic"]


def at(X, u, cyclic):
    """The clip at shares u of its length: smooth between its moments; a one-off is held before and after."""
    n = len(X)
    x = u * n
    if cyclic:
        i = np.floor(x).astype(int)
        f = (x - i)[:, None, None]
        p = [X[(i + k) % n] for k in (-1, 0, 1, 2)]
    else:
        x = np.clip(x, 0, n - 1)
        i = np.minimum(np.floor(x).astype(int), n - 2)
        f = (x - i)[:, None, None]
        p = [X[np.clip(i + k, 0, n - 1)] for k in (-1, 0, 1, 2)]
    return p[1] + 0.5 * f * (p[2] - p[0] + f * (2 * p[0] - 5 * p[1] + 4 * p[2] - p[3] + f * (3 * (p[1] - p[2]) + p[3] - p[0])))


def camera(place, look, lens=0.8, roll=0.0):
    """A camera at `place` (legs) looking at `look`: (place, rows right / up / away, lens)."""
    d = np.array(look, float) - place
    d /= np.linalg.norm(d)
    r = np.cross(d, (0, 1, 0))
    r /= np.linalg.norm(r)
    u = np.cross(r, d)
    a = np.radians(roll)
    r, u = np.cos(a) * r + np.sin(a) * u, -np.sin(a) * r + np.cos(a) * u
    return np.array(place, float), np.stack([r, u, d]), lens


def film(rng, X_of_t, name, place, look, t0, secs, fps, lens=0.8, roll=0.0, follow=False, noise=1.0, size=(1920, 1080),
         bystander=False, slow=1.0, swaps=True):
    """What a tracker would hand back from this camera. X_of_t(times) -> joints on the ice. Per reading: a random slip of
    0.9% of the leg-and-body's height in the picture, a slow wander as big (a tracker's own habit), 5% missing, a
    second's far skate hidden, 0.7% far off, left and right mixed up for a moment."""
    n = int(secs * fps)
    t = t0 + np.arange(n) / fps
    X = X_of_t(t)
    mid = X[:, [J["l_hip"], J["r_hip"]]].mean(1)
    W, H = size
    px = np.empty((n, len(JOINTS), 2))
    depth = np.empty((n, len(JOINTS)))
    shake = np.cumsum(rng.normal(0, 0.02, (n, 3)), 0) * 0.3 if follow else np.zeros((n, 3))
    for i in range(n):
        aim = mid[i] + shake[i] if follow else look
        c, R, f = camera(np.array(place, float), aim, lens, roll)
        q = (X[i] - c) @ R.T
        px[i] = np.stack([W / 2 + f * W * q[:, 0] / q[:, 2], H / 2 - f * W * q[:, 1] / q[:, 2]], -1)
        depth[i] = q[:, 2]
    tall = np.median(np.ptp(px[..., 1], axis=1))
    s = 0.009 * tall * noise
    px += rng.normal(0, s, px.shape)
    wander = rng.normal(0, 1, (n + 40,) + px.shape[1:])
    k = np.hanning(max(int(0.35 * fps), 3))
    wander = np.apply_along_axis(lambda v: np.convolve(v, k / np.sqrt((k ** 2).sum()), "same"), 0, wander)[20:20 + n]
    px += wander * s
    conf = np.clip(rng.normal(0.9, 0.05, depth.shape), 0.5, 1.0)
    far = rng.random(px.shape[:2]) < 0.007 * noise
    px[far] += rng.normal(0, 0.25 * tall, (far.sum(), 2))
    gone = rng.random(px.shape[:2]) < 0.05 * noise
    k = rng.integers(0, max(n - int(0.12 * fps), 1))
    side = "r_" if depth[:, J["r_knee"]].mean() > depth[:, J["l_knee"]].mean() else "l_"
    gone[k:k + int(0.12 * fps), [J[side + "ankle"], J[side + "heel"], J[side + "toe"]]] = True
    if swaps:
        k = rng.integers(0, max(n - 4, 1))
        px[k:k + 3] = px[k:k + 3][:, tracks.SWAP]
    off = (px[..., 0] < 0) | (px[..., 0] > W) | (px[..., 1] < 0) | (px[..., 1] > H)
    conf[gone | off] = 0.05
    frames = []
    for i in range(n):
        ps = [{nme: [float(px[i, j, 0]), float(px[i, j, 1]), float(conf[i, j])] for nme, j in J.items()}]
        if bystander:
            q = (np.nan_to_num(px[0]) - px[0].mean(0)) * 0.5 + (W * 0.12, H * 0.45)
            ps.insert(int(rng.integers(0, 2)), {nme: [float(q[j, 0]), float(q[j, 1]), 0.9] for nme, j in J.items()})
        frames.append({"t": i / fps * slow, "people": ps})
    return {"source": "made up", "size": list(size), "fps": fps / slow, "frames": frames}, name


def skated(X, secs, cyclic, speed, sway_free=True, start=0.0, turn=0.0):
    """The clip as a skater crossing the ice: straight ahead at `speed` legs a second (or round a bend, turn in degrees
    a second), the move beginning at `start`."""
    def f(t):
        p = at(X, (np.asarray(t) - start) / secs, cyclic)
        a = np.radians(turn) * np.asarray(t)
        if turn:
            w = np.radians(turn)
            path = np.stack([speed / w * (1 - np.cos(a)), 0 * a, speed / w * np.sin(a)], -1)
        else:
            path = np.stack([0 * a, 0 * a, speed * np.asarray(t)], -1)
        c, s = np.cos(a)[:, None], np.sin(a)[:, None]
        q = np.stack([p[..., 0] * c + p[..., 2] * s, p[..., 1], -p[..., 0] * s + p[..., 2] * c], -1)
        return q + path[:, None]
    return f


# ---------------------------------------------------------------- the scenes
SIDE, BACK, FRONT34 = (11.0, 1.2, 6.0), (-1.0, 2.0, -9.0), (-7.0, 1.5, 15.0)
MID = (0.0, 1.0, 6.0)


def _clip(rng, X_of_t, name, place, t0, secs, fps, **kw):
    look = kw.pop("look", MID)
    load = {k: kw.pop(k) for k in ("slow_flag", "box") if k in kw}
    doc, name = film(rng, X_of_t, name, place, look, t0, secs, fps, **kw)
    return tracks.load(doc, name, slow=load.get("slow_flag"), box=load.get("box"))


def scenes(doc, seed=1):
    """name -> (kind of footage, our move, a function giving its clips, options for analyse)."""
    st, sec, _ = own_clip(doc, "stride")
    cr, csec, _ = own_clip(doc, "crossover")
    hs, hsec, _ = own_clip(doc, "hockey_stop")

    def rng(k):
        return np.random.default_rng([seed, k])

    def a_two(k=1, **kw):
        r, f = rng(k), skated(st, sec, True, 6.0)
        return [_clip(r, f, "side", SIDE, -0.2, 2.4, 30, **kw), _clip(r, f, "back", BACK, 0.05, 2.3, 60, **kw)]

    def a_three():
        r, f = rng(2), skated(st, sec, True, 6.0)
        return [_clip(r, f, "side", SIDE, -0.2, 2.4, 30, bystander=True), _clip(r, f, "back", BACK, 0.05, 2.3, 60),
                _clip(r, f, "front34", FRONT34, -0.1, 2.4, 25, roll=1.5)]

    def a_pan():
        r, f = rng(3), skated(st, sec, True, 6.0)
        return [_clip(r, f, "side", (14.0, 1.2, 8.0), -0.1, 2.6, 30, follow=True, lens=1.4),
                _clip(r, f, "back34", (-6.0, 1.6, -8.0), 0.1, 2.3, 30, follow=True, lens=1.3)]

    def a_bend():
        r, f = rng(4), skated(cr, csec, True, 6.0, turn=40.0)
        look = (1.5, 1.0, 5.0)
        return [_clip(r, f, "left side", (12.0, 1.2, 4.0), 0.0, 2.2, 30, look=look),
                _clip(r, f, "back", (-1.5, 1.8, -9.0), 0.1, 2.2, 50, look=look),
                _clip(r, f, "front", (3.0, 1.8, 19.0), -0.1, 2.2, 30, look=look, lens=1.2)]

    def a_stop():
        r, f = rng(5), skated(hs, hsec, False, 1.0, start=0.3)
        look = (0.0, 1.0, 0.5)
        return [_clip(r, f, "side", (8.0, 1.2, 0.5), 0.05, 1.1, 60, look=look),
                _clip(r, f, "front34", (-5.0, 1.4, 7.0), 0.1, 1.0, 60, look=look),
                _clip(r, f, "front", (0.5, 1.4, 9.0), 0.0, 1.1, 30, look=look)]

    def b_takes():                    # three takes at three stride rates, one in slow motion, sizes and lenses of their own
        r = rng(6)
        return [_clip(r, skated(st, 0.92, True, 5.0, start=0.3), "side", (15.0, 1.3, 6.0), 0.0, 3.0, 30, follow=True,
                      lens=1.5),
                _clip(r, skated(st, 0.74, True, 6.5, start=0.1), "back", (0.5, 1.8, -8.0), 0.0, 2.4, 60),
                _clip(r, skated(st, 0.85, True, 6.0), "front34", FRONT34, 0.0, 2.6, 120, slow=4.0, slow_flag=4)]

    def b_two():
        r = rng(7)
        return [_clip(r, skated(st, 0.92, True, 5.0, start=0.3), "side", (12.0, 1.3, 6.0), 0.0, 2.6, 30),
                _clip(r, skated(st, 0.74, True, 6.5, start=0.1), "back", (0.5, 1.8, -8.0), 0.0, 2.4, 60)]

    def b_long():                     # broadcast: far off, zoomed right in, looking down, following
        r = rng(11)
        return [_clip(r, skated(st, 0.92, True, 5.0, start=0.3), "side", (55.0, 14.0, 6.0), 0.0, 2.8, 60, follow=True,
                      lens=7.0),
                _clip(r, skated(st, 0.74, True, 6.5, start=0.1), "front", (3.0, 12.0, 70.0), 0.0, 2.4, 60, follow=True,
                      lens=8.0)]

    def b_stop():
        r = rng(8)
        look = (0.0, 1.0, 0.5)
        return [_clip(r, skated(hs, hsec, False, 1.0, start=0.25), "side", (8.0, 1.2, 0.5), 0.0, 1.0, 60, look=look),
                _clip(r, skated(hs, hsec, False, 1.0, start=0.35), "front", (0.5, 1.4, 9.0), 0.0, 1.1, 60, look=look)]

    def c_side():
        return a_two(9)[:1]

    def c_back():
        return a_two(10)[1:]

    return {
        "a: one take, side + back": ("a", "stride", a_two, {}),
        "a: one take, side + back + front34": ("a", "stride", a_three, {}),
        "a: one take, two cameras that pan": ("a", "stride", a_pan, {}),
        "a: one take, crossovers on a bend, 3 cameras": ("a", "crossover", a_bend, {}),
        "a: one take, a hockey stop, 3 cameras": ("a", "hockey_stop", a_stop, {}),
        "b: other takes, side + back": ("b", "stride", b_two, {}),
        "b: other takes, side + back + front34 in slow motion": ("b", "stride", b_takes, {}),
        "b: other takes, a hockey stop, side + front": ("b", "hockey_stop", b_stop, {"same": False}),
        "b: other takes, from the stands with long lenses": ("b", "stride", b_long, {}),
        "c: the side only": ("c", "stride", c_side, {}),
        "c: the back only": ("c", "stride", c_back, {}),
    }


def errors(m, true):
    """Each measure's error against the truth: {key: (typical, at its highest, at its lowest)}."""
    if m.cyclic:
        s, _ = M.best_shift(m, true, True)
        ref = M.later(true, s)
        pairs = {k: (m.curve[k], ref.curve[k]) for k in M.KEYS}
    else:                                       # line the moves up in time: the footage starts before the move does
        ref = M.in_time(m, true)[0]
        pairs = {k: (m.curve[k], ref[k]) for k in M.KEYS}
    out = {}
    for k, (a, b) in pairs.items():
        ok = np.isfinite(a)
        if ok.mean() > 0.3 and not (k == "sway" and not m.cyclic):
            d = a[ok] - b[ok]
            out[k] = (float(np.sqrt(np.mean(d ** 2))), float(a[ok].max() - b[ok].max()), float(a[ok].min() - b[ok].min()))
    return out


def _one(job):
    """One scene, start to end: its row of the table."""
    seed, name = job
    warnings.simplefilter("ignore")
    with open(OWN, encoding="utf-8") as f:
        doc = json.load(f)
    kind, move, make, opts = scenes(doc, seed)[name]
    X, secs, cyc = own_clip(doc, move)
    true = M.own(X, secs, cyc)
    body, log = analyse(make(), **opts)
    m = M.measured(body)
    e = errors(m, true)
    row = {"name": name, "want": kind, "kind": body.kind, "miss": body.solved.miss, "log": log, "world": body.world,
           "speed": m.path, "deg": [], "leg": [], "rough_deg": [], "rough_leg": [], "in": [], "time": [], "each": [],
           "no": sum(1 for k in M.KEYS if m.sure[k] == "no"), "seconds": m.seconds}
    for k, v in e.items():
        g = m.sure[k]
        row[("rough_" if g == "rough" else "") + M.unit(k)].append(v[0])
        row["in"].append(v[0] <= 2.0 * m.give[k])
        row["each"].append((k, g, v, m.give[k]))
    if move == "stride" and kind != "c":
        for s, d in true.timing.items():
            for w in ("push", "recovery"):
                if w in d and w in m.timing.get(s, {}):
                    row["time"].append(abs(m.timing[s][w] - d[w]))
    return row


def run(seeds=(1,), only=None, workers=4):
    with open(OWN, encoding="utf-8") as f:
        names = list(scenes(json.load(f)))
    jobs = [(s, n) for n in names if not only or only in n for s in seeds]
    if len(jobs) == 1:
        return [_one(jobs[0])]
    with ProcessPoolExecutor(min(workers, len(jobs))) as pool:
        return list(pool.map(_one, jobs))


def planted(seed=1):
    """A skater made to differ from our clip in known ways, filmed as different takes: the comparison has to name them, the
    suggestions go the right way and by the right amount, and a longer push may be told but never suggested."""
    with open(OWN, encoding="utf-8") as f:
        doc = json.load(f)
    X, secs, _ = own_clip(doc, "stride")
    ours, bad = M.own(X, secs, True), []
    for less, wide in ((12.0, 0.80), (-10.0, 1.15)):          # leans less and pushes less far out; leans more, pushes farther
        Y = X.copy()
        hips = X[:, [J["l_hip"], J["r_hip"]]].mean(1, keepdims=True)
        a = np.radians(-less)
        up = [i for n, i in J.items() if n == "nose" or n[2:] in ("shoulder", "elbow", "wrist")]
        q = (X - hips)[:, up]
        Y[:, up] = hips + np.stack([q[..., 0], q[..., 1] * np.cos(a) - q[..., 2] * np.sin(a),
                                    q[..., 1] * np.sin(a) + q[..., 2] * np.cos(a)], -1)
        for s_ in ("l_", "r_"):                                 # the leg swung out (or in) from the hip, its length kept
            h = X[:, J[s_ + "hip"]]
            v = X[:, J[s_ + "ankle"]] - h
            x2 = v[:, 0] * wide
            t = np.arctan2(x2, -np.sqrt(np.maximum(v[:, 0] ** 2 + v[:, 1] ** 2 - x2 ** 2, 1e-6))) - np.arctan2(v[:, 0], v[:, 1])
            for n in ("knee", "ankle", "heel", "toe"):
                p = X[:, J[s_ + n]] - h
                Y[:, J[s_ + n]] = h + np.stack([p[:, 0] * np.cos(t) + p[:, 1] * np.sin(t),
                                                -p[:, 0] * np.sin(t) + p[:, 1] * np.cos(t), p[:, 2]], -1)
        r = np.random.default_rng([seed, 50])
        body, _ = analyse([_clip(r, skated(Y, 0.90, True, 5.5), "side", SIDE, 0.0, 2.4, 30),
                           _clip(r, skated(Y, 0.76, True, 6.2), "back", BACK, 0.0, 2.3, 60)])
        m, true = M.measured(body), M.own(Y, secs, True)
        ref = M.beside(m, ours)[0]
        sug = {n: (now, v, why) for n, now, v, why in report.suggestions(m, ref, "stride")}
        lean = next(v for n, v in sug.items() if n.startswith("stride hips_rot, the lean"))
        out = next(v for n, v in sug.items() if n.startswith("push_foot x1"))
        d_out = float(np.mean([true.curve[s_ + "out"].max() - ours.curve[s_ + "out"].max() for s_ in ("l_", "r_")]))
        print("A skater leaning %+d degrees and pushing %+.0f%% of a leg: read as %s; %s" % (
            -less, 100 * d_out, "lean %s -> %s" % lean[:2], "reach %s -> %s" % out[:2] if out[1] else "reach told, not suggested"))
        if lean[0] is not None and (lean[1] is None or abs(lean[1] - (lean[0] - less)) > 4.0):
            bad.append("a planted lean came back wrong: %s" % (lean,))
        if out[0] is not None:
            if d_out < 0 and (out[1] is None or abs(out[1] - out[0] - d_out) > 0.04):
                bad.append("a planted shorter push came back wrong: %s" % (out,))
            if d_out > 0 and (out[1] is not None or "LONGER" not in out[2]):
                bad.append("a longer push was suggested, or not told: %s" % (out,))
    # our own clip from one angle: whatever that angle cannot show must not come back as something to change
    for move, name, pos in (("stride", "side", SIDE), ("hockey_stop", "front", (0.5, 1.4, 9.0))):
        X, secs, cyc = own_clip(doc, move)
        r = np.random.default_rng([seed, 51])
        Y = skated(X, 0.92, True, 5.5) if cyc else skated(X, secs, False, 1.0, start=0.3)
        body, _ = analyse([_clip(r, Y, name, pos, 0.0, 2.4 if cyc else 1.2, 60)], cyclic=cyc)
        m = M.measured(body)
        ref = M.beside(m, M.own(X, secs, cyc))[0]
        wrong = [(n, now, v) for n, now, v, why in report.suggestions(m, ref, move) if v is not None]
        sure = [d["words"] for d in report.differences(m, ref) if d["clear"] and d["trust"] != "rough" and not d["hands"]]
        print("Our own %s from the %s alone, against itself: %d changes suggested, %d differences claimed" % (
            move.replace("_", " "), name, len(wrong), len(sure)))
        if wrong:
            bad.append("changes suggested where there is no difference: %s" % (wrong,))
        if len(sure) > 1:
            bad.append("differences claimed where there are none: %s" % (sure,))
    return bad


LIMIT = {"a": (4.0, 0.04), "b": (6.0, 0.06), "c": (8.0, 0.08)}      # typical error allowed: degrees, leg lengths


def main(seeds=(1,), verbose=False, only=None):
    t = time.time()
    rows = run(seeds, only)
    fails = []
    print("Our own clips past made-up cameras: how far the measures are from the truth. Typical error over the cycle, all")
    print("measures averaged, then the worst single one. Readings slip twice 0.9% of the body's height, 5% are missing,")
    print("some are far off, left and right are mixed up now and then.")
    print("%-56s %-18s %-18s %-13s %s" % ("", "angles, degrees", "places, % of leg", "push, recovery", "not given"))
    for name in dict.fromkeys(r["name"] for r in rows):
        rs = [r for r in rows if r["name"] == name]

        def put(k):
            return np.array([v for r in rs for v in r[k]] or [np.nan])
        d, l, tm = put("deg"), 100 * put("leg"), put("time")
        print("%-56s %4.1f (worst %4.1f)   %4.1f (worst %4.1f)   %-13s %d" % (
            name, d.mean(), d.max(), l.mean(), l.max(), "%.0f%% of cycle" % (100 * tm.mean()) if np.isfinite(tm).all() else "-",
            max(r["no"] for r in rs)))
        rd, rl = put("rough_deg"), 100 * put("rough_leg")
        if np.isfinite(rd).any() or np.isfinite(rl).any():
            print("%-56s %4.1f                %4.1f                the ones marked rough" % ("", rd.mean(), rl.mean()))
        lim = LIMIT[rs[0]["want"]]
        if d.mean() > lim[0] or l.mean() > 100 * lim[1]:
            fails.append("%s: %.1f degrees, %.1f%% of a leg; allowed %.0f and %.0f" % (
                name, d.mean(), l.mean(), lim[0], 100 * lim[1]))
        for r in rs:
            if r["kind"] != r["want"]:
                fails.append("%s: taken for kind %s" % (name, r["kind"]))
            if verbose:
                for k, g, v, give in r["each"]:
                    q = 1.0 if M.unit(k) == "deg" else 100.0
                    print("    %-15s %-5s typical %5.1f  highest %+6.1f  lowest %+6.1f   (+-%.1f)" % (
                        k, g, q * v[0], q * v[1], q * v[2], q * give))
                print("    fits to %.3f, path over the ice %s, %s" % (r["miss"], r["world"], r["log"]))
    inside = np.array([v for r in rows for v in r["in"]])
    print("%.0f%% of the measures lie within twice their own plus-or-minus" % (100 * inside.mean()))
    if inside.mean() < 0.9:
        fails.append("the plus-or-minus is too hopeful")
    if not only:
        fails += planted(seeds[0])
    for f in fails:
        print("FAIL", f)
    print("%.0f s" % (time.time() - t))
    print("SELFTEST ok" if not fails else "SELFTEST failed (%d)" % len(fails))
    return not fails
