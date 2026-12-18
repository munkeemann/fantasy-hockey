# Frostbreak: how this project is built with Claude

Claude Code loads this file automatically when it works in this repo. It is written for Claude, and for the people
working with it: the owner (GitHub `munkeemann`) and anyone who joins later. It describes the game, the owner's way of
making games with Claude, and how to run, check and extend this one. Keep it current: when a rule or a pipeline
changes, change it here in the same commit.

## The game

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
  selfplay's default, `hrg,hrg`). Online version 39 (40: the orc warlord, #254; 41: the join screen's spots, #251; 42: the Monk's waits and tips, #253; 43: the bots' level, #271; 44: the 16 Dec balance round and the Rogue's wrap-around, #278-#285; 45: the stick check on the left stick, #294; 46: the box score, #295; 47: the round of #298-#303, concentration, aimed draws, hats; 50: backwards skating faces up-ice, #344; 57: the tournament's bots' level and classes, #330). The classes since the first three:
  A fourth class, the Ranger (#115; a medium; the Realm's elf ranger, the Greenskins' orc huntress), is in the class
  data (`Skater.ROLES["ranger"]`): pick it on the join screen or in practice, for a person or a bot, or with a tool's
  line-up (selfplay's `r`, balance_check's R). See "The Ranger" under Pipelines.
  A fifth, the Paladin (#123; a heavy; the Realm's Meshy plate knight, the Greenskins' orc berserker), the same way
  (`Skater.ROLES["paladin"]`, selfplay's `p`: `--lineup=pml,pml`). See "The Paladin" under Pipelines.
  A sixth, the Sorcerer (#126; a light; the Realm's Meshy gnome sorceress, the Greenskins' goblin), the same way
  (`Skater.ROLES["sorcerer"]`, selfplay's `s`: `--lineup=hls,hsl`). See "The Sorcerer" under Pipelines.
  A seventh, the Druid (#141, the owner's "9th class"; a medium; the Realm's elf, the Greenskins' orc), the same way
  (`Skater.ROLES["druid"]`, selfplay's `d`: `--lineup=hdl,mdl`). See "The Druid" under Pipelines.
  Another, the Rogue (#174; a light; the Realm's Meshy halfling, the Greenskins' Meshy goblin cutpurse), the same way
  (`Skater.ROLES["rogue"]`, selfplay's `g`). See "The Rogue" under Pipelines.
  An eighth, the Cleric (#175; a light; the Realm's Meshy halfling cleric, the Greenskins' Meshy goblin temple monk),
  the same way (`Skater.ROLES["cleric"]`, selfplay's `c`: `--lineup=hmc,hml`). See "The Cleric" under Pipelines.
  Another, the Monk (#173; a medium; a Meshy human monk and orc monk), the same way (`Skater.ROLES["monk"]`,
  selfplay's `k`: `--lineup=hkl,hkl`). See "The Monk" under Pipelines.
- Shooting is the owner's rule from Slampipe: the puck goes exactly where the crosshair is (no aim assist, no random
  spread for people). Hold LT to fill the power meter and let go; the meter fills then falls, the bottom is a fake.
  How long it is held picks the shot (#217, the owner: "let's do this from the design doc next"): a tap (under 0.15 s)
  is a snap (the slowest shot, no wind-up for the goalie), part way up a wrist shot (from the snap's speed up the meter),
  the meter's top a slap (a wind-up of at least 0.3 s that slows the skater, 15% over the class's shot speed, the
  fastest; #228, the owner: "snap shots are not fast, but they come out quick ... slap shots are telegraphed but very
  fast": `SNAP_POWER`, `wrist_power`, `SLAP_BOOST`), the goalie reading it
  from the wind-up's start unless a skater screens it). `Match.held_shot`, `_slap_tick`; `docs/DESIGN.md`, "Three shots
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
  the rink, a moonlit sky). Settings' Arena row or the join screen's ARENA plank cycles them; online the host's is
  played (online version 30). `docs/rink/README.md`.
- Four ices (#185, the owner: better looking ice, then "let's add all 3 and have the ice selectable in settings"):
  Settings' Ice row, next to Arena: Classic (the painted ice of before, the default: Claude's pick, nothing changes for
  anyone who ignores it), Polished, Worn, Frozen lake. It applies at once, mid-match too (`Game.apply_ice`, a material
  swap: `RinkView.set_ice`); online the host's (LOBBY and START carry "ice", online version 25); `--ice=classic|polished|
  worn|lake` for a run (not saved). `assets/rink/ice.gdshader` + `RinkView.ICE_LOOKS`; pictures bake the shader through
  `tools/rink/ice_bake.py`; `match_shot.gd --ice=` and ui_shot's `settings_ice` (`docs/ui/settings_ice_1280x800.png`). See "Ice looks" in `docs/rink/README.md`.
- Bot difficulty (#271, Sean: "Add a button to select bot difficulty where the hardest difficulty is their current
  accuracy and lower the accuracy of each difficulty by 5%. Make steps expert (current accuracy), hard, normal, and
  easy."): Settings' Bot difficulty row (after Ice) and the join screen's BOTS plank beside ARENA cycle Expert (the
  bots of before, the default: Claude's pick, nothing changes for anyone who ignores it), Hard, Normal, Easy; saved like
  the arena. Accuracy is the share of the bots' shots on target (the shot event's `on_target`): below Expert every bot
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
- The tournament (#306, the owner: "Go ahead and make a barebones version of the tournament"): TOURNAMENT on the front menu,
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
  lays it out. After changing the documents' headings or tables run its check (below); after a new or rebuilt skater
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
  in every commit. Independent tickets go to parallel helpers.
- Check the tickets before any work (#369, Sean: "add a change to the standing claude rules to check for tickets before
  doing work"): whatever starts it (a request, a developer note through `/process-notes`, a follow-up of your own),
  first search the open tickets for one that covers it (`gh issue list --search "<words>"`) and see who has it checked
  out (`python tools/tickets.py`). Someone else has it: don't work it, not even a fix of your own for the same thing;
  tell the person and ask the one who has it. One exists that nobody has: take that one instead of filing another. Only
  then start. Two people's sessions had built the same two fixes (the goalie stuck by its net and the perfect shot) at
  once, and one side's work was thrown away.
- One pull request per round, not per ticket (#236, Sean: "stop making a PR for each ticket, it is creating wasteful
  work where each pull makes conflicts for the next and they have to be resolved one at a time for changes that I
  already made"): the round's ticket branches are merged together on one branch (the one tested in the playtest
  folder), and that branch goes up as a single pull request whose description closes every ticket in it (`Closes #N`
  per ticket). Five tickets of one round that each touched the test count, the stats list and the online version had
  conflicted one after another as five pull requests.
- Playtest loop: the person plays, says how it felt ("too much X", "the heavy should be slow"), and Claude turns that
  into numbers, using the play log of that session (below) as evidence. Bots then play hundreds of matches to check
  the change didn't break the balance.

**Parallel helpers (subagents)**
- Independent pieces of work (ones that don't depend on each other and don't touch the same files) each go to their
  own subagent, started right away, in parallel, without asking first. Dependent or design-heavy work stays with the
  lead session.
- Every helper gets its own git worktree (by convention `../frostbreak-wt/<name>`, branch `<name>`) and a clear
  brief: the goal in the person's own words, the files it owns (and the ones it must not touch), and what "done"
  means (which checks must pass). Brief from what you already know and start helpers in the first minutes.
- The lead reviews what each helper hands back (reads the diff, reruns the checks, looks at the pictures) before
  telling the person it's done, then merges the branch and reruns everything on master.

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
- Check visuals with pictures rendered to disk and look at them: Godot exports the scene headless as a GLB, Blender
  renders it in the background (see "Pictures" below). Tell the person what still needs their own eyes.
- Every Godot launch passes at least one user argument after `--` (for example `-- --check`): with user args the
  game never writes the player's settings file. Run long jobs at below-normal priority and not too many at once.
- No `git stash` round-trips in the person's checkout (they may be starting the game from it); compare old and new
  in a separate worktree. Changes only reach a running game after a restart; after changing assets run
  `--headless --import` so the restart picks them up.

**Money, keys and privacy**
- Paid services (ElevenLabs for music and sounds, Meshy for 3D models, Gemini for concept art): state the cost and
  get a yes before spending, unless the person's request already asked for it. Print the credit balance before and
  after. Stop if a call is refused; don't retry in a loop.
- API keys come from environment variables (`ELEVENLABS_API_KEY`, `GEMINI_API_KEY`, ...). Never print, log or commit
  them.
- No personal data in tracked files: no Windows user names, no absolute paths like `C:/Users/...`, no emails, no
  keys. Tools find programs through `GODOT` / `BLENDER` environment variables, the PATH, or the home folder. Grep the
  diff before committing.

**Git**
- Commit after each round of work with a message that says what changed and what was checked. End commit messages
  with a `Co-Authored-By:` line for Claude.
- The owner pushes `master` after each round. With more than one person on the repo: pull before starting, work on a
  branch, open a pull request, never force-push `master`.
- How the code, branches and pull requests are handled is Sean's call (the owner, 17 Dec: "i'm deferring all major
  code/branching decisions to him"): ask him before changing any of it, and keep branches on GitHub few.
- Pull requests are squash-merged and their branch on GitHub is deleted with the merge (#132, Sean: "branches are
  squashed and deleted after a merge into master"; the repo's settings: squash merging only, the commit titled with
  the pull request's title, "Automatically delete head branches"). master gets one commit per pull request; the
  branch's own commits stay on the local branch, which `tools/tickets.py used` needs: keep it until the ticket is
  measured, then `git branch -D <name>` (a squashed branch never shows as merged, so `-d` refuses it).
  `git fetch --prune` drops the deleted branches' `origin/` copies.

**Art direction**
- Medieval fantasy only: nothing that reads as modern (no fuel drums, no plastic). Wood, iron, stone, banners, torches.
- One clear idea per object; no random scatter of props. What an action does must be visible: a check visibly lands,
  a shot looks like a shot.
- Characters come from the D&D game (`assets/characters`); keep their soft, hand-painted look. Team colour is shading
  on each skater's own uniform (#50, the owner: "if anything, color should be shading on the uniforms, not blobs"),
  plus the rings on the ice, the stick's tape and the stripes on a goalie's pads (the `fb_team` material); never
  blobs stuck on the body (#49), and green belongs to the Greenskins.
- Concept art (image generation) at the start of a big visual change helps both sides agree on a direction.

## Running it

Windows: double-click `play.bat` (finds `Godot_v4.7.1-stable_win64.exe` in `Documents\Godot`,
`OneDrive\Documents\Godot` or on the PATH; refreshes Godot's class list when scripts changed). Command-line flags after
`--`: `--bots` (watch six bots), `--watch` (the recorded match of two perfect teams, #349; `--watch=FILE` another), `--quick` (straight into a match, keyboard and mouse), `--practice`, `--shooting`
(practice's Shooting drill; `--spot=<name>` with it, #378), `--checking` (practice's Checking drill, #87), `--goalie` (practice's Goalie drill, #103), `--tips`, `--passing`, `--onetimers` (practice's skill drills, #199), `--arena=castle|tavern|elven` (this run's arena, not saved), `--difficulty=expert|hard|normal|easy` (this run's bots' level, #271, not saved), `--host` /
`--join=ADDR` [`--port=N`] (online play; the test flags are listed in `scripts/net/net.gd`'s header) and the updater's
test flags (`--update-check` and others, in `scripts/updater.gd`'s header).

For tools and checks use the console build of Godot 4.7.1. Below, `$GODOT` stands for it (set the `GODOT` environment
variable to its path) and `$BLENDER` for Blender 5.2's `blender.exe`.

Controls (pad / keyboard): left stick or WASD skate (body checks, stick checks and passes go where it points, straight
ahead when it's centred; #12, #86); right stick or mouse aim (shots); LT or left mouse / Q shoot (only: exactly at
the crosshair, the left stick has no say, #86); RT or Shift
sprint; LB or E body check (#75, the owner: "change LB to body check": by size and force it bounces off, stumbles,
knocks back, knocks down or explodes its target, a cartoon burst, and a smaller skater never explodes a bigger one;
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
(`Match.puck_way`, `stick_r`); touching it pops it loose, the checker doesn't win it; see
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
back to normal skating (a dangle needs a new press); a wind-up still turns the body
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
80% of its speed, on its own path (#208: his charged crosshair looks through opponents to the net); his next Y 7 s later, 5.25 s after a swing, which reaches 2.375 m, #282; lost with the puck); Y with the puck is each class's with-the-puck ability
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
facing the net, the left stick picking her spot, a check popping a copy, 4 s, her next Y 10 s later (her passive, magic attraction: a loose puck within 2.75 m of her blade slides to her stick); the Druid's
Entangling Roots, a line of vines bursting through the ice from him the way he aims, 0.13 s after Y, 12 m long (to the
boards at most) and 1.5 m wide, holding every opponent skater on it in place (it stops and can't skate, skate backwards
or sprint for 1.5 s, a heavy 1.1 s, but stays on its feet, turns, keeps the puck, passes, shoots and dangles; never a
goalie, a teammate or one in holy light, #177), #156 (Sean: "Make roots hold nearby characters in place for a short
time", "make it a line ability where he is aiming"; #141's crosshair trip did nothing unless the crosshair was on
someone; online version 38): Y without the puck always casts, 16.5 s apart, #141, #281 (with the puck Y is his penguin, ticket 164, his next Y 11 s later; his passive,
thorns: a stick check on him tangles the checker, a 0.5 s stumble); the Cleric's holy shield, #175: the Paladin's holy light for 2 s on the teammate in the
crosshair (up to 22.5 m), else the nearest within 11.25 m (#280), never herself or a goalie, nobody there nothing and no cooldown;
with the puck Y arms her next shot, #198 (a gold glow on the blade; lost with the puck or a pass): that LT shot, at the
meter's speed, curves to the opponents' net's corner nearest the crosshair, a golden trail behind it, saveable; 10 s
apart (her passive, silence: an opponent within 4 m of her can't use Y); the Rogue's smoke bomb, thrown at the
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
ready, Y / V and LB / E under them; they replaced the gold bar; see `docs/DESIGN.md`, "The cooldown icons"); a skater beheaded or burst comes back three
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
On, Off: on, a person's A pass goes to the teammate (no goalie) whose blade is nearest the left stick's way (straight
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
entry plus its looks), up again the ARENA plank (left / right, A; the host's only), and beside it the BOTS plank (#271:
the bots' level, Expert, Hard, Normal, Easy; LB / RB or Q / E, or up, go across between the two; left / right, A; the
host's only; `Game.step_difficulty`, cursor -4; picture `docs/ui/lobby_difficulty_1280x720.png`, ui_shot's
`lobby_difficulty`). Start / Enter starts at once from any
step. The mouse plays the keyboard's person: a click on a skater or its plank takes that spot (joining too), < > on a
plank step the class. On the screen: the devices and who has each (top plank), a tag with the step over each person's
head, a plank at every skater's feet, and a panel for each person here with their class's SPD / SHOT / HIT bars
(`UiText.bars`: `Skater.ROLES`' sprint, shot and weight between the lowest and the highest of the classes shown) and the
buttons for what they're choosing. The models are read on `ResourceLoader`'s threads and the uniforms' mipmaps made
by a worker task (never load or touch a texture in one: leaving the screen would hang), at most one is put together a
frame, and they are kept while the screen is up (`JoinStage.now` loads at once, for tools). Online version 41:
LOBBY's people carry `spot`, PRESS takes `spot<team><place>`, `class_prev` / `class_next`.
Bots' classes (#200, the owner: "I want to be able to change the classes of bots on each team in addition to my
own."): every bot's plank has small < > arrows (the mouse), and a person's cursor goes up from the button row onto the
bots (their side's nearest the camera, else the other side's): left / right step its class through `UiText.classes()` (no
goalie), up / down walk the side's bots (up past the last: their own skater; down past the first: START), LB / RB (Q / E)
jump to the other side's, A back to START, B to their skater; a lit plank and "<  P2: BOT  >" over its head say whose
cursor it is. The picks are `Game.bot_picks` by place, and each is its own (#251: no other bot changes with it, or with
who joins). Practice ignores the picks; they last the session, never saved. Online version 28: LOBBY and START carry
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
Start / Enter starts. Front menu: UPDATE (on a board at the right, only when a newer release exists), PLAY, TOURNAMENT (#306), PRACTICE, HOST / JOIN, COMPENDIUM, SETTINGS.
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
Practice (#35): a Drill row above the class cards: Free skate (the whole rink), Shooting (from between the faceoff
dots in front of the net, put back there with the puck after every shot; the HUD counts the shots; #378: a Spot row
under Drill, on Shooting only, picks the spot: between the dots, the goal-line corners, the dots, the slot, the points
or Cycle, `ShotDrill.SPOTS` / `pick`, this run only; `--shooting --spot=left-dot`) or Checking (#87,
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
row (#44): Right or Left for whoever plays practice, the same pick as on the join screen (X / H switch it too); until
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

## Checks (run before every commit that touches what they cover)

| check | command | passes when |
|---|---|---|
| sim | `$GODOT --headless --path . --script res://tests/sim_tests.gd -- --check` | `1178 passed, 0 failed` |
| whole shell, as a person | `$GODOT --headless --path . --script res://tools/flow_check.gd -- --check` | `0 failed` |
| skaters | `$GODOT --headless --path . --script res://tools/skaters/skater_check.gd -- --check` | `CHECK ok (0 failures)` |
| rink, and the puck as drawn | `$GODOT --headless --path . --script res://tools/rink/rink_check.gd -- --check` | `CHECKS ALL PASS` |
| sound | `$GODOT --headless --path . --script res://tools/sound_check.gd -- --check` | `ALL PASS` |
| bot matches | `$GODOT --headless --path . --script res://tools/selfplay.gd -- --games=6 --seed=3` | `problems 0` |
| bots' mistakes (#331; after changes to `bot.gd`) | `$GODOT --headless --path . --script res://tools/bot_probe.gd -- --games=6 --seed=40 [--lineup=pks,dcg] [--difficulty=1..4]` (about 2 min); `--versus=1,4` plays one level against another, `--versus=*5,*1` a tournament's stars (24 games, about 9 min) | a report, no pass mark: compare with the table in `docs/BOTS.md` |
| the ceiling, whole matches (#335; after changes to `bot.gd`, if you want to know how far the bots are from perfect play) | `python tools/ceiling_play.py eval --dir=RUN --n=6 --arms=perfect,human,hands` (needs numpy; about 40 min on 4 cores; `--arms=hands` alone 2 min); first `$GODOT --headless --path . --script res://tools/ceiling_play.gd -- --clonecheck` | `CLONE 12 copies, 0 differ`; the rest a report: compare with `docs/ceiling/play.md` |
| a new match of two perfect teams to watch (#349; only when somebody wants one) | `$GODOT --headless --path . --script res://tools/perfect_match.gd -- --out=FILE --minutes=3 --seed=2` (four processes, about 30 min), then `-- --check=FILE` (it reads `FILE.seen.json` beside it; don't commit that one), then FILE over `assets/matches/perfect_v_perfect.fbmatch`; `-- --numbers=12`: Expert bots' numbers beside it (4 min) | `CHECK ... 0 differ` |
| settled play in the offensive zone (#346; after changes to the bots' passing, one-timers or the goalie) | `python tools/zone_play.py --arm=expert,hard --n=400 --dir=RUN`, then `--how RUN/expert.jsonl RUN/hard.jsonl` (with `GODOT` set; about 2 min each; `--arm=perfect,human --n=60` about an hour); first `$GODOT --headless --path . --script res://tools/zone_play.gd -- --selftest` | `SELFTEST all good`; the rest a report, no pass mark: compare with `docs/ceiling/zone.md` |
| class balance (#78; only when the owner asks) | `$GODOT --headless --path . --script res://tools/balance_check.gd -- --quick` (about 20 min; `--long` about 100 min) | it ends with a `VERDICT` line; compare with the baseline under Pipelines, Balance |
| balance suite (#243) | only when the owner asks (16 Dec: "Could we switch to doing balance runs only when requested?"), never a step before shipping. One class or ability: `python tools/balance_suite.py check --ability=burst` (3 min), `check --class=monk` (6 min), with `--matches` for its 3v3s (17 min), `check --part=tips` (5 min), `check --quick` for what everyone feels (13 min); the full suite (7 min on GitHub's machines: push, then `gh workflow run balance.yml --ref <branch> -f size=full`, #290; 50 min here: `run --jobs=10`) | no pass mark: it prints old against new and says CHANGED or inside the noise; `docs/balance/README.md` |
| play log | `$GODOT --headless --path . --script res://tools/log_check.gd -- --check` | `0 failed` |
| shot simulator (#170; after goalie or shot changes) | `$GODOT --headless --path . --script res://tools/shot_sim.gd -- --trials=6 --both --csv=docs/shots/shot_sim.csv` (about 10 min; `--types=`, `--spots=`, `--holes=`, `--set` / `--moving`, `--list`) | a report, no pass mark: compare its weak holes and `Likely exploits` with `docs/shots/shot_sim.md` |
| tip-in simulator (#267; after changes to tips, one-timers or the goalie) | `$GODOT --headless --path . --script res://tools/tip_sim.gd -- --reps=108 --at=blade` (about 12 min; `--at=net`, `--tippers=monk,monk_lt,nobody`, `--reps=18` about 2 min) | a report, no pass mark: compare with `docs/shots/tip_sim.md` |
| the best shots a person could make (#334; after changes to shots, the Cleric's guided shot or the goalie) | `GODOT=... python tools/ceiling_shots.py search --minutes=15`, then `retest`, `final`, `trio`, `hard`, `table` (about 60 min in all; `sky --n=6` alone, the Cleric's shot all the way round, about 4 min) | a report, no pass mark: compare with `docs/ceiling/shots.md` |
| who is best at one-timers, and people's hold / the bots' window (#343, #348, #375; after changes to them, to tips or `BotMind`'s eyes) | `$GODOT --headless --path . --script res://tools/one_timer_sim.gd -- --x` (about 3 min; `--window`, `--bots` half each) | a report: the Monk ahead of the Barbarian on every feed (`docs/DESIGN.md`, "Rebounds and one-timers") |
| goalies in staged situations (#340; after changes to `goalie.gd`, or to the puck off the boards) | `$GODOT --headless --path . --script res://tools/goalie_probe.gd -- --part=all --csv=docs/goalies/data` (about 38 min; one part: `--part=long|speed|net|guided|curve|stuck|dump|post|games|across`, 1-3 min each, `across` about 23, `--noread` the goalie before #356; `--screen=3` long shots through a screen) | a report, no pass mark: compare with the tables in `docs/goalies/README.md` |
| skating feel | `$GODOT --headless --path . --script res://tools/skate_check.gd -- --check` | numbers per class (and each class's deke: angle, metres over, puck across, hand kept) |
| game boots | `$GODOT --headless --path . -- --bots` (stop it after a while) | no script errors |
| online | `python tools/net_check.py` (two headless games over 127.0.0.1, about 4 min; give each helper its own `--port=N`, or two checks at once join each other's games) | `ALL PASS` (33 of 33); on a very busy PC a game can drop out while its arena loads ("The connection to the host dropped."): run it again |
| updater | `$GODOT --headless --path . --script res://tests/update_tests.gd -- --check` (needs `python` on the PATH: the rules' fingerprint) | `64 passed, 0 failed` |
| updater on real builds | `python tools/update_check.py` (exports two builds, about 6 min; `--reuse` keeps them, only for the same rules) | `ALL PASS` |
| design page (after changing the design documents) | `node tools/design_page_check.js` | `ALL PASS` |
| developer chat (#337; after changes to it, `controls.gd` or the pause) | `$GODOT --headless --path . --script res://tests/dev_chat_check.gd -- --check` | `0 failed` |
| privacy (before any release) | `python tools/privacy_check.py` | `clean` |

Bot-match baseline (12 Dec, evening: after #1-#5 and the bigger net, #11; seeds 3 / 4 / 5): about 5 goals a match
(5.5 / 5.3 / 5.0), 20% of shots scored, 85-87% of passes caught. Compare against it after any gameplay change.
After the wider deke (#42) bots get past the defender with the puck more often and score more: seeds 3 / 4 / 5 give
9.0 / 9.2 / 8.7 goals, 28% of shots scored. Those three overlap (each seed starts one game later), so for a balance
question run 20 games on two fresh seeds (`--games=20 --seed=100`, `--seed=200`): 7.2 goals a game before the deke
change, 9.3 after. selfplay also prints what happens in the second after each deke (past the defender with the puck,
passed, shot, lost it, knocked down), and the barbarian's bat swings (#63): swings and heads off a game. With the swing
(13 Dec): seed 3, 6 games, 9.8 goals a game (10.8 before), 2.7 swings and 1.3 heads off; seed 100, 20 games, 9.6
goals (9.1 before), 3.2 swings and 1.7 heads off a game.
After the poke check got its own button (#54; `--games=12`, seeds 3 / 4 / 5, master in brackets): 9.5 / 9.6 / 9.6
goals a game (10.1 / 10.1 / 10.3), steals 176 / 172 / 194 (88 / 90 / 94; of them pokes 103 / 101 / 111), knockdowns
143 / 143 / 140 (96 / 95 / 94): bots poke a carrier in reach and only hit when coming in fast, so hits are harder.
With the poke button, the bigger rink and the swing all on master (13 Dec), seed 3, 6 games: 8.0 goals a game, 28%
scored, 56 steals (38 pokes), 54 hits that jarred the puck loose, save % 69.0 (75.2 before the poke button).
Goalie save % on on-target shots (#55, the owner: "Going forward keep track of the goalie's save percentage vs shots as
part of the testing report. I am currently thinking that trying to maintain the goalie having around a 75% save chance
makes sense"): target about 75%. A shot is on target when, with the goalie (and everyone else) taken away, it would
cross the goal line between the posts and under the bar ("a on target puck that would go in if the goalie is not in
the way"); save % = saved / (saved + goals), and shots a skater blocks first are counted apart (the shot event's
`on_target`, the `shot_end` event and the `ot_*` stats: `docs/CONTRACTS.md`). Measured 13 Dec, `--games=12` on seeds
3 / 4 / 5: 68.2% / 68.2% / 66.8% (team 0's goalie 69.0 / 68.6 / 67.3, team 1's 67.5 / 68.0 / 66.3); about 95% of the
bots' shots are on target and every goal came from an on-target shot. Every gameplay change reports save % from now
on: selfplay prints it per goalie and in total (the `SAVE %` line), and `tools/session_report.py` per goalie for a
person's session.
The bigger rink (#56, 12.5%) means more skating between chances: seeds 3 / 4 / 5 at 12 games went from 10.1 / 10.1 /
10.3 goals and 36 / 36 / 34 shots a game to 8.0 / 7.9 / 8.0 goals and 28 / 28 / 29 shots, the same 28-29% scored.
With the barbarian's swing and the save % report merged in (13 Dec), seed 3, 6 games: 6.8 goals a game, 30 shots, save %
75.2. The bigger hall has room for more animated patrons than the tavern allows: `TavernView.MAX_REAL` caps them at 50.
The body check (#75), the pins (#76) and the stick check (#77), 13 Dec, 20 games on seeds 100 / 200 (master with the
bigger rink, the poke button and save % first): goals a game 8.0 / 7.7, then 7.6 / 7.8 with the body check, 6.5 / 6.0
with the pins, 7.5 / 7.2 with the stick check; save % 69.1 / 68.3, 67.3 / 67.1, 70.1 / 72.3, 66.1 / 66.6. With all
three: explodes 0.2 / 0.1 a game, pins 1.6 / 1.9, stick checks 13.9 / 13.8 a game (155 / 163 knocked a carrier's puck
loose), steals 240 / 237 (master 253 / 279), knockdowns 98 / 99 (master 141 / 136). Seed 3, 6 games: 8.7 goals a
game, save % 65.3. A goal now and then ends no shot (a pass or a knocked puck sliding in, often an own goal): selfplay's
"goals by their shot" counts them.
The pass on A (#86; no Dash, LT only shoots), 13 Dec, 20 games on seeds 100 / 200, against the stick check's numbers
above: goals a game 8.4 / 8.2 (was 7.5 / 7.2), 34% / 30% of shots scored (29% / 30%), save % 63.6 / 67.3 (66.1 /
66.6), passes 581 / 608 with 91% / 98% received (623 / 582, 94% / 92%), steals 280 / 251 (240 / 237), knockdowns 28 /
35 (98 / 99: most were the Bruiser's hip check, gone with the Dash). Seed 3, 6 games: 8.3 goals a game, save % 67.6.
The goalie squares up to a shot (#99, Sean: "if you aim the puck at the space between his foot and the goal it will go
in 100% of the time"): after its reaction time it slides to where the shot will cross its crease and faces back along
the puck's path (`Goalie.shot_line`). 13 Dec, 20 games on seeds 100 / 200, master in brackets: save % 75.0 / 78.8
(66.1 / 66.6), goals a game 6.3 / 5.1 (7.5 / 7.2), no goals from beyond 8 m (9 / 3). sim_tests' goal grid
(`_goal_grid`: five shooting spots, 15 spots on the goal, 8-38 m/s; `--say` prints the map) fails on any spot that
scores at every speed, any 8 m/s goal, or no hard shot from close in scoring at all. A hard shot from far out it sometimes reads late (Sean agreed long shots should sometimes go in: `Goalie.late_read`, up to 60% for 34 m/s from 20 m, none from inside 8 m or under 18 m/s; it then slides and reaches 0.3 s later): `_long_shots` wanted some, not all, of 40 hard corner shots from the point in (12 then; since #329 that roll is gone, they are saved, and long goals come from perfect shots). With it: save % 74.2 / 79.9, goals 6.0 / 5.2 a game.
A wider net and goalies that fill it (#102, Sean: "the size of the goal and the size of the goalie are not right ...
the greenskin team goalie is significantly larger than the realm goalie. The net should extend to about 6 inches from
the edge of the goal crease"): the net is 3.0 m wide (2.35), the crease the NHL's shape, 15 cm outside each post
(`Rink.CREASE_SIDE`), both goalies built 2.05 m tall with bigger pads and a wider stance, and the goalie slides,
reaches and plays further out to match (`Goalie.NET_GREW`, `OUT_MORE`; `docs/DESIGN.md`, "A wider net"). 20 games on
seeds 100 / 200: save % 78.4 / 78.8, goals 5.7 / 5.2 a game, passes caught 95 / 97%. After merging master's cutting the
angle and roaming goalies (#105, #106; `home_depth` carries `OUT_MORE`, so the step out starts from the deeper home):
save % 78.9 / 78.3, goals 5.6 / 5.7 (master 76.0 / 77.7, 6.2 / 5.6). sim_tests aims at shares of the way to the post
(`_post`), so the goal grid follows the net's width.
Save moves (#104, the owner: "goalies can try to make saves top right, bottom right, top left, bottom left, or "5 hole"
by moving their limbs in that direction"): the goalie's box gave way to its parts (`Goalie.parts`: torso, two pads,
glove, blocker, the stick's paddle; `STAND`, `FLY`), and the reach that grew by itself after a shot to five save moves
(`Goalie.Move`: GLOVE top left, BLOCKER top right, PAD_L / PAD_R bottom left / right, FIVE the five-hole) that swing a
limb out over `MOVE_OUT` 0.1 s, hold it to `MOVE_HOLD` and bring it back; one at a time. The AI starts its move
`MOVE_REACT` (0.175 s, give or take `READ_JITTER`) after a shot, toward where it reads the puck will cross it, off by
`READ_ERR` (`ai_move`, `cross`, `move_for`). Only the glove catches (and the chest smothers a high one); the blocker
turns a puck away to its side. A puck that hits a part with no move under way swings that limb as it's stopped (the
`save` event's `reflex`; most saves are these, so the stance's size is the big lever: `STAND` was trimmed to the old
box's width, 58% of the net open straight on). 13 Dec, after #102, #105, #106, 20 games on seeds 100 / 200: save % 75.8 /
74.8 (master 78.9 / 78.3); seed 3, 6 games: 71.4, problems 0. MOVE_REACT is the knob: 0.165 gave 76.3 / 77.4, 0.15 74.8 /
80.3. sim_tests' `_save_moves`: each corner open standing, covered by its move once out (not at its start), not by the
other way; the AI picks the right move; a glove-side shot is saved by the AI and goes in with the blocker thrown.
What makes the goals (#130, the owner: "Make low-power shots faster, and reduce reaction time of goalies slightly. right
now most of the goals are either scored off of rebounds, or slap shots on a breakaway. we want to reward players for
putting goalies in a position with little time to react."): selfplay ends with the GOAL KINDS table
(`tools/shot_kinds.gd`): every shot is a rebound (2 s after a save or post), pass (a one-timer, or 1 s after taking a
teammate's pass), deke (1 s after the shooter's), breakaway (nobody of theirs within 2 m of the line to the net),
point (12 m+) or other; per kind goals, shots, the goalie's time since the puck last changed owner or way, and how
often it was set. Changes: a tap on the meter leaves at 22 m/s (`Match.SHOT_MIN`, 14 before; the top as it was,
`shot_speed_for`); a goalie set as the shot leaves (`Goalie.set_t`: still across the puck's line, squared, 0.3 s)
reads it at `MOVE_REACT_SET` 0.13 / `REACT_SET` 0.12 s, one still moving at 0.17 / 0.165 (0.175 / 0.17 before) with
`READ_ERR_MOVING` 0.2 m; a save move gives way to a new one `RECOVER` 0.3 s in; rebounds go wider (`REBOUND_*`).
Shortening `MOVE_HOLD` / `MOVE_BACK` instead let more rebounds in (the held limb covers many). 13 Dec, 20 games on
seeds 100 / 200, master in brackets: save % 79.0 / 75.3 (76.4 / 73.8), goals a game 4.2 / 5.0 (5.5 / 6.3); of all
goals rebounds 20% (38%), pass and deke 17% (14%), breakaway 57% (46%: as many as before, the rest went down). The
breakaway goals left are bots' full-power shots from about 7 m (0.18 s to the goalie, inside any reaction); bots
shoot with no wind-up (the online review, ticket 129). sim_tests' `_goalie_set`: 48 slot and angle shots beat a set
goalie 3 times, a sliding one 12 (master: 6 and 12).

Quick goalies with smaller pads (#196, the owner: "keep the smaller pads and make the goalie more effective to compensate.
i want goalies to make saves because they react quickly enough"): the pads' shrink (ticket 150) had dropped bot save % to
about 44-48%; quicker reads when set (0.08 s), quicker moves (0.07 s), moves timed to the puck's arrival, a kick that
reaches the post with no slot above it, a 10 cm five-hole, screens, and read saves' rebounds wider. 20 games on seeds
100 / 200: save % 69.3 / 68.7, goals 7.9 / 8.0 a game, breakaways scored 25% / 27% (the owner: NHL shootouts score
about 30%, fine; their volume is the bots' ticket). `docs/DESIGN.md`, "Quick goalies with smaller pads".

The shot simulator (#170, the owner: "make a simulator to test different types of shots. snap, wrist, and slap. then
from different angles, aimed at different "holes" on the goalie"): `tools/shot_sim.gd` fires from 18 spots (five
angles at 5-18 m) at 9 holes placed off `Goalie.parts` (five-hole, glove and blocker high and low, the pads' low
corners, short and long side), against the match AI set or moving. Since #217 its types are the game's own three shots
(`snap`, `wrist50`, `wrist100`, `slap`), shot through the game's code as a bot asks for them (`Intent.shot_type`);
before, snap, wrist and slap were only the tool's model and today's one shot was `game35` / `game70` / `game100`.
After #217 (6 trials): save % set / moving snap 88 / 82, wrist 94-96 / 84-88, slap 97 / 97; exploits: the snap at a
set goalie's five-hole from 5 m at an angle (master's shot already scored there).
14 Dec, 6 trials: today's shot at the five-hole of a set goalie scores 6 of 6 from 5 m at every angle and power, and 6
of 6 at full meter from 8 m. Of all holes against a set goalie, 56% of five-hole shots go in, 11% or fewer anywhere
else. After #196 (the quick goalie): the five-hole 7.9%, every hole 18% or less, no exploits; but from 5 m a set goalie's five-hole still went in nearly every time, closed by #227 (a set goalie with the puck within 8 m closes its pads: `Goalie.tight`, online version 35). Results and the reading: `docs/shots/shot_sim.md`.

Goalies cut the angle (#105, `Goalie.cut_angle`: out to 2.4 m against a carrier 4-16 m out, less when a pass across
would beat it back; `docs/DESIGN.md`, Goalies). 13 Dec, 20 games on seeds 100 / 200, the shared goalie base (master
with Sean's squaring up) in brackets: save % 76.1 / 77.6 (75.4 / 78.8), goals a game 6.2 / 5.6 (6.1 / 5.5); seed 3, 6
games: 80.7 (83.1). The goalie is out (more than 1.5 m in front of its goal line) about 20 times a game, 4% of play
time, 2.3-2.4 m at its deepest; no goal went in while it was out. selfplay prints this as its `goalies out` line. Out
to 2.8 m it covers nearly every shot (save % 83): keep `CUT_MAX` below about 2.5 m unless save % should go up.
Goalies leave their net for a loose puck nobody else will reach first (#106, `Goalie.roam_plan`; `docs/DESIGN.md`,
Goalies). It is rare in bot matches, where bots crowd every loose puck: 106 games (seeds 100 and 200, 20 each; 300, 60;
3, 6) had 11 trips out, 7 pucks played (4 passed to a teammate, 3 covered), 4 turned back, no goal against within 5 s
of one; save % 76.0 / 77.7 on seeds 100 / 200, as with #105 alone. selfplay's `goalies skate out` line counts them,
session_report lists them per goalie (`goalie_out`, `goalie_play` events).
Icing and offside (#107, selfplay `--icing` / `--offside`; both off is the baseline above), 13 Dec: seed 3, 6 games:
off 8.3 goals a game; icing 0.5 icings and 8.3 goals; offside 1.3 offsides (7 delayed, 2 tag-ups) and 5.2 goals; both
0.5 icings, 1.2 offsides, 5.8 goals. 20 games on seeds 100 / 200: off 8.4 / 8.2 goals; icing 0.6 / 0.4 icings, 8.7 /
6.5 goals; offside 0.8 / 0.7 offsides (27 / 18 delayed, 17 / 12 tag-ups), 7.2 / 8.6 goals; save % 64-73 throughout.
Before the bots learnt to hold at the line, offside on gave 12 calls a game; the icings left are missed passes.
No stutter of hockey stops (#324, Sean: "Fix bots spamming hockey stop near the line"; `Bot._stopping`, `_onside`,
`_hold_at`): a bot's stop runs to the end and near the blue line or its spot it carries only what it can glide off. 16
Dec, seed 100, 6 games, hockey stops a skater-second within 4 m of a blue line: 1.16 before, 0.17 after (offside on:
1.56, 0.19), almost all of them under 0.4 s before; offside calls 10 before, 6 after. 20 games on seeds 100 / 200, master in brackets:
goals 5.0 / 6.2 (6.3 / 6.0), save % 74.5 / 68.0 (70.8 / 69.0), problems 0; offside and icing on, seed 100: 1.7 offsides
a game (1.8), 5.3 goals (6.3).
The point man (#209; measured on master before the drills, elven arena and blast-path tickets; the owner: "normally, a skater stays near the offensive blueline to drop back and defend if
necessary"; `Bot.point_man`, `safety_man`; `docs/DESIGN.md`, "Bots: the point man"): one bot holds the offensive blue
line while his team attacks (further out against a faster team), shoots from there now and then, and is the last man
back on a turnover; the second defender stands in the carrier's shooting lane. 14 Dec, 20 games on seeds 100 / 200,
master in brackets (its save % is low from the goalie ticket's issue): goals a game 7.0 / 6.4 (11.1 / 12.3), shots
17.8 / 18.6 (24.1 / 22.6), save % 58.9 / 64.6 (50.6 / 42.6), breakaway share of shots 51% / 47% (67% / 73%), scoring
44% / 37% (53% / 62%), shots from beyond 12 m 39-43% (4-5%), passes 927 / 953 (578 / 624), steals 345 / 330 (465 /
531). `--lineup=lll,hhh`: goals 7.1 / 5.8 (6.8 / 7.3), breakaway share 53% / 53% (51% / 48%). Seed 3, 6 games: 6.2
goals, save % 62.8, problems 0.

Shot speeds (#228; snap the slowest, slap the fastest), 14 Dec, 20 games on seeds 100 / 200, master with the five-hole
fix in brackets: save % 80.6 / 81.9 (74.7 / 78.7), goals a game 4.2 / 4.0 (5.0 / 4.6); bots' snaps (80% of their goals)
leave at 25 m/s; no exploits in the shot simulator.

Backwards skating (#216; bots back off a carrier in their own half with it, `Bot.is_gapping`), 14 Dec, 20 games on
seeds 100 / 200, master in brackets: goals a game 5.1 / 5.5 (6.6 / 5.5), shots 19.8 / 18.7 (20.1 / 18.6), save % 73.1 /
69.3 (66.4 / 69.8), breakaway share of shots 46% / 45% (45% / 47%), breakaways scored 19% / 20% (31% / 27%); about 25
backwards spells and 6.5 s a game. Seed 3, 6 games: 5.7 goals, save % 70.5, problems 0. `docs/DESIGN.md`, "Skating
backwards".

Dangles (#218; bots tap one against a stick check now and then, heavies shield when pressed: `Bot._dangle_at`,
`_shield_hold`), 14 Dec, 20 games on seeds 100 / 200, master in brackets: goals a game 5.4 / 5.7 (5.1 / 5.5), save %
72.1 / 69.2 (73.1 / 69.3), steals 327 / 287 (380 / 391), stick checks that knocked the carrier's puck loose 287 / 242
(340 / 360); 9.9 / 8.8 dangles a game, 25 / 34 checks dodged. Seed 3, 6 games: 5.7 goals, save % 67.9, problems 0.
`docs/DESIGN.md`, "Dangles".

Today's usual line-up (#242: Barbarian, Ranger, Rogue), 15 Dec, 20 games on seed 100, the old one (`--lineup=hml,hml`)
in brackets: goals a game 6.7 (4.7), shots 26.9 (21.1), save % 73.7 (76.7), steals 276 (343). The Ranger's rockets are
53 of the 134 goals (6.5 rockets a game). Seed 3, 6 games: 4.8 goals, save % 76.7, problems 0. Measurements before this
one are the old line-up's.

The block on one knee (#154; first measured on an older master, 14 Dec, seeds 100 / 200: goals a game 9.3 / 10.3 against
master's 9.9 / 10.0, save % 56.6 / 51.7 against 53.3 / 50.7). Merged with master after the shot speeds (#228), 14
Dec, 20 games on seed 100, master's own #228 numbers in brackets: goals a game 3.9 (4.2), save % 80.2 (80.6), on-target
shots blocked by skaters 7; bots kneel 3.8 times a game and stopped 1 shot kneeling in 20 games: bots shoot only
through a clear lane, so a kneeler in it mostly keeps the shot from coming (against a person winding up LT it is down
in time). Problems 0.

Bot difficulty (#271; `Bot.AIM_ERROR` 0 / 0.0083 / 0.013 / 0.0195 rad), 15 Dec, 20 games on seeds 100 / 200 at each
level (selfplay `--difficulty=`; Expert is the bots of before, the same numbers to the shot): on target Expert 95.1 /
94.2% (94.6 pooled), Hard 89.9 / 90.1 (90.0), Normal 85.6 / 83.9 (84.7), Easy 78.9 / 80.9 (79.9); goalie save % 71.7 /
72.3, 71.2 / 76.5, 71.9 / 74.1, 75.5 / 77.0 (pooled 72.0, 73.8, 73.1, 76.2); goals a game 6.8 / 7.4, 7.35 / 5.75, 5.85 /
5.75, 5.15 / 4.85 (7.1, 6.55, 5.8, 5.0). Goals fall mostly because more shots miss; save % rises only a little
(Claude's reading: shots aimed at the corners that stay on target drift in toward the goalie as often as not). 20 games is noisy (about 1.5 points either
way on the on-target share; neighbouring spreads 0.0185 and 0.020 measured 81.4 and 78.1).
With the range-shot goalie (#270) merged, the same runs: on target 94.7 / 89.4 / 84.7 / 80.3%, save % 69.7 / 70.9 / 73.7
/ 73.1, goals a game 8.0 / 7.05 / 6.1 / 5.8 (Expert / Hard / Normal / Easy, seeds 100 and 200 averaged); problems 0.

Low shots to the shooter's left and goals from range (#269, #270; Sean: "it is impossible to shoot low" to the left;
scoring from the hash marks or the blue line "seems way too hard without a perfect shot, even when using powers"), 15
Dec. #269: the crosshair looks through goalies (`Aim.resolve`), so a low shot goes where aimed; seed 3, 6 games: save %
76.6, problems 0. #270: a goalie doesn't track a shot it hasn't read (`Goalie.unread`) and reads hard shots from 6-24 m
late more often (`late_read`, `late_by`). 20 games on seeds 100 / 200, before in brackets: save % 70.4 / 68.9 (71.7 /
72.3), goals a game 7.7 / 8.3 (6.8 / 7.4), goals from 8-24 m 46 / 45 (26 / 27), from inside 8 m 63 / 65 (63 / 80),
breakaways scored 24% / 24% (18% / 17%), rockets scored 36% / 41% (42% / 36%). Seed 3, 6 games: save % 71.3, 7.5 goals,
problems 0. Shot simulator by distance (5 / 8 / 12 / 18 / 20 m): set 3.8 / 2.0 / 6.5 / 5.7 / 5.1% (3.8 / 0.8 / 2.5 /
0.6 / 1.9), moving 18.5 / 17.6 / 10.9 / 12.7 / 14.4% (18.5 / 16.5 / 4.1 / 3.1 / 6.5); no exploits.
`LATE_MAX` is the knob: 0 gave 74.6 / 71.1, 0.3-0.4 about 66.
Long shots read in time (#274: `Goalie.late_cap`, an unread shot's goalie plants, the deadeye misreads 0.55 m), 16 Dec,
20 games on seeds 100 / 200, #270's in brackets: save % 76.7 / 72.9 (70.4 / 68.9), goals a game 5.9 / 7.0 (7.7 / 8.3),
rockets scored 21% / 26% (36% / 41%), problems 0. `docs/DESIGN.md`, "Long shots are always read in time (#274)".
The 16 Dec balance round (#278-#282, the heavies' speed #285, the Rogue's wrap-around #283), 20 games on seeds 100 / 200,
#274's in brackets: save % 72.5 / 70.7 (76.7 / 72.9), goals a game 7.1 / 7.5 (5.9 / 7.0), rockets scored 22% / 25% (21% /
26%), heads off by the bat swing 3.3 / 3.4 a game, wrap-arounds 12 / 16 in all (4 / 8 of them goals), problems 0.
The heavies' turning back (#291), the stick check on the left stick (#294) and the heavies' bots in front of the net (#292),
together, 20 games on seeds 100 / 200, with only the turning in brackets: goals a game 6.8 / 7.6 (7.5 / 6.9), save % 71.0 /
67.8 (71.5 / 72.4), stick checks 390 / 365 (420 / 455) that knocked a carrier's puck loose 232 / 236 times (184 / 192),
steals 300 / 289 (240 / 235), bodies burst 2.5 / 2.5 a game, problems 0.
The Monk's bots (#302; `bot.gd`'s last part, `docs/DESIGN.md`, "Bots: the Monk (#302)"): flurry when its blade would reach
the carrier's puck and a mate would be first to it, burst down a lane nobody can cut off (`burst_lane`), and stand in front
of the net for tips before any heavy (`tip_man`; a heavy beside him takes the point). Line-ups without a Monk play the same
to the tick. With a Monk a side (`--lineup=hkg,hkg`, 20 games, seed 100; before in brackets): goals a game 8.1 (7.0), save %
64.8 (70.4), flurries 9.2 a game (4.3), tips 16 in all (1), problems 0.
Every bot goes round a net in its way, by the shorter side (#309; `Bot._round_net`, run on each bot's move in `Bot.think`):
pushing into one fell from 1.8-2.0 s a game (all six skaters, 6 games each of three line-ups) to 0.2 s.
Pucks off bodies (#338), 17 Dec, 20 games on seed 100, before in brackets: goals a game 7.0 (7.2), save % 69.1 (69.1), 6.4
pucks a game off a body (selfplay's `BODIES` line), mostly rebounds and pucks knocked loose into legs, 1 shot blocked so in
all: bots shoot only through a clear lane. Problems 0.
Rebounds and one-timers (#342, #343), 17 Dec, 20 games on seed 100, 14 before in brackets: rebounds 3% of goals (40; the NHL 7%), the
shooter's own 1% (30), one-timers 8% (31), goals a game 4.8 (6.9), save % 72.8 (70.5), problems 0. `docs/DESIGN.md`, "Rebounds and
one-timers"; selfplay's `PUT-BACKS` line.
One-timers timed (#348), 17 Dec, 40 games on seeds 100 and 300, before in brackets: goals a game 5.3 (4.6), save % 72.9 (74.6), one-timers
7% of goals (7), 1.4 met and 0.25 whiffs a game, problems 0. Selfplay's `ONE-TIMERS TIMED` line.
The goalie on the puck's real way (#347), 17 Dec, 20 games on seed 100, before in brackets: goals a game 4.8 (4.8), save % 73.5 (72.8),
problems 0; it is about staged shots (`goalie_probe.gd -- --part=curve`, `guided` and `net`). `docs/DESIGN.md`, "The goalie reads the puck's real way".
The goalie reads the skater (#356, the owner: "match or predict the skater like a human. Then the shooter can maybe play a
mind game, slow down, and shoot the other direction"): it plays where the carrier's skating, as it saw it 0.2 s ago, will
have the puck (`Goalie.read_carrier`, `read_lead`), so it keeps up with steady skating and slides on past one who brakes or
cuts back, open at the side it left (`bitten`, `read_release`; state in `Match.goalie_read`, the host's alone, nothing
sent). One who stops dead it sees after 0.1-0.22 s, plants and is back on his line 0.2 s later, set (`held`; shooting back
from 5 m 60%, 94% before the owner's "tone it down"); one who speeds up it plays as before; fooled twice in
1.5 s it goes with him, no guessing. 17 Dec, 20 games on seed 100, before in brackets: save % 75.7 (72.6), goals a game
4.7 (5.1), problems 0. What each move scores: `goalie_probe --part=across`, `docs/DESIGN.md`, "The goalie reads the
skater (#356)". `READ_WITH` / `READ_CLOSE` are the knobs for shots on the move, `READ_BITE` / `READ_BITE_NEAR` for the
mind game, `READ_STOP` / `READ_SETTLE` / `READ_SET_V` for a stop. Merged with #347, #348 and #352 (20 games on seed 100): save % 79.3 (master about 73), goals a game 4.0, problems 0.
One reaction for every shot (#363, Sean: "Give the goalie a reaction time of 0.2 seconds on all shots"): `Goalie.REACT`,
`REACT_SET`, `MOVE_REACT`, `MOVE_REACT_SET` all 0.2 s (0.165 / 0.08 / 0.17 / 0.08 before: a set goalie no longer reads quicker),
`READ_JITTER` 0; a wind-up it sees, a screen and the abilities' late reads still count on top. 17 Dec, 20 games on seeds 100 /
200: save % 67.1 / 69.6, goals a game 5.5 / 5.2, problems 0 (#347's, seed 100: 73.5, 4.8). Close in it is easier to beat: from
5 m plain shots at a set goalie 40 of 80 (22), a hard pass at a corner from 8 m 2 of 12 (0), and the Cleric's curve from 6-7 m no
longer beats it more than a straight shot; sim_tests' #130, #347, #329 and #270 checks say so.
The perfect slap at the wind-up's end and every shot 10 mph faster (#364, #365), 17 Dec, 20 games on seeds 100 / 200, before in brackets:
goals a game 5.0 / 5.0 (3.8 / 3.8), save % 73.9 / 73.5 (78.8 / 79.6), problems 0. `docs/DESIGN.md`, "The perfect slap at the peak".
With #363's 0.2 s goalie, the GREAT band (#370) and the PERFECT one at the meter's peak, the whole round, 17 Dec, 20 games on
seeds 100 / 200: save % 70.1 / 67.6, goals a game 5.3 / 5.2, problems 0; bots' great shots 56 / 55 (8 / 10 goals), perfect
slaps 1 / 1 (they wind up for one rarely). Shot simulator (6 trials, `--both`), goal % of on-target shots at 5 / 8 / 12 / 18 m:
plain snaps and wrist shots 22-23 / 30 / 3-7 / 3-4, the slap 3 / 3 / 4 / 0, the great shot 23 / 27 / 22 / 25, the perfect
slap 9 / 3 / 18 / 39; no likely exploits.
Zone play and the rush (#360), 18 Dec, merged with #356 and Sean's round, 20 games on seed 100, master in brackets: goals a game 6.0
(5.8), save % 71.7 (67.0), "breakaway" goals 57% (61%), "pass" 25% (18%), rush 74% (79%), 2.4 one-timers met a game (1.5), problems
0; zone_play (200 attempts) Expert 12% (10%), passes caught 74% (43%). `docs/BOTS.md`, "Zone play and the rush".

Godot gotchas that cost time here:
- A GDScript parse error makes a `--script` run hang instead of exiting: always run with a timeout.
- After adding a script with a new `class_name`: `$GODOT --headless --path . --import -- --refresh`.
- Inferring a type from an Array element is a parse error: write `var x: bool = arr[0]`, not `var x := arr[0]`.
- git turns LF into CRLF on Windows (`core.autocrlf`); the warnings are harmless. Python scripts that replace text
  in a CRLF file must match `\r\n`. `play.bat` must keep CRLF.
- `native/steady_locale.dll` (loaded by `scripts/steady.gd`) works round a Godot 4.7 Windows bug that crashes the
  game silently while shaders compile. Keep it.
- A new worktree has no `.godot` folder: run `$GODOT --headless --path . --import -- --refresh` once before any
  `--script` check, or class names like `Match` fail to parse.
- Two branches can each pass and still clash once merged (two checks declaring the same variable in one function, a
  check assuming which skater a person plays): after merging, run the checks on the result, not only on each branch.
- Godot's own TLS can't reach GitHub on a PC with Avast; the updater falls back to Windows' `curl.exe` by itself. On
  Windows Godot sees a refused port as a timeout.
- The console Godot exe runs the real game as a child process, so netstat and kill have to target the child
  (`net_check.py` does). Online tests bind to 127.0.0.1 (`--bind=127.0.0.1`) so Windows never asks about the firewall.

## Where things are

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
  (`Replay`). Game records every skater's plain fields and the puck's view fields each tick into a ring (5 s; no meshes,
  just values written in place), and 1.2 s into a goal's pause plays back 3 s before the goal to 0.4 s after through the
  same views (clips stepped at the replay's speed), easing to 0.3 speed for the last 0.9 s, from a camera of its own low
  on the side of the ice; HUD "REPLAY", "Any button skips" (any press but pause and stick nudges). A new Skater field
  or state (the explode, the pin...) is replayed by itself, as long as the view draws it from the skater's fields. The
  sim waits in its GOAL phase for `Match.goal_hold` (`Replay.hold()`, about 3.8 s on top of `GOAL_TIME`; 0 in tools and
  selfplay), set by the PC that steps the match; offline a skip sets it so the faceoff comes 0.3 s later. Online each PC
  replays its own recording during the host's pause (a client's skip ends only its own replay; the host never stops
  stepping). Split screen: the replay camera full screen, the cells paused. The ice's sounds are hushed meanwhile
  (`Audio.replay_quiet`); the crowd and music go on. Never in practice (a practice goal, or G / Back putting the puck back, #85, starts none). Checks: flow_check's
  `replay:` steps,
  net_check's `replay`; pictures with `match_shot.gd --moment=replay --at=-0.15` and its `replay.json`.
- The skater fill (#327, Sean: "The lighting on all the characters is very desaturated"): two directional lights from
  the rink's ends light only render layer 20 (`SkaterView.LIGHT_LAYER`, every skater mesh is on it), so the high key
  light and the coloured ambient no longer grey the characters out. `RinkView.skater_fill`, `FILL_*`; every arena calls
  it in its own colour. `docs/DESIGN.md`, "The skater fill".
- Hats for a hat trick (#300): `scripts/view/hat_shower.gd` (`HatShower`), a view only: a skater's third goal (and every
  third after; the sim counts in `Match.goals_by`, the goal event's `n`) and the crowd throws 120 hats on the ice, HAT
  TRICK! on the HUD (`Hud.hat_trick`); that goal's replay starts at `HatShower.LEAD` (3 s) and its pause is 2.5 s longer
  (`HatShower.hold`, which Game puts in `goal_hold` for every goal). Their paint is `python tools/make_hats.py`, then
  `--import`; pictures `match_shot.gd --moment=hattrick [--after=1.9|3.0] [--kinds]`; `docs/DESIGN.md`, "Hats for a hat
  trick".
- Skate tracks (#184): `scripts/view/skate_tracks.gd` (`SkateTracks`), thin marks the skates leave on the ice, wider
  in hard turns and hockey stops, fading over 25 s, at most 4096 (one MultiMesh ring); a view only, made by Game per
  match and fed the drawn skaters each frame (a replay lays none). `docs/DESIGN.md`, "Skate tracks".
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
  never commit, print or log it. The owner downloads the channel's attachments by hand into a folder outside the repo;
  `python tools/session_report.py <folder or files>` reads `.jsonl.gz` files. `docs/DESIGN.md`, "Match logs from
  friends (#399)".
- `scripts/dev/`: development only, left out of the builds (`export_presets.cfg`; `build_win.dev_stop` stops a build that has
  any): the developer chat (#337), F1 in the game. The owner's notes land in `.devnotes/` of the main checkout;
  `/process-notes` (or "process new notes") handles them as `docs/DEVNOTES.md` says: `tools/devnotes.py`, a commit a
  note on one branch, one squashed pull request for the batch (Sean's rule, below), no GitHub ticket. `Controls.muted` is on while its window is open: read a device only through `Controls`.
- `scripts/net/`: online play (#17, ported from Slampipe). `net.gd`: host and join, HELLO with the build and online
  version, intents up, snapshots and events down, the client's mirror match and jitter buffer, bots taking over a
  quiet or departed PC. `snap.gd`: the snapshots (only what changed, with keyframes). README: "Playing online". Two
  games play together when `Net.PROTO` and the rules' fingerprint match (#350: `Net.RULES`, the files both ends must have
  the same; `tools/rules_print.py` writes the word into a build). A new file the two ends must agree on goes into `RULES`;
  what's sent changing still needs a new PROTO, so that older games can be told apart. `docs/DESIGN.md`, "Who can play with whom".
- `scripts/updater.gd`, `update_install.gd`, `view/update_button.gd`: the in-game updater (#9, from Slampipe's): a
  release build asks GitHub for the latest release (at the start, every 20 min on the front menu, and when a join is
  turned away for its version), and UPDATE on the front menu downloads, checks and swaps in the
  new build (Windows' zip, or the Steam Deck's `.tar.gz`, #237). Off in the editor and `play.bat`. Design: `docs/DESIGN.md`, "Releases and updates".
- `assets/skaters/`: the 8 built skaters the game uses. `assets/characters/`: the whole cast of the D&D game (61
  animated characters plus the KayKit rig), kept here for future skaters; Godot ignores that folder. See its README.
- `scripts/view/rink_view.gd` builds the castle round the rink; `tavern_view.gd` (`TavernView`, a `RinkView`: the same
  ice, boards, glass and nets) builds the tavern; `elven_view.gd` (`ElvenView`, a `RinkView`, #203) the elven
  galleries; `Game.build_arena` puts up the one Settings asks for (online, the host's: LOBBY and START carry it). The
  arena is a view only: the sim never knows which.
- `assets/rink/`: arena textures and props; `assets/rink/tavern/`: the tavern's props, patrons and crowd sheet
  (`tools/rink/tavern_assets.py` makes them); `assets/rink/elven/`: the elven arena's (`tools/rink/elven_assets.py`;
  its sky, stone, grass, water and falls textures are `make_rink_textures.py`'s `elven_*`). `docs/`: design, contracts, reference pictures (`docs/match`,
  `docs/rink`, `docs/skaters`).

## Pipelines

- **New or changed skater**: add or edit a look in `LOOKS` in `tools/skaters/build_all.py` (character, height on
  the ice, goalie or not, an optional `tools/skaters/recolor.py` rule), run `python tools/skaters/build_all.py <look>`
  (background Blender), then `--import` and the skater check. At the end the build runs
  `tools/skaters/team_shade.py`, which writes each look's uniform in both team colours (`assets/skaters/<look>_team0.jpg`
  blue, `_team1.jpg` orange; #50): it finds the uniform in the character's painted texture by colour (a rule per look in
  its `UNIFORM`: the fighter's tabard, the rogue's cloak, the orc's trousers, the warlord's plate...) and shades it
  toward the team colour, keeping the painted light and dark; cloth the same colour as the skin (the barbarian's fur
  cape) is picked by whole pieces of the model instead (`uv_islands.py`). `skater_view.gd` puts the side's texture on
  the body, so swapping factions puts the Realm in orange. After changing a rule: `team_shade.py <look> --preview=<dir>`
  writes the masks, then `--import` and render both sides (`scene_shot.gd ... --swap=1` for the other colour). Skating
  clips are authored as poses in
  `tools/skaters/skate_poses.py` and solved on each character's own skeleton. Pose sheets:
  `sh tools/skaters/sheets.sh <look>` writes `docs/skaters/poses_<look>.jpg`; for close-ups of chosen moments,
  `tools/skaters/scene_shot.gd` takes `--cells=glide,celebrate --res=W,H --ortho=m --h=m --cols=N`.
  The poses are written for a person's long arms; these characters' arms are short (#31: "he loses his hands"). So
  the build carries the stick higher for each body (its `CARRY` line: how much, and the stick's length and lie that
  follow), slides the hands along the shaft to grips they reach, lets the bottom hand go when it can't reach the
  shaft at all (standing, hockey stop), and closes each character's own hand round the shaft (`GRIP`; #49 took off
  the team-coloured mitts, wrist cuffs and shoulder caps: the owner, "players now have these weird colored blobs on
  them ... please get rid of them"). The hands are open and have no finger bones, so the build bends the mesh: the
  palm eases back off the shaft and the fingers wrap round it toward the palm, up to 290 degrees (`curl_hand`;
  squeezing the hand into a ball, as inside the old mitt, read as a lump). A goalie's catching glove is a padded mitt
  in the pad colour with the hand squeezed inside (`GLOVE`); its blocker hand grips like a skater's under the board.
  Goalies (#102): both are built `GOALIE_H` tall (2.05 m); `tools/skaters/goalie_cover.py` (background Blender, then
  `--report` with Pillow) measures how much of the net each leaves open, straight on, standing and in the butterfly,
  and the box that covers as much. Blender 5.3's glTF export adds a colour profile (an APP2 block) to the embedded
  JPEG that Godot 4.7 can't read (the skater draws white); `build_all.py` runs `glb_jpeg_fix.py` on every build to
  turn it into a comment block.
  The save moves (#104): `goalie_glove`, `goalie_blocker`, `goalie_pad_l`, `goalie_pad_r`, `goalie_five` in
  `skate_poses.GOALIE_CLIPS` (`save_glove`, `save_blocker`, `save_pad`, `save_five`, blended from the stance by
  `move_k`, the sim's timing: keep `MOVE_OUT` / `MOVE_HOLD` / `MOVE_BACK` the same in both). Authored with the glove on
  the model's +x; `skater_view.gd` picks the clip from `save_move` (mirrored like the other twins) and plays it at
  `move_t`. Pictures: `scene_shot.gd -- <out> --sheet=goalie` (both goalies, stance and the five moves:
  `docs/skaters/goalies.jpg`), or `--look=realm_goalie --cells=g_stance,g_glove_out,g_glove,g_blocker,g_pad_l,g_pad_r,g_five
  --view=front --cols=7`.
  The build's `REACH` line lists the
  clips where a hand still stops short of the stick (none today) and `INSIDE` those where the shaft goes through
  the chest or head (only the check, by a few centimetres: the stick tucked in at the hip); look at the pictures of
  anything new there. Every pose bends at the hips with a flat back (`skate_poses.flat_back`), and a look that
  still reads hunched stands taller with `UPRIGHT` in `build_all.py` (the barbarian, 20 degrees).
  The barbarian carries the stick low (#38, the owner's photo: "I want them to hold the stick like this"): `CARRY`
  "low" in `build_all.py` puts the top hand out at the side of the hip at the belt, and while the stick is carried
  the chest turns toward it, the bottom hand's shoulder drops and the knees bend more (`skate_poses.carry_body`).
  His arms were too short to reach a stick held that low (a quarter of his height; a person's are a third), so
  `ARM_SCALE` stretches them 30% before anything is measured (its `ARMS` line); the `CARRY low` line says how far
  above the hips the top hand ended up. The other seven looks keep the lifted carry.
  `docs/skaters/carry_before_after.jpg` shows the change. The D&D game's model has the same short arms (same file,
  same bones); they only show once he holds a stick low with both hands.
  The `LETGO` line lists, per clip, the frames where the bottom hand lets go. A clip that lets go for a frame or two
  and takes hold again reads as the hand popping off in a match (#38: once every stride), so look at that line after
  any pose change: whole clips (idle, crossover, hockey stop) are fine, isolated frames are not. While carrying the
  puck the hands may close to a fist apart before the bottom one lets go; a pose marked `lets_go` (the hockey stop)
  and goalies keep the wider gap. In a one-off move (not a loop) of a skater, once the bottom hand lets go it stays
  off until its last let-go frame, and a let-go of a frame or two in the move's second half stays off to the end
  (#42: the wide deke): the hand takes hold again as the move blends back into skating. In the game
  (`skater_view.gd`) a new action that starts after the last one faded out fades in from the skating, not through
  the old clip's last frame (a deke after a shot lifted the blade).
  Left and right shots (#44): the clips are made for one hand and `skater_view.gd` mirrors the model for the other
  (`Skater.stick_side`, which each skater keeps all match, the player's choice on the join screen). Mirroring also
  moves small details (the fighter's sword goes to the other hip); `docs/skaters/hands.jpg` shows every skater both
  ways. The deke moves the puck, not the hands: skater_check's `DEKE` line measures the drawn blade against
  `Skater.blade()` through a deke both ways (it fails past 0.32 m), and the backhand goes only as far across as the
  arms reach (`DEKE_BACK`).
  Class ability clips (#63): `swing` (the barbarian's bat swing) is in `skate_poses.CLIPS`, so every look gets it at
  its next rebuild, but only looks with that ability need it (`Skater.ABILITIES`; skater_check asks for it only
  there). Only `realm_heavy` was rebuilt with it. A new ability's clip: add it to `CLIPS`, time the sim on the clip's
  own numbers, rebuild that look and add a cell to `scene_shot.gd` to look at it. Pictures: `scene_shot.gd -- <out>
  --look=realm_heavy --cells=swing_windup,swing_start,swing_contact,swing_end,swing_follow --cols=5`, and a victim's
  head coming off with `--look=<any> --cells=glide,headless,headless2`.
  The block on one knee (#154): `block` in `skate_poses.CLIPS` for every skater (not the goalies; `block_pose`, down by
  `KNEEL_AT` 0.2 s and held; the stick in the top hand rolled `BLOCK_ROLL` so its blade lies flat, the free glove up).
  `skater_view.gd` plays its way down over `Match.BLOCK_DOWN` and back up over `BLOCK_RISE`; skater_check's `BLOCK`
  line (the blade heel on the ice, no bone through it). Pictures (`--looks=` lists several looks):
  `scene_shot.gd -- <out> --looks=realm_medium,greenskins_light --cells=glide,block_down,block,block_up --view=three
  --cols=4 --h=0.6 --ortho=2.4`; `docs/skaters/block.jpg` (front), `block_side.jpg`, `block_moves.jpg`,
  `block_left.jpg` (left shots). Merging master (14 Dec) brought the Meshy looks made since (the Rogues, Clerics, Monks
  and the Druids' penguins); all eight were rebuilt with `block` (`build_all.py realm_rogue greenskins_rogue ...`),
  which also gave each every other clip in `CLIPS` (throw, bless, flurry); `docs/skaters/block_meshy.jpg` (the Rogues
  and the Monks, `--looks=realm_rogue,greenskins_rogue,realm_monk,greenskins_monk`).
  The hip carry and stickhandling (ticket 245, the owner: "skating with the puck, so the handler moves slightly side
  to side in front of them, moving the stick over the puck to switch sides", "have the dominant hand about 1/3 of the
  way down the shaft and the other hand near the top"; in the game on `realm_monk` only so far (the owner: "Put stick handling on now"), the plan and the rollout in
  `docs/skaters/animation_plan.md`): `CARRY` "hip" in `build_all.py` (the top hand at the butt beside the hip, the
  bottom hand a third down, a deeper ready stance standing: `skate_poses.HIP_*`, the look's .json says `"carry":
  "hip"`), with `ARM_SCALE` where the arms are short. For such a look `skater_view.gd` makes a `StickHands`
  (`scripts/view/stick_hands.gd`): while the skater carries the puck it draws the puck up to `SWING` (0.11 m) either
  side of the sim's in the stride's rhythm (`SkaterView.puck_shift`, `PuckView.carry_shift`: a view thing only, the
  sim, online and replays untouched), lays the stick from the drawn puck to the top hand, hops the blade over the
  puck and solves both arms onto the shaft each frame; it fades out under an action clip (`1 - _w.act`).
  The grip and stance are the owner's photo of a skater carrying the puck (ticket 263: "the bottom hand is too far under.
  Use this as your gold standard"; not in the repo, it's someone else's): the top hand over the stick at the waist, its
  elbow out; the lower hand on the shaft's outer side, the back of the hand outside, the thumb toward the blade; the body
  tipped over the stick, knees deep, eyes down (`skate_poses.HIP_OUT_*`, the same as StickHands' `OUT_*`; `HIP_LEAN`,
  `HIP_CROUCH`, `HIP_LOOK`, `HIP_ELBOW`). Every skater that gets the hip carry is held to it. "Make sure the stick goes over the
  puck instead of through it": the blade is up (`LIFT`) before it goes across (`HOP_UP`, `HOP_OVER`).
  skater_check's `CARRY` lines check it on both stick sides (the blade's own mesh against the drawn puck, the palms). Numbers: `tools/skaters/carry_measure.gd -- --look=<look>
  [--role=monk]`. Frame strips and clips: `tools/skaters/carry_strip.gd -- <out_dir> --name=<n> --look=<look>
  --mode=cycle|run|stand|moves --view=three|front|side|back|player|top [--side=-1] [--fps --from --to]`, rendered by
  `render_shot.py ... --frames=<dir> [--frame0=N]` (ten frames a run: many skinned characters in one scene render
  slowly) and put side by side into a GIF by `python tools/skaters/make_clip.py`.
- **The Ranger** (#115, the owner: "I want the Ranger to be an elf with a cloak ... their hockey stick, which is also a
  bow"): `realm_ranger` is the D&D game's wood elf ranger (`hero_ranger`: her own hooded cloak and quiver, greens
  recoloured blue). `greenskins_ranger` is the orc huntress (`body_orc_f`), given a hooded cloak and a quiver by the
  build (`CLOAK` in `build_all.py`, `build_skater.py --cloak`, its `CLOAK` and `QUIVER` lines). The cloak and hood are
  shells measured off her own body, skinned like the body under them, and textured with a patch of her painted
  leather, so her `team_shade.py` rule shades them as the uniform (the owner kept the orc huntress, #122). Each
  carries her own hunter's-yew bow-stick (#122, the owner's picks: `docs/concept/ranger_bow_realm.jpg`,
  `ranger_bow_greenskins.jpg`, "the bow string beneath the stick rather than above it"): the stick is the bow, its
  lower limb running into the blade, the string on the side away from the blade. Meshy made them
  (`assets/sticks/elf_bow_stick_meshy.glb`, `orc_bow_stick_meshy.glb`, textures cut to 1024 px JPEG by
  `python tools/skaters/shrink_glb_texture.py`); `tools/skaters/prep_bow_stick.py` (background Blender) stands each
  up, deletes the string and knots Meshy baked in, strings a plain `fb_bow_string` between the upper limb's tie and the
  lower tie and writes `elf_bow_stick.glb` / `orc_bow_stick.glb`, the files `STICK_MODELS` names. Its `MODELS` table
  holds the landmarks measured off each model (top hand, heel, bend, bow grip, the two ties); its `--preview <dir>`
  renders each. A modelled stick may name its own landmarks as glTF extras (`fb_hand_z`, `fb_guard_w`, `fb_bend_z`,
  `fb_shaft_x/y`; `fb_grip_z` the bow hand, the arrow resting just above it; `fb_fit_ice` sizes the whole model to
  touch the ice instead of lengthening a sword's middle) instead of having them measured as a sword's; materials named
  `fb_*` keep their names (`fb_team` is tinted). The old built bow-stick (`make_bow_stick.py`, a horn bow lashed to a
  wooden stick, #115) is in git history. Looks in `BOW` build with `--bow`: the string (material `fb_bow_string`) is
  skinned to an `fb_string` bone that the `bow` clip draws to the bottom hand, and a nocked arrow on an `fb_arrow`
  bone shows only from 0.15 s to the loose (its scale is keyed to 0.001 in every other frame of every clip; its `BOW`
  line). The `bow` clip (`skate_poses.bow`, 0.75 s) has the quiver reach to 0.15 s, the nock at 0.28 s, full draw at
  0.40 s, the loose at 0.45 s (`Match.BOW_LOOSE`) and the follow-through; the raised stick turns about its shaft
  (`stick_roll`): half round for a bow strung under the stick (`BOW_ROLL_UNDER`, set by the build's `P.bow_under`; its
  `BOW` line says "under"), so the string faces the archer and the blade the target; 50 degrees for one strung on the
  blade's side (`BOW_ROLL`), to keep the blade out of the body. The loosed arrow is the view's (`skater_view.gd` `_arrow`,
  from the archer's `arrow_*` fields). Pictures: `scene_shot.gd -- <out> --look=realm_ranger
  --cells=bow_reach,bow_nock,bow_full,bow_loose,bow_follow --cols=5 [--view=side]`, and in a match `match_shot.gd
  --moment=arrow --at=draw|flight|hit --tier=explode|down|stumble [--faction=greenskins]` with `arrow.json`. Its two
  sounds are free synth: `python tools/synth_bow.py`, then `python tools/make_sfx.py --set=bowstring:1,2,3,4` and
  `--set=arrow_thunk:1,2,3,4`.
- **The Paladin** (#123, the owner: "For his ability lets make him smite the area around him, knocking people back
  and knocking light players down"): `realm_paladin` is a Meshy plate knight made for the game (the owner's pick,
  `docs/concept/paladin_knight_realm.jpg`; `assets/characters/paladin_knight_anims.glb`, `LOOKS` 1.98 m);
  `greenskins_paladin` the D&D game's orc berserker (`mon_orc_berserker`, 2.2 m). Each carries a Meshy hammer-stick
  (`assets/sticks/realm_paladin_stick_meshy.glb`, `greenskins_paladin_stick_meshy.glb`, the owner's picks in
  `docs/concept/paladin_stick_*.jpg`), stood up by `tools/skaters/prep_paladin_stick.py` (background Blender) into
  the files `STICK_MODELS` names. `team_shade.py` bands take an optional 6th number (a saturation cap) and 7th (a
  weight) for the knight's plate. The `smite` clip (`skate_poses`, 0.85 s; its strike at 0.40 s must match
  `Match.SMITE_WINDUP` / `SMITE_TIME`) is an overhead hammer slam (#143, the owner: "Can you do a better
  animation for the smite?"): he sinks, loads the stick up and back over his head (back arched, weight on the back
  skate), slams it down in a lunge that speeds up all the way (`pose_lerp`, not the smooth keys, so it lands hard),
  the head hitting the ice at `SMITE_SPOT` (`Match.smite_spot`, where the light rises), sinks a little further and
  holds, then rises to the carry. Any moment: `scene_shot.gd --cells=smite@0.25,smite@0.40`. The
  effect is the owner's look 2 (`docs/concept/paladin_smite.jpg`): `scripts/view/smite_fx.gd` (a pillar of gold
  light, a flash, sparks and ice chips) and the sun-shaped crack decal `assets/fx/smite_crack.png`
  (`python tools/make_smite_crack.py`, Pillow; its rim, `EDGE`, must match `SmiteFx.CRACK_EDGE`: that puts the marks'
  edge exactly on `Match.SMITE_R`, #155; a faint ring shows `SMITE_KILL_R`). The sound is free synth: `python tools/synth_smite.py`, then
  `python tools/make_sfx.py --set=smite:1,2,3,4`. Pictures: `scene_shot.gd -- <out> --look=realm_paladin
  --cells=smite_raise,smite_top,smite_strike,smite_hold,smite_back --cols=5 [--view=side]`, and in a match
  `match_shot.gd -- <out> --moment=smite [--after=0.12] [--tier=kill] [--faction=greenskins]` (the player camera behind him;
  `smite.json` from the side, `smite_top.json` from above). His holy light (#161, Y with the puck) is
  `scripts/view/holy_fx.gd` (`scene_shot.gd --cells=holy_start,holy,holy_end`). Rules, numbers and bots: `docs/DESIGN.md`,
  "The Paladin's smite" and "The Paladin's holy light", and `docs/classes/paladin.md`.
- **The Sorcerer** (#126, the owner: "Next class is sorcerer, it's a light gnome", "Light goblin for greenskins"):
  `realm_sorcerer` is a Meshy gnome sorceress made for the game (the owner's pick,
  `docs/concept/sorcerer_gnome_realm.jpg`; `assets/characters/gnome_sorceress_anims.glb`, as the Paladin's knight,
  `LOOKS` 1.3 m); `greenskins_sorcerer` the D&D game's female goblin (`body_goblin_f`, 1.3 m). Each carries a Meshy
  staff-stick with an ice blade (`assets/sticks/realm_sorcerer_stick_meshy.glb`, `greenskins_sorcerer_stick_meshy.glb`,
  the owner's picks in `docs/concept/sorcerer_stick_*.jpg`), stood up by `tools/skaters/prep_sorcerer_stick.py`
  (background Blender; `--preview` renders it) into the files `STICK_MODELS` names. The `cast` clip (`skate_poses`,
  0.7 s, `Match.CAST_TIME`) raises the staff in both hands and sweeps it down to the ice ahead as she freezes the
  puck (#159). The effects are separate view pieces: `scripts/view/frozen_puck_view.gd` (#257, the owner's look 2 of
  `docs/concept/freeze_puck.jpg`: an ice flower that snaps shut round the puck, holds it up in its bud and shatters as
  it thaws; PuckView draws it from `Puck.frozen`; one Meshy petal, `assets/fx/src/ice_petal_meshy.glb`, bowed by
  `tools/prep_ice_petal.py` in background Blender; the frost `tools/make_ice_frost.py`; a strip of moments:
  `--moment=freeze` with `--after=0.06`, `0.18`, `0.28`, `0.8`, `1.46`, `1.62`) and, the owner's look 2 of
  `docs/concept/sorcerer_effects.jpg`,
  `scripts/view/attract_ribbon_view.gd` (a wavy pale-blue ribbon with sparkles from the puck to her blade; it needs
  `SkaterView.puck_at`, set before the views sync). Her mirrors (#163, Y with the puck): the sim is
  `scripts/sim/mirrors.gd` (`Mirrors`: plain `mirror_*` fields on her, no new Skater entries), the view
  `scripts/view/mirror_view.gd` (`MirrorView`: a SkaterView per copy, synced from a copy of her fields). The sounds are free synth: `python tools/synth_ice.py`, then
  `python tools/make_sfx.py --set=ice_rise:1,2,3,4`, `--set=ice_shatter:1,2,3,4` and `--set=magic_pull:1,2,3,4`
  (one `--set` a run). Pictures: `scene_shot.gd -- <out> --look=realm_sorcerer
  --cells=cast_raise,cast_up,cast_sweep,cast_strike,cast_back --cols=5 --view=side`, and in a match
  `match_shot.gd -- <out> --moment=freeze|attract [--after=0.5|0.15] [--faction=greenskins]` (the player camera behind
  her; `freeze.json`, `freeze_close.json` and `attract.json` closer), and `--moment=mirrors [--spot=left|middle|right]
  [--after=0.6] [--pop]` (`mirrors.json` from ahead, `mirrors_top.json`, `mirrors_pop.json` with `--pop`). Rules, numbers and bots: `docs/DESIGN.md`, "The
  Sorcerer's freeze and magic attraction", and `docs/classes/sorcerer.md`.
- **The Druid** (#141, the owner: "Medium elf for the realm. Hockey stick isn't just a leafy staff with a hockey
  blade. Active is roots that instantly trip player in crosshairs"): `realm_druid` is the D&D game's male elf
  (`body_elf_m`, `LOOKS` 1.95 m; his white trim recoloured `white>bark`), `greenskins_druid` the male orc (`body_orc_m`,
  2.0 m, `gold>moss`). Both wear the Ranger's build-made hooded cloak (`CLOAK`) in earth-brown cloth
  (`CLOAK_CLOTH`, `build_skater.py --cloak-cloth earth`) and without its quiver (`NO_QUIVER`, `--no-quiver`). Each
  carries a Meshy staff-stick (`assets/sticks/realm_druid_stick_meshy.glb`: birch and vine, the antler's main tine
  flat on the ice as the blade; `greenskins_druid_stick_meshy.glb`: swamp wood, moss and mushrooms; the owner's picks
  in `docs/concept/druid_stick_*.jpg`), stood up by `tools/skaters/prep_druid_stick.py` (background Blender;
  `--preview` renders it) into the files `STICK_MODELS` names. The `roots` clip (`skate_poses`, 0.5 s: the stick
  pointed the way he aims, stamped at 0.10 s, held, back) goes with `Match.ROOTS_HIT` / `ROOTS_TIME`. The effects are
  the owner's look 2 (`docs/concept/druid_roots.jpg`), separate view pieces: `scripts/view/roots_line_fx.gd` (#156: the
  line of roots on the Druid), `scripts/view/roots_fx.gd` (the vines round a held skater's feet) and
  `scripts/view/thorns_fx.gd`. The roots' sound is free synth: `python tools/synth_roots.py`, then
  `python tools/make_sfx.py --set=roots:1,2,3,4`. Pictures: `scene_shot.gd -- <out> --look=realm_druid
  --cells=roots_point,roots_stamp,roots_hold,roots_back --cols=4 --view=side`, and in a match `match_shot.gd -- <out>
  --moment=roots [--tier=light|medium|heavy] [--after=0.35] [--faction=greenskins]` (#156: the line straight ahead, the
  --tier skater 9 m out and another 5 m out held, a third beside the line free; the player camera behind him;
  `roots.json` the held skater's feet close up, `roots_wide.json` the whole line from the side, `roots_top.json` from
  above behind him) or `--moment=thorns` (`thorns.json`). Rules, numbers and bots: `docs/DESIGN.md`, "The Druid's
  roots and thorns", and `docs/classes/druid.md`.
  His penguin (ticket 164, the owner: "Druid - shape shift into a penguin that has increased basic stats"; Y with the
  puck): `realm_penguin` / `greenskins_penguin` are Meshy penguins made for it (the owner's look 2,
  `docs/concept/druid_penguin.jpg`; `assets/characters/<look>_anims.glb`, rigged by Meshy like the knight and the gnome,
  textures cut to 1024 px; `LOOKS` 1.6 m), each carrying its Druid's staff-stick (`STICK_MODELS`); the default lifted
  carry reaches the flippers (`REACH` none). The Greenskins' orange beak is the tabard's colour: `team_shade.py`'s
  `keep` rule leaves the model's pieces round it alone. `skater_view.gd` rebuilds the view as `Skater.drawn_look()`
  while he is shifted (`_shape`) and draws the puff (`scripts/view/shift_puff_fx.gd`, from `shift_t`). Pictures:
  `scene_shot.gd -- <out> --sheet=poses --look=realm_penguin` (`docs/skaters/poses_*_penguin.jpg`), and in a match
  `match_shot.gd -- <out> --moment=penguin [--after=0.15|1.0] [--faction=greenskins]` (`penguin.json` close, from the
  front). Rules and numbers: `docs/DESIGN.md`, "The Druid's penguin".
- **The Rogue** (#174, the owner: "Throw a smoke bomb that obscures vision for 2 seconds ... With puck - Next shot is
  "sneak attack" ... passive - chance to "pickpocket" nearby enemy puck handlers on defense"): `realm_rogue` is a
  Meshy halfling rogue (`assets/characters/realm_rogue_anims.glb`, `LOOKS` 1.3 m), `greenskins_rogue` a Meshy goblin
  cutpurse (`greenskins_rogue_anims.glb`, 1.3 m), both rigged by Meshy (paid; no more spending needed); the concept
  is `docs/concept/rogue.jpg`; `team_shade.py` colours the halfling's cloak and the goblin's tunic. Each carries a
  Meshy stick (`assets/sticks/realm_rogue_stick_meshy.glb`: a knife's blade as the hockey blade;
  `greenskins_rogue_stick_meshy.glb`: a crooked branch with a hook lying on the ice), stood up by
  `tools/skaters/prep_rogue_stick.py` (background Blender; `--preview` renders it) into the files `STICK_MODELS`
  names. The `throw` clip (`skate_poses`, 0.6 s: the bottom hand to the pouch, wound back over the shoulder, let go
  at 0.30 s in front, back to the shaft) goes with `Match.SMOKE_THROW` / `SMOKE_TIME`. The effects are a view piece,
  `scripts/view/rogue_fx.gd` (the bomb's lob, the cloud, the dagger glint on his way round the net); the puck
  in a cloud isn't drawn (`PuckView.smoke_hides`, from `RogueFx.covers`). Sounds are the game's own (the pass, the ice
  shatter, the stop's spray, the post), no new files. Pictures: `scene_shot.gd -- <out> --look=realm_rogue
  --cells=throw_pouch,throw_back,throw_let_go,throw_follow,wrap@0.22,wrapb@0.22 --cols=6 --view=three`, and in a match
  `match_shot.gd -- <out> --moment=smoke [--after=0.7]` (the player camera behind him; `smoke.json` side on, him and
  the cloud; `smoke_close.json` the cloud, the carrier in it hidden). Rules, numbers and bots: `docs/DESIGN.md`, "The
  Rogue's smoke bomb, sneak attack and pickpocket" and "The Rogue's wrap-around" (#283: its clips `wrap` / `wrap_b`,
  timed on `Wraparound.REACH_T` / `TIME`; `match_shot.gd --moment=wrap`), and `docs/classes/rogue.md`.
- **The Cleric** (#175, the owner: "Cleric: Active - place holy shield around ally ... With puck - Holy magic guides the
  shot to the corner of the opposing net closest to the crosshairs. it leaves a golden trail as it curves. Passive -
  Silence"): both bodies are Meshy characters made for the game and paid for with the ticket (`docs/concept/cleric.jpg`;
  `assets/characters/realm_cleric_anims.glb`, a halfling cleric in a blue robe, `LOOKS` 1.2 m;
  `greenskins_cleric_anims.glb`, a goblin temple monk in orange robes, 1.3 m), rigged by Meshy like the Paladin's
  knight; `team_shade.py` shades each robe. Their Meshy sticks (`assets/sticks/realm_cleric_stick_meshy.glb`, white with
  a hanging censer; `greenskins_cleric_stick_meshy.glb`, wrapped in prayer cloth) are stood up by
  `tools/skaters/prep_cleric_stick.py` (background Blender; `--preview` renders it; its `flip` keeps a blade Meshy
  already made toward +X) into the files `STICK_MODELS` names. The `bless` clip (`skate_poses`, 0.6 s,
  `Match.BLESS_TIME`) raises the stick high toward the teammate and back. The effects are view pieces:
  `scripts/view/shield_fx.gd` (the gold bubble on a shielded skater), `cleric_fx.gd` (her faint 4 m silence ring and
  the blessing's beam) and `guided_trail.gd` (the golden ribbon behind a guided puck, a PuckView child); the armed
  shot's gold glow on her blade (#198) is `charge_fx.gd`'s, as the Ranger's green one. No new sound
  files: the smite's bell, the Sorcerer's pull and the receive's tap, pitched. Pictures: `scene_shot.gd -- <out>
  --look=realm_cleric --cells=bless_raise,bless_up,bless_back,shielded --cols=4`, and in a match `match_shot.gd --
  <out> --moment=guided [--after=0.25]` (`guided.json`, `guided_net.json`) or `--moment=shield` (`shield.json`). Rules,
  numbers and bots: `docs/DESIGN.md`, "The Cleric's holy shield, guided shot and silence", and `docs/classes/cleric.md`.
- **The Monk** (#173, the owner: "Monk: Active - A flurry of poke checks in a 180 degree arc in front of him ... With
  puck - Significant speed boost for 2 seconds. Passive - better range and accuracy when trying to tip a shot-pass on
  the net"): `realm_monk` (1.85 m) and `greenskins_monk` (2.0 m) are Meshy's rigged models of the concept
  (`docs/concept/monk.jpg`, look 1; `assets/characters/*_monk_anims.glb`, textures cut to 1024 px), team colour on
  the Realm's sash and tabard and the orc's robe (`team_shade.py`). Their staff-sticks (`assets/sticks/*_monk_stick_meshy.glb`)
  are stood up by `tools/skaters/prep_monk_stick.py` (background Blender, `--preview`; Meshy made them at a slant).
  The `flurry` clip (`skate_poses`, 0.6 s, one hand on the stick: the blade where `Match.flurry_at` puts the sim's)
  is baked at 60 fps (a `CLIPS` entry's fourth item; the others 30) so its 20-a-second jabs show; `skater_check`
  measures the drawn blade against the sim's (`FLURRY` line). The effects: `scripts/view/monk_fx.gd` (the blade's
  trail, the half disc, the burst's wind, the tip's flash). Sounds the game has. Pictures: `scene_shot.gd -- <out>
  --look=realm_monk --cells=flurry@0.08,flurry@0.18,flurry@0.28,burst --cols=4`, and in a match `match_shot.gd --
  <out> --moment=flurry [--after=0.2] [--faction=greenskins]` (the player camera behind him; `flurry.json` from his
  side, `flurry_top.json` from above). Rules, numbers and bots: `docs/DESIGN.md`, "The Monk's flurry, burst and tips",
  and `docs/classes/monk.md`.
- **A modelled stick** (#27): concept art with `python tools/make_image.py` (Gemini, paid; three options to pick
  from in `docs/concept/`), then Meshy image-to-3D of the pick (smart topology, about 15 credits) saved in
  `assets/sticks/` (Godot ignores the folder), then name it for the look in `STICK_MODELS` in
  `tools/skaters/build_all.py` and rebuild the look. The build stands it on the `fb_stick` bone by itself: the top
  hand on the hilt's grip, the hockey blade bent to lie flat at that body's lie and sized to touch the ice where the
  built stick's heel does (its `STICKMODEL` line says how). The model must stand on its blade, Z up, with the blade
  bending toward +X, as Meshy makes it from a picture of the stick leaning across the frame. Both Barbarians carry
  the war-cleaver (`war_cleaver_meshy.glb`; the orc warlord since #325, Sean: "Barbarian on greenskins should have barbarian weapon"), the Rangers their bow-sticks (#122, fitted by `prep_bow_stick.py`, above),
  the Paladins their hammer-sticks (#123, `prep_paladin_stick.py`), the Sorcerers their staff-sticks (#126,
  `prep_sorcerer_stick.py`), the Druids theirs (#141, `prep_druid_stick.py`), the Clerics theirs (#175, `prep_cleric_stick.py`), the Rogues theirs (#174, `prep_rogue_stick.py`), the Monks theirs (#173,
  `prep_monk_stick.py`);
  the other skaters keep the built wooden stick with team-coloured tape. Cut a Meshy model's 2K texture to 1024 px
  (`shrink_glb_texture.py`) before committing it: the build keeps no more (`--tex 1024`) and the repo is public.
- **Pictures of a real match moment**: `$GODOT --headless --path . --script res://tools/match_shot.gd -- <out_dir>
  --moment=carry|shot|faceoff|swing|burst|pin|stick|replay|cut|roam|goalie|penguin [--seed=N] [--hand=left|right]` (`--hand`: team 0 shoots that side, the
  camera over that shoulder; faceoff: an end-zone line-up, add `--max=180`; cut: team 1's goalie out cutting the
  angle on a carrier, #105, with `cut.json` (side on) and `cut_top.json` (from above); roam: team 1's goalie out of
  its net reaching a loose puck, #106, with `roam.json` and `roam_top.json`; swing: a head
  coming off, with a close side camera `swing.json`; burst: a staged body check that explodes a Rogue, #75, with
  `burst.json`; blast: the barbarian's charged shot, #160, `--at=charge|hit --tier=explode|down`, with `blast.json`; pin: one that pins a Rogue to the boards, #76, with `pin.json`; stick: a stick check that knocks a
  Rogue's puck loose, #77, with `stick.json`; replay: a goal's replay at `--at` seconds from the goal, #89, with
  `replay.json`; goalie: a person in team 0's goal, `player.json` the goalie camera, #103; tracks: the skate tracks, #184,
  after a team 0 hockey stop, with `tracks.json` and `tracks_top.json`) exports the scene and three cameras; then
  `$BLENDER -b --factory-startup --python tools/rink/render_shot.py -- <out_dir>/match.glb <out_dir>/player.json
  player.png <out_dir>/end.json end.png`. Look at the PNGs. It also writes `net.json` / `own_net.json`: close-ups of
  each net and its goalie. Rink-only pictures: `python tools/rink/render_all.py`. Both take `--arena=tavern` for the
  tavern (its pictures: `docs/rink/tavern_*.png`) and `--arena=elven` for the elven galleries (`docs/rink/elven_*.png`).
- **The tavern's assets** (#51): `python tools/rink/tavern_assets.py [--props] [--patrons[=maid,bard]] [--crowd]`
  (background Blender; finds Spoken Realms through `--sr=` or `SPOKEN_REALMS`, else beside the repo): Spoken Realms
  props and the five Meshy ones in `assets/rink/tavern/src/` copied with smaller textures and decimated
  (`slim_prop.py`); 22 Spoken Realms characters made lean as patrons (`build_patron.py`: 3000 triangles, 512 px, eight
  clips; the maids' tray and the bard's lute are Meshy props skinned to a hand or the chest, with clips baked by IK);
  the crowd sheet (`render_crowd.py`). Then `--import` and the rink check, which checks every arena (the tavern keeps
  the player camera's aisle round the boards clear, 30-50 animated patrons).
- **The elven arena's assets** (#203): `python tools/rink/elven_assets.py [--props] [--patrons[=elf_m,ranger]]
  [--crowd]` (background Blender, nothing from Spoken Realms): the eight Meshy props in `assets/rink/elven/src/`
  (textures already 1024 px) copied with smaller textures and the many-placed ones decimated; five elves from
  `assets/characters` made lean (`build_patron.py --lantern=`: the hanging lantern's model held out in a "lantern" clip,
  the owner: "no hand held lantern" model bought); the crowd sheet (`render_crowd.py`, `<glb>@lantern:1,lantern:16` for
  the lantern bearers). The textures: `python tools/rink/make_rink_textures.py --only=elven_sky,elven_stone,elven_grass,
  elven_water,elven_fall,elven_glow`. Then `--import` and the rink check (its `elven` lines: the aisle, 30-50 animated
  elves, the stream under the boards, the broadcast camera's room).
- **Pictures of the menus and the HUD**: `$GODOT --headless --path . --script res://tools/ui_shot.gd -- <out_dir>
  [--size=1920x1080,1280x720] [--only=practice_hud]` (the cooldown icons, #165: `cd1`, `cd1_ready`, `cd2`, `cd4`,
  `cd_practice`, `cd_puck`; `--icons` also writes the sheet of every symbol, `icons.json`, drawn as `icons.png`) dumps each screen's layout (and lists text off the screen or on
  other text); `--stage [--arena=elven]` also writes the join screen's (or the compendium's, #284) 3D, `<scene>_stage.glb` and a camera a size, `<scene>_<size>_stage.json`
  (render them with `tools/rink/render_shot.py` to `<scene>_<size>_stage.png` and the next step puts the planks over it, #251);
  `python tools/ui_shot.py <out_dir>` draws them as PNGs (needs Pillow), or without Pillow
  `$BLENDER -b --factory-startup --python tools/ui_shot_blender.py -- <out_dir>`. UI pictures live in `docs/ui`.
- **The game for friends** (#350): the link to share is https://munkeemann.github.io/fantasy-hockey/play/ . A merge to
  master that changes the game becomes a release by itself (`.github/workflows/release.yml`: tests, builds, tries the
  installer, publishes `build-<N>`), and everybody's game then offers UPDATE. So master is what friends play: merge only
  what's checked. Nothing to upload by hand. An installer fix alone publishes nothing: `gh workflow run release.yml`, which is
  also how to try a failed one again. **When a change is something players notice, put a line `For players: <what's new, in
  their words>` in its commit message** (one line a thing; what the screen shows, no ticket talk): only those lines become
  "What's new" on the release and the page. What friends read (the page, the installer, the game's update words) never
  says GitHub, zip or build where it can be helped, and never claims more than is so: the installer isn't signed and
  Windows says so. Master's builds carry the match logs' webhook (#399) from the secret `FROSTBREAK_LOG_WEBHOOK`
  (Settings, Secrets and variables, Actions); without it they ask nobody and send nothing.
- **A Windows build here**: `python tools/build_win.py` (with `GODOT` set) writes `build/` (ignored by git):
  `build/frostbreak/`, `Frostbreak-windows-build-<N>.zip` and `frostbreak-build.json`. N is the commit count, baked in
  with the rules' fingerprint as `build_stamp.txt`; privacy checks run on every build. Test exported builds headless
  with a user arg, e.g. `Frostbreak.exe --headless -- --update-check`. `docs/DESIGN.md`, "Releases and updates".
- **Steam Deck build** (#237, as Slampipe's): `python tools/build_deck.py` writes `build/frostbreak-deck/` and
  `Frostbreak-steamdeck-build-<N>.tar.gz`, and adds it to `frostbreak-build.json`; the release workflow builds it too. Installing on the Deck: its README (`tools/build_readme_deck.txt`).
  On the Deck UPDATE installs and then asks to quit (QUIT TO FINISH): the game is started again from Steam. Try the
  Linux build headless in WSL (`./Frostbreak.x86_64 --headless -- --update-check`). `docs/DESIGN.md`, "Releases and
  updates".
- **Music and sound effects** (ElevenLabs, paid; tools adapted from Slampipe's): the Frostbreak Theme, the default
  (#250, the owner's own track: kept whole, "whole" in `make_music.py`'s TRACKS, looping back to
  `Audio.MUSIC_LOOP_AT`), and four soundtrack options
  (`tools/make_music.py` writes the raw track, `tools/loop_music.py` cuts the seamless loop the game plays) and four
  takes of every sound (`tools/make_sfx.py`), one per "sound set". The referee's whistle (#107) is free: `python
  tools/synth_whistle.py` synthesises its four raw takes, then `python tools/make_sfx.py --set=whistle:1,2,3,4`. In the game, Settings has Music 1-5, Sound set 1-4
  and the two volumes; `scripts/audio.gd` plays everything from the match's events. `docs/sound_board.html` (open it
  straight from the repo) plays the five tracks and every sound's four sets side by side. Free changes:
  `python tools/make_sfx.py --set=shot:3,1,2,4` (which take plays as which set), `--prep` (re-level). Paid:
  `--retake=shot:2` (a new take in set 2's place), `--more=...`. Raw takes and raw music stay in `src/` folders so
  re-cutting is free. Check with `tools/sound_check.gd` and `python tools/sfx_check.py`.
- **The skaters' voices** (#246, the owner: "make voices for each class. things like scoring a goal, taking a hit,
  stealing a puck, etc."; ElevenLabs text-to-speech, paid, about 6 credits a line): who speaks for each body and every
  word is `tools/voice_lines.json` (edit it there; [tags] say how, unspoken); `python tools/make_voices.py --dry`, then
  `--only=realm_monk[:goal]` makes what has no take or new words, `--retake=<line>` another take. Free: `--swap=<line>:<take>`,
  `--drop=<line>`, `--prep`. It writes `assets/audio/voices/<look>_<moment>_<n>.ogg` and `voices.json` (what there is, for
  the game and the design page); raw takes in its `src/`. `--stt` reads them back with speech-to-text (cheap) and lists
  garbled ones. Needs `BLENDER` (it encodes). In the game `scripts/voices.gd` speaks them from the match's events: one
  voice at a time, chances, priorities and rests at its top (`MOMENTS`, `REST`); Settings' Voices volume, 0 off. A new
  class: a `cast` entry per body, then `--import`; sound_check asks for every class's. The Sniper and the Dangler have
  none (they are being hidden). `docs/DESIGN.md`, "What the skaters say".
- **Balance, the suite** (#243): every class in every part of the game, each ability on against off, and 3v3 matches with a
  fitted ranking: `tools/balance_suite.py`, the drills in `tools/balance/` (contract: `kit.gd`), report and saved numbers in
  `docs/balance/`. Which command after which change: `docs/balance/README.md`.
- **Balance**: change numbers in `scripts/sim/` (class table `Skater.ROLES`, constants at the top of `match.gd`,
  `goalie.gd`, `bot.gd`), then run selfplay with a few seeds and compare with the baseline above. To see whether a
  class is stronger rather than just different (#78, the owner: "we want to make sure there's similar balance and the
  difference is playstyle rather than strength"), run `tools/balance_check.gd`. It plays the single-class teams against
  each other (HHH v MMM, HHH v LLL, MMM v LLL; H Barbarian, M Sniper, L Dangler: the last two hidden since #242, kept
  here as the plain medium and light), their one-of-each line-up (HML) against each, and
  every two-of-one-plus-one line-up (HHM ... LLM) against HML. Each pairing is played from both ends and with
  the factions both ways (until #254 only the Realm's Barbarian had the swing; now both do, and the factions are
  looks only). It prints the strength per match-up (wins, win share and goal difference with 95% intervals;
  LOPSIDED when the win-share interval lies wholly outside 40-60% or the goal-difference interval wholly beyond 1 goal
  a game, "leans" when an interval only misses 50% or 0), the style per class, the swing's edge and a `VERDICT` line,
  and writes `build/balance/*.json`. `--only=HHH,MMM` runs one match-up; also `--games=N`, `--seed=N`,
  `--factions=greenskins` or `realm`. The Ranger (#115, R): `RANGER`, four more
  match-ups in the default set (RRR v HHH, MMM, LLL, and HRL v HML: the Ranger in the Sniper's place), alone with
  `--set=ranger`; the style table has Ranger and Rogue columns (G in a line-up: today's usual one is HRG).
  Baseline (13 Dec, master with the poke button, the bigger rink and the swing; `--quick`, seed 1): strength even, no
  match-up lopsided, 3 lean (LLL beat MMM 70%, HML beat MMM 70%, HML beat HHM 60% by 1.6 goals a game). By line-up,
  LLL 60% down to MMM 33%. The swing's edge: +0 points [-18, +18]. Style: the classes differ on 14 of 20 stats. The
  Dangler has the most shots, pokes and steals, wins 72% of its faceoffs and is fastest. The Sniper scores the best share
  of its shots (31%), dekes most and never dashes. The Barbarian gives 3.8 knockdowns a game (the others 0.2-0.6) and is
  hardly ever knocked down. A quick run's intervals are wide (about +-20 points); use `--long` (50 games from each end)
  before deciding a tuning question.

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
  who worked on it runs `python tools/tickets.py used <n>` (and `--post` to put the numbers on the issue). Work counts toward the next commit made on its own branch (not commits that came in from other
  branches, and not merge commits: work that only led to a merge, such as reviewing, merging and resolving conflicts,
  is shown as shared work and counted toward no ticket; #25). Start Claude in the repo folder or the worktree it works
  in, and keep the local branch until it's measured (its GitHub copy goes with the merge, #132). Any `#N` (or "issue N") in a commit message counts as naming that
  ticket, so mention other tickets without it ("the updater ticket").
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

Godot 4.7.1 (the normal and the console build), git, Python 3 with Pillow, and Blender 5.2 only for building skaters
or rendering pictures. Set `GODOT` and `BLENDER` to the console Godot and `blender.exe`. An ElevenLabs key
(`ELEVENLABS_API_KEY`) is only needed to make new sounds. To work the way the owner does in every project, copy the
"How the owner works with Claude" section into your own `~/.claude/CLAUDE.md`.
