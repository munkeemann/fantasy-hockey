"""The publishing end of .github/workflows/release.yml (#350). Standard library and the gh program only.

    python tools/installer/release.py check --dir=DIR       the four files are there, are what frostbreak-build.json says,
                                                            and were built from the commit checked out (exit 1 if not)
    python tools/installer/release.py notes                 prints the release's text (what changed since the newest one)
    python tools/installer/release.py publish --dir=DIR [--dry-run]

publish: checks; stops quietly when a release with this build number or a higher one is already out (never an older build
over a newer one); makes a draft with all four files and compares what GitHub got with what was sent; makes the draft
public and "latest" in one step, so the permanent links never point at half a release; asks for the link people share;
then tidies up. A run that failed half way leaves a draft nobody sees, which the next run deletes.

Tidying deletes only releases this script made (MARK in their text, published by GitHub's own bot): all but the newest
KEEP, and never one younger than a day, in case somebody's game is downloading it. Releases made by hand stay.

GitHub lets a workflow publish a commit only while its .github/workflows is the same as master's. When a workflow was
changed on master meanwhile, publish starts a fresh run there instead (nothing else would: such a merge needn't touch the game).

"What's new" is what commit messages say to the players, in lines that start with "For players:" (for_players); without any
there's no such part, and the page shows none. The words go to git and gh as data, never through a shell, with Markdown,
links and @names made harmless.
"""
import datetime
import json
import os
import re
import subprocess
import sys
import tempfile
import time
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
REPO = os.environ.get("GITHUB_REPOSITORY", "munkeemann/fantasy-hockey")
PAGE = "https://munkeemann.github.io/fantasy-hockey/play/"
INFO = "frostbreak-build.json"
SETUP = "Frostbreak-Setup.exe"
MARK = "<!-- frostbreak: published automatically -->"
BOT = "github-actions[bot]"
KEEP = 5
MOST = 25   # changes listed


def arg(name, default=""):
    for a in sys.argv[1:]:
        if a.startswith("--" + name + "="):
            return a.split("=", 1)[1]
    return default


def call(cmd, **kw):
    r = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", cwd=ROOT, **kw)
    if r.returncode != 0:
        sys.exit("%s failed (exit %d): %s" % (" ".join(cmd[:4]), r.returncode, r.stderr.strip()[-800:]))
    return r.stdout


def git(*args):
    return call(["git"] + list(args))


def api(path, *args):
    out = call(["gh", "api", path] + list(args))
    return json.loads(out) if out.strip() else None


# --- the releases there are ---

def number(release):
    m = re.fullmatch(r"build-(\d+)", release["tag_name"])
    return int(m.group(1)) if m else 0


def releases():
    pages = api("repos/%s/releases?per_page=100" % REPO, "--paginate", "--slurp")
    return [r for page in pages for r in page]


def newest(all_releases):
    out = [r for r in all_releases if not r["draft"] and not r["prerelease"] and number(r)]
    return max(out, key=number) if out else None


def ours(release):
    """Made by this script, on GitHub: the only releases it may delete."""
    return MARK in (release["body"] or "") and release["author"]["login"] == BOT and number(release) > 0


def to_delete(all_releases, build, now=None):
    """The releases that go once `build` is out: leftover drafts of ours, and ours beyond the newest KEEP older than a day."""
    now = now or datetime.datetime.now(datetime.timezone.utc)
    mine = sorted([r for r in all_releases if ours(r)], key=number, reverse=True)
    out = [r for r in mine if r["draft"] and number(r) != build]
    for r in [r for r in mine if not r["draft"]][KEEP:]:
        day = datetime.datetime.fromisoformat(r["published_at"].replace("Z", "+00:00"))
        if now - day > datetime.timedelta(days=1) and number(r) < build:
            out.append(r)
    return out


# --- what changed ---

def plain(words):
    """A line as a friend reads it: no ticket numbers, nothing Markdown or GitHub acts on."""
    some = r"#\d+(?:\s*(?:,|-|and|&|to)\s*#?\d+)*"
    t = re.sub(r"\s*\((?:tickets?\s+)?%s\)" % some, "", words)
    t = re.sub(r"\s*%s" % some, "", t)
    t = re.sub(r"[\x00-\x1f]+", " ", t)
    t = re.sub(r"\s+", " ", t).strip(" :-")[:200]
    t = t.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace("@", "@\u200b").replace("://", ":\u200b//")
    t = re.sub(r"([\\`*_\[\]#|~!])", r"\\\1", t)
    return t[:1].upper() + t[1:]


def for_players(message):
    """What a commit message says to the players: each "For players: ..." (or "* For players: ...") and the lines it goes on
    over, up to an empty line, another point or another "Word:" line. "For players: nothing" says nothing."""
    out, now = [], None
    for line in message.splitlines() + [""]:
        m = re.match(r"\s*(?:[-*]\s+)?for players:\s*(.*)$", line, re.I)
        if now is not None and (m or not line.strip() or re.match(r"\s*(?:[-*]\s|-{3}|[\w-]+(?: \w+)?:\s)", line)):
            out.append(" ".join(now))
            now = None
        if m:
            now = [m.group(1).strip()]
        elif now is not None:
            now.append(line.strip())
    return [t for t in out if t and t.strip(" .").lower() not in ("nothing", "none", "-")]


def changes(since):
    """What's new for the players since a commit, newest first: only what somebody wrote for them (for_players). The titles
    are for developers, and half of them are about things that aren't in the game people get."""
    out = []
    for message in git("log", "--format=%B%x1e", "%s..HEAD" % since).split("\x1e"):
        for words in for_players(message):
            t = plain(words)
            if t and t not in out:
                out.append(t)
    return out


def notes(last, build):
    since = api("repos/%s/commits/%s" % (REPO, last["tag_name"]))["sha"] if last else ""
    new = changes(since) if since else []
    lines = [MARK, "", "**New here?** Download **[%s](https://github.com/%s/releases/latest/download/%s)** (Windows 10 or 11) and "
             "open it. [This page](%s) shows every step." % (SETUP, REPO, SETUP, PAGE), "",
             "Windows will probably show a blue box, \"Windows protected your PC\". That is because the game isn't signed: "
             "Windows can't say who made it. If you trust the person who sent you here, click **More info**, then **Run "
             "anyway**.", "",
             "**Already playing?** You don't need anything from here: start the game, and its front menu offers the new version.", ""]
    if new:
        lines += ["## What's new", ""] + ["- " + t for t in new[:MOST]] + [""]
    lines += ["## The files below", "",
              "- `%s`: the Windows installer. This is the one you want." % SETUP,
              "- `Frostbreak-steamdeck-...tar.gz`: for the Steam Deck (the README inside has the steps).",
              "- `Frostbreak-windows-...zip`: the Windows game without an installer.",
              "- `%s` and the source code files: you can ignore these." % INFO, ""]
    if last:
        lines += ["For developers: [every change since %s](https://github.com/%s/compare/%s...build-%d)" % (
            last["tag_name"], REPO, last["tag_name"], build), ""]
    return "\n".join(lines)


# --- the files ---

def sha256(path):
    import hashlib
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


def files(folder):
    """{name: (path, size, sha256)} of the release's four files, checked against frostbreak-build.json and the checkout."""
    with open(os.path.join(folder, INFO), encoding="utf-8") as f:
        info = json.load(f)
    build, head = info["build"], git("rev-parse", "HEAD").strip()
    wrong = []
    if info["commit"] != head:
        wrong.append("built from %s, not from the commit checked out (%s)" % (info["commit"], head))
    if build != int(git("rev-list", "--count", "HEAD")):
        wrong.append("build %d isn't the number of commits here" % build)
    names = {"installer": SETUP, "windows": "Frostbreak-windows-build-%d.zip" % build,
             "linux": "Frostbreak-steamdeck-build-%d.tar.gz" % build}
    out = {INFO: os.path.join(folder, INFO)}
    for system, name in names.items():
        path = os.path.join(folder, name)
        said = info["files"].get(system, {})
        if not os.path.exists(path):
            wrong.append("no %s" % name)
        elif (said.get("name"), said.get("size"), said.get("sha256")) != (name, os.path.getsize(path), sha256(path)):
            wrong.append("%s isn't the file %s describes" % (name, INFO))
        out[name] = path
    extra = sorted(set(os.listdir(folder)) - set(out))
    if extra:
        wrong.append("files that don't belong: %s" % ", ".join(extra))
    if wrong:
        sys.exit("not fit to publish: " + "; ".join(wrong))
    print("build %d of %s: %s" % (build, head[:7], ", ".join(sorted(out))))
    return build, head, {n: (p, os.path.getsize(p), sha256(p)) for n, p in out.items()}


def link_works(size):
    """The permanent link people share gives this installer."""
    url = "https://github.com/%s/releases/latest/download/%s" % (REPO, SETUP)
    said = ""
    for _ in range(12):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, method="HEAD"), timeout=30) as r:
                said = "%s bytes" % r.headers.get("Content-Length")
                if said == "%d bytes" % size:
                    print("the link works: %s (%s)" % (url, said))
                    return
        except OSError as e:
            said = str(e)
        time.sleep(10)
    sys.exit("the release is out, but %s answers: %s" % (url, said))


def started_again():
    """True when master's workflows aren't this commit's any more: GitHub would refuse this release, so a fresh run on
    master was started instead."""
    git("fetch", "--quiet", "origin", "master")
    if git("rev-parse", "HEAD:.github/workflows") == git("rev-parse", "FETCH_HEAD:.github/workflows"):
        return False
    call(["gh", "workflow", "run", "release.yml", "--repo", REPO, "--ref", "master"])
    print("A workflow changed on master meanwhile, and GitHub publishes only from a commit with the same ones: "
          "started a fresh run on master instead of publishing this.")
    return True


def publish(folder, dry):
    build, commit, there = files(folder)
    tag = "build-%d" % build
    every = releases()
    last = newest(every)
    if last and number(last) >= build:
        print("%s is already out: nothing to publish." % last["tag_name"])
        return
    text = notes(last, build)
    if dry:
        print(text)
        print("would publish %s with %s" % (tag, ", ".join(sorted(there))))
        return
    if started_again():
        return
    for r in every:
        if r["draft"] and ours(r):
            api("repos/%s/releases/%d" % (REPO, r["id"]), "-X", "DELETE")
            print("deleted the leftover draft %s" % r["tag_name"])
    with tempfile.NamedTemporaryFile("w", suffix=".md", delete=False, encoding="utf-8") as f:
        f.write(text)
    call(["gh", "release", "create", tag, "--repo", REPO, "--draft", "--target", commit, "--title", "Frostbreak build %d" % build,
          "--notes-file", f.name] + [p for p, _size, _sha in there.values()])
    every = releases()
    draft = [r for r in every if r["draft"] and r["tag_name"] == tag and ours(r)]
    if len(draft) != 1:
        sys.exit("expected one draft for %s, found %d" % (tag, len(draft)))
    got = {a["name"]: (a["size"], a.get("digest") or "", a["state"]) for a in draft[0]["assets"]}
    want = {n: (size, "sha256:" + sha, "uploaded") for n, (_p, size, sha) in there.items()}
    if got != want:
        sys.exit("GitHub has other files than were sent: %s" % got)
    last = newest(every)
    if last and number(last) >= build:
        sys.exit("%s came out meanwhile: this one stays a draft" % last["tag_name"])
    if started_again():
        return   # (the draft stays hidden, and the fresh run deletes it)
    out = api("repos/%s/releases/%d" % (REPO, draft[0]["id"]), "-X", "PATCH", "-F", "draft=false", "-f", "make_latest=true")
    print("published: %s" % out["html_url"])
    link_works(there[SETUP][1])
    for r in to_delete(releases(), build):
        api("repos/%s/releases/%d" % (REPO, r["id"]), "-X", "DELETE")
        if not r["draft"]:
            api("repos/%s/git/refs/tags/%s" % (REPO, r["tag_name"]), "-X", "DELETE")
        print("deleted the old %s" % r["tag_name"])


def main():
    what = sys.argv[1] if len(sys.argv) > 1 else ""
    if what == "check":
        files(os.path.abspath(arg("dir")))
    elif what == "notes":
        sys.stdout.reconfigure(encoding="utf-8")
        print(notes(newest(releases()), int(git("rev-list", "--count", "HEAD"))))
    elif what == "publish":
        sys.stdout.reconfigure(encoding="utf-8")
        publish(os.path.abspath(arg("dir")), "--dry-run" in sys.argv)
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
