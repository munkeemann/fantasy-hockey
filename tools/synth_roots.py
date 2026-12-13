"""Synthesises the Druid's roots (#141: glowing vines burst up through the ice and trip a skater), for free.

    python tools/synth_roots.py               writes four raw takes, then:
    python tools/make_sfx.py --set=roots:1,2,3,4

roots: the ice cracking open (a burst of crackling noise in the first 0.12 s), a low woody groan of the vines heaving
up (a 70-110 Hz tone bending up, rough with a slow wobble, dying in about half a second), and a dry rustle of leaves
(filtered noise in little puffs) fading over the second half. Each take differs in pitch, length and mix. The takes go
where make_sfx.py keeps the other takes (assets/audio/sfx/src/roots.<k>.wav, a takes.json entry costing nothing), as
synth_smite.py's do. No randomness: the same takes every run.
"""
import math, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_sfx import META, SRC, SOUNDS, load_json, save_json, write_wav   # noqa: E402
from synth_whistle import noise   # noqa: E402

RATE = 44100
# (groan Hz, groan decay s, rustle share, crackle share, seconds)
TAKES = [(82.0, 0.45, 0.30, 0.6, 0.9), (72.0, 0.55, 0.25, 0.5, 1.0), (96.0, 0.38, 0.35, 0.7, 0.85),
         (88.0, 0.5, 0.28, 0.55, 0.95)]


def roots(groan: float, gdecay: float, rustle: float, crack: float, length: float) -> list:
    out, lp, lp2, ph = [], 0.0, 0.0, 0.0
    for i in range(int(RATE * length)):
        t = i / RATE
        f = groan * (0.8 + 0.4 * min(1.0, t / 0.25)) * (1.0 + 0.04 * math.sin(2 * math.pi * 9.0 * t))
        ph += 2 * math.pi * f / RATE
        tone = math.sin(ph) + 0.45 * math.sin(2 * ph + 0.7) + 0.25 * math.sin(3 * ph)   # a rough, woody groan
        tone *= math.exp(-t / gdecay) * min(1.0, t / 0.015)
        n = noise(i)
        lp += 0.35 * (n - lp)
        crackle = (n - lp) * math.exp(-t / 0.045) * (1.0 if (i // 260) % 3 else 0.35)   # the ice breaking open
        lp2 += 0.12 * (n - lp2)
        puffs = 0.5 + 0.5 * math.sin(2 * math.pi * 13.0 * t)
        rus = lp2 * puffs * min(1.0, t / 0.08) * math.exp(-max(0.0, t - 0.2) / 0.35)    # leaves rustling
        out.append(0.8 * tone + crack * crackle + rustle * 3.0 * rus)
    top = max(abs(v) for v in out)
    return [v / top * 0.75 for v in out]


def main() -> None:
    if "roots" not in SOUNDS:
        sys.exit("make_sfx.SOUNDS has no roots")
    os.makedirs(SRC, exist_ok=True)
    meta = load_json(META, {})
    meta["roots"] = {}
    for k, args in enumerate(TAKES, 1):
        write_wav(os.path.join(SRC, "roots.%d.wav" % k), roots(*args), RATE)
        meta["roots"][str(k)] = {"cost": "0", "format": "synth", "rate": RATE, "seconds": args[-1],
                                 "inf": SOUNDS["roots"]["inf"], "text": "synthesised by tools/synth_roots.py: %s" % (args,)}
        print("TAKE roots.%d  %s" % (k, args))
    save_json(META, meta)
    print("now: python tools/make_sfx.py --set=roots:1,2,3,4")


if __name__ == "__main__":
    main()
