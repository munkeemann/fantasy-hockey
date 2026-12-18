"""Every shot in play logs, by people and by bots, side by side (#129: "explain why AI is so much better at scoring").

    python tools/shot_review.py SESSION [SESSION ...] [--shots] [--matches=practice|match|all]

SESSION is a session folder name (2026-12-13_10-02-59, looked up in the sessions folder), a folder, or a log.jsonl;
tools/shot_log.gd writes bot-only logs in the same shape. For each shot: who (person or bot, class), from where
(distance and angle to the net), speed (the shot event's power times 38 m/s), what kind (rebound, one-timer, off a
pass, after a deke, breakaway, from the point), the time the goalie had (since the puck last changed owner or way),
how far the goalie stood from the shot's line when it went, the passes in the build-up, where it crossed the goal line
(across the net and how high) and how it ended. Then the same in tables, people against bots. --shots lists every shot.
Version 1 logs (before 13 Dec, 10 am) have no positions on events: positions come from the once-a-second lines and
are rougher, and the goalie's distance from the line is left out there.
"""
import json
import math
import os
import sys
from collections import defaultdict

GOAL_Z = 29.25           # the logs carry their own (session line, rink.GOAL_Z); these are the fallbacks
NET_W = 2.35
POINT_D = 14.0           # "from the point": this far out or more
CATCH_MAX = 33.0         # m/s: Goalie.CATCH_MAX, the glove catches anything slower
# What changes the puck's way or owner (the goalie has to set again): the shooter's own dekes count too.
DIR_EVENTS = {"pass", "receive", "steal", "boards", "post", "save", "faceoff", "block", "deflect", "fetch"}


def sessions_dir():
    base = os.environ.get("APPDATA", "")
    return os.path.join(base, "Godot", "app_userdata", "Frostbreak", "sessions")


def find_log(name):
    for p in (name, os.path.join(name, "log.jsonl"), os.path.join(sessions_dir(), name, "log.jsonl")):
        if os.path.isfile(p):
            return p
    sys.exit("no log: %s" % name)


def read_matches(path):
    """Splits a log into matches: [{start, events (in order), end, session, path}]."""
    session = {}
    matches = []
    cur = None
    for line in open(path, encoding="utf-8"):
        line = line.strip()
        if not line:
            continue
        try:
            e = json.loads(line)
        except ValueError:
            continue
        k = e.get("kind")
        if k == "session":
            session = e
        elif k == "start":
            cur = {"start": e, "events": [], "end": None, "session": session, "path": path}
            matches.append(cur)
        elif cur is not None:
            if k == "end":
                cur["end"] = e
            else:
                cur["events"].append(e)
    return matches


class Track:
    """Where each skater was at a time, from whatever the log has (events' @p, snapshots, version 1's lines)."""

    def __init__(self, events):
        self.pts = defaultdict(list)    # id -> [(t, x, z)]
        for e in events:
            t = e.get("t", 0.0)
            if "@p" in e:
                for i, p in enumerate(e["@p"]):
                    self.pts[i].append((t, p[0], p[1]))
            elif e["kind"] == "snap":
                for i, r in enumerate(e["r"]):
                    self.pts[i].append((t, r[0], r[1]))
            elif e["kind"] == "all":
                for i, r in enumerate(e["sk"]):
                    self.pts[i].append((t, r[0], r[1]))
            elif e["kind"] == "p" and "pos" in e:
                self.pts[e["id"]].append((t, e["pos"][0], e["pos"][2]))
        for i in self.pts:
            self.pts[i].sort()

    def at(self, i, t):
        pts = self.pts.get(i)
        if not pts:
            return None
        lo, hi = None, None
        for p in pts:
            if p[0] <= t:
                lo = p
            else:
                hi = p
                break
        if lo is None:
            return hi[1:]
        if hi is None or hi[0] == lo[0]:
            return lo[1:]
        f = (t - lo[0]) / (hi[0] - lo[0])
        return (lo[1] + (hi[1] - lo[1]) * f, lo[2] + (hi[2] - lo[2]) * f)


def vec(v):
    """A position as [x, y, z]; a Vector3 that went through JSON.stringify as "(x, y, z)" too."""
    if isinstance(v, str):
        return [float(x) for x in v.strip("()").split(",")]
    return v


def team_dir(team):
    return 1.0 if team == 0 else -1.0     # team 0 attacks +z


def shots_of(m):
    st = m["start"]
    lineup = {p["id"]: p for p in st["lineup"]}
    rink = m["session"].get("rink", {})
    gz = rink.get("GOAL_Z", GOAL_Z)
    net_w = rink.get("NET_W", NET_W)
    ev = m["events"]
    track = Track(ev)
    goalie_of = {}
    for p in st["lineup"]:
        if p["role"] == "goalie":
            goalie_of[p["team"]] = p["id"]
    out = []
    for i, e in enumerate(ev):
        if e["kind"] != "shot":
            continue
        t = e["t"]
        who = e["who"]
        me = lineup.get(who, {})
        team = me.get("team", 0)
        sg = team_dir(team)
        goal = (0.0, sg * gz)
        sp = tuple(e["@p"][who]) if "@p" in e else track.at(who, t)
        puck = (e["@k"][0], e["@k"][2]) if "@k" in e else sp
        if puck is None:
            continue
        dist = math.hypot(puck[0] - goal[0], puck[1] - goal[1])
        ang = math.degrees(math.atan2(abs(puck[0]), max(abs(goal[1] - puck[1]), 0.01)))
        # How it ended and where it crossed: the first contact after it, and the shot_end / goal lines.
        result, contact, ctype = "", None, ""
        for f in ev[i + 1:]:
            if f["t"] > t + 3.0 or f["kind"] == "shot":
                break
            k = f["kind"]
            if contact is None and not ctype and k in ("goal_line", "save", "post", "boards", "block", "receive",
                                                       "steal"):
                if k in ("goal_line", "save", "post", "boards"):
                    contact, ctype = vec(f.get("pos")), k
                else:
                    ctype = k
                    result = result or {"block": "blocked"}.get(k, "picked off")
            if k == "goal" and f.get("who") == who and result in ("", "blocked", "picked off"):
                result = "goal"
            if k == "shot_end" and f.get("who") == who:
                result = "goal" if f.get("result") == "goal" else (result or f.get("result", ""))
                break
            if k == "goal":
                break
        if not result:
            result = {"goal_line": "goal", "save": "save", "post": "post", "boards": "wide"}.get(ctype, "other")
        # Where it crossed the goal line (x across, from the middle; y up), on the line from the puck to the contact.
        cross_x = cross_y = None
        if contact is not None:
            cx, cy, cz = contact[0], contact[1], contact[2]
            if ctype == "goal_line":
                cross_x, cross_y = cx, cy
            else:
                dz = cz - puck[1]
                if abs(dz) > 0.3:
                    f = (goal[1] - puck[1]) / dz
                    cross_x = puck[0] + (cx - puck[0]) * f
                    cross_y = cy if ctype in ("save", "post") else None
        # The goalie: how far it stood from the shot's line, and from where the shot crossed.
        gid = goalie_of.get(1 - team)
        gp = tuple(e["@p"][gid]) if ("@p" in e and gid is not None and gid < len(e["@p"])) else None
        g_off = g_side = None
        if gp is not None and cross_x is not None:
            ax, az = puck
            bx, bz = cross_x, goal[1]
            L = math.hypot(bx - ax, bz - az)
            if L > 0.1:
                g_off = abs((bx - ax) * (az - gp[1]) - (ax - gp[0]) * (bz - az)) / L
            g_side = cross_x - gp[0]
        # Before it: time since this shooter got the puck, since the puck last changed way or owner, the passes in
        # the build-up (the team's passes since it won the puck), a deke, a save or post just before (rebound).
        got = None
        last_dir = None
        last_dir_kind = ""
        passes = 0
        deke_t = None
        rebound = False
        pass_in = False
        for f in reversed(ev[:i]):
            k = f["kind"]
            ft = f["t"]
            if t - ft > 30.0:
                break
            fw = f.get("who")
            if last_dir is None and k in DIR_EVENTS:
                last_dir, last_dir_kind = ft, k
            if k == "act" and fw == who and f.get("s") in ("deke", "spin"):
                if last_dir is None:
                    last_dir, last_dir_kind = ft, "deke"
                if deke_t is None and t - ft < 2.0:
                    deke_t = ft
            if k in ("receive", "steal", "fetch") and fw == who and got is None:
                got = ft
            if k in ("save", "post") and t - ft < 2.5 and got is not None and ft < got:
                rebound = True
            if got is not None and k == "pass" and lineup.get(fw, {}).get("team") == team and 0.0 <= got - ft < 2.5:
                pass_in = True
            # the build-up starts where the team last won the puck (a faceoff, the other side's pass / shot / steal)
            if k in ("faceoff", "goal"):
                break
            if fw is not None and fw in lineup and lineup[fw].get("team") != team and k in ("pass", "shot", "receive",
                                                                                           "steal"):
                break
            if k == "pass" and fw in lineup and lineup[fw].get("team") == team:
                passes += 1
        # Breakaway: no opponent skater (goalies aside) between the shooter and the net.
        alone = True
        for p in st["lineup"]:
            if p["team"] == team or p["role"] == "goalie":
                continue
            op = tuple(e["@p"][p["id"]]) if "@p" in e else track.at(p["id"], t)
            if op is None:
                continue
            if (op[1] - puck[1]) * sg > -0.5 and math.hypot(op[0] - puck[0], op[1] - puck[1]) < dist + 1.0:
                alone = False
                break
        kinds = []
        if e.get("one_timer"):
            kinds.append("one-timer")
        elif pass_in and got is not None and t - got < 1.5:
            kinds.append("off a pass")
        if rebound:
            kinds.append("rebound")
        if deke_t is not None:
            kinds.append("after a deke")
        if alone and not st.get("practice"):
            kinds.append("breakaway")
        if dist >= POINT_D:
            kinds.append("from the point")
        person = bool(me.get("person"))
        out.append({
            "t": t, "who": who, "person": person, "role": me.get("role", "?"), "team": team, "dist": dist,
            "angle": ang, "speed": e.get("speed", e.get("power", 0.0) * 38.0),   # the real speed (power stops at 38 m/s; old logs have only it)
            "lifted": e.get("lifted"), "one_timer": bool(e.get("one_timer")), "on_target": e.get("on_target"),
            "result": result, "cross_x": cross_x, "cross_y": cross_y, "net_w": net_w,
            "goalie_off": g_off, "goalie_side": g_side,
            "had": (t - got) if got is not None else None,
            "since_dir": (t - last_dir) if last_dir is not None else None, "since_kind": last_dir_kind,
            "passes": passes, "kinds": kinds or ["plain"], "practice": bool(st.get("practice")),
            "match": st.get("n", 1), "log": os.path.basename(os.path.dirname(m["path"])),
        })
    return out


def pct(a, b):
    return "%d%%" % round(100.0 * a / b) if b else "-"


def avg(xs):
    xs = [x for x in xs if x is not None]
    return sum(xs) / len(xs) if xs else None


def med(xs):
    xs = sorted(x for x in xs if x is not None)
    return xs[len(xs) // 2] if xs else None


def f1(x, fmt="%.1f"):
    return fmt % x if x is not None else "-"


def table(groups, title):
    print("\n" + title)
    print("| who | shots | goals | scored | on net | save % | dist m (med) | speed m/s (avg) | 33+ m/s | goalie's time s "
          "(med) | held s (med) | goalie off line m (med) | passes (avg) |")
    print("|---|---|---|---|---|---|---|---|---|---|---|---|---|")
    for name, ss in groups:
        if not ss:
            continue
        g = sum(1 for s in ss if s["result"] == "goal")
        sv = sum(1 for s in ss if s["result"] == "save")
        known = [s for s in ss if s["on_target"] is not None]
        ot = sum(1 for s in known if s["on_target"])
        fast = sum(1 for s in ss if s["speed"] >= CATCH_MAX)
        print("| %s | %d | %d | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s |" % (
            name, len(ss), g, pct(g, len(ss)), pct(ot, len(known)), pct(sv, sv + g), f1(med([s["dist"] for s in ss])),
            f1(avg([s["speed"] for s in ss])), pct(fast, len(ss)),
            f1(med([s["since_dir"] for s in ss]), "%.2f"), f1(med([s["had"] for s in ss]), "%.2f"),
            f1(med([s["goalie_off"] for s in ss]), "%.2f"), f1(avg([s["passes"] for s in ss]), "%.1f")))


def kinds_table(groups):
    names = ["plain", "one-timer", "off a pass", "rebound", "after a deke", "breakaway", "from the point"]
    print("\nShot types (shots / goals; a shot can be more than one)")
    print("| who | " + " | ".join(names) + " |")
    print("|---|" + "---|" * len(names))
    for name, ss in groups:
        if not ss:
            continue
        cells = []
        for k in names:
            n = [s for s in ss if k in s["kinds"]]
            cells.append("%d / %d" % (len(n), sum(1 for s in n if s["result"] == "goal")))
        print("| %s | %s |" % (name, " | ".join(cells)))


def band_table(groups, key, bands, title):
    print("\n" + title)
    print("| who | " + " | ".join(b[0] for b in bands) + " |")
    print("|---|" + "---|" * len(bands))
    for name, ss in groups:
        if not ss:
            continue
        cells = []
        for _, lo, hi in bands:
            n = [s for s in ss if s[key] is not None and lo <= s[key] < hi]
            g = sum(1 for s in n if s["result"] == "goal")
            cells.append("%d / %d (%s)" % (len(n), g, pct(g, len(n))))
        print("| %s | %s |" % (name, " | ".join(cells)))


def aim_table(groups):
    print("\nWhere shots crossed the goal line (across: the share of half the net from the middle, 1 = the post)")
    print("| who | crossed | middle third | outer two thirds | wide | low (< 0.5 m) | high | from the goalie m (med) |")
    print("|---|---|---|---|---|---|---|---|")
    for name, ss in groups:
        n = [s for s in ss if s["cross_x"] is not None]
        if not n:
            continue
        rel = [abs(s["cross_x"]) / (s["net_w"] * 0.5) for s in n]
        ys = [s["cross_y"] for s in n if s["cross_y"] is not None]
        print("| %s | %d | %s | %s | %s | %s | %s | %s |" % (
            name, len(n), pct(sum(1 for r in rel if r < 1 / 3), len(n)),
            pct(sum(1 for r in rel if 1 / 3 <= r <= 1.0), len(n)), pct(sum(1 for r in rel if r > 1.0), len(n)),
            pct(sum(1 for y in ys if y < 0.5), len(ys)), pct(sum(1 for y in ys if y >= 0.5), len(ys)),
            f1(med([abs(s["goalie_side"]) for s in n if s["goalie_side"] is not None]), "%.2f")))


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    flags = [a for a in sys.argv[1:] if a.startswith("--")]
    which = "all"
    for f in flags:
        if f.startswith("--matches="):
            which = f.split("=", 1)[1]
    shots = []
    for a in args:
        for m in read_matches(find_log(a)):
            if which == "practice" and not m["start"].get("practice"):
                continue
            if which == "match" and m["start"].get("practice"):
                continue
            shots += shots_of(m)
    if "--shots" in flags:
        print("| log | n | t | who | class | dist | angle | m/s | kinds | held s | goalie's time s (what) | passes "
              "| goalie off m | crossed x, y | result |")
        print("|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|")
        for s in shots:
            print("| %s | %d | %.1f | %s | %s | %.1f | %.0f | %.1f | %s | %s | %s (%s) | %d | %s | %s, %s | %s |" % (
                s["log"], s["match"], s["t"], "person" if s["person"] else "bot", s["role"], s["dist"], s["angle"],
                s["speed"], ", ".join(s["kinds"]), f1(s["had"], "%.2f"), f1(s["since_dir"], "%.2f"), s["since_kind"],
                s["passes"], f1(s["goalie_off"], "%.2f"), f1(s["cross_x"], "%.2f"), f1(s["cross_y"], "%.2f"),
                s["result"]))
    people = [s for s in shots if s["person"]]
    bots = [s for s in shots if not s["person"]]
    groups = [("people", people), ("bots", bots)]
    for r in ("heavy", "medium", "light", "ranger", "paladin", "sorcerer", "druid",
              "cleric", "rogue"):
        groups.append(("people, %s" % r, [s for s in people if s["role"] == r]))
        groups.append(("bots, %s" % r, [s for s in bots if s["role"] == r]))
    table(groups, "Shots")
    top = [("people", people), ("bots", bots)]
    kinds_table(top)
    band_table(top, "dist", [("< 6 m", 0, 6), ("6-9 m", 6, 9), ("9-14 m", 9, 14), ("14+ m", 14, 999)],
               "By distance (shots / goals (scored))")
    band_table(top, "speed", [("< 20 m/s", 0, 20), ("20-26", 20, 26), ("26-33", 26, 33),
                              ("33+ (past the glove's catch)", 33, 99)], "By shot speed (shots / goals (scored))")
    band_table(top, "since_dir", [("< 0.3 s", 0, 0.3), ("0.3-0.6 s", 0.3, 0.6), ("0.6-1.2 s", 0.6, 1.2),
                                  ("1.2+ s", 1.2, 999)],
               "By the goalie's time: since the puck last changed way or owner (shots / goals (scored))")
    band_table(top, "goalie_off", [("< 0.3 m", 0, 0.3), ("0.3-0.7 m", 0.3, 0.7), ("0.7+ m", 0.7, 99)],
               "By the goalie's distance from the shot's line as it went (shots / goals (scored))")
    aim_table(top)


if __name__ == "__main__":
    main()
