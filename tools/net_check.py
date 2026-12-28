"""Online play, end to end on this PC: a host and a client, two headless games talking over 127.0.0.1 (both bound to it,
so no firewall question comes up), then games with other rules and another online version that must be turned away.
Never more than two games at once (three in D). Prints PASS or FAIL for each thing online play has to do and exits 1 when anything
failed. Adapted from Slampipe's tools/net_check.py.

    python tools/net_check.py [--godot=PATH] [--port=N] [--keep=DIR] [--rejoin: only part F] [--steam: only part G] [--party: only part H] [--guard: only part I] [--people: only part J] [--match: only part K] [--cup: only part L] [--main: all but those seven]     (or set GODOT to the Godot console exe)

What runs (about nine minutes; the games run at below-normal priority):
  A  host    --host --start-when=1 --length=30 --net-test --net-goal-at=8     bots on every card but one; 8 s into the
             --arena=elven --icing --offside --difficulty=easy                match the puck is put into a net (so the
             --bot-classes=auto,ranger,ranger/ranger,rogue,light             (#200: the bots' classes picked; #242: the last one hidden)
                                                                             match has a goal); 30 s matches; it quits
                                                                             3 s after the final score; the elven
                                                                             arena (the client keeps its default)
     client  --join=127.0.0.1 --humans=1 --net-test --net-hand=left           one stand-in person on the client's couch
                                                                             (a bot's play, with a camera): it takes a
                                                                             card through the host, having picked to
                                                                             shoot left (as if saved on the client),
                                                                             sprints to its own end for 1.5 s after the
                                                                             first puck drop, then holds A 0.1 s (#86),
                                                                             plays the match to the end
                                                                             and stays until the host goes
  B  host    --host --start-when=1 --net-test --quit-after=110             (runs from the checkout)
             --factions=greenskins,realm --bot-classes=auto,rogue,auto/auto,auto,auto   (#361) the centre a Greenskins Rogue
     client  --join=127.0.0.1 --humans=1 --net-test --net-draw --leave-after=10   (#299) its stand-in takes team 0's
             --net-skin=greenskins_rogue:greenskins_rogue                    second spot, the centre, and the draw (the
                                                                             left stick back, X); leaves 10 s in; (#361)
                                                                             having picked the cutpurse, as if saved.
             --net-stamp="1 1111... <day> same"                              (#350) it poses as an exported game, of
                                                                             another commit but with the same rules
     then, one after the other, games that can't play with this host:
     older   --net-stamp="1 2222... <day> 000000000000"                      (#350) an exported game, older, other rules
     newer   --net-stamp="999999 3333... <day> 000000000000"                 ... and a newer one
     build   --net-build=0000000                                             another commit, from before the fingerprint
     proto   --net-proto=99                                                  a game of another online version
  C  host    --host --start-when=1 --net-test --quit-after=30                (#350) poses as an exported game of another
             --net-stamp="999999 4444... <day> same"                         commit with the same rules; its client runs
                                                                             from the checkout
     client  --join=127.0.0.1 --humans=1 --net-test --net-goalie --leave-after=8   (#103) its stand-in takes the
                                                                             goal's spot, plays it as a person and
                                                                             starts the glove save; leaves 8 s in
  D  host    --host --tour --start-when=1 --length=14 --net-test --quit-after=110 --difficulty=hard   (#318) a
                                                                             tournament open to friends (#330: its bots
                                                                             on Hard): plays, wins, camps until a guest
                                                                             has bought a card, plays the next match
     client  --join=127.0.0.1 --humans=1 --net-test (twice)                  two friends: the first takes a teammate,
                                                                             plays and buys; the second comes in the
                                                                             middle of the first match and takes the
                                                                             other teammate at the camp; at the camp
                                                                             each of the three steps its own class
  E  host    --host --start-when=1 --length=40 --net-test --net-own          (#448) a line of 100 ms there and back,
             --net-feed=3 --net-lag=100,10,2                                 up to 10 ms of jitter each way, 2 % of the
     client  --join=127.0.0.1 --humans=1 --net-test --net-own                unreliable packets lost each way: the client's
             --net-lag=100,10,2                                              stand-in stands, starts, turns, stops, backs off
                                                                             and shoots in a loop, the puck put on its stick
                                                                             every 3 s of play; both log its skater every tick
They log "net: H ..." / "net: C ..." lines (positions every 10 host ticks and at the final score, goals, who plays
which skater), which this reads. --keep=DIR keeps the logs there.

Checks:
  local       every socket the games open is on 127.0.0.1 (Windows: netstat), so Windows never asks about the firewall
  connects    the client gets in (welcome) and the host lets it in (ok)
  card        the client's person took a card on the host's join screen, the host started, and the host plays that
              skater from the client's input while the client has it as its own (a camera)
  hand        (#44) the side the client's person picked (left; their card, a Barbarian, usually shoots right) reaches
              the host with its join: the host's match gives that skater it, the client builds its match from the
              host's START with the same sides for all six, and at the final score its mirror has the host's sides
  skins       (#361) every PC draws the same skins: in A the host's match and the client's (built from START) have the
              same eight, the Greenskins' bot Rogue in the default (the tavern lass when her model is in the build, else
              the cutpurse); in B the client's person, on the Greenskins' Rogue (the host: --factions=greenskins,realm,
              its centre's bot a Rogue), joined having picked the cutpurse (--net-skin) and wears it on both PCs
  announcer   (#428) every PC hears the same announcer pack: in A both the host's (Medieval English, the default); in B
              the host picked Elvish (--announcer=elvish) and the client Off: START carries Elvish to it all the same
  arena       (#51) the host plays in the elven galleries (--arena=elven, #203: arena 3; the tavern before it), the
              client was left on the castle: the client's join screen and its match stand in the host's arena
  ice         (#185) the host plays on the frozen lake (--ice=lake), the client was left on Classic: the client's
              join screen and its match lay down the host's ice
  difficulty  (#271) the host's bots play on Easy (--difficulty=easy), the client was left on Expert: the client's
              join screen and its match have the host's level
  bots        (#200) the host picked its bots' classes (--bot-classes): the client's join screen gets the picks with
              LOBBY, and both PCs' matches have them (the client's person takes team 0's first spot, an "auto" one)
  rules       (#107) the host plays with icing and offside on, the client has both off: the client's match plays by the
              host's (START carries them)
  pass btn    (#86) the client's A, held after its test sprint (away from the puck), reaches the host as A's held
              flag: the host's match has that skater kneel to block (#154) right after the sprint
  input       the client's sprint moves its skater on the host (more than 3 m toward its own end)
  mirror      the client's skaters, puck, score, phase and clock match the host's at the same host tick (within 2 cm)
  goal        the host's goals reach the client at the same host ticks
  replay      (#89) both PCs play every goal's replay through to its end, each its own; the host's goal pause is the
              replay's length (GOAL_TIME + the hold) and it never stops stepping meanwhile: its snapshots keep
              reaching the client through every pause, and both keep the same score, phase and clock (mirror)
  events      every event of the host's match reached the client, once (the same counts by kind)
  final       the match ran to its end on both: the same final tick, score and picture, and the client shows the final
              score
  box         (#295) the box score on the client's final score is the host's, count for count, and somebody has points
  host quit   the host closing its game sends the client back to its menu, told "The host closed the game."
  leave       (B) the client leaving mid-match hands its skater to a bot on the host for good, and it plays on (moves)
  export in   (B, #350) an exported game (its stamp: build number, commit, day, the rules' fingerprint) gets in with a
              host that runs from the checkout, its commit another one: the rules are the same
  export host (C, #350) and a game from the checkout with an exported host
  older       (B, #350) an older game with other rules is turned away, told "Your game is older than the host's. Go back
              to the front menu and press UPDATE."; the host is told theirs is older; it never gets a skater
  newer       (B, #350) a newer one is told the host's is older, and the host that its own is
  version     (B) a game of another commit without a fingerprint (as from before #350) is turned away too: whose is older
              can't be told
  protocol    (B) the other online version (99, so a newer one) is turned away, told the host's is older
  goalie      (C, #103) the client's person took team 1's goal on the join screen (#251: the spot, as a click there
              does): the host plays that goalie (skater 7) from the client's input (its glove save, sent from the
              client, starts on the host), and when the client leaves the host's AI takes the goalie back
  tour        (D, #318) both friends play a teammate (the late one from the second match), the run goes round -> camp
              -> round without anybody joining again, and every PC has the same round, gold and cards
  tour cards  (D) the friend's card is bought on the host, and worn in the next match's build on every PC alike
  tour class  (D, #330) at the camp the host and each friend change the class of the skater they play: the second
              match's line-up has the three new classes on every PC, and its bots play at the run's level (Hard) on all
  draw        (B, #299) the client's centre holds the left stick back through the faceoff: the host reads it as "back",
              and every draw comes to the client as the host decided it (who won, where it was sent)
  own ...     (E, #448) the client's own skater as drawn against the mirror's (what was drawn before #448), over a line of
              100 ms there and back: "own start" the ticks from the stick pushed from a stand to 2 cm on the screen (and on
              the host, once it has the stick: as offline); "own place" how far it is from where the host had it for the
              same input; "own jump" how much further it moves in a tick than its speed says; "own puck" how far the puck
              is from the drawn blade while it carries; "own shot" where a shot leaves against where the person saw it
  line drops  (F, #529) the client's line goes dead for 11 s in the match: it gets back in by itself, onto the same skater
              with the same tag
  back in     (F) its game closed and started again gets that skater too, and its person plays it again each time
  stranger    (F) somebody else who joins the match only watches
  steam       (G, #532) with tools/steam_fake.gd for Steam: no address given; the client takes an invitation as from Steam,
              gets in, plays, and both PCs have both people's Steam names
  steam drops (G) that line goes dead for 11 s in the match: it gets back in by itself, onto the same skater
  party       (H, #542, #553) an unranked party without Steam: the friend's person shows up in it on both PCs, START waits for somebody who
              isn't ready; once they have left it plays at once, the whole party on one side and nobody queued
  party home  (H, #553) after the final score both are in the party again
  party full  (H) a fourth is turned away
  guard       (I, #547) PCs that don't behave as a game does (tests/net_guard_client.gd: noise, a flood, nothing but messages before
              its HELLO, silence) come to a host in the middle of a match: it hangs up on each, and its friend plays on to
              the final score, never dropped
  fair notes  (I, #548) the host's play log has a line of numbers for the friend, and the PCs hung up on; session_report shows them
  removed     (J, #551) the host removes its friend in a match: told so, a bot takes the skater, and it doesn't try again by itself
  stays out   (J) its game started again is turned away, and gets nothing back; somebody else gets in
  removed 2   (J) the same in a ranked party
  cup         (L, #563) a tournament between people on three PCs: every match played, the same results on all three
  cup people  (L) nobody but people skate: whoever isn't in a match watches it
  cup drop    (L) a PC whose line drops in its match: its skater sits out, and is its person's again once it is back
  cup bots    (L, #566) with bots: two teams of two with one person each, the bots on both PCs, a full match
  blocked     (J) a blocked Steam friend (tools/steam_fake.gd) is turned away at the host's door, not told why
  match       (K, #553) with tools/steam_fake.gd: two parties of two, four PCs, find each other and play one match, each on its side
  match home  (K) after it each party is in its own lobby again
  match cancel (K) one of the four presses B on the way there: its party goes home, looks again, and still gets the match
  nobody      (K) nobody else looking, but one of another version: they never meet, each plays with bots
  cancels     (K) B while looking, while gathering the others, and on the way there; then the match all the same
  host gone   (K) the host vanishes as the others come: they are home again, look on, and end up with bots
  leader gone (K) a party's leader vanishes on the way: its friend is back on its menu, in no match
  errors      no engine or script errors in any of the games
  bandwidth   what the host sends one client, on average, in kB/s (must stay under 100)
"""
import datetime
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time

BOT_ASK = "auto,ranger,ranger/ranger,rogue,light"     # #200: the host's bots' classes asked for (team 0 / team 1, by place)
BOT_PICKS = "auto,ranger,ranger/ranger,rogue,auto"    # ... and taken: "light", the Dangler, is hidden (#242), so the usual fill

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TOL = 0.02          # m: the mirror's positions against the host's (snapshots round to 1 mm)
SPRINT_MIN = 3.0    # m: how far the client's sprint must move its skater on the host
LIMIT = 240         # s: the longest a game may run before it's stopped
LOW = 0x00004000    # Windows: BELOW_NORMAL_PRIORITY_CLASS (the PC may be busy with other things)


def arg(name, default):
    for a in sys.argv[1:]:
        if a.startswith("--%s=" % name):
            return a.split("=", 1)[1]
    return default


def find_godot():
    """GODOT, else a console Godot 4.7.1 on the PATH or in the usual Documents folders."""
    g = arg("godot", os.environ.get("GODOT", ""))
    if g:
        return g
    name = "Godot_v4.7.1-stable_win64_console.exe"
    on_path = shutil.which(name)
    if on_path:
        return on_path
    home = os.path.expanduser("~")
    for d in (os.path.join(home, "OneDrive", "Documents", "Godot"), os.path.join(home, "Documents", "Godot")):
        if os.path.exists(os.path.join(d, name)):
            return os.path.join(d, name)
    return name


def launch(godot, args, log_path, script=""):
    """Starts a headless game with these user args, its output going to log_path."""
    f = open(log_path, "w", encoding="utf-8", errors="replace")
    flags = LOW if os.name == "nt" and "--normal" not in sys.argv else 0   # (--normal: on a PC so busy that they would hardly run)
    p = subprocess.Popen([godot, "--headless", "--path", ROOT] + (["--script", script] if script else []) + ["--"] + args, stdout=f, stderr=subprocess.STDOUT,
                         cwd=ROOT, creationflags=flags)
    p._log = f
    p._path = log_path
    return p


def broken(path):
    """The game couldn't load its scripts (it would never quit by itself)."""
    with open(path, encoding="utf-8", errors="replace") as f:
        return "Failed to load script" in f.read()


def family(pid):
    """Windows: this process and the ones it started (the console Godot runs the real game as its child)."""
    if os.name != "nt":
        return [pid]
    try:
        out = subprocess.run(["powershell", "-NoProfile", "-Command",
                              "Get-CimInstance Win32_Process -Filter 'ParentProcessId=%d' | ForEach-Object ProcessId"
                              % pid], capture_output=True, text=True, timeout=30).stdout
    except (OSError, subprocess.SubprocessError):
        return [pid]
    return [pid] + [int(x) for x in out.split() if x.isdigit()]


def finish(p, limit):
    """Waits for a game to quit by itself; stops it (and the game the console Godot started) after limit seconds, or
    once its scripts failed to load. It's one this script started."""
    end = time.time() + limit
    while p.poll() is None:
        if time.time() > end or broken(p._path):
            if os.name == "nt":
                subprocess.run(["taskkill", "/PID", str(p.pid), "/T", "/F"], capture_output=True)
            p.kill()
            p.wait()
            break
        time.sleep(0.5)
    p._log.close()
    return p.returncode


def wait_for(path, text, limit):
    """Waits (up to limit s) until a game's log has a line with text in it."""
    end = time.time() + limit
    while time.time() < end:
        with open(path, encoding="utf-8", errors="replace") as f:
            if text in f.read():
                return True
        time.sleep(0.5)
    return False


def sockets(pids):
    """Windows: the UDP addresses these processes have open (netstat), as "ip:port" strings."""
    if os.name != "nt":
        return None
    try:
        out = subprocess.run(["netstat", "-ano", "-p", "UDP"], capture_output=True, text=True, timeout=30).stdout
    except (OSError, subprocess.SubprocessError):
        return None
    found = []
    for line in out.splitlines():
        parts = line.split()
        if len(parts) >= 4 and parts[0] == "UDP" and parts[-1] in [str(p) for p in pids]:
            found.append(parts[1])
    return found


def lines(path, tag):
    with open(path, encoding="utf-8", errors="replace") as f:
        return [l.rstrip("\n") for l in f if l.startswith("net: %s " % tag) or l.startswith("smoke:")]


POS = re.compile(r"net: [HC] pos t=(\d+) ph=(\d+) s=(\d+)-(\d+) c=([\d.]+) a=(\S+) b=(\S+)(?: x=(\S+))?")


def positions(ls):
    """host tick -> (phase, [skater positions], puck position, score, clock, the box score's ints as text)."""
    out = {}
    for l in ls:
        m = POS.match(l)
        if m:
            sk = [tuple(map(float, x.split(","))) for x in m.group(6).split(";")]
            out[int(m.group(1))] = (int(m.group(2)), sk, tuple(map(float, m.group(7).split(","))),
                                   (int(m.group(3)), int(m.group(4))), float(m.group(5)), m.group(8))
    return out


def find(ls, pattern):
    r = re.compile(pattern)
    for l in ls:
        m = r.search(l)
        if m:
            return m
    return None


def find_all(ls, pattern):
    r = re.compile(pattern)
    return [m for m in (r.search(l) for l in ls) if m]


def since(ls, text):
    """The lines after the first one containing text (none when no line does)."""
    for i, l in enumerate(ls):
        if text in l:
            return ls[i + 1:]
    return []


def far(a, b):
    return max(abs(x - y) for x, y in zip(a, b))


def events_of(smoke_line):
    """The smoke line's events dict, as {kind: count}."""
    m = re.search(r"events \{(.*)\}", smoke_line or "")
    return dict((k, int(v)) for k, v in re.findall(r'"(\w+)": (\d+)', m.group(1))) if m else {}


SKATER = r"p=(\S+),(\S+) f=(\S+) v=(\S+),(\S+) b=(\S+),(\S+) st=(\d+)"
OWN_H = re.compile(r"net: H own t=(\d+) id=(\d+) u=(\d+) ph=(\d+) h=(-?\d+) " + SKATER)
OWN_C = re.compile(r"net: C own n=(\d+) id=(\d+) k=(\d+) rt=(\d+) w=(\S+) a=(\d+) ph=(\d+) h=(-?\d+) gap=(\S+) "
                   r"mv=(\S+),(\S+) lt=(\d) " + SKATER + r" \| " + SKATER)


def flat(a, b):
    return ((a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2) ** 0.5


def at(xs, share):
    """The value `share` of the way through the sorted numbers (0.5: the middle one)."""
    xs = sorted(xs)
    return xs[min(int(len(xs) * share), len(xs) - 1)] if xs else float("nan")


def own_numbers(H, C):
    """#448: --net-own's lines of a host and its client. Every line of the client's has its skater as drawn at the tick it
    sent intent n, and the mirror's, which is what was drawn before #448: so one run gives both, "drawn" and "before".
      react   ticks from the stick pushed from a stand until it has moved 2 cm on the screen, per start ("host": on the
              host, from the tick it has the stick: what a person on the host's PC sees)
      off     m from where the host had it for the same input (the tick the host stepped it with intent n), in play
      blade   the same of the blade as LT is let go, when that shot left: where from, against where the person saw it
      jump    m: the furthest it moved in a tick beyond what its speed says (line-ups and respawns left out)
      puck    m from the drawn puck to the drawn blade while it carries, 0.3 s after taking it and later
    """
    host, used = {}, {}
    for l in H:
        m = OWN_H.match(l)
        if m:
            g = m.groups()
            row = dict(t=int(g[0]), u=int(g[2]), ph=int(g[3]), p=(float(g[5]), float(g[6])), b=(float(g[10]), float(g[11])), st=int(g[12]))
            host[row["t"]] = row
            used.setdefault(row["u"], row)
    rows = []
    for l in C:
        m = OWN_C.match(l)
        if m:
            g = m.groups()
            one = lambda i: dict(p=(float(g[i]), float(g[i + 1])), f=float(g[i + 2]), v=(float(g[i + 3]), float(g[i + 4])),
                                 b=(float(g[i + 5]), float(g[i + 6])), st=int(g[i + 7]))
            rows.append(dict(n=int(g[0]), id=int(g[1]), w=float(g[4]), a=int(g[5]), ph=int(g[6]), h=int(g[7]), gap=float(g[8]),
                             mv=(float(g[9]), float(g[10])), lt=g[11] == "1", drawn=one(12), before=one(20)))
    out = {"rows": len(rows), "ahead": at([r["a"] for r in rows if r["w"] == 1.0], 0.5),
           "react": {"drawn": [], "before": [], "host": []}, "off": {"drawn": [], "before": []}, "blade": {"drawn": [], "before": []},
           "jump": {"drawn": [], "before": []}, "puck": []}
    carried = 0
    for i, r in enumerate(rows):
        h = used.get(r["n"])
        play = h is not None and h["ph"] == 1 and r["ph"] == 1 and r["w"] == 1.0
        for k in ("drawn", "before"):
            if play:
                out["off"][k].append(flat(r[k]["p"], h["p"]))
            if i == 0 or r["n"] != rows[i - 1]["n"] + 1:
                continue
            q = rows[i - 1]
            if play and q["lt"] and not r["lt"] and h["st"] == 2:      # (Skater.State.SHOOT: it left)
                out["blade"][k].append(flat(r[k]["b"], h["b"]))
            step = (r[k]["p"][0] - q[k]["p"][0], r[k]["p"][1] - q[k]["p"][1])
            mirror = flat(r["before"]["p"], q["before"]["p"])
            if mirror < 1.0 and r["ph"] == 1 and q["ph"] == 1:
                out["jump"][k].append(flat(step, (r[k]["v"][0] / 60.0, r[k]["v"][1] / 60.0)))
            # from a stand: the stick pushed, nothing moving on either
            if play and r["mv"] != (0.0, 0.0) and q["mv"] == (0.0, 0.0) and max(
                    flat(q[x]["v"], (0, 0)) for x in ("drawn", "before")) < 0.05:
                for j in range(i, min(i + 60, len(rows))):
                    if flat(rows[j][k]["p"], q[k]["p"]) > 0.02:
                        out["react"][k].append(j - i + 1)
                        break
                if k == "drawn" and h["t"] - 1 in host:
                    for j in range(h["t"], h["t"] + 60):
                        if j in host and flat(host[j]["p"], host[h["t"] - 1]["p"]) > 0.02:
                            out["react"]["host"].append(j - h["t"] + 1)
                            break
        carried = carried + 1 if r["h"] == r["id"] and r["ph"] == 1 else 0
        if carried > 18 and r["gap"] >= 0.0:
            out["puck"].append(r["gap"])
    return out


MATCH = tuple("seek_%d" % n for n in (711, 712, 713, 714, 721, 722, 731, 732, 741, 742, 751, 752, 753))   # part K's games, by Steam id


def main():
    godot = find_godot()
    port = int(arg("port", "7795"))
    keep = arg("keep", "")
    out = keep or tempfile.mkdtemp(prefix="net_check_")
    os.makedirs(out, exist_ok=True)
    logs = dict((n, os.path.join(out, n + ".log")) for n in ("host", "client", "host_b", "client_b", "older", "newer", "build", "proto",
                                                             "host_c", "client_c", "host_d", "client_d", "client_e", "host_e", "client_f", "host_g", "client_g", "client_h", "client_i",
                                                             "host_i", "client_i2", "noise", "flood", "early", "silent",
                                                             "host_s", "client_s", "host_p", "client_p", "third_p", "fourth_p", "host_x", "one_x", "two_x", "host_y", "one_y",
                                                             "host_j", "client_j", "again_j", "other_j", "host_k", "client_k", "again_k", "host_l", "client_l") + MATCH)
    common = ["--bind=127.0.0.1", "--port=%d" % port]
    day = datetime.date.today().isoformat()

    def stamp(number, digit, rules):
        """The flag to pose as an exported game (#350): its build_stamp.txt. rules "same": the checkout's own."""
        return "--net-stamp=%d %s %s %s" % (number, digit * 40, day, rules)

    t0 = time.time()
    results = []
    only_rejoin = "--rejoin" in sys.argv   # just part F (about a minute and a half)

    def check(name, ok, detail):
        results.append(ok)
        print("%s  %-10s %s" % ("PASS" if ok else "FAIL", name, detail))

    # --- F: a line that drops, and a game started again (#529) ---
    def rejoin():
        host_g = launch(godot, ["--host", "--start-when=1", "--net-test", "--quit-after=115"] + common, logs["host_g"])
        wait_for(logs["host_g"], "hosting on port", 30)
        me = ["--join=127.0.0.1", "--humans=1", "--net-test", "--net-who=somebody"]
        client_g = launch(godot, me + ["--drop-after=5,11", "--quit-after=45"] + common, logs["client_g"])
        finish(client_g, 60)
        client_h = launch(godot, me + ["--quit-after=12"] + common, logs["client_h"])
        finish(client_h, 30)
        client_i = launch(godot, ["--join=127.0.0.1", "--humans=1", "--net-test", "--net-who=another", "--quit-after=8"] + common,
                          logs["client_i"])
        finish(client_i, 30)
        finish(host_g, 90)
        HG, CG, CJ, CI = (lines(logs[n], t) for n, t in (("host_g", "H"), ("client_g", "C"), ("client_h", "C"), ("client_i", "C")))
        mine = lambda ls: [m.group(1) for m in find_all(ls, r"match 1 start at tick \d+, my skaters \[([\d, ]*)\]")]
        first = find(HG, r"skater (\d+) <- net\d+:fake0 \((P\d)")
        sid = first.group(1) if first else "?"
        tag = first.group(2) if first else "?"
        again = [(m.group(1), m.group(2)) for m in find_all(HG, r"skater (\d+) <- net\d+:fake0 again \((P\d)\)")]
        back = len(find_all(since(HG, " again ("), r"skater %s back to its player" % sid))
        check("line drops", find(CG, "dropped: trying to get back") is not None and mine(CG) == [sid, sid] and again[:1] == [(sid, tag)],
              "skater %s (%s): the line was dead for 11 s; the client got back in by itself, its skaters %s, on the host %s"
              % (sid, tag, mine(CG), again[:1]))
        check("back in", mine(CJ) == [sid] and again == [(sid, tag)] * 2 and back >= 2,
              "the game started again gets %s; given back %s; played by its person again %d times" % (mine(CJ), again, back))
        check("stranger", mine(CI) == [""], "somebody else watches: skaters %s" % mine(CI))

    # --- G: through Steam (#532): its stand-in, the two games finding each other in a folder ---
    def steam():
        there = os.path.join(out, "steam")
        shutil.rmtree(there, ignore_errors=True)
        os.makedirs(there)
        host_s = launch(godot, ["--host", "--start-when=1", "--net-test", "--quit-after=55", "--steam-fake=%s,701,Sean" % there]
                        + common, logs["host_s"])
        wait_for(logs["host_s"], "hosting on port", 30)
        client_s = launch(godot, ["--humans=1", "--net-test", "--drop-after=5,11", "--quit-after=40", "--steam-fake=%s,702,Max" % there],
                          logs["client_s"])
        lobby, end = "", time.time() + 30
        while time.time() < end and not (lobby and os.path.exists(os.path.join(there, "p_702"))):
            for f in os.listdir(there):
                if f.startswith("l_"):
                    lobby = f[2:]
            time.sleep(0.3)
        time.sleep(1.0)   # (the lobby's data is in)
        with open(os.path.join(there, "tmp_test"), "w") as f:
            f.write('{"sig": "join_requested", "args": [%s, 701]}' % (lobby or 0))
        os.replace(os.path.join(there, "tmp_test"), os.path.join(there, "e_702_0_1"))
        finish(client_s, 80)
        finish(host_s, 80)
        HS, CS = lines(logs["host_s"], "H"), lines(logs["client_s"], "C")
        mine = [m.group(1) for m in find_all(CS, r"match 1 start at tick \d+, my skaters \[([\d, ]*)\]")]
        first = find(HS, r"skater (\d+) <- net\d+:fake0 \(P\d")
        sid = first.group(1) if first else "?"
        called = [find(ls, r"match 1 names (.*)") for ls in (HS, CS)]
        called = [m.group(1) if m else "-" for m in called]
        check("steam", find(HS, "connected through Steam") is not None and mine[:1] == [sid] and called[0] == called[1] == "%s Max" % sid
              and find(CS, r"welcome, id \d+, Sean") is not None,
              "came through Steam %s, plays skater %s (host: %s), names %s" % (find(HS, "connected through Steam") is not None, mine[:1], sid, called))
        again = find_all(HS, r"skater (\d+) <- net\d+:fake0 again")
        check("steam drops", find(CS, "dropped: trying to get back") is not None and mine == [sid, sid] and [m.group(1) for m in again] == [sid]
              and len(find_all(since(HS, " again ("), r"skater %s back to its player" % sid)) >= 1,
              "its skaters %s, given back on the host %s" % (mine, [m.group(1) for m in again]))

    # --- H: a party for RANKED (#542) ---
    def party():
        test = ["--humans=1", "--net-test", "--length=6", "--net-goal-at=3", "--party-size=2"] + common
        host_p = launch(godot, ["--party=unranked", "--host", "--quit-after=175"] + test, logs["host_p"])
        wait_for(logs["host_p"], "hosting on port", 60)
        # One who never readies up, so nothing starts until they go; the friend; and a fourth, who finds it full.
        third = launch(godot, ["--join=127.0.0.1", "--humans=1", "--quit-after=60"] + common, logs["third_p"])
        wait_for(logs["host_p"], "P2 ", 60)
        client_p = launch(godot, ["--join=127.0.0.1", "--quit-after=175"] + test, logs["client_p"])
        wait_for(logs["host_p"], "P3 ", 60)
        fourth = launch(godot, ["--join=127.0.0.1", "--humans=1", "--quit-after=8"] + common, logs["fourth_p"])
        finish(fourth, 60)
        early = "match 1" in open(logs["host_p"], encoding="utf-8", errors="replace").read()
        finish(third, 90)
        finish(host_p, 175)
        time.sleep(2)
        HP, CP = lines(logs["host_p"], "H"), lines(logs["client_p"], "C")
        said = [[m.group(1) for m in find_all(ls, r"party (unranked: .*)")] for ls in (HP, CP)]
        # (Whatever they chose: on the first side of the same line-up on both PCs.)
        theirs = re.findall(r"P\d (\w+) ready", ([x for x in said[0] if x.count(" ready") == 2] or [""])[0])
        first = [[m.group(1).split(",") for m in find_all(ls, r"match 1 start.*? line-ups (\S+) v ")] for ls in (HP, CP)]
        again = [find_all(ls, r"together again: (.*)") for ls in (HP, CP)]
        check("party", not early and all(any("P3 " in x for x in y) for y in said) and len(theirs) == 2 and first[0] and first[0] == first[1]
              and all(r in first[0][0] for r in theirs) and not any("queued" in x for y in said for x in y) and any("party plays: 2 people, 0 of" in l for l in HP),
              "nobody can be looked for: START played at once, %s on one side (%s), the rest bots" % (" and ".join(theirs), first))
        check("party home", all(again) and all(", P" in a[0].group(1) for a in again), "after it: %s" % [a[0].group(1) if a else "-" for a in again])
        full = open(logs["fourth_p"], encoding="utf-8", errors="replace").read()
        check("party full", "That party is full" in full, "the fourth was told so" if "That party is full" in full else full[-300:])
        for p in (client_p, third, fourth):
            finish(p, 1)

    # --- L: a tournament between people (#563): three PCs, three teams of one, so one of them waits for the final ---
    def cup():
        test = ["--humans=1", "--net-test", "--length=14"] + common
        host_x = launch(godot, ["--host", "--cup=3,1", "--start-when=3", "--quit-after=200"] + test, logs["host_x"])
        wait_for(logs["host_x"], "hosting on port", 60)
        one = launch(godot, ["--join=127.0.0.1", "--net-who=one", "--quit-after=200"] + test, logs["one_x"])
        wait_for(logs["host_x"], r"Friend/", 60)
        two = launch(godot, ["--join=127.0.0.1", "--net-who=two", "--drop-after=6,13", "--quit-after=200"] + test, logs["two_x"])
        finish(host_x, 220)
        finish(one, 20)
        finish(two, 20)
        H, A, B = lines(logs["host_x"], "H"), lines(logs["one_x"], "C"), lines(logs["two_x"], "C")
        told = [[m.groups() for m in find_all(ls, r"cup: go (\S+), teams (\S+), order (\S+), results (.*)")] for ls in (H, A, B)]
        end = [t[-1] if t else None for t in told]
        played = end[0][3].split() if end[0] else []
        check("cup", all(end) and end[0][1:] == end[1][1:] == end[2][1:] and len(played) == 3 and "-" not in played and sum(x.endswith(":bye") for x in played) == 1,
              "three teams, two matches, the same results on every PC: %s" % [e and e[3] for e in end])
        mine = [[m.group(1) for m in find_all(ls, r"match \d+ start at tick \d+, my skaters \[([\d, ]*)\]")] for ls in (A, B)]
        check("cup people", all("" not in [x for x in y if x] and y for y in mine) and find(H, "bots play|Bot") is None and any("" in y for y in mine),
              "who isn't in a match watches it: skaters by match, %s and %s" % tuple(mine))
        outs = [m.groups() for m in find_all(H, r"cup: skater (\d+) (sits out|is on)")]
        check("cup drop", find(B, "dropped: trying to get back") is not None and find(H, r"skater \d+ <- net\d+:fake0 again") is not None and
              any(o[1] == "is on" for o in outs), "the line was dead for 13 s: %s; back on the same skater" % ", ".join(" ".join(o) for o in outs[4:6]))
        # with bots (#566): one person and one bot a team
        host_y = launch(godot, ["--host", "--cup=2,2,3", "--start-when=2", "--quit-after=120"] + test, logs["host_y"])
        wait_for(logs["host_y"], "hosting on port", 60)
        one = launch(godot, ["--join=127.0.0.1", "--net-who=one", "--quit-after=120"] + test, logs["one_y"])
        finish(host_y, 130)
        finish(one, 20)
        H, A = lines(logs["host_y"], "H"), lines(logs["one_y"], "C")
        told = [[m.groups() for m in find_all(ls, r"cup: go (\S+), teams (\S+), order (\S+), results (.*)")] for ls in (H, A)]
        end = [t[-1] if t else None for t in told]
        off = [m.group(1) for m in find_all(H, r"cup: skater (\d+) sits out")]
        check("cup bots", all(end) and end[0][1:] == end[1][1:] and end[0][1].count("bot/") == 2 and "-" not in end[0][3].split() and len(set(off)) == 2,
              "teams %s, off the ice %s, results %s" % (end[0] and end[0][1], off, [e and e[3] for e in end]))

    # --- I: PCs that don't behave (#547), and the notes in the play log (#548) ---
    def guard():
        there = os.path.join(out, "log_i")
        shutil.rmtree(there, ignore_errors=True)
        host_i = launch(godot, ["--host", "--start-when=1", "--length=45", "--net-test", "--quit-after=220", "--log-dir=" + there] + common, logs["host_i"])
        wait_for(logs["host_i"], "hosting on port", 30)
        friend = launch(godot, ["--join=127.0.0.1", "--humans=1", "--net-test", "--quit-after=220"] + common, logs["client_i2"])
        wait_for(logs["client_i2"], "match 1 start", 90)
        ways = ["noise", "flood", "early", "silent"]
        odd = [launch(godot, ["--port=%d" % port, "--way=" + w], logs[w], "res://tests/net_guard_client.gd") for w in ways]
        for p in odd:
            finish(p, 80)
        finish(host_i, 220)
        finish(friend, 30)
        HI, CI = lines(logs["host_i"], "H"), lines(logs["client_i2"], "C")
        said = []
        for w in ways:
            m = re.search(r"guard: \w+: (.*)", open(logs[w], encoding="utf-8", errors="replace").read())
            said.append(m.group(1) if m else "nothing said")
        dropped = len(find_all(HI, r"dropped peer \d+: "))
        final = [positions(ls) for ls in (HI, CI)]
        last = [(max(p), p[max(p)][3]) if p else None for p in final]
        check("guard", all("hung up on" in s for s in said) and dropped == 3 and last[0] is not None and last[0][1] == (last[1] or [0, 0])[1]
              and final[1][max(final[1])][0] == 3 and find(CI, "dropped: trying") is None,
              "%s; %d hung up on for what they sent; the match at its end: host %s, the friend %s" % (
                  "; ".join("%s: %s" % x for x in zip(ways, said)), dropped, last[0], last[1]))
        files = [os.path.join(d, f) for d, _, fs in os.walk(there) for f in fs if f == "log.jsonl"]
        got = []
        for f in files:
            with open(f, encoding="utf-8") as h:
                got += [json.loads(l) for l in h if '"fair"' in l]
        told = subprocess.run([sys.executable, os.path.join(ROOT, "tools", "session_report.py")] + files[:1], capture_output=True, text=True).stdout
        people = [d for d in got if "draws" in d]
        check("fair notes", len(people) == 1 and len([d for d in got if "messages" in d.get("flags", {})]) == dropped and "FAIR PLAY" in told
              and not files[1:], "%s; in the report: %s" % (people, [l.strip()[:90] for l in told.splitlines() if ">>" in l]))

    # --- K: UNRANKED's parties find each other (#553), over Steam's stand-in ---
    def match():
        there = os.path.join(out, "seek")
        shutil.rmtree(there, ignore_errors=True)
        os.makedirs(there)
        names = {711: "Ann", 712: "Abe", 713: "Bo", 714: "Bea"}

        def seek(who, k, args, fill=30):
            return launch(godot, ["--humans=1", "--net-test", "--length=6", "--net-goal-at=3", "--party-fill=%d" % fill, "--quit-after=230", "--bind=127.0.0.1",
                                  "--port=%d" % (port + 1 + k), "--steam-fake=%s,%d,%s" % (there, who, names.get(who, "N%d" % who))] + args, logs["seek_%d" % who])

        def said(who):
            with open(logs["seek_%d" % who], encoding="utf-8", errors="replace") as f:
                return f.read()

        def states(who):
            return re.findall(r"seek ([A-Z]+)$", said(who), re.M)

        def played(who):
            """The names in its first match, {skater: name}."""
            m = re.search(r"match 1 names (.*)", said(who))
            return dict((int(x.split(" ", 1)[0]), x.split(" ", 1)[1]) for x in m.group(1).strip().split(", ")) if m else {}

        def over(who, words):
            return words in said(who)

        # Two parties of two, four PCs. One of the second party leaves the queue on the way, so all go back and look again; then
        # the match, and each party in its own lobby after it.
        # (They wait longer for each other than players do: one of these PCs may take long to load.)
        pairs = ["--party=unranked", "--host", "--party-size=2"]
        games = [seek(711, 0, pairs, 45), seek(713, 2, pairs, 45)]
        for who in (711, 713):
            wait_for(logs["seek_%d" % who], "hosting on port", 60)
        games.append(seek(712, 1, ["--join=steam:711", "--party-size=2"]))
        wait_for(logs["seek_711"], "seek LOOKING", 90)   # (it has waited longest then: it hosts)
        games.append(seek(714, 3, ["--join=steam:713", "--party-size=2", "--party-cancel=going"]))
        for p in games:
            finish(p, 240)
        four = (711, 712, 713, 714)
        who = [played(w) for w in four]
        sides = sorted(sorted(n for k, n in who[0].items() if k // 3 == t) for t in (0, 1))
        check("match", all(w == who[0] for w in who) and sides == [["Abe", "Ann"], ["Bea", "Bo"]],
              "two parties of two on four PCs: %s, the same on all: %s" % (who[0], all(w == who[0] for w in who)))
        home = [re.search(r"together again: (.*)", said(w)) for w in four]
        check("match home", all(home) and all("P2 " in m.group(1) for m in home) and all("test: final score shown" in said(w) for w in four),
              "after it each party is in its own lobby: %s" % [m.group(1).strip() if m else "-" for m in home])
        seen = states(714)
        turned = [w for w in (711, 712, 713, 714) if over(w, "test: B while going")]
        check("match cancel", turned == [714] and states(714)[:3] == ["GOING", "HOME", "OFF"] and "PLAYING" in states(714),
              "one PC's B on the way: its party went %s and %s" % (states(713), seen))

        # Nobody there, and one whose game is another version.
        games = [seek(721, 0, ["--party=unranked", "--party-size=1"], 12), seek(722, 1, ["--party=unranked", "--party-size=1", "--net-proto=99"], 12)]
        for p in games:
            finish(p, 240)
        check("nobody", all(over(w, "nobody found, bots") and states(w)[:2] == ["LOOKING", "OFF"] and over(w, "party plays: 1 people, 0 of") and over(w, "together again") for w in (721, 722)),
              "two versions looking at once never meet (%s, %s): each plays with bots" % (states(721), states(722)))

        # B while looking and while the others come in (the host, two people on one PC), and on the way there.
        games = [seek(731, 0, ["--party=unranked", "--humans=2", "--party-size=2", "--party-cancel=looking,gather"]),
                 seek(732, 1, ["--party=unranked", "--party-size=1", "--party-cancel=going"])]
        for p in games:
            finish(p, 240)
        cancels = [re.findall(r"test: B while (\w+)", said(w)) for w in (731, 732)]
        check("cancels", cancels == [["looking", "gather"], ["going"]] and played(731) == played(732) and len(played(731)) == 3
              and all(over(w, "together again") for w in (731, 732)),
              "B while %s; the host's PC went %s, the other %s; then the match: %s" % (cancels, states(731), states(732), played(731)))

        # A host gone as the others come; a leader gone while its party is on the way.
        games = [seek(741, 0, ["--party=unranked", "--humans=2", "--party-size=2", "--party-vanish=gather"]), seek(742, 1, ["--party=unranked", "--party-size=1"])]
        wait_for(logs["seek_742"], "seek GOING", 60)
        finish(games[0], 60)
        for f in os.listdir(there):   # (Steam takes a while too, then it's gone)
            if f.startswith(("l_741", "p_741")):
                os.remove(os.path.join(there, f))
        finish(games[1], 240)
        check("host gone", over(741, "test: gone") and "HOME" in states(742) and over(742, "nobody found, bots") and over(742, "party plays: 1 people, 0 of"),
              "it went %s: with bots in the end" % states(742))
        games = [seek(752, 1, pairs + ["--party-vanish=going"])]
        wait_for(logs["seek_752"], "hosting on port", 60)
        games.append(seek(751, 0, ["--party=unranked", "--humans=2", "--party-size=2"]))
        wait_for(logs["seek_751"], "seek LOOKING", 60)
        games.append(seek(753, 2, ["--join=steam:752", "--party-size=2"]))
        for p in games:
            finish(p, 240)
        check("leader gone", over(752, "test: gone") and over(753, "the party is gone") and "PLAYING" not in states(753) and over(753, "mode MENU"),
              "their friend's PC went %s and is on its menu; the host's %s" % (states(753), states(751)))

    if "--match" in sys.argv:
        logs = dict((n, logs[n]) for n in MATCH)
        match()
        bad = [l.strip() for p in logs.values() for l in open(p, encoding="utf-8", errors="replace") if "SCRIPT ERROR" in l or l.startswith("ERROR")]
        check("errors", not bad, "none" if not bad else "%d, the first: %s" % (len(bad), bad[0]))
        print("net_check --match: %d of %d passed in %.0f s (logs in %s)" % (sum(results), len(results), time.time() - t0, out))
        return 0 if all(results) else 1

    # --- J: a PC the host removes, and a blocked one (#551) ---
    def people():
        said = lambda n: open(logs[n], encoding="utf-8", errors="replace").read()
        me = ["--join=127.0.0.1", "--humans=1", "--net-test", "--net-who=somebody"]
        host_j = launch(godot, ["--host", "--start-when=1", "--net-test", "--net-remove-at=12", "--quit-after=100"] + common, logs["host_j"])
        wait_for(logs["host_j"], "hosting on port", 60)
        finish(launch(godot, me + ["--quit-after=60"] + common, logs["client_j"]), 90)
        finish(launch(godot, me + ["--quit-after=20"] + common, logs["again_j"]), 60)
        finish(launch(godot, ["--join=127.0.0.1", "--humans=1", "--net-test", "--net-who=another", "--quit-after=12"] + common, logs["other_j"]), 60)
        finish(host_j, 120)
        H, C = lines(logs["host_j"], "H"), lines(logs["client_j"], "C")
        first = find(H, r"skater (\d+) <- net(\d+):fake0")
        sid, peer = first.groups() if first else ("?", "?")
        check("removed", find(H, "peer %s is removed" % peer) is not None and find(H, r"peer %s left: skaters \[%s\] -> bot" % (peer, sid)) is not None
              and find(C, "match 1 start") is not None and "The host removed you from this game." in said("client_j") and "trying to get back" not in said("client_j"),
              "skater %s was peer %s's; the friend's game: %s" % (sid, peer, (find(lines(logs["client_j"], "C"), "lost: (.*)") or [None, "nothing"])[1]))
        check("stays out", "The host removed you from this game, so" in said("again_j") and "welcome" not in said("again_j") and find(H, "again \\(P") is None
              and "welcome" in said("other_j"), "started again: %s; somebody else in: %s" % ("turned away" if "welcome" not in said("again_j") else "got in", "welcome" in said("other_j")))
        host_k = launch(godot, ["--party=ranked", "--host", "--humans=1", "--net-test", "--net-remove-at=8", "--quit-after=60"] + common, logs["host_k"])
        wait_for(logs["host_k"], "hosting on port", 60)
        finish(launch(godot, me + ["--quit-after=40"] + common, logs["client_k"]), 70)
        finish(launch(godot, me + ["--quit-after=15"] + common, logs["again_k"]), 50)
        finish(host_k, 90)
        party = [m.group(1) for m in find_all(lines(logs["host_k"], "H"), r"party (ranked: .*)")]
        check("removed 2", any("P2 " in s for s in party) and "P2 " not in party[-1] and "The host removed you from this game." in said("client_k")
              and "The host removed you from this game, so" in said("again_k"), "the party at the end: %s" % party[-1:])
        there = os.path.join(out, "steam_l")
        shutil.rmtree(there, ignore_errors=True)
        os.makedirs(there)
        host_l = launch(godot, ["--host", "--net-test", "--net-block=704", "--quit-after=45", "--steam-fake=%s,703,Sean" % there] + common, logs["host_l"])
        wait_for(logs["host_l"], "hosting on port", 60)
        client_l = launch(godot, ["--join=steam:703", "--humans=1", "--net-test", "--quit-after=30", "--steam-fake=%s,704,Max" % there], logs["client_l"])
        finish(client_l, 60)
        finish(host_l, 60)
        check("blocked", "connected through Steam" in said("host_l") and "That game isn't open to you." in said("client_l") and "welcome" not in said("client_l"),
              "through Steam %s; told: %s" % ("connected through Steam" in said("host_l"), (find(lines(logs["client_l"], "C") + lines(logs["client_l"], "-"), "failed: (.*)") or [None, "nothing"])[1]))

    if "--people" in sys.argv:
        logs = dict((n, logs[n]) for n in ("host_j", "client_j", "again_j", "other_j", "host_k", "client_k", "again_k", "host_l", "client_l"))
        people()
        bad = [l.strip() for p in logs.values() for l in open(p, encoding="utf-8", errors="replace") if "SCRIPT ERROR" in l or l.startswith("ERROR")]
        check("errors", not bad, "none" if not bad else "%d, the first: %s" % (len(bad), bad[0]))
        print("net_check --people: %d of %d passed in %.0f s (logs in %s)" % (sum(results), len(results), time.time() - t0, out))
        return 0 if all(results) else 1

    if "--cup" in sys.argv:
        logs = dict((n, logs[n]) for n in ("host_x", "one_x", "two_x", "host_y", "one_y"))
        cup()
        bad = [l.strip() for p in logs.values() for l in open(p, encoding="utf-8", errors="replace") if "SCRIPT ERROR" in l or l.startswith("ERROR")]
        check("errors", not bad, "none" if not bad else "%d, the first: %s" % (len(bad), bad[0]))
        print("net_check --cup: %d of %d passed in %.0f s (logs in %s)" % (sum(results), len(results), time.time() - t0, out))
        return 0 if all(results) else 1

    if "--guard" in sys.argv:
        logs = dict((n, logs[n]) for n in ("host_i", "client_i2", "noise", "flood", "early", "silent"))
        guard()
        bad = [l.strip() for p in logs.values() for l in open(p, encoding="utf-8", errors="replace") if "SCRIPT ERROR" in l or l.startswith("ERROR")]
        check("errors", not bad, "none" if not bad else "%d, the first: %s" % (len(bad), bad[0]))
        print("net_check --guard: %d of %d passed in %.0f s (logs in %s)" % (sum(results), len(results), time.time() - t0, out))
        return 0 if all(results) else 1

    if "--party" in sys.argv:
        logs = dict((n, logs[n]) for n in ("host_p", "client_p", "third_p", "fourth_p"))
        party()
        bad = [l.strip() for p in logs.values() for l in open(p, encoding="utf-8", errors="replace") if "SCRIPT ERROR" in l or l.startswith("ERROR")]
        check("errors", not bad, "none" if not bad else "%d, the first: %s" % (len(bad), bad[0]))
        print("net_check --party: %d of %d passed in %.0f s (logs in %s)" % (sum(results), len(results), time.time() - t0, out))
        return 0 if all(results) else 1

    if "--steam" in sys.argv:
        logs = dict((n, logs[n]) for n in ("host_s", "client_s"))
        steam()
        bad = [l.strip() for p in logs.values() for l in open(p, encoding="utf-8", errors="replace") if "SCRIPT ERROR" in l or l.startswith("ERROR")]
        check("errors", not bad, "none" if not bad else "%d, the first: %s" % (len(bad), bad[0]))
        print("net_check --steam: %d of %d passed in %.0f s (logs in %s)" % (sum(results), len(results), time.time() - t0, out))
        return 0 if all(results) else 1

    if only_rejoin:
        logs = dict((n, logs[n]) for n in ("host_g", "client_g", "client_h", "client_i"))
        rejoin()
        bad = [l.strip() for p in logs.values() for l in open(p, encoding="utf-8", errors="replace") if "SCRIPT ERROR" in l or l.startswith("ERROR")]
        check("errors", not bad, "none" if not bad else "%d, the first: %s" % (len(bad), bad[0]))
        print("net_check --rejoin: %d of %d passed in %.0f s (logs in %s)" % (sum(results), len(results), time.time() - t0, out))
        return 0 if all(results) else 1

    # --- A: a whole match ---
    host = launch(godot, ["--host", "--start-when=1", "--length=30", "--net-test", "--net-goal-at=8", "--arena=elven", "--ice=lake", "--difficulty=easy",
                          "--icing", "--offside", "--bot-classes=" + BOT_ASK, "--quit-after=%d" % (LIMIT - 20)] + common, logs["host"])
    wait_for(logs["host"], "hosting on port", 30)
    client = launch(godot, ["--join=127.0.0.1", "--humans=1", "--net-test", "--net-hand=left",
                            "--quit-after=%d" % (LIMIT - 20)] + common, logs["client"])
    wait_for(logs["client"], "match 1 start", 30)
    socks = sockets(family(host.pid) + family(client.pid))
    finish(host, LIMIT)
    finish(client, 60)

    H, C = lines(logs["host"], "H"), lines(logs["client"], "C")
    hp, cp = positions(H), positions(C)

    # local
    if socks is None:
        check("local", True, "not Windows (or no netstat): not checked")
    else:
        check("local", len(socks) >= 2 and all(s.startswith("127.0.0.1:") for s in socks),
              "the two games' sockets: %s" % (", ".join(socks) or "none found"))

    # connects
    welcome = find(C, r"welcome, id (\d+)")
    my_id = welcome.group(1) if welcome else "?"
    host_ok = find(H, r"peer %s ok" % my_id)
    check("connects", welcome is not None and host_ok is not None,
          "client got in as peer %s" % my_id if welcome else "no welcome on the client")

    # card
    mine = [int(x) for l in H for x in re.findall(r"skater (\d+) <- net%s:fake0" % my_id, l)]
    cmine = find(C, r"match 1 start at tick \d+, my skaters \[([\d, ]*)\]")
    cl = [int(x) for x in cmine.group(1).split(",")] if cmine and cmine.group(1).strip() else []
    hl = find(H, r"match 1 start.*? line-ups (\S+ v \S+), factions (\S+)")
    cl2 = find(C, r"match 1 start at tick \d+, my skaters \[[\d, ]*\], line-ups (\S+ v \S+), factions (\S+)")
    check("card", len(mine) == 1 and mine == cl and hl is not None and cl2 is not None and hl.groups() == cl2.groups(),
          "host: skater %s plays for the client; client: its skaters %s; line-ups and factions host %s, client %s"
          % (mine, cl, hl.groups() if hl else "-", cl2.groups() if cl2 else "-"))

    # hand (#44): the client's person took their card having picked left
    sid = mine[0] if len(mine) == 1 else -1
    picked = find(H, r"skater %d <- net%s:fake0 \([^,]*, (\w+), shoots (\w+)\)" % (sid, my_id))
    hh = find(H, r"match 1 hands (\S+ v \S+)")
    ch = find(C, r"match 1 built with hands (\S+ v \S+)")
    letters = (hh.group(1).replace(" v ", "") if hh else "")
    usual = "R" if (sid % 3) % 2 == 0 else "L"
    # ... and at the final score the client's mirror has the host's sides (the snapshots carry Skater.stick_side), the
    # same as at the start: nobody changes hands in a match, dekes included
    hend = find(H, r"test: final score shown: \d+-\d+; hands (\S+ v \S+)")
    cend = find(C, r"test: final score shown: \d+-\d+; hands (\S+ v \S+)")
    check("hand", sid >= 0 and picked is not None and picked.group(2) == "left" and len(letters) == 6
          and letters[sid] == "L" and ch is not None and ch.group(1) == hh.group(1) and hend is not None
          and cend is not None and hend.group(1) == cend.group(1) and hend.group(1) == hh.group(1),
          "the client's %s (skater %d, usually %s) shoots %s on the host; all six at the start: host %s, client built "
          "%s; at the final score: host %s, client %s"
          % (picked.group(1) if picked else "?", sid, "right" if usual == "R" else "left",
             picked.group(2) if picked else "?", hh.group(1) if hh else "-", ch.group(1) if ch else "-",
             hend.group(1) if hend else "-", cend.group(1) if cend else "-"))

    # arena (#51): the host's arena reaches the client with LOBBY (its join screen) and START (its match)
    ha = find(H, r"match 1 start, .*, arena (\w+),")
    ca = find(C, r"match 1 start at tick .*, arena (\w+),")
    ls_arena = [m.group(1) for m in find_all(C, r"lobby: \d+ joined, arena (\w+)")]
    check("arena", ha is not None and ca is not None and ha.group(1) == "elven" and ca.group(1) == "elven"
          and len(ls_arena) > 0 and set(ls_arena) == {"elven"},
          "host's match in the %s; client's join screen (%d updates) in the %s, its match built in the %s"
          % (ha.group(1) if ha else "-", len(ls_arena), "/".join(sorted(set(ls_arena))) or "-",
             ca.group(1) if ca else "-"))
    # ice (#185): the host plays on the frozen lake (--ice=lake), the client was left on its Classic: LOBBY and START
    # carry the host's, and the client's join screen and match lay it down
    hi = find(H, r"match 1 start, .*, ice (\w+),")
    ci = find(C, r"match 1 start at tick .*, ice (\w+),")
    ls_ice = [m.group(1) for m in find_all(C, r"lobby: \d+ joined, arena \w+, ice (\w+)")]
    check("ice", hi is not None and ci is not None and hi.group(1) == "lake" and ci.group(1) == "lake"
          and len(ls_ice) > 0 and ls_ice[-1] == "lake",
          "host's match on %s; client's join screen (%d updates) %s, its match on %s"
          % (hi.group(1) if hi else "-", len(ls_ice), "/".join(sorted(set(ls_ice))) or "-", ci.group(1) if ci else "-"))
    # difficulty (#271): the host plays its bots on Easy (--difficulty=easy), the client was left on Expert: LOBBY and
    # START carry the host's, and the client's join screen and match have it
    hd = find(H, r"match 1 start, .*, difficulty (\w+),")
    cd = find(C, r"match 1 start at tick .*, difficulty (\w+),")
    ls_dif = [m.group(1) for m in find_all(C, r"lobby: \d+ joined, .*, difficulty (\w+),")]
    check("difficulty", hd is not None and cd is not None and hd.group(1) == "easy" and cd.group(1) == "easy"
          and len(ls_dif) > 0 and set(ls_dif) == {"easy"},
          "host's match with %s bots; client's join screen (%d updates) %s, its match built with %s"
          % (hd.group(1) if hd else "-", len(ls_dif), "/".join(sorted(set(ls_dif))) or "-", cd.group(1) if cd else "-"))
    # bots (#200): the host's bot picks reach the client's join screen (LOBBY), and the match (START) has them, spot by
    # spot (#251): team 0 the client's person as the Barbarian (the first spot, "auto") and two Rangers, team 1 a Ranger,
    # a Rogue and, for the hidden Dangler asked for (#242), the usual line-up's class for that spot, a Rogue
    ls_bots = [m.group(1) for m in find_all(C, r"lobby: \d+ joined, arena \w+, ice \w+, difficulty \w+, bots (\S+)")]
    want = [["heavy", "ranger", "ranger"], ["ranger", "rogue", "rogue"]]
    got_h = [x.split(",") for x in hl.group(1).split(" v ")] if hl else []
    got_c = [x.split(",") for x in cl2.group(1).split(" v ")] if cl2 else []
    check("bots", len(ls_bots) > 0 and set(ls_bots) == {BOT_PICKS} and got_h == want and got_c == want,
          "client's join screen (%d updates): %s; match line-ups host %s, client %s"
          % (len(ls_bots), "/".join(sorted(set(ls_bots))) or "-", hl.group(1) if hl else "-",
             cl2.group(1) if cl2 else "-"))
    # rules (#107): the host plays with icing and offside on (--icing --offside), the client has both off: START carries
    # the host's, and the client's match is built with them
    hr = find(H, r"match 1 start, .*, rules ([\w+]+),")
    cr = find(C, r"match 1 start at tick .*, rules ([\w+]+)")
    check("rules", hr is not None and cr is not None and hr.group(1) == "icing+offside" and cr.group(1) == "icing+offside",
          "host's match plays by %s, the client's by %s" % (hr.group(1) if hr else "-", cr.group(1) if cr else "-"))
    # pass btn (#86): the client holds A just after its test sprint; the flag reaches the host, whose match has that
    # skater kneel to block (#154: it's away from the puck) within a few ticks of the sprint's end
    tm = find(C, r"test: skater (\d+) sprints to its own end \(z [+-]\d\), host ticks \d+ to (\d+)")
    calls = [(int(m.group(1)), int(m.group(2))) for m in find_all(H, r"event kneel at host tick (\d+): .*\"who\": (\d+)")]
    calls = [(w, t) for t, w in calls]
    near = [t for w, t in calls if tm and w == int(tm.group(1)) and int(tm.group(2)) < t <= int(tm.group(2)) + 20]
    check("pass btn", len(near) >= 1, "skater %s's kneels on the host: %s (the sprint ended at host tick %s)" % (
        tm.group(1) if tm else "?", ", ".join("tick %d" % t for w, t in calls if tm and w == int(tm.group(1))) or "none",
        tm.group(2) if tm else "?"))

    # input
    test = find(C, r"test: skater (\d+) sprints to its own end \(z ([+-]\d)\), host ticks (\d+) to (\d+)")
    if test:
        sid, zdir, t_from, t_to = int(test.group(1)), int(test.group(2)), int(test.group(3)), int(test.group(4))
        before = [k for k in sorted(hp) if k <= t_from]
        after = [k for k in sorted(hp) if t_to <= k <= t_to + 30]
        if before and after:
            z0, z1 = hp[before[-1]][1][sid][2], hp[after[-1]][1][sid][2]
            moved = (z1 - z0) * zdir
            check("input", moved > SPRINT_MIN, "skater %d went %.1f m toward its own end on the host (host ticks %d to "
                  "%d, z %.2f -> %.2f)" % (sid, moved, before[-1], after[-1], z0, z1))
        else:
            check("input", False, "no host positions around ticks %d to %d" % (t_from, t_to))
    else:
        check("input", False, "the client never started its test sprint")

    # mirror
    both = sorted(set(hp) & set(cp))
    worst, where, other = 0.0, None, 0
    for k in both:
        for i in range(8):
            d = far(hp[k][1][i], cp[k][1][i])
            if d > worst:
                worst, where = d, "skater %d at host tick %d" % (i, k)
        d = far(hp[k][2], cp[k][2])
        if d > worst:
            worst, where = d, "the puck at host tick %d" % k
        if hp[k][3] != cp[k][3] or hp[k][0] != cp[k][0] or abs(hp[k][4] - cp[k][4]) > 0.011:
            other += 1
    check("mirror", len(both) >= 100 and worst <= TOL and other == 0,
          "%d host ticks compared, furthest apart %.3f m (%s), %d with another score, phase or clock"
          % (len(both), worst, where or "-", other))

    # goal
    hg = [(int(m.group(1)), m.group(2)) for m in find_all(H, r"event goal at host tick (\d+): .*\"team\": (\d)")]
    cg = [(int(m.group(1)), m.group(2)) for m in find_all(C, r"event goal at host tick (\d+): .*\"team\": (\d)")]
    check("goal", len(hg) >= 1 and cg == hg, "host goals (tick, team) %s, client goals %s" % (hg, cg))

    # replay (#89)
    rs = r"test: replay start at ([\d.]+) s into the goal's pause, score (\d+)-(\d+), hold ([\d.]+)"
    re_ = r"test: replay end \((\w+)\)"
    hrs, crs = find_all(H, rs), find_all(C, rs)
    hre, cre = [m.group(1) for m in find_all(H, re_)], [m.group(1) for m in find_all(C, re_)]
    holds = [float(m.group(4)) for m in hrs]   # (each goal's own: a slide is shown longer than the knee, #436)
    pauses, gaps, seen_c = [], 0, 0
    for g, _ in hg:
        ks = sorted(k for k in hp if k >= g and hp[k][0] == 2)   # GOAL (Match.Phase)
        run = ks[:1]
        for k in ks[1:]:
            if k != run[-1] + 10:
                break   # (this goal's pause only, not a later one's)
            run.append(k)
        if run:
            pauses.append((run[-1] - g + 10) / 60.0)
            gaps += sum(1 for k in range(run[0], run[-1] + 1, 10) if k not in hp)
            seen_c += sum(1 for k in run if k in cp)
    want = [3.5 + h for h in holds]
    check("replay", len(hg) >= 1 and len(hrs) == len(crs) == len(hg) and hre == ["done"] * len(hg)
          and cre == ["done"] * len(hg) and min(holds) > 1.0 and len(pauses) == len(want)
          and all(abs(p - w) <= 0.25 for p, w in zip(pauses, want))
          and gaps == 0 and seen_c >= 0.9 * sum(int(p * 6) for p in pauses),
          "%d goals: replays started on the host %d, on the client %d; ended host %s, client %s; the host's pauses %s s "
          "(want %s), %d host ticks missing in them, the client mirrored %d of them"
          % (len(hg), len(hrs), len(crs), hre, cre, ", ".join("%.2f" % p for p in pauses),
             ", ".join("%.2f" % w for w in want), gaps, seen_c))

    # events
    hs, cs = find(H, r"smoke: .*"), find(C, r"smoke: .*")
    he, ce = events_of(hs.group(0) if hs else ""), events_of(cs.group(0) if cs else "")
    diff = sorted(k for k in set(he) | set(ce) if he.get(k, 0) != ce.get(k, 0))
    check("events", len(he) > 3 and not diff,
          "host %d events, client %d; %s" % (sum(he.values()), sum(ce.values()),
                                              "the same counts of every kind" if not diff else "different: " + ", ".join(
                                                  "%s %d v %d" % (k, he.get(k, 0), ce.get(k, 0)) for k in diff)))

    # final
    hover = find(H, r"event over at host tick (\d+)")
    cover = find(C, r"event over at host tick (\d+)")
    hk = int(hover.group(1)) if hover else -1
    fin_h, fin_c = hp.get(hk), cp.get(hk)
    same = fin_h is not None and fin_c is not None and fin_h[3] == fin_c[3] and fin_h[0] == fin_c[0] == 3 and \
        max([far(a, b) for a, b in zip(fin_h[1], fin_c[1])] + [far(fin_h[2], fin_c[2])]) <= TOL
    shown = find(C, r"test: final score shown: (\d+)-(\d+)")
    check("final", hover is not None and cover is not None and cover.group(1) == hover.group(1) and same
          and shown is not None and (int(shown.group(1)), int(shown.group(2))) == fin_h[3],
          "over at host tick %s on the host, %s on the client; final score host %s, client %s; client's final screen %s"
          % (hover.group(1) if hover else "-", cover.group(1) if cover else "-", fin_h[3] if fin_h else "-",
             fin_c[3] if fin_c else "-", "-".join(shown.groups()) if shown else "never shown"))

    # the box score (#295)
    bx = r"test: final box score \[([-\d,]+)\]"
    bh, bc = find(H, bx), find(C, bx)
    mid = [(hp[k][5], cp[k][5]) for k in hp if k in cp]
    off = sum(1 for a, b in mid if a != b)
    check("box", bh is not None and bc is not None and bh.group(1) == bc.group(1)
          and any(int(v) for v in bh.group(1).split(",")) and mid and off == 0,
          "final box score host %s, client %s; %d of %d host ticks on the way differ"
          % (bh.group(1) if bh else "never shown", "the same" if bh and bc and bh.group(1) == bc.group(1) else
             bc.group(1) if bc else "never shown", off, len(mid)))

    # host quit
    told = find(C, r"lost: (.*)")
    menu = find(C, r"smoke: mode MENU")
    check("host quit", told is not None and "host closed" in told.group(1) and menu is not None,
          'the host closed its game: the client is back on its menu (%s), told "%s"'
          % ("yes" if menu else "no", told.group(1) if told else "-"))

    # --- B: leaving mid-match, then other builds ---
    host_b = launch(godot, ["--host", "--start-when=1", "--net-test", "--quit-after=110", "--factions=greenskins,realm",
                            "--bot-classes=auto,rogue,auto/auto,auto,auto", "--announcer=elvish"] + common, logs["host_b"])
    wait_for(logs["host_b"], "hosting on port", 30)
    client_b = launch(godot, ["--join=127.0.0.1", "--humans=1", "--net-test", "--net-draw", "--leave-after=10", "--quit-after=60",
                                                    "--net-skin=greenskins_rogue:greenskins_rogue", "--announcer=off",
                                                    stamp(1, "1", "same")] + common, logs["client_b"])
    finish(client_b, 70)
    for name, pose in [("older", stamp(1, "2", "0" * 12)), ("newer", stamp(999999, "3", "0" * 12)),
                       ("build", "--net-build=0000000"), ("proto", "--net-proto=99")]:
        finish(launch(godot, ["--join=127.0.0.1", pose, "--net-test", "--quit-after=20"] + common, logs[name]), 30)
    finish(host_b, 125)
    # --- C: a person in goal from the client (#103) ---
    host_c = launch(godot, ["--host", "--start-when=1", "--net-test", "--quit-after=30", stamp(999999, "4", "same")]
                    + common, logs["host_c"])
    wait_for(logs["host_c"], "hosting on port", 30)
    client_c = launch(godot, ["--join=127.0.0.1", "--humans=1", "--net-test", "--net-goalie", "--leave-after=8",
                              "--quit-after=40"] + common, logs["client_c"])
    finish(client_c, 50)
    finish(host_c, 60)
    # --- D: a tournament with two friends (#318) ---
    host_d = launch(godot, ["--host", "--tour", "--start-when=1", "--length=14", "--net-test", "--quit-after=110",
                            "--difficulty=hard"] + common,
                    logs["host_d"])
    wait_for(logs["host_d"], "hosting on port", 30)
    client_d = launch(godot, ["--join=127.0.0.1", "--humans=1", "--net-test", "--quit-after=110"] + common, logs["client_d"])
    wait_for(logs["host_d"], "match 1 start", 40)
    time.sleep(3)
    client_e = launch(godot, ["--join=127.0.0.1", "--humans=1", "--net-test", "--quit-after=110"] + common, logs["client_e"])
    finish(host_d, 120)
    finish(client_d, 30)
    finish(client_e, 30)
    # --- E: a client's own skater over a slow line (#448) ---
    slow = ["--net-test", "--net-own", "--net-lag=100,10,2", "--quit-after=110"]
    host_e = launch(godot, ["--host", "--start-when=1", "--length=40", "--net-feed=3"] + slow + common, logs["host_e"])
    wait_for(logs["host_e"], "hosting on port", 30)
    client_f = launch(godot, ["--join=127.0.0.1", "--humans=1"] + slow + common, logs["client_f"])
    finish(host_e, 130)
    finish(client_f, 30)
    if "--main" not in sys.argv:   # (--main, --rejoin, --steam, --party, --guard, --people and --match, each with its own --port: the whole check side by side)
        rejoin()
        steam()
        party()
        cup()
        guard()
        people()
        match()
    else:
        logs = dict((n, p) for n, p in logs.items() if os.path.exists(p))
    secs = time.time() - t0
    HB, CB = lines(logs["host_b"], "H"), lines(logs["client_b"], "C")

    # leave
    wb = find(CB, r"welcome, id (\d+)")
    bid = wb.group(1) if wb else "?"
    bmine = [int(x) for l in HB for x in re.findall(r"skater (\d+) <- net%s:fake0" % bid, l)]
    gone = find(HB, r"peer %s left: skaters \[([\d, ]*)\] -> bot" % bid)
    botted = [int(m.group(1)) for m in find_all(HB, r"skater (\d+) -> bot \(left\)")]
    after = positions(since(HB, "peer %s left" % bid))
    moved = []
    for sid in botted:
        path = [after[k][1][sid] for k in sorted(after)]
        moved.append(sum(far(p, q) for p, q in zip(path, path[1:])))
    back = find(since(HB, "peer %s left" % bid), r"skater \d+ back to its player")   # (before it left: a stall it came back from)
    check("leave", gone is not None and bmine and sorted(botted) == sorted(bmine) and moved and min(moved) > 1.0
          and back is None,
          "host: the client's skater %s -> bot when it left; afterwards it moved %s over %d host ticks"
          % (botted or bmine, ", ".join("%.1f m" % d for d in moved) or "-", len(after) * 10))

    # skins (#361): A, every PC the same eight; B, the client's pick reaching the host and START
    hs = find(H, r"match 1 skins (.+)$")
    cs = find(C, r"match 1 built with skins (.+)$")
    a_skins = re.split(r",| v | / ", hs.group(1).strip()) if hs else []
    hsb = find(HB, r"match 1 skins (.+)$")
    csb = find(CB, r"match 1 built with skins (.+)$")
    b_skins = re.split(r",| v | / ", hsb.group(1).strip()) if hsb else []
    default = a_skins[4] if len(a_skins) == 8 else "?"
    check("skins", hs is not None and cs is not None and hs.group(1).strip() == cs.group(1).strip() and len(a_skins) == 8
          and default in ("greenskins_rogue_lass", "greenskins_rogue") and hsb is not None and csb is not None
          and hsb.group(1).strip() == csb.group(1).strip() and len(b_skins) == 8 and b_skins[1] == "greenskins_rogue",
          "A: host %s, client built %s (the bot Rogue: %s, the default); B: the client's Rogue %s (picked: the cutpurse), "
          "host %s, client %s" % (hs.group(1).strip() if hs else "-", cs.group(1).strip() if cs else "-", default,
                                  b_skins[1] if len(b_skins) == 8 else "-", hsb.group(1).strip() if hsb else "-",
                                  csb.group(1).strip() if csb else "-"))

    # announcer (#428)
    an = [m.group(1) if m else "-" for m in (find(x, r"match 1 announcer (\w+)") for x in (H, C, HB, CB))]
    check("announcer", an == ["english", "english", "elvish", "elvish"],
          "A: host %s, client %s; B: host %s (picked Elvish), client %s (set to Off)" % tuple(an))

    # draw (#299)
    dh = [m.group(1) for m in find_all(HB, r"event draw at host tick \d+: (.*)")]
    dc = [m.group(1) for m in find_all(CB, r"event draw at host tick \d+: (.*)")]
    sticks = [m.group(1) for m in find_all(HB, r"draw stick of skater \d+: (\w+)")]
    first = dh[0] if dh else ""
    mine_won = bool(bmine) and re.search(r'"who": %d,' % bmine[0], first) is not None
    check("draw", bmine == [1] and len(dc) >= 1 and dh[:len(dc)] == dc and sticks[:1] == ["back"]
          and (not mine_won or '"way": "back"' in first),
          "the client's skater %s, its stick %s on the host; %d draws on the client, the same as the host's; the first %s: %s" % (
              bmine, sticks[:1], len(dc), "won by it" if mine_won else "lost to the bot", first))

    # export in, export host (#350): an exported game's stamp and the checkout, each way round
    CC0, HC0 = lines(logs["client_c"], "C"), lines(logs["host_c"], "H")
    posed = find(CB, r"joining .*, build (1111111 \(build 1, rules (\w{12})\))")
    let_in = find(HB, r"peer %s ok \(build (.*)\)$" % bid)
    here = find(HB, r"hosting on port .*, build (\w{7}) \(build \d+, rules (\w{12})\)")
    check("export in", wb is not None and posed is not None and let_in is not None and let_in.group(1) == posed.group(1)
          and here is not None and here.group(2) == posed.group(2) and here.group(1) != "1111111",
          "an exported game, %s, joined the checkout's, %s" % (let_in.group(1) if let_in else "-",
                                                              " rules ".join(here.groups()) if here else "-"))
    wc0 = find(CC0, r"welcome, id (\d+)")
    there = find(HC0, r"hosting on port .*, build (4444444) \(build 999999, rules (\w{12})\)")
    let_in = wc0 and find(HC0, r"peer %s ok \(build (\w{7}) \(build \d+, rules (\w{12})\)\)" % wc0.group(1))
    check("export host", there is not None and bool(let_in) and let_in.group(2) == there.group(2)
          and let_in.group(1) != "4444444", "the checkout's game, %s, joined an exported one, %s"
          % (" rules ".join(let_in.groups()) if let_in else "-", " rules ".join(there.groups()) if there else "-"))

    # older, newer, version, protocol: what each person is told, on both sides, and nobody turned away gets a skater
    turned = [(m.group(1), m.group(2)) for m in find_all(HB, r"turned away: here .*; there (.*)\. (Somebody couldn't join: .*)")]
    peers = [m.group(1) for m in find_all(HB, r"refused peer (\d+)")]
    for i, (name, log, says, host_says, there) in enumerate([
            ("older", "older", "Your game is older than the host's. Go back to the front menu and press UPDATE.",
             "their game is older than yours", "2222222"),
            ("newer", "newer", "The host's game is older than yours. Ask the host to", "your game is older than theirs", "3333333"),
            ("version", "build", "Your game and the host's are different versions.", "different versions", "0000000"),
            ("protocol", "proto", "The host's game is older than yours. Ask the host to", "your game is older than theirs",
             "online version 99")]):
        told = find(lines(logs[log], "C"), r"failed: (.*)")
        h = turned[i] if i < len(turned) else ("-", "-")
        got_in = i < len(peers) and find(HB, r"skater \d+ <- net%s:|peer %s ok" % (peers[i], peers[i]))
        check(name, told is not None and told.group(1).startswith(says) and host_says in h[1] and there in h[0]
              and i < len(peers) and not got_in,
              'it was told "%s", the host "%s"' % (told.group(1) if told else "nothing: not turned away", h[1]))

    # goalie (#103)
    HC, CC = lines(logs["host_c"], "H"), lines(logs["client_c"], "C")
    wc = find(CC, r"welcome, id (\d+)")
    cid = wc.group(1) if wc else "?"
    gmine = [int(x) for l in HC for x in re.findall(r"skater (\d+) <- net%s:fake0" % cid, l)]
    gsent = find(CC, r"test: goalie (\d+) starts the glove save")
    gid = gmine[0] if gmine else -1
    gsave = find(HC, r"event save_move .*\"who\": %d" % gid)
    gbot = find(HC, r"skater %d -> bot \(left\)" % gid)
    check("goalie", gmine == [7] and gsent is not None and int(gsent.group(1)) == gid and gsave is not None
          and gbot is not None,
          "host: goalie %s <- the client's person; its glove save sent %s, started on the host %s; the AI took it back "
          "when it left %s" % (gmine or "-", "yes" if gsent else "no", "yes" if gsave else "no", "yes" if gbot else "no"))

    # tour (#318)
    HD, CD, CE = lines(logs["host_d"], "H"), lines(logs["client_d"], "C"), lines(logs["client_e"], "C")
    ids = [w.group(1) if w else "?" for w in (find(x, r"welcome, id (\d+)") for x in (CD, CE))]
    second = find(HD, r"match 2 start, .*") and [l for l in HD if "match 2 start" in l][0]
    both = bool(second) and all(re.search(r"skater [12] <- net%s:fake0" % i, second) for i in ids)
    mine2 = [find(x, r"match 2 start at tick \d+, my skaters \[([12])\]") for x in (CD, CE)]
    # what each has of the run when the host has gone on to the second match
    runs = [find_all(x, r"tour: (round \d+, gold \d+, cards \S+),") for x in (HD, CD, CE)]
    last = [r[-1].group(1) if r else "-" for r in runs]
    check("tour", both and all(mine2) and len(set(last)) == 1 and last[0].startswith("round 1"),
          "second match: both friends play on the host %s, on their own PCs skaters %s; the run on the three PCs: %s"
          % ("yes" if both else "no", "/".join(m.group(1) if m else "-" for m in mine2), " | ".join(sorted(set(last)))))
    builds = [find_all(x, r"tour match: round 1, (.*)") for x in (HD, CD, CE)]
    builds = [b[0].group(1) if b else "-" for b in builds]
    bought = re.search(r"cards (\S+)", last[0])
    check("tour cards", bool(bought) and bought.group(1) != "[[],[],[]]" and len(set(builds)) == 1 and builds[0] != "-",
          "bought %s; the second match built %s" % (bought.group(1) if bought else "-",
                                                   "the same on all three" if len(set(builds)) == 1 else "differently"))

    # tour class (#330)
    asks = [find(x, r"test: skater (\d) asks for (\w+)") for x in (HD, CD, CE)]
    want = {int(a.group(1)): a.group(2) for a in asks if a}
    starts = [find(x, r"match 2 start.*line-ups (\S+) v .*difficulty (\w+)") for x in (HD, CD, CE)]
    ups = [st.group(1).split(",") if st else [] for st in starts]
    got = all(len(u) == 3 and all(u[k] == r for k, r in want.items()) for u in ups)
    levels = [st.group(2) if st else "-" for st in starts]
    check("tour class", len(want) == 3 and got and len(set(map(tuple, ups))) == 1 and levels == ["hard"] * 3,
          "asked %s; the second match's line-up %s, bots %s" % (
              ", ".join("skater %d %s" % (k, r) for k, r in sorted(want.items())) or "-",
              " | ".join(sorted(set(",".join(u) or "-" for u in ups))), "/".join(levels)))

    # own (#448)
    o = own_numbers(lines(logs["host_e"], "H"), lines(logs["client_f"], "C"))
    mid = dict((k, dict((w, at(o[k][w], 0.5)) for w in o[k])) for k in ("react", "off", "blade", "jump"))
    r = mid["react"]
    check("own start", len(o["react"]["drawn"]) >= 1 and r["drawn"] <= r["host"] + 2 and r["before"] >= r["drawn"] + 8,
          "%d starts: moving on the screen after %.0f ticks (before #448 %.0f; on the host itself %.0f)"
          % (len(o["react"]["drawn"]), r["drawn"], r["before"], r["host"]))
    far95 = dict((w, at(o["off"][w], 0.95)) for w in ("drawn", "before"))
    check("own place", len(o["off"]["drawn"]) > 500 and mid["off"]["drawn"] <= 0.12 and far95["drawn"] <= far95["before"] * 0.5,
          "%d ticks, drawn %.0f ahead of the newest snapshot: %.2f m from where the host had it for the same input, 95 %% of them "
          "within %.2f m (before %.2f and %.2f)" % (len(o["off"]["drawn"]), o["ahead"], mid["off"]["drawn"], far95["drawn"],
                                                    mid["off"]["before"], far95["before"]))
    check("own jump", len(o["jump"]["drawn"]) > 500 and at(o["jump"]["drawn"], 0.99) <= 0.13,
          "past its own speed in a tick: 99 %% within %.3f m, %.2f m at the most (before %.3f and %.2f)" % (
              at(o["jump"]["drawn"], 0.99), max(o["jump"]["drawn"] or [0]), at(o["jump"]["before"], 0.99), max(o["jump"]["before"] or [0])))
    check("own puck", len(o["puck"]) > 60 and at(o["puck"], 0.95) <= 0.05,
          "%d ticks carrying: the puck %.3f m from the drawn blade, %.3f m at the most" % (len(o["puck"]), at(o["puck"], 0.5), max(o["puck"] or [0])))
    check("own shot", len(o["blade"]["drawn"]) >= 1 and mid["blade"]["drawn"] <= mid["blade"]["before"] * 0.5,
          "%d shots: they left %.2f m from the blade the person saw let go (before %.2f m)" % (
              len(o["blade"]["drawn"]), mid["blade"]["drawn"], mid["blade"]["before"]))

    # errors
    bad = []
    for name, path in logs.items():
        with open(path, encoding="utf-8", errors="replace") as f:
            bad += ["%s: %s" % (name, l.strip()) for l in f if "SCRIPT ERROR" in l or l.startswith("ERROR")]
    check("errors", not bad, "no engine or script errors" if not bad else "%d, the first: %s" % (len(bad), bad[0]))

    # bandwidth
    hsum = find(H, r"(\d+) snapshots of (\d+) bytes on average, (\d+) bytes in (\d+) packets sent")
    if hsum:
        n, avg, total, packets = (int(hsum.group(i)) for i in range(1, 5))
        kbs = 60 * (avg + 40) / 1000.0   # snapshots at 60 a second + UDP/ENet's per packet
        check("bandwidth", kbs < 100.0, "%d snapshots of %d bytes on average: about %.1f kB/s to each client with "
              "UDP and ENet headers (%d bytes in %d packets in all)" % (n, avg, kbs, total, packets))
    else:
        check("bandwidth", False, "no host summary")

    print("net_check: %d of %d passed in %.0f s%s" % (sum(results), len(results), secs,
                                                     "" if keep else " (logs in %s)" % out))
    print("ALL PASS" if all(results) else "SOME FAILED")
    return 0 if all(results) else 1


if __name__ == "__main__":
    sys.exit(main())
