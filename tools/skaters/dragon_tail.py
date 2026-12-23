"""The Dragon-Knights' tails (#457, the owner: "his tail pokes out funny beneath his cape. fix that."): a step of
build_skater.py (--tail cape|own, build_all.py TAIL), background Blender.

Meshy's rig has no tail bone, so it tied both tails to the left leg, and the Realm's came out through his cape. Here the
tail gets three bones of its own under the hips (BONES; the usual 25 stay as they were), posed in every frame of every
clip: it hangs from the hips and trails behind him, swings after them a little late, and is pushed out of the ice, the
legs, the skates and the cape. It is baked in the clips, so replays and online play need nothing for it.

cape (the Realm's): the model's tail is taken off (its pieces of the painted texture are pieces of their own; the hole it
leaves in his breeches is closed, the dark patch painted under it on the cape painted over), and a new one modelled: from
behind the knees, under the cape, out below its hem and back to a point, in his blue scales with a paler belly and a low
ridge. Its material is fb_tail, so the view leaves it out of the team shading.
own (the Greenskins'): his own tail, its weights moved from the legs to the bones, its sideways curl taken out.
"""
import math

import bpy, bmesh
import numpy as np
from mathutils import Matrix, Quaternion, Vector

BONES = ("fb_tail1", "fb_tail2", "fb_tail3")
UP = Vector((0, 0, 1))
CLEAR = 0.012          # m kept between the tail's skin and anything else ...
ICE = 0.05             # ... and the ice (its curve hangs a little below the straight lines between its joints)
SWING = 1.6            # how strongly the hips' sideways push swings the tail ...
LATE = 0.10            # s it trails a turn of the hips ...
MOST = math.radians(24)     # ... and the furthest it swings, a bone
WN = (8.0, 6.5, 5.2)   # rad/s: each bone's own swing, slower toward the tip


def _smooth(x, a, b):
    u = max(0.0, min(1.0, (x - a) / (b - a)))
    return u * u * (3 - 2 * u)


def _frame(d, left):
    """World frame of a tail bone: x its left, y along it."""
    y = d.normalized()
    x = (left - y * left.dot(y)).normalized()
    return Matrix((x, y, x.cross(y))).transposed()


class Tail:
    def __init__(self, kind, rig, body, names, H0, blades):
        """kind "cape" or "own"; names: the rig's hips and leg bones; H0: rest heads; blades: the skates' runner points."""
        self.kind, self.rig, self.body, self.n, self.H0, self.blades = kind, rig, body, names, H0, blades
        me = body.data
        mw = body.matrix_world
        self.V = np.array([mw @ v.co for v in me.vertices])
        self.gname = {g.index: g.name for g in body.vertex_groups}
        self.isl = self._islands(me)
        # a low-poly body (#503): every facet's corners are its own, so its pieces are found by where the corners meet
        self.low = len(np.unique(self.isl)) > len(me.polygons) * 0.5
        if self.low:
            self.isl = self._islands(me, self.V)
        if kind == "cape":
            self._find_cape(me)
            self.rad = ((0.0, 0.045), (0.33, 0.058), (0.6, 0.05), (0.85, 0.027), (1.0, 0.006))
            # the way each bone hangs, in the hips' level frame (back, up); bone 1 lies along the cape
            self.want = (None, (0.93, -0.36), (0.97, 0.24))
            self.len = [0.0, 0.36, 0.38]
            rest = {n: (H0[n], Quaternion()) for n in H0}
            a, b = self._under(rest)
            c = b + Vector((0, 0.93, -0.36)).normalized() * self.len[1]
            d = c + Vector((0, 0.97, 0.24)).normalized() * self.len[2]
            self.J = [a, b, c, d]
        else:
            # down the middle of the model's own tail (measured on it: 2.1 m tall), root to tip
            self.J = [Vector(p) for p in ((0.03, -0.10, 1.02), (0.15, 0.17, 0.62), (0.42, 0.38, 0.36), (0.70, 0.565, 0.49))]
            self.rad = ((0.0, 0.14), (0.38, 0.115), (0.7, 0.085), (0.9, 0.045), (1.0, 0.01))
            self.want = ((0.66, -0.75), (0.96, -0.28), (0.80, 0.60))
            self.len = [(self.J[i + 1] - self.J[i]).length for i in range(3)]
        self.len[0] = (self.J[1] - self.J[0]).length
        self.dir0 = [(self.J[i + 1] - self.J[i]).normalized() for i in range(3)]
        self.left0 = [Vector((1, 0, 0)) if kind == "cape" else d.cross(UP) for d in self.dir0]
        self.tot = sum(self.len)
        self.root = self.J[0] - H0[names["hips"]]
        if kind == "cape":                             # the tail's middle line, for _through
            us = np.linspace(0.0, 1.0, 21)
            self.line = np.array([self._at(u) for u in us])
            self.line_r = np.array([self.r(u) for u in us])
            self.line_w = np.array([[self.weigh(u)[b] for b in BONES] for u in us])

    # ------------------------------------------------------------ measuring the body
    @staticmethod
    def _islands(me, at=None):
        par = list(range(len(me.vertices)))
        if at is not None:                 # corners in one place are one
            first = {}
            par = [first.setdefault(tuple(np.round(p, 4)), i) for i, p in enumerate(at)]

        def f(x):
            while par[x] != x:
                par[x] = par[par[x]]
                x = par[x]
            return x
        for p in me.polygons:
            for v in p.vertices[1:]:
                par[f(v)] = f(p.vertices[0])
        return np.array([f(i) for i in range(len(par))])

    def _find_cape(self, me):
        """The cape: the two tall pieces of the model behind him (outside and lining)."""
        cape = []
        for k in np.unique(self.isl):
            q = self.V[self.isl == k]
            lo, hi = q.min(0), q.max(0)
            if hi[2] - lo[2] > 1.2 and hi[0] - lo[0] > 0.35 and lo[1] > -0.12:
                cape.append(k)
        if len(cape) != (1 if self.low else 2):          # (a low-poly cape is one closed piece, both its sides)
            raise SystemExit("TAIL found %d pieces of cape, not %d" % (len(cape), 1 if self.low else 2))
        on = np.isin(self.isl, cape)
        self.cape_v = on
        P, N, W = [], [], []
        bones = sorted(self.gname.values())
        at = {n: i for i, n in enumerate(bones)}
        w = np.zeros((len(self.V), len(bones)))
        for v in me.vertices:
            for g in v.groups:
                w[v.index, at[self.gname[g.group]]] = g.weight
        w /= np.maximum(w.sum(1, keepdims=True), 1e-9)
        for p in me.polygons:
            vi = list(p.vertices)
            c = self.V[vi].mean(0)
            if not on[vi[0]] or c[2] > 1.2:
                continue
            out = np.cross(self.V[vi[1]] - self.V[vi[0]], self.V[vi[2]] - self.V[vi[0]])
            out /= max(np.linalg.norm(out), 1e-9)
            if out[1] < 0:
                out = -out                 # both sides of the cloth: outward is behind him
            for bary in [(a / 4, b / 4, (4 - a - b) / 4) for a in range(5) for b in range(5 - a)]:
                P.append(np.dot(bary, self.V[vi[:3]]))
                N.append(out)
                W.append(np.dot(bary, w[vi[:3]]))
        self.cP, self.cN, self.cW, self.cB = np.array(P), np.array(N), np.array(W), bones
        self.hem = np.nonzero(self.cP[:, 2] < 0.62)[0]          # its lowest part ...
        self.mid = np.nonzero(abs(self.cP[:, 2] - 0.68) < 0.10)[0]      # ... and the part the tail's root lies behind

    def _cape(self, sol):
        """The cape's points and outward normals in a pose, skinned as the game skins them."""
        X, Y = np.zeros_like(self.cP), np.zeros_like(self.cN)
        for i, n in enumerate(self.cB):
            k = self.cW[:, i:i + 1]
            if n not in sol or not k.any():
                continue
            pos, D = sol[n]
            R = np.array(D.to_matrix())
            X += k * ((self.cP - np.array(self.H0[n])) @ R.T + np.array(pos))
            Y += k * (self.cN @ R.T)
        return X, Y / np.maximum(np.linalg.norm(Y, axis=1, keepdims=True), 1e-9)

    def _under(self, sol, hit=None):
        """-> the tail's two joints under the cape: behind the knees against its lining, and just past its hem."""
        X, Y = self._cape(sol)
        hips, D = sol[self.n["hips"]]
        left = np.array(D @ Vector((1, 0, 0)))
        x = (X - np.array(hips)) @ left
        low = X[self.hem].mean(0)
        at = float(np.mean(x[self.hem])) * 0.5        # the cape swings with the skates; the tail only half as far
        wm = np.exp(-((x[self.mid] - at) / 0.05) ** 2)[:, None] + 1e-9
        m, nm = (X[self.mid] * wm).sum(0) / wm.sum(), (Y[self.mid] * wm).sum(0)
        t = low - m
        t -= left * (t @ left)
        t /= np.linalg.norm(t)
        # the hem just there (softly the lowest of the cloth within a hand's width)
        wh = (np.exp(-((x[self.hem] - at) / 0.05) ** 2) * np.exp((X[self.hem] - m) @ t / 0.02))[:, None] + 1e-30
        h, nh = (X[self.hem] * wh).sum(0) / wh.sum(), (Y[self.hem] * wh).sum(0)
        nm, nh = nm / np.linalg.norm(nm), nh / np.linalg.norm(nh)
        p, q = m - nm * (0.05 + 2 * CLEAR), h + t * (0.058 + CLEAR) - nh * 0.02
        room = 0.06
        for _ in range(3):                             # nothing of it through the cloth above the hem
            for u in (0.0, 0.2, 0.4, 0.6, 0.75):
                c, r = p * (1 - u) + q * u, self.r(u * 0.33) + CLEAR
                near = np.argsort(((X - c) ** 2).sum(1))[:5]
                n = Y[near].mean(0)
                n /= np.linalg.norm(n)
                over = min(room, float(np.mean((c - X[near]) @ n)) + r)
                if over > 0:
                    room -= over
                    p = p - n * over * (1 - u)
                    q = q - n * over * u
        if hit:                                        # a leg crossing behind there: out behind it, not folded round it
            r = 0.058 + CLEAR
            for _ in range(16):
                if not any(what == "legs" for what, _v in self._out(q, r - CLEAR, {"caps": hit["caps"]})):
                    break
                q = q + hit["back"] * 0.015
        return Vector(p), Vector(q)

    def r(self, u):
        return float(np.interp(u, [a for a, _ in self.rad], [b for _, b in self.rad]))

    # ------------------------------------------------------------ the bones
    def add_bones(self, inv, rot_inv):
        """In the armature's edit mode: the three bones, under the hips."""
        eb = self.rig.data.edit_bones
        prev = eb[self.n["hips"]]
        for i, nm in enumerate(BONES):
            b = eb.new(nm)
            b.head, b.tail = inv @ self.J[i], inv @ self.J[i + 1]
            b.align_roll(rot_inv @ _frame(self.dir0[i], self.left0[i]).col[2])
            b.parent, b.use_connect, b.use_deform = prev, False, True
            prev = b

    # ------------------------------------------------------------ the clips
    def pose(self, sols, fps, loop):
        """Puts the tail's bones in a clip's solved frames ({bone: (head, world turn from rest)} each)."""
        n = len(sols)
        hips = self.n["hips"]
        F = []
        for s in sols:
            D = s[hips][1]
            left = (D @ Vector((1, 0, 0))).normalized()
            back = UP.cross(left)
            up = D @ UP
            if back.length < 0.35:                 # on his side: the body's own back
                back = D @ Vector((0, 1, 0))
            back.normalize()
            lie = _smooth(math.degrees(math.acos(max(-1.0, min(1.0, up.dot(left.cross(back)))))), 40, 75)
            F.append((left, back, left.cross(back), D, lie, s[hips][0]))
        # the swing: each bone a damped spring after the hips' turn and their sideways push
        yaw = np.unwrap([math.atan2(f[0].y, f[0].x) for f in F])
        x = np.array([f[5].dot(f[0]) for f in F])
        dt = 1.0 / fps

        def rate(v):
            if n < 3:
                return np.zeros(n)
            if loop:
                w = v[:-1] - (v[-1] - v[0]) * np.arange(n - 1) / (n - 1)
                g = (np.roll(w, -1) - np.roll(w, 1)) / (2 * dt)
                return np.append(g, g[0]) + (v[-1] - v[0]) / ((n - 1) * dt)
            return np.gradient(v, dt)
        push = np.clip(-rate(yaw) * LATE + rate(rate(x)) * SWING / 60.0, -MOST, MOST)
        phi = np.zeros((n, 3))
        a, va = np.zeros(3), np.zeros(3)
        frames = (list(range(n - 1)) * 5 + [n - 1]) if loop else [0] * int(0.8 * fps) + list(range(n))
        for f in frames:
            for _ in range(4):
                for k in range(3):
                    acc = WN[k] ** 2 * (push[f] * (0.5, 0.9, 1.3)[k] - a[k]) - 2 * 0.45 * WN[k] * va[k]
                    va[k] += acc * dt / 4
                    a[k] += va[k] * dt / 4
            phi[f] = a
        if loop:
            phi[n - 1] = phi[0]
        phi = np.clip(phi, -MOST, MOST)
        J = np.zeros((n, 4, 3))
        env, cloth = [], []
        under = []
        if self.kind == "cape":              # its joints under the cape, smoothed over the frames
            U = np.array([[tuple(p) for p in self._under(s, dict(self._hits(s), back=np.array(F[f][1] * (1 - F[f][4]))))]
                          for f, s in enumerate(sols)])
            K = np.concatenate([U[-3:-1], U, U[1:3]]) if loop else np.concatenate([U[:1], U[:1], U, U[-1:], U[-1:]])
            U = (K[:-4] + 2 * K[1:-3] + 3 * K[2:-2] + 2 * K[3:-1] + K[4:]) / 9.0
            under = [[Vector(p) for p in u] for u in U]
        for f, s in enumerate(sols):
            left, back, up, D, lie, hp = F[f]
            hit = self._hits(s)
            hit["back"] = np.array(back * (1 - lie))
            if self.kind == "cape":
                p = list(under[f])
                X, Y = self._cape(s)
                cloth.append((X, Y * np.where(Y @ np.array(D @ Vector((0, 1, 0))) < 0, -1.0, 1.0)[:, None]))
            else:
                p = [hp + D @ self.root]
            env.append(hit)
            for k in range(len(p) - 1, 3):
                bk, u = self.want[k]
                q = Quaternion(up, phi[f][k])
                stand = q @ (back * bk + up * u)
                if k == 0:              # its root half with the hips as they bend, so no fold shows where it grows
                    stand = stand.lerp(q @ (D @ Vector((0.0, bk, u))), 0.5)
                lying = D @ Vector((0.0, 0.42, -0.90))       # down his legs (the ice under him flattens it)
                p.append(p[-1] + stand.lerp(lying, lie).normalized() * self.len[k])
            J[f] = [tuple(q) for q in p]
            J[f] = self._clear(J[f], hit, 14)
        for _ in range(2):                                  # no frame's push out of a leg shows as a jump
            K = np.concatenate([J[-3:-1], J, J[1:3]]) if loop else np.concatenate([J[:1], J[:1], J, J[-1:], J[-1:]])
            free = 2 if self.kind == "cape" else 1
            J[:, free:] = (K[:-4] + 3 * K[1:-3] + 4 * K[2:-2] + 3 * K[3:-1] + K[4:])[:, free:] / 12.0
            J = np.array([self._clear(J[f], env[f], 6) for f in range(n)])
        if cloth:
            J = self._behind(J, F, env, cloth, loop)
        if loop:
            J[-1] = J[0]
        deep = {"ice": 0.0, "legs": 0.0, "cape": 0.0}
        for f, s in enumerate(sols):
            for i, nm in enumerate(BONES):
                d = (Vector(J[f][i + 1]) - Vector(J[f][i])).normalized()
                q = (_frame(d, F[f][0]) @ _frame(self.dir0[i], self.left0[i]).transposed()).to_quaternion()
                s[nm] = (Vector(J[f][i]), q)
            for k, v in self._deep(J[f], env[f]).items():
                deep[k] = max(deep[k], v)
            if cloth:
                deep["cape"] = max(deep["cape"], self._through(J[f], F[f][0], cloth[f]))
        return deep, math.degrees(np.abs(phi).max())

    def _through(self, J, left, cloth):
        """How far the tail's skin, as the game bends it, reaches out through the cape's cloth, metres."""
        c = np.zeros_like(self.line)
        for i in range(3):
            d = (Vector(J[i + 1]) - Vector(J[i])).normalized()
            R = np.array(_frame(d, left)) @ np.array(_frame(self.dir0[i], self.left0[i])).T
            c += self.line_w[:, i:i + 1] * ((self.line - np.array(self.J[i])) @ R.T + J[i])
        X, Y = cloth
        X = X - c.mean(0)
        c = c - c.mean(0)
        h = c @ Y.T - np.einsum("ij,ij->i", X, Y)
        side = (c * c).sum(1)[:, None] + (X * X).sum(1)[None] - 2 * c @ X.T - h * h
        r = self.line_r[:, None] + 0.004
        out = h + np.sqrt(np.maximum(r * r - side, 0.0))
        return max(0.0, float(np.where((side < r * r) & (h < 0.15), out, 0.0).max()))

    def _behind(self, J, F, env, cloth, loop):
        """The whole tail put behind the cape's cloth and out under its hem: in every frame the least it must hang lower
        and further in under him, spread over the frames next to it so that nothing jumps."""
        n = len(J)
        tries = sorted(((lo * 0.012, inn * 0.02) for lo in range(16) for inn in range(9)), key=lambda t: t[0] + 1.3 * t[1])
        base, by = J.copy(), np.zeros((n, 2))

        def put(j, f, lo, inn):
            left, back, up = (np.array(v) for v in F[f][:3])
            j = j - up * lo - back * inn * np.array((1.0, 1.0, 0.6, 0.3))[:, None]
            j[:, 2] = np.maximum(j[:, 2], np.array([self.r(u) for u in (0.0, 0.33, 0.66, 1.0)]) + CLEAR)
            return self._clear(j, env[f], 6)
        for _ in range(3):
            need = np.zeros((n, 2))
            for f in range(n):
                best = (9.0, None)
                for lo, inn in tries:
                    t = self._through(put(base[f], f, by[f][0] + lo, by[f][1] + inn), F[f][0], cloth[f])
                    if t < best[0] - 0.002:
                        best = (t, (lo, inn))
                    if t < 0.002:
                        break
                need[f] = best[1]
            if not need.any():
                break
            at = [[(f + k) % (n - 1) if loop and n > 1 else min(n - 1, max(0, f + k)) for k in range(-2, 3)] for f in range(n)]
            most = np.array([need[a].max(0) for a in at])
            by += np.array([most[a].mean(0) for a in at])
        return np.array([put(base[f], f, *by[f]) for f in range(n)])

    def _hits(self, s):
        """The legs and skates in a pose: capsules (end, end, radius) and the runners' points."""
        caps = []
        for side in "lr":
            hip, kn, an, to = (np.array(s[self.n[b + side]][0]) for b in ("th_", "sh_", "ft_", "to_"))
            caps += [(kn, an, 0.075), (an, to, 0.065), (hip * 0.4 + kn * 0.6, kn, 0.09)]
            pos, D = s[self.n["ft_" + side]]
            pts = [np.array(pos + D @ (b - self.H0[self.n["ft_" + side]])) for b in self.blades.get(side, [])]
            if pts:
                pts.sort(key=lambda p: p[1])
                caps.append((pts[0], pts[-1], 0.03))
        return {"caps": caps}

    def _samples(self):
        """(bone, how far along it, the tail's radius there): what is kept clear, from below the hem or the root on."""
        c = np.cumsum([0.0] + self.len) / self.tot
        for k in range(1 if self.kind == "cape" else 0, 3):
            for u in (0.25, 0.5, 0.75, 1.0):
                if self.kind == "own" and k == 0 and u < 0.6:
                    continue            # (the thick root grows out of him)
                yield k, u, self.r(c[k] + (c[k + 1] - c[k]) * u)

    def _out(self, p, r, hit):
        """(what, how far) for each thing the tail's skin is in at p."""
        if p[2] < r + ICE:
            yield "ice", np.array((0, 0, r + ICE - p[2]))
        for a, b, cr in hit["caps"]:
            ab = b - a
            u = max(0.0, min(1.0, (p - a) @ ab / max(ab @ ab, 1e-9)))
            d = p - (a + ab * u)
            ln = np.linalg.norm(d)
            if ln < cr + r + CLEAR:
                yield "legs", d / max(ln, 1e-6) * (cr + r + CLEAR - ln)

    def _clear(self, J, hit, rounds):
        J = J.copy()
        free = 2 if self.kind == "cape" else 1          # the joints before it are held
        for _ in range(rounds):
            for k, u, r in self._samples():
                for what, v in self._out(J[k] * (1 - u) + J[k + 1] * u, r, hit):
                    if what != "ice":              # past a leg to the side or behind it, never folded in under him
                        v = v - hit["back"] * min(0.0, float(v @ hit["back"]))
                        far = np.linalg.norm(v)
                        v = v * min(1.0, 0.03 / max(far, 1e-9))
                    wa, wb = (1 - u if k >= free else 0.0), u
                    s = 1.0 / max(wa * wa + wb * wb, 0.2)
                    J[k] += v * wa * s
                    J[k + 1] += v * wb * s
            for k in range(free - 1, 3):
                d = J[k + 1] - J[k]
                J[k + 1] = J[k] + d / max(np.linalg.norm(d), 1e-9) * self.len[k]
        return J

    def _deep(self, J, hit):
        """How far into the ice, the legs and the cape the tail's skin still is, metres."""
        deep = {}
        for k, u, r in self._samples():
            for what, v in self._out(J[k] * (1 - u) + J[k + 1] * u, r, hit):
                deep[what] = max(deep.get(what, 0.0), float(np.linalg.norm(v)) - (ICE if what == "ice" else CLEAR))
        return deep

    # ------------------------------------------------------------ the mesh
    def weigh(self, u):
        """{bone: weight} at u along the tail (0 root, 1 tip): each bone hands over to the next round their joint."""
        c = np.cumsum([0.0] + self.len) / self.tot
        a, b = _smooth(u, c[1] - 0.12, c[1] + 0.12), _smooth(u, c[2] - 0.14, c[2] + 0.14)
        return {BONES[0]: 1 - a, BONES[1]: a * (1 - b), BONES[2]: a * b}

    def make(self, skins):
        return self._new_tail(skins) if self.kind == "cape" else self._own_tail()

    def _own_tail(self):
        """The model's own tail onto the bones: everything within reach of its tip over the skin, handed back to the
        weights it had where it grows out of him."""
        import heapq
        me = self.body.data
        co = {}
        w = [co.setdefault(tuple(np.round(p, 4)), i) for i, p in enumerate(self.V)]     # (split at texture seams)
        adj = {}
        for e in me.edges:
            a, b = (w[i] for i in e.vertices)
            d = float(np.linalg.norm(self.V[a] - self.V[b]))
            adj.setdefault(a, []).append((b, d))
            adj.setdefault(b, []).append((a, d))
        tip = w[int(np.linalg.norm(self.V - np.array(self.J[3]), axis=1).argmin())]
        far, heap = {tip: 0.0}, [(0.0, tip)]
        while heap:
            d, v = heapq.heappop(heap)
            if d > far[v] or d > 1.5:
                continue
            for u, e in adj.get(v, []):
                if d + e < far.get(u, 9.0):
                    far[u] = d + e
                    heapq.heappush(heap, (d + e, u))
        groups = {n: self.body.vertex_groups.new(name=n) for n in BONES}
        by = {g.name: g for g in self.body.vertex_groups}
        cum = np.cumsum([0.0] + self.len) / self.tot
        J = [np.array(j) for j in self.J]
        count = 0
        for v in me.vertices:
            d = far.get(w[v.index], 9.0)
            mine = 1.0 - _smooth(d, 1.16, 1.36)
            if mine <= 0.0:
                continue
            p, best = self.V[v.index], (9.0, 0.0)
            for k in range(3):
                ab = J[k + 1] - J[k]
                u = max(0.0, min(1.0, (p - J[k]) @ ab / (ab @ ab)))
                best = min(best, (float(np.linalg.norm(p - J[k] - ab * u)), cum[k] + (cum[k + 1] - cum[k]) * u))
            root = 1.0 - _smooth(best[1], 0.0, 0.34)      # its root goes with the hips
            old = {self.gname[g.group]: g.weight for g in v.groups}
            tot = max(sum(old.values()), 1e-9)
            new = {n: x / tot * (1 - mine) for n, x in old.items()}
            for n, x in self.weigh(best[1]).items():
                new[n] = new.get(n, 0.0) + x * mine * (1 - root)
            hips = self.n["hips"]
            new[hips] = new.get(hips, 0.0) + mine * root
            keep = sorted(new.items(), key=lambda t: -t[1])[:4]
            tot = sum(x for _, x in keep)
            for n in old:
                by[n].remove([v.index])
            for n, x in keep:
                if x > 1e-4:
                    (groups.get(n) or by[n]).add([v.index], x / tot, "REPLACE")
            count += 1
        return "own tail: %d points moved to its bones" % count

    def _new_tail(self, skins):
        me = self.body.data
        if self.low:                       # modelled without a tail: nothing to take off or mend
            skins.append(self._model())
            return "cape tail on a low-poly body"
        gone = []
        for k in np.unique(self.isl):
            q = self.V[self.isl == k]
            lo, hi = q.min(0), q.max(0)
            if abs(q[:, 0] + 0.01).max() < 0.115 and lo[1] > -0.12 and hi[1] > 0.035 and hi[2] < 1.32 and lo[2] > 0.2:
                gone.append(k)
        cut = np.isin(self.isl, gone)
        self._mend_cape(me)
        for v in me.vertices:            # the edge of the hole it leaves stands out toward the cape: back against him
            q = self.V[v.index]
            if q[1] > 0.0 and 0.9 < q[2] < 1.35 and abs(q[0]) < 0.13 and not self.cape_v[v.index]:
                q[1] = 0.0
                v.co = self.body.matrix_world.inverted() @ Vector(q)
        bm = bmesh.new()
        bm.from_mesh(me)
        bm.verts.ensure_lookup_table()
        dl, uvl = bm.verts.layers.deform.active, bm.loops.layers.uv.active
        # the edge of the hole: the edges with one face left, welded over the texture's seams
        key = {}
        w = [key.setdefault(tuple(np.round(p, 4)), i) for i, p in enumerate(self.V)]
        n_edge, uv = {}, None
        for f in bm.faces:
            if cut[f.verts[0].index]:
                continue
            ids = [w[v.index] for v in f.verts]
            for a, b in zip(ids, ids[1:] + ids[:1]):
                n_edge.setdefault((min(a, b), max(a, b)), []).append((a, b, f))
        was = {w[i] for i in range(len(self.V)) if cut[i]}
        rim = [v[0] for k, v in n_edge.items() if len(v) == 1 and k[0] in was and k[1] in was]
        nxt = {b: a for a, b, _ in rim}
        ring, at = [], next(iter(nxt))
        while at in nxt and at not in ring:
            ring.append(at)
            at = nxt[at]
        if len(ring) < 8 or len(ring) != len(rim):
            raise SystemExit("TAIL the hole it leaves is not one ring: %d of %d" % (len(ring), len(rim)))
        low = min(rim, key=lambda e: self.V[e[0]][2])[2]        # the breeches below it: their paint
        uv = low.loops[0][uvl].uv.copy()
        mat = low.material_index
        cap = []
        for i in ring:
            v = bm.verts.new(bm.verts[i].co)
            bm.verts.ensure_lookup_table()
            for g, x in bm.verts[i][dl].items():
                v[dl][g] = x
            cap.append(v)
        mid = bm.verts.new(sum((v.co for v in cap), Vector()) / len(cap))
        for v in cap:
            for g, x in v[dl].items():
                mid[dl][g] = mid[dl].get(g, 0.0) + x / len(cap)
        for a, b in zip(cap, cap[1:] + cap[:1]):
            f = bm.faces.new((a, b, mid))
            f.material_index, f.smooth = mat, True
            for lp in f.loops:
                lp[uvl].uv = uv
        bm.verts.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[bm.verts[i] for i in np.nonzero(cut)[0]], context="VERTS")
        bm.to_mesh(me)
        bm.free()
        me.update()
        skins.append(self._model())
        return "cape tail: %d points of the model's taken off, a hole of %d closed" % (int(cut.sum()), len(ring))

    def _mend_cape(self, me):
        """The darker oblong painted on the cape where the tail stood: painted over from the cloth beside it."""
        img = next(nd.image for m in me.materials if m and m.node_tree for nd in m.node_tree.nodes
                   if nd.type == "TEX_IMAGE" and nd.image)
        wd, ht = img.size
        px = np.empty(wd * ht * 4, dtype=np.float32)
        img.pixels.foreach_get(px)
        px = px.reshape(ht, wd, 4)[::-1].copy()
        x0, xt, x1, y0, y1 = (int(round(v * s / 1024)) for v, s in
                              ((222, wd), (436, wd), (468, wd), (896, ht), (964, ht)))
        a, b = px[y0 - 4:y0, x0:x1].mean(0), px[y1:y1 + 4, x0:x1].mean(0)
        a[xt - x0:], b[xt - x0:] = a[xt - x0 - 8:xt - x0].mean(0), b[xt - x0 - 8:xt - x0].mean(0)      # (the trim beside it)
        u = np.linspace(0, 1, y1 - y0)[:, None, None]
        new = a[None] * (1 - u) + b[None] * u
        # (feathered at its ends along the cape, so no line shows across it)
        k = np.minimum(np.arange(x1 - x0), np.arange(x1 - x0)[::-1]) / (12.0 * wd / 1024)
        k = np.clip(k, 0, 1)[None, :, None]
        px[y0:y1, x0:x1] = px[y0:y1, x0:x1] * (1 - k) + new * k
        img.pixels.foreach_set(px[::-1].ravel())
        img.update()
        img.pack()

    def _at(self, u):
        """The new tail's middle line at rest: a smooth line through the joints."""
        J = [np.array(j) for j in self.J]
        cum = np.cumsum([0.0] + self.len) / self.tot
        pts = [J[0] * 2 - J[1]] + J + [J[3] * 2 - J[2]]
        k = min(2, int(np.searchsorted(cum[1:], u)))
        t = (u - cum[k]) / (cum[k + 1] - cum[k])
        a, b, c, d = pts[k:k + 4]
        return 0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)

    def _model(self):
        """The new tail: a tube along a smooth line through the joints, a ridge of low plates on its back."""
        at = self._at
        RINGS, SIDES = (12, 6) if self.low else (30, 12)
        verts, uvs, along, faces = [], [], [], []
        for i in range(RINGS + 1):
            u = i / RINGS
            c = at(u)
            d = at(min(1.0, u + 0.01)) - at(max(0.0, u - 0.01))
            d /= np.linalg.norm(d)
            left = np.array((1.0, 0, 0))
            back = np.cross(d, left)                       # the tail's upper side: behind him, then up
            back = back if back[1] + back[2] > 0 else -back
            r = self.r(u) * (0.25 if i == 0 else 1.0)
            for s in range(SIDES + 1):                     # (the seam doubled for the texture, under the belly)
                an = 2 * math.pi * s / SIDES
                verts.append(c - back * math.cos(an) * r * 0.92 + left * math.sin(an) * r)
                uvs.append((s / SIDES, u))
                along.append(u)
            if i:
                a, b = (i - 1) * (SIDES + 1), i * (SIDES + 1)
                faces += [(a + s, b + s, b + s + 1, a + s + 1) for s in range(SIDES)]
        n = 0
        for u in np.linspace(0.36, 0.95, 11):              # the ridge
            c = at(u)
            d = at(u + 0.01) - at(u - 0.01)
            d /= np.linalg.norm(d)
            back = np.cross(d, (1.0, 0, 0))
            back = back if back[1] + back[2] > 0 else -back
            r, h = self.r(u), 0.016 + 0.034 * (1 - u) / 0.64
            b = len(verts)
            for p in (c + back * r * 0.8 - d * h * 1.0, c + back * r * 0.8 + d * h * 0.8,
                      c + back * (r * 0.9 + h) + d * h * 0.9):
                verts.append(p)
            for sx in (-1, 1):
                verts.append(c + back * r * 0.75 + np.array((sx * h * 0.45, 0, 0)))
            uvs += [(0.5, 0.012), (0.5, 0.012), (0.5, 0.04), (0.5, 0.012), (0.5, 0.012)]
            along += [u] * 5
            faces += [(b, b + 3, b + 2), (b + 3, b + 1, b + 2), (b + 1, b + 4, b + 2), (b + 4, b, b + 2)]
            n += 1
        inv = self.body.matrix_world.inverted()
        m = bpy.data.meshes.new("Tail")
        m.from_pydata([inv @ Vector(v) for v in verts], [], faces)
        bm = bmesh.new()
        bm.from_mesh(m)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(m)
        bm.free()
        ul = m.uv_layers.new(name="UVMap").data
        for p in m.polygons:
            p.use_smooth = len(p.vertices) == 4 and not self.low
            for li in p.loop_indices:
                ul[li].uv = uvs[m.loops[li].vertex_index]
        mt = bpy.data.materials.new("fb_tail")
        mt.use_nodes = True
        bsdf = next(nd for nd in mt.node_tree.nodes if nd.type == "BSDF_PRINCIPLED")
        bsdf.inputs["Roughness"].default_value = 0.7
        bsdf.inputs["Metallic"].default_value = 0.0
        tx = mt.node_tree.nodes.new("ShaderNodeTexImage")
        tx.image = facets(RINGS, SIDES) if self.low else scales()
        mt.node_tree.links.new(tx.outputs["Color"], bsdf.inputs["Base Color"])
        m.materials.append(mt)
        ob = bpy.data.objects.new("Tail", m)
        bpy.context.scene.collection.objects.link(ob)
        ob.parent = self.rig
        ob.matrix_world = self.body.matrix_world.copy()
        groups = {b: ob.vertex_groups.new(name=b) for b in BONES}
        for i, u in enumerate(along):
            for b, x in self.weigh(u).items():
                if x > 1e-4:
                    groups[b].add([i], x, "REPLACE")
        ob.modifiers.new("Armature", "ARMATURE").object = self.rig
        return ob


def facets(rings, sides, px=16):
    """The low-poly tail's colours (#503): one a facet, the teal of make_realm_dragon_lowpoly.py's scales, a gold belly (the first
    and last of its sides), a dark strip at the bottom for the ridge."""
    rng = np.random.default_rng(3)
    w, h = sides * px, rings * px * 2
    A = np.ones((h, w, 4), dtype=np.float32)
    for i in range(rings):
        for s in range(sides):
            c = np.array((0.86, 0.66, 0.31) if s in (0, sides - 1) else (0.18, 0.61, 0.55) if (i + s) % 2 else (0.23, 0.66, 0.59))
            A[i * px * 2:(i + 1) * px * 2, s * px:(s + 1) * px, :3] = c * rng.uniform(0.94, 1.05)
    A[:int(h * 0.05) + 1, w // 2 - px // 2:w // 2 + px // 2, :3] = (0.12, 0.44, 0.40)
    img = bpy.data.images.new("fb_tail", w, h)
    img.pixels.foreach_set(A.ravel())
    img.update()
    img.pack()
    return img


def scales(w=256, h=512):
    """The painted skin of the new tail: rows of overlapping blue scales, darker down the back, wide pale plates along the
    belly (u 0 and 1), a dark blue strip at the bottom for the ridge."""
    y, x = np.mgrid[0:h, 0:w]
    u, v = (x + 0.5) / w, (y + 0.5) / h
    side = np.abs(u - 0.5) * 2                              # 0 the back, 1 the belly
    blue = np.array((0.16, 0.42, 0.72))
    light, dark = np.array((0.36, 0.64, 0.92)), np.array((0.05, 0.15, 0.33))
    R, C = 26.0, 12.0
    col, lit = np.zeros((h, w, 3)), np.zeros((h, w))
    best = np.full((h, w), -1.0)
    for back in (2, 1, 0):                                  # each row's scales lie over the next row toward the tip
        row = np.floor(v * R) - back
        cx = u * C + 0.5 * (row % 2)
        dx = (cx - np.floor(cx) - 0.5) * 2
        t = (v * R - row) / 1.7                             # 0 its root .. 1 its rounded end
        edge = 1.0 - np.sqrt(np.clip(dx * dx, 0, 1)) ** 2.4 * 0.62
        on = (t >= 0) & (t <= edge) & (best < 0)
        best[on] = 1
        k = np.where(on, t / np.maximum(edge, 1e-3), 0)
        lit = np.where(on, 0.25 + 0.75 * k - 1.5 * np.clip(k - 0.80, 0, 1) * 3.2 - 0.25 * np.abs(dx), lit)
    lit = np.clip(lit, 0, 1)[..., None]
    col = dark * (1 - lit) + blue * lit + (light - blue) * np.clip(lit - 0.62, 0, 1) * 1.5
    col *= (0.98 + 0.17 * np.clip(side, 0, 1))[..., None]
    plate = (v * 22.0) % 1.0
    tan = np.array((0.72, 0.62, 0.47)) * (0.74 + 0.30 * np.sqrt(plate) - 0.45 * (plate > 0.90))[..., None]
    k = np.clip((side - 0.70) / 0.07, 0, 1)[..., None]
    col = col * (1 - k) + tan * k
    col *= (1 - 0.55 * np.exp(-((side - 0.72) / 0.035) ** 2))[..., None]      # a dark line between the two
    ridge = v < 0.05
    col[ridge] = (np.array((0.05, 0.11, 0.24)) * 0.8 + np.clip(v / 0.05, 0, 1)[..., None] * np.array((0.07, 0.14, 0.24)))[ridge]
    img = bpy.data.images.new("fb_tail", w, h)
    px = np.ones((h, w, 4), dtype=np.float32)
    px[..., :3] = np.clip(col, 0, 1)
    img.pixels.foreach_set(px.ravel())
    img.update()
    img.pack()
    return img
