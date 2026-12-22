"""The Greenskins' Bulwark (#469), modelled in code after the owner's pick, docs/concept/bulwark_greenskins.jpg: a fat old
goblin warlock, his belly bare, in a torn orange robe and a patched pointed hat with a skull at its tip, moss on his
shoulders, a long grey beard. How and the flags: body_kit.py.

    blender -b --factory-startup --python tools/skaters/make_greenskins_bulwark.py -- [--preview <dir>] [--draft]
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from body_kit import *

J = Joints(hips=(0, 0, .98), spine2=(0, 0, 1.10), spine1=(0, 0, 1.24), spine=(0, 0, 1.39), neck=(0, -.02, 1.61),
           head=(0, -.03, 1.70), top=(0, -.03, 2.03), shoulder=(.34, .02, 1.52), elbow=(.616, .035, 1.305),
           wrist=(.94, .015, 1.05), thigh=(.18, 0, .88), knee=(.22, -.03, .52), ankle=(.24, .02, .16), toe=(.26, -.11, .075),
           face_y=-.22)
FORE = unit(J.wrist - J.elbow)
CUFF = J.wrist - FORE * .02
SKIN, SKIN2, PALE = "8b9560", "6c7848", "b3b88a"
RUST, RUST2, UMBER, MOSS, MOSS2, HEMP = "bf571f", "933f18", "74603c", "727632", "4f5626", "b79a63"

BELLY = Lathe([(.86, .36, .33, .30), (.93, .43, .43, .325), (1.03, .505, .545, .345), (1.16, .535, .590, .355), (1.29, .515, .540, .35),
               (1.41, .460, .445, .33), (1.52, .375, .335, .30), (1.61, .24, .215, .22), (1.68, .14, .15, .16)], p=2.15)
SKIRT = Lathe([(.30, .50, .44, .44), (.45, .47, .42, .41), (.65, .445, .405, .375), (.84, .43, .40, .345), (.96, .435, .425, .335),
               (1.03, .44, .43, .335)], p=2.15)
SLEEVE = curve([(.18, .02, 1.49, .19), (.34, .02, 1.49, .178), (.48, .03, 1.40, .155), (.616, .035, 1.295, .150), (.78, .025, 1.165, .158),
                tuple(CUFF) + (.170,)], 5)


def cuff_t(Q):
    return dot(CUFF - Q, FORE)


def around(P):
    return np.arctan2(P[:, 0], -P[:, 1])


# ---------------------------------------------------------------- the bare belly and chest
def belly(P):
    Q = sym(P)
    z = P[:, 2]
    d = BELLY(P, .03)
    d = d + .007 * np.exp(-((z - 1.02 - .30 * P[:, 0] ** 2) / .014) ** 2) * step(.42, .2, Q[:, 0])
    d = smax(d, -ell(P, (.0, -.600, 1.085), (.034, .034, .014)), .022)                               # the navel
    d = d - .004 * noise(P, 9, 4)
    back = step(-.02, .10, P[:, 1])            # (its back is under the coat)
    d = smax(d, (np.abs(around(P)) - gap(z) - .22) * np.maximum(np.hypot(P[:, 0], P[:, 1]), .1), .02)     # (nor far in under its edges)
    return smax(d + .03 * back, P[:, 1] - .20, .02)


def skin(c, dark=1.0):
    P = c.P
    col = mix(hexc(SKIN), hexc(SKIN2), step(-.35, .7, fbm(P, 8, 3, 21)))
    col = mix(col, hexc("9aa35c"), .5 * step(.1, .6, fbm(P, 17, 2, 25)))
    spots = step(.42, .60, noise(P, 34, 27))
    return mix(col, hexc("5b6e36"), .35 * spots * dark)


def paint_belly(c):
    P = c.P
    col = skin(c)
    front = step(-.30, -.56, P[:, 1])
    col = mix(col, hexc(PALE), .62 * front)
    q = sym(P)
    crease = np.exp(-((P[:, 2] - 1.375 - .5 * (q[:, 0] - .24) ** 2) / .009) ** 2) * step(.12, .20, q[:, 0]) * step(.36, .28, q[:, 0]) * front
    col = mix(col, hexc("6f7a48"), .28 * crease)                     # a plain chest: a faint fold where the belly starts
    nav = np.exp(-(((P - V(0, -.59, 1.085)) / V(.034, .05, .016)) ** 2).sum(1))
    return mix(col, hexc("4a5a2a"), .7 * nav)


# ---------------------------------------------------------------- the torn robe
def gap(z):
    """How far round from the front (radians) the open coat's edge is, at each height."""
    return np.interp(z, (.90, 1.10, 1.30, 1.45, 1.58, 1.70), (.92, 1.06, 1.02, .86, .62, .45)).astype(F32)


def coat_solid(P):
    Q = sym(P)
    d = BELLY.side(P) - .022
    k = cuff_t(Q)
    s = tube(Q, SLEEVE)
    drop = cap(Q, J.elbow + V(.02, .01, -.05), CUFF + V(-.03, .01, -.150), .125, .125)      # the wide sleeve hangs
    s = smin(s, drop, .07)
    wr = np.sin(k * 36 + 3.2 * noise(Q, 6, 11) + 6 * Q[:, 1] + 6 * Q[:, 2]) * step(.60, .42, k) * step(.02, .10, k)
    s = s - .010 * wr * (.6 + .4 * noise(Q, 5, 12))
    return d, s, k


def coat(P):
    Q = sym(P)
    d, s, k = coat_solid(P)
    a = np.abs(around(P))
    z = P[:, 2]
    edge = (gap(z) + .035 * np.sin(z * 31) + .02 * np.sin(z * 67) - a) * np.maximum(np.hypot(P[:, 0], P[:, 1]), .1)
    d = smax(np.abs(d - .006 * np.sin(a * 17 + 3 * noise(P, 5, 8))) - .014, edge, .010)
    d = smax(smax(d, z - 1.66, .01), .97 - z, .01)
    ang = np.arctan2(Q[:, 1] - CUFF[1], dot(Q - CUFF, np.cross(FORE, V(0, 1, 0))))
    s = smax(s, -(k - .055 * rag(ang / (2 * math.pi), 9, 1.0)), .008)
    s = smax(s, -np.maximum(s + .022, k - .13), .007)
    s = smax(s, .10 - Q[:, 0], .02)
    return smin(d, s, .05)


def cloth(P, seed=0):
    col = mix(hexc(RUST), hexc(RUST2), step(-.35, .6, fbm(P, (7, 7, 4), 3, 31 + seed)))
    return mix(col, hexc("d27434"), .4 * step(.15, .6, fbm(P, (13, 13, 6), 2, 35 + seed)))


def paint_coat(c):
    P, Q = c.P, sym(c.P)
    d, s, k = coat_solid(P)
    col = cloth(P)
    col = mix(col, hexc("7a2f14"), .55 * step(.14, .0, k) * (Q[:, 0] > .5))                # grubby cuffs
    col = mix(col, hexc("6a7530"), .5 * step(.25, .6, fbm(P, 9, 3, 41)) * step(.2, .0, k) * (Q[:, 0] > .5))
    inner = (s < -.012) * (k < .12) * (Q[:, 0] > .5)
    return mix(col, hexc("4a2012"), inner * 1.0)


PANELS = 11


def panel(a, z):
    """The skirt's hanging strips: -> (which one, how far to its seam in turns of a strip)."""
    x = a / (2 * math.pi) * PANELS + .22 * np.sin(z * 5 + a) + .5
    i = np.floor(x)
    return i, np.minimum(x - i, i + 1 - x)


def hem(a, i):
    return .33 + .055 * np.sin(i * 2.4 + 1) + .10 * rag(a / (2 * math.pi), 26, 3.0)


def skirt(P):
    z = P[:, 2]
    a = around(P)
    i, e = panel(a, z)
    low = step(.95, .45, z)
    lift = (.012 * np.sin(i * 4.1) + .008) * step(.0, .10, e) - .014 * step(.09, .0, e) * low
    d = SKIRT.side(P) - lift - .012 * low * folds(a, 15, 1.4, 1.1)
    h = hem(a, i)
    d = smax(d, (h - z) * .6, .008)
    d = smax(d, z - 1.02, .02)
    return smax(d, -smax(SKIRT.side(P) + .030, z - .60, .03), .010)


def paint_skirt(c):
    P, z = c.P, c.P[:, 2]
    a = around(P)
    i, e = panel(a, z)
    kind = np.mod(i * 7 + 3, 5)
    col = cloth(P, 3)
    brown = mix(hexc(UMBER), hexc("574527"), step(-.4, .6, fbm(P, (9, 9, 5), 3, 51)))
    col = mix(col, brown, ((kind == 1) | (kind == 3)) * 1.0)
    moss = mix(hexc(MOSS), hexc(MOSS2), step(-.4, .5, fbm(P, 16, 3, 55)))
    col = mix(col, moss, step(.02, .25, fbm(P, (8, 8, 6), 3, 57) + 1.4 * (z - .93)) * .9)
    u = a * .42
    for cu, cv, w, h, g, t in ((-.12, .74, .062, .075, 12, "5c4a2a"), (.40, .62, .055, .06, -14, "8c5a26"), (-.62, .66, .06, .07, 8, "6e7a34"), (1.05, .7, .07, .06, 10, "5c4a2a"),
                               (-1.1, .6, .06, .06, -8, "9a4a1c")):
        d, st = patch(u, z, cu, cv, w, h, g)
        col = mix(col, hexc(t) * (.9 + .15 * noise(P, 40, 59))[:, None], step(.002, -.002, d))
        col = mix(col, hexc("2e2216"), .75 * np.maximum(st, step(.0035, .001, np.abs(d))))
    hm = z - hem(a, i)
    col = mix(col, hexc("4d2412"), .5 * step(.07, .0, hm))
    return mix(col, hexc("30180e"), 1.0 * (SKIRT.side(P) < -.018) * (z < .60))


def w_robe(P):
    z = P[:, 2]
    body = blend(J.torso(P, .12), J.skirt(P, .94, .60, .94, .5), step(1.04, .90, z))
    w, on_ = J.arm(P, .32, -.09, .10)
    return blend(body, w, on_)


# ---------------------------------------------------------------- the mantle: a torn collar and moss on the shoulders
def mantle(P):
    Q = sym(P)
    d, s, k = coat_solid(P)
    x, z = Q[:, 0], P[:, 2]
    a = np.abs(around(P))
    b = smin(smax(BELLY.side(P) - .022, z - 1.66, .05), smax(s, .10 - x, .02), .06)
    t = (Q - J.shoulder) @ unit(J.wrist - J.shoulder)
    mossy = step(.24, .30, x)
    b = b - .034 - .016 * mossy - (.013 * noise(P, 20, 61) + .005 * noise(P, 45, 62)) * mossy - .005 * noise(P, 12, 63)
    d = np.abs(b) - .014
    teeth = rag(P[:, 0] + .6 * P[:, 1], 11, 2.0)
    low = np.where(P[:, 1] < 0, 1.505 - .10 * step(.05, .22, x), 1.40) - .06 * teeth
    d = smax(d, low - z, .010)
    d = smax(d, t - .10 - .05 * rag(P[:, 1], 14, 4.0), .010)
    front = (.52 - a) * np.maximum(np.hypot(P[:, 0], P[:, 1]), .12)
    d = smax(d, front, .012)
    collar = smax(np.abs(ell(P, (0, .02, 1.70), (.225, .215, .20)) + .0) - .014, np.maximum(z - 1.765 - .02 * np.sin(P[:, 0] * 30), 1.60 - z), .01)
    collar = smax(collar, (.75 - a) * .2, .01)
    return smin(d, collar, .02)


def paint_mantle(c):
    P, x = c.P, np.abs(c.P[:, 0])
    col = cloth(P, 7)
    moss = mix(hexc(MOSS), hexc(MOSS2), step(-.3, .5, fbm(P, 15, 3, 65)))
    moss = mix(moss, hexc("8f9248"), .45 * step(.2, .6, noise(P, 32, 66)))
    m = step(.235, .275, x + .03 * noise(P, 14, 67))
    col = mix(col, moss, m)
    return mix(col, moss, .8 * step(.30, .5, fbm(P, 10, 3, 68)) * (1 - m))


# ---------------------------------------------------------------- rope belt, its hanging ends, a wooden bead
ROPE = curve([(math.sin(t) * .475, (-.470 if math.cos(t) > 0 else -.375) * math.cos(t), .955 - .018 * math.cos(t), .019) for t in np.linspace(0, 2 * math.pi, 25)], 3)
ROPE2 = ROPE + V(0, 0, 0, 0)
ROPE2[:, 2] += .036 + .010 * np.sin(np.linspace(0, 12, len(ROPE2)))
ENDS = [curve([(-.13, -.485, .96, .018), (-.15, -.505, .86, .017), (-.145, -.500, .74, .017), (-.155, -.500, .64, .020)], 5),
        curve([(-.12, -.488, .97, .018), (-.085, -.515, .88, .017), (-.075, -.505, .77, .017), (-.08, -.503, .69, .020)], 5)]


def rope(P):
    ds = []
    for l, turns in ((ROPE, 120), (ROPE2, 120), (ENDS[0], 14), (ENDS[1], 12)):
        d, t = tube(P, l, want_t=True)
        ds.append((d, t, turns))
    a = around(P)
    lay = lambda t, n, q: .0045 * np.abs(np.sin(t * n * math.pi + q))
    out = ds[0][0] - lay(ds[0][1], 62, P[:, 2] * 80)
    out = np.minimum(out, ds[1][0] - lay(ds[1][1], 62, P[:, 2] * 80))
    for d, t, n in ds[2:]:
        out = np.minimum(out, d - lay(t, n, P[:, 0] * 80))
    out = smin(out, ell(P, (-.125, -.495, .965), (.042, .034, .036)) - .004 * np.sin(P[:, 0] * 150 + P[:, 2] * 150), .01)
    for x, z in ((-.155, .640), (-.08, .690)):                                                   # knots and frayed ends
        out = smin(out, ell(P, (x, -.502, z), (.027, .025, .022)), .008)
        out = smin(out, cap(P, (x, -.502, z - .015), (x - .004, -.500, z - .075), .016, .024) - .004 * np.sin(P[:, 0] * 420), .006)
    return np.minimum(out, ell(P, (.235, -.455, .975), (.040, .036, .034)))


def paint_rope(c):
    P = c.P
    col = mix(hexc(HEMP), hexc("8f7443"), step(-.3, .6, fbm(P, 30, 2, 71)))
    col = mix(col, hexc("5f4a28"), .6 * np.clip(c.cave * 1.5, 0, 1))
    bead = ell(P, (.235, -.455, .975), (.040, .036, .034)) < .004
    return mix(col, mix(hexc("9a5228"), hexc("6d3518"), step(-.3, .3, np.sin(P[:, 2] * 260))), bead * 1.0)


# ---------------------------------------------------------------- the hat
HAT = curve([(0, .005, 1.985, .178), (0, .015, 2.07, .150), (.020, .03, 2.155, .118), (.058, .04, 2.235, .088), (.115, .035, 2.292, .066),
             (.185, .015, 2.295, .050), (.238, -.005, 2.235, .036), (.262, -.02, 2.155, .024), (.272, -.03, 2.11, .012)], 6)
TILT = turn(-10, 6, 0)
BRIM = (0, .0, 2.012)
SKULL = V(.278, -.045, 2.062)


def brim_h(rho, a):
    return .010 - .34 * rho ** 2 + rho * .14 * np.cos(2 * a + .4) * step(.1, .38, rho) + .020 * np.sin(5 * a + 1) * step(.18, .40, rho)


def brim_r(a):
    return .405 + .018 * np.sin(2 * a + 1) - .045 * rag(a / (2 * math.pi), 17, 5.0)


def slope(P):
    """Height along the hat, from the plane of its tilted brim."""
    return P[:, 2] + .10 * P[:, 0] + .176 * P[:, 1]


def hat(P):
    d, t = tube(P, HAT, want_t=True)
    for at, deep in ((.30, .012), (.43, .018), (.56, .014), (.72, .010)):
        d = d + deep * np.exp(-((t - at - .03 * noise(P, 6, 2)) / .026) ** 2)
    d = d - .010 * noise(P, (8, 8, 11), 8) * step(.9, .6, t)
    z = slope(P)
    d = smax(d, 1.985 - z, .01)
    top = 2.085 - .045 * rag(around(P) / (2 * math.pi), 11, 1.5)
    d = smin(d, smax(d - .012 - .004 * noise(P, 30, 9), np.maximum(z - top, 2.0 - z), .008), .003)       # a mossy rag round it
    for h in (2.038, 2.060):
        d = smin(d, np.hypot(z - h, np.hypot(P[:, 0], P[:, 1] - .01) - np.interp(z, (2.0, 2.09), (.196, .168))) - .010 - .003 * np.sin(around(P) * 60 + z * 200), .004)
    b = disc(P, BRIM, TILT, brim_r, brim_h, .0125)
    return smin(d, b, .025)


def paint_hat(c):
    P = c.P
    col = cloth(P, 11)
    z = slope(P)
    a = around(P)
    rho = np.hypot(P[:, 0], P[:, 1])
    moss = mix(hexc(MOSS), hexc(MOSS2), step(-.3, .5, fbm(P, 24, 3, 75)))
    top = 2.085 - .045 * rag(a / (2 * math.pi), 11, 1.5)
    col = mix(col, moss, (z < top + .003) * (z > 2.0) * (rho < .222))
    for h in (2.038, 2.060):
        col = mix(col, hexc(HEMP), step(.013, .010, np.abs(z - h)) * (rho < .222))
    u = a * .13
    for cu, cv, w, h, g, t in ((-.085, 2.150, .036, .045, 10, "6a5a34"), (.075, 2.245, .042, .030, 25, MOSS), (.30, 2.16, .045, .04, -10, "7a4a22"), (-.36, 2.17, .04, .04, 5, MOSS2)):
        d, st = patch(u, P[:, 2], cu, cv, w, h, g)
        up = P[:, 2] > 2.09
        col = mix(col, hexc(t) * (.92 + .15 * noise(P, 40, 79))[:, None], step(.002, -.002, d) * up)
        col = mix(col, hexc("2e2216"), .75 * np.maximum(st, step(.0035, .001, np.abs(d))) * up)
    q = (P - V(*BRIM)) @ TILT
    r2, a2 = np.hypot(q[:, 0], q[:, 1]), np.arctan2(q[:, 0], -q[:, 1])
    onb = (r2 > .205) * (np.abs(q[:, 2] - brim_h(r2, a2)) < .03)
    col = mix(col, hexc("6a2c14"), .55 * onb * step(.04, .005, brim_r(a2) - r2))
    return mix(col, hexc("6e3015"), .7 * onb * step(.1, -.3, c.D[:, 2]))


def skull(P):
    c = SKULL
    Q = P.copy()
    Q[:, 0] = c[0] + np.abs(P[:, 0] - c[0])
    d = ell(Q, c, (.042, .046, .040))
    d = smin(d, ell(Q, c + V(.014, -.022, -.034), (.018, .022, .022)), .014)
    d = smax(d, -ell(Q, c + V(.0175, -.043, -.006), (.0125, .016, .012)), .004)
    d = smax(d, -ell(Q, c + V(0, -.046, -.022), (.005, .012, .008)), .003)
    d = smax(d, -smax(np.abs(np.mod(Q[:, 0] - c[0] + .005, .010) - .005) - .0012, np.abs(P[:, 2] - c[2] + .050) - .010, .001), .002)
    return smin(d, cap(P, c + V(-.004, .01, .035), c + V(-.006, .015, .06), .009), .006)


def paint_skull(c):
    col = mix(hexc("e6dcbb"), hexc("bfae82"), step(-.3, .6, fbm(c.P, 40, 2, 81)))
    return mix(col, hexc("2c2418"), np.clip(c.cave * 1.8, 0, 1) * .85)


# ---------------------------------------------------------------- the face
EYE = V(.064, -.166, 1.893)
ER = .029


def face(P):
    Q = sym(P)
    d = ell(Q, (0, 0, 1.86), (.158, .170, .215))
    d = smin(d, ell(Q, (.100, -.115, 1.835), (.052, .055, .042)), .03)                 # cheekbones
    d = smin(d, ell(Q, (.085, -.120, 1.755), (.065, .055, .055)), .035)                # jowls
    d = smin(d, ell(Q, (0, -.145, 1.700), (.060, .050, .045)), .03)                    # the chin
    d = smin(d, cap(Q, (.030, -.178, 1.930), (.115, -.150, 1.948), .024, .018), .022)     # a heavy brow
    d = smin(d, cap(P, (0, -.170, 1.915), (0, -.238, 1.845), .024, .034), .018)
    d = smin(d, ell(P, (0, -.262, 1.822), (.038, .038, .040)), .02)                    # a long drooping nose
    d = smin(d, ell(Q, (.036, -.222, 1.822), (.022, .028, .020)), .012)
    d = smax(d, -ell(Q, (.017, -.258, 1.785), (.009, .012, .010)), .006)
    d = smin(d, cap(Q, (0, -.180, 1.752), (.052, -.158, 1.742), .017, .011), .010)       # a wide, sour mouth
    d = smin(d, cap(Q, (0, -.176, 1.731), (.045, -.158, 1.728), .018, .012), .008)
    d = smin(d, warts(P, ((.018, -.292, 1.845, .009), (-.095, -.160, 1.850, .010), (.118, -.135, 1.795, .008))), .006)
    ear = tube(Q, curve([(.140, .0, 1.850, .045), (.205, .012, 1.868, .058), (.275, .030, 1.895, .042), (.345, .055, 1.935, .004)], 6), flat=((-.25, 1, .1), .42))
    dent = tube(Q, curve([(.165, -.030, 1.855, .022), (.215, -.018, 1.872, .036), (.275, .002, 1.898, .022), (.315, .020, 1.918, .004)], 5), flat=((-.25, 1, .1), .55))
    d = smin(d, smax(ear, -dent, .010), .018)
    d = smax(d, -ell(Q, EYE + V(0, -.012, 0), (.038, .03, .028)), .014)
    lid = np.sqrt(((Q - EYE) ** 2).sum(1)) - (ER + .0065)
    up = smax(lid, -(Q[:, 2] - EYE[2] - .008 - .30 * (Q[:, 0] - EYE[0])), .004)            # half shut, scowling
    dn = smax(lid + .001, Q[:, 2] - EYE[2] + .014, .004)
    d = smin(smin(d, up, .006), dn, .008)
    return d - .0022 * np.sin(Q[:, 2] * 190 + 14 * Q[:, 0]) * step(1.915, 1.94, P[:, 2]) * step(.12, .07, Q[:, 0])


def paint_face(c):
    Q = sym(c.P)
    near = lambda p, r: np.exp(-((Q - V(*p)) ** 2).sum(1) / (r * r))
    col = mix(skin(c), hexc("98a266"), .5)
    col = mix(col, hexc("c08a52"), .75 * near((0, -.29, 1.815), .036))
    col = mix(col, hexc("a88a50"), .45 * near((.105, -.155, 1.838), .04))
    col = mix(col, hexc("8a5a48"), .75 * near((.02, -.19, 1.741), .026))
    col = mix(col, hexc("8a6248"), .5 * near((.24, .0, 1.88), .06) * step(.0, -.4, c.N[:, 1]))
    col = mix(col, hexc("5d6a34"), .5 * near(EYE + V(0, -.02, -.030), .020))
    col = mix(col, hexc("c9b67c"), .8 * step(.004, -.002, warts(c.P, ((.018, -.292, 1.845, .009), (-.095, -.160, 1.850, .010), (.118, -.135, 1.795, .008)))))
    return col


def eyes(P):
    return np.sqrt(((sym(P) - EYE) ** 2).sum(1)) - ER


def paint_eyes(c):
    s = np.where(c.P[:, 0] >= 0, 1.0, -1.0)
    q = c.P - np.stack([EYE[0] * s, 0 * s + EYE[1], 0 * s + EYE[2]], 1)
    f = unit((0, -1, -.08))
    r = np.sqrt(((q - (q @ f)[:, None] * f) ** 2).sum(1))
    col = mix(hexc("efe3b0"), hexc("c7ac6a"), step(.018, .029, r))
    col = mix(col, hexc("c8871c"), step(.0155, .0135, r))
    col = mix(col, hexc("1a130a"), step(.0075, .006, r))
    g = step(.0052, .0036, np.sqrt(((q - (f * ER + V(-.006, 0, .006))) ** 2).sum(1)))
    c.bare = np.maximum(g, .3)
    return mix(col, hexc("ffffff"), g)


BROW = curve([(.018, -.207, 1.925, .012), (.060, -.196, 1.944, .019), (.105, -.172, 1.968, .016), (.155, -.140, 1.992, .004)], 5)


def brows(P):
    d, t = tube(sym(P), BROW, want_t=True)
    return d - .003 * np.sin(t * 26 - P[:, 2] * 170)


def shorter(p, by=.72):
    """A lock drawn in toward its second point: leaning over the stick, a longer beard hides the hands."""
    return p[:2] + [tuple(a + (b - a) * by for a, b in zip(p[1][:3], q[:3])) + (q[3],) for q in p[2:]]


LOCKS = [curve(shorter(p), 5) for p in (
    [(0, -.15, 1.70, .05), (.0, -.270, 1.61, .080), (-.012, -.400, 1.48, .078), (.006, -.505, 1.35, .050), (.012, -.560, 1.25, .024), (.034, -.580, 1.18, .003)],
    [(.05, -.13, 1.71, .05), (.078, -.240, 1.61, .066), (.092, -.370, 1.49, .060), (.074, -.480, 1.37, .034), (.092, -.520, 1.29, .003)],
    [(-.05, -.13, 1.71, .05), (-.078, -.240, 1.61, .066), (-.094, -.370, 1.49, .060), (-.080, -.480, 1.37, .036), (-.056, -.545, 1.26, .003)],
    [(.10, -.08, 1.76, .042), (.140, -.175, 1.65, .054), (.158, -.290, 1.54, .042), (.150, -.380, 1.45, .022), (.172, -.420, 1.39, .003)],
    [(-.10, -.08, 1.76, .042), (-.140, -.175, 1.65, .054), (-.160, -.290, 1.54, .042), (-.166, -.375, 1.45, .022), (-.150, -.430, 1.37, .003)])]


def strands(P, k=1.0):
    a = np.arctan2(P[:, 0], -(P[:, 1] - .10))
    a = a + .22 * np.sin(P[:, 2] * 15 + 3 * a)
    return k * (.0045 * np.sin(a * 24 + 3 * noise(P, (5, 5, 6), 5)) + .0014 * np.sin(a * 61 + 4 * noise(P, (6, 6, 8), 6)))


def beard(P):
    return many(.014, *[tube(P, l) for l in LOCKS]) - strands(P)


MOUST = curve([(.006, -.214, 1.776, .013), (.042, -.206, 1.766, .022), (.082, -.182, 1.725, .021), (.104, -.182, 1.665, .014), (.116, -.225, 1.60, .003)], 6)


def moustache(P):
    Q = sym(P)
    return tube(Q, MOUST) - .0022 * np.sin(Q[:, 0] * 260 + Q[:, 2] * 60)


HAIR = [curve(p, 5) for p in (
    [(.125, .02, 1.97, .035), (.175, .03, 1.82, .045), (.200, .02, 1.70, .036), (.225, -.01, 1.60, .018), (.262, -.02, 1.545, .003)],
    [(.12, .08, 1.97, .05), (.165, .10, 1.80, .055), (.185, .115, 1.68, .040), (.235, .13, 1.60, .018), (.290, .13, 1.575, .003)],
    [(.05, .12, 1.97, .06), (.060, .165, 1.80, .068), (.070, .195, 1.66, .048), (.082, .235, 1.56, .022), (.098, .265, 1.49, .003)],
    [(0, .12, 1.97, .06), (0, .172, 1.80, .06), (0, .205, 1.64, .045), (-.012, .245, 1.53, .022), (-.02, .275, 1.45, .003)])]


def hair(P):
    Q = sym(P)
    return many(.018, *[tube(Q, l) for l in HAIR]) - strands(P * V(1, -1, 1))


def paint_grey(c):
    P = c.P
    a = np.arctan2(P[:, 0], -(P[:, 1] - .10))
    v = .5 + .5 * np.sin(a * 40 + 5 * noise(P, (5, 5, 6), 5))
    col = mix(hexc("8c8d86"), hexc("b9b9b0"), v)
    col = mix(col, hexc("777a62"), .5 * step(1.55, 1.30, P[:, 2]))
    return mix(col, hexc("5c5f5a"), .5 * np.clip(c.cave * 1.3, 0, 1))


# ---------------------------------------------------------------- hands, legs and boots
PALM = unit(V(0, 0, -1) - FORE * float(V(0, 0, -1) @ FORE))


def hands(P):
    Q = sym(P)
    d = hand(Q, J.wrist, FORE, PALM, V(0, -1, 0), .315, 1.30)
    kn = J.wrist + FORE * .145 - PALM * .035
    return smin(d, warts(Q, [tuple(kn + V(0, y, 0)) + (.010,) for y in (-.045, 0, .045)] + [tuple(J.wrist + FORE * .07 - PALM * .038 + V(0, .02, 0)) + (.009,)]), .010)


def paint_hands(c):
    u = dot(sym(c.P) - J.wrist, FORE)
    col = mix(skin(c), hexc("98a266"), .4)
    return mix(col, hexc("b09a5c"), .5 * step(.19, .30, u))


def boots(P):
    Q = sym(P)
    a, k = J.ankle, J.knee
    z = Q[:, 2]
    shaft = tube(Q, curve([(a[0], .025, .06, .100), (a[0], .025, .17, .100), (a[0], .02, .27, .112)], 5))
    shaft = shaft - .007 * np.sin(z * 70 + 3 * noise(Q, 8, 2)) * step(.10, .15, z) * step(.29, .24, z)
    shaft = smax(shaft, z - .31, .012)
    foot = smin(ell(Q, (.262, -.115, .070), (.106, .165, .070)), ell(Q, (a[0], .03, .065), (.098, .098, .070)), .05)
    d = smin(shaft, foot, .04)
    d = smin(d, smax(ell(Q, (.258, -.070, .02), (.114, .222, .09)), np.abs(z - .015) - .015, .008), .006)
    ang = np.arctan2(Q[:, 0] - a[0], -(Q[:, 1] - .02))
    r = np.hypot(Q[:, 0] - a[0], Q[:, 1] - .02)
    cuff = smax(np.abs(r - .135 - .008 * noise(Q, 28, 91)) - .016, np.maximum(z - .345, .275 - .055 * rag(ang / (2 * math.pi), 9, 2.0) - z), .010)
    d = smin(d, cuff, .008)
    leg = tube(Q, curve([(k[0], k[1], .56, .150), (k[0], k[1], .50, .145), (a[0], .005, .40, .122), (a[0], .015, .30, .112)], 5))
    leg = leg - .008 * np.sin(z * 60 + 3 * noise(Q, 7, 93) + 5 * Q[:, 0])
    return smax(smin(d, leg, .008), -z, .004)


def paint_boots(c):
    P, z = c.P, c.P[:, 2]
    Q = sym(P)
    col = mix(hexc("6b5233"), hexc("4c3820"), step(-.5, .6, fbm(P, 9, 3, 4)))
    col = mix(col, hexc("2e2115"), step(.034, .028, z))
    moss = mix(hexc(MOSS), hexc(MOSS2), step(-.3, .5, fbm(P, 15, 3, 95)))
    col = mix(col, moss, .85 * step(.1, .35, fbm(P, 11, 3, 97)) * step(.05, .09, z))
    r = np.hypot(Q[:, 0] - J.ankle[0], Q[:, 1] - .02)
    col = mix(col, moss, (r > .117) * (z > .205) * (z < .35) * (Q[:, 1] > -.16))
    trous = mix(hexc("5f5a45"), hexc("45412f"), step(-.4, .6, fbm(P, (10, 10, 5), 3, 99)))
    return mix(col, trous, step(.345, .355, z))


HEAD = on("Head")
PARTS = [
    Part("belly", belly, ((-.57, -.66, .84), (.57, .24, 1.70)), .0085, 1700, paint_belly, lambda P: J.torso(P, .12), 1.1, ao=.7),
    Part("coat", coat, ((-1.08, -.62, .70), (1.08, .42, 1.76)), .008, 2900, paint_coat, w_robe, 1.0),
    Part("skirt", skirt, ((-.58, -.52, .25), (.58, .52, 1.05)), .009, 1900, paint_skirt, w_robe, 1.0),
    Part("mantle", mantle, ((-.66, -.50, 1.18), (.66, .50, 1.84)), .0075, 1500, paint_mantle, w_robe, 1.1),
    Part("rope", rope, ((-.53, -.56, .55), (.53, .43, 1.04)), .0055, 1200, paint_rope, w_robe, 1.2),
    Part("hat", hat, ((-.47, -.47, 1.82), (.47, .47, 2.39)), .007, 2400, paint_hat, HEAD, 1.15),
    Part("skull", skull, ((.22, -.12, 1.99), (.34, .03, 2.13)), .003, 420, paint_skull, HEAD, 1.8, ao=.7),
    Part("face", face, ((-.36, -.32, 1.62), (.36, .19, 2.09)), .0048, 2300, paint_face, HEAD, 2.0, ao=.4, shade=.8),
    Part("eyes", eyes, ((-.11, -.21, 1.85), (.11, -.12, 1.94)), .0035, 260, paint_eyes, HEAD, 2.8, ao=.3),
    Part("brows", brows, ((-.18, -.24, 1.89), (.18, -.11, 2.02)), .0035, 300, paint_grey, HEAD, 1.5, ao=.4, shade=.7),
    Part("beard", beard, ((-.23, -.62, 1.15), (.23, .0, 1.84)), .0055, 1600, paint_grey, HEAD, 1.3, ao=.55, shade=.8),
    Part("moust", moustache, ((-.14, -.25, 1.58), (.14, -.13, 1.81)), .004, 480, paint_grey, HEAD, 1.5, ao=.4, shade=.8),
    Part("hair", hair, ((-.32, -.06, 1.42), (.32, .30, 2.06)), .0065, 1100, paint_grey, HEAD, 1.0, ao=.7, shade=.8),
    Part("hands", hands, ((-1.26, -.23, .74), (1.26, .19, 1.22)), .005, 2100, paint_hands, lambda P: J.arm(P, 9, -9, -8)[0], 1.4),
    Part("boots", boots, ((-.42, -.34, -.01), (.42, .19, .74)), .007, 1700, paint_boots, J.leg, .9),
]
Body("greenskins_bulwark", J, PARTS).build(args())
