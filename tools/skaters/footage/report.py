"""What a person reads: the numbers as JSON and words, plots, stick figures, and our own clip beside the skater's.

Only measures and stick figures on a blank background are ever written: no frame, no face, nothing of the clip itself.
"""
import json
import os
import re

import numpy as np
from PIL import Image, ImageDraw, ImageFont

from . import measures as M
from .tracks import J

HERE = os.path.dirname(os.path.abspath(__file__))
POSES = os.path.join(os.path.dirname(HERE), "skate_poses.py")
LEG_OF_HEIGHT = 0.49           # hip joint to ankle against a person's height
INK, SOFT, GRID, PAPER = "#191919", "#666666", "#e7e7e7", "#ffffff"
THEIRS, OURS = "#257de0", "#f47230"          # the skater, our clip
LEFT, RIGHT, MIDDLE = "#257de0", "#f47230", "#666666"


def _font(size):
    try:
        return ImageFont.load_default(size)
    except TypeError:
        return ImageFont.load_default()


def show(v, unit):
    return "%.0f" % v if unit == "deg" else "%.0f%%" % (100 * v)


# ---------------------------------------------------------------- the numbers
def as_json(m, move, log, height=None, real=True):
    out = {"move": move, "kind": {"a": "one take, several cameras", "b": "different takes", "c": "one camera"}[m.kind],
           "repeats": bool(m.cyclic), "seconds": round(m.seconds, 3), "seconds_are_real": real,
           "lengths": "leg lengths, hip joint to ankle", "notes": log, "timing": {}, "measures": {}}
    if m.cyclic:
        out["cycles_a_second"] = round(1.0 / m.seconds, 3) if real else None
        out["timing_trust"] = m.timing_sure
        out["timing"] = {{"l": "left", "r": "right"}[s]: {k: round(float(v), 3) for k, v in d.items()}
                         for s, d in m.timing.items()}
    if m.path is not None and real:
        out["speed_legs_a_second"] = round(m.path, 2)
        if height:
            out["speed_m_s"] = round(m.path * LEG_OF_HEIGHT * height, 2)
    for k in M.KEYS:
        c = m.curve[k]
        d = {"what": M.words(k), "unit": "degrees" if M.unit(k) == "deg" else "leg lengths", "trust": m.sure[k]}
        if m.sure[k] != "no" and np.isfinite(c).any():
            p = 1 if M.unit(k) == "deg" else 3
            d.update({"plus_minus": round(m.give[k], p), "highest": round(float(np.nanmax(c)), p),
                      "lowest": round(float(np.nanmin(c)), p), "average": round(float(np.nanmean(c)), p),
                      "curve": [round(float(v), p) if np.isfinite(v) else None for v in c]})
        out["measures"][k] = d
    return out


def table(m):
    """The measures as a Markdown table, left and right side by side."""
    L = ["| measure | left: lowest to highest | right: lowest to highest | plus or minus | trust |", "|---|---|---|---|---|"]

    def cell(k):
        c = m.curve[k]
        if m.sure[k] == "no" or not np.isfinite(c).any():
            return "not seen"
        return "%s to %s" % (show(np.nanmin(c), M.unit(k)), show(np.nanmax(c), M.unit(k)))
    for n, (w, u, _) in M.MEASURES.items():
        ks = ["l_" + n, "r_" + n] if n in M.SIDED else [n, n]
        g = [m.give[k] for k in ks if m.sure[k] != "no"]
        a, b = cell(ks[0]), cell(ks[1]) if n in M.SIDED else ""
        t = " / ".join(dict.fromkeys(m.sure[k] for k in ks))
        L.append("| %s | %s | %s | %s | %s |" % (w, a, b, show(np.mean(g), u) if g else "", t))
    return L


# ---------------------------------------------------------------- our clip beside theirs
def _both(m, k, f):
    """f over the left's and the right's curve, averaged (one side alone where only one was seen); (value, grade, give)."""
    ks = ["l_" + k, "r_" + k] if k in M.SIDED else [k]
    ks = [q for q in ks if m.sure[q] != "no" and np.isfinite(m.curve[q]).mean() > 0.5]
    if not ks:
        return None
    return (float(np.mean([f(m.curve[q]) for q in ks])), min((m.sure[q] for q in ks), key=M.GRADE.index),
            float(np.mean([m.give[q] for q in ks])))


def half(c):
    return (np.nanmax(c) - np.nanmin(c)) / 2


HANDS = ("elbow", "hand_out", "hand_ahead", "hand_up")
# measure, what of it, the words: {o} ours, {t} the skater's
SAY = [
    ("knee", np.nanmax, "at its straightest the knee opens to {o}, the skater's to {t}"),
    ("knee", np.nanmin, "at its most bent the knee closes to {o}, the skater's to {t}"),
    ("hip", np.nanmax, "at its straightest the hip opens to {o}, the skater's to {t}"),
    ("hip", np.nanmin, "at its most bent the hip closes to {o}, the skater's to {t}"),
    ("ankle", np.nanmax, "the ankle opens to {o}, the skater's to {t}"),
    ("ankle", np.nanmin, "the ankle closes to {o}, the skater's to {t}"),
    ("out", np.nanmax, "the skate goes {o} of a leg out to its side, the skater's {t}"),
    ("out", np.nanmin, "at its nearest the skate is {o} of a leg out from under the hips, the skater's {t}"),
    ("ahead", np.nanmin, "the skate reaches {o} of a leg against the hips at its farthest back, the skater's {t}"),
    ("ahead", np.nanmax, "the skate comes {o} of a leg ahead of the hips, the skater's {t}"),
    ("lift", np.nanmax, "the skate comes up {o} of a leg off the ice, the skater's {t}"),
    ("lean", np.nanmean, "the trunk leans {o} degrees forward, the skater's {t}"),
    ("side_lean", half, "the trunk rocks {o} degrees to each side, the skater's {t}"),
    ("hip_height", np.nanmean, "the hips ride {o} of a leg above the lower skate, the skater's {t}"),
    ("sway", half, "the hips swing {o} of a leg to each side of their path, the skater's {t}"),
    ("hip_turn", half, "the hips turn {o} degrees each way, the skater's {t}"),
    ("shoulder_turn", half, "the shoulders turn {o} degrees each way, the skater's {t}"),
    ("twist", half, "the shoulders turn {o} degrees each way against the hips, the skater's {t}"),
    ("hip_tilt", half, "the hips tip {o} degrees each way, the skater's {t}"),
    ("shoulder_tilt", half, "the shoulders tip {o} degrees each way, the skater's {t}"),
    ("elbow", np.nanmean, "the elbow is held at {o}, the skater's at {t}"),
    ("hand_out", np.nanmean, "the hand is {o} of a leg out to its side, the skater's {t}"),
    ("hand_ahead", np.nanmean, "the hand is {o} of a leg ahead of the hips, the skater's {t}"),
    ("hand_up", np.nanmean, "the hand is {o} of a leg above the hips, the skater's {t}"),
]
TIMES = [("push", "the push lasts {o} of the cycle, the skater's {t}"),
         ("recovery", "the skate is off the ice for {o} of the cycle, the skater's {t}")]


def _share(m, k):
    v = [d[k] for d in m.timing.values() if k in d]
    return float(np.mean(v)) if v else None


def lift_lost(m):
    """Whether a skate leaving the ice is less than what its height may be off by: then when it does so is a guess."""
    return getattr(m, "tracked", False) or any(m.sure[s + "_lift"] in ("no", "rough") or m.give[s + "_lift"] > M.LIFTED for s in m.timing)


def settle(m):
    """A one-off move's quickness: how long the hips take from a tenth to nine tenths of their turn (s), or None."""
    c = m.curve["hip_turn"]
    ok = np.isfinite(c)
    if ok.mean() < 0.6 or np.nanmax(c) - np.nanmin(c) < 25:
        return None
    a, b = np.nanmedian(c[ok][:5]), np.nanmedian(c[ok][-8:])
    if abs(b - a) < 25:
        return None
    u = (c - a) / (b - a)
    t = np.arange(M.STEPS) / M.STEPS * m.seconds
    return float(t[np.where(u > 0.9)[0][0]] - t[np.where(u > 0.1)[0][0]])


def differences(m, own):
    """[{what, ours, theirs, size, sure}], the biggest first; size 1 is a difference worth seeing (6 degrees, 5% of a leg,
    4% of the cycle). `clear`: past what the footage itself may be off by."""
    out = []
    for k, f, w in SAY:
        t, o = _both(m, k, f), _both(own, k, f)
        if t is None or o is None:
            continue
        u = M.unit(k)
        d = t[0] - o[0]
        if k == "out" and f is np.nanmin and getattr(m, "tracked", False):     # legs crossing in the picture
            t = (t[0], "rough", t[2])
        out.append({"key": k, "of": getattr(f, "__name__", ""), "ours": o[0], "theirs": t[0],
                    "words": w.format(o=show(o[0], u), t=show(t[0], u)), "trust": t[1], "give": t[2],
                    "size": abs(d) / (6.0 if u == "deg" else 0.05), "clear": abs(d) > 1.5 * t[2], "hands": k in HANDS})
    if m.cyclic:
        for k, w in TIMES:
            a, b = _share(own, k), _share(m, k)
            if a is not None and b is not None:
                out.append({"key": k, "of": "share", "ours": a, "theirs": b,
                            "trust": "rough" if k == "recovery" and lift_lost(m) else m.timing_sure, "give": 0.04, "hands": False,
                            "words": w.format(o=show(a, "leg"), t=show(b, "leg")), "size": abs(a - b) / 0.04,
                            "clear": abs(a - b) > 0.04})
    else:
        a, b = settle(own), settle(m)
        if a and b:
            out.append({"key": "settle", "of": "seconds", "ours": a, "theirs": b, "trust": m.sure["hip_turn"], "give": 0.06,
                        "hands": False, "words": "the hips come round in %.2f s, the skater's in %.2f s" % (a, b),
                        "size": abs(a - b) / 0.06, "clear": abs(a - b) > 0.06})
    return sorted(out, key=lambda d: (not d["clear"], d["trust"] == "rough", -d["size"]))


# ---------------------------------------------------------------- the pose constants
# move, the constant's words, where it stands now (a pattern with one group), the measure, what of it, how many of the
# constant one of the measure is, and which way is "longer" (+1: more; -1: less; 0: neither). A longer leg than ours is
# never suggested: the owner took a nearly straight push leg back out ("extending way too hard").
KNOBS = [
    ("stride", "push_foot x1, how far out the push goes (of L)", r"x1, y1 = P\.W \* [\d.]+ \+ ([\d.]+) \* P\.L", "out",
     np.nanmax, 1.0, 1),
    ("stride", "push_foot y1, how far back the push goes (of L)", r"x1, y1 = [^\n]*, (-[\d.]+) \* P\.L", "ahead", np.nanmin,
     1.0, -1),
    ("stride", "push_foot, the recovery's lift (of L)", r"b \* 1\.08\)\) \* ([\d.]+) \* P\.L", "lift", np.nanmax, 1.0, 0),
    ("stride", "stride hz, how deep the hips ride (of L)", r"def stride.*?hz = (-[\d.]+) \* P\.L", "hip_height", np.nanmean,
     1.0, 1),
    ("stride", "stride hips x, the sway to each side (of L)", r"def stride.*?\"hips\": \(([\d.]+) \* P\.L", "sway", half,
     1.0, 0),
    ("stride", "stride hips_rot, the lean from the hips (degrees)", r"def stride.*?\"hips_rot\": \((-?[\d.]+),", "lean",
     np.nanmean, 1.0, 0),
    ("stride", "stride hips_rot, the hips' turn each way (degrees)",
     r"def stride.*?\"hips_rot\": \([^,]*,[^,]*, ([\d.]+) \* math\.sin", "hip_turn", half, 1.0, 0),
    ("stride", "stride chest, the shoulders' turn back each way (degrees; the spine's shares it)",
     r"def stride.*?\"chest\": \([^,]*,[^,]*, (-[\d.]+) \* math\.sin", "twist", half, -0.6, 0),
    ("crossover", "crossover hz, how deep the hips ride (of L)", r"def crossover.*?hz = (-[\d.]+) \* P\.L", "hip_height",
     np.nanmean, 1.0, 1),
    ("crossover", "crossover, how high the outside skate steps over (of L)",
     r"def crossover.*?math\.sin\(math\.pi \* a\) \* ([\d.]+) \* P\.L", "lift", np.nanmax, 1.0, 0),
    ("crossover", "crossover hips_rot, the lean from the hips (degrees)", r"def crossover.*?\"hips_rot\": \((-?[\d.]+),",
     "lean", np.nanmean, 1.0, 0),
    ("hockey_stop", "hockey_stop hz, how deep it sinks (of L)", r"def hockey_stop.*?hz = -lerp\([\d.]+, ([\d.]+), a\)",
     "hip_height", np.nanmin, -1.0, 1),
    ("hockey_stop", "hockey_stop hips_rot, the lean at its deepest (degrees)",
     r"def hockey_stop.*?\"hips_rot\": \(lerp\([\d.]+, (-?[\d.]+), a\)", "lean", np.nanmin, 1.0, 0),
]
SHARES = [("stride", "push_foot, the push's share of the cycle", r"if u < ([\d.]+):", "push")]


def suggestions(m, own, move):
    """[(constant, now, suggested or None, why)] for a person to decide on."""
    try:
        with open(POSES, encoding="utf-8") as f:
            src = f.read()
    except OSError:
        src = ""
    out = []

    def now(pat):
        r = re.search(pat, src, re.S)
        return float(r.group(1)) if r else None
    for mv, name, pat, k, f, per, longer in KNOBS:
        if mv != move:
            continue
        t, o, cur = _both(m, k, f), _both(own, k, f), now(pat)
        u = M.unit(k)
        if t is None:
            out.append((name, cur, None, "not seen well enough from these angles"))
            continue
        d = t[0] - o[0]
        if cur is None:
            out.append((name, None, None, "measured %s against our %s, but its line in skate_poses.py has changed: read it "
                        "there" % (show(t[0], u), show(o[0], u))))
        elif t[1] == "rough":
            out.append((name, cur, None, "ours %s, the skater about %s, but only roughly told" % (
                show(o[0], u), show(t[0], u))))
        elif abs(d) <= 1.5 * t[2]:
            out.append((name, cur, None, "leave it: ours %s, the skater %s, within what footage can tell" % (
                show(o[0], u), show(t[0], u))))
        elif longer and d * longer > 0:
            out.append((name, cur, None, "the skater's leg is LONGER here (ours %s, the skater %s). Not suggested: the owner "
                        "took a straighter push leg back out (\"extending way too hard\"). His call" % (
                            show(o[0], u), show(t[0], u))))
        else:
            v = cur + d * per
            out.append((name, cur, round(v, 2) if u == "leg" else round(v), "ours %s, the skater %s" % (
                show(o[0], u), show(t[0], u))))
    for mv, name, pat, k in SHARES:
        if mv == move:
            a, b, cur = _share(own, k), _share(m, k), now(pat)
            if a is None or b is None or cur is None:
                out.append((name, cur, None, "not seen well enough from these angles"))
            elif m.timing_sure == "rough":
                out.append((name, cur, None, "ours %s, the skater about %s, but only roughly told" % (
                    show(a, "leg"), show(b, "leg"))))
            elif abs(a - b) <= 0.04:
                out.append((name, cur, None, "leave it: ours %s, the skater %s, within what footage can tell" % (
                    show(a, "leg"), show(b, "leg"))))
            else:
                out.append((name, cur, round(cur + b - a, 2), "ours %s, the skater %s" % (show(a, "leg"), show(b, "leg"))))
    return out


# ---------------------------------------------------------------- pictures
def plots(path, m, ref=None, own_name="our clip"):
    """Every measure over the cycle, small, the skater against ours, the skater's plus-or-minus as a wash."""
    S = 2
    keys = [k for k in M.KEYS if m.sure[k] != "no" or k[:2] in ("l_", "r_") or ref is not None]
    keys = [k for k in keys if np.isfinite(m.curve[k]).any()]
    cols, w, h, top = 4, 330, 200, 64
    rows = (len(keys) + cols - 1) // cols
    im = Image.new("RGB", (cols * w * S, (rows * h + top) * S), PAPER)
    d = ImageDraw.Draw(im, "RGBA")
    big, small = _font(15 * S), _font(11 * S)
    d.text((14 * S, 10 * S), "Over one cycle, from the left skate's push" if m.cyclic else "Over the move, in seconds",
           INK, font=big)
    x = 14 * S
    for c, n in ((THEIRS, "the skater, with its plus or minus"),) + (((OURS, own_name),) if ref is not None else ()):
        d.line([(x, 45 * S), (x + 22 * S, 45 * S)], c, 2 * S)
        d.text((x + 28 * S, 38 * S), n, SOFT, font=small)
        x += int(d.textlength(n, font=small)) + 56 * S
    xs = np.arange(M.STEPS) / M.STEPS
    for i, k in enumerate(keys):
        q = 1.0 if M.unit(k) == "deg" else 100.0
        a = m.curve[k] * q
        b = ref[k] * q if ref is not None else None
        g = m.give[k] * q
        vals = np.concatenate([a[np.isfinite(a)] - g, a[np.isfinite(a)] + g] + ([b[np.isfinite(b)]] if b is not None else []))
        lo, hi = vals.min(), vals.max()
        if hi - lo < 10:
            lo, hi = (lo + hi) / 2 - 5, (lo + hi) / 2 + 5
        step = next(s for s in (5, 10, 20, 30, 45, 60, 90, 180) if (hi - lo) / s <= 5 or s == 180)
        lo, hi = np.floor(lo / step) * step, np.ceil(hi / step) * step
        x0, y0 = (i % cols * w + 40) * S, (top + i // cols * h + 24) * S
        pw, ph = (w - 56) * S, (h - 52) * S

        def at(u, v):
            return x0 + u * pw, y0 + (hi - v) / (hi - lo) * ph
        d.text((x0 - 26 * S, y0 - 20 * S), M.words(k).split(" (")[0].capitalize() + (
            ", degrees" if q == 1 else ", % of leg") + (" (rough)" if m.sure[k] == "rough" else ""), INK, font=small)
        for v in np.arange(lo, hi + 1e-6, step):
            d.line([at(0, v), at(1, v)], GRID, S)
            t = "%.0f" % v
            d.text((x0 - 6 * S - d.textlength(t, font=small), at(0, v)[1] - 7 * S), t, SOFT, font=small)
        for u in (0, 0.5, 1.0):
            t = "%.0f%%" % (100 * u) if m.cyclic else "%.1f s" % (u * m.seconds)
            d.text((at(u, lo)[0] - d.textlength(t, font=small) / 2, y0 + ph + 4 * S), t, SOFT, font=small)
        ok = np.isfinite(a)
        for r in np.split(np.arange(M.STEPS), np.where(~ok)[0]):
            r = r[ok[r]]
            if len(r) > 1:
                d.polygon([at(xs[j], a[j] + g) for j in r] + [at(xs[j], a[j] - g) for j in r[::-1]], (37, 125, 224, 28))
        for c, col in ((b, OURS), (a, THEIRS)):
            if c is None:
                continue
            good = np.isfinite(c)
            for r in np.split(np.arange(M.STEPS), np.where(~good)[0]):
                r = r[good[r]]
                if len(r) > 1:
                    d.line([at(xs[j], c[j]) for j in r], col, 2 * S, joint="curve")
    im.resize((im.width // S, im.height // S), Image.LANCZOS).save(path)


LIMBS = [("shoulder", "elbow"), ("elbow", "wrist"), ("shoulder", "hip"), ("hip", "knee"), ("knee", "ankle"),
         ("ankle", "heel"), ("ankle", "toe"), ("heel", "toe")]


def strips(path, rows, n=8, cyclic=True, seconds=1.0):
    """Stick figures through the move on a blank background. rows: [(label, X (STEPS, joints, 3))]; each drawn from the
    left side and from behind, the hips at one height."""
    S, w, h = 2, 170, 230
    out = Image.new("RGB", ((n * w + 110) * S, (len(rows) * 2 * h + 40) * S), PAPER)
    d = ImageDraw.Draw(out)
    f, small = _font(14 * S), _font(12 * S)
    for i in range(n):
        u = i / n if cyclic else i / (n - 1)
        d.text(((110 + i * w + w // 2 - 14) * S, 10 * S), "%.0f%%" % (100 * u) if cyclic else "%.2f s" % (u * seconds), SOFT,
               font=small)
    r = 0
    for label, X in rows:
        for view in ("side", "behind"):
            y0 = (40 + r * h) * S
            d.text((10 * S, y0 + 90 * S), label, INK, font=f)
            d.text((10 * S, y0 + 110 * S), "from its " + view if view == "side" else "from behind", SOFT, font=small)
            for i in range(n):
                k = int(round(i / n * M.STEPS)) if cyclic else int(round(i / (n - 1) * (M.STEPS - 1)))
                B = X[k]
                # its right side, so it faces right; from behind, its left on the left
                flat = B[:, 2] if view == "side" else -B[:, 0]
                cx, cy, s = (110 + i * w + w / 2) * S, y0 + 105 * S, 92 * S

                def at(p):
                    return cx + p[0] * s, cy - p[1] * s
                P = np.stack([flat, B[:, 1]], -1)
                d.line([(cx - w * 0.45 * S, y0 + (h - 14) * S), (cx + w * 0.45 * S, y0 + (h - 14) * S)], GRID, S)
                for side, col in (("l_", LEFT), ("r_", RIGHT)):
                    for a, b in LIMBS:
                        p, q = P[J[side + a]], P[J[side + b]]
                        if np.isfinite(p).all() and np.isfinite(q).all():
                            d.line([at(p), at(q)], col, 3 * S)
                for a, b in (("l_shoulder", "r_shoulder"), ("l_hip", "r_hip")):
                    p, q = P[J[a]], P[J[b]]
                    if np.isfinite(p).all() and np.isfinite(q).all():
                        d.line([at(p), at(q)], MIDDLE, 3 * S)
                p = P[J["nose"]]
                if np.isfinite(p).all():
                    x, y = at(p)
                    d.ellipse([x - 7 * S, y - 7 * S, x + 7 * S, y + 7 * S], outline=MIDDLE, width=2 * S)
            r += 1
    d.text((10 * S, 10 * S), "left limbs", LEFT, font=small)
    d.text((10 * S, 26 * S), "right limbs", RIGHT, font=small)
    out.resize((out.width // S, out.height // S), Image.LANCZOS).save(path)


# ---------------------------------------------------------------- the words
def write(folder, move, m, body, log, own=None, own_name="", height=None, clips=()):
    """measures.json, report.md, plots.png, figures.png (and with `own` the comparison) into `folder`; the report."""
    os.makedirs(folder, exist_ok=True)
    doc = as_json(m, move, log, height, body.times_real)
    L = ["# %s, measured from footage" % move, "", "%s: %s." % (doc["kind"].capitalize(), ", ".join(
        "%s (%.1f s, %d frames a second)" % (c.name, c.length, round(c.fps)) for c in clips
        if body.kind == "a" or c.name in body.solved.view_clips))]
    r = body.solved
    L += ["", "The cameras, worked out from the body: " + "; ".join(
        "%s stood %d degrees round from the front, looking %d degrees down" % (n, round(a), round(p))
        for n, a, p in _cameras(body)) + ".",
        "One body fits every picture to %.1f%% of a leg (under 3%% is good; past 3.5%% nothing here is sure)." % (100 * r.miss)]
    if m.cyclic:
        L.append("One cycle takes %.2f s%s." % (m.seconds, ": %.2f cycles a second" % (1 / m.seconds) if body.times_real
                                                else " on the clip's clock, which is not real time"))
    if "speed_legs_a_second" in doc:
        L.append("It moves on the spot." if doc["speed_legs_a_second"] < 0.1 else "It moves at %.1f leg lengths a second%s." % (doc["speed_legs_a_second"], ", about %.1f m/s" % doc[
            "speed_m_s"] if "speed_m_s" in doc else " (give --height= for metres)"))
    for s, w in (("l", "left"), ("r", "right")):
        t = m.timing.get(s)
        if t:
            L.append("The %s skate pushes for %.0f%% of the cycle%s%s." % (w, 100 * t["push"], (
                ", is off the ice for %.0f%%" % (100 * t["recovery"])) if "recovery" in t else "",
                " (only roughly told)" if m.timing_sure == "rough" else " (the time off the ice only roughly told)"
                if "recovery" in t and lift_lost(m) else ""))
    if log:
        L += ["", "Worth knowing:"] + ["- " + q for q in log]
    ref = None
    if own is not None:
        ref_m, ref, how = M.beside(m, own)
        L += ["", "## Ours (%s) beside the skater" % own_name, "", how]
        diffs = differences(m, ref_m)
        doc["differences"] = [{k: (round(v, 3) if isinstance(v, float) else v) for k, v in d.items()} for d in diffs]
        legs = [d for d in diffs if not d["hands"] and d["clear"] and d["trust"] != "rough"]
        hazy = [d for d in diffs if not d["hands"] and d["clear"] and d["trust"] == "rough"]
        L += ["", "The biggest differences first:", ""]
        L += ["%d. %s." % (i + 1, d["words"][0].upper() + d["words"][1:]) for i, d in enumerate(legs)] or [
            "None past what the footage itself may be off by."]
        if hazy:
            L += ["", "Only roughly told, so not to act on yet (look at the clip, or film another angle):", ""]
            L += ["- %s." % (d["words"][0].upper() + d["words"][1:]) for d in hazy]
        near = [d for d in diffs if not d["hands"] and not d["clear"] and d["trust"] != "rough"]
        if near:
            L += ["", "The same, as far as footage can tell: " + ", ".join(dict.fromkeys(
                M.MEASURES[d["key"]][0].split(" (")[0] if d["key"] in M.MEASURES else d["key"] for d in near)) + "."]
        arms = [d for d in diffs if d["hands"] and d["clear"]]
        if arms:
            L += ["", "The arms (told, never suggested: in the game both hands stay on the stick except in a poke):", ""]
            L += ["- %s%s." % (d["words"][0].upper() + d["words"][1:], " (roughly told)" if d["trust"] == "rough" else "")
                  for d in arms]
        sug = suggestions(m, ref_m, move)
        if sug:
            doc["suggestions"] = [{"constant": a, "now": b, "suggested": c, "why": w} for a, b, c, w in sug]
            L += ["", "## For skate_poses.py, to decide on", "",
                  "Nothing is changed by this tool. A value moves its constant by the difference measured; look at the "
                  "pictures after.", "", "| constant | now | suggested | why |", "|---|---|---|---|"]
            L += ["| %s | %s | %s | %s |" % (a, "" if b is None else "%g" % b, "" if c is None else "%g" % c, w)
                  for a, b, c, w in sug]
        rate = getattr(own, "rate", None)
        if rate and m.cyclic and body.times_real and move == "stride":
            L += ["", "Stride rate: ours runs from %.2f cycles a second at a standstill to %.2f at top speed "
                  "(Skater.STRIDE_RATE, the sim's, so a question of feel); the skater here %.2f." % (
                      rate[0], rate[1], 1 / m.seconds)]
    L += ["", "## Every measure", ""] + table(m)
    L += ["", "Trust: good, seen by cameras that fix it; fair, put together from different takes or one good angle; rough, "
          "worked out from the bones' lengths rather than seen; no, these angles cannot show it."]
    hidden = [M.words(k) for k in M.KEYS if m.sure[k] == "no"]
    if hidden:
        L += ["", "Not given, since these angles cannot show it: " + ", ".join(dict.fromkeys(
            re.sub(r"^(left|right) ", "", w).split(" (")[0] for w in hidden)) + "."]
    with open(os.path.join(folder, "report.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(L) + "\n")
    with open(os.path.join(folder, "measures.json"), "w", encoding="utf-8") as f:
        json.dump(doc, f, indent=1)
    plots(os.path.join(folder, "plots.png"), m, ref, "ours (%s)" % own_name.split(",")[0])
    rows = [("skater", m.X)] + ([("ours", ref_m.X)] if own is not None else [])
    strips(os.path.join(folder, "figures.png"), rows, 8, m.cyclic, m.seconds)
    return L


def _cameras(body):
    r = body.solved
    if body.kind == "a":
        return [(c.name, r.az[i], r.pitch[i]) for i, c in enumerate(body.clips)]
    out = {}
    for v, a, p in zip(r.view_clips, r.az, r.pitch):
        out.setdefault(v, []).append((a, p))
    return [(n, np.mean([q[0] for q in v]), np.mean([q[1] for q in v])) for n, v in out.items()]
