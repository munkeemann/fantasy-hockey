"""Several views of one body -> the body in 3D, with the cameras worked out from the body itself.

No checkerboard and no measured camera places: the body is the ruler. Its bones keep their length, left and right are
alike, cameras are held about level, and every view has to show the same body. Everything unknown (the joints at each
moment, the bones, where each camera stood, its zoom, its clock) is solved together, least squares, by
Levenberg-Marquardt; the joints of one moment only meet the other moments through the cameras and the bones, so each
moment is eliminated on its own (a Schur complement) and it takes seconds in plain numpy.

A "view" is a stretch of a clip with one camera direction. On one take, each clip is a view on a shared clock. On
different takes, every cycle of every clip is a view of the same average cycle: a skater who passes a still camera shows
it a new angle each stride, and that is used.

Units: leg lengths. A camera's axes: right, up, away from it.
"""
import numpy as np

from .tracks import J, JOINTS

NJ = len(JOINTS)
HIPS = [J["l_hip"], J["r_hip"]]

# bone, its two ends (left and right share a length), its usual length against the leg, how stiff (leg lengths)
BONES = [
    ("thigh", ("hip", "knee"), 0.50, 0.018), ("shank", ("knee", "ankle"), 0.50, 0.018),
    ("upper arm", ("shoulder", "elbow"), 0.36, 0.03), ("forearm", ("elbow", "wrist"), 0.32, 0.03),
    ("ankle-heel", ("ankle", "heel"), 0.13, 0.025), ("ankle-toe", ("ankle", "toe"), 0.22, 0.025),
    ("heel-toe", ("heel", "toe"), 0.28, 0.025), ("side", ("shoulder", "hip"), 0.60, 0.06),
    ("hips", None, 0.24, 0.025), ("shoulders", None, 0.42, 0.04),
    ("cross", "cross", 0.68, 0.06), ("neck", "neck", 0.30, 0.08),
]
PAIRS, PAIR_BONE = [], []
for _k, (_n, _e, _l, _s) in enumerate(BONES):
    if _e is None:
        _p = [("l_" + _n[:-1], "r_" + _n[:-1])]
    elif _e == "cross":
        _p = [("l_shoulder", "r_hip"), ("r_shoulder", "l_hip")]
    elif _e == "neck":
        _p = [("nose", "l_shoulder"), ("nose", "r_shoulder")]
    else:
        _p = [("l_" + _e[0], "l_" + _e[1]), ("r_" + _e[0], "r_" + _e[1])]
    for _a, _b in _p:
        PAIRS.append((J[_a], J[_b]))
        PAIR_BONE.append(_k)
PAIRS, PAIR_BONE = np.array(PAIRS), np.array(PAIR_BONE)
USUAL = np.array([b[2] for b in BONES])
STIFF = np.array([b[3] for b in BONES])

# a crouched skater, only to start from (and, with one camera, to say which way a knee bends): x left, y up, z ahead
START = np.zeros((NJ, 3))
for _n, _v in {"hip": (0.12, 0.0, 0.0), "knee": (0.17, -0.38, 0.30), "ankle": (0.22, -0.84, 0.0),
               "heel": (0.22, -0.95, -0.06), "toe": (0.25, -0.96, 0.20), "shoulder": (0.21, 0.48, 0.32),
               "elbow": (0.32, 0.20, 0.42), "wrist": (0.18, 0.02, 0.62)}.items():
    START[J["l_" + _n]] = _v
    START[J["r_" + _n]] = (-_v[0], _v[1], _v[2])
START[J["nose"]] = (0.0, 0.66, 0.56)

LONG = 1.0            # the lens to start from: focal length against the picture's long side (a phone's 1x: 0.75, 2x: 1.5)


def axes(az, pitch, roll):
    """Rows right, up, away for cameras at these angles (degrees; az round from ahead toward the skater's left)."""
    a, p, r = np.radians(az), np.radians(pitch), np.radians(roll)
    z = np.zeros_like(a)
    side = np.stack([np.sin(a), z, np.cos(a)], -1)            # toward the camera, level
    up = np.stack([z, z + 1.0, z], -1)
    cp, sp = np.cos(p)[..., None], np.sin(p)[..., None]
    r0 = np.stack([np.cos(a), z, -np.sin(a)], -1)
    u0 = up * cp - side * sp
    cr, sr = np.cos(r)[..., None], np.sin(r)[..., None]
    return np.stack([cr * r0 + sr * u0, -sr * r0 + cr * u0, -(side * cp + up * sp)], -2)


def angles(R):
    """axes() undone: (az, pitch, roll) of one camera's rows, degrees."""
    away = R[2]
    az, pitch = np.degrees(np.arctan2(-away[0], -away[2])), np.degrees(np.arcsin(np.clip(-away[1], -1, 1)))
    flat = axes(np.array([az]), np.array([pitch]), np.array([0.0]))[0]
    return az, pitch, np.degrees(np.arctan2(R[0] @ flat[1], R[0] @ flat[0]))


class View:
    """One camera direction: obs (moments, joints, 2) in long sides of the picture from its middle, y up; vel the same per
    unit of the moments' clock; weight (moments, joints)."""

    def __init__(self, clip, name, obs, vel, weight, az, az_sure, still=False, pan=1):
        self.clip, self.name, self.obs, self.vel, self.weight = clip, name, obs, vel, weight
        self.az0, self.az_sure, self.still, self.pan = az, az_sure, still, pan
        self.pitch0, self.roll0, self.level_sure = 0.0, 0.0, (8.0, 2.5)


def hat(T, n):
    """n straight-line pieces' worth of basis over T moments."""
    if n == 1:
        return np.ones((T, 1))
    x = np.linspace(0, n - 1, T)
    return np.clip(1.0 - np.abs(x[:, None] - np.arange(n)[None]), 0.0, None)


class Result:
    def az_at(self, view, shares):
        """A view's direction at shares of the moments (a camera that turned, turned in straight pieces)."""
        k = self.az_knots[view]
        return np.interp(shares, np.linspace(0, 1, len(k)), k) if len(k) > 1 else np.full(len(shares), k[0])


class Solver:
    def __init__(self, views, clock_sure, one_camera=False, turning=False, lens=None, loops=False):
        self.v, self.C = views, len(views)
        self.T = views[0].obs.shape[0]
        self.clips = sorted({v.clip for v in views})
        self.still = np.array([v.still for v in views])
        self.lens_known = lens or {}
        self.obs = np.stack([v.obs for v in views])
        self.vel = np.stack([v.vel for v in views])
        self.seen = np.stack([(v.weight > 0) & np.isfinite(v.obs[..., 0]) for v in views])
        self.w0 = np.where(self.seen, np.stack([v.weight for v in views]), 0.0)
        self.obs = np.where(self.seen[..., None], self.obs, 0.0)
        self.vel = np.where(self.seen[..., None], self.vel, 0.0)
        self.clock_sure, self.one = clock_sure, one_camera
        self.pull = 0.30 if one_camera else 1.5
        self.turning, self.loops = turning, loops
        self._layout()

    # ---- the unknowns every moment shares, in one vector
    def _layout(self):
        k = 0
        self.ix = []
        for v in self.v:
            d = {"az": np.arange(k, k + v.pan)}
            k += v.pan
            d["pitch"], d["roll"], d["clock"] = k, k + 1, k + 2
            k += 3
            d["far"] = np.arange(k, k + 2)
            k += 2
            if v.still:
                d["at"] = np.arange(k, k + 3)
                k += 3
            self.ix.append(d)
        self.ix_lens = {c: k + i for i, c in enumerate(self.clips)}
        k += len(self.clips)
        self.ix_bone = np.arange(k, k + len(BONES))
        self.ng = k + len(BONES)
        self.basis = [hat(self.T, v.pan) for v in self.v]
        self.fbasis = hat(self.T, 2)
        g, sure = np.zeros(self.ng), np.full(self.ng, 1e9)
        for v, d in zip(self.v, self.ix):
            g[d["az"]] = v.az0
            sure[d["az"]] = v.az_sure
            g[d["pitch"]], g[d["roll"]] = v.pitch0, v.roll0
            sure[d["pitch"]], sure[d["roll"]], sure[d["clock"]] = v.level_sure[0], v.level_sure[1], self.clock_sure
        sure[self.ix[0]["clock"]] = 1e-6
        for c, i in self.ix_lens.items():
            known = self.lens_known.get(c)
            g[i], sure[i] = np.log(known or LONG), (0.03 if known else 0.7)
        g[self.ix_bone], sure[self.ix_bone] = np.log(USUAL), np.where(np.arange(len(BONES)) < 2, 0.10, 0.30)
        self.g, self.g0, self.sure = g, g.copy(), sure

    def _cams(self, g):
        R = np.stack([axes(b @ g[d["az"]], np.full(self.T, g[d["pitch"]]), np.full(self.T, g[d["roll"]]))
                      for b, d in zip(self.basis, self.ix)])
        F = np.array([np.exp(g[self.ix_lens[v.clip]]) for v in self.v])
        far = np.stack([np.exp(self.fbasis @ g[d["far"]]) for d in self.ix])
        clock = np.array([g[d["clock"]] for d in self.ix])
        at = np.stack([g[d["at"]] if "at" in d else np.zeros(3) for d in self.ix])
        return R, F, far, clock, at

    def _in_cam(self, X, m, cams):
        """Every joint in every camera's axes. m (views, moments, 2): where the hips are across and up the picture for a
        camera that follows; a still camera has one place for the whole clip."""
        R, F, far, clock, at = cams
        P = X[:, HIPS].mean(1)
        follow = np.einsum("ctab,tjb->ctja", R, X - P[:, None])
        follow = follow + np.concatenate([m, far[..., None]], -1)[:, :, None]
        if not self.still.any():
            return follow
        world = np.einsum("ctab,tjb->ctja", R, X) + at[:, None, None]
        return np.where(self.still[:, None, None, None], world, follow)

    @staticmethod
    def _picture(Y, F):
        z = np.maximum(Y[..., 2:3], 0.2)
        return F[:, None, None, None] * Y[..., :2] / z

    def _start(self):
        """Cameras from their names, distances from the body's size, then every joint by least squares."""
        R = self._cams(self.g)[0]
        hip = np.where(self.seen[:, :, HIPS].all(2)[..., None], self.obs[:, :, HIPS].mean(2), np.nan)
        for c in range(self.C):
            for k in range(2):
                y = hip[c, :, k]
                ok = np.isfinite(y)
                hip[c, :, k] = np.interp(np.arange(self.T), np.where(ok)[0], y[ok]) if ok.any() else 0.0
        q = self.obs - hip[:, :, None]
        want = np.einsum("ctab,jb->ctja", R, START)[..., :2]
        w = self.w0[..., None] * np.ones(2)
        scale = np.empty((self.C, 2))
        for c in range(self.C):         # sizes in the picture, drifting along a line
            num, den = (w[c] * q[c] ** 2).sum((1, 2)), (w[c] * want[c] ** 2).sum((1, 2))
            ok = den > 1e-6
            s = np.sqrt(num[ok].sum() / den[ok].sum())
            each = np.log(np.sqrt(np.maximum(num[ok], 1e-12) / den[ok]))
            x = np.linspace(-0.5, 0.5, self.T)[ok]
            sl = np.polyfit(x, each, 1)[0] if ok.sum() > 8 else 0.0
            scale[c] = np.log(s) - 0.5 * sl, np.log(s) + 0.5 * sl
        F = np.exp([self.g[self.ix_lens[v.clip]] for v in self.v])
        for c, d in enumerate(self.ix):
            self.g[d["far"]] = np.log(F[c]) - scale[c]
        far = self._cams(self.g)[2]
        s = F[:, None] / far
        m = hip * (far / F[:, None])[..., None]
        A = np.einsum("ctj,ctka,ctkb->tjab", self.w0, R[:, :, :2], R[:, :, :2])
        b = np.einsum("ctj,ctka,ctjk->tja", self.w0, R[:, :, :2], q / s[..., None, None])
        k = 0.25 if self.one else 0.03
        X = np.linalg.solve(A + k * np.eye(3), (b + k * START[None])[..., None])[..., 0]
        X = X - X[:, HIPS].mean(1, keepdims=True)
        return X, m

    def solve(self, rounds=30, X=None, m=None):
        """run(), then once more from where joints that jumped away from themselves for a moment (a knee or a hand that
        settled on the wrong side) are put back in line with the moments around."""
        r = self.run(rounds, X, m)
        X, T = r.X.copy(), self.T
        half = max(2, T // 12)
        moved = 0
        P = X[:, HIPS].mean(1, keepdims=True)
        Q = X - P
        for t in range(T):
            near = [k % T if self.loops else k for k in range(t - half, t + half + 1)
                    if k != t and (self.loops or 0 <= k < T)]
            mid = np.median(Q[near], 0)
            away = np.linalg.norm(Q[t] - mid, axis=-1)
            usual = np.median(np.linalg.norm(Q[near] - mid, axis=-1), 0)
            off = away > np.maximum(0.10, 3.0 * usual)
            X[t, off] = mid[off] + P[t, 0]
            moved += int(off.sum())
        if not moved:
            return r
        r2 = self.run(12, X, r.m)
        return r2 if r2.cost <= r.cost * 1.01 else r

    # ---- one round
    def _residuals(self, X, m, g, cams=None):
        cams = cams or self._cams(g)
        Y = self._in_cam(X, m, cams)
        p = self._picture(Y, cams[1])
        clock0 = getattr(self, "clock0", 0.0)
        o = self.obs + self.vel * (cams[3] - clock0)[:, None, None, None]
        return o - p, Y

    def _cost(self, X, m, g, W):
        r, _ = self._residuals(X, m, g)
        c = (W[..., None] * (r / self.sig[:, None, None, None]) ** 2).sum()
        D = X[:, PAIRS[:, 0]] - X[:, PAIRS[:, 1]]
        c += (((np.linalg.norm(D, axis=-1) - np.exp(g[self.ix_bone])[PAIR_BONE]) / STIFF[PAIR_BONE]) ** 2).sum()
        c += (((g - self.g0) / self.sure) ** 2).sum() + self._leg(g)[0] ** 2
        c += self._loose(X)[0]
        return c

    def _leg(self, g):
        i = self.ix_bone[:2]
        l = np.exp(g[i])
        return (l.sum() - 1.0) / 1e-3, i, l / 1e-3

    def _loose(self, X):
        P = X - (X[:, HIPS].mean(1, keepdims=True))
        r = (P - START[None]) / self.pull
        return (r ** 2).sum() * (0.0 if self.turning else 1.0), r

    def run(self, rounds=30, X=None, m=None):
        self.sig = np.array([0.02 * np.exp(self.g[self.ix_lens[v.clip]]) for v in self.v])
        if X is None:
            X, m = self._start()
        self.sig = self._sigmas(self.g)
        T, C = self.T, self.C
        nx = NJ * 3
        follow = np.where(~self.still)[0]
        nf = nx + 2 * len(follow)
        lam, W = 1e-2, self.w0.copy()
        cost = self._cost(X, m, self.g, W)
        for it in range(rounds):
            cams = self._cams(self.g)
            R, F, far = cams[0], cams[1], cams[2]
            r, Y = self._residuals(X, m, self.g, cams)
            # readings far off what the rest agree on count for less (against how well the rest fit so far, or a poor
            # start would have every reading ignored)
            e = np.linalg.norm(r, axis=-1) / self.sig[:, None, None]
            W = self.w0 / (1.0 + (e / max(3.0 * float(np.median(e[self.w0 > 0])), 1.5)) ** 2)
            cost = self._cost(X, m, self.g, W)
            sw = np.sqrt(W) / self.sig[:, None, None]
            z = np.maximum(Y[..., 2], 0.2)
            dp = np.zeros(Y.shape[:-1] + (2, 3))
            dp[..., 0, 0] = dp[..., 1, 1] = F[:, None, None] / z
            dp[..., 0, 2] = -F[:, None, None] * Y[..., 0] / z ** 2
            dp[..., 1, 2] = -F[:, None, None] * Y[..., 1] / z ** 2
            A = np.einsum("ctjka,ctab->ctjkb", dp, R) * sw[..., None, None]
            Jf = np.zeros((T, C, NJ, 2, nf))
            At = A.transpose(1, 0, 2, 3, 4)
            for j in range(NJ):
                Jf[:, :, j, :, 3 * j:3 * j + 3] = At[:, :, j]
            for c in follow:
                for h in HIPS:
                    Jf[:, c, :, :, 3 * h:3 * h + 3] -= 0.5 * At[:, c]
            for i, c in enumerate(follow):
                Jf[:, c, :, :, nx + 2 * i:nx + 2 * i + 2] = (dp[c, ..., :2] * sw[c, ..., None, None])
            rr = (r * sw[..., None]).transpose(1, 0, 2, 3)
            Jg = self._shared_slopes(X, m, r, sw)
            Jf, Jg, rr = Jf.reshape(T, -1, nf), Jg.reshape(T, -1, self.ng), rr.reshape(T, -1)
            Hff = Jf.transpose(0, 2, 1) @ Jf
            Hfg = Jf.transpose(0, 2, 1) @ Jg
            Hgg = np.einsum("tra,trb->ab", Jg, Jg, optimize=True)
            bf = np.einsum("tra,tr->ta", Jf, rr)
            bg = np.einsum("tra,tr->a", Jg, rr)
            # bones
            D = X[:, PAIRS[:, 0]] - X[:, PAIRS[:, 1]]
            ln = np.linalg.norm(D, axis=-1)
            want = np.exp(self.g[self.ix_bone])[PAIR_BONE]
            st = 1.0 / STIFF[PAIR_BONE]
            rb = (want - ln) * st
            Jb = np.zeros((T, len(PAIRS), nf))
            u = D / np.maximum(ln, 1e-6)[..., None] * st[None, :, None]
            for k, (a, b) in enumerate(PAIRS):
                Jb[:, k, 3 * a:3 * a + 3] += u[:, k]
                Jb[:, k, 3 * b:3 * b + 3] -= u[:, k]
            Jbg = np.zeros((len(PAIRS), self.ng))
            Jbg[np.arange(len(PAIRS)), self.ix_bone[PAIR_BONE]] = -want * st
            Hff += Jb.transpose(0, 2, 1) @ Jb
            Hfg += Jb.transpose(0, 2, 1) @ Jbg
            Hgg += T * Jbg.T @ Jbg
            bf += np.einsum("tra,tr->ta", Jb, rb)
            bg += Jbg.T @ rb.sum(0)
            # what is known beforehand
            Hgg[np.diag_indices(self.ng)] += 1.0 / self.sure ** 2
            bg += (self.g0 - self.g) / self.sure ** 2
            rl, il, jl = self._leg(self.g)
            Hgg[np.ix_(il, il)] += np.outer(jl, jl)
            bg[il] -= jl * rl
            if not self.turning:
                pr = self._loose(X)[1]
                i = np.arange(nx)
                Hff[:, i, i] += 1.0 / self.pull ** 2
                bf[:, :nx] -= pr.reshape(T, -1) / self.pull
            if not self.still.any():               # nothing says where on the ice it is: the hips stay at 0
                for a in range(3):
                    i = [3 * HIPS[0] + a, 3 * HIPS[1] + a]
                    Hff[np.ix_(np.arange(T), i, i)] += 1e4
                    bf[:, i] -= 1e4 * X[:, HIPS, a].sum(1)[:, None]
            better = False
            for _ in range(12):
                Hl = Hff + lam * np.einsum("ta,ab->tab", np.einsum("taa->ta", Hff) + 1e-3, np.eye(nf))
                sol = np.linalg.solve(Hl, np.concatenate([bf[..., None], Hfg], -1))
                S = Hgg + np.diag(lam * np.diag(Hgg)) - np.einsum("tab,tac->bc", Hfg, sol[..., 1:], optimize=True)
                rhs = bg - np.einsum("tab,ta->b", Hfg, sol[..., 0], optimize=True)
                dg = np.linalg.solve(S + 1e-9 * np.eye(self.ng), rhs)
                df = sol[..., 0] - np.einsum("tab,b->ta", sol[..., 1:], dg)
                X2 = X + df[:, :nx].reshape(T, NJ, 3)
                m2 = m.copy()
                for i, c in enumerate(follow):
                    m2[c] += df[:, nx + 2 * i:nx + 2 * i + 2]
                g2 = self.g + dg
                new = self._cost(X2, m2, g2, W)
                if new < cost:
                    better = True
                    break
                lam *= 5.0
            if not better:
                break
            gain = (cost - new) / max(cost, 1e-9)
            X, m, self.g, cost, lam = X2, m2, g2, new, max(lam / 6.0, 1e-7)
            if gain < 1e-4 and it > 4:
                break
        return self._result(X, m)

    def _sigmas(self, g):
        """A reading's usual slip, about 2 cm on the body, in each view's own picture."""
        far = self._cams(g)[2].mean(1)
        F = np.array([np.exp(g[self.ix_lens[v.clip]]) for v in self.v])
        return 0.025 * F / far

    def _shared_slopes(self, X, m, r, sw):
        out = np.zeros((self.T, self.C, NJ, 2, self.ng))

        def put(col):
            """col(c): which unknown to nudge for view c (each camera only moves its own view, so all at once)."""
            h = 1e-4
            g = self.g.copy()
            idx = [col(c) for c in range(self.C)]
            for i in {i for i in idx if i is not None}:
                g[i] += h
            r2 = self._residuals(X, m, g)[0]
            d = -(r2 - r) / h * sw[..., None]
            for c, i in enumerate(idx):
                if i is not None:
                    out[:, c, :, :, i] += d[c]

        most = max(v.pan for v in self.v)
        for k in range(most):
            put(lambda c: self.ix[c]["az"][k] if k < self.v[c].pan else None)
        for key in ("pitch", "roll", "clock"):
            put(lambda c: self.ix[c][key])
        for k in range(2):
            put(lambda c: None if self.still[c] else self.ix[c]["far"][k])
        for k in range(3):
            if self.still.any():
                put(lambda c: self.ix[c]["at"][k] if self.still[c] else None)
        put(lambda c: self.ix_lens[self.v[c].clip])
        return out

    def _result(self, X, m):
        cams = self._cams(self.g)
        r, Y = self._residuals(X, m, self.g, cams)
        e = np.linalg.norm(r, axis=-1) * (Y[..., 2] / cams[1][:, None, None])      # as a length on the body
        o = Result()
        ok = self.w0 > 0
        o.miss = float(np.median(e[ok])) if ok.any() else 9.9
        o.miss_view = [float(np.median(e[c][ok[c]])) if ok[c].any() else 9.9 for c in range(self.C)]
        good = ok & (e < 0.20)
        o.X = X.copy()
        # which way each view looks at the body, off its middle too
        mid = Y[:, :, HIPS].mean(2)
        ray = np.einsum("cta,ctab->ctb", mid / np.linalg.norm(mid, axis=-1, keepdims=True), cams[0])
        o.rays = ray
        # how well the views that saw a joint fix it in every direction (0: only along one line of sight; two cameras
        # square to each other: 1)
        info = np.einsum("ctj,ctab->tjab", good.astype(float), np.eye(3) - np.einsum("cta,ctb->ctab", ray, ray))
        o.fixed = np.linalg.eigvalsh(info)[..., 0]
        o.views_on = good.sum(0)
        o.az = [float(np.mean(b @ self.g[d["az"]])) for b, d in zip(self.basis, self.ix)]
        o.az_knots = [self.g[d["az"]].copy() for d in self.ix]
        o.pitch = [float(self.g[d["pitch"]]) for d in self.ix]
        o.roll = [float(self.g[d["roll"]]) for d in self.ix]
        o.clock = cams[3]
        o.view_clips = [v.clip for v in self.v]
        o.far = cams[2].mean(1)
        o.lens = {c: float(np.exp(self.g[i])) for c, i in self.ix_lens.items()}
        o.bones = {b[0]: float(l) for b, l in zip(BONES, np.exp(self.g[self.ix_bone]))}
        o.mid, o.R = mid, cams[0]
        o.world = bool(self.still.any())
        o.m, o.g = m, self.g.copy()
        o.cost = self._cost(X, m, self.g, self.w0 / (1.0 + (np.linalg.norm(r, axis=-1) / self.sig[:, None, None]) ** 2))
        return o


def stand_still(views, res, clock_sure, lens=None):
    """The same take again with every camera standing still: then the skater's own path over the ice is known too. The
    places come from the first answer, where each camera had only to follow. Returns the solver and what to start it from."""
    s = Solver([View(v.clip, v.name, v.obs, v.vel, v.weight, v.az0, v.az_sure, True, 1) for v in views], clock_sure,
               turning=True, lens=lens)
    C, T = s.C, s.T
    for c, d in enumerate(s.ix):
        s.g[d["az"]] = res.az[c]
        s.g[d["pitch"]], s.g[d["roll"]], s.g[d["clock"]] = res.pitch[c], res.roll[c], res.clock[c]
        s.g[d["far"]] = np.log(res.far[c])            # (only for the size of a reading's slip)
    for k, i in s.ix_lens.items():
        s.g[i] = np.log(res.lens[k])
    s.g[s.ix_bone] = np.log([res.bones[b[0]] for b in BONES])
    R = s._cams(s.g)[0][:, 0]
    # the hips' path P(t) and each camera's place: mid_c(t) = R_c P(t) + at_c; the distance is the weak reading
    w = np.array([1.0, 1.0, 0.05])
    at = res.mid[:, 0] * 0.0
    P = np.zeros((T, 3))
    at[0] = res.mid[0].mean(0)
    for c in range(1, C):
        at[c] = res.mid[c].mean(0)
    for _ in range(200):
        A = np.einsum("cka,k,ckb->ab", R, w, R)
        b = np.einsum("cka,k,ctk->ta", R, w, res.mid - at[:, None])
        P = np.linalg.solve(A, b.T).T
        at2 = (res.mid - np.einsum("cka,ta->ctk", R, P)).mean(1)
        if np.abs(at2 - at).max() < 1e-5:
            at = at2
            break
        at = at2
    for c, d in enumerate(s.ix):
        s.g[d["at"]] = at[c]
    s.g0[s.ix[0]["at"]], s.sure[s.ix[0]["at"]] = at[0], 1e-3          # somewhere on the ice has to be 0
    X = res.X - res.X[:, HIPS].mean(1, keepdims=True) + P[:, None]
    return s, X, np.zeros((C, T, 2))
