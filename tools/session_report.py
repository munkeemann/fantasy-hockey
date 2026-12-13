"""Summarises play logs (scripts/play_log.gd): python tools/session_report.py [session folder or log.jsonl ...]

No argument: the newest session in Godot's user folder for Frostbreak. --all: every session there.
Per person: time with the puck, shots (power, distance, what happened), passes (caught by a teammate or not), checks
thrown and landed, times knocked down, fakes, one-timers, stops, sprint use, top speed. Then the match's totals.
"""
import json
import math
import os
import sys

ROOT = os.path.join(os.environ.get("APPDATA", os.path.expanduser("~/.local/share")), "Godot", "app_userdata",
                    "Frostbreak", "sessions")
if not os.path.isdir(ROOT):
    ROOT = os.path.expanduser("~/.local/share/godot/app_userdata/Frostbreak/sessions")


def _goal_z():
    """The goal lines' |z| from scripts/sim/rink.gd: `GOAL_Z := 26.0 * SCALE` (#56); 26 m times 1.125 if it can't be read."""
    import re
    try:
        src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "scripts", "sim", "rink.gd"),
                   encoding="utf-8").read()
        scale = float(re.search(r"^const SCALE := ([\d.]+)", src, re.M).group(1))
        return float(re.search(r"^const GOAL_Z := ([\d.]+)", src, re.M).group(1)) * scale
    except (OSError, AttributeError, ValueError):
        return 26.0 * 1.125


GOAL_Z = _goal_z()


def load(path):
    if os.path.isdir(path):
        path = os.path.join(path, "log.jsonl")
    rows = []
    with open(path, encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if line:
                try:
                    rows.append(json.loads(line))
                except json.JSONDecodeError:
                    pass
    return path, rows


def dist(a, b):
    return math.hypot(a[0] - b[0], a[2] - b[2])


def report(path, rows):
    start = next((r for r in rows if r.get("kind") == "start"), None)
    if start is None:
        print(path, ": no start line")
        return
    lineup = {s["id"]: s for s in start["lineup"]}
    people = {s["id"]: s["person"] for s in start["lineup"] if s.get("person")}
    end = next((r for r in rows if r.get("kind") == "end"), None)
    last_t = rows[-1].get("t", 0)
    print("=" * 100)
    print("%s  (%s, %.0f s%s)" % (path, " v ".join(start.get("factions", [])), last_t,
                                  ", practice" if start.get("practice") else ""))
    if start.get("shot_mode"):   # #33: which shooting mode the people played (logs from before it have none)
        print("shooting mode %s%s" % (start["shot_mode"], " (right stick at %d%% with LT held)"
                                      % round(start.get("precise_aim", 0) * 100) if start["shot_mode"] == "Precision" else ""))
    if end:
        print("final %s, phase %s" % (end["score"], end["phase"]))
    last_pos = {}
    stat = {i: {"held": 0.0, "shots": [], "passes": [], "checks": 0, "landed": 0, "downs_given": 0, "downed": 0,
                "fakes": 0, "one_timers": 0, "stops": 0, "sprint": 0.0, "top": 0.0, "goals": 0, "steals": 0,
                "lost": 0} for i in lineup}
    open_shot = None
    open_pass = None
    prev_charge = {}
    for r in rows:
        k = r.get("kind")
        t = r.get("t", 0)
        if k == "p":
            i = r["id"]
            last_pos[i] = r["pos"]
            st = stat[i]
            if r.get("puck"):
                st["held"] += 0.25
            if "R" in r.get("btn", ""):
                st["sprint"] += 0.25
            sp = math.hypot(r["vel"][0], r["vel"][2])
            st["top"] = max(st["top"], sp)
            c = r.get("charge", -1)
            pc = prev_charge.get(i, -1)
            if pc > 0.05 and c < 0 and r.get("puck"):
                st["fakes"] += 1
            prev_charge[i] = c
        elif k == "all":
            for i, s in enumerate(r["sk"]):
                last_pos.setdefault(i, [s[0], 0, s[1]])
                last_pos[i] = [s[0], 0, s[1]]
        elif k == "shot":
            i = r["who"]
            team = lineup[i]["team"]
            goal = [0, 0, GOAL_Z if team == 0 else -GOAL_Z]
            d = dist(last_pos.get(i, [0, 0, 0]), goal)
            open_shot = {"who": i, "t": t, "power": r.get("power", 0), "dist": d, "lifted": r.get("lifted"),
                         "one_timer": r.get("one_timer"), "result": "missed"}
            stat[i]["shots"].append(open_shot)
            if r.get("one_timer"):
                stat[i]["one_timers"] += 1
        elif k == "pass":
            i = r["who"]
            open_pass = {"who": i, "t": t, "to": r.get("to", -1), "result": "loose"}
            stat[i]["passes"].append(open_pass)
        elif k == "receive":
            i = r["who"]
            if open_pass and t - open_pass["t"] < 4:
                same = lineup[i]["team"] == lineup[open_pass["who"]]["team"]
                open_pass["result"] = "caught" if same and i != open_pass["who"] else ("picked off" if not same else "self")
                open_pass = None
            if open_shot and t - open_shot["t"] < 3 and open_shot["result"] == "missed":
                open_shot["result"] = "picked up by %s" % ("team" if lineup[i]["team"] == lineup[open_shot["who"]]["team"] else "them")
        elif k == "save" and open_shot and open_shot["result"] in ("missed",):
            open_shot["result"] = "saved"
        elif k == "post" and open_shot and open_shot["result"] == "missed":
            open_shot["result"] = "post"
        elif k == "block" and open_shot and open_shot["result"] == "missed":
            open_shot["result"] = "blocked"
        elif k == "goal":
            w = r.get("who", -1)
            if w is not None and w >= 0:
                stat[w]["goals"] += 1
            if open_shot and t - open_shot["t"] < 4:
                open_shot["result"] = "GOAL"
            open_shot = None
        elif k == "check":
            h = r["who"]
            stat[h]["landed"] += 1
            if r.get("down"):
                stat[h]["downs_given"] += 1
                stat[r["target"]]["downed"] += 1
        elif k == "steal":
            stat[r["who"]]["steals"] += 1
            stat[r["from"]]["lost"] += 1
        elif k == "stop":
            stat[r["who"]]["stops"] += 1
    for i in sorted(lineup):
        if i not in people:
            continue
        s = stat[i]
        who = "%s (team %d %s, %s)" % (people[i], lineup[i]["team"], lineup[i]["role"], lineup[i]["look"])
        print("-" * 100)
        print(who)
        print("  puck %.0f s, goals %d, top speed %.1f m/s, sprinting %.0f s, stops %d, steals %d, lost the puck %d" % (
            s["held"], s["goals"], s["top"], s["sprint"], s["stops"], s["steals"], s["lost"]))
        print("  checks landed %d (floored %d), floored %d times, fakes %d, one-timers %d" % (
            s["landed"], s["downs_given"], s["downed"], s["fakes"], s["one_timers"]))
        caught = sum(1 for p in s["passes"] if p["result"] == "caught")
        print("  passes %d, caught by a teammate %d, picked off %d" % (
            len(s["passes"]), caught, sum(1 for p in s["passes"] if p["result"] == "picked off")))
        for sh in s["shots"]:
            print("    shot at %5.1f s from %4.1f m, power %.2f%s%s: %s" % (
                sh["t"], sh["dist"], sh["power"], ", lifted" if sh["lifted"] else "", ", one-timer" if sh["one_timer"] else "",
                sh["result"]))
    # Bots for comparison.
    bots = [i for i in lineup if i not in people and lineup[i]["role"] != "goalie"]
    if bots:
        shots = sum(len(stat[i]["shots"]) for i in bots)
        goals = sum(stat[i]["goals"] for i in bots)
        passes = sum(len(stat[i]["passes"]) for i in bots)
        caught = sum(1 for i in bots for p in stat[i]["passes"] if p["result"] == "caught")
        print("-" * 100)
        print("bots (%d): shots %d, goals %d, passes %d (%d caught)" % (len(bots), shots, goals, passes, caught))
    if end:
        print("match stats:", json.dumps(end["stats"]))


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    paths = args
    if not paths:
        if not os.path.isdir(ROOT):
            print("no sessions yet in", ROOT)
            return
        names = sorted(n for n in os.listdir(ROOT) if os.path.isfile(os.path.join(ROOT, n, "log.jsonl")))
        if not names:
            print("no sessions yet in", ROOT)
            return
        paths = [os.path.join(ROOT, n) for n in (names if "--all" in sys.argv else names[-1:])]
    for p in paths:
        report(*load(p))


if __name__ == "__main__":
    main()
