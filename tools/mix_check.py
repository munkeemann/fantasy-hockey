"""Measures the mix tools/mix_check.gd recorded (#570): python tools/mix_check.py PATH [rate]

Per bus: loudness (LUFS, ITU-R BS.1770, gated), its loudest 0.4 s and peak; how often the limiter has to work; what leaves the
game; and how far speech stands over the music and the effects while somebody talks. Needs numpy.
"""
import os, sys
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fit_sfx import db, kweight   # noqa: E402

BUSES = ("Music", "SFX", "Voices", "pre", "Master")


def moments(x: np.ndarray, rate: int) -> np.ndarray:
    """LUFS of every 0.4 s, a tenth of a second apart."""
    block, pad, p = 1 << 20, rate, np.zeros(len(x))
    for i in range(0, len(x), block):
        a = max(0, i - pad)
        part = x[a:i + block + pad]
        n = 1 << int(np.ceil(np.log2(len(part) + 1)))   # (a power of two: quick)
        y = np.fft.irfft(np.fft.rfft(part, n, axis=0) * kweight(n, rate)[:, None], n, axis=0)
        p[i:i + block] = (y ** 2).sum(1)[:len(part)][i - a:i - a + block]
    t, w = np.cumsum(np.concatenate([[0], p])), int(0.4 * rate)
    i = np.arange(0, len(p) - w, rate // 10)
    return -0.691 + 10 * np.log10(np.maximum((t[i + w] - t[i]) / w, 1e-12))


def gated(m: np.ndarray) -> float:
    a = 10 ** (m[m > -70] / 10)
    return 10 * np.log10(a[a > a.mean() / 10].mean()) if len(a) else -99.0


def true_peak(x: np.ndarray) -> float:
    """Between the samples too: four times oversampled round the loudest places."""
    top, lev = 0.0, np.abs(x).max(1)
    for i in np.argsort(lev[:len(lev) // 512 * 512].reshape(-1, 512).max(1))[-200:]:
        part = x[max(0, i * 512 - 512):i * 512 + 1024]
        up = np.fft.irfft(np.fft.rfft(part, axis=0), 4 * len(part), axis=0) * 4
        top = max(top, np.abs(up[1024:-1024] if len(up) > 3000 else up).max())
    return db(top)


def main() -> None:
    path, rate = sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 44100
    x = {b: np.fromfile("%s_%s.f32" % (path, b), np.float32).reshape(-1, 2).astype(float) for b in BUSES}
    n = min(len(v) for v in x.values())
    m = {b: moments(v[:n], rate) for b, v in x.items()}
    print("%d s" % (n // rate))
    for b in BUSES:
        print("%-7s %6.1f LUFS, loudest 0.4 s %6.1f, true peak %6.2f" % (b, gated(m[b]), m[b].max(), true_peak(x[b][:n])))
    s = np.abs(x["pre"][:n // 441 * 441]).max(1).reshape(-1, 441).max(1)
    print("before the limiter: top %.1f dB; over -1.5 dB %.1f%% of the time, over +3 dB %.2f%%" % (
        db(s.max()), 100 * (s > 10 ** (-1.5 / 20)).mean(), 100 * (s > 10 ** (3 / 20)).mean()))
    on = m["Voices"] > -26
    rest = 10 * np.log10(10 ** (m["Music"] / 10) + 10 ** (m["SFX"] / 10))
    d = (m["Voices"] - rest)[on]
    if len(d):
        print("speech %.0f%% of the time; over the music and the effects by %.1f dB (median), worst tenth %.1f, under them %.0f%% of it" % (
            100 * on.mean(), np.median(d), np.percentile(d, 10), 100 * (d < 0).mean()))


if __name__ == "__main__":
    main()
