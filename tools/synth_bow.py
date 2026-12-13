"""Synthesises the Ranger's two sounds (#115: the arrow off the bow-stick), for free.

    python tools/synth_bow.py                 writes four raw takes of each, then:
    python tools/make_sfx.py --set=bowstring:1,2,3,4 --set=arrow_thunk:1,2,3,4

bowstring: the loose. A plucked bow string (a low fundamental, about 95 to 130 Hz, with its overtones, dying in a
quarter second, a little pitch drop as the string settles) under the arrow's whoosh leaving (noise swept up then
fading). arrow_thunk: an arrow striking: a sharp woody knock (a short click and a damped 700-1100 Hz body) and the
shaft's buzz (a fast-decaying 35-50 Hz wobble of a 300 Hz tone). Each take differs in pitch, decay and mix. The takes go
where make_sfx.py keeps ElevenLabs' takes (assets/audio/sfx/src/<name>.<k>.wav, with a takes.json entry costing
nothing), so make_sfx.py preps, levels and scores them like any other sound (the referee's whistle, synth_whistle.py,
was the first). No randomness: the same takes every run.
"""
import math, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_sfx import META, SRC, SOUNDS, load_json, save_json, write_wav   # noqa: E402
from synth_whistle import noise   # noqa: E402

RATE = 44100
# bowstring: (string Hz, decay s, whoosh share, seconds)
STRINGS = [(110.0, 0.20, 0.35, 0.55), (125.0, 0.16, 0.45, 0.5), (98.0, 0.24, 0.30, 0.6), (132.0, 0.14, 0.5, 0.45)]
# arrow_thunk: (knock Hz, buzz Hz, buzz decay s, seconds)
THUNKS = [(900.0, 42.0, 0.18, 0.4), (760.0, 36.0, 0.22, 0.45), (1080.0, 48.0, 0.15, 0.35), (820.0, 40.0, 0.2, 0.42)]


def bowstring(f0: float, decay: float, whoosh: float, length: float) -> list:
    out, lp, bp = [], 0.0, 0.0
    phase = 0.0
    for i in range(int(RATE * length)):
        t = i / RATE
        f = f0 * (1.0 + 0.04 * math.exp(-t / 0.03))            # the pluck starts a touch sharp
        phase += 2 * math.pi * f / RATE
        env = math.exp(-t / decay) * min(1.0, t / 0.002)
        s = sum(math.sin(k * phase + 0.3 * k) / k ** 1.2 * math.exp(-t * k * 3.0) for k in range(1, 8))
        n = noise(i)
        lp += 0.25 * (n - lp)
        bp = lp - bp * 0.6                                      # a rough band of air
        w_env = math.exp(-((t - 0.05) / 0.06) ** 2)              # the whoosh peaks 50 ms in
        out.append(env * s * (1.0 - whoosh) + whoosh * w_env * bp * 1.4)
    top = max(abs(v) for v in out)
    return [v / top * 0.7 for v in out]


def thunk(knock: float, buzz: float, bdecay: float, length: float) -> list:
    out = []
    for i in range(int(RATE * length)):
        t = i / RATE
        click = noise(i) * math.exp(-t / 0.003)
        body = math.sin(2 * math.pi * knock * t) * math.exp(-t / 0.025)
        wob = (0.5 + 0.5 * math.sin(2 * math.pi * buzz * t)) * math.exp(-t / bdecay)
        tone = math.sin(2 * math.pi * 300.0 * t) * wob * 0.35
        out.append(0.6 * click + 0.8 * body + tone)
    top = max(abs(v) for v in out)
    return [v / top * 0.7 for v in out]


def main() -> None:
    for name in ("bowstring", "arrow_thunk"):
        if name not in SOUNDS:
            sys.exit("make_sfx.SOUNDS has no " + name)
    os.makedirs(SRC, exist_ok=True)
    meta = load_json(META, {})
    for name, takes, fn in (("bowstring", STRINGS, bowstring), ("arrow_thunk", THUNKS, thunk)):
        meta[name] = {}
        for k, args in enumerate(takes, 1):
            write_wav(os.path.join(SRC, "%s.%d.wav" % (name, k)), fn(*args), RATE)
            meta[name][str(k)] = {"cost": "0", "format": "synth", "rate": RATE, "seconds": args[-1],
                                  "inf": SOUNDS[name]["inf"], "text": "synthesised by tools/synth_bow.py: %s" % (args,)}
            print("TAKE %s.%d  %s" % (name, k, args))
    save_json(META, meta)
    print("now: python tools/make_sfx.py --set=bowstring:1,2,3,4 --set=arrow_thunk:1,2,3,4")


if __name__ == "__main__":
    main()
