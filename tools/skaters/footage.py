"""Numbers for our skating clips, measured from footage of real skaters (#450; docs/skaters/footage.md).

    python tools/skaters/footage.py measure <folder>     what the skater does: bends, leans, reaches, timing
    python tools/skaters/footage.py compare <folder>     the same, our own clip beside it, and what to try in skate_poses.py
    python tools/skaters/footage.py ready                what is still missing to read videos or our own clips
    python tools/skaters/footage.py ours                 re-measures our own clips (needs Godot) for the self-test
    python tools/skaters/footage.py --selftest           proves it on our own clips past made-up cameras

<folder>: one folder a move, named for it, one video (or JSON of joints) an angle, named for where the camera stood:
stride/side.mp4, stride/back.mp4, stride/front34.mp4; or the folder that holds such folders.

    --move=stride            the move, when the folder's name does not say it
    --out=<folder>           where the results go (else build/footage/<move>, which git ignores)
    --same-take / --takes    the clips are one take filmed by several cameras / are different takes (else it finds out)
    --sync=side:2.35,back:1.10   the second in each clip at which the same thing happens (a clap): one take
    --slow=4 or side:4       the clip plays this many times slower than life
    --box=side:0.4,0.2,0.2,0.6   which person: x, y, width, height at the start, shares of the picture
    --from=side:1.5  --to=side:6.0   only this stretch of a clip (seconds as the file plays)
    --moving=side / --still=side     the camera turned / stood on a tripod (else it finds out)
    --lens=side:0.75         the lens, focal length against the picture's long side (a phone's 1x: 0.75; else found out)
    --once / --repeats       the move happens once / over and over (else it finds out)
    --height=1.85            the skater's height, for speeds in m/s
    --look=realm_monk        which of our skaters to compare with
    --model=<file>           the tracker's model (else FOOTAGE_MODEL)

It suggests, a person decides: nothing here writes to skate_poses.py. Footage is only measured from: no frame, face or name
goes anywhere, and it refuses to put its results where git would take them.
"""
import os
import sys

sys.dont_write_bytecode = True
os.environ.setdefault("OPENBLAS_NUM_THREADS", "2")
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)

if os.name == "nt":                                            # behind a game: below normal, and never raised to it
    import ctypes
    k32 = ctypes.windll.kernel32
    k32.GetCurrentProcess.restype = ctypes.c_void_p
    me = ctypes.c_void_p(k32.GetCurrentProcess())
    if k32.GetPriorityClass(me) == 0x20:
        k32.SetPriorityClass(me, 0x4000)

if len(sys.argv) > 1 and sys.argv[1] == "--read-video":        # in the tracker's own Python (tracker.track)
    from footage import tracker
    a = sys.argv[2:]
    tracker.read_video(a[0], a[1], a[2], float(a[3]), float(a[4]) if a[4] else None, float(a[5]) if a[5] else None)
    sys.exit(0)

import json  # noqa: E402
import subprocess  # noqa: E402
import warnings  # noqa: E402

from footage import measures, report, selftest, tracker, tracks  # noqa: E402
from footage.analyse import analyse  # noqa: E402
from footage.tracks import FootageError  # noqa: E402


def flags(argv):
    out, rest = {}, []
    for a in argv:
        if a.startswith("--"):
            k, _, v = a[2:].partition("=")
            out.setdefault(k, []).append(v)
        else:
            rest.append(a)
    return out, rest


def per_clip(vals, name, many=False):
    """The value of a flag for one clip: "4" for all of them, "side:4" for one, "side:4,back:2" for some."""
    got = None
    for v in vals or []:
        for part in ([v] if many else v.split(",")):
            k, sep, x = part.partition(":")
            if not sep:
                got = part if got is None else got
            elif k == name:
                got = x
    return got


def private(path, what):
    """Footage and what comes of it stay out of the repo: inside it only a place git ignores will do."""
    p = os.path.abspath(path)
    try:
        inside = os.path.relpath(os.path.realpath(p), os.path.realpath(ROOT)).split(os.sep)[0] != os.pardir
    except ValueError:                    # another drive
        inside = False
    if not inside:
        return
    r = subprocess.run(["git", "-C", ROOT, "check-ignore", "-q", os.path.join(p, "x")])
    if r.returncode:
        raise FootageError("%s is inside the repo, which is public, where git would take it: keep footage and its results "
                           "outside, or under build/" % what)


def clip_files(folder):
    out = {}
    for f in sorted(os.listdir(folder)):
        n, e = os.path.splitext(f)
        if e.lower() in tracker.VIDEO or (e.lower() == ".json" and n != "clip"):
            out.setdefault(n, os.path.join(folder, f))
    return out


def load_clips(folder, out, fl):
    note = {}
    p = os.path.join(folder, "clip.json")
    if os.path.exists(p):
        with open(p, encoding="utf-8") as f:
            note = json.load(f)
    files = clip_files(folder)
    if not files:
        raise FootageError("no clips in %s" % os.path.basename(os.path.normpath(folder)))
    python, model = tracker.settings(ROOT, (fl.get("model") or [None])[0])
    clips = []
    for name, path in files.items():
        n = (note.get("clips") or {}).get(name, {})

        def opt(key, flag=None, many=False):
            v = per_clip(fl.get(flag or key), name, many)
            return n.get(key) if v is None else v
        slow = opt("slow")
        slow = float(slow) if slow else None
        start, end = opt("from"), opt("to")
        start, end = float(start) if start else None, float(end) if end else None
        box = opt("box", many=True)
        box = [float(q) for q in box.split(",")] if isinstance(box, str) else box
        moving = n.get("moving")
        for flag, val in (("moving", True), ("still", False)):
            if any(q in ("", name) for v in fl.get(flag, []) for q in v.split(",")):
                moving = val
        if not path.lower().endswith(".json"):
            js = os.path.join(out, "tracks", name + ".json")
            key = [os.path.getsize(path), int(os.path.getmtime(path)), slow, start, end]
            old = None
            if os.path.exists(js) and os.path.exists(js + ".key"):
                with open(js + ".key", encoding="utf-8") as f:
                    old = json.load(f)
            if old != key:
                os.makedirs(os.path.dirname(js), exist_ok=True)
                print("reading %s ..." % name, flush=True)
                tracker.track(path, js, python, model, slow or 1.0, start, end)
                with open(js + ".key", "w", encoding="utf-8") as f:
                    json.dump(key, f)
            path = js
        clips.append(tracks.load(path, name, slow, box, start, end, moving))
    return clips, note


def godot():
    g = os.environ.get("GODOT")
    return g if g and os.path.exists(g) else None


def export_ours(out, look, moves):
    r = subprocess.run([godot(), "--headless", "--path", ROOT, "--script", "res://tools/skaters/footage_export.gd", "--",
                        out, "--look=" + look, "--moves=" + moves], capture_output=True, text=True, timeout=300)
    line = [q for q in r.stdout.splitlines() if q.startswith("FOOTAGE")]
    if not line or not any("wrote" in q for q in line):
        raise FootageError("our own clip could not be read: " + (line[0] if line else "Godot said nothing"))


def our_clip(move, look, out):
    """(measures of our own clip, its name) as the game draws it now, or as kept for the self-test when there is no Godot."""
    if godot():
        p = os.path.join(out, "ours.json")
        export_ours(p, look, move)
        name = look
    else:
        p, name = selftest.OWN, None
    with open(p, encoding="utf-8") as f:
        doc = json.load(f)
    if move not in doc["moves"]:
        return None, "there is no %s clip of ours to compare with" % move
    if name is None:
        name = doc["look"] + ", as kept for the self-test, which may be older than the game: set GODOT for today's"
    m = measures.own(*selftest.own_clip(doc, move))
    m.rate = doc.get("rate")
    return m, name


# our moves that go round and round, and those that happen once; any other name: found out from the clips
REPEATS = {"stride": True, "crossover": True, "glide": True, "hockey_stop": False, "check": False, "deke": False,
           "spin": False, "poke": False, "wrist_shot": False, "slap_shot": False, "shot": False}


def one(folder, fl, compare):
    move = (fl.get("move") or [os.path.basename(os.path.normpath(folder)).lower()])[0]
    out = os.path.join((fl.get("out") or [os.path.join(ROOT, "build", "footage")])[0], move)
    private(folder, "that folder of clips")
    private(out, "the output folder")
    os.makedirs(out, exist_ok=True)
    clips, note = load_clips(folder, out, fl)
    same = True if "same-take" in fl or "sync" in fl else False if "takes" in fl else note.get("same_take")
    once = True if "once" in fl else False if "repeats" in fl else note.get("once")
    repeats = REPEATS.get(move) if once is None else not once
    sync = {c.name: per_clip(fl.get("sync"), c.name) or (note.get("clips") or {}).get(c.name, {}).get("sync") for c in clips}
    sync = {k: float(v) for k, v in sync.items()} if all(v is not None for v in sync.values()) else None
    if sync:          # said in the file's own seconds
        sync = {c.name: sync[c.name] / c.slow for c in clips}
        same = True if same is None else same
    lens = {c.name: per_clip(fl.get("lens"), c.name) for c in clips}
    lens = {k: float(v) for k, v in lens.items() if v}
    body, log = analyse(clips, same, repeats, sync, lens)
    log = ["%s: %s" % (c.name, q) for c in clips for q in c.notes] + log
    m = measures.measured(body)
    own = name = None
    if compare:
        own, name = our_clip(move, (fl.get("look") or ["realm_monk"])[0], out)
    if compare and own is None:
        log.append(name)
    elif compare and own.cyclic != m.cyclic:
        log.append("ours %s and this footage %s: not compared" % (("repeats", "does not")[::1 if own.cyclic else -1]))
        own = None
    if m.tracked:
        log.append("read by a body tracker: bends and leans are hints, the skates' way out and up, the sway, the hips' turn "
                   "and the timing are surer (footage.md, \"The tracker\")")
    h = (fl.get("height") or [note.get("height")])[0]
    L = report.write(out, move, m, body, log, own, name or "", float(h) if h else None, clips)
    stop = next((i for i, q in enumerate(L) if q == "## Every measure"), len(L))
    print("\n".join(L[:stop] if compare else L))
    print("Written: report.md, measures.json, plots.png, figures.png in %s" % out)


def main():
    argv = sys.argv[1:]
    fl, rest = flags(argv)
    warnings.simplefilter("ignore")
    if "selftest" in fl:
        seeds = tuple(int(s) for s in (fl.get("seeds") or ["1"])[0].split(","))
        return 0 if selftest.main(seeds, "all" in fl, (fl.get("only") or [None])[0]) else 1
    if not rest or rest[0] not in ("measure", "compare", "ready", "ours") or (rest[0] in ("measure", "compare")
                                                                             and len(rest) != 2):
        print(__doc__)
        return 2
    if rest[0] == "ready":
        why = tracker.missing(*tracker.settings(ROOT, (fl.get("model") or [None])[0]))
        print(why or "Videos can be read.")
        print("Our own clips can be read from the game." if godot() else "GODOT is not set: comparing uses the kept copy of "
              "our clips.")
        return 0
    if rest[0] == "ours":
        if not godot():
            print("GODOT is not set to the console Godot")
            return 1
        export_ours(selftest.OWN, (fl.get("look") or ["realm_monk"])[0], "stride,crossover,hockey_stop")
        print("written: own_clips.json, what the self-test and a compare without Godot use")
        return 0
    folder = rest[1]
    try:
        if not os.path.isdir(folder):
            raise FootageError("there is no folder %s" % folder)
        subs = [os.path.join(folder, d) for d in sorted(os.listdir(folder)) if os.path.isdir(os.path.join(folder, d))]
        moves = [folder] if clip_files(folder) else [d for d in subs if clip_files(d)]
        if not moves:
            raise FootageError("no clips in there: put each move's clips in a folder named for the move (stride/side.mp4, "
                               "stride/back.mp4)")
        for d in moves:
            one(d, fl, rest[0] == "compare")
    except FootageError as e:
        print("FOOTAGE:", e)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
