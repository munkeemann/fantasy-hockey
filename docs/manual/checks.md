# Frostbreak: the report tools (no pass mark)

Moved out of `CLAUDE.md` (#397). The checks that must pass before a commit are in `CLAUDE.md`, "Checks". These
print a report to compare with the document named; run one after the change it names, or when asked. Balance runs
(`balance_check`, the balance suite, `tournament_sim`) only when the owner asks. Old numbers: `docs/history.md`.

| check | command | passes when |
|---|---|---|
| bots' mistakes (#331; after changes to `bot.gd`) | `$GODOT --headless --path . --script res://tools/bot_probe.gd -- --games=6 --seed=40 [--lineup=pks,dcg] [--difficulty=1..4]` (about 2 min); `--versus=1,4` plays one level against another, `--versus=*5,*1` a tournament's stars (24 games, about 9 min) | a report, no pass mark: compare with the table in `docs/BOTS.md` |
| the ceiling, whole matches (#335; after changes to `bot.gd`, if you want to know how far the bots are from perfect play) | `python tools/ceiling_play.py eval --dir=RUN --n=6 --arms=perfect,human,hands` (needs numpy; about 40 min on 4 cores; `--arms=hands` alone 2 min); first `$GODOT --headless --path . --script res://tools/ceiling_play.gd -- --clonecheck` | `CLONE 12 copies, 0 differ`; the rest a report: compare with `docs/ceiling/play.md` |
| a new match of two perfect teams to watch (#349; only when somebody wants one) | `$GODOT --headless --path . --script res://tools/perfect_match.gd -- --out=FILE --minutes=3 --seed=2` (four processes, about 30 min), then `-- --check=FILE` (it reads `FILE.seen.json` beside it; don't commit that one), then FILE over `assets/matches/perfect_v_perfect.fbmatch`; `-- --numbers=12`: Expert bots' numbers beside it (4 min) | `CHECK ... 0 differ` |
| settled play in the offensive zone (#346; after changes to the bots' passing, one-timers or the goalie) | `python tools/zone_play.py --arm=expert,hard --n=400 --dir=RUN`, then `--how RUN/expert.jsonl RUN/hard.jsonl` (with `GODOT` set; about 2 min each; `--arm=perfect,human --n=60` about an hour); first `$GODOT --headless --path . --script res://tools/zone_play.gd -- --selftest` | `SELFTEST all good`; the rest a report, no pass mark: compare with `docs/ceiling/zone.md` |
| class balance (#78; only when the owner asks) | `$GODOT --headless --path . --script res://tools/balance_check.gd -- --quick` (about 20 min; `--long` about 100 min) | it ends with a `VERDICT` line; compare with the baseline in `docs/history.md`, "Class balance" |
| sticks in bodies (#511) | after a change to a pose, a body, a stick or where the puck rides: `python tools/skaters/body_check.py [looks] [--low]` (Blender in the background) | cm of the shaft inside the body in every move, as the game draws it; over 3 is worth a picture |
| bot matches by size (#511) | after a change to reach or carry: `python tools/balance/size_play.py --games=480 --jobs=10 [--save=f.json, --against=f.json]` | no pass mark: goals, steals from in front and behind, wins of three of a size |
| balance suite (#243) | only when the owner asks (16 Dec: "Could we switch to doing balance runs only when requested?"), never a step before shipping. One class or ability: `python tools/balance_suite.py check --ability=burst` (3 min), `check --class=monk` (6 min), with `--matches` for its 3v3s (17 min), `check --part=tips` (5 min), `check --quick` for what everyone feels (13 min); the full suite (15 to 18 min on GitHub's machines since the December classes are in it, #447: push, then `gh workflow run balance.yml --ref <branch> -f size=full`, #290; about 75 min here: `run --jobs=10`) | no pass mark: it prints old against new and says CHANGED or inside the noise; `docs/balance/README.md` |
| shot simulator (#170; after goalie or shot changes) | `$GODOT --headless --path . --script res://tools/shot_sim.gd -- --trials=6 --both --csv=docs/shots/shot_sim.csv` (about 10 min; `--types=`, `--spots=`, `--holes=`, `--set` / `--moving`, `--list`) | a report, no pass mark: compare its weak holes and `Likely exploits` with `docs/shots/shot_sim.md` |
| tip-in simulator (#267; after changes to tips, one-timers or the goalie) | `$GODOT --headless --path . --script res://tools/tip_sim.gd -- --reps=108 --at=blade` (about 12 min; `--at=net`, `--tippers=monk,monk_lt,nobody`, `--reps=18` about 2 min) | a report, no pass mark: compare with `docs/shots/tip_sim.md` |
| the best shots a person could make (#334; after changes to shots, the Cleric's guided shot or the goalie) | `GODOT=... python tools/ceiling_shots.py search --minutes=15`, then `retest`, `final`, `trio`, `hard`, `table` (about 60 min in all; `sky --n=6` alone, the Cleric's shot all the way round, about 4 min) | a report, no pass mark: compare with `docs/ceiling/shots.md` |
| who is best at one-timers, and people's hold / the bots' window (#343, #348, #375; after changes to them, to tips or `BotMind`'s eyes) | `$GODOT --headless --path . --script res://tools/one_timer_sim.gd -- --x` (about 3 min; `--window`, `--bots` half each) | a report: the Monk ahead of the Barbarian on every feed (`docs/DESIGN.md`, "Rebounds and one-timers") |
| goalies in staged situations (#340; after changes to `goalie.gd`, or to the puck off the boards) | `$GODOT --headless --path . --script res://tools/goalie_probe.gd -- --part=all --csv=docs/goalies/data` (about 38 min; one part: `--part=long|speed|net|guided|curve|stuck|dump|post|games|across`, 1-3 min each, `across` about 23, `--noread` the goalie before #356; `--screen=3` long shots through a screen) | a report, no pass mark: compare with the tables in `docs/goalies/README.md` |

## The sim test in parts (#447)

`python tools/run_sim_tests.py` plays `tests/sim_tests.gd` as four Godots side by side (`--jobs=N` for more or fewer; below-normal
priority) and adds them up: the last line is the test's own, `sim_tests: 1336 passed, 0 failed`.

- **One part by itself:** `$GODOT --headless --path . --script res://tests/sim_tests.gd -- --part=2/4`. Without `--part` the
  test runs whole in one process, as it always did (the release workflow does that: its build takes longer than the test anyway).
- **It fails** when a check fails, a part crashes, runs out of time (`--timeout=1200`, seconds) or prints a script error, and
  when a test ran twice or not at all: the runner reads the list of tests from `sim_tests.gd` itself and checks it against
  what the parts say they ran. Each of those counts as one failure in the last line, with a `FAIL` line saying what.
- **A new test** is a function and its line in `_init`, as before. `tests/test_parts.gd` reads those lines and deals them out; a
  line it can't read fails every part. Tests must not lean on each other.
- **The shares** are evened out with `tests/sim_test_secs.json`, how long each test took. A test that isn't in it runs all the same (taken
  for 2 s). `--weigh` measures them again: only worth it when one part takes far longer than the rest.
