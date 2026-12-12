"""Tickets (the repo's GitHub Issues) and what they cost in Claude tokens: an estimate for every ticket, and what was
really spent, measured from Claude Code's own logs.

    python tools/tickets.py                        every ticket: size, token estimate, tokens used, totals
    python tools/tickets.py --assume 1=S,2=M       the same, as if those tickets had those sizes (writes nothing)
    python tools/tickets.py size 7 M "why"         ticket 7 is size M: label `size:M` + an estimate comment on it
    python tools/tickets.py size 7 M "why" --dry   show that comment without writing anything
    python tools/tickets.py used 7 [--post]        tokens Claude spent on ticket 7, from THIS PC's Claude Code logs
                                                   (--post: put them on the ticket, one comment per GitHub user)
    python tools/tickets.py used --branch audio    tokens spent on a branch (any branch, ticket or not)
    python tools/tickets.py calibrate              per-call averages and finished helper tasks from this PC's logs

Sizing: whoever files or picks up a ticket (usually their Claude) sizes it on SIZES below, by how much work it is,
not by how many lines it adds. An estimate is SIZES[size] Claude calls (one call = one model round trip: a read, an
edit, a test run...) times the average call (PER_CALL, measured on this project's real work), priced at the
model's API rates (PRICES). Claude Code on a subscription is not billed per token, but its usage limits track the
same tokens, so the dollar figure is a single comparable number, not a bill.

Most of the tokens are cached reads: every call re-reads the conversation so far from the prompt cache, which is
cheap (5% of the input price on Opus 5.5). The "fresh" tokens (new input, cache writes, output) are the expensive
part. Both are shown.

Measuring: every Claude Code call is logged on the PC that made it (~/.claude/projects/*/<session>.jsonl, helpers in
<session>/subagents/) with its tokens, time, folder and git branch. `used` takes the calls made in this repo or its
worktrees, finds the branch each one worked on (the one Claude Code logged; for a session started outside the repo,
the worktree folder its commands used, by the `../<repo>-wt/<branch>` convention), gives each call to the next commit
on that branch (the commit the work led to), and splits a commit's calls among the tickets its message names (#7,
"issue 7"). So: name the ticket in each commit message, and keep (or fetch) the branch until it has been measured.
Calls after a branch's last commit are "not committed yet". Each person runs `used` on their own PC; `--post` puts
the numbers on the ticket, and the ticket list adds up everyone's.

Needs: git, the GitHub CLI (`gh`, signed in) for anything that reads or writes tickets.
"""
import datetime
import glob
import json
import os
import re
import subprocess
import sys
from collections import defaultdict

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# Size -> Claude calls (round trips) a ticket of that size usually takes, and what it looks like. Calibrated on this
# project's first day (12 Dec 2026): a whole rink + arena view 77 calls, the menus/cameras/HUD shell 100, all music +
# sounds + their wiring 61 (adapted from Slampipe's tools), all 8 skaters with their skating clips 180.
SIZES = {
    "XS": (8, "a tweak: a constant, a text, one small fix in one file"),
    "S": (20, "one behaviour in one or two files, with a test (e.g. a goalie rule, a move keeping the puck)"),
    "M": (45, "a feature across sim and views, or a new view piece (e.g. a puck marker, a camera mode)"),
    "L": (90, "a system: several files and tools, new checks (e.g. the rink and arena, all the sound)"),
    "XL": (180, "a pipeline or a big rework: art built in Blender, many clips, many files (e.g. all the skaters)"),
}
LOW, HIGH = 0.6, 1.7                  # an estimate's range: this much below / above the size's calls

# The average Claude call on this project, measured on 12 Dec 2026 over 418 calls of four helper tasks (Claude Opus
# 5.5 in Claude Code; all cache writes were 5-minute ones): about $0.095 a call. `calibrate` prints this PC's current
# numbers to compare.
PER_CALL = {"model": "claude-opus-5-5", "input": 2.1, "cache_write": 4329.0, "cache_write_1h_share": 0.0,
            "cache_read": 213508.0, "output": 1518.0}

# API prices, $ per million tokens: input, output, cache read, cache write 5 min, cache write 1 hour (Anthropic
# first-party rates as of Nov 2026: cache writes cost 1.25x input for 5 minutes, 2x for an hour).
PRICES = {
    "claude-fable-5-2": (8.00, 40.00, 0.20, 10.00, 16.00),
    "claude-opus-5-5": (4.00, 20.00, 0.20, 5.00, 8.00),
    "claude-sonnet-5-5": (2.00, 10.00, 0.10, 2.50, 4.00),
    "claude-haiku-5-5": (0.10, 0.50, 0.01, 0.125, 0.20),
}
DEFAULT_PRICE = "claude-opus-5-5"     # for a model not in the table (older ones): priced as Opus 5.5

EST_MARK = "<!-- tickets.py:estimate -->"
USED_MARK = "<!-- tickets.py:used:%s -->"
SIZE_COLORS = {"XS": "c2e0c6", "S": "9be9a8", "M": "fbca04", "L": "f9a03f", "XL": "d93f0b"}


# ---------------------------------------------------------------- shell helpers
def run(cmd, check=True, stdin=None):
    p = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace",
                       input=stdin)
    if check and p.returncode != 0:
        sys.exit("failed: %s\n%s" % (" ".join(cmd), (p.stderr or p.stdout).strip()))
    return p.stdout


def gh_json(args):
    return json.loads(run(["gh"] + args) or "null")


def repo_name():
    return gh_json(["repo", "view", "--json", "nameWithOwner"])["nameWithOwner"]


def gh_login():
    return run(["gh", "api", "user", "--jq", ".login"]).strip()


# ---------------------------------------------------------------- money and numbers
def price_of(model):
    return PRICES.get(model) or PRICES[DEFAULT_PRICE]


def cost(model, inp, out, read, write5, write1h):
    p = price_of(model)
    return (inp * p[0] + out * p[1] + read * p[2] + write5 * p[3] + write1h * p[4]) / 1e6


def mtok(n):
    return "%.2fM" % (n / 1e6) if n >= 1e5 else "%.0fk" % (n / 1e3)


def estimate(size):
    calls = SIZES[size][0]
    w = PER_CALL["cache_write"] * calls
    w1 = w * PER_CALL["cache_write_1h_share"]
    tok = {"calls": calls, "input": PER_CALL["input"] * calls, "cache_write": w,
           "cache_read": PER_CALL["cache_read"] * calls, "output": PER_CALL["output"] * calls}
    tok["fresh"] = tok["input"] + tok["cache_write"] + tok["output"]
    tok["total"] = tok["fresh"] + tok["cache_read"]
    tok["usd"] = cost(PER_CALL["model"], tok["input"], tok["output"], tok["cache_read"], w - w1, w1)
    return tok


# ---------------------------------------------------------------- tickets
def tickets():
    issues = gh_json(["issue", "list", "--state", "all", "--limit", "500", "--json",
                      "number,title,state,labels,assignees,comments"])
    out = []
    for i in issues:
        size = None
        for lab in i.get("labels") or []:
            m = re.fullmatch(r"size:(XS|S|M|L|XL)", lab["name"])
            if m:
                size = m.group(1)
        used = []
        for c in i.get("comments") or []:
            m = re.search(r"<!-- tickets\.py:used:([^ ]+) -->", c.get("body") or "")
            j = re.search(r"<!-- data (\{.*?\}) -->", c.get("body") or "")
            if m and j:
                used.append(json.loads(j.group(1)))
        out.append({"number": i["number"], "title": i["title"], "state": i["state"], "size": size, "used": used,
                    "who": ",".join(a["login"] for a in i.get("assignees") or [])})
    return sorted(out, key=lambda t: t["number"])


def cmd_list(assume):
    rows = tickets()
    print("%-4s %-6s %-40s %-4s %10s %9s %12s %9s" % ("#", "state", "ticket", "size", "est tokens", "est $",
                                                      "used tokens", "used $"))
    tot_est = {"total": 0.0, "fresh": 0.0, "usd": 0.0, "lo": 0.0, "hi": 0.0}
    tot_used = {"total": 0.0, "usd": 0.0}
    unsized = []
    for t in rows:
        size = assume.get(t["number"], t["size"])
        e = estimate(size) if size else None
        used_tok = sum(u["total"] for u in t["used"])
        used_usd = sum(u["usd"] for u in t["used"])
        tot_used["total"] += used_tok
        tot_used["usd"] += used_usd
        if t["state"] == "OPEN":
            if e:
                tot_est["total"] += e["total"]
                tot_est["fresh"] += e["fresh"]
                tot_est["usd"] += e["usd"]
                tot_est["lo"] += e["usd"] * LOW
                tot_est["hi"] += e["usd"] * HIGH
            else:
                unsized.append(t["number"])
        mark = "*" if t["number"] in assume else ""
        print("%-4d %-6s %-40s %-4s %10s %9s %12s %9s" % (
            t["number"], t["state"].lower(), t["title"][:40], (size or "-") + mark,
            mtok(e["total"]) if e else "-", "$%.2f" % e["usd"] if e else "-",
            mtok(used_tok) if t["used"] else "-", "$%.2f" % used_usd if t["used"] else "-"))
    print()
    print("Open tickets, estimated: %s tokens (%s fresh, the rest cached reads), about $%.0f at API prices "
          "($%.0f-$%.0f)." % (mtok(tot_est["total"]), mtok(tot_est["fresh"]), tot_est["usd"], tot_est["lo"],
                              tot_est["hi"]))
    if tot_used["total"]:
        print("Measured so far (all tickets): %s tokens, about $%.2f." % (mtok(tot_used["total"]), tot_used["usd"]))
    if unsized:
        print("Not sized yet: %s. Size them: python tools/tickets.py size <n> <XS|S|M|L|XL> \"why\""
              % ", ".join("#%d" % n for n in unsized))
    if assume:
        print("(* assumed with --assume, not on GitHub)")


def estimate_comment(size, why):
    e = estimate(size)
    lines = [EST_MARK,
             "**Token estimate: size %s** (%s)" % (size, SIZES[size][1]),
             "",
             "About %d Claude calls (likely %d-%d) on this project's average call:" % (
                 e["calls"], round(e["calls"] * LOW), round(e["calls"] * HIGH)),
             "",
             "| | tokens |", "|---|---|",
             "| fresh: new input and cache writes | %s |" % mtok(e["input"] + e["cache_write"]),
             "| fresh: output | %s |" % mtok(e["output"]),
             "| cached reads (cheap) | %s |" % mtok(e["cache_read"]),
             "| **total** | **%s** |" % mtok(e["total"]),
             "",
             "API-price equivalent (%s): about **$%.2f** ($%.2f-$%.2f)." % (
                 PER_CALL["model"], e["usd"], e["usd"] * LOW, e["usd"] * HIGH)]
    if why:
        lines += ["", "Why %s: %s" % (size, why)]
    lines += ["", "_Sizes: " + "; ".join("%s ~%d calls" % (k, v[0]) for k, v in SIZES.items())
              + ". From `python tools/tickets.py size`; what was really spent: `python tools/tickets.py used %s`._"
              % "<n>"]
    return "\n".join(lines)


def upsert_comment(repo, number, marker, body):
    comments = gh_json(["api", "repos/%s/issues/%d/comments?per_page=100" % (repo, number)])
    mine = [c for c in comments if marker in (c.get("body") or "")]
    if mine:
        run(["gh", "api", "-X", "PATCH", "repos/%s/issues/comments/%d" % (repo, mine[-1]["id"]), "-F", "body=@-"],
            stdin=body)
        return "updated"
    run(["gh", "issue", "comment", str(number), "--body-file", "-"], stdin=body)
    return "added"


def cmd_size(number, size, why, dry):
    if size not in SIZES:
        sys.exit("size must be one of " + ", ".join(SIZES))
    body = estimate_comment(size, why)
    if dry:
        print(body)
        return
    repo = repo_name()
    for s, color in SIZE_COLORS.items():
        run(["gh", "label", "create", "size:" + s, "--color", color, "--force", "--description",
             "%s: about %d Claude calls (tools/tickets.py)" % (s, SIZES[s][0])])
    labels = gh_json(["issue", "view", str(number), "--json", "labels"])["labels"]
    old = [l["name"] for l in labels if l["name"].startswith("size:") and l["name"] != "size:" + size]
    args = ["gh", "issue", "edit", str(number), "--add-label", "size:" + size]
    for o in old:
        args += ["--remove-label", o]
    run(args)
    print("#%d: label size:%s, estimate comment %s" % (number, size, upsert_comment(repo, number, EST_MARK, body)))


# ---------------------------------------------------------------- Claude Code logs
def claude_home():
    return os.environ.get("CLAUDE_CONFIG_DIR") or os.path.join(os.path.expanduser("~"), ".claude")


def repo_roots():
    roots = {os.path.normcase(os.path.abspath(ROOT))}
    for line in run(["git", "worktree", "list", "--porcelain"], check=False).splitlines():
        if line.startswith("worktree "):
            roots.add(os.path.normcase(os.path.abspath(line[9:].strip())))
    wt = ROOT.rstrip("/\\") + "-wt"
    if os.path.isdir(wt):
        for d in os.listdir(wt):
            roots.add(os.path.normcase(os.path.abspath(os.path.join(wt, d))))
    return roots


def worktree_branches():
    """{folder: branch} for this checkout and its git worktrees."""
    res, path = {}, None
    for line in run(["git", "worktree", "list", "--porcelain"], check=False).splitlines():
        if line.startswith("worktree "):
            path = os.path.normcase(os.path.abspath(line[9:].strip()))
        elif line.startswith("branch ") and path:
            res[path] = line[7:].strip().replace("refs/heads/", "", 1)
    return res


def in_repo(cwd, roots):
    c = os.path.normcase(os.path.abspath(cwd or ""))
    return any(c == r or c.startswith(r + os.sep) for r in roots)


def log_files():
    base = os.path.join(claude_home(), "projects")
    return glob.glob(os.path.join(base, "*", "*.jsonl")) + glob.glob(os.path.join(base, "*", "*", "subagents",
                                                                                  "*.jsonl"))


def folder_hints():
    """[(regex, branch)]: a call whose commands name one of these folders is working on that branch."""
    base = os.path.basename(ROOT.rstrip("/\\"))
    hints = []
    for path, branch in sorted(worktree_branches().items(), key=lambda kv: -len(kv[0])):
        tail = "/".join(path.replace("\\", "/").rstrip("/").split("/")[-2:]).lower()
        hints.append((re.compile(re.escape(tail) + r"(?![\w-])"), branch))
    # by convention helpers work in ../<repo>-wt/<name> on branch <name>, even after the folder is gone
    hints.append((re.compile(re.escape(base.lower()) + r"-wt/([\w.-]+)"), None))
    return hints


def hint_of(text, hints):
    text = text.replace("\\\\", "/").replace("\\", "/").lower()
    best = None
    for rx, branch in hints:
        for m in rx.finditer(text):
            b = branch or m.group(1)
            if not branch and (re.search(r"\.\w{1,4}$", b) or os.path.isfile(os.path.join(ROOT + "-wt", b))):
                continue                       # a file kept next to the worktrees, not a worktree
            if best is None or m.start() > best[0]:
                best = (m.start(), b)          # the folder named last in the call wins
    return best[1] if best else None


def calls(since_days=None):
    """Every Claude call made in this repo or its worktrees, once each (a streamed reply is logged a line a block),
    with the branch it worked on: the one Claude Code logged, else the worktree its commands named (sticky within a
    log), else the folder the session ran in."""
    roots = repo_roots()
    names = {os.path.basename(r) for r in roots if os.path.basename(r)}
    names = {n for n in names if len(n) > 3} or names
    hints = folder_hints()
    wt = worktree_branches()
    cutoff = None
    if since_days:
        cutoff = datetime.datetime.now(datetime.timezone.utc) - datetime.timedelta(days=since_days)
    seen = {}
    for f in log_files():
        try:
            fh = open(f, encoding="utf-8", errors="replace")
        except OSError:
            continue
        mine = []
        with fh:
            for line in fh:
                if '"assistant"' not in line or '"usage"' not in line:
                    continue
                low = line.lower()
                if not any(n.lower() in low for n in names):
                    continue
                try:
                    d = json.loads(line)
                except ValueError:
                    continue
                if d.get("type") != "assistant" or not in_repo(d.get("cwd"), roots):
                    continue
                m = d.get("message") or {}
                u = m.get("usage") or {}
                key = m.get("id") or d.get("requestId") or d.get("uuid")
                if not key or not u:
                    continue
                tools = [json.dumps(b.get("input")) for b in m.get("content") or []
                         if isinstance(b, dict) and b.get("type") == "tool_use"]
                h = hint_of(" ".join(tools), hints) if tools else None
                if key in seen:
                    if h and seen[key]["file"] == f:
                        seen[key]["hint"] = h
                    continue
                ts = datetime.datetime.fromisoformat(d["timestamp"].replace("Z", "+00:00"))
                if cutoff and ts < cutoff:
                    continue
                cc = u.get("cache_creation") or {}
                w = u.get("cache_creation_input_tokens", 0)
                w1 = cc.get("ephemeral_1h_input_tokens", 0) if cc else 0
                rec = {"ts": ts, "branch": d.get("gitBranch") or "", "cwd": d.get("cwd") or "", "hint": h,
                       "model": m.get("model") or "", "file": f, "input": u.get("input_tokens", 0),
                       "output": u.get("output_tokens", 0), "cache_read": u.get("cache_read_input_tokens", 0),
                       "cache_write": w, "cache_write_1h": min(w1, w)}
                seen[key] = rec
                mine.append(rec)
        cur = None
        for rec in mine:
            if rec["hint"]:
                cur = rec["hint"]
            if rec["branch"] and rec["branch"] != "HEAD":
                continue
            if cur:
                rec["branch"] = cur
            else:
                cw = os.path.normcase(os.path.abspath(rec["cwd"]))
                best = max((r for r in wt if cw == r or cw.startswith(r + os.sep)), key=len, default=None)
                rec["branch"] = wt.get(best, "") if best else ""
    return sorted(seen.values(), key=lambda c: c["ts"])


def add_up(cs):
    """Totals of calls, or of (call, share) pairs where a call is split among several tickets."""
    t = {"calls": 0.0, "input": 0.0, "output": 0.0, "cache_read": 0.0, "cache_write": 0.0, "usd": 0.0}
    for c in cs:
        c, k = c if isinstance(c, tuple) else (c, 1.0)
        t["calls"] += k
        for f in ("input", "output", "cache_read", "cache_write"):
            t[f] += c[f] * k
        t["usd"] += k * cost(c["model"], c["input"], c["output"], c["cache_read"],
                             c["cache_write"] - c["cache_write_1h"], c["cache_write_1h"])
    t["fresh"] = t["input"] + t["cache_write"] + t["output"]
    t["total"] = t["fresh"] + t["cache_read"]
    return t


def issue_refs(text):
    refs = {int(n) for n in re.findall(r"#(\d+)", text)}
    refs |= {int(n) for n in re.findall(r"\bissues? #?(\d+)", text, re.I)}
    return refs


_commits = {}


def branch_commits(branch):
    if branch not in _commits:
        _commits[branch] = _branch_commits(branch)
    return _commits[branch]


def _branch_commits(branch):
    """[(time, {tickets})] of the commits reachable from a branch (local, else origin/), oldest first."""
    for ref in (branch, "origin/" + branch):
        out = run(["git", "log", ref, "--format=%ct%x1f%s%x1f%b%x1e"], check=False)
        if out.strip():
            res = []
            for rec in out.split("\x1e"):
                parts = rec.strip("\n").split("\x1f")
                if len(parts) >= 2 and parts[0].strip().isdigit():
                    ts = datetime.datetime.fromtimestamp(int(parts[0].strip()), datetime.timezone.utc)
                    res.append((ts, issue_refs(parts[1] + "\n" + (parts[2] if len(parts) > 2 else ""))))
            return sorted(res, key=lambda r: r[0])
    return None


def attribute(cs):
    """call -> (tickets it went toward, or None if after the branch's last commit / no commit / unknown branch)."""
    by_branch = defaultdict(list)
    for c in cs:
        by_branch[c["branch"]].append(c)
    result = []
    for branch, group in by_branch.items():
        commits = branch_commits(branch) if branch and branch != "HEAD" else None
        for c in group:
            if not commits:
                result.append((c, None))
                continue
            nxt = next((refs for ts, refs in commits if ts >= c["ts"]), None)
            result.append((c, nxt))
    return result


def cmd_used(number, branch, post):
    cs = calls()
    if branch is not None:
        picked = [c for c in cs if c["branch"] == branch]
        t = add_up(picked)
        print("branch %s: %d calls, %s tokens (%s fresh: %s in + cache writes, %s out; %s cached reads), $%.2f" % (
            branch, t["calls"], mtok(t["total"]), mtok(t["fresh"]), mtok(t["input"] + t["cache_write"]),
            mtok(t["output"]), mtok(t["cache_read"]), t["usd"]))
        return
    att = attribute(cs)
    mine = [(c, refs) for c, refs in att if refs and number in refs]
    t = add_up([(c, 1.0 / len(refs)) for c, refs in mine])
    branches = sorted({c["branch"] for c, _ in mine})
    sessions = {os.path.basename(c["file"]) for c, _ in mine}
    pending = [c for c, refs in att if refs is None and c["branch"] and c["branch"] not in ("HEAD", "master", "main")
               and str(number) in re.findall(r"\d+", c["branch"])]
    print("#%d on this PC: %.0f calls in %d logs (branches: %s): %s tokens (%s fresh, %s cached reads), $%.2f" % (
        number, t["calls"], len(sessions), ", ".join(branches) or "-", mtok(t["total"]), mtok(t["fresh"]),
        mtok(t["cache_read"]), t["usd"]))
    if pending:
        p = add_up(pending)
        print("  plus %d calls on a branch named for it after its last commit (not committed yet): %s, $%.2f" % (
            p["calls"], mtok(p["total"]), p["usd"]))
    lost = defaultdict(int)
    for c, refs in att:
        if refs is None and c["branch"] and c["branch"] != "HEAD" and branch_commits(c["branch"]) is None:
            lost[c["branch"]] += 1
    if lost:
        print("  not counted: calls on branches this checkout no longer has (fetch or keep them): " +
              ", ".join("%s %d" % kv for kv in sorted(lost.items())))
    if not mine:
        print("  Nothing found. Calls count toward a ticket when the commit they led to names it (#%d)." % number)
        return
    if post:
        login = gh_login()
        data = {"login": login, "calls": round(t["calls"], 1), "total": round(t["total"]), "fresh": round(t["fresh"]),
                "usd": round(t["usd"], 2)}
        body = "\n".join([
            USED_MARK % login,
            "**Tokens used** (measured from %s's Claude Code logs, %d calls, branches %s):" % (
                login, round(t["calls"]), ", ".join(branches)),
            "", "| | tokens |", "|---|---|",
            "| fresh: new input and cache writes | %s |" % mtok(t["input"] + t["cache_write"]),
            "| fresh: output | %s |" % mtok(t["output"]),
            "| cached reads (cheap) | %s |" % mtok(t["cache_read"]),
            "| **total** | **%s** |" % mtok(t["total"]),
            "", "API-price equivalent: about **$%.2f**." % t["usd"],
            "", "<!-- data %s -->" % json.dumps(data)])
        print("  comment " + upsert_comment(repo_name(), number, USED_MARK % login, body))


def cmd_calibrate():
    cs = calls(since_days=30)
    if not cs:
        print("No Claude Code calls in this repo in the last 30 days on this PC.")
        return
    t = add_up(cs)
    n = t["calls"]
    w1 = sum(c["cache_write_1h"] for c in cs)
    print("This PC, this repo, last 30 days: %d calls" % n)
    print("  per call: input %.1f, cache writes %.0f (1 h share %.2f), cached reads %.0f, output %.0f, $%.3f" % (
        t["input"] / n, t["cache_write"] / n, w1 / max(t["cache_write"], 1), t["cache_read"] / n, t["output"] / n,
        t["usd"] / n))
    print("  in use (PER_CALL): input %.1f, cache writes %.0f, cached reads %.0f, output %.0f, $%.3f a call" % (
        PER_CALL["input"], PER_CALL["cache_write"], PER_CALL["cache_read"], PER_CALL["output"],
        estimate("M")["usd"] / SIZES["M"][0]))
    print("Finished helper tasks (subagents) in this repo:")
    by_file = defaultdict(list)
    for c in cs:
        if os.sep + "subagents" + os.sep in c["file"] or "/subagents/" in c["file"]:
            by_file[c["file"]].append(c)
    for f, group in sorted(by_file.items(), key=lambda kv: kv[1][0]["ts"]):
        meta = f[:-len(".jsonl")] + ".meta.json"
        desc = ""
        try:
            desc = json.load(open(meta, encoding="utf-8")).get("description", "")
        except (OSError, ValueError):
            pass
        g = add_up(group)
        size = min(SIZES, key=lambda s: abs(SIZES[s][0] - g["calls"]))
        print("  %-45s %4d calls (nearest size %-2s) %9s tokens, %8s fresh, $%.2f" % (
            (desc or os.path.basename(f))[:45], g["calls"], size, mtok(g["total"]), mtok(g["fresh"]), g["usd"]))


def main(argv):
    if argv and argv[0] == "size":
        if len(argv) < 3:
            sys.exit("python tools/tickets.py size <n> <XS|S|M|L|XL> [\"why\"] [--dry]")
        rest = [a for a in argv[3:] if a != "--dry"]
        cmd_size(int(argv[1].lstrip("#")), argv[2].upper(), " ".join(rest), "--dry" in argv)
    elif argv and argv[0] == "used":
        branch = None
        if "--branch" in argv:
            branch = argv[argv.index("--branch") + 1]
            cmd_used(None, branch, False)
        else:
            cmd_used(int(argv[1].lstrip("#")), None, "--post" in argv)
    elif argv and argv[0] == "calibrate":
        cmd_calibrate()
    else:
        assume = {}
        for a in argv:
            if a.startswith("--assume="):
                a = a[len("--assume="):]
            elif a == "--assume":
                continue
            for part in a.split(","):
                if "=" in part:
                    n, s = part.split("=")
                    assume[int(n.lstrip("#"))] = s.upper()
        bad = [s for s in assume.values() if s not in SIZES]
        if bad:
            sys.exit("sizes must be one of " + ", ".join(SIZES))
        cmd_list(assume)


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    main(sys.argv[1:])
