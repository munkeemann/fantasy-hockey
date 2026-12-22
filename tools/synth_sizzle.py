"""Synthesises the sizzle of a skater crossing the Dragon-Knight's burning trail (#456), for free.

    python tools/synth_sizzle.py              writes four raw takes, then:
    python tools/make_sfx.py --set=sizzle:1,2,3,4

sizzle: the flames catching (a soft low whoof, filtered noise swelling and gone in a fifth of a second), then a hiss of
steam (bright noise dying away) broken up by crackles (short sharp ticks, thick at first and thinning out). Each take
differs in pitch, length and how thick it crackles. The takes go where make_sfx.py keeps the other takes
(assets/audio/sfx/src/sizzle.<k>.wav, a takes.json entry costing nothing), as synth_roots.py's do. No randomness: the
same takes every run.
"""
import math, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_sfx import META, SRC, SOUNDS, load_json, save_json, write_wav   # noqa: E402
from synth_whistle import noise   # noqa: E402

RATE = 44100
# (whoof filter 0..1, hiss decay s, hiss brightness 0..1, crackles a second, seconds)
TAKES = [(0.030, 0.40, 0.45, 95.0, 0.85), (0.024, 0.48, 0.38, 80.0, 0.9), (0.036, 0.34, 0.52, 110.0, 0.8),
         (0.027, 0.44, 0.42, 125.0, 0.9)]


def sizzle(whoof: float, decay: float, bright: float, rate: float, length: float) -> list:
    out, lo, lo2, h1, h2, tick, tone = [], 0.0, 0.0, 0.0, 0.0, 0.0, 0.0
    for i in range(int(RATE * length)):
        t = i / RATE
        n = noise(i)
        lo += whoof * (n - lo)
        lo2 += whoof * (lo - lo2)
        body = lo2 * min(1.0, t / 0.03) * math.exp(-max(0.0, t - 0.03) / 0.09)          # the flames catching
        h1 += bright * (n - h1)
        h2 += 0.12 * (h1 - h2)
        flutter = 0.7 + 0.3 * math.sin(2 * math.pi * 23.0 * t + 2.0 * math.sin(2 * math.pi * 5.0 * t))
        hiss = (h1 - h2) * flutter * min(1.0, t / 0.012) * math.exp(-t / decay)           # the steam
        if noise(i * 7 + 3) > 1.0 - 2.0 * rate * math.exp(-t / (decay * 1.3)) / RATE:       # a crackle
            tick = 0.5 + 0.5 * abs(noise(i * 13 + 5))
            tone = 1800.0 + 2600.0 * abs(noise(i * 17 + 9))
        tick *= math.exp(-1.0 / (RATE * 0.0016))
        crackle = tick * (0.6 * n + 0.4 * math.sin(2 * math.pi * tone * t))
        out.append(9.0 * body + 0.8 * hiss + 0.9 * crackle * min(1.0, t / 0.01))
    top = max(abs(v) for v in out)
    end = 0.08 * RATE
    return [v / top * 0.75 * min(1.0, (len(out) - i) / end) for i, v in enumerate(out)]


def main() -> None:
    if "sizzle" not in SOUNDS:
        sys.exit("make_sfx.SOUNDS has no sizzle")
    os.makedirs(SRC, exist_ok=True)
    meta = load_json(META, {})
    meta["sizzle"] = {}
    for k, args in enumerate(TAKES, 1):
        write_wav(os.path.join(SRC, "sizzle.%d.wav" % k), sizzle(*args), RATE)
        meta["sizzle"][str(k)] = {"cost": "0", "format": "synth", "rate": RATE, "seconds": args[-1],
                                  "inf": SOUNDS["sizzle"]["inf"], "text": "synthesised by tools/synth_sizzle.py: %s" % (args,)}
        print("TAKE sizzle.%d  %s" % (k, args))
    save_json(META, meta)
    print("now: python tools/make_sfx.py --set=sizzle:1,2,3,4")


if __name__ == "__main__":
    main()
