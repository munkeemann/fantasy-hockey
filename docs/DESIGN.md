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

## The net (issue #11)

The owner: "make the goal larger. look to typical dimensions of NHL nets and goalies with pads relative to the
character models in our game. The goal should be larger, with approximately the same ratio of open net."

Our goalies stand about 1.28 times an NHL goalie (dark knight 2.3 m, troll 2.55 m, against 1.9 m), so the net is the
NHL's times 1.28: **2.35 x 1.55 m** inside the posts and under the bar (NHL 6 x 4 ft, 1.83 x 1.22 m; it was 2.2 x
1.3), **1.3 m deep** (NHL 40 in at the base; was 1.15) and a **2.35 m crease** (NHL: as wide as the net; was 2.0).

"Open" is the share of the mouth a goalie standing on its goal line leaves uncovered, seen straight on, before it
reaches (goalie.gd's box: a rectangle, half width x height, centred on the goalie):

| | standing | butterfly |
|---|---|---|
| NHL: 1.9 m goalie in 11 in pads, box 0.41 x 1.4 m / 0.55 x 1.0 m, in 1.83 x 1.22 m | 55% | 51% |
| before: box 0.47 x 1.5 / 0.66 x 0.95, in 2.2 x 1.3 | 57% | 56% |
| the bigger net with the old box | 61% | 66% |
| the goalies as drawn, averaged: box 0.53 x 1.7 / 0.70 x 1.2, in 2.35 x 1.55 | 55% | 54% |
| now: box 0.54 x 1.7 / 0.73 x 1.2, in 2.35 x 1.55 | 54% | 52% |
| the goalies as drawn (knight / troll), before | 57% / 49% | 48% / 30% |
| the goalies as drawn (knight / troll), now | 57% / 50% | 58% / 39% |

- The NHL box: standing, the pads in an inverted V (about 0.85 m across at the ice, 0.6 m at the knees), the glove and
  blocker out at the hips (about 1.1 m across), the chest 0.7 m: 0.82 m across on average over the net's height. In
  the butterfly the pads flare about 1.45 m along the ice, knees and thighs 0.6 m, then chest, glove and blocker about
  1.0 m across up to the shoulders at 1.0 m: 1.1 m2, a box 1.1 m wide and 1.0 m tall.
- Ours as built: the two goalies measured straight on in their goalie_stance and goalie_butterfly clips (background
  Blender, every triangle of the body and the gear), each turned into a box that covers as much as they do below its
  top, the two averaged (one box for both: the troll fills more of it, the knight less), then 1 to 3 cm wider (below).
  The old box was smaller
  than the goalies as drawn, most of all in the butterfly (the troll's pads reach 1.07 m either side on the ice, the
  box 0.66 m), so shots went through drawn pads.
- What follows the net: the net model and the painted crease (from Rink), the goalie's post-hugging and side-to-side
  range (Rink.NET_W), its slide speed and reach (grown with the net's width, x1.07), the bots' corner and high spots
  (the same distance inside the posts and under the bar as before) and their angle filter. `tests/sim_tests.gd`
  checks the box leaves the NHL's share open (within 5 points).
- Scoring (bot matches, 6 games a seed, seeds 3/4/5): before 4.5/3.7/3.8 goals a game (14/12/12% of shots). With
  the averaged box 6.7/6.5/7.2 (23/23/24%): the share left open hardly moved, but the bots shoot at the corners just
  past the goalie's box, so a few centimetres more corner count for a lot (the bigger net with the old goalie, seed 3:
  12.7 goals a game, 44%). So the box is 1 to 3 cm wider than the average (BODY_W 0.54, FLY_W 0.73: still inside the
  two goalies as drawn, and open 54% / 52%, nearer the NHL's 55% / 51%): 5.5/5.3/5.0 goals (20%), near the 12 Dec
  baseline of about 5 (Claude's choice, the owner can overrule). Passes caught went from about 93% to 85-87%; any
  wider box (0.54-0.55 standing, 0.70-0.73 butterfly) lands at 85-93%, noisy from seed to seed, so watch it in play.

## Controls (first build)

| | Gamepad | Keyboard + mouse |
|---|---|---|
| Skate | Left stick (camera-relative) | WASD |
| Aim / camera | Right stick | Mouse |
| Shoot / pass (hold for power) | LT | Left mouse or Q |
| Sprint | RT | Shift |
| Check (no puck) / deke (with puck) | X or RB | Right mouse or E |
| Hockey stop | B | Ctrl or C |
| Spin-o-rama / poke check (class move) | A | Space |
| Quick turn (camera swings round 180 degrees) | R3 (right stick click) | R or middle mouse |
| Puck cam on / off (the camera follows the puck) | L3 (left stick click) | F |
| Pause | Start | Esc |

## Not in the first build

Online play, replays, set plays, playable goalies, more factions. (Sound and music came in on 12 Dec: four soundtrack
options and four takes of every sound, picked in Settings; see `docs/sound_board.html`.)
