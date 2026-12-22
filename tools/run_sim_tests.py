"""Runs the sim test (tests/sim_tests.gd) in parts side by side and adds them up (#447).

    python tools/run_sim_tests.py [--jobs=4] [--timeout=1200] [--godot=PATH] [--say]
    python tools/run_sim_tests.py --weigh        also writes how long each test took to tests/sim_test_secs.json, which
                                                 evens the parts out (now and then, when one part takes far longer)

Each part is a Godot of its own at below-normal priority with a share of the tests (tests/test_parts.gd deals them out).
The last line is the whole test's own: `sim_tests: 1336 passed, 0 failed`, and the exit code is 0 only when every part
passed. It fails too when a part crashes, times out or prints a script error, and when a test that sim_tests.gd's _init
calls ran twice or not at all: this file reads that list by itself and checks it against what the parts say they ran.
"""
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TESTS = os.path.join(ROOT, "tests", "sim_tests.gd")
SECS = os.path.join(ROOT, "tests", "sim_test_secs.json")
LOW = getattr(subprocess, "BELOW_NORMAL_PRIORITY_CLASS", 0)     # (the PC may be busy with other things)


def arg(name, default=None):
    for a in sys.argv[1:]:
        if a == "--" + name:
            return "1"
        if a.startswith("--%s=" % name):
            return a.split("=", 1)[1]
    return default


def godot():
    """--godot, GODOT, or a Godot 4.7.1 on the PATH or in the usual Documents folders."""
    g = arg("godot", os.environ.get("GODOT", ""))
    if g:
        return g
    name = "Godot_v4.7.1-stable_win64_console.exe"
    for p in [shutil.which(name), shutil.which("godot")] + [
            os.path.join(os.path.expanduser("~"), *sub, "Godot", name) for sub in (["Documents"], ["OneDrive", "Documents"])]:
        if p and os.path.exists(p):
            return p
    sys.exit("set GODOT to the console build of Godot 4.7.1")


def listed():
    """Every test sim_tests.gd's _init calls, read here and not from the parts, so a test they all missed shows."""
    with open(TESTS, encoding="utf-8") as f:
        body = re.search(r"^func _init\(\).*?\n(.*?)^\tprint\(\"sim_tests:", f.read(), re.M | re.S).group(1)
    return re.findall(r"^\t(_\w+)\(\)", body, re.M) + re.findall(r"^\tpreload\(\"(res://[^\"]+)\"\)\.new\(self\)", body, re.M)


def stop(p):
    if p.poll() is None and os.name == "nt":      # (the console Godot's game is a child of its own)
        subprocess.run(["taskkill", "/PID", str(p.pid), "/T", "/F"], capture_output=True)
    p.kill()
    p.wait()


def main():
    sys.stdout.reconfigure(errors="replace")      # (a test's words may not fit the console's letters)
    exe, limit = godot(), float(arg("timeout", "1200"))
    n = int(arg("jobs", "4"))
    if n < 1:
        sys.exit("--jobs: 1 or more")
    logs = tempfile.mkdtemp(prefix="sim_tests_")
    t0 = time.time()
    parts = []
    try:
        for k in range(1, n + 1):
            path = os.path.join(logs, "part_%d.txt" % k)
            cmd = [exe, "--headless", "--path", ROOT, "--script", "res://tests/sim_tests.gd", "--", "--check",
                   "--part=%d/%d" % (k, n)] + (["--say"] if arg("say") else [])
            with open(path, "wb") as out:
                parts.append({"k": k, "log": path, "took": 0.0, "late": False, "p": subprocess.Popen(
                    cmd, cwd=ROOT, stdin=subprocess.DEVNULL, stdout=out, stderr=subprocess.STDOUT, creationflags=LOW)})
        while any(not x["took"] for x in parts):
            time.sleep(0.2)
            for x in parts:
                if not x["took"] and (x["p"].poll() is not None or time.time() - t0 > limit):
                    x["late"] = x["p"].poll() is None
                    stop(x["p"])
                    x["took"] = time.time() - t0
    finally:
        for x in parts:
            stop(x["p"])
    passed, failed, wrong, ran = 0, 0, [], {}
    for x in parts:
        with open(x["log"], encoding="utf-8", errors="replace") as f:
            text = f.read()
        name = "part %d/%d" % (x["k"], n)
        # everything a part has to say but its own bookkeeping: the failed checks (and with --say the passed ones)
        for line in text.splitlines():
            if line.strip() and not re.match(r"PART |RAN |sim_tests: \d+ passed|Godot Engine v|Unicode parsing error|ERROR: |WARNING: |\s+at: ", line):
                print(line)
        end = re.search(r"^sim_tests: (\d+) passed, (\d+) failed\s*$", text, re.M)
        mine = re.findall(r"^RAN (\S+) ([\d.]+)", text, re.M)
        for t, secs in mine:
            if t in ran:
                wrong.append("%s ran twice" % t)
            ran[t] = float(secs)
        good, bad = map(int, end.groups()) if end else (0, 0)
        passed, failed = passed + good, failed + bad
        if x["late"]:
            wrong.append("%s ran out of time (%d s)" % (name, limit))
        elif not end:
            wrong.append("%s stopped before its end (exit code %s): %s" % (name, x["p"].returncode, x["log"]))
        elif x["p"].returncode != (1 if bad else 0):
            wrong.append("%s: exit code %s" % (name, x["p"].returncode))
        if re.search(r"SCRIPT ERROR|Parse Error", text):
            wrong.append("%s: a script error: %s" % (name, x["log"]))
        print("%s: %d passed, %d failed, %d tests in %.0f s" % (name, good, bad, len(mine), x["took"]))
    want = listed()
    wrong += ["%s didn't run" % t for t in want if t not in ran] + ["%s isn't in _init" % t for t in ran if t not in want]
    if not want:
        wrong.append("no tests found in sim_tests.gd's _init")
    for w in wrong:
        print("FAIL " + w)
    if arg("weigh") and not wrong:
        with open(SECS, "w", encoding="utf-8", newline="\n") as f:
            f.write("{\n" + ",\n".join("%s: %s" % (json.dumps(t), round(ran[t], 1)) for t in want if ran[t] >= 0.05) + "\n}\n")
        print("wrote tests/sim_test_secs.json")
    print("%d tests in %d parts, %.0f s" % (len(ran), n, time.time() - t0))
    failed += len(wrong)      # (whatever went wrong with a part counts as a failure, so the last line says it too)
    if not failed:
        shutil.rmtree(logs, ignore_errors=True)
    print("sim_tests: %d passed, %d failed" % (passed, failed))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
