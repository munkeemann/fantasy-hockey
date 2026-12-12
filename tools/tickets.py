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
    python tools/tickets.py take 7                 check ticket 7 out: it's yours (refused if someone else has it)
    python tools/tickets.py release 7              check it back in (when its pull request is merged, or you stop)

Checking out: one person works a ticket at a time. `take` makes you its assignee and labels it `in progress`; it
refuses while someone else has it, and if two people take it at the same moment the one GitHub assigned first keeps
it. `release` takes you off it again. The list shows who has each ticket.

Sizing: whoever files or picks up a ticket (usually their Claude) sizes it on SIZES below, by how much work it is,
not by how many lines it adds. An estimate is SIZES[size] Claude calls (one call = one model round trip: a read, an
edit, a test run...) times the tokens of the average call (PER_CALL, measured on this project's real work).

Tokens here are what the account's usage counts as work: new input (including text written to the prompt cache for
the first time) plus output. Cached reads are left out: every call also re-reads the conversation so far from the
prompt cache, which is many times more tokens but nearly free and not what we track. No dollars: we track usage.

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
# 5.5 in Claude Code): about 5,850 tokens a call (4,331 in, 1,518 out). `calibrate` prints this PC's current numbers.
PER_CALL = {"input": 4331.0, "output": 1518.0}

EST_MARK = "<!-- tickets.py:estimate -->"
USED_MARK = "<!-- tickets.py:used:%s -->"
SIZE_COLORS = {"XS": "c2e0c6", "S": "9be9a8", "M": "fbca04", "L": "f9a03f", "XL": "d93f0b"}


# ---------------------------------------------------------------- shell helpers
def run(cmd, check=True, stdin=None):
    # bytes in and out: a text-mode pipe on Windows would turn the comments' line ends into CRLF
    p = subprocess.run(cmd, cwd=ROOT, capture_output=True, input=stdin.encode("utf-8") if stdin else None)
    out, err = p.stdout.decode("utf-8", "replace"), p.stderr.decode("utf-8", "replace")
    if check and p.returncode != 0:
        sys.exit("failed: %s\n%s" % (" ".join(cmd), (err or out).strip()))
    return out


def gh_json(args):
    return json.loads(run(["gh"] + args) or "null")


def repo_name():
    return gh_json(["repo", "view", "--json", "nameWithOwner"])["nameWithOwner"]


def gh_login():
    return run(["gh", "api", "user", "--jq", ".login"]).strip()


# ---------------------------------------------------------------- numbers
def ktok(n):
    return "%.2fM" % (n / 1e6) if n >= 1e6 else "%.0fk" % (n / 1e3)


def estimate(size):
    calls = SIZES[size][0]
    tok = {"calls": calls, "input": PER_CALL["input"] * calls, "output": PER_CALL["output"] * calls}
    tok["total"] = tok["input"] + tok["output"]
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
    print("%-4s %-6s %-40s %-4s %11s %12s  %s" % ("#", "state", "ticket", "size", "est tokens", "used tokens",
                                                  "checked out by"))
    tot_est, tot_used = 0.0, 0.0
    unsized = []
    for t in rows:
        size = assume.get(t["number"], t["size"])
        e = estimate(size) if size else None
        used_tok = sum(u["total"] for u in t["used"])
        tot_used += used_tok
        if t["state"] == "OPEN":
            if e:
                tot_est += e["total"]
            else:
                unsized.append(t["number"])
        mark = "*" if t["number"] in assume else ""
        print("%-4d %-6s %-40s %-4s %11s %12s  %s" % (
            t["number"], t["state"].lower(), t["title"][:40], (size or "-") + mark,
            ktok(e["total"]) if e else "-", ktok(used_tok) if t["used"] else "-", t["who"] or "-"))
    print()
    print("Open tickets, estimated: %s tokens (likely %s-%s), not counting cached reads." % (
        ktok(tot_est), ktok(tot_est * LOW), ktok(tot_est * HIGH)))
    if tot_used:
        print("Measured so far (all tickets): %s tokens." % ktok(tot_used))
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
             "About **%s tokens** (likely %s-%s): %s in, %s out, over about %d Claude calls (likely %d-%d)." % (
                 ktok(e["total"]), ktok(e["total"] * LOW), ktok(e["total"] * HIGH), ktok(e["input"]),
                 ktok(e["output"]), e["calls"], round(e["calls"] * LOW), round(e["calls"] * HIGH)),
             "",
             "Tokens = new input plus output, as account usage counts work; cached re-reads of the conversation "
             "are left out."]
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


IN_PROGRESS = "in progress"


def holders(number):
    return [a["login"] for a in gh_json(["issue", "view", str(number), "--json", "assignees"])["assignees"]]


def first_assigned(repo, number, among):
    """Of the people in `among`, the one GitHub assigned to the ticket first (from its event history)."""
    events = gh_json(["api", "repos/%s/issues/%d/events?per_page=100" % (repo, number)]) or []
    got = {}
    for ev in events:
        who = (ev.get("assignee") or {}).get("login")
        if ev.get("event") == "assigned" and who in among:
            got[who] = ev.get("created_at") or ""
        elif ev.get("event") == "unassigned" and who in got:
            del got[who]
    return min(got, key=got.get) if got else None


def cmd_take(number):
    me = gh_login()
    info = gh_json(["issue", "view", str(number), "--json", "assignees,state,title"])
    if info["state"] != "OPEN":
        sys.exit("#%d is closed." % number)
    others = [a["login"] for a in info["assignees"] if a["login"] != me]
    if others:
        sys.exit("#%d (%s) is checked out by %s. Ask them, or wait until they check it in." % (
            number, info["title"], ", ".join(others)))
    run(["gh", "label", "create", IN_PROGRESS, "--color", "1d76db", "--force", "--description",
         "checked out: someone is working on it (tools/tickets.py take)"])
    run(["gh", "issue", "edit", str(number), "--add-assignee", "@me", "--add-label", IN_PROGRESS])
    now = holders(number)
    if len(now) > 1:                               # someone took it at the same moment: the first one keeps it
        first = first_assigned(repo_name(), number, now)
        if first and first != me:
            run(["gh", "issue", "edit", str(number), "--remove-assignee", "@me"])
            sys.exit("#%d was just checked out by %s a moment before you; it's theirs." % (number, first))
    print("#%d checked out to %s: %s" % (number, me, info["title"]))


def cmd_release(number):
    me = gh_login()
    have = holders(number)
    if me not in have:
        sys.exit("#%d isn't checked out to you (%s)." % (number, ", ".join(have) or "nobody has it"))
    args = ["gh", "issue", "edit", str(number), "--remove-assignee", "@me"]
    if len(have) == 1:
        args += ["--remove-label", IN_PROGRESS]
    run(args)
    print("#%d checked in." % number)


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
                rec = {"ts": ts, "branch": d.get("gitBranch") or "", "cwd": d.get("cwd") or "", "hint": h,
                       "model": m.get("model") or "", "file": f, "input": u.get("input_tokens", 0),
                       "output": u.get("output_tokens", 0), "cache_read": u.get("cache_read_input_tokens", 0),
                       "cache_write": u.get("cache_creation_input_tokens", 0)}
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
    t = {"calls": 0.0, "input": 0.0, "output": 0.0, "cache_read": 0.0}
    for c in cs:
        c, k = c if isinstance(c, tuple) else (c, 1.0)
        t["calls"] += k
        t["input"] += (c["input"] + c["cache_write"]) * k     # new input, including what's written to the cache
        t["output"] += c["output"] * k
        t["cache_read"] += c["cache_read"] * k                # kept only for calibrate; not counted
    t["total"] = t["input"] + t["output"]
    return t


def issue_refs(text):
    refs = {int(n) for n in re.findall(r"#(\d+)", text)}
    refs |= {int(n) for n in re.findall(r"\bissues? #?(\d+)", text, re.I)}
    return refs


_commits = {}
MERGE = "merge"   # attribute(): the call led to a merge commit (shared work: reviewing, merging), no ticket


def branch_commits(branch):
    if branch not in _commits:
        _commits[branch] = _branch_commits(branch)
    return _commits[branch]


def _branch_commits(branch):
    """[(time, {tickets} or MERGE)] of the commits made on a branch (local, else origin/), oldest first.

    Only the branch's own line (git log --first-parent): once a branch is merged into another, its commits are in that
    branch's history too, and counting them there credited a lead's work on master to whichever helper commit came
    next in time (#25). A merge commit is MERGE: it names the tickets it brings in, but the work before it was
    reviewing and merging, not the tickets' own. Commits the local branch got by a fast-forward (its reflog says so)
    were made on another branch, so they're left out too."""
    for ref in (branch, "origin/" + branch):
        out = run(["git", "log", "--first-parent", ref, "--format=%H%x1f%ct%x1f%P%x1f%s%x1f%b%x1e"], check=False)
        if out.strip():
            elsewhere = _arrived(branch) if ref == branch else set()
            res = []
            for rec in out.split("\x1e"):
                parts = rec.strip("\n").split("\x1f")
                if len(parts) >= 4 and parts[1].strip().isdigit():
                    ts = datetime.datetime.fromtimestamp(int(parts[1].strip()), datetime.timezone.utc)
                    if len(parts[2].split()) > 1:
                        res.append((ts, MERGE))
                    elif parts[0].strip() not in elsewhere:
                        res.append((ts, issue_refs(parts[3] + "\n" + (parts[4] if len(parts) > 4 else ""))))
            return sorted(res, key=lambda r: r[0])
    return None


def _arrived(branch):
    """Commits a local branch got from elsewhere (a fast-forward merge or pull, a reset), from its reflog: every move
    that wasn't a commit made on it. The branch's starting point is left as it is."""
    out = run(["git", "reflog", "show", "--format=%H%x1f%gs", "refs/heads/" + branch], check=False)
    moves = [line.split("\x1f", 1) for line in out.splitlines() if "\x1f" in line]   # newest first
    got = set()
    for (new, how), (old, _) in zip(moves, moves[1:]):
        if not re.match(r"(commit|cherry-pick|revert)\b", how):
            got |= set(run(["git", "rev-list", "--first-parent", old + ".." + new], check=False).split())
    return got


def attribute(cs):
    """call -> (tickets it went toward; MERGE if the next commit on its branch is a merge; None if after the branch's
    last commit / no commit / unknown branch)."""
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
        print("branch %s: %d calls, %s tokens (%s in, %s out)" % (
            branch, t["calls"], ktok(t["total"]), ktok(t["input"]), ktok(t["output"])))
        return
    att = attribute(cs)
    mine = [(c, refs) for c, refs in att if refs and refs != MERGE and number in refs]
    t = add_up([(c, 1.0 / len(refs)) for c, refs in mine])
    branches = sorted({c["branch"] for c, _ in mine})
    sessions = {os.path.basename(c["file"]) for c, _ in mine}
    pending = [c for c, refs in att if refs is None and c["branch"] and c["branch"] not in ("HEAD", "master", "main")
               and str(number) in re.findall(r"\d+", c["branch"])]
    print("#%d on this PC: %.0f calls in %d logs (branches: %s): %s tokens (%s in, %s out)" % (
        number, t["calls"], len(sessions), ", ".join(branches) or "-", ktok(t["total"]), ktok(t["input"]),
        ktok(t["output"])))
    if pending:
        p = add_up(pending)
        print("  plus %d calls on a branch named for it after its last commit (not committed yet): %s tokens" % (
            p["calls"], ktok(p["total"])))
    lost = defaultdict(int)
    for c, refs in att:
        if refs is None and c["branch"] and c["branch"] != "HEAD" and branch_commits(c["branch"]) is None:
            lost[c["branch"]] += 1
    if lost:
        print("  not counted: calls on branches this checkout no longer has (fetch or keep them): " +
              ", ".join("%s %d" % kv for kv in sorted(lost.items())))
    shared = [c for c, refs in att if refs == MERGE]
    if shared:
        s = add_up(shared)
        print("  shared work on this PC, counted toward no ticket: %d calls (%s tokens) that led only to merge commits"
              " (reviewing, merging, resolving conflicts)" % (s["calls"], ktok(s["total"])))
    if not mine:
        print("  Nothing found. Calls count toward a ticket when the commit they led to names it (#%d)." % number)
        return
    if post:
        login = gh_login()
        data = {"login": login, "calls": round(t["calls"], 1), "total": round(t["total"]),
                "input": round(t["input"]), "output": round(t["output"])}
        body = "\n".join([
            USED_MARK % login,
            "**Tokens used by %s: %s** (%s in, %s out), measured from their Claude Code logs: %d calls on %s." % (
                login, ktok(t["total"]), ktok(t["input"]), ktok(t["output"]), round(t["calls"]),
                ", ".join(branches)),
            "", "Cached re-reads of the conversation are left out, as in the estimate.",
            "", "<!-- data %s -->" % json.dumps(data)])
        print("  comment " + upsert_comment(repo_name(), number, USED_MARK % login, body))


def cmd_calibrate():
    cs = calls(since_days=30)
    if not cs:
        print("No Claude Code calls in this repo in the last 30 days on this PC.")
        return
    t = add_up(cs)
    n = t["calls"]
    print("This PC, this repo, last 30 days: %d calls" % n)
    print("  per call: %.0f tokens (%.0f in, %.0f out); not counted: %.0f cached reads" % (
        t["total"] / n, t["input"] / n, t["output"] / n, t["cache_read"] / n))
    print("  in use (PER_CALL): %.0f tokens (%.0f in, %.0f out)" % (
        PER_CALL["input"] + PER_CALL["output"], PER_CALL["input"], PER_CALL["output"]))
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
        print("  %-45s %4d calls (nearest size %-2s) %8s tokens" % (
            (desc or os.path.basename(f))[:45], g["calls"], size, ktok(g["total"])))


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
    elif argv and argv[0] in ("take", "release"):
        if len(argv) < 2:
            sys.exit("python tools/tickets.py %s <n>" % argv[0])
        (cmd_take if argv[0] == "take" else cmd_release)(int(argv[1].lstrip("#")))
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
