"""The balance suite's numbers in the terms people ask about (ticket 243): what each class does in each part (HEAD), the
saved runs (docs/balance/results_*.json), a new run set against a saved one (`compare`), and the tables and charts of the
report (`write`). Used by tools/balance_suite.py."""
import csv
import datetime
import json
import math
import os
import subprocess

EIGHT = ["barbarian", "paladin", "monk", "ranger", "druid", "sorcerer", "cleric", "rogue"]
NINE = EIGHT + ["orc"]
NEW = ["dragon", "bulwark", "riftweaver", "bard"]      # the December classes (#447): not in runs saved before them
RANKED = NINE + NEW
ABILITIES = {"swing": "barbarian", "smite": "paladin", "flurry": "monk", "freeze": "sorcerer", "arrow": "ranger",
             "roots": "druid", "smoke": "rogue", "shield": "cleric", "blast": "barbarian", "holy_light": "paladin",
             "burst": "monk", "rocket": "ranger", "penguin": "druid", "mirrors": "sorcerer", "sneak": "rogue",
             "guided": "cleric", "breath": "dragon", "fire_puck": "dragon", "ward": "bulwark", "ward_pass": "bulwark",
             "blink": "riftweaver", "blink_loose": "riftweaver", "chord": "bard"}
PUCK = ["blast", "holy_light", "burst", "rocket", "penguin", "mirrors", "sneak", "guided", "fire_puck", "ward_pass", "blink"]
MOVE = ("moving", "cross")
QUICK_SHOTS = ("snap", "wrist")
# tools/balance/shooting.gd's spots: CLOSE (MOVING_SPOTS, the only ones at "cross"), the rest of SPOTS, and PLACES (#377,
# the owner's picture). The rows from before #377 keep to the spots they had, so old runs still compare.
CLOSE = ("close", "slot", "wing_glove", "wing_blocker")
OLD_SPOTS = CLOSE + ("high", "sharp", "point", "long")
PLACES = ("dot_glove", "dot_blocker", "between", "top_glove", "top_blocker", "corner_glove", "corner_blocker")
SPOT_ORDER = OLD_SPOTS + PLACES

def armed_hole(k, c):
    """A holes-drill key that is class c's shot with Y first (the Rogue's: a teammate's through her smoke)."""
    if c == "rogue":
        return k[0] == "holes" and k[1] == "sniper" and k[5] == "smoke"
    return k[0] == "holes" and k[1] == c and k[5] == "armed"


# What is asked of each class: (part, label, metric, unit, which keys: a function of the key's pieces and the class).
# "%" a share, "s" seconds, "" a plain number. Pairs of classes are averaged over the eight first classes' places, no orc
# and no December class: a new class is measured against the same eight as the old ones, and their numbers never move for it.
HEAD = [
    ("shoot", "shots scored, goalie on the move", "goal", "%",
     lambda k, c: k[0] == "shoot" and k[1] == c and k[2] in QUICK_SHOTS and k[3] in CLOSE and k[4] in MOVE and k[5] == "plain"),
    ("shoot", "the same with Y first", "goal", "%",
     lambda k, c: k[0] == "shoot" and k[1] == c and k[2] in QUICK_SHOTS and k[3] in CLOSE and k[4] in MOVE and k[5] == "armed"),
    ("shoot", "save % against him, on the move", "save", "%",
     lambda k, c: k[0] == "shoot" and k[1] == c and k[2] in QUICK_SHOTS and k[3] in CLOSE and k[4] in MOVE and k[5] == "plain"),
    ("shoot", "shots scored, goalie set", "goal", "%",
     lambda k, c: k[0] == "shoot" and k[1] == c and k[2] in QUICK_SHOTS and k[3] in OLD_SPOTS and k[4] == "set" and k[5] == "plain"),
    ("shoot", "goalie set, with Y first", "goal", "%",
     lambda k, c: k[0] == "shoot" and k[1] == c and k[2] in QUICK_SHOTS and k[3] in OLD_SPOTS and k[4] == "set" and k[5] == "armed"),
    ("shoot", "a teammate's shot through her smoke", "goal", "%",
     lambda k, c: c == "rogue" and k[0] == "shoot" and k[1] == "sniper" and k[2] in QUICK_SHOTS and k[5] == "smoke"),
    ("shoot", "every spot and opening, goalie set", "goal", "%",
     lambda k, c: k[0] == "holes" and k[1] == c and k[3] == "set" and k[5] == "plain"),
    ("shoot", "... with Y first", "goal", "%", lambda k, c: armed_hole(k, c) and k[3] == "set"),
    ("shoot", "every spot and opening, skating across", "goal", "%",
     lambda k, c: k[0] == "holes" and k[1] == c and k[3] == "moving" and k[5] == "plain"),
    ("shoot", "... with Y first", "goal", "%", lambda k, c: armed_hole(k, c) and k[3] == "moving"),
    ("shoot", "every spot and opening, skating in", "goal", "%",
     lambda k, c: k[0] == "holes" and k[1] == c and k[3] == "skating" and k[5] == "plain"),
    ("shoot", "... with Y first", "goal", "%", lambda k, c: armed_hole(k, c) and k[3] == "skating"),
    ("shoot", "slaps scored", "goal", "%",
     lambda k, c: k[0] == "shoot" and k[1] == c and k[2] == "slap" and k[3] in CLOSE and k[4] in MOVE and k[5] == "plain"),
    ("shoot", "a person's aim", "goal", "%", lambda k, c: k[0] == "person" and k[1] == c and k[5] == "plain"),
    ("shoot", "a person's aim, with Y first", "goal", "%",
     lambda k, c: k[0] == "person" and k[1] == c and k[5] == "armed"),
    ("shoot", "through a defender, with Y first", "goal", "%",
     lambda k, c: k[0] == "through" and k[1] == c and k[3] == "armed"),
    ("tips", "tip-ins touched", "touch", "%", lambda k, c: k == ["tip", c, "top"]),
    ("tips", "tip-ins scored", "goal", "%", lambda k, c: k == ["tip", c, "top"]),
    ("tips", "one-timers scored, full meter", "goal", "%", lambda k, c: k == ["onetimer", c, "top"]),
    ("tips", "one-timers scored, middling meter", "goal", "%", lambda k, c: k == ["onetimer", c, "mid"]),
    ("pass", "passes caught, skating", "complete", "%", lambda k, c: k == ["pass", c, "moving"]),
    ("pass", "passes caught, pressed", "complete", "%", lambda k, c: k == ["pass", c, "pressed"]),
    ("pass", "pressed, with Y", "complete", "%", lambda k, c: k == ["pass", c, "pressed_y"]),
    ("check", "body checks that free the puck, open ice", "loose", "%",
     lambda k, c: k[0] == "check" and k[1] == c and k[2] in EIGHT and k[3] == "open" and k[4] == "plain"),
    ("check", "... along the boards", "loose", "%",
     lambda k, c: k[0] == "check" and k[1] == c and k[2] in EIGHT and k[3] == "boards" and k[4] == "plain"),
    ("check", "body checks that floor the carrier", "down", "%",
     lambda k, c: k[0] == "check" and k[1] == c and k[2] in EIGHT and k[3] == "open" and k[4] == "plain"),
    ("check", "puck lost to a body check, open ice", "loose", "%",
     lambda k, c: k[0] == "check" and k[2] == c and k[1] in EIGHT and k[3] == "open" and k[4] == "plain"),
    ("check", "... lost along the boards", "loose", "%",
     lambda k, c: k[0] == "check" and k[2] == c and k[1] in EIGHT and k[3] == "boards" and k[4] == "plain"),
    ("check", "puck lost to a body check, with Y", "loose", "%",
     lambda k, c: k[0] == "check" and k[2] == c and k[1] in EIGHT and k[3] == "open" and k[4] == "armed"),
    ("check", "carriers caught for a body check in 2.5 s", "tried", "%",
     lambda k, c: c == "riftweaver" and k[0] == "check" and k[2] == c and k[1] in EIGHT and k[3] == "open" and k[4] == "plain"),
    ("check", "... caught, with Y (the blink)", "tried", "%",
     lambda k, c: c == "riftweaver" and k[0] == "check" and k[2] == c and k[1] in EIGHT and k[3] == "open" and k[4] == "armed"),
    ("stick", "stick checks that free the puck", "loose", "%",
     lambda k, c: k[0] == "stick" and k[1] == c and k[2] in EIGHT and k[4] == "plain"),
    ("stick", "puck lost to a stick check", "loose", "%",
     lambda k, c: k[0] == "stick" and k[2] == c and k[1] in EIGHT and k[4] == "plain"),
    ("block", "shots blocked, racing into the lane", "blocked", "%", lambda k, c: k == ["block", c, "race"]),
    ("block", "shots blocked, his ward up in the lane", "blocked", "%", lambda k, c: k == ["block", c, "ward"]),
    ("duel", "one-on-one rushes scored", "goal", "%",
     lambda k, c: k[0] == "duel" and k[1] == c and k[2] in EIGHT and k[3] == "bot"),
    ("duel", "... scored, nobody using Y", "goal", "%",
     lambda k, c: k[0] == "duel" and k[1] == c and k[2] in EIGHT and k[3] == "off"),
    ("duel", "one-on-one rushes let in", "goal", "%",
     lambda k, c: k[0] == "duel" and k[2] == c and k[1] in EIGHT and k[3] == "bot"),
    ("duel", "... let in, nobody using Y", "goal", "%",
     lambda k, c: k[0] == "duel" and k[2] == c and k[1] in EIGHT and k[3] == "off"),
    ("loose", "loose pucks won", "won", "%", lambda k, c: k == ["loose", c, "bot"]),
    ("skate", "end to end", "end_to_end", "s", lambda k, c: k == ["skate", c, "free", "plain"]),
    ("skate", "end to end with the puck", "end_to_end", "s", lambda k, c: k == ["skate", c, "puck", "plain"]),
    ("skate", "end to end with the puck and Y", "end_to_end", "s", lambda k, c: k == ["skate", c, "puck", "y"]),
]
for _ab in ABILITIES:
    for _m, _l, _u in (("hit", "does its job", "%"), ("d_net", "net goals a use", ""),
                       ("d_out", "opponents' seconds out a use", "s")):
        HEAD.append(("uses", "%s: %s" % (_ab.replace("_", " "), _l), _m, _u,
                     lambda k, c, ab=_ab: k == ["uses", c, ab, "fair"]))


def suite():
    import balance_suite
    return balance_suite


def fmt(v, unit, sign=False):
    if v != v:
        return "-"
    s = "%+" if sign else "%"
    return (s + ".1f") % (100 * v) if unit == "%" else (s + ".2f") % v


# --- Saved runs ------------------------------------------------------------------------------------------------------

def read_run(d, parts=None):
    """A run's folder of chunks as one thing: {scale, seed, acc, games, secs, files}."""
    acc, games, secs = suite().load(d, parts)
    r = {"acc": acc, "games": games, "secs": secs, "scale": 1.0, "seed": 1}
    for f in sorted(os.listdir(d)):
        if f.endswith(".json") and f != "run.json":
            with open(os.path.join(d, f), encoding="utf-8") as fh:
                j = json.load(fh)
            r["scale"], r["seed"] = float(j["scale"]), int(j["seed"])
            break
    return r


def save(d, root, name, commit=""):
    """Writes the run in `d` to docs/balance/results_<name>.json, the saved numbers later runs are set against."""
    r = read_run(d)
    if not commit:
        commit = subprocess.run(["git", "-C", root, "rev-parse", "--short", "HEAD"], capture_output=True, text=True).stdout.strip()
    r["commit"], r["date"] = commit, datetime.date.today().isoformat()
    r["acc"] = {k: {m: [v[0], round(v[1], 4), round(v[2], 4)] for m, v in ms.items()} for k, ms in sorted(r["acc"].items())}
    cols = ["set", "a", "b", "end", "seed", "ga", "gb", "ot", "draw", "sa", "sb", "saved", "let_in"]
    r["games"] = {"cols": cols, "rows": [[g.get(c) for c in cols] for g in r["games"]]}
    r["secs"] = {k: round(v) for k, v in r["secs"].items()}
    path = os.path.join(root, "docs", "balance", "results_%s.json" % name)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("{\n" + ",\n".join('"%s": %s' % (k, json.dumps(r[k], separators=(",", ":"))) for k in
                                   ("scale", "seed", "commit", "date", "secs")))
        f.write(',\n"acc": {\n' + ",\n".join("%s: %s" % (json.dumps(k), json.dumps(v, separators=(",", ":")))
                                            for k, v in r["acc"].items()) + "\n}")
        f.write(',\n"games": ' + json.dumps(r["games"], separators=(",", ":")).replace("],[\"", "],\n[\"") + "\n}\n")
    return path


def saved(root, name):
    path = os.path.join(root, "docs", "balance", "results_%s.json" % name)
    if not os.path.exists(path):
        return None
    with open(path, encoding="utf-8") as f:
        r = json.load(f)
    r["games"] = [dict(zip(r["games"]["cols"], row)) for row in r["games"]["rows"]]
    return r


# --- Old against new -------------------------------------------------------------------------------------------------

def compare(new, old, classes, parts=None, say=print):
    """Prints what moved between two runs, for `classes`. With the same scale and seed both played the very same moments:
    a number nothing touched comes out the same to the last digit, and one that moved did move, though perhaps only by
    other luck. So three verdicts: "same" (to the last digit), "inside the noise" (it moved by less than the two
    samples' chance alone could explain), "CHANGED" (by more). A class the old run doesn't have (#447: it was saved before
    the class came) is printed as it stands. Returns {class: [(label, old, new, verdict)]}."""
    s = suite()
    alike = new["scale"] == old["scale"] and new["seed"] == old["seed"]
    say("Old: %s, %s, scale %g, seed %d. New: scale %g, seed %d%s" % (old["date"], old["commit"], old["scale"], old["seed"],
        new["scale"], new["seed"], "" if alike else " (NOT the same moments: nothing can come out \"same\")"))
    out, moved, sure = {}, 0, 0
    for c in classes:
        if c in NEW and not has_class(old, c):
            if has_class(new, c):
                as_it_stands(new, c, parts, say)
            continue
        rows = []
        for part, label, metric, unit, want in HEAD:
            if parts and part not in parts or part not in new["secs"]:
                continue
            b = s.pool(new["acc"], metric, lambda k: want(k, c))
            a = s.pool(old["acc"], metric, lambda k: want(k, c))
            if not a[0] or not b[0]:
                continue
            ma, mb = a[1] / a[0], b[1] / b[0]
            if a[0] == b[0] and abs(a[1] - b[1]) < 1e-3 and abs(a[2] - b[2]) < 1e-3:
                verdict, d = "same", (0.0, 0.0, 0.0)
            else:
                d = s.diff(b, a, metric)
                if part == "skate":
                    verdict = "CHANGED"           # (no luck in it)
                else:
                    moved += 1
                    verdict = "CHANGED" if d[1] > 0 or d[2] < 0 else "inside the noise"
                    sure += verdict == "CHANGED"
            rows.append((part, label, unit, ma, mb, d, verdict, b[0]))
        out[c] = rows
        if not rows:
            continue
        same = sum(r[6] == "same" for r in rows)
        say("\n%s: %d numbers, %d the same to the last digit" % (c.capitalize(), len(rows), same))
        for part, label, unit, ma, mb, d, verdict, n in rows:
            if verdict != "same":
                say("  %-6s %-42s %6s -> %6s%s  %s [%s, %s]  %s" % (part, label, fmt(ma, unit), fmt(mb, unit),
                    unit, fmt(d[0], unit, True), fmt(d[1], unit, True), fmt(d[2], unit, True), verdict))
    if new["games"] and old["games"]:
        match_compare(new, old, classes, say)
    if moved:
        say("\n%d numbers moved, %d of them by more than luck explains; luck alone gives about %.0f such in %d\n(classes with the same shot share their shots, so one lucky goal can count for several)."
            % (moved, sure, 0.05 * moved, moved))
    return out


def has_class(run, c):
    """Whether class `c` played in the run at all."""
    return any(c in k.split("|") for k in run["acc"])


def as_it_stands(run, c, parts, say):
    """Class `c`'s own numbers with their intervals, where there is nothing to set them against."""
    say("\n%s: not in the saved run, so its numbers as they stand" % c.capitalize())
    for part, label, metric, unit, want in HEAD:
        if parts and part not in parts:
            continue
        v = cell(run["acc"], metric, lambda k: want(k, c))
        if v:
            say("  %-6s %-42s %6s%s  [%s, %s]  n %d" % (part, label, fmt(v[0], unit), unit, fmt(v[1], unit), fmt(v[2], unit), v[3]))


def game_id(g):
    return g["set"], g["seed"], tuple(g["a"]), tuple(g["b"]), g["end"]


def match_compare(new, old, classes, say):
    s = suite()
    was = {game_id(g): g for g in old["games"]}
    now = {game_id(g): g for g in new["games"]}
    both = [i for i in now if i in was]
    say("\n3v3 matches: %d played again, %d of them came out differently" % (
        len(both), sum((now[i]["ga"], now[i]["gb"]) != (was[i]["ga"], was[i]["gb"]) for i in both)))
    rest = [g for i, g in was.items() if i not in now] + list(now.values())
    f0, f1 = s.fit(old["games"], 400), s.fit(rest, 400)
    for c in classes:
        sets = s.RANKING_NEW if c in NEW else s.RANKING
        mine = [i for i in was if i[0] in sets and c in i[2] + i[3]]
        again = [i for i in mine if i in now]
        if not again:
            if c in NEW and c in f1 and any(c in i[2] + i[3] for i in now):
                say("  %s: win share %.1f%% [%.1f, %.1f], %+.2f goals a match [%+.2f, %+.2f]: new here, %d matches" % (
                    (c.capitalize(),) + tuple(100 * x for x in f1[c]["win"]) + f1[c]["goals"] + (f1[c]["games"],)))
            continue
        ds = {}
        for i in again:
            side = i[2].count(c) - i[3].count(c)
            d = (now[i]["ga"] - now[i]["gb"]) - (was[i]["ga"] - was[i]["gb"])
            ds.setdefault(i[:4], []).append((d if side > 0 else -d) / max(abs(side), 1))
        v = [sum(x) / len(x) for x in ds.values()]
        m = sum(v) / len(v)
        h = 1.96 * math.sqrt(sum((x - m) ** 2 for x in v) / max(len(v) - 1, 1) / len(v))
        say("  %s: %+.2f goals a match a skater [%+.2f, %+.2f] over the %d match-ups played again: %s" % (
            c.capitalize(), m, m - h, m + h, len(v), "the same" if not any(v) else ("CHANGED" if abs(m) > h else "inside the noise")))
        if len(again) > 0.95 * len(mine):
            say("    win share %.1f%% [%.1f, %.1f] -> %.1f%% [%.1f, %.1f] (his matches new, the others' as saved)" % tuple(
                100 * x for x in f0[c]["win"] + f1[c]["win"]))


# --- The report's tables and charts ----------------------------------------------------------------------------------

def cell(acc, metric, want):
    s = suite()
    v = s.pool(acc, metric, want)
    return s.stat(v, metric) if v[0] else None


def write(root, name="full"):
    """docs/balance/: classes.csv (every HEAD number), ranking.csv, tables.md, the two charts, from results_<name>.json."""
    r = saved(root, name)
    out = os.path.join(root, "docs", "balance")
    acc = r["acc"]
    shown = NINE + [c for c in NEW if has_class(r, c)]      # (a run saved before a class came goes without it)
    md = ["# Every number", "", "Written by `python tools/balance_suite.py report`. Brackets: 95% intervals. n: how many "
          "tries. A dash: the class has no such thing. Shares are in percent.", ""]
    with open(os.path.join(out, "classes.csv"), "w", encoding="utf-8", newline="") as f:
        w = csv.writer(f, lineterminator="\n")
        w.writerow(["part", "what", "class", "value", "low", "high", "n"])
        part0 = ""
        for part, label, metric, unit, want in HEAD:
            cells = {c: cell(acc, metric, lambda k: want(k, c)) for c in shown}
            if not any(cells.values()):
                continue
            for c, v in cells.items():
                if v:
                    w.writerow([part, label, c] + ["%.4f" % x for x in v[:3]] + [v[3]])
            if part == "uses":
                continue
            if part != part0:
                md += ["", "## " + part, "", "| | " + " | ".join(c.capitalize() for c in shown) + " |", "|---" * (len(shown) + 1) + "|"]
                part0 = part
            md.append("| %s%s | " % (label, " (%s)" % unit if unit else "") + " | ".join(
                "-" if not v else (fmt(v[0], unit) if part == "skate" else "%s [%s, %s]" % tuple(fmt(x, unit) for x in v[:3]))
                for v in cells.values()) + " |")
    md += ["", "## uses: one press of Y at a fair moment, against the same moment without it", "",
           "| Ability | Class | Does its job (%) | Net goals a use | Seconds opponents are out | Net goals a minute of cooldown, at most | Moment came (%) | n |",
           "|---" * 8 + "|"]
    for ab in ABILITIES:
        k0 = "uses|%s|%s|fair" % (ABILITIES[ab], ab)
        if k0 not in acc:
            continue
        g = lambda m: cell(acc, m, lambda k: "|".join(k) == k0)
        b3 = lambda m, u: "%s [%s, %s]" % tuple(fmt(x, u, u != "%") for x in g(m)[:3])
        md.append("| %s | %s | %s | %s | %s | %s | %s | %d |" % (ab.replace("_", " "), ABILITIES[ab].capitalize(), b3("hit", "%"),
                  b3("d_net", ""), b3("d_out", ""), b3("min_net", ""), fmt(g("used")[0], "%"), g("d_net")[3]))
    for mode in ("set", "moving", "skating"):
        if not any(k.startswith("holes|") for k in acc):
            break
        md += ["", "## shoot: goals by spot, every opening, goalie %s (plain / Y first)" % mode, "",
               "Percent. \"moving\": he skates across the spot; \"skating\": in at the net. The Rogue's Y first: a "
               "teammate's shot through her smoke. A dash: no such shot.", "",
               "| | " + " | ".join(c.capitalize() for c in shown) + " |", "|---" * (len(shown) + 1) + "|"]
        for sp in SPOT_ORDER:
            def by(c, armed, sp=sp, mode=mode):
                v = cell(acc, "goal", lambda k: (armed_hole(k, c) if armed else k[0] == "holes" and k[1] == c
                         and k[5] == "plain") and k[2] == sp and k[3] == mode)
                return fmt(v[0], "%") if v else "-"
            md.append("| %s | " % sp.replace("_", " ") + " | ".join("%s / %s" % (by(c, False), by(c, True)) for c in shown)
                      + " |")
    gk = sorted({k.split("|")[4] for k in acc if k.startswith("guided|")})
    if gk:
        md += ["", "## shoot: the Cleric's guided shot by where she aims (goals %, n)", "",
               "Wrist shots from %s. \"bot\": a bot's aim, just inside a post; w<m>: m outside the post, at a low or high "
               "corner's height." % ", ".join(sorted({k.split("|")[2] for k in acc if k.startswith("guided|")})), "",
               "| aim | goalie set | moving | both |", "|---|---|---|---|"]
        for a in gk:
            row = []
            for mode in (("set",), ("moving",), ("set", "moving")):
                v = cell(acc, "goal", lambda k, a=a, mode=mode: k[0] == "guided" and k[4] == a and k[3] in mode)
                row.append("%s (%d)" % (fmt(v[0], "%"), v[3]) if v else "-")
            md.append("| %s | " % a + " | ".join(row) + " |")
    for title, pre, metric in (("check: the puck freed, attacker (rows) on carrier, open ice", "check", "loose"),
                               ("stick: the puck freed, checker (rows) on carrier", "stick", "loose")):
        md += ["", "## " + title, "", "Percent; a single pair is good to about 11 points.", "",
               "| | " + " | ".join(c.capitalize() for c in shown) + " |", "|---" * (len(shown) + 1) + "|"]
        for a in shown:
            md.append("| %s | " % a.capitalize() + " | ".join(
                fmt((cell(acc, metric, lambda k: k == [pre, a, d, "open", "plain"]) or [float("nan")])[0], "%") for d in shown) + " |")
    if r["games"]:
        f = suite().fit(r["games"])
        order = sorted(f, key=lambda c: (c == "orc", -f[c]["win"][0]))
        with open(os.path.join(out, "ranking.csv"), "w", encoding="utf-8", newline="") as fh:
            w = csv.writer(fh, lineterminator="\n")
            w.writerow(["class", "win_share", "low", "high", "goals", "goals_low", "goals_high", "matches"])
            for c in order:
                w.writerow([c] + ["%.4f" % x for x in f[c]["win"] + f[c]["goals"]] + [f[c]["games"]])
        chart(os.path.join(out, "ranking.png"), "Win share in 3v3 bot matches",
              "One skater of the class among average ones. Dot: best guess. Bar: 95% interval. Line: even.",
              [(c.capitalize() + (" (Greenskins)" if c == "orc" else ""),) + tuple(100 * x for x in f[c]["win"]) for c in order], 50, "%.0f%%")
        three = [c for c in shown if c != "orc"]
        md += ["", "## Use in 3v3 matches (bots), a skater a match", "",
               "| | " + " | ".join(c.capitalize() for c in three) + " |", "|---" * (len(three) + 1) + "|"]
        for lab, m in (("Y pressed", "uses"), ("of them with the puck", "puck_uses"), ("opponents hit or held", "hits"),
                       ("seconds those were out", "out_s"), ("pucks freed by Y", "loose"), ("armed shots", "armed_shots"),
                       ("armed goals", "armed_goals"), ("goals", "goals"), ("shots", "shots"), ("steals", "steals"),
                       ("pucks lost to a steal", "stolen"), ("knocked down", "downed"), ("seconds with the puck", "puck_s")):
            md.append("| %s | " % lab + " | ".join(fmt((cell(acc, m, lambda k: k[0] == "play" and k[1] in (suite().RANKING_NEW if c in NEW else suite().RANKING)
                      and k[2] == c and k[3] == "bot") or [float("nan")])[0], "") for c in three) + " |")
    rows = []
    for ab in ABILITIES:
        v = cell(acc, "d_net", lambda k: k == ["uses", ABILITIES[ab], ab, "fair"])
        if v:
            rows.append(("%s: %s" % (ABILITIES[ab].capitalize(), ab.replace("_", " ")),) + v[:3])
    if rows:
        chart(os.path.join(out, "abilities.png"), "What one press of Y is worth, in goals",
              "Goals for less goals against in the next 6 s, against the same moment without it. Bar: 95% interval.",
              sorted(rows, key=lambda x: -x[1]), 0, "%+.2f")
    with open(os.path.join(out, "tables.md"), "w", encoding="utf-8", newline="\n") as fh:
        fh.write("\n".join(md) + "\n")


def chart(path, title, sub, rows, even, form):
    """A dot and its interval a row, one colour, a line at `even`; drawn at twice the size and scaled down."""
    from PIL import Image, ImageDraw, ImageFont
    z = 2
    font = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "assets", "fonts", "FiraSans-Bold.ttf")
    big, mid, small = [ImageFont.truetype(font, x * z) for x in (24, 17, 14)]
    left, right, top, step, wide = 250, 110, 100, 36, 1000
    high = top + step * len(rows) + 50
    im = Image.new("RGB", (wide * z, high * z), "#fcfcfb")
    d = ImageDraw.Draw(im)
    lo, hi = min([r[2] for r in rows] + [even]), max([r[3] for r in rows] + [even])
    unit = 10 ** math.floor(math.log10((hi - lo) / 4))
    tick = next(unit * k for k in (1, 2, 5, 10) if (hi - lo) / (unit * k) <= 7)
    lo, hi = math.floor(lo / tick) * tick, math.ceil(hi / tick) * tick
    x = lambda v: (left + (v - lo) / (hi - lo) * (wide - left - right)) * z
    d.text((24 * z, 18 * z), title, font=big, fill="#0b0b0b")
    d.text((24 * z, 52 * z), sub, font=small, fill="#52514e")
    for n in range(round((hi - lo) / tick) + 1):
        v = lo + n * tick
        d.line([x(v), top * z, x(v), (high - 42) * z], fill="#e1e0d9", width=z)
        d.text((x(v), (high - 26) * z), form % v, font=small, fill="#52514e", anchor="mm")
    d.line([x(even), (top - 6) * z, x(even), (high - 42) * z], fill="#898781", width=2 * z)
    for n, (name, v, a, b) in enumerate(rows):
        y = (top + step * (n + 0.5)) * z
        d.text(((left - 18) * z, y), name, font=mid, fill="#0b0b0b", anchor="rm")
        d.line([x(a), y, x(b), y], fill="#86b6ef", width=4 * z)
        r = 6 * z
        d.ellipse([x(v) - r - 2 * z, y - r - 2 * z, x(v) + r + 2 * z, y + r + 2 * z], fill="#fcfcfb")
        d.ellipse([x(v) - r, y - r, x(v) + r, y + r], fill="#2a78d6")
        d.text(((wide - right + 22) * z, y), form % v, font=mid, fill="#0b0b0b", anchor="lm")
    im.resize((wide, high), Image.LANCZOS).save(path, optimize=True)
