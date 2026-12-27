# Frostbreak: measured history

Moved out of `CLAUDE.md` (#397): every bot-match baseline and measurement written there from 12 to 18 Dec 2026,
oldest first, as they were written. The latest paragraph is the one to compare a gameplay change with. Add a
new measurement at the end, with its date, the ticket, the seeds and the numbers before it in brackets.

## Bot-match baselines and measurements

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
Dekes worth doing (#390: the wider sweep, `Match._deke_beat`, bots deke from 2.9 m), 18 Dec, 20 games on seed 100, master in
brackets: goals a game 7.5 (6.0), save % 67.4 (71.7), dekes 51 a game (35), a second after a deke past the defender with the
puck 43% (35%) and lost it 9% (20%), steals 121 (197), knockdowns 75 (133), stick and body checks 244 (417): a deke now shuts
the defenders ahead out of checking for 0.7 s, so there are fewer checks and more goals; `DEKE_BEAT` / `DEKE_SOLD` are the
knobs if that is too much. Seed 3, 6 games: 8.3 goals, save % 64.8, problems 0. One on one (`tools/deke_drill.gd`, 200 tries,
the slot with the puck): deke 56% / 54% at Normal / Expert (50% / 42%), going wide 100% (100%), 0.2 s slower.

26 December, before launch (ticket 556), `--games=6`, seeds 3 / 4 / 5: 6.5 / 6.8 / 7.3 goals a game, 31.0 / 30.5 / 29.2 shots,
save % 70.0 / 68.5 / 66.4 (68% together; the target is about 75%). Class by class: `docs/balance/README.md`.

## Class balance (`balance_check.gd`) baseline

From "Balance" under Pipelines (`docs/manual/pipelines.md`):

Baseline (13 Dec, master with the poke button, the bigger rink and the swing; `--quick`, seed 1): strength even, no
match-up lopsided, 3 lean (LLL beat MMM 70%, HML beat MMM 70%, HML beat HHM 60% by 1.6 goals a game). By line-up,
LLL 60% down to MMM 33%. The swing's edge: +0 points [-18, +18]. Style: the classes differ on 14 of 20 stats. The
Dangler has the most shots, pokes and steals, wins 72% of its faceoffs and is fastest. The Sniper scores the best share
of its shots (31%), dekes most and never dashes. The Barbarian gives 3.8 knockdowns a game (the others 0.2-0.6) and is
hardly ever knocked down. A quick run's intervals are wide (about +-20 points); use `--long` (50 games from each end)
before deciding a tuning question.

## The working rules as written before #397

`CLAUDE.md`, "How the owner works with Claude", is the current version (shortened, the same rules). This is the
full earlier wording, with the quotes and the reasons behind each rule.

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
