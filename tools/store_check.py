"""What is still missing for the Steam store page (#558): python tools/store_check.py [folder]

Looks in docs/launch/store, or in the folder given, for the pictures Steam asks for, by name and size (read on Steam's pages
on 26 Dec 2026: docs/launch/store-page.md). Needs Pillow. It uploads nothing.
"""
import glob
import os
import sys

from PIL import Image

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PICTURES = {"header": (920, 430), "small_capsule": (462, 174), "main_capsule": (1232, 706), "vertical_capsule": (748, 896),
            "library_capsule": (600, 900), "library_header": (920, 430), "library_hero": (3840, 1240), "app_icon": (184, 184)}


def main():
    folder = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "docs", "launch", "store")
    todo = 0

    def say(good, what):
        nonlocal todo
        todo += not good
        print("%s %s" % ("ok     " if good else "TO DO  ", what))

    def find(name):
        return sorted(p for p in glob.glob(os.path.join(folder, name)) if p.lower().endswith((".png", ".jpg", ".jpeg")))

    def size(path):
        with Image.open(path) as im:
            return im.size

    for name, want in PICTURES.items():
        got = find(name + ".*")
        have = size(got[0]) if got else None
        say(have == want, "%s, %d x %d%s" % (name, *want, "" if have in (None, want) else ": it is %d x %d" % have))
    logo = find("library_logo.png")
    say(bool(logo) and (size(logo[0])[0] == 1280 or size(logo[0])[1] == 720), "library_logo.png, see-through, 1280 wide or 720 tall")
    icon = find("shortcut_icon.*")
    say(bool(icon) and size(icon[0]) in ((256, 256), (512, 512)), "shortcut_icon, 256 or 512 square")
    good = 0
    for p in find("screenshot_*"):
        w, h = size(p)
        fits = w >= 1920 and h >= 1080 and abs(w / h - 16 / 9) < 0.01
        good += fits
        if not fits:
            print("        %s is %d x %d: it has to be 16:9 and at least 1920 x 1080" % (os.path.basename(p), w, h))
    say(good >= 5, "screenshots: %d good ones, at least 5 are needed" % good)
    say(bool(glob.glob(os.path.join(folder, "trailer.mp4"))), "trailer.mp4")
    print("store_check: %s" % ("everything is there" if not todo else "%d still to do" % todo))


if __name__ == "__main__":
    main()
