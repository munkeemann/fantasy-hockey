"""Runs the balance suite (ticket 243) and adds it up.

    python tools/balance_suite.py run [--quick] [--jobs=4] [--seed=1] [--parts=shoot,match] [--dir=build/balance_suite/full]
    python tools/balance_suite.py show <dir> [prefix]      the numbers with their 95% intervals, as they stand
    python tools/balance_suite.py report <dir>             docs/balance/: results.json, the CSVs, tables.md, the charts

`run` cuts every part of tools/balance_suite.gd into chunks and runs `--jobs` of them at once at below-normal priority.
Each chunk writes its own JSON when it's done, so a stopped run goes on where it was (the same command again). --quick
is about 10 minutes; the full run about 80 with 4 jobs. Godot comes from the GODOT environment variable or the PATH.

Intervals: a yes/no metric's is Wilson's, any other's the normal one. Class strength in matches (`fit`): every skater is
worth so much to its team, a team the sum of its three; a logistic fit on won or lost (Bradley-Terry with three a side)
and a least-squares fit on goal difference, each from 8 classes' worth centred on their average. The intervals are from
refitting on resampled match-ups (both ends of a match-up stay together: they share a seed).
"""
import glob
import json
import math
import os
import random
import shutil
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
EIGHT = ["barbarian", "paladin", "monk", "ranger", "druid", "sorcerer", "cleric", "rogue"]
# part -> chunks in the full run (about 3 to 5 minutes each), the long ones first
CHUNKS = {"match": 48, "uses": 14, "shoot": 10, "duel": 8, "tips": 8, "pass": 6, "check": 6, "stick": 3, "block": 4,
          "loose": 3, "factions": 1, "skate": 1}
QUICK = 0.12


def godot():
    g = os.environ.get("GODOT") or shutil.which("godot")
    if not g:
        sys.exit("set GODOT to the console build of Godot")
    return g


# --- Running ---------------------------------------------------------------------------------------------------------

def run(opts):
    quick = "quick" in opts
    scale = float(opts.get("scale", QUICK if quick else 1.0))
    out = os.path.join(ROOT, opts.get("dir", "build/balance_suite/" + ("quick" if quick else "full")))
    os.makedirs(out, exist_ok=True)
    seed = opts.get("seed", "1")
    parts = opts["parts"].split(",") if "parts" in opts else list(CHUNKS)
    todo = []
    for p in parts:
        n = CHUNKS[p] if not quick else max(1, round(CHUNKS[p] / 6))
        for i in range(n):
            path = os.path.join(out, "%s_%d.json" % (p, i))
            if not os.path.exists(path):
                todo.append((p, i, n, path))
    jobs = int(opts.get("jobs", "4"))
    t0 = time.time()
    print("%d chunks to run, %d at once, into %s" % (len(todo), jobs, os.path.relpath(out, ROOT)), flush=True)
    running, failed, done = [], [], 0
    flags = getattr(subprocess, "BELOW_NORMAL_PRIORITY_CLASS", 0) | getattr(subprocess, "CREATE_NO_WINDOW", 0)
    try:
        while todo or running:
            while todo and len(running) < jobs:
                p, i, n, path = todo.pop(0)
                cmd = [godot(), "--headless", "--path", ROOT, "--script", "res://tools/balance_suite.gd", "--",
                       "--part=" + p, "--chunk=%d" % i, "--chunks=%d" % n, "--scale=%s" % scale, "--seed=" + seed,
                       "--out=" + path.replace(os.sep, "/")]
                log = open(path + ".log", "w")
                running.append((subprocess.Popen(cmd, stdout=log, stderr=subprocess.STDOUT, creationflags=flags), p, i, path,
                                time.time(), log))
            time.sleep(1.0)
            for r in running[:]:
                proc, p, i, path, t, log = r
                if proc.poll() is None:
                    if time.time() - t > 3600:
                        proc.kill()
                    continue
                running.remove(r)
                log.close()
                done += 1
                ok = os.path.exists(path)
                if ok:
                    os.remove(path + ".log")
                else:
                    failed.append("%s_%d" % (p, i))
                print("%5.0f s  %s %d %s in %.0f s (%d left)" % (time.time() - t0, p, i, "done" if ok else "FAILED",
                                                                 time.time() - t, len(todo) + len(running)), flush=True)
    finally:
        for r in running:
            r[0].kill()
    print("ran %d chunks in %.1f min%s" % (done, (time.time() - t0) / 60, "; FAILED " + ", ".join(failed) if failed else ""))
    return 1 if failed else 0


# --- Adding up -------------------------------------------------------------------------------------------------------

def load(d):
    """Every chunk in `d` added up: ({key: {metric: [n, sum, sumsq]}}, [games], {part: seconds})."""
    acc, games, secs = {}, [], {}
    for f in sorted(glob.glob(os.path.join(d, "*.json"))):
        with open(f, encoding="utf-8") as fh:
            j = json.load(fh)
        if "acc" not in j:
            continue
        secs[j["part"]] = secs.get(j["part"], 0.0) + j["seconds"]
        games += j["games"]
        for k, ms in j["acc"].items():
            a = acc.setdefault(k, {})
            for m, v in ms.items():
                s = a.setdefault(m, [0, 0.0, 0.0])
                for x in range(3):
                    s[x] += v[x]
    return acc, games, secs


def wilson(p, n, z=1.96):
    if n <= 0:
        return 0.0, 1.0
    d = 1 + z * z / n
    c = (p + z * z / (2 * n)) / d
    h = z * math.sqrt(p * (1 - p) / n + z * z / (4 * n * n)) / d
    return c - h, c + h


def stat(s):
    """(mean, low, high, n) of a [n, sum, sumsq]."""
    n, t, q = s
    if n == 0:
        return float("nan"), float("nan"), float("nan"), 0
    m = t / n
    if abs(t - q) < 1e-9 and 0 <= m <= 1:
        lo, hi = wilson(m, n)
        return m, lo, hi, n
    se = math.sqrt(max(q / n - m * m, 0.0) / max(n - 1, 1))
    return m, m - 1.96 * se, m + 1.96 * se, n


def pool(acc, metric, want):
    """One metric over every key `want` (a function of the key's pieces) takes, added up."""
    s = [0, 0.0, 0.0]
    for k, ms in acc.items():
        if metric in ms and want(k.split("|")):
            for x in range(3):
                s[x] += ms[metric][x]
    return s


def diff(a, b):
    """(a - b, low, high) of two [n, sum, sumsq], as if separate samples (they share reps, so it's on the wide side)."""
    if not a[0] or not b[0]:
        return float("nan"), float("nan"), float("nan")
    ma, mb = a[1] / a[0], b[1] / b[0]
    va = max(a[2] / a[0] - ma * ma, 0) / max(a[0] - 1, 1)
    vb = max(b[2] / b[0] - mb * mb, 0) / max(b[0] - 1, 1)
    h = 1.96 * math.sqrt(va + vb)
    return ma - mb, ma - mb - h, ma - mb + h


# --- The fit ---------------------------------------------------------------------------------------------------------

def solve(a, b):
    n = len(b)
    m = [row[:] + [b[i]] for i, row in enumerate(a)]
    for c in range(n):
        p = max(range(c, n), key=lambda r: abs(m[r][c]))
        m[c], m[p] = m[p], m[c]
        for r in range(n):
            if r != c:
                f = m[r][c] / m[c][c]
                if f:
                    m[r] = [x - f * y for x, y in zip(m[r], m[c])]
    return [m[i][n] / m[i][i] for i in range(n)]


def fit_once(rows, classes, logistic):
    """rows: (x by class, y) with y the goal difference or the win share; returns each class's worth, centred on the
    eight. A small ridge keeps it solvable (only differences between classes are known)."""
    k = len(classes)
    w = [0.0] * k
    for _ in range(12 if logistic else 1):
        a = [[1e-3 if i == j else 0.0 for j in range(k)] for i in range(k)]
        b = [-1e-3 * x for x in w]
        for x, y in rows:
            nz = [i for i in range(k) if x[i]]
            z = sum(w[i] * x[i] for i in nz)
            p = 1 / (1 + math.exp(-z)) if logistic else z
            h = max(p * (1 - p), 1e-6) if logistic else 1.0
            for i in nz:
                b[i] += x[i] * (y - p)
                for j in nz:
                    a[i][j] += h * x[i] * x[j]
        w = [u + v for u, v in zip(w, solve(a, b))]
    mean = sum(w[classes.index(c)] for c in EIGHT) / 8
    return [u - mean for u in w]


def fit(games, boots=300, seed=1):
    """{class: {"win": (win share of an average team with him in it for an average skater, low, high),
    "goals": (goals a match, low, high), "games": matches with him}}"""
    classes = EIGHT + (["orc"] if any("orc" in g["a"] for g in games) else [])
    pairs = {}
    for g in games:
        x = [g["a"].count(c) - g["b"].count(c) for c in classes]
        win = 0.5 if g["draw"] else (1.0 if g["ga"] > g["gb"] else 0.0)
        pairs.setdefault((g["set"], g["seed"], tuple(g["a"]), tuple(g["b"])), []).append((x, win, g["ga"] - g["gb"]))
    groups = list(pairs.values())
    rng = random.Random(seed)

    def both(gs):
        rows = [r for g in gs for r in g]
        return (fit_once([(x, w) for x, w, _ in rows], classes, True), fit_once([(x, d) for x, _, d in rows], classes, False))
    win0, gd0 = both(groups)
    bw, bg = [], []
    for _ in range(boots):
        w, d = both([rng.choice(groups) for _ in groups])
        bw.append(w)
        bg.append(d)

    def band(bs, i):
        v = sorted(b[i] for b in bs)
        return v[int(0.025 * len(v))], v[min(int(0.975 * len(v)), len(v) - 1)]
    share = lambda z: 1 / (1 + math.exp(-z))
    out = {}
    for i, c in enumerate(classes):
        lo, hi = band(bw, i)
        glo, ghi = band(bg, i)
        out[c] = {"win": (share(win0[i]), share(lo), share(hi)), "goals": (gd0[i], glo, ghi),
                  "games": sum(1 for g in games if c in g["a"] + g["b"])}
    return out


# --- Showing ---------------------------------------------------------------------------------------------------------

def show(d, prefix=""):
    acc, games, secs = load(d)
    print("seconds of one process:", {k: round(v) for k, v in secs.items()})
    for k in sorted(acc):
        if k.startswith(prefix):
            print(k, " ".join("%s %.3f [%.3f, %.3f]" % ((m,) + stat(v)[:3]) for m, v in acc[k].items()),
                  "n=%d" % max(v[0] for v in acc[k].values()))
    if games and (not prefix or prefix.startswith("match")):
        for s in sorted({g["set"] for g in games}):
            gs = [g for g in games if g["set"] == s]
            print(s, len(gs), "goals a game %.2f" % (sum(g["ga"] + g["gb"] for g in gs) / len(gs)),
                  "draws %d" % sum(g["draw"] for g in gs))


def main():
    if len(sys.argv) < 2 or sys.argv[1] not in ("run", "show", "report"):
        sys.exit(__doc__)
    pos = [a for a in sys.argv[2:] if not a.startswith("--")]
    opts = dict((a[2:].split("=", 1) + ["1"])[:2] for a in sys.argv[2:] if a.startswith("--"))
    if sys.argv[1] == "run":
        sys.exit(run(opts))
    if sys.argv[1] == "show":
        show(pos[0], pos[1] if len(pos) > 1 else "")
    else:
        sys.path.insert(0, os.path.join(ROOT, "tools", "balance"))
        import report
        report.write(pos[0], ROOT)


if __name__ == "__main__":
    main()
