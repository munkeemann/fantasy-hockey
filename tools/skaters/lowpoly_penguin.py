"""The two penguins the Druids turn into, low poly (#503): what they share, one bird in two sets of colours. The dress (crown, scarf or
rags) is each one's own: make_realm_penguin_lowpoly.py, make_greenskins_penguin_lowpoly.py. How: lowpoly_people.py, lowpoly_round.py.

    P = Penguin("realm_penguin", back=..., back2=..., white=..., grey=...); P.bird(...); ...; P.done()
"""
from lowpoly_round import *

# the bird's slices, round the middle of its back: z, half-width, front, behind
EGG = [(.200, .150, .130, .160), (.250, .225, .200, .215), (.340, .280, .262, .245), (.450, .302, .300, .240), (.560, .302, .312, .226), (.670, .286, .302, .214), (.780, .258, .284, .200), (.880, .226, .262, .184),
       (.960, .190, .240, .168), (1.030, .206, .248, .166), (1.100, .212, .244, .164), (1.165, .195, .222, .150), (1.220, .152, .176, .120), (1.262, .088, .104, .070), (1.280, .030, .036, .026)]


class Penguin(Round):
    def __init__(self, look, back, back2, white, grey, lean=0.0):
        """lean: how far its slices sit behind the spine (metres)."""
        J = joints(look + "_anims")
        ys = [J[n][1] for n in ("Hips", "Spine02", "Spine01", "Spine", "neck", "Head")]
        zs = [J[n][2] for n in ("Hips", "Spine02", "Spine01", "Spine", "neck", "Head")]
        body = [r + (float(np.interp(r[0], zs + [1.24], ys + [ys[-1] - .02])) + lean,) for r in EGG]
        super().__init__(look, look, body, p=2.1, drape=(.44, .24, .45, .3))
        self.back, self.back2, self.white, self.grey = back, back2, white, grey

    def bird(self, iris, brow, beak="e8842c", beak2="c9651c", foot="e08a34", bib=1.0, tail="4a4038"):
        P, N, J = self, 18, self.J
        zs = [r[0] for r in self.body]
        wide = lambda z: float(np.interp(z, (.20, .30, .50, .80, .92, .965), (.5, .95, 1.12, .95, .70, .0))) * bib

        def col(f, m, n):
            b, i = f // N, f % N
            if b >= len(zs) - 1:
                return P.back
            z = (zs[b] + zs[b + 1]) / 2
            a = abs((i + .5) * 2 * PI / N if i < N / 2 else (i + .5) * 2 * PI / N - 2 * PI)
            if a < wide(z):
                return P.grey if b < 2 or a > wide(z) - .28 else P.white
            return P.back2 if (b + i) % 2 else P.back
        P.loft([[P.out(i * 2 * PI / N, z) for i in range(N)] for z in zs], col, P.drape, rough=1.1)
        # legs, and feet of three toes
        for side, s in (("Left", 1), ("Right", -1)):
            th, kn, an, to = (J[side + n] for n in ("UpLeg", "Leg", "Foot", "ToeBase"))
            w = P.leg(side)
            c = V((kn[0] + an[0]) / 2, an[1], 0)
            P.tube([tuple(V(kn[0] * .80, (th[1] + an[1]) / 2, .335)) + (.100,), tuple(V(an[0], an[1], .235)) + (.098,), tuple(V(an[0], an[1], .165)) + (.075,)], P.grey, w, 8)
            P.tube([(an[0], an[1], .180, .054), (an[0], an[1], .110, .050), (an[0], an[1] - .010, .030, .062)], foot, w, 7)
            d = unit(V(to[0] - an[0], min(to[1] - an[1], -.05) * 1.25, 0))
            x = V(d[1], -d[0], 0) * -1
            o = V(an[0], an[1], 0)
            for t in (-1, 0, 1):
                e = unit(d + x * t * .50)
                side_ = np.cross(e, V(0, 0, 1))
                L = .168 if t == 0 else .150
                rows = [[o + e * u + side_ * h * q + V(0, 0, z) for h, z in ((-1, 0), (1, 0), (.8, zt * .7), (0, zt), (-.8, zt * .7))] for u, q, zt in ((-.02, .036, .080), (.06, .036, .072), (L * .72, .034, .054), (L, .024, .036))]
                P.loft(rows, foot, w)
                P.cone(o + e * (L - .012) + V(0, 0, .018), o + e * (L + .042) + V(0, 0, .006), .015, "3a2c24", w, 4)
            web = [o + unit(d + x * t) * u for t, u in ((-.50, .125), (0, .128), (.50, .125))]
            P.add([o + V(0, 0, .040)] + [p + V(0, 0, .030) for p in web] + [o] + web, [(0, 1, 2), (0, 2, 3), (4, 5, 6), (4, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], beak2, w)
            P.cone(o + V(0, .02, .03), o - d * .085 + V(0, 0, .016), .028, foot, w, 5)
        # the flippers: flat and long, in short steps past the wrist, so the build can close them round a stick
        for side, s in (("Left", 1), ("Right", -1)):
            sh, el, wr, u1, u2 = P.al[side]
            path = [(sh - V(.070 * s, 0, .015), .050, .070), (sh, .052, .092), (sh + (el - sh) * .55, .044, .098), (el, .038, .094), (el + (wr - el) * .5, .032, .084), (wr - u2 * .012, .028, .072)]
            path += [(wr + u2 * t + V(0, .010 * t / .2, 0), h, q) for t, h, q in ((.020, .026, .068), (.045, .025, .064), (.070, .024, .060), (.095, .022, .056), (.120, .020, .050), (.145, .018, .043), (.170, .015, .034), (.195, .011, .022), (.212, .006, .009))]
            rows = []
            for i, (c, h, q) in enumerate(path):                 # (its leading edge up, so it shows from the front; flat at the hand)
                d = unit(path[min(i + 1, len(path) - 1)][0] - path[max(i - 1, 0)][0])
                Y = unit(V(0, 1, 0) - d * d[1])
                Z = np.cross(d, Y) * s
                Z = Z if Z[2] > 0 else -Z
                t = (.75, .75, .75, .70, .55, .35, .20, .10)[min(i, 7)] * (i < 8)
                Y, Z = Y * math.cos(t) - Z * math.sin(t), Z * math.cos(t) + Y * math.sin(t)
                rows.append([c + Y * a * q + Z * b * h for a, b in ((-1, -.1), (-.45, .95), (.4, .85), (1, .1), (.45, -.75), (-.45, -.85))])
            P.loft(rows, lambda f, m, n: P.grey if f % 6 in (3, 4) and f < 6 * 14 else (P.back2 if (f // 6) % 2 else P.back), P.arm(side))
        # the tail's stub
        for x in (-.075, 0, .075):
            a = P.front(x, .300, -.03, back=True)
            P.leaf(a, a + V(x * .7, .125, -.135), .050, tail, "Hips", (0, .7, .7), .018, .6)
        # the face: angry eyes, the beak
        for s in (1, -1):
            E = lambda q: [(x * s, z) for x, z in q]
            P.decal(E([(.036, 1.083), (.060, 1.116), (.118, 1.140), (.134, 1.108), (.112, 1.070), (.064, 1.060)]), .004, "1d1a1c")
            P.decal(E([(.048, 1.084), (.066, 1.106), (.112, 1.126), (.122, 1.106), (.105, 1.078), (.068, 1.070)]), .008, "f7efe0")
            P.decal(E([(.062, 1.090), (.072, 1.108), (.094, 1.117), (.102, 1.096), (.092, 1.076), (.072, 1.074)]), .012, iris)
            P.decal(E([(.073, 1.093), (.083, 1.108), (.092, 1.095), (.083, 1.080)]), .016, INK)
        c = P.front(0, 1.060)
        ry = lambda x, y, z: V(x, c[1] + y, 1.060 + z)
        P.add([ry(-.062, .030, .012), ry(-.034, .010, .062), ry(0, -.004, .076), ry(.034, .010, .062), ry(.062, .030, .012), ry(-.026, -.078, .010), ry(0, -.074, .046), ry(.026, -.078, .010), ry(0, -.158, -.034), ry(0, -.060, -.004), ry(0, .05, .02)],
              [(0, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4), (5, 8, 6), (6, 8, 7), (0, 9, 5), (5, 9, 8), (9, 7, 8), (9, 4, 7), (0, 1, 10), (1, 2, 10), (2, 3, 10), (3, 4, 10), (0, 10, 9), (10, 4, 9)], beak, "Head")
        P.add([ry(-.050, .024, .006), ry(.050, .024, .006), ry(0, -.092, -.024), ry(0, .010, -.042), ry(0, .04, 0)], [(0, 1, 2), (0, 2, 3), (2, 1, 3), (0, 3, 4), (3, 1, 4), (0, 4, 1)], beak2, "Head")
        # the brows: long feathers from the beak's root, back and up
        for s in (1, -1):
            pts = [P.front(x * s, z, .012) for x, z in ((.030, 1.112), (.075, 1.138), (.125, 1.160))]
            P.tube([tuple(p) + (r, r * .8) for p, r in zip(pts, (.010, .019, .017))] + [(.215 * s, pts[2][1] + .035, 1.182, .012), (.300 * s, pts[2][1] + .075, 1.215, .003)], brow, "Head", 5, .5, (0, 0, 1))

    def crest(self, tufts, w="Head"):
        """Feathers at the sides of the crown: rows (x, y, z, dx, dy, dz, wide, colour), y from the head's middle."""
        y0 = self.J["Head"][1]
        for x, y, z, dx, dy, dz, wide, col in tufts:
            for s in (1, -1):
                a = V(x * s, y0 + y, z)
                self.leaf(a, a + V(dx * s, dy, dz), wide, col, w, (.2 * s, -.8, .5), .012, .35)

    def antlers(self, col, col2, y=-.03, k=1.0):
        y0 = self.J["Head"][1] + y
        for s in (1, -1):
            q = lambda x, yy, z, r: ((.070 + x * k) * s, y0 + (yy + z * .38) * k, 1.215 + z * k, r)
            self.tube([q(0, 0, -.02, .020), q(.028, 0, .060, .018), (q(.075, .010, .120, .015)), q(.090, .020, .185, .012), q(.072, .010, .262, .004)], [col2, col, col, col], "Head", 6)
            for a, b, c in ((q(.030, 0, .066, .013), q(.030, -.045, .105, .010), q(.016, -.062, .145, .003)), (q(.072, .010, .118, .013), q(.122, .004, .150, .010), q(.150, -.004, .205, .003)), (q(.088, .020, .180, .010), q(.118, .024, .215, .007), q(.128, .024, .255, .002))):
                self.tube([a, b, c], col, "Head", 5)

    def crown(self, leaves, cols, twig=None, z=1.185):
        """Leaves round the brow, one big in front."""
        N = leaves
        for i in range(N):
            a = 2 * PI * i / N
            q = self.out(a, z, -.012)
            o = unit(V(math.sin(a), -math.cos(a), 0))
            big = i == 0
            self.leaf(q, q + o * (.030 if big else .060) + V(0, 0, .135 if big else (.085 if i % 2 else .060)), .052 if big else .040, cols[i % len(cols)], "Head", o + V(0, 0, .3), .012, .45)
        if twig:
            self.band(z - .008, .017, .014, twig, "Head", 12)
