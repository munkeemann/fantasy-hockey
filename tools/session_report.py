"""Summarises Frostbreak play sessions (log.jsonl, written by scripts/play_log.gd while people play; #68).

    python tools/session_report.py              the newest session
    python tools/session_report.py <session>    a session folder's name, a path to one or to its log.jsonl, or a folder
                                                of sessions (its newest: a --log-dir, tools/log_check.gd's)
    python tools/session_report.py --all        every session, oldest first
    python tools/session_report.py --list       every session, newest first, a line each
    python tools/session_report.py FILE.jsonl.gz [...]   friends' match logs as the game sent them (#399), or a folder
                                                of them (every one in it, oldest first): see docs/DESIGN.md, "Match logs
                                                from friends (#399)", for saving them from Discord
    --releases                                  list every release by a person (else only the ones worth a look)

Sessions live in %APPDATA%/Godot/app_userdata/Frostbreak/sessions/<start time>/log.jsonl (one folder per launch of
the game; before #68 one per match). For each match: the score, who played on what, the settings and any changed
mid-session, pauses; practice's drill; per person (and the bots' totals with a per-bot average, to compare) time with
the puck, carries, passes (caught, picked off), shots (goals, saves, blocks, distance, power), fakes, checks (landed,
floored, whiffed), dekes and how they ended, blocks on one knee (#154; calls for a pass before it, #86; older logs: class moves), steals, hockey stops,
sprinting, speed; the classes side by side; every release by a person: what the crosshair was on, how the puck went
(#86: a pass on A the left stick's way or straight ahead, a shot on LT exactly at the crosshair; older logs: each
directional-passing release that went the crosshair's way with the stick pushed and why), the stick against the puck
("pushed X, went Y"); the inputs (presses, wind-ups lost, A's passes and blocks, the left stick); every goal with the possession that led to it; possessions; how the rink was used (zones by
the blue lines, lanes across, spread, pass directions); each goalie's save % on on-target shots (#55, the owner's
target: about 75%); and online (#548) FAIR PLAY: the numbers of people on other PCs, and what a guest's game noticed about the
host's match. Version 1 logs (before #68) are read too, with what they can't
tell said so.
"""
import bisect
import gzip
import json
import math
import os
import sys

APP = "Frostbreak"
if os.name == "nt":
    BASE = os.path.join(os.environ.get("APPDATA", ""), "Godot", "app_userdata", APP, "sessions")
else:
    BASE = os.path.join(os.path.expanduser("~"), ".local", "share", "godot", "app_userdata", APP, "sessions")

# Fallbacks for logs without a session line (version 1); read from it otherwise.
RINK = {"HALF_W": 13.0, "HALF_L": 30.0, "GOAL_Z": 26.0, "BLUE_Z": 8.5, "NET_W": 3.0}
STATES = ["skate", "stop", "shoot", "check", "deke", "spin", "poke", "down", "getup", "goalie", "butterfly", "save",
          "celebrate"]
# A log names classes by their keys. "heavy" is the Barbarian (the Bruiser till #242: old logs say Barbarian too);
# "medium" and "light", the Sniper and the Dangler, are hidden since #242 and live on in older logs.
CLASS = {"heavy": "Barbarian", "medium": "Sniper", "light": "Dangler", "ranger": "Ranger", "paladin": "Paladin",
         "sorcerer": "Sorcerer", "druid": "Druid", "rogue": "Rogue", "cleric": "Cleric", "monk": "Monk",
         "goalie": "Goalie"}
SIM_EVENTS = {"faceoff", "whistle", "stop", "shot", "pass", "receive", "boards", "post", "save", "cover", "check", "steal", "burst", "pin", "stick", "stick_hit",
              "goal", "over", "block", "goal_line", "shot_end", "offside_delayed", "onside", "goalie_out", "goalie_play",
              "whiff", "swing_held"}
GAIN = ("receive", "cover")


def save_pct(saved, goals):
    """Save % on on-target shots a goalie faced (blocked and other ones left out), or '-' with none (#55)."""
    return "%.1f" % (100.0 * saved / (saved + goals)) if saved + goals else "-"

SNAP_V1 = 1.0   # version 1 wrote everyone once a second ("all")


# --- reading ---

def load(path):
    out = []
    if os.path.exists(path):
        # (#399: a friend's match as the game sent it, gzipped; a part cut short reads as far as it goes)
        opener = gzip.open if path.endswith(".gz") else open
        with opener(path, "rt", encoding="utf-8") as f:
            for line in f:
                line = line.strip()
                if line:
                    try:
                        out.append(json.loads(line))
                    except ValueError:
                        pass   # a line cut short by a crash
    return out


def is_session(d):
    return os.path.isfile(os.path.join(d, "log.jsonl"))


def sessions(base=BASE):
    if not os.path.isdir(base):
        return []
    return sorted((d for d in os.listdir(base) if d[:1].isdigit() and is_session(os.path.join(base, d))), reverse=True)


def split_matches(lines):
    """[session line or {}], [(start line, the lines up to the next start)], [lines before the first start]"""
    head = next((d for d in lines if d.get("kind") == "session"), {})
    matches = []
    before = []
    for d in lines:
        if d.get("kind") == "start":
            matches.append((d, []))
        elif matches:
            matches[-1][1].append(d)
        elif d.get("kind") != "session":
            before.append(d)
    return head, matches, before


# --- small helpers ---

def mean(v):
    return sum(v) / len(v) if v else 0.0


def std(v):
    if len(v) < 2:
        return 0.0
    m = mean(v)
    return math.sqrt(sum((x - m) ** 2 for x in v) / len(v))


def pct(a, b):
    return "%d%%" % round(100.0 * a / b) if b else "-"


def mmss(t):
    t = t or 0.0
    return "%d:%04.1f" % (int(t) // 60, t - 60 * (int(t) // 60))


def num(v, digits=1):
    if v is None:
        return "-"
    s = ("%." + str(digits) + "f") % v
    return s[1:] if s.startswith("-") and float(s) == 0 else s


def avg(v, digits=1):
    return num(mean(v), digits) if v else "-"


def flat(a, b):
    if a is None or b is None:
        return 0.0
    return math.hypot(b[0] - a[0], b[1] - a[1])


def angle(a, b):
    """Degrees between two headings."""
    if a is None or b is None:
        return None
    return abs((a - b + 180.0) % 360.0 - 180.0)


def stick_words(ls):
    """A left stick [x, y] (x right, y down) in words: 'right', 'up-left' ..., with how far."""
    if not ls:
        return "-"
    x, y = ls[0], ls[1]
    r = math.hypot(x, y)
    if r < 0.05:
        return "centred"
    a = math.degrees(math.atan2(x, -y))   # 0 up, 90 right
    names = ["up", "up-right", "right", "down-right", "down", "down-left", "left", "up-left"]
    return "%s %.0f%%" % (names[int(((a + 22.5) % 360) // 45)], 100 * min(r, 1.0))


def ls_of(move, aim):
    """The left stick [x, y] (x right, y down) worked back from an intent's move and aim, as play_log.gd's
    left_stick: for version 1 samples."""
    if not move or not aim:
        return None
    fx, fz = aim[0], aim[-1]
    n = math.hypot(fx, fz)
    if n < 1e-4:
        return None
    fx, fz = fx / n, fz / n
    mx, mz = move[0], move[-1]
    return [mx * -fz + mz * fx, -(mx * fx + mz * fz)]


def rel_words(rel):
    """A way from the skater (0 ahead, +90 its right) in words."""
    if rel is None:
        return "-"
    names = ["ahead", "ahead-right", "right", "back-right", "back", "back-left", "left", "ahead-left"]
    return "%s (%+.0f)" % (names[int(((rel + 22.5) % 360) // 45)], (rel + 180) % 360 - 180)


# --- one match ---

class Player:
    def __init__(self, info, factions):
        self.id = info["id"]
        self.team = info["team"]
        self.role = info.get("role", "?")
        self.dev = info.get("person", "") or ""
        self.tag = info.get("tag", "") or ""
        self.ctrl = info.get("ctrl") or ("bot" if not self.dev else ("keyboard" if self.dev == "kb1" else
                                                                     ("pad" if self.dev.startswith("pad") else self.dev)))
        self.hand = info.get("hand")
        self.faction = factions[self.team] if self.team < len(factions) else "?"
        self.person = bool(self.dev) and self.ctrl != "bot"
        self.carries = []
        self.passes = []        # {t, outcome, dist, dir, to}
        self.shots = []         # {t, outcome, dist, power, lifted, one_timer}
        self.swings = []        # #348: (result, s off perfect) of each one-timer swung at: hit / early / late / far / held
        self.fakes = 0
        self.checks = []        # outcome of each check thrown: landed / floored / whiff
        self.hit = []           # check events landed on it
        self.dekes = []         # outcome: kept / passed / shot / lost
        self.dangles = []       # #218: each dangle's kind (toe_drag / across / shield / legs) and how it ended
        self.spins = 0
        self.pokes = []         # outcome: steal / miss
        self.dashes = 0         # version 2 logs: the Dash (gone with #86)
        self.calls = 0          # A without the puck: blocks on one knee (#154); in older logs calls for a pass (#86)
        self.steals = 0
        self.lost = 0           # the puck taken off it (steal events)
        self.stops = 0
        self.goals = 0
        self.saves = 0
        self.covers = 0
        self.speeds = []
        self.top = 0.0
        self.sprint_t = 0.0
        self.winded_t = 0.0
        self.play_t = 0.0
        self.held = 0.0

    def cls(self):
        return CLASS.get(self.role, self.role)

    def name(self):
        how = {"keyboard": "keyboard + mouse", "pad": "gamepad %s" % self.dev[3:] if self.dev[3:].isdigit() else "gamepad",
               "online": "online", "stand-in": "a stand-in (bot play)"}.get(self.ctrl, self.ctrl)
        hand = "" if self.hand is None else (", shoots right" if self.hand > 0 else ", shoots left")
        return "%s %s (%s, team %d, %s%s)" % (self.tag or self.dev, self.cls(), self.faction.capitalize(), self.team, how, hand)

    def short(self):
        if self.person:
            return "%s %s" % (self.tag or self.dev, self.cls())
        return "%s %s" % (self.faction[:1].upper() if self.faction else "?", self.cls())


class Match:
    def __init__(self, head, start, lines):
        self.info = start
        self.v = int(start.get("v", head.get("v", 1)) or 1)
        rink = dict(RINK)
        rink.update(head.get("rink", {}))
        self.goal_z = float(rink["GOAL_Z"])
        self.blue = float(rink["BLUE_Z"])
        self.hw = float(rink["HALF_W"])
        self.states = list(head.get("skater", {}).get("State", {}).keys()) or STATES
        self.states = [s.lower() for s in self.states]
        self.factions = start.get("factions", ["?", "?"])
        self.practice = bool(start.get("practice"))
        self.players = {d["id"]: Player(d, self.factions) for d in start.get("lineup", [])}
        self.people = sorted((p for p in self.players.values() if p.person), key=lambda p: p.id)
        self.ev = [d for d in lines if d.get("kind") in SIM_EVENTS]
        self.rel = [d for d in lines if d.get("kind") == "release"]
        self.ins = [d for d in lines if d.get("kind") == "in"]
        self.ls = [d for d in lines if d.get("kind") == "ls"]
        self.early = [d for d in lines if d.get("kind") == "early"]   # (#572: a press a moment too soon that did it after all)
        self.fake_lines = [d for d in lines if d.get("kind") == "fake"]
        self.acts = [d for d in lines if d.get("kind") == "act"]
        self.samples = [d for d in lines if d.get("kind") == "p"]
        self.sets = [d for d in lines if d.get("kind") == "set"]
        self.outs = [d for d in lines if d.get("kind") in ("head_off", "burst", "arrow_hit", "respawn")]
        self.roots_ev = [d for d in lines if d.get("kind") in ("roots", "roots_none", "thorns")]
        self.smite_ev = [d for d in lines if d.get("kind") in ("smite_strike", "smite_hit")
                         or (d.get("kind") == "check" and d.get("tier") == "brace")]
        self.sorc_ev = [d for d in lines if d.get("kind") in ("freeze", "freeze_none", "attract")]
        ended = False
        for d in lines:
            ended = ended or d.get("kind") == "end"
            if ended and d.get("kind") == "set":
                d["_after_end"] = True
        self.drill = [d for d in lines if d.get("kind") == "drill"]
        self.other = [d for d in lines if d.get("kind") in ("screen", "focus", "pad")]
        self.end = next((d for d in lines if d.get("kind") == "end"), None)
        self.snaps = self._snaps(lines)
        self.snap_every = float(head.get("snap", 0.25)) if self.v >= 2 else SNAP_V1
        self.snap_t = [s["t"] for s in self.snaps]
        self.carries = []
        self.chains = []
        self.goals = []
        self._possession()
        self._passes_and_shots()
        self._contact()
        self._movement()
        self._chains()

    # Snapshots as {t, ph, sc, h (holder), k (puck [x, y, z]), r: [[x, z, speed, state, puck, stamina, meter, spr, winded]]}
    def _snaps(self, lines):
        out = []
        for d in lines:
            if d.get("kind") == "snap":
                out.append({"t": d["t"], "ph": d.get("ph", ""), "sc": d.get("sc"), "h": d.get("k", {}).get("h", -1),
                            "k": d.get("k", {}).get("p"), "r": d.get("r", [])})
            elif d.get("kind") == "all":   # version 1: once a second, [x, z, speed, state number]
                h = d.get("holder", -1)
                rows = []
                for i, s in enumerate(d.get("sk", [])):
                    st = s[3] if len(s) > 3 else 0
                    name = self.states[st] if isinstance(st, int) and 0 <= st < len(self.states) else str(st)
                    rows.append([s[0], s[1], s[2], name, int(h == i), None, None, 0, 0])
                out.append({"t": d["t"], "ph": str(d.get("phase", "")).lower(), "sc": d.get("score"), "h": h,
                            "k": d.get("puck"), "r": rows})
        return out

    def team_of(self, i):
        p = self.players.get(i)
        return p.team if p else -1

    def sign(self, team):
        return 1.0 if team == 0 else -1.0

    def pos(self, i, t, e=None):
        """[x, z] of skater i at time t: the event's own positions when it has them, else the nearest snapshot."""
        if e is not None and e.get("@p") and 0 <= i < len(e["@p"]):
            return e["@p"][i]
        if not self.snaps:
            return None
        k = bisect.bisect_right(self.snap_t, t) - 1
        k = max(0, min(k, len(self.snaps) - 1))
        r = self.snaps[k]["r"]
        return [r[i][0], r[i][1]] if 0 <= i < len(r) else None

    # Who had the puck when: from a gain (receive, a goalie's cover) to letting go (a pass, a shot), having it taken
    # (a steal, a hit that floored it), or play stopping (a whistle, a goal, a faceoff, the end).
    def _possession(self):
        holder = None
        cur = None
        for e in self._with_given():
            t, k = e["t"], e.get("kind")
            how = None
            if k in ("pass", "shot") and e.get("who") == holder:
                how = k
            elif k == "steal" and e.get("from") == holder:
                how = "stolen"
            elif k == "check" and e.get("down") and e.get("target") == holder:
                how = "floored"
            elif k in ("whistle", "goal", "faceoff", "over") and holder is not None:
                how = "dead"
            if how and cur is not None:
                cur.update(t1=t, p1=self.pos(holder, t, e), end=how, end_e=e)
                self._finish_carry(cur)
                holder, cur = None, None
            if k in GAIN or k == "given":
                who = e.get("who")
                if k == "given" and who == holder:
                    continue
                if cur is not None:
                    cur.update(t1=t, p1=self.pos(holder, t, e), end="lost", end_e=e)
                    self._finish_carry(cur)
                holder = who
                cur = {"who": who, "team": self.team_of(who), "t0": t, "p0": self.pos(who, t, e), "start": k,
                       "start_e": e}
        if cur is not None:
            cur.update(t1=(self.end or self.ev[-1])["t"], p1=None, end="end", end_e=None)
            self._finish_carry(cur)

    def _with_given(self):
        """The events, plus a "given" gain wherever the snapshots show a new holder that no event explains: a goalie's
        catch, practice handing the puck back."""
        gains = {}
        for e in self.ev:
            if e.get("kind") in GAIN:
                gains.setdefault(e.get("who"), []).append(e["t"])
        extra = []
        prev = -1
        for sn in self.snaps:
            h = sn.get("h", -1)
            if h is not None and h >= 0 and h != prev and not any(
                    sn["t"] - self.snap_every - 0.05 <= t <= sn["t"] + 0.001 for t in gains.get(h, [])):
                extra.append({"kind": "given", "t": sn["t"], "who": h})
            prev = h if h is not None else -1
        if not extra:
            return self.ev
        return sorted(self.ev + extra, key=lambda e: e["t"])

    def _finish_carry(self, c):
        who = c["who"]
        path = [c["p0"]]
        k = bisect.bisect_right(self.snap_t, c["t0"])
        while k < len(self.snaps) and self.snaps[k]["t"] < c["t1"]:
            r = self.snaps[k]["r"]
            if 0 <= who < len(r):
                path.append([r[who][0], r[who][1]])
            k += 1
        if c["p1"] is not None:
            path.append(c["p1"])
        path = [p for p in path if p is not None]
        c["path"] = sum(flat(path[j], path[j + 1]) for j in range(len(path) - 1))
        c["fwd"] = (path[-1][1] - path[0][1]) * self.sign(c["team"]) if len(path) >= 2 else 0.0
        c["dur"] = c["t1"] - c["t0"]
        self.carries.append(c)
        if who in self.players:
            self.players[who].carries.append(c)

    def _next(self, k, kinds, within=6.0):
        t0 = self.ev[k]["t"]
        for e in self.ev[k + 1:]:
            if e["t"] - t0 > within:
                return None
            if e.get("kind") in kinds:
                return e
        return None

    def _passes_and_shots(self):
        for k, e in enumerate(self.ev):
            kind = e.get("kind")
            who = e.get("who", -1)
            p = self.players.get(who)
            if p is None or kind not in ("pass", "shot"):
                continue
            if kind == "pass":
                o = self._next(k, GAIN + ("goal", "whistle", "faceoff", "over"))
                d = {"t": e["t"], "outcome": "dead", "dist": None, "dir": None, "to": e.get("to", -1),
                     "stick": e.get("stick")}
                if o is not None and o.get("kind") in GAIN:
                    rec = o.get("who")
                    p0, p1 = self.pos(who, e["t"], e), self.pos(rec, o["t"], o)
                    d["dist"] = flat(p0, p1) if p0 and p1 else None
                    if p0 and p1:
                        dx, dz = p1[0] - p0[0], (p1[1] - p0[1]) * self.sign(p.team)
                        d["dir"] = "forward" if dz > abs(dx) else ("back" if -dz > abs(dx) else "sideways")
                    if rec == who:
                        d["outcome"] = "kept"
                    elif self.team_of(rec) == p.team:
                        d["outcome"] = "caught"
                    elif o.get("kind") == "cover" or self.players.get(rec, p).role == "goalie":
                        d["outcome"] = "goalie"
                    else:
                        d["outcome"] = "picked off"
                elif o is not None and o.get("kind") == "goal":
                    d["outcome"] = "scored"
                elif o is None:
                    d["outcome"] = "loose"
                p.passes.append(d)
            else:
                pos = self.pos(who, e["t"], e)
                goal = [0.0, self.goal_z * self.sign(p.team)]
                d = {"t": e["t"], "outcome": "missed", "dist": flat(pos, goal) if pos else None, "power": e.get("power"),
                     "lifted": e.get("lifted"), "one_timer": e.get("one_timer"), "spin": e.get("spin"), "post": False}
                for f in self.ev[k + 1:]:
                    fk = f.get("kind")
                    if f["t"] - e["t"] > 4.0:
                        break
                    if fk == "post":
                        d["post"] = True
                    elif fk == "goal":
                        d["outcome"] = "GOAL" if f.get("team") == p.team else "missed"
                        break
                    elif fk == "save":
                        d["outcome"] = "saved"
                        break
                    elif fk == "block":
                        d["outcome"] = "blocked"
                        break
                    elif fk in GAIN + ("whistle", "faceoff", "shot", "pass"):
                        break
                if d["outcome"] == "missed" and d["post"]:
                    d["outcome"] = "post"
                p.shots.append(d)
                e["_shot"] = d

    def _contact(self):
        for e in self.ev:
            k = e.get("kind")
            p = self.players.get(e.get("who"))
            if k == "check":
                t = self.players.get(e.get("target"))
                if t:
                    t.hit.append(e)
            elif k == "steal" and p:
                p.steals += 1
                f = self.players.get(e.get("from"))
                if f:
                    f.lost += 1
            elif k == "stop" and p:
                p.stops += 1
            elif k == "goal" and p:
                p.goals += 1
            elif k == "save" and p:
                p.saves += 1
            elif k == "cover" and p:
                p.covers += 1
            elif k == "dangle" and p:   # #218: RB with the puck
                p.dangles.append((e.get("dangle", "?"), self._after_deke(p.id, e["t"])))
        # What each check, deke, spin and poke came to (version 2: the states).
        checks = [e for e in self.ev if e.get("kind") == "check"]
        steals = [e for e in self.ev if e.get("kind") == "steal"]
        for a in self.acts:
            p = self.players.get(a.get("who"))
            if p is None or p.role == "goalie":
                continue
            s, t = a.get("s"), a["t"]
            if s == "check":
                hit = [e for e in checks if e.get("who") == p.id and t - 0.02 <= e["t"] <= t + 0.4]
                p.checks.append("floored" if any(e.get("down") for e in hit) else ("landed" if hit else "whiff"))
            elif s == "deke":
                p.dekes.append(self._after_deke(p.id, t))
            elif s == "spin":
                p.spins += 1
            elif s in ("poke", "stick"):   # the poke (#54; the old Dash) and the stick check (#77)
                p.pokes.append("steal" if any(e.get("who") == p.id and t - 0.02 <= e["t"] <= t + 0.35 for e in steals)
                               else "miss")
        if self.v < 2:   # no states: the checks that landed, by their events
            for e in checks:
                p = self.players.get(e.get("who"))
                if p:
                    p.checks.append("floored" if e.get("down") else "landed")
        for d in self.ins:
            p = self.players.get(d.get("who"))
            if p and d.get("k") == "special" and d.get("did") == "dash":
                p.dashes += 1
            if p and d.get("k") == "pass" and d.get("down") and d.get("did") in ("call", "block"):
                p.calls += 1   # (#154: a block on one knee; older logs: a call for a pass)
        for e in self.ev:         # #348: the one-timers swung at
            p = self.players.get(e.get("who"))
            if p and e.get("kind") == "shot" and e.get("one_timer") and "timing" in e:
                p.swings.append(("hit", e["timing"]))
            elif p and e.get("kind") == "whiff":
                p.swings.append((e.get("why"), e.get("t", 0.0)))
            elif p and e.get("kind") == "swing_held":
                p.swings.append(("held", 0.0))
        for d in self.fake_lines:
            p = self.players.get(d.get("who"))
            if p and d.get("puck"):
                p.fakes += 1
        if self.v < 2:   # version 1: the meter seen falling to nothing with the puck, in the 0.25 s samples
            prev = {}
            for d in self.samples:
                i = d.get("id")
                c = d.get("charge", -1)
                if prev.get(i, -1) > 0.05 and c < 0 and d.get("puck") and i in self.players:
                    self.players[i].fakes += 1
                prev[i] = c

    def _after_deke(self, who, t):
        """How a deke ended, within a second: kept the puck, passed, shot, or lost it."""
        for e in self.ev:
            if e["t"] < t - 0.001:
                continue
            if e["t"] > t + 1.0:
                break
            k = e.get("kind")
            if k in ("pass", "shot") and e.get("who") == who:
                return "passed" if k == "pass" else "shot"
            if (k == "steal" and e.get("from") == who) or (k == "check" and e.get("target") == who and e.get("down")):
                return "lost"
        return "kept"

    def _movement(self):
        dt = self.snap_every
        for s in self.snaps:
            if s.get("ph") != "play":
                continue
            for i, r in enumerate(s["r"]):
                p = self.players.get(i)
                if p is None:
                    continue
                p.play_t += dt
                v = r[2] or 0.0
                p.speeds.append(v)
                p.top = max(p.top, v)
                if len(r) > 8:
                    p.sprint_t += dt if r[7] else 0.0
                    p.winded_t += dt if r[8] else 0.0
        if self.v < 2:   # version 1: sprint from people's samples (the R button)
            for d in self.samples:
                p = self.players.get(d.get("id"))
                if p and "R" in d.get("btn", ""):
                    p.sprint_t += 0.25
        held = (self.end or {}).get("held")
        if held:
            for i, v in held.items():
                if int(i) in self.players:
                    self.players[int(i)].held = v
        else:
            for p in self.players.values():
                p.held = sum(c["dur"] for c in p.carries)

    # A possession: one team's carries in a row (passes and their own pickups between), until the other team has it,
    # a goal, or play stops.
    def _chains(self):
        cur = None
        stops = [e["t"] for e in self.ev if e.get("kind") in ("faceoff", "whistle")]
        for c in self.carries:
            p = self.players.get(c["who"])
            if p is None or p.role == "goalie":
                if cur is not None:
                    self.chains.append(cur)
                cur = None
                continue
            new = cur is None or c["team"] != cur["team"] or any(cur["carries"][-1]["t1"] <= k <= c["t0"] for k in stops)
            if new:
                if cur is not None:
                    self.chains.append(cur)
                cur = {"team": c["team"], "carries": [], "goal": None}
            cur["carries"].append(c)
        if cur is not None:
            self.chains.append(cur)
        for g in (e for e in self.ev if e.get("kind") == "goal"):
            best = None
            for ch in self.chains:
                if ch["carries"][0]["t0"] <= g["t"]:
                    best = ch
            if best is None or best["team"] != g.get("team") or best["goal"] is not None or g.get("who", -1) < 0 \
                    or best["carries"][-1]["t1"] > g["t"] + 0.01 or g["t"] - best["carries"][-1]["t1"] > 5.0:
                best = None
            else:
                best["goal"] = g
            self.goals.append((g, best))
        for ch in self.chains:
            cs = ch["carries"]
            ch["passes"] = sum(1 for k in range(len(cs) - 1) if cs[k]["end"] == "pass" and cs[k + 1]["who"] != cs[k]["who"])
            ch["path"] = sum(c["path"] for c in cs)
            ch["t0"], ch["t1"] = cs[0]["t0"], cs[-1]["t1"]
            ch["who"] = sorted(set(c["who"] for c in cs))
            ch["end"] = "goal" if ch["goal"] is not None else {
                "pass": "pass lost", "shot": "shot, no goal", "stolen": "stolen", "floored": "knocked off it",
                "dead": "play stopped", "end": "time", "lost": "lost"}.get(cs[-1]["end"], cs[-1]["end"])

    # --- printing ---

    def report(self, show_all):
        info = self.info
        end = self.end or {}
        sc = end.get("score") or (self.snaps[-1]["sc"] if self.snaps else [0, 0])
        dur = end.get("dur", self.snaps[-1]["t"] if self.snaps else 0.0)
        how = {"over": "played to the end", "left": "left (quit to the menu, or a rematch)", "quit": "the game closed",
               }.get(end.get("how"), end.get("how", "no end line" if not end else "ended"))
        f0, f1 = (x.upper() for x in self.factions[:2])
        print()
        print("=" * 110)
        print("Match %s   %s   %s %d - %d %s   %s of play%s%s   (%s)" % (
            info.get("n", ""), info.get("date", ""), f0, sc[0], sc[1], f1, mmss(dur), ", overtime" if end.get("overtime") else "",
            (", %s real" % mmss(end["real"])) if end.get("real") is not None else "", how))
        if self.practice:
            print("  PRACTICE: %s" % (info.get("drill") or "Free skate"))
        print("  people: " + (", ".join(p.name() for p in self.people) or "none"))
        bots = [p for p in self.players.values() if not p.person and p.role != "goalie"]
        if not self.practice:
            print("  bots: %d" % len(bots))
        if info.get("pads"):
            print("  gamepads: " + ", ".join("%s %s" % (d.get("dev"), d.get("name")) for d in info["pads"]))
        self.settings_lines()
        if self.v < 2:
            print("  (a version 1 log, from before #68: no release records, input edges, states or settings beyond "
                  "these; events have no positions, everyone was written once a second)")
        if self.practice:
            self.drill_summary()
        cols = [(p.short(), [p]) for p in self.people]
        if bots and not self.practice:
            cols.append(("bots: total (each)", bots))
        if cols:
            print()
            print("  " + ("Per person, and the bots" if len(cols) > len(self.people) else "Per person"))
            self.table(cols, self.stat_rows)
        if not self.practice:
            self.class_table()
            self.goalies()
            self.taken_out()
            self.control()
            self.smites()
            self.sorcery()
        self.roots()
        self.releases(show_all)
        self.inputs()
        if not self.practice:
            self.score_list()
            self.possessions()
            self.rink_use()
        if end.get("stats"):
            print()
            print("  match stats: " + json.dumps(end["stats"]))

    def settings_lines(self):
        info = self.info
        text = info.get("text")
        if text:
            keys = ["shot_mode", "precise_aim", "dir_pass", "icing", "offside", "cam_sens", "invert_y", "l3_puck_cam", "music", "sound_set", "master_vol",
                    "music_vol", "sfx_vol", "voices_vol", "display"]
            names = {"shot_mode": "shooting mode", "precise_aim": "precision aim", "dir_pass": "directional passing", "icing": "icing", "offside": "offside",
                     "cam_sens": "camera", "invert_y": "invert Y", "l3_puck_cam": "puck cam on L3", "music": "music", "sound_set": "sounds",
                     "master_vol": "volume", "music_vol": "music vol", "sfx_vol": "effects vol", "voices_vol": "voices vol", "display": "display"}
            print("  settings: " + ", ".join("%s %s" % (names[k], text[k]) for k in keys if k in text))
            if info.get("hands"):
                print("  sides picked: " + ", ".join("%s %s" % (d, "right" if v > 0 else "left") for d, v in info["hands"].items()))
        else:
            parts = []
            if info.get("shot_mode"):
                parts.append("shooting mode %s%s" % (info["shot_mode"], " (right stick at %d%% with LT held)" % round(
                    info.get("precise_aim", 0) * 100) if info["shot_mode"] == "Precision" else ""))
            if info.get("dir_pass"):
                parts.append("directional passing %s" % info["dir_pass"])
            if parts:
                print("  settings: " + ", ".join(parts))
        for d in self.sets:
            was = d.get("was")
            was = ("On" if was else "Off") if isinstance(was, bool) else was
            when = "in the menus after it" if d.get("_after_end") else "at %s" % mmss(d.get("t"))
            print("  setting changed %s: %s %s -> %s" % (when, d.get("key"), was, d.get("text", d.get("value"))))
        screens = [d for d in self.other if d.get("kind") == "screen"]
        pauses = [d for d in screens if str(d.get("to", "")).startswith("pause") and d.get("from") == "match"]
        if pauses:
            paused = 0.0
            for d in pauses:
                back = next((x for x in screens if x.get("wall", 0) > d.get("wall", 0) and not str(x.get("to", "")).startswith("pause")), None)
                if back:
                    paused += back.get("wall", 0) - d.get("wall", 0)
            print("  paused %d time%s (%.0f s), screens: %s" % (len(pauses), "" if len(pauses) == 1 else "s", paused,
                  " > ".join([screens[0].get("from", "")] + [d.get("to", "") for d in screens])))
        focus = [d for d in self.other if d.get("kind") == "focus" and not d.get("in")]
        if focus:
            print("  the window lost focus %d time%s" % (len(focus), "" if len(focus) == 1 else "s"))
        for d in (x for x in self.other if x.get("kind") == "pad"):
            print("  %s %s %s at %s" % (d.get("dev"), d.get("name", ""), "connected" if d.get("on") else "disconnected", mmss(d.get("t"))))

    def drill_summary(self):
        res = [d for d in self.drill if d.get("do") == "result"]
        print()
        if self.drill:
            shots = sum(1 for d in self.drill if d.get("do") == "shot")
            passes = sum(1 for d in self.drill if d.get("do") == "pass")
            words = {}
            for d in res:
                words[d.get("result")] = words.get(d.get("result"), 0) + 1
            print("  Drill: %d shot%s%s; ended: %s; %d resets" % (
                shots, "" if shots == 1 else "s", (", %d passes followed" % passes) if passes else "",
                ", ".join("%s %d" % (k, v) for k, v in sorted(words.items(), key=lambda x: -x[1])) or "-",
                sum(1 for d in self.drill if d.get("do") == "reset")))
        else:
            shots = [s for p in self.people for s in p.shots]
            words = {}
            for s in shots:
                words[s["outcome"]] = words.get(s["outcome"], 0) + 1
            print("  Practice: %d shots: %s" % (len(shots), ", ".join("%s %d" % kv for kv in words.items()) or "-"))

    def stat_rows(self, ps):
        n = len(ps)

        def tot(f):
            return sum(f(p) for p in ps)

        def cnt(f, digits=0):
            v = tot(f)
            if n <= 1:
                return ("%." + str(digits) + "f") % v
            return ("%." + str(digits) + "f (%." + str(max(digits, 1)) + "f)") % (v, v / n)

        carries = [c for p in ps for c in p.carries]
        passes = [x for p in ps for x in p.passes]
        caught = [x for x in passes if x["outcome"] == "caught"]
        shots = [x for p in ps for x in p.shots]
        checks = [x for p in ps for x in p.checks]
        dekes = [x for p in ps for x in p.dekes]
        pokes = [x for p in ps for x in p.pokes]
        hit = [x for p in ps for x in p.hit]
        speeds = [v for p in ps for v in p.speeds]
        rows = [
            ("time with the puck", cnt(lambda p: p.held, 1) + " s"),
            ("carries", cnt(lambda p: len(p.carries))),
            ("  carried, avg / longest", "%s / %s m" % (avg([c["path"] for c in carries]),
                                                        num(max([c["path"] for c in carries])) if carries else "-")),
            ("  gained toward goal, avg", "%s m" % avg([c["fwd"] for c in carries])),
            ("  ended: pass/shot/stolen/floored/dead", " / ".join(
                "%d" % sum(1 for c in carries if c["end"] == k) for k in ("pass", "shot", "stolen", "floored", "dead"))),
            ("passes", cnt(lambda p: len(p.passes))),
            ("  caught by a teammate", "%d (%s)" % (len(caught), pct(len(caught), len(passes)))),
            ("  picked off / to a goalie", "%d / %d" % (sum(1 for x in passes if x["outcome"] == "picked off"),
                                                       sum(1 for x in passes if x["outcome"] == "goalie"))),
            ("  loose / kept / dead", "%d / %d / %d" % tuple(sum(1 for x in passes if x["outcome"] == o)
                                                           for o in ("loose", "kept", "dead"))),
            ("  caught, dist avg / max", "%s / %s m" % (avg([x["dist"] for x in caught if x["dist"] is not None]),
                                                        num(max([x["dist"] or 0 for x in caught])) if caught else "-")),
            ("shots", cnt(lambda p: len(p.shots))),
            ("  goals / saved / post / blocked / wide", " / ".join("%d" % sum(1 for x in shots if x["outcome"] == o)
                                                                  for o in ("GOAL", "saved", "post", "blocked", "missed"))),
            ("  from, avg (goals / the rest)", "%s / %s m" % (avg([x["dist"] for x in shots if x["outcome"] == "GOAL" and x["dist"]]),
                                                            avg([x["dist"] for x in shots if x["outcome"] != "GOAL" and x["dist"]]))),
            ("  power avg, lifted, one-timers", "%s, %d, %d" % (avg([x["power"] for x in shots if x["power"] is not None], 2),
                                                               sum(1 for x in shots if x["lifted"]),
                                                               sum(1 for x in shots if x["one_timer"]))),
            ("  one-timers timed: hit / early / late / too far / held too long (#348)", " / ".join(
                "%d" % sum(1 for p in ps for x in p.swings if x[0] == k) for k in ("hit", "early", "late", "far", "held"))),
            ("  s off perfect, avg: hit / whiffed", "%s / %s" % (
                avg([abs(x[1]) for p in ps for x in p.swings if x[0] == "hit"], 3),
                avg([abs(x[1]) for p in ps for x in p.swings if x[0] in ("early", "late")], 3))),
            ("goals", cnt(lambda p: p.goals)),
            ("fakes (with the puck)", cnt(lambda p: p.fakes)),
            ("checks thrown", cnt(lambda p: len(p.checks))),
            ("  floored / landed / whiffed", "%d / %d / %d" % tuple(checks.count(o) for o in ("floored", "landed", "whiff"))),
            ("hit by checks (floored)", "%d (%d)" % (len(hit), sum(1 for e in hit if e.get("down")))),
            ("dekes", cnt(lambda p: len(p.dekes))),
            ("  then kept / passed / shot / lost", " / ".join("%d" % dekes.count(o) for o in ("kept", "passed", "shot", "lost"))),
            ("dangles (#218: toe drag / across / shield / legs)", "%d (%s)" % (tot(lambda p: len(p.dangles)), " / ".join(
                "%d" % sum(1 for p in ps for d in p.dangles if d[0] == k) for k in ("toe_drag", "across", "shield", "legs")))),
            ("  then kept / passed / shot / lost", " / ".join("%d" % sum(1 for p in ps for d in p.dangles if d[1] == o)
                                                              for o in ("kept", "passed", "shot", "lost"))),
            ("spin-o-ramas / dashes", "%d / %d" % (tot(lambda p: p.spins), tot(lambda p: p.dashes))),
            ("blocks on one knee, or calls for a pass in older logs (A)", cnt(lambda p: p.calls)),
            ("poke / stick checks (puck won or knocked loose)", "%d (%d)" % (len(pokes), pokes.count("steal"))),
            ("steals / lost the puck", "%d / %d" % (tot(lambda p: p.steals), tot(lambda p: p.lost))),
            ("hockey stops", cnt(lambda p: p.stops)),
            ("sprinting", cnt(lambda p: p.sprint_t, 0) + " s  " + pct(tot(lambda p: p.sprint_t), tot(lambda p: p.play_t))),
            ("out of breath", cnt(lambda p: p.winded_t, 0) + " s"),
            ("speed avg / top", "%s / %s m/s" % (avg(speeds), num(max([p.top for p in ps] or [0])))),
        ]
        if self.v < 2:
            rows = [r for r in rows if not r[0].startswith(("  then kept", "dekes", "spin-o", "poke", "out of breath",
                                                            "  floored / landed / whiffed"))]
        if self.v >= 3:   # #86: no Dash, A without the puck instead (a call for a pass; #154: the block)
            rows = [r for r in rows if not r[0].startswith("spin-o")]
        else:
            rows = [r for r in rows if not r[0].startswith("blocks on one knee")]
        return rows

    def table(self, cols, rowf):
        rows = [rowf(ps) for _, ps in cols]
        labels = [lab for lab, _ in rows[0]]
        data = [dict(r) for r in rows]
        w0 = max(len(l) for l in labels) + 2
        ws = [max([len(h)] + [len(d.get(l, "-")) for l in labels]) + 2 for (h, _), d in zip(cols, data)]
        print("    " + "".ljust(w0) + "".join(h.rjust(w) for (h, _), w in zip(cols, ws)))
        for lab in labels:
            print("    " + lab.ljust(w0) + "".join(d.get(lab, "-").rjust(w) for d, w in zip(data, ws)))

    def class_table(self):
        cols = []
        for role in [r for r in CLASS if r != "goalie"]:
            ps = [p for p in self.players.values() if p.role == role]
            if ps:
                cols.append(("%s x%d: total (each)" % (CLASS[role], len(ps)), ps))
        if not cols:
            return
        keep = ("time with the puck", "carries", "  carried, avg / longest", "passes", "  caught by a teammate", "shots",
                "  goals / saved / post / blocked / wide", "  from, avg (goals / the rest)", "goals", "checks thrown",
                "  floored / landed / whiffed", "hit by checks (floored)", "dekes", "  then kept / passed / shot / lost",
                "steals / lost the puck", "sprinting", "speed avg / top")
        print()
        print("  Classes (everyone playing each, people and bots)")
        self.table(cols, lambda ps: [r for r in self.stat_rows(ps) if r[0] in keep])

    def taken_out(self):
        """Skaters taken out of play (#63 heads off, #75 bursts, #115 arrows that burst) and where they came back: on
        an end-zone dot in their own zone since #131 (centre ice before)."""
        how = {"head_off": 0, "burst": 0, "arrow_hit": 0}
        for e in self.outs:
            if e["kind"] == "head_off" or e["kind"] == "burst" or (e["kind"] == "arrow_hit" and e.get("tier") == "explode"):
                how[e["kind"]] += 1
        backs = [e for e in self.outs if e["kind"] == "respawn"]
        if not backs and not sum(how.values()):
            return
        own = 0
        for e in backs:
            p = self.players.get(e.get("who"))
            pos = e.get("pos") or [0, 0, 0]
            z = float(pos[2]) if isinstance(pos, (list, tuple)) and len(pos) > 2 else 0.0
            if p is not None and z * (1 if p.team == 0 else -1) < -self.blue:   # team 0 defends -z
                own += 1
        print("  taken out: %d heads off, %d burst by a check, %d burst by an arrow; %d back on the ice, %d of them on an own "
              "end-zone dot" % (how["head_off"], how["burst"], how["arrow_hit"], len(backs), own))

    CONTROL = ["headless", "exploded", "down", "getup", "pinned", "rooted", "stunned"]

    def control_budget(self):
        """#393: {id: {state: s}}, play s, s a man down or more [team 0, team 1], and whether it came from the end line
        (Match.control_lines) or, in older logs, the 0.25 s snapshots (states only: no rooted, stunned or silenced)."""
        c = (self.end or {}).get("control")
        if c:
            by = {int(k): v for k, v in c.get("by", {}).items()}
            return by, float(c.get("play", 0.0)), c.get("short", [0.0, 0.0]), True
        by, play, short, dt = {}, 0.0, [0.0, 0.0], self.snap_every
        for sn in self.snaps:
            if sn.get("ph") != "play":
                continue
            play += dt
            outs = [0, 0]
            for i, r in enumerate(sn["r"]):
                p = self.players.get(i)
                if p is None or p.role == "goalie" or len(r) < 4:
                    continue
                row = by.setdefault(i, {k: 0.0 for k in self.CONTROL})
                st = str(r[3])
                if st in row:
                    row[st] += dt
                if st in ("headless", "exploded") and p.team in (0, 1):
                    outs[p.team] += 1
            if outs[0] != outs[1]:
                short[0 if outs[0] > outs[1] else 1] += dt
        return by, play, short, False

    def control(self):
        """#393, the loss-of-control budget: per person (and the bots' average) seconds a minute of play without legs or
        stick, by what took them, the share of their time, and how much of play each team was a man down or more."""
        by, play, short, full = self.control_budget()
        if play <= 0.0 or not by:
            return
        mins = play / 60.0

        def line(rows):
            tot = {k: sum(float(r.get(k, 0.0)) for r in rows) / len(rows) for k in self.CONTROL + ["silenced"]}
            out = sum(tot[k] for k in self.CONTROL)
            parts = ", ".join("%s %.2f" % (k, tot[k] / mins) for k in self.CONTROL if tot[k] > 0.0)
            return "%.2f s a minute (%.1f%% of play)%s%s" % (out / mins, 100.0 * out / play, (": " + parts) if parts else "",
                                                          ("; silenced %.2f" % (tot["silenced"] / mins)) if full else "")

        print()
        print("  Out of control (#393, s a minute of play%s)" % ("" if full else
              "; from the snapshots, an older log: no rooted, stunned or silenced"))
        for p in self.people:
            if p.id in by:
                print("    %-24s %s" % (p.short(), line([by[p.id]])))
        bots = [by[i] for i, p in self.players.items() if not p.person and p.role != "goalie" and i in by]
        if bots:
            print("    %-24s %s" % ("bots (each)", line(bots)))
        print("    a man down or more: %s %.1f%%, %s %.1f%% of %.0f s of play" % (
            self.factions[0].capitalize(), 100.0 * short[0] / play, self.factions[1].capitalize(), 100.0 * short[1] / play, play))

    def smites(self):
        """The Paladin's smite (#123): per Paladin, strikes, who they reached (heads off #155 / floored / knocked back / shoved), pucks
        knocked loose and strikes that reached nobody; and checks his steadfast passive shrugged off at the boards."""
        if not self.smite_ev:
            return
        per = {}
        for e in self.smite_ev:
            if e["kind"] == "check":
                who = e.get("target")
                r = per.setdefault(who, {"strikes": 0, "empty": 0, "head": 0, "down": 0, "back": 0, "push": 0, "loose": 0, "braced": 0})
                r["braced"] += 1
                continue
            r = per.setdefault(e.get("who"), {"strikes": 0, "empty": 0, "head": 0, "down": 0, "back": 0, "push": 0, "loose": 0,
                                              "braced": 0})
            if e["kind"] == "smite_strike":
                r["strikes"] += 1
                r["empty"] += 1 if int(e.get("hits", 0)) == 0 else 0
            else:
                r[e.get("tier", "push")] = r.get(e.get("tier", "push"), 0) + 1
                r["loose"] += 1 if e.get("loose") else 0
        for who, r in sorted(per.items(), key=lambda kv: kv[0] if kv[0] is not None else -1):
            p = self.players.get(who)
            name = ("%s %s" % (p.tag or ("bot" if not p.person else "?"), p.role)) if p else str(who)
            print("  smite (%s): %d strikes (%d reached nobody), heads off %d, floored %d, knocked back %d, shoved %d, "
                  "pucks knocked loose %d; checks braced at the boards %d" % (name, r["strikes"], r["empty"], r["head"],
                                                                             r["down"], r["back"], r["push"], r["loose"],
                                                                             r["braced"]))

    def sorcery(self):
        """The Sorcerer (#126, #159): per Sorcerer, freezes (and how many took the puck off a carrier), presses with
        the puck out of reach (no cast), and loose pucks her magic drew to her stick."""
        if not self.sorc_ev:
            return
        per = {}
        for e in self.sorc_ev:
            who = e.get("who")
            r = per.setdefault(who, {"freeze": 0, "carried": 0, "freeze_none": 0, "attract": 0})
            r[e["kind"]] += 1
            if e["kind"] == "freeze" and int(e.get("from", -1)) >= 0:
                r["carried"] += 1
        for who, r in sorted(per.items(), key=lambda kv: kv[0] if kv[0] is not None else -1):
            p = self.players.get(who)
            name = ("%s %s" % (p.tag or ("bot" if not p.person else "?"), p.role)) if p else str(who)
            print("  sorcery (%s): %d freezes (%d off a carrier), %d presses out of reach; loose pucks drawn to her "
                  "stick %d" % (name, r["freeze"], r["carried"], r["freeze_none"], r["attract"]))
    def roots(self):
        """The Druid's roots: per Druid, casts and who they held by class (#156: a line of roots that holds every opponent
        on it; older logs, #141: one trip per cast, `target`), casts that held nobody, Y pressed with the puck (no cast;
        before #156 "nobody in the crosshair"), and stick checkers the thorns tangled. Practice too."""
        if not self.roots_ev:
            return
        per = {}
        for e in self.roots_ev:
            r = per.setdefault(e.get("who"), {"casts": 0, "held": 0, "empty": 0, "loose": 0, "none": 0, "thorns": 0,
                                              "by": {}})
            if e["kind"] == "roots_none":
                r["none"] += 1
                continue
            if e["kind"] == "thorns":
                r["thorns"] += 1
                continue
            r["casts"] += 1
            got = list(e.get("held", [])) if "held" in e else ([e.get("target")] if int(e.get("target", -1)) >= 0 else [])
            r["loose"] += 1 if e.get("puck") else 0
            if not got:
                r["empty"] += 1
            for h in got:
                r["held"] += 1
                t = self.players.get(h)
                cls = t.role if t else "?"
                r["by"][cls] = r["by"].get(cls, 0) + 1
        for who, r in sorted(per.items(), key=lambda kv: kv[0] if kv[0] is not None else -1):
            p = self.players.get(who)
            name = ("%s %s" % (p.tag or ("bot" if not p.person else "?"), p.role)) if p else str(who)
            by = ", ".join("%s %d" % kv for kv in sorted(r["by"].items())) or "-"
            print("  roots (%s): %d casts, %d skaters held (%s), %d held nobody; pucks knocked loose (before #156) %d; "
                  "Y with no cast %d; thorns tangled %d stick checks"
                  % (name, r["casts"], r["held"], by, r["empty"], r["loose"], r["none"], r["thorns"]))

    def goalies(self):
        gs = [p for p in self.players.values() if p.role == "goalie"]
        shots = {0: 0, 1: 0}
        goals = {0: 0, 1: 0}
        for p in self.players.values():
            if p.role != "goalie":
                shots[1 - p.team] += len(p.shots)
        for e in self.ev:
            if e.get("kind") == "goal":
                goals[1 - e.get("team", 0)] += 1
        # #107: icing and offside calls (whistles with why "icing" / "offside"), by the offending team
        calls = [e for e in self.ev if e.get("kind") == "whistle" and e.get("why") in ("icing", "offside")]
        if calls or any(e.get("kind") == "offside_delayed" for e in self.ev):
            print("  rules: " + ", ".join("%s %d (team 0: %d, team 1: %d)" % (w, sum(1 for e in calls if e["why"] == w),
                  sum(1 for e in calls if e["why"] == w and e.get("team") == 0), sum(1 for e in calls if e["why"] == w and e.get("team") == 1))
                  for w in ("icing", "offside")) + "; delayed offsides %d, tag-ups %d" % (
                  sum(1 for e in self.ev if e.get("kind") == "offside_delayed"), sum(1 for e in self.ev if e.get("kind") == "onside")))
        if gs:
            print("  goalies: " + "; ".join("%s %s: %d saves (%d covered, held for a whistle), %d goals against of %d shots"
                                            % (g.faction.capitalize(), g.cls(), g.saves, g.covers, goals[g.team], shots[g.team])
                                            for g in sorted(gs, key=lambda g: g.team)))
        # #55, the owner: "keep track of the goalie's save percentage vs shots as part of the testing report" (target
        # about 75%): on-target shots against each goalie, from the sim's shot_end events (logs from before it have none).
        ends = [e for e in self.ev if e.get("kind") == "shot_end" and e.get("on_target")]
        if gs and ends:
            tot = {"save": 0, "goal": 0}
            for g in sorted(gs, key=lambda g: g.team):
                f = {"save": 0, "goal": 0, "block": 0, "other": 0, "people_save": 0, "people_goal": 0}
                for e in ends:
                    if 1 - e.get("team", 0) != g.team:
                        continue
                    res = e.get("result", "other")
                    f[res if res in f else "other"] += 1
                    shooter = self.players.get(e.get("who"))
                    if shooter is not None and shooter.person and res in ("save", "goal"):
                        f["people_" + res] += 1
                tot["save"] += f["save"]
                tot["goal"] += f["goal"]
                print("  %s %s save %%: %s (on-target shots against %d: saved %d, goals %d, blocked %d, other %d; target "
                      "about 75%%); people's shots: saved %d, goals %d"
                      % (g.faction.capitalize(), g.cls(), save_pct(f["save"], f["goal"]),
                         f["save"] + f["goal"] + f["block"] + f["other"], f["save"], f["goal"], f["block"], f["other"],
                         f["people_save"], f["people_goal"]))
            print("  both goalies: save %% %s (saved %d, goals %d; target about 75%%)"
                  % (save_pct(tot["save"], tot["goal"]), tot["save"], tot["goal"]))
        # #106: a goalie out of its net for a loose puck (goalie_out), and what it did with it (goalie_play's how)
        for g in sorted(gs, key=lambda g: g.team):
            outs = sum(1 for e in self.ev if e.get("kind") == "goalie_out" and e.get("who") == g.id)
            hows = {}
            for e in self.ev:
                if e.get("kind") == "goalie_play" and e.get("who") == g.id:
                    hows[e.get("how", "?")] = hows.get(e.get("how", "?"), 0) + 1
            if outs or hows:
                print("  %s %s out of its net for a loose puck: %d times; %s" % (g.faction.capitalize(), g.cls(), outs,
                      ", ".join("%s %d" % kv for kv in sorted(hows.items())) or "turned back every time"))

    # --- releases: what each person did as the puck left, and where it went ---

    def releases(self, show_all):
        if not self.people:
            return
        print()
        if not self.rel:
            self.releases_v1()
            return
        print("  Releases (people: every shot and pass, at its tick)")
        for p in self.people:
            rs = [d for d in self.rel if d.get("who") == p.id]
            if not rs:
                print("    %s: none" % p.short())
                continue
            ev = {k: sum(1 for d in rs if d.get("ev") == k) for k in ("shot", "pass")}
            via = {k: sum(1 for d in rs if d.get("via") == k) for k in ("press", "pass", "spin", "one_timer")}
            print("    %s: %d (shots %d, passes %d; LT let go %d, A let go %d, out of a spin %d, one-timers %d)" % (
                p.short(), len(rs), ev["shot"], ev["pass"], via["press"], via["pass"], via["spin"], via["one_timer"]))
            cross = [d for d in rs if d.get("how") not in ("stick", "ahead")]
            stick = [d for d in rs if d.get("how") == "stick"]
            ahead = [d for d in rs if d.get("how") == "ahead"]
            on = {}
            for d in cross:
                k = (d.get("on") or {}).get("kind", "no aim")
                on[k] = on.get(k, 0) + 1
            print("      the crosshair's way %d (on: %s), the left stick's way %d, straight ahead (A, the stick centred) %d" % (
                len(cross), ", ".join("%s %d" % kv for kv in sorted(on.items(), key=lambda x: -x[1])) or "-", len(stick),
                len(ahead)))
            dp = [d for d in rs if d.get("dir_pass")]
            meters = [d["meter"] for d in rs if d.get("via") == "press" and d.get("meter", -1) >= 0]
            pmeters = [d["meter"] for d in rs if d.get("via") == "pass" and d.get("meter", -1) >= 0]
            print("      %sshoot's meter at the release avg %s (%d past full), the pass's avg %s, power avg %s" % (
                "directional passing on for %d of %d; " % (len(dp), len(rs)) if self.v < 3 else "", avg(meters, 2),
                sum(1 for d in rs if d.get("falling")), avg(pmeters, 2),
                avg([d["power"] for d in rs if d.get("power") is not None], 2)))
            gold = [d.get("shot") for d in rs if d.get("perfect")]
            if gold:    # #329: let go in the meter's gold bands
                print("      perfect shots: wrist %d, slap %d" % (gold.count("wrist"), gold.count("slap")))
            # (#86: LT only shoots, so the stick pushed on a shot is no surprise; older logs' directional passing only)
            pushed = [d for d in cross if self.pushed(d) and self.v < 3]
            if pushed:
                why = {}
                for d in pushed:
                    why[d.get("why") or "?"] = why.get(d.get("why") or "?", 0) + 1
                print("      the stick pushed but the puck went the crosshair's way: %d (%s)" % (
                    len(pushed), ", ".join("%s %d" % kv for kv in sorted(why.items(), key=lambda x: -x[1]))))
                for d in pushed:
                    if d.get("dir_pass") or show_all:
                        print("        " + self.rel_line(d))
            if stick:
                good = [d for d in stick if d.get("off") is not None and d["off"] <= 5.0]
                print("      along the stick: %d, the puck within 5 degrees of the stick's way: %d" % (len(stick), len(good)))
                for d in stick:
                    print("        " + self.rel_line(d))
            odd = [d for d in rs if d.get("off") is not None and d["off"] > (25.0 if (d.get("on") or {}).get("kind") == "air"
                                                                              else 10.0)]
            if odd:
                print("      the puck went neither way `how` says (more than 10 degrees off; air 25): %d" % len(odd))
                for d in odd:
                    print("        " + self.rel_line(d))
            if ahead and show_all:
                for d in ahead:
                    print("        " + self.rel_line(d))
            if show_all:
                rest = [d for d in rs if d not in pushed and d not in stick and d not in odd and d not in ahead]
                for d in rest:
                    print("        " + self.rel_line(d))

    def pushed(self, d):
        """The left stick pushed at the release: the intent's (move, ls) or the device's (past 0.1 before its deadzone)."""
        mv = d.get("move") or [0, 0]
        ls = d.get("ls") or [0, 0]
        return math.hypot(mv[0], mv[-1]) > 0.001 or math.hypot(ls[0], ls[1]) > 0.001 or (d.get("raw") or 0) >= 0.1 \
            or (d.get("firm_ago") is not None and d["firm_ago"] <= 0.25)

    def rel_line(self, d):
        on = d.get("on") or {}
        who = on.get("who", -1)
        tgt = self.players.get(who).short() if who is not None and who >= 0 and who in self.players else ""
        bits = ["%s %s" % (mmss(d.get("t")), d.get("ev")),
                "via %s" % d.get("via") if d.get("via") != "press" else "",
                "meter %s" % num(d.get("meter"), 2) if d.get("meter", -1) is not None and d.get("meter", -1) >= 0 else "",
                "crosshair on %s%s" % (on.get("kind"), " " + tgt if tgt else ""),
                "dir pass %s" % ("on" if d.get("dir_pass") else "off") if "dir_pass" in d else "",
                "stick %s" % stick_words(d.get("ls")) if d.get("ls") is not None else "move %s" % d.get("move"),
                "(device %s, %.2f before its deadzone)" % (stick_words([d["stick"][0], d["stick"][1]]), d.get("raw", 0))
                if d.get("stick") is not None else "",
                "firm push %s s before" % num(d["firm_ago"], 2) if d.get("firm_ago") is not None and d["firm_ago"] < 1.0 else "",
                "-> %s%s" % (d.get("how"), (" (%s)" % d["why"]) if d.get("why") else "")]
        if d.get("taken"):
            bits.append("the puck taken in the same tick")
        elif d.get("hd") is not None:
            went = "went %s m/s at %s deg" % (num(d.get("speed"), 1), num(d["hd"], 0))
            if d.get("ls_rel") is not None:
                went = "pushed %s, went %s off it" % (rel_words(d["ls_rel"]), (num(d["ls_off"], 0) + " deg")
                                                    if d.get("ls_off") is not None else "?") + "; " + went
            bits.append(went + (", %s deg off the %s's way" % (num(d["off"], 0), d.get("how")) if d.get("off") is not None else ""))
        return ", ".join(b for b in bits if b)

    def releases_v1(self):
        """A version 1 log: no release records. The nearest 0.25 s sample before each shot and pass of a person's says
        roughly what the left stick and the crosshair were doing (not what the crosshair was on)."""
        print("  Releases (people; a version 1 log: no release records, so the nearest 0.25 s sample before each)")
        dp = self.info.get("dir_pass")
        for p in self.people:
            samp = [d for d in self.samples if d.get("id") == p.id]
            st = [d["t"] for d in samp]
            evs = [e for e in self.ev if e.get("kind") in ("shot", "pass") and e.get("who") == p.id]
            print("    %s: %d shots, %d passes; directional passing %s" % (
                p.short(), sum(1 for e in evs if e["kind"] == "shot"), sum(1 for e in evs if e["kind"] == "pass"), dp or "-"))
            for e in evs:
                k = bisect.bisect_right(st, e["t"] + 0.001) - 1
                held = next((samp[j] for j in range(k, -1, -1) if "S" in samp[j].get("btn", "")
                             and e["t"] - samp[j]["t"] <= 1.0), None)
                at = samp[k] if k >= 0 else None
                bits = []
                if held is not None:
                    bits.append("LT held at %s: the stick %s, the meter %s" % (
                        mmss(held["t"]), stick_words(ls_of(held.get("move"), held.get("aim"))), num(held.get("charge"), 2)))
                if at is not None and at is not held:
                    bits.append("at %s: the stick %s" % (mmss(at["t"]), stick_words(ls_of(at.get("move"), at.get("aim")))))
                print("      %s %s: %s" % (mmss(e["t"]), e["kind"], "; ".join(bits) or "no sample"))
            print("      (0.25 s apart: what the stick did in the tick the puck left isn't in a version 1 log)")

    def inputs(self):
        if not self.people or not self.ins:
            return
        print()
        print("  Inputs (people)")
        for p in self.people:
            ins = [d for d in self.ins if d.get("who") == p.id]
            sh = [d for d in ins if d.get("k") == "shoot"]
            downs = [d for d in sh if d.get("down")]
            ups = [d for d in sh if not d.get("down")]
            rel_t = set(round(d["t"], 3) for d in self.rel if d.get("who") == p.id)
            fakes_t = [d["t"] for d in self.fake_lines if d.get("who") == p.id]
            lost = 0
            for k, d in enumerate(downs):
                if not d.get("puck"):
                    continue
                up = next((u for u in ups if u["t"] > d["t"]), None)
                t1 = up["t"] if up else float("inf")
                if any(d["t"] <= x <= t1 for x in rel_t) or any(d["t"] <= x <= t1 for x in fakes_t):
                    continue
                lost += 1   # pressed with the puck, let go without a release or a fake: knocked off it, or play stopped
            ck = [d for d in ins if d.get("k") == "check"]
            bd = [d for d in ins if d.get("k") == "body"]   # LB / E, the body check (#75; before it, the check button)
            sp = [d for d in ins if d.get("k") == "special"]   # (version 2: the Dash, gone with #86)
            pa = [d for d in ins if d.get("k") == "pass" and d.get("down")]
            did = {}
            for d in sp:
                did[d.get("did") or "nothing (cooldown)"] = did.get(d.get("did") or "nothing (cooldown)", 0) + 1
            held_s = {"sprint": 0.0, "backward": 0.0}   # backward: RB / Z, skating backwards (#216)
            on_at = {}
            for d in ins:
                k = d.get("k")
                if k in held_s:
                    if d.get("on"):
                        on_at[k] = d["t"]
                    elif on_at.get(k) is not None:
                        held_s[k] += d["t"] - on_at[k]
                        on_at[k] = None
            soon = {}
            for d in self.early:
                if d.get("who") == p.id:
                    soon[d.get("key")] = soon.get(d.get("key"), 0) + 1
            sprint = held_s["sprint"]
            held = [d["held"] for d in ups if d.get("held", -1) >= 0]
            print("    %s" % p.name())
            print("      shoot pressed %d (%d with the puck), held %s s on average; fakes %d; wind-ups lost (no release, "
                  "no fake) %d" % (len(downs), sum(1 for d in downs if d.get("puck")), avg(held, 2), len(fakes_t), lost))
            print("      check button %d: dekes %d, checks %d, stick checks %d, nothing (cooldown) %d; body check %d (thrown %d%s); "
                  "%s" % (
                len(ck), sum(1 for d in ck if d.get("did") == "deke"), sum(1 for d in ck if d.get("did") == "check"),
                sum(1 for d in ck if d.get("did") in ("poke", "stick", "wait")), sum(1 for d in ck if not d.get("did")), len(bd),
                sum(1 for d in bd if d.get("did") == "check"), "".join(
                    ", %s %d" % (w, sum(1 for d in bd if d.get("why") == w)) for w in sorted({d["why"] for d in bd if d.get("why")})),
                "class move %d: %s" % (len(sp), ", ".join("%s %d" % kv for kv in did.items()) or "-") if self.v < 3 else
                "A pressed %d: passes charged %d, blocks %d%s" % (len(pa), sum(1 for d in pa if d.get("did") == "charge"),
                    sum(1 for d in pa if d.get("did") == "block"),
                    (", calls for a pass %d" % sum(1 for d in pa if d.get("did") == "call"))
                    if any(d.get("did") == "call" for d in pa) else "")))
            if soon:
                print("      pressed a moment too soon and done after all (counted as nothing or waiting above): %s"
                      % ", ".join("%s %d" % kv for kv in sorted(soon.items())))
            print("      sprint held %.0f s, backwards held %.0f s, hockey stop pressed %d, puck cam switched %d, quick turns "
                  "%d; left stick lines %d" % (sprint, held_s["backward"],
                                               sum(1 for d in ins if d.get("k") == "stop" and d.get("on")),
                                sum(1 for d in ins if d.get("k") == "puck_cam"),
                                sum(1 for d in ins if d.get("k") == "quick_turn"),
                                sum(1 for d in self.ls if d.get("who") == p.id)))

    def score_list(self):
        print()
        if not self.goals:
            print("  Goals: none")
            return
        print("  Goals")
        for g, ch in self.goals:
            by = self.players.get(g.get("who"))
            team = g.get("team", 0)
            head = "    %s  %s goal by %s" % (mmss(g["t"]), self.factions[team].upper() if team < len(self.factions) else team,
                                           by.short() if by else "nobody (an own goal)")
            if ch is None:
                print(head)
                continue
            last = ch["carries"][-1]
            se = last.get("end_e") or {}
            shot = se.get("_shot")
            what = ""
            if shot:
                what = "a shot from %s m, power %s%s%s%s" % (num(shot["dist"]), num(shot["power"], 2),
                                                           ", lifted" if shot["lifted"] else "", ", one-timer" if shot["one_timer"] else "",
                                                           ", out of a spin" if shot["spin"] else "")
            elif se.get("kind") == "pass":
                what = "a pass that went in"
            print(head + ": %s; %d pass%s, %d skater%s, %.1f s from %s" % (
                what or "-", ch["passes"], "" if ch["passes"] == 1 else "es", len(ch["who"]), "" if len(ch["who"]) == 1 else "s",
                g["t"] - ch["t0"], {"receive": "a pickup", "cover": "a goalie's cover", "given": "a catch or a hand-back"}.get(ch["carries"][0]["start"], "?")))
            print("          " + self.chain_text(ch))
        solo = sum(1 for g, ch in self.goals if ch is not None and ch["passes"] == 0)
        print("    %d of %d goals had no pass in the possession before them" % (solo, len(self.goals)))

    def chain_text(self, ch):
        parts = []
        cs = ch["carries"]
        for k, c in enumerate(cs):
            p = self.players.get(c["who"])
            who = p.short() if p else "?"
            if k == 0:
                lead = "picked up by"
            else:
                prev = cs[k - 1]
                lead = {"pass": "pass %s m to" % num(flat(prev["p1"], c["p0"]), 0), "shot": "rebound to",
                        "stolen": "stolen, back to", "floored": "knocked loose, back to"}.get(prev["end"], prev["end"] + ", then")
            parts.append("%s %s %s m" % (lead, who, num(c["path"], 0)))
        parts.append(cs[-1]["end"])
        return " > ".join(parts)

    def possessions(self):
        ch = [c for c in self.chains]
        if not ch:
            return
        print()
        print("  Possessions (one team's carries in a row)")
        print("    %d, %.1f s and %.1f passes each on average; ended: %s" % (
            len(ch), mean([c["t1"] - c["t0"] for c in ch]), mean([c["passes"] for c in ch]),
            ", ".join("%s %d" % (k, sum(1 for c in ch if c["end"] == k))
                      for k in ("goal", "shot, no goal", "pass lost", "stolen", "knocked off it", "play stopped", "time", "lost")
                      if any(c["end"] == k for c in ch))))
        for label, f in (("no pass", lambda c: c["passes"] == 0), ("1 pass", lambda c: c["passes"] == 1),
                         ("2+ passes", lambda c: c["passes"] >= 2)):
            part = [c for c in ch if f(c)]
            if part:
                sc = sum(1 for c in part if c["end"] == "goal")
                print("    %-10s %3d, %2d scored (%s), %.1f m carried each" % (label, len(part), sc, pct(sc, len(part)),
                                                                            mean([c["path"] for c in part])))
        poss = (self.end or {}).get("possession")
        for team in (0, 1):
            part = [c for c in ch if c["team"] == team]
            if part:
                print("    %-11s %d possessions, %d scored, %.1f passes each%s" % (
                    self.factions[team].capitalize(), len(part), sum(1 for c in part if c["end"] == "goal"),
                    mean([c["passes"] for c in part]), (", the puck %.0f s" % poss[team]) if poss else ""))

    def rink_use(self):
        snaps = [s for s in self.snaps if s.get("ph") == "play"]
        if not snaps:
            return
        print()
        print("  The rink (play only; zones by the blue lines at %.1f m, the rink %.0f m wide)" % (self.blue, 2 * self.hw))
        groups = {"everyone": [], "people": [], "bots": [], "carrier": []}
        near = []
        for s in snaps:
            r = s["r"]
            for i, x in enumerate(r):
                p = self.players.get(i)
                if p is None or p.role == "goalie":
                    continue
                item = ([x[0], x[1]], p.team)
                groups["everyone"].append(item)
                groups["people" if p.person else "bots"].append(item)
                if x[4]:
                    groups["carrier"].append(item)
                    opp = [y for j, y in enumerate(r) if self.team_of(j) not in (p.team, -1)
                           and self.players[j].role != "goalie" and y[3] not in ("down", "getup")]
                    if opp:
                        near.append(min(flat([x[0], x[1]], [y[0], y[1]]) for y in opp))
        names = ["own zone", "neutral", "attacking zone"]

        def zone(p, team):
            z = p[1] * self.sign(team)
            return 0 if z < -self.blue else (2 if z > self.blue else 1)

        for g in ("everyone", "people", "bots", "carrier"):
            v = groups[g]
            if not v:
                continue
            c = [0, 0, 0]
            for p, team in v:
                c[zone(p, team)] += 1
            print("    %-9s %s" % (g, "   ".join("%s %s" % (names[i], pct(c[i], len(v))) for i in range(3))))
        lane_w = 2 * self.hw / 5
        print("    five lanes across (%.1f m each, left to right as team 0 attacks):" % lane_w)
        for g in ("everyone", "people", "carrier"):
            v = groups[g]
            if not v:
                continue
            c = [0] * 5
            for p, team in v:
                c[min(4, max(0, int((self.hw - p[0]) / lane_w)))] += 1
            print("      %-9s %s" % (g, "  ".join("%4s" % pct(c[i], len(v)) for i in range(5))))
        print("    spread across (std of x): everyone %.1f m, carriers %.1f m (even over the width: %.1f m)" % (
            std([p[0] for p, _ in groups["everyone"]]), std([p[0] for p, _ in groups["carrier"]]), 2 * self.hw / math.sqrt(12)))
        if near:
            print("    nearest opponent on their feet to the carrier: %.1f m on average, under 3 m %s of the time" % (
                mean(near), pct(sum(1 for d in near if d < 3.0), len(near))))
        passes = [x for p in self.players.values() for x in p.passes if x["dir"] and x["outcome"] in ("caught", "picked off")]
        if passes:
            print("    passes that reached someone (%d): forward %s, sideways %s, back %s" % (
                len(passes), pct(sum(1 for x in passes if x["dir"] == "forward"), len(passes)),
                pct(sum(1 for x in passes if x["dir"] == "sideways"), len(passes)),
                pct(sum(1 for x in passes if x["dir"] == "back"), len(passes))))


# --- the session ---

FAIR = {"draws": "faceoffs", "perfect": "gold shots", "same_spot": "aim", "twitch": "aim", "holds": "holds", "no_aim": "input", "messages": "messages"}


def fair_text(d, names):
    """A "fair" line (#548; the play log's header has its fields) as text lines: a person's numbers and what stands out."""
    flags = d.get("flags") or {}
    if d.get("side") == "client":
        first = d.get("first") or {}
        sc, seen = d.get("score") or ["?", "?"], d.get("counted") or ["?", "?"]
        out = ["the match shown by the host, number %s: final score %s - %s, goals seen %s - %s" % (d.get("match", "?"), sc[0], sc[1], seen[0], seen[1])]
        return out + ["  >> %s (%s%s)" % (k, v, ", first at tick %s" % first[k] if k in first else "") for k, v in flags.items()]
    out = []
    if "draws" in d:
        dr, pf, am, ho = d["draws"], d.get("perfect", {}), d.get("aim", {}), d.get("holds", {})
        out.append("%s: %d draws (%.2f s after the landing, spread %.3f, %d too soon); %d of %d shots gold (spread %.3f); %d at the net, "
                   "%d through one spot; %d of %d holds put right; %.0f ms there and back" % (
                       names.get(d.get("who"), "skater %s" % d.get("who")), dr.get("n", 0), dr.get("mean", 0), dr.get("spread", 0), dr.get("jumps", 0),
                       pf.get("in", 0), pf.get("n", 0), pf.get("spread", 0), am.get("n", 0), am.get("same", 0), ho.get("cut", 0), ho.get("n", 0),
                       1000 * d.get("rtt", 0)))
    return out + ["  >> %s: %s" % (FAIR.get(k, k), v) for k, v in flags.items()]


def fair_play(lines):
    """Online (#548): the newest numbers of each person on another PC, match by match, and what stands out."""
    names, n, shown = {}, 0, []
    for d in lines:
        if d.get("kind") == "start":
            n = d.get("n", n + 1)
            names = dict((p.get("id"), "%s %s" % (p.get("tag") or p.get("person"), CLASS.get(p.get("role"), p.get("role"))))
                         for p in d.get("lineup", []) if p.get("person"))
        elif d.get("kind") == "fair":
            shown += [("match %s  " % n if n and not l.startswith("  ") and d.get("side") != "client" else "") + l for l in fair_text(d, names)]
    if shown:
        print()
        print("  FAIR PLAY, people on other PCs since the host began (>> is worth a look, not proof: lag, luck and skill all look odd at times)")
        for l in shown:
            print("    " + l)


def report(path, show_all=False):
    lines = load(path)
    head, matches, before = split_matches(lines)
    print("Session %s   %s" % (os.path.basename(os.path.dirname(path)), path))
    if head:
        git = head.get("git") or {}
        print("  started %s, Godot %s, %s, %s%s" % (
            head.get("date", "?"), head.get("godot", "?"),
            ("commit %s on %s" % (str(git.get("commit", "?"))[:9], git.get("branch", "?"))) if git
            else ("build %s" % head["build"] if head.get("build") else "no git"),
            head.get("display", "?"), (", window %s" % "x".join(str(v) for v in head["window"]))
            if head.get("window") and head["window"][0] else ""))
        if head.get("args"):
            print("  args: " + " ".join(head["args"]))
        r = head.get("rink", {})
        if r:
            print("  rink %.0f x %.0f m, nets %.2f m wide, blue lines at %.1f m" % (
                2 * r.get("HALF_L", 0), 2 * r.get("HALF_W", 0), r.get("NET_W", 0), r.get("BLUE_Z", 0)))
    else:
        print("  a version 1 log (one match a folder, before #68)")
    if not matches:
        print("  no matches recorded")
    for start, rest in matches:
        Match(head, start, rest).report(show_all)
    fair_play(lines)
    quit_line = next((d for d in lines if d.get("kind") == "quit"), None)
    print()
    if head:
        print("  closed: %s" % (quit_line.get("how") if quit_line else "no quit line (the game crashed, or is still running)"))


def resolve(arg):
    """The logs to read for an argument: a session name, a session folder, its log.jsonl, a folder of sessions (its
    newest), a sent match (.jsonl.gz, #399) or a folder of them (every one, by name: oldest first). [] none."""
    for cand in (arg, os.path.join(BASE, arg)):
        if os.path.isfile(cand):
            return [cand]
        if os.path.isdir(cand):
            if is_session(cand):
                return [os.path.join(cand, "log.jsonl")]
            sent = sorted(f for f in os.listdir(cand) if f.endswith(".jsonl.gz"))
            if sent:
                return [os.path.join(cand, f) for f in sent]
            inner = sessions(cand)
            if inner:
                return [os.path.join(cand, inner[0], "log.jsonl")]
    return []


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    flags = [a for a in sys.argv[1:] if a.startswith("--")]
    show_all = "--releases" in flags
    if "--list" in flags:
        base = args[0] if args else BASE
        for s in sessions(base):
            lines = load(os.path.join(base, s, "log.jsonl"))
            starts = [d for d in lines if d.get("kind") == "start"]
            ends = [d for d in lines if d.get("kind") == "end"]
            people = sorted(set("%s %s" % (d.get("tag") or d.get("person"), CLASS.get(d.get("role"), d.get("role")))
                                for st in starts for d in st.get("lineup", []) if d.get("person")))
            kinds = sorted(set("practice" if st.get("practice") else "match" for st in starts))
            print("%s   %d %s   %s   %s" % (s, len(starts), "/".join(kinds) or "-",
                                         ", ".join("%d-%d" % tuple(e.get("score", [0, 0])) for e in ends) or "-",
                                         ", ".join(people) or "-"))
        return
    if args:
        paths = []
        for a in args:
            p = resolve(a)
            if not p:
                sys.exit("No such session: %s" % a)
            paths.extend(p)
    else:
        names = sessions()
        if not names:
            sys.exit("No sessions recorded yet under %s. They are written while people play." % BASE)
        names = list(reversed(names)) if "--all" in flags else names[:1]
        paths = [os.path.join(BASE, n, "log.jsonl") for n in names]
    for k, p in enumerate(paths):
        if k:
            print()
        report(p, show_all)


if __name__ == "__main__":
    main()
