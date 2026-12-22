"""From a folder's clips to one body in 3D: which kind of footage this is, lining it up, solving it."""
import warnings

import numpy as np

from . import measures, solve, tracks
from .tracks import FootageError, J, JOINTS

PHASES = 40           # moments the average cycle is worked out at
FIXED = 0.10          # a joint is given only where the views that saw it differ this much (0: one line of sight; 1: square)
SAME_LIKE = 0.55      # how alike two clips' joints must ride for one take
SAME_MISS = 0.030     # leg lengths: how well one body must fit every camera of one take


class Body:
    """X (moments, joints, 3) in leg lengths, NaN where not seen well enough; clock: the moments' times (s) or, for
    `folded`, their shares of the cycle; cycle: its seconds (None for a one-off move); average: one take's cycles laid
    over one another (a folded Body), or None."""
    average = None


def _view(c, times, unit, name, az, sure, **kw):
    pos, vel = tracks.sample(c, times)
    W, H = c.size
    big = float(max(W, H))
    obs = np.stack([(pos[..., 0] - W / 2) / big, -(pos[..., 1] - H / 2) / big], -1)
    v = np.stack([vel[..., 0], -vel[..., 1]], -1) / big * unit
    return solve.View(c.name, name, obs, v, np.isfinite(obs[..., 0]).astype(float), az, sure, **kw)


def _level(X):
    """The ice is flat: the lower skate's heights over the whole path say which way is up better than the cameras, which
    are only held about level (to 2 degrees or so). Turned so that the path is level."""
    a = X[:, [J["l_ankle"], J["r_ankle"]]]
    p = np.take_along_axis(a, a[..., 1].argmin(1)[:, None, None], 1)[:, 0]
    q = p - p.mean(0)
    A = q[:, [0, 2]]
    H = A.T @ A * (0.2 / 0.04 ** 2) + np.eye(2) / 0.035 ** 2
    bx, bz = np.linalg.solve(H, A.T @ q[:, 1] * (0.2 / 0.04 ** 2))
    up = np.array([-bx, 1.0, -bz])
    up /= np.linalg.norm(up)
    v = np.cross(up, (0.0, 1.0, 0.0))
    K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    R = np.eye(3) + K + K @ K / (1.0 + up[1])
    return X @ R.T, R


def same_take(clips, offsets, sure, lens, log, quick=False):
    """Several cameras on one take. offsets: seconds to add to the shared clock to get each clip's own."""
    lo = sorted(c.t[0] - o for c, o in zip(clips, offsets))[1]          # where at least two cameras are running
    hi = sorted((c.t[-1] - o for c, o in zip(clips, offsets)), reverse=True)[1]
    if hi - lo < 0.4:
        raise FootageError("the clips share only %.1f s of the move" % max(hi - lo, 0.0))
    if hi - lo > 6.0:
        mid = (lo + hi) / 2
        lo, hi = mid - 3.0, mid + 3.0
        log.append("measured the middle 6 seconds")
    T = int(np.clip((hi - lo) * (25 if quick else 50), 24, 180))
    ts = np.linspace(lo, hi, T)
    azs = [tracks.start_azimuth(c, np.linspace(max(lo + o, c.t[0]), min(hi + o, c.t[-1]), 40))
           for c, o in zip(clips, offsets)]
    pan = int(np.clip(1 + round((hi - lo) / 0.7), 2, 7))
    offsets = np.array(offsets, float)

    def views():
        return [_view(c, ts + o, 1.0, c.name, a, max(s, 15.0), pan=1 if c.moving is False else pan)
                for c, o, (a, s) in zip(clips, offsets, azs)]

    for _ in range(3):
        s = solve.Solver(views(), sure, turning=True, lens=lens)
        r = s.run(12) if quick else s.solve(25)
        if quick:
            return r
        offsets = offsets + r.clock
        if np.abs(r.clock).max() < 0.008:
            break
    best, still = r, False
    if not any(c.moving for c in clips):
        vs = views()
        for v in vs:
            v.pan = 1
        s2, X, m = solve.stand_still(vs, r, sure, lens)
        r2 = s2.solve(40, X, m)
        if r2.miss < 1.35 * r.miss + 0.003:
            best, still = r2, True
            offsets = offsets + r2.clock
        else:
            log.append("at least one camera moved: only the body's own shape is measured, not its path over the ice")
    b = Body()
    b.X, b.on = best.X, best.views_on
    if still:
        b.X, turned = _level(b.X)
        a = [solve.angles(best.R[i, 0] @ turned.T) for i in range(len(clips))]
        best.az_knots = [np.array([q[0]]) for q in a]
        best.az, best.pitch, best.roll = ([float(q[k]) for q in a] for k in range(3))
        best.rays = best.rays @ turned.T
    b.X = np.where(((b.on >= 2) & (best.fixed > FIXED))[..., None], b.X, np.nan)
    b.clock, b.folded, b.cycle = ts - ts[0], False, None
    b.world, b.kind, b.solved, b.offsets, b.start = still, "a", best, offsets, ts[0]
    return b


def _best_take(clips, offs, sure, lens, log):
    """A stride looks the same one stride later, so the joints' heights alone can line two clips up a whole cycle off.
    Every likely line-up of a clip with the longest one is tried quickly, and the one where one body fits both pictures
    best is kept (of skating that never changes, a whole cycle off is as good, and does no harm)."""
    ref = next(i for i, o in enumerate(offs) if o == [0.0]) if [0.0] in offs else 0
    pick = []
    for i, o in enumerate(offs):
        if len(o) == 1 or i == ref:
            pick.append(o[0])
            continue
        best = None
        for one in o:
            try:
                r = same_take([clips[ref], clips[i]], [offs[ref][0], one], sure, lens, [], quick=True)
            except FootageError:
                continue
            both = min(clips[ref].t[-1], clips[i].t[-1] - one) - max(clips[ref].t[0], clips[i].t[0] - one)
            bad = r.miss * (1.6 - 0.6 * both / min(clips[ref].length, clips[i].length))       # the more they share, the better
            if best is None or bad < best[0]:
                best = (bad, one)
        pick.append(best[1] if best else o[0])
    return same_take(clips, pick, sure, lens, log)


def _average(b, clips, lens):
    """One take of a move that repeats: its cycles laid over one another in the solving too, which steadies the average
    cycle. The cameras and clocks are the ones already found."""
    r = b.solved
    P, ph = b.cycle, np.arange(PHASES) / PHASES
    face = np.degrees(measures.heading(b.X, b.clock, P, False))
    line = np.polyfit(b.clock, face, 1)                       # (a skater on a bend turns against the cameras)
    views = []
    for i, c in enumerate(clips):
        for k in range(int(b.clock[-1] / P) + 1):
            t = (k + ph) * P
            v = _view(c, b.start + t + b.offsets[i], P, "%s, cycle %d" % (c.name, k + 1), 0.0, 3.0, pan=2)
            on = t <= b.clock[-1] + 0.02
            v.weight = v.weight * on[:, None]
            v.az0 = r.az_at(i, t[[0, -1]] / b.clock[-1]) - np.polyval(line, t[[0, -1]])
            v.pitch0, v.roll0, v.level_sure = r.pitch[i], r.roll[i], (1.0, 1.0)
            v.share = v.weight[:, [J["l_ankle"], J["r_ankle"], J["l_hip"], J["r_hip"]]].mean()
            if v.share > 0.30:
                views.append(v)
    if len(views) <= len(clips):
        return None
    views.sort(key=lambda v: -v.share)
    s = solve.Solver(views, 0.01, lens=r.lens, loops=True)
    a = s.solve(40)
    o = Body()
    o.X = np.where(((a.views_on >= 2) & (a.fixed > FIXED))[..., None], a.X, np.nan)
    o.on, o.clock, o.folded, o.cycle, o.solved = a.views_on, ph, True, P, a
    o.world, o.kind = False, "a"
    return o if a.miss < 1.6 * r.miss + 0.004 else None


def _fold_ups(c, start, P, n=PHASES):
    """How high the joints ride over the average cycle of one clip."""
    ph = np.arange(n) / n
    out = []
    k0 = int(np.floor((c.t[0] - start) / P))
    for k in range(k0, k0 + int(c.length / P) + 3):
        out.append(tracks.ups(c, start + (k + ph) * P))
    with warnings.catch_warnings():
        warnings.simplefilter("ignore")
        return np.nanmean(out, 0)


def cycles_together(clips, periods, lens, log):
    """Different takes of a move that repeats: every cycle of every clip is one more view of the average cycle."""
    ref = int(np.argmax([c.length / P for c, P in zip(clips, periods)]))
    starts = [c.t[0] for c in clips]
    a = _fold_ups(clips[ref], starts[ref], periods[ref])
    alike = [1.0] * len(clips)
    for i, c in enumerate(clips):
        if i == ref:
            continue
        b = _fold_ups(c, starts[i], periods[i])
        sc = [tracks._corr(a, np.roll(b, -k, 0)) for k in range(PHASES)]
        k = int(np.argmax(sc))
        l, m, r = sc[k - 1], sc[k], sc[(k + 1) % PHASES]
        off = 0.5 * (l - r) / (l - 2 * m + r) if l - 2 * m + r < 0 else 0.0
        starts[i] += (k + off) / PHASES * periods[i]
        alike[i] = float(m)
        if m < 0.6:
            log.append("%s does not look like the same move as %s (%.0f%% alike): its measures are doubtful" % (
                c.name, clips[ref].name, 100 * max(m, 0)))
    ph = np.arange(PHASES) / PHASES
    views = []
    for c, P, t0 in zip(clips, periods, starts):
        az, sure = tracks.start_azimuth(c)
        mine = []
        k0 = int(np.floor((c.t[0] - t0) / P)) - 1
        for k in range(k0, k0 + int(c.length / P) + 4):
            v = _view(c, t0 + (k + ph) * P, P, "%s, cycle %d" % (c.name, len(mine) + 1), az, sure,
                      pan=1 if c.moving is False else 2)
            share = v.weight[:, [J["l_ankle"], J["r_ankle"], J["l_hip"], J["r_hip"]]].mean()
            if share > 0.35:
                v.share = share
                mine.append(v)
        mine = sorted(sorted(mine, key=lambda v: -v.share)[:5], key=lambda v: v.name)
        views += mine
    if not views:
        raise FootageError("no clip shows a whole cycle of the skater's legs")
    views.sort(key=lambda v: -v.share)          # the fullest first: its clock is the cycle's
    s = solve.Solver(views, 0.03, one_camera=len(clips) == 1, lens=lens, loops=True)
    r = s.solve(40)
    b = Body()
    b.X, b.on = r.X, r.views_on
    b.X = np.where(((b.on >= 1) & ((r.fixed > FIXED) | (len(clips) == 1)))[..., None], b.X, np.nan)
    b.clock, b.folded = ph, True
    b.cycle = float(np.mean([P for c, P in zip(clips, periods)]))
    b.world, b.kind, b.solved = False, "b" if len(clips) > 1 else "c", r
    b.alike = alike
    return b


def once_together(clips, sync, lens, log):
    """Different takes (or one clip) of a move that happens once: lined up by how the joints ride, in seconds."""
    ref = max(clips, key=lambda c: min(c.length, 4.0) * np.mean(list(c.seen.values())))
    lo, hi = ref.t[0], min(ref.t[-1], ref.t[0] + 5.0)
    ts = np.linspace(lo, hi, int(np.clip((hi - lo) * 40, 16, 160)))
    views = []
    for c in sorted(clips, key=lambda c: c is not ref):
        off, like = (0.0, 1.0) if c is ref else tracks.line_up(ref, c) if sync is None else (
            sync[c.name] - sync[ref.name], 1.0)
        if like < 0.6:
            log.append("%s does not line up well with %s (%.0f%% alike)" % (c.name, ref.name, 100 * max(like, 0)))
        az, sure = tracks.start_azimuth(c, np.linspace(c.t[0], c.t[0] + min(0.25, c.length), 8))
        views.append(_view(c, ts + off, 1.0, c.name, az, sure, pan=1 if c.moving is False else 2))
    s = solve.Solver(views, 0.05, one_camera=len(clips) == 1, turning=False, lens=lens)
    s.pull = 0.6 if len(clips) == 1 else 3.0
    r = s.solve(40)
    b = Body()
    b.X, b.on = r.X, r.views_on
    b.X = np.where(((b.on >= 1) & ((r.fixed > FIXED) | (len(clips) == 1)))[..., None], b.X, np.nan)
    b.clock, b.folded, b.cycle = ts - ts[0], False, None
    b.world, b.kind, b.solved = False, "b" if len(clips) > 1 else "c", r
    return b


def analyse(clips, same=None, cyclic=None, sync=None, lens=None):
    """clips -> (Body, log). same: True / False when the person says; None: found out. sync: {clip: seconds into the clip
    of one shared moment}."""
    log = []
    per = [tracks.clip_period(c) for c in clips]
    ps = [p for p, q in per if p and q > 0.6]
    if len(ps) > 1:                   # one clip read as two cycles long where the others say one
        lo = min(ps)
        per = [(p / 2, q) if p and 1.85 < p / lo < 2.15 else (p, q) for p, q in per]
    if cyclic is None:
        good = [p for p, q in per if p and q > 0.65]
        cyclic = len(good) * 2 >= len(clips)
    b = None
    if same is None and len(clips) > 1:
        ps = [p for p, q in per if p and q > 0.6]
        if len(ps) > 1 and max(ps) > 1.12 * min(ps):
            same = False
            log.append("different takes: a cycle lasts %s s in them" % ", ".join("%.2f" % p for p in ps))
    if len(clips) > 1 and same is not False:
        ref = max(range(len(clips)), key=lambda i: clips[i].length)
        off, like = [], []
        for i, c in enumerate(clips):
            if sync:
                o, l = [sync[c.name] - sync[clips[ref].name]], 1.0
            else:
                o, l = ([0.0], 1.0) if i == ref else tracks.line_up(clips[ref], c, several=True)
            off.append(o)
            like.append(l)
        if same or min(like) > SAME_LIKE:
            try:
                b = _best_take(clips, off, 0.015 if sync else 0.03, lens, log)
                if not same and b.solved.miss > SAME_MISS:
                    log.append("the clips line up but are not one take (%.1f%% of a leg apart as one body)" % (
                        100 * b.solved.miss))
                    b = None
                else:
                    if same and b.solved.miss > SAME_MISS:
                        log.append("told these are one take, but the cameras disagree by %.1f%% of a leg: check it" % (
                            100 * b.solved.miss))
            except FootageError as e:
                if same:
                    raise
                log.append(str(e))
                b = None
        if b is not None:
            b.like = min(like)
            if cyclic:
                X = b.X - b.X[:, solve.HIPS].mean(1, keepdims=True)
                leg = [J[s + p] for s in ("l_", "r_") for p in ("knee", "ankle")]
                dt = b.clock[1] - b.clock[0]
                ps = [p for p, q in per if p and q > 0.6]
                hint = float(np.median(ps)) if ps else None
                lo, hi = (0.88 * hint, 1.13 * hint) if hint else (0.35, 10.0)
                P, q = tracks.period(X[:, leg].reshape(len(X), -1), dt, lo, min(hi, b.clock[-1] * 0.8))
                b.cycle = P if P and q > 0.6 else hint
                if b.cycle:
                    b.average = _average(b, clips, lens)
    if b is None:
        ps = [p for p, q in per if p and q > 0.6]
        if cyclic and ps:
            use = [(c, p) for c, (p, q) in zip(clips, per) if p and q > 0.6]
            for c, (p, q) in zip(clips, per):
                if not (p and q > 0.6):
                    log.append("%s: no whole cycle that repeats was found in it, left out (it needs two cycles)" % c.name)
            b = cycles_together([c for c, _ in use], [p for _, p in use], lens, log)
            clips = [c for c, _ in use]
        else:
            if cyclic:
                log.append("no cycle that repeats was found: measured as a move that happens once")
            b = once_together(clips, sync, lens, log)
    b.clips = clips
    if b.cycle and b.cycle > 1.7 and not all(getattr(c, "slow_known", False) for c in clips):
        log.append("one cycle takes %.1f s: this looks like slow motion. The shares of the cycle are right, the times "
                   "and the stride rate are not real; say how slow it is with --slow=4" % b.cycle)
        b.times_real = False
    else:
        b.times_real = True
        for c in clips:
            if not getattr(c, "slow_known", False) and c.fps >= 100:
                log.append("%s was filmed at %d frames a second: if it plays slowed down, say so with --slow" % (
                    c.name, round(c.fps)))
    return b, log
