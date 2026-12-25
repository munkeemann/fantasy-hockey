"""Bot matches counted by size: python tools/balance/size_play.py [--games=240] [--jobs=8] [--save=f.json] [--against=f.json]
(#511; runs tools/balance/size_play.gd in the repo it lies in, headless, several at once at below-normal priority)."""
import json, os, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
opts = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
games, jobs = int(opts.get("games", 240)), int(opts.get("jobs", 8))
godot = os.environ.get("GODOT") or shutil.which("godot")


def run(i):
    p = subprocess.run([godot, "--headless", "--path", ROOT, "--script", "res://tools/balance/size_play.gd", "--", "--part=%d/%d" % (i, jobs),
                        "--games=%d" % games], capture_output=True, text=True, encoding="utf-8", errors="replace",
                       creationflags=getattr(subprocess, "BELOW_NORMAL_PRIORITY_CLASS", 0))
    got = [l[9:] for l in p.stdout.splitlines() if l.startswith("SIZEPLAY ")]
    if not got or "SCRIPT ERROR" in p.stdout + p.stderr:
        sys.exit("part %d failed: %s" % (i, (p.stdout + p.stderr)[-1500:]))
    return json.loads(got[0])


def add(a, b):
    if isinstance(b, dict):
        return {k: add(a.get(k), b[k]) if k in b else a[k] for k in {**(a or {}), **b}} if a else b
    if isinstance(b, list):
        return [x + y for x, y in zip(a, b)] if a else b
    return (a or 0) + b


total = {}
with ThreadPoolExecutor(jobs) as pool:
    for r in pool.map(run, range(jobs)):
        total = add(total, r)
if "save" in opts:
    json.dump(total, open(opts["save"], "w"), indent=1, sort_keys=True)


def show(t, title):
    print(title)
    print("  %-7s %9s %9s %11s %11s %16s %16s   from behind, by the checker's size" % ("", "goals/gm", "steals/gm", "lost/min", "by a stick", "tries in front", "tries behind"))
    for w in ("light", "medium", "heavy"):
        s = t["size"][w]
        mins = s["carry"] / 60
        pc = lambda a, b: "%d of %d, %2.0f%%" % (a, b, 100 * a / max(b, 1))
        print("  %-7s %9.2f %9.2f %11.2f %11.2f %16s %16s   %s" % (w, s["goals"] / s["games"], s["steals"] / s["games"],
              (s["lost_stick"] + s["lost_hit"] + s["lost_other"]) / mins, s["lost_stick"] / mins, pc(s["hit_front"], s["tried_front"]), pc(s["hit_behind"], s["tried_behind"]),
              ", ".join("%s %s" % (k, pc(v[1], v[0])) for k, v in sorted(s["behind_by"].items()))))
    print("  three of a size against three of another (won, drawn, lost): " + "; ".join("%s %d-%d-%d" % (k, *v) for k, v in sorted(t["win"].items())))


if "against" in opts:
    show(json.load(open(opts["against"])), "BEFORE")
show(total, "NOW" if "against" in opts else "%d matches" % games)
