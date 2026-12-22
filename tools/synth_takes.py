"""More takes of the sounds heard most, for free (#484: hits, passes, catches and shots "that don't sound the same every
time"): out of every set's own file two more, as if the same thing had been struck again a little differently.

    python tools/synth_takes.py [--only=shot,pass]       (tools/make_sfx.py runs it for the sounds whose sets it writes)

assets/audio/sfx/more/<name>_<set>b.wav and ...c.wav, from assets/audio/sfx/<name>_<set>.wav. Each keeps the set's
character (so Settings' Sound set and the picks on the design page still mean what they did) and its loudness, and changes
what changes when a person hits the same thing twice: b is struck fuller and slower (a little lower and darker), c nearer
the edge (a little higher, brighter and shorter); two bands of the sound come up or go down (another spot on the stick,
another plank); and a small second knock of the same stuff (KNOCKS: wood, leather, planks, glass, armour) lands a few
milliseconds off. scripts/audio.gd (MORE) plays the three in turn, never one twice running. The same files every run.
Needs numpy.
"""
import os, sys, zlib
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_sfx import DIR, N_SETS, loud_rms, read_wav, set_file, write_wav   # noqa: E402

MORE = os.path.join(DIR, "more")
# what the small second knock is: tones (Hz), how long they ring (s), the share of noise, how loud against the sound
WOOD, LEATHER = ((520, 1130, 1870), 0.010, 0.5, 0.30), ((110, 190, 320), 0.022, 0.7, 0.35)
PLANKS, GLASS = ((150, 265, 480), 0.030, 0.35, 0.35), ((1450, 2320, 3700), 0.022, 0.2, 0.22)
ARMOUR, CHIME = ((640, 1720, 2900), 0.016, 0.4, 0.22), ((2100, 3150, 4230), 0.050, 0.0, 0.16)
KNOCKS = {"shot": WOOD, "pass": WOOD, "receive": WOOD, "steal": WOOD, "boards": PLANKS, "glass": GLASS, "save": LEATHER,
          "check": LEATHER, "knockdown": ARMOUR, "ward_chime": CHIME}
WAYS = {"b": {"pitch": 0.955, "tilt": -0.22, "short": 0.0, "at": (0.004, 0.012)},
        "c": {"pitch": 1.05, "tilt": 0.2, "short": 0.55, "at": (0.007, 0.022)}}


def again(x: np.ndarray, rate: int, name: str, way: str, rnd: np.random.Generator) -> np.ndarray:
    w = WAYS[way]
    p = w["pitch"] * (1 + rnd.uniform(-0.012, 0.012))
    y = np.interp(np.arange(0, len(x) - 1, p), np.arange(len(x)), x)
    f = np.fft.rfftfreq(2 * len(y), 1 / rate)
    k = (np.clip(f, 120, 9000) / 1000.0) ** w["tilt"]
    lf = np.log2(np.maximum(f, 20))
    for sign in rnd.permutation([1, -1]):
        k *= 10 ** (sign * rnd.uniform(3, 5.5) / 20 * np.exp(-((lf - np.log2(rnd.uniform(250, 4500))) / 0.45) ** 2))
    y = np.fft.irfft(np.fft.rfft(y, 2 * len(y)) * k)[:len(y)]
    top = int(np.argmax(np.abs(y)))
    t = np.arange(len(y)) / rate
    if w["short"]:
        y *= np.exp(-np.maximum(t - top / rate, 0) / (w["short"] * len(y) / rate))
    tones, ring, dust, loud = KNOCKS[name]
    at = min(top / rate + rnd.uniform(*w["at"]), t[-1] * 0.6)
    s = np.maximum(t - at, 0)
    on = (t >= at) * np.minimum(s / 0.0006, 1) * np.exp(-s / ring)
    kn = sum(np.sin(2 * np.pi * q * rnd.uniform(0.93, 1.07) * s) / (1 + i) for i, q in enumerate(tones)) / 1.8
    air = np.convolve(rnd.uniform(-1, 1, len(y)), np.ones(5) / 5, "same") * 1.6
    y = y + np.abs(y).max() * loud * on * ((1 - dust) * kn + dust * air)
    fade = min(len(y), int(rate * 0.02))
    y[-fade:] *= np.linspace(1, 0, fade)
    head = int(rate * 0.001)
    y[:head] *= np.linspace(0, 1, head)
    return y


def make(names: list) -> None:
    """The two more takes of every set of those sounds (the ones that have any)."""
    os.makedirs(MORE, exist_ok=True)
    for n in names:
        if n not in KNOCKS:
            continue
        for i in range(1, N_SETS + 1):
            src = set_file(n, i)
            if not os.path.exists(src):
                continue
            x, rate = read_wav(src)
            want = loud_rms(list(x), rate)
            for way in WAYS:
                rnd = np.random.default_rng(zlib.crc32(("%s %d %s" % (n, i, way)).encode()))
                y = again(np.asarray(x, float), rate, n, way, rnd)
                y *= min(10 ** ((want - loud_rms(list(y), rate)) / 20), 10 ** (-1 / 20) / np.abs(y).max())
                write_wav(os.path.join(MORE, "%s_%d%s.wav" % (n, i, way)), [float(v) for v in y], rate)
        print("MORE %s: %d files" % (n, N_SETS * len(WAYS)))


if __name__ == "__main__":
    only = next((a[7:].split(",") for a in sys.argv[1:] if a.startswith("--only=")), None)
    make(only or list(KNOCKS))
