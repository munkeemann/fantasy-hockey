"""Synthesises the howl of the Bulwark's blizzard (#476), for free.

    python tools/synth_blizzard.py              writes four raw takes, then:
    python tools/make_sfx.py --set=blizzard:1,2,3,4

blizzard: wind, three seconds of it (Bulwark.STORM_TIME): filtered noise that bursts up in a quarter of a second, sways and
dies away over the last; over it two thin whistles, noise ringing in narrow filters whose pitch wanders, and a little driven snow (bright
hiss) that comes in gusts. Each take differs in pitch and in how it sways. The takes go where make_sfx.py keeps the other
takes (assets/audio/sfx/src/blizzard.<k>.wav), as synth_sizzle.py's do. No randomness: the same takes every run.
"""
import math, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_sfx import META, SRC, SOUNDS, load_json, save_json, write_wav   # noqa: E402
from synth_whistle import noise   # noqa: E402

RATE = 44100
LONG = 3.1
# (the whistles' Hz, sway Hz, phase)
TAKES = [(520.0, 0.9, 0.0), (460.0, 1.1, 1.3), (580.0, 0.8, 2.4), (500.0, 1.25, 4.0)]


def blizzard(hz: float, sway: float, ph: float) -> list:
    out, lo, lo2, hi = [], 0.0, 0.0, 0.0
    rings = [[0.0, 0.0], [0.0, 0.0]]
    for i in range(int(RATE * LONG)):
        t = i / RATE
        n = noise(i)
        env = min(1.0, t / 0.25) ** 1.5 * min(1.0, max(0.0, LONG - t) / 1.0) ** 1.3
        sw = math.sin(2 * math.pi * sway * t + ph) * 0.6 + math.sin(2 * math.pi * sway * 2.7 * t + ph * 2.0) * 0.4
        c = 0.035 + 0.022 * sw                                   # the body of the wind, brighter as it gusts
        lo += c * (n - lo)
        lo2 += c * (lo - lo2)
        v = 5.0 * lo2 * (0.8 + 0.35 * sw)
        for k, ring in enumerate(rings):                         # the whistles: a two-pole ringing filter each
            f = hz * (1.0 + 0.9 * k) * (1.0 + 0.16 * sw + 0.05 * math.sin(2 * math.pi * 3.1 * t + ph + k))
            r = 0.9968
            y = n * 0.006 + 2.0 * r * math.cos(2 * math.pi * f / RATE) * ring[0] - r * r * ring[1]
            ring[1], ring[0] = ring[0], y
            v += y * (0.7 - 0.35 * k) * (0.6 + 0.5 * sw)
        hi += 0.35 * (n - hi)
        v += (n - hi) * 0.10 * max(0.0, 0.5 + 0.7 * sw)          # snow driven along
        out.append(v * env)
    top = max(abs(v) for v in out)
    return [v / top * 0.75 for v in out]


def main() -> None:
    if "blizzard" not in SOUNDS:
        sys.exit("make_sfx.SOUNDS has no blizzard")
    os.makedirs(SRC, exist_ok=True)
    meta = load_json(META, {})
    meta["blizzard"] = {}
    for k, args in enumerate(TAKES, 1):
        write_wav(os.path.join(SRC, "blizzard.%d.wav" % k), blizzard(*args), RATE)
        meta["blizzard"][str(k)] = {"cost": "0", "format": "synth", "rate": RATE, "seconds": LONG, "inf": SOUNDS["blizzard"]["inf"],
                                    "text": "synthesised by tools/synth_blizzard.py: %s" % (args,)}
        print("TAKE blizzard.%d  %s" % (k, args))
    save_json(META, meta)
    print("now: python tools/make_sfx.py --set=blizzard:1,2,3,4")


if __name__ == "__main__":
    main()
