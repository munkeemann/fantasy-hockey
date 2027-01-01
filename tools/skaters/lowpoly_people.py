"""The parts every low-poly character shares (#503, Sean: "Start doing the same thing for all of the characters"), taken from the
Realm Ranger's (#501) and fitted to any skeleton: legs, boots, arms, hands, a face with eyes, ears and hair, a hood, a cape, a
skirt, a belt, plate; and what the sticks share. One script a character, make_<look>_lowpoly.py:

    from lowpoly_people import *
    P = Person("realm_monk", "realm_monk")            # the look, and the character whose skeleton it goes on
    P.legs(CREAM_); P.boots(LEATHER); P.trunk([...], CLOTH); P.arms(SKIN); P.hands(SKIN); P.head(SKIN) ...
    P.done()                                          # assets/characters/realm_monk_lowpoly_anims.glb

Sizes are the Ranger's metres (a 1.8 m body), times P.k for this body, so a halfling's boots come out a halfling's. Heights on the
body are levels: 0 the crotch, 1 the hips, 2 the waist (Spine02), 3 Spine01, 4 the chest (Spine), 5 the neck; between them, between.
The face, hair, hood and hats are written in the Ranger's own head space (chin z 1.487, eyes 1.601, crown 1.755, face y -.156, back of
the head y .10, ears x .11) and put on this head by P.h(). Facing -y, its left is +x.

The uniform is BLUE on both sides (CLOTH, DEEP, PALE): team_shade.py turns the hues 195 to 245 into the team's colour, so nothing else
may be that blue. Ice, crystals and steel: under 195 or nearly grey.
"""
from lowpoly_kit import *

CLOTH, DEEP, PALE = "2f6fc4", "2557a0", "4a8cdc"                       # the uniform, and no other part
LEATHER, DARK, TAN = "7d4a2a", "4a2c1e", "b27c46"
GOLD, STEEL, IRON, WHITE, CREAM, FUR = "e6ab3a", "b9bec6", "6d6a70", "f0ece2", "e9d9b6", "f1e7d2"
SKIN, BLUSH, SHADE = "efba92", "e79d7c", "d99a74"                      # people
GREEN, GREEN2, GREEN3 = "7fae45", "97c258", "5f8a35"                   # greenskins: skin, lighter, darker
OLIVE, OLIVE2, OLIVE3 = "5f8f3e", "74a64d", "467030"                   # orcs
BONE, INK, EYE = "eadfbf", "20120c", "fbf5ea"
R_HEAD = V(0, -.04, 1.519)                                              # the Ranger's head joint, and the length of her head bone
R_LONG = .260
LEVELS = ("LeftUpLeg", "Hips", "Spine02", "Spine01", "Spine", "neck")


def mix(a, b, t):
    out = {k: v * (1 - t) for k, v in a.items()}
    for k, v in b.items():
        out[k] = out.get(k, 0) + v * t
    return out


class Person(Low):
    def __init__(self, look, source, seed=3, head=1.0, size=1.0):
        """head: the head's size beside what its bone says; size: the same for limbs' thickness (P.k)."""
        super().__init__(look + "_lowpoly", seed)
        self.look, self.source = look, source + "_anims"
        J = self.J = joints(self.source)
        self.k = J["neck"][2] / 1.447 * size
        self.hs = float(np.linalg.norm(J["head_end"] - J["Head"])) / R_LONG * head
        z = [J[n][2] for n in LEVELS]
        for i in range(1, 6):
            z[i] = max(z[i], z[i - 1] + .01)
        self.lz, self.ly = z, [J["Hips"][1]] + [J[n][1] for n in LEVELS[1:]]
        # each arm's own line: along the upper arm and the forearm (many hang down a little)
        self.al = {}
        for side in ("Left", "Right"):
            sh, el, wr = (J[side + n] for n in ("Arm", "ForeArm", "Hand"))
            self.al[side] = (sh, el, wr, unit(el - sh), unit(wr - el))

    # ------------------------------------------------------------ where
    def z(self, level):
        """A level's height (over 5 on up the neck, under 0 down the thighs, in the Ranger's metres)."""
        if level > 5:
            return self.lz[5] + (level - 5) * .1 * self.k
        if level < 0:
            return self.lz[0] + level * .1 * self.k
        return float(np.interp(level, range(6), self.lz))

    def y(self, level):
        """The middle of the body front to back there."""
        return float(np.interp(level, range(6), self.ly))

    def at(self, level, x=0.0, front=0.0):
        """A point by the body's middle: x to its left, front: metres ahead (both the Ranger's)."""
        return V(x * self.k, self.y(level) - front * self.k, self.z(level))

    def ring(self, level, rx, ry, n=10, turn=.5, dy=0.0):
        """Round the body: half-widths across and front to back."""
        return ring((0, self.y(level) + dy * self.k, self.z(level)), (1, 0, 0), (0, 1, 0), rx * self.k, ry * self.k, n, turn)

    def h(self, x, y=None, z=None):
        """The Ranger's head space -> this head."""
        p = V(*x) if y is None else V(x, y, z)
        return self.J["Head"] * V(0, 1, 1) + (p - R_HEAD) * self.hs

    # ------------------------------------------------------------ weights
    def torso(self, p):
        names = ["Hips", "Spine02", "Spine01", "Spine", "neck", "Head"]
        left, out = 1.0, {}
        for i, n in enumerate(names):
            soft = (.06 if i < 3 else .025) * self.k
            top = self.J[names[i + 1]][2] if i < 5 else 0
            up = step(top - soft, top + soft, p[2]) if i < 5 else 0.0
            out[n] = left * (1 - up)
            left *= up
        return out

    def arm(self, side):
        sh, el, wr, u1, u2 = self.al[side]
        k, bend = self.k, unit(u1 + u2)

        def w(p):
            a, b, c = float((p - sh) @ u1), float((p - el) @ bend), float((p - wr) @ u2)
            on, lo, ha = step(-.06 * k, .02 * k, a), step(-.05 * k, .05 * k, b), step(-.02 * k, .015 * k, c)
            return mix({"Spine": .5, side + "Shoulder": .5}, {side + "Arm": 1 - lo, side + "ForeArm": lo * (1 - ha), side + "Hand": lo * ha}, on)
        return w

    def leg(self, side):
        J, k = self.J, self.k
        hip, kn, an, to = J[side + "UpLeg"][2], J[side + "Leg"][2], J[side + "Foot"][2], J[side + "ToeBase"][1]

        def w(p):
            on, lo, ft = step(hip + .055 * k, hip - .035 * k, p[2]), step(kn + .05 * k, kn - .05 * k, p[2]), step(an + .04 * k, an - .02 * k, p[2])
            t = step(to + .03 * k, to - .02 * k, p[1]) * ft
            return mix({"Hips": 1.0}, {side + "UpLeg": 1 - lo, side + "Leg": lo * (1 - ft), side + "Foot": lo * (ft - t), side + "ToeBase": lo * t}, on)
        return w

    def hang(self, top, bottom, most=.75):
        """Cloth that goes with the thighs more and more, from level `top` down to `bottom` (a long skirt: .9, or the knees come through)."""
        zt, zb = self.z(top), self.z(bottom)

        def w(p):
            t, l = step(zt, zb, p[2]) * most, step(-.12 * self.k, .12 * self.k, p[0])
            return mix(self.torso(p), {"LeftUpLeg": l, "RightUpLeg": 1 - l}, t)
        return w

    def draped(self, p):
        """What lies over chest and shoulders: the shoulders of it go down with the arms."""
        x = abs(self.J["LeftArm"][0])
        return mix({"Spine": 1.0}, {("Left" if p[0] > 0 else "Right") + "Arm": 1.0}, step(x * .78, x * 1.5, abs(p[0])) * .92)

    # ------------------------------------------------------------ legs
    def limb(self, a, b, rows):
        """Rows (t from a to b, r[, r2]) as a tube's."""
        return [tuple(a + (b - a) * r[0]) + (r[1] * self.k, (r[2] if len(r) > 2 else r[1]) * self.k) for r in rows]

    def legs(self, col, thigh=.098, knee=.064, calf=.064, low=1.0, n=7, under=None):
        """Thigh and calf, down to `low` of the calf. under: the colour of what a kilt covers of a bare thigh, drawn in there too:
        where a bent leg still comes through the cloth, no skin shows (#570)."""
        rows = [(.12, thigh, thigh * .90), (.55, thigh * .82, thigh * .78), (.92, knee)]
        if under:
            k = .90
            rows = [(.12, thigh * k, thigh * .90 * k), (.55, thigh * .82 * k, thigh * .78 * k), (.72, thigh * .78, thigh * .745), (.92, knee)]
            col = [under] * 4 + [col] * 3
        for side in ("Left", "Right"):
            th, kn, an = (self.J[side + x] for x in ("UpLeg", "Leg", "Foot"))
            top = th + V(0, 0, .075 * self.k)
            self.tube(self.limb(top - V(top[0] * .30, 0, 0), th, [(0, thigh * .62, thigh * .60), (.5, thigh * .92, thigh * .84)]) + self.limb(th, kn, rows) +
                      self.limb(kn, an, [(.30, calf), (low, calf * .86)]), col, self.leg(side), n)

    def knees(self, col, r=.060):
        """A pad with a point up and one down."""
        for side in ("Left", "Right"):
            c, q = self.J[side + "Leg"] + V(0, 0, .01 * self.k), r / .060 * self.k
            self.add([c + V(*p) * q for p in ((0, -.062, .085), (.054, -.050, .02), (.040, -.050, -.05), (0, -.064, -.085), (-.040, -.050, -.05), (-.054, -.050, .02), (0, -.100, 0), (0, -.01, 0))],
                     [(i, (i + 1) % 6, 6) for i in range(6)] + [(i, (i + 1) % 6, 7) for i in range(6)], col, self.leg(side))

    def boots(self, col, sole=DARK, top=.22, r=.074, cuff=None, strap=DARK, buckle=GOLD, foot=1.0, toe=None):
        """Boots from `top` of the calf (0 the knee, 1 the ankle) down, blunt big feet. cuff: "fur", "fold" or a colour's pair ("fold", col)."""
        k = self.k
        for side, s in (("Left", 1), ("Right", -1)):
            kn, an, to = (self.J[side + x] for x in ("Leg", "Foot", "ToeBase"))
            w = self.leg(side)
            self.tube(self.limb(kn, an, [(top, r * 1.05, r), (top + (1.05 - top) * .25, r, r * .95), (top + (1.05 - top) * .65, r * .87, r * .82), (1.05, r * .84, r * .79)]), col, w, 7)
            kind, ccol = cuff if isinstance(cuff, (tuple, list)) else (cuff, FUR if cuff == "fur" else TAN)
            if kind == "fur":
                rows = []
                for r0, dz, sp in ((.95, .062, 0), (1.35, .040, .5), (1.43, -.004, 0), (1.0, -.035, .5)):
                    c = kn + (an - kn) * (top + .03) + V(0, 0, dz * k)
                    rows.append([p + unit(p - c) * (.012 if i % 2 else -.004) * k for i, p in enumerate(ring(c, (0, -1, 0), (1, 0, 0), r * r0 * k, r * r0 * .95 * k, 10, sp))])
                self.loft(rows, ccol, w, rough=1.6)
            elif kind == "fold":
                self.tube(self.limb(kn, an, [(top - .05, r * 1.24, r * 1.18), (top + .02, r * 1.30, r * 1.24), (top + .17, r * 1.14, r * 1.08)]), ccol, w, 7)
            if strap:
                c = kn + (an - kn) * .76
                self.tube([tuple(c + V(0, 0, .018 * k)) + (r * k, r * .95 * k), tuple(c - V(0, 0, .018 * k)) + (r * .99 * k, r * .93 * k)], strap, w, 7)
                if buckle:
                    self.gem(c + V(0, -r * k, 0), (.016 * k, .010 * k, .016 * k), buckle, w, 4)
            self._foot(side, s, col, sole, foot, toe)

    def _foot(self, side, s, col, sole, size, toe):
        k, an, to = self.k * size, self.J[side + "Foot"], self.J[side + "ToeBase"]
        hz = an[2] / .136          # the ankle's height sets the foot's
        w, foot = self.leg(side), []
        for y, hw, h, lift in ((.086, .038, .070, .012), (.064, .052, .105, 0), (-.006, .058, .150, 0), (-.081, .064, .098, 0), (-.161, .062, .070, 0), (-.208, .040, .046, .010)):
            cx = an[0] + (to[0] - an[0]) * min(1.2, max(0, -y / .101)) + .004 * s * k
            hw, h = hw * k, (h - .07) * hz + .07 * min(hz, k) if h > .07 else h * min(hz, k)
            foot.append([V(cx - hw, an[1] + y * k, lift * k), V(cx + hw, an[1] + y * k, lift * k), V(cx + hw, an[1] + y * k, h * .55), V(cx + hw * .55, an[1] + y * k, h),
                         V(cx - hw * .55, an[1] + y * k, h), V(cx - hw, an[1] + y * k, h * .55)])
        self.loft(foot, [col] * 3 + [toe or col] * 2, w)
        if sole:
            self.loft([[V(q[0][0] - .004 * k, q[0][1], 0), V(q[1][0] + .004 * k, q[1][1], 0), V(q[1][0] + .004 * k, q[1][1], .024 * k), V(q[0][0] - .004 * k, q[0][1], .024 * k)] for q in foot], sole, w)

    # ------------------------------------------------------------ the body
    def trunk(self, rows, col, n=10, w=None, caps=(True, True), rough=1.0):
        """Rows (level, half-width, half-depth[, dy]) from the bottom up; col may be a list, one a band."""
        self.loft([self.ring(r[0], r[1], r[2], n, .5, r[3] if len(r) > 3 else 0) for r in rows], col, w or self.torso, caps, None, rough)

    def neck(self, col, r=.054):
        self.trunk([(4.4, r * 1.05, r * 1.05), (5.6, r * .95, r * .95)], col, 7)

    def skirt(self, rows, out=None, lining=DEEP, points=.03, n=12, most=.75, thick=.014, gap=None):
        """Cloth round the hips, rows (level, half-width, half-depth) from the top down, its hem in points by turns.
        out: a colour or (row, column) -> one. gap: columns left out at the front (a coat's opening)."""
        g = []
        for i, (lv, rx, ry) in enumerate(rows):
            dip = points * self.k if i == len(rows) - 1 else 0
            g.append([p - V(0, 0, dip if j % 2 else -dip * .4) for j, p in enumerate(self.ring(lv, rx, ry, n, 0))])
        if gap:                                          # (column 0 is at +x: turned so the opening is in front)
            a = int(n * .75) + gap // 2
            g = [[r[(a + j) % n] for j in range(n - gap + 1)] for r in g]
        flat = lambda r, c: unit(V(0, self.y(1), g[r][c][2]) - g[r][c]) * thick * self.k
        self.cloth(g, flat, out or (lambda r, c: CLOTH if (c // 2) % 2 else PALE), lining, self.hang(rows[0][0], rows[-1][0], most), wrap=not gap)
        return g

    def flap(self, rows, col, lining=DEEP, front=True, most=.75, thick=.012, tip=.05, n=3, trim=None):
        """A tabard's flap or a loincloth: rows (level, half-width, how far out from the middle), top down, a point at the end."""
        g = []
        for i, (lv, hw, out) in enumerate(rows):
            r = []
            for j in range(n):
                u = 2 * j / (n - 1) - 1
                r.append(self.at(lv, hw * u, out * (1 if front else -1)) + V(0, abs(u) * .012 * self.k * (1 if front else -1), -(tip * (1 - abs(u))) * self.k * (i == len(rows) - 1)))
            g.append(r)
        d = V(0, thick * self.k * (1 if front else -1), 0)
        zt = min(rows[0][0], 1.6)
        self.cloth(g, lambda r, c: d, (lambda r, c: trim if r == len(rows) - 2 else col) if trim else col, lining, self.hang(zt, rows[-1][0], most) if rows[-1][0] < 1 else self.torso)

    def belt(self, level, rx, ry, col=DARK, buckle=GOLD, wide=.045, big=1.0):
        lz, h = self.z(level), wide * self.k / 2
        R = lambda z, g: ring((0, self.y(level), z), (1, 0, 0), (0, 1, 0), (rx + g) * self.k, (ry + g) * self.k, 10, .5)
        self.loft([R(lz - h * 1.3, -.008), R(lz - h, .004), R(lz + h, .004), R(lz + h * 1.3, -.008)], col, self.torso)
        if buckle:
            c, q = V(0, self.y(level) - (ry + .006) * self.k, lz), self.k * big
            self.add([c + V(x, y, z) * q for x, z in ((0, .043), (.036, 0), (0, -.043), (-.036, 0)) for y in (-.014, .006)] + [c + V(0, -.022, 0) * q],
                     [(0, 2, 8), (2, 4, 8), (4, 6, 8), (6, 0, 8), (0, 1, 3, 2), (2, 3, 5, 4), (4, 5, 7, 6), (6, 7, 1, 0), (1, 3, 5, 7)], buckle, self.torso)

    def pouch(self, level, x, front, col=LEATHER, lid=TAN, size=1.0):
        c, q = self.at(level, x, front), self.k * size
        self.loft([[c + V(a * f, b * f, z) * q for a, b in ((-.036, -.032), (.036, -.032), (.036, .032), (-.036, .032))] for z, f in ((-.052, .70), (-.036, 1.0), (.020, 1.0), (.040, .72))],
                  [col, col, lid], self.hang(1.0, -.6, .35))

    def strap(self, a, b, out, col=DARK, wide=.034, w=None):
        """A band across the chest from a to b, each (level, x); out: how far ahead of the middle along it (5 numbers, or one)."""
        out = out if isinstance(out, (tuple, list)) else [out] * 5
        P0, P1 = self.at(a[0], a[1]), self.at(b[0], b[1])
        rows, d = [], unit(P1 - P0)
        n = unit(np.cross(d, V(0, 1, 0))) * wide * self.k
        for t, o in zip((0, .3, .55, .8, 1), out):
            p = P0 + (P1 - P0) * t
            p[1] = self.y(a[0] + (b[0] - a[0]) * t) - o * self.k
            rows.append([p - n, p + n, p + n + V(0, .02, 0) * self.k, p - n + V(0, .02, 0) * self.k])
        self.loft(rows, col, w or self.torso)

    def mantle(self, rx, front, back=None, col=None, lining=DEEP, points=.06, top=5.2, low=4.0, C=14):
        """A shoulder cape in leaves: half-width, half-depth, from level `top` to `low` at the front."""
        col = col or (lambda r, c: PALE if (c + r) % 2 else CLOTH)
        k, M = self.k, []
        zt, zl = self.z(top), self.z(low)
        zs = self.J["LeftArm"][2] + .078 * k
        for a, b, hi, lo, dip in ((.34, .46, zt, zt - .015 * k, 0), (.66, .78, zs + .02 * k, zt - (zt - zl) * .35, 0), (1, 1, zs, zl, points * k)):
            row = []
            for i in range(C):
                t = 2 * math.pi * (i + .5) / C
                c, s = math.cos(t), math.sin(t)
                ry = (back or front) if s > 0 else front
                z = lo + (hi - lo) * abs(c) ** 1.5
                row.append(V(rx * a * c * k, self.y(4.4) + ry * b * s * k, z - (dip if i % 2 else -dip * .3) * (1 - .55 * abs(c))))
            M.append(row)
        self.cloth(M, lambda r, c: V(0, 0, -.016) * k + unit(V(0, self.y(4.4), M[r][c][2]) - M[r][c]) * .008 * k, col, lining, self.draped, wrap=True)

    def cape(self, bottom=-2.6, wide=.28, top=4.6, start=.150, off=.150, col=None, lining=DEEP, ragged=.075, hem=None, C=9):
        """A cape down the back from level `top` to `bottom`; off: how far behind the middle it hangs; hem: the last band's colour."""
        k = self.k
        z0, z1, g = self.z(top), self.z(bottom), []
        for r, (t, w, y, f) in enumerate(((0, 0, 0, .004), (.19, .27, .32, .014), (.42, .5, .47, .022), (.66, .72, .58, .028), (.88, .91, .68, .032), (1, 1, .73, .034))):
            row = []
            for c in range(C):
                u = c / ((C - 1) / 2) - 1
                dip = 0 if r < 5 else (-ragged if c % 2 else ragged * .33)
                row.append(V((start + (wide - start) * w) * u * k, self.y(4) + (off + y * .14 - .05 * u * u * (1 if r < 3 else .7) + (f if c % 2 else -f)) * k,
                             z0 + (z1 - z0) * t + (dip + .03 * u * u * (r > 3)) * k))
            g.append(row)
        hi, lo = self.z(.8), self.z(-2.8)

        def w(p):
            t, l = step(hi, lo, p[2]) * .30, step(-.15 * k, .15 * k, p[0])
            return mix(self.torso(p), {"LeftUpLeg": l, "RightUpLeg": 1 - l}, t)
        base = col or CLOTH
        shade = col if callable(col) else (lambda r, c: (hem or PALE) if r == 4 else (base if c % 2 or col else "2b67b8"))
        self.cloth(g, lambda r, c: V(0, -.014 * k, 0), shade, lining, w)

    # ------------------------------------------------------------ arms and hands
    def arms(self, col, up=.060, mid=.074, elbow=.055, low=.052, to=.22, n=8):
        """The upper arm (or its sleeve: a bigger `mid` puffs it) and the forearm as far as `to` of it (.98 for a bare arm)."""
        for side in ("Left", "Right"):
            sh, el, wr = self.al[side][:3]
            col2 = col if isinstance(col, (tuple, list)) else [col]
            rows = self.limb(sh, el, [(-.32, up * .78, up * .74), (0, up, up * .92), (.45, mid, mid * .95), (.80, (mid + elbow) / 2 + .003), (1.02, elbow)])
            rows += self.limb(el, wr, [(to * .5, low * 1.02), (to, low)] if to < .5 else [(.30, low * 1.08), (.62, low * .96), (to, low * .80)])
            m = len(rows) - 1
            self.tube(rows, [col2[min(len(col2) - 1, i * len(col2) // m)] for i in range(m)], self.arm(side), n)

    def bracers(self, col=LEATHER, trim=GOLD, r=.066, a=.16, b=.90, n=7):
        for side in ("Left", "Right"):
            el, wr = self.al[side][1:3]
            self.tube(self.limb(el, wr, [(a, r * .92), (a + .06, r * 1.03), ((a + b) / 2, r * .90), (b, r * .77)]), col, self.arm(side), n)
            for t, q in (((a + .02, 1.09), (b - .02, .86)) if trim else ()):
                self.tube(self.limb(el, wr, [(t - .035, r * q), (t + .035, r * q)]), trim, self.arm(side), n)

    def cuffs(self, col, trim=None, r=.10, a=.55, b=.96, n=8):
        """A wide sleeve's end over the forearm."""
        for side in ("Left", "Right"):
            el, wr = self.al[side][1:3]
            self.tube(self.limb(el, wr, [(a - .45, r * .55), (a, r * .72), (b - .06, r), (b, r * .97), (b - .03, r * .60)]), [col, col, trim or col, DEEP if col in (CLOTH, PALE) else DARK], self.arm(side), n)

    def hands(self, glove, skin=None, size=1.0, fingers=4):
        """A mitten of a palm and fingers in short steps, so the build can close them round the stick. skin: the fingers' colour."""
        q = self.k * size
        for side, s in (("Left", 1), ("Right", -1)):
            _, _, wr, _, U = self.al[side]
            Y = unit(V(0, 1, 0) - U * U[1])
            Z = np.cross(U, Y) * s
            w = self.arm(side)
            H = lambda u, y, z: wr + (U * u + Y * y + Z * z) * q
            box = lambda u, y0, y1, z0, z1: [H(u, y0, z0), H(u, y1, z0), H(u, y1 * .8 + y0 * .2, z1), H(u, y0 * .8 + y1 * .2, z1)]
            self.loft([box(-.03, -.038, .038, -.032, .034), box(.015, -.044, .044, -.030, .034), box(.04, -.051, .051, -.029, .032), box(.06, -.055, .055, -.028, .031),
                       box(.08, -.057, .057, -.027, .029), box(.10, -.057, .057, -.025, .027)], glove, w)
            for i in range(fingers):
                f = (i + .5) / fingers * 4 - .5
                y, wide = -.042 + .0280 * f, 4 / fingers
                ln, r = float(np.interp(f, range(4), (.092, .104, .098, .080))), float(np.interp(f, range(4), (.0160, .0165, .0160, .0145)))
                self.loft([[H(.092 + ln * t, y + a * r * m * wide, b * r * m * 1.05 - .001) for a, b in ((-1, -.8), (1, -.8), (1, .7), (0, 1.15), (-1, .7))]
                           for t, m in ((0, 1.0), (.17, 1.0), (.34, 1.02), (.51, 1.0), (.68, .96), (.85, .88), (1, .60))], skin or glove, w)
            self.loft([[H(u + a * .012, y + b * .010, z + c * .014) for a, b, c in ((1.2, 1.2, -1.2), (1.2, 1.2, 1.2), (-1.2, -1.2, 1.2), (-1.2, -1.2, -1.2))]
                       for u, y, z in ((.030, -.040, -.004), (.052, -.064, -.008), (.074, -.081, -.012), (.094, -.089, -.016))], [glove, skin or glove, skin or glove], w)

    def pauldrons(self, col, trim=None, r=.115, layers=2, spike=None):
        """Shoulder plates in layers down the arm; spike: a colour for one on top."""
        for side, s in (("Left", 1), ("Right", -1)):
            sh, el, _, U, _ = self.al[side]
            Y = V(0, 1, 0)
            Z = unit(np.cross(U, Y) * s)
            w = lambda p, side=side: {side + "Arm": .72, side + "Shoulder": .28}
            for i in reversed(range(layers)):
                c, q = sh + U * (-.030 + .062 * i) * self.k, r * (1 - .13 * i) * self.k
                rows = []
                for u, f in ((-.55, .55), (-.15, .95), (.35, 1.04), (.62, .98)):
                    rows.append([c + U * u * q + Y * math.cos(a) * f * q + Z * (math.sin(a) * f * q * .95 + .01 * self.k) for a in (-.45, .25, .95, math.pi / 2, math.pi - .95, math.pi - .25, math.pi + .45)])
                self.loft(rows, [col, col, trim or col], w)
            if spike:
                b = sh + Z * r * .85 * self.k
                self.cone(b, b + (Z * .9 + U * .45) * r * 1.1 * self.k, r * .28 * self.k, spike, w)

    def cone(self, a, b, r, col, w, n=5, bend=None):
        """A horn, spike or claw from a to its point b; bend: a middle point it goes through."""
        a, b = V(*a), V(*b)
        path = [tuple(a) + (r,), tuple(V(*bend)) + (r * .66,)] if bend is not None else [tuple(a) + (r,), tuple(a + (b - a) * .5) + (r * .58,)]
        side = (0, -1, 0) if abs(unit(b - a)[1]) < .9 else (1, 0, 0)
        self.tube(path + [tuple(b) + (r * .05,)], col, w, n, .5, side)

    # ------------------------------------------------------------ the head
    def head(self, skin=SKIN, blush=BLUSH, jaw=1.0, cheek=1.0, brow=1.0, chin=0.0, nose=1.0, nose_col=None, nose_drop=0.0, nose_wide=1.0):
        """The skull. jaw, cheek, brow: widths; chin: how far it juts (metres); nose: its length (0 none)."""
        F = [(1.450, (0, -.128), (.026, -.124), (.044, -.092), (.046, -.03), (0, .02)),
             (1.487, (0, -.150), (.044, -.139), (.082, -.092), (.088, -.02), (0, .06)),
             (1.545, (0, -.156), (.062, -.144), (.110, -.092), (.118, 0), (0, .09)),
             (1.605, (0, -.148), (.062, -.141), (.114, -.090), (.122, 0), (0, .10)),
             (1.655, (0, -.157), (.066, -.147), (.112, -.088), (.120, 0), (0, .10)),
             (1.725, (0, -.132), (.055, -.120), (.090, -.070), (.095, 0), (0, .08))]
        wide, jut = (jaw, jaw, (jaw + cheek) / 2, cheek, brow, brow), (.8, 1, .4, 0, 0, 0)
        self.face = [(r[0],) + tuple((x * w, y - chin * j * (y < -.05)) for x, y in r[1:]) for r, w, j in zip(F, wide, jut)]
        rows = [[self.h(x, y, z) for x, y in q] + [self.h(-x, y, z) for x, y in reversed(q[1:-1])] for z, *q in self.face]
        lo, hi = self.h(0, 0, 1.50)[2], self.h(0, 0, 1.585)[2]
        c0 = self.h(0, -.09, 0)[1]
        self.loft(rows, lambda f, m, n: blush if lo < m[2] < hi and .055 * self.hs < abs(m[0]) < .105 * self.hs * cheek and m[1] < c0 else skin, "Head", rough=.35)
        # the crown, so a bare or short-haired head is round
        top = [[self.h(x * f, -.026 + (y + .026) * f, z) for x, y in self.face[5][1:]] + [self.h(-x * f, -.026 + (y + .026) * f, z) for x, y in reversed(self.face[5][2:-1])] for z, f in ((1.722, 1.0), (1.752, .72), (1.768, .30))]
        self.loft(top, skin, "Head", rough=.35)
        if nose:
            o, d, w = nose * .038, nose_drop, nose_wide
            self.add([self.h(*p) for p in ((0, -.152, 1.628), (.021 * w, -.150, 1.556), (-.021 * w, -.150, 1.556), (0, -.150 - o, 1.562 - d), (0, -.150, 1.545 - d * .5))],
                     [(0, 1, 3), (0, 3, 2), (1, 4, 3), (2, 3, 4), (0, 2, 4, 1)], nose_col or skin, "Head", rough=.3)

    def on_face(self, x, z, out):
        """A point of the face (the Ranger's space), `out` in front of it."""
        zs = [r[0] for r in self.face]
        y = float(np.interp(z, zs, [np.interp(abs(x), [q[0] for q in r[1:4]], [q[1] for q in r[1:4]]) for r in self.face]))
        return self.h(x, y - out, z)

    def patch(self, outline, out, col):
        """A flat shape laid on the face, a little proud of it: warpaint, a mouth, a scar. outline: (x, z), the Ranger's space."""
        n = len(outline)
        cx, cz = (sum(p[i] for p in outline) / n for i in (0, 1))
        pts = [self.on_face(x, z, out) for x, z in outline] + [self.on_face(x, z, -.008) for x, z in outline] + [self.on_face(cx, cz, out + .0015)]
        self.add(pts, [(i, (i + 1) % n, 2 * n) for i in range(n)] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)] + [tuple(range(n, 2 * n))], col, "Head", rough=0)

    def eyes(self, iris="c07a16", brow="a94518", size=1.0, angry=0.0, white=EYE, lash="2c1712", dx=0.0, brow_big=1.0):
        """angry: the brows' inner ends down (metres, .012 is cross); dx: further apart."""
        for s in (1, -1):
            T = lambda pts: [((.054 + dx + (x - .054) * 1.16 * size) * s, 1.601 + (z - 1.601) * 1.22 * size) for x, z in pts]
            self.patch(T([(.022, 1.590), (.030, 1.612), (.052, 1.624), (.074, 1.622), (.088, 1.610), (.072, 1.588), (.046, 1.581)]), .0035, lash)
            self.patch(T([(.027, 1.592), (.036, 1.608), (.054, 1.614), (.072, 1.611), (.078, 1.602), (.068, 1.589), (.046, 1.584)]), .0065, white)
            self.patch(T([(.043, 1.600), (.047, 1.613), (.058, 1.614), (.063, 1.602), (.058, 1.587), (.047, 1.586)]), .0095, iris)
            self.patch(T([(.048, 1.600), (.053, 1.609), (.058, 1.600), (.053, 1.590)]), .0125, INK)
            if brow:
                up = .003 + .026 * (size - 1) * 1.2
                B = lambda x, z: ((x + dx) * s, z + up - angry * max(0, (.062 - x) / .042) + (.004 * brow_big if z > 1.655 else 0))
                self.patch([B(.020, 1.634), B(.024, 1.634 + .013 * brow_big), B(.062, 1.650 + .014 * brow_big), B(.096, 1.650), B(.062, 1.650)], .0110, brow)

    def mouth(self, col="a8483c", wide=1.0, smile=0.0, z=1.505):
        self.patch([(-.026 * wide, z + .003 + smile), (0, z + .006), (.026 * wide, z + .003 + smile), (.012 * wide, z - .005), (-.012 * wide, z - .005)], .0040, col)

    def tusks(self, col=BONE, x=.034, z=1.500, long=.040, r=.010):
        for s in (1, -1):
            a = self.on_face(x * s, z, -.004)
            self.cone(a, a + V(.006 * s, -.012, long) * self.hs, r * self.hs, col, "Head", 4, a + V(.004 * s, -.014, long * .5) * self.hs)

    def ears(self, kind="human", skin=SKIN, inner=BLUSH, size=1.0):
        """human, elf (long, back and up, through a hood) or goblin (big, out to the sides)."""
        for s in (1, -1):
            if kind == "human":
                c = V(.120, -.012, 1.592)
                pts = [c + V(*p) * size for p in ((0, -.022, .030), (0, .014, .034), (0, .016, -.030), (0, -.016, -.034), (.022, .010, .034), (.024, .022, .006), (.014, .008, -.028))]
                self.add([self.h(p * V(s, 1, 1)) for p in pts], [(0, 4, 5), (0, 5, 3), (3, 5, 6), (0, 1, 4), (1, 5, 4), (1, 2, 5), (2, 6, 5), (2, 3, 6), (0, 3, 2, 1)], skin, "Head", rough=.4)
                continue
            r0 = V(.108, -.010, 1.590)
            if kind == "elf":
                tip, a, b = V(.227, .085, .100), V(.117, .030, .078), V(.107, .050, .016)
                root = (V(0, -.010, .040), V(0, .030, .010), V(0, 0, -.044), V(.02, -.032, -.006))
            else:
                tip, a, b = V(.250, .055, .085), V(.120, -.004, .092), V(.105, .010, -.046)
                root = (V(0, -.010, .050), V(0, .030, .010), V(0, 0, -.054), V(.030, -.022, -.006))
            pts = [r0 + p for p in root] + [r0 + tip * size, r0 + a * size, r0 + b * size]
            self.add([self.h(p * V(s, 1, 1)) for p in pts], [(0, 5, 3), (3, 5, 4), (3, 4, 6), (3, 6, 2), (0, 1, 5), (1, 4, 5), (1, 6, 4), (1, 2, 6), (0, 3, 2, 1)],
                     lambda f, m, n: inner if f in (1, 2) else skin, "Head", rough=.5)

    def cap(self, col, z=1.62, out=1.07, tall=1.0, nape=None):
        """Hair (or a coif) close over the skull from height z at the back and sides; the face stays free with locks over it.
        nape: how low it comes behind the ears (1.50 the neck)."""
        if nape:
            half = [(.122, .004), (.112, .058), (.060, .098), (0, .110)]
            hz = (z + .03, (z + nape) / 2, nape)
            self.loft([[self.h(x * f, y * f, zz) for x, y in half] + [self.h(-x * f, y * f, zz) for x, y in reversed(half[:-1])] + [self.h(-.09, .0, zz), self.h(.09, .0, zz)]
                       for zz, f in zip(hz, (1.0, 1.0, .80))], col, "Head", rough=1.3)
        rows = []
        for t in (0, .5, 1):
            zz = z + (1.725 - z) * t
            q = [(float(np.interp(zz, [r[0] for r in self.face], [r[i][0] for r in self.face])), float(np.interp(zz, [r[0] for r in self.face], [r[i][1] for r in self.face]))) for i in range(1, 6)]
            front = -.095 if zz < 1.70 else -.135
            q = [(x * out, max(y, front) * (out if y > 0 else 1.02) + .006) for x, y in q]
            rows.append([self.h(x, y, zz) for x, y in q] + [self.h(-x, y, zz) for x, y in reversed(q[1:-1])])
        mid = rows[-1]
        c = sum(mid) / len(mid)
        for f, dz in ((.80, .036 * tall), (.36, .058 * tall)):
            rows.append([c + (p - c) * f + V(0, 0, dz * self.hs) for p in mid])
        self.loft(rows, col, "Head", rough=1.3)

    def lock(self, root, mid, tip, wide, col, w="Head"):
        """A lock of hair, a tuft or a beard's strand: a wedge, wide at the root (the Ranger's head space)."""
        r, m, t = self.h(root), self.h(mid), self.h(tip)
        wide *= self.hs
        a = unit(np.cross(t - r, V(0, -1, 0))) * wide
        if np.linalg.norm(np.cross(unit(t - r), V(0, -1, 0))) < .2:
            a = V(wide, 0, 0)
        f = V(0, -.016, 0) * self.hs
        self.add([r - a, r + a, m - a * .8, m + a * .8, r + f, m + f * 1.3, r - f, m - f * .3, t],
                 [(0, 4, 5, 2), (4, 1, 3, 5), (0, 2, 7, 6), (6, 7, 3, 1), (2, 5, 8), (5, 3, 8), (3, 7, 8), (7, 2, 8), (0, 6, 1, 4)], col, w, rough=1.3)

    def braid(self, path, col, col2=None, tie=GOLD, w=None):
        """Beads down a path of (x, y, z, r), the Ranger's head space; the last is its tuft."""
        for i, (x, y, z, r) in enumerate(path[:-1]):
            r *= self.hs
            self.gem(self.h(x, y, z), (r * 1.18, r * .92, r * 1.12), col if i % 2 else (col2 or col), w or ((lambda p: {"Head": .4, "Spine": .6}) if i == 0 else "Spine"), 6, V(.35 if i % 2 else -.35, -.1, 1))
        x, y, z, r = path[-1]
        a, b = self.h(x, y, z + .056), self.h(x, y, z + .036)
        if tie:
            self.tube([tuple(a) + (r * self.hs,), tuple(b) + (r * self.hs,)], tie, w or "Spine", 6)
        self.gem(self.h(x, y, z), (.048 * self.hs, r * .85 * self.hs, r * self.hs), col, w or "Spine", 5)

    def beard(self, col, col2=None, long=.10, wide=1.0, stache=True):
        """Strands round the jaw, `long` under the chin."""
        for i, (x, z) in enumerate(((.100, 1.560), (.082, 1.520), (.048, 1.500), (0, 1.492))):
            for s in ((1, -1) if x else (1,)):
                f = 1 - x / .16
                y = -.108 - .050 * f
                self.lock((x * s * wide, y, z + .012), (x * s * .92 * wide, y - .016, z - long * f * .5 - .012), (x * s * .62 * wide, y - .004, z - long * f - .030), .036 * wide, (col2 or col) if i % 2 else col)
        if stache:
            for s in (1, -1):
                self.lock((.004 * s, -.166, 1.536), (.036 * s, -.166, 1.522), (.074 * s, -.142, 1.490), .013, col2 or col)

    def hood(self, col=CLOTH, edge=PALE, inside="1e3f78", point=(0, .275, 1.615), size=1.0, low=0.0):
        """The Ranger's hood: a deep opening, a point hanging back. low: its brow's edge down over the eyes (metres)."""
        half = [[(.108, -.128, 1.425), (.160, -.128, 1.515), (.176, -.122, 1.620), (.118, -.150, 1.730 - low), (0, -.186, 1.786 - low * 1.3)],
                [(.138, -.020, 1.415), (.190, -.012, 1.515), (.204, -.010, 1.632), (.136, -.020, 1.756), (0, -.040, 1.800)],
                [(.120, .095, 1.415), (.164, .112, 1.510), (.172, .122, 1.620), (.108, .125, 1.725), (0, .110, 1.772)],
                [(.060, .150, 1.415), (.085, .178, 1.500), (.082, .200, 1.590), (.050, .215, 1.660), (0, .218, 1.700)]]
        half = [[(x * size, y * size, 1.6 + (z - 1.6) * size) for x, y, z in a] for a in half]
        arcs = [a + [(-x, y, z) for x, y, z in reversed(a[:-1])] for a in half]
        n, H = len(arcs[0]), self.h
        zl, zh = H(0, 0, 1.40)[2], H(0, 0, 1.50)[2]
        w = lambda p: mix({"neck": .5, "Spine": .5}, {"Head": 1.0}, step(zl, zh, p[2]))
        F = lambda i: [(i * n + j, i * n + j + 1, (i + 1) * n + j + 1, (i + 1) * n + j) for j in range(n - 1)]
        c = H(0, 0, 1.58)
        self.add([H(p) for a in arcs for p in a] + [H(point)], F(0) + F(1) + F(2) + [(3 * n + j, 3 * n + j + 1, 4 * n) for j in range(n - 1)] + [(3 * n, 4 * n, 3 * n + n - 1)], col, w, away=c)
        rim = arcs[0] + [(p[0] * .90, p[1] - .012, 1.58 + (p[2] - 1.58) * .93) for p in arcs[0]] + [(p[0] * .86, p[1] + .03, 1.58 + (p[2] - 1.58) * .88) for p in arcs[0]] + \
            [(p[0] * .86, .02, 1.58 + (p[2] - 1.58) * .86) for p in arcs[0]]
        rim = [H(p) for p in rim]
        self.add(rim, F(0), edge, w, away=H(0, .3, 1.58))
        self.add(rim, F(1) + F(2), inside, w, away=H(0, .1, 1.58))

    def hat(self, rows, col, brim=None, brim_col=None, n=9, turn=.5):
        """A hat from the brow up: rows (x, y, z, rx, ry), the Ranger's head space; brim (z, out[, droop at the sides])."""
        self.loft([[self.h(p) for p in ring((x, y, z), (1, 0, 0), (0, 1, 0), rx, ry, n, turn)] for x, y, z, rx, ry in rows], col, "Head")
        if brim:
            x, y, z, rx, ry = rows[0]
            bz, out, droop = brim[0], brim[1], brim[2] if len(brim) > 2 else 0
            up = lambda r, f, dz: [self.h(p + V(0, 0, dz - droop * f * abs(p[0] - x) / (rx + out))) for p in ring((x, y, bz), (1, 0, 0), (0, 1, 0), rx + out * f, ry + out * f, n, turn)]
            self.loft([up(0, 0, .012), up(0, 1, .006), up(0, 1, -.008), up(0, 0, -.010)], brim_col or (col if isinstance(col, str) else col[0]), "Head")

    def done(self):
        self.on_rig(self.source, self.look + "_lowpoly_anims")


# ================================================================ sticks
class Stick(Low):
    """A low-poly stick on an original's plan: it stands on its blade, z up, the shaft at x 0, the blade bending toward +x, thin in y; `like`
    names the stick in assets/sticks whose landmarks (where the hands go, where the blade bends) it keeps.

        K = Stick("realm_monk", like="realm_monk_stick")
        K.shaft([(z, half-width[, half-depth[, x]]) ...], col); K.wrap(z0, z1, r, col); K.blade(slab, col); K.done()

    Colour TEAM is the team's own in the game (tape, cloth, a grip): use it for what is blue on the Realm's."""

    def __init__(self, look, like, seed=5):
        super().__init__(look + "_lowpoly_stick", seed)
        for o in list(bpy.data.objects):
            bpy.data.objects.remove(o, do_unlink=True)
        bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "sticks", like + ".glb"))
        self.marks = {k: float(o[k]) for o in bpy.data.objects for k in o.keys() if k.startswith("fb_")}

    def shaft(self, rows, col, n=6):
        """Rows (z, half-width, half-depth, x) from top to bottom or back; the last two may be left out."""
        self.tube([(r[3] if len(r) > 3 else 0, 0, r[0], (r[2] if len(r) > 2 else r[1]) * 1.15, r[1] * 1.15) for r in rows], col, NONE, n, 0)

    def wrap(self, z0, z1, r, col, x=0.0):
        self.shaft([(z0, r, r, x), (z1, r, r, x)], col)

    def blade(self, slab, col):
        """Rows (x, bottom, top, half-thickness) from the heel out."""
        self.loft([[V(x, -t, lo), V(x, t, lo), V(x, t * 1.15, (lo + hi) / 2), V(x, t, hi), V(x, -t, hi), V(x, -t * 1.15, (lo + hi) / 2)] for x, lo, hi, t in slab], col, NONE)

    def tape(self, slab, col, proud=.002):
        self.loft([[V(x, -t - proud, lo - .0005), V(x, t + proud, lo - .0005), V(x, t + proud, hi + proud), V(x, -t - proud, hi + proud)] for x, lo, hi, t in slab], col, NONE)

    def leaf(self, a, b, wide, col, thick=.013):
        """A flat pointed piece from a to b (x, z), or (x, y, z)."""
        a, b = (V(p[0], 0, p[1]) if len(p) == 2 else V(*p) for p in (a, b))
        s = unit(np.cross(b - a, V(0, 1, 0))) * wide
        self.add([a - s, a + V(0, -thick, 0), a + s, a + V(0, thick, 0), b], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (0, 1, 2, 3)], col, NONE)

    def lay(self, slab, lie=0, long=.175, tall=.074, at=(0, .02)):
        """From here on the pieces go on a blade laid out flat along the ice (#512), drawn in the coordinates of `slab` (rows as blade()'s):
        its bottom edge straight on the ice from the heel to the toe, for a shaft `lie` degrees off the ice. lay(None): the shaft again,
        and end(z): the shaft no lower than z, inside the blade."""
        self._lay = None if slab is None else ([np.array(c) for c in zip(*slab)], math.radians(lie), long, tall)
        self._heel = at          # (x, z): where the shaft's line meets the ice

    def _on_ice(self, p):
        (x, lo, hi, _), lie, long, tall = self._lay
        f = (p[0] - x[0]) / (x[-1] - x[0])
        v = (p[2] - np.interp(p[0], x, lo)) / (np.interp(p[0], x, hi) - np.interp(p[0], x, lo))
        s = -.060 + f * (long + .060)
        rows = (-.060, -.025, .020, long * .62, long * .90, long)
        low = np.interp(s, rows, (.018, .002, 0, 0, .002, .014))
        top = np.interp(s, rows, (tall + .014, tall + .008, tall, tall * .92, tall * .84, tall * .62))
        h = low + v * (top - low)
        return V(self._heel[0] + s * math.sin(lie) + h * math.cos(lie), p[1], self._heel[1] - s * math.cos(lie) + h * math.sin(lie))

    def end(self, z):
        self._cut = z

    def add(self, pts, *a, **k):
        if getattr(self, "_lay", None):
            pts = [self._on_ice(p) for p in pts]
        elif getattr(self, "_cut", None) is not None:       # (the shaft ends inside the blade)
            pts = [V(p[0], p[1], max(p[2], self._cut)) for p in pts]
        return super().add(pts, *a, **k)

    def done(self):
        self.stick(self.look_name(), self.marks)

    def look_name(self):
        return self.name


NONE = lambda p: {}
