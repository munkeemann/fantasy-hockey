# Frostbreak (working title): design, first build

The user's pitch (12 Dec 2026): "a 3v3 fantasy hockey game in an arcade style. look to my slampipe game for
inspiration. instead of robots we're using the fantasy models from the D&D game. for shooting the puck, keep the same
LT for shot power and RS for aim. make them skate instead of run. the arena is a hockey rink."

## What carries over from Slampipe

- 3v3, couch first: the keyboard + mouse and every gamepad that joins each play one skater in third person (the screen
  splits), bots fill the other slots.
- Third-person camera over the shoulder of the skater's stick side (the right for a right shot, the left for a left one;
  #88), a crosshair in the middle of each view. No aim help in matches.
- One button shoots or passes, decided by where you aim (Slampipe's throw): **LT held = shot power, RS = aim**.
  Crosshair on something (a teammate, the ice) = the puck goes exactly through that point (a pass along the ice, or a
  shot at the net mouth you can see). Crosshair on open air = a real lifted shot along the crosshair at the held power.
  The power meter fills in 0.75 s then falls (bottom = fake), as in Slampipe.
- LT held without the puck calls for a pass; a pass arriving while LT is held is a one-timer (shot on arrival).
- Three classes with real differences (the user's Slampipe lesson: heavy slow + hard to knock over + hits hard,
  light fast + fragile, medium between with the best shot):
  - **heavy** (Bruiser): slow to get going, heavy momentum, hardest checks, hard to knock down.
  - **medium** (Sniper): the hardest, longest shot; shoulder check that knocks the puck loose.
  - **light** (Dangler): fastest, most stamina, the best poke check, spin-o-rama deke. Shoot pressed during the spin
    shoots out of it (the owner, #29: "he should be able to shoot the puck at the end if he presses the shoot button
    mid way"): the shot leaves on the tick the spin ends, where the crosshair points, with at least half power (a
    snap shot); still held at the end, the meter keeps filling and it goes on release. No fake inside the spin.
- Contact is a skill: a check's force = the hitter's speed along the line into the target (plus a lunge) less the
  target's speed away. Big hits send a skater sprawling and sliding across the ice; light ones bump.
  Checks and the Dangler's poke go where the left stick (WASD) points, straight ahead with the stick centred (the stick
  check, #77, where the right stick points); the crosshair
  aims only shots and passes (the owner, #12: "change the check and hit to be relative to the LS input, not the
  crosshairs"). The Bruiser's big hit (Dash without the puck) hits everyone close round it.
- Hit and poke check are two buttons (the owner, #54: "Make hitting a separate button from a poke check (I think it's
  currently called "steal")"). The **hit** (LB / E since #75; X / E before) is the body check below; with the puck X
  dekes. A
  hit that lands on the carrier still jars the puck loose (a knock-back or more, #75), but the puck is then anyone's.
  The **poke check** (RB until #77 put the stick check in its place; now only the Dangler's Dash) was for every class: a quick jab
  of the stick where the left stick points that takes the puck off a carrier in reach in front, without hitting
  him; the poker usually picks it up. Reach and wait between pokes: the Dangler 1.9 m / 0.9 s (and its Dash
  without the puck is the same poke, on its own cooldown), the Sniper and the Bruiser 1.5 m / 1.3 s. A carrier in a
  spin-o-rama, a deke or the Bruiser's power stride can't be poked; a missed poke stumbles like a missed hit.
  Events: a poke's `steal` has `by: "poke"`, a hit's `by: "hit"`; a hit that jarred the puck loose has `loose` on
  its `check`. Stats: `pokes` (pokes that took the puck), `jarred` (hits that knocked it loose), `steals` (both, as
  before). Bots poked a carrier whose puck was in reach in front of them (since #77 they stick check it), and hit when
  they come at him fast (3 m/s).
  Online the poke was INTENT's fourth press counter (hit, dash, ability, poke; online version 5; gone in version 7).
- **The body check** (#75, the owner: "change LB to body check. body checking someone can do nothing, cause them to
  stumble, knock them back, knock them to the ground, or even cause them to explode based on the difference size and
  the force of the impact. give advantage to heavier characters, so for example a light can never explode a heavy, and
  a heavy knocks down a light for an average impact."). LB / E (`Intent.body`): the lunge of the hit above, where the
  left stick points; with the puck LB does nothing (Claude's choice: the stick is busy). X / right mouse keeps the
  deke with the puck; without it, the stick check below (#77).
  - The impact (`Match.hit_closing`): the closing speed along the hit, the checker's own speed in full, the target's
    going away in full and its coming at the checker only half (`TARGET_SHARE`): sprinting into the lunge counts most.
    The score (`hit_score`): impact x (checker's weight / target's)^0.75 (`Skater.ROLES` weight 1.6 / 1.0 / 0.7: heavy
    on light x1.86, heavy on medium x1.42, medium on light x1.31, equal x1, light on medium x0.77, medium on heavy
    x0.70, light on heavy x0.54). A target in a spin-o-rama takes half, a Bruiser in a power stride with the puck 0.4.
  - The tiers (`hit_tier`, score thresholds, Claude's numbers): under 3 nothing (it bounces off: the checker comes
    away, the target hardly moves); 3 a stumble (slowed 0.6 s with a small wobble, keeps the puck); 6 knocked back
    (pushed away, slowed 0.8 s with a big wobble, the puck jarred loose: a steal "by" the hit); 11 knocked down (as
    before, the puck jarred loose); 20 explodes. The hard cap: a checker smaller than its target (`Skater.size`:
    light 0, medium 1, heavy 2) never explodes it, at most a knockdown, whatever the force ("a light can never explode
    a heavy"; Claude extended it to every smaller-on-bigger pair). The Bruiser's hip check (Dash) uses the same tiers,
    at most a knockdown.
  - Calibrated on bot matches (20 games each on seeds 100 and 200, with these bots): the median body check landed in
    play closes at 7.3 / 7.8 m/s (`HIT_MEDIAN` 7.5; p10 2.5-3.3, p25 4.8-5.7, p75 9.3-9.6, p90 11.1-11.2, max 15.6),
    leaving out the centres' clinch in the 1.5 s after a puck drop (median 4.7). At the median hit: a heavy floors a
    light (score 13.9), equal sizes knock each other back (7.5), a heavy knocks back a medium and a medium a light,
    and a smaller skater only stumbles a bigger one. A knockdown between equals needs 11 m/s (about one hit in ten);
    an explode between equals 20 m/s, only a full sprint into a skater charging back at it (never in those 40
    games); a heavy explodes a light from 10.8 m/s.
  - The explode: a cartoon burst, no gore. The target is gone (`Skater.State.EXPLODED`, out of play like a headless
    skater: no pickups, nothing bumps it, bots count it out), a puff of snow balloons where it stood and bits of its
    kit (the stick in two, the blade, gloves, skates, a scrap of uniform in its team colour) fly off along the hit,
    bounce and lie on the ice, all shrinking away before it respawns at centre ice 1 s later (`BURST_TIME`,
    `_respawn`, shared with the head-off). The puck squirts on along the hit. The HUD says BOOM! in the checker's team
    colour with a camera kick; the sounds are the game's own (the check's crack and thud, a second deeper thud, the
    crowd's gasp and a cheer). A knockdown still says BIG HIT!; a stumble or a knock-back rocks the body
    (`Skater.wobble`, the view tilts it back and forth).
  - Events: the `check` event carries `tier` (nothing / stumble / back / down / explode), `closing` and `by` ("body"
    or "hip"); an explode also sends `burst`. Stats: `bounces`, `stumbles`, `knockbacks`, `knockdowns`, `explodes`
    (and `checks`, all of them). Picture: `tools/match_shot.gd -- <out> --moment=burst` (`docs/match/burst_*.jpg`).
  - Bots body check only when they expect a knock-back or more (`Bot.expected_tier`, from their lunge and the
    target's speed): a light never hits a bigger skater coming at it head-on; a Bruiser goes after a Dangler carrier
    sooner (it counts as nearer when choosing whom to press), from further and slower, and hits a Dangler racing it
    to a loose puck when it expects to floor it.
  - Online: LB is INTENT's fifth press counter (hit, dash, ability, poke, body; online version 6).
- **Pinned to the boards** (#76, the owner: "body checking someone into the boards ties them up, again giving
  advantage to heaver players."). A check that would stumble, knock back or knock down its target pins it instead when
  the target's middle is within 1.4 m of the boards (`PIN_NEAR`) and the hit drives it into them (within 60 degrees of
  straight in, `PIN_DOT`; `Match.pins`). Pinned (`Skater.State.PINNED`): carried the last bit into the boards, facing
  them, held there leaning in and shaking; it can't skate or play the puck. How long: 0.155 s a point of the check's
  score over 1 (`pin_time`; the score already weighs size and force), at most 2.5 s, and under 0.25 s no pin. At the
  median hit: a heavy pins a light 2.0 s, equal sizes 1.0 s, a light a heavy 0.47 s (a blink); a light's weak check on
  a heavy (a bounce) pins nothing. Claude's numbers. An explode still explodes. A puck on its stick squirts away along
  the boards at 6 m/s the way the hit was going along them, anyone's; the checker bounces off, free to skate away (and
  often wins the puck). The HUD says PINNED! in the checker's colour; the sounds: the check's crack, then the boards
  taking the body (the boards' thud, deep).
  - Events: the `check` event says `tier` "pin", with `pin` (seconds) and `would` (the tier it would have been in open
    ice); a `pin` event follows. Stats: `pins` (and `checks`, `jarred` when it had the puck; not counted as a
    knockdown).
  - Bots: a Bruiser pressing a carrier along the boards comes at him from the ice side (and so drives him into them),
    and any bot body checks a carrier when it expects to pin him 0.8 s or more (`Bot.expected_pin`, `PIN_WANT`).
  - Picture: `tools/match_shot.gd -- <out> --moment=pin` (`docs/match/pin_close.jpg`).
- **The stick check** (#77, the owner: "X becomes stick check. when you click x, use RS input to move the stick in that
  direction. making contact with the puck will knock it loose."). X / right mouse without the puck (with it, the deke
  as before); RB is free (Sean's poke check, #54, gave way to it; the Dangler's Dash keeps its poke).
  - The aim: the right stick, relative to the skater, as the left stick aims directional passes (#70): up is the way
    it faces, right its right, down behind it; centred, straight ahead (`Match.stick_aim`). Pushed half way or more
    as X goes down (`RS_FIRM`), it goes at once; else it waits up to 0.12 s (`STICK_WINDOW`) for a flick of the
    stick and goes the moment it comes, or straight ahead (the stick's way, if pushed a little) when the window is up.
    The keyboard's right stick is a flick of the mouse (`Controls.right_stick`: 4 px a tick wakes it, 16 px is all the
    way, half of it kept to the next tick). From the press to the end of the move the right stick and the mouse don't
    turn the camera (`Controls.aim_hold`, set by Game from the skater, and from the press for an online client).
  - The move (`Skater.State.STICK`, 0.32 s, `STICK_TIME`): the blade goes from where it is, straight the stick's way,
    until it is the poke's reach from the skater's middle (the Dangler 1.9 m, the Sniper and the Bruiser 1.5 m;
    `Match.sweep_at`), fast then slowing, over 0.2 s (`STICK_SWEEP`). Each tick its path that tick is checked against
    the puck (`Match._sticks`): within 0.3 m of it (`STICK_R`), on the ice (not lifted past the stick), loose or on an
    opponent's stick (not a goalie's), the puck pops away along the push at 7 m/s (`STICK_POP`). The checker can't take
    it for 0.4 s (`STICK_NO_PICK`): it knocks the puck loose, it doesn't win it; the carrier loses it as to a hit
    (`_knock_loose`). Bodies: nothing (no hit, no slowing). Again after the poke's wait (the Dangler 0.9 s, the others
    1.3 s); a miss stumbles 0.35 s, like a missed check. Claude's numbers.
  - The view plays the poke's jab, the body turned part way (60%, at most 75 degrees) toward the stick's way; the
    sound is the jab's whoosh, and the steal's clack (lighter) when it knocks a loose puck on. The HUD says KNOCKED
    LOOSE! for a carrier's puck.
  - Events: `stick` as it starts (`dir`), `stick_hit` when the blade touches the puck (`from`: the carrier or -1,
    `pos`, `vel`), and for a carrier's puck a `steal` with `by: "stick"` (the checker didn't take it: a steal here is
    a puck lost). Stats: `sticks` (stick checks), `stick_loose` (a carrier's puck knocked loose; counted in `steals`
    too), `stick_touch` (a loose puck knocked on).
  - Bots stick check a carrier whose puck will be in reach a tenth of a second from now (`Bot._stick_reaches`), aimed
    at it as a person would push the stick (`Bot._rs_at`), where they used to poke.
  - Online: the right stick rides in INTENT every tick (two signed bytes, x and y); the poke's press counter is gone
    (check, dash, ability, body; online version 7).
  - Picture: `tools/match_shot.gd -- <out> --moment=stick` (`docs/match/stick_close.jpg`: the Sniper's blade out at
    the goblin's puck, the puck popping away).
- Pure GDScript sim (no physics engine): deterministic, runs headless, bots play full matches in tests.

## What's new for hockey

- **Skating, not running.** Momentum on ice: speed builds stride by stride (each push is a pulse, the view's legs
  follow the same phase), gliding keeps speed with little friction, turns carve (the faster you go, the wider the
  turn; a tight turn at speed costs speed and does crossovers), and B / Ctrl is a **hockey stop** (spray of snow,
  stops in about 0.6 s; a heavy takes longer). RT / Shift is a sprint (harder strides, uses stamina).
- **The deke** (X / E with the puck; #42, the owner: "Look at how dekes work in the nhl with respect to angle and
  distance. Then replicate that in this game. It feels like the angle and distance are too low"). An NHL deke is a
  jog to the side with the shoulders square up the ice: the path cuts out at about 35-45 degrees, the skater ends up
  some 1.5-2 m over and carries on the way it was going, the puck pulled across and out wide on the blade (no one
  has published measured numbers; these are worked out from rink and body sizes and coaching descriptions: "go
  wide", "use the backhand for reach", "keep it in front"). The game's deke: the path cuts out at 40 degrees toward
  the side the left stick points (away from the stick side when it's centred) and comes back straight over the last
  40% of the move, 0.38 s in all, with 5% more speed; the body stays square and the skater keeps its hand (#44): the
  puck goes out on the blade toward the move and back, 0.5 m wide on the forehand, or across the body to 0.15 m past
  its middle on the backhand (as far as these short-armed skaters carry the stick with both hands on), and can't be
  poked away during the move. At full speed that is 1.6 m over for
  the Bruiser, 1.8 m for the Sniper, 1.9 m for the Dangler (`tools/skate_check.gd` prints it). It was 25 degrees and
  1.1 m in 0.28 s, then a slow drift while the skater carved back. Numbers: `DEKE_*` at the top of `match.gd`;
  `docs/skaters/deke_path.png` shows the old and new path from above.
- **The rink.** NHL proportions, 67.5 x 29.25 m, 9.6 m round corners, boards and glass all round (the puck and
  the skaters bounce off them), goal lines 4.5 m in from each end. No offside, no icing (arcade).
  Its size is one number (#56, the owner: "The rink seems a bit small compared to the skater's speed. I like the
  speed, but maybe scale up the whole rink by around 10% or 15%" / "We can continue to refine this as development
  continues"): `Rink.SCALE` in `scripts/sim/rink.gd`, 1.125 (Claude's pick, between 10 and 15%), times the first
  build's 60 x 26 m. It scales the length, width, corners, blue lines, goal lines, faceoff circles and dots and
  everything placed from them: faceoff line-ups, the shooting drill's spot, bots' places on the ice (not their shooting
  range: the net didn't grow), the broadcast camera, the arena (boards, glass, stands, banners, braziers, towers) and
  the ice texture (`python tools/rink/make_rink_textures.py --only=ice` after a change). The nets, creases, goalies and
  skaters keep their size. Nothing in the views hard-codes the rink's size, so another arena round the same rink (the
  tavern, #51) picks it up from `Rink`.
  The markings follow the NHL's (#56, the owner: "Fill in the red dots fully, and make the separation of the inner
  hash marks closer together", with https://www.thefaceoff.net/history-of-the-rink as the reference): the faceoff
  dots are solid red; the L marks round each end-zone dot have their 4 ft legs along the rink, 18 in apart either
  side of the dot (they were turned across the rink, 1.2 m apart), and the hash marks outside the circles are 5 ft 7 in
  apart, as in the NHL since 2014-15 (they were 3 ft). Their layout grows with SCALE; line widths don't.
  `docs/rink/top.jpg` and `docs/rink/circle.jpg` show them.
- **Arenas** (#51). The same rink stands in one of two arenas: the castle (a frozen courtyard in a mountain fortress,
  the first one and the default) or the tavern, the Rowdy Alehouse (the owner: "Next, let's make a new arena. this is
  a rink in the middle of a giant tavern with two levels. in the background are bars, patrons, tables, etc."): a
  timber hall with a gallery on three sides, tables, bars, barrels, lanterns, 50 animated patrons and a painted crowd
  (`docs/rink/README.md`). The arena is a setting, not part of the sim: Settings' Arena row (Castle, Tavern) or the
  join screen's ARENA button picks it, `Game.build_arena` swaps the view behind the menus (a match on keeps its own
  until the next), and online the host's arena reaches the clients with LOBBY and START (an optional key: the online
  version didn't change for it). Both arenas keep a clear aisle 3.2 m wide round the boards, where the player camera
  may swing out. The settings rows sit 4 px apart (8 before) so the Arena row fits the smallest window.
- **Goalies.** Each team has an AI goalie (a big creature in the crease): it slides to stay between the puck and the
  net, at a limited speed, so the way to score is to move the puck: cross-ice passes, one-timers, corners. Shots hit
  its body and rebound. Not playable in the first build.
  It catches high or soft shots and covers a slow loose puck in front of its net (#7, the owner: "the goalie should
  try to cover the puck if they stop it and it is slow enough to be within reach"): under 2.5 m/s, within about 3 m
  of the goal line's middle, it goes for one up to 1.9 m away and drops on it within 1.1 m. Numbers chosen by Claude.
  A catch or a cover blows the whistle and leads to a faceoff in its zone (#28, below); it never passes the puck out.
- **Fantasy teams.** Two factions, each with a look per class and a goalie (Spoken Realms' Meshy models):
  - Realm: heavy barbarian, medium fighter, light rogue, goalie armoured guard.
  - Greenskins: heavy orc warlord, medium orc, light goblin, goalie troll.
  Each team also wears its colour (a ring on the ice under each skater, the stick, name tags).
  No team-coloured gloves or shoulder pads (#49, the owner: "players now have these weird colored blobs on them and
  idk why they're there. if anything, color should be shading on the uniforms, not blobs. please get rid of them."):
  skaters hold the stick in their own hands; goalies keep a catching glove and a blocker in the pad colour.
- **Match.** Faceoff at centre ice to start and after every goal (the puck drops, first stick to it wins).
  After a goalie catches or covers the puck (#28, the owner: "I want to add faceoffs that happen when one of these
  things happen. A goal is scored, the goalie catches the puck, or the goalie covers the puck after a rebound."): the
  whistle, play stops for 1 s (the clock too), then a faceoff at the end-zone dot in that goalie's zone on the side of
  the net the puck was frozen on. The centres take the draw; each team has a winger on the boards side of the circle;
  the defending team's other winger stands in the slot, the attacking team's back at the point (choices by Claude).
  Pictures: `docs/match/faceoff_end_*.jpg`.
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

### A wider net and goalies that fill it (issue #102)

Sean: "it seems like the size of the goal and the size of the goalie are not right. Also I think the greenskin team
goalie is significantly larger than the realm goalie. The net should extend to about 6 inches from the edge of the
goal crease. The height of the goal seems okay." With an NHL goalie's photo and the NHL net's dimensions, and "Don't
worry about using the exact dimensions since I think our rink size was increased to be larger than regulation
anyway." He picked "meet in the middle" of three options:

- The net is **3.0 m** wide (`Rink.NET_W`, 2.35 before), still 1.55 m tall. The crease takes the NHL's shape: straight
  sides 15 cm (about 6 in) outside each post (`Rink.CREASE_SIDE`, 1.65 m from the middle) up to the arc of 2.35 m, so
  it is 3.3 m across instead of 4.7 m (the ice texture, `layout.json` and rink_check follow).
- Both goalies are built one height, **2.05 m** (`GOALIE_H` in `tools/skaters/build_all.py`; the knight was 2.3, the
  troll 2.55): the head about 1.2 times the crossbar, as in the photo. The pads are wider (`PAD_W` 0.55), the glove
  and blocker bigger, the stance and the butterfly wider (`skate_poses.py`).
- Measured straight on (`tools/skaters/goalie_cover.py`; picture `docs/match/goalie_net_before_after.png`):

| open share of the 3.0 m net | standing | butterfly | head |
|---|---|---|---|
| knight before (2.3 m, in the 2.35 m net) | 57% | 57% | 1.35 x the bar |
| troll before (2.55 m, in the 2.35 m net) | 49% | 38% | 1.48 x the bar |
| knight now | 57% | 61% | 1.20 x the bar |
| troll now | 54% | 56% | 1.19 x the bar |

  The two now differ by 3-5 points (8-19 before). The sim's box (BODY_W 0.72 x 1.86 standing, FLY_W 0.93 x 1.2 in the
  butterfly) leaves 52% open standing and 52% in the butterfly (NHL 55 / 51).
- Play: a wider net is, to the goalie, every shooter standing closer. With the old goalie moves the bots scored on
  85% of their shots (save % 10-16), nearly all hard ones just inside a post from 4-8 m. So the goalie slides and
  reaches 3.0 / 2.35 times faster and further (`Goalie.NET_GREW`), plays 1.45 times further out from its goal line
  (`OUT_MORE`, cutting the angle as NHL goalies do at the top of the crease), and the bots aim the same share of the
  way to the post (0.28 m inside it, not 0.22). 20 games on seeds 100 / 200 (the 2.35 m net in brackets): save % 78.4 /
  78.8 (74.2 / 79.9), goals a game 5.7 / 5.2 (6.0 / 5.2), passes caught 95 / 97%. Claude's tuning; the owner can
  overrule.

## Controls (first build)

| | Gamepad | Keyboard + mouse |
|---|---|---|
| Skate | Left stick (camera-relative) | WASD |
| Aim / camera | Right stick | Mouse |
| Shoot / pass (hold for power) | LT | Left mouse or Q |
| Sprint | RT | Shift |
| Body check (no puck; where the left stick points; #75) | LB | E |
| Stick check (no puck; where the right stick points; #77) / deke (with the puck) | X (+ right stick) | Right mouse (+ a flick of the mouse) |
| Hockey stop | B | Ctrl or C |
| Dash: the class's quick move (spin-o-rama / poke check, dash, hip check / power stride) | A | Space |
| Class ability (the character's own fantasy move; see "Class abilities") | Y | V |
| Quick turn (camera swings round 180 degrees) | R3 (right stick click) | R or middle mouse |
| Puck cam on / off (the camera follows the puck) | L3 (left stick click) | F |
| Pause | Start (or Back, except in practice) | Esc |
| Puck back, practice only (#85): the puck onto your stick wherever you are | Back (Select) | G |

**Dash, class ability, puck cam** (#62, the owner: "next up i want to remove focus on puck from Y, keep it on L3. and
rename what is currently on A to "Dash", since that's what they are for the most part. "Class ability" will go to Y and
be more like a fantasy ability."). A / Space is called Dash wherever a player reads it (the controls on the pause card
and the practice strip, the docs); in the code it is still `Intent.special` / `special_cd`. Y / V is the class
ability: each character's own (`Skater.ABILITIES`, by look), and Y does nothing in a match for a skater without one.
On the join screen Y still swaps the factions. The puck cam is L3 / F only. Claude's choices: V on the keyboard (free,
between C and Space, melee in many shooters; the check tickets' buttons X / E and RB / right mouse stay
untouched; #77 left RB free); the practice strip shows the ability's row, named for it, only for a skater that has one. Online, INTENT
carries the ability press as a third counter, like the check and the dash (online version 4).

**Shooting modes** (#33, the owner: "Make a developer section in settings. In there, make a setting to switch between
shooting modes. Then make a new one where holding LT slows down how quickly you aim with RS, which makes it easier to
make small adjustments"). Settings, DEVELOPER, Shooting mode:
- **Classic**: the right stick aims at the same speed whether LT is held or not.
- **Precision**: while LT is held (the meter filling, or calling for a pass or a one-timer), the right stick turns the
  camera at the "Precision aim speed" setting's share of its speed. The default is 40%, adjustable from 10% to 90%.
  The slow-down eases in and out over 0.08 s so the crosshair doesn't jolt.

The puck still goes exactly where the crosshair is in both modes. The mouse is the same in both; it is already as fine
as the hand. Each play log's start line names the mode and the speed, so a playtest can be read against them.

**Directional passing** (#52, the owner: "make a developer setting for directional passing. if the crosshairs are not
aimed at the goal and there is input on LS, make the puck travel in the LS direction."). Settings, DEVELOPER,
Directional passing, Off (the default) or On, saved like the others. With it on, when a person lets go of LT with the
puck:
- **Crosshair on the goal**: a shot exactly where the crosshair is, as always. The exact-crosshair rule doesn't change.
- **Crosshair anywhere else, left stick pushed past its deadzone**: the puck slides along the ice exactly the way the
  stick points relative to the skater (#70, the owner: "i want it to go in the direction of LS exactly, relative to the
  character"): stick up is the way the skater faces as the puck leaves, right its right, and every angle in between.
  (Before #70 it was the stick's way relative to the camera. While LT is held the body turns to face the crosshair at
  `Skater.BODY_TURN`, so the two only differ in a quick release, while the body is still turning.) The match reads the
  raw stick back from the intent (`Match.left_stick`: `move` is the stick turned by the camera, whose heading is the
  crosshair ray's along the ice), so a client's releases go the same way on the host with no change online. The play
  log records the raw stick as `ls`. The speed is what the meter
  gives a pass (9 to 24 m/s, as a pass to a spot on the ice at that power). It's a pass, never lifted, and not "to"
  anyone in the logs.
- **Crosshair anywhere else, stick centred**: as with the setting off (through the crosshair).

Letting go of the stick and LT together (#67, the owner: "directional passing didn't work in practice mode"): the play
log of that session showed the stick held fully right while LT was held and back in the middle on the very tick the
puck left. A pad's stick springs back to the middle in a frame or two, faster than the trigger travels back past its
threshold, so a person letting go of both at once always released with the stick centred. Now a firm push (the stick at
least half way, `STICK_FIRM`) made while LT is held still steers the release for `STICK_GRACE` (0.2 s) after the stick
let go; the latest firm push wins (`Match.stick_way`). A push made only before LT was pressed doesn't count, nor one
let go longer ago, so centring the stick on purpose and then letting go still passes through the crosshair. The
release's `pass` event carries `stick: true` when it went the stick's way.

What counts as "aimed at the goal" is what the crosshair is on by `Aim.resolve`, the same test every release uses:
its kind "net", that is the ray meets a net (the mouth, the posts and bar, the cage) or a goalie's body before
anything else. Everything else gives way to the stick: a teammate (the words say "not aimed at the goal", so a
teammate under the crosshair is overridden too), an opponent, the ice, the boards and glass, and open air, even just
over the bar (a high shot held with the stick becomes a pass). `Match.stick_pass` decides it.

Claude's choices, for the owner to overrule: either net and either goalie count as "the goal" (that is Aim's "net", the
skater's own net included); a teammate under the crosshair gives way to the stick, as the words say (the owner may
prefer a pass to the teammate there); a one-timer is a release too, so it follows the same rule; the pass speed is the
meter's pass speed; the setting is per PC, so everyone on a couch plays with the same one; the 0.2 s grace after the
stick is let go (#67). In practice's Shooting drill the stick doesn't skate the shooter off the spot but still steers a
release (`Intent.stick`, #67), and the drill follows a pass like a shot (its arc, then everyone back on the spot) without
counting it as a shot; before, a pass there left the shooter on the spot without the puck. Bots never use it (they give a target, not a
crosshair). Online, every intent carries its person's setting to the host, whose match decides the release from it
(`scripts/net/net.gd`, online version 3), so a client with it on plays exactly as on the host. The Developer page says
under the rows what it does as set; the play log's start line says whether it was on. `--dir-pass` turns it on for one
run without saving (with `--quick`, say).

**Left or right hand** (#44, the owner: "Let players choose if they want to be left or right handed in the pregame
screen. And make the in game handedness reflect that."). On the join screen X (gamepad) or H (keyboard) switches the
side a person shoots from; their card says "Shoots: RIGHT" or "Shoots: LEFT" beside that button. Practice has the same
choice as a Shoots row under the Drill row (X / H work there too). The match gives that person's skater the side they
picked for the whole match (`Skater.stick_side`: the side the puck is carried on). A person who never picks shoots
their card's usual side, as before: the Bruiser and the Dangler right, the Sniper left; bots always do. The pick is kept per device (keyboard + mouse, each gamepad) in the settings file, so it holds between matches and
between runs, and online a client's pick travels to the host with its join (Claude's choices: X / H, as both are free
on the join screen and in practice; kept per device; the usual side until a person picks).

## Class abilities

The owner (#62): ""Class ability" will go to Y and be more like a fantasy ability. Let's start with the barbarian."
Y (V on the keyboard) is each character's own move, not the class's: `Skater.ABILITIES` maps a look to its ability,
and a skater without one does nothing on Y (the strip in practice shows the row, named for the ability, only for a
skater that has one). Only the barbarian (`realm_heavy`) has one so far; the orc warlord, the other Bruiser, will get
his own later.

**The barbarian's bat swing** (#63, the owner: "I want it's Y to take a slow, hard swing with it's stick like a
baseball bat. if it makes contact with an opponent, it removes their head and they respawn at center ice after one
second."). All numbers are Claude's (`Match.SWING_*`, `HEAD_TIME`, `RESPAWN_GAP`; the clip is `swing` in
`tools/skaters/skate_poses.py`, timed on the same numbers):
- 0 to 0.45 s, the wind-up: both hands up by the butt, the stick loaded back over his shoulder, the hips coiled. Slow
  and big on purpose, so everyone sees it coming and can get out of the way. He can still turn toward where the left
  stick points at 3 rad/s (`SWING_TURN`), then he's committed; he glides on, slowing 3 m/s every second.
- 0.45 to 0.65 s, the swing (`SWING_HIT` 0.2 s): the stick sweeps round level at about head height, from 93 degrees
  to his stick side to 93 degrees to the other side (`SWING_ARC` 1.62 rad; the clip measures +93 to -89), straight
  ahead at 0.55 s, its far end about 1.7 m out.
- 0.65 to 1.0 s, the follow-through, the stick wrapping over the other shoulder, and back to skating (`SWING_TIME` 1.0).
- 7 s from one swing's start to the next (`SWING_COOLDOWN`): rare enough to be an event, often enough to matter in a
  3-minute match.
- Contact: each tick of the swing, the part of the arc the stick went through that tick; an opponent skater whose
  middle it passed within 1.9 m (`SWING_REACH`, middle to middle: the stick's 1.7 m plus a head; the arc widened by
  his body's width) loses his head. Never a teammate, never a goalie (Claude's choice: a headless goalie would hand
  over a goal), never one already down or headless; only in play.
- The puck: he can't swing while he has it (the swing needs the stick free; Y with the puck does nothing) and can't
  pick it up mid-swing (Claude's choice). A victim with the puck drops it where it was on his stick, still and loose.
- The victim: lies headless on the ice for 1 s (`HEAD_TIME`, `Skater.State.HEADLESS`), sliding as a knocked-down
  skater does, out of play (no pickups, nothing bumps into him, bots count him out), then respawns with his head back,
  standing still on the centre dot facing the net he attacks, or beside it on the red line (1.3 m apart,
  `RESPAWN_GAP`) when someone stands there, so two respawns never stack. Faceoffs, goals and the whistle reset him
  like anyone else.
- What you see and hear: his head flies up and away along the swing, tumbling, bounces once on the ice and shrinks
  away just before he's back, in a puff of snow at centre ice (cartoon: the neck is left bare, no blood;
  `skater_view.gd` `_head`). The HUD says HEAD OFF! in the swinger's team colour with a camera kick. Sounds are the
  game's own: the hockey stop's scrape low as he digs in, a big low whoosh as the stick comes round, the big check's
  crack and thud with the crowd's gasp and a cheer on a hit, a soft menu ping at the respawn.
- Bots: a barbarian bot with the swing ready swings now and then (a 25% chance a tick while lined up,
  `Bot.SWING_CHANCE`) at an opponent who has the puck or is within 3 m of it (`SWING_NEAR_PUCK`), when that opponent
  will be within reach in front of him 0.55 s from now (the wind-up plus half the swing, both skating on). Over 20
  games (seed 100): 3.2 swings and 1.7 heads off a game; 9.6 goals a game (9.1 before), shots and passing about the
  same, about a tenth fewer checks (he swings some of the times he'd have checked).
- Online: Y travels in INTENT as a third press counter (online version 4); the new states and `ability_cd` /
  `head_dir` go out in the snapshots like every other skater field, and the swing, head_off and respawn events like
  every other event.

## Practice drills

The owner (#35): "make a practice mode which is just shooting from a spot between the dots and you reset after each
shot. In the practice mode also show the arc of the shot". The practice screen has a Drill row above the class cards.
The choice is saved:
- **Free skate**: alone on the whole rink with the puck and both goalies, as before.
- **Shooting**: the skater stands with the puck on the spot between the two end-zone faceoff dots of the end it
  attacks (6 m out from the goal line), facing the net, with the goalie in it. Aiming and shooting work as usual;
  skating, sprint, checks, dekes, dashes and class abilities are off. A shot ends when it goes in, is saved, hits the boards, is
  picked up or stops. Then, 1 s later (1.6 s after a goal, for the banner), the shooter, the puck and the goalie are
  put back and the camera goes behind the shooter. The HUD shows the shots taken where the clock is, the score shows
  the goals, and a shot wide of the net says WIDE. The other skaters wait out of sight at the far end.
- **Checking** (#87, the owner: "make a practice scenario for testing. Put one enemy dummy against the boards so I can
  practice checking against the boards. have one skating top speed back and forth, up and down the rink in a line.
  have one dummy stationary near center ice."): the other team's three skaters stay on the ice as dummies
  (`scripts/sim/dummy_drill.gd`; Game calls its begin, before_step and after_step round `Match.step`). For a person
  attacking +z: the Sniper stands with its back against the right-hand side boards (+x) 5 m inside the blue line,
  facing centre ice; the Dangler sprints (its stamina kept full) along x = -45% of the half width, turning round
  toward the middle once 7 m short of the goal line (the turn carries it to about the goal line; 13.7 m/s on the
  straights); the Bruiser stands 3 m past the red line, facing the person. The person starts on their own blue line
  with the puck. Dummies get only a skating intent (to their place, or along the lap) and `no_pick` every tick: no
  checks, pokes, dashes or pickups. To the sim they are ordinary skaters, so any check lands on them (the body check, #75; the stick
  check, #77); a shove moves a standing dummy and it skates back, a body check into the boards pins the boards dummy
  (#76), a knockdown slides one, a burst sends it to centre ice, and once free it returns (the lap dummy to its line). The
  HUD's clock reads CHECKING; name tags say Dummy. The play log's start line names the drill and the end line carries
  `dummies` {ids, knockdowns, pins, turns}. Places and speeds are Claude's picks, constants at the top of the file.
- **Puck back** (#85, the owner: "in practice tool, pressing select brings the puck back to you"): in every drill,
  Back on the gamepad (Select) or G on the keyboard puts the puck on the person's stick where they stand
  (`Intent.fetch`, `Match.fetch_puck`, the `fetch` event): out of a goalie's glove (the whistle is off), the net (the
  goal's pause is cut short), another stick or loose anywhere; play goes on at once. Back no longer pauses in practice
  (`Controls.back_pauses`, set by Game); Start and Esc do. In a match the sim ignores the press and Back pauses as before.
- **The arc**: in both drills each shot's path is drawn once the puck has flown: a thin gold tube from the blade to
  where the shot ended, with its shadow on the ice, so how high it flew reads from any camera. The newest arc is
  bright and the two before it fade. Arcs are only drawn after the shot, never as a preview while aiming: the game
  gives no aim help.
- **The controls** (#57, the owner: "List buttons actions during practice mode along the left and right side of the
  screen instead of along the bottom. That space is currently over flowing and hard to read."): two columns down the
  screen's edges, centred up and down, one action a line (its button, then its name), in the HUD's panel style. Left:
  moving and the stick (skate, sprint, hockey stop, shoot / pass, aim, and practice's puck back, #85); right: the moves and the camera (body check,
  stick check / deke, dash, the class ability, quick turn, puck cam, pause; #75 put the body check first). They show the keyboard's or the gamepad's buttons, whichever the person plays
  practice with. Pictures: `docs/ui/practice_controls_1920x1080.png`, `_1280x720.png` (before: `_before_1920x1080.png`).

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
