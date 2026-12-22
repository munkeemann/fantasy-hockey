"""Synthesises the castle's war drum (#487: the trolls high in the stands), for free.

    python tools/synth_drum.py                 writes four raw takes, then:
    python tools/make_sfx.py --set=war_drum:1,2,3,4

war_drum: one stroke of a wool mallet on a big slack hide: a low tone that drops a little as the hide lets go, the head's own
out-of-tune overtones dying at once, a dull pat of wool, and the stone bowl of the stands answering softly. No sharp edge: it
sits under the crowd. The takes differ in pitch and slackness. As synth_ward.py does, they go where make_sfx.py keeps its takes.
The same takes every run.
"""
import math, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_sfx import META, SRC, SOUNDS, load_json, save_json, write_wav   # noqa: E402
from synth_whistle import noise   # noqa: E402

RATE = 44100
LENGTH = 0.9
# (the tone's Hz, how far it drops, s it rings, how much pat)
TAKES = [(74.0, 0.35, 0.21, 0.5), (66.0, 0.42, 0.25, 0.4), (82.0, 0.3, 0.18, 0.6), (70.0, 0.5, 0.2, 0.55)]


def stroke(hz: float, drop: float, ring: float, pat: float) -> list:
    n = int(RATE * LENGTH)
    dry = [0.0] * n
    ph, y = 0.0, 0.0
    for i in range(n):
        t = i / RATE
        ph += hz * (1.0 + drop * math.exp(-t / 0.035)) / RATE
        a = min(1.0, t / 0.003)
        v = math.sin(2 * math.pi * ph) * math.exp(-t / ring)
        for r, g, d in ((1.59, 0.42, 0.4), (2.14, 0.26, 0.28), (2.92, 0.16, 0.18)):      # a round hide's overtones
            v += g * math.sin(2 * math.pi * ph * r + r) * math.exp(-t / (ring * d))
        y += 0.09 * (noise(i * 3 + int(hz)) - y)
        dry[i] = a * (v + pat * 2.2 * y * math.exp(-t / 0.018))
    out = dry[:]
    for ms, g in ((61, 0.16), (97, 0.12), (143, 0.09), (211, 0.06)):                     # the stone answers
        k = int(ms * RATE / 1000)
        low = 0.0
        for i in range(k, n):
            low += 0.12 * (dry[i - k] - low)
            out[i] += g * low
    fade = int(0.12 * RATE)
    for i in range(fade):
        out[n - 1 - i] *= i / fade
    top = max(abs(v) for v in out)
    return [v / top * 0.7 for v in out]


def main() -> None:
    if "war_drum" not in SOUNDS:
        sys.exit("make_sfx.SOUNDS has no war_drum")
    meta = load_json(META, {})
    meta["war_drum"] = {}
    for k, args in enumerate(TAKES, 1):
        write_wav(os.path.join(SRC, "war_drum.%d.wav" % k), stroke(*args), RATE)
        meta["war_drum"][str(k)] = {"cost": "0", "format": "synth", "rate": RATE, "seconds": LENGTH,
                                    "inf": SOUNDS["war_drum"]["inf"], "text": "synthesised by tools/synth_drum.py: %s" % (args,)}
        print("TAKE war_drum.%d  %s" % (k, args))
    save_json(META, meta)
    print("now: python tools/make_sfx.py --set=war_drum:1,2,3,4")


if __name__ == "__main__":
    main()
