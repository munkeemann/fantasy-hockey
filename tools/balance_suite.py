"""Runs the balance suite (ticket 243) and adds it up. docs/balance/README.md says which command a change needs.

    python tools/balance_suite.py check --class=monk           after a change to one class: every drill it is in, at the
                                                               full run's size, old against new (add --matches: his 3v3s)
    python tools/balance_suite.py check --ability=burst        ... to one ability: only what measures it
    python tools/balance_suite.py check --part=shoot,tips      ... to one part of the game: every class in it
    python tools/balance_suite.py check --quick                a look at everything, at an eighth of the size
    python tools/balance_suite.py run                          the full run; then `save` and `report`
    python tools/balance_suite.py save <dir> full|quick        keeps a run as the numbers later ones are set against
    python tools/balance_suite.py report                       docs/balance/: the CSVs, tables.md, the charts
    python tools/balance_suite.py compare <dir> full|quick|<another dir>    two runs against each other
    python tools/balance_suite.py show <dir> [prefix]          the numbers with their 95% intervals, as they stand
    python tools/balance_suite.py fit <dir>                    the class strengths, and what Y is worth in whole matches
    python tools/balance_suite.py fitcheck [dir]               the fit tried on made-up results with known strengths (3 min; the December classes too)

All pieces at once on GitHub's machines instead of this PC (#290): .github/workflows/balance.yml; docs/balance/README.md.
Each machine plays `run --share=3/20`: the third of twenty shares.

`run` and `check` take --jobs=4 --seed=1 --scale=X --dir=PATH --classes=a,b --parts=a,b too. They cut every part of
tools/balance_suite.gd into chunks and run --jobs of them at once at below-normal priority. Each chunk writes its own JSON
when it's done, so a stopped run goes on where it was (the same command again), unless the game's or the suite's code has
changed since: then it starts over. Godot comes from the GODOT environment variable or the PATH.

A check plays the very moments of the saved run again, from the same seeds. So what a change didn't touch comes out the
same to the last digit, and what moved is said to be CHANGED or only inside the noise.

Intervals: a yes/no metric's is Wilson's, any other's the normal one. Class strength in matches (`fit`): every skater is
worth so much to its team, a team the sum of its three; a logistic fit on won or lost (Bradley-Terry with three a side)
and a least-squares fit on goal difference, each from 8 classes' worth centred on their average. The intervals are from
refitting on resampled match-ups (both ends of a match-up stay together: they share a seed). Only one-class and mixed
teams of the eight count for it. The December classes (NEW, #447) are fitted a second time round, their own match-ups
added, against the same average of the eight: a run without them fits as ever, and the eight's numbers never move for them.
"""
import glob
import hashlib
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
NEW = ["dragon", "bulwark", "riftweaver", "bard"]      # the December classes; as tools/balance/kit.gd's
# part -> chunks in the full run (about 200 s each on GitHub's machines, so that no machine is left with one long one)
CHUNKS = {"match": 148, "uses": 30, "shoot": 44, "tips": 11, "pass": 10, "duel": 16, "check": 7, "stick": 4, "block": 5,
          "loose": 2, "factions": 1, "skate": 1}
# about how long a chunk of each takes there, s: what --share deals the chunks out by (21 December's run of the eight and
# the orc, times what the December classes add)
SECS = {"match": 200, "uses": 206, "shoot": 200, "tips": 203, "pass": 209, "duel": 196, "check": 190, "stick": 186,
        "block": 220, "loose": 178, "factions": 183, "skate": 2}
QUICK = 0.12
DRILLS = [p for p in CHUNKS if p not in ("match", "factions")]
FREE_Y_PARTS = "uses,duel,loose"               # what measures a Y without the puck, and one with it
PUCK_Y_PARTS = "uses,duel,shoot,pass,check,stick,skate"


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
    fresh(out, opts, scale)
    extra = ["--%s=%s" % (k, opts[k]) for k in ("classes", "ability", "sets", "drills") if k in opts]
    seed = opts.get("seed", "1")
    parts = opts["parts"].split(",") if "parts" in opts else list(CHUNKS)
    todo = []
    for p in parts:
        n = max(1, round(CHUNKS[p] * min(scale * 1.4 * (0.4 if "classes" in opts else 1.0), 1.0)))
        for i in range(n):
            todo.append((p, i, n, os.path.join(out, "%s_%d.json" % (p, i))))
    if "share" in opts:
        todo = deal(todo, *map(int, opts["share"].split("/")))
    todo = [t for t in todo if not os.path.exists(t[3])]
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
                       "--out=" + path.replace(os.sep, "/")] + extra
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


def deal(todo, k, of):
    """Machine k's chunks (1 to `of`): the longest dealt first, each to the machine with the least to do so far."""
    hands = [[0, i, []] for i in range(of)]
    for t in sorted(todo, key=lambda t: (-SECS[t[0]], t[0], t[1])):
        h = min(hands)
        h[0] += SECS[t[0]]
        h[2].append(t)
    return hands[k - 1][2]


def fresh(out, opts, scale):
    """Clears `out` if what is in it came from other code or other flags: old chunks must never pass for new ones."""
    h = hashlib.sha256()
    for f in sorted(glob.glob(os.path.join(ROOT, "scripts", "sim", "*.gd")) + glob.glob(os.path.join(ROOT, "tools", "balance", "*.gd"))):
        with open(f, "rb") as fh:
            h.update(fh.read().replace(b"\r\n", b"\n"))
    mark = {"code": h.hexdigest(), "scale": scale, "seed": opts.get("seed", "1"), "classes": opts.get("classes", ""),
            "ability": opts.get("ability", ""), "sets": opts.get("sets", ""), "drills": opts.get("drills", "")}
    path = os.path.join(out, "run.json")
    try:
        with open(path, encoding="utf-8") as fh:
            was = json.load(fh)
    except (OSError, ValueError):
        was = None
    if was == mark:
        return
    old = [f for p in CHUNKS for f in glob.glob(os.path.join(out, p + "_*.json"))]
    if old:
        print("the game or the flags changed since %s was made: starting it over" % os.path.relpath(out, ROOT))
    for f in old:
        os.remove(f)
    with open(path, "w", encoding="utf-8") as fh:
        json.dump(mark, fh)


def check(opts):
    """Runs the part of the suite a change can touch and sets it against the saved run."""
    rep = reporter()
    name = "quick" if "quick" in opts else "full"
    old = rep.saved(ROOT, name)
    if old is None:
        sys.exit("no docs/balance/results_%s.json to compare with: run the suite and `save` it first" % name)
    for a, b in (("class", "classes"), ("part", "parts")):
        if a in opts:
            opts[b] = opts.pop(a)
    ability = opts.get("ability")
    if ability:
        if ability not in rep.ABILITIES:
            sys.exit("no ability %s (%s)" % (ability, ", ".join(rep.ABILITIES)))
        opts["classes"] = rep.ABILITIES[ability]
        opts.setdefault("parts", PUCK_Y_PARTS if ability in rep.PUCK else FREE_Y_PARTS + (",block" if ability == "ward" else ""))
    classes = opts["classes"].split(",") if "classes" in opts else rep.RANKED
    for c in classes:
        if c not in rep.RANKED:
            sys.exit("no class %s (%s)" % (c, ", ".join(rep.RANKED)))
    if "parts" not in opts and name == "full":
        opts["parts"] = ",".join(DRILLS)
    if "matches" in opts:
        opts["parts"] = ",".join([p for p in opts["parts"].split(",") if p != "match"] + ["match"]) if "parts" in opts else None
        if opts["parts"] is None:
            del opts["parts"]
        opts.setdefault("sets", ",".join((["single,mixed"] if any(c not in NEW for c in classes) else []) +
                                         (["single_new,mixed_new"] if any(c in NEW for c in classes) else [])))
    opts.setdefault("seed", str(old["seed"]))
    opts.setdefault("dir", "build/balance_suite/check_" + "_".join(
        [name] + ([ability] if ability else classes if "classes" in opts else [])))
    failed = run(opts)
    out = os.path.join(ROOT, opts["dir"])
    parts = opts["parts"].split(",") if "parts" in opts else None
    print()
    rep.compare(rep.read_run(out, parts), old, classes, parts)
    return failed


def reporter():
    sys.path[:0] = [os.path.join(ROOT, "tools", "balance"), os.path.join(ROOT, "tools")]
    import report
    return report


# --- Adding up -------------------------------------------------------------------------------------------------------

def load(d, parts=None):
    """Every chunk in `d` (only of `parts`, if given) added up: ({key: {metric: [n, sum, sumsq]}}, [games], {part: seconds})."""
    acc, games, secs = {}, [], {}
    for f in sorted(glob.glob(os.path.join(d, "*.json"))):
        with open(f, encoding="utf-8") as fh:
            j = json.load(fh)
        if "acc" not in j or parts and j["part"] not in parts:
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
    return max(c - h, 0.0), min(c + h, 1.0)


def stat(s, metric=""):
    """(mean, low, high, n) of a [n, sum, sumsq]. `metric` starting "d_" or "min_" is a difference (on less off), which
    can be below nothing: never a yes/no, however few of them were."""
    n, t, q = s
    if n == 0:
        return float("nan"), float("nan"), float("nan"), 0
    m = t / n
    signed = metric.startswith(("d_", "min_"))
    if abs(t - q) < 1e-9 and 0 <= m <= 1 and not signed:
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


def diff(a, b, metric=""):
    """(a - b, low, high) of two [n, sum, sumsq], as if separate samples (they share reps, so it's on the wide side). Two
    shares get Newcombe's interval, from their two Wilson ones: the normal one is far too sure near 0 or 100%."""
    if not a[0] or not b[0]:
        return float("nan"), float("nan"), float("nan")
    ma, mb = a[1] / a[0], b[1] / b[0]
    if not metric.startswith(("d_", "min_")) and all(abs(v[1] - v[2]) < 1e-6 and 0 <= v[1] <= v[0] for v in (a, b)):
        (al, ah), (bl, bh) = wilson(ma, a[0]), wilson(mb, b[0])
        return ma - mb, ma - mb - math.hypot(ma - al, bh - mb), ma - mb + math.hypot(ah - ma, mb - bl)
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


RANKING = ("single", "mixed")      # the sets the eight are ranked on: nothing with an orc, a Dangler or a Y switched off
ORC = ("orc", "barb_v_orc")        # ... and the ones the orc's own number needs on top
RANKING_NEW = ("single_new", "mixed_new")      # ... and the December classes'


def groups_of(games, sets, classes):
    """The match-ups of `sets`, each a list of its games (both ends): (what team A has more of by class, as [(class's
    number, how many)], A's win share, A's goal difference). A draw is half a win."""
    pairs = {}
    for g in games:
        if g["set"] in sets:
            x = [g["a"].count(c) - g["b"].count(c) for c in classes]
            win = 0.5 if g["draw"] else (1.0 if g["ga"] > g["gb"] else 0.0)
            pairs.setdefault((g["set"], g["seed"], tuple(g["a"]), tuple(g["b"])), []).append(
                ([(i, v) for i, v in enumerate(x) if v], win, g["ga"] - g["gb"]))
    return list(pairs.values())


def slopes(group, w, logistic):
    """A match-up's part of the fit's equations at the worths `w`: (gradient, its curvature as {(i, j): number})."""
    g, h = [0.0] * len(w), {}
    for nz, win, gd in group:
        z = sum(w[i] * v for i, v in nz)
        p = 1 / (1 + math.exp(-z)) if logistic else z
        q = max(p * (1 - p), 1e-6) if logistic else 1.0
        for i, v in nz:
            g[i] += v * ((win if logistic else gd) - p)
            for j, u in nz:
                h[i, j] = h.get((i, j), 0.0) + q * v * u
    return g, h


def newton(parts, w):
    """One step of the fit from `w`. A small ridge keeps it solvable (only differences between classes are known)."""
    k = len(w)
    a = [[1e-3 if i == j else 0.0 for j in range(k)] for i in range(k)]
    b = [-1e-3 * x for x in w]
    for n, (g, h) in parts:
        for i in range(k):
            b[i] += n * g[i]
        for (i, j), v in h.items():
            a[i][j] += n * v
    return [u + v for u, v in zip(w, solve(a, b))]


def fit_once(groups, classes, logistic):
    """Each class's worth (log odds, or goals), centred on the eight's average."""
    w = [0.0] * len(classes)
    for _ in range(25 if logistic else 1):
        was, w = w, newton([(1, slopes(g, w, logistic)) for g in groups], w)
        if max(abs(u - v) for u, v in zip(was, w)) < 1e-7:
            break
    return centred(w)


def centred(w):
    """(The eight come first in every list of classes the fit is given.)"""
    mean = sum(w[:8]) / 8
    return [u - mean for u in w]


def worths(groups, classes, logistic, boots, rng):
    """(each class's worth, the same from `boots` resamplings of the match-ups). A resampling is one Newton step from
    the full fit: exact for goals, and within a hundredth of an interval of a whole refit for wins."""
    w = fit_once(groups, classes, logistic)
    parts = [slopes(g, w, logistic) for g in groups]
    out = []
    for _ in range(boots):
        n = [0] * len(parts)
        for _ in parts:
            n[int(rng.random() * len(parts))] += 1
        out.append(centred(newton([(m, q) for m, q in zip(n, parts) if m], w)))
    return w, out


def band(boots, i):
    v = sorted(b[i] for b in boots)
    return v[int(0.025 * len(v))], v[min(int(0.975 * len(v)), len(v) - 1)]


def share(z):
    return 1 / (1 + math.exp(-z))


def fit(games, boots=1000, seed=1, sets=RANKING):
    """{class: {"win": (win share of an average team with him in it for an average skater, low, high),
    "goals": (goals a match he is worth over an average skater, low, high), "games": matches with him}}. The eight come
    from `sets` alone; the orc, if he played, from a second fit with his sets added, against the same average, and so the
    December classes from a third (a run of theirs alone will do for it): a class that isn't in the run isn't in the answer."""
    out = {}
    have = {g["set"] for g in games}
    seen = {c for g in games if g["set"] in RANKING_NEW for c in g["a"] + g["b"]}
    new = [c for c in NEW if c in seen]
    for classes, use, needs in ((EIGHT, sets, sets), (EIGHT + ["orc"], tuple(sets) + ORC, ORC),
                                (EIGHT + new, tuple(sets) + RANKING_NEW, RANKING_NEW)):
        if not have & set(needs) or needs is ORC and not have & set(sets):
            continue
        groups = groups_of(games, use, classes)
        rng = random.Random(seed)
        win, bw = worths(groups, classes, True, boots, rng)
        gd, bg = worths(groups, classes, False, boots, rng)
        for i, c in enumerate(classes):
            if (c in EIGHT) == (needs is sets):
                lo, hi = band(bw, i)
                out[c] = {"win": (share(win[i]), share(lo), share(hi)), "goals": (gd[i],) + band(bg, i),
                          "games": sum(1 for g in games if g["set"] in use and c in g["a"] + g["b"])}
    return out


def agreement(games, boots=400, seed=2):
    """Whether one-class teams and mixed teams rank the eight alike: {"win" and "goals": {"single": {class: (worth, se)},
    "mixed": the same, "p": the chance of differences this big if they were alike, "r": their correlation, "spread": {set:
    how far apart its classes are (standard deviation), the noise taken off}}} (worths: log odds and goals a skater).
    Noise alone pulls r well under 1; p is the test. A wider spread for "single": three of a kind exaggerate a class.
    Empty with under 24 match-ups of either (the quick run): too few for the test to be honest."""
    out = {}
    for name, logistic in (("win", True), ("goals", False)):
        rng = random.Random(seed)
        est = {}
        for s in RANKING:
            groups = groups_of(games, (s,), EIGHT)
            if len(groups) < 24:
                return {}
            w, bs = worths(groups, EIGHT, logistic, boots, rng)
            se = []
            for i in range(8):
                m = sum(b[i] for b in bs) / boots
                se.append(math.sqrt(sum((b[i] - m) ** 2 for b in bs) / (boots - 1)))
            est[s] = list(zip(w, se))
        chi = 7 / 8 * sum((a[0] - b[0]) ** 2 / (a[1] ** 2 + b[1] ** 2) for a, b in zip(est["single"], est["mixed"]))
        z = ((chi / 7) ** (1 / 3) - (1 - 2 / 63)) / math.sqrt(2 / 63)     # (Wilson-Hilferty, 7 degrees of freedom)
        dot = lambda x, y: sum(u[0] * v[0] for u, v in zip(est[x], est[y]))
        out[name] = {s: dict(zip(EIGHT, est[s])) for s in RANKING}
        out[name]["spread"] = {s: math.sqrt(max(sum(w * w - se * se for w, se in est[s]) / 7, 0.0)) for s in RANKING}
        out[name]["p"] = 0.5 * math.erfc(z / math.sqrt(2))
        out[name]["r"] = dot("single", "mixed") / math.sqrt(max(dot("single", "single") * dot("mixed", "mixed"), 1e-12))
    return out


def contrasts(games):
    """What Y is worth in whole matches, three of a class against three of it: {(set, class): {"win": (win share of the
    first side, low, high), "goals": (its goal difference a match, low, high), "games"}} for bot_v_off, eager_v_bot and
    barb_v_orc. The Cleric's are differences between her matches with the Danglers: "win" is 50% plus the change. A
    match-up's two ends count as one, and it takes two match-ups to say anything (the quick run has one, so nothing but
    the Cleric's there)."""
    by = {}
    for g in games:
        win = 0.5 if g["draw"] else (1.0 if g["ga"] > g["gb"] else 0.0)
        by.setdefault((g["set"], g["a"][0]), {}).setdefault(g["seed"], []).append((win, g["ga"] - g["gb"]))

    def mean(key, x):
        v = [sum(e[x] for e in ends) / len(ends) for ends in by[key].values()]
        m, n = sum(v) / len(v), len(v)
        return m, sum((u - m) ** 2 for u in v) / max(n - 1, 1) / n, n

    def result(m, var, n, count):
        t = 1.96 * (1 + (1.96 ** 2 + 1) / (4 * (n - 1))) if n > 2 else 12.7     # (Student's t)
        (w, g), (hw, hg) = m, [t * math.sqrt(v) for v in var]
        return ([min(max(v, 0.0), 1.0) for v in (w, w - hw, w + hw)], (g, g - hg, g + hg)), count
    raw = {}
    for s, c in by:
        if len(by[s, c]) < 2:
            continue
        if s in ("bot_v_off", "eager_v_bot", "barb_v_orc"):
            w, g = mean((s, c), 0), mean((s, c), 1)
            raw[s, c] = result((w[0], g[0]), (w[1], g[1]), w[2], sum(map(len, by[s, c].values())))
    for s, hi, lo in (("bot_v_off", "cleric_bot", "cleric_off"), ("eager_v_bot", "cleric_eager", "cleric_bot")):
        if min(len(by.get((k, "cleric"), {})) for k in (hi, lo)) > 1:
            a, b = [[mean((k, "cleric"), x) for x in (0, 1)] for k in (hi, lo)]
            raw[s, "cleric"] = result((0.5 + a[0][0] - b[0][0], a[1][0] - b[1][0]), (a[0][1] + b[0][1], a[1][1] + b[1][1]),
                                      a[0][2], sum(map(len, by[hi, "cleric"].values())) * 2)
    return {k: {"win": tuple(r[0]), "goals": r[1], "games": n} for k, (r, n) in raw.items()}


def show_fit(d):
    """`fit <dir>`: the ranking, whether its two halves agree, and what Y is worth, in words."""
    games = load(d)[1]
    print("Worth of one skater among average ones (win share; goals a match); average: the eight of the first classes")
    f = fit(games)
    for c in sorted(f, key=lambda c: (c == "orc", -f[c]["win"][0])):
        print("  %-10s %5.1f%% [%5.1f, %5.1f]  %+.2f [%+.2f, %+.2f]  %d games" % (
            (c,) + tuple(100 * v for v in f[c]["win"]) + f[c]["goals"] + (f[c]["games"],)))
    for name, a in agreement(games).items():
        print("One-class against mixed teams, %s: r %.2f, p %.3f, spread %.2f against %.2f;" % (
            name, a["r"], a["p"], a["spread"]["single"], a["spread"]["mixed"]), " ".join(
            "%s %+.2f/%+.2f" % (c, a["single"][c][0], a["mixed"][c][0]) for c in EIGHT))
    for (s, c), r in sorted(contrasts(games).items()):
        print("%-12s %-10s %5.1f%% [%5.1f, %5.1f]  %+.2f goals [%+.2f, %+.2f]  %d games" % (
            (s, c) + tuple(100 * v for v in r["win"]) + r["goals"] + (r["games"],)))


def made_up_lineups(rng):
    """Line-ups much as tools/balance/matches.gd plays them, for a check without its list."""
    out = [("single", [a] * 3, [b] * 3, k) for k in range(5) for i, a in enumerate(EIGHT) for b in EIGHT[i + 1:]]
    for k in range(150):
        p = rng.sample(EIGHT, 8)
        out.append(("mixed",) + ((p[:3], p[3:6]) if k % 2 else ([p[0]] * 2 + [p[1]], [p[2]] * 2 + [p[3]])) + (k,))
    return out


def made_up_new(rng):
    """The December classes' line-ups, much as matches.gd plays them (single_new, mixed_new)."""
    out = [("single_new", [a] * 3, [b] * 3, k) for k in range(3) for i, a in enumerate(NEW) for b in EIGHT + NEW[i + 1:]]
    for k in range(100):
        half = 3 - k % 2
        p = rng.sample(NEW, half) + rng.sample(EIGHT, half)
        rng.shuffle(p)
        out.append(("mixed_new",) + ((p[:3], p[3:]) if half == 3 else ([p[0]] * 2 + [p[1]], [p[2]] * 2 + [p[3]])) + (k,))
    return out


def fitcheck(d=None, suites=200, boots=200):
    """`fitcheck [dir]`: the fit on made-up results whose strengths are known. The line-ups are the ones in `dir`
    (tools/balance_suite.gd --part=match --list=1 writes them without playing). Prints how even they are, whether the fit
    finds the strengths, how often its 95% intervals hold them, how often `agreement` cries wolf, and whether games that
    aren't the ranking's can touch it."""
    rng = random.Random(7)
    ups_new = made_up_new(rng)
    rng = random.Random(7)
    ups = sorted({(g["set"], tuple(g["a"]), tuple(g["b"]), g["seed"]) for g in load(d)[1]
                  if g["set"] in RANKING}) if d else made_up_lineups(rng)
    for shape in ("single", "six different", "doubles"):
        mine = [u for u in ups if (u[0] == "single") == (shape == "single")
                and (u[0] == "single" or (len(set(u[1])) == 3) == (shape == "six different"))]
        rows = [(len(mine), sum(u[1].count(c) + u[2].count(c) for u in mine)) for c in EIGHT]
        beside = [sum(u[s].count(a) * u[s].count(b) for u in mine for s in (1, 2)) for i, a in enumerate(EIGHT)
                  for b in EIGHT[i + 1:]]
        against = [sum(u[1].count(a) * u[2].count(b) + u[1].count(b) * u[2].count(a) for u in mine)
                   for i, a in enumerate(EIGHT) for b in EIGHT[i + 1:]]
        print("%s: %d line-ups; a class's places %d-%d, a pair beside each other %d-%d, against %d-%d" % (
            shape, len(mine), min(r[1] for r in rows), max(r[1] for r in rows), min(beside), max(beside), min(against),
            max(against)))
    logit = centred([-0.45, -0.3, -0.15, 0.0, 0.05, 0.15, 0.3, 0.4])
    goals = centred([-0.5, -0.35, -0.1, 0.0, 0.05, 0.2, 0.3, 0.4])

    def poisson(m):
        k, p, stop = 0, rng.random(), math.exp(-m)
        while p > stop:
            k += 1
            p *= rng.random()
        return k
    hit, err, half, wolf, off = {"win": 0, "goals": 0}, {"win": 0.0, "goals": 0.0}, {"win": 0.0, "goals": 0.0}, 0, \
        {"win": [0.0] * 8, "goals": [0.0] * 8}
    for n in range(suites):
        groups, games = [], []
        for s, a, b, seed in ups:
            x = [(i, a.count(c) - b.count(c)) for i, c in enumerate(EIGHT) if a.count(c) != b.count(c)]
            p = share(sum(logit[i] * v for i, v in x))
            z = sum(goals[i] * v for i, v in x)
            luck = rng.gauss(0, 0.4)              # (the two ends share a seed: let them share some luck too)
            g = []
            for _ in range(2):
                u = rng.random()                  # about 1 in 33 drawn
                g.append((x, 0.5 if abs(u - p) < 0.015 else (1.0 if u < p else 0.0),
                          poisson(max(2.2 + z / 2, 0.05)) - poisson(max(2.2 - z / 2, 0.05)) + luck))
            groups.append(g)
        for name, truth in (("win", logit), ("goals", goals)):
            w, bs = worths(groups, EIGHT, name == "win", boots, rng)
            for i in range(8):
                lo, hi = band(bs, i)
                hit[name] += lo <= truth[i] <= hi
                err[name] += (w[i] - truth[i]) ** 2
                half[name] += (hi - lo) / 2
                off[name][i] += (w[i] - truth[i]) / suites
    for name, unit in (("win", "log odds"), ("goals", "goals")):
        k = suites * 8
        print("%s: 95%% intervals held the truth %.1f%% of %d; usual error %.3f, usual interval +-%.3f %s%s; bias at most %.3f"
              % (name, 100.0 * hit[name] / k, k, math.sqrt(err[name] / k), half[name] / k, unit,
                 " (+-%.1f points)" % (25 * half[name] / k) if name == "win" else "", max(map(abs, off[name]))))
    runs = min(suites, 100)
    for n in range(runs):
        games = []
        for s, a, b, seed in ups:
            p = share(sum(logit[EIGHT.index(c)] for c in a) - sum(logit[EIGHT.index(c)] for c in b))
            for _ in range(2):
                games.append({"set": s, "a": list(a), "b": list(b), "seed": seed, "draw": False,
                              "ga": int(rng.random() < p), "gb": 0.5})
        wolf += agreement(games, 60, n)["win"]["p"] < 0.05
    print("one-class and mixed teams alike, agreement says p < 0.05 in %d of %d (about 5%% is right)" % (wolf, runs))
    clean = fit(games, 50)
    wild = [{"set": s, "a": a, "b": b, "seed": k, "draw": False, "ga": 9, "gb": 0} for k in range(200) for s, a, b in (
        ("orc", ["orc", "ranger", "monk"], ["cleric", "rogue", "druid"]), ("barb_v_orc", ["barbarian"] * 3, ["orc"] * 3),
        ("cleric_bot", ["cleric"] * 3, ["dangler"] * 3), ("bot_v_off", ["monk"] * 3, ["monk"] * 3))]
    both = fit(games + wild, 50)
    ok = all(clean[c] == both[c] for c in EIGHT) and "orc" in both and "orc" not in clean
    print("800 wild orc, Dangler and Y-off games added: the ranking %s" % ("is the same to the last digit" if ok else "MOVED"))
    # The December classes (#447): found when they are in the run, and the eight never move for them.
    truth = dict(zip(EIGHT, logit), dragon=0.5, bulwark=-0.4, riftweaver=0.1, bard=0.0)
    held, wrong, moved, runs = 0, 0.0, 0, min(suites, 60)
    for n in range(runs):
        games = []
        for s, a, b, seed in ups + ups_new:
            p = share(sum(truth[c] for c in a) - sum(truth[c] for c in b))
            games += [{"set": s, "a": list(a), "b": list(b), "seed": seed, "draw": False, "ga": int(rng.random() < p), "gb": 0.5}
                      for _ in range(2)]
        old, all_ = fit([g for g in games if g["set"] in RANKING], boots), fit(games, boots)
        moved += any(old[c] != all_[c] for c in EIGHT) or set(old) != set(EIGHT) or set(all_) != set(EIGHT + NEW)
        for c in NEW:
            held += all_[c]["win"][1] <= share(truth[c]) <= all_[c]["win"][2]
            wrong += (all_[c]["win"][2] - all_[c]["win"][1]) / 2
    print("the December classes: 95%% intervals held the truth %.1f%% of %d, usual interval +-%.1f points; the eight %s" % (
        100.0 * held / runs / 4, runs * 4, 100 * wrong / runs / 4, "MOVED" if moved else "are the same to the last digit"))
    return 0 if ok and not moved else 1


# --- Showing ---------------------------------------------------------------------------------------------------------

def show(d, prefix=""):
    acc, games, secs = load(d)
    print("seconds of one process:", {k: round(v) for k, v in secs.items()})
    for k in sorted(acc):
        if k.startswith(prefix):
            print(k, " ".join("%s %.3f [%.3f, %.3f]" % ((m,) + stat(v, m)[:3]) for m, v in acc[k].items()),
                  "n=%d" % max(v[0] for v in acc[k].values()))
    if games and (not prefix or prefix.startswith("match")):
        for s in sorted({g["set"] for g in games}):
            gs = [g for g in games if g["set"] == s]
            print(s, len(gs), "goals a game %.2f" % (sum(g["ga"] + g["gb"] for g in gs) / len(gs)),
                  "draws %d" % sum(g["draw"] for g in gs))


def main():
    todo = ("run", "check", "save", "report", "compare", "show", "fit", "fitcheck")
    if len(sys.argv) < 2 or sys.argv[1] not in todo:
        sys.exit(__doc__)
    what = sys.argv[1]
    pos = [a for a in sys.argv[2:] if not a.startswith("--")]
    opts = dict((a[2:].split("=", 1) + ["1"])[:2] for a in sys.argv[2:] if a.startswith("--"))
    if what == "run":
        sys.exit(run(opts))
    elif what == "check":
        sys.exit(check(opts))
    elif what == "fitcheck":
        sys.exit(fitcheck(pos[0] if pos else None))
    elif what == "fit":
        show_fit(pos[0])
    elif what == "show":
        show(pos[0], pos[1] if len(pos) > 1 else "")
    elif what == "save":
        print(os.path.relpath(reporter().save(pos[0], ROOT, pos[1], opts.get("commit", "")), ROOT))
    elif what == "report":
        reporter().write(ROOT)
    else:
        rep = reporter()
        old = rep.read_run(pos[1]) if os.path.isdir(pos[1]) else rep.saved(ROOT, pos[1])
        old.setdefault("date", pos[1])
        old.setdefault("commit", "a run")
        rep.compare(rep.read_run(pos[0]), old, opts["classes"].split(",") if "classes" in opts else rep.RANKED)


if __name__ == "__main__":
    main()
