"""Synthesises the Paladin's smite (#123: the stick slammed on the ice, a ring of holy light), for free.

    python tools/synth_smite.py               writes four raw takes, then:
    python tools/make_sfx.py --set=smite:1,2,3,4

smite: a deep boom (a 45-60 Hz thump falling in pitch, dying in about a third of a second), the ice cracking (a burst
of crackling noise in the first 0.15 s) and a bright bell-like shimmer over it (a few inharmonic partials, 600 Hz to
3 kHz, ringing out over a second). Each take differs in pitch, decay and mix. The takes go where make_sfx.py keeps the
other takes (assets/audio/sfx/src/smite.<k>.wav, a takes.json entry costing nothing), as synth_bow.py's do. No
randomness: the same takes every run.
"""
import math, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_sfx import META, SRC, SOUNDS, load_json, save_json, write_wav   # noqa: E402
from synth_whistle import noise   # noqa: E402

RATE = 44100
# (boom Hz, boom decay s, bell Hz, bell decay s, bell share, seconds)
TAKES = [(52.0, 0.32, 660.0, 0.7, 0.30, 1.2), (46.0, 0.38, 587.0, 0.8, 0.25, 1.3), (58.0, 0.28, 740.0, 0.6, 0.35, 1.1),
         (50.0, 0.35, 523.0, 0.9, 0.28, 1.3)]
BELL = [(1.0, 1.0), (2.76, 0.5), (5.40, 0.25), (8.93, 0.12)]   # a bell's partials (ratio, level)


def smite(boom: float, bdecay: float, bell: float, ldecay: float, share: float, length: float) -> list:
    out, lp, ph = [], 0.0, 0.0
    for i in range(int(RATE * length)):
        t = i / RATE
        f = boom * (1.0 + 0.8 * math.exp(-t / 0.04))            # the thump drops in pitch as it lands
        ph += 2 * math.pi * f / RATE
        thump = math.sin(ph) * math.exp(-t / bdecay) * min(1.0, t / 0.003)
        n = noise(i)
        lp += 0.35 * (n - lp)
        crackle = (n - lp) * math.exp(-t / 0.05) * (1.0 if (i // 300) % 3 else 0.4)   # ice breaking, in little bursts
        ring = sum(lv * math.sin(2 * math.pi * bell * r * t) * math.exp(-t * r / ldecay) for r, lv in BELL)
        ring *= min(1.0, t / 0.02)
        out.append(1.0 * thump + 0.5 * crackle + share * ring)
    top = max(abs(v) for v in out)
    return [v / top * 0.75 for v in out]


def main() -> None:
    if "smite" not in SOUNDS:
        sys.exit("make_sfx.SOUNDS has no smite")
    os.makedirs(SRC, exist_ok=True)
    meta = load_json(META, {})
    meta["smite"] = {}
    for k, args in enumerate(TAKES, 1):
        write_wav(os.path.join(SRC, "smite.%d.wav" % k), smite(*args), RATE)
        meta["smite"][str(k)] = {"cost": "0", "format": "synth", "rate": RATE, "seconds": args[-1],
                                 "inf": SOUNDS["smite"]["inf"], "text": "synthesised by tools/synth_smite.py: %s" % (args,)}
        print("TAKE smite.%d  %s" % (k, args))
    save_json(META, meta)
    print("now: python tools/make_sfx.py --set=smite:1,2,3,4")


if __name__ == "__main__":
    main()
