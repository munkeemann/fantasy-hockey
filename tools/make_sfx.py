"""Makes Frostbreak's sound effects with the ElevenLabs sound-effects API: four takes of every sound, one per sound
set, so the game (Settings "sound_set" 1-4) and the audition page can compare them side by side.

    python tools/make_sfx.py --all                       four takes of every sound that has fewer (paid)
    python tools/make_sfx.py --only=shot,post             four takes of those (paid; only the missing ones)
    python tools/make_sfx.py --retake=shot:2,post:4       a new take for shot's set 2 and post's set 4 (paid)
    python tools/make_sfx.py --more=shot:2,check:3        more takes, then every set re-ranked: best 4 by score (paid)
    python tools/make_sfx.py --set=shot:3,1,2,4           reorder: set 1 plays take 3, set 2 take 1 ... (free)
    python tools/make_sfx.py --prep                       re-trim, re-level and re-score every take (free)
    python tools/make_sfx.py --board                      rewrite docs/sound_board.html
    python tools/make_sfx.py --list | --credits

Takes: each one is kept raw (mono, 16-bit) as assets/audio/sfx/src/<name>.<k>.wav, with its prompt and cost in
src/takes.json (src/ has a .gdignore: Godot never imports it). k counts up as takes are made; a retake gets a new k
and the old raw take stays in src/ (not in play); --more adds takes and puts the best four of all of them in play.

Sets: assets/audio/sfx/sets.json, name -> the take numbers playing as sets 1, 2, 3 and 4. A sound's first four takes
go in best score first, so set 1 (the default) is the best take of every sound by the numbers. The game plays
assets/audio/sfx/<name>_<set>.wav: the take prepped the way the game wants it (the silence before it trimmed, cut to
"max" with a short fade, levelled to "lk", the RMS dBFS of its loud part, with the peak under -1 dBFS; a loop
cross-faded round). scripts/audio.gd plays set N's file (another set's when N's is missing).
The sounds heard most also have two more takes a set in assets/audio/sfx/more/, made from the set's file for free
(tools/synth_takes.py, run by itself here whenever a set is written): the game plays the three in turn.

Scores (lower is better), from the prepped take: attack (ms to within 6 dB of its loudest 2 ms), ring (s from the
loudest moment until it stays 30 dB down), hits (separate onsets), brightness (RMS frequency, in Hz), low end (share
of energy under 150 Hz), cut (how loud it still was where "max" cut it), clipping in the raw take, and whether the
peak limit kept it from reaching its loudness. Each sound's targets are its "kind" plus its own "atk" / "ring" /
"hits" / "br" / "low". In src/scores.json, shown on the audition page.

The audition page (docs/sound_board.html, rewritten by every run): the soundtrack options, then every sound
with its four sets side by side, and per set a button that plays that whole set in a row. Relative paths only, so
it works straight from the repo.

Reads the key from ELEVENLABS_API_KEY (environment, or the Windows user environment) and never prints it. Prints
the account's credits before and after a paid run, and stops if a call is refused.
Adapted from Slampipe's tools/make_sfx.py.
"""
import array, html, json, math, os, sys, time, urllib.error, urllib.request, wave
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DIR = os.path.join(ROOT, "assets", "audio", "sfx")
SRC = os.path.join(DIR, "src")
SETS = os.path.join(DIR, "sets.json")
META = os.path.join(SRC, "takes.json")
SCORES = os.path.join(SRC, "scores.json")
MUSIC = os.path.join(ROOT, "assets", "audio", "music")
BOARD = os.path.join(ROOT, "docs", "sound_board.html")
API = "https://api.elevenlabs.io/v1"
FORMATS = (("pcm_44100", 44100), ("pcm_22050", 22050))   # the first the account allows
N_SETS = 4     # sets 1-4: <name>_1.wav ... <name>_4.wav (scripts/audio.gd SETS)

FX = " Close-miked, crisp sharp transient, completely dry: no reverb, no echo, no room. Video game sound effect, no music, no voices."
AIR = " Close-miked, tight and quick, completely dry: no reverb, no echo. Video game sound effect, no music, no voices."
BIG = " Fantasy video game sound effect, no music, no speech, no words."
CROWD = " No music, no announcer, no clear words."
UI = " Clean fantasy video game menu sound, crisp, completely dry, no reverb, no music, no voices."

# kind: the default targets for scoring. atk: attack in ms at most; hits: separate onsets at most; ring: seconds from
# the loudest moment until it stays 30 dB down, at most.
KINDS = {
    "hit": {"atk": 6, "hits": 1},
    "boom": {"atk": 12, "hits": 2},
    "whoosh": {"atk": 160, "hits": 2},
    "long": {"atk": 40},
    "ui": {"atk": 6, "hits": 2},
    "loop": {},
}

# name: {"when": when it plays (the audition page), "s": seconds asked for, "max": longest the finished sound may be,
# "lk": loudness (RMS dBFS of its loud part), "inf": prompt influence (0..1: how literally), "kind" and the scoring
# targets (see KINDS; "br" brightness Hz range, "low" low-end share range), "decay": shaped to die away with this time
# constant (s) after its peak, "loop": a seamless loop ("xf": its cross-fade, s), "core": made first when credits
# are short, "text": the prompt}
SOUNDS = {
    # ------------------------------------------------------------ skating
    "stride": {"when": "a skate pushing off, every stride (quiet, from near the listener)", "s": 0.5, "max": 0.38, "lk": -20,
               "inf": 0.7, "kind": "whoosh", "atk": 70, "ring": 0.3, "br": (1800, 11000), "low": (0.0, 0.08), "core": True,
               "text": "One ice skate stride: a steel skate blade digging into hard ice and carving a short crisp scrape, "
                       "gritty ice texture, a quick swoosh, no footstep thud." + AIR},
    "stop": {"when": "a hockey stop (snow spray)", "s": 1.0, "max": 0.85, "lk": -16, "inf": 0.7, "kind": "long", "atk": 60,
             "br": (2000, 12000), "low": (0.0, 0.08), "core": True,
             "text": "An ice hockey player's hard hockey stop: both steel skate blades turned sideways and scraping across "
                     "the ice in a loud crunchy hiss, spraying snow, quickly fading." + AIR},
    "deke": {"when": "a deke or spin-o-rama, a dash, a check lunge (pitched down)", "s": 0.6, "max": 0.5, "lk": -18, "inf": 0.65,
             "kind": "whoosh", "atk": 90, "ring": 0.35, "br": (700, 8000), "low": (0.0, 0.15),
             "text": "A fast spin move on ice skates: a quick swirling double whoosh of a body and a cloak spinning past "
                     "with a short skate blade scrape, no impact." + AIR},
    # ------------------------------------------------------------ the puck
    "shot": {"when": "a shot leaving the stick (louder the harder)", "s": 0.5, "max": 0.45, "lk": -12, "inf": 0.7, "kind": "hit",
             "hits": 2, "ring": 0.3, "br": (700, 7000), "core": True,
             "text": "A hard ice hockey slapshot: a wooden hockey stick slapping a rubber puck with one loud sharp crack, "
                     "a whip of the stick blade on the ice." + FX},
    "pass": {"when": "a pass leaving the stick", "s": 0.5, "max": 0.3, "lk": -17, "inf": 0.7, "kind": "hit", "ring": 0.2,
             "br": (500, 6000), "core": True,
             "text": "A crisp ice hockey pass: a wooden stick blade tapping a rubber puck once, one short clean wooden tock." + FX},
    "receive": {"when": "taking the puck on the stick", "s": 0.5, "max": 0.22, "decay": 0.05, "lk": -21, "inf": 0.7,
                "kind": "hit", "ring": 0.15, "br": (300, 4500),
                "text": "A rubber hockey puck landing on a wooden hockey stick blade: one small soft dull wooden thock, "
                        "cushioned, very short." + FX},
    "boards": {"when": "the puck off the wooden boards (louder the harder)", "s": 0.5, "max": 0.5, "lk": -14, "inf": 0.7,
               "kind": "hit", "hits": 2, "ring": 0.4, "br": (150, 3000), "low": (0.05, 0.8), "core": True,
               "text": "A rubber hockey puck slamming into thick wooden rink boards: one loud hollow wooden thud-bang with "
                       "a short rattle of the boards." + FX},
    "glass": {"when": "the puck off the glass above the boards", "s": 0.5, "max": 0.45, "lk": -15, "inf": 0.7, "kind": "hit",
              "hits": 2, "ring": 0.35, "br": (600, 6500),
              "text": "A hard rubber hockey puck smacking a thick glass pane above the rink boards: one sharp bright smack "
                      "with a brief glassy rattle of the pane in its frame." + FX},
    # #484: the magic walls over the glass. Free: tools/synth_ward.py writes its takes (a paid take from this prompt can replace one).
    "ward_chime": {"when": "the puck off the magic wall above the glass (higher and louder the harder)", "s": 0.75, "max": 0.7,
                   "lk": -16, "inf": 0.7, "kind": "hit", "hits": 3, "ring": 0.6, "br": (600, 6000),
                   "text": "A puck striking a wall of pure magic: a soft knock that opens into a rising shimmer of glassy bell "
                           "tones, quickly fading." + FX},
    # #487: the castle's war drums. Free: tools/synth_drum.py writes its takes.
    "war_drum": {"when": "the castle's war drums, in a close last minute, on a rush and at a goal (quiet, under the crowd)", "s": 0.9,
                 "max": 0.85, "lk": -16, "inf": 0.7, "kind": "hit", "hits": 1, "ring": 0.8, "br": (60, 1500),
                 "text": "One stroke of a soft mallet on a huge medieval war drum: a deep round boom, no click, a short stone echo." + FX},
    "post": {"when": "the puck ringing off a post or the crossbar", "s": 1.0, "max": 0.9, "lk": -13, "inf": 0.7, "kind": "hit",
             "ring": 0.8, "br": (1200, 9000), "low": (0.0, 0.12), "core": True,
             "text": "A hockey puck hitting an iron goal post: one loud bright metallic ping-clang that rings briefly." + FX},
    "net": {"when": "the puck into the back of the net", "s": 0.7, "max": 0.6, "lk": -15, "inf": 0.65, "kind": "long",
            "atk": 40, "br": (300, 6000), "core": True,
            "text": "A hockey puck flying into the back of a goal net: a quick rope-mesh net swish and a soft muffled "
                    "thump into the netting." + AIR},
    "save": {"when": "a goalie save (and a shot blocked by a skater, pitched up)", "s": 0.5, "max": 0.4, "lk": -13, "inf": 0.7,
             "kind": "hit", "ring": 0.3, "br": (150, 2800), "low": (0.08, 0.9), "core": True,
             "text": "A hockey goalie stopping a hard shot with a thick leather leg pad: one heavy deep padded leather "
                     "thud-whump." + FX},
    "faceoff": {"when": "the dropped puck hitting the ice at a faceoff (the draw's signal, #167)", "s": 0.6, "max": 0.5, "lk": -16, "inf": 0.7, "kind": "hit",
                "hits": 3, "ring": 0.4, "br": (500, 6500),
                "text": "A rubber hockey puck dropped onto ice: one hard flat clack on the ice, then two wooden hockey "
                        "sticks clacking together once." + FX},
    # #107: icing and offside (and a goalie freezing the puck). Free: tools/synth_whistle.py writes its takes (a paid
    # take from this prompt can replace one: --retake=whistle:N).
    "whistle": {"when": "the referee's whistle: icing, offside, a goalie freezing the puck", "s": 0.8, "max": 0.75,
                "lk": -17, "inf": 0.7, "kind": "long", "atk": 30, "br": (2000, 6000),
                "text": "A referee's pea whistle blown once in an ice rink: one short shrill trilling blast." + FX},
    # #115: the Ranger's arrow. Free: tools/synth_bow.py writes their takes (a paid take from these prompts can replace one).
    "bowstring": {"when": "the Ranger looses an arrow off the bow-stick", "s": 0.6, "max": 0.5, "lk": -15, "inf": 0.7,
                  "kind": "hit", "ring": 0.35, "br": (150, 4000),
                  "text": "A longbow string released: one deep twanging thrum of the bow string and the swish of an arrow "
                          "leaving." + FX},
    "arrow_thunk": {"when": "an arrow striking: a skater, the boards, a goalie's pads", "s": 0.5, "max": 0.4, "lk": -14,
                    "inf": 0.7, "kind": "hit", "ring": 0.3, "br": (300, 5000),
                    "text": "An arrow striking a wooden board: one sharp woody thock and a short buzz of the quivering "
                            "shaft." + FX},
    # #126: the Sorcerer. Free: tools/synth_ice.py writes their takes (a paid take from these prompts can replace one).
    "ice_rise": {"when": "the Sorcerer's ice wall bursts up out of the ice", "s": 0.7, "max": 0.65, "lk": -14, "inf": 0.7,
                 "kind": "hit", "ring": 0.5, "br": (300, 6000),
                 "text": "A wall of jagged ice bursting up out of a frozen lake: a deep cracking grind and splintering ice "
                         "crystals." + FX},
    "ice_shatter": {"when": "the ice wall shatters at the end of its two seconds", "s": 0.7, "max": 0.65, "lk": -16,
                    "inf": 0.7, "kind": "hit", "ring": 0.5, "br": (800, 8000),
                    "text": "A thin wall of ice shattering: a bright glassy crash and tinkling shards falling on ice." + FX},
    "magic_pull": {"when": "the Sorcerer's magic draws a loose puck to her stick", "s": 0.7, "max": 0.65, "lk": -18,
                   "inf": 0.7, "kind": "long", "atk": 40, "br": (800, 7000),
                   "text": "A soft magical shimmer: a rising glassy chime glissando with sparkles." + FX},
    # #123: the Paladin's smite. Free: tools/synth_smite.py writes its takes (a paid take from this prompt can replace one).
    "smite": {"when": "the Paladin's stick slams the ice: the smite's holy blast", "s": 1.3, "max": 1.2, "lk": -12,
              "inf": 0.7, "kind": "boom", "ring": 1.0, "br": (150, 5000),
              "text": "A war hammer slammed down on thick ice: one deep booming crack of breaking ice and a bright "
                      "ringing bell-like shimmer fading out." + FX},
    # #141: the Druid's roots. Free: tools/synth_roots.py writes its takes (a paid take from this prompt can replace one).
    "roots": {"when": "the Druid's roots burst up through the ice and trip a skater", "s": 1.0, "max": 1.0, "lk": -12,
              "inf": 0.7, "kind": "boom", "ring": 0.6, "br": (100, 5000),
              "text": "Thick tree roots bursting up through cracking ice: a sharp crackle of breaking ice, a low creaking "
                      "groan of heaving wood and a dry rustle of leaves." + FX},
    # #456: a skater crossing the Dragon-Knight's scorched ice. Free: tools/synth_sizzle.py writes its takes.
    "sizzle": {"when": "a skater crosses the Dragon-Knight's burning trail: his skates catch fire", "s": 0.9, "max": 0.85,
               "lk": -15, "inf": 0.7, "kind": "long", "atk": 60, "ring": 0.8, "br": (1500, 9000),
               "text": "Hot iron plunged into snow: a sudden soft whoof of flame, then a sharp crackling sizzle and hiss "
                       "of steam dying away." + FX},
    # #476: the Bulwark's blizzard. Free: tools/synth_blizzard.py writes its takes.
    "blizzard": {"when": "the Bulwark calls his blizzard: it blows for three seconds", "s": 3.2, "max": 3.1, "lk": -15,
                 "inf": 0.7, "kind": "long", "atk": 120, "ring": 1.0, "br": (150, 5000),
                 "text": "A sudden blizzard: a howling gust of icy wind rising fast, whistling and swirling with driven "
                         "snow, then dying away." + FX},
    # ------------------------------------------------------------ bodies
    "check": {"when": "a body check landing (louder the harder)", "s": 0.7, "max": 0.6, "lk": -11, "inf": 0.65, "kind": "boom",
              "br": (200, 4000), "low": (0.05, 1.0), "core": True,
              "text": "A brutal shoulder body check on ice between two armoured warriors: one heavy deep thudding body "
                      "slam with a short crunch of leather and steel armour, a punchy low impact." + FX},
    "knockdown": {"when": "a skater knocked flat (with the check)", "s": 1.2, "max": 1.1, "lk": -14, "inf": 0.65,
                  "kind": "boom", "hits": 5, "br": (200, 5000),
                  "text": "A heavy armoured warrior falling hard onto ice: a thud of a body hitting the ice, a clatter of "
                          "armour and a wooden stick, then a short scraping slide across the ice." + FX},
    "steal": {"when": "a poke check or a hit taking the puck", "s": 0.5, "max": 0.35, "lk": -15, "inf": 0.7, "kind": "hit",
              "hits": 2, "ring": 0.25, "br": (600, 6500),
              "text": "A quick hockey poke check: a wooden stick jabbing in and clacking against another stick, a sharp "
                      "double wooden clack." + FX},
    # ------------------------------------------------------------ the match and the crowd
    "goal_horn": {"when": "a goal: the war horn", "s": 3.0, "max": 2.9, "lk": -11, "inf": 0.6, "kind": "long", "atk": 350,
                  "br": (100, 3000), "core": True,
                  "text": "A huge medieval war horn sounding once for a goal: one long deep powerful brass battle-horn "
                          "blast, bold and triumphant, an ancient fantasy horn, not a modern buzzer or siren." + BIG},
    "cheer": {"when": "a goal: the crowd erupting (with the horn)", "s": 4.0, "max": 3.8, "lk": -14, "inf": 0.55,
              "kind": "long", "atk": 500, "br": (400, 6000), "core": True,
              "text": "A big crowd in a stone castle arena erupting in a roaring cheer after a goal: cheering, whistling, "
                      "stomping and clapping, a rowdy medieval tournament crowd." + CROWD},
    "crowd": {"when": "the crowd under the whole match (loops; swells after a goal)", "s": 15.0, "max": 15.0, "lk": -18,
              "inf": 0.5, "kind": "loop", "loop": True, "xf": 0.6, "br": (250, 5000), "core": True,
              "text": "A large crowd murmuring in a stone castle arena during a match: a steady constant hubbub of many "
                      "people talking and reacting, occasional distant shouts and claps, even volume throughout." + CROWD},
    "end_horn": {"when": "the match ending", "s": 4.0, "max": 3.9, "lk": -11, "inf": 0.6, "kind": "long", "atk": 350,
                 "hits": 2, "br": (100, 3000),
                 "text": "Two long blasts of a deep medieval war horn signalling the end of a battle, a fantasy final horn, "
                         "not a modern buzzer or siren." + BIG},
    "ooh": {"when": "a puck off the post, a hard save: the crowd gasps", "s": 1.6, "max": 1.5, "lk": -16, "inf": 0.55,
            "kind": "long", "atk": 300, "br": (200, 3500),
            "text": "A big crowd in a stone castle arena gasping together at a near miss: one loud collective 'ooh' of "
                    "surprise that falls away." + CROWD},
    # ------------------------------------------------------------ menus
    "ui_move": {"when": "menu focus moving, a setting stepped, the faceoff count", "s": 0.5, "max": 0.1, "decay": 0.025,
                "lk": -22, "inf": 0.7, "kind": "ui", "ring": 0.07, "br": (800, 9000),
                "text": "A tiny crisp wooden click, like a small wooden game piece tapped on an oak table, very short." + UI},
    "ui_select": {"when": "a menu button pressed", "s": 0.5, "max": 0.35, "lk": -18, "inf": 0.7, "kind": "ui", "ring": 0.3,
                  "br": (600, 7000),
                  "text": "A crisp confirm sound: a light wooden knock and one short bright ring of a small brass bell." + UI},
    "ui_back": {"when": "Back in the menus", "s": 0.5, "max": 0.3, "lk": -19, "inf": 0.7, "kind": "ui", "ring": 0.25,
                "br": (250, 5000),
                "text": "A soft short low wooden knock, like closing the lid of a small wooden box." + UI},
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


class Refused(Exception):
    pass


def generate(name: str, fmt: str) -> tuple:
    """One take: (pcm bytes, credits it cost)."""
    s = SOUNDS[name]
    body = {"text": s["text"], "duration_seconds": max(0.5, float(s["s"])), "prompt_influence": float(s.get("inf", 0.5)),
            "model_id": "eleven_text_to_sound_v2"}
    if s.get("loop"):
        body["loop"] = True
    last = ""
    for attempt in range(4):
        req = urllib.request.Request(API + "/sound-generation?output_format=" + fmt, data=json.dumps(body).encode(),
                                     method="POST", headers={"xi-api-key": api_key(), "Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(req, timeout=300) as r:
                return r.read(), r.headers.get("character-cost", "?")
        except urllib.error.HTTPError as e:
            last = "%d %s" % (e.code, e.read()[:240].decode("utf-8", "replace"))
            if e.code in (429, 500, 502, 503, 504):
                time.sleep(4 * (attempt + 1))
                continue
            raise Refused(last)
        except (urllib.error.URLError, TimeoutError) as e:
            last = str(e)
            time.sleep(4 * (attempt + 1))
    raise RuntimeError(last)


# ---------------------------------------------------------------- files

def load_json(path: str, default):
    try:
        with open(path) as fh:
            return json.load(fh)
    except (OSError, ValueError):
        return default


def save_json(path: str, d) -> None:
    with open(path, "w") as fh:
        json.dump(d, fh, indent=1, sort_keys=True)
        fh.write("\n")


def read_wav(path: str) -> tuple:
    with wave.open(path, "rb") as w:
        rate, ch, n = w.getframerate(), w.getnchannels(), w.getnframes()
        raw = w.readframes(n)
    a = array.array("h")
    a.frombytes(raw[: len(raw) // 2 * 2])
    if sys.byteorder != "little":
        a.byteswap()
    return [v / 32768.0 for v in a[::ch]], rate


def write_wav(path: str, x: list, rate: int) -> None:
    a = array.array("h", (max(-32767, min(32767, int(round(v * 32767)))) for v in x))
    if sys.byteorder != "little":
        a.byteswap()
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(a.tobytes())


def pcm_to_mono(raw: bytes, rate: int, seconds: float) -> list:
    """The API's PCM can come back interleaved stereo; tell by its length against the length asked for."""
    a = array.array("h")
    a.frombytes(raw[: len(raw) // 2 * 2])
    if sys.byteorder != "little":
        a.byteswap()
    stereo = abs(len(a) / rate - 2 * seconds) < abs(len(a) / rate - seconds)
    if stereo:
        a = a[: len(a) // 2 * 2]
        return [(a[i] + a[i + 1]) * 0.5 / 32768.0 for i in range(0, len(a), 2)]
    return [v / 32768.0 for v in a]


def take_numbers(name: str) -> list:
    meta = load_json(META, {})
    return sorted(int(k) for k in meta.get(name, {}) if os.path.exists(os.path.join(SRC, "%s.%s.wav" % (name, k))))


def set_file(name: str, i: int) -> str:
    """The file the game plays as set i (1-4)."""
    return os.path.join(DIR, "%s_%d.wav" % (name, i))


# ---------------------------------------------------------------- prep and numbers

def loud_rms(x: list, rate: int) -> float:
    """RMS dBFS of the loud part: the 20 ms windows within 20 dB of the loudest one."""
    w = max(1, int(rate * 0.02))
    wins = [math.sqrt(sum(v * v for v in x[i:i + w]) / len(x[i:i + w])) for i in range(0, len(x), w) if x[i:i + w]]
    top = max(wins) if wins else 0.0
    keep = [r for r in wins if r > top * 0.1]
    if not keep:
        return -120.0
    return 20 * math.log10(max(1e-9, math.sqrt(sum(r * r for r in keep) / len(keep))))


def envelope(x: list, rate: int, ms: float) -> list:
    w = max(1, int(rate * ms / 1000))
    return [math.sqrt(sum(v * v for v in x[i:i + w]) / len(x[i:i + w])) for i in range(0, len(x), w) if x[i:i + w]]


def db(v: float) -> float:
    return 20 * math.log10(max(v, 1e-9))


def prep_signal(name: str, x: list, rate: int) -> tuple:
    """(the finished sound, facts about the cut): trimmed, cut to max with a fade, levelled."""
    s = SOUNDS[name]
    info = {"clip": sum(1 for v in x if abs(v) >= 0.998)}
    peak = max((abs(v) for v in x), default=0.0)
    if peak < 1e-4:
        return None, {"error": "silent take"}
    if s.get("loop"):
        # the take (asked for as a loop), its ends cross-faded so it plays round and round
        n = min(len(x), int(rate * float(s["max"])))
        x = x[:n]
        f = min(n // 4, int(rate * float(s.get("xf", 0.12))))
        body = x[: n - f]
        for i in range(f):
            g = i / f
            body[i] = body[i] * math.sin(g * math.pi / 2) + x[n - f + i] * math.cos(g * math.pi / 2)
        x = body
        info["lead_ms"] = 0.0
        info["cut_db"] = -60.0
    else:
        th = peak * 10 ** (-36 / 20)
        start = next((i for i, v in enumerate(x) if abs(v) > th), 0)
        info["lead_ms"] = start / rate * 1000
        x = x[max(0, start - int(rate * 0.002)):]
        end = len(x)
        while end > 0 and abs(x[end - 1]) < th:
            end -= 1
        x = x[: min(end + int(rate * 0.03), int(rate * float(s["max"])))]
        if s.get("decay"):
            # shaped into a click: dies away exponentially (time constant "decay" s) from its loudest moment
            ipk = max(range(len(x)), key=lambda i: abs(x[i]))
            for i in range(ipk, len(x)):
                x[i] *= math.exp(-(i - ipk) / (rate * float(s["decay"])))
        # a short fade, or for a long sound (a crowd still cheering when "max" cuts it) a fifth of it, up to 0.6 s
        fade = min(len(x), int(rate * (0.04 if len(x) < rate else min(0.6, 0.2 * len(x) / rate))))
        w = int(rate * 0.02)
        pre = x[max(0, len(x) - fade - w): max(1, len(x) - fade)]
        top = max(envelope(x, rate, 20), default=1e-9)
        info["cut_db"] = db(math.sqrt(sum(v * v for v in pre) / max(1, len(pre)))) - db(top)
        for i in range(fade):
            x[len(x) - fade + i] *= 1.0 - (i + 1) / fade
        att = min(len(x), int(rate * 0.0015))
        for i in range(att):
            x[i] *= i / att
    lk = loud_rms(x, rate)
    peak = max(abs(v) for v in x)
    gain = min(10 ** ((float(s["lk"]) - lk) / 20), 10 ** (-1 / 20) / peak)
    info["gain_db"] = db(gain)
    return [v * gain for v in x], info


def measure(name: str, x: list, rate: int, info: dict) -> dict:
    """The numbers the score is made of (see the module doc)."""
    n = len(x)
    e2 = envelope(x, rate, 2)
    top2 = max(e2)
    atk = next(i for i, v in enumerate(e2) if v >= top2 * 0.5) * 2.0
    e10 = [db(v) for v in envelope(x, rate, 10)]
    top = max(e10)
    ipk = e10.index(top)
    last = max((i for i, v in enumerate(e10) if v > top - 30), default=ipk)
    ring = (last - ipk) * 0.01
    hits, armed, run = 0, True, -999.0
    for v in e10:
        if armed and v >= top - 10:
            hits, armed, run = hits + 1, False, v
        elif not armed:
            run = max(run, v)
            if v <= run - 9:
                armed = True
    sx = sum(v * v for v in x) or 1e-12
    sd = sum((x[i] - x[i - 1]) ** 2 for i in range(1, n))
    bright = rate / (2 * math.pi) * math.sqrt(sd / sx)
    a = 1 - math.exp(-2 * math.pi * 150 / rate)
    y1 = y2 = 0.0
    sl = 0.0
    for v in x:
        y1 += a * (v - y1)
        y2 += a * (y1 - y2)
        sl += y2 * y2
    low = sl / sx
    steady = 0.0
    if SOUNDS[name].get("loop"):
        e = [db(v) for v in envelope(x, rate, 250)]
        mu = sum(e) / len(e)
        steady = math.sqrt(sum((v - mu) ** 2 for v in e) / len(e))
    return {"len": round(n / rate, 3), "atk_ms": round(atk, 1), "ring_s": round(ring, 2), "hits": hits, "bright": round(bright),
            "low": round(low, 3), "loud": round(loud_rms(x, rate), 1), "peak": round(db(max(abs(v) for v in x)), 1),
            "cut_db": round(info.get("cut_db", -60.0), 1), "lead_ms": round(info.get("lead_ms", 0.0)), "clip": info.get("clip", 0),
            "gain_db": round(info.get("gain_db", 0.0), 1), "steady_db": round(steady, 1)}


def score(name: str, m: dict) -> tuple:
    """(penalty, why): lower is better."""
    s = SOUNDS[name]
    t = dict(KINDS[s["kind"]])
    for k in ("atk", "hits", "ring", "br", "low"):
        if k in s:
            t[k] = s[k]
    pen, why = 0.0, []

    def add(p: float, w: str) -> None:
        nonlocal pen
        if p > 0.05:
            pen += p
            why.append("%s %.1f" % (w, p))
    if "atk" in t:
        add(min(6.0, 2.0 * max(0.0, m["atk_ms"] - t["atk"]) / t["atk"]), "slow attack")
    if "ring" in t:
        add(min(6.0, 2.0 * max(0.0, m["ring_s"] - t["ring"]) / t["ring"]), "long ring")
    if "hits" in t:
        add(min(6.0, 2.0 * max(0, m["hits"] - t["hits"])), "extra hits")
    if "br" in t:
        lo, hi = t["br"]
        b = max(1.0, m["bright"])
        add(3.0 * (max(0.0, math.log2(lo / b)) + max(0.0, math.log2(b / hi))), "dull" if b < lo else "harsh")
    if "low" in t:
        lo, hi = t["low"]
        add(8.0 * (max(0.0, lo - m["low"]) + max(0.0, m["low"] - hi)), "low end")
    if not s.get("loop"):
        add(max(0.0, (m["cut_db"] + 14.0) / 4.0), "cut off")
    if m["clip"] > 3:
        add(min(3.0, 0.5 + m["clip"] / 200.0), "clipped")
    add(max(0.0, (float(s["lk"]) - m["loud"] - 1.5) * 0.5), "spiky (can't reach its loudness)")
    if m["gain_db"] > 30:
        add(1.0, "near-silent take")
    if s.get("loop"):
        add(m["steady_db"] / 2.0, "unsteady")
    return round(pen, 2), why


def prep_take(name: str, k: int, scores: dict) -> list:
    """Preps raw take k, scores it, and returns the finished samples (None for a silent take)."""
    x, rate = read_wav(os.path.join(SRC, "%s.%d.wav" % (name, k)))
    y, info = prep_signal(name, x, rate)
    if y is None:
        scores.setdefault(name, {})[str(k)] = {"error": info["error"], "score": 99.0, "why": ["silent"]}
        return None
    m = measure(name, y, rate, info)
    m["score"], m["why"] = score(name, m)
    m["rate"] = rate
    scores.setdefault(name, {})[str(k)] = m
    return y


def write_sets(names: list, sets: dict) -> None:
    """Preps every take in play and writes <name>_<set>.wav for sets 1-4 (removing a set's file that has no take)."""
    scores = load_json(SCORES, {})
    for n in names:
        ks = sets.get(n, [])
        for i in range(1, N_SETS + 1):
            out = set_file(n, i)
            k = ks[i - 1] if i - 1 < len(ks) else None
            y = prep_take(n, k, scores) if k is not None else None
            if y is None:
                for f in (out, out + ".import"):
                    if os.path.exists(f):
                        os.remove(f)
                continue
            write_wav(out, y, int(scores[n][str(k)]["rate"]))
    save_json(SCORES, scores)
    from synth_takes import make   # #484: the sounds heard most have two more takes a set, made from these
    make(names)


def order_new(name: str, sets: dict, scores: dict) -> list:
    """Sets for a sound that has none yet: its takes, best score first (set 1 = the best by the numbers)."""
    ks = take_numbers(name)
    for k in ks:
        if str(k) not in scores.get(name, {}):
            prep_take(name, k, scores)
    ks.sort(key=lambda k: (float(scores.get(name, {}).get(str(k), {}).get("score", 99.0)), k))
    return ks[:N_SETS]


# ---------------------------------------------------------------- the audition page

def _music_rows() -> str:
    try:
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
        from make_music import TRACKS
    except ImportError:
        TRACKS = {}
    cells = []
    for i, (n, t) in enumerate(TRACKS.items()):
        f = os.path.join(MUSIC, n + ".ogg")
        have = os.path.exists(f)
        size = "%.1f MB" % (os.path.getsize(f) / 1e6) if have else "not made yet"
        cells.append('<div class="track"><b>Music %d: %s</b><small>%s, %d BPM, %s</small>%s<p>%s</p></div>' % (
            i + 1, html.escape(t["name"]), html.escape(n), t["bpm"], size,
            ('<audio controls loop preload="none" src="../assets/audio/music/%s.ogg"></audio>' % n) if have else "",
            html.escape(t["text"].split(" Instrumental only")[0])))
    return "\n".join(cells)


def board() -> None:
    """docs/sound_board.html: the soundtrack options, then every sound's four sets side by side."""
    meta = load_json(META, {})
    scores = load_json(SCORES, {})
    sets = load_json(SETS, {})
    rows = []
    for name, s in SOUNDS.items():
        ks = sets.get(name, [])
        cells = []
        for i in range(1, N_SETS + 1):
            k = ks[i - 1] if i - 1 < len(ks) else None
            m = scores.get(name, {}).get(str(k), {}) if k is not None else {}
            if k is None or not os.path.exists(set_file(name, i)):
                cells.append('<td class="none">no take</td>')
                continue
            tip = "%s&#10;take %d, score %s (lower is better)%s&#10;%.2f s, attack %s ms, ring %s s, %s hit(s), brightness %s Hz, low end %d%%" % (
                html.escape(meta.get(name, {}).get(str(k), {}).get("text", "")), k, m.get("score"),
                ("&#10;" + html.escape(", ".join(m.get("why", [])))) if m.get("why") else "", m.get("len", 0),
                m.get("atk_ms"), m.get("ring_s"), m.get("hits"), m.get("bright"), round(100 * m.get("low", 0)))
            cells.append('<td><button class="take s%d" data-set="%d" data-src="../assets/audio/sfx/%s_%d.wav" title="%s"%s>'
                         '<b>set %d</b><i>take %d &middot; score %s &middot; %.2f s</i></button></td>' % (
                             i, i, name, i, tip, ' data-loop="1"' if s.get("loop") else "", i, k, m.get("score"),
                             m.get("len", 0)))
        rows.append('<tr id="%s"><td class="name"><b>%s</b><small>%s</small></td>%s</tr>' % (
            name, name, html.escape(s["when"]), "".join(cells)))
    page = """<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><title>Frostbreak sound board</title>
<style>
body { font: 14px/1.4 system-ui, sans-serif; margin: 24px; color: #e8ecf4; background: #0e1420; }
h1 { font-size: 22px; margin: 0 0 4px; color: #f2c45a; }
h2 { font-size: 17px; margin: 26px 0 6px; color: #f2c45a; }
p { margin: 4px 0 12px; color: #aab4c8; max-width: 1000px; }
code { color: #f2c45a; }
.tracks { display: grid; grid-template-columns: repeat(2, minmax(360px, 1fr)); gap: 12px; max-width: 1200px; }
.track { background: #162033; border: 1px solid #2a3a58; border-radius: 8px; padding: 10px 12px; }
.track b { display: block; font-size: 15px; }
.track small { display: block; color: #8a96ad; margin-bottom: 6px; }
.track audio { width: 100%%; }
.track p { font-size: 12px; margin: 6px 0 0; }
table { border-collapse: collapse; }
th { text-align: left; padding: 6px 8px; color: #f2c45a; font-weight: 600; }
td { padding: 6px 8px; border-top: 1px solid #23314b; vertical-align: top; }
td.name { width: 280px; }
td.name b { font-size: 15px; display: block; }
td.name small { display: block; color: #8a96ad; }
td.none { color: #5a6680; font-size: 12px; }
button.take { display: flex; flex-direction: column; align-items: flex-start; min-width: 150px; padding: 6px 10px;
  border: 1px solid #34486c; border-radius: 6px; background: #162033; color: #e8ecf4; cursor: pointer; text-align: left; }
button.take:hover { border-color: #f2c45a; }
button.take b::before { content: "\\25B6  "; color: #f2c45a; }
button.take i { font-style: normal; font-size: 11px; color: #8a96ad; }
button.take.playing { outline: 2px solid #f2c45a; background: #263452; }
button.all { padding: 5px 10px; border-radius: 6px; border: 1px solid #f2c45a; background: #2a2416; color: #f2c45a; cursor: pointer; }
button.stop { padding: 5px 10px; border-radius: 6px; border: 1px solid #8a96ad; background: #162033; color: #e8ecf4; cursor: pointer; }
</style></head><body>
<h1>Frostbreak sound board</h1>
<p>The theme, four more soundtrack options and four takes of every sound effect, made with ElevenLabs (the theme is the owner's). In the game, Settings picks
<b>Music</b> 1-5 and <b>Sound set</b> 1-4 (which take of every sound plays); the defaults are music 1 and set 1. Each take
here is the exact file the game plays: trimmed and levelled. Hover a take for its prompt and numbers (score: lower is
better by the numbers; set 1 is each sound's best-scoring take, but your ears decide).</p>
<p>To change which take plays as which set, say for example "shot: set 1 should be take 3" (or run
<code>python tools/make_sfx.py --set=shot:3,1,2,4</code>). For a new take in a set's place:
<code>python tools/make_sfx.py --retake=shot:2</code> (paid, a few credits).</p>
<h2>Soundtrack</h2>
<div class="tracks">
%s
</div>
<h2>Sound effects</h2>
<p><button class="stop" id="stop">Stop</button></p>
<table>
<tr><th>sound</th><th><button class="all" data-set="1">Play all of set 1</button></th><th><button class="all" data-set="2">Play all of set 2</button></th>
<th><button class="all" data-set="3">Play all of set 3</button></th><th><button class="all" data-set="4">Play all of set 4</button></th></tr>
%s
</table>
<script>
let cur = null, btn = null, queue = [];
function stop() {
  queue = [];
  if (cur) { cur.pause(); cur = null; }
  if (btn) { btn.classList.remove("playing"); btn = null; }
}
function play(b, then) {
  if (cur) { cur.pause(); }
  if (btn) { btn.classList.remove("playing"); }
  cur = new Audio(b.dataset.src); btn = b; b.classList.add("playing");
  const done = () => { b.classList.remove("playing"); if (then) { then(); } };
  if (b.dataset.loop) {
    cur.addEventListener("timeupdate", () => { if (cur && cur.currentTime > 6 && then) { cur.pause(); done(); } });
  }
  cur.addEventListener("ended", done);
  cur.play();
}
function next() {
  if (!queue.length) { return; }
  const b = queue.shift();
  b.scrollIntoView({block: "nearest"});
  play(b, () => setTimeout(next, 350));
}
document.querySelectorAll("button.take").forEach(b => b.addEventListener("click", () => { queue = []; play(b, null); }));
document.querySelectorAll("button.all").forEach(a => a.addEventListener("click", () => {
  stop();
  queue = Array.from(document.querySelectorAll('button.take[data-set="' + a.dataset.set + '"]'));
  next();
}));
document.getElementById("stop").addEventListener("click", stop);
</script>
</body></html>
""" % (_music_rows(), "\n".join(rows))
    os.makedirs(os.path.dirname(BOARD), exist_ok=True)
    with open(BOARD, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(page)


# ---------------------------------------------------------------- paid takes

def make_takes(jobs: list) -> list:
    """jobs: [name, ...] (a name once per take wanted). Stops at the first refusal. Returns [(name, k)] made."""
    before = credits()
    print("CREDITS before: used %d of %d (%d left)" % (before[0], before[1], before[1] - before[0]))
    fmt, rate = FORMATS[0]
    first = jobs[0]
    for f, r in FORMATS:
        try:
            data, cost = generate(first, f)
            fmt, rate = f, r
            break
        except Refused as e:
            print("SFX %s refused %s: %s" % (first, f, e))
            if "quota" in str(e) or "credits" in str(e) or str(e).startswith(("401", "402")):
                sys.exit("SFX refused for credits or the key: not spending further")
    else:
        sys.exit("SFX no output format worked")
    results = [(first, data, cost)]
    print("SFX format %s" % fmt)
    stop = {"why": ""}

    def work(name: str) -> tuple:
        if stop["why"]:
            return name, None, "skipped: " + stop["why"]
        try:
            return (name,) + generate(name, fmt)
        except (Refused, RuntimeError) as e:
            if isinstance(e, Refused):
                stop["why"] = str(e)
            return name, None, str(e)

    with ThreadPoolExecutor(max_workers=4) as pool:
        results += list(pool.map(work, jobs[1:]))
    meta = load_json(META, {})
    spent = 0
    made = []
    for name, data, cost in results:
        if data is None:
            print("SFX %-10s FAILED: %s" % (name, cost))
            continue
        s = SOUNDS[name]
        k = max([int(x) for x in meta.get(name, {})] + [0]) + 1
        secs = max(0.5, float(s["s"]))
        write_wav(os.path.join(SRC, "%s.%d.wav" % (name, k)), pcm_to_mono(data, rate, secs), rate)
        meta.setdefault(name, {})[str(k)] = {"rate": rate, "seconds": secs, "format": fmt, "cost": cost, "text": s["text"],
                                             "inf": s.get("inf", 0.5)}
        if str(cost).isdigit():
            spent += int(cost)
        made.append((name, k))
        print("SFX %-10s take %d  cost %s" % (name, k, cost))
    save_json(META, meta)
    after = credits()
    print("CREDITS after: used %d of %d (%d left)" % (after[0], after[1], after[1] - after[0]))
    print("CREDITS spent this run: %d by the account's count, %d by the responses' cost headers" % (after[0] - before[0], spent))
    if stop["why"]:
        print("SFX STOPPED: a call was refused: %s" % stop["why"])
    return made


def parse_pairs(arg: str, many: bool) -> dict:
    """shot:3,1,2,4,post:2 -> {"shot": [3, 1, 2, 4], "post": [2]} (many: a list per name; else one number each)."""
    out, cur = {}, None
    for tok in [t.strip() for t in arg.split(",") if t.strip()]:
        if ":" in tok:
            cur, k = tok.split(":", 1)
            if cur not in SOUNDS:
                sys.exit("unknown sound %r" % cur)
            out.setdefault(cur, []).append(int(k))
        elif cur is not None and many:
            out[cur].append(int(tok))
        else:
            sys.exit("want name:number, e.g. shot:2")
    return out


def main() -> None:
    os.makedirs(SRC, exist_ok=True)
    if not os.path.exists(os.path.join(SRC, ".gdignore")):
        open(os.path.join(SRC, ".gdignore"), "w").close()   # Godot must not import the raw takes
    only, retake, more, reorder, prep, board_only = [], {}, {}, {}, False, False
    for a in sys.argv[1:]:
        if a.startswith("--only="):
            only = [x for x in a.split("=", 1)[1].split(",") if x]
        elif a == "--all":
            only = list(SOUNDS)
        elif a == "--core":
            only = [n for n, s in SOUNDS.items() if s.get("core")]
        elif a.startswith("--retake="):
            retake = parse_pairs(a.split("=", 1)[1], False)
        elif a.startswith("--more="):
            more = {n: v[0] for n, v in parse_pairs(a.split("=", 1)[1], False).items()}
        elif a.startswith("--set="):
            reorder = parse_pairs(a.split("=", 1)[1], True)
        elif a == "--prep":
            prep = True
        elif a == "--board":
            board_only = True
        elif a == "--list":
            for n, s in SOUNDS.items():
                print("%-10s %4.1f s  inf %.2f %s %s" % (n, float(s["s"]), s["inf"], "core" if s.get("core") else "    ",
                                                       s["text"][:90]))
            print("%d sounds, %.1f s asked for a set, %d takes in all" % (len(SOUNDS), sum(float(s["s"]) for s in SOUNDS.values()),
                                                                          len(SOUNDS) * N_SETS))
            return
        elif a == "--credits":
            used, limit = credits()
            print("CREDITS used %d of %d (%d left)" % (used, limit, limit - used))
            return
        else:
            sys.exit("unknown argument %r (see the top of tools/make_sfx.py)" % a)
    for n in only:
        if n not in SOUNDS:
            sys.exit("unknown sound %r" % n)
    sets = load_json(SETS, {})
    changed = set()
    # new takes: up to four for each sound asked for, then one for each retake
    jobs = [n for n in only for _ in range(max(0, N_SETS - len(take_numbers(n))))]
    for n, ks in retake.items():
        for i in ks:
            if not 1 <= i <= N_SETS:
                sys.exit("%s: set %d? sets are 1 to %d" % (n, i, N_SETS))
            jobs.append(n)
    for n, c in more.items():
        jobs += [n] * c
    if jobs:
        made = make_takes(jobs)
        scores = load_json(SCORES, {})
        fresh = {}
        for n, k in made:
            fresh.setdefault(n, []).append(k)
        for n in fresh:
            if n in more:
                sets[n] = order_new(n, sets, scores)
                print("SETS %-10s takes %s (best four of %d by score)" % (n, sets[n], len(take_numbers(n))))
            elif n in retake:
                cur = list(sets.get(n, []))
                for i, k in zip(retake[n], fresh[n]):
                    while len(cur) < i:
                        cur.append(None)
                    cur[i - 1] = k
                    print("SET %-10s set %d is now take %d" % (n, i, k))
                sets[n] = [k for k in cur if k is not None]
            else:
                sets[n] = order_new(n, sets, scores)
                print("SETS %-10s takes %s (best score first)" % (n, sets[n]))
            changed.add(n)
        save_json(SCORES, scores)
    for n, ks in reorder.items():
        have = take_numbers(n)
        for k in ks:
            if k not in have:
                sys.exit("%s has no take %d (it has %s)" % (n, k, have))
        if len(ks) > N_SETS:
            sys.exit("%s: %d sets given, there are %d" % (n, len(ks), N_SETS))
        sets[n] = ks + [k for k in sets.get(n, []) if k not in ks][: N_SETS - len(ks)]
        print("SETS %-10s takes %s" % (n, sets[n]))
        changed.add(n)
    save_json(SETS, {n: sets[n] for n in SOUNDS if n in sets})
    if prep:
        changed = set(n for n in SOUNDS if n in sets)
    if changed:
        write_sets(sorted(changed, key=list(SOUNDS).index), sets)
    board()
    print("BOARD %s" % os.path.relpath(BOARD, ROOT))


if __name__ == "__main__":
    main()
