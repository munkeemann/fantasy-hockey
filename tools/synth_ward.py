"""Synthesises the magic walls' chime (#484: a puck off the wall over the glass), for free.

    python tools/synth_ward.py                 writes four raw takes, then:
    python tools/make_sfx.py --set=ward_chime:1,2,3,4

ward_chime: a puck on something that isn't glass and isn't iron: a short soft knock (so it is still a puck hitting a
wall), and out of it a cluster of glassy bell tones that open upward one after another, the highest last, shimmering
(each is two tones a hair apart) and gone in half a second. The takes differ in chord, height and spread. As
synth_ice.py does, they go where make_sfx.py keeps ElevenLabs' takes (assets/audio/sfx/src/<name>.<k>.wav, a takes.json
entry costing nothing). The same takes every run.
"""
import math, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_sfx import META, SRC, SOUNDS, load_json, save_json, write_wav   # noqa: E402
from synth_whistle import noise   # noqa: E402

RATE = 44100
LENGTH = 0.75
# (root Hz, the chord over it as ratios, s between two tones, knock Hz)
TAKES = [(740.0, (1.0, 1.5, 2.0, 3.02, 4.05), 0.022, 210.0),
         (660.0, (1.0, 1.335, 2.0, 2.67, 4.03), 0.03, 180.0),
         (830.0, (1.0, 1.5, 2.25, 3.0, 4.52), 0.016, 240.0),
         (590.0, (1.0, 1.68, 2.52, 3.36, 5.05), 0.026, 170.0)]


def chime(root: float, chord: tuple, gap: float, knock: float) -> list:
    n = int(RATE * LENGTH)
    out = [0.0] * n
    y = 0.0
    for i in range(int(0.05 * RATE)):          # the knock: a damped thump and a click of noise, dulled
        t = i / RATE
        y += 0.25 * (noise(i * 5 + int(root)) - y)
        out[i] += 0.75 * math.sin(2 * math.pi * knock * t * (1.0 - 2.0 * t)) * math.exp(-t / 0.012) + 1.1 * y * math.exp(-t / 0.004)
    for j, r in enumerate(chord):
        i0 = int((0.002 + j * gap) * RATE)
        f = root * r
        amp = 0.42 / (1.0 + 0.32 * j)
        decay = 0.17 / (1.0 + 0.22 * j)
        for i in range(i0, n):
            t = (i - i0) / RATE
            env = min(1.0, t / 0.0015) * math.exp(-t / decay)
            # two tones a hair apart (the shimmer), and a bell's own out-of-tune partial that dies first
            out[i] += amp * env * (0.6 * math.sin(2 * math.pi * f * t) + 0.4 * math.sin(2 * math.pi * f * 1.007 * t)
                                   + 0.3 * math.exp(-t / 0.03) * math.sin(2 * math.pi * f * 2.76 * t))
    top = max(abs(v) for v in out)
    return [v / top * 0.7 for v in out]


def main() -> None:
    if "ward_chime" not in SOUNDS:
        sys.exit("make_sfx.SOUNDS has no ward_chime")
    meta = load_json(META, {})
    meta["ward_chime"] = {}
    for k, args in enumerate(TAKES, 1):
        write_wav(os.path.join(SRC, "ward_chime.%d.wav" % k), chime(*args), RATE)
        meta["ward_chime"][str(k)] = {"cost": "0", "format": "synth", "rate": RATE, "seconds": LENGTH,
                                      "inf": SOUNDS["ward_chime"]["inf"], "text": "synthesised by tools/synth_ward.py: %s" % (args,)}
        print("TAKE ward_chime.%d  %s" % (k, args))
    save_json(META, meta)
    print("now: python tools/make_sfx.py --set=ward_chime:1,2,3,4")


if __name__ == "__main__":
    main()
