"""Plays tools/zone_play.gd's offensive-zone attempts in several processes and prints the ZONE tables (#346).

  python tools/zone_play.py --arm=perfect,human --n=60 [--dir=RUN] [--procs=3] [anything zone_play.gd takes: --seed=2 --horizon=2 ...]
  python tools/zone_play.py --report RESULTS.jsonl ...

Writes RUN/<arm>.jsonl, one line an attempt (--tag=NAME names it otherwise: the same arm with other options). Attempts come
in mirrored pairs: use an even --n; 60 is a whole round of the starts. Sorted by attempt number, so arms compare line by line.
GODOT: how to start Godot (the GODOT variable, or godot on the PATH). CEILING_RUN="some command" replaces the start of the
command line, as for tools/ceiling_play.py. Standard library only.
"""
import json, os, shlex, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def godot(args):
    run = os.environ.get("CEILING_RUN")
    cmd = shlex.split(run) if run else [os.environ.get("GODOT", "godot"), "--headless", "--path", "."]
    return subprocess.Popen(cmd + ["--script", "res://tools/zone_play.gd", "--"] + args, cwd=HERE, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, text=True, errors="replace")


def report(files):
    txt = godot(["--report=" + ",".join(os.path.abspath(f).replace("\\", "/") for f in files)]).communicate()[0]
    print(txt[txt.find("ZONE"):].split("WARNING:")[0].rstrip())


def main():
    if "--report" in sys.argv:
        report([a for a in sys.argv[1:] if not a.startswith("--")])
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
