# Frostbreak: the features in detail

Moved out of `CLAUDE.md` (#397) so the manual stays short. Everything here was the manual's own text; read the part you
need when you work on that feature. When a feature changes, change its notes here (or in `docs/DESIGN.md`) in the same
commit. The rules that apply to all work are in `CLAUDE.md`.

## The game, feature by feature

3v3 arcade fantasy ice hockey in Godot 4.7.1. The owner's pitch: "a 3v3 fantasy hockey game in an arcade style. look
to my slampipe game for inspiration. instead of robots we're using the fantasy models from the D&D game. for shooting
the puck, keep the same LT for shot power and RS for aim. make them skate instead of run. the arena is a hockey rink."

- "Frostbreak" is a working title. Two teams: the Realm (barbarian, elf ranger, halfling rogue; dark knight in goal) and the
  Greenskins (orc warlord, orc huntress, goblin cutpurse; troll in goal). Classes of three weights, as in Slampipe:
  heavy (nearly a medium's speed since #285 but the slowest to turn and stop, #291, hits hard, hard to knock down), medium, light (fastest, best stamina, quickest stick check). The heavy the
  game started with is the Barbarian (the Realm's a human, the Greenskins' the orc warlord, with the same
  moves since #254, the owner: "orc warlord should jsut be barbarian on greenskin team lol"); his key in code, saves and logs is `heavy`. #242, the owner: "hide the old Dangle and Sniper types, and
  officially rename Bruiser to Barbarian": the Sniper (`medium`) and the Dangler (`light`) are hidden, `"hidden": true`
  in `Skater.ROLES`: nobody can pick them, offline or online (`UiText.classes()` leaves them out; `all_classes()` has
  them), but they still exist for old logs, tools and tests (`--lineup=hml,hml`; take the flag off to bring one back).
  The usual line-up, what bots play unless a card is changed, is the Barbarian, the Ranger and the Rogue (`Match.USUAL`;
  selfplay's default, `hrg,hrg`). Online version 39 (40: the orc warlord, #254; 41: the join screen's spots, #251; 42: the Monk's waits and tips, #253; 43: the bots' level, #271; 44: the 16 Dec balance round and the Rogue's wrap-around, #278-#285; 45: the stick check on the left stick, #294; 46: the box score, #295; 47: the round of #298-#303, concentration, aimed draws, hats; 50: backwards skating faces up-ice, #344; 57: the tournament's bots' level and classes, #330; 58: the deke that beats a defender, #390; 59: the December classes, #386-#389). The classes since the first three:
  A fourth class, the Ranger (#115; a medium; the Realm's elf ranger, the Greenskins' orc huntress), is in the class
  data (`Skater.ROLES["ranger"]`): pick it on the join screen or in practice, for a person or a bot, or with a tool's
  line-up (selfplay's `r`, balance_check's R). See "The Ranger" in `docs/manual/pipelines.md`.
  A fifth, the Paladin (#123; a heavy; the Realm's Meshy plate knight, the Greenskins' orc berserker), the same way
  (`Skater.ROLES["paladin"]`, selfplay's `p`: `--lineup=pml,pml`). See "The Paladin" in `docs/manual/pipelines.md`.
  A sixth, the Sorcerer (#126; a light; the Realm's Meshy gnome sorceress, the Greenskins' goblin), the same way
  (`Skater.ROLES["sorcerer"]`, selfplay's `s`: `--lineup=hls,hsl`). See "The Sorcerer" in `docs/manual/pipelines.md`.
  A seventh, the Druid (#141, the owner's "9th class"; a medium; the Realm's elf, the Greenskins' orc), the same way
  (`Skater.ROLES["druid"]`, selfplay's `d`: `--lineup=hdl,mdl`). See "The Druid" in `docs/manual/pipelines.md`.
  Another, the Rogue (#174; a light; the Realm's Meshy halfling, the Greenskins' Meshy goblin cutpurse), the same way
  (`Skater.ROLES["rogue"]`, selfplay's `g`). See "The Rogue" in `docs/manual/pipelines.md`.
  An eighth, the Cleric (#175; a light; the Realm's Meshy halfling cleric, the Greenskins' Meshy goblin temple monk),
  the same way (`Skater.ROLES["cleric"]`, selfplay's `c`: `--lineup=hmc,hml`). See "The Cleric" in `docs/manual/pipelines.md`.
  Another, the Monk (#173; a medium; a Meshy human monk and orc monk), the same way (`Skater.ROLES["monk"]`,
  selfplay's `k`: `--lineup=hkl,hkl`). See "The Monk" in `docs/manual/pipelines.md`.
  The Dragon-Knight (#386; a heavy; `scripts/sim/dragon_knight.gd` behind `Kits`, selfplay's `f`): `docs/classes/dragon.md`.
  The Bulwark (#387; a heavy; `scripts/sim/bulwark.gd`, selfplay's `b`): `docs/classes/bulwark.md`.
  The Riftweaver (#389; a light; `scripts/sim/riftweaver.gd`, selfplay's `w`): `docs/classes/riftweaver.md`.
  The Bard (#388; a light; `scripts/sim/bard.gd`, selfplay's `n`): `docs/classes/bard.md`.
- Shooting is the owner's rule from Slampipe: the puck goes exactly where the crosshair is (no aim assist, no random
  spread for people). Hold LT to fill the power meter and let go; the meter fills then falls, the bottom is a fake.
  How long it is held picks the shot (#217, the owner: "let's do this from the design doc next"): a tap (under 0.15 s)
  is a snap (the slowest shot, no wind-up for the goalie), part way up a wrist shot (from the snap's speed up the meter),
  the meter's top a slap (a wind-up of at least 0.3 s that slows the skater, 15% over the class's shot speed, the
  fastest; #228, the owner: "snap shots are not fast, but they come out quick ... slap shots are telegraphed but very
  fast": `SNAP_POWER`, `wrist_power`, `SLAP_BOOST`), the goalie reading it
  from the wind-up's start unless a skater screens it). Till the GREAT band ends he shoots across his body as he skates on,
  forehand or backhand, the stick drawn back opposite the shot; past it he squares up for the slap (#443; `Skater.square_up`,
  `shot_stick.gd`, `skate_legs.gd`; `docs/DESIGN.md`, "Which way he faces to shoot"). `Match.held_shot`, `_slap_tick`; `docs/DESIGN.md`, "Three shots
  from one button (#217)". Online version 33.
  Two bands on the meter (#329, Sean: "make a small zone on the shooting bar"; the owner: "add one for wrist shots in
  addition to slap shots"): LT let go 0.50-0.55 s in, the GREAT shot (a wrist shot as fast as a slap; a bronze band, #370,
  Sean: "Make the current "wrist perfect" shot be a "great" shot, and the one at the end be the "perfect" shot"), or
  0.77-0.83 s in, the meter's peak as it turns, the PERFECT shot (a gold band; #364, Sean: "I want the "perfect" shot to be
  at the peak of the triangle"; a slap 25% faster still, the fastest shot, leaving after its wind-up as any slap), which from 10 m out may send the goalie
  the wrong way (`Match.PERFECT`, `Goalie.fool_by`). Let go in a band, an armed shot is boosted as much (#364, "A perfect
  shot should also boost the speed of abilities": the rocket by its own speed, the guided shot and the blast; `Match.boosted`).
  Every shot leaves 4.47 m/s (10 mph) faster since #365 (Sean: "Bump up the speed of all shots by about 10 MPH (not
  including passes)": `Match.SHOT_EXTRA`, in `shot_speed_for`, `perfect_speed`, `ROCKET_SPEED`, `TIP_SLOW`,
  `Wraparound.SHOT_SPEED`; passes and the goalie's clear as they were). No
  plain shot is read late by a roll any more, only the Ranger's rocket and the Cleric's guided shot. `docs/DESIGN.md`, "Perfect shots (#329)". Online
  version 51.
  LT only shoots (#86); A passes along the ice the way the left stick points (below). LT held without the puck as a pass
  or shot arrives one-times it at once (#375, Sean's idea: no timing, no whiff, full power; online a press within the
  person's lag still counts); bots time a let-go (#348: 0.1 s either side, else a whiff; `Match._swing_tick`, `docs/DESIGN.md`, "The
  one-timer's timing"; online version 52); A held without it drops the skater to one knee to block shots (#154, below).
- Built 12 Dec 2026 (first playable): menus, local split screen, bots, AI goalies, practice mode, play logs, a castle
  arena with crowds, 8 animated skaters, four soundtrack options and four sets of sound effects. Design: `docs/DESIGN.md`. How the parts talk: `docs/CONTRACTS.md`.
- Three arenas round the same rink: the castle (the default), the tavern, the Rowdy Alehouse (#51, the owner: "a
  rink in the middle of a giant tavern with two levels. in the background are bars, patrons, tables, etc."), and the
  elven galleries (#203, the owner of the concept: "#2 for the pictures looks amazing! i love the river running under
  the rink": two tiers of white arched galleries with lantern-holding elves, an avenue of great trees, a stream under
  the rink, a moonlit sky). Settings' Arena row or the join screen's Arena row cycles them; online the host's is
  played (online version 30). `docs/rink/README.md`.
- Four ices (#185, the owner: better looking ice, then "let's add all 3 and have the ice selectable in settings"):
  Settings' Ice row, next to Arena: Classic (the painted ice of before, the default: Claude's pick, nothing changes for
  anyone who ignores it), Polished, Worn, Frozen lake. It applies at once, mid-match too (`Game.apply_ice`, a material
  swap: `RinkView.set_ice`); online the host's (LOBBY and START carry "ice", online version 25); `--ice=classic|polished|
  worn|lake` for a run (not saved). `assets/rink/ice.gdshader` + `RinkView.ICE_LOOKS`; pictures bake the shader through
  `tools/rink/ice_bake.py`; `match_shot.gd --ice=` and ui_shot's `settings_ice` (`docs/ui/settings_ice_1280x800.png`). See "Ice looks" in `docs/rink/README.md`.
- Bot difficulty (#271, Sean: "Add a button to select bot difficulty where the hardest difficulty is their current
  accuracy and lower the accuracy of each difficulty by 5%. Make steps expert (current accuracy), hard, normal, and
  easy."): Settings' Bot difficulty row (after Ice) and the join screen's Bot difficulty row under Arena cycle Expert (the
  bots of before), Hard, Normal, Easy; Normal on a fresh install (#392, the owner's onboarding defaults; Expert until
  then, and a saved choice is kept); saved like the arena (tool runs keep no file, so they play Normal too unless they
  set `--difficulty=` or `Match.difficulty`). Accuracy is the share of the bots' shots on target (the shot event's `on_target`): below Expert every bot
  shot's target is moved off the spot it picked by a random angle seen from the puck (`Bot.AIM_ERROR`, radians,
  `Bot.aim_error`, through the match's RNG; `Match.difficulty` 1-4), tuned so each level is about 5 points under the
  one above. Goalies, passes and practice (its drills and dummies) are untouched. Online the host's (LOBBY and START
  carry "difficulty", online version 43; a client's plank shows it and does nothing, as ARENA). `--difficulty=expert|
  hard|normal|easy` for a run (the game and selfplay; not saved); selfplay's `DIFFICULTY` line prints the level and the
  on-target share. Numbers below the bot-match baselines; `docs/DESIGN.md`, "Bot difficulty".
  Since #333 the bots play like people (the owner: "sometimes they hit a crazy shot with perfect accuracy", "boneheaded
  decisions"): `scripts/sim/bot_mind.gd` (`BotMind`) holds their hands (misses that grow with pressure), wind-up, pass
  judging, reaction time, falling for dekes, `LEVELS` (a level is mostly the head now) and `HABITS` (one a class: a new
  class needs an entry). Bot decides what it wants, BotMind how well and how soon. `docs/BOTS.md`.
- Picked by Claude, not yet confirmed by the owner (ask before building on them): factions
  Realm v Greenskins; no offside or icing by default (#107 made both Developer toggles, off; on, Claude's simplified
  rules); 3-minute matches with sudden-death overtime; the rink is 67.5 x 29.25 m (#56: one
  number, `Rink.SCALE`, 1.125 times the first build's 60 x 26 m; see `docs/DESIGN.md`, The rink).
- A person can play goalie (#103, the owner: "add a goalie mode where the user can play as the goalie"): a side's goal
  is its fourth spot on the join screen (#251), practice's Goalie drill, online too; an empty goal is the AI's. See "Playing the goalie"
  in `docs/DESIGN.md`.
- The tournament (#306, the owner: "Go ahead and make a barebones version of the tournament"): LORDS' TOURNAMENT, a card behind PLAY (#562),
  32 lords' teams, five rounds, one loss and out. `scripts/sim/tournament.gd` (`Tournament`: teams, draw,
  simulated games, the save), `scripts/view/tournament_view.gd` (screens), `scripts/view/heraldry.gd` (crests, drawn in
  code), Game's `tour_*` functions. A rival's stars change its skaters' stats (`Skater.form`) and its bots (`Match.wits`);
  three stars is the plain game to the tick. A new class needs a job in `Tournament.JOBS`. The run is
  `user://tournament.json`, never touched by runs with user args. `docs/DESIGN.md`, "The tournament (#306)". Pictures:
  ui_shot's `tour_home`, `tour_start`, `tour_bracket`, `tour_later`, `tour_over`, `tour_out`, `tour_crown`. What the stars
  are worth: `tools/tournament_sim.gd -- --b=5,5,5 [--a=3,3,3] --games=60`, only when the owner asks for a balance run.
- The tournament's camp (#312, the owner: "Gold depends on in-game performance and strength of team beaten. make it like
  everyone else is betting on games and we make more for winning as the underdog"; the cards in "the tome/scroll theme
  from the compendium", "a consistent style"): after each win, gold at the crowd's odds and cards to buy, one for you and
  one for a teammate a night. `scripts/sim/camp.gd` (`Camp`: odds, prices, `CARDS`, what a card does), Tournament's
  `gold`, `cards`, `night`, `buy`, `redeal`, `scripts/view/camp_view.gd` (the screen: a campfire and a goblin's cart, #313, painted in
  layers in `assets/ui/camp`, `tools/make_camp.py`; the cards hang on the cart's rail). A card is the class's stats times
  something or a borrowed passive (`Skater.form`), or shorter waits (`Skater.boon`, `quicken`), so read a passive or a
  stat through `Skater.stats()`, never `Skater.ROLES[role]`. A new card needs a row in `Camp.CARDS` (`brief`: two lines on the card) and
  `assets/ui/cards/<id>.webp`: drawn by `tools/make_image.py` with the same words and `--ref` as the others, then
  `tools/make_cards.py` (numpy). `docs/DESIGN.md`, "The camp (#312)". Pictures: `tour_camp`, `tour_camp_bought`.
- The tournament online (#318, the owner: "can you add online multiplayer support for tournament?"): the bracket's INVITE
  ONLINE; up to two friends are the host's teammates. The host's PC keeps the run and sends it (`Net.Msg.TOUR`); a guest's
  `Game.tour` is then the host's (`tour_guest`: never saved, its own run put back after) and it only asks (`TOUR_ASK` ->
  `Game.tour_asked`). START carries "tour", so every PC builds the same match. Online version 48 (49: pucks off bodies, #338). Anything new that changes
  the run on the host must end in `_tour_tell()`. `docs/DESIGN.md`, "The tournament online (#318)". Pictures: `tour_host`,
  `tour_guest`, `tour_guest_camp`; `--host --tour` plays one by itself with `--net-test` (net_check's part D).
- Dropping and coming back (#529, Sean: "they should be able to reconnect to the same player position as before"): HELLO
  carries `who` (this game's own id, `user://online.cfg`, never sent on to anybody else), `run` (this launch) and `devs`. The
  host keeps a PC's places as it goes (`Net._keep_seat`) and gives them back (`_give_back`, `Game.person_back`): the skater
  in the match, the spot, class, hand and skins on the join screen, the teammate in a tournament. A goodbye on the join
  screen keeps none. The client tries again by itself for `RETRY_SECS` (`_dropped`). Ghosts (#530): an unplugged gamepad
  tells the host ("gone"), presses that land as a match starts are dropped, and a second line from the same launch ends the
  first. A stray key (#531): `Game.sure_joins`, on the PC that pressed it. Online version 72. Checks: flow_check
  `_rejoin_checks`, `net_check.py --rejoin`.
- Steam (#532, Sean: "Steam online integration, including showing player names and inviting. That really needs to work
  seamlessly"): `scripts/net/steam_link.gd` is the only script that talks to it, through GodotSteam (`addons/godotsteam/`,
  its README says which version). A host with Steam running is on a Steam line and on its port at once (`Net._steam_peer`
  beside `_peer`), with a friends-only lobby that carries nothing but the host's Steam id: a guest reads it, leaves the
  lobby and joins `steam:<id>`; from HELLO on it is the same as by address. INVITE on the join screen (and in a tournament),
  friends' games and invitations on JOIN, invitations taken in Steam. Names go with HELLO, WELCOME and the line-ups
  (`Game.name_people`, `Game.called`), only online and only on screen: `tag` (P1 ...) stays what the code and the play logs
  use, so no name gets into a log. Off until the person turns on Settings' "Steam invites" (#536): as Spacewar, Steam puts that
  game's controller layout on the pad and Frostbreak gets nothing from it until it is closed. Without Steam (not running, headless, `--no-steam`) nothing shows. `SteamLink.APP_ID` is
  480, Valve's test game, until Frostbreak has its own: friends see "Spacewar", and an invitation only reaches a friend whose
  Frostbreak is open. Four traps of the library, all met in `steam_link.gd` / `net.gd`: ordered-unreliable is sent as
  reliable; a line that closes throws away unread messages; a connect that fails never says so; asking for a lobby can
  fail silently. Checks: `tools/steam_check.gd`, `net_check.py --steam`, both with `tools/steam_fake.gd` for Steam
  (`--steam-fake=DIR,ID,NAME`: games find each other in a folder). Pictures: `lobby_steam`, `invite`, `join_steam`.
  What only two real accounts on two PCs show: Steam's own relay, the overlay's invitation, real friends lists.
- Removing, blocking, reporting (#551): `scripts/net/people.gd` (`net.people`: who is on the other PCs, a host's REMOVE, who isn't
  let in at HELLO), `blocked.gd` (`Blocked.has(steam_id)`, the list on this PC), `reports.gd` (a file on this PC, sent nowhere),
  `scripts/view/people_view.gd` (Menus screen "people", PLAYERS; its pages list, one, remove, block, report, saved, blocked, warn).
  PLAYERS is on the join screen and in the party once another PC is in (the last button: left from the first goes there), in the
  pause menu, and on JOIN. A person on a guest's PC opens their own. Online version 75: PEOPLE (host to guests), REFUSE "final"
  (don't try again), BYE "removed". Mute: there is nothing to mute (`docs/DESIGN.md`, "Removing, blocking and reporting").
  Flags for tests: `--net-remove-at=S`, `--net-block=ID`. Checks: `tools/people_check.gd`, `tests/people_tests.gd`, net_check
  `--people`, pad_check. Pictures: `people`, `people_one` ..., `lobby_people`, `party_players`, `pause_people`, `join_people`.
- A tournament between people (#563, Sean: "players can set up their own tournaments with no bots. They should be able to select number of
  teams and invite teams of players to set it up"): PLAYER TOURNAMENT, a card behind PLAY (#562).
  `scripts/sim/cup.gd` (`Cup`: teams, seats, draw, results, pure), `scripts/net/cup_run.gd` (`CupRun`, `Game.cup`: seats, matches, drops,
  what goes between PCs; every change on the host must end in `tell()`), `scripts/view/cup_view.gd` (screens "cup_hall", "cup_bracket").
  Nobody's seat is a skater less: `Match.sit_out(id, out)`. Online version 76: CUP, CUP_ASK, START's "cup". Bots on free seats (#566): `Cup.bots`, `Cup.fill`, off till the host picks a level. `--host --cup=<teams>,<a side>[,<bots' level>]`
  plays one by itself (`python tools/net_check.py --cup`). `docs/DESIGN.md`, "A tournament between people (#563)". Pictures: `cup_*` in
  `tools/ui_shot.gd`.
- The tournament's bots' level and classes (#330, Sean: "Players should be able to select bot difficultly and everyone should
  be able to select characters when in hosted tournament mode"): the start screen's Bots row (Expert ... Easy, as #271;
  it begins at the Settings level) is the run's (`Tournament.difficulty`, saved and sent with the run; an older run is
  Expert) and plays every match of it, on top of the rival's stars (Claude's pick: the level is every bot's aim, both
  sides', as in any match; the stars still say how one rival differs from the next). The bracket says it under the title
  ("Bots: Hard.", a guest's "(the host's)"). The bracket's YOUR CLASS changes the class of the skater the person plays,
  between matches, kept until changed (`Game.tour_step_role`, `Tournament.set_role`: the team's teamwork follows, the
  skater's cards stay); a guest's goes to the host as TOUR_ASK "role" for the teammate it plays. What stopped it before: the
  three classes were fixed at BEGIN ("The same three skate all the way") and a guest could only pick which teammate.
  Online version 57. Checks: sim `_tour_330`, flow_check's #330 steps, net_check's `tour class`.
- The game design document, for people (how it plays, what's in, in review and planned): `docs/GAME_DESIGN.md`.
  Its page (#239, the owner: "an html page that always mirrors the design document, but is organized better for human
  readability and interaction"): `docs/design/index.html`, double-click it. It keeps no copy of the text: it reads the
  document, the class pages and `rink.gd` each time it opens (opened as a file, from GitHub's master), so edit the
  documents, never the page. `parse.js` reads them, `diagrams.js` draws, `viewer.js` shows the models in 3D, `app.js`
  lays it out. After changing the documents' headings or tables run its check (`CLAUDE.md`, "Checks"); after a new or rebuilt skater
  `python tools/design_portraits.py <look>`.
  Online (#322): https://munkeemann.github.io/fantasy-hockey/, put up by `.github/workflows/pages.yml` a few minutes after
  each merge that changes it; there, as in the file below, Decisions and the sound picks are hidden (`FBSHARED`).
  To send it to people (#320): `python tools/design_one_file.py` (numpy, Pillow) packs it into `build/frostbreak_design.html`,
  a copy as of that day (7 MB; `--offline` has the 3D models inside too, 27 MB), without the Decisions and the sound picks.
  Saving (#247, the owner: "listen to them, choose my favorite, and have that reflected in the game"): `design.bat` opens
  the page through `tools/design_server.py` (this PC only, 127.0.0.1:8532), which saves the Sounds part's favourites to
  `sound_picks.json` and the Decisions answers to `design_answers.json` (read it when the owner says they answered), both
  at the repo root and out of git. `scripts/sound_picks.gd` plays the favourites, in a running game too; headless runs
  ignore them. Builds carry none: to make the picks everyone's, put each first with `make_sfx.py --set=`.
  One page per class in `docs/classes/` (#138; index `docs/classes/README.md`): when a class changes, update its page in the same commit.

## Controls, screens and practice

Windows: double-click `play.bat` (finds `Godot_v4.7.1-stable_win64.exe` in `Documents\Godot`,
`OneDrive\Documents\Godot` or on the PATH; refreshes Godot's class list when scripts changed). Command-line flags after
`--`: `--bots` (watch six bots), `--watch` (the recorded match of two perfect teams, #349; `--watch=FILE` another), `--quick` (straight into a match, keyboard and mouse), `--practice`, `--shooting`
(practice's Shooting drill; `--spot=<name>` with it, #378), `--checking` (practice's Checking drill, #87), `--goalie` (practice's Goalie drill, #103), `--tips`, `--passing`, `--onetimers` (practice's skill drills, #199), `--arena=castle|tavern|elven` (this run's arena, not saved), `--difficulty=expert|hard|normal|easy` (this run's bots' level, #271, not saved), `--host` /
`--join=ADDR` [`--port=N`] (online play; the test flags are listed in `scripts/net/net.gd`'s header) and the updater's
test flags (`--update-check` and others, in `scripts/updater.gd`'s header). A new flag is for tests alone, and does nothing in an
exported game, until it is added to `LaunchFlags.PLAYER` (#547).

For tools and checks use the console build of Godot 4.7.1. Below, `$GODOT` stands for it (set the `GODOT` environment
variable to its path) and `$BLENDER` for Blender 5.2's `blender.exe`.

Controls (pad / keyboard): left stick or WASD skate (body checks, stick checks and passes go where it points, straight
ahead when it's centred; #12, #86); right stick or mouse aim (shots); LT or left mouse / Q shoot (only: exactly at
the crosshair, the left stick has no say, #86); RT or Shift
sprint; LB or E body check (#75, the owner: "change LB to body check": by size and force it bounces off, stumbles,
knocks back, knocks down or explodes its target, a cartoon burst, and a smaller skater never explodes a bigger one;
one floored falls the way he was hit and, just short of exploding, is sent flying, the
Barbarian's furthest, #445, as a ragdoll, #455: `hit_react.gd`, `ragdoll.gd`, `docs/DESIGN.md`, "Hits: which way and how hard";
into the boards it pins its target there, longer the bigger the checker, #76; see `docs/DESIGN.md`, "The body check"
and "Pinned to the boards"); X or right mouse deke with the puck, the stick check without it, and at a faceoff the draw: the first centre to tap it
after the dropped puck hits the ice (NOW! on the HUD) wins the puck, a tap before that locks them out 0.3 s, nobody in
1 s and it's the old race to the puck (#167, the owner: "make a mini game for the faceoffs. whichever center taps X
soonest after the puck hits the ice wins control"; `Match._draw`, see `docs/DESIGN.md`, "The draw").
The winner's left stick at the tap aims the draw (#299, the owner: "LS is direction and X is still to win"): back to the
defender, left / right to that side's teammate, forward loose past the other centre, centred on his own stick
(`Match.draw_aim`, `Bot.DRAW_WAYS`; `docs/DESIGN.md`, "Aiming the draw"); selfplay's `DRAWS` lines say who has the puck
3 s later, ui_shot's `faceoff`, `faceoff2`, `faceoff4` show the prompt. X without the puck in play: the stick check (#77, the owner: "X
becomes stick check ... making contact with the puck will knock it loose."; since #294 it goes where the left stick points,
like the body check, straight ahead when centred, at once; heavies reach furthest and lights recharge soonest
(`Match.POKE_REACH`, `POKE_COOLDOWN`); a deke or a puck across toward the checker makes the puck easier to hit, one away doesn't
(`Match.puck_way`, `stick_r`); a deke away from a defender ahead within 4.0 m beats him (#390, the owner: "there seems to be
little reason to deke when you can just skate around people": no stick check for 0.7 s (a body check he still has, #521), sluggish, 35% of his speed kept;
`Match._deke_beat`, the `deke_beat` event; bots deke from `Bot.DEKE_AT` 3.7 m; `tools/deke_drill.gd` measures a deke
against going wide, one on one; `docs/DESIGN.md`, "The deke"); touching it pops it loose, the checker doesn't win it; see
`docs/DESIGN.md`, "The stick check"); RB or Z / the mouse's back side button, held without the puck, skates backwards
(#216, the owner: "is there a way we could add backwards skating next? do we have any free buttons?", RB: "sure"): the
body faces the other team's end (#344, the owner: "Skate backwards should have the player face the opponents side of the
ice"; up to 50 degrees toward a puck up-ice, `Skater.back_way`), a check or stick check with the stick at its own end goes
ahead (`move_way`), the left stick moves it back, sideways or forwards without turning it, at 65% of the
class's top speed and 45% of its push (`Skater.BACK_*`, `_skate_back`, `rb_backward`), no sprint; with the puck RB
dangles (#218, the owner: "and this one for when you have the puck. leave RB as the skate backwards button otherwise for
now"; `Match._dangle_input`, `docs/DESIGN.md` "Dangles"): a tap (let go within 0.2 s) by the left stick as RB went down,
relative to the skater: back the toe drag (the puck pulled in close and across), a side the puck across (to the
backhand or back, 0.15 s), ahead between the legs (the Rogue only, and the hidden Dangler: a short loose moment under the body
no stick reaches but an opponent's blade on it takes), centred across to the other side; held, the puck shield (the
puck beside the skates on the side away from the nearest opponent, slower: 82% / 88% / 95% top speed light / medium /
heavy; stick checks from the other side meet the body); the meter's fake then a dangle within 0.6 s sells it
(opponents near bite 0.4 s, the next shot read 0.06 s late); the puck rides at `Skater.hand_f` / `hand_z`
(`Skater.blade`), the stick check and the flurry hit it where it really is, so a check aimed where it was misses; a
light class's dangles reach furthest (`Match.DANGLE_REACH`); bots tap one against a stick check now and then and a
heavy shields when pressed (`Bot._dangle_at`, `_shield_hold`); online version 34; picking the puck up with RB held goes
back to normal skating (a dangle needs a new press); each deke and dangle moves the body its own way, legs included (#414:
`DekeHands.MOVES`, the view only); a wind-up still turns the body
to the aim; goalies ignore it; the stride clip runs in reverse while he goes back; bots back off a carrier coming at them in their own
half with it (`Bot.is_gapping`); online version 32 (INTENT's flag 64); see `docs/DESIGN.md`, "Skating backwards"
(it was Sean's poke check, #54, until #77); B or Ctrl / C hockey stop; A or Space pass (#86, the owner: "get rid of the dash and switch it with
pass. pass is based on LS input. LT is now only to shoot and takes no input from LS.": hold and let go, the puck slides
along the ice exactly the way the left stick points relative to the skater, up straight ahead, right its right, #70's
rule; straight ahead with the stick centred; a tap 15 m/s, filled over 0.75 s to 24 m/s, no fake;
`Match.pass_way`, `pass_puck`; the Dash, its class moves and the Directional
passing setting are gone, see `docs/DESIGN.md`, "Pass on A"). Drop pass (#298, the owner: "let's add drop pass though"): A
tapped (let go within 0.2 s) with the left stick within 35 degrees of straight back leaves the puck where it is (1 m/s)
for a teammate behind, the dropper barred from it for 1 s unless someone else touches it; held, it's the pass back
(`Match.is_drop`, `drop_puck`, `dropper`; the pass event's `drop`; bots `Bot._drop_at`; `docs/DESIGN.md`, "The drop
pass"). Without the puck, A held is the block (#154, Sean: "Currently pressing
the pass button when you don't have the puck doesn't do anything. Implement a blocking action that crouches your
character down to one knee in order to block shots easier."): down on one knee while it's held (`Skater.State.BLOCK`,
0.15 s to get down), up when it's let go or the puck comes (`BLOCK_UP`, 0.25 s); kneeling it glides to a stop fast,
can't sprint, check or stick-check and turns slowly toward the left stick (not with RB held, #216: it keeps
facing the play and doesn't skate backwards till it's up), and its body and the stick laid across the
ice stop a puck 0.9 m either side of its middle, up to 0.95 m high (a higher shot goes over; standing, its blade
and body take one under 0.55 m); a slow puck it takes, a hard one bounces back off it (`Match.BLOCK_*`,
`_kneel_blocks`; the numbers are Claude's). On its feet a skater's body deflects any puck its stick can't reach (#338, the owner:
"make it so the puck hitting a skaters hitbox deflects off of them"; `_body_hits`, either team's; `docs/DESIGN.md`, "Pucks and bodies"). Bots kneel in the lane of a carrier set to shoot at their net
(`Bot._block_at`). The call for a pass (#86) went with it: bots no longer pass to a person's call; see `docs/DESIGN.md`,
"The block"; Y or V the class ability (#62: a fantasy move of the character's own; a skater without one does nothing on Y;
the Barbarian's (both factions', #254) is a bat swing that knocks an opponent's head off, #63 (his passive, rebuff: an opponent medium or light skater who
bumps into him is knocked back a little, on its feet, puck kept, #168; with the puck, Y is his blast, #160: it charges his
next shot, which bursts the first light or medium opponent in its way, floors a heavy, never a goalie, and flies on at
80% of its speed, on its own path (#208: his charged crosshair looks through opponents to the net; #400: a kneeling blocker is blasted too, and a defender in its way screens the goalie until the blast, 0.25 s); his next Y 7 s later, 5.25 s after a swing, which reaches 2.375 m, #282; lost with the puck); Y with the puck is each class's with-the-puck ability
where one is built (`Skater.PUCK_ABILITIES`, `Match._puck_ability`); the Ranger's an arrow off its bow-stick toward the
crosshair that bursts a light skater, floors a medium and staggers a heavy, #115; with the puck the Ranger's Y arms the
rocket, #162, #198: no shot, a green glow on her blade, the arrow's cooldown spent then, lost with the puck or a pass;
her next shot (LT exactly through the crosshair as always) is the rocket: its own speed plus a share of the bonus, which
goes up to 50 m/s from 26 m out (her 42 m/s full-power shot from 10 m in): a quarter for a snap, half for a wrist shot,
three quarters for a slap (#278, `ROCKET_SHARE`: 32, 41 and 50 m/s from 26 m; all 4.47 m/s more since #365), a fifth of the usual drag till touched, a long green streak, and the
deadeye: from 10 m out the goalie reads it later (up to 90% of the time, from 26 m; #270, but always in time to move for
it, #274, Sean: "the goalie is not reacting at all when the shot comes from too far away") and misreads it more (up to
0.55 m), so from 25-30 m about a third score at a set goalie, against a tenth of her
full-power shots, and close in no more than her full-power shot (`Match.RANGE_*`, `_rocket_shot`); the Paladin's a
smite, the stick slammed
on the ice after a 0.4 s wind-up, 10 s apart, without the puck, #123; measured from where the stick hits (#155, Sean:
"when you use it very close they are killed (similar to how the barbarian works), but if they are further away (within
the boundary of where the marks are on the ground) they are knocked away and lose the puck"): within 1.5 m an
opponent's head comes off (the swing's head-off), out to the crack's rim, 4 m (`Match.SMITE_R`, the one number the sim
and the crack share), every opponent is thrown straight away and loses the puck, a light floored; one in holy light is
left alone (with the puck, #161, Y is his holy light instead: for 2 s, glowing gold, no body check
knocks him down, back, over or into the boards, no stick check takes his puck and no bump moves him, and no class
ability gets at him either, #177 (`Match.untouchable`; the Sorcerer's freeze still takes his puck), while he skates
on; the same 10 s cooldown; his passive, steadfast: a check can't pin him to the boards, #76's pin); the
Sorcerer's a freeze, #159 in place of #126's ice wall: the puck within 3 m of her (#279) freezes where it is for 1.5 s, its
carrier loses it, nobody (goalies too) can take it or move it till it thaws; out of range nothing happens and no
cooldown; her next Y 15 s later (#303), not with the puck, #126; with the puck her mirrors, #163: two copies of her 3.5 m either side, all
facing the net, the left stick picking her spot, a check popping a copy, 4 s (#400: the goalie guards one of the three, her 40% of the time, for 1 s), her next Y 10 s later (her passive, magic attraction: a loose puck within 2.75 m of her blade slides to her stick); the Druid's
Entangling Roots, a line of vines bursting through the ice from him the way he aims, 0.13 s after Y, 12 m long (to the
boards at most) and 1.5 m wide, holding every opponent skater on it in place (it stops and can't skate, skate backwards
or sprint for 1.5 s, a heavy 1.1 s, but stays on its feet, turns, keeps the puck, passes, shoots and dangles; never a
goalie, a teammate or one in holy light, #177), #156 (Sean: "Make roots hold nearby characters in place for a short
time", "make it a line ability where he is aiming"; #141's crosshair trip did nothing unless the crosshair was on
someone; online version 38): Y without the puck always casts, 16.5 s apart, #141, #281 (with the puck Y is his penguin, ticket 164, his next Y 11 s later; his passive,
thorns: a stick check on him tangles the checker, a 0.5 s stumble); the Cleric's holy shield, #175: the Paladin's holy light for 3 s on the teammate in the
crosshair (up to 22.5 m), else the nearest within 11.25 m (#280), never herself or a goalie, nobody there nothing and no cooldown;
with the puck Y arms her next shot, #198 (a gold glow on the blade; lost with the puck or a pass): that LT shot, at the
meter's speed, curves to the opponents' net's corner nearest the crosshair, a golden trail behind it, saveable (a bot aims it 2.5 m wide of the post, low, #400); 10 s
apart (her passive, silence: an opponent within 5 m of her can't use Y); the Rogue's smoke bomb, thrown at the
crosshair's spot (up to 15 m): a cloud 4 m across for 2 s that hides the puck (from people and bots) and makes the
goalie read a shot through it 0.15 s later, 10 s apart, #174 (with the puck, his sneak attack, since #283 an automatic
wrap-around: behind their net and skating across, Y takes him round the post he is heading for and tucks it in the near
corner, wherever he aims, the goalie following late through its own net; `Wraparound`; elsewhere nothing, no cooldown; his passive, pickpocket: beside or behind an opponent carrier within 1.8 m, 25% a second to lift its puck); the Monk's a flurry, nine quick jabs of the stick swept across the half circle in front of him in 0.6 s,
knocking loose any puck they touch (out to 1.8 m, 2 m at a jab's end), 7.5 s apart, #173, #253 (with the puck Y is his burst
instead: 1.4 times his speed for 3 s; his passive, tips: a teammate's low shot passing within 0.9 m
of his blade goes exactly to his crosshair on the net, or with none on it, or with it on the goalie (#276), to the open side by itself, #253; LT held he one-times it like anyone, #276); beside the crosshair each person's view has the icon of what
Y would do now (the ability, or with the puck the with-the-puck one) and the body check's (#165, Sean: "a small icon
for using a power with a more visible cooldown timer. I also want a cooldown timer for hitting.": `CooldownIcons`,
gold symbols on dark plates that dim under a clockwise sweep with the seconds left while recharging and flash when
ready, Y / V and LB / E under them; they replaced the gold bar; slate in a broken ring when ready with nothing to use it on, #464, `Match.y_none`; see
`docs/DESIGN.md`, "The cooldown icons" and "Nothing to use it on"); a skater beheaded or burst comes back three
seconds later (#157, Sean: "When a player is killed, make a 3 second respawn time.") on the end-zone faceoff dot of its own zone on the side where it fell, the other dot if that one is taken, #131,
the owner: "exploded/decapitated players now respawn on their defensive dots rather than center ice"; `Match.respawn_spot`;
see `docs/DESIGN.md`, "Class abilities" and its "Where they come back").
Concentration (#301): what a skater holds up after casting (`Match.concentration`: freeze, mirrors, roots, shield, an
armed shot) ends when it is floored or killed (`Match._conc_broken`, a `conc_end` event each). Any new way to put a
skater DOWN must call `_conc_broken` (`_take_out` does it for kills), and a new lasting ability adds itself to both. Not
concentration: smoke, burst, penguin, holy light, a shot in flight. `docs/DESIGN.md`, "Concentration (#301)". selfplay
prints how many spells were broken, by kind (the default line-up casts none of them: use `--lineup=prd,src`).
R3 or R / middle mouse quick turn (camera 180 degrees, toward the camera's shoulder); L3 or F puck cam on / off (#15; Y no longer, #62; L3 only with Settings' "Puck cam on L3" on, off by default, #109, the owner: "I keep hitting it by accident"; F always); Start or
Esc pause. Back (the pad's Select) or Tab held in a match is the scoreboard (#295, the owner: "Let's add some rocket league
style scoreboard and box score to the game"; Back no longer pauses a match): `BoxScore` (`scripts/sim/box_score.gd`,
`Match.box`) counts everyone's goals, assists, shots, shots on goal, kills, blocks, steals and saves from the events,
worth `BoxScore.POINTS`; the same table with the MVP on the final score, "+100 GOAL" beside the earner's crosshair
(`PointPops`); online the host's counts; `docs/DESIGN.md`, "Box score". In practice only, Back (the pad's Select) or G brings the puck back
(#85, the owner: "in practice tool, pressing select brings the puck back to you"): `Intent.fetch`, `Match.fetch_puck`
puts it on the person's stick wherever they are, out of a glove, the net or another stick, and play goes on (a matching
`fetch` event); the sim does it only when `Match.practice` is on. G is Claude's pick: free, beside F and R; "get". The owner (#62): "next up i want to remove focus on puck from Y, keep it on L3. and rename what is
currently on A to "Dash", since that's what they are for the most part. "Class ability" will go to Y and be more like
a fantasy ability." (#86 then made A the pass.) V is Claude's pick for the keyboard: free, between C and Space, and melee in many games; the
practice columns show the ability's row only for a skater that has one. Settings, DEVELOPER
(#33): Shooting mode Classic, or Precision (while LT is held the right stick aims slower, "Precision aim speed", 40% by
default; the Directional passing setting, #52, went with #86); Easy passing (#212, the owner: "make a developer
toggle for "Easy passing" where it aims a the teammate nearest your LS input, adjusting for their trajectory"), Off /
On, On on a fresh install since #392 (the owner's onboarding defaults: "Easy passing on"; Off before, a saved Off is kept): on, a person's A pass goes to the teammate (no goalie) whose blade is nearest the left stick's way (straight
ahead with it centred) within 60 degrees, led to where they'll be (their velocity, the pass's speed, the ice's drag:
`Match.easy_aim`, `puck_run`), else the plain pass; each person's own (`Intent.easy_pass` from their PC's Settings,
online version 31: INTENT's flag 32); the pass event's `easy` says who and why (play log, dev console; the dev
overlay's arrow points there); see `docs/DESIGN.md`, "Easy passing" under "Pass on A"; Icing and Offside (#107, the owner: "add icing and
offsides as toggles in developer settings"), Off / On, both Off (the arcade game). On, the real rules simplified for
3v3 (`Match._rules`; never in practice; online the host's, in START, online version 9): icing is a shot or pass from
behind the red line over the far goal line untouched (faceoff in the offender's end); offside is the puck brought over
the blue line with a teammate already over it, carried in at once, passed or shot in delayed with tag-up (faceoff at
the neutral-zone dot). HUD banner ICING / OFFSIDE and the referee's whistle; bots hold at the line and tag up. Run
flags `--icing` / `--offside` (the game and selfplay; not saved). See `docs/DESIGN.md`, "Icing and offside".
Developer overlays (#169, the owner: "make a developer mode toggle that turns on indicators for passing direction (an
arrow coming from the players skates), a shooting arc, and a small console showing logs relevant to the players
experience"), Off / On, Off: on, each person's own view gets the pass arrow on the ice from their skates
(`Match.pass_way`, longer while A is held), the shot's predicted arc while LT is held (`Match.shot_velocity` and a
throwaway Puck: `scripts/view/dev_overlay.gd`, one render layer a person, `DevOverlay.mask_for` on every camera) and
a fading 8-line console of their plays (`scripts/view/dev_console.gd`, on their CrossHair); Game's `dev_build`.
Practice and matches, a view only; see `docs/DESIGN.md`, "Developer overlays". Pictures: `match_shot.gd --dev`,
`ui_shot.gd --only=developer,hud1_dev,hud2_dev,practice_dev`. A firm push of the stick (half way or more) while A is
held still counts for 0.2 s after the stick is let go (#67: a pad's stick is back in the middle before its button is
up, so letting go of both together read as no stick; `Match.stick_way`, `STICK_GRACE`). Works in both practice drills. See `docs/DESIGN.md`,
Controls.

Rumble (#394, the owner: "Yes, definitely add rumble and more sounds for in-game clarity"): a person's own pad buzzes
for their moments only (checks taken and landed, knocked down, killed, the shot by power, a PERFECT release's double tick,
a one-timer, a pass received, goals, the goalie saving their shot, their shot off the post (#572), rooted or frozen, the puck lost): `scripts/view/rumble.gd`
(`Rumble.PATTERNS`, `EVENTS`), fed every sim event by Game like Audio, only `Game.players`' "padN" devices, never online
others or bots. Settings' Rumble row Off / Light / Full (Full by default). A new event that should be felt: a row in
`EVENTS` and a case in sound_check. `docs/DESIGN.md`, "Rumble and cues for clarity (#394)".

In goal (#103; `Controls.goalie`, `Goalie.person_step`): left stick or WASD slides across the crease (the goalie
stays in its crease); the right stick flicked (past 0.6, re-armed under 0.3) starts a save move: up-left glove,
up-right blocker, down-left left pad, down-right right pad, straight down five-hole (LT and RT together too); the
keyboard's Q glove, E blocker, Z left pad, C right pad, X five-hole. X or F covers a loose puck in reach (a whistle),
or freezes the one held; A or Space plays a slow loose puck onto the stick, and with the puck held passes (hold and let
go, the left stick's way, up-ice with it centred); LT or left mouse / R clears it (lifted, hard); holding it past 3 s
is a whistle. The camera stays behind and above the own net (`PlayerCam.goalie_team`); no crosshair. The keys are
Claude's pick: Q / E / Z / C round the WASD hand like the four corners, X the middle. The practice columns and the pause
card list them.

Join screen (#251, the owner: "let's revamp the "join the match" screen to look more like this mockup", "have them
in-game at center ice though and load the actual models. let players enter the game, choose a side, select a spot, then
cycle between classes"; #114 before it): the picture is the arena picked, with both sides' skaters standing at centre ice
(`scripts/view/join_stage.gd`, `JoinStage`: the real `SkaterView`s in their faction's look and side's colour, its own
camera from the -x side so the red line runs down the middle; Game opens it with the screen, frees it when the screen
goes, and hands it who stands where from `_refresh_lobby`), and Menus lays planks over it (`Menus.lay_stage`). A side has
four spots: places 0, 1, 2 its skaters (0 the outer one, nearest the camera), place 3 its goal (#103). **A person's spot is
their place in the line-up** (skater t * 3 + place, or 6 + t in goal; `Game.lineups`, no sorting by class any more), bots on
every spot nobody holds, on the class picked for it or the usual line-up's for that place (`Match.USUAL`). Each person
walks their own steps on their own pad (`Game.joined`'s `step`, `spot`, `picked`): A / Space joins (the side with fewer
people, its first free spot, as the bot there); `side`, left / right (or Q E / LB RB), A on; `spot`, left / right along the
side's spots nobody else has, A on; `class`, left / right through `UiText.classes()` (a new class in `Skater.ROLES` shows
up by itself; the hidden ones, #242, don't; the goal has none to pick), A confirms; `ready`, down (or A) to START / BACK
(#14). B goes back a step (from `side` it leaves). A class picked goes with its person to another spot; the bot they
displaced is back when they go. Up from a skater is its side's faction ("<  REALM  >", the owner: "Realm and Greenskins
should be changeable, but for now just leave those two as the only options. later we'll want to add more factions";
`Game.step_faction`: never the same on both sides, so with two a step swaps them; a new faction is a new `UiText.FACTIONS`
entry plus its looks), up again the Bot difficulty row (#271: Expert, Hard, Normal, Easy; `Game.step_difficulty`, cursor -4) and up once more
the Arena row over it (`Game.step_arena`, cursor -3; #568: two rows of one stack, a line under them saying what the one somebody is on does; left / right, A; the
host's only; picture `docs/ui/lobby_difficulty_1280x720.png`, ui_shot's
`lobby_difficulty`). Start / Enter starts at once from any
step. The mouse plays the keyboard's person: a click on a skater or its plank takes that spot (joining too), < > on a
plank step the class. On the screen: the devices and who has each (top plank), a tag with the step over each person's
head, a plank at every skater's feet, and a panel for each person here with their class's SPD / SHOT / HIT bars
(`UiText.bars`: `Skater.ROLES`' sprint, shot and weight between the lowest and the highest of the classes shown) and the
buttons for what they're choosing. Beginner-friendly classes (#392, the owner: "don't limit to 2 classes. Have two
classes that are beginner friendly."): `UiText.BEGINNER`, the Paladin and the Cleric (Claude's picks: no aim or timing;
the smite hits all round him and his holy light shrugs off every hit, her shield finds a teammate by itself and her
armed shot curves into the corner), carry a gold "BEGINNER FRIENDLY" tag (`UiTheme.tag`) after the class name on their
panel ("BEGINNER" past two people), on practice's class cards and under the name on their compendium page; every class
stays open. Pictures `docs/ui/lobby_beginner_1280x720.jpg`, `docs/ui/compendium_paladin_beginner_1280x720.jpg`;
`docs/DESIGN.md`, "Onboarding defaults". The models are read on `ResourceLoader`'s threads and the uniforms' mipmaps made
by a worker task (never load or touch a texture in one: leaving the screen would hang), at most one is put together a
frame, and they are kept while the screen is up (`JoinStage.now` loads at once, for tools). Online version 41:
LOBBY's people carry `spot`, PRESS takes `spot<team><place>`, `class_prev` / `class_next`.
Bots' classes (#200, the owner: "I want to be able to change the classes of bots on each team in addition to my
own."): every bot's plank has small < > arrows (the mouse), and a person's cursor goes up from the button row onto the
bots (their side's nearest the camera, else the other side's): left / right step its class through `UiText.classes()` (no
goalie), up / down walk the side's bots (up past the last: their own skater; down past the first: START), LB / RB (Q / E)
go on to the next bot (#539), A back to START, B to their skater; a lit plank and "<  P2: BOT  >" over its head say whose
cursor it is. The picks are `Game.bot_picks` by place, and each is its own (#251: no other bot changes with it, or with
who joins). Shorter (#539, Sean: "I can't change which players
I'm against in a bot match"): LB / RB (Q / E) from a person's own skater at the class step or ready, or from the button
row, step through every bot of both sides, left to right as they stand and round again (`Game._bot_along`: "It should cycle
through all of them from left to right using the buttons"), B back; their panel and the strip along the
bottom say "Change bots". Practice ignores the picks; they last the session, never saved. Online version 28: LOBBY and START carry
`bots`, PRESS `bot00_prev` ... `bot12_next` (team, place); `--bot-classes=A,B,C/D,E,F` sets them (net_check's host).
Pictures: `docs/ui/lobby_*.jpg` (ui_shot's `lobby`, `lobby_one`, `lobby_empty`, `lobby_bots` with `--stage`, rendered by
`tools/rink/render_shot.py`). See "The join screen at centre ice" in `docs/DESIGN.md`.
X / H switches the side you shoot from, at any step (#44, the owner: "Let players choose if they want to be left or right handed in
the pregame screen. And make the in game handedness reflect that."): each person's panel says "Shoots: RIGHT" or
"Shoots: LEFT" beside that button, and the match gives their skater that `stick_side` (`Match.new`'s last argument,
`hands`), and their camera goes over that shoulder (#88, the owner: "if the skater is left handed, the camera should
be over the left should instead": `PlayerCam.side`, mirrored with its quick turn; the crosshair stays the middle of the
picture and the aim ray, so the puck still goes exactly there; flow_check checks both hands). Until a person picks, they shoot their class's usual side (#114: `Match.class_hand`,
right for every class shown; bots keep `Match.usual_hand` by place, the middle one left), so nothing changes for anyone who ignores it. The pick is kept per device in the settings file's
`[hands]` section (`Settings.hand` / `set_hand`; runs with user args never write it); online, a client's pick goes to
the host with its join and START carries everyone's (`scripts/net/net.gd`, online version 2).
Skins (#361, the owner: "here's the new skin for goblin rogue. Make it so the player can select other skins, and make
hers the default for now"): another model for a class in a faction, drawn only (`Skater.skin`; `look`, abilities and
voice stay the class's). `scripts/sim/skins.gd` (`Skins.TABLE`: a look's skins, the first the default; today the
Greenskins' Rogue: the goblin tavern lass, `greenskins_rogue_lass`, then the cutpurse; every other look one, itself). L /
Y on the join screen (any step) or practice's Look row step the person's; kept per device and look in the settings
file's `[skins]` (`Settings.set_skin`); bots and the compendium wear the default; a skin whose model the build hasn't got
is skipped. Online version 56: PRESS "skins", LOBBY's people's picks, START's people's "skin", the snapshots' `skin`;
`--net-skin=<look>:<skin>`, and `--factions=A,B` for a run's sides (net_check's B). A new skin: a `LOOKS` entry, then
a row in `Skins.TABLE`. Picture: ui_shot's `lobby_skin`. `docs/DESIGN.md`, "Skins".
Start / Enter starts. Front menu: UPDATE (on a board at the right, only when a newer release exists), PLAY, PRACTICE, JOIN A FRIEND, LEARN, SETTINGS / QUIT
(#562, #565, Sean, of three mock-ups: "I want to go with option 3 for the main menu, but I also want to add a "Practice" button to the main
menu right under "Play""). Every screen's title is on a wood plank (#567, Sean: "All screen headers should have this"):
`Menus._header(text)`, or `Menus.on_plank(label)` for one whose words change; not the compendium, which is a book. PLAY opens a screen of picture cards, one for every way to play (Menus screen "play", `Menus.PLAY_CARDS`, words
`UiText.PLAY_TEXT`, pictures `assets/ui/modes/`, 892 x 422, cut from the game's own screenshots): MATCH WITH BOTS (in focus as it opens, so A
twice is still the way into a match), HOST FOR FRIENDS, RANKED; LORDS' TOURNAMENT, PLAYER TOURNAMENT, UNRANKED. RANKED and UNRANKED are
coming soon (`UiText.TO_COME`: dim, a SOON tag, they open nothing; #564, Sean: "Set the "unranked" and "ranked" options back to "coming soon"
as they were before"; the party below is opened by the checks, `Game.open_party`, and by `--party=`, till one is taken out of that list).
BACK on any comes back to its card (`Game.leave_lobby`). LEARN opens TUTORIAL, COMPENDIUM and WATCH A MATCH in a window to its right (Menus
screen "learn", `Menus._lay_learn`; #543, Sean: "a window should pop out to the right of the play button"): the front menu stays up behind
it with LEARN lit; B, left or a click beside the window closes it. A new way to play: a row in `PLAY_CARDS`, its line and its picture.
The front menu has the windows' wooden frame round it too (Sean: "Add the wooden boarder to the full main menu screen
also"; `Menus._oak_column`), the logo hung over its top edge.
The party (#542, Sean: "add a "lobby" screen with your character and two empty slots and an invite button. When people
join they should show up in the lobby and be able to change their character. When everyone ready up the start button will
put your party into a queue where they find a match. Don't worry about making the actual find match logic yet"):
`scripts/net/party.gd` (`Party`, the rules), `scripts/view/party_view.gd` (Menus screen "party"), `party_stage.gd` (three
slots at centre ice; this PC's person in the middle). It is the join screen's other kind (`Mode.LOBBY` with `Party.kind`
set), so names, drops and other PCs' presses work as there. Left / right the class, X / H the hand, Y / L the look, A ready
(locked till B), down to READY / START / INVITE / LEAVE (/ PLAYERS, #551; left and right go round). The first person on the PC that opened it leads: START, INVITE and
the faction (LB / RB) are theirs. A second gamepad on one PC may take a slot (A). INVITE starts hosting (`Net.host`), then
shows the Steam friends, or without Steam the address to type on JOIN. A PC that comes in joins by itself; a fourth is told
"That party is full." Online version 73 (LOBBY "party" and "queued").
What START does (#553; the rules in `docs/DESIGN.md`, "Finding a match"): RANKED says it isn't open and doesn't start. UNRANKED, while other
players can't be looked for (`MatchSearch.why`: no Steam number of our own yet, Steam not running, or somebody who came by address),
says so on the screen before START and plays at once: the party on one side, bots everywhere else (`Party.play`). When it can look, START queues
the party; anybody's B (or CANCEL) ends that, and so does somebody coming, leaving or dropping. `scripts/net/match_maker.gd`
(`MatchMaker`) decides who plays whom, pure; `scripts/net/match_search.gd` (`MatchSearch`, `Party.seek`) finds the others through Steam
lobbies, gathers them, and brings every party home after the match or when it fails. Blocked and removed people
(#551) are never matched with the party (`MatchSearch.blocked`). Online version 75: MOVE, HELLO "match", "of", "people", "quit", BYE "again", LOBBY "search". In a match with other
parties the host's pause menu doesn't stop play: a bot plays for them, as for a client. Test flags: `--party-size=N`, `--party-fill=S`,
`--party-cancel=looking,gather,going`, `--party-vanish=<one>` with `--net-test`; `--join=steam:<id>` with `--steam-fake`. Flags:
`--party=ranked` or `unranked`, with `--host` open to friends at once. Checks: the sim tests, flow_check, pad_check, steam_check, net_check `--party` and `--match`.
Pictures: ui_shot's `party`, `party3`, `party_queue`, `party_client`, `party_invite` (these show this PC's addresses: only
`party` goes in the repo, `docs/ui/party_1600x900.jpg`).
Every menu works with a gamepad alone (#539): `tools/pad_check.gd` walks each with the D-pad. Buttons side by side get
their left and right from `Menus.side_by_side` (left to itself, right from PLAY on the bracket passed BACK by).
Settings (#465) are short pages, GAME / CONTROLS / VIDEO / SOUND / ONLINE (`Settings.PAGES`), turned with LB / RB, Q / E or a click on a
name (`Menus._show_page`); DEVELOPER is still its own screen. A new row: `SPEC`, `ORDER` and one of `PAGES` (at most
`PAGE_ROWS` a page). "Practice controls" (`practice_keys`: fade, stay, off) is for practice's columns on the HUD.
Words that name a button are written for both devices and filled in where shown (`UiText.by_device`): `{ability}`, `{shoot}`,
`{skate}`, `{back}`, `{saves}`, `{puck_cam}`, or `{gamepad words|keyboard words}`, by the person's own device where the words are theirs, else the first person's. Never
write a bare "Y" or "left stick" in a player's text. flow_check walks every page with a gamepad and with the keyboard
(front menu and pause) and reads all these texts for both; ui_shot's `settings`, `settings_controls`, `settings_controls_pad`,
`settings_sound`, `settings_online`.
BUTTONS (#550; on Settings): `scripts/binds.gd` (`Binds`) has every action of a match with its usual buttons and what each device's
person changed; `scripts/view/buttons_view.gd` is the screen. A pick swaps the two buttons, so no two actions that can meet share
one; RESET is for the device showing; kept in the settings file's `[buttons]`, only what differs. The menus' own buttons, pause,
the sticks and the mouse's aim are fixed. **Never write a match's button into code or a text**: read it with `Controls`,
name it with `UiText.keys(row, device)` (caps), `short_button` or `by_device` (sentences). A new action: a line in `Binds.ACTIONS`, a
row on the screen, its row in `UiText` and `UiText.ROW_ACTIONS`. Check: `tools/options_check.gd`; pictures ui_shot's `buttons`,
`buttons_pad`, `buttons_ask`, `buttons_swap`, `pause_moved`, `practice_moved`.
The VIDEO page (#549): Display, Window size, Quality (Low, Medium, High: `Graphics.LEVELS` in `scripts/graphics.gd` says what
each draws), 3D resolution (50 to 100%), Frame limit, V-sync. A change is there at once, mid-match and in every split-screen
view; the match keeps its 60 steps a second. High without a limit is the game as it was, and a PC's default; a Steam Deck
(`Settings.on_deck`) starts on Medium and 60. A new effect that costs something asks `Graphics.level()`; a new view in the
game is fitted with `Graphics.fit`. Check: `tools/options_check.gd`; pictures ui_shot's `settings_video`, `settings_video_low`.
Credits (#554): CREDITS under Settings' buttons, `scripts/view/credits.gd` (`Credits`, Menus screen "credits"): who made it and with
what, and the notices the fonts, GodotSteam and Godot with its parts ask every copy to carry (a build leaves out the repo's .md
and .txt license files). Something new from somebody else goes in there and in `docs/launch/assets.md`. Pictures: ui_shot's
`credits`, `credits_fonts` ...

The compendium (#284, the owner: "let's also make a compendium on the main menu ... give me 3d models, a spider chart of
strengths and weaknesses, ability names and descriptions, etc."): `scripts/view/compendium.gd` (`Compendium`, Menus screen
"compendium"), two sections: Classes (`UiText.classes()`: the model in both factions' bodies, chart, abilities, good against /
watch out for) and How to play (13 topics). **All its words are in `scripts/view/compendium_text.gd` (`CompendiumText`),
every number read from `Match` / `Skater` as the page is built: when you change how a class or a rule works, check its
sentence there; a new class needs an entry in `page()`, a new with-the-puck ability or a cooldown of its own a line in
`PUCK_COOLDOWNS`** (flow_check compares that with a match). It looks like an ancient tome (#286),
the only menu that isn't oak and ice: ink colours, drawings and the two fonts (`HEAD_FONT`, `BODY_FONT`) are in
`compendium_art.gd`, the art in `assets/ui/tome/` comes from `python tools/make_tome.py` (numpy, Pillow), then `--import`;
flow_check wants every word at 4.5 : 1 on the parchment.
Units on screen (#382, the owner: "i want shots in MPH since i'm american as fuck"): everything a player reads shows
speeds in mph and distances in feet (the compendium, the skill drills' lines, the dev console, the camp's cards), through
`scripts/view/units.gd` (`Units.mph`, `Units.feet`: whole mph; feet whole from 10 ft, one place under). The game itself,
its constants, logs, tools and these docs stay in metres and m/s. The model stands on `ClassStage` (`class_stage.gd`, a `JoinStage`
with one place and a world of its own), which Game owns only while the screen is up (`show_class_stage`; the arena isn't
drawn then). See "The compendium" in `docs/DESIGN.md`; pictures `docs/ui/compendium_*.jpg`.
The tutorial (#398, the owner: "can you set up a quick tutorial then? Just the basics for now. Skating, shooting,
passing, checking, defense, faceoffs. should only be like 1 minute tops for each of them."; after a friend's log showed
a new keyboard player who never passed, deked, sprinted or stopped and shot from 35 m): TUTORIAL beside PRACTICE on the
front menu opens six lessons (Menus screen "tutorial"): ALL IN ORDER, or one alone. Each is a practice match on the
Ranger (Claude's pick: the medium, the usual centre) run by `scripts/sim/tutorial.gd` (`Tutorial`, round `Match.step`
like the drills: it only places skaters and the puck, plays the dummies and reads the events; the sim's rules are
untouched). A card top left (`Hud.tutorial_card`, instead of practice's columns) says the lesson in two lines and lists
its goals, each with the person's own buttons (keyboard or pad, `UiText.CONTROLS`), its count and DONE in gold; a toast
as each ticks, a hint toast when a try goes wrong. Skating: sprint 2 s, two hockey stops from 5.5 m/s, 2 s backwards (no
puck). Shooting: from just inside the blue line, two on net, a wrist shot, a slap, one on net from within 8 m (the puck
back on the stick after each). Passing: three passes two standing teammates take, two passed back taken. Checking, in
turn: two body checks on a dummy gliding across, the puck knocked off it with a stick check, a deke that beats a
defender (the sim's `deke_beat`). Defense, in turn: 2 s skating backwards 1.2-7.5 m in front of a carrier coming at the
net (the gap), a point shot blocked on one knee (A held; standing, a hint), the puck taken off a carrier. Faceoffs: two
draws won at centre ice (the other centre taps 0.6 s after the landing; `Match.practice` is off for the faceoff's ticks
only, or the puck would be open at once), one of them back to the defender (left stick back). Done: a banner, then the
next lesson (All in order) or the lessons screen with the next in focus. SKIP LESSON on the pause menu; QUIT TO MENU
goes back to the lessons. The goals, spots, timings and words are Claude's (constants at the top of `tutorial.gd`).
Until the tutorial is first opened PLAY's line on the front menu says "New here? Try the TUTORIAL first, under LEARN" (Settings
`tut_hint`). Checks: sim_tests `_tutorial_398` plays every lesson in the pure sim; flow_check plays Skating on the
keyboard and the rest on a gamepad with real input; ui_shot's `front_new`, `tutorial`, `tut_*`, `pause_tut`.
Practice (#35): a Drill row above the class cards: Free skate (the whole rink), Shooting (from between the faceoff
dots in front of the net, put back there with the puck after every shot; the HUD counts the shots; #378: a Spot row
under Drill, on Shooting only, picks the spot: between the dots, the goal-line corners, the dots, the slot, the points
or Cycle, `ShotDrill.SPOTS` / `pick`, this run only; `--shooting --spot=left-dot`; dev note 12-18: the pause menu has the
Spot row too, `ShotDrill.repick` on resuming, and Y with the puck arms the shot there, `ShotDrill.ARMS`: the Ranger's bow
shot, the Cleric's guided shot, the Barbarian's blast, ready again after each reset) or Checking (#87,
the owner: "Put one enemy dummy against the boards so I can practice checking against the boards. have one skating top
speed back and forth, up and down the rink in a line. have one dummy stationary near center ice."): the other team's
three skaters stay on as dummies (`scripts/sim/dummy_drill.gd`, `DummyDrill`; Game runs it round `Match.step` like the
ShotDrill; by weight): the Ranger with its back to the right-hand side boards in the zone the person attacks, the Rogue
sprinting flat out (stamina kept full) down a line on the left half, end zone to end zone, turning toward the middle
at each end, and the Barbarian just past centre ice facing the person. No AI: they only skate, never check or poke, and
never take the puck (`no_pick`); the sim hits them like anyone (the body check on LB / E, the stick check on X /
right mouse; a body check into the boards pins the boards dummy there, #76), and once free they skate back to their
place. The person starts behind centre ice with the puck; the HUD says CHECKING; the
places are Claude's pick (constants at the top of `dummy_drill.gd`). Under it a Shoots
row (#44; the options are one stack down the left since #565, what the one in focus does beside them on the right, the class cards under both): Right or Left for whoever plays practice, the same pick as on the join screen (X / H switch it too); until
they pick it shows the usual side of the class card in focus. The skaters a drill doesn't use wait on the bench, off the ice behind an end (#268: hidden in the corners they had been an invisible wall; `Match.benched`, `bench_spot`). Back / G brings the puck back in every drill
(#85; the practice columns list it). Both drills draw each
shot's arc, the last three, after the puck has flown (`scripts/sim/shot_drill.gd`, `scripts/view/shot_arc.gd`).
Pictures of the arcs: `tools/match_shot.gd -- <out> --moment=drill`, then render `player.json` and `side.json`.
Goalie drill (#103): the person in goal; the other team's Ranger carries the puck to one of ten spots (shuffled) and
shoots at a random place in the net at a random power, then the next (`scripts/sim/goalie_drill.gd`, `GoalieDrill`); the
HUD counts saves and goals, a toast says SAVE / GOAL / WIDE. Not done: a shooting drill against a person in the other
net. Tip-ins, Passing and One-timers (#199, the owner: "make some quick practice modes for tip ins, passing, and
one-timers. that will help me fine tune those parts of the game."): the person's own teammates are dummies on spots
(`scripts/sim/skill_drill.gd`, `SkillDrill`, one class with three modes; Game runs it round `Match.step`), the other
team's AI goalie plays, each loops by itself with its count where the clock is and a toast per rep. Tip-ins: the person
in the slot, a teammate on the blue line (one of four spots) winds up 0.8 s (SHOT COMING) and shoots low at their blade;
the Monk's tips and anyone's held-LT one-timer (#375) are the sim's own rules; IN / SAVED / MISSED. Passing: two teammates on two
of nine spots, new each rep, one name-tagged TARGET in gold (`SplitScreen.set_tag`); A at it is CAUGHT (else MISSED),
the pass's speed shown, the target passes it back. One-timers: a teammate on one of eight spots feeds across to the
person on the Shooting drill's spot (PASS COMING); LT held as it comes one-times it (#375): GOALS / SAVES / WIDE / FUMBLES. Those two add a
"One-timer (hold)" row to the practice columns. Spots and timings are Claude's (constants at the top of the
file); `docs/DESIGN.md`, "Practice drills". Pictures: `match_shot.gd -- <out> --moment=tips|passing|onetimers` (render
`player.json` and `<moment>_top.json`), `ui_shot.gd --only=practice_tips,practice_passing,practice_onetimers`.

## Where things are, the long notes

- `scripts/sim/`: the game itself, pure GDScript, no physics engine, fixed 60 Hz steps, deterministic for a seed:
  `rink.gd` (geometry), `skater.gd` (skating, classes, states), `puck.gd`, `goalie.gd`, `aim.gd` (what the crosshair
  is on), `match.gd` (rules, contacts, events), `bot.gd` and `bot_mind.gd` (#333), practice's drills `shot_drill.gd`, `dummy_drill.gd` (#87),
  `goalie_drill.gd` (#103) and `skill_drill.gd` (#199).
  Views never change the sim; they read it.
- `scripts/view/`: rink, skaters, puck, cameras, crosshair, HUD, menus, split screen. The menus' look (#219, oak and ice: the owner's
  "go with 1, it looks slick af") is `scripts/view/ui_theme.gd` on the painted pieces in `assets/ui/` (9-slice) and the
  bundled Fira Sans Bold (`assets/fonts/`); `docs/DESIGN.md`, "The menus' look". `scripts/game.gd` runs a match
  and feeds the views; `scripts/boot.gd` is the main scene; `settings.gd`, `controls.gd`.
- A recorded match (#349, the owner: "Give me a way to view a bot match between two perfect teams"): WATCH A MATCH on the front
  menu. `scripts/net/match_file.gd` (`MatchFile`: the file, every tick as an online guest gets it, read as data only),
  `scripts/watch_match.gd` (`WatchMatch`: where, how fast), `scripts/view/watch_bar.gd` (`WatchBar`: the buttons), `Game.start_watch`.
  The match is `assets/matches/perfect_v_perfect.fbmatch`, made by `tools/perfect_match.gd`; it needs no new recording when the rules change
  (the file names its own fields). `docs/DESIGN.md`, "Watching a match".
- Goal replays (#89, the owner: "for goals, add a brief replay with slow mo near the end"): `scripts/view/replay.gd`
  (`Replay`). Game records every skater's plain fields and the puck's view fields each tick into a ring (6 s; no meshes,
  just values written in place), and once the scorer has celebrated plays back 2.8 s before the goal to the end of the celebration through
  the same views (clips stepped at the replay's speed), easing to 0.3 speed from 0.5 s before the goal to 0.3 s after,
  then back to full speed for the scorer's celebration, from a camera of its own low on the side of the ice that pans
  from the puck to the scorer once it is in (#434, the owner: "the replay goes on a little longer, panning to the
  shooters celebration as well"; #436: "hold the replay until we see the player finish celebrating, and extend the
  replay for the same": `Replay.CHEER_TIME`, both 4.8 s for the belly slide, 3.2 s for the knee; after an own goal 1.2 s
  live and 2.2 s in the replay); the ring records on after the goal, also while the replay plays, until it has
  all of it; HUD "REPLAY", "Any button skips" (any press but pause and stick nudges). A new Skater field
  or state (the explode, the pin...) is replayed by itself, as long as the view draws it from the skater's fields. The
  sim waits in its GOAL phase for `Match.goal_hold` (`Replay.hold()`, a pause of about 15 s
  for the slide, 12 s for the knee, 9 s for an own goal; 0 in tools and selfplay), set by the PC that steps the match; offline a skip sets it so the faceoff comes 0.3 s later. Online each PC
  replays its own recording during the host's pause (a client's skip ends only its own replay; the host never stops
  stepping). Split screen: the replay camera full screen, the cells paused. The ice's sounds are hushed meanwhile
  (`Audio.replay_quiet`); the crowd and music go on. Never in practice (a practice goal, or G / Back putting the puck back, #85, starts none). Checks: flow_check's
  `replay:` steps,
  net_check's `replay`; pictures with `match_shot.gd --moment=replay --at=-0.15` and its `replay.json` (`--at=2.15`: the
  scorer at the end).
- The goal camera (#434, the owner: "after scoring a goal, the camera zooms in on the shooter so we can see the
  celebration"): `scripts/view/goal_cam.gd` (`GoalCam`). From the goal until its replay starts (the whole celebration,
  #436) one camera full screen (as the replay's, `SplitScreen.show_replay`) eases in over 0.9 s from the camera this PC
  was looking through to 4 m from the scorer, a little from their front and side (37 degrees round, to the side with
  more room before the boards), at 1.5 m, looking at the middle of the body, and follows their drawn copy (so a client
  sees the same). Not for an own goal (the views stay as they were) nor in practice. The replay's pan uses
  `GoalCam.frame` too. Checks: flow_check's `goal camera:` step; pictures with `match_shot.gd --moment=goalcam
  --after=1.0` and its `goalcam.json`. A button from 1.2 s after the goal cuts the celebration short and starts the replay
  (#485: `Game._cut_cheer`; offline the pause is that much shorter, online the match keeps the host's time).
- The arena answers a goal (#485): `scripts/view/arena_moments.gd` (`ArenaMoments`), fed the goal event and the clock (the
  replay's in a replay): the netting bulges where the puck hit it, and `RinkView.moment(team, level, t)`, each arena its
  own, does one clear thing. Level 1 for a goal, 1.5 and longer for an overtime winner, 0.8 at the end of a match; 0 before
  the faceoff. Practice: the net only. `docs/rink/README.md`, "A goal's moment". An overtime goal's banner is OVERTIME
  WINNER. Checks: flow_check's `moments:`, `celebration:` and `overtime:` steps; pictures `match_shot.gd --moment=goalcam
  --big=goal|winner --after=0.6` and `big.json`, `big_net.json` (the net itself: `--after=0.08`), `big_wall.json`.
- The goalies' waterskins (#533, the owner: "whenever someone scores a goal by shooting the puck high, the water skin goes flying
  into the air"): `scripts/view/water_skin.gd` (`WaterSkin`), one on each net, `ArenaMoments.skins`. A goal whose puck meets the
  netting in the upper half of the cage (`HIGH`; about one bot goal in eight) knocks it up 2.8 to 4.6 m by the puck's speed, tumbling,
  stopper out, water flying; it lands behind the net and lies there until the faceoff. A function of the seconds since the goal, as
  the rest: the same in the replay, online and in practice. A view only: the puck never touches it. flow_check: "waterskin".
- The last look on the ice (#485): `scripts/view/ending.gd` (`Ending`). A match that ends on the clock gets 3.2 s before the
  score: the winners cheer, their MVP on one knee, the losers glide with their heads down, each person's own camera on
  their own skater (bots only: one camera on the MVP). It skates a copy of the match, so the real one, its log and its box
  score stand still. Any button (pause too) from 0.7 s goes on to the score. A match won by a goal (overtime, or as time
  ran out) has had its celebration and replay, and goes straight to the score. A tournament round is settled at the horn
  (`Game._tour_settle`). Online the host ends it for everyone (STATUS `done`); a client that hears nothing goes on 1.5 s
  late. Checks: flow_check's `ending:` steps; pictures `match_shot.gd --moment=ending`.
- Hit-stop (#485): `scripts/view/hit_stop.gd` (`HitStop`). A hit that bursts someone or sends them flying (`throw` from 0.6),
  within 10 m of a person on this PC, hangs its two bodies for 65 ms, then they catch up in 110 ms; an ordinary BIG HIT!
  35 ms and 59 ms (#572). Only what those two
  views are given lags: the match, the puck, the cameras and the aim never do. Settings, Controls, Freeze on big hits
  (on by default). Checks: flow_check's `hit-stop:` steps.
- Early presses (#572, `Match.EARLY`, 0.1 s; people only): a body check, stick check or deke pressed just before he can do it
  happens when he can (`_early_press`); A pressed as the puck is about to reach him, or just before he is free with it, is the pass
  (`_early_pass`), except for an opponent's shot: there he kneels at once. Tests: `_early_presses`.
- Settings, Controls, Camera moves on hits (#572): Off, Light (half) or Full for every kick and punch of a person's camera.
- Game feel, the view's answers (#570), all drawn only. The kick (`PlayerCam.kick`, `punch`, `answer`): a hit tips the picture
  about its own middle (2 degrees at most, the way it drives him) and pushes the camera back along the way it looks, a person's
  own shot pushes it in a little; an exact spring, still in a quarter of a second. The crosshair stays on what it was on
  and `aim_from()` leaves the push out: never move this camera any other way. A puck taken comes onto the blade over 0.1 s (`PuckView.GATHER`;
  the sim has it there at once, from up to a metre off). In `SkaterView`: an action
  started again while it still fades out fades over to itself (`AGAIN`), and he leaves standing for skating in 0.14 s
  (`MOVE_IN`; the Monk's own 0.33). Checks: flow_check's `feel:` steps. Tried and dropped: snow where a check, a post or a
  save lands (white on white: nobody would see it), the lean on a spring (it answered 50 ms later, and elbows jumped).
- The arenas' lighting (#472): the ice is the brightest thing, in a pool that falls off to the boards; stands, walls and
  sky lie in shade with the fires' glow baked in; a thin edge light and a soft foot shadow on every skater.
  `docs/rink/README.md`, "Lighting": every knob, what it costs, and how to try a change without opening the game.
- The skater fill (#327, Sean: "The lighting on all the characters is very desaturated"): two directional lights, a warm
  and a cool side (#472), light only render layer 20 (`SkaterView.LIGHT_LAYER`, every skater mesh is on it), so the high key
  light and the coloured ambient no longer grey the characters out. `RinkView.skater_fill`, `FILL_*`; every arena calls
  it in its own colours. `docs/DESIGN.md`, "The skater fill".
- Hats for a hat trick (#300): `scripts/view/hat_shower.gd` (`HatShower`), a view only: a skater's third goal (and every
  third after; the sim counts in `Match.goals_by`, the goal event's `n`) and the crowd throws 120 hats on the ice, HAT
  TRICK! on the HUD (`Hud.hat_trick`); that goal's replay starts at `HatShower.LEAD` (3 s) or when the celebration is over, if later, and its pause is 0.7 s longer
  (`HatShower.hold`, which Game puts in `goal_hold` for every goal). Their paint is `python tools/make_hats.py`, then
  `--import`; pictures `match_shot.gd --moment=hattrick [--after=1.9|3.0] [--kinds]`; `docs/DESIGN.md`, "Hats for a hat
  trick".
- Skate tracks (#184): `scripts/view/skate_tracks.gd` (`SkateTracks`), thin marks the skates leave on the ice, wider
  in hard turns and hockey stops, fading over 25 s, at most 4096 (one MultiMesh ring); a view only, made by Game per
  match and fed the drawn skaters each frame (a replay lays none). `docs/DESIGN.md`, "Skate tracks".
- Snow off the skates (#466, "soft snow instead of white squares"): `scripts/view/snow_spray.gd` (`SnowSpray`), a low cloud
  of soft mist with small flakes in it, thrown the way he slides by a hockey stop (more the faster and the heavier he is), all
  round by a landing, a burst and a respawn, a wisp by a hard turn; gone within about a second. At most 36 pieces and one
  draw call a skater, stepped by the views' own time, so a replay shows it at its speed. Its texture is
  `python tools/make_snow_puff.py` (free), then `--import`.
- `scripts/play_log.gd` (#68, as complete as Slampipe's): while a person plays, each launch of the game is logged to
  `%APPDATA%/Godot/app_userdata/Frostbreak/sessions/<time>/log.jsonl`, every match in it: the settings at the start
  and every change, each person's input edges (presses and let-gos with the meter, the left stick as it moves),
  every release by a person at its tick (what the crosshair was on, the stick, the meter, which way the puck went
  and why: A's pass the left stick's way or straight ahead, LT's shot at the crosshair; version 3 since #86), fakes, checks, dekes, every skater's state changes, everyone
  every 0.25 s, practice's drill, screens, pauses and focus (A pressed without the puck: did "block", #154; "call"
  before it). About 3 KB a second. Tool runs log only with `--log`
  or `--log-dir=PATH`. `python tools/session_report.py` summarises the newest session (`--list`, `--all`, a name or
  folder, `--releases` for every release): per person and per class, the releases (stick, ahead or crosshair; in
  older logs each directional pass that went the crosshair's way with the stick pushed, and why), inputs (A's passes
  and blocks; calls for a pass in older logs), goals with the possession
  before them, possessions and how the rink was used. Read it after the person plays; it reads the old logs too.
  Friends' logs (#399, the owner: "Collect play logs from every friend who installs (ask first)"): `scripts/log_share.gd`
  (`LogShare`) sends each match's lines, scrubbed of paths, names, emails and IPs and gzipped, to a Discord channel by
  webhook, only after the person said yes (asked once on the first launch of a build that can send; Settings' "Share
  match logs" row, last on the screen, changes it; off until answered; DEFAULTS keeps it). Queued in
  `user://log_outbox/` off the main thread, sent in the background, failures retried next launch, 50 MB at most, a file
  under 8 MB. Never in runs with user args, never bot-only matches. The webhook's URL is the GitHub Actions secret
  `FROSTBREAK_LOG_WEBHOOK`, written by the release workflow into the git-ignored `log_hook.txt` that the export packs:
  never commit, print or log it. Or the secret's text is `collector https://...` (#555): then each file is posted to a small
  service of our own (`docs/launch/log-collection.md`; `python tools/log_collector.py --check` tries the whole way on this
  PC). Another PC's person's controls are never sent (`LogShare.own_line`). `python tools/fetch_logs.py` downloads the channel's attachments with a read-only bot (#425, setup in
  `docs/manual/pipelines.md`) into a folder outside the repo;
  `python tools/session_report.py <folder or files>` reads `.jsonl.gz` files. `docs/DESIGN.md`, "Match logs from
  friends (#399)".
  The loss-of-control budget (#393, `Match.control`): seconds each skater spends headless, exploded, down, getting up,
  pinned, rooted or stunned (silenced apart), on the end line's `control`; session_report prints it per person ("Out of
  control", from the snapshots in older logs), selfplay a `CONTROL` table by class (`--mixed` plays all eight classes in
  turn). `docs/DESIGN.md`, "Loss-of-control budget".
- `scripts/dev/`: development only, left out of the builds (`export_presets.cfg`; `build_win.dev_stop` stops a build that has
  any): the developer chat (#337), F1 in the game. The owner's notes land in `.devnotes/` of the main checkout;
  `/process-notes` (or "process new notes") handles them as `docs/DEVNOTES.md` says: `tools/devnotes.py`, a commit a
  note on one branch, one squashed pull request for the batch (Sean's rule, below), no GitHub ticket. `Controls.muted` is on while its window is open: read a device only through `Controls`.
- `scripts/net/`: online play (#17, ported from Slampipe). `net.gd`: host and join, HELLO with the build and online
  version, intents up, snapshots and events down, the client's mirror match and jitter buffer, bots taking over a
  quiet or departed PC. `snap.gd`: the snapshots (only what changed, with keyframes). `own_skater.gd` (#448): a client's own
  people's skaters drawn where the host will have them, so they answer the stick at once; drawn only, the mirror match is
  never written to; a change to what `Match.step` does for one skater's skating may need the same in its `_tick_one`
  (sim_tests' "#448" and net_check's part E say so). `net_guard.gd` (#547): every message a client sends is checked there;
  a new one needs a row in its tables (its header) or it is thrown away. `fair_watch.gd`, `host_watch.gd` (#548): notes on
  odd play for the play log. `docs/DESIGN.md`, "Fair play online". Checks: net_check `--guard`. A slow line to try things on: `--net-lag=100,10,2` on both ends.
  `docs/DESIGN.md`, "Your own skater, online". README: "Playing online". Two
  games play together when `Net.PROTO` and the rules' fingerprint match (#350: `Net.RULES`, the files both ends must have
  the same; `tools/rules_print.py` writes the word into a build). A new file the two ends must agree on goes into `RULES`;
  what's sent changing still needs a new PROTO, so that older games can be told apart. `docs/DESIGN.md`, "Who can play with whom".
- `scripts/updater.gd`, `update_install.gd`, `view/update_button.gd`: the in-game updater (#9, from Slampipe's): a
  release build asks GitHub for the latest release (at the start, every 20 min on the front menu, and when a join is
  turned away for its version), and UPDATE on the front menu downloads, checks and swaps in the
  new build (Windows' zip, or the Steam Deck's `.tar.gz`, #237). Off in the editor and `play.bat`, and in a build made with
  `--steam`, which Steam updates (#559, `Updater.by_steam`). Design: `docs/DESIGN.md`, "Releases and updates".
- `assets/skaters/`: the built skaters the game uses, all low poly (`<look>_lowpoly`). `assets/skaters_original/`: the original
  models they were made from (#546, "Keep the original models out of releases"), some 190 MB as imported: in the project the
  Developer page's Character models still switches to them; both presets of `export_presets.cfg` leave the folder out, and
  `build_win.dev_stop` stops a build that has it. A release has no such row and draws low poly whatever an old settings file
  says. `Skins.file(model)` is where a model's file is, `Skins.built` whether this build has it, `Skins.exists` whether a skin can
  be drawn at all; `Skins.as_release(true)` makes a check see what a release sees (flow_check's `models:` lines).
  After pulling this change, `git clean -fdX assets/skaters` once clears what Godot had unpacked there for the originals (then
  `--import`), or a build made on that PC packs those pictures. `assets/characters/`: the whole cast of the D&D game (61
  animated characters plus the KayKit rig), kept here for future skaters; Godot ignores that folder. See its README.
- The crowd's moods (#483): `scripts/view/crowd_life.gd` (`CrowdLife`, every arena's `RinkView.life`), a view only. Game
  feeds it the match's events (`event`) and state (`watch`; `replay` in a goal's replay), so online, watched matches and
  split screen all have it. Two sides, each with its mood: jumping at their goal or hands on their heads at the others',
  on their feet as a rush comes in, a groan at a post or a big save, a roar or a wince at a big hit, restless in the
  last minute of a close match, wild for the winners at the end; quiet in practice. `docs/rink/README.md`, "The crowd".
- Characters to spot (#487): `scripts/view/arena_cast.gd` (`ArenaCast`, `RinkView.life.cast`), a view only, told everything
  `CrowdLife` is told: the castle's troll drummers (faster on a rush and in a close last minute, wild at a goal; heard through
  `Audio.drums`) and its dragon, the tavern's barmaids who duck from a puck on the glass near them, the elves' lantern bearers
  on the roof walk. `docs/rink/README.md`, "Characters to spot".
- `scripts/view/rink_view.gd` builds the castle round the rink; `tavern_view.gd` (`TavernView`, a `RinkView`: the same
  ice, boards, glass and nets) builds the tavern; `elven_view.gd` (`ElvenView`, a `RinkView`, #203) the elven
  galleries; `Game.build_arena` puts up the one Settings asks for (online, the host's: LOBBY and START carry it). The
  arena is a view only: the sim never knows which.
- `assets/rink/`: arena textures and props; `assets/rink/fans/`: the castle's crowd sheet and the animated fans in team
  colours (`tools/rink/fan_assets.py`); `assets/rink/tavern/`: the tavern's props, patrons and crowd sheet
  (`tools/rink/tavern_assets.py` makes them); `assets/rink/elven/`: the elven arena's (`tools/rink/elven_assets.py`;
  its sky, stone, grass, water and falls textures are `make_rink_textures.py`'s `elven_*`). `docs/`: design, contracts, reference pictures (`docs/match`,
  `docs/rink`, `docs/skaters`).
