"""The rules' fingerprint: one word that says which rules of the game and which online talk a copy of Frostbreak has. Two
games can play each other online when their online version (Net.PROTO) and this word are the same (#350); a commit that
only changes documents, pictures or tools leaves it alone.

    python tools/rules_print.py            prints the word, e.g. 3f2a9c01b7de
    python tools/rules_print.py --list     ... and the files it is made from

An exported game can't work it out (its scripts are compiled), so a build writes it into build_stamp.txt as the stamp's
fourth field: "<N> <commit>[+changes] <YYYY-MM-DD> <word>" (tools/build_win.py: `fingerprint()`). A game running from the
project's folder works it out from its files at the start (Net.rules_print in scripts/net/net.gd), so changes that aren't
committed count by themselves. The two must give the same word: tests/update_tests.gd runs this and compares.

What goes in: the files the list RULES in scripts/net/net.gd names (read from there, so there is one list), sorted by
path. For each: its path from the project's folder with forward slashes, a line feed, its text with line feeds only (a
checkout on Windows may have CRLF) and without a byte order mark, then a zero byte. The word is the
first 12 hex digits of the SHA-256 of all that.
"""
import hashlib
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LENGTH = 12


def rules_files(root=ROOT):
    """The paths (from root, forward slashes) the fingerprint is made from, sorted."""
    with open(os.path.join(root, "scripts", "net", "net.gd"), encoding="utf-8") as f:
        found = re.search(r"^const RULES := (\[.*?\])", f.read(), re.M | re.S)
    if not found:
        sys.exit("rules_print: no RULES list in scripts/net/net.gd")
    out = []
    for item in json.loads(found.group(1)):
        if item.endswith("/"):
            folder = os.path.join(root, *item.strip("/").split("/"))
            out += [item + name for name in os.listdir(folder) if name.endswith(".gd")]
        else:
            out.append(item)
    return sorted(out)


def fingerprint(root=ROOT):
    """The word for the project in root, as its files are now."""
    h = hashlib.sha256()
    for rel in rules_files(root):
        with open(os.path.join(root, *rel.split("/")), "rb") as f:
            text = f.read()
        if text.startswith(b"\xef\xbb\xbf"):
            text = text[3:]
        try:
            clean = b"\0" not in text and text.decode("utf-8") is not None
        except UnicodeDecodeError:
            clean = False
        if not clean:   # (Godot would read it as something else, and the two words would differ)
            sys.exit("rules_print: %s isn't clean UTF-8 text (a stray byte?): save it again as UTF-8" % rel)
        h.update(rel.encode("utf-8") + b"\n" + text.replace(b"\r\n", b"\n") + b"\0")
    return h.hexdigest()[:LENGTH]


if __name__ == "__main__":
    print(fingerprint())
    if "--list" in sys.argv[1:]:
        print("\n".join(rules_files()))
