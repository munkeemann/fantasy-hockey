"""Makes four of Frostbreak's five soundtrack options with the ElevenLabs music API (the first is the owner's theme).

    python tools/make_music.py [--seconds=120] [--track=folk_rock|all] [--force] [--credits] [--list]

Writes assets/audio/music/src/<track>.mp3 (Godot ignores that folder); tools/loop_music.py then cuts it into the
seamless loop the game plays (assets/audio/music/<track>.ogg). About 824 credits for 2 minutes.

The four options are four clearly different directions for the same game (a fast, fun fantasy-medieval arcade hockey
match in a torch-lit castle arena, Realm knights v Greenskins orcs and goblins). Settings "music" 1-5 picks one, in
the order of TRACKS (scripts/audio.gd MUSIC). Each is instrumental, steady and loopable (no intro, no ending), and
leaves the crowd to the sound effects.

Reads the key from ELEVENLABS_API_KEY (environment, or the Windows user environment) and never prints it.
Adapted from Slampipe's tools/make_music.py (itself from spoken-realms/tools/make_music.py).
"""
import json, os, sys, urllib.error, urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "audio", "music", "src")
API = "https://api.elevenlabs.io/v1"

COMMON = (" Instrumental only, no vocals, no singing, no chanting, no spoken words, no crowd noise. Starts immediately "
          "on the full groove with no intro, has no ending and no fade out, so it can loop. Strict steady tempo and even "
          "intensity the whole way through; it sits under the sound effects and the crowd of a fast video game.")

## name -> {"name": what the settings menu calls it, "bpm": its tempo (loop_music.py finds the beat near it), "text"}
## "own": the owner's own file (src/<name>.mp3), never made here; "whole": the game plays it from its first note and
## loops near its end (loop_music.py prints where back to: Audio.MUSIC_LOOP_AT).
TRACKS = {
    "frostbreak_theme": {"name": "Frostbreak Theme", "bpm": 113, "own": True, "whole": True, "text":
        "The game's own theme, the owner's track (#250)."},
    "folk_rock": {"name": "Folk rock", "bpm": 132, "text":
        "Upbeat medieval folk-rock instrumental for a fast, fun fantasy ice hockey video game played in a torch-lit "
        "stone castle arena: two driving fiddles playing a catchy jig-like riff, strummed acoustic guitars and a "
        "mandolin, a big stomping kick drum with hand claps on the backbeat, a rolling electric bass and a tambourine. "
        "Energetic tavern-party feel, bright and bouncy. Major key, 132 BPM, 4/4." + COMMON},
    "war_drums": {"name": "War drums", "bpm": 120, "text":
        "Heroic orchestral fantasy battle instrumental for a fast arcade ice hockey video game in a castle arena: a bold "
        "French horn and trumpet fanfare melody, pounding war drums and timpani on a driving rhythm, a relentless "
        "staccato string ostinato and low brass stabs. Epic, triumphant and adventurous, knights charging into battle. "
        "Minor key with a heroic lift, 120 BPM, 4/4." + COMMON},
    "celtic_punk": {"name": "Celtic punk", "bpm": 160, "text":
        "Celtic punk instrumental for a fast fantasy ice hockey video game: wailing bagpipes and a tin whistle playing a "
        "rowdy reel melody over a fast punchy punk drum beat, overdriven electric guitar power chords, a bouncing bass, "
        "an accordion and a strummed banjo. Rowdy, rebellious pub-brawl energy, orcs and knights scrapping on the ice. "
        "Major key, 160 BPM, 4/4." + COMMON},
    "castle_rock": {"name": "Castle rock", "bpm": 140, "text":
        "Driving hard rock instrumental fused with medieval instruments for a fast fantasy arcade ice hockey video game: "
        "chugging palm-muted electric guitar riffs and a punchy rock drum kit, a galloping bass, a hurdy-gurdy and a "
        "recorder doubling the lead melody, a harpsichord riff and a deep pipe organ underneath. Powerful arena-rock "
        "energy in a torch-lit stone castle. Minor key, 140 BPM, 4/4." + COMMON},
}


def api_key() -> str:
    for n in ("ELEVENLABS_API_KEY", "ELEVENLABS"):
        k = os.environ.get(n)
        if k:
            return k.strip()
        try:
            import winreg
            with winreg.OpenKey(winreg.HKEY_CURRENT_USER, "Environment") as h:
                k, _ = winreg.QueryValueEx(h, n)
                if k:
                    return str(k).strip()
        except (OSError, ImportError):
            pass
    sys.exit("No ELEVENLABS_API_KEY found in the environment or Windows user environment.")


def credits() -> tuple:
    """(used, limit) on the account right now."""
    req = urllib.request.Request(API + "/user/subscription", headers={"xi-api-key": api_key()})
    with urllib.request.urlopen(req, timeout=60) as r:
        d = json.loads(r.read())
    return int(d.get("character_count", 0)), int(d.get("character_limit", 0))


def compose(prompt: str, seconds: int, model: str) -> tuple:
    body = json.dumps({"prompt": prompt, "music_length_ms": seconds * 1000, "model_id": model,
                       "force_instrumental": True}).encode()
    req = urllib.request.Request(API + "/music?output_format=mp3_44100_128", data=body,
                                 method="POST", headers={"xi-api-key": api_key(), "Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=600) as r:
        return r.read(), r.headers.get("character-cost", "?")


def main() -> None:
    seconds = 120
    which = "all"
    force = False
    for a in sys.argv[1:]:
        if a.startswith("--seconds="):
            seconds = int(a.split("=", 1)[1])
        elif a.startswith("--track="):
            which = a.split("=", 1)[1]
        elif a == "--force":
            force = True
        elif a == "--credits":
            used, limit = credits()
            print("CREDITS used %d of %d (%d left)" % (used, limit, limit - used))
            return
        elif a == "--list":
            for i, (n, t) in enumerate(TRACKS.items()):
                print("%d %-12s %-12s %3d BPM  %s" % (i + 1, n, t["name"], t["bpm"], t["text"][:80]))
            return
        else:
            sys.exit("unknown argument %r (see the top of tools/make_music.py)" % a)
    names = list(TRACKS) if which == "all" else which.split(",")
    os.makedirs(OUT, exist_ok=True)
    if not os.path.exists(os.path.join(OUT, ".gdignore")):
        open(os.path.join(OUT, ".gdignore"), "w").close()   # Godot must not import the raw mp3s
    for track in names:
        if track not in TRACKS:
            sys.exit("unknown track %r; one of %s" % (track, ", ".join(TRACKS)))
        if TRACKS[track].get("own"):
            print("MUSIC %s is the owner's own track, left alone" % track)
            continue
        out = os.path.join(OUT, "%s.mp3" % track)
        if os.path.exists(out) and not force:
            print("MUSIC %s exists, skipped (use --force to pay for a new one)" % track)
            continue
        before = credits()
        print("CREDITS before: used %d of %d (%d left)" % (before[0], before[1], before[1] - before[0]))
        for model in ("music_v2_5", "music_v1"):
            try:
                data, cost = compose(TRACKS[track]["text"], seconds, model)
                break
            except urllib.error.HTTPError as e:
                print("MUSIC %s: %s failed (%d): %s" % (track, model, e.code, e.read()[:300].decode("utf-8", "replace")))
                if e.code in (401, 402, 403):
                    sys.exit("MUSIC refused: not spending further")
        else:
            print("MUSIC %s: no model worked" % track)
            continue
        with open(out, "wb") as f:
            f.write(data)
        after = credits()
        print("MUSIC %s  %s  %.1f MB  cost header %s, account %d credits (%d left)" % (
            track, model, len(data) / 1e6, cost, after[0] - before[0], after[1] - after[0]))


if __name__ == "__main__":
    main()
