"""Keeps the user's own details out of the public repo and the builds: their home folder's path and its name (the
Windows / Linux user name), and the git author email. The repo is public and the builds go out on GitHub Releases.

    python tools/privacy_check.py                 the tracked files (git ls-files), text and binary
    python tools/privacy_check.py FILE [FILE...]  those files too (a built Frostbreak.exe, a .zip's members)

Nothing personal is written in here: the strings are worked out on the machine that runs it. Prints where each one
was found (with the string itself masked) and exits 1 if anything was; the build scripts call check_files() on what
they export (tools/build_win.py; tools/update_check.py on its test builds). Ported from Slampipe's.

On GitHub's machines (#350) the home folder and user name are the machine's ("runner", a word the repo uses), not a
person's, so instead of those it looks for anybody's: a Windows or Mac home folder path (C:, Users, a name) or a Linux
one that isn't a machine's, and every commit author's email.
"""
import os
import re
import subprocess
import sys
import tarfile
import zipfile

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))


# Somebody's home folder: C:\Users\<name> (either slash, also doubled as in JSON), /Users/<name>/ or /home/<name>/.
HOME_PATH = re.compile(rb"(?:[a-z]:(?:\\{1,2}|/)users(?:\\{1,2}|/)|(?<![\w.])/(?:home|users)/)([a-z0-9][\w.-]{0,40})(?=[\\/])", re.I)
NOBODY = {b"public", b"default", b"runner", b"runneradmin", b"deck", b"you", b"name", b"user", b"username", b"..."}


def on_github() -> bool:
    return os.environ.get("GITHUB_ACTIONS") == "true"


def personal_strings() -> list:
    """This machine's home folder (both slash styles) and its name if it's long enough not to turn up by chance, and
    the git emails (and their names) except GitHub no-reply ones. Lower-cased; matching ignores case."""
    if on_github():
        r = subprocess.run(["git", "-C", ROOT, "log", "--format=%ae%n%ce"], capture_output=True, text=True)
        return sorted({e.lower() for e in r.stdout.split() if "@" in e and not e.endswith("@github.com")
                       and not e.endswith("users.noreply.github.com")}, key=len, reverse=True)
    home = os.path.expanduser("~")
    out = {home, home.replace("\\", "/")}
    name = os.path.basename(home.rstrip("\\/"))
    if len(name) >= 5:
        out.add(name)
    # The emails git knows: this repo's, the user-wide one (the repo's may be GitHub's no-reply address, set so the real
    # one stays out of commits) and the last commit's author. GitHub no-reply addresses are public by design: skipped.
    for cmd in (["config", "user.email"], ["config", "--global", "user.email"], ["log", "-1", "--format=%ae"]):
        r = subprocess.run(["git", "-C", ROOT] + cmd, capture_output=True, text=True)
        email = r.stdout.strip()
        if "@" in email and not email.endswith("users.noreply.github.com"):
            out.add(email)
            out.add(email.split("@")[0])   # the address's own name, if long enough (the length rule below)
    return sorted({s.lower() for s in out if len(s) >= 5}, key=len, reverse=True)


def _mask(s: str) -> str:
    return s[:2] + "*" * max(len(s) - 4, 1) + s[-2:]


def _hits(data: bytes, strings: list) -> list:
    low = data.lower()
    found = []
    for s in strings:
        for enc in (s.encode("utf-8"), s.encode("utf-16-le")):
            if enc in low:
                found.append(_mask(s))
                break
    if on_github():
        names = set()
        for text in (data, data.replace(b"\0", b"")):   # (the second: UTF-16 text)
            names |= {m.group(1).lower() for m in HOME_PATH.finditer(text)}
        found += ["a home folder (%s)" % _mask(n.decode("utf-8", "replace").ljust(5)) for n in sorted(names - NOBODY)]
    return found


def _members(path: str):
    """(name, bytes) for the file, and for each member of a .zip or .tar.gz."""
    with open(path, "rb") as f:
        yield path, f.read()
    if zipfile.is_zipfile(path):
        with zipfile.ZipFile(path) as z:
            for n in z.namelist():
                yield "%s:%s" % (path, n), z.read(n)
    elif path.endswith((".tar.gz", ".tgz")):
        with tarfile.open(path, "r:gz") as t:
            for m in t.getmembers():
                if m.isfile():
                    yield "%s:%s" % (path, m.name), t.extractfile(m).read()


def check_files(paths: list, strings: list = None) -> list:
    """[(where, [masked strings])] for every file (or archive member) holding a personal string."""
    strings = strings if strings is not None else personal_strings()
    bad = []
    for p in paths:
        for where, data in _members(p):
            h = _hits(data, strings)
            if h:
                bad.append((where, h))
    return bad


def tracked_files() -> list:
    r = subprocess.run(["git", "-C", ROOT, "ls-files", "-z"], capture_output=True, check=True)
    return [os.path.join(ROOT, p) for p in r.stdout.decode("utf-8").split("\0") if p and os.path.isfile(os.path.join(ROOT, p))]


def main() -> None:
    files = sys.argv[1:] or tracked_files()
    bad = check_files(files)
    for where, h in bad:
        print("personal detail in %s: %s" % (os.path.relpath(where, ROOT) if where.startswith(ROOT) else where, ", ".join(h)))
    print("privacy_check: %d files, %s" % (len(files), "%d with personal details" % len(bad) if bad else "clean"))
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
