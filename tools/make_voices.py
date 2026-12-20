"""Makes the skaters' voices (#246) with ElevenLabs text-to-speech: what each class says when it scores, is knocked
down, steals the puck and so on. Who speaks and every word they say is tools/voice_lines.json: edit it there.

    python tools/make_voices.py --dry [--only=...]        what a run would make and its cost; nothing is sent
    python tools/make_voices.py --all                     every line that has no take yet (paid)
    python tools/make_voices.py --only=realm_heavy        that skater's missing lines (paid); also realm_heavy:goal
    python tools/make_voices.py --retake=realm_heavy_goal_2,realm_monk_hit_1    a new take of those lines (paid)
    python tools/make_voices.py --swap=realm_heavy_goal_2:1     that line plays its take 1 again (free)
    python tools/make_voices.py --drop=realm_heavy_goal_2       that line is out of the game (free; --keep= puts it back)
    python tools/make_voices.py --prep                    re-trim and re-level every take, rewrite voices.json (free)
    python tools/make_voices.py --stt [--only=...]        hear them back with speech-to-text and list the odd ones (paid, small)
    python tools/make_voices.py --list | --credits
    python tools/make_voices.py --lines=announcer ...     any of the above for the announcer packs (#428):
                                                          tools/announcer_lines.json into assets/audio/announcer/

A line is <skater>_<event>_<n>, n its place in the skater's list for that event. After changing a line's words, --only
its skater makes it again by itself: a take made from other words doesn't count. --cap=N stops a run that could cost
more than N credits (2500 unless given).

Files, all in assets/audio/voices/:
  src/<line>.<k>.mp3   the raw takes as they came (src/ has a .gdignore: Godot never imports it);
  src/takes.json       each take's words, voice, model and cost, and which take plays;
  src/scores.json      each playing take's numbers (below);
  <line>.ogg           what the game plays: silence trimmed off both ends and long gaps inside shortened, cut to at most MAX_S with a fade, levelled
                       (the loud part's RMS at LOUD dBFS, peaks eased under -1 dBFS), mono Ogg Vorbis;
  voices.json          what there is, for the game (scripts/voices.gd) and the design page: every skater, its class,
                       faction and voice, and for each event its files and words.

The model is ElevenLabs' newest expressive one (voice_lines.json "model"): it acts the [tags] out and grunts, roars and
laughs in the skater's own voice, which the sound-effects endpoint can't. Voices from the account's library only:
nothing is cloned or designed here.

Nobody here can listen, so every take is measured: length, loudness, peak, clipping in the raw take, the longest gap
inside the raw take, its pitch; takes that look wrong are listed at the end (a person's ears decide). Encoding and measuring run
in background Blender (it bundles the audio library and numpy): BLENDER names it. The key comes from
ELEVENLABS_API_KEY (environment, or the Windows user environment), goes to curl on its standard input when Python's
own TLS can't connect, and is never printed. The credits are printed before and after a paid run, and a refused call
stops it.
"""
import json, os, re, shutil, subprocess, sys, tempfile, urllib.error, urllib.request
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DIR = os.path.join(ROOT, "assets", "audio", "voices")
SRC = os.path.join(DIR, "src")
LINES = os.path.join(ROOT, "tools", "voice_lines.json")
TAKES = os.path.join(SRC, "takes.json")
SCORES = os.path.join(SRC, "scores.json")
MANIFEST = os.path.join(DIR, "voices.json")
## --lines=<set>: another list of lines with its own folder and manifest (the skaters' voices are the default).
LINE_SETS = {
    "voices": ("voice_lines.json", "voices", "voices.json", 3.2),
    "announcer": ("announcer_lines.json", "announcer", "announcer.json", 5.0),   # #428: the announcer packs; a call may run longer than a bark
}


def use_lines(name: str) -> None:
    """Points the files at line set `name` (LINE_SETS)."""
    global DIR, SRC, LINES, TAKES, SCORES, MANIFEST, MAX_S
    if name not in LINE_SETS:
        sys.exit("no such line set %r (%s)" % (name, ", ".join(LINE_SETS)))
    lines, folder, manifest_name, MAX_S = LINE_SETS[name]
    DIR = os.path.join(ROOT, "assets", "audio", folder)
    SRC = os.path.join(DIR, "src")
    LINES = os.path.join(ROOT, "tools", lines)
    TAKES = os.path.join(SRC, "takes.json")
    SCORES = os.path.join(SRC, "scores.json")
    MANIFEST = os.path.join(DIR, manifest_name)
API = "https://api.elevenlabs.io/v1"
FORMAT = "mp3_44100_96"
RATE_PER_CHAR = {"eleven_v4": 0.23, "eleven_v4_turbo": 0.12}   # measured, 411 lines (pay as you go); others: 1
LOUD = -17.0      # dBFS, the loud part's RMS
MAX_S = 3.2       # the longest a line may be (each line set has its own: LINE_SETS)
GAP_S = 0.16      # the longest silence kept inside a line
BITRATE = 48000


# ---------------------------------------------------------------- inside Blender: cut, level, measure, encode

def cook(job_file: str) -> None:
    """jobs: [[line, raw mp3, ogg out, longest s], ...]; writes the Ogg files and the numbers (job_file + ".out")."""
    import aud
    import numpy as np
    out = {}
    for line, raw, ogg, max_s in json.load(open(job_file)):
        snd = aud.Sound(raw)
        rate = int(snd.specs[0])
        x = snd.data().astype(np.float64)
        x = x.mean(1) if x.ndim > 1 else x
        m = {"raw_s": round(len(x) / rate, 2), "clip": int((np.abs(x) >= 0.998).sum())}
        out[line] = m
        peak = float(np.abs(x).max()) if len(x) else 0.0
        if peak < 1e-3:
            m["error"] = "silent"
            continue
        w = int(rate * 0.01)
        env = np.sqrt((x[:len(x) // w * w].reshape(-1, w) ** 2).mean(1))
        top = float(env.max())
        loud = np.nonzero(env > top * 10 ** (-32 / 20))[0]
        a, b = max(0, loud[0] * w - int(rate * 0.015)), min(len(x), (loud[-1] + 1) * w + int(rate * 0.08))
        gap = int(np.diff(loud).max()) if len(loud) > 1 else 0
        m["lead_ms"], m["gap_s"] = round(a / rate * 1000), round(max(0, gap - 1) * 0.01, 2)
        keep = np.ones(len(x), bool)       # a long breath between the grunt and the words: cut down to GAP_S
        for i in np.nonzero(np.diff(loud) * 0.01 > GAP_S + 0.03)[0]:
            half = int(rate * GAP_S / 2)
            lo, hi = (loud[i] + 1) * w + half, loud[i + 1] * w - half
            keep[lo:hi] = False
            fade = min(int(rate * 0.01), half)
            x[lo - fade:lo] *= np.linspace(1, 0, fade)
            x[hi:hi + fade] *= np.linspace(0, 1, fade)
        y = x[a:b][keep[a:b]]
        n = int(rate * max_s)
        m["cut"] = len(y) > n
        y = y[:n].copy()
        f = min(len(y), int(rate * (0.15 if m["cut"] else 0.05)))
        y[-f:] *= np.linspace(1, 0, f)
        y[:w // 2] *= np.linspace(0, 1, w // 2)
        hot = env[env > top * 0.1]
        y *= 10 ** (LOUD / 20) / float(np.sqrt((hot ** 2).mean()))
        over = np.abs(y) > 0.6             # ease the peaks in under -1 dBFS instead of turning the whole line down
        y[over] = np.sign(y[over]) * (0.6 + 0.28 * np.tanh((np.abs(y[over]) - 0.6) / 0.28))
        e2 = np.sqrt((y[:len(y) // w * w].reshape(-1, w) ** 2).mean(1))
        m["s"] = round(len(y) / rate, 2)
        m["loud"] = round(20 * np.log10(np.sqrt((e2[e2 > e2.max() * 0.1] ** 2).mean())), 1)
        m["peak"] = round(20 * np.log10(np.abs(y).max()), 1)
        m["hz"] = pitch(np, y, rate)
        tmp = ogg + ".wav"
        aud.Sound.buffer(y.astype(np.float32).reshape(-1, 1), rate).write(
            ogg, rate, aud.CHANNELS_MONO, aud.FORMAT_FLOAT32, aud.CONTAINER_OGG, aud.CODEC_VORBIS, BITRATE, 4096)
        if os.path.exists(tmp):
            os.remove(tmp)
        m["kb"] = round(os.path.getsize(ogg) / 1024, 1)
    json.dump(out, open(job_file + ".out", "w"))


def pitch(np, y, rate) -> int:
    """The middle pitch of the voiced parts, Hz (0: none found)."""
    step, size, got = int(rate * 0.02), int(rate * 0.04), []
    top = np.abs(y).max()
    for i in range(0, len(y) - size, step):
        s = y[i:i + size]
        if np.abs(s).max() < top * 0.2:
            continue
        s = s - s.mean()
        ac = np.correlate(s, s, "full")[size - 1:]
        lo, hi = int(rate / 600), int(rate / 60)
        k = lo + int(ac[lo:hi].argmax())
        if ac[k] > 0.5 * ac[0]:
            got.append(rate / k)
    return int(np.median(got)) if got else 0


# ---------------------------------------------------------------- the API

def api_key() -> str:
    k = os.environ.get("ELEVENLABS_API_KEY", "")
    if not k:
        try:
            import winreg
            with winreg.OpenKey(winreg.HKEY_CURRENT_USER, "Environment") as h:
                k = str(winreg.QueryValueEx(h, "ELEVENLABS_API_KEY")[0])
        except (OSError, ImportError):
            pass
    if not k.strip():
        sys.exit("No ELEVENLABS_API_KEY found in the environment or the Windows user environment.")
    return k.strip()


class Refused(Exception):
    pass


_curl = [False]   # Python's TLS didn't connect (an antivirus in between): curl from here on


def call(path: str, body: bytes = None, ctype: str = "application/json") -> tuple:
    """(bytes, credits it cost). Raises Refused for any answer but a good one: nothing is tried again."""
    if not _curl[0]:
        req = urllib.request.Request(API + path, data=body, headers={"xi-api-key": api_key(), "Content-Type": ctype})
        try:
            with urllib.request.urlopen(req, timeout=120) as r:
                return r.read(), float(r.headers.get("character-cost") or 0)
        except urllib.error.HTTPError as e:
            raise Refused("%d %s" % (e.code, e.read()[:300].decode("utf-8", "replace")))
        except urllib.error.URLError:
            _curl[0] = True
    with tempfile.TemporaryDirectory() as tmp:
        sent, got, head = (os.path.join(tmp, n) for n in ("sent", "got", "head"))
        conf = 'header = "xi-api-key: %s"\nheader = "Content-Type: %s"\n' % (api_key(), ctype)
        cmd = [shutil.which("curl.exe") or "curl", "-sS", "-K", "-", "-o", got, "-D", head, "-w", "%{http_code}", API + path]
        if body is not None:
            with open(sent, "wb") as fh:
                fh.write(body)
            cmd += ["--data-binary", "@" + sent]
        r = subprocess.run(cmd, input=conf.encode(), capture_output=True)
        data = open(got, "rb").read() if os.path.exists(got) else b""
        if r.stdout.decode().strip() != "200":
            raise Refused("%s %s %s" % (r.stdout.decode(), r.stderr.decode("utf-8", "replace")[:200], data[:300].decode("utf-8", "replace")))
        cost = re.search(r"(?im)^character-cost:\s*([\d.]+)", open(head, encoding="latin-1").read())
        return data, float(cost.group(1)) if cost else 0.0


def credits() -> int:
    """Credits left on the account."""
    d = json.loads(call("/user/subscription")[0])
    return int(d["character_limit"]) - int(d["character_count"])


# ---------------------------------------------------------------- files

def load(path: str, default):
    try:
        with open(path, encoding="utf-8") as fh:
            return json.load(fh)
    except OSError:
        return default


def save(path: str, d) -> None:
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(d, fh, indent=1, ensure_ascii=False)
        fh.write("\n")


def script() -> dict:
    """line -> {who (its cast entry), event, n, text}, in the file's order."""
    out = {}
    for c in load(LINES, {})["cast"]:
        for ev, said in c["lines"].items():
            for i, text in enumerate(said):
                out["%s_%s_%d" % (c["id"], ev, i + 1)] = {"who": c, "event": ev, "n": i + 1, "text": text}
    return out


def spoken(text: str) -> str:
    return re.sub(r"\[[^\]]*\]\s*", "", text)


def current(line: str, all_lines: dict, takes: dict) -> int:
    """The take that plays a line: the one picked, if it says the words the line has now; 0 for none."""
    t = takes.get(line, {})
    k = int(t.get("use", 0))
    tk = t.get("takes", {}).get(str(k))
    L = all_lines[line]
    if not tk or tk["text"] != L["text"] or tk["voice_id"] != L["who"]["voice_id"]:
        return 0
    return k if os.path.exists(os.path.join(SRC, "%s.%d.mp3" % (line, k))) else 0


def pick(args: str, all_lines: dict) -> list:
    """realm_heavy, realm_heavy:goal or realm_heavy_goal_2, comma separated -> lines."""
    out = []
    for a in [x for x in args.split(",") if x]:
        who, _, ev = a.partition(":")
        got = [l for l, d in all_lines.items() if l == a or (d["who"]["id"] == who and ev in ("", d["event"]))]
        if not got:
            sys.exit("no such skater, event or line: %r" % a)
        out += got
    return out


# ---------------------------------------------------------------- the work

def make(todo: list, all_lines: dict, takes: dict, cap: int) -> list:
    model = load(LINES, {})["model"]
    guess = sum(len(all_lines[l]["text"]) for l in todo) * RATE_PER_CHAR.get(model, 1.0)
    before = credits()
    print("CREDITS before: %d left; %d lines, about %d credits" % (before, len(todo), guess))
    if guess > cap:
        sys.exit("That is over the cap of %d (--cap=N to allow more): nothing sent." % cap)
    stop = []

    def one(line: str) -> tuple:
        if stop:
            return line, None, 0.0, 0
        L = all_lines[line]
        k = max([int(x) for x in takes.get(line, {}).get("takes", {})] + [0]) + 1
        body = {"text": L["text"], "model_id": model, "seed": 1000 + k}
        try:
            data, cost = call("/text-to-speech/%s?output_format=%s" % (L["who"]["voice_id"], FORMAT), json.dumps(body).encode())
            return line, data, cost, k
        except Refused as e:
            stop.append("%s: %s" % (line, e))
            return line, None, 0.0, 0

    made, spent = [], 0.0
    results = [one(todo[0])]   # one alone first: a refusal stops there
    with ThreadPoolExecutor(max_workers=3) as pool:
        results += list(pool.map(one, todo[1:]))
    for line, data, cost, k in results:
        if data is None:
            continue
        with open(os.path.join(SRC, "%s.%d.mp3" % (line, k)), "wb") as fh:
            fh.write(data)
        L = all_lines[line]
        t = takes.setdefault(line, {"use": 0, "takes": {}})
        t["takes"][str(k)] = {"text": L["text"], "voice_id": L["who"]["voice_id"], "voice": L["who"]["voice_name"], "model": model, "cost": cost}
        t["use"] = k
        spent += cost
        made.append(line)
    save(TAKES, {l: takes[l] for l in sorted(takes)})
    after = credits()
    print("CREDITS after: %d left; this run %d by the account, %.1f by the answers; %d lines made" % (after, before - after, spent, len(made)))
    if stop:
        print("STOPPED, a call was refused: %s" % stop[0])
    return made


def blender() -> str:
    b = os.environ.get("BLENDER") or shutil.which("blender")
    if not b:
        sys.exit("Set BLENDER to blender.exe (it encodes the sound; no window opens).")
    return b


def prep(lines: list, all_lines: dict, takes: dict) -> None:
    """Cuts, levels and measures these lines' playing takes."""
    jobs = [[l, os.path.join(SRC, "%s.%d.mp3" % (l, current(l, all_lines, takes))), os.path.join(DIR, l + ".ogg"), MAX_S]
            for l in lines if current(l, all_lines, takes)]
    if not jobs:
        return
    scores = load(SCORES, {})
    with tempfile.TemporaryDirectory() as tmp:
        jf = os.path.join(tmp, "jobs.json")
        with open(jf, "w") as fh:
            json.dump(jobs, fh)
        flags = {"creationflags": 0x00004000} if os.name == "nt" else {}   # below-normal priority
        r = subprocess.run([blender(), "-b", "--factory-startup", "--python-exit-code", "1", "--python", os.path.abspath(__file__), "--", "--cook=" + jf],
                           capture_output=True, text=True, **flags)
        if not os.path.exists(jf + ".out"):
            sys.exit("Blender failed:\n" + (r.stdout + r.stderr)[-1500:])
        scores.update(load(jf + ".out", {}))
    save(SCORES, {l: scores[l] for l in sorted(scores) if l in all_lines})


def odd(line: str, m: dict) -> str:
    """What looks wrong about a take, by its numbers; "" when nothing does."""
    why = []
    if m.get("error"):
        return m["error"]
    words = len(spoken(script()[line]["text"]).split())
    if m["cut"]:
        why.append("cut at %.1f s" % MAX_S)
    elif m["s"] > 2.0 + 0.4 * words:
        why.append("long for %d words (%.1f s)" % (words, m["s"]))
    if m["s"] < 0.18 + 0.06 * words:
        why.append("too short (%.2f s)" % m["s"])
    if m["gap_s"] > 1.2:
        why.append("a %.1f s gap inside" % m["gap_s"])
    if m["clip"] > 20:
        why.append("%d clipped samples" % m["clip"])
    if m["loud"] < LOUD - 3:
        why.append("quiet (%.1f dB)" % m["loud"])
    return ", ".join(why)


def manifest(all_lines: dict, takes: dict) -> None:
    """voices.json, and no Ogg file left that isn't in it."""
    src = load(LINES, {})
    voices, files = [], set()
    for c in src["cast"]:
        rows = []
        for ev in src["events"]:
            got = []
            for l, d in all_lines.items():
                if d["who"] is not c and d["who"]["id"] != c["id"] or d["event"] != ev:
                    continue
                if takes.get(l, {}).get("drop") or not current(l, all_lines, takes) or not os.path.exists(os.path.join(DIR, l + ".ogg")):
                    continue
                got.append({"file": l + ".ogg", "text": spoken(d["text"])})
                if d["event"] in c.get("means", {}):
                    got[-1]["means"] = c["means"][d["event"]]   # (a made-up language's words: what they mean)
                files.add(l + ".ogg")
            if got:
                rows.append({"event": ev, "label": src["events"][ev], "takes": got})
        if rows:
            voices.append({"id": c["id"], "class": c["class"], "faction": c["faction"], "voice": c["voice"], "lines": rows})
    save(MANIFEST, {"voices": voices})
    for f in os.listdir(DIR):
        if re.search(r"\.ogg(\.import)?$", f) and f.replace(".import", "") not in files:
            os.remove(os.path.join(DIR, f))
    mb = sum(os.path.getsize(os.path.join(DIR, f)) for f in files) / 1e6
    raw = sum(os.path.getsize(os.path.join(SRC, f)) for f in os.listdir(SRC)) / 1e6
    print("VOICES %d skaters, %d lines, %.2f MB for the game, %.2f MB of raw takes" % (len(voices), len(files), mb, raw))


def stt(lines: list, all_lines: dict, takes: dict) -> None:
    """Speech-to-text on each playing take with at least two words: the odd ones are listed, nothing is changed."""
    before = credits()
    heard = load(os.path.join(SRC, "heard.json"), {})
    stop = []

    def one(l: str) -> None:
        k = current(l, all_lines, takes)
        if not k or stop:
            return
        edge = "----frostbreak"
        with open(os.path.join(SRC, "%s.%d.mp3" % (l, k)), "rb") as fh:
            data = fh.read()
        body = b"".join(('--%s\r\nContent-Disposition: form-data; name="%s"\r\n\r\n%s\r\n' % (edge, n, v)).encode()
                        for n, v in (("model_id", "scribe_v2"), ("language_code", "en"), ("tag_audio_events", "false")))
        body += ('--%s\r\nContent-Disposition: form-data; name="file"; filename="a.mp3"\r\nContent-Type: audio/mpeg\r\n\r\n' % edge).encode()
        body += data + ("\r\n--%s--\r\n" % edge).encode()
        try:
            heard[l] = {"take": k, "heard": json.loads(call("/speech-to-text", body, "multipart/form-data; boundary=" + edge)[0])["text"]}
        except Refused as e:
            stop.append(str(e))

    todo = [l for l in lines if len(spoken(all_lines[l]["text"]).split()) > 1 and heard.get(l, {}).get("take") != current(l, all_lines, takes)]
    if todo:
        one(todo[0])
        with ThreadPoolExecutor(max_workers=3) as pool:
            list(pool.map(one, todo[1:]))
    save(os.path.join(SRC, "heard.json"), {l: heard[l] for l in sorted(heard) if l in all_lines})
    if stop:
        print("STOPPED, a call was refused: %s" % stop[0])

    def words(s: str) -> list:
        return re.findall(r"[a-z']+", s.lower().replace("-", " "))
    for l in lines:
        if l in heard:
            want, got = words(spoken(all_lines[l]["text"])), words(heard[l]["heard"])
            miss = [w for w in want if w not in got]
            if len(miss) * 2 > len(want) or len(got) > len(want) + 3:
                print("HEARD %-32s %-44r as %r" % (l, spoken(all_lines[l]["text"]), heard[l]["heard"][:80]))
    print("STT %d lines heard; CREDITS %d before, %d after" % (len(todo), before, credits()))


def main() -> None:
    sys.stdout.reconfigure(encoding="utf-8")
    for a in sys.argv[1:]:
        if a.startswith("--lines="):
            use_lines(a.split("=", 1)[1])
    if not os.path.exists(LINES):
        sys.exit("no lines file " + LINES)
    if not {"--dry", "--list", "--credits"} & {x.partition("=")[0] for x in sys.argv[1:]}:
        os.makedirs(SRC, exist_ok=True)   # (nothing is written for those three: no folders made)
        open(os.path.join(SRC, ".gdignore"), "a").close()
    all_lines, takes = script(), load(TAKES, {})
    opt = {}
    for a in sys.argv[1:]:
        k, _, v = a.partition("=")
        if k not in ("--dry", "--all", "--only", "--retake", "--swap", "--drop", "--keep", "--prep", "--stt", "--list", "--credits", "--cap", "--lines"):
            sys.exit("unknown argument %r (see the top of tools/make_voices.py)" % a)
        opt[k] = v
    if "--credits" in opt:
        print("CREDITS %d left" % credits())
        return
    only = pick(opt["--only"], all_lines) if opt.get("--only") else list(all_lines)
    if "--list" in opt:
        for l in only:
            print("%-32s take %s  %s" % (l, current(l, all_lines, takes) or "-", all_lines[l]["text"]))
        return
    if "--stt" in opt:
        stt(only, all_lines, takes)
        return
    todo = []
    if "--only" in opt or "--all" in opt or "--dry" in opt and "--retake" not in opt:
        todo = [l for l in only if not current(l, all_lines, takes)]
    if "--retake" in opt:
        todo += pick(opt["--retake"], all_lines)
    if "--dry" in opt:
        model = load(LINES, {})["model"]
        n = sum(len(all_lines[l]["text"]) for l in todo)
        print("DRY %d lines, %d characters, about %d credits with %s; nothing sent" % (len(todo), n, n * RATE_PER_CHAR.get(model, 1.0), model))
        return
    changed = make(todo, all_lines, takes, int(opt.get("--cap") or 2500)) if todo else []
    for pair in [p for p in opt.get("--swap", "").split(",") if p]:
        l, _, k = pair.partition(":")
        if k not in takes.get(l, {}).get("takes", {}):
            sys.exit("%s has no take %r" % (l, k))
        if takes[l]["takes"][k]["text"] != all_lines[l]["text"]:
            print("NOTE %s take %s says other words (%s): put them in voice_lines.json to play it" % (l, k, takes[l]["takes"][k]["text"]))
        takes[l]["use"] = int(k)
        changed.append(l)
    for flag in ("--drop", "--keep"):
        for l in [x for x in opt.get(flag, "").split(",") if x]:
            takes[l]["drop"] = flag == "--drop"
            changed.append(l)
    if changed:
        save(TAKES, {l: takes[l] for l in sorted(takes)})
    if "--prep" in opt:
        changed = list(all_lines)
    prep(changed, all_lines, takes)
    scores = load(SCORES, {})
    for l in changed:
        if l in scores and odd(l, scores[l]):
            print("ODD %-32s %-36s %s" % (l, spoken(all_lines[l]["text"]), odd(l, scores[l])))
    manifest(all_lines, takes)


if __name__ == "__main__":
    cooking = [a for a in sys.argv if a.startswith("--cook=")]
    if cooking:
        cook(cooking[0].split("=", 1)[1])
    else:
        main()
