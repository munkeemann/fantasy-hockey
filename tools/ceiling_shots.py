"""Runs tools/ceiling_shots.gd (the search for the best shots, ticket 334) in pieces, picks and prints what it found.

    python tools/ceiling_shots.py search --dir=build/ceiling --minutes=15 [--modes=carry|ot|tip] [--routes=boards,own_net,net] [--tag=a]
    python tools/ceiling_shots.py guided --dir=build/ceiling --n=12    the Cleric's armed shot from all over the rink
    python tools/ceiling_shots.py sky    --dir=build/ceiling --n=10    ... the crosshair swung all the way round
    python tools/ceiling_shots.py retest --dir=build/ceiling --n=60              every cell found, on fresh seeds
    python tools/ceiling_shots.py final  --dir=build/ceiling --n=200 [--per=3]   the best few a class, on fresh seeds again
    python tools/ceiling_shots.py hard   --dir=build/ceiling --n=40 [--in=x.jsonl] the same, with a person's misses
    python tools/ceiling_shots.py trio   --dir=build/ceiling --n=60              the same, against six bots
    python tools/ceiling_shots.py table  --dir=build/ceiling [--csv=docs/ceiling/shots.csv]

GODOT (the console build) runs headless, three at a time (--jobs=), below normal priority on Windows. --run= names
another launcher (called with a timeout in seconds, then Godot's arguments)."""
import collections, glob, json, math, os, subprocess, sys

A = dict(a[2:].split("=", 1) if "=" in a else (a[2:], "1") for a in sys.argv[2:] if a.startswith("--"))
D = A.get("dir", "build/ceiling")
JOBS = int(A.get("jobs", "3"))
CLASSES = [["barbarian", "paladin", "monk"], ["ranger", "druid", "sorcerer"], ["cleric", "rogue"]]


def godot(args, limit):
    tail = ["--script", "res://tools/ceiling_shots.gd", "--"] + args
    if "run" in A:
        return subprocess.Popen([os.environ.get("SH", "bash"), A["run"], str(limit)] + tail)
    flags = 0x00004000 if os.name == "nt" else 0
    return subprocess.Popen([os.environ["GODOT"], "--headless", "--path", "."] + tail, creationflags=flags)


def load(pat):
    out = []
    for f in sorted(glob.glob(os.path.join(D, pat))):
        with open(f, encoding="utf8") as fh:
            out += [json.loads(l) for l in fh if l.strip()]
    return out


def save(name, rows):
    with open(os.path.join(D, name), "w", encoding="utf8", newline="\n") as f:
        f.writelines(json.dumps(r) + "\n" for r in rows)


def wilson(k, n):
    if n == 0:
        return 0.0, 1.0
    p, z = k / n, 1.96
    m = (p + z * z / (2 * n)) / (1 + z * z / n)
    h = z * math.sqrt(p * (1 - p) / n + z * z / (4 * n * n)) / (1 + z * z / n)
    return m - h, m + h


def test(inp, out, what, n, seed):
    ps = [godot([f"--job=test", f"--in={D}/{inp}", f"--out={D}/{out}_{i}.jsonl", f"--n={n}", f"--seed={seed}",
                 f"--what={what}", f"--part={i}/{JOBS}"], 3600) for i in range(JOBS)]
    for p in ps:
        p.wait()


def rate(d, w="plain"):
    r = d["r"].get(w)
    return r["goal"] / r["n"] if r else float("nan")


def best(per):
    """The best few cells a class: one a (route, zone) so they differ, by the re-tested rate's lower bound."""
    rows = sorted(load("a_*.jsonl"), key=lambda d: -wilson(d["r"]["plain"]["goal"], d["r"]["plain"]["n"])[0])
    cnt, seen, out = collections.Counter(), set(), []
    for d in rows:
        c, y, route, zone, kind, fam = d["key"].split("|")
        k = (c, route, zone, y if c in ("cleric", "ranger", "rogue") else "")
        if rate(d) < 0.3 or k in seen or cnt[c, d["g"]["mode"]] >= per:
            continue
        seen.add(k)
        cnt[c, d["g"]["mode"]] += 1
        out.append(d)
    return out


def main():
    os.makedirs(D, exist_ok=True)
    cmd = sys.argv[1]
    if cmd == "search":
        ps = [godot(["--job=search", f"--minutes={A.get('minutes', '15')}", f"--seed={int(A.get('seed', '11')) + i}",
                     "--classes=" + ",".join(c), "--modes=" + A.get("modes", "carry"),
                     *(["--routes=" + A["routes"]] if "routes" in A else []),
                     f"--out={D}/s_{A.get('tag', 'a')}{i}.jsonl"], 7200) for i, c in enumerate(CLASSES)]
        for p in ps:
            p.wait()
    elif cmd in ("guided", "sky"):
        ps = [godot(["--job=" + cmd, f"--out={D}/{cmd}_{i}.jsonl", f"--n={A.get('n', '12')}", f"--part={i}/{JOBS}"], 3600)
              for i in range(JOBS)]
        for p in ps:
            p.wait()
    elif cmd == "retest":
        rows = [d for d in load("s_*.jsonl") if d["goals"] >= 4 and d["fit"] >= float(A.get("least", "0.3"))]
        save("cells.jsonl", rows)
        print(len(rows), "cells")
        test("cells.jsonl", "a", "plain", A.get("n", "60"), 5000)
    elif cmd == "final":
        save("top.jsonl", best(int(A.get("per", "3"))) + load("extra.jsonl"))      # (extra: shots set by hand)
        test("top.jsonl", "f", "plain", A.get("n", "200"), 9000)
    elif cmd == "hard":
        test(A.get("in", "top.jsonl"), "h", "aim,time,pos", A.get("n", "40"), 8000)
    elif cmd == "trio":
        test("top.jsonl", "t", "trio", A.get("n", "60"), 7000)
    elif cmd == "table":
        table()


def table():
    def by(pat):
        return {json.dumps(d["g"], sort_keys=True): d["r"] for d in load(pat)}
    trio, hard = by("t_*.jsonl"), by("h_*.jsonl")
    cols = ["plain", "aim0.5", "aim1", "aim2", "aim4", "time3", "time6", "time9", "time-3", "time-6", "time-9", "pos0.3", "pos1"]
    rows = []
    for d in load("f_*.jsonl"):
        me = json.dumps(d["g"], sort_keys=True)
        r = {k.replace(".0", ""): v for k, v in (d["r"] | hard.get(me, {})).items()}
        t = trio.get(me, {}).get("trio")
        p = r["plain"]
        g = d["g"]
        rows.append([d["key"], g["mode"], p["x"], p["z"], g["p"][0], g["p"][2], g["vv"], round(math.degrees(g["vh"])), g["a"], g["hold"],
                     g["pre"], p["speed"], round(p["set"] / max(p["gone"], 1), 2), p["n"]]
                    + [round(r[c]["goal"] / r[c]["n"], 2) if c in r else "" for c in cols]
                    + ([round(t["goal"] / t["n"], 2), round(t["gone"] / t["n"], 2)] if t else ["", ""]))
    rows.sort(key=lambda r: (r[0].split("|")[0], -r[14]))
    head = ["cell", "mode", "shot_x", "shot_z", "start_x", "start_z", "speed_in", "heading", "crosshair", "hold_ticks", "move",
            "shot_mps", "goalie_set", "n"] + cols + ["trio_goal", "trio_shot_away"]
    for r in [head] + rows:
        print("\t".join(str(x) for x in r))
    if "csv" in A:
        import csv
        with open(A["csv"], "w", newline="\n", encoding="utf8") as f:
            csv.writer(f, lineterminator="\n").writerows([head] + rows)


main()
