"""Plays tools/zone_play.gd's offensive-zone attempts in several processes and prints the ZONE tables (#346).

  python tools/zone_play.py --arm=perfect,human --n=60 [--dir=RUN] [--procs=3] [anything zone_play.gd takes: --seed=2 --horizon=2 ...]
  python tools/zone_play.py --report RESULTS.jsonl ...
  python tools/zone_play.py --how RESULTS.jsonl ...     how each arm scores and where its other attempts are lost, side by side

Writes RUN/<arm>.jsonl, one line an attempt (--tag=NAME names it otherwise: the same arm with other options). Attempts come
in mirrored pairs: use an even --n; 60 is a whole round of the starts. Sorted by attempt number, so arms compare line by line.
GODOT: how to start Godot (the GODOT variable, or godot on the PATH). CEILING_RUN="some command" replaces the start of the
command line, as for tools/ceiling_play.py. Standard library only.
"""
import collections, json, math, os, shlex, statistics, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def godot(args):
    run = os.environ.get("CEILING_RUN")
    cmd = shlex.split(run) if run else [os.environ.get("GODOT", "godot"), "--headless", "--path", "."]
    return subprocess.Popen(cmd + ["--script", "res://tools/zone_play.gd", "--"] + args, cwd=HERE, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, text=True, errors="replace")


def report(files):
    txt = godot(["--report=" + ",".join(os.path.abspath(f).replace("\\", "/") for f in files)]).communicate()[0]
    print(txt[txt.find("ZONE"):].split("WARNING:")[0].rstrip())


def share(k, n):
    """A share with its 95% range (Wilson)."""
    if not n:
        return "-"
    p, z = k / n, 1.96
    mid, d = p + z * z / (2 * n), 1 + z * z / n
    h = z * math.sqrt(p * (1 - p) / n + z * z / (4 * n * n))
    return "%.0f%% [%.0f-%.0f] (%d/%d)" % (100 * p, 100 * max(mid - h, 0) / d, 100 * min(mid + h, d) / d, k, n)


def died(r):
    """Where an attempt without a goal was lost: at the last time the attackers let go of the puck."""
    why = r["lost"][-1][1] if r["lost"] and not r["how"].startswith("own ") and ", knocked out" not in r["how"] else r["how"]
    if r["end"] == "time":
        return "30 s up"
    if "shot" in why:
        s = r["shots"][-1]
        if s["how"] == "blocked":
            return "shot blocked by a skater"
        if s["how"] == "saved":
            return "shot saved, goalie " + ("set" if s["set"] else "moving")
        return "shot wide or high" if s["how"] != "mate" else "a mate's stick, then lost"
    if "pass" in why:
        p = r["passes"][-1]
        return "pass picked off" if p["ok"] == "lost" and "over the line" not in why else "pass nobody got, out over the line"
    if "check" in why:
        return "checked off it (%s)" % ("stick" if "stick" in why else "body")
    if "carry" in why:
        return "carried out over the line"
    return "loose puck or a bump"


def how(files):
    """How each arm plays it: the HOW tables, side by side."""
    arms = {}
    for f in files:
        for l in open(f, encoding="utf-8"):
            if l.strip().endswith("}"):
                r = json.loads(l)
                arms.setdefault(r["arm"], []).append(r)
    med = lambda a: "%.1f" % statistics.median(a) if a else "-"
    table = []

    def row(name, f):
        table.append([name] + [str(f(rs)) for rs in arms.values()])
    shots = lambda rs: [s for r in rs for s in r["shots"] if s["how"] != "mate"]
    feeds = lambda rs: [s for r in rs for s in r["shots"] if s["how"] == "mate"]
    passes = lambda rs: [p for r in rs for p in r["passes"]]
    goals = lambda rs: [r for r in rs if r["end"] == "goal"]
    inn = lambda a: share(sum(s["how"] == "goal" for s in a), len(a))
    last = lambda rs: [r["shots"][-1] for r in goals(rs) if r["goal"]["kind"] != "no shot"]
    row("attempts", len)
    row("goal", lambda rs: share(len(goals(rs)), len(rs)))
    row("no shot at all", lambda rs: share(sum(not r["shots"] for r in rs), len(rs)))
    row("s to the first shot, median", lambda rs: med([r["shots"][0]["t"] for r in rs if r["shots"]]))
    row("s to the goal, median", lambda rs: med([r["t"] for r in goals(rs)]))
    row("goals after 4 s", lambda rs: "%d" % sum(r["t"] > 4 for r in goals(rs)))
    row("passes in 10 s in the zone", lambda rs: "%.1f" % (10 * len(passes(rs)) / sum(r["t"] for r in rs)))
    row("passes that reach a mate", lambda rs: share(sum(p["ok"] == "yes" for p in passes(rs)), len(passes(rs))))
    row("... picked off", lambda rs: share(sum(p["ok"] == "lost" for p in passes(rs)), len(passes(rs))))
    far = lambda p: p.get("mate", [0, 0])[1] > 12              # (the mate it came nearest to)
    row("passes back toward a man 12 m or more out", lambda rs: share(sum(map(far, passes(rs))), len(passes(rs))))
    row("... that reach a mate", lambda rs: share(sum(p["ok"] == "yes" and far(p) for p in passes(rs)), sum(map(far, passes(rs)))))
    row("caught passes that cross the middle", lambda rs: share(sum(p.get("cross", False) for p in passes(rs)), sum(p["ok"] == "yes" for p in passes(rs))))
    row("shots a mate in front took (feeds)", lambda rs: "%d, %.2f an attempt" % (len(feeds(rs)), len(feeds(rs)) / len(rs)))
    row("goals off a feed, pass or shot", lambda rs: share(sum(s["passed"] for s in last(rs)), len(goals(rs))))
    row("feeds before a goal: 0 / 1 / 2 / more", lambda rs: " / ".join(str(sum(f(r["goal"]["passes"]) for r in goals(rs))) for f in (
        lambda p: p == 0, lambda p: p == 1, lambda p: p == 2, lambda p: p > 2)))
    row("goals hit first time", lambda rs: share(sum(r["goal"]["first_time"] for r in goals(rs)), len(goals(rs))))
    row("shots at goal an attempt, in", lambda rs: "%.2f, %s" % (len(shots(rs)) / len(rs), inn(shots(rs))))
    row("... hit first time, in", lambda rs: "%d, %s" % (sum(s["one_timer"] for s in shots(rs)), inn([s for s in shots(rs) if s["one_timer"]])))
    row("... goalie set, in", lambda rs: inn([s for s in shots(rs) if s["set"]]))
    row("... goalie moving, in", lambda rs: inn([s for s in shots(rs) if not s["set"]]))
    for nm, a, b in (("under 5 m", 0, 5), ("5-9 m", 5, 9), ("9-14 m", 9, 14), ("further", 14, 99)):
        row("... from %s, in" % nm, lambda rs: inn([s for s in shots(rs) if a <= s["d"] < b]))
    row("attempts where the others got the puck", lambda rs: share(sum(bool(r["lost"]) for r in rs), len(rs)))
    ds = {id(rs): collections.Counter(died(r) for r in rs if r["end"] != "goal") for rs in arms.values()}
    table.append(["NO GOAL, where it was lost (share of all attempts)"] + [""] * len(arms))
    for k, _ in sum(ds.values(), collections.Counter()).most_common():
        row("  " + k, lambda rs: "%d (%.0f%%)" % (ds[id(rs)][k], 100 * ds[id(rs)][k] / len(rs)))
    for low, nm in ((0, "a plan with the puck worth under 0.3"), (1, "... worth more")):
        def first(rs):
            c = collections.Counter(p[2].split(":")[0] for r in rs for p in r.get("plans", []) if p[3] and (p[4] >= 0.3) == bool(low))
            return ", ".join("%s %d" % x for x in c.most_common(8)) or "-"
        row(nm, first)
    print("| HOW | " + " | ".join(arms) + " |\n|---" + "|---" * len(arms) + "|")
    for r in table:
        print("| " + " | ".join(r) + " |")


def main():
    if "--report" in sys.argv:
        report([a for a in sys.argv[1:] if not a.startswith("--")])
        return
    if "--how" in sys.argv:
        how([a for a in sys.argv[1:] if not a.startswith("--")])
        return
    opt = dict(a[2:].split("=", 1) if "=" in a else (a[2:], "1") for a in sys.argv[1:] if a.startswith("--"))
    d = os.path.abspath(opt.pop("dir", None) or tempfile.mkdtemp(prefix="zone_"))
    os.makedirs(d, exist_ok=True)
    procs = max(1, min(int(opt.pop("procs", 3)), 8))
    arms = opt.pop("arm", "expert").split(",")
    tag = opt.pop("tag", "")
    opt.setdefault("n", "60")
    rest = ["--%s=%s" % kv for kv in opt.items()]
    done = []
    for arm in arms:
        name = (tag if len(arms) == 1 else "%s_%s" % (arm, tag)) if tag else arm
        ps = []
        for k in range(procs):
            f = os.path.join(d, "%s.part%d.jsonl" % (name, k)).replace("\\", "/")
            if os.path.exists(f):
                os.remove(f)
            ps.append((godot(rest + ["--arm=" + arm, "--tag=" + name, "--parts=%d" % procs, "--part=%d" % k, "--quiet", "--out=" + f]), f))
        rows = []
        for p, f in ps:
            txt = p.communicate()[0]
            if "SCRIPT ERROR" in txt or "DONE" not in txt:
                print(txt[:900], flush=True)
            if os.path.exists(f):
                rows += [json.loads(x) for x in open(f, encoding="utf-8") if x.strip().endswith("}")]
                os.remove(f)
        rows.sort(key=lambda r: r["n"])
        out = os.path.join(d, name + ".jsonl")
        with open(out, "w", encoding="utf-8") as o:
            o.writelines(json.dumps(r) + "\n" for r in rows)
        if len(rows) != int(opt["n"]):
            print("%s: %d attempts of %s came back" % (name, len(rows), opt["n"]))
        done.append(out)
        report([out])
        sys.stdout.flush()
    print("results in " + d)


main()
