"""The other end of the in-game developer chat (#337): the notes F1 leaves in .devnotes/ (a .png and a .json each). What to
do with them: docs/DEVNOTES.md. The folder is the main checkout's, the one play.bat starts, from any worktree of it.

    python tools/devnotes.py [list] [--all]        the notes not processed yet (--all: every one)
    python tools/devnotes.py next                  claims the oldest new one and prints it: its status goes to "working"
    python tools/devnotes.py commit ID "what was changed and why"
                                                   commits what is staged (git add it first), the note in the message,
                                                   writes the summary and the commit into the note: "processed"
    python tools/devnotes.py skip ID "why"         nothing to change in the code (already fixed, not a bug): "processed"
    python tools/devnotes.py ask ID "question"     it can't be told what is meant: "question", not handed out again
    python tools/devnotes.py reopen ID             back to "new" (a run that died, an answer to a question)
    --dir=PATH                                     another folder of notes (tests)

A note is claimed with a .lock file nobody else can make, so two runs never get the same one.
"""
import json
import os
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import privacy_check

TRAILER = "Co-Authored-By: Claude <noreply@anthropic.com>"


def git(*args, **kw):
    return subprocess.run(["git"] + list(args), capture_output=True, text=True, encoding="utf-8", **kw)


def folder(args):
    for a in args:
        if a.startswith("--dir="):
            return os.path.abspath(a[6:])
    here = os.path.dirname(os.path.abspath(__file__))
    first = git("-C", here, "worktree", "list", "--porcelain").stdout.splitlines()[0]   # the main checkout comes first
    return os.path.join(first[len("worktree "):], ".devnotes")


def read(where, note_id):
    path = os.path.join(where, os.path.basename(note_id) + ".json")
    if not os.path.exists(path):
        sys.exit("no note %s in %s" % (note_id, where))
    with open(path, encoding="utf-8") as f:
        return path, json.load(f)


def write(path, d):
    with open(path + ".tmp", "w", encoding="utf-8", newline="\n") as f:
        json.dump(d, f, indent=2, ensure_ascii=False)
        f.write("\n")
    os.replace(path + ".tmp", path)


def notes(where):
    if not os.path.isdir(where):
        return []
    return [read(where, n[:-5]) for n in sorted(os.listdir(where)) if n.endswith(".json")]


def finish(path, d, status, **more):
    d.update(status=status, handled=time.strftime("%Y-%m-%d %H:%M:%S"), **more)
    write(path, d)
    lock = path[:-5] + ".lock"
    if os.path.exists(lock):
        os.remove(lock)
    print("%s: %s" % (d["id"], status))


def show(path, d):
    print(json.dumps(d, indent=2, ensure_ascii=False))
    shot = d.get("screenshot")
    print("SCREENSHOT %s" % (os.path.join(os.path.dirname(path), shot) if shot else "none"))


def main():
    if [a for a in sys.argv[1:] if a.startswith("--") and a != "--all" and not a.startswith("--dir=")]:
        sys.exit(__doc__)                             # a mistyped option must not claim a real note
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    where = folder(sys.argv[1:])
    what = args[0] if args else "list"
    if what == "list":
        shown = [d for _p, d in notes(where) if "--all" in sys.argv or d["status"] != "processed"]
        for d in shown:
            print("%-24s %-10s %s" % (d["id"], d["status"], " ".join(d["note"].split())[:90]))
        print("%d note%s%s in %s" % (len(shown), "" if len(shown) == 1 else "s", "" if "--all" in sys.argv else " to do", where))
        return
    if what == "next":
        for path, d in notes(where):
            if d["status"] != "new":
                continue
            try:
                os.close(os.open(path[:-5] + ".lock", os.O_CREAT | os.O_EXCL))
            except FileExistsError:
                continue
            path, d = read(where, d["id"])
            if d["status"] != "new":                  # done between the list and the lock
                os.remove(path[:-5] + ".lock")
                continue
            d["status"] = "working"
            write(path, d)
            show(path, d)
            return
        print("no new notes")
        return
    if len(args) < (2 if what == "reopen" else 3) or what not in ("commit", "skip", "ask", "reopen"):
        sys.exit(__doc__)
    path, d = read(where, args[1])
    if what == "reopen":
        finish(path, d, "new")
        return
    if d["status"] == "processed":
        sys.exit("%s is processed already (%s)" % (d["id"], d.get("fix_commit") or d.get("summary")))
    if what == "ask":
        finish(path, d, "question", question=args[2])
    elif what == "skip":
        finish(path, d, "processed", summary=args[2], fix_commit="")
    else:
        if git("diff", "--cached", "--quiet").returncode == 0:
            sys.exit("nothing staged: git add the fix first")
        first = " ".join(d["note"].split())
        message = "Dev note: %s\n\nThe note:\n%s\n\nThe fix:\n%s\n\nDev-Note: %s\n%s\n" % (
            first if len(first) <= 60 else first[:57].rstrip() + "...", "\n".join("> " + l for l in d["note"].splitlines()),
            args[2], d["id"], TRAILER)
        if privacy_check._hits(message.encode("utf-8"), privacy_check.personal_strings()):
            sys.exit("the note or the summary has a personal detail (a user name, a home folder or an email) and commit messages "
                     "are public: not committed. Ask the person.")
        r = git("commit", "-F", "-", input=message)
        if r.returncode != 0:
            sys.exit("git commit failed:\n" + r.stdout + r.stderr)
        sha = git("rev-parse", "HEAD").stdout.strip()
        finish(path, d, "processed", summary=args[2], fix_commit=sha)
        print("commit %s; to undo it: git revert %s" % (sha[:9], sha[:9]))


if __name__ == "__main__":
    main()
