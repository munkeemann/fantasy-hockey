#!/bin/bash
# Frostbreak's pictures and name on the Steam Deck (#492). Run in Desktop Mode, once:
#     curl -fsSL https://munkeemann.github.io/fantasy-hockey/play/deck/on-steam.sh | bash
# It finds the game among Steam's own-added games, fetches the pictures, closes Steam, names the entry Frostbreak, puts the
# pictures in, and starts Steam again. The files it changes are copied first, beside themselves (.before-frostbreak).
main() {
	set -u
	export FB_FROM="${FB_FROM:-https://munkeemann.github.io/fantasy-hockey/play/deck}"
	export FB_ART; FB_ART="$(mktemp -d)"
	trap 'rm -rf "$FB_ART"' EXIT
	say() {
		echo "$2"
		if [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ] && [ -z "${FB_TEST:-}" ] && command -v kdialog >/dev/null; then
			kdialog --title Frostbreak "--$1" "$2" >/dev/null 2>&1
		fi
	}
	command -v python3 >/dev/null || { say error "This needs python3, which the Steam Deck has. Nothing was changed."; return 1; }
	cat > "$FB_ART/do.py" <<'PY'
import glob, os, shutil, struct, sys

ART = os.environ["FB_ART"]
NAME = "Frostbreak"
KEEP = ".before-frostbreak"


def read(b, i=0):
    """Steam's binary list: [[kind, key, value], ...] and where it ends."""
    out = []
    while True:
        kind = b[i]
        i += 1
        if kind == 8:
            return out, i
        e = b.index(0, i)
        key, i = b[i:e], e + 1
        if kind == 0:
            val, i = read(b, i)
        elif kind == 1:
            e = b.index(0, i)
            val, i = b[i:e], e + 1
        elif kind == 2:
            val, i = b[i:i + 4], i + 4
        elif kind == 7:
            val, i = b[i:i + 8], i + 8
        else:
            raise ValueError("kind %d" % kind)
        out.append([kind, key, val])


def write(items):
    out = b""
    for kind, key, val in items:
        out += bytes([kind]) + key + b"\0" + (write(val) if kind == 0 else val + b"\0" if kind == 1 else val)
    return out + b"\x08"


def field(game, key):
    return next((f for f in game if f[1].lower() == key), None)


def games():
    """[file, its list, [this game's entries]] for every account on the Deck that has the game."""
    found, seen = [], set()
    for root in ("~/.local/share/Steam", "~/.steam/steam"):
        for path in glob.glob(os.path.join(os.path.expanduser(root), "userdata", "*", "config", "shortcuts.vdf")):
            path = os.path.realpath(path)
            if path in seen:
                continue
            seen.add(path)
            with open(path, "rb") as f:
                raw = f.read()
            tree, end = read(raw)
            if write(tree) != raw[:end]:
                raise ValueError("a list this can't write back as it was")
            mine = []
            for kind, _, game in (tree[0][2] if tree else []):
                exe = field(game, b"exe") if kind == 0 else None
                if exe and b"frostbreak.x86_64" in exe[2].lower() and field(game, b"appid") and field(game, b"appname"):
                    mine.append(game)
            if mine:
                found.append([path, tree, raw[end:], mine])
    return found


def put(path, data):
    if os.path.exists(path) and not os.path.exists(path + KEEP):
        shutil.copy2(path, path + KEEP)
    with open(path + ".new", "wb") as f:
        f.write(data)
    if os.path.exists(path):
        shutil.copymode(path, path + ".new")
    os.replace(path + ".new", path)


def layouts(steam, user, old):
    """The buttons chosen for the game are kept under its name: under the new one too."""
    new = NAME.lower()
    old = old.lower()
    base = os.path.join(steam, "steamapps", "common", "Steam Controller Configs", user, "config")
    if old == new or not os.path.isdir(base):
        return
    if os.path.isdir(os.path.join(base, old)) and not os.path.exists(os.path.join(base, new)):
        shutil.copytree(os.path.join(base, old), os.path.join(base, new))
    for path in glob.glob(os.path.join(base, "configset_*.vdf")):
        with open(path, encoding="utf-8", newline="") as f:
            text = f.read()
        at = text.lower().find('"%s"' % old)
        if at < 0 or '"%s"' % new in text.lower():
            continue
        start = text.find("{", at)
        end = text.find("}", start)
        if start < 0 or end < 0 or text[at + len(old) + 2:start].strip() or "{" in text[start + 1:end]:
            continue
        line = text.rfind("\n", 0, at) + 1
        put(path, (text[:line] + text[line:at] + '"%s"' % new + text[at + len(old) + 2:end + 1] + "\n" + text[line:]).encode("utf-8"))


def main():
    found = games()
    if sys.argv[1] == "look":
        return 0 if found else 3
    for path, tree, rest, mine in found:
        config = os.path.dirname(path)
        steam = os.path.dirname(os.path.dirname(os.path.dirname(config)))
        grid = os.path.join(config, "grid")
        os.makedirs(grid, exist_ok=True)
        for game in mine:
            app = str(struct.unpack("<I", field(game, b"appid")[2])[0])
            for name, to in (("background.jpg", "_hero.jpg"), ("logo.png", "_logo.png"), ("cover.jpg", "p.jpg"), ("wide.jpg", ".jpg"),
                    ("icon.png", "_icon.png"), ("logo.json", ".json")):
                for ending in (".png", ".jpg", ".jpeg"):      # (one picture a place: another ending there would win or lose by chance)
                    other = os.path.join(grid, app + os.path.splitext(to)[0] + ending) if to != ".jpg" and to != ".json" \
                            else os.path.join(grid, app + ending)
                    if to != ".json" and os.path.exists(other) and not other.endswith(app + to):
                        os.replace(other, other + KEEP)
                with open(os.path.join(ART, name), "rb") as f:
                    put(os.path.join(grid, app + to), f.read())
            was = field(game, b"appname")[2].decode("utf-8", "replace")
            try:
                layouts(steam, os.path.basename(os.path.dirname(config)), was)
            except (OSError, ValueError) as e:
                print("the button layout stays under the old name:", e)
            field(game, b"appname")[2] = NAME.encode()
            icon = field(game, b"icon")
            if icon:
                icon[2] = os.path.join(grid, app + "_icon.png").encode()
        put(path, write(tree) + rest)
        print("done:", len(mine), "entry" if len(mine) == 1 else "entries")
    return 0 if found else 3


sys.exit(main())
PY
	python3 "$FB_ART/do.py" look
	case $? in
		0) ;;
		3) say error "Frostbreak isn't in Steam on this Deck yet. Add Frostbreak.x86_64 as a Non-Steam Game first, then run this again. Nothing was changed."; return 1 ;;
		*) say error "Steam's list of games couldn't be read. Nothing was changed."; return 1 ;;
	esac
	for f in background.jpg logo.png cover.jpg wide.jpg icon.png logo.json; do
		curl -fsSL --retry 3 -o "$FB_ART/$f" "$FB_FROM/$f" && [ -s "$FB_ART/$f" ] \
			|| { say error "The pictures didn't download. Check the Deck's internet and run this again. Nothing was changed."; return 1; }
	done
	if [ -z "${FB_TEST:-}" ] && pgrep -x steam >/dev/null; then
		echo "Closing Steam..."
		steam -shutdown >/dev/null 2>&1
		for _ in $(seq 60); do pgrep -x steam >/dev/null || break; sleep 1; done
		if pgrep -x steam >/dev/null; then
			say error "Steam didn't close. Close it yourself (Steam menu, Exit), then run this again. Nothing was changed."; return 1
		fi
		sleep 2
	fi
	python3 "$FB_ART/do.py" change
	local ok=$?
	if [ -z "${FB_TEST:-}" ]; then
		(setsid steam >/dev/null 2>&1 &)
	fi
	if [ $ok -ne 0 ]; then
		say error "Something went wrong part of the way. Steam's list as it was: shortcuts.vdf.before-frostbreak, beside it."; return 1
	fi
	say msgbox "Frostbreak has its name and pictures. Go back to Gaming Mode to see them."
}
main
