"""Download friends' match logs from the Discord #logs channel (#425; the logs come from #399).

    python tools/fetch_logs.py                 new .jsonl.gz attachments into the log folder, then a short summary
    python tools/fetch_logs.py --report        the same, then session_report.py on every file fetched this run
    python tools/fetch_logs.py --all --report  session_report.py on the whole folder
    python tools/fetch_logs.py --dir=PATH      another folder (default: frostbreak-logs in your home folder)

A read-only Discord bot reads the channel (setup: docs/manual/pipelines.md, "Friends' logs from Discord"). Two
environment variables, set on the owner's PC and never in the repo:
    FROSTBREAK_DISCORD_TOKEN   the bot's token (a secret: never printed, logged or committed)
    FROSTBREAK_LOGS_CHANNEL    the #logs channel's id (Discord, developer mode: right-click the channel, Copy Channel ID)
Files already in the folder are skipped, so running it again only fetches what is new. Standard library only.
"""
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.request

API = "https://discord.com/api/v10"
AGENT = "DiscordBot (https://github.com/munkeemann/fantasy-hockey, 1) frostbreak-fetch-logs"


def _get(url: str, token: str):
    """One API GET as the bot; waits and retries on a rate limit. Errors never carry the token."""
    for _ in range(5):
        req = urllib.request.Request(url, headers={"Authorization": "Bot " + token, "User-Agent": AGENT})
        try:
            with urllib.request.urlopen(req, timeout=30) as r:
                return json.loads(r.read().decode("utf-8"))
        except urllib.error.HTTPError as e:
            if e.code == 429:
                wait = float(json.loads(e.read().decode("utf-8") or "{}").get("retry_after", 2.0))
                time.sleep(min(wait, 30.0) + 0.2)
                continue
            if e.code == 401:
                sys.exit("fetch_logs: Discord refused the token (401). Check FROSTBREAK_DISCORD_TOKEN.")
            if e.code == 403:
                sys.exit("fetch_logs: the bot can't read that channel (403). Give it View Channel and Read Message"
                         " History on #logs, and check FROSTBREAK_LOGS_CHANNEL.")
            if e.code == 404:
                sys.exit("fetch_logs: no such channel (404). Check FROSTBREAK_LOGS_CHANNEL.")
            sys.exit("fetch_logs: Discord answered %d." % e.code)
    sys.exit("fetch_logs: still rate limited after 5 tries; run it again in a minute.")


def messages(channel: str, token: str):
    """Every message in the channel, newest first, 100 a page."""
    before = None
    while True:
        url = "%s/channels/%s/messages?limit=100" % (API, channel)
        if before:
            url += "&before=" + before
        page = _get(url, token)
        if not page:
            return
        yield from page
        before = page[-1]["id"]


def fetch(folder: str, channel: str, token: str) -> list:
    """Downloads the .jsonl.gz attachments not yet in `folder`; returns their paths, oldest first."""
    os.makedirs(folder, exist_ok=True)
    have = set(os.listdir(folder))
    new = []
    for m in messages(channel, token):
        for a in m.get("attachments", []):
            name = os.path.basename(a.get("filename", ""))
            if not name.endswith(".jsonl.gz") or name in have:
                continue
            path = os.path.join(folder, name)
            # Attachment links are signed CDN links: no token goes with them.
            req = urllib.request.Request(a["url"], headers={"User-Agent": AGENT})
            with urllib.request.urlopen(req, timeout=60) as r, open(path + ".part", "wb") as f:
                f.write(r.read())
            os.replace(path + ".part", path)
            have.add(name)
            new.append(path)
    return sorted(new)


def main():
    flags = sys.argv[1:]
    folder = next((f.split("=", 1)[1] for f in flags if f.startswith("--dir=")),
                  os.path.join(os.path.expanduser("~"), "frostbreak-logs"))
    token = os.environ.get("FROSTBREAK_DISCORD_TOKEN", "").strip()
    channel = os.environ.get("FROSTBREAK_LOGS_CHANNEL", "").strip()
    if not token or not channel:
        sys.exit("fetch_logs: set FROSTBREAK_DISCORD_TOKEN and FROSTBREAK_LOGS_CHANNEL first"
                 " (docs/manual/pipelines.md, \"Friends' logs from Discord\").")
    new = fetch(folder, channel, token)
    total = len([f for f in os.listdir(folder) if f.endswith(".jsonl.gz")])
    print("fetch_logs: %d new, %d in the folder" % (len(new), total))
    for p in new:
        print("  " + os.path.basename(p))
    if "--report" in flags:
        files = [folder] if "--all" in flags else new
        if files:
            here = os.path.dirname(os.path.abspath(__file__))
            subprocess.run([sys.executable, os.path.join(here, "session_report.py")] + files, check=False)


if __name__ == "__main__":
    main()
