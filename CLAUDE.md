# Frostbreak: how this project is built with Claude

Claude Code loads this file automatically when it works in this repo. It is the short working manual, written for
Claude and for the people working with it: the owner (GitHub `munkeemann`), Sean, and anyone who joins later. Keep it
current: when a rule or a pipeline changes, change it here in the same commit. Keep it short: per-feature notes go to
the documents below, not here.

More, read when the work needs it:
- `docs/manual/features.md`: every feature as built (classes, shots, controls, screens, practice, tournament, online
  details, the long code notes).
- `docs/manual/pipelines.md`: the asset pipelines step by step (skaters, sticks, effects, pictures, arenas, builds,
  sound, voices, balance).
- `docs/manual/checks.md`: the report tools with no pass mark (bot probe, ceiling, zone play, shot / tip / goalie sims,
  balance).
- `docs/history.md`: every bot-match baseline and measurement so far; the newest is the one to compare with.
- `docs/GAME_DESIGN.md` (the design for people), `docs/DESIGN.md` (how each rule works, by ticket), `docs/CONTRACTS.md`
  (how the parts talk), `docs/BOTS.md`, `docs/classes/` (one page per class), `docs/DEVNOTES.md` (the F1 notes).

## The game

3v3 arcade fantasy ice hockey in Godot 4.7.1. The owner's pitch: "a 3v3 fantasy hockey game in an arcade style. look
to my slampipe game for inspiration. instead of robots we're using the fantasy models from the D&D game. for shooting
the puck, keep the same LT for shot power and RS for aim. make them skate instead of run. the arena is a hockey rink."

- "Frostbreak" is a working title. Two factions, the Realm and the Greenskins; every class has a look in each. Three
  weights (heavy, medium, light), as in Slampipe.
- Classes (`Skater.ROLES`; selfplay's letter in brackets; the page in `docs/classes/`): Barbarian (heavy, key `heavy`,
  h), Ranger (medium, r), Paladin (heavy, p), Sorcerer (light, s), Druid (medium, d), Rogue (light, g), Cleric (light,
  c), Monk (medium, k). The Sniper (`medium`, m) and the Dangler (`light`, l) are hidden (`"hidden": true`, #242): kept
  for old logs, tools and tests, the plain medium and light. The usual line-up is `Match.USUAL`, `hrg,hrg`.
- Shooting is the owner's rule from Slampipe: the puck goes exactly where the crosshair is (no aim assist, no random
  spread for people). LT only shoots; A passes the way the left stick points. The rest of the controls:
  `docs/manual/features.md`.
- A new class touches more than `Skater.ROLES`: a `BotMind.HABITS` entry, a job in `Tournament.JOBS`, a page in
  `CompendiumText.page()` (and a `PUCK_COOLDOWNS` line for a with-the-puck ability or a cooldown of its own), a voice
  `cast` entry per body in `tools/voice_lines.json`, its page in `docs/classes/`, and the steps under Pipelines.
- Picked by Claude, not yet confirmed by the owner (ask before building on them): the factions Realm v Greenskins; no
  offside or icing by default (#107 made both Developer toggles, off); 3-minute matches with sudden-death overtime; the
  rink 67.5 x 29.25 m (`Rink.SCALE`).
- One page per class in `docs/classes/` (#138; index `docs/classes/README.md`): when a class changes, update its page in
  the same commit. The design page (`docs/design/index.html`, online at https://munkeemann.github.io/fantasy-hockey/)
  reads the documents each time it opens: edit the documents, never the page. `design.bat` saves the owner's Decisions
  answers to `design_answers.json` at the repo root (read it when the owner says they answered).

## How the owner works with Claude

This is the owner's process across all their games (Slampipe, a D&D game called Spoken Realms, a tower defense game,
a platformer). Follow it here unless the person you are working with says otherwise.

**Talking and deciding**
- The person describes what they want to play and how it should feel, in plain words. Claude designs it, builds it,
  tests it itself and reports back in plain language: what changed, what was checked, what wasn't.
- Make sensible default choices instead of stopping to ask, and say which choices were yours so they can be
  overruled. Ask only when the decision really is the person's (a design direction, money, publishing, anything hard
  to undo). Quote their words in docs when recording a decision.
- Mechanics before polish: the goal is a game that is fun to play; feel comes first, then art and menus.
- Every request becomes a ticket (the owner: "whenever i ask you to do something on here, create a ticket for it on
  github"): before starting anything the person asks for in this repo, even a small fix, file a GitHub issue that
  quotes their words, size it and check it out (see "Tickets" below). Then work on a branch for it and name the ticket
  in every commit. Independent tickets go to parallel helpers. (Developer notes from F1 are the exception: see
  `docs/DEVNOTES.md`.)
- Check the tickets before any work (#369, Sean: "add a change to the standing claude rules to check for tickets before
  doing work"): whatever starts it (a request, a developer note through `/process-notes`, a follow-up of your own),
  first search the open tickets for one that covers it (`gh issue list --search "<words>"`) and see who has it checked
  out (`python tools/tickets.py`). Someone else has it: don't work it, not even a fix of your own for the same thing;
  tell the person and ask the one who has it. One exists that nobody has: take that one instead of filing another. Only
  then start.
- One pull request per round, not per ticket (#236, Sean: "stop making a PR for each ticket"): the round's ticket
  branches are merged together on one branch (the one tested in the playtest folder), and that branch goes up as a
  single pull request whose description closes every ticket in it (`Closes #N` per ticket).
- Playtest loop: the person plays, says how it felt ("too much X", "the heavy should be slow"), and Claude turns that
  into numbers, using the play log of that session (`python tools/session_report.py`) as evidence. The normal checks
  (selfplay's short run included) guard the change; a balance run happens only when the owner asks (next bullet).
- "Check the logs" means friends' matches from the Discord #logs channel: `python tools/fetch_logs.py --report`. It says so if
  this PC isn't set up; then walk the person through "Friends' logs from Discord" in `docs/manual/pipelines.md` (each
  person makes a bot of their own). Never ask for a bot token, read it out or have it pasted in the chat.
- Balance runs only when the owner asks (16 Dec: "Could we switch to doing balance runs only when requested?"): the
  balance suite, `balance_check.gd` and `tournament_sim.gd` are never a step before shipping. Ship on the checks below.

**Parallel helpers (subagents)**
- Independent pieces of work (ones that don't depend on each other and don't touch the same files) each go to their
  own subagent, started right away, in parallel, without asking first. Dependent or design-heavy work stays with the
  lead session.
- Every helper gets its own git worktree (by convention `../frostbreak-wt/<name>`, branch `<name>`) and a clear
  brief: the goal in the person's own words, the files it owns (and the ones it must not touch), and what "done"
  means (which checks must pass). Brief from what you already know and start helpers in the first minutes.
- The lead reviews what each helper hands back (reads the diff, reruns the checks, looks at the pictures) before
  telling the person it's done, then merges the branch and reruns everything on the result.

**Keeping the person informed**
- Keep a task list for anything longer than a few commands and update it the moment a step finishes: the person
  reads it as the truth.
- Give every remaining task an ETA in real clock time ("about 40 min, around 3:15 pm"), based on how long similar
  work took in the session, plus a total. When it changes, give the new time and why.
- During long work, a short status update every half hour (check the clock with `date`, don't guess): what's done,
  what's running, what's next with its ETA, anything needed from the person. If you'd be waiting on background work
  longer than that, schedule a wake-up so the update still comes; cancel it when the work is finished.

**The PC is shared: stay headless**
- The owner plays games on the same PC while Claude works. Never open a game window, Blender window or anything
  visible unless the person asks. Every Godot run is `--headless`; every Blender run is `-b --factory-startup`.
- Check visuals with pictures rendered to disk and look at them (see "Pictures" under Pipelines). Tell the person
  what still needs their own eyes.
- Every Godot launch passes at least one user argument after `--` (for example `-- --check`): with user args the
  game never writes the player's settings file (nor the tournament save). Run long jobs at below-normal priority and
  not too many at once.
- No `git stash` round-trips in the person's checkout (they may be starting the game from it); compare old and new
  in a separate worktree. Changes only reach a running game after a restart; after changing assets run
  `--headless --import` so the restart picks them up.

**Money, keys and privacy**
- Paid services (ElevenLabs for music, sounds and voices, Meshy for 3D models, Gemini for concept art): state the cost
  and get a yes before spending, unless the person's request already asked for it. Print the credit balance before
  and after. Stop if a call is refused; don't retry in a loop.
- API keys come from environment variables (`ELEVENLABS_API_KEY`, `GEMINI_API_KEY`, ...). Never print, log or commit
  them.
- No personal data in tracked files: no Windows user names, no absolute paths like `C:/Users/...`, no emails, no
  keys. Tools find programs through `GODOT` / `BLENDER` environment variables, the PATH, or the home folder. Grep the
  diff before committing; `python tools/privacy_check.py` checks the whole repo.

**Git**
- Commit after each round of work with a message that says what changed and what was checked, naming the ticket
  (`Goalie covers a slow puck (#7)`). End commit messages with a `Co-Authored-By:` line for Claude.
- When a change is something players notice, put a line `For players: <what's new, in their words>` in its commit
  message (one line a thing; what the screen shows, no ticket talk): only those lines become "What's new" on the
  release and the page.
- Pull before starting, work on a branch, open a pull request, squash-merge it; never push or force-push `master`
  directly.
- How the code, branches and pull requests are handled is Sean's call (the owner, 17 Dec: "i'm deferring all major
  code/branching decisions to him"): ask him before changing any of it, and keep branches on GitHub few.
- Pull requests are squash-merged and their branch on GitHub is deleted with the merge (#132; the repo allows squash
  merging only). Keep the local branch until `tools/tickets.py used` has measured the ticket, then
  `git branch -D <name>` (a squashed branch never shows as merged, so `-d` refuses it). `git fetch --prune` drops the
  deleted branches' `origin/` copies.
- Every merge to master that changes the game becomes a release by itself (`.github/workflows/release.yml`), and every
  friend's game offers UPDATE: master is what friends play, so merge only what's checked. What friends read (the
  page, the installer, the update words) never says GitHub, zip or build where it can be helped, and never claims
  more than is so (the installer isn't signed).

**Art direction**
- Medieval fantasy only: nothing that reads as modern (no fuel drums, no plastic). Wood, iron, stone, banners, torches.
- One clear idea per object; no random scatter of props. What an action does must be visible: a check visibly lands,
  a shot looks like a shot.
- New models are made by Claude in background Blender, scripts in the repo, not with Meshy (the owner, 22 Dec: "Use Claude 3d
  modeling for these instead of meshy", "And make that the default for new models"). Meshy only when the owner asks.
- The characters so far come from the D&D game (`assets/characters`) or Meshy; keep their soft, hand-painted look. Team colour
  is shading on each skater's own uniform (#50), plus the rings on the ice, the stick's tape and the stripes on a
  goalie's pads (the `fb_team` material); never blobs stuck on the body (#49), and green belongs to the Greenskins.
- Concept art (image generation) at the start of a big visual change helps both sides agree on a direction.

## Running it

Windows: double-click `play.bat` (finds `Godot_v4.7.1-stable_win64.exe` in `Documents\Godot`, `OneDrive\Documents\Godot`
or on the PATH; refreshes Godot's class list when scripts changed). Useful flags after `--`: `--bots` (six bots),
`--quick` (straight into a match), `--practice` and the drills (`--shooting [--spot=]`, `--checking`, `--goalie`,
`--tips`, `--passing`, `--onetimers`), `--watch`, `--arena=`, `--ice=`, `--difficulty=`, `--lineup=hrg,hrg`,
`--host` / `--join=ADDR [--port=N]`. The online test flags are listed in `scripts/net/net.gd`'s header, the updater's
in `scripts/updater.gd`'s; the full list with what each does is in `docs/manual/features.md`.

For tools and checks use the console build of Godot 4.7.1. Below, `$GODOT` stands for it (set the `GODOT` environment
variable to its path) and `$BLENDER` for Blender's `blender.exe`. Every run: `$GODOT --headless --path . ... -- <args>`,
with a timeout (a parse error hangs instead of exiting).

## Checks (run before every commit that touches what they cover)

| check | command | passes when |
|---|---|---|
| sim | `python tools/run_sim_tests.py` (four Godots side by side, about 3 min; the same in one process, 6 to 8 min: `$GODOT --headless --path . --script res://tests/sim_tests.gd -- --check`) | `1527 passed, 0 failed` |
| whole shell, as a person | `$GODOT --headless --path . --script res://tools/flow_check.gd -- --check` | `0 failed` |
| every menu with a gamepad alone (#539; after changes to a menu) | `$GODOT --headless --path . --script res://tools/pad_check.gd -- --check` (and `--size=1280x800`, the Deck's) | `PAD 187 checks, 0 failed` |
| the options (#549 graphics, #550 buttons; after changes to them or `controls.gd`) | `$GODOT --headless --path . --script res://tools/options_check.gd -- --check` | `OPTIONS 63 checks, 0 failed` |
| skaters | `$GODOT --headless --path . --script res://tools/skaters/skater_check.gd -- --check` (`--part=1/6` for a sixth, all six at once: about a minute) | `CHECK ok (0 failures)` |
| a look in motion (real skating: the Monk) | `$GODOT --headless --path . --script res://tools/skaters/motion_check.gd -- --look=realm_monk` | `MOTION realm_monk ok` |
| every look keeps its shape (after changes to the layers over the clips) | `$GODOT --headless --path . --script res://tools/skaters/motion_check.gd -- --sizes` (`--part=1/3` for a third) | `SIZES 66 looks ok` (the parts add up) |
| both hands on the stick, every look (after changes to the clips or the layers over them) | `$GODOT --headless --path . --script res://tools/skaters/motion_check.gd -- --hands` (`--part=1/3` for a third) | `HANDS 62 looks ok` (the parts add up) |
| a left turn into a right one, every look (after changes to the clips, the blend or the layers) | `$GODOT --headless --path . --script res://tools/skaters/motion_check.gd -- --turns` (`--part=1/6` for a sixth, all six at once: about half a minute) | `TURNS 62 looks ok` (the parts add up) |
| rink, and the puck as drawn | `$GODOT --headless --path . --script res://tools/rink/rink_check.gd -- --check` | `CHECKS ALL PASS` |
| sound | `$GODOT --headless --path . --script res://tools/sound_check.gd -- --check` | `ALL PASS` |
| bot matches | `$GODOT --headless --path . --script res://tools/selfplay.gd -- --games=6 --seed=3` | `problems 0` |
| play log | `$GODOT --headless --path . --script res://tools/log_check.gd -- --check` | `0 failed` |
| skating feel | `$GODOT --headless --path . --script res://tools/skate_check.gd -- --check` | numbers per class (and each class's deke: angle, metres over, puck across, hand kept) |
| game boots | `$GODOT --headless --path . -- --bots` (stop it after a while) | no script errors |
| online | `python tools/net_check.py` (two headless games over 127.0.0.1, about 9 min, or `--rejoin` for just the drop and rejoin part, under 2, `--steam` for just the Steam part, 1, `--party` for just a party that plays against bots (#542, #553), 3, `--match` for just UNRANKED's parties finding each other over a stand-in for Steam (#553), about 14, `--guard` for just PCs that don't behave (#547), 4, `--people` for just PCs the host removes and blocked ones (#551), 4, `--cup` for just a tournament between people (#563, #566), 3, and `--main` for the rest: the eight at once, each with its own `--port`, are the whole check; give each helper its own `--port=N`, or two checks at once join each other's games) | `ALL PASS` (64 of 64); on a very busy PC a game can drop out while its arena loads ("The connection to the host dropped."): run it again |
| Steam (#532; after changes to online play or its menus, and after a new GodotSteam) | `$GODOT --headless --path . --script res://tools/steam_check.gd -- --check` (never starts Steam: a stand-in) | `97 checks, 0 failed` |
| PLAYERS: removing, blocking, reporting (#551; after changes to online play or its menus) | `$GODOT --headless --path . --script res://tools/people_check.gd -- --check` | `PEOPLE 42 checks, 0 failed` |
| updater | `$GODOT --headless --path . --script res://tests/update_tests.gd -- --check` (needs `python` on the PATH: the rules' fingerprint) | `70 passed, 0 failed` |
| updater on real builds | `python tools/update_check.py` (exports two builds, about 6 min; `--reuse` keeps them, only for the same rules) | `ALL PASS` |
| design page (after changing the design documents) | `node tools/design_page_check.js` | `ALL PASS` |
| developer chat (#337; after changes to it, `controls.gd` or the pause) | `$GODOT --headless --path . --script res://tests/dev_chat_check.gd -- --check` | `0 failed` |
| privacy (before every merge: each merge is a release) | `python tools/privacy_check.py` | `clean` |

What each proves:
- **sim**: the rules in the pure sim (`tests/sim_tests.gd`): shooting exactly where aimed, the meter, one-timers,
  goals, saves, checks, the boards, every class and ability. A new test raises the count in the row above: change it
  in the same commit. A new test is a function and its line in `_init`, nothing more; it must not lean on the test before
  it, since the parts are dealt from those lines (`tests/test_parts.gd`, #447).
- **flow_check**: the whole game driven as a person would, through menus, matches, practice, the tournament, the
  compendium (its words checked against a match and readable at 4.5 : 1), replays, both hands.
- **skater_check**: every built skater's model and clips (hands on the stick, the deke, the block, the carry, a hit's
  fall and flight, a class's ability clip where `Skater.ABILITIES` has one).
- **rink_check**: the ice, boards, glass and nets as drawn match `Rink`, the puck as drawn, and every arena (the
  aisle round the boards clear, the animated crowd's numbers).
- **sound_check**: every sound has its four set files and a hook, every hooked event is one the sim sends, every
  class has its voice lines.
- **selfplay**: bot matches run clean. With a gameplay change, report its `SAVE %` line (the owner, #55: keep the
  goalie's save % on on-target shots about 75%) and compare goals and save % with the newest numbers in
  `docs/history.md`.
- **log_check**: practice played as a person, the play log written by the game and read back line by line.
  **skate_check**: the skating numbers per class (speed-up, stop, glide, turning circle), no pass mark.
- **net_check / update_tests / update_check**: two games play together online; the updater's rules and real builds.
- **design_page_check**: the design page still parses the documents' headings and tables. After a new or rebuilt
  skater, also `python tools/design_portraits.py <look>`.
- **privacy_check**: no home folder path, user name or author email in the tracked files.

Report tools with no pass mark (bot probe, ceiling, zone play, perfect match, shot / tip / one-timer / goalie sims,
balance): `docs/manual/checks.md`, each with when to run it. A new worktree has no `.godot` folder: run
`$GODOT --headless --path . --import -- --refresh` once before any `--script` check. Two branches can each pass and still
clash once merged: after merging, run the checks on the result, not only on each branch.

Godot gotchas that cost time here:
- A GDScript parse error makes a `--script` run hang instead of exiting: always run with a timeout.
- After adding a script with a new `class_name`: `$GODOT --headless --path . --import -- --refresh`.
- Inferring a type from an Array element is a parse error: write `var x: bool = arr[0]`, not `var x := arr[0]`.
- git turns LF into CRLF on Windows (`core.autocrlf`); the warnings are harmless. Python scripts that replace text
  in a CRLF file must match `\r\n`. `play.bat` must keep CRLF.
- `native/steady_locale.dll` (loaded by `scripts/steady.gd`) works round a Godot 4.7 Windows bug that crashes the
  game silently while shaders compile. Keep it.
- Godot's own TLS can't reach GitHub on a PC with Avast; the updater falls back to Windows' `curl.exe` by itself. On
  Windows Godot sees a refused port as a timeout.
- `Parameter "t" is null` (once, or thousands of times) in a headless run is Godot's dummy renderer (`servers/rendering/dummy`), which two
  threads loading textures at once can upset: a game with a window doesn't use it. The `errors` line of `net_check.py` fails then: run it again.
- The console Godot exe runs the real game as a child process, so netstat and kill have to target the child
  (`net_check.py` does). Online tests bind to 127.0.0.1 (`--bind=127.0.0.1`) so Windows never asks about the firewall.

## Where things are

- `scripts/sim/`: the game itself, pure GDScript, no physics engine, fixed 60 Hz steps, deterministic for a seed.
  `rink.gd`, `skater.gd` (skating, `ROLES`, states), `puck.gd`, `goalie.gd`, `aim.gd` (what the crosshair is on),
  `match.gd` (rules, contacts, abilities, events), `bot.gd` (what a bot wants) and `bot_mind.gd` (how well and how
  soon), `box_score.gd`, `mirrors.gd`, `wraparound.gd`, `skins.gd`, the drills (`shot_drill.gd`, `dummy_drill.gd`,
  `goalie_drill.gd`, `skill_drill.gd`), the tutorial's lessons (`tutorial.gd`), the tournament (`tournament.gd`,
  `camp.gd`), the one between people (`cup.gd`, #563).
- Rules of the sim: views never change the sim; they read it. Read a passive or a stat through `Skater.stats()`, never
  `Skater.ROLES[role]` (the camp's cards change them). Any new way to put a skater down must call
  `Match._conc_broken`, and a new lasting ability adds itself to `Match.concentration` and `_conc_broken` (#301).
- `scripts/view/`: rink and arenas (`rink_view.gd` the castle, `tavern_view.gd`, `elven_view.gd`; the arena is a view
  only), skaters (`skater_view.gd`, `stick_hands.gd`), the per-class effects (`*_fx.gd`), cameras, crosshair, HUD,
  menus (`menus.gd`, look in `ui_theme.gd` on `assets/ui/`), the join screen (`join_stage.gd`: never load or touch a
  texture on a worker thread), the compendium (`compendium.gd`; all its words in `compendium_text.gd`: when a class or
  a rule changes, check its sentence there), the tournament and camp screens, replays (`replay.gd`), skate tracks, the
  hat shower, `units.gd` (on screen mph and feet; the game, logs, tools and docs stay in metres and m/s).
- `scripts/game.gd` runs a match and feeds the views (also the tournament's `tour_*`: anything that changes the run on
  the host must end in `_tour_tell()`); `scripts/boot.gd` is the main scene; `settings.gd`, `graphics.gd` (the VIDEO page's options), `controls.gd`, `binds.gd` (which button does what, #550) (read a
  device only through `Controls`: `Controls.muted` is on while the developer chat is open; name a button only through `UiText.keys`, never by hand).
- `scripts/net/`: online play (`net.gd`, `snap.gd`, `own_skater.gd`: a client's own skater drawn at once, `net_guard.gd`: a new message from a client needs its row there (#547), `match_file.gd` for
  recorded matches, `steam_link.gd`: the only script that talks to Steam, by `addons/godotsteam/`,
  `cup_run.gd`: a tournament between people (#563), `party.gd`: RANKED / UNRANKED's party and its queue; `match_maker.gd`: who plays whom, pure, and `match_search.gd`: finding them over Steam, off until the game has its own number there; `people.gd`, `blocked.gd`, `reports.gd`: who else is here, removing, blocking (`Blocked.has(steam_id)`), #551, #553). Two games play together
  when `Net.PROTO` and the rules' fingerprint match: a new file both ends must agree on goes into `Net.RULES`; a change
  to what's sent needs a new `PROTO`. `docs/DESIGN.md`, "Who can play with whom".
- `scripts/updater.gd`, `update_install.gd`, `view/update_button.gd`: the in-game updater. `scripts/play_log.gd`: the
  play log of each launch (`%APPDATA%/Godot/app_userdata/Frostbreak/sessions/`), read with
  `python tools/session_report.py` after the person plays. `scripts/audio.gd`, `scripts/voices.gd`: sound from the
  match's events. `scripts/dev/`: the developer chat (F1), left out of builds; `/process-notes` handles its notes.
- `tests/`: `sim_tests.gd`, `update_tests.gd`, `dev_chat_check.gd`. `tools/`: every check, picture and build tool;
  `tools/skaters/` the skater build, `tools/rink/` the arenas, `tools/balance/` the suite.
- `assets/skaters/`: the built low-poly skaters, all a release has. `assets/skaters_original/`: the original models, in the
  project only (#546): the builds leave them out, the Developer page's Character models switches to them. A model's file:
  `Skins.file` (tools: `tools/skaters/skater_files.py`). `assets/characters/`: the D&D game's cast and the Meshy models,
  kept for building skaters; Godot ignores that folder. `assets/sticks/`: Meshy sticks (ignored by Godot too).
  `assets/rink/`: arena textures, props and crowds. `docs/`: design, contracts, reference pictures (`docs/match`,
  `docs/rink`, `docs/skaters`, `docs/ui`).
- Longer notes on each of these: `docs/manual/features.md`, "Where things are, the long notes".

## Pipelines

In brief; every step, flag and picture is in `docs/manual/pipelines.md`.

- **A skater** (new or changed): a look in `LOOKS` in `tools/skaters/build_all.py`, then
  `python tools/skaters/build_all.py <look>` (background Blender), `--import`, the skater check. Clips are poses in
  `tools/skaters/skate_poses.py`, solved on each body's own skeleton; a clip's timing must match the sim's constants
  (`Match.*_TIME`, the goalie's `MOVE_OUT` / `MOVE_HOLD` / `MOVE_BACK`). After any pose change read the build's
  `LETGO`, `REACH` and `INSIDE` lines and look at pictures. `team_shade.py` makes each look's two team uniforms. The
  puck carry is held to the owner's photo (ticket 263, the gold standard).
- **A move measured from footage** (#450): clips of real skaters, one folder a move, one clip an angle, outside the repo;
  `python tools/skaters/footage.py compare <folder>` puts our clip beside the skater's and suggests values for
  `skate_poses.py`, which a person decides on. After changing it: `footage.py --selftest`. How to film, what the numbers
  mean: `docs/skaters/footage.md`. No frame, clip, face or name of a skater ever goes in the repo.
- **A class's look**: a body modelled in Blender (the older ones: Meshy or the D&D game), concept art first (`docs/concept/`), each class's stick from Meshy
  stood up by its row in `tools/skaters/prep_stick.py`, its ability clip in `skate_poses.CLIPS`, its effects as view
  pieces (`scripts/view/*_fx.gd`), sounds free synth (`tools/synth_*.py`) through `make_sfx.py --set=`.
- **A modelled stick**: concept art (`tools/make_image.py`, Gemini, paid), Meshy image-to-3D (paid), stood up by one
  row in `STICKS` in `tools/skaters/prep_stick.py` (#406; how: `docs/skaters/README.md`), named in `STICK_MODELS`,
  rebuild the look. Cut a Meshy model's 2K texture to 1024 px (`tools/skaters/shrink_glb_texture.py`)
  before committing it: the repo is public.
- **A skin**: a `LOOKS` entry, then a row in `Skins.TABLE`. **A faction**: a `UiText.FACTIONS` entry plus its looks.
- **Pictures**: `tools/match_shot.gd -- <out> --moment=...` exports a match moment as GLB and cameras;
  `$BLENDER -b --factory-startup --python tools/rink/render_shot.py -- ...` renders them. `tools/skaters/scene_shot.gd`
  for clips, `tools/ui_shot.gd` then `python tools/ui_shot.py` for menus and the HUD (`docs/ui`),
  `python tools/rink/render_all.py` for the rink. Look at the PNGs.
- **Arenas**: `tools/rink/tavern_assets.py`, `tools/rink/elven_assets.py`, `tools/rink/make_rink_textures.py`
  (background Blender), then `--import` and the rink check.
- **Releases**: merge to master and `release.yml` tests, builds and publishes (Windows and Steam Deck); a failed one
  or an installer fix: `gh workflow run release.yml`. Local builds: `python tools/build_win.py`,
  `python tools/build_deck.py` (write `build/`, ignored); with `--steam` the build for Steam, our updater off (#559). Test an exported build headless with a user arg.
- **Music, sounds, voices** (ElevenLabs, paid): `tools/make_music.py` + `loop_music.py`, `tools/make_sfx.py` (four
  takes a sound, one per sound set; `--set=` re-picks for free), `tools/make_voices.py` from `tools/voice_lines.json`
  (`--dry` first). Raw takes stay in `src/` folders so re-cutting is free. To make the design page's sound picks
  everyone's, put each first with `make_sfx.py --set=`.
- **Balance** (only when the owner asks): numbers live in `Skater.ROLES` and the constants at the top of `match.gd`,
  `goalie.gd`, `bot.gd`, `bot_mind.gd`. The suite: `tools/balance_suite.py`, which command after which change in
  `docs/balance/README.md`.

## Tickets and what they cost in tokens

Tickets are the repo's GitHub Issues (`gh issue list`). `tools/tickets.py` estimates what each one will cost in Claude
tokens and measures what it really cost, from Claude Code's own logs. It needs `gh` signed in.

- `python tools/tickets.py`: every ticket with its size, its token estimate, the tokens measured so far, who has it
  checked out, and the total for all open tickets. Tokens are new input plus output, as account usage counts work;
  cached re-reads of the conversation are left out, and there are no dollar figures (we track usage, not money).
  `--assume 7=S,8=M` shows a what-if without writing anything.
- Checking out: one person works a ticket at a time. Before starting one, `python tools/tickets.py take <n>` (it
  refuses while someone else has it); when the round's pull request is merged, or the work is dropped,
  `python tools/tickets.py release <n>`. Never work a ticket someone else has checked out: ask them. That holds for work
  that has no ticket of its own yet too (a note, a fix spotted in passing): look for one that covers it first (#369, under
  "Talking and deciding").
- Sizing: when a ticket is filed or picked up, Claude reads it, sizes it on the table at the top of
  `tools/tickets.py` (XS a tweak ... XL a pipeline; the size is the number of Claude calls the work usually takes,
  calibrated on this project's own work) and runs `python tools/tickets.py size <n> <size> "why"`. That adds a
  `size:` label and an estimate comment to the issue (`--dry` shows the comment first). Sizing is part of filing a
  ticket; other comments on someone else's ticket are seen by everyone on the repo, so write those when asked.
- Measuring: name the ticket in every commit message for it (`Goalie covers a slow puck (#7)`), on its own ticket
  branch (merged into the round's branch, so `used` still finds it). When the ticket's work is merged, each person
  who worked on it runs `python tools/tickets.py used <n>` (and `--post` to put the numbers on the issue). Work counts
  toward the next commit made on its own branch (not commits that came in from other branches, and not merge commits:
  work that only led to a merge, such as reviewing, merging and resolving conflicts, is shown as shared work and
  counted toward no ticket; #25). Start Claude in the repo folder or the worktree it works in, and keep the local
  branch until it's measured (its GitHub copy goes with the merge, #132). Any `#N` (or "issue N") in a commit message
  counts as naming that ticket, so mention other tickets without it ("the updater ticket").
- Now and then, `python tools/tickets.py calibrate` compares the real average call with the one the estimates use
  (`PER_CALL`), and shows finished helper tasks next to the size they would have been. Adjust `SIZES` or `PER_CALL`
  when they drift.

## Related projects

- **Slampipe** (github.com/munkeemann/slampipe, public): the owner's 3v3 robot ball game this one is modelled on:
  controls, exact crosshair shooting, the power meter, classes, play logs, sound tools, Windows and Steam Deck builds
  published on GitHub Releases with an in-game updater. When Frostbreak needs one of those (releases, online play),
  look there first.
- **Spoken Realms**: the owner's D&D game, where the characters come from (not public; everything needed is copied
  into `assets/characters`).

## Setting up a new PC

Godot 4.7.1 (the normal and the console build), git, Python 3 with Pillow (numpy for some tools), Node for the design
page's check, and Blender 5.2 only for building skaters or rendering pictures. Set `GODOT` and `BLENDER` to the
console Godot and `blender.exe`. An ElevenLabs key (`ELEVENLABS_API_KEY`) is only needed to make new sounds. To work
the way the owner does in every project, copy the "How the owner works with Claude" section into your own
`~/.claude/CLAUDE.md`.
