"""The last touch on the sound effects the game plays, by the numbers (#570): the same recordings, only trimmed and levelled.

    python tools/fit_sfx.py            (fits what needs it; run it after tools/make_sfx.py or tools/synth_takes.py)
    python tools/fit_sfx.py --check    (changes nothing; exit code 1 if a file needs it)

Over every assets/audio/sfx/<name>_<set>.wav and its two more takes in more/ (the raw takes in src/ are never touched):
  late    a sound of one blow (HITS) whose quiet lead-in puts the blow more than LATE ms after the file's start: cut to
          KEEP ms before the blow. The hit is then heard when it's seen.
  small   a sound that matters in play (CLEAR) and is mostly bass, so the Steam Deck's own speakers, which play little
          under about 400 Hz, lose more than LOSS dB of it: its part above MID Hz comes up by what is lost, LIFT dB at most.
  takes   a further take heard more than SPREAD dB louder or quieter than its set's own: brought to it, MOVE dB at most.
Every change keeps the heard loudness (K-weighted, ITU-R BS.1770) and the peak under -1 dBFS. What a file came out as is noted
in src/fitted.json, so a second run leaves it alone. Needs numpy.
"""
import hashlib, json, os, sys
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_sfx import DIR, N_SETS, SRC, read_wav, set_file, write_wav   # noqa: E402
from synth_takes import KNOCKS, MORE, WAYS                             # noqa: E402

HITS = ["shot", "pass", "receive", "boards", "glass", "post", "net", "save", "faceoff", "check", "knockdown", "steal", "arrow_thunk"]
CLEAR = ["receive", "save"]
LATE, KEEP = 12.0, 3.0
LOSS, LIFT, MID = 6.0, 6.0, 600.0
SPREAD, MOVE = 1.5, 3.0
NOTES = os.path.join(SRC, "fitted.json")


def db(v: float) -> float:
    return 20 * np.log10(max(float(v), 1e-9))


def blow(x: np.ndarray, rate: int) -> float:
    """ms from the file's start to the blow: the first 5 ms within 12 dB of the loudest 5 ms."""
    w = int(rate * 0.005)
    e = np.convolve(x ** 2, np.ones(w) / w)[w - 1:]
    i = int(np.argmax(e > e.max() * 10 ** -1.2))
    hit = np.abs(x[i:i + w])
    return (i + int(np.argmax(hit > hit.max() * 0.25))) / rate * 1000


def shaped(x: np.ndarray, gain) -> np.ndarray:
    n = 2 * len(x) + 4096
    return np.fft.irfft(np.fft.rfft(x, n) * gain(n), n)[:len(x)]


def kweight(n: int, rate: int) -> np.ndarray:
    """How loud the ear takes each frequency to be (ITU-R BS.1770), for the spectrum of n samples."""
    f = np.fft.rfftfreq(n, 1 / rate)
    s = 1j * f / 38.135
    low = np.abs(s * s / (s * s + s / 0.5003 + 1))
    s, v = 1j * f / 1681.97, 10 ** (3.99984 / 20)
    return low * np.abs((v * s * s + v ** 0.49967 * s / 0.70718 + 1) / (s * s + s / 0.70718 + 1))


def heard(x: np.ndarray, rate: int, small: bool = False) -> float:
    """Loudness of the loudest 0.4 s (LUFS, a mono sound on both sides); small: on a speaker with nothing much under 400 Hz."""
    def k(n):
        r = (np.fft.rfftfreq(n, 1 / rate) / 400.0) ** 4
        return kweight(n, rate) * (r / np.sqrt(1 + r * r) if small else 1.0)
    w = int(0.4 * rate)
    t = np.cumsum(np.concatenate([[0.0], 2 * shaped(x, k) ** 2, np.zeros(w)]))
    return -0.691 + 10 * np.log10(max((t[w:] - t[:-w]).max() / w, 1e-12))


def levelled(x: np.ndarray, rate: int, want: float) -> np.ndarray:
    return x * min(10 ** ((want - heard(x, rate)) / 20), 10 ** (-1 / 20) / np.abs(x).max())


def lifted(x: np.ndarray, rate: int, up: float) -> np.ndarray:
    def g(n):
        r = (np.fft.rfftfreq(n, 1 / rate) / MID) ** 2
        return 1 + (10 ** (up / 20) - 1) * r / (1 + r)
    y = shaped(x, g)
    f = min(len(y), int(rate * 0.005))
    y[-f:] *= np.linspace(1, 0, f)
    return y


def fit(name: str, x: np.ndarray, rate: int, own: float | None) -> tuple:
    """(the sound, what was done to it). own: how loud its set's own take is, for a further take."""
    did = []
    want = heard(x, rate)
    at = blow(x, rate) if name in HITS else 0.0
    if at > LATE:
        x = x[int((at - KEEP) / 1000 * rate):].copy()
        f = int(rate * 0.0015)
        x[:f] *= np.linspace(0, 1, f)
        did.append("blow at %.0f ms, now %.0f" % (at, blow(x, rate)))
    lost = want - heard(x, rate, True)
    if name in CLEAR and lost > LOSS:
        x = levelled(lifted(x, rate, min(LIFT, lost - LOSS)), rate, want)
        did.append("small speakers lost %.1f dB, now %.1f" % (lost, heard(x, rate) - heard(x, rate, True)))
    if own is not None and abs(heard(x, rate) - own) > SPREAD:
        was = heard(x, rate)
        x = levelled(x, rate, was + float(np.clip(own - was, -MOVE, MOVE)))
        if abs(heard(x, rate) - was) > 0.3:
            did.append("%+.1f dB from its set's own, now %+.1f" % (was - own, heard(x, rate) - own))
    return x, did


def main() -> None:
    check = "--check" in sys.argv
    notes = json.load(open(NOTES)) if os.path.exists(NOTES) else {}
    todo = 0
    names = sorted({f.rsplit("_", 1)[0] for f in os.listdir(DIR) if f.endswith(".wav")})
    for n in names:
        for i in range(1, N_SETS + 1):
            own = None
            for way in [""] + (list(WAYS) if n in KNOCKS else []):
                p = os.path.join(MORE, "%s_%d%s.wav" % (n, i, way)) if way else set_file(n, i)
                if not os.path.exists(p):
                    continue
                key = os.path.basename(p)
                raw, rate = read_wav(p)
                x = np.asarray(raw, float)
                sha = hashlib.sha1(open(p, "rb").read()).hexdigest()[:12]
                did = []
                if notes.get(key) != sha:
                    x, did = fit(n, x, rate, own)
                if did:
                    todo += 1
                    print("%-16s %s" % (key[:-4], "; ".join(did)))
                    if not check:
                        write_wav(p, [float(v) for v in x], rate)
                        notes[key] = hashlib.sha1(open(p, "rb").read()).hexdigest()[:12]
                if not way:
                    own = heard(x, rate)
    if todo and not check:
        with open(NOTES, "w", newline="\n") as f:
            json.dump(notes, f, indent=1, sort_keys=True)
            f.write("\n")
    print("FIT SFX: %d files %s" % (todo, ("need it" if check else "fitted") if todo else "to fit: all well"))
    sys.exit(1 if check and todo else 0)


if __name__ == "__main__":
    main()
