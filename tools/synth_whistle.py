"""Synthesises the referee's whistle (#107: the icing and offside calls, and a goalie freezing the puck), for free.

    python tools/synth_whistle.py                 writes four raw takes, then: python tools/make_sfx.py --set=whistle:1,2,3,4

A pea whistle is one shrill tone (about 2.6 to 3.1 kHz) warbled by the pea rattling in it (the pitch and the loudness
wobble 20 to 35 times a second), a little breath noise and a couple of soft overtones, blown in one short blast. Each
take differs in pitch, warble, length and how it is blown. The takes go where make_sfx.py keeps ElevenLabs' takes
(assets/audio/sfx/src/whistle.<k>.wav, with a takes.json entry costing nothing), so make_sfx.py preps, levels and
scores them like any other sound, and a paid take can replace one later (make_sfx.py --retake=whistle:2).
No randomness: the same takes every run.
"""
import json, math, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_sfx import META, SRC, SOUNDS, load_json, save_json, write_wav   # noqa: E402

RATE = 44100
# (base Hz, warble Hz, warble depth (of the pitch), seconds, blown: "one" a single blast, "two" a short double toot)
TAKES = [
    (2850.0, 28.0, 0.035, 0.62, "one"),
    (3050.0, 33.0, 0.030, 0.50, "one"),
    (2650.0, 22.0, 0.045, 0.72, "one"),
    (2950.0, 30.0, 0.040, 0.58, "two"),
]


def noise(i: int) -> float:
    """A fixed pseudo-random value in -1..1 for sample i (no random module: the same takes every run)."""
    x = (i * 1103515245 + 12345) & 0x7FFFFFFF
    x ^= x >> 13
    x = (x * 2654435761) & 0x7FFFFFFF
    return (x / 0x3FFFFFFF) - 1.0


def blast_env(t: float, length: float, blown: str) -> float:
    """The loudness of the blow at time t: a quick rise, a held note, a short fall; "two" puts a gap in it."""
    if blown == "two":
        first = length * 0.38
        gap = 0.06
        if t < first:
            return blast_env(t, first, "one")
        if t < first + gap:
            return 0.0
        return blast_env(t - first - gap, length - first - gap, "one")
    rise, fall = 0.018, 0.07
    if t < rise:
        return t / rise
    if t > length - fall:
        return max(0.0, (length - t) / fall)
    return 1.0 - 0.12 * (t / length)   # the breath tires a little


def take(base: float, warble: float, depth: float, length: float, blown: str) -> list:
    n = int(RATE * (length + 0.05))
    out = []
    phase = 0.0
    lp = 0.0
    for i in range(n):
        t = i / RATE
        w = math.sin(2 * math.pi * warble * t)
        f = base * (1.0 + depth * w) * (1.0 + 0.01 * math.sin(2 * math.pi * 3.0 * t))
        phase += 2 * math.pi * f / RATE
        tone = math.sin(phase) + 0.22 * math.sin(2 * phase + 0.4) + 0.08 * math.sin(3 * phase + 1.1)
        lp += 0.35 * (noise(i) - lp)                        # breath: noise, softened
        amp = blast_env(t, length, blown) * (0.82 + 0.18 * (0.5 + 0.5 * w))
        out.append(amp * (0.8 * tone + 0.12 * lp))
    top = max(abs(v) for v in out)
    return [v / top * 0.7 for v in out]


def main() -> None:
    if "whistle" not in SOUNDS:
        sys.exit("make_sfx.SOUNDS has no whistle")
    os.makedirs(SRC, exist_ok=True)
    meta = load_json(META, {})
    s = SOUNDS["whistle"]
    meta["whistle"] = {}
    for k, (base, warble, depth, length, blown) in enumerate(TAKES, 1):
        write_wav(os.path.join(SRC, "whistle.%d.wav" % k), take(base, warble, depth, length, blown), RATE)
        meta["whistle"][str(k)] = {"cost": "0", "format": "synth", "rate": RATE, "seconds": length, "inf": s["inf"],
                                   "text": "synthesised by tools/synth_whistle.py: %.0f Hz, warble %.0f Hz, %s blast"
                                           % (base, warble, blown)}
        print("TAKE whistle.%d  %.0f Hz, warble %.0f Hz x %.3f, %.2f s, %s" % (k, base, warble, depth, length, blown))
    save_json(META, meta)
    print("now: python tools/make_sfx.py --set=whistle:1,2,3,4")


if __name__ == "__main__":
    main()
