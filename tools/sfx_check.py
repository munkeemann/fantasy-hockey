"""Numbers for every sound effect in play, for when nobody can listen:

    python tools/sfx_check.py            (exit code 1 if any sound is flagged)

Per assets/audio/sfx/<name>_<set>.wav (sets 1-4): length, peak (dBFS), loudness (RMS dBFS of its loud part, what
make_sfx.py levels to), crest (peak over loudness), attack (ms to half the peak), tail (the last 30 ms against the
loudness: a one-shot should have died away, a loop shouldn't), clipped samples, brightness (zero crossings, as Hz)
and make_sfx.py's score. Flags: missing / silent / clipped / longer than its "max" / shorter than 60 ms / quieter
than asked by more than 6 dB / a one-shot cut off while still loud / not mono 16-bit. Also checks every .wav in the
folder is a set file of a sound make_sfx.py knows, sets.json gives every sound four takes, and every take in
src/takes.json has its raw file. Adapted from Slampipe's tools/sfx_check.py.
"""
import array, math, os, sys, wave

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_sfx import DIR, SRC, META, SETS, SCORES, SOUNDS, N_SETS, load_json, loud_rms, set_file   # noqa: E402


def read(path: str) -> tuple:
    with wave.open(path, "rb") as w:
        rate, ch, sw, n = w.getframerate(), w.getnchannels(), w.getsampwidth(), w.getnframes()
        raw = w.readframes(n)
    a = array.array("h")
    a.frombytes(raw)
    x = [v / 32768.0 for v in a[::ch]]
    return x, rate, ch, sw


def db(v: float) -> float:
    return 20 * math.log10(max(v, 1e-9))


def main() -> None:
    bad = 0
    print("%-12s %5s %6s %7s %7s %6s %7s %7s %5s %8s %6s  %s" % ("sound", "take", "len s", "peak", "loud", "crest", "atk ms",
                                                              "tail", "clip", "bright", "score", "flags"))
    sets = load_json(SETS, {})
    scores = load_json(SCORES, {})
    for name, s in SOUNDS.items():
        ks = sets.get(name, [])
        if len(ks) != N_SETS:
            print("%-12s has %d takes in sets.json, wants %d" % (name, len(ks), N_SETS))
            bad += 1
        for i in range(1, N_SETS + 1):
            f = set_file(name, i)
            fn = "%s_%d" % (name, i)
            k = ks[i - 1] if i - 1 < len(ks) else None
            if not os.path.exists(f):
                print("%-12s MISSING" % fn)
                bad += 1
                continue
            flags = []
            x, rate, ch, sw = read(f)
            n = len(x)
            length = n / rate
            peak = max((abs(v) for v in x), default=0.0)
            loud = loud_rms(x, rate)
            atk = next((j for j in range(n) if abs(x[j]) >= peak * 0.5), 0) / rate * 1000
            t = x[-int(rate * 0.03):]
            tail = db(math.sqrt(sum(v * v for v in t) / max(1, len(t)))) - loud
            clip = sum(1 for v in x if abs(v) >= 0.999)
            zc = sum(1 for j in range(1, n) if (x[j - 1] < 0) != (x[j] < 0))
            bright = zc / max(length, 1e-6) / 2
            if peak < 10 ** (-30 / 20):
                flags.append("SILENT")
            if clip > 3:
                flags.append("CLIPPED")
            if length > float(s["max"]) + 0.05:
                flags.append("TOO LONG")
            if length < 0.06:
                flags.append("TOO SHORT")
            if loud < float(s["lk"]) - 6:
                flags.append("QUIET (asked %d)" % s["lk"])
            if not s.get("loop") and tail > -14:
                flags.append("CUT OFF LOUD")
            if ch != 1 or sw != 2:
                flags.append("NOT MONO 16-BIT")
            bad += bool(flags)
            sc = scores.get(name, {}).get(str(k), {})
            print("%-12s %5s %6.2f %7.1f %7.1f %6.1f %7.0f %7.1f %5d %6.0fHz %6s  %s%s" % (
                fn, k, length, db(peak), loud, db(peak) - loud, atk, tail, clip, bright, sc.get("score", "?"),
                " ".join(flags) or "ok", ("   (" + ", ".join(sc.get("why", [])) + ")") if sc.get("why") else ""))
    known = {"%s_%d.wav" % (n, i) for n in SOUNDS for i in range(1, N_SETS + 1)}
    extra = [f for f in os.listdir(DIR) if f.endswith(".wav") and f not in known]
    # #484: the two more takes of a set (tools/synth_takes.py): there, as loud as the set's own, none clipped
    from synth_takes import KNOCKS, MORE, WAYS
    want = {"%s_%d%s.wav" % (n, i, w) for n in KNOCKS for i in range(1, N_SETS + 1) for w in WAYS}
    have = {f for f in os.listdir(MORE) if f.endswith(".wav")} if os.path.isdir(MORE) else set()
    odd = ["more/%s %s" % (f, "missing" if f in want else "unknown") for f in sorted(want ^ have)]
    for f in sorted(want & have):
        x, rate, ch, sw = read(os.path.join(MORE, f))
        own = loud_rms(read(os.path.join(DIR, f[:-5] + ".wav"))[0], rate)
        if sum(1 for v in x if abs(v) >= 0.999) > 3 or abs(loud_rms(x, rate) - own) > 4 or ch != 1 or sw != 2:
            odd.append("more/%s: %.1f dB against the set's %.1f" % (f, loud_rms(x, rate), own))
    for f in odd:
        print("MORE TAKES: " + f)
    bad += len(odd)
    for f in extra:
        print("EXTRA file not a set of a sound in make_sfx.SOUNDS: %s" % f)
    lost = []
    meta = load_json(META, {})
    for name, ks in meta.items():
        for k in ks:
            f = os.path.join(SRC, "%s.%s.wav" % (name, k))
            if not os.path.exists(f):
                lost.append(os.path.relpath(f, DIR))
    for f in lost:
        print("TAKE FILE MISSING: %s" % f)
    bad += len(extra) + len(lost)
    ntakes = sum(len(v) for v in meta.values())
    print("SFX CHECK %s: %d sounds x %d sets, %d raw takes, %d flagged" % (
        "PASS" if bad == 0 else "FAIL", len(SOUNDS), N_SETS, ntakes, bad))
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
