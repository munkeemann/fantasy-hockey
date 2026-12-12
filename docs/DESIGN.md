# Frostbreak (working title): design, first build

The user's pitch (12 Dec 2026): "a 3v3 fantasy hockey game in an arcade style. look to my slampipe game for
inspiration. instead of robots we're using the fantasy models from the D&D game. for shooting the puck, keep the same
LT for shot power and RS for aim. make them skate instead of run. the arena is a hockey rink."

## What carries over from Slampipe

- 3v3, couch first: the keyboard + mouse and every gamepad that joins each play one skater in third person (the screen
  splits), bots fill the other slots.
- Third-person camera over the right shoulder, a crosshair in the middle of each view. No aim help in matches.
- One button shoots or passes, decided by where you aim (Slampipe's throw): **LT held = shot power, RS = aim**.
  Crosshair on something (a teammate, the ice) = the puck goes exactly through that point (a pass along the ice, or a
  shot at the net mouth you can see). Crosshair on open air = a real lifted shot along the crosshair at the held power.
  The power meter fills in 0.75 s then falls (bottom = fake), as in Slampipe.
- LT held without the puck calls for a pass; a pass arriving while LT is held is a one-timer (shot on arrival).
- Three classes with real differences (the user's Slampipe lesson: heavy slow + hard to knock over + hits hard,
  light fast + fragile, medium between with the best shot):
  - **heavy** (Bruiser): slow to get going, heavy momentum, hardest checks, hard to knock down.
  - **medium** (Sniper): the hardest, longest shot; shoulder check that knocks the puck loose.
  - **light** (Dangler): fastest, most stamina, poke check (steal), spin-o-rama deke.
- Contact is a skill: a check's force = the hitter's speed along the line into the target (plus a lunge) less the
  target's speed away. Big hits send a skater sprawling and sliding across the ice; light ones bump.
  Checks and poke checks go where the left stick (WASD) points, straight ahead with the stick centred; the crosshair
  aims only shots and passes (the owner, #12: "change the check and hit to be relative to the LS input, not the
  crosshairs"). The Bruiser's big hit (class move) hits everyone close round it.
- Pure GDScript sim (no physics engine): deterministic, runs headless, bots play full matches in tests.

## What's new for hockey

- **Skating, not running.** Momentum on ice: speed builds stride by stride (each push is a pulse, the view's legs
  follow the same phase), gliding keeps speed with little friction, turns carve (the faster you go, the wider the
  turn; a tight turn at speed costs speed and does crossovers), and B / Ctrl is a **hockey stop** (spray of snow,
  stops in about 0.6 s; a heavy takes longer). RT / Shift is a sprint (harder strides, uses stamina).
- **The rink.** Roughly NHL proportions, 60 x 26 m, 8.5 m round corners, boards and glass all round (the puck and
  the skaters bounce off them), nets 4 m in from each end. No offside, no icing (arcade).
- **Goalies.** Each team has an AI goalie (a big creature in the crease): it slides to stay between the puck and the
  net, at a limited speed, so the way to score is to move the puck: cross-ice passes, one-timers, corners. Shots hit
  its body and rebound. Not playable in the first build.
- **Fantasy teams.** Two factions, each with a look per class and a goalie (Spoken Realms' Meshy models):
  - Realm: heavy barbarian, medium fighter, light rogue, goalie armoured guard.
  - Greenskins: heavy orc warlord, medium orc, light goblin, goalie troll.
  Each team also wears its colour (a ring on the ice under each skater, the stick, name tags).
- **Match.** Faceoff at centre ice to start and after every goal (the puck drops, first stick to it wins).
  3 minutes, golden-goal overtime on a tie.

## Controls (first build)

| | Gamepad | Keyboard + mouse |
|---|---|---|
| Skate | Left stick (camera-relative) | WASD |
| Aim / camera | Right stick | Mouse |
| Shoot / pass (hold for power) | LT | Left mouse or Q |
| Sprint | RT | Shift |
| Check (no puck; where the left stick points) / deke (with puck) | X or RB | Right mouse or E |
| Hockey stop | B | Ctrl or C |
| Spin-o-rama / poke check (class move) | A | Space |
| Quick turn (camera swings round 180 degrees) | R3 (right stick click) | R or middle mouse |
| Puck cam on / off (the camera follows the puck) | Y or L3 (left stick click) | F |
| Pause | Start | Esc |

## Not in the first build

Online play, replays, set plays, playable goalies, more factions. (Sound and music came in on 12 Dec: four soundtrack
options and four takes of every sound, picked in Settings; see `docs/sound_board.html`.)

## Releases and updates

The owner (ticket #9): "create a simple update function so that the game downloads the latest version when out of date
with github". Ported from Slampipe's updater, Windows only for now.

- **What the player sees.** A Windows build asks GitHub, 2 s after it starts, which release is the newest. It never
  holds anything up (the request runs on a thread, or through Windows' curl.exe when an antivirus blocks Godot's secure
  connection, and gives up after 15 s), and if it fails or the build is up to date, nothing shows. When a newer build
  is out, the front menu shows **UPDATE TO BUILD N** above PLAY (d-pad up from PLAY). A press downloads the release's
  zip (the progress shows on the button; menus and matches carry on meanwhile), checks its size and SHA-256, puts its
  files in place of the running ones and restarts into the new build once the front menu shows (a match is never cut
  short). After the restart the front menu says "Updated to build N". If anything fails, the game is exactly as it was
  and the button says why and offers to try again. Settings and play logs are untouched.
- **Never from the editor.** A run from the editor or `play.bat` is not an exported build and has no build stamp: the
  updater is off there, asks nothing and touches no file.
- **Version.** Every exported build carries `build_stamp.txt`: `<N> <commit>[+changes] <YYYY-MM-DD>`, where N, the
  build number, is the commit count of what was built (`git rev-list --count HEAD`), so every later master build has a
  higher one. The window title says "Frostbreak (build N)". A release is newer when its N is higher; the same or a
  lower N is never offered.
- **Release layout** (what the game reads from `https://api.github.com/repos/munkeemann/fantasy-hockey/releases/latest`,
  no token: the repo is public): a release tagged `build-<N>`, titled "Frostbreak build N", with two files:
  `Frostbreak-windows-build-<N>.zip` (a `Frostbreak/` folder with `Frostbreak.exe`, `steady_locale.dll` and
  `README.txt`) and `frostbreak-build.json` (`{build, commit, date, files: {windows: {name, size, sha256}}}`). Without
  the JSON the game falls back to the number in the tag. Drafts and pre-releases are never "latest", so a release can
  be prepared as a draft first.
- **Building.** `python tools/build_win.py` exports the "Windows" preset (`export_presets.cfg`) into `build/` (ignored
  by git) and writes the zip and the JSON. It stops if the builder's home folder, user name or git email is in the
  tracked files, the exe, the zip or the JSON (`tools/privacy_check.py`), and says NOT FOR RELEASE unless it built
  master as pushed with nothing uncommitted.
- **How it's checked.** `tests/update_tests.gd` (the version compare, GitHub's JSON, unpacking and swapping files in a
  fake folder, the front menu's button) and `python tools/update_check.py` (two real exported builds against a fake
  GitHub on 127.0.0.1: the older one finds the newer, downloads it, replaces itself and restarts into it, from the
  front menu and headless; a silent GitHub doesn't hold up the menu; cut, stalled, damaged and missing downloads and a
  folder it can't write in all leave the game as it was).
- **Not yet:** the Steam Deck (Linux) build and its update; release notes on the update button.
