"""Synthesises the Sorcerer's three sounds (#126: the ice wall and her magic attraction), for free.

    python tools/synth_ice.py                 writes four raw takes of each, then:
    python tools/make_sfx.py --set=ice_rise:1,2,3,4 --set=ice_shatter:1,2,3,4 --set=magic_pull:1,2,3,4

ice_rise: the wall bursting up: a low grinding rumble (filtered noise under a falling 60-90 Hz thump) with a run of
sharp ice cracks (short bright clicks, closer together as it rises). ice_shatter: the wall breaking: a bright glassy
crash (high-passed noise burst) and a shower of tinkles (short sine pings, 2-6 kHz, falling and dying away).
magic_pull: the puck drawn in: a soft rising shimmer (detuned sines gliding up an octave, a slow tremolo) with
sparkle pings on top. Each take differs in pitch, timing and mix. As synth_bow.py does, the takes go where
make_sfx.py keeps ElevenLabs' takes (assets/audio/sfx/src/<name>.<k>.wav, a takes.json entry costing nothing). No
randomness beyond a fixed noise table: the same takes every run.
"""
import math, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_sfx import META, SRC, SOUNDS, load_json, save_json, write_wav   # noqa: E402
from synth_whistle import noise   # noqa: E402

RATE = 44100
# ice_rise: (thump Hz, crack count, rumble decay s, seconds)
RISES = [(75.0, 9, 0.30, 0.65), (62.0, 12, 0.36, 0.65), (88.0, 7, 0.26, 0.6), (70.0, 10, 0.32, 0.65)]
# ice_shatter: (tinkle count, lowest tinkle Hz, crash decay s, seconds)
SHATTERS = [(16, 2200.0, 0.07, 0.65), (22, 2600.0, 0.06, 0.65), (12, 1900.0, 0.09, 0.6), (18, 3000.0, 0.05, 0.6)]
# magic_pull: (start Hz, sparkle count, tremolo Hz, seconds)
PULLS = [(520.0, 6, 7.0, 0.65), (440.0, 8, 9.0, 0.65), (600.0, 5, 6.0, 0.6), (480.0, 7, 8.0, 0.65)]


def _lp(xs: list, k: float) -> list:
    out, y = [], 0.0
    for x in xs:
        y += k * (x - y)
        out.append(y)
    return out


def _norm(out: list) -> list:
    top = max(abs(v) for v in out) or 1.0
    return [v / top * 0.7 for v in out]


def _ping(out: list, at: float, f: float, decay: float, amp: float) -> None:
    i0 = int(at * RATE)
    for i in range(i0, min(len(out), i0 + int(decay * 6 * RATE))):
        t = (i - i0) / RATE
        out[i] += amp * math.sin(2 * math.pi * f * t) * math.exp(-t / decay)


def ice_rise(thump: float, cracks: int, decay: float, length: float) -> list:
    n = int(RATE * length)
    rumble = _lp([noise(i) for i in range(n)], 0.04)
    out = []
    for i in range(n):
        t = i / RATE
        env = min(1.0, t / 0.01) * math.exp(-t / decay)
        f = thump * (1.0 - 0.3 * min(t / 0.2, 1.0))
        out.append(env * (2.2 * rumble[i] + 0.6 * math.sin(2 * math.pi * f * t)))
    t = 0.0
    for k in range(cracks):
        t += 0.045 * (1.0 - 0.6 * k / cracks)
        i0 = int(t * RATE)
        for i in range(i0, min(n, i0 + int(0.012 * RATE))):
            out[i] += noise(i * 7 + k) * math.exp(-(i - i0) / RATE / 0.002) * (0.9 - 0.4 * k / cracks)
        _ping(out, t, 1800.0 + 350.0 * (k % 4), 0.01, 0.25)
    return _norm(out)


def ice_shatter(tinkles: int, low: float, decay: float, length: float) -> list:
    n = int(RATE * length)
    raw = [noise(i * 3 + 11) for i in range(n)]
    lo = _lp(raw, 0.15)
    out = [(raw[i] - lo[i]) * 1.4 * math.exp(-i / RATE / decay) for i in range(n)]
    for k in range(tinkles):
        at = 0.02 + (k / tinkles) ** 1.4 * (length * 0.75)
        f = low * (1.0 + 1.6 * ((k * 7919) % 97) / 97.0)
        _ping(out, at, f, 0.03 + 0.02 * (k % 3), 0.5 * (1.0 - 0.6 * k / tinkles))
    return _norm(out)


def magic_pull(f0: float, sparks: int, trem: float, length: float) -> list:
    n = int(RATE * length)
    out = []
    ph = [0.0, 0.0, 0.0]
    for i in range(n):
        t = i / RATE
        u = t / length
        f = f0 * (2.0 ** u)                       # an octave up over the sound
        env = min(1.0, t / 0.08) * min(1.0, (length - t) / 0.18)
        v = 0.0
        for j, det in enumerate((1.0, 1.006, 2.003)):
            ph[j] += 2 * math.pi * f * det / RATE
            v += math.sin(ph[j]) * (0.5 if j < 2 else 0.25)
        out.append(env * v * (0.75 + 0.25 * math.sin(2 * math.pi * trem * t)))
    for k in range(sparks):
        _ping(out, 0.05 + k * (length - 0.15) / sparks, f0 * (4.0 + (k % 3) * 1.26), 0.02, 0.35)
    return _norm(out)


def main() -> None:
    jobs = (("ice_rise", RISES, ice_rise), ("ice_shatter", SHATTERS, ice_shatter), ("magic_pull", PULLS, magic_pull))
    for name, _, _ in jobs:
        if name not in SOUNDS:
            sys.exit("make_sfx.SOUNDS has no " + name)
    os.makedirs(SRC, exist_ok=True)
    meta = load_json(META, {})
    for name, takes, fn in jobs:
        meta[name] = {}
        for k, args in enumerate(takes, 1):
            write_wav(os.path.join(SRC, "%s.%d.wav" % (name, k)), fn(*args), RATE)
            meta[name][str(k)] = {"cost": "0", "format": "synth", "rate": RATE, "seconds": args[-1],
                                  "inf": SOUNDS[name]["inf"], "text": "synthesised by tools/synth_ice.py: %s" % (args,)}
            print("TAKE %s.%d  %s" % (name, k, args))
    save_json(META, meta)
    print("now: python tools/make_sfx.py --set=ice_rise:1,2,3,4 --set=ice_shatter:1,2,3,4 --set=magic_pull:1,2,3,4")


if __name__ == "__main__":
    main()
