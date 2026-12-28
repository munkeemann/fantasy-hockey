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
  Crosshair on something (the net, a teammate, the ice) = the puck goes exactly through that point at shot speed.
  Crosshair on open air = a real lifted shot along the crosshair at the held power. The power meter fills in 0.75 s
  then falls (bottom = fake), as in Slampipe. Since #86 LT only shoots; passes are A's (below, "Pass on A").
- A / Space with the puck passes along the ice the way the left stick points relative to the skater (#86); held
  without it, the skater drops to one knee to block shots (#154, "The block" below). LT held without it as a pass or
  shot arrives is a one-timer (#375; bots time a let-go, #348: "The one-timer's timing").
- Classes of three weights with real differences (the user's Slampipe lesson: heavy slow + hard to knock over + hits hard,
  light fast + fragile, medium between with the best shot):
  - **heavy** (the Barbarian, called the Bruiser until #242; the Paladin): slow to get going, heavy momentum, hardest checks, hard to knock down.
  - **medium** (the Ranger, the Druid, the Monk): in between, with the better shots.
  - **light** (the Rogue, the Sorcerer, the Cleric): fastest, most stamina, the stick check that is ready again soonest. (The light's
    spin-o-rama, with a shot out of it, #29, and its poke on A went with the Dash, #86.)
  - **Hidden** (#242, the owner: "hide the old Dangle and Sniper types, and officially rename Bruiser to Barbarian"):
    the plain medium and light the game started with, the **Sniper** (`medium`) and the **Dangler** (`light`). They
    have `"hidden": true` in `Skater.ROLES`: `UiText.classes()` leaves them out, so no class step, practice card, BOT
    card, `--bot-classes` or online press reaches them, and the usual line-up (`Match.USUAL`, which `Game.ROLES` and
    selfplay read) is the Barbarian, the Ranger and the Rogue. Their numbers, models and code stay, for old play logs,
    for tools (selfplay `--lineup=hml,hml`, balance_check's M and L, `Game.start_practice` by role) and to bring them
    back: take the flag off and add a card to `UiText.ROLE_ORDER`. Where this document compares a class with the Sniper
    or the Dangler, it is with those numbers. The heavy's key is still `heavy` everywhere in code, saves and logs.
    Online version 39.
- Contact is a skill: a check's force = the hitter's speed along the line into the target (plus a lunge) less the
  target's speed away. Big hits send a skater sprawling and sliding across the ice; light ones bump.
  Body checks and (since #294) stick checks go where the left stick (WASD) points, straight ahead with the stick
  centred (and, backing off on RB, with it pulled back: "Skating backwards"); the crosshair
  aims only shots and passes (the owner, #12: "change the check and hit to be relative to the LS input, not the
  crosshairs"). (The heavy's hip check on A, which hit everyone close round it, went with the Dash, #86.)
- Hit and poke check are two buttons (the owner, #54: "Make hitting a separate button from a poke check (I think it's
  currently called "steal")"). The **hit** (LB / E since #75; X / E before) is the body check below; with the puck X
  dekes. A
  hit that lands on the carrier still jars the puck loose (a knock-back or more, #75), but the puck is then anyone's.
  The **poke check** (RB until #77 put the stick check in its place; then only the Dangler's Dash, gone with #86) was for every class: a quick jab
  of the stick where the left stick points that takes the puck off a carrier in reach in front, without hitting
  him; the poker usually picks it up. Reach and wait between pokes: the Dangler 1.9 m / 0.9 s (and its Dash
  without the puck is the same poke, on its own cooldown), the others 1.5 m / 1.3 s. A carrier in a
  spin-o-rama, a deke or the heavy's power stride can't be poked; a missed poke stumbles like a missed hit.
  Events: a poke's `steal` has `by: "poke"`, a hit's `by: "hit"`; a hit that jarred the puck loose has `loose` on
  its `check`. Stats: `pokes` (pokes that took the puck), `jarred` (hits that knocked it loose), `steals` (both, as
  before; `pokes` went with #86). Bots poked a carrier whose puck was in reach in front of them (since #77 they stick check it), and hit when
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
    x0.70, light on heavy x0.54). (A target in a spin-o-rama took half, a heavy in a power stride 0.4, until #86.)
  - The tiers (`hit_tier`, score thresholds, Claude's numbers): under 3 nothing (it bounces off: the checker comes
    away, the target hardly moves); 3 a stumble (slowed 0.6 s with a small wobble, keeps the puck); 6 knocked back
    (pushed away, slowed 0.8 s with a big wobble, the puck jarred loose: a steal "by" the hit); 11 knocked down (as
    before, the puck jarred loose); 20 explodes. The hard cap: a checker smaller than its target (`Skater.size`:
    light 0, medium 1, heavy 2) never explodes it, at most a knockdown, whatever the force ("a light can never explode
    a heavy"; Claude extended it to every smaller-on-bigger pair). (The heavy's hip check on A used the same tiers,
    at most a knockdown, until #86.)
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
    bounce and lie on the ice, all shrinking away before it respawns on an end-zone dot in its own zone 3 s later (#157; 1 s before)
    (`BURST_TIME`, `_respawn`, shared with the head-off; see "Where they come back", #131). The puck squirts on along the hit. The HUD says BOOM! in the checker's team
    colour with a camera kick; the sounds are the game's own (the check's crack and thud, a second deeper thud, the
    crowd's gasp and a cheer). A knockdown still says BIG HIT!; a stumble or a knock-back staggers him
    ("The cross-check and the stagger").
  - Events: the `check` event carries `tier` (nothing / stumble / back / down / explode), `closing` and `by` ("body"
    or "hip"); an explode also sends `burst`. Stats: `bounces`, `stumbles`, `knockbacks`, `knockdowns`, `explodes`
    (and `checks`, all of them). Picture: `tools/match_shot.gd -- <out> --moment=burst` (`docs/match/burst_*.jpg`).
  - Bots body check only when they expect a knock-back or more (`Bot.expected_tier`, from their lunge and the
    target's speed): a light never hits a bigger skater coming at it head-on; a heavy goes after a light carrier
    sooner (it counts as nearer when choosing whom to press), from further and slower, and hits a light racing it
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
  - Bots: a heavy pressing a carrier along the boards comes at him from the ice side (and so drives him into them),
    and any bot body checks a carrier when it expects to pin him 0.8 s or more (`Bot.expected_pin`, `PIN_WANT`).
  - Picture: `tools/match_shot.gd -- <out> --moment=pin` (`docs/match/pin_close.jpg`).
- **The stick check** (#77, the owner: "X becomes stick check. when you click x, use RS input to move the stick in that
  direction. making contact with the puck will knock it loose."). X / right mouse without the puck (with it, the deke
  as before). **#294**, the owner: "the direction of stick check, similar to body check, should be determined by LS instead
  of RS. Light skaters should have less reach than heavies, but quicker recharge time. and skaters in the middle of a deke
  should be especially susceptible to stick checks, unless the puck is away from the stick check itself. but like if i try
  to dangle to the left past a defender on my left and he pokes me, that makes sense because i'm leaving the puck
  unprotected in front of him". RB is free (Sean's poke check, #54, gave way to it; the Dangler's A poke went with the Dash, #86).
  - The aim: the left stick (WASD), exactly as the body check's (`Match._move_dir`): where it points on the ice, straight
    ahead with it centred. It goes as X goes down (until #294 the right stick aimed it, with a short wait for a flick);
    the right stick and the mouse keep turning the camera.
  - In the middle of a deke, or while a puck across is on its way (0.15 s), toward the checker's side (`Match.puck_way`),
    the puck is hit by a blade passing within 0.55 m (`DEKE_R`), not 0.3 m, if it is nearer the checker than its
    carrier's body is (`Match.stick_r`). So a deke or a puck across into a checker's side gives him the puck, and one away
    from him keeps it as safe as before. The toe drag (it pulls the puck in, away from sticks) is as before, and between
    the legs no stick reaches it.
  - The move (`Skater.State.STICK`, 0.32 s, `STICK_TIME`): the blade goes from where it is, straight the stick's way,
    until it is its reach from the skater's middle (a light 1.8 m, a medium 2.1 m, a heavy 2.35 m: `POKE_REACH`, #524,
    Sean: "the poke checks do not reach very far compared to how long the new sticks are"; 1.4, 1.6 and 1.9 before), coming over to that line as it goes, so a puck the stick is pointed at is hit
    (`Match.sweep_at`), fast then slowing, over 0.2 s (`STICK_SWEEP`). Each tick its path that tick is checked against
    the puck (`Match._sticks`): within 0.3 m of it (`STICK_R`), on the ice (not lifted past the stick), loose or on an
    opponent's stick (not a goalie's), the puck pops away along the push at 7 m/s (`STICK_POP`). The checker can't take
    it for 0.4 s (`STICK_NO_PICK`): it knocks the puck loose, it doesn't win it; the carrier loses it as to a hit
    (`_knock_loose`). Bodies: nothing (no hit, no slowing). Again after a light's 0.8 s, a medium's 1.2 s,
    a heavy's 1.6 s (`POKE_COOLDOWN`; 0.9 s and 1.3 s before #294); a miss stumbles 0.35 s, like a missed check. Claude's numbers.
  - The view lays the blade where the sim's is (`DekeHands.poke`, #524): the top hand alone, the arm out straight and the
    hips after it over the front knee. It plays the poke's jab, the body turned part way (60%, at most 75 degrees) toward the stick's way; the
    sound is the jab's whoosh, and the steal's clack (lighter) when it knocks a loose puck on. The HUD says KNOCKED
    LOOSE! for a carrier's puck.
  - Events: `stick` as it starts (`dir`), `stick_hit` when the blade touches the puck (`from`: the carrier or -1,
    `pos`, `vel`), and for a carrier's puck a `steal` with `by: "stick"` (the checker didn't take it: a steal here is
    a puck lost). Stats: `sticks` (stick checks), `stick_loose` (a carrier's puck knocked loose; counted in `steals`
    too), `stick_touch` (a loose puck knocked on).
  - Bots stick check a carrier whose puck will be in reach a tenth of a second from now (`Bot._stick_reaches`), aimed
    at it as a person would push the left stick (`Bot._stick_at`), and one caught in a deke toward them from a little further.
  - Online: nothing of its own (the left stick and X's press counter ride in INTENT); version 45 took out the right stick's
    two bytes (they came with version 7).
  - Picture: `tools/match_shot.gd -- <out> --moment=stick` (`docs/match/stick_close.jpg`: the Sniper's blade out at
    the goblin's puck, the puck popping away).
- Pure GDScript sim (no physics engine): deterministic, runs headless, bots play full matches in tests.

## What's new for hockey

- **Skating, not running.** Momentum on ice: speed builds stride by stride (each push is a pulse, the view's legs
  follow the same phase), gliding keeps speed with little friction, turns carve (the faster you go, the wider the
  turn; a tight turn at speed costs speed and does crossovers), and B / Ctrl is a **hockey stop** (spray of snow,
  stops in about 0.6 s; a heavy takes longer). RT / Shift is a sprint (harder strides, uses stamina).
- **Heavies: fast, the slowest to turn** (#285, the owner: "let's bump the paladin and barbarian speed up to near
  medium-weight speed. but make it harder for them to change direction. that will be the downside of their increased
  weight."). `Skater.ROLES`: the Barbarian's top / sprint 9.0 / 11.0 -> 9.8 / 12.2 m/s, the
  Paladin's 8.8 / 10.8 -> 9.6 / 12.0. Their push is as it was. #285 also cut their turning, reversing and stopping by
  about a quarter, and the balance suite showed that cost them most of their one-on-one goals. #291, the owner: "i want them to be slower to turn relative to the field, but not slower than they were before. I think their lack of mobility is a huge factor in their win rate right now."
  So reversing and stopping are what they were before #285, and turn is 2.5 / 2.6 (2.2 / 2.3 before, 1.6 / 1.7 with
  #285): a faster skater turns wider, so that gives at the new speed the quarter turn they had at the old one, still the
  longest on the ice. `"reverse"` in a class (times `REVERSE_BRAKE`, 1 when absent) stays in the code; nobody uses it.
  Alone, sprinting, from near top speed (sim test `_heavy_turns`):

  | | 30 m from rest | 90 degrees (radius) | 180 degrees | stop from 10 m/s |
  |---|---|---|---|---|
  | Barbarian | 3.55 s (3.77) | 1.10 s, 8.1 m (1.12 s, 7.4 m) | 1.70 s (1.73) | 3.8 m (3.8) |
  | Paladin | 3.58 s (3.77) | 1.03 s, 7.5 m (1.05 s, 6.9 m) | 1.65 s (1.65) | 3.8 m (3.8) |
  | Sniper | 3.27 s | 1.02 s, 7.9 m | 1.73 s | 2.9 m |
  | Ranger | 3.13 s | 0.95 s, 7.7 m | 1.70 s | 2.7 m |

  (Before #285 in brackets.)
- **The deke** (X / E with the puck; #42, the owner: "Look at how dekes work in the nhl with respect to angle and
  distance. Then replicate that in this game. It feels like the angle and distance are too low"). An NHL deke is a
  jog to the side with the shoulders square up the ice: the path cuts out at about 35-45 degrees, the skater ends up
  some 1.5-2 m over and carries on the way it was going, the puck pulled across and out wide on the blade (no one
  has published measured numbers; these are worked out from rink and body sizes and coaching descriptions: "go
  wide", "use the backhand for reach", "keep it in front"). The game's deke: the path cuts out at 40 degrees toward
  the side the left stick points (away from the stick side when it's centred) and comes back straight over the last
  40% of the move, 0.38 s in all, with 5% more speed; the body stays square and the skater keeps its hand (#44): the
  puck goes out on the blade toward the move and back, 0.5 m wide on the forehand, or across the body to 0.15 m past
  its middle on the backhand (as far as these short-armed skaters carry the stick with both hands on; wider since #390,
  below), and can't be poked away during the move. At full speed that is 1.6 m over for
  the Barbarian, 1.8 m for a medium, 1.9 m for a light (`tools/skate_check.gd` prints it). It was 25 degrees and
  1.1 m in 0.28 s, then a slow drift while the skater carved back. Numbers: `DEKE_*` at the top of `match.gd`;
  `docs/skaters/deke_path.png` shows the old and new path from above.
  Worth doing, and drawn on the puck (#390, the owner: "there seems to be little reason to deke when you can just skate
  around people. And when you do deke, it looks weird. the puck hardly moves and the animation doesn't track that
  movement"). The puck now sweeps 0.7 m out on the forehand (`DEKE_REACH`) or 0.75 m across to 0.4 m past the middle on
  the backhand (`DEKE_BACK`; 0.5 m either way before), and the view lays the blade on it every frame
  (`scripts/view/deke_hands.gd`, every look: the stick turns about the top hand, which goes out after a far forehand;
  both hands go with the shaft and the arms are solved onto them; the chest turns toward the puck, up to 38 degrees, and
  tips into the reach, the head turns on with it). The clip underneath still moves the legs and the hips (baked for the
  old reach, `DekeHands.CLIP_REACH` / `CLIP_BACK`). Each move its own body (#414, the owner: "Current ones only": the
  dekes and dangles the game has, no new moves; `DekeHands.MOVES`, numbers Claude's, read off reference footage of each
  move): the deke both ways is a forehand-backhand deke's sweep with a shoulder fake's push: the hips go over the knee
  on the puck's side and drop, the legs are solved back onto the clip's skates (that knee deeper, the other leg long,
  the push), the lead shoulder dips, the head stays up reading the defender (it used to turn on with the chest), and to
  the backhand the top hand pushes across the chest and up. The sim is untouched: the view only draws it. The deke sells itself as a fake does (`Match._deke_beat`): every
  opponent skater ahead within 4.0 m (`DEKE_BEAT_R`, 3.5 m until the longer stick check, #524) and not over on the side the puck goes (`DEKE_SIDE` 0.4 m) can't
  stick check for 0.7 s (nor body check, until #521), is sluggish for 0.5 s and keeps 35% of his speed: a step behind. One the deke goes
  toward isn't (#294 stands: his stick reaches that puck all the more easily). The same for people and bots; bots
  still bite now and then on top (`BotMind._bite`) and now deke a defender in front from 3.7 m (`Bot.DEKE_AT`; 2.3 m
  before, when the defender's stick check usually came first). Why, in numbers (`tools/deke_drill.gd`: a carrier at a
  set bot defender 14 m out, 200 tries a level): before, a deke at 2.4-3.1 m got to the slot with the puck 50% of the
  time at Normal and 42% at Expert, the rest stick-checked; going wide got there every time (100%), 0.2 s later. After:
  the deke 56% / 54%, wide still 100%. The bot defender charges the carrier and is easy to skate round; going wide only
  costs time (2.04 s to the slot against 1.84 s). Making a set defender contain a wide carrier is bot work for another
  ticket.
  It came (#412, `Bot._contain`, numbers `CONTAIN_*` at the top of `bot.gd`): the bot pressing a carrier who comes into
  his zone at the net keeps a gap on his inside instead of charging. His spot is on the carrier's line to the net, up
  to 3.5 m off him (none at the top of the slot) and a little toward the middle, led a quarter second; he skates
  backwards there while that is in his backwards speed, forwards (sprinting if need be) when the carrier goes wide.
  He closes (the press as before) once the carrier is 2 m from the boards, slows under 2 m/s, is 6.5 m from the net or
  gets past him, and steps up on one coming straight at him in the middle lane: that is the defender a deke beats. On
  the way by, the hit and the stick check come as in the press. `tools/deke_drill.gd` (200 tries a level, Normal /
  Expert): going wide now gets there 0% / 0% (was 100%): the drill's carrier keeps going wide, is angled into the
  corner and hit or stick-checked there, 15-22% still holding it at the end; sprinting (`--sprint`, new) 0% too. The
  deke 62% / 55% (was 56% / 54%); sprinting 74% / 74%. selfplay `--games=20 --seed=100`, before / after: goals 7.5 /
  7.8 a game, save % 67.4 / 63.3, steals 121 / 124, checks 244 / 223. Tried and left out: a slower level reading the
  carrier late (no change in the drill), and closing from 10 m out rather than 6.5 (goals 8.3, save % 64.3).
  log_check's bot-driven match runs 90 s now (60 before): with the new defending its person released nothing in 60.
- **The rink.** NHL proportions, 67.5 x 29.25 m, 9.6 m round corners, boards and glass all round (the puck and
  the skaters bounce off them), goal lines 4.5 m in from each end. No offside, no icing (arcade) unless the Developer page turns them on (#107,
  "Icing and offside" below).
  The boards, the glass and the posts give back a share that falls the harder the puck comes (#526, Sean: "When the puck is
  moving very quickly, it can sometimes bounce way too far and end up in your own zone. I think the puck should be a bit
  less bouncy in general"; `Puck.give`: 58% of a soft puck's speed into the boards, half that at 22 m/s; 62% at any speed
  before), and take a little of its speed along them (`BOARD_RUB`). His log: shots of 27 to 47 m/s past the net slid 62 to
  67 m back, the whole rink; now a 30 m/s one dies short of centre.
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
  join screen's Arena row picks it, `Game.build_arena` swaps the view behind the menus (a match on keeps its own
  until the next), and online the host's arena reaches the clients with LOBBY and START (an optional key: the online
  version didn't change for it). Both arenas keep a clear aisle 3.2 m wide round the boards, where the player camera
  may swing out. The settings rows sit 4 px apart (8 before) so the Arena row fits the smallest window.
- **The ice** (#185, the owner: "let's add all 3 and have the ice selectable in settings"). Settings' Ice row, under
  Arena: Classic (the painted ice of before; the default, Claude's pick), Polished (a glossy clear coat, the boards and
  stands faintly mirrored), Worn (patchy skate cuts, snow at the boards and in the creases, matte), Frozen lake (deep
  blue-green water with cracks and bubbles under a clear layer, the lines on top). Both arenas. A view only, like the
  arena: a change lays the new ice at once, mid-match too (a material swap); online the host's ice (LOBBY and START,
  online version 25; a client's own row doesn't change what it sees). `--ice=<key>` for a run. All four keep the lines,
  circles and crest painted last and crisp; the shader is five texture reads with no screen-space effects (Steam Deck).
- **Goalies.** Each team has an AI goalie (a big creature in the crease): it slides to stay between the puck and the
  net, at a limited speed, so the way to score is to move the puck: cross-ice passes, one-timers, corners. Shots hit
  its body and rebound. A person can play one (#103, below: "Playing the goalie").
  Save moves (#104, the owner: "goalies can try to make saves top right, bottom right, top left, bottom left, or "5
  hole" by moving their limbs in that direction"). `Match._saves` sweeps the puck (each sub-step, the goalie's front
  slab, -0.25 to 0.45 m) against the goalie's parts, rectangles seen straight on in its own terms (x to its right, y
  up): `Goalie.STAND` standing, `FLY` in the butterfly (behind its net, covering). A move (`Goalie.Move`, `start_move`)
  replaces some parts with `OUT`'s, blended by `move_k(move_t)`: out by `MOVE_OUT` 0.1 s, held to `MOVE_HOLD` 0.45 s,
  back by 0.65 s; the others give way (a kicked pad drops the body; FIVE opens the top corners). One at a time:
  a wrong guess is a goal, though from `RECOVER` 0.3 s into a move a new one may start (#130: a rebound). GLOVE reaches the top corner on its left (-1.27 m, up to 1.55), BLOCKER the right (1.23),
  PAD_L / PAD_R lie flat to 1.33 m along the ice, FIVE closes the pads in the middle. The AI (`ai_move`): on a shot it
  rolls `MOVE_REACT` 0.17 s give or take `READ_JITTER` 0.04 (plus #99's late read; #130: `MOVE_REACT_SET` 0.13 s when
  it was set as the shot left: still across the puck's line and squared to it for `SET_TIME` 0.3 s, `set_t`), then
  predicts where the puck crosses its front (`cross`: gravity, no drag), adds a normal error of `READ_ERR` 0.12 m
  (`READ_ERR_MOVING` 0.2 m when it wasn't set) and picks (`move_for`): above
  `HIGH_Y` 0.55 m a hand, unless within `MIDDLE_X` 0.4 m of its middle (the chest); below, the five-hole within
  `FIVE_X` 0.23, else a pad. A puck that hits a part with no move under way swings that limb (the look only; the
  `save` event's `reflex`). Catches: the glove under `CATCH_MAX` 33 m/s, the chest (above 0.85 m) under `CHEST_MAX`, any
  part under 7 m/s, all held in the glove (`Skater.gloved`; drawn on the stick until #525). Never the stick hand (#525, Sean:
  "Goalie should not be able to catch the puck with the hand that holds the stick, only deflect it away"; `off_stick_hand`):
  the blocker, and the body behind it while the blocker's save is out, push it away to its right at 5 m/s at least, the pads out to their side, the body out in front. Sizes
  are 1.3 times the first build's across (#102's wider net and goalies). A person's goalie (#103, "Playing the goalie")
  starts the same moves from its controls. Numbers: Claude's, tuned to save % 75 with bots (CLAUDE.md, Checks).
  It catches high or soft shots and covers a slow loose puck in front of its net (#7, the owner: "the goalie should
  try to cover the puck if they stop it and it is slow enough to be within reach"): under 2.5 m/s, within about 3 m
  of the goal line's middle, it goes for one up to 1.9 m away and drops on it within 1.1 m. Numbers chosen by Claude.
  A catch or a cover blows the whistle and leads to a faceoff in its zone (#28, below). Since #352 it covers only with an
  opponent close; alone with the puck it plays it ("Playing the puck", below).
  Cutting the angle (#105, the owner: "goalies can move further out of the paint towards the shooter to cut off the
  angle where beneficial"; `Goalie.cut_angle`, pure, so a person's goalie can ask it later): with an opponent skater
  carrying the puck 4-16 m from the middle of its goal line and at least 1.5 m out in front of it, the goalie stands
  on the line from the puck to that middle, out to `CUT_MAX` 2.4 m (its usual depth is 0.5-1.3 m), the full step
  for a carrier 7-12 m out, ramping in either side. Three limits, each Claude's: never within `CUT_GAP` 2.2 m of the
  carrier; no further than it can follow a carrier skating across (it must slide depth / distance times his speed
  across, at most 0.8 of its 5.55 m/s); and no further than it can get back from to its spot for an open shooter: an
  opponent within 14 m of its net, in front, whose pass lane no teammate of its own blocks (within 1.4 m), when the
  pass (at 18 m/s) plus 0.15 s for his one-timer is quicker than its slide there (5.55 m/s plus 0.17 s to get going).
  The puck off the carrier's stick, it goes back to its usual depth; a shot on its way finds it squaring up where it
  stands (`shot_line` keeps a depth past 1.4 m). Why 2.4 m: the save % with the step out at 1.6 / 2.0 / 2.4 / 2.8 / 3.2 m
  (20 games, seed 100) was 79 / 75 / 76 / 83 / 85% against 75% without: from about 2.5 m its box covers the whole
  net from where bots shoot, so 2.4 m keeps save % where it was (the owner's target is about 75%).
  Since #356 the line it steps out along is the one to where the carrier's skating will have the puck ("The goalie reads
  the skater", below).
  Out for a loose puck (#106, the owner: "goalies can exit the paint briefly to collect a puck that was shot down the
  ice. they choose to do this when no other players are near."; `Goalie.roam_plan`, pure, and `_play`;
  `Match.goalie_roam` per team: 0 home, 1 out, 2 skating back). The puck's path is projected 3 s ahead in 0.1 s steps
  (ice friction and drag; it stops at the boards; asked again every tick). Where it can be met: on the ice, at most
  `ROAM_PUCK` 10 m/s there, within `ROAM_R` 12 m of the goal line's middle, outside the crease (`COVER_ZONE`: there #7's
  cover stays in charge) and at least `ROAM_CAGE` 1 m clear of its net's cage (behind the goal line too, reached round
  the post: `_waypoint`). A puck going into its own net is a save's, not a skate out. Times to reach each point: the
  goalie at `ROAM_SPEED` 6.5 m/s after 0.3 s (skaters top out at 9-11, sprint 11-14), each skater at its sprint speed
  after 0.25 s (0.8 s more when down or pinned); the time to a point is the later of the puck's and the skater's. It
  goes when it would be there before any teammate and `ROAM_SAFE` 0.7 s before any opponent, and turns back when that
  margin falls under `ROAM_KEEP` 0.35 s or a teammate would now be first. Within `ROAM_REACH` 1 m of the puck it plays
  it, whoever is coming by then ("Playing the puck", next).
  Events `goalie_out` and `goalie_play` (`docs/CONTRACTS.md`). Out and back it is in the SKATE state with stride and
  push set, so the views skate it with the skaters' clips (both goalie looks have them) and the play log records
  "skate" for it; back within 2.4 m of its net, in front, it is home and in its stance again. All numbers Claude's.
  Playing the puck (#352, the owner: "they don't handle the puck realistically on dump ins", then "do the dump-in and
  post fixes too"; `Goalie.easy`, `_at_puck`, `_play`). An easy puck (along the ice, under 7 m/s, or under 28 m/s and on
  its way 0.8 s: a dump, not a shot) that meets its pads stops dead in front of it instead of bouncing out like a shot's
  rebound (the `save` event's `dead`); with an opponent within `FREEZE_T` 1 s of it, it holds it (the whistle), but only
  in front of its net, where #7's cover is allowed (`in_cover_zone`); anywhere else, out of its crease or behind its net, it
  stops it dead and plays it at once as below. A teammate who then takes a puck it stopped dead hasn't received a pass
  (`Match.dead_by`). A loose
  puck at its feet it has dead for `SETTLE` 0.3 s and then plays, in this order: an opponent within 1 s and the puck in
  front of its net (where #7's cover is allowed): frozen; a teammate within 6 m who gets there 0.3 s before any opponent:
  left for him; a teammate 5-28 m away: a pass along the ice (8 + 0.6 m/s a metre, at most 22), but only where no
  opponent could skate into its line before the puck is past him, at every metre of it (`safe_lane`; before, one
  standing 1.4 m off the line counted as out of the way); nobody to give it to: it waits up to 1.5 s while no opponent
  is within 2 s; then it clears it, hard and lifted up one side, the way no opponent can reach (`clear_way`; never
  straight up the middle, which slides into the other net; its path checked every 0.25 m and never into its own cage;
  from close behind its net, where every way up the ice runs into the cage, round the end boards, and with no way at all
  it leaves the puck there). One exception in front of its net: when an opponent could reach every way it might clear
  and one is within 2 s, it covers rather than clear into him. No cover out of its crease any more: there it clears. One
  rule for the crease and for a trip out (#106). Measured (17 Dec, `goalie_probe.gd -- --part=dump --n=24`, 216 dumps a
  row, before in brackets; the final build, post and review fixes in): goals against with the attackers first in 15 (34),
  in a race 5 (9), alone 0 (0); a hard dump at the net with the attackers first in: they get to the puck first in 1 of 24
  (24), no goals (6). Whistles there 61 (45) and 54 (32): pressed, it holds more, nearly all in front of its net. In bot
  matches they rise too, by less than one a game, all catches (below).
  Not in: going behind its net to stop a puck rimmed round the boards. Built and measured: with attackers chasing it went out
  43 times in 48, the puck still got round untouched in 45, and 11 goals came of it against 5 staying home.
  On the post (#352, the owner: "do the dump-in and post fixes too"; `Goalie.low_spot`). With the puck low (under
  `POST_LOW` 0.4 rad, 23 degrees, off the goal line seen from the net's middle, and wider than the post) it stands on that
  post: its middle 0.3 m inside it and 0.35 m or a little more out, on its feet, facing the puck. Higher up it is drawn in
  along its line to the puck so that it is never outside the post there, up to 0.3 m outside from 46 degrees; between 23
  and 46 degrees it goes over from the post to that spot step by step (the first build jumped 0.45 m off the post at 23
  degrees and opened the near post there: a review's finding); before, the
  step out to cut the angle (#105) took it 0.3 to 0.8 m outside the post. It drops to the butterfly only when the puck is
  past the goal line, no longer when it is 0.2 m in front of it out wide. A shot on its way it squares up to as before. The
  puck gone to the slot, it is off the post within 0.45 s. `goalie_probe.gd -- --part=post` (17 Dec, before in brackets):
  jams at the near post from 0.15 / 0.4 / 0.8 m in front of the line 0 / 0 / 0 goals of 48 (5 / 5 / 9); sharp-angle shots
  3 of 384 (3); passes from the corner to the slot shot at once 206 of 280 (212 of 285); the Rogue's wrap-around 79 / 52 /
  0 of 120 from its three starts (79 / 53 / 0); walking out to the front and shooting as before (94 of 192 both). Not
  changed: from about 40 degrees up, 2-3 m out, it stands squared to the puck on its line to the net's middle, as before,
  and the near post is open there (the probe's 3.5 m row at 2.5 m wide: 76% of the near strip). Both halves of #352 in
  bot matches, 20 games each on seeds 100 / 200: goals a game 4.8 / 4.3 (4.7 / 4.8), save % 72.3 / 76.1 (72.7 / 73.7;
  pooled 74.2, 73.2), goalies' whistles 5.5 / 5.8 a game (4.4 / 5.5; catches 100 / 110, 79 / 98; covers 10 / 6, 9 / 11),
  wrap-arounds 12 goals of 23 shots (13 of 25), goals within 5 s of a goalie's play 0, problems 0.
  Straight home (#328, Sean: "Goalie sometimes gets stuck beside the net when leaving"): after a puck on or behind the
  goal line `_waypoint` sent it to one side of its post, then the other, then the first again, for good. Now outside the
  post it only ever heads for the far side; a skate back ends after `ROAM_BACK_MAX` 6 s whatever happens; and a dead puck
  it left for a teammate (`Match.goalie_left`) it leaves once, not 60 times a second, until somebody has moved it half a
  metre or an opponent is within `LEFT_RIVAL` 1.5 s of it. `goalie_probe.gd -- --part=stuck`: never home 36 of 83 trips
  before, 0 now; stood over it 2 before, 0 now.
- **Fantasy teams.** Two factions, each with a look per class and a goalie (Spoken Realms' Meshy models):
  - Realm: heavy barbarian, medium fighter, light rogue, goalie armoured guard.
  - Greenskins: heavy orc warlord, medium orc, light goblin, goalie troll.
  Each team also wears its colour (a ring on the ice under each skater, the stick, name tags).
  No team-coloured gloves or shoulder pads (#49, the owner: "players now have these weird colored blobs on them and
  idk why they're there. if anything, color should be shading on the uniforms, not blobs. please get rid of them."):
  skaters hold the stick in their own hands; goalies keep a catching glove and a blocker in the pad colour.
- **Match.** Faceoff at centre ice to start and after every goal (the puck drops; the draw below decides it).
  After a goalie catches or covers the puck (#28, the owner: "I want to add faceoffs that happen when one of these
  things happen. A goal is scored, the goalie catches the puck, or the goalie covers the puck after a rebound."): the
  whistle, play stops for 1 s (the clock too), then a faceoff at the end-zone dot in that goalie's zone on the side of
  the net the puck was frozen on. The centres take the draw; each team has a winger on the boards side of the circle;
  the defending team's other winger stands in the slot, the attacking team's back at the point (choices by Claude).
  Pictures: `docs/match/faceoff_end_*.jpg`.
- **The draw** (#167, the owner: "make a mini game for the faceoffs. whichever center taps X soonest after the puck
  hits the ice wins control"). After the 2 s countdown the puck is let go 1.1 m over the dot and lands about 0.37 s
  later; the landing is the signal: NOW! big on the HUD and the faceoff clack (the sound moved from the drop to the
  landing). Everyone stays in place meanwhile. Each centre (`Match.centre`) taps X (the stick-check button,
  `Intent.check`; right mouse on the keyboard): the first tap after the landing wins, the puck on that centre's stick
  and play on; the HUD says who and how quick ("P1   RANGER WINS THE DRAW  0.24 s"). A tap before the landing (the
  countdown too) is a jump: TOO SOON! and that centre is locked out 0.3 s (`JUMP_LOCK`); every tap while locked starts
  it again, so mashing never wins. Both in the same tick: a coin toss (the match's rng). Nobody tapping within 1 s of
  the landing (`DRAW_WAIT`): the old rule, the puck loose on the dot and the first stick to it has it; practice always
  plays the old rule (its parked skaters would take the draw). Bots tap 0.20-0.35 s after the landing, evenly spread
  (`BOT_REACT`), a light class 0.02 s quicker and a heavy 0.02 s slower (measured: 0.19-0.35 s, mean 0.27). Online the
  host's sim decides (the taps travel as intents, as every press does). Events `draw_go`, `draw_jump`, `draw` (with
  `react`, the winner's seconds from the landing); the play log has them and marks a person's X as did "draw" /
  "jump". The puck on the stick was Claude's call, as are all the numbers.
- **Aiming the draw (#299)** (the owner: "I like faceoff direction a lot! LS is direction and X is still to win.").
  Who wins is as above; the winner's left stick at the tap says where the puck goes (`Match.draw_aim`, the numbers and
  choices Claude's). It is read as a pass's is (`Match.stick_way`): relative to the skater, the camera's turn taken out, and
  a firm push let go up to 0.2 s before the tap still counts.
  - Centred: on the winner's own stick, exactly the old result.
  - Back (within 45 degrees): a 13 m/s pass to the blade of the teammate nearest their own net, the defender. The safe one.
  - Left or right: the same to the teammate on that side. The line-up has one on each side of every dot, 4 to 11 m away (there in
    0.25 to 0.8 s); one of the two is also the one back. A bot it's sent to takes it (`Bot._take_draw`):
    the defender skates up onto it, a winger holds his place; a person's draws to bots, 180 of 180 caught, and still the
    winners' 3 s later 84% of the time.
  - Forward (within 45 degrees): the puck goes loose at 5 m/s exactly the way the stick points, past the other centre, who can't take
    it for 1 s. The risky one: bots' winners got to it first 2 times in 3, and had it 3 s later 44% of the time.
  It counts as a pass, never as icing. Bots send it back 75% of the time and to the other wing 25%; on the half they
  attack 60 / 20 and 20 forward (`Bot.DRAW_WAYS`). The HUD prompts each person who takes the draw, high in their own
  picture, from the line-up to the tap: their stick, AIM THE PUCK, their button, ON NOW!; the line after says WINS THE DRAW
  BACK / TO THE WING / FORWARD. It doesn't show what the stick says now: in split screen the other centre would
  see it. The `draw` event has `way` and `to` (the play log and the Developer console say them). Online the stick is
  in every intent already and the host decides. selfplay's `DRAWS` lines: who has the puck 3 s after a draw won, by the
  way it went. Pictures: `docs/ui/faceoff_aim_*.png`.
  3 minutes, golden-goal overtime on a tie.
- **Icing and offside** (#107, the owner: "add icing and offsides as toggles in developer settings"). Two rows on
  Settings' Developer page, Icing and Offside, Off / On, both Off by default (the arcade game). On, they are the real
  rules simplified for 3v3 (`Match._rules`, Claude's version; never in practice; online the host's, START carries them,
  online version 9). The lines are the `Rink` constants: the red line at z 0, the blue lines at `BLUE_Z` (the zone
  starts past the line's far edge, `Match.BLUE_HALF`), the goal lines at `GOAL_Z`.
  - Icing: a skater's shot or pass from its own side of the red line crosses the opponents' goal line untouched (wide
    of the net or over it; in the net it's a goal). Any touch on the way waves it off: a skater of either team or a
    goalie. No hybrid icing race and no "could have played it" waiver. The whistle, then a faceoff at the end-zone dot
    in the offending team's zone, on the side the puck was released from.
  - Offside: the puck crosses a team's attacking blue line, brought in by that team, while a teammate is already over
    it (both skates: its middle `OFFSIDE_IN`, 0.25 m, past the line). Carried in: the whistle at once. Passed or shot
    in: a delayed offside (tag-up): "DELAYED OFFSIDE" on the HUD; the whistle when any attacker touches the puck in
    the zone (or it goes into the net: no goal); waved off ("TAGGED UP") once every attacker is back to the line, or
    when the puck leaves the zone. The faceoff at the neutral-zone dot outside that blue line, on the puck's side.
  - The HUD's banner says ICING or OFFSIDE with the offending team under it; the referee's whistle blows (a new
    sound, also for a goalie freezing the puck: `tools/synth_whistle.py` synthesises its four takes for free, then
    `make_sfx.py --set=whistle:1,2,3,4` preps them). The play log has the rules on each start line and the calls as
    whistle lines; selfplay's `--icing` / `--offside` measure them (its RULES line), session_report prints them.
  - Bots (`Bot._onside`): with offside on, a bot without the puck holds at the blue line while the puck is outside
    the zone, a carrier waits outside while a teammate is still over, and in a delayed offside everyone over skates
    back out to tag up and leaves the puck. With icing on, a bot in its own half doesn't pass to a teammate over the
    red line (missed, that pass ices); the icings left are missed short passes.
  - No stutter at the line (#324, Sean: "Fix bots spamming hockey stop near the line"): a hockey stop a bot starts
    runs to the end (`Bot._stopping`; before, it let go a tick later and stopped again, over and over), and near the
    line it carries only the speed it can glide off before its hold (`ONSIDE_EASE`, a stop only when `ONSIDE_HOT`
    faster). The same for the point man's spot (`_hold_at`): one stop timed to end on the spot, and close in he pushes
    only as fast as he can glide in. Hockey stops near the blue lines (within 4 m) went from 1.2 a skater-second (1.6 with offside on) to 0.2.

## Bots: the point man and the last man back (#209)

The owner: "for the bots i've noticed they sometimes play up too much, especially when the opponent has faster lighter
skaters. normally, a skater stays near the offensive blueline to drop back and defend if necessary. and you can still
shoot from there." And: "I think breakaways are just a much higher percentage of shot volume in this game, and we have
different ways of fixing that." (`scripts/sim/bot.gd`; the numbers are Claude's.)

- **Who plays the point** (`Bot.point_man`): while a team attacks (the puck on one of its skaters' sticks, or loose,
  from `POINT_EARLY` 3 m before the offensive blue line in), one of its bot skaters, never the carrier or a person's: the
  one nearest the point, a medium counting 1.5 m nearer (`POINT_MEDIUM`) and a heavy only when nobody else can (since
  #292; he was the first choice before, 3 m nearer, which kept him away from the net). Nearest the spot keeps the one
  already there as play moves, so nothing flips back and forth; when he takes the puck in, whoever is now nearest takes
  the point. Without a point man in the play (the puck in the neutral zone or behind) the bots play as before.
- **Where** (`Bot.point_spot`): `POINT_IN` 1.5 m inside the blue line, across the ice at a third of the puck's x (at most
  5 m from the middle); he skates there and holds it with a hockey stop rather than circling (`_hold_at`; one stop,
  not a stutter of them, since #324).
- **Against faster teams** (`Bot._fast`: the opponents' average sprint against ours, 0 when even, 1 at 20% faster;
  the usual line-ups 0, HML against LLL 0.6, HHH against LLL 1): up to `POINT_DEEP` 2.5 m further out (on the line's
  near side), and up to `POINT_PRESSED` 3 m more while our carrier is pressed or they will reach a loose puck first: he
  drops back earlier.
- **With the puck**: a loose puck within `POINT_KEEP` 7 m of him is his (keeping it in at the line); further in, he
  holds the point and the others chase. A pressed carrier deep in the zone passes back to the open point man (nobody within 4 m)
  when no other pass is on or he is better placed (#360: the point is a safety, not a target; it was a 0.6 bonus), on his
  stick inside the line, never led out over it. From the point (in the zone, up to 7 m inside the line, 25 m from the goal) with a
  lane he shoots at full power now and then: 10% a tick with a teammate within 5 m in front of the net (a screen, a
  rebound), 4% without (`_point_shot`). Bots' shots from beyond 12 m went from 4-5% to 39-43% of all shots (they score 18-21%).
- **The turnover** (`Bot.safety_man`, `_safety`): while the opponents' carrier is outside our defensive zone, our bot
  skater nearest our own end plays goal side of him, 5 m (`SAFETY_GAP`; 3 m more against a much faster team, at most
  half the way to the net) between him and our net, sprinting back when he is up-ice of that spot, and stick checks a
  puck that comes into reach. The point man is usually that man, so he is first back. The others press and mark. Not
  against a Ranger with her rocket out at range (#198: she is still pressed flat out).
- **In our zone**: the second defender stands in the carrier's shooting lane (`LANE_SHARE` 45% of the way out to him,
  2.5-7 m from the goal line's middle) instead of the slot; the first still presses, the third marks.
- **Rules**: `_onside` runs after all of this, so with offside on the point man still holds at the line while the puck
  is out and tags up; passes still respect icing (`_best_pass`).
- **Measured** (14 Dec, 20 games each, master before in brackets; master's save % is low from the goalie ticket's
  issue, so goals are high on both): seed 100 goals a game 7.0 (11.1), shots 17.8 (24.1), save % 58.9 (50.6),
  breakaway share of shots 51% (67%) scoring 44% (53%); seed 200 6.4 (12.3), 18.6 (22.6), 64.6 (42.6), 47% (73%) scoring
  37% (62%). Light against heavy (`--lineup=lll,hhh`), seeds 100 / 200: goals 7.1 / 5.8 (6.8 / 7.3), breakaway share 53%
  / 53% (51% / 48%) scoring 35% / 35% (44% / 45%); the light team still wins 19 and 16 of 20. Passes went up by about
  half (927 / 953 from 578 / 624), steals down by a third. sim_tests' `_point_man` stages it.

## Bots: the heavies (#292)

The owner, on the Barbarian and the Paladin: "Also think about bot strategy for them. I have a feeling they are not
taking advantage of their bonuses. they probably do best near the net; obstructing goalie vision and shooting rebounds on
offense, clearing bodies and pucks from the net of defense. slamming people into the boards, etc. i'm guessing they try
to play like everyone else and it puts them at a disadvantage". They did worse than that: a heavy was the first choice
for the point, at the blue line. By weight, so the orc warlord too (`scripts/sim/bot.gd`; the numbers are Claude's):

- **In front of the net** (`front_man`, `front_spot`): from 4 m before centre ice on (`FRONT_EARLY`; he is slow to
  start), one heavy, never the carrier or the point man, goes to the goalie's line to the puck, 1.35 m in front of the
  goalie and at least 3 m out, outside the crease (2.35 m). There he hides the puck (the goalie's screen, #196) and
  one-times what reaches him. With the puck low or behind the net he waits in the middle. Two or three heavies: one at
  the net, the others as any bot.
- **Rebounds** (`_rebound_ready`): a loose puck within 7 m of him there goes back at the net the moment he takes it, if he saw
  it come and is turned to the net (#343, below), and as little more than a snap (`BotMind.PUT_BACK`).
- **The point** goes to a lighter skater (above).
- **Slams** (`_slam`): an opponent within 2.4 m in front of him gets the body check, not the poke, when it would knock
  the puck loose or pin him for 0.8 s; no run-up asked for, his weight does it. One without the puck gets it too, within
  6 m of the puck or 9 m of a net, if it would floor, burst or pin him: that clears the front of his own net. A loose
  puck he is nearer to comes first, and at a run he doesn't stop for a mere knockdown.
- **Behind their net with the puck** (`_from_behind`): he passes out front or skates out round the post (bots aim for the
  slot straight through the net; he stood there pushing at it).
- **Tried and left out** (they measured no better, or worse): passing early to a faster mate on the way up, charging the
  carrier at full speed, running at opponents away from the puck, leaving loose pucks to the mates, mates shooting
  sooner with him in front, keeping to the slot while a lighter mate presses, and throwing the puck out of the zone
  when pressed.
- Teams without a heavy play exactly as before. sim_tests' `_heavy_bots` stages it.
- **Measured** (16 Dec, bots, 95% intervals): the same line-up on both sides (one heavy, two others), the new bots
  against the old ones in one match, 136 matches: 65% won (+-8), 0.9 goals a match better (+-0.45), about the same for
  both. The heavy a match, new (old): in front of the net 4.7 s (0.9), shots 5.3 (2.8), goals 1.6 (0.6), of them off
  rebounds 0.7 (0.2), body checks 7.2 (2.6), knockdowns 3.1 (0.9), bursts 1.0 (0.2), pins 0.4 (0.1), pucks freed
  2.2 (0.9). Screened shots stay rare (0.3 a match): bots seldom shoot from range.
- **More goals**: the usual line-up has a heavy on each side, so its matches open up: seeds 100 / 200, 20 games each,
  goals a game 9.8 / 8.9 (7.5 / 6.9 before), shots 33.0 / 30.9 (28.5 / 26.3), save % 67.3 / 68.7 (71.5 / 72.4).

## Bots: round the net (#309)

A bot steered straight at what it was after (the puck, its carrier, its spot, the slot), and a net in between stopped it
dead. Now `Bot.think` ends with `_round_net`: a net within 1.2 m the way the bot skates, and it goes by the corner that
makes the shorter way to what's beyond. Checks and dekes are left alone, and so is a bot standing in front of the net.
Claude's numbers. 6 games of each of three line-ups, seconds a game a skater pushed into a net: 1.8, 2.0, 1.9 before,
0.2, 0.2, 0.2 after.

## Bots: the Monk (#302)

The owner: "work on the monk bot. have him use his Y to dislodge pucks more often, use his "with puck" Y to get
breakaways, and when his team is in the offensive zone he like to stand in front for tip ins." Only the bots changed, not
his abilities or their numbers (`scripts/sim/bot.gd`, its last part; the numbers are Claude's):

- **The flurry** (`_flurry_at`): `flurry_meets` runs the sim's own blade path (`Match.flurry_at`) ahead, him and the
  carrier skating on as they are: would it meet the puck within 0.25 s, and which way would the puck pop? Three times in
  five a carrier had his own freed puck back half a second later, so `_ours_after` asks who would be first to it. One of
  ours: he presses at once. One of theirs: only in his own zone, or now and then (1% a tick). Ready, he counts 3 m nearer
  the carrier when the bots pick who presses him. While he is in the flurry (0.6 s, he can't steer) his mates go for the
  puck (`_quickest_to_puck` leaves him out).
- **The burst** (`burst_lane`, `_lane_time`): 12 to 52 m out with the puck he looks, every fourth tick, at the straight
  way to their net and twelve ways round (4, 8 or 12 m to a side, at a third or half of the way), with the burst's speed
  and push from the speed he has, against every opponent on his feet, from where he is and how he is moving at 90% of his
  sprint. A way nobody can reach before him: Y. Then (`_burst_run`) he skates that lane, no pass and no early shot, and
  from 11 m cuts across the front of the net, away from the side he came in on, and shoots from 4.5 m. A lane that closes:
  he plays on as any carrier.
- **In front of their net** (`tip_man`, before any heavy in `front_man`): from 6 m short of the blue line, his team on the
  puck or it loose, he takes the spot the heavies' bots use (#292: the goalie's line to the puck, outside the crease), LT
  held, so a pass or a shot that reaches him is a one-timer, and the rest of what passes his blade a tip. A mate's shot on
  its way: he stays (`_tip_wait`). A mate 7 to 24 m out with a lane to his blade shoots low at it now and then
  (`_feed_tip`, 6% a tick). Out of there as soon as they have the puck.
- **The point** still goes to one of his mates, never to him with anyone else off the puck. **With a heavy beside him**
  the Monk has the net and the heavy the point: tried both ways round it was even for the team (83 matches, +0.3 goals
  for the Monk in front, +-0.6), and the Monk scored 2.3 a match in front against 1.0.
- **Tried and left out** (no better, or worse): skating straight at the carrier's puck with the flurry ready instead of
  pressing as any bot (fewer pucks freed: he gave up his stick check), flurries at loose pucks an opponent was about to
  take (theirs all the same), shooting from 6 to 13 m in a burst (staged breakaways: 7 to 8% from 8.7 m without the cut;
  39% with it, 34 to 35% from 1 m nearer or 1.5 m further; the old bots 18%), shooting the moment the goalie left room.
- Teams without a Monk play exactly as before (six line-ups and seeds, the same to the tick). sim_tests' `_monk_bots`
  stages it all.
- **Measured** (16 Dec, bots, 95% intervals), the same line-up on both sides, the new bots against the old ones in one
  match. One Monk and two of the other classes, 104 matches: +0.35 goals a match (+-0.49), 53% won (+-10): better by the
  middle figure, not proven. Three Monks, 48 matches: +1.33 (+-0.74), 67% won (+-13). The lone Monk a match, new (old):
  flurries 4.2 (2.2), carriers' pucks freed 2.2 (1.5; 52% of the presses, 69% before), picked up by his team 1.0 (0.35),
  their goals within 8 s of one 0.32 (0.12); bursts 1.8 (2.0), breakaways off them (past everyone within 16 m of the net)
  1.5 (0.9), his team's goals within 5 s of one the same, 0.7 (0.7); in front of the net 3.6 s (0.35), one-timers 2.7
  (0.04) with 1.1 goals (0.03), tips 0.5 (0.06) with 0.16 goals (0); his goals 2.2 (0.8).
- A flurry spends the wait he shares with the burst, so more flurries alone didn't win more (every test of them by
  themselves was level or a little behind); the burst and the net front are what paid (+0.8 and +0.7 goals each, +-0.7, 78 matches).
- **More goals** with a Monk a side (selfplay `--lineup=hkg,hkg`, 20 games, seed 100): 8.1 a game (7.0 before), save %
  64.8 (70.4), flurries 9.2 (4.3), tips 16 in all (1), problems 0.

## Bot difficulty (#271)

Sean: "Another part of the reason why the bots score so much is because their accuracy is too perfect. I would be
interested to see what the goalie's save percentage is like when the bots lose accuracy. Add a button to select bot
difficulty where the hardest difficulty is their current accuracy and lower the accuracy of each difficulty by 5%. Make
steps expert (current accuracy), hard, normal, and easy."

- Four levels, `Settings` "difficulty" 1-4 (`Bot.LEVEL_NAMES`): Expert, Hard, Normal, Easy. Expert is the best of them;
  it was the default (Claude's pick) until #392 made Normal the fresh install's (below, "Onboarding defaults").
- Accuracy is the share of the bots' shots on target, the same measure as the goalie's save % (#55: the shot would
  cross the goal line between the posts and under the bar with everyone taken away). Below Expert, `Bot.aim_error`
  moves every shot's target (any shot a bot asks for: the plain shot, the point shot, one-timers, the armed abilities'
  shots) off the spot the bot picked by a random angle seen from the puck, a normal spread of `Bot.AIM_ERROR` radians
  across and up and down (a target under the ice stays on it). So it misses by more from further out, as a person
  would. It runs at the end of `Bot.think` through the match's RNG, so a seed plays the same every time and online the
  host's sim decides.
- "5% a step" is read as 5 points of on-target share a level (Claude's reading). The spreads, 0.0083, 0.013 and 0.0195
  rad, were tuned on selfplay, 20 games on seeds 100 and 200 a level: on target 94.6% (Expert), 90.0 (Hard), 84.7
  (Normal), 79.9 (Easy); goalie save % 72.0, 73.8, 73.1, 76.2; goals a game 7.1, 6.55, 5.8, 5.0. Goals fall mostly
  because more shots miss; save % rises a little. 20 games is noisy (about 1.5 points either way).
- Since #333 (the bots made to play like people, `docs/BOTS.md`) every level also misses as a person does, and a level is mostly
  the head: how soon a puck changing hands is noticed, how risky a pass is tried, how often he falls for a deke, how often a
  check or Y comes (`BotMind.LEVELS`). On target now 85 / 84 / 77 / 78%, passes given away 12 / 18 / 24 / 27%.
- Untouched: goalies, people's shots (exactly at the crosshair, always),
  practice (its drills and dummies play as before whatever the setting: `Match.difficulty` stays 1 there).
- Where: Settings' Bot difficulty row (after Ice) and the join screen's Bot difficulty row under Arena (#568, Sean: "I want a similar change to
  the stacked options": up from a skater to the faction, up to it, up to the arena; left / right or A step it; a click too, on its left arrow back).
  Saved like the arena; `--difficulty=expert|hard|normal|easy` for a run (the game and selfplay), not saved. Online the
  host's: LOBBY and START carry "difficulty" (online version 43); a client's row shows the host's and does nothing,
  as its ARENA. selfplay prints a `DIFFICULTY` line (level, spread, on-target share, save %, goals a game).
- Checks: sim_tests' `_difficulty` (the setting, each level missing more from 14 m,
  the same seed the same misses, practice / goalies / passes alone), flow_check's Bot difficulty row and BOTS plank
  steps, net_check's `difficulty`.

## Onboarding defaults (#392)

From the design review (18 Dec), "Onboarding defaults: Normal bots, Easy passing on, hold one-timers, two starter
classes". The owner: "Yes, but don't limit to 2 classes. Have two classes that are beginner friendly."

- **Normal bots:** `Settings` "difficulty" defaults to 3, Normal (Expert before). Only the default moved: a settings
  file that has a level keeps it (the file writes every key, so anyone who saved anything before keeps Expert unless
  they change it). Tool runs keep no file, so a game-launched tool run plays Normal unless it passes `--difficulty=`;
  the sim tools that set `Match.difficulty` themselves, and practice (always 1), are unchanged.
- **Easy passing on:** `Settings` "easy_pass" defaults to true (still the Developer page's row; a saved Off is kept).
- **Hold one-timers:** nothing to set: holding LT as the pass comes is the only way since #375.
- **Beginner-friendly classes:** every class stays open; two carry a gold "BEGINNER FRIENDLY" tag (`UiText.BEGINNER`,
  `UiTheme.tag`): on the join screen's panel after the class name ("BEGINNER" when three or four people share the
  row), on practice's class cards beside the weight, and under the name on their compendium page (an azure ink frame).
  Claude's picks, from `docs/classes`:
  - **The Paladin** (heavy): the smite hits everyone round his strike point, no aim; with the puck his holy light makes
    him shrug off every hit for 2 s, so a beginner just skates; he can't be pinned to the boards.
  - **The Cleric** (light): her shield goes to the teammate in her crosshair or, with nobody there, the nearest one by
    itself; her armed shot curves into the corner nearest the crosshair on its own (forgiving aim); silence works by
    standing near.
  - Not picked: the Barbarian's swing and the Ranger's arrow and the Druid's roots need aim, the Rogue's wrap-around
    and the Sorcerer's mirrors and freeze range need timing or position, the Monk's tips need placement.
- Checks: flow_check's settings defaults on a fresh `Settings` and the tag on those two classes only (join panel,
  practice card, compendium page). Pictures `docs/ui/lobby_beginner_1280x720.jpg`,
  `docs/ui/compendium_paladin_beginner_1280x720.jpg`.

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

### The shot simulator (#170)

The owner: "make a simulator to test different types of shots. snap, wrist, and slap. then from different angles,
aimed at different "holes" on the goalie. I have some ideas about weak spots that are being exploited."

`tools/shot_sim.gd` (headless) puts one shooter alone against the goalie. The goalie's AI is the one from matches: it
settles 1.5 s against the carrier, cutting the angle, then reads the shot. Spots are five angles (straight, 45 degrees
and sharp, 68 degrees, to each side) at 5, 8, 12 and 18 m, inside the rink only. Holes: five-hole, glove high and low,
blocker high and low, the two pads' low corners, and short and long side. They are placed off `Goalie.parts` as the
goalie stands when the shot leaves, and each shot is aimed at the goal line in line with its hole, inside the net. It
prints goal % maps, save % by type and hole with the time the goalie had, the weakest holes, and every cell that scores
90% or more. Flags: `--types`, `--spots`, `--holes`, `--trials`, `--set` / `--moving` / `--both`, `--class`, `--csv`,
`--long`, `--list`.

(Since #217 the tool shoots the game's own three shots: "Three shots from one button" below.) Before it, the game had
one shot. The `gameNN` types were that shot at NN% of the meter. Snap, wrist and slap are only the tool's
model of the ideas in `docs/GAME_DESIGN.md` (ticket 108): a speed, a lift cap, and a warning. The warning is the
seconds of wind-up the goalie sees, and it comes off its read and slide times. Snap: 70% of the meter, no warning.
Wrist: 50%, 0.06 s. Slap: full power, 0.25 s, no late read, at most 1.2 m up. These numbers are Claude's. Nothing in
the game changed.

One full run and what it found: `docs/shots/shot_sim.md`, with the rows in `docs/shots/shot_sim.csv`. The headline:
against a set goalie, today's shot at the five-hole from 5 m scores every time from every angle, and so does a
full-meter shot from 8 m. The pads leave a 14 cm gap, the puck counts as a point with no width, and the FIVE move only
closes the gap 0.23 s after the release.

### Quick goalies with smaller pads (#196)

The owner: "let's keep the smaller pads and make the goalie more effective to compensate. i want goalies to make saves
because they react quickly enough, not because their pads take up the whole net. this adds more skill too, since
positioning, screens, redirects, etc. give an advantage." The pads went back to their size before the wider net
(ticket 150), and bot save % fell from 76% to 44% at that commit (selfplay seed 3, 6 games). Then, on shootouts: "in
NHL shootouts, shooters score about 30% of the time. so that 26% number is still fine. I think breakaways are just a
much higher percentage of shot volume in this game", so breakaway volume is the bots' ticket (209), not the goalie's.

- **Quicker.** A set goalie reads a shot at `MOVE_REACT_SET` / `REACT_SET` 0.08 s (0.13 / 0.12), and a save move is out
  in `MOVE_OUT` 0.07 s (0.1). A still-sliding goalie keeps `MOVE_REACT` and `READ_ERR_MOVING`, so catching it moving
  pays more than ever. A hard shot from far out read late (`late_read`) is late by `LATE_T` 0.36 s (0.3), so long shots
  still go in sometimes against the quicker reads (sim_tests' `_long_shots`: 10 of 40).
- **Moves timed to the puck.** A read shot's limb goes out `MOVE_OUT` + `MOVE_LEAD` (0.05 s) before the puck gets there
  (`arrive_in`), not the moment it is read. Started at once, the goalie's slide across carried the kick past, and the
  puck came in at its middle as the limb went back.
- **No holes in the moves.** The kicked pad stretches to 1.30 m (1.15), a leg reaching the post; the glove and blocker
  of a pad move sit lower (0.40 m up) so there is no slot between the kicked pad and the hand above. Standing, the pads
  are 2 cm closer: the five-hole is 10 cm (14). The pads keep their size.
- **Screens.** A skater other than the shooter within `SCREEN_W` 0.45 m of the line from the puck to the goalie, no
  further than `SCREEN_NEAR` 6 m out from it (`Goalie.screen`), makes the goalie read the shot as if moving, plus
  `SCREEN_LATE` 0.05 s.
- **Rebounds that follow the read.** A save the goalie read (its move under way, not a reflex) sends the rebound
  `READ_SIDE` 2.4 times wider (1.6 before #342) and keeps `READ_KEEP` 0.27 (0.22) of its speed, to the corner; one it met with
  its body it holds (`SMOTHER`, #342). A reflex save off the torso or the stick's paddle drops dead in front (`DEAD_KEEP` 0.08).

20 games on seeds 100 / 200 (master in brackets, the smaller pads): save % 69.3 / 68.7 (about 44-51), goals 7.9 / 8.0
a game (11.6 / 13.8), breakaways scored 25% / 27% (51% / 60%). The goals left: breakaways 45-50% of them (as a share of
all shots breakaways are about 55%: ticket 209), rebounds 33-36% (44-51% of rebound shots score: the next lever).
sim_tests restated for a goalie beaten by position: the slot shot to the top corner is sure to score only on a goalie
still sliding (`_goalie_gap`). New: `_goalie_196` (the kicked pad's slot and reach, the five-hole, screens, `arrive_in`).

### The five-hole in close (#227)

The owner: "Yes, fix it", asked whether to fix the five-hole that a 5 m snap at a set goalie scored every time (the
shot simulator after #217). It was not new: rerun on #196's own commit, the five-hole from 5 m scored 6 of 6 for the
snap and the meter's harder shots too; #196's "no exploits" averaged it in with the far spots. A real goalie squeezes
its five-hole shut against a puck in tight, so now does ours: set (`set_t` past `SET_TIME`) with the puck within
`Goalie.TIGHT_DIST` (8 m) of its net, it is `tight`, and `Goalie.parts` closes its standing pads on the middle (no gap).
Further out, or sliding, the 10 cm five-hole is there as before. Online version 35 (the skater field `tight`).

Shot simulator (`--trials=6 --both`): the five-hole against a set goalie 0 of 432 (it was the weak hole: 64% from 5 m);
one likely exploit left, the snap at the right pad's low corner from blocker45 at 5 m (6 of 6), for the shot-speed
ticket's rerun to settle. `docs/shots/shot_sim.md`, "After #227".

### Three shots from one button (#217)

The owner: "let's do this from the design doc next" (`docs/GAME_DESIGN.md`, "Three shots from one button (LT), by how
it is held"): a snap shot (a tap), a wrist shot (part way up the meter) and a slap shot (the meter's top), with the
design doc's rule "the goalie's reaction counts from the start of the wind-up it can see". The crosshair rule stays:
a person's puck goes exactly where the crosshair is, whatever the type. All numbers are Claude's (`Match.SNAP_*`,
`WRIST_*`, `SLAP_*`; bots' `Bot.SNAP_*`, `SLAP_*`).

- **Speeds (#228, the owner, from their play log: "snap should be slower than wrist, which is slower than slap. gotta
  keep in mind the tradeoff between power and reaction time here. snap shots are not fast, but they come out quick.
  wrists are in between. slap shots are telegraphed but very fast. check my logs. snap was consistently 28, wrist was
  mid 20s, slap was only 31").** The log (the Rogue): every snap 28.2 m/s, wrists 23.8-26.9, the slap 30.9. Now, for
  the Sniper / the Dangler and Rogue: snap 27 / 25, wrist 27-35 / 25-29, slap 44 / 36 (the Ranger's 48).
- **Snap** (`Match.held_shot`): LT let go within `SNAP_T` 0.15 s. It leaves on the let-go at `SNAP_POWER` 0.3 (the
  slowest shot), and the goalie gets no warning: it reads it as it read every shot before.
- **Wrist:** let go later, before the meter's top. `Match.wrist_power`: from the snap's `WRIST_LOW` 0.3 up the meter
  to `WRIST_TOP` 0.8, on the let-go; the skater skates on at full speed. The goalie sees the puck drawn
  back: `WRIST_WARN` 0.05 s sooner.
- **Slap:** held to the meter's top (0.75 s) the wind-up starts (`Skater.slap_t`, a `slap_windup` event): the stick
  drawn back, the skater slowing to `SLAP_SLOW` 0.55 of its top speed (braking `SLAP_BRAKE` 8 m/s/s). Let go any time
  before the meter empties (the fake, as before; the bar is ember on the way down and the HUD says SLAP) and it leaves
  at the class's shot speed times `SLAP_BOOST` 1.15 (#228; the Ranger's from her 42 m/s full_shot, 48), but no sooner
  than `SLAP_WINDUP` 0.3 s into the wind-up. A pass can't start meanwhile; losing the puck or the footing loses it.
- **The goalie's read** (`Puck.warn`, set in `Match._let_go`; `Goalie.ai_move`): its read and slide times start the
  warning earlier: the wind-up so far, at most `SLAP_WARN_MAX` 0.5 s, so a set goalie reads a slap at once. A slap seen
  coming is never read late (`late_read`; since #329 no plain shot is). **A screen hides the wind-up** (`Goalie.screen` as the puck leaves): no
  warning at all, plus the screen's own `SCREEN_LATE` (#196's tuning is
  untouched). One-timers and the Monk's tips have no wind-up (`type` "one_timer" / ""), as before.
- **On screen:** the HUD's word beside the bar (`CrossHair.shot_word`: SNAP, WRIST, SLAP); the skater draws the stick
  back only to `SkaterView.WRIST_DRAW` 0.4 of the wind-up clip for a wrist shot, and the whole clip for a slap
  (`docs/skaters/shot_windups.jpg`: `scene_shot.gd --cells=windup_half,wrist_top,slap_start,slap --view=side`).
  Online the skater's `slap_t` and the puck's `shot_type` / `warn` go in the snapshots (online version 33).
- **Bots** (`Intent.shot_type`, `Bot.shot_type`): a snap with the puck on the stick under `SNAP_HAD` 0.6 s (off a
  pass, a rebound) or within `SNAP_NEAR` 7 m; a slap from `SLAP_FAR` 12 m out with nobody within `SLAP_ROOM` 5 m and a
  teammate in front of the net (only the point shot, #209, meets that); else a wrist shot. A first try let bots slap
  from 10 m with no teammate in front: 1 goal in 57 slaps.
- **The play log** records the type on every shot release (`shot`, `warn`, `hidden`) and the power that type left with;
  selfplay ends with a SHOT TYPES table (`tools/shot_kinds.gd`).
- **Tests:** sim_tests' `_shot_types` (release timing, power, the goalie's read per type, the slowdown, a screened
  slap, no late read on a slap, the crosshair, bots); log_check's #217 steps.

20 bot games on seeds 100 / 200, master (with backwards skating, ticket 216) against this branch:

| | master | three shots |
|---|---|---|
| goals a game | 5.1 / 5.5 | 5.3 / 4.8 |
| shots a game | 19.8 / 18.7 | 20.8 / 18.9 |
| save % | 73.1 / 69.3 | 73.9 / 73.9 |
| breakaway share of shots | 46% / 45% | 40% / 45% |
| goals by kind, % (rebound / pass / deke / breakaway / point) | 38 / 17 / 4 / 35 / 1 and 42 / 16 / 7 / 31 / 3 | 31 / 15 / 7 / 44 / 1 and 40 / 18 / 2 / 38 / 0 |
| breakaways scored | 19% / 20% | 27% / 21% |
| shots by type (snap / wrist / slap / one-timer) | one shot | 264 / 142 / 2 / 7 and 216 / 153 / 2 / 8 |
| scored by type | | snap 31% / 37%, wrist 13% / 8%, slap 0 of 4, one-timer 6 of 15 |

The shot simulator on the real types (6 trials, `docs/shots/shot_sim.md`, "After #217"): save % set / moving: snap
88.2 / 82.0, wrist 94-96 / 84-88, slap 96.8 / 96.8. Likely exploits: the snap at a set goalie's five-hole from 5 m at an
angle (and pad_r from 45 degrees), 6 of 6; master's own shot already does that from those spots.

Seed 3, 6 games: 4.8 goals a game, save % 70.7, problems 0. Snaps make about 80% of the goals: bots snap every rebound
and every shot taken within 0.6 s of getting the puck, as the design says the snap is for. A wrist shot is read
0.05 s sooner and leaves a little softer, so it scores less. Bots hardly ever slap now (the point shot with a
teammate in front); before the master merge, slapping from 10 m with nobody in front gave 1 goal in 57.


### Which way he faces to shoot, and which way the stick winds up (#443)

Sean: "The player's skates should continue in the direction they are going, a wrist shot should not have much stick
"windup" they won't raise the stick much, and for a snap it will be basically none. Also the stick should wind up to hit
the puck from the direction the puck is actually going to go. ... After the "great shot" indicator on the meter, the
player's model should rotate around to square up with the puck to shoot with their handed side ... You cannot shoot a
backhanded slap shot." And: "the player would be skating backwards during a slap shot that would have gone as a back hand
wrist shot", "turn the shortest distance ... at most they will only rotate 180 degrees".

- **The body (sim, `Skater._face_target`).** Until the GREAT band ends he faces the way he skates, not the aim, and the shot
  goes off across him, forehand or backhand; only an aim more than `SHOT_SIDE` (100 degrees) round turns him, and just
  as far as that needs. Past the band (`Skater.square_up`) he turns to the aim, the short way, at `BODY_TURN`: half a turn
  takes 0.45 s and the soonest a slap can leave is 0.49 s later, so it is always squared up. He holds it through the
  follow-through. One-timers and passes turn to the aim as before. Aim is untouched: the puck goes where the crosshair is.
- **The stick (view, `scripts/view/shot_stick.gd`).** The blade is drawn straight back from the puck, away from where the shot
  goes (`Skater.shot_way`, sent online): 5 cm for a snap, up to 22 cm and 5 cm off the ice for a wrist shot, then through
  and out after the puck. The slap keeps its wind-up. No clip, so every look has it and the legs skate on.
- **The skates (view, `SkateLegs.track`, `turn_under`).** While he shoots or passes the legs stay on the line he is going, the
  hips part of the way. Under a slap that would have been a backhand (`AWAY`, 34 degrees or more) they pivot, the same way
  round as the body, to skate backwards.
- **Bots** play by the same rule; they still wait until they face within 0.8 rad of the shot (a Monk in his burst doesn't).
  30 matches each on the same seeds: goalies saved 66.3% of on-target shots, 67.2% before.

### Perfect shots (#329)

Sean: "Instead of slowing down the goalies reaction time when shooting from distance, make a small zone on the shooting
bar where if you get it in the 'perfect' zone it will do a significantly faster shot." The owner: "And for perfect zones,
add one for wrist shots in addition to slap shots." So long goals no longer come from a roll nobody sees: they are earned
on the meter. All numbers are Claude's (`Match.PERFECT*`, `Goalie.FOOL*`, `BotMind.PERFECT_FROM`).

- **No dice.** `Match._let_go` no longer rolls a late read for a plain shot (`Goalie.late_read`, `late_by`: only the
  armed shots still do, as before: the Ranger's rocket, and the Cleric's guided shot, which without it beat a set goalie 0
  times in 32). Screens, smoke, sold fakes and the deadeye are untouched.
- **Two gold bands on the meter** (`Match.PERFECT`, `held_perfect`), each crossed once a hold. The wrist shot's on the way
  up: LT held 0.50-0.55 s (4 ticks, the bar two thirds to three quarters full, 0.2 s short of the top). The slap's on the
  way down: 1.10-1.17 s (5 ticks, the bar half empty), just past the least wind-up (`SLAP_WINDUP` ends at 1.05 s), so it
  leaves the moment LT is let go. Between and round them the shots are the plain ones. In the owner's play logs 4% of 439
  let-goes fell in the first and under 1% in the second, so neither comes by accident or by mashing. No band with a guided
  shot armed (the magic steers that one), nor for a one-timer. Since #364 the slap's band is the meter's peak and a guided
  shot has the bands too; since #370 the wrist's is the GREAT shot, bronze (below, "The perfect slap at the peak").
- **Speeds** (`PERFECT_BOOST`, times the class's slap): the perfect wrist 1.05 (the Ranger 51 m/s, the Rogue 37), the
  perfect slap 1.25 (60 / 45), the fastest shot in the game. Both go exactly where the crosshair is.
- **The goalie is fooled, never frozen** (`Goalie.fool_by`, rolled once from the match's RNG as the shot leaves). Speed
  alone can't beat a set goalie from 16 m. So from range it may go the wrong way: it moves at once, body and limb, to the
  far side of itself from where the puck is going, till it sees it. The chance is none inside `FOOL_FROM` 9 m, all of it
  from 12 m: `FOOL` 0.30 for a wrist, 0.44 for a slap. From further out it sees it sooner (`FOOL_SEES`: up to 0.8 s before
  the puck gets there at 30 m), so it often comes back in time. A shot within `FOOL_BODY` 0.45 m of its middle fools nobody.
- **Close in** a perfect wrist shot is drawn back for longer (`PERFECT_CLOSE` 0.12 s inside 8 m, the usual 0.05 from 12 m):
  at 51 m/s it would otherwise be a sure thing from the slot.
- **On screen:** each band is drawn where it really is, the slap's only once the bar has turned (`CrossHair.band_now`);
  the band lights up while the bar's end is in it. Hit: a gold burst off the bar and PERFECT! under the crosshair
  (`perfect_hit`), a gold streak behind the puck (`PuckView.PERFECT_COLOR`) and the shot's own sound deeper and louder with
  the ice's ring on top (`Audio`). Practice's Shooting drill counts them ("12 SHOTS, 3 PERFECT").
- **Bots** hit it now and then, a wrist shot or a slap from 10 m or more: Easy 2%, Normal 9%, Hard 18%, Expert 30%
  (`LEVELS`' `perfect`).
- **Online** (version 51): the meter a friend sees is drawn a few ticks and the lag behind the host's, so on the host's count
  they would always miss the band. Their PC sends the hold their own meter showed as they let go (INTENT's power byte, said
  again every tick, so a lost packet loses nothing; `Intent.held`), and the host uses it for the bands alone, when it is
  at most `HELD_LAG` 0.5 s behind its own count, and no further from it than the lag the host measures (#547,
  `NetGuard.fair_held`). A perfect wrist let go after the host's meter has turned is still that.
- **The play log** has `perfect` on every shot release, the match's stats `perfect_wrists` and `perfect_slaps`, and
  selfplay's SHOT TYPES table a row for each. Tests: sim_tests' `_perfect_shots_329`.

A set goalie, the Ranger's shots at the four corners, goals % by distance (`goalie_probe.gd --part=long`; before: 60 shots a
cell, a fifth of them beside the body; after: 96, `--corners`):

| shot | m/s | 8 m | 12 m | 16 m | 20 m | 25 m | 30 m | 36 m |
|---|---|---|---|---|---|---|---|---|
| snap, before / after | 26 | 2 / 0 | 10 / 0 | 15 / 2 | 17 / 1 | 2 / 2 | 0 / 4 | 0 / 0 |
| wrist | 32 | 3 / 0 | 12 / 0 | 10 / 0 | 12 / 6 | 0 / 4 | 2 / 1 | 0 / 0 |
| slap | 48 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| rocket (untouched) | 37-41 | 8 / 3 | 18 / 21 | 23 / 29 | 23 / 20 | 22 / 26 | 18 / 21 | 25 / 30 |
| **perfect wrist** | 51 | 0 | 22 | 35 | 35 | 15 | 7 | 14 |
| **perfect slap** | 60 | 0 | 35 | 42 | 52 | 24 | 22 | 11 |

The goalie moved before the puck came for every plain and perfect shot from 12 m out but 1 in 100 of the perfect slaps from
12 m (before, up to 18% of snaps and wrists from 12-16 m met a goalie standing still). The Rogue's (37 and 45 m/s) score the
same within a few points: what beats the goalie is the wrong way, not the speed.

Bots, 20 games on seed 100, master in brackets: 4.5 goals a game (4.8), save % 75.3 (72.8), problems 0. They hit 45 perfect
shots (2 a game, 44 of them wrist shots) and 4 went in; 7 of the 90 goals came from 12 m or more, of 168 shots from there.

### The perfect slap at the peak, perfect abilities and faster shots (#364, #365, #370)

Sean: "The perfect shot should be at the very end of the wind up timer. This should be the fastest shot (outside of
abilities boosting it)", "A perfect shot should also boost the speed of abilities" (#364) and "Bump up the speed of all
shots by about 10 MPH (not including passes)" (#365).

- **The band** (`Match.PERFECT[SLAP]`): first the wind-up's last 5 ticks before the fake, then (Sean: "I want the
  "perfect" shot to be at the peak of the triangle, not all the way at the bottom") the meter's peak: LT held 0.77-0.83 s,
  the 5 ticks after it tops out (starting a tick past the top, so a float's rounding never makes it a wrist shot). Let go
  there, the slap leaves after its `SLAP_WINDUP` like any slap, the goalie warned for that wind-up. On the bar the gold band
  shows at the top end once the GREAT band is behind (`CrossHair.band_now`). A bot's perfect slap winds up as long
  (`_slap_tick`).
- **GREAT and PERFECT** (#370, Sean: "Make the current "wrist perfect" shot be a "great" shot, and the one at the end be the
  "perfect" shot. Great should have a slightly different color on the band than perfect. Great should also not go as fast
  as perfect"): the wrist's band, its burst and its word are GREAT, bronze (`CrossHair.GREAT_BAND`, `CompendiumArt.BRONZE`;
  Claude's pick: silver would vanish on the filling bar's frost); the slap's PERFECT, gold. The great shot was already the
  slower (1.05 against 1.25 times the class's slap). In the sim both are still `perfect` (the shot event's `type` says
  which). The perfect slap was already every class's fastest shot (1.25 times its slap, the perfect wrist 1.05);
  `_shots_364` pins it.
- **Abilities** (`Match.boosted`, `shot_speed_of`): let go in a band, the Ranger's rocket leaves at `PERFECT_BOOST` times
  its own speed at the meter's top (before: the faster of the rocket and the plain perfect shot), the Cleric's guided shot
  has the bands now (bots' too), the Barbarian's blast had them already. The meter's gold burst shows for all three; a
  rocket's streak stays green. Her rocket adds little over her slap (its cap is 1.7 m/s above her slap), so a perfect
  rocket is 0 (10 m in) to 1.6 m/s (26 m out) faster than her plain perfect shot.
- **Faster shots** (`SHOT_EXTRA` 4.47 m/s, 10 mph, added once as a shot leaves, never multiplied: `shot_speed_for`,
  `perfect_speed`, `boosted`): snaps, wrist shots, slaps, one-timers, the perfect ones, the rocket (`ROCKET_SPEED` 54.47 and
  its start), the blast, the guided shot, the Monk's tips' least (`TIP_SLOW` 22.47), the Rogue's tuck
  (`Wraparound.SHOT_SPEED` 20.47). Passes (A, the drop pass) and the goalie's clear (`Goalie.CLEAR_SPEED` 26: not a shot) as
  they were.

Speeds in mph (m/s times 2.23694), before / after; the Paladin, Sorcerer and Cleric share the Barbarian's numbers:

| class | snap | wrist, low-high | perfect wrist | slap | perfect slap |
|---|---|---|---|---|---|
| Barbarian, Paladin, Sorcerer, Cleric | 55 / 65 | 55-64 / 65-74 | 81 / 91 | 77 / 87 | 96 / 106 |
| Rogue | 55 / 65 | 55-65 / 65-75 | 84 / 94 | 80 / 90 | 100 / 110 |
| Monk | 56 / 66 | 56-67 / 66-77 | 86 / 96 | 82 / 92 | 103 / 113 |
| Druid | 57 / 67 | 57-69 / 67-79 | 89 / 99 | 85 / 95 | 106 / 116 |
| Ranger | 57 / 67 | 57-71 / 67-81 | 113 / 123 | 108 / 118 | 135 / 145 |

| shot | before | after |
|---|---|---|
| rocket from 10 m: snap, wrist (top), slap | 66, 82, 108 | 76, 92, 118 |
| rocket from 26 m: snap, wrist (top), slap | 71, 91, 111 | 81, 101, 121 |
| perfect rocket, wrist / slap, 10 m | 113 / 135 | 123 / 145 |
| perfect rocket, wrist / slap, 26 m | 113 / 135 | 125 / 149 |
| blast | the Barbarian's row, 80% after a defender (slap 62) | the same (slap 70) |
| guided, a bot's (75% of the meter) | 61, no perfect | 71; perfect 91 / 106 |
| the Monk's tip, at least (85% of the shot) | 40 | 50 |
| the Rogue's wrap-around tuck | 36 | 46 |
| the goalie's clear | 58 | 58 |
| passes: tap, full, the meter's bottom; drop pass | 34, 54, 20; 2 | the same |

20 games each on seeds 100 / 200, before (master with this round) / after both tickets: goals a game 3.8 / 3.8 then
5.0 / 5.0, save % 78.8 / 79.6 then 73.9 / 73.5, shots 24.1 / 25.1 then 25.5 / 25.4 a game, rockets scored 7 / 4 then 7 / 5,
problems 0. The bots' perfect shots (almost all wrist shots) went 44 / 42 to 60 / 47, 4 / 9 goals then 7 / 5. Shot
simulator (6 trials, `--both`), save % against a set / moving goalie, before then after: snap 97.6 / 86.4, 95.0 / 84.5;
wrist at half 99.3 / 87.8, 98.6 / 84.7; wrist at the top 98.1 / 85.4, 97.2 / 84.0; slap 98.0 / 97.8, 98.3 / 97.3; perfect
wrist 91.2 / 84.0, 90.2 / 83.2; perfect slap 85.6 / 85.5, 85.4 / 86.7 (the goalie has 0.63 s of it now, 0.44 before). The
snap from 5 m at a set goalie scores 14.6% (7.4%), and one new 6-of-6 cell: a snap from 5 m straight on at its right pad;
the perfect slap from 18 m straight on at the long side scored 6 of 6 before and after.

### The crosshair looks through the goalie (#269)

Sean: "When I try to make a shot at the left side of the net while it is impossible to shoot low. In addition it seems
impossible to score that way." "Left" was the shooter's left looking at the net, which is the goalie's right, its
blocker side (the other reading, the goalie's left, is the glove side, where low shots went in as aimed).

The cause was the aim, not the goalie. `Aim.resolve` stopped the crosshair's ray on a goalie, modelled as an upright
cylinder 0.7 m round and 1.7 m tall, and the shot went exactly there. The camera sits 2-3 m up over the stick-side
shoulder and 5.4 m back, so from the slot the ray to a low corner passes the goalie's plane 0.6-0.7 m up. On the
glove side that is under the glove (0.70 m up); on the blocker side it is in the blocker (from 0.55 m) and inside the
cylinder. A right shot's crosshair on the low left corner met the goalie 0.8-0.9 m up and the puck flew there, chest
high, into the goalie; the low right went in low. A left shot had the same on its right. Measured with the goalie
sliding across (sim_tests' new `_low_corners_269`, 40 shots a corner a hand): right shots low left 2 goals, low right
17; left shots 17 and 5. The puck itself was never stopped by anything invisible: with no goalie it crossed the goal
line exactly at the crosshair from every spot, both hands, both ends.

Now the crosshair looks through the goalies (as a charged barbarian's looks through skaters, #208): the shot goes
exactly to the spot on the net the crosshair covers, and the goalie stops it only if its parts (`Goalie.parts`) are in
the puck's real path, which starts low on the blade, not at the camera. What the goalie hides from the camera is not
what it hides from the puck. After: right shots 12 and 17, left shots 17 and 17 of 40; every low corner crosses the
goal line within 3 mm of the crosshair. A set goalie still saves the low corners from 5.5-7 m (that is #270's
question, scoring from range). Skaters still stop the crosshair (a pass to the blade); goalies no longer do, so a
crosshair on a goalie with nothing behind it goes on to the ice, the boards or the air behind it.

### Good shots from range go in sometimes (#270)

Sean: "Generally scoring from medium distance (near the hash marks in front of the net) or from long range (near the
blue line) seems way too hard without a perfect shot, even when using powers."

The cause: a late read hardly mattered. A goalie's positioning followed the puck in flight from the moment it left
(out from the middle of its net toward the puck), read or not, so it slid with every shot for free; the reaction time,
the late read (#99) and the abilities' late reads only delayed its save move. From the hash marks it had cut the angle
and the read came on time; from the blue line a late read of 0.36 s still left it time to slide across and save.
Measured before (shot simulator, 6 trials, goal % of on-target shots at 8 / 12 / 18 / 20 m): a set goalie 0.8 / 2.5 /
0.6 / 1.9%, a moving one 16.5 / 4.1 / 3.1 / 6.5%; sim test `_range_270` (good wrist shots, 30 m/s, 70% of the way to a
post, at a set goalie): 2 of 80 from 10 m, 1 of 80 from 20 m.

What changed (Claude's numbers):
- **A shot it hasn't read, it doesn't see** (`Goalie.unread`): until REACT (REACT_SET when set) plus the shot's
  `read_late`, the goalie carries on as it was, no tracking, its facing kept. A shot read on time it follows as before.
  This one rule covers every late read: from range, the Ranger's deadeye, smoke, a
  sold fake.
- **The late read from the hash marks to the blue line** (`Goalie.late_read`): none inside `LATE_FAR.x` 6 m, all of it
  from 10 m (8-20 m before), fading out again from `LATE_FADE` 16 m to none from 24 m (centre ice is the Ranger's
  rocket's range); hard from `LATE_HARD` 16-30 m/s (18-34: a wrist shot now counts nearly in full); at most `LATE_MAX`
  0.2 (0.6). 0.3-0.4 with the new rule took bot save % to about 66.
- **How late** (`Goalie.late_by`): `LATE_T` 0.36 s, or later for a long shot, so it reads it only `LATE_LEFT` 0.12 s
  before the puck gets there.
- **The deadeye** (`Match._rocket_shot`): `RANGE_CHANCE` 0.9 times the edge squared (0.75 times the edge), at least
  `late_by` late. With only `RANGE_LATE` on top it fell to 8% from 25-30 m (the goalie's own late read, which used to
  come on top of it 60% of the time, is gone out there); with 0.45 s the bots' rockets scored 54%.

After (same measurements): set 2.0 / 6.5 / 5.7 / 5.1%, moving 17.6 / 10.9 / 12.7 / 14.4%; from 5 m unchanged (3.8% set,
18.5% moving); no likely exploits. `_range_270`: 5 and 11 of 80 (22 of 80 from 5 m, as before). Bots (20 games, seeds
100 / 200): save % 70.4 / 68.9 (71.7 / 72.3 before), goals a game 7.7 / 8.3 (6.8 / 7.4); goals from 8-24 m 46 / 45
(26 / 27), from inside 8 m no more (63 / 65 against 63 / 80); breakaways scored 24% / 24% (18% / 17%: a breakaway is any unpressed shot, and
most of the new ones are from range); rockets scored 36% / 41% (42% / 36%). The deadeye test (`_deadeye`, a set
goalie, 25-30 m) 32% of armed rockets (47%). The with-the-puck abilities' wrist shots from 18-20 m: the rocket at a
set goalie 24-25% (0-2%), the guided shot 8-16% (3%), and against a moving goalie every ability 14-36% (0-17%).

### Long shots are always read in time (#274)

Sean: "There is a bug where the goalie is not reacting at all when the shot comes from too far away. I can shoot the
puck using the ranger's power from center ice and it just goes right in without the goalie doing anything." Since
#270 a goalie didn't move for a shot it hadn't read, and the deadeye's late read from centre ice came 0.1 s before the
rocket arrived (`LATE_T` 0.36 s and `RANGE_LATE` were floors under it); a goalie sliding as she shot slid on away from
it. In the new sim test (`_centre_ice_274`: 36 armed rockets from 29 m, at the four corners from three angles) a
sliding goalie moved for 3 and let in all 36.
- **A late read never comes too late to move** (`Goalie.late_cap`): from `LATE_CAP` 22 m out it comes at least 0.08 s
  plus its reaction (`REACT` 0.165 s) before the puck gets there, whatever adds to it.
  Closer in nothing changes (#270's hash-mark and blue-line shots).
- **An unread shot, it plants** (`Goalie.unread`'s goalie stops where it is instead of carrying on as it was): mid-slide
  it no longer slides away from a long shot. (Squaring up to the shooter instead let more in.)
- **The deadeye fools it instead** (`Match.RANGE_ERR` 0.55 m, 0.15 before): the goalie moves for the rocket, to the
  wrong spot more often, so the Ranger from centre ice is still a threat (the owner, #198: "you get a body on her at
  center ice or she'll make you pay").
Claude's numbers. After: `_centre_ice_274` a set goalie moves for 34 of 36, 11 score; a sliding one moves for 33, 16
score. `_deadeye` (a set goalie, 25-30 m) 32% of armed rockets (32%). Shot simulator, armed rockets, set / moving: 29 m
6.9 / 18.1% (25.0 / 94.4%), 26 m 2.8 / 16.7% (41.7 / 72.2%), 20 m 38.9 / 25.0% (27.8 / 38.9%). Bots (20 games, seeds
100 / 200): save % 76.7 / 72.9 (70.4 / 68.9), goals a game 5.9 / 7.0 (7.7 / 8.3), rockets scored 21% / 26% (36% / 41%);
problems 0. The plain shots' range table from 12 m out against a moving goalie is a few points under #270's (the plant).

### The goalie reads the puck's real way (#347)

The owner, about the Cleric's guided shot aimed away from the net: "I'd rather improve the goalie so it can stop this. A real
nhl goalie would stop a shot on a 3 second fixed path about 100% of the time". Then: "have the goalie track curving shots but less accurately ... I want a very curvy shot close to the net to be hard to stop.
But a shot from the opposite goal should be stoppable".

Before, the goalie read a guided puck as flying straight at its corner and stood on that line; the puck came in round it and
scored 24 of 24 from any distance when aimed behind her. It had the time (0.5-1.7 s) and spent it in the wrong place. The shot
is as it was; only the AI goalie changed (Claude's numbers):
- **He knows the way it will go** (`Goalie.guided_path`): as it leaves, a copy is flown on once with the puck's own steering
  and physics (`Puck.fly_ahead`, what `would_score` costs) and kept on the puck (`Puck.flown`). He stands in that way
  `PATH_STAND` 0.5 m short of where it crosses the goal line (nearer for one dropping in from above: where it has come down
  to `PATH_TOP` 1.4 m, in reach of his hands; by the height he judges, so close in he is out too far), faces back along it (up the ice for one dropping in from above)
  and times and picks his save move from where it meets his front (`_path_cross`). It is good while the puck is where it
  says, tick by tick, so a touch or a freeze drops it by itself; a copied match flies the same one; online only the host's
  goalies use it, and it isn't sent.
- **But misjudges the bend** (`Goalie.curve_off`): he takes the puck to have come round further than it has. The error is a
  share (one across, one up, 0 to 1, drawn once as it leaves: `Puck.curve_miss`) of `CURVE_MISS` 8 m for each radian its way
  still has to turn to its corner, times e^(-t / `CURVE_WATCH` 0.8 s) for the t he has watched it. Asked again every tick, so
  his guess closes in on the puck smoothly. From close in he has to commit while it still bends hard; from far out the
  little bend that is left and the long look make it next to nothing. One flying straight he reads as any shot. (Its read
  used to come 0.04 s late for the curve, `GUIDE_LATE`: gone, this is instead of it.)
- **No step out against an armed Cleric** (`cut_angle`): the gold glow is on her blade, and there is no angle to cut on a
  puck that bends round.
- **Any loose puck going in is read like a shot** (`_spot`, `going_in`): at `IN_SPEED` 6 m/s or more toward the goal line,
  bound between the posts and under the bar (give or take `IN_WIDE` 0.1 m), `IN_LATE` 0.05 s later than a shot, from when it
  left or from when its way turned in (a bounce, past the man it was for). A pass at a corner was never read before. Not a
  pass going anywhere else, nor one a skater will take first (`_taken_first`: within `IN_TAKE` 1 m of him as it goes by), nor
  a frozen puck. A teammate's pass at its own net he stops too. A pass starts with no late read or misread left from the
  last shot.

`tools/goalie_probe.gd -- --part=curve --n=12`: goals of the shots that went in or were stopped (from in front up to 2.5 m to
the side, half snaps, half wrist shots, half armed 0.75 s before), by how far off the net the crosshair was:

| from | set: 0 deg | 45 | 90 | 180 | sliding: 0 deg | 45 | 90 | 180 |
|---|---|---|---|---|---|---|---|---|
| 4 m | 0 of 48 | 33 of 48 (69%) | 33 of 48 (69%) | 37 of 48 (77%) | 24 of 48 (50%) | 29 of 48 (60%) | 29 of 48 (60%) | 31 of 48 (65%) |
| 6 m | 0 of 48 | 36 of 48 (75%) | 35 of 48 (73%) | 36 of 48 (75%) | 24 of 48 (50%) | 38 of 48 (79%) | 43 of 48 (90%) | 39 of 48 (81%) |
| 8 m | 2 of 48 (4%) | 21 of 48 (44%) | 20 of 48 (42%) | 19 of 48 (40%) | 19 of 48 (40%) | 36 of 48 (75%) | 39 of 48 (81%) | 32 of 48 (67%) |
| 12 m | 6 of 48 (12%) | 20 of 48 (42%) | 21 of 48 (44%) | 8 of 48 (17%) | 1 of 48 (2%) | 15 of 48 (31%) | 14 of 48 (29%) | 9 of 48 (19%) |
| 18 m | 1 of 48 (2%) | 3 of 48 (6%) | 4 of 48 (8%) | 1 of 48 (2%) | 2 of 48 (4%) | 3 of 48 (6%) | 2 of 48 (4%) | 1 of 48 (2%) |
| 25 m | 0 of 48 | 0 of 48 | 0 of 48 | 0 of 48 | 0 of 48 | 0 of 48 | 0 of 48 | 0 of 48 |
| 40 m | 0 of 48 | 0 of 48 | 0 of 48 | 0 of 48 | 0 of 48 | 0 of 48 | 0 of 48 | 0 of 48 |
| 55 m | 0 of 43 | 0 of 38 | 0 of 25 | 0 of 25 | 0 of 43 | 0 of 38 | 0 of 25 | 0 of 25 |

A's pass at the far corner, 8 to 29 m (`--part=net`): 0 of 384 (336 of 384 before); the same puck as a shot 7 of 384 (as
before).

Bots aim the guided shot at the net and don't pass at corners, so matches don't move: 20 games on seed 100, 4.8 goals a game (4.8),
save % 73.5 (72.8), problems 0. Tests: `_goalie_347` in sim_tests.

### The goalie reads the skater (#356)

The owner: "I'd prefer if the goalie tried to match or predict the skater like a human. Then the shooter can maybe play a
mind game, slow down, and shoot the other direction." Before, the goalie followed the puck's position each tick, so it
trailed a puck carried across by 0.1-0.2 m, and whether he braked or not made no difference: from 5 m a skating carrier
scored at either low corner 8 or 9 times in 10, from 8 m next to never. The numbers are Claude's (`Goalie.READ_*`).
- **It goes where he is going** (`read_carrier`, `read_lead`): it sees his skating as it was 0.2 s ago (the mean over 0.07 s),
  thinks he has kept it up since, and plays the puck's line from 0.1 s ahead of that. Against steady skating it arrives
  with him. Going across with him (over 1 m/s, within 0.3 m of his line, and he hasn't got further than it thought) it
  also reads his shot sooner than a goalie caught sliding: 0.035 s from 5.5 m in, none from 8 m out (`READ_CLOSE`: with
  it there too, shots on the move from 8 m scored 6 / 17%). Not through a screen (#196).
- **Speed up and it is behind, as before.** A burst across, from standing or out of a straight drive, has it play the
  puck itself as it did before, not where he was a moment ago, and with no early read.
- **Brake or cut back and it goes too far** (`bitten`): for that 0.2 s it slides on to where he would have been, 0.15-0.3 m past
  the puck's line, then pushes back. Sliding, it isn't set, and from 7 m out it reads a shot back to the side it left
  about 0.045 s later, less closer in and none from 5 m (`READ_BITE_NEAR`: with it from 5 m too, braking and shooting
  back went in 9 times in 10, low and high). A shot to the side it is sliding to is read as by one going with him. Both
  reads vary by up to 0.1 s either way, a fresh roll a shot.
- **Stop dead and it plants** (`held`): once he has stood still for 0.1-0.22 s (rolled for each carrier, from where he got
  the puck: not the match's dice) it sees he has stopped, plants where it is (no further than its read had taken it) and
  is back on his line 0.2 s later, sliding no faster than 1.5 m/s and set on the way (`READ_STOP`, `READ_SETTLE`,
  `READ_SET_V`). Before the owner's "tone it down" it edged back at 0.4 m/s and was set only under 1 m/s: stopping dead
  and shooting back went in 94% from 5 m (48 before #356), the goalie set one time in five.
- **His skating, not his hands.** A dangle moves the puck and not him; a deke (X) is read as the way he was going before it.
  The goalie follows the puck through both, as it did.
- **It bites once.** Fooled a second time within 1.5 s (short of where it thought again, or now the other way), it stops
  guessing at once and goes with him as he skates now (0.1 s ahead of the puck, no delay) until that has passed: wiggling
  the stick doesn't send it from post to post, nor leave it trailing him. Only fakes where it reads him at all count.
- **Only where it matters:** all of it up to 9 m from the net, fading to none at 15 m, and none within 1.5 m of the goal
  line. It is never led further across than 1 m from the middle of its net (unless the puck's own line takes it there).
  Passes across, one-timers, shots in flight and a person in goal are as they were.
- The read lives in `Match.goalie_read`, on the PC that runs the match: nothing new goes over the network.

Wrist shots at the low corners, the puck 5 / 8 m out, skating across at 6 m/s (goals %, before in brackets; both hands and
both ways together, 192 shots each):

| he | at the corner he is going to | back at the side he left |
|---|---|---|
| stands still | 0 / 0 (0 / 0) | 0 / 0 (0 / 0) |
| shoots on the move | 56 / 26 (94 / 1) | 53 / 32 (82 / 0) |
| brakes 0.25 s first | 34 / 22 (86 / 0) | 72 / 53 (83 / 1) |
| brakes 0.35 s first | 48 / 22 (88 / 0) | 78 / 57 (84 / 1) |
| cuts back 0.25 s first | 45 / 23 (91 / 1) | 72 / 56 (90 / 1) |
| cuts back 0.35 s first | 47 / 22 (88 / 0) | 69 / 45 (82 / 0) |
| stops dead (0.4 s), stands 0.25 s | 32 / 1 (44 / 1) | 60 / 0 (48 / 0) |
| from standing, bursts across 0.45 s | 47 / 0 (47 / 0) | 43 / 0 (43 / 0) |

From 5 m, stopping dead and shooting back at the side it left goes in 60% (94% before the owner's "tone it down", 48
before #356): the goalie is set at the shot 59% of the time (21% before, 49 before #356), 0.2 m past his line. The side
it slid to went from 46 to 32 (44 before #356). Every other row is as it was.
The whole table, high corners and 12 m too: `docs/goalies/README.md`, "Skating across". Bots: 20 games on seed 100, master in brackets: save % 75.7 (72.6), goals a game 4.7 (5.1), problems 0. Merged with #347, #348 and #352: save % 79.3 (master about 73), goals a game 4.0.
sim_tests: `_goalie_reads`.

## Controls (first build)

| | Gamepad | Keyboard + mouse |
|---|---|---|
| Skate | Left stick (camera-relative) | WASD |
| Aim / camera | Right stick | Mouse |
| Shoot (exactly at the crosshair; #217: tap = snap, hold = wrist, full meter = slap) | LT | Left mouse or Q |
| Pass (hold for power; the left stick's way, relative to the skater; #86) / without the puck, held: block on one knee (#154) | A | Space |
| Sprint | RT | Shift |
| Body check (no puck; where the left stick points; #75) | LB | E |
| Stick check (no puck; where the left stick points; #77, #294) / deke (with the puck) | X (+ left stick) | Right mouse (+ WASD) |
| Hockey stop | B | Ctrl or C |
| Skate backwards (held, without the puck; #216) | RB | Z or the mouse's back side button |
| Class ability (the character's own fantasy move; see "Class abilities") | Y | V |
| Quick turn (camera swings round 180 degrees) | R3 (right stick click) | R or middle mouse |
| Puck cam on / off (the camera follows the puck) | L3 (left stick click), only with Settings' "Puck cam on L3" on (#109; off by default) | F (always) |
| Pause | Start | Esc |
| Scoreboard, in a match (#295): up while held | Back (Select) | Tab |
| Puck back, practice only (#85): the puck onto your stick wherever you are | Back (Select) | G |

**Dash, class ability, puck cam** (#62, the owner: "next up i want to remove focus on puck from Y, keep it on L3. and
rename what is currently on A to "Dash", since that's what they are for the most part. "Class ability" will go to Y and
be more like a fantasy ability."). A / Space was called Dash wherever a player read it until #86 made it the pass
(below; `Intent.special` and `special_cd` are gone). Y / V is the class
ability: each character's own (`Skater.ABILITIES`, by look), and Y does nothing in a match for a skater without one.
On the join screen Y swapped the factions until #114 made each side's faction a picker (Y does nothing there now). The puck cam is L3 / F only. Claude's choices: V on the keyboard (free,
between C and Space, melee in many shooters; the check tickets' buttons X / E and RB / right mouse stay
untouched; #77 left RB free); the practice strip shows the ability's row, named for it, only for a skater that has one. Online, INTENT
carries the ability press as a third counter, like the check and the dash (online version 4).

**Puck cam on L3** (#109, the owner: "add a toggle for puck cam on L3. I keep hitting it by accident."). A Settings row,
"Puck cam on L3", On / Off, kept in the settings file (`l3_puck_cam`, section `controls`). Off by default (Claude's
pick, since the owner hits L3 by accident): L3 then does nothing (`Controls.l3_cam`, set by `Game.apply_settings`); F
on the keyboard toggles the puck cam either way. The pause card and practice's columns say "L3 off" in place of the
button while it is off. The settings screen's rows are 46 units tall, on short pages (#465,
`Settings.PAGES`), so they fit the smallest window.

**Shooting modes** (#33, the owner: "Make a developer section in settings. In there, make a setting to switch between
shooting modes. Then make a new one where holding LT slows down how quickly you aim with RS, which makes it easier to
make small adjustments"). Settings, DEVELOPER, Shooting mode:
- **Classic**: the right stick aims at the same speed whether LT is held or not.
- **Precision**: while LT is held (the meter filling, or calling for a pass or a one-timer), the right stick turns the
  camera at the "Precision aim speed" setting's share of its speed. The default is 40%, adjustable from 10% to 90%.
  The slow-down eases in and out over 0.08 s so the crosshair doesn't jolt.

The puck still goes exactly where the crosshair is in both modes. The mouse is the same in both; it is already as fine
as the hand. Each play log's start line names the mode and the speed, so a playtest can be read against them.

**Developer overlays** (#169, the owner: "make a developer mode toggle that turns on indicators for passing direction
(an arrow coming from the players skates), a shooting arc, and a small console showing logs relevant to the players
experience"). Settings, DEVELOPER, Developer overlays: Off / On, Off by default, saved like the other rows (`Settings`
`dev_overlays`); it can be turned on or off from the pause menu's settings mid-match. On, in practice and in matches,
every person playing a skater on this PC gets, on their own view only (split screen: each cell its own):
- **The pass arrow**: a flat amber arrow on the ice from the skater's skates the exact way a pass on A would go now
  (`Match.pass_way`, so the left stick's way relative to the skater, straight ahead when it's centred, the 0.2 s grace
  push included). It shows while the skater has the puck: 3 m long, and while A is held it grows with the pass meter
  to 10 m at a full pass (`DevOverlay.arrow_length`).
- **The shot's arc**: while LT is held with the puck, the flight the shot would have if let go now, at the crosshair
  and the meter: `Match.shot_velocity` (the velocity the release itself uses; `_release_intent` and `release` were
  split so both read one function) from the blade, then a throwaway `Puck` stepped forward with the sim's own physics,
  drawn as blue dots 0.6 m apart, the last one red, ending where it crosses a goal line, hits the boards or stops (2.5
  s at most). Nobody else is in it: a goalie or a skater in the way is the player's to see. sim_tests checks the
  prediction against the real shot tick for tick.
- **The console**: a semi-transparent box in the bottom-left corner of that person's view, 8 lines, the newest at the
  bottom, each line fading out after 6 s (over 4 s): their shots (speed, the meter, what the crosshair was on, lifted,
  one-timer, on target or not) and passes (speed, the meter, the stick's way or straight ahead, to whom), the puck
  received, checks given and taken with their tier and force, steals and losses, their class ability (and abilities
  used on them), saves (with the goalie's part) and blocks of their shots, goals, icing and offside calls.
  (`DevConsole.line_for`: the same sim events the play log records.)
Each person's arrow and arc sit on their own render layer (11 + the skater's index) and every camera's cull mask
(`DevOverlay.mask_for`) shows only its own person's; the broadcast and replay cameras show none, and the replay hides
them. A person in goal gets the console only. A view only: the sim never changes. Off, nothing is built. Online, the
arrow on a client reads its own left stick without the host's grace memory. The numbers and colours are Claude's
picks. Pictures: `docs/match/dev_overlays_player.jpg` / `dev_overlays_side.jpg` (`match_shot.gd --dev`),
`docs/ui/dev_overlays_split_1280x800.png` (`ui_shot.gd --only=hud2_dev`).

**Pass on A; LT only shoots** (#86, the owner: "get rid of the dash and switch it with pass. pass is based on LS
input. LT is now only to shoot and takes no input from LS."). It replaced the Directional passing setting (#52, a
Developer option on LT) and the Dash.
- **A / Space with the puck passes** along the ice exactly the way the left stick points relative to the skater (#70's
  rule, the owner: "i want it to go in the direction of LS exactly, relative to the character"): stick up is the way the
  skater faces as the puck leaves, right its right, every angle in between. With the stick centred it goes straight
  ahead. The match reads the raw stick back from the intent (`Match.left_stick`: `move` is the stick turned by the
  camera, whose heading is the crosshair ray's along the ice), so a client's passes go the same way on the host.
  `Match.pass_way` / `stick_way`, `pass_puck`.
- **Its speed**: holding A charges it like a meter (Claude's choice): a tap passes at 15 m/s (`PASS_TAP`, 0.4 of the
  meter), held it fills over `FILL` (0.75 s) to 24 m/s and stays full; there's no fake (that's LT's). The crosshair's
  bar shows it while A is held (`Skater.pass_charge`). While it charges the body turns to face the crosshair, as with
  LT, so the skater's frame doesn't swing round after the stick (pushing the stick also skates).
- **Letting go of the stick and A together** (#67, first found on LT): a pad's stick springs back to the middle
  faster than the button comes up, so a firm push (half way or more, `STICK_FIRM`) made while A is held still steers
  the pass for `STICK_GRACE` (0.2 s) after the stick let go; the latest firm push wins. A push made only before A was
  pressed doesn't count. The `pass` event carries `stick` (true: the stick's way) and `way`.
- **Catching it**: the puck goes exactly the way it was sent; the usual pick-up rules decide who gets it (a blade within
  0.6 m or a body within 0.7 m, under 32 m/s relative). A pass 3 degrees off a teammate 12 m away still reaches him
  (sim test). The pass event's `to` names the teammate nearest along that line, within 1.3 m of it (a hint for logs).
  Claude's choice: no aim assist (the owner wanted exactness in #70); a snap toward a teammate would be one constant.
- **A without the puck** was a call for a pass (Claude's choice in #86, a `call` event that bots answered); since #154
  it is the block (below). Holding A from before the puck came passes nothing on the let-go: only a press made with the
  puck passes. A pressed while LT charges is nothing, and LT while A charges is nothing.

**The block** (#154, Sean: "Currently pressing the pass button when you don't have the puck doesn't do anything.
Implement a blocking action that crouches your character down to one knee in order to block shots easier."). The lead
and Claude's choices, all numbers Claude's (constants `Match.BLOCK_*`):
- **Down and up**: A / Space pressed without the puck and held drops the skater to one knee (`Skater.State.BLOCK`, a
  `kneel` event) as soon as it's free to (skating or stopping, in play); it takes `BLOCK_DOWN` 0.15 s to get down and
  stays down while A is held. Let go, the puck coming to its stick or play stopping gets it up (`BLOCK_UP`, a
  `kneel_up` event, `BLOCK_RISE` 0.25 s, then skating). People and bots alike; online the state rides in the snapshots
  (online version 37; 36 went unused: the Druid's roots, #156, were to be it and came after, as 38).
- **Down on the knee**: it glides to a stop fast (`BLOCK_DRAG` 9 m/s/s; a glide loses 0.55), can't sprint, body check,
  stick check, shoot or use its class ability, and turns slowly (`BLOCK_TURN` 2.5 rad/s, standing 7) toward the left
  stick: a person turns to face the shooter, a bot points it at him.
- **With RB held** (#216, skating backwards without the puck; Claude's pick): the kneel wins. Down, it isn't skating
  backwards (no reversed stride; it glides to a stop the way it was going) and it turns, at `BLOCK_TURN`, to where RB
  faces it (up-ice, `Skater.back_way`, #344; until then it kept the facing it had) instead of toward the stick, so a defender backing off a carrier with the stick pulled back kneels still facing him, not
  turning its back. Up again with RB still held, it skates backwards once more (sim test `_block_backwards`).
- **In practice's skill drills** (#199): A without the puck is the block there too, and none of them asks for it: the
  One-timers and Tip-ins drills want LT held without the puck ("One-timer (hold)", #375), the Passing drill A with
  it (a press made with the puck never kneels, even held on after the pass). Kneeling while waiting for a pass (the
  Passing drill's return or the One-timers' feed, about 15 m/s) bounces it off like any puck over `BLOCK_KEEP`.
- **What it stops** (`Match._kneel_blocks`): once down, its body and the stick laid flat across the ice stop a loose puck
  that comes within `BLOCK_HALF` 0.9 m either side of its middle, from `BLOCK_FRONT` 0.8 m in front to `BLOCK_BACK`
  0.3 m behind, up to `BLOCK_HIGH` 0.95 m (about the chest), whichever way it faces (#507: its body
  itself, `Rink.SKATER_R`, counts all round; and a puck that came in from its side counted as going away already, and went through). A higher one meets its body and glances off as off anyone
  standing (#338), up to `BLOCK_BODY_H`: 1.0 / 1.25 / 1.4 m for a light, medium and heavy, the helmet as drawn on one
  knee; over that it goes over (the net is 1.55 m). Standing, a skater only stops a
  puck its blade (0.6 m round it) or body (0.7 m) reaches, under 0.55 m; above that the puck meets its body and glances
  off (#338, "Pucks and bodies", below). A puck slower than `BLOCK_KEEP` 12 m/s it takes
  (and gets up with it); a harder one bounces back off it the way it came with `BLOCK_DEAD` a quarter of its speed, and
  the blocker can't take the rebound for `BLOCK_NO_PICK` 0.35 s. A shot of the other team stopped so counts as blocked
  (the shot's end `block`, stats `blocks` and `kneel_blocks`).
- **Bots** (`Bot._block_at`): a defender between an opponent carrier and its own net, within 0.8 m of the line from his
  blade to the net's middle, 2.5 to 7 m from him, kneels when he is set to shoot (within 12 m of the net, in front of it,
  facing it within 60 degrees), turned to him; it stays down while his shot is in flight or he still lines it up, at
  most 1 s, then gets up. Kept modest on purpose: selfplay's `BLOCK` line counts the kneels and the shots they stopped.
- **The look**: the `block` clip (`tools/skaters/skate_poses.py` `block_pose`, every skater, not the goalies): the
  right knee on the ice, the left skate planted ahead, the body square to the shooter, the stick laid low across the
  ice in front in the top hand with its blade flat, the free glove up in front of the chest. The view plays its way
  down over `BLOCK_DOWN` and back up over `BLOCK_RISE`, mirrored for a left shot like every clip. Pictures:
  `docs/skaters/block.jpg` (front) and `block_side.jpg`.
- **Gone with it**: the call for a pass (#86): the `call` event, `Skater.call_t`, `Match.CALL_TIME` and bots passing to
  a person's call.
- **LT only shoots**: wherever the crosshair is (the net, a teammate, an opponent, the ice, the boards, open air), the
  puck goes exactly there at shot speed, a `shot` event; the left stick has no say. On a skater the point is where the
  ray meets his body (not his blade, as when it passed). The meter and the fake are as before; the one-timer (LT held
  without the puck as a pass arrives, #375) goes at the crosshair too ("The one-timer's timing", #348). Claude's choice from the owner's "only to
  shoot": a release at a teammate is a shot-speed puck, not a pass.
- **Bots** pass on A: they press it with a target (a teammate's stick, led by where he's going) and the puck goes
  through it at once, the way they chose (`Match._bot_pass`); their LT is always a shot.
- **Online** (version 8): A rides as a held flag in INTENT (16, Directional passing's old bit), as shoot does; the
  Dash's press counter is gone (three counters: check, ability, body; PERSON_BYTES 32).
- **Play log** (version 3): an `in` line for A (`k` "pass", `down`, `did` charge / call on the press, `meter` and
  `held` on the let-go); a release record's `via` is "pass" for A, `how` is "crosshair" (LT), "stick" or "ahead" (A),
  `why` "shoot only shoots" / "no aim" / "stick pushed" / "stick centred". `tools/session_report.py` reads both.
- **Easy passing** (#212, the owner: "i think passing is still too difficult. can you make a developer toggle for
  "Easy passing" where it aims a the teammate nearest your LS input, adjusting for their trajectory?"): a Developer
  row, Off / On, On on a fresh install since #392 ("Onboarding defaults"; Off before). Off, everything above is exactly as it was (the same line of code). On, a person's A
  pass (`Match.easy_aim`, `_easy_pass`):
  - picks the teammate (never a goalie, nobody out of play, nobody within 0.5 m) whose blade lies at the smallest
    angle from the way the left stick points relative to the skater, or from straight ahead with the stick centred,
    within `EASY_CONE` (60 degrees, Claude's number: a stick pushed anywhere in a teammate's sixth of the circle
    finds him, but pushing at the boards or back up-ice with nobody there still passes there);
  - leads him: the earliest time t at which a puck sliding from the blade at the pass's speed has gone as far as his
    blade will be after t s at his velocity now (`Match.puck_run`: the sim's ice slowing, dv/dt = -(0.9 + 0.002 v^2),
    solved exactly; it matches the sliding puck to a few centimetres over 28 m). Found by stepping 0.05 s and halving.
    The puck goes there along the ice at the speed the hold gave (15-24 m/s, unchanged);
  - falls back to the plain pass (the stick's way) with nobody in the cone, or when the puck can't reach him within
    `EASY_LEAD_MAX` (3 s, Claude's).
  The pass event gains `easy` ({to, why, lead, ang}) and its `to` is the teammate aimed at. The dev overlay's pass arrow
  (#169, `Match.pass_way`) points where the easy pass would go now, at the meter as it stands. Goalies' passes
  (`Goalie.person_step`) and bots' are untouched.
  **Each person's own, not the host's** (Claude's choice): it is an assist, like a handedness or the camera, not a rule
  of the match, so each person keeps their own: `Intent.easy_pass` is set from their PC's Settings every tick (Game's
  `_person_intent`), so it can change mid-match from the pause menu; people on one PC (split screen) share that PC's
  setting. Online (version 31) it rides in INTENT's flags byte (32) to the host, whose Match aims by it. The play log's
  start line has `easy_pass` (this PC's), each release `easy` (the intent's) and, for a pass made with it, `easy_pass`
  ({to, why: "nearest the stick's way, led 0.64 s", "nearest straight ahead, standing still", "nobody within 60
  degrees", "out of reach"}, lead, ang), `how` "easy" when it aimed at someone; the dev console says "easy: to NAME
  (why)". Sim tests: a still and a skating teammate caught when On (missed when Off), the stick choosing between two,
  nobody in the cone, Off unchanged, `puck_run` against the sim.
- In practice's Shooting drill the stick doesn't skate the shooter off the spot but still steers a pass
  (`Intent.stick`), and the drill follows a pass like a shot (its arc, then everyone back) without counting it as one.

## Rebounds and one-timers (#342, #343)

The owner (17 Dec): "enemy bots score a large percentage of their goals off of rebounds on fast breaks ... it feels bad to see
your goalie make a save only for the shooter to perfectly track the puck and shoot again"; "bots need to view the puck as its
shot to do this, and they need to turn to face the net and aim"; "Monk is supposed to be elite in this role".

**The NHL**, counted from the league's play-by-play of 325 games of 2025-26 (1,853 goals with a goalie in net; api-web.nhle.com,
times to the second): goals within 2 s of a save by the same team's earlier shot 6.9% of all (within 3 s 10.5%), the shooter's own
2.3% (3.2%); a shot within 3 s of a save scores 16.5%. **Ours before** (28 bot games, within 2 s): 34% of goals, the shooter's own 24%.

- **His own rebound** (`BotMind.look`): a bot reads a puck off a goalie, a post or a body only after 1.4 times his level's
  reaction (`BOUNCE`), going on as he was till then; the one who shot it 0.22 s later still (`SHOOTER`), and it can't land on
  his stick before. People are untouched by this.
- **The goalie** (AI or a person's): a shot it read goes further to the corner, and one it read and met with its body, at any
  height, it holds for the whistle (`Goalie.SMOTHER`). Both teams', so a person's own rebounds get rarer too. A reflex save
  still leaves one in front.
- **One-timers** (`BotMind.can_one_time`, asked by `BotMind.swing` as he lets go, #348): a bot must have had the puck's way,
  since it was last shot, passed or bounced, in view (100 degrees either side, `SEES`) for his reaction plus 0.08 s, and
  his body within 60 degrees of the shot (`FACE_NET`) for 0.15 s. Else he only takes it, and shoots with his usual wind-up. While he
  waits he stands open, between the puck and the net (`open_up`, `Intent.face`). With under 0.32 s to see it, a snap; a rebound
  half power at most (`PUT_BACK`). Practice and people: no such rule (a person has to turn the camera to the net and hold LT: #375, below).
- **The Monk** (`HABITS["monk"]`): reads it in 0.4 of the time, sees nearly all round, shoots from further side on, at full
  power, with under half the stray; and a Monk bot always tips a mate's shot instead of one-timing it.

Staged (`tools/one_timer_sim.gd`, only the goalie there), one-timers in, before in brackets: a pass across the slot Barbarian
79% (91), Monk 100% (90); from the corner 65% (89), 87% (85); from the point the Barbarian has to take it first (84), Monk 60% (86). A
shot from the point with the Monk in front: 68 goals of 150 (47).

Matches, 20 bot games on seed 100 (14 before, in brackets): rebounds 3% of goals (40), the shooter's own 1% (30), one-timers 8% (31);
with two more sets of 14 on the way to these numbers rebounds were about 5%. Goals a game 4.8 (6.9), save % 72.8 (70.5); breakaways are
now 69% of the goals (30). With a Monk for the Ranger a side: 6.4 goals a game, the Monk 1.33 each, the Barbarian 0.45. `PUT-BACKS`
in selfplay counts all this. (All before #348: below.)

### The one-timer's timing (#348), and people's hold (#375)

**People since #375.** Sean (17 Dec): "A tip in for a person makes more sense to just hold and it will instantly release for you" (he
had found a hair trigger spammed did the same as timing it); the owner (18 Dec): "let's go with sean's idea on one-timers and tips, he's
the hockey expert here." For a person (a crosshair in the intent) the timing below is gone; the bots keep it exactly (`Intent.swing`):

- **Hold LT without the puck**: the stick is ready (drawn back, as before).
- **The puck reaches the blade with LT still held** (the reach any pickup has, the tick a perfectly timed let-go would meet it): it goes at
  once (`_pickups` -> `_swing_hit` with timing 0), the one-timer at the crosshair. The Monk's tips and a hot puck's bounce are as before
  (`_leaves_to_one_timer`, `RECEIVE_MAX`): a shot or a pass reaching a held stick is one-timed, and that is the person's tip-in.
- **Power**: a perfectly timed one-timer's, full (`swing_power(0)`, with a slap's 15% on top). Claude's pick: holding is what a perfect
  let-go used to be, no weaker.
- **Letting go early does nothing**: the stick comes down, no whiff, nothing to get over; the pass is then just taken. A tap is nothing too.
  Spamming LT gets nothing a hold doesn't: the tick the puck comes LT is either down (a full one-timer, as held) or up (taken on the
  stick, and a press then is an ordinary shot's meter).
- **Too far**: a puck that never comes within reach goes by, as before (and no swing at it).
- **Online**: the host sees a press up to that person's lag (`Intent.lag`, `SWING_LAG` 0.25 s at most) late, so a press it sees that
  soon after the puck reached them (`catch_t`) still one-times it. Nothing new is sent (online version unchanged).
- The `whiff` and `swing_held` events and the drill's EARLY / LATE / TOO FAR toasts are the bots' only now.

**The timing (#348), now the bots' alone:**

The owner (17 Dec): "for one timers, make it so you have to actually time the arrival of the puck instead of making it automatic. If
the puck is too far away you whiff." Before, LT held without the puck shot whatever reached the skater by itself. Now nothing goes
unless LT is let go. The rules are `Match._swing_tick`, `_swing_hit`, `_whiff` and `_pickups`; the numbers are Claude's, constants
by `SWING_T` in `match.gd`.

- **Hold LT without the puck**: the stick is drawn back (as before). **Let go**: he swings.
- **Perfect** is the tick the puck comes within the reach at which any skater takes it (0.6 m from the blade, 0.7 from the body, the same
  height limits). Off it by up to `SWING_T` 0.1 s either way it is still the one-timer, leaving at once from where he met it:
  - *early*: the swing is on its way and meets the puck as it comes in;
  - *late*: LT was still held, so he took the puck; let go now and it goes as a one-timer all the same.
- **The window** is 0.1 s either side for anything up to 24 m/s (13 ticks of 60). Past that it is the time the puck takes over
  `SWING_FAR` 2.4 m: 0.08 s for a 30 m/s shot (9 ticks). A one-timer off a teammate's shot or a hot rebound is harder for that reason alone.
- **Timing is the power**, never the aim: full within `SWING_SWEET` 2 ticks of perfect, then down to `SWING_EDGE` 0.4 of the meter at the edge.
  A person's goes exactly at the crosshair, whatever the timing. Only the full ones have a slap's 15% on top.
- **A whiff** (nothing within the window): the stick goes round through the air, the puck goes by or lies where it is, and for `SWING_MISS` 0.4 s
  he can't take a puck, shoot or check; he skates on with the speed he had. The `whiff` event says early, late or too far.
- **Still holding** past the window: he has the pass on his stick, and the hold is an ordinary shot's meter, from zero as he took it.
- **A tap** (under `SWING_HOLD` 0.1 s) is no swing: nothing happens. Nor is letting go of a hold that began with the puck (stolen, or
  faked): press again for a new one.
- **The Monk** is the best at it: `Skater.ROLES` "swing" 1.5 times the window (0.15 s either side, 19 ticks), "whiff" 0.6 of the recovery
  (0.24 s). His reach is everyone's, and his tip without LT stays automatic.
- **Bots** (`BotMind.swing`) let go like people, off by a normally spread error in seconds drawn once for each way the puck goes:
  `LEVELS` "timing", 0.075 / 0.092 / 0.12 / 0.157 s for Expert / Hard / Normal / Easy, the Monk's 0.7 of it (`HABITS` "time"). What they must
  have seen and faced (#343) is asked first; one who can't keeps the stick back or lowers it, which is no swing.
- **Seen and heard**: the `shot` clip comes down over the window and goes on round at nothing (the same clip, no new one), a rock of
  the body, and the dekes' swish pitched down. No timing cue, in matches or the drill: the drill's toasts say how far off it was.
- **Online** (version 52). A client sees the puck late and its let-go arrives late, so each packet says which host tick that PC had
  drawn (`Net._rt`). The host judges the let-go that many ticks back (`Net.fair_lag` -> `Intent.lag`): an early swing counts as begun then, and a
  puck taken meanwhile with LT still held goes as a one-timer. The claim counts for no more than 3 ticks over that PC's
  usual, the round trip the host measures itself plus 8 ticks of smoothing, and `SWING_LAG` 0.25 s in all. So it is the
  same window up to about 170 ms of ping, and beyond that he has to lead the puck by the rest. Claiming a longer lag only moves the
  window, it never widens it. What it can't give back: a puck an opponent took in that time.
- **Logged**: every swing (`shot` with `timing`, `window`, `timed`, `d`; `whiff`; `swing_held`), in the session report as hit / early / late /
  too far / held too long.

The power (%) by the tick LT is let go, from the puck's arrival (`tools/one_timer_sim.gd -- --window`; e: whiffed early, s: too late, an
ordinary shot). The same from the side, from behind the net and from behind him, and for every pass speed up to 24 m/s:

| ticks | -10 | -9 | -8 | -7 | -6 | -5 | -4 | -3 | -2 to +2 | +3 | +4 | +5 | +6 | +7 | +8 | +9 | +10 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| anyone, 5 to 24 m/s | e | e | e | e | 40 | 55 | 70 | 85 | 100 | 85 | 70 | 55 | 40 | s | s | s | s |
| anyone, 30 m/s | e | e | e | e | e | e | 56 | 75 | 94-100 | 75 | 56 | s | s | s | s | s | s |
| Monk, 5 to 24 m/s | e | 40 | 50 | 60 | 70 | 80 | 91 | 100 | 100 | 100 | 91 | 80 | 70 | 60 | 50 | 40 | s |
| Monk, 30 m/s | e | e | e | 43 | 56 | 68 | 81 | 94 | 100 | 94 | 81 | 69 | 57 | 44 | s | s | s |

Bots, 300 passes across the slot a level: of all tries (too late among them) the Barbarian one-times 83 / 72 / 60 / 48% from Expert to
Easy, the Monk 99 / 98 / 93 / 87%; of the swings alone 89 / 81 / 72 / 63% and 100 / 98 / 96 / 94%.

Matches, 40 bot games (20 each on seeds 100 and 300, before in brackets): 5.3 goals a game (4.6), save % 72.9 (74.6), one-timers 7% of
goals (7), 1.4 one-timers met and 0.25 whiffs a game (85% of the swings met), rebounds 7% of goals. The goals are inside the noise. `ONE-TIMERS TIMED` in selfplay counts them.

## Pucks and bodies (#338)

The owner asked "do pucks go through players?" and, told that anything above knee height did, "make it so the puck hitting a
skaters hitbox deflects off of them". Before, `PICK_HIGH` (0.55 m) was the top of what a skater could touch: a lifted shot
went straight through the waist, chest and head, and any puck through someone down, stumbling or pinned.

- **The body** is the cylinder bumps and the Ranger's arrow already use: `Rink.SKATER_R` 0.45 m round, as tall as the
  weight stands (`Match.body_h`: 1.4 / 1.95 / 2.15 m), 1 m getting up, 0.45 m lying on the ice. Both teams, skaters only: the
  goalie has its own parts. Down on one knee it is still the block's (up to 0.95 m, over that it goes over). Nothing where an
  exploded or beheaded skater was, nor off a Sorcerer's mirror copies.
- **The deflection** (`Match._body_hits`, after the saves, blocks, tips and pickups): 35% of the speed into the body comes back
  (`BODY_BOUNCE`), 70% of the speed along it is kept (`BODY_SLIDE`), so square on it drops dead in front and off the side it
  glances on. It is anyone's loose puck. Claude's numbers.
- **Low pucks** are as before: taken, or bounced off over 32 m/s. Someone who can't play it (down, stumbling, pinned, barred)
  is now in the way of one faster than 8 m/s; slower it slides by his skates, so nobody kicks along a puck he just lost or
  dropped. A puck doesn't meet the body it just left for 0.25 s.
- **What counts**: an opponent's shot off a body is a blocked shot (a `block` event with `body`); in the net off a defender it
  is still the shooter's goal. It ends a rocket, a guided shot and the Barbarian's blast, but the blast has burst or
  floored the first opponent in its way before this is asked.
- **Measured** (20 bot games, seed 100, before in brackets): goals a game 7.0 (7.2), save % 69.1 (69.1), 6.4 pucks a game off
  a body, most of them rebounds and pucks knocked loose into legs. Bots hardly ever shoot into a body (1 shot in 20 games);
  a person will more often.

### The drop pass (#298)

The owner: "let's add drop pass though." With the puck, A **tapped** with the left stick pulled **straight back** leaves the
puck lying for a teammate coming behind, and the carrier skates on. The ticket's design; the numbers are Claude's but the
angle (constants `Match.DROP_*`).
- **When it's one** (`Match.is_drop`): A let go within `DROP_TAP` (0.2 s, as RB's tap), the stick within `DROP_CONE` (35
  degrees) of straight back relative to the skater, as every pass reads it (`stick_way`, its 0.2 s of grace too), and
  pushed at least half way (`STICK_FIRM`: a stick resting a little low is still the soft pass). Held longer, or further
  round, it's the pass back as before. A person in goal has none.
- **What happens** (`Match.drop_puck`): the puck leaves the blade at `DROP_SPEED` (1 m/s backwards), whatever the skater's
  own speed, rolls about half a metre and stops. It's a loose puck at once: whoever gets there has it, opponents too.
  The dropper can't take it for `DROP_NO_PICK` (1 s: long enough to skate past it); once anyone else has had it that is
  the 0.3 s of any pass, so a give and go works. No swing of the stick: his state doesn't change.
- **Easy passing** doesn't aim it: a tap straight back is the drop whoever else is in the cone, held it's the easy pass.
  The dev overlay's pass arrow shows which (`pass_way`).
- **The event** is a `pass` like any other (counted in `passes`, and `received` when a teammate picks it up) with `drop`
  true; `to` is the nearest teammate behind the puck within `DROP_NEAR` (8 m), -1 nobody. Stat `drops`. The play log's
  release line gains `drop` (power 0); the dev console says "Drop pass, for NAME" or "nobody behind".
- **Online**: nothing new is sent. A's held flag, the stick and the crosshair are in the intent already, and the host
  decides; the event goes out with the rest.
- **Bots** (`Bot._drop_at`): a carrier past his own blue line, skating at 3 m/s or more with an opponent in front of him within
  4.5 m, and a teammate coming up 1 to 8 m behind the puck who'd have it within 0.9 s and 0.2 s before any opponent
  (`_reach_time`: distance, speed toward it and the class's push), drops it with a chance of 0.25 a tick. With offside on,
  not in the 8 m before the line (he'd be over it before the puck). A bot asks with `Intent.power` `Match.DROP_POWER`.
  Bots against bots, 20 games on seed 200: 14 drops (0.7 a game), 9 picked up by the team, 5 by an opponent, after 0.6 s
  (median); in the 5 s after them 4 goals for and none against. Goals, save % and passes caught stayed as they were.
- **Round a dropped puck** (`Match.dropper`, while he's barred): `_quickest_to_puck` leaves the dropper out, else he'd count
  as the nearest, go back for a puck he can't take and keep the others away from it. He goes to a supporting spot up ice,
  and the one behind goes for the puck, the point man too if it's his. A person's drop is treated the same.

**The Dash is gone** (#86). These class moves on A vanished with it, for the owner to decide whether any comes back as
a Y ability or a passive:
- the Sniper's **dash** (a 0.25 s burst at 1.25 x top speed, every 1.5 s);
- the heavy's (then the Bruiser) **hip check** (without the puck: everyone within 2.4 m checked, at most a knockdown, every 2 s) and
  **power stride** (with it: a 0.6 s burst that couldn't be poked, and checks on him counted 0.4);
- the Dangler's **A poke** (without the puck: the poke check, 1.9 m, every 0.9 s) and **spin-o-rama** (with it: a
  full turn round a defender, 0.4 s, checks on him counted half, and a shot pressed mid-spin left as it ended, #29).
Their clips (`spin`, `spin_r`, `poke`) and the SPIN and POKE states stay (the stick check plays the poke clip), so a
Y ability could bring them back cheaply. Bots no longer spin, dash or hip-check; lights and heavies now press a
carrier with the body check and the stick check like the mediums.

**Left or right hand** (#44, the owner: "Let players choose if they want to be left or right handed in the pregame
screen. And make the in game handedness reflect that."). On the join screen X (gamepad) or H (keyboard) switches the
side a person shoots from; their panel says "Shoots: RIGHT" or "Shoots: LEFT" beside that button. Practice has the same
choice as a Shoots row under the Drill row (X / H work there too). The match gives that person's skater the side they
picked for the whole match (`Skater.stick_side`: the side the puck is carried on). A person who never picks shoots
their class's usual side: right, every class (#114: by class, `Match.class_hand`, now that a side can hold two of one
class; only the Sniper, hidden since #242, shot left). Bots keep `Match.usual_hand` by their place: right, left, right, so
the usual line-up's bot Ranger shoots left. The pick is kept per device (keyboard + mouse, each gamepad) in the settings file, so it holds between matches and
between runs, and online a client's pick travels to the host with its join (Claude's choices: X / H, as both are free
on the join screen and in practice; kept per device; the usual side until a person picks).

**Skins** (#361, the owner: "here's the new skin for goblin rogue. Make it so the player can select other skins, and make
hers the default for now"). A skin is another model for a class in a faction: the skater plays as before (its `look`,
`greenskins_rogue`, keeps its abilities, passives, voice and every number), only the model drawn changes (`Skater.skin`,
drawn through `drawn_skin()` / `drawn_look()`).
- **The table** (`scripts/sim/skins.gd`, `Skins.TABLE`): for a look with more than one, its skins in order, the first the
  default, each with the name the menus show. Today only the Greenskins' Rogue has two: the goblin tavern lass
  (`greenskins_rogue_lass`, the default) and the goblin cutpurse (`greenskins_rogue`, the Rogue of #174). Every other look
  has one skin, itself. A skin whose model this build hasn't got is skipped (`Skins.of`), so a build without the lass plays
  the cutpurse, and a pick of a skin that isn't there is the default (`Skins.pick`).
- **Picking**: on the join screen L (keyboard) or Y (a gamepad) steps the person's class to its next skin, at any step,
  as X / H switches the hand; their panel shows the skin's name, its button and "Look 1/2" when the class has more than
  one; the footer lists it. Practice has a Look row under Shoots for the class card in focus, on the practice side's
  faction (L / Y anywhere on the screen too). The Side row beside Shoots picks that faction (#514, Sean: "I can't select the
  Greenskin version of a character in the practice mode"; `Menus.step_practice_side`): it is the join screen's own pick for
  that side, so the two always say the same. Y was free on the join screen: factions moved to the up step in #114.
- **Kept** per device and per look in the settings file's `[skins]` section (`Settings.skin_picks`, `set_skin`; one key
  `<device>/<look>` each; runs with user args never write it). Bots, the compendium and the class stage wear the default.
- **Online** (version 56): a client's device joins with its skins (PRESS "skins", cleaned by `Skins.clean`), the host
  keeps them in the person's joined entry (LOBBY carries them, so every PC's join screen stands the same model), and
  START's people carry each person's `skin`; `Skins.dress` puts them on as the match is made. The snapshots carry
  `Skater.skin` too.
- **Recordings**: a recorded match (`.fbmatch`) keeps `skin` as one of the skater's fields; a file from before has none,
  and its skaters wear the defaults (`MatchFile` keeps a field the file hasn't got at the match's own value).
- **Claude's choices**: L ("look") and Y, free on both screens; the pick kept per look, so the Realm's Rogue never changes
  with it; a skin a PC hasn't got drawn as that PC's default rather than not at all. A new skin is a `LOOKS` entry in
  `tools/skaters/build_all.py` and a row in `Skins.TABLE`.

**The join screen at centre ice** (#251, the owner: "let's revamp the "join the match" screen to look more like this
mockup", "have them in-game at center ice though and load the actual models. let players enter the game, choose a side,
select a spot, then cycle between classes"). The arena picked is the picture: both sides' skaters stand at centre ice,
facing each other across the red line, and the planks lie over them.
- **The stage** (`scripts/view/join_stage.gd`): eight `SkaterView`s, as a match draws them (look, side's colour, stick side,
  ring), gliding in place; a person's has a second, glowing ring, and the spots someone choosing could take glow
  faintly. Its camera stands inside the boards on the -x side at eye height, looking across the rink, so team 0 is on
  the left; a taller picture (the Deck's) keeps the width. One soft lamp without shadows lights the faces. `Game` opens
  it with the screen (`_open_stage`) and frees it when the screen goes (`_close_stage`: a match, the menus), and the
  broadcast camera takes over again. The models and the uniforms' pictures are read by `ResourceLoader`'s threads, and
  the pictures' mipmaps made by a worker (`SkaterView.mipmapped`: pixels only. A worker that loads or reads a texture
  waits for the main thread, which waits for it when the screen is left: the first build hung there, and flow_check
  now leaves a half-loaded stage); until one is there the old model stays up, at most one is put
  together a frame, and each is kept while the screen is up. Once the eight stand, the other classes are read one at a
  time, so cycling finds them.
- **Spots** (`Game.joined`'s `spot`): places 0, 1, 2 are a side's skaters, the outer one nearest the camera first, and
  place 3 its goal, at the back on the outside. The spot is the place in the line-up: the match's skater t * 3 + place, or
  goalie 6 + t (`Game.lineups`), so people, split screen and other PCs agree without sorting (before, the line was sorted
  by class). A spot a person has is stepped over and can't be clicked; a bot's can be taken.
- **Steps** (`step`): A / Space joins on the side with fewer people, on its first free spot, as the bot that stood there.
  `side`: left / right, or Q E / LB RB, to the same spot across if it's free. `spot`: left / right as the picture has them
  (`Game.SPOT_ORDER`). `class`: left / right walk `UiText.classes()` (`Skater.ROLES` without the goalie and the hidden
  classes, #242), round and round; in goal there is nothing to pick, so A on the goal is ready. `ready`: down or A to the
  button row (START / BACK, #14). B goes back a step; from `side` it leaves. The class a person picked (`picked`) goes
  with them to another spot.
- **The cursor** (`btn`): -1 on their own skater, 0 and up the button row, -2 their side's faction (up from the
  skater), -3 the arena (up again; not for another PC's person), -10 and below a bot (below).
- **The mouse** plays the keyboard's person: a click on a skater or its plank takes that spot (and joins), straight to its
  class; < > on their own plank step it (`Game.mouse_press`).
- **What it says**: the top plank every device and who has it; a tag over each person's head, "<  P1: SIDE  >" ("SPOT",
  "CLASS"), "P1 READY"; a plank at every skater's feet, class and P1 or BOT, lit in the person's colour while their cursor is on
  it; along the bottom a panel for each person on this PC: class, race, hand, the buttons for their step and the bars.
- **SPD / SHOT / HIT** (`UiText.bars`): the class's `sprint`, `shot` and `weight` in `Skater.ROLES`, each from 1 notch
  (the lowest of the classes shown) to 4 (the highest). The Ranger's faster full shot isn't counted.
- **Factions** (`Game.step_faction`, #114, the owner: "Realm and Greenskins should be changeable, but for now just leave
  those two as the only options. later we'll want to add more factions"): `UiText.faction_ids()` is `UiText.FACTIONS` in
  order; a step goes to the next one the other side doesn't have, and when there is none (two factions) the sides swap.
- **Hands**: a person's usual hand goes by class (`Match.class_hand`), and the host puts every person's resolved hand in
  START's people, so every PC builds the same skaters. Faceoffs pick the centre by class (`Match.centre`), not by spot.
- **Online** (version 41): the host runs every PC's steps from their presses; LOBBY's people carry `step`, `spot` and
  `picked`; PRESS gains `spot<team><place>`, `class_prev`, `class_next`. The stage on every PC shows the host's lobby.
- Claude's choices: the goal as a fourth spot; a person stands on a spot from the moment they join, so START (or Enter)
  works from any step; up to four people a side; bots keep their own class whatever a person picks, so a side can end
  up with two of one; up from a skater rather than a button for the arena.

**The bots' classes** (#200, the owner: "let's revisit the UI in the screenshot. I want to be able to change the
classes of bots on each team in addition to my own."). Every bot, on both sides, can be changed:
- **Mouse**: small < > arrows on each bot's plank (`lobbybot<slot>_prev` / `_next`, slot = team * 4 + place) step its class.
- **Pad / keyboard**: from the button row, up puts the person's cursor on their own side's bot nearest the camera (else
  the other side's; a side of three people has none). There left / right step the bot's class through
  `UiText.classes()` (no goalie: a bot never takes a goal), up / down walk the side's bots (up past the last one: their
  own skater; down past the first: back on START), LB / RB (Q / E) jump to team 0's / team 1's bots, A goes back to
  START, B to their own skater. The bot's plank is lit in that person's team colour, "<  P2: BOT  >" over its head. The
  cursor is `btn` -10 - (team * 3 + place) (`Game.bot_cursor`, `Game.bot_at`).
- **The picks** (`Game.bot_picks`, by place): `Game.bot_role` is the pick, else the usual line-up's class for that place.
  Each place is its own (#251; before, a side's first pick fixed its other bots, and people joining moved them along).
  Practice ignores the picks (its drills want the usual line-up). They last the session (kept across matches and the
  menus), never saved.
- **A person taking a bot's spot** starts on the class it had; when they move on or leave, the bot is back on its own. A
  cursor on a bot whose spot is taken moves to the nearest bot (else the other side's, else its owner's skater).
- **Online** (version 28): LOBBY and START carry the host's `bots`; a client's arrows and cursor steps go to the host
  as presses (`bot00_prev` ... `bot12_next`: team, place), like the faction pickers'. A client leaving goes back to
  its own (unpicked) bots. net_check's host picks its bots (`--bot-classes=`), and checks the client gets them.
- Claude's choices: up from the buttons rather than down from a skater, so "down to START" stays one press for everyone
  who ignores the bots; anyone may change any bot, both sides (like the faction pickers).

## Skating backwards (#216)

The owner: "is there a way we could add backwards skating next? do we have any free buttons?" Offered RB (free in a
match since #77; on the join screen it is only the team picker): "sure". Then: RB with the puck will be the dangle
button (a later ticket: toe drag, puck across, puck shield, between the legs), "leave RB as the skate backwards button
otherwise for now".

- **The button.** RB held, or on the keyboard Z (free for a skater; a goalie's left pad, but a goalie never reads it)
  or the mouse's back side button (Claude's picks: Z sits under Shift by the WASD hand, and is easy to hold while
  skating). `Intent.backward`, a held flag like sprint and stop.
- **Without the puck only** (`Skater.rb_backward`, the one place RB-with-the-puck will hook in for the dangles). With
  the puck RB does nothing yet: the skater skates and turns as usual. Picking the puck up with RB held goes back to
  normal skating at once (Claude's pick: no surprise while carrying it); losing the puck with RB still held goes back
  to backwards.
- **It faces up-ice** (#344, the owner: "Skate backwards should have the player face the opponents side of the ice. Right
  now it's more like skate backwards facing whichever direction and we only really want it for getting back on defense,
  staying between the puck and the goal so you can still check and poke"; until then the body kept the facing it had).
  `Skater.back_way`: straight at the end his team attacks, turned toward a puck up-ice of him, at most `BACK_LEAN` (50
  degrees), so he squares up to who brings it. Once it's past him he turns back to straight up-ice, all the way by
  `BACK_LEAN_FADE` (1.5 m) past, so he doesn't flip as it goes by (it was 1.5 m to 0 before him, which turned his stick
  off a puck in reach at his shoulder); one at his feet is taken as `BACK_LEAN_NEAR` (0.6 m) up-ice; never his
  own end. He pivots at `BACK_TURN` (9 rad/s, standing 7): half a turn in 0.35 s, with the way he slides and his speed kept. The numbers are Claude's.
  He turns to where the puck *looks* to be (`Match.puck_shown`): in a smoke cloud where it was last seen, on a Sorcerer
  with mirrors up the middle of her row, so holding RB gives neither away.
- **Checks from it go ahead** (#344, `Skater.move_way`): backing off, the stick points at his own net, where the body
  check and the stick check would go. With RB held a stick pointing at his own end (more than about 93 degrees off straight
  up-ice, `back_front`, however he leans to the puck) counts as centred: a body check, a
  stick check, the Barbarian's swing and the Paladin's smite go where he faces (`back_way`, even if he is still turning to
  it). A stick pointing up-ice or to a side aims them as ever. He faces up-ice through the stick check and after either.
  The Monk's flurry starts that way too. It is the same rule for people and bots, and no aim help beyond the facing. A
  body check costs the gap: it stops the slide back and lunges at `CHECK_MIN` (6 m/s) or more up-ice, as any check
  against the run does, so a miss leaves him behind the play.
- **While held** (`Skater.skate`, `_skate_back`): the left
  stick pushes the skater any way, back, sideways or forwards, with no carving and no turning. The velocity is eased
  toward the stick's way at `BACK_TOP` (0.65) of the class's top speed (the Barbarian 6.4 m/s, the Ranger 6.76, the Rogue
  7.09; the Monk's burst counts) by `BACK_PUSH` (0.45) of its push a second (the Sniper, hidden since, 5.2 m/s/s, steady: 2.6 m/s after
  0.5 s against 4.1 forwards). Pressed in a forward rush it eases down along the stick's way at `BACK_OVER` (3 m/s/s,
  as over the top forwards); with the stick pulled against the run it brakes as hard as forwards (`REVERSE_BRAKE`, #344: it had
  slid on up-ice for almost 2 s), then backs off. Off the stick it glides. **No sprint**:
  RT / Shift does nothing and costs no stamina meanwhile (Claude's pick: backwards is for holding a gap, not chasing).
  Let go and it skates as before, turning toward the stick.
- **The rest.** A shot's or a pass's wind-up (LT, A, a one-timer held) still turns the body to the crosshair, as
  forwards, so aiming works as before; after the release he turns up-ice again. A hockey stop going
  backwards faces up-ice too. Dekes and class abilities run their own states as before; RB held when they end, the skater
  turns up-ice and skates backwards. Held by roots (#156) he can't skate, but RB turns him up-ice on the spot. The quick turn only turns the camera. Goalies never skate this way (`Goalie.step`; the
  skater field stays false).
- **The look** (`skater_view.gd`): the skating stride clip runs in reverse while `Skater.backward` is set and he really moves
  backwards (#344: 0.3 m/s or more against his facing; up-ice on RB it runs forwards, straight sideways it stays as it
  was), no crossovers or carve lean. Not looked at in a moving picture yet: the owner should judge it in play.
- **Bots: gap control** (`Bot.is_gapping`, `_gap_back`; Claude's numbers `GAP_*`): the presser, or the last man back,
  goal side in his own half of a carrier 2.5-10 m away who is coming at our net at 1.5 m/s or more but no faster than
  the bot's backwards top speed + 1 m/s, and facing him within 70 degrees, backs off holding RB while his spot is
  toward our net, if RB would face him to the carrier (within `GAP_SQUARE`, 11 degrees, #344; one coming past wide of him
  he meets skating forwards): he keeps his stick and body square to the carrier. A faster carrier, or a bot with its back to him,
  skates forwards as before. About 25 spells and 6.5 s a game then;
  before #344 15 and 2.4 s, since 7 and 1.1 s (40 games on seeds 100 / 200: goals 4.8 -> 5.6 a game, save % 73 -> 70;
  within the noise of two such runs, but worth watching).
- **Online**: INTENT's flags carry it (64), the snapshots the `backward` field (online version 32; 50 since #344: the
  host turns him and aims his checks, the snapshots already carry both). The play log
  records it like sprint and stop: `in` edges `k: "backward"` and `W` in the `p` lines' buttons; session_report counts
  the seconds held.

Bots, 20 games on seeds 100 / 200, master (14 Dec, after #209, #212, #196) then with gap control:

| | goals a game | shots a game | save % | breakaway share of shots | breakaways scored |
|---|---|---|---|---|---|
| seed 100 | 6.6 -> 5.1 | 20.1 -> 19.8 | 66.4 -> 73.1 | 45% -> 46% | 31% -> 19% |
| seed 200 | 5.5 -> 5.5 | 18.6 -> 18.7 | 69.8 -> 69.3 | 47% -> 45% | 27% -> 20% |

As many breakaways, but a defender facing the carrier scores him less often from them. Seed 3, 6 games: 5.7 goals a
game, save % 70.5, problems 0.

## Dangles (#218)

The owner, on GAME_DESIGN's dangle table ("Dangles: the puck moving round the body"): "and this one for when you have
the puck. leave RB as the skate backwards button otherwise for now". So RB (Z, the mouse's back side button) **with the
puck** dangles, and **without it** still skates backwards (#216). A dangle moves only the puck (a deke on X moves the
skater), so the two chain: deke right, puck across left, shoot. Every number is Claude's (`Match.DANGLE_*`, `TOE_*`,
`ACROSS_TIME`, `BACKHAND*`, `PUCK_SHIELD_*`, `LEGS_*`, `FAKE_*`; `Match._dangle_input`).

- **Tap or hold.** A press made with the puck (picking it up with RB already held does nothing until a new press) starts
  the hold. Let go within **0.2 s** (`DANGLE_TAP`) and it is a **tap**: the dangle starts as RB comes up, picked by the
  left stick as RB went down (or its first firm push while held), relative to the skater as the pass reads it: **back**
  (within 60 degrees) the toe drag; **ahead** (within 45 degrees) between the legs for the Rogue (and the hidden Dangler); a
  **side** the puck across to that side (forehand or backhand); **centred**, or ahead for any other class, across to
  the other side. **Held** past 0.2 s it is the **shield**, for as long as it's held. A new tap can start once the last
  dangle's move is done.
- **From one turn into the other** (#513, Sean: "add some kind of transition between moving left and moving right ... Use the
  realm Monk as an example"; view only): every look comes out of the one crossover before it starts the other
  (`SkaterView.CROSS_OUT`, `CROSS_IN`: about a third of a second for all of it), where all but the Monk had the clip swapped
  in one frame (the head up to 35 cm). The puck's swing comes back into the stride's step gently (`StickHands.CATCH`), and
  skating, a hand slides along the shaft (`TwoHands.SLIDE`). Nor does an arm spin or twitch (Sean: "the lower arms of some
  characters is spinning around a bit"): the elbow's way and the roll of both halves follow smoothly (`TwoHands._calm`,
  `StickHands.ELBOW_SPIN`, `TWIST_MOST`). `motion_check.gd -- --turns` holds every look to it.
- **Where the puck rides** (`Skater.hand_f`, `hand_z`; `Skater.blade()` puts it there): normally 0.35 m to the
  forehand and by his size ahead (`Skater.CARRY_Z`, #511: a light 0.80 m, a medium 1.05, a heavy 1.15; 0.85 for all
  before), so a big body's stick goes down in front of it and not through it. A puck further out is easier to poke from
  in front and harder from behind. Each class's dangles reach as its stick does (`DANGLE_REACH`: a
  light x 1.0, a medium x 0.85, a heavy x 0.7), so the light classes take it furthest: different in style, not
  strength.
- **Toe drag** (stick back): in 0.12 s the puck comes in, 0.35 m (0.5 until #524) nearer the skates than he carries it (x reach) and over to 0.1 m past the middle; it stays 0.45 s, then goes back out over 0.25 s.
- **Puck across** (stick to a side): in 0.15 s (the deke: 0.38 s and a skating step) the puck goes in front of the
  skates to the backhand, 0.45 m past the middle plus 0.1 x reach (0.1 plus 0.08 until #524, Sean: "Dangle should hold the puck
  further away based on the new stick lengths"), 0.1 m nearer the skates than he carries it; it stays there until dangled back (the stick to the forehand side) or for 1.5 s, then
  drifts back over 0.25 s.
- **Puck shield** (held): the puck goes round at 5.5 m/s to the end of the stick beside him (a light 0.95 m out, a medium 1.1, a heavy
  1.2: `PUCK_SHIELD_OUT`, #524; 0.65 to 0.7 for all before; 0.4 to 0.65 m ahead) on the side away from the nearest opponent within 6 m, and keeps following that side as he moves
  (side to side takes about 0.4 s: a checker who gets round fast can catch it changing sides). Let go and it comes back.
  Shielding is slower: 82% of top speed for a light class, 88% a medium, 95% a heavy (`PUCK_SHIELD_SLOW`): it pairs
  with a heavy.
- **Between the legs** (stick ahead; the light Dangler and the Rogue only, `LEGS_ROLES`; the owner's table said the Dangler only, and asked, "Both"): over 0.35 s the puck goes
  from the forehand back through the skates and out to the backhand spot (then as the puck across). From 20% to 80% of
  that (about 0.2 s) it is under the body and **loose**: no stick check reaches it, but it is on nobody's stick, so an
  opponent's blade within 0.6 m of it takes it (a steal "legs"), and the carrier's shot or pass waits for it to come back
  to the stick. The owner's table said "the Dangler only"; the helper's brief read today's Rogue as the Dangler, and both
  are light classes in `Skater.ROLES`, so both have it (Claude's reading, easy to trim).
- **Fake shot into a dangle**: the meter held to its bottom (the fake) and then a dangle within 0.6 s (or while LT is
  still held) sells it: opponent skaters within 5 m bite (no stick check for 0.4 s, sluggish 0.25 s) and his
  next shot within 1 s is read 0.06 s late by the goalie with 0.1 m more error (as the Rogue's smoke, smaller). Events
  `fake_bite`, `sold_shot`.
- **The stick check finds the real puck.** `Match._sticks` (and the Monk's flurry) test the blade's path against the
  puck where its carrier's blade holds it this tick (`blade_spot`), not last tick's `puck.pos`: after a toe drag or a
  puck across, a check aimed where the puck was misses. But a puck on its way across toward the checker
  is easier to hit (#294, "The stick check" above) (a `dodge` event, `dangle_dodges` stat); a check from the side
  away from a shielded puck (the checker more than 0.2 m over on the other side of the body, the puck at least 0.45 m
  out on its side) meets the body (`shield_block`, nothing happens; `Match.shield_blocks`); from the puck's side it
  takes it as before. A check along the line of a toe drag from straight in front of the old spot still misses (the
  puck goes 0.45 m across too); one from the forehand front corner can still catch it.
- **The look** (`skater_view.gd`, `deke_hands.gd`): the puck is drawn where the sim has it. Since #414 (the owner:
  "Current ones only") the toe drag, the puck across and the shield skate on underneath and `DekeHands` lays the blade
  on the puck and moves the body for each (`DekeHands.MOVES`, Claude's numbers from reference footage): the **toe drag**
  rolls the blade toe down and snaps the puck in, the body starting bent over it with the weight on the forehand leg
  and coming up centred as it arrives, the head down on the puck; the **puck across** turns the shoulders to the
  backhand, brings the top hand across and up (the shaft steeper), tilts the torso and puts the weight over that knee,
  the head down at the blade, and unwinds the same way back; the **shield** (no reference: Claude's) is low and wide,
  the weight over the puck's side, the other shoulder dipped toward the checker. Between the legs still holds the
  deke's clip as far over (to the arms' reach), as before. skater_check's DEKE line checks the across.
- **Bots** (`Bot._dangle_at`, `_shield_hold`; modest): a carrier with an opponent's stick check sweeping at his puck
  taps RB now and then (15% a tick in the check's first 60%): against a check from ahead between the legs (a
  Rogue, half the time) or the toe drag (half the rest), else the puck across away from the checker. A heavy carrier
  with an opponent within 2.2 m starts the shield now and then (4% a tick) and holds it while one stays that close. A
  presser doesn't stick check into a shield's body.
- **Online**: RB rides INTENT's flag 64 as before; the new skater fields go in the snapshots (online version 34; 33 is
  left for the shot-types ticket, 217). **Play log**: the `in` edges for `backward` (with `puck`), then the sim's
  `dangle` event (dangle, sold, from, to), `dodge`, `shield_block`, `fake_bite`, `sold_shot` lines.
- **Controls help**: "Dangle (with puck)" on RB / Z|MB4, on the pause card and practice's right-hand column.

**Bots before and after** (`selfplay.gd --games=20`, seeds 100 and 200; master at the branch point, then #218):

| | seed 100 before | after | seed 200 before | after |
|---|---|---|---|---|
| goals a game | 5.1 | 5.4 | 5.5 | 5.7 |
| shots a game (scored) | 19.8 (26%) | 20.4 (26%) | 18.7 (29%) | 19.1 (30%) |
| save % | 73.1 | 72.1 | 69.3 | 69.2 |
| steals | 380 | 327 | 391 | 287 |
| stick checks (knocked a carrier's puck loose) | 622 (340) | 646 (287) | 615 (360) | 581 (242) |
| goal kinds: rebound / pass / deke / breakaway / point / other | 38 / 17 / 4 / 35 / 1 / 6 | 40 / 14 / 15 / 37 / 0 / 1 | 45 / 17 / 7 / 33 / 3 / 3 | 36 / 22 / 3 / 45 / 3 / 3 |
| dangles a game (toe / across / shield / legs) | - | 9.9 (38 / 89 / 69 / 3) | - | 8.8 (38 / 80 / 57 / 2) |
| stick checks dodged / blocked by a shield | - | 25 / 2 | - | 34 / 0 |
| goals / steals within 1.5 s of a dangle | - | 7 / 89 | - | 7 / 85 |
| problems | 0 | 0 | 0 | 0 |

Goals move little (+0.3, +0.2 a game; save % within a point). Stick checks win the puck less often (340 to 287, 360
to 242 knocked loose; steals down 14% and 27%). Only 25 and 34 of those are counted dodges; the rest comes from the check
now testing the puck's real spot this tick rather than last tick's `puck.pos` (not measured apart). The deke goal kind jumped on seed 100 (4 to 15) but not on seed
200 (7 to 3): noise at 20 games. Between the legs is rare (bots save it for a check from ahead with a light carrier).

## Class abilities

The owner (#62): ""Class ability" will go to Y and be more like a fantasy ability. Let's start with the barbarian."
Y (V on the keyboard) is each character's own move, not the class's: `Skater.ABILITIES` maps a look to its ability,
and a skater without one does nothing on Y (the strip in practice shows the row, named for the ability, only for a
skater that has one). Both Barbarians (#254) have the bat swing, both Rangers the arrow (#115) and both Paladins the smite (#123), both Rogues the smoke bomb (#174); only the
hidden Sniper and Dangler have none.

**The cooldown icons** (#165, Sean: "The next thing I want to add is a small icon for using a power with a more
visible cooldown timer. I also want a cooldown timer for hitting."; `scripts/view/cooldown_icons.gd`, `CooldownIcons`,
one on each person's crosshair overlay, so each split-screen cell has its own). Beside the meters under the crosshair,
on the side away from the skater (the camera is over the stick side's shoulder, so a right-handed shot's skater is
drawn left of the middle and the icons go right; a left-handed one's the other way), level with the meters: the class
ability's icon (44 canvas px across, about 53 px at 1920x1080 full screen; never smaller in a split cell) and, further
out, the body check's (28). Each is a gold symbol on a dark round plate with a gold rim, drawn in code
(`CooldownIcons.symbol`; all of them: `docs/ui/cooldown_icons.png`). The ability's icon shows what Y would do right now
(`CooldownIcons.shown`): without the puck the class ability (`Skater.ability()`): the barbarian's bat with a swoosh, the
Ranger's arrow, the Paladin's war hammer in a burst of light, the Sorcerer's freeze as a snowflake, the Druid's curling
vines, the Rogue's smoke bomb with its fuse and puffs, the Cleric's holy shield (a heater shield with a cross), the
Monk's flurry (five stick jabs fanned across the half circle); with the puck the with-the-puck one where the class has
it (`Skater.puck_ability()`, `has_puck`): the barbarian's blast as a burst, the Ranger's rocket (a puck with speed
lines), the Paladin's holy light (a sun), the Sorcerer's mirrors (a solid diamond between two outlines), the Druid's
penguin, the Cleric's guided shot (a curving path with an arrowhead), the Rogue's sneak attack (a dagger), the Monk's
burst (three chevrons). The two share one cooldown (`ability_cd`; all eight classes spend the same seconds either way),
so only the symbol changes as the puck comes and goes: the sweep and the seconds go on (Claude's call: the icon says
what the button would do, as the strip does). A fist landing a knock is the body check's. A skater without either
ability (the hidden classes) shows the fist only. While one recharges, its symbol dims
under a dark sweep that unwinds clockwise from twelve o'clock, and the seconds left are in the middle (whole seconds
rounded up, one decimal under 3 s: "7", "2.4"); when it's ready it lights up with a 0.45 s flash and a ring going
out. Under each, its button for the person's device (UiText.CONTROLS: Y / V, LB / E). They took the place of #123's thin
gold bar under the crosshair (Claude's call). They read only `Skater.ability()`, `puck_ability()`, `has_puck`, `ability_cd`, `Match.ability_cooldown`
and `Skater.cooldown`, so an ability's change shows by itself: a wait that drops at once starts a new, shorter turn of
the sweep. `Skater.cooldown` is shared: a deke sets it too (0.8 s) and the
body check waits for it either way, so the fist shows that wait as well. None for a person in goal. Online they work
on a client as they are: snapshots carry every Skater field. Pictures: `tools/ui_shot.gd`'s `cd1`, `cd1_ready`,
`cd2`, `cd4`, `cd_practice`, `cd_puck` (`docs/ui/cooldowns_*.png`; `cooldowns_puck_1920x1080.png`: the Rogue with
the puck, his dagger), `--icons` for the sheet of every symbol (`docs/ui/cooldown_icons.png`); flow_check's `#165`
steps. The icons sit beside #217's shot word (SNAP / WRIST / SLAP, right of the power bar) with room to spare: the
word ends about 96 canvas px right of the middle, the ability's plate starts at 110 (`cd1` holds a wrist shot to show
it).

**Nothing to use it on** (#464: 29 of 36 of the owner's freeze presses were refused as TOO FAR while the icon looked
ready). When the ability is ready but Y would do nothing, its symbol is slate and see-through in a broken ring: no sweep
and no number, so it isn't taken for a wait. It lights up gold the moment it has a use, and the "ready" flash is kept for
a wait that ends with one. `Match.y_none` (reads only) asks what the press itself asks: the freeze (`freeze_why`: too far,
in a goalie's hold, frozen already), the holy shield (`shield_target`: no teammate under the crosshair or near), the sneak
attack (`Wraparound.why_not`: not behind their net, skating across), the Bard with the puck (he has no move for it), the
blink with no room. Everything else always goes and stays lit; so does everything outside play and in a Cleric's silence.
Y pressed for nothing: an ember ring beats round the icon, besides the word (`CooldownIcons.refuse`, `Game._refused`).

**The short messages** (#464; `Hud.toast`; they used to lie over the net just above the crosshair). SAVE!, BIG HIT!,
WINS THE DRAW and the rest stand at the top of the picture, under the score panel, in every split-screen picture too (its
top edge where the panel isn't); lower only where the person's corner tag or the draw's prompt is in the way, beside the
tutorial's card, smaller when they are wider than the picture. In split screen a word is only in the pictures of the
people it is about: the hitter's and the hit one's, whoever lost and took the puck, the one who pressed; what concerns
the whole game (SAVE!, POST!, WHISTLE, the draw, the offside) is in all of them, and a hit between two bots in none. An
answer to the person's own press (TOO FAR, SILENCED, NO TEAMMATE, GET BEHIND THE NET, TOO SOON!) pops in at 1.45 times its
size and stays a whole second.

**Name tags that would lie on each other** (#464; `NameTags._give_way`): only one stays, the others fade. People's tags
(and a drill's marked target) come before bots', then the nearer. A tag giving way starts to go 6 px before the two
touch and comes back only once it is 14 px clear, and the one that stayed keeps its place until the other is 2 m nearer, so nothing flickers.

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
- 5.25 s from one swing's start to the next (`SWING_COOLDOWN`; 7 before #282, the owner: "barbarian swing increase range
  by 25%, reduce cooldown by 25%"): rare enough to be an event, often enough to matter in a
  3-minute match.
- Contact: each tick of the swing, the part of the arc the stick went through that tick; an opponent skater whose
  middle it passed within 2.375 m (`SWING_REACH`, 1.9 before #282, middle to middle: the stick's 1.7 m, the body it meets and a little more; the arc widened by
  his body's width) loses his head. Never a teammate, never a goalie (Claude's choice: a headless goalie would hand
  over a goal), never one already down or headless; only in play.
- The puck: he can't swing while he has it (the swing needs the stick free; Y with the puck does nothing) and can't
  pick it up mid-swing (Claude's choice). A victim with the puck drops it where it was on his stick, still and loose.
- The victim: lies headless on the ice for 1 s (`HEAD_TIME`, `Skater.State.HEADLESS`), sliding as a knocked-down
  skater does, out of play (no pickups, nothing bumps into him, bots count him out), then respawns with his head back,
  standing still on an end-zone faceoff dot in his own zone facing the net he attacks (#131; it was the centre dot):
  see "Where they come back" below. Faceoffs, goals and the whistle reset him like anyone else.
- What you see and hear: his head flies up and away along the swing, tumbling, bounces once on the ice and shrinks
  away just before he's back, in a puff of snow on his dot (cartoon: the neck is left bare, no blood;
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
- Where they come back (#131, the owner: "exploded/decapitated players now respawn on their defensive dots rather
  than center ice"): every way out of play (the head-off, the body check's burst, the Ranger's arrow on a light
  skater) ends in `Match._respawn`, and `respawn_spot` picks one of the two end-zone faceoff dots (`Rink.END_DOT`,
  +-7.9 m across, 22.5 m from centre) in the zone the skater's team defends: the one on the side of the ice where it
  fell (x >= 0 the +x dot). Claude's pick over "the dot away from the puck": it is easy to predict and puts the
  defender back on the side of the play he left. Never inside another skater: if a skater on his feet stands within
  `RESPAWN_GAP` (1.3 m) of that dot, the other dot; both taken, the first clear spot 1.3 m at a time along the dots'
  line toward the middle (near side first). Goalies and skaters still out of play don't block. The views: the drawn
  skater jumps to the dot at once (Game's and the replay's interpolation never slide across a respawn, even when the
  dot is under `TELEPORT` away), the puff of snow is at the dot, and a person's camera goes behind them there facing
  up the ice (`Game._on_event` "respawn": `PlayerCam.reset_behind`). The play log's `respawn` line has the dot
  (`pos`); `session_report.py` prints a `taken out` line (heads off, bursts, how many came back on an own dot).
  Checks: sim_tests' `_respawn_dots` (both teams, each cause, both sides, a dot taken, both taken), flow_check's
  "a burst (#131)" step (the person and the camera), log_check's "a respawn (#131)".

**The barbarian's rebuff** (#168, the owner: "barbarian passive is that he lightly knocks back any medium or light
character that contacts him"). His passive (`Skater.REBUFF_LOOKS`: both factions' Barbarians, the orc warlord
since #254). Where two bodies touch and are shoved apart (`Match._contacts`), an opponent medium or light skater
(`Skater.weight_of`; never a heavy, never a goalie) is knocked back from him (`Match.rebuffs`, `_rebuff`): its speed
straight away from him is brought up to at least 3.5 m/s (`REBUFF_SPEED`), it is sluggish for 0.25 s (`REBUFF_STUN`,
the stun a whiffed check gives) and rocks for 0.35 s (`REBUFF_WOBBLE`, 0.12 rad: a body check's stumble rocks 0.18).
It stays on its feet and keeps the puck: "lightly" (Claude's reading: losing the puck on every bump would make him a
steal machine). Once a pair every 0.6 s (`REBUFF_PAIR`), so a skater leaning on him isn't knocked every tick. Not while
he is down, getting up, pinned or out of play, nor on a skater that is. A body check landing is still the check
(`_hit`); a skater who has already landed one and stays on him is rebuffed. Teammates only get the usual shove
(Claude's choice, `REBUFF_MATES` false: the owner's "any" could mean them too; a light winger bumping into his own
barbarian and bouncing off seemed wrong). A `rebuff` event (`who` the barbarian, `target`, `pos`, `dir`, `puck`): a
light thud, the body check's crack low and soft (`audio.gd`); no HUD word (it happens about 13 times a game).
`stats.rebuffs`; selfplay prints them. Online version 18.

**The barbarian's blast** (#160, the owner: "Barbarian - it makes his next shot explode through the first defender it
hits (not including the goalie)"). His ability with the puck (`Skater.PUCK_ABILITIES` "blast", `Match._puck_ability`):
Y with the puck charges his next shot (`Match._blast_arm`, `Skater.blast`; an ember glow and sparks on his blade,
`scripts/view/blast_fx.gd`; the HUD says SHOT CHARGED! to him; a low magic hum) and starts the class's one wait
(`ability_cd`) at `BLAST_COOLDOWN` 7 s (the swing's is 5.25 since #282). The charged shot carries it (`Puck.blast`, the shooter's id; the shot event's
`blast`; the puck glows ember-orange in flight, `PuckView`). The first opposing skater that would block it or take it
(`_pickups`: the nearest one it reaches, whether it would bounce off or be caught; #201: also one whose body it
reaches in the air, up to 1.8 m, `BLAST_HIGH`, `_blast_high`, over the 0.55 m a stick takes a puck at) is blasted instead
(`_blast_through`): a light or medium bursts (`_explode`, as a huge body check: out of play, back on an own end-zone
dot after a second; its `burst` event's BOOM!), a heavy is floored for 1.2 s, thrown 6 m/s along the shot (Claude's
call by size, as the Ranger's arrow goes by size: a burst heavy would make the blast a sure way past anyone), and the
puck flies on along its way at 80% of its speed (`BLAST_KEEP`), still his shot (not a block): the same direction,
along the ice and up or down, no bounce. #208 (the owner: "it still seems to bounce off of whoever it hits. i want it
to fly on it's original path instead"): the sim already kept the velocity's direction through the blast; what looked
like a bounce was the aim. A person aiming at the net past a defender had the crosshair on his body (`Aim`'s 1.8 m
capsule), so the shot climbed at his chest (up to 30 degrees from close in) and, after the burst, sailed on up over
the net. Now a charged barbarian's crosshair looks through the other team's skaters (`Aim.resolve`, while
`Skater.blast`; not the goalie, not teammates), so it is on the net behind them: the shot flies at the net, meets the
first defender in its lane on the ice or in the air, and flies on into the net. Still only the first one: the blast
is spent on him (`puck.blast = -1`), and a second opponent behind takes or blocks it as any shot. A fireball goes off where
it went through (`Skater.blast_t` / `blast_at`, 0.6 s, `BLAST_FX`), with the check's crack and the boards' boom, deep;
a `blast_hit` event (`who` the shooter, `target`, `pos`, `dir`, `tier` "explode" or "down"). Goalies are never blasted:
a save spends it (`_saves`), as does any other touch (a teammate's, a stick check), a freeze, the puck slowing under
8 m/s (`BLAST_MIN`) or play stopping (`_blast_upkeep`). The charge is lost if he loses the puck before shooting or
passes it (a `blast_lost` event; CHARGE LOST to him); the cooldown stays spent. Bots: with the puck within 15.5 m of
the net (`Bot.BLAST_RANGE` past `SHOOT_RANGE`), from a decent angle, and an opponent skater in his lane to the net, a
5% chance a tick (`BLAST_CHANCE`) that he charges; charged, he shoots hard from the first spot in range, lane or no
lane (`Bot._blast_at`). Bot matches, seed 3, 6 games: 1.5 charged a game, 3 defenders blasted in all. `stats.blasts`,
`blast_shots`, `blast_hits`, `blast_lost`; selfplay prints them. Pictures: `match_shot.gd --moment=blast
--at=charge|hit [--tier=explode|down]` with `blast.json`. Online version 18 (the new skater and puck fields go out in
the snapshots by themselves).

**The Ranger's arrow** (#115, the owner: "Let's also start the next class. I want the Ranger to be an elf with a cloak.
Their passive is faster speed on max-strength shots. Their active is drawing an arrow from their quiver and shooting an
enemy with their hockey stick, which is also a bow (sort of like the barbarian's sword stick). The arrow travels fast,
and if it hits it blows up small enemies, knocks down mediums, and stumbles heavies."). The Ranger is a fourth class,
`Skater.ROLES["ranger"]`: a medium (size 1, as the Sniper, weight 0.9), its numbers between the Sniper's and the
Dangler's (top 10.4 / sprint 13 m/s, push 12.5, turn 3.1, stamina 1.4), its shot 34 m/s. Both factions' Rangers
(`realm_ranger`, the elf; `greenskins_ranger`, the orc huntress) have the arrow (`Skater.ABILITIES`). Weight tables
(the hockey stop, the ring, the skates' pitch, the centre at a faceoff) go by `Skater.weight_of`. All numbers are
Claude's (`Match.BOW_*`, `ARROW_*`, `FULL_POWER`):
- The draw (`Skater.State.BOW`, `bow` clip): Y / V without the puck. 0 to 0.15 s the free hand goes back over the
  shoulder to the quiver, the arrow is nocked at 0.28 s and drawn to the cheek by 0.40 s, held, loosed at 0.45 s
  (`BOW_LOOSE`), then 0.3 s of follow-through (`BOW_TIME` 0.75). It glides on, slowing 2 m/s every second, and turns
  toward its aim at 6 rad/s (`BOW_TURN`).
- The aim (`Skater.bow_at`): a person's is exactly the crosshair's point (what the ray meets: a skater's body where the
  crosshair is on it, the boards, the ice, or along the ray on open air; `Match.bow_aim`), followed until the loose.
  A bot's is the point it gives (`Intent.target`). The arrow leaves 1.45 m up, 0.5 m in front (`bow_spot`), straight
  at that point at 45 m/s (`ARROW_SPEED`: across the rink's width in 0.65 s; it doesn't drop). Aimed behind the archer
  (it hadn't turned round yet), it goes the way the archer faces.
- The flight (`Match._arrows`, after the bodies move): each tick's stretch against every opponent skater's body, an
  upright cylinder `Rink.SKATER_R` wide and `Match.body_h` tall (1.4 m for a light skater, 1.95 a medium, 2.15 a
  heavy); teammates, anyone down and anyone out of play it passes. The first body it meets is hit, in play only.
- A hit, by the target's size class: a light skater explodes (the body check's burst, #75: out of play, back on an
  end-zone dot in its own zone after `BURST_TIME` 3 s (#157), the same respawn as a head-off, #131); a medium one is knocked down (1.2 s,
  `ARROW_DOWN`, pushed 3 m/s along the arrow); a heavy one staggers (slowed and wobbling `STUMBLE_TIME`, the body
  check's stumble; it keeps the puck). A light or medium carrier loses the puck. The arrow stays in a skater it floored
  or staggered for `ARROW_STUCK` 1 s, riding along (`Skater.arrow_in`, `arrow_off`).
- A goalie's pads stop it dead and it drops to the ice, no harm done (Claude's choice: goalies stay out of the class
  abilities, as with the swing). The boards and glass (up to `GLASS_H`) or the ice hold it for 1 s; over the glass, or
  after 1.5 s (`ARROW_LIFE`), it's gone.
- The cost: 10 s from one arrow to the next (`BOW_COOLDOWN`; the swing's is 7, but the arrow reaches across the rink),
  and never with the puck (the stick is the bow).
- The passive: a shot let go with the meter at `FULL_POWER` (0.95) or more leaves at the class's `full_shot`, 42 m/s,
  faster than anyone's full-power shot (the Sniper's 38); below it, the Ranger's own 34 m/s scale. A person hits it by
  letting go within about 38 ms either side of the meter's top (75 ms in all); a Ranger bot's hard shot hits it half
  the time (`Bot.TOP_CHANCE`). Stats `full_shots`.
- What you see and hear: the bow clip (the string drawn to the hand, the nocked arrow in it); once loosed, the archer's
  view draws its arrow (a 0.95 m shaft, steel head, team-coloured fletching, a faint 4 m streak in flight; stuck where
  it stopped). The HUD says BOOM! (a light), ARROW! (a medium) or STAGGERED! (a heavy) in the archer's colour with a
  camera kick. Sounds (free synth, `tools/synth_bow.py`): a soft low tap as the arrow is nocked, the string's twang and
  whoosh on the loose (`bowstring`), a woody thock where it strikes (`arrow_thunk`); a burst adds the deep thud, the
  gasp and a cheer, a knockdown the knockdown's thud.
- Bots (`Bot._arrow_at`): with the arrow ready, at an opponent who has the puck (or is nearest a loose one), 5 to 28 m
  away and within 90 degrees of the way it faces, with no teammate within 1.2 m of the line, now and then (0.8% a
  tick while lined up), aimed where he'll be after the draw and the flight, at the middle of his body.
- Online: the arrow lives on its archer (`bow_at`, `arrow_t`, `arrow_pos`, `arrow_vel`, `arrow_stuck`, `arrow_in`,
  `arrow_off`), so it goes out in the snapshots with every other skater field and into goal replays; events `bow`,
  `arrow`, `arrow_hit`, `arrow_end`; online version 12. The play log writes those events like every other.

**The Ranger's rocket** (ticket 162, the owner: "Ranger - Extremely fast shot that loses less speed over time"; #198:
"For "with puck" actives that power up the shot, make it power up the next shot rather than actually shooting. For
ranger specifically it feels weak, like a regular shot. I want ranger to be the steph curry of this game; you get a
body on her at center ice or she'll make you pay"): her with-the-puck ability (`Skater.PUCK_ABILITIES`,
`Match._puck_ability` -> `Match._rocket_arm`). Numbers are Claude's:
- Y / V **with the puck** arms her next shot (#198; before, ticket 162 shot at once): `Skater.rocket_armed`, a
  `rocket_arm` event (ROCKET READY), a green glow on her blade (`scripts/view/charge_fx.gd`). The arrow's cooldown
  (`BOW_COOLDOWN`, 10 s, one bar for both) is spent as it is armed. Armed, Y does nothing more. Without the puck Y is
  still the arrow. Losing the puck or passing it loses the charge (`_blast_upkeep`, as the barbarian's: a
  `charge_lost` event, CHARGE LOST).
- Her next shot carries it (`_release_intent` -> `_rocket_shot`): LT exactly through the crosshair as always (a bot's
  at its target), at `Match.rocket_shot_speed` (#278, the owner: "lower ranger rocket speed bonus on the shot by 75% for
  snapshot, 50% for wrist, and 25% for slap shot"): the speed the same shot leaves at without the rocket
  (`shot_speed_for`) plus `ROCKET_SHARE` (snap 0.25, wrist 0.5, slap 0.75) of the rocket's bonus over it, never less than
  0. The whole bonus goes up to `Match.rocket_speed`: her full-power 42 m/s from `RANGE_NEAR` 10 m in, up to 50 m/s
  (`ROCKET_SPEED`; both 4.47 m/s more since #365) from `RANGE_FAR` 26 m out, straight between; until #278 every armed shot left at that. From 10 / 26 m:
  (a perfect shot gets `ROCKET_PERFECT` 1.8 m/s on top, #467)
  a snap 29.7 / 31.7 m/s (25.6 without), a wrist shot at the meter's top 36.8 / 40.8 (31.6), a slap 48.3 / 49.6 (48.3).
  The deadeye is as it was, and from range it is what scores: at a set goalie a bot's armed wrist shot at the corners scores
  32% from 25 m and 29% from 30 m, though it leaves 10 m/s slower than before (16% and 28% then), a snap 31% and 30%, a
  slap 11% and 13% (the goalie sees its wind-up); from 8 m none of them more than 1%.
  A `rocket` event (dist, edge, late); DEADEYE! on her HUD from half the edge up.
- Drag: while it flies the puck has `Puck.ROCKET_DRAG` (0.2) of its usual ice and air drag (`Puck.drag`,
  `start_rocket`), so it loses about 1 m/s in 20 m. A touch (a save, a
  block, a stick: anything that resets `flight_t`, `Puck.fly`), a bounce off the boards, a post or a net, a new
  release or a freeze ends it (`end_rocket`).
- **The deadeye** (#198): the edge grows with the distance from the goal as it leaves (`Match.range_edge`: 0 from
  `RANGE_NEAR` in, 1 from `RANGE_FAR` out). With `RANGE_CHANCE` 0.75 times the edge the goalie reads it `RANGE_LATE`
  0.25 s late, and it always misreads where it crosses by `RANGE_ERR` 0.15 m times the edge more (the puck's
  `read_late` and `read_err`, on top of the shot's own late read, #99, as smoke adds its own). The
  edge is on the puck, not in the goalie's numbers, so it holds when the goalie's reactions are retuned (ticket 196):
  tuned with the reactions as they are (25 m 65%, 28 m 44%, 30 m 41% of 96 corner shots) and about 30% quicker
  (`MOVE_REACT_SET` 0.09, `MOVE_OUT` 0.07: 40%, 42%, 41%), where her full-power shot scores none from any of them.
  Sim test `_deadeye` (48 shots at the four corners from three angles at a set goalie): from 25-30 m 49% of the armed
  shots score, 0% of her full-power shots; from 8 m the same (31 and 31 of 48).
  Since #270 (a goalie no longer tracks a shot it hasn't read, `Goalie.unread`): `RANGE_CHANCE` 0.9 times the edge
  squared, and when it comes the goalie reads it at least `Goalie.late_by` late (only `LATE_LEFT` 0.12 s before the
  puck gets there). `_deadeye`: 32% of armed rockets from 25-30 m, 10% of her full-power shots; bots' rockets in matches
  score as before (36-41%); from 18-20 m a set goalie lets in about a quarter (none before). See "Good shots from range
  go in sometimes (#270)". #274: from 22 m out it is read in time to move for it, and misread
  more (`RANGE_ERR` 0.55): "Long shots are always read in time (#274)".
- Goalies: the goal grid at 50 m/s (sim test, close in) has 38 of 75 score, as the grid's 38 m/s column (36 of 75).
- What you see and hear: the puck's streak (`PuckView`) longer (0.1 s of flight, up to 5 m), 2.2 times as thick and
  bright fletching green while `Puck.rocket` is set; arming: the bowstring, soft and high; the shot's crack plus the
  bowstring's whoosh, lower and louder (the `rocket` event).
- Bots (`Bot._rocket_at`): with the cooldown ready, `ROCKET_MIN` 18 to `ROCKET_MAX` 32 m out (about the blue line to
  beyond centre ice) in front of the net with an angle and a lane (the goalie aside), 5% a tick while lined up, she
  arms it; armed, she shoots it at the open side of the net from the first spot within 32 m with an angle and a lane.
  Defending her (`Bot._ranger_threat`): a Ranger carrying the puck more than `RANGER_ROOM` 14 m from their net with
  the rocket ready or armed gets no room: the presser (the nearest defender) skates straight at her, sprinting.
- Online: the puck's `rocket`, `drag` and `drag_t` and the skater's `rocket_armed` go in the snapshots; `rocket_arm`,
  `rocket`, `charge_lost` events; online version 29 (18 was the rocket's first).

**The Paladin's smite** (#123, the owner: "For his ability lets make him smite the area around him, knocking people
back and knocking light players down."). The Paladin is a fifth class, `Skater.ROLES["paladin"]`: a heavy (size 2,
weight 1.6, as the Barbarian), a touch slower (top 9.6 / sprint 12 m/s, push 9, turn 2.6 since #291, stamina 1.1, shot 30 m/s),
`"steadfast": true`. Both factions' Paladins (`realm_paladin`, the Meshy knight; `greenskins_paladin`, the orc
berserker) have the smite (`Skater.ABILITIES`). Heavy-only rules (the heavy check's reach, the bots' habits with a heavy)
go by `Skater.weight_of`. All numbers are Claude's (`Match.SMITE_*`, `Bot.SMITE_*`):
- The wind-up (`Skater.State.SMITE`, `smite` clip, `SMITE_TIME` 0.85 s): Y / V, without the puck (#161: with it, the
  holy light below). The stick
  comes up overhead in both hands by 0.30 s, held, then slammed blade-first on the ice at 0.40 s (`SMITE_WINDUP`, the
  strike), held down to 0.55 s and back to the carry. He faces the left stick's way as Y goes down (straight ahead when
  centred) and can still turn that way at 3 rad/s through the wind-up; he slows 4 m/s every second, feet planted.
- The strike (`Match._smite_strike`, in play only; #155, Sean: "The Paladin's ability only seems to work at a very short range. Make it so that when you use it very close they are killed (similar to how the barbarian works), but if they are further away (within the boundary of where the marks are on the ground) they are knocked away and lose the puck."): measured from the strike point
  (`Match.smite_spot`, 1.2 m ahead and 0.25 m to his stick side, where the pillar rises and the crack is centred; it was
  his middle) to each opponent skater's middle (never a goalie, never a teammate, nobody already down, getting up or
  out of play):
  - within `SMITE_KILL_R` 1.5 m (Claude's number) the head comes off: the swing's `_behead` (the puck dropped,
    `HEADLESS`, out of play, `_respawn` on an own end-zone dot after `HEAD_TIME`), the `head_off` event and `heads`
    stat, plus `smite_kills`; the `smite_hit` tier is `head`. Every size.
  - out to `SMITE_R` 4 m, the crack's edge (the marks on the ice), thrown straight away from the strike at
    `smite_push`: 10 m/s at the kill ring falling to 6 at the edge, times 1 / 0.8 / 0.5 for a light / medium / heavy
    (`SMITE_SIZE`), and the puck knocked off the stick along the throw at 3 m/s, every size. A light one is floored
    (`DOWN`, `SMITE_DOWN` 1.1 s, then up); a medium one knocked back (stunned and wobbling as a body check's
    knock-back); a heavy one stumbles. Whatever they were doing ends (a pinned one is freed).
  - past `SMITE_R`, nothing.
  - one in holy light (`Match.untouchable`, #177) anywhere in it is left alone: no head off, not thrown, keeps the
    puck (a `holy_block`). He never has the puck when he smites: Y with it is his holy light (#161).
  Why it felt short before (#155, measured): the reach was from his middle while the eye follows the pillar 1.2 m
  ahead; the crack's rays ran out at random lengths (half stopped at 2.5-3.4 m) so its edge didn't read; and out there
  only a light lost the puck (`SMITE_LOOSE` 5.5 m/s: a medium within about 2 m, a heavy never), a heavy at the edge
  nudged 2.5 m/s.
- The cost: 10 s from one smite to the next (`SMITE_COOLDOWN`, as the arrow). The HUD's ability icon beside the
  crosshair counts it down (#165, "The cooldown icons" above; `Match.ability_cooldown`).
- The passive, steadfast (`Match.steadfast`, `_brace`): a body check that would pin him to the boards (#76, `pins`) is
  shrugged off: he braces, wobbles `STUMBLE_TIME`, keeps his speed (minus any push into the boards) and the puck; the
  checker bounces off. The check event's tier is `brace` (with `would`: what it would have been); stats `braces`.
  In open ice he takes checks like any heavy. "Pinned" means the #76 pin: nothing else holds a skater on the boards.
- What you see and hear (the owner's pick, look 2 of `docs/concept/paladin_smite.jpg`): `scripts/view/smite_fx.gd`
  (`SmiteFx`, a separate piece so the look can be swapped), driven by `Skater.smite_t` / `smite_at` / `smite_c` (both
  the strike point `Match.smite_spot` since #155): a pillar of golden light 7 m up from the strike, white at its core,
  gone in 0.5 s; a flash at the blade; a sun-shaped crack round the strike point (`assets/fx/smite_crack.png`,
  `python tools/make_smite_crack.py`), its long rays running into a thin rim crack that lies exactly on `SMITE_R`
  (the texture's rim is at `EDGE` 0.96 of its half-width, `SmiteFx.CRACK_EDGE` the same, the decal sized
  `SMITE_R * 2 / CRACK_EDGE`), and a faint gold ring at `SMITE_KILL_R` (#155), spreading out in 0.14 s and fading
  out by `SMITE_FX` 1.6 s; gold sparks and ice chips thrown up and falling back. The HUD says SMITE! when it reaches
  someone, with a camera kick. Sounds: his skates dig in for the wind-up (the hockey stop's scrape, low); the strike is
  `smite` (free synth, `python tools/synth_smite.py`, then `make_sfx.py --set=smite:1,2,3,4`: a deep falling boom, ice
  crackle and a bell-like shimmer); a light floored adds the knockdown's thud; two or more reached, the gasp and a cheer.
- Bots (`Bot._smite_at`): with the smite ready, never while he has the puck (#161), looking at where everyone will be
  at the strike and where the stick will land (`Match.smite_spot_from`, facing the way it turns), and leaving out
  anyone in holy light (#177): an opponent it can face inside 80% of the kill ring (`SMITE_CHANCE_KILL` 6% a tick,
  facing it); otherwise, facing the carrier or the crowd's middle, two or more opponents within 85% of the reach (4% a
  tick), or one who has the puck, or the puck loose by him with an opponent in reach nearer it than any teammate (3% a
  tick, #155; was 2%). Before master's holy light, in PML v PML bot matches (20 games, seeds 100 / 200) that was about
  30 smites and 10-11 heads off a game (9-10 smites, no heads before #155), goals 10.1 / 10.6 a game (9.8 / 11.2).
- Online: the smite lives on him (`smite_t`, `smite_at`, `smite_c`), so it goes out in the snapshots and into goal
  replays; events `smite`, `smite_strike`, `smite_hit`, the check event's tier `brace`; online version 13. The play log
  writes those events; `session_report.py` prints a smite line per Paladin; selfplay prints a `smites` line.

**The Paladin's holy light** (#161, the owner: "Paladin - cannot be knocked down, exploded, poke checked, or bumped for
2 seconds as he's filled with holy light"): his Y with the puck (`Skater.PUCK_ABILITIES`, `Match._puck_ability` ->
`_holy_light`). Numbers Claude's but the owner's 2 s (`Match.HOLY_*`, `Bot.HOLY_*`):
- Y / V with the puck and the ability ready: `Skater.holy_t` starts at 0 and runs to `HOLY_TIME` 2 s (`holy()`), then
  -1 (a `holy_end` event); a `holy_light` event; stats `holy_lights`. No state change: he skates, carries, passes and
  shoots as usual, and the light lasts the 2 s with or without the puck. Cooldown: the smite's 10 s (`ability_cd`). A
  line-up (goal, whistle) ends it.
- Body checks (`_hit` -> `_holy_check`): any tier, at the boards or not, bounces off: the check event's tier `holy`
  (`would`: what it would have been; stats `checks`, `holy_blocks`), the checker stopped dead along the hit and pushed
  back up to `HOLY_BOUNCE` 2.5 m/s; he doesn't move, slow, wobble or lose the puck.
- Stick checks (`_sticks`): a blade that reaches his puck leaves it on his stick: a `holy_block` event (`how`
  "stick"), stats `holy_blocks`; the checker's move counts as having touched (no whiff stumble).
- Bumps (`_contacts`' shove): against a skater not in holy light (and not a goalie) he doesn't give: the other takes the
  whole overlap and bounces off at 1.15 x the closing speed. Two in holy light, or a goalie, shove as ever.
- The class abilities too (#177, the owner: "he should shrug these off too. he shrugs off everything for 2s"), all
  through one check, `Match.untouchable(o)` (today `o.holy()`), which every hit path asks: the body check, stick check
  and bumps above, and the arrow (`_arrows`: it glances off and falls as off a goalie's pads, `arrow_end` where
  `holy`), the roots (#156's line: `roots_line` leaves him out of the held and `_roots_burst` shrugs him off; lit up
  while held, `Skater.skate` frees him at once), the swing (`_swings`: no head off, the swing counts as landed) and the smite (`_smite_strike`: not thrown,
  not counted in its hits), the barbarian's blast shot (`_pickups`: not burst or floored, the blast spent on him, the
  puck then reaches him as any shot) and rebuff (`rebuffs`: never knocked back). Each but the rebuff is a `holy_block`
  event (`how` "arrow", "roots", "swing", "smite", "blast"; once a hit:
  `Match._shrug`), stats `holy_blocks`. A new ability's hit path asks `untouchable` and calls `_shrug`. Not the
  Sorcerer's freeze: it acts on the puck, so his puck freezes and he loses it like anyone. Bots don't aim a swing, an
  arrow or a smite at one in holy light (`Bot._swing_at`, `_arrow_at`, `_smite_at`). Online version 18.
- Look (`scripts/view/holy_fx.gd`, `HolyFx`, from `holy_t`): the smite's gold as an aura: a flash as it starts, two
  breathing shells of light round him 2.3 m tall, a gold halo ring on the ice, rising motes, a gold light; it flickers
  over the last 0.5 s and fades out. HUD HOLY LIGHT! for the person. Sounds (no new ones): `smite` at -7 dB and 1.35x
  pitch; a `holy_block` plays the post's clang, quiet.
- Bots (`Bot._holy_at`, after `_carry`): carrying the puck, the light ready, an opponent skater within `HOLY_NEAR`
  3.5 m coming at him at `HOLY_CLOSING` 1 m/s or more, or within `HOLY_ELBOW` 1.8 m: 15% a tick.
- Online: `holy_t` goes out in the snapshots and into replays; events `holy_light`, `holy_end`, `holy_block`, the
  check event's tier `holy`; online version 17. selfplay prints a `holy lights` line.

**The Sorcerer's freeze and magic attraction** (#126, the owner: "Next class is sorcerer, it's a light gnome",
"Light goblin for greenskins", "For passive let's make her have a longer range for picking up the puck (with magic
attraction)"; #159: "let's update mage so her active is different. let's have her freeze the puck for a moment if
she's within a short range. handlers lose control and it can't be picked up until it's unfrozen.", in place of #126's
ice wall). The Sorcerer is a sixth class, `Skater.ROLES["sorcerer"]`: a light (size 0, weight 0.7, as the Dangler), a
touch slower (top 10.7 / sprint 13.6 m/s, push 13.5, turn 3.4, stamina 1.6, shot 30 m/s), `"attract": 2.5` (2.75 before ticket 451). Both
factions' Sorcerers (`realm_sorcerer`, the Meshy gnome sorceress; `greenskins_sorcerer`, the D&D game's female goblin)
have the freeze (`Skater.ABILITIES` `"freeze"`). Light-only rules (the light's poke, a heavy bot hunting a light, a
light dodging head-on) go by `Skater.weight_of`. All numbers are Claude's (`Match.CAST_*`, `FREEZE_*`, `ATTRACT_*`,
`Bot.FREEZE_*`):
- The freeze (`Match._freeze`): Y / V, only without the puck (the stick is the staff), when `Match.freeze_why` says ""
  : in play, the puck not in a goalie's hold or a net, not frozen already, its middle within `FREEZE_RANGE` 3 m of hers (#279; 4 before)
  on the ice. Otherwise no cast and no cooldown, a `freeze_none` event with `why` (`far`, `held`, `frozen`, `play`);
  the HUD says TOO FAR / NOT NOW / ALREADY FROZEN. At once: a carrier loses it where it is (`_knock_loose` with no
  speed; his wound-up shot or pass is dropped), a shot in flight ends (`_end_shot`), it stops dead on the ice (a lifted
  one drops), and `Puck.frozen` is set to `FREEZE_TIME` 1.2 s. `freeze` event: who, pos, from (the carrier, -1 loose).
- Frozen (`Match._puck`): `Puck.frozen` counts down; meanwhile the puck doesn't move and nothing runs on it: no saves
  or pickups, no goalie cover or play (`Goalie.coverable`, `in_reach`), no stick sweep, no pull (`_attract`). At 0 it
  thaws (`thaw` event), loose and still; pickups run again the next tick. A faceoff's new puck is never frozen.
- The cast (`Skater.State.CAST`, `cast` clip, `CAST_TIME` 0.7 s; the staff strikes the ice half way): she turns toward
  the puck (`cast_dir`) at 6 rad/s and slows 2.5 m/s every second. Ending it facing the puck, a puck that thaws in her
  pull's reach slides to her.
- The cost: 15 s from one freeze to her next Y (`CAST_COOLDOWN`, #303; 10 before). The HUD's ability icon counts it down (#165).
- The passive, magic attraction (`Match._attract`, once a tick before the puck moves): with the puck loose in play, on
  the ice (up to `PICK_HIGH`), not in a net, not in either crease (`Match._in_crease`), not frozen, and no faster than
  `ATTRACT_MAX` 9 m/s, the Sorcerer nearest it whose blade is within her reach (`ROLES` `attract`, 2.5 m) and who
  could take it (`can_act`, `no_pick` 0) draws it: its flat velocity turns toward `ATTRACT_SPEED` 5.5 m/s at her blade
  plus her own velocity, at `ATTRACT_TURN` 30 m/s every second, never upward; she takes it as anyone does
  (`_pickups`). Never a puck on a stick or in a goalie's hold. `pull_t` counts up while she draws it (the ribbon);
  `attract` as a pull starts.
- What you see and hear: the frozen puck is an ice flower (#257, the owner: "we need an animation for the puck being
  frozen in place by sorceress. use some meshy credits on that"; their pick, look 2 of `docs/concept/freeze_puck.jpg`;
  before it, a clump of ice spikes), `scripts/view/frozen_puck_view.gd` (`FrozenPuckView`, a child of `PuckView`, from
  `Puck.frozen`): seven crystal petals burst open out of the ice in 0.12 s with a kick of snow and feathery frost
  racing out, snap shut over the puck by 0.24 s (a glint), hold it raised and tipped inside the clear bud, shiver and
  glow from 0.45 s before the thaw, spring open in the last 0.13 s, and for 0.5 s after it fall flat while shards fly.
  The puck is raised in the drawing only: the sim's never leaves the ice. One Meshy petal (`assets/fx/src/`, bowed by
  `tools/prep_ice_petal.py`) drawn as every petal and shard; the frost is `tools/make_ice_frost.py`'s. The pull (the
  owner's pick, look 2 in `docs/concept/sorcerer_effects.jpg`) is
  `scripts/view/attract_ribbon_view.gd` (`AttractRibbonView`: a wavy two-strand ribbon of pale blue magic with
  sparkles, from the puck to her blade, the waves travelling toward her, drawn mixed over the ice, since an added glow
  hardly shows on white ice). Separate pieces, so either look can be swapped; `SkaterView._sorcery` places the ribbon,
  ending on the drawn puck (`SkaterView.puck_at`, set by the game and the picture tools). The HUD says FROZEN! to her
  and to the carrier it came off. Sounds (free synth, `python tools/synth_ice.py`, then
  `make_sfx.py --set=ice_rise:1,2,3,4`, `ice_shatter`, `magic_pull`, one set a run): the skates' scrape as the staff
  comes up and `ice_rise`, pitched up, as it freezes; `ice_shatter`, soft and higher, as it thaws; `magic_pull` as a
  pull starts.
- Bots (`Bot._freeze_at`): with the freeze ready and `freeze_why` "", `FREEZE_CHANCE` 8% a tick on an opponent skater
  carrying it, or `FREEZE_LOOSE_CHANCE` 5% on a loose puck when an opponent skater is within `FREEZE_LOOSE_NEAR` 2 m of
  it and nearer than she and her teammates. Never her own team's puck.
- Online: the freeze lives on the puck (`Puck.frozen`) and her turn on her (`cast_dir`), the pull on her (`pull_t`), so
  they go out in the snapshots and into goal replays; events `freeze`, `freeze_none`, `thaw`, `attract`; online
  version 16. The play log writes those events; `session_report.py` prints a sorcery line per Sorcerer; selfplay prints
  a `freezes` line.

**The Sorcerer's mirrors** (#163, the owner: "Sorceress - make two mirror copies of the sorceress near her on either
side, all facing the opposing net. moving LS left or right will switch her to that side, while moving it forward or
neutral will have her remain. the mirrors copy her moves exactly, but only the true one has the puck."): her class
ability with the puck (`Skater.PUCK_ABILITIES` `"mirrors"`; `Match._puck_ability` calls `Mirrors.cast`). All in
`scripts/sim/mirrors.gd` (`Mirrors`); every number is Claude's:
- Y / V with the puck, on her feet in play: she is turned to face the net she attacks (her speed kept, now along that
  way), and the row's way is fixed as her right (`mirror_side`). Spots -1 left, 0 middle, +1 right, `GAP` 3.5 m apart (#303; 1.75 before),
  the middle where she stood. The real one's spot (`mirror_spot`) is the left stick (`Intent.stick`, else `move`):
  across at least `SIDE_MIN` 0.35 and more across than forward, that side; else the middle. The others are the mirrors
  (`mirror_live`, a bit each). Over `SPREAD` 0.3 s all three slide out from her (`Mirrors.spread`, eased; she is moved
  along the row with them, kept inside the boards). `mirrors` event: who, spot, pos. Cooldown: `Mirrors.COOLDOWN` 10 s
  (a freeze's is 15 s, #303), in the freeze's own `ability_cd`: one wait for both.
- A copy is drawn at `Mirrors.spot_pos`: her place plus its offset along the row, kept inside the boards; it has her
  velocity, facing, state and clip, and a fake puck at her puck's offset. The sim gives them nothing else: no body for
  contacts, no pickups, nothing for the puck or goalies.
- Pops (`Mirrors.step`, every tick after the stick checks and before contacts): an opponent in a body check (`CHECK`,
  not landed yet) whose middle comes within 2 x `SKATER_R` + 0.1 m of a mirror's, or a stick check whose blade's path
  this tick passes within `STICK_R` + 0.1 of its fake puck or `SKATER_R` + 0.1 of its middle: the mirror pops
  (`mirror_pop` event: who, by, how `body` / `stick`, spot, pos; `mirror_pop` per-spot fade time). The checker goes on
  through (its check hasn't landed: a whiff unless it then reaches someone real).
- The end: after `TIME` 4 s, or once she no longer has the puck (a shot, a pass, a check, a steal), or play stops, or she
  is out of play: the ones left pop together (`mirrors_end` event: why `time` / `puck` / `play`). Each fades for
  `POP_FADE` 0.35 s; `mirror_t` goes back to -1 when nothing shows.
- Bots: a Sorcerer carrying into a defender ahead within `Bot.MIRRORS_NEAR` 5 m uses it at `MIRRORS_CHANCE` 6% a tick
  (before passing when pressed or the deke), the stick left, right or centred at random, ahead when the side has no room at the boards (`Bot._mirrors_at`, #303). The bot
  that presses a carrier with mirrors up chases the copy it guessed (`Mirrors.chase_spot`: fixed per cast from
  `mirror_seed` and its id; the real one `REAL_PICK` 40%, each live mirror the rest shared, a popped one dropped) and
  checks it (`Bot._press_mirror`: the body check within 2.4 m, else the stick check at its fake puck).
- What you see and hear: `scripts/view/mirror_view.gd` (`MirrorView`, a child of her `SkaterView` that undoes its
  frame: a copy is posed by where it is in the rink, #522): a `SkaterView` per copy synced from a copy of her fields with only its place changed, and a fake puck with its
  shadow; a sliver growing to her width as each appears and thinning away as it pops, with a pale pillar of light, a
  ring on the ice and glints. While any is up her name tag and the gold puck marker are hidden (`SkaterView.mirrors_up`).
  HUD: MIRRORS! for her, ILLUSION! for whoever popped one. Sounds: `magic_pull` pitched up as they go up, `ice_shatter`
  pitched up as one pops, softer as they end.
- Online: her `mirror_*` fields go in the snapshots and goal replays by themselves (plain fields); online version 18.
  Pictures: `match_shot.gd -- <out> --moment=mirrors [--spot=left|middle|right] [--after=0.6] [--pop]`.

**The Druid's roots and thorns** (#141, the owner: "Let's do Druid next. Medium elf for the realm. Hockey stick isn't
just a leafy staff with a hockey blade. Active is roots that instantly trip player in crosshairs. Passive idk"; #156,
Sean: "The Druid's ability doesn't do anything despite the fact that it says it adds roots. Make roots hold nearby
characters in place for a short time." and "Instead of the druid ability just being in an area around him, make it a
line ability where he is aiming"): a medium (`Skater.ROLES["druid"]`), the Realm's elf and the Greenskins' orc.
Why #141's roots seemed to do nothing: they needed the crosshair's ray within 0.35 m of an opponent's body (a person
not aiming at someone had one there about 7% of the time); a miss gave only a half-second NO TARGET and no cooldown,
and with the puck (as practice starts) Y did nothing at all, not even a word. #156: Y (V), without the puck, always
casts and always takes the cooldown. `Match.roots_way` locks the way at the press: a person's from him toward where
the crosshair's ray meets the ice (more than 1 m off him; else the ray laid flat), a bot's toward its
`Intent.target`. He goes into `State.ROOTS` (the `roots` clip: the stick pointed that way, stamped down, `ROOTS_TIME`
0.5 s), and at `ROOTS_HIT` (the 8th tick, 0.13 s) `_roots_burst` lays a line from where he is along the way,
`ROOTS_LEN` 12 m long, cut short by the boards (`roots_reach`), and holds every opponent skater `roots_line` finds:
never a teammate, never a goalie, nobody down or out of play, nobody untouchable (#177: in holy light or a Cleric's
shield, a `holy_block` with how "roots" instead; one lit up while held is freed at once); its middle within `ROOTS_HALF` 0.75 m plus its body
(`Rink.SKATER_R` 0.45) of the line and between its ends. Held: `Skater.rooted` = `ROOTS_HOLD_TIME` 1.5 / 1.5 / 1.1 s by
size (light, medium, heavy); `Skater.skate` gives it no stride and no sprint and `ROOTS_STOP` 28 m/s/s brings it to a
stop (from 11 m/s in 0.4 s); a body check's lunge, a deke and a hockey stop under way end, and none start (`_actions`);
it stays on its feet in SKATE, turns toward its stick, keeps the puck and can pass, shoot and stick check. It can't
skate backwards either (#216: `Skater.backward` stays off while held), but it can dangle (#218: RB with the puck only
moves the puck on its blade, so the toe drag, across, between the legs and the shield all still work; Claude's call).
A knockdown, a pin or going out of play frees it, and so does a faceoff. Not with the puck (Claude's, #141: the stick
stamps the ice): Y with the puck is his penguin (ticket 164, below), which shares the cooldown, so the roots are never
ready while he is a penguin; the old `roots_none` event and NOT WITH THE PUCK are gone. A Cleric's silence (#175)
stops his Y near her as anyone's. Cooldown `ROOTS_COOLDOWN` 16.5 s (#281, the owner: "druid roots increase cooldown by
50%"; 11 before). Events `roots_cast` (who, way) and `roots` (who, pos
the line's start, end, held: the ids); stats `roots`, `roots_held`. The view:
the Druid's `roots_from`, `roots_at`, `roots_t` (`ROOTS_FX` 1.0 s) drive `scripts/view/roots_line_fx.gd` (a wave of
vines running out along the line in 0.16 s across its whole width, a glowing band on the ice the width of the reach
and a crack down its middle, ice chips at the wave's front, sinking back at the end), and each held skater's `root_t`,
`root_for` drive `scripts/view/roots_fx.gd` (#141's cracked glowing ice and vines wrapping the skates, now round its
feet for the hold, sinking over `ROOTS_SINK` 0.35 s). HUD: ROOTED! (ROOTED xN! for more than one), a small camera
kick at each held skater. The sound plays from the line's middle; no knockdown thud any more.
His passive, thorns (Claude's; `ROLES`' `"thorns": true`; unchanged by #156): in `_sticks`, a stick check whose blade
segment passes within `SKATER_R + THORNS_REACH` of him, or that knocks his puck loose, calls `_thorns` once a check:
the checker is slowed to 60%, stumbles (`stun`, `wobble`) and can't pick up for `THORNS_TIME` 0.5 s; the puck still
comes loose. Event `thorns` (who, target, pos); `thorn_t`, `thorn_on`, `thorn_at` drive `scripts/view/thorns_fx.gd`.
Bots (`Bot._roots_at`, #156): with the roots ready and no puck, it looks down the line toward each opponent 1.5-12 m
off and casts that way if the line would hold the carrier in his own half (`ROOTS_CHANCE_CARRIER` 2% a tick) or an
opponent a moving pass of its team is about to reach (`ROOTS_CHANCE_PASS` 8%). HDL v MDL, 20 games on seeds 100 /
200: 8.2 / 7.8 goals a game (master's trip 8.1 / 8.7), 20-21 casts a game, 1.07 held a cast (casting at every carrier
and any two opponents: 30 casts, 10.9 / 10.2 goals). Merged with the penguin (14 Dec 2026, seed 100): 4.4 goals a
game, save % 77.4, 17.7 casts and 6.5 penguin shifts a game, 1.08 held a cast, problems 0. Online version 38 (#156: the new skater fields; 36 was its number until the block, 37, went in first). The class page: `docs/classes/druid.md`.

**The Druid's penguin** (ticket 164, the owner: "Druid - shape shift into a penguin that has increased basic stats"):
his Y with the puck (`Skater.PUCK_ABILITIES`, `Match._puck_ability` -> `_penguin`). Numbers Claude's (`Match.PENGUIN_TIME`,
`SHIFT_FX`, `Skater.PENGUIN_*`, `Bot.PENGUIN_FROM`):
- Y / V with the puck and the ability ready: `Skater.penguin_t` = `PENGUIN_TIME` 6 s, counting down (`_penguin_tick`);
  a `penguin` event; stats `penguins`. No state change: he skates on with the puck. Cooldown:
  `PENGUIN_COOLDOWN` 11 s from the shift (the one `ability_cd`; the HUD's dial runs over the wait that was started,
  `Match.wait_whole`). Without the puck Y is the roots as before.
- While `penguin_t > 0`, `Skater.stats()` returns the class's numbers with `PENGUIN_STATS` (top, sprint, push, turn,
  shot, stamina, weight) times `PENGUIN_BOOST` 1.15 (`Skater.penguin_stats`), and `weight()` follows: a Druid with the
  puck tops out at 10.9 m/s (9.5 himself), a full shot 37.9 m/s (33), weight 1.15. His size class stays 1 (a medium:
  he never explodes a heavy).
- It ends after 6 s, at once when he is knocked down or out of play (DOWN, HEADLESS, EXPLODED: Claude's call, the puck
  is lost anyway; stats `penguin_downs`), a `penguin_end` event (`why` "time" / "down"); a line-up (goal, whistle) ends
  it quietly. `Skater.shift_t` (0 at each shift either way, to `SHIFT_FX` 0.6 s, then -1) drives the puff.
- Look: `SkaterView` rebuilds itself as `Skater.drawn_look()` (`PENGUIN_LOOKS`: `realm_penguin`, `greenskins_penguin`,
  the Meshy penguins, each carrying its Druid's staff-stick) while shifted, and back; the penguin's scene is loaded
  when a Druid's view is set up. `scripts/view/shift_puff_fx.gd` (`ShiftPuffFx`, from `shift_t`): leaves and feathers
  burst out and drift down in a soft green-white cloud. HUD PENGUIN! for the person. Sound (no new one): the roots'
  burst at -7 dB, pitched up (1.5x in, 1.25x out).
- Bots (`Bot._penguin_at`, after `_carry`): carrying the puck, ready, from `PENGUIN_FROM` 2 m before the offensive blue
  line in.
- Online: `penguin_t`, `shift_t` in the snapshots and replays; events `penguin`, `penguin_end`; online version 18.
  selfplay prints a `penguin shifts` line.
**The Rogue's smoke bomb, sneak attack and pickpocket** (#174, the owner: "Throw a smoke bomb that obscures vision for 2
seconds (hides puck and makes it harder for goalie to react if puck is shot through cloud). With puck - Next shot is
"sneak attack" that is harder to react to, but only if shooting while the goalie is or has recently slid across.
passive - chance to "pickpocket" nearby enemy puck handlers on defense"): a light (`Skater.ROLES["rogue"]`), the
Realm's halfling and the Greenskins' goblin cutpurse (Meshy models). Y (V) without the puck: `_smoke` puts him in
`State.THROW` (`SMOKE_TIME` 0.6 s, the `throw` clip; he turns toward the spot at `SMOKE_TURN` and slows by
`SMOKE_DRAG`), aimed at `smoke_spot` (the crosshair's spot on the ice, a bot's `Intent.target`, cut to `SMOKE_RANGE`
15 m); at `SMOKE_THROW` 0.30 s `_bomb_away` lets it go (`bomb_t`, `bomb_from`; it flies `bomb_time`: the distance at
`SMOKE_SPEED` 18 m/s, at least 0.2 s; `bomb_pos` is its lob for the view). `_smokes` bursts it where it lands
(`smoke_t` from 0) and ends it after `SMOKE_LIFE` 2.0 s. `in_smoke`: within `SMOKE_R` 2.0 m on the ice and under
`SMOKE_H` 2.4 m; `puck_hidden` while the puck is in any cloud in play, and `_see_puck` keeps `seen_pos` /
`seen_holder`, where it was last seen, which bots (`Bot.think`) use instead of the real puck (a carrier's own bot
still knows). A shot whose line from the release to the goal line crosses a standing cloud (`_smoke_shot`) gets
`SMOKE_LATE` 0.15 s on `Puck.read_late` and `SMOKE_ERR` 0.15 m on `Puck.read_err` (added to `Goalie.ai_move`'s error).
Cooldown `SMOKE_COOLDOWN` 10 s. Y with the puck is the wrap-around, below (#283). The passive, pickpocket (`ROLES`'
`"pickpocket": true`, `_pickpocket`, `can_pick`): an opponent carrier (never a goalie, never a Paladin in holy light)
within `PICK_NEAR` 1.8 m, he not in front of it (the cosine off its front under `PICK_FRONT` 0.3), `PICK_RATE` 25% a
second to take its puck (a steal by "pickpocket"); not the same carrier for `PICK_AGAIN` 3 s (`pick_from`,
`pick_cd`). Events `smoke_throw`, `bomb`, `smoke`, `smoke_end`, `smoke_shot`, `pickpocket`; stats
`smokes`, `smoke_shots`, `pickpockets`. The view:
`scripts/view/rogue_fx.gd` (the bomb, the cloud of puffs, the dagger glint on his way round the net) and `PuckView.smoke_hides`
(`RogueFx.covers`, set by the game, the replay and match_shot). Bots: `Bot._smoke_at` (a teammate carrying it in the
zone they attack, 4.5-16 m from the net: `SMOKE_CHANCE` 3% a tick, the cloud `SMOKE_OUT` 3.5 m out toward the
carrier) and `Bot._wrap_at`. Online version 26. The class page: `docs/classes/rogue.md`.

**The Rogue's wrap-around** (#283, the owner: "Change the sneak attack to be sort of an automated wrap-around attempt ...
as long as he's behind the opposing net and moving laterally, pressing y will cause him to wrap around the goal and try to
sneak it into the close corner. ignore crosshair aim for this one. and try to animate it too."): `scripts/sim/wraparound.gd`
(`Wraparound`), in place of #174's armed shot. `why_not`: `DEEP` 0.3 m behind the goal line or more, at most `FAR` 4.5 m
outside the far post and `PAST` 0.7 m past the near one, moving across at `MOVING` 1.5 m/s; else a `wrap_none` event
("behind" or "moving", the HUD's hint) and nothing spent. `start` puts him in `State.WRAP` (`wrap_side` the post's x) and
`step` skates him along `_path`: `LANE` behind the goal line at `SPEED` 9.5 m/s, round the post at `TURN_SPEED` 8, to `END`
beside it. So that he arrives as the stick does, `wrap_t` starts `REACH_T` 0.22 s before: the puck (`hand_f`, `hand_z`)
goes round the post, and at `REACH_T` `_shoot` sends it at `SHOT_SPEED` 20.47 m/s (16 before #365) along the ice to `IN` 0.3 m inside the post
(shot type `Match.WRAP`). The follow-through ends at `TIME` 0.62 s. `upkeep` ends it when his puck or his feet go
(`wrap_lost`). The goalie follows the puck behind its own net from `seen_x`, `LOST` 0.36 s late give or take `LOST_MORE`
0.20, rolled once (`Goalie.step`): that is the knob for how often it scores (0.26 gave 36% from the far side, 0.42 95%).
Cooldown `SMOKE_COOLDOWN`. Bots: `Bot._wrap_at`, 40% of carries within `WRAP_NET` 14 m. The clips `wrap` / `wrap_b`
(`skate_poses.wrap`; `Wraparound.forehand` picks) share its timing; skater_check measures the drawn blade against the sim's
puck. Pictures: `match_shot.gd -- <out> --moment=wrap [--after=0.2] [--way=-1]` (`wrap.json`, `wrap_top.json`),
`scene_shot.gd --cells=wrap@0.10,wrap@0.22,wrapb@0.22`. Online version 44.

**The Cleric's holy shield, guided shot and silence** (#175, the owner: "Cleric: Active - place holy shield around
ally, protecting them for 2s similar to the Paladins active. With puck - Holy magic guides the shot to the corner of
the opposing net closest to the crosshairs. it leaves a golden trail as it curves. Passive - Silence: prevents nearby
opponents from using active abilities"): a light (`Skater.ROLES["cleric"]`), the Realm's Meshy halfling cleric and the
Greenskins' Meshy goblin temple monk. Y (V) without the puck: `Match.shield_target` picks the teammate whose body the
crosshair's ray passes within `SHIELD_SLACK` 0.5 m of, up to `SHIELD_RANGE_AIM` 22.5 m (a bot's: the teammate nearest
its `Intent.target`), else the nearest teammate within `SHIELD_RANGE` 11.25 m (#280: 25% less than before); never herself, never a goalie. Nobody:
no cast, no cooldown, a `shield_none` event (NO TEAMMATE). Someone: `_shield` gives him the Paladin's holy light at
once (`holy_t` from 0 for `SHIELD_TIME` 3 s, `shield_by` her id: everything holy light keeps off, the shield keeps off,
#161's `_holy_check`, `holy_block`, the bump wall, and #177's `Match.untouchable`: arrows, roots, swings,
smites and blasts shrug off him too), and she goes into `State.BLESS` (`BLESS_TIME` 0.6 s, the `bless`
clip; she turns to him at `BLESS_TURN` and slows by `BLESS_DRAG`). A `shield` event (who, target, pos, dist); the
`holy_end` event carries `shield`. Cooldown `SHIELD_COOLDOWN` 10 s. Y with the puck: her puck ability "guided"
(`PUCK_ABILITIES`). Since #198 (the owner: "make it power up the next shot rather than actually shooting") Y arms her
next shot (`_guide_arm`, `Skater.guide_armed`, a `guide_arm` event, GUIDED SHOT READY, a gold glow on her blade from
`charge_fx.gd`; the cooldown spent then; losing the puck or passing loses it, a `charge_lost` event), and that shot
(`_release_intent` -> `_guided_shot`; LT at the meter's speed exactly at the crosshair, a bot's at `GUIDE_POWER` 0.75
of the meter, 28 m/s, at the net's middle) is guided; `guide_corner` (`_guide_corner_for`, as it leaves) picks the corner of the opponents' net nearest the crosshair's ray (or a
bot's target), `GUIDE_IN` 0.32 m inside the post and the bar, `GUIDE_LOW` 0.2 m up for a low one. The puck's
`guide_at`, `guide_t`, `guide_by`; each tick before its substeps `_puck` calls `Puck.steer`: the velocity turns toward
the corner at `2 v sin(a) / d` (a circle's arc from the way it left to the corner), gravity cancelled, so it arrives.
As it leaves it is never more than `GUIDE_OFF` 0.9 rad off the line to the corner. A holder, the boards, a post, the
goal line, another shot or `GUIDE_MAX` 2 s ends it (`_guide_end`, a `guide_end` event). Goalies read a guided puck on
its real way, misjudging it while it bends (#347, "The goalie reads the puck's real way"). The shot's
on-target test is done again with the curve (`Puck.would_score`'s `guide`). A `guided` event (who, corner, pos). Her
passive, silence (`ROLES`' `"silence": 5.0`): `_actions` asks `silencer(s)` before any Y; an opponent Cleric in play and
on her feet within 4 m makes the press nothing (no cooldown, a `silenced` event with who and by; SILENCED on that
person's HUD). Views: `scripts/view/shield_fx.gd` (the bubble, from `Skater.shielded()`), `cleric_fx.gd` (her silence
ring and the blessing's beam to `bless_at`), `guided_trail.gd` (a PuckView child: the golden ribbon while `guide_t`
runs, fading after). Bots (`Bot._shield_at`, `_guided_at`): the shield on a teammate carrier within 11.25 m with an
opponent closing on him (`SHIELD_CHANCE` 12% a tick); the guided shot where the
curve beats a plain one, aimed past the post away from her (`ClericBot`, #481: `docs/classes/cleric.md`, "How bots use it");
a bot within an opponent Cleric's silence doesn't press Y. Online version 24
(the new fields go out in the snapshots by themselves). Stats `shields`, `shield_none`, `guided`, `silenced`; selfplay
prints a `shields` line, its `c` is the Cleric. The class page: `docs/classes/cleric.md`.

**The Monk's flurry, burst and tips** (#173, the owner: "Monk: Active - A flurry of poke checks in a 180 degree arc
in front of him that have a higher chance of dislodging the puck. With puck - Significant speed boost for 2 seconds.
Passive - better range and accuracy when trying to tip a shot-pass on the net."): a medium (`Skater.ROLES["monk"]`,
size 1, weight 0.95), a human monk and an orc monk. Y (V) without the puck: `Match._flurry` puts him in
`State.FLURRY` for `FLURRY_TIME` 0.6 s (facing `flurry_dir`, gliding); `Match.flurry_at(s, t)` is his blade from
`FLURRY_FROM` 0.06 to `FLURRY_TO` 0.5 s: `FLURRY_SWEEPS` 4 sweeps across the half circle in front (from his stick side),
`FLURRY_JABS` 9 jabs out from `FLURRY_NEAR` 0.9 to `FLURRY_REACH` 1.65 m. Each tick `_flurries` checks that path (in
`FLURRY_SPLIT` 8 pieces) against the puck: within `FLURRY_R` 0.4 m, on the ice, loose or on an opponent skater's stick,
it's knocked loose as the stick check's (`_knock_loose`, `STICK_NO_PICK` for him), once a flurry; holy light turns it
away (`holy_block` how "flurry"); a carrier's puck is a `steal` by "flurry". "Higher chance" is coverage: a touch
always knocks loose. Holy light (`Match.untouchable`: a Paladin's, a Cleric's shield) turns it away; within a
Cleric's silence his Y (the flurry and the burst) does nothing, as anyone's. Cooldown `FLURRY_COOLDOWN` 7.5 s (#253; 10 before). Y with the puck: `_puck_ability` "burst", `_monk_burst`:
`burst_t` runs `MONK_BURST_TIME` 3 s (#253; 2 before), `Skater.top_speed` and the stride's push times `MONK_BURST_SPEED` 1.4; then
`MONK_BURST_COOLDOWN` 10 s (one wait for both). Events `flurry` (who, pos, dir), `flurry_hit` (who, from, pos, loose), `monk_burst`, `monk_burst_end`. His
passive, tips (`ROLES`' `"tip": 1.5`; the game had none): in `_puck`'s sub-steps before the pickups, `_tips` takes a
teammate's shot (`puck.shot_by`, not a pass) at `TIP_MIN` 12 m/s or more and at most `TIP_HIGH` 1 m up that comes
within `tip_reach` (`TIP_R` 0.6 x 1.5 = 0.9 m) of his blade, or of his body + 0.1 m; `tip_aim` is his aim on
the other net (a person: `Aim.resolve` kind "net"; a bot: `Intent.target`; within `TIP_NET` 3 m of their goal), else, whichever way he faces, `tip_auto` (#253, the owner: "automatically redirects on
net even if he isn't facing the net"): low inside the post the goalie leaves more open, within `TIP_AUTO` 11 m:
`release` from where it met it (`release`'s `at`), exactly toward that point, at `TIP_KEEP` 85% of its speed (at least
`TIP_SLOW` 22.47 m/s, 18 before #365); it's his shot. A person's crosshair whose line from the puck meets the goalie as it stands
(`_tip_into_goalie`, `TIP_OFF` 0.1 m) is no aim: `tip_auto` (#276). Further than `TIP_AUTO` 11 m from that goal he doesn't tip at all, aimed or not (#403, the owner: "shorten it to about a normal tip's reach"; before, an aimed tip worked from anywhere). With LT held (`one_timer`) he leaves the puck to the
one-timer (a person's held LT, #375; a bot's timed, #348; `_leaves_to_one_timer`), and tips only one faster than `RECEIVE_MAX` or at its nearest just out of reach. Event `tip` (who, from, pos, to, speed); `tip_t`, `tip_at` drive the flash. The
view: the `flurry` clip (`skate_poses.flurry`, baked at 60 fps so its jabs are the sim's: `skater_check` measures the
drawn blade against `flurry_at`), `scripts/view/monk_fx.gd` (the blade's trail, the half disc, the burst's wind and
ring, the tip's flash). Bots: "Bots: the Monk (#302)"; before it they flurried a carrier's
puck in reach now and then, burst only with nobody ahead within 5 m, and stood at the point. Online version 27. The class page:
`docs/classes/monk.md`.

### Shooting abilities against the goalie (#400)

After the #377 shooting test, the owner chose "Fix all three":

- **The Cleric's guided shot from a bot.** The owner: "I'm guessing the cleric bot isn't trying to take advantage of the
  curve ... let's have the cleric bot aim further from the net". `Match._release_intent` sent a bot's guided shot at the
  net's middle whatever it aimed at, so it hardly curved. Now it leaves along its aim, as a person's does. Armed in its
  7-20 m band, the bot aims `Bot.guided_spot`: `GUIDE_WIDE` 2.5 m outside the post, on the side `_shot_spot` picks, at a
  low corner's height. The magic bends it into that low corner. #377's guided drill had found 0-3 m outside all about
  20%, and 2-3 m low the best at 22-23%.
- **The goalie and the Sorcerer's mirrors.** The owner: "the goalie has 3 spots to guard instead of 1, at least for a
  moment until he recognizes the true skater". While her mirrors are up, the goalie guards one of the three
  (`Mirrors.goalie_spot`: `chase_spot` with the goalie's own id, so the real one 40% of the time). It does so until
  `GOALIE_SEES` 1 s after the cast. Guarding a mirror, it plays that mirror's fake puck (`Goalie.seen_puck`, in `step`
  and `cut_angle`). A shot she takes then gets `GOALIE_LATE` 0.15 s on `Puck.read_late`, and the goalie's `set_t` goes
  to 0 (`Match._let_go`). Everything follows from the mirrors' online fields and the cast's seed: nothing new is sent.
- **The Barbarian's blast and a defender in front.** The owner: "the defender is screening the goalies vision until he
  explodes". A blast shot with one of the goalie's own skaters within `SCREEN_W` of its line to the goalie, at any
  distance out (`Goalie.blast_screen`), gets `BLAST_LATE` 0.25 s on `read_late` and `BLAST_ERR` 0.15 m on `read_err`.
  These are the Rogue's smoke's tools. Before, only #196's screen applied: 0.05 s, within 6 m.
- **A blast that bounced off** (the owner, playing: "barbarian's charged shot isn't blowing people up, it just bounces
  off"). `_kneel_blocks` (a skater down on a knee) and `_body_hits` (one going down, stumbling or down) stopped a blast
  shot as any shot and never asked `_blast_meets`. Only `_pickups` and `_blast_high` did. Bots kneel as a shooter winds
  up, so in matches most blasts met a kneeling defender. Both now blast him first.
- **Why blasts from the wing and the point scored 0%** in #377's through-a-defender drill. They were not blasts that
  failed: the defender burst every time. A set goalie stops a plain shot from those spots too. From the point, 20 m
  out, it has time. From the glove-side wing, `Bot._shot_spot` measures the open side from the skater's middle, not the
  puck, and the near-even pick always falls on the far corner, which the goalie covers standing.

  Measured from the blade instead, the wing scored 52%. But bots' plain shots on the move fell from 47-50% to 28-34% in
  the same drills, so the change was left out (Claude's call). Picking the open side is a question for a ticket of its own.

Measured with the balance suite's shooting drills (`--drills=`, #400), the same reps before and after:

| | Before | After |
|---|---|---|
| Cleric, the guided drill, a bot's aim (six spots, 480 shots) | 15.8% | 33.3% |
| ... at a set goalie / a moving one | 9.2% / 22.5% | 42.5% / 24.2% |
| ... her plain shot, for comparison | 14.2% | 14.2% |
| Cleric, the bots' drill, armed: set goalie / on the move | 4.7% / 35.1% | 39.4% / 45.2% |
| Sorcerer, the holes drill, mirrors up (4,500 shots; plain 9.7%) | 10.0% | 17.4% |
| Sorcerer, the bots' drill, mirrors up (plain 47.0%) | 24.9% | 61.4% |
| Barbarian, blast through a kneeling defender, from the slot (50) | 0% (blocked every time) | 84% (burst every time) |
| Barbarian, blast through a standing defender: slot / glove wing / point | 86 / 0 / 0% | 84 / 0 / 0% |

## Concentration (#301)

The owner: "I also like concentration for "channeled" actives. If a ranger charges her shot, or a mage freezes a puck,
knocking them to the ground or blowing them up ends the spell."

An ability that goes on after it's cast lasts only while its caster is up. Floored or killed, everything the caster
holds up ends that tick, each with its own usual ending; the cooldown stays spent.

| Held up (concentration) | Ends as |
|---|---|
| the Sorcerer's frozen puck | the ice shatters, the puck is live where it is (`thaw`) |
| the Sorcerer's mirrors | the ones left vanish (`mirrors_end`, why "conc") |
| the Druid's roots on those he holds | they're free, the vines sink from now |
| the Cleric's shield on a teammate | the bubble pops (`holy_end`); it goes by HER fall (the teammate can't fall in it) |
| the Bulwark's blizzard (ticket 476) | the storm is gone and everyone it slowed skates freely |
| the armed next shot: the Ranger's rocket, the Cleric's guided shot, the Barbarian's blast | the charge is lost, a wind-up held with it too (`charge_lost`, `blast_lost`) |

Not concentration (Claude's list: the owner can overrule any of it): everything that's over at once (the swing, the
arrow, the smite, the flurry, the wrap-around); a shot already in flight, rocket, guided or blast; the Rogue's smoke
(a thrown thing, not held up by him); the Monk's burst and the Druid's penguin (their own bodies: the burst runs on, the
penguin ends on a knockdown as it did before); the Paladin's holy light (nothing can floor him in it). And only a fall or
a kill breaks it: a stumble, a knock-back, a bump, a pin, thorns, silence or losing the puck do what they did before. A
cast still in its wind-up when its caster is floored (the roots' stamp) never comes, as before.

One path: `Match.concentration(s)` lists what `s` holds up now ("freeze", "roots", "shield", "mirrors", "blast",
"rocket", "guided", "storm") and `Match._conc_broken(s, by)` ends it all. Every place a skater goes DOWN calls it (the body
check, the arrow, the smite, the blast), and `_take_out` for every kill (an exploding check, the arrow's and the blast's
burst, the swing's and the smite's head-off). A new way to floor someone must call it too: sim_tests' `_concentration`
plays bots and fails when a skater who is down still holds anything up. A new lasting ability adds its name to the one
and its ending to the other. Who holds what: `Puck.frozen_by`, `Skater.root_by`, `Skater.shield_by`.

A `conc_end` event for each thing ended (who, what, by, pos), logged; `stats.conc_ends` by the breaker's team; selfplay
prints them. The cue: `Skater.conc_t` (`CONC_FX` 1 s) and `scripts/view/conc_fx.gd`, a ring of the class's colour over the
caster that flashes and snaps in two; SPELL BROKEN! (CHARGE BROKEN! for an armed shot) for the two people in it; the
magic pull's shimmer slowed down, and a glassy pop for the bubble (`ShieldFx.pop`). The ice flower breaks where it stands
however early it thaws (`FrozenPuckView.place`). All of it is fields and events a snapshot and a replay already carry.
A bot rule was tried and left out: a skater within
2.4 m of a caster holding a spell up, with a check that would floor her, took it. It broke more spells (53
freezes against 34, 23 shields against 7, in 40 games of Paladin, Ranger, Druid against Sorcerer, Ranger, Cleric), but the side using it most
did worse: 113-143 on goals with it, 120-128 without, and outshot by more on both seeds (100, 200). So bots break a
spell only when they were hitting her anyway: in those 40 games 34 of 194 freezes, 9 of 120 mirrors, 7 of 288 shields, none of
204 roots (he casts from afar) and no armed shot (one tends to be fired, or the puck stolen, first).

## Loss-of-control budget (#393)

The owner, 18 Dec: "A loss-of-control budget: log seconds out of control per player; tune removals and cooldowns to
it": "Yes". Death (a head off, a burst) is our penalty box: a few seconds of numbers advantage, probably about the
NHL's share of time. So this is a number to watch, not a cut; no ability was retuned with it.

What counts (`Match.control_state`, one a tick, the first that holds; play only, never practice):

| state | what takes it | how long |
|---|---|---|
| headless | the Barbarian's bat, the Paladin's smite in close: out of play | `HEAD_TIME` 3 s |
| exploded | a huge body check, the blast shot, an arrow on a light: out of play | `BURST_TIME` 3 s |
| down | floored: a body check, an arrow, the blast, the smite | `hold_t`: `DOWN_TIME` 0.9, `ARROW_DOWN` 1.2, `BLAST_DOWN` 1.2, `SMITE_DOWN` 1.1 s |
| getup | getting up after it | `GETUP_TIME` 0.45 s |
| pinned | checked into the boards: no skating, no puck | `hold_t`: `PIN_PER` a point, `PIN_MIN` 0.25 to `PIN_MAX` 2.5 s |
| rooted | the Druid's vines: no skating (puck, stick and turning kept) | `ROOTS_HOLD_TIME` 1.5 / 1.5 / 1.1 s |
| stunned | `Skater.stun`, sluggish (55% push): a stumble, a knock-back, the rebuff, thorns, a sold fake, and a whiffed check's own | `STUMBLE_TIME` 0.6, `KNOCKBACK_TIME` 0.8, `REBUFF_STUN` 0.25, `THORNS_TIME` 0.5, `FAKE_STUMBLE` 0.25, `CHECK_MISS` 0.35 s |
| silenced (apart) | within a Cleric's reach (5 m): Y does nothing; legs and stick kept | while near |

Not counted: the Sorcerer's freeze (it freezes the puck, not the skater: the carrier only loses it), a skater's own
moves (a swing, a cast) and a stick check that takes the puck. "A man down": a team with fewer skaters in play
(headless or exploded) than the other.

Measured (selfplay `--games=20 --seed=100 --mixed`: each class about 15 matches; seconds out of control a player a
minute of play, and the share of skater time):

| class | Normal s/min | Normal share | Expert s/min | Expert share | Expert's biggest |
|---|---|---|---|---|---|
| Barbarian | 2.35 | 3.9% | 3.39 | 5.6% | headless 1.54, stunned 1.20 |
| Ranger | 2.12 | 3.5% | 3.55 | 5.9% | stunned 1.03, headless 0.93, rooted 0.85 |
| Rogue | 3.49 | 5.8% | 4.12 | 6.9% | rooted 1.16, headless 0.92, stunned 0.74 |
| Paladin | 1.04 | 1.7% | 1.67 | 2.8% | headless 0.79, stunned 0.59 |
| Sorcerer | 2.69 | 4.5% | 3.68 | 6.1% | exploded 1.07, stunned 0.86 |
| Druid | 2.24 | 3.7% | 3.17 | 5.3% | headless 1.18, stunned 1.13 |
| Cleric | 2.03 | 3.4% | 3.46 | 5.8% | exploded 1.06, down 0.93 |
| Monk | 2.58 | 4.3% | 3.93 | 6.6% | headless 1.69, stunned 1.20 |
| all | 2.32 | 3.9% | 3.37 | 5.6% | stunned 0.94, headless 0.94, rooted 0.48, down 0.40 |
| a team a man down or more | | 6.2% of play | | 11.3% of play | |
| silenced, apart | 3.33 | | 3.61 | | |

(--mixed takes the classes in a fixed turn, so the Cleric and the Druid never face a Cleric: their silenced is 0.)

The owner's own matches (session_report over the 39 matches of a minute or more in the sessions folder to 18 Dec;
older logs, so from the 0.25 s snapshots: headless, exploded, down, getup and pinned only, no rooted or stunned): the
person 0.76 s a minute (1.3%: headless 0.08, exploded 0.17, down 0.25, getup 0.09, pinned 0.16), the bots in the same
matches 1.28 (2.1%); a team a man down or more 5.4% of play (the person's team 2.0%, the other 3.5%). On the same
states selfplay's Normal comes to 1.13 s a minute.

The NHL, an estimate (Claude's, from memory of recent seasons' league numbers, not looked up): about 3 power plays a
team a game, about 1:45 each (a 2-minute minor, cut short by the one in five that score), so about 10-11 minutes of 60
with one team short-handed, about 17-18% of the game; each team is a man down about 9% of the time, one of its five
skaters, so about 1.8% of a skater spot's time is empty. Here: a man down 5-6% (Normal, the owner's) to 11% (Expert)
of play, and a skater out of play 1.0% (Normal) to 2.1% (Expert) of its time, the owner 0.4%. So about the NHL's per
skater, less of the game short-handed, and in 3-second bites instead of 2-minute ones; one man down in 3 on 3 is a
third of the team, where 5 on 4 is a fifth.

Read it with selfplay's `CONTROL` lines and session_report's "Out of control" (PlayLog's end line `control`).

## Practice drills

The owner (#35): "make a practice mode which is just shooting from a spot between the dots and you reset after each
shot. In the practice mode also show the arc of the shot". The practice screen has a Drill row above the class cards.
The choice is saved. The skaters a drill doesn't use are on the bench (#268, Sean: "In practice mode it seems like
there is some kind of invisible wall near the boards to the goalie's right side. This is true for both sides of the ice."):
they used to wait hidden in the corners behind the nets, about 1.5 m off the curved boards, and the sim still treated them
as bodies, so a person skating the corner ran into an invisible skater. Now Game marks them `Match.benched` and puts them
off the ice behind the end boards (`Match.bench_spot`): the sim neither moves them nor lets anyone touch them, and the
crosshair looks through them. sim_tests' `_bench_no_wall` skates every corner at both ends.
- **Free skate**: alone on the whole rink with the puck and both goalies, as before.
- **Shooting**: the skater stands with the puck on the spot between the two end-zone faceoff dots of the end it
  attacks (6 m out from the goal line), facing the net, with the goalie in it. Aiming and shooting work as usual;
  skating, sprint, checks, dekes and class abilities are off; the pass on A works (#86). A shot ends when it goes in, is saved, hits the boards, is
  picked up or stops. Then, 1 s later (1.6 s after a goal, for the banner), the shooter, the puck and the goalie are
  put back and the camera goes behind the shooter. The HUD shows the shots taken where the clock is, the score shows
  the goals, and a shot wide of the net says WIDE. The other skaters wait on the bench behind the far end.
  Spots (#378, the owner: "for the shooting drill, let's add a few more spots for me to test out myself", with a
  picture of seven): a Spot row under Drill, shown only on Shooting, picks where the shooter stands: Between the dots
  (as above, the default), Left / Right goal line (1.75 m out from the goal line, 11.4 m from the middle, about 2.5 m
  off the boards), Left / Right dot (on the faceoff dot), Slot (between the circles, 10.5 m out from the goal line),
  Left / Right point (between the circles' tops and the blue line, 13.5 m up the ice, a little inside the dots), or
  Cycle (the next spot after each shot, round all eight). Left and right are the shooter's, facing the net. Off the
  middle the shooter faces the middle of the net and the camera turns with them after each reset; off the default spot
  the HUD names it before the count ("LEFT DOT  3 SHOTS"). The pick lasts the run (`ShotDrill.pick`, not saved);
  `--shooting --spot=<name>` (`left-dot`, `slot`, `cycle` ...) starts there. Positions are `ShotDrill.SPOTS`, built
  from the Rink's dots, circles, goal and blue lines; sim_tests' `_drill_spots` puts each one through a shot and back.
- **Checking** (#87, the owner: "make a practice scenario for testing. Put one enemy dummy against the boards so I can
  practice checking against the boards. have one skating top speed back and forth, up and down the rink in a line.
  have one dummy stationary near center ice."): the other team's three skaters stay on the ice as dummies
  (`scripts/sim/dummy_drill.gd`; Game calls its begin, before_step and after_step round `Match.step`). For a person
  attacking +z (by weight; in the usual line-up the Ranger, the Rogue and the Barbarian, #242): the medium stands with its back against the right-hand side boards (+x) 5 m inside the blue line,
  facing centre ice; the light sprints (its stamina kept full) along x = -45% of the half width, turning round
  toward the middle once 7 m short of the goal line (the turn carries it to about the goal line; 13.7 m/s on the
  straights); the heavy stands 3 m past the red line, facing the person. The person starts on their own blue line
  with the puck. Dummies get only a skating intent (to their place, or along the lap) and `no_pick` every tick: no
  checks, pokes, dashes or pickups. To the sim they are ordinary skaters, so any check lands on them (the body check, #75; the stick
  check, #77); a shove moves a standing dummy and it skates back, a body check into the boards pins the boards dummy
  (#76), a knockdown slides one, a burst sends it to an end-zone dot in its own zone (#131: the end the person attacks), and once free it returns (the lap dummy to its line). The
  HUD's clock reads CHECKING; name tags say Dummy. The play log's start line names the drill and the end line carries
  `dummies` {ids, knockdowns, pins, turns}. Places and speeds are Claude's picks, constants at the top of the file.
- **Tip-ins, Passing, One-timers** (#199, the owner: "make some quick practice modes for tip ins, passing, and
  one-timers. that will help me fine tune those parts of the game."): `scripts/sim/skill_drill.gd` (`SkillDrill`, one
  class, three modes; Game runs it round `Match.step` like the others). The person's own teammates are the dummies
  (name-tagged), the other team's skaters are off the ice and its AI goalie plays. Dummies stand on their spots (a
  skating intent home, `no_pick` every tick unless the drill wants them to take the puck) and are teleported to the
  next rep's spot; spots are shuffled rounds from the drill's own rng (deterministic). Each loops by itself: a rep, a
  toast for how it went, the count where the clock is, the next rep after `NEXT_WAIT` 1.4 s (the first after 2.4 s,
  once the banner is gone). For a person attacking +z (all of it turns round for the other way):
  - **Tip-ins**: the person starts in the slot, 4.5 m out from the goal line. A teammate on the blue line (0.8 m
    inside it, x = -8.5, -3, 3 or 8.5) gets the puck, winds up `WINDUP` 0.8 s (its shot wind-up shows, and a SHOT
    COMING toast: it is behind the person's camera) and shoots along the ice at power 0.55 (about 28 m/s, under
    `RECEIVE_MAX`) at the person's blade as it is then, give or take 0.45 m across the line. Only the sim's rules
    decide: the Monk tips it to his crosshair on the net (`Match._tips`); anyone holding LT one-times it
    (#375); a puck too hot bounces off; otherwise it is taken on the stick. HUD `IN n  SAVED n  MISSED n`:
    a tip, one-timer or bounce off the person followed to a goal (TIP IN!) or the goalie (SAVED; a shot on target
    that didn't go in counts as saved); MISSED is a touched shot that went wide, a shot taken on the stick (CAUGHT, NO
    TIP (HOLD LT)) or one that never reached them (NO TOUCH).
  - **Passing**: the person starts 4 m behind centre ice with the puck. Both teammates stand at two of nine spots
    ahead of them (3-13 m up the ice, up to 12 m across), new ones each rep; one is the target, its name tag TARGET in
    gold (`SplitScreen.set_tag`), the other Dummy, and only the target can take the puck. The person passes with A
    (an LT shot counts too); the target taking it is CAUGHT, anything else (past it, stopped, the goalie, 2 s) MISSED.
    HUD `CAUGHT n  MISSED n  NN mph` (#382: shown in mph), the toast says the pass's speed too. After a catch the target holds 0.5 s and
    passes it back at power 0.4 (about 15 m/s); after a miss, or a return the person didn't take, the puck comes
    back by itself at the next rep (`fetch_puck`).
  - **One-timers**: the person starts on the Shooting drill's spot between the dots. A teammate on one of eight spots
    (both half-walls, both low spots by the goal line, both points, both sides of the slot's edge) winds up 0.8 s (the
    pass's wind-up, PASS COMING) and passes along the ice at power 0.4 (about 15 m/s) to where the person's blade
    will be (led by their skating). LT held as it arrives one-times it (#375): GOAL!, SAVE or WIDE.
    Taken on the stick without LT, or with LT let go early (CAUGHT: HOLD LT AS IT COMES), bounced or missed: a fumble. HUD `GOALS n  SAVES n  WIDE n
    FUMBLES n`. The practice columns add a "One-timer (hold)" row in Tip-ins and One-timers (`UiText.DRILL_CONTROLS`).
  A whistle starts the next rep 0.8 s in, before the sim lines everyone up; if it does line up, everyone is put back.
  Back / G still brings the puck to the person; the drill takes it back at its next rep. The play log writes a
  `drill` line `do: rep` per rep and `skill_drill` on the end line. `--tips`, `--passing`, `--onetimers` start
  each. All numbers and spots are Claude's picks, constants at the top of the file. Checks: sim_tests'
  `_skill_drills`, flow_check's tip-ins / passing / one-timers steps; pictures `match_shot.gd --moment=tips|passing|
  onetimers` (`<moment>_top.json` from above) and ui_shot's `practice_tips`, `practice_passing`, `practice_onetimers`.
- **Puck back** (#85, the owner: "in practice tool, pressing select brings the puck back to you"): in every drill,
  Back on the gamepad (Select) or G on the keyboard puts the puck on the person's stick where they stand
  (`Intent.fetch`, `Match.fetch_puck`, the `fetch` event): out of a goalie's glove (the whistle is off), the net (the
  goal's pause is cut short), another stick or loose anywhere; play goes on at once. Back no longer pauses in practice
  (`Controls.back_pauses`, set by Game); Start and Esc do. In a match the sim ignores the press and Back holds the scoreboard up (#295).
- **The arc**: in both drills each shot's path is drawn once the puck has flown: a thin gold tube from the blade to
  where the shot ended, with its shadow on the ice, so how high it flew reads from any camera. The newest arc is
  bright and the two before it fade. Arcs are only drawn after the shot, never as a preview while aiming: the game
  gives no aim help.
- **The controls** (#57, the owner: "List buttons actions during practice mode along the left and right side of the
  screen instead of along the bottom. That space is currently over flowing and hard to read."): two columns down the
  screen's edges, centred up and down, one action a line (its button, then its name), in the HUD's panel style. Left:
  moving and the stick (skate, sprint, hockey stop, shoot, pass, aim; #86 split shoot and pass); right: the moves and
  the camera (body check, stick check / deke, the class ability, quick turn, puck cam, practice's puck back, #85, then
  pause; #75 put the body check first; #86 took the Dash out and moved the puck back right, to keep the left column
  clear of the banner). They show the keyboard's or the gamepad's buttons, whichever the person plays
  practice with. They fade after 10 s of play (#464: they covered much of both sides of the ice) and come back for 5 s after
  the pause menu, whose own card lists every control, and in full with a new drill; Settings' "Practice controls"
  (`practice_keys`) has them stay up or never show. The shoot row is on two lines, so the left column is narrower.
  Pictures: `docs/ui/practice_controls_1920x1080.png`, `_1280x720.png` (before: `_before_1920x1080.png`).

## Playing the goalie (#103)

The owner: "add a goalie mode where the user can play as the goalie". A person in goal plays the same goalie the AI
does: the same body, reach, save moves (the save-moves ticket's glove, blocker, pads and five-hole, `Goalie.MOVE_*`),
catches, covers and rebounds. Only who decides changes. Everything below is Claude's pick, to be tried by the owner.

- **Who is in goal.** A person's intent for a goalie carries the aim ray (as every person's does); `Goalie.step` takes
  the goalie's intent and plays `person_step` when there is one with a ray (`Skater.played`), else the AI. No intent,
  or a bot's, is the AI. Online a departed client's goalie goes back to the AI; selfplay is unchanged (no person).
- **Moving.** The left stick slides the goalie across its crease at the AI's speed (`SPEED`, slowed during a save move
  by `MOVE_SLIDE` as the AI is), kept inside the crease (`keep_in_crease`), facing the puck as the AI does.
- **Saves.** A flick of the right stick (past 0.6, re-armed under 0.3: `Controls.SAVE_FIRE`, `SAVE_REARM`) toward a
  corner starts a move: up-left glove, up-right blocker, down-left / down-right the pads, straight down the five-hole
  (LT and RT together too). The keyboard has a key each: Q, E, Z, C, X. A move runs its course (out, hold, back) and
  no new one starts until it ends, so a guess has a cost: a person who throws the glove early is beaten low. Shots hit
  whatever is out where it is, through the same contact code as the AI's goalie (`Goalie.save`).
- **The puck.** A shot it catches is held (no whistle, unlike the AI). Held: X / F freezes it (whistle, a faceoff in
  that zone); A passes it (hold for power, the left stick's way, up-ice when it's centred: `person_way`); LT clears it
  (26 m/s, lifted over sticks: `CLEAR_SPEED`, `CLEAR_LIFT`); after 3 s (`HOLD_MAX`) the whistle goes by itself. Loose:
  X / F covers one slower than 2.5 m/s within reach (the AI's numbers, a whistle); A plays one slower than 4 m/s onto
  the stick (`PLAY_SPEED`), to pass or clear.
- **Camera.** Behind the own net and above it (2.6 m behind the goal line, 5.2 m up, about 30 degrees down: `G_BACK`,
  `G_UP`, `G_PITCH` in `player_cam.gd`), sliding a little with the goalie, looking up the ice; no crosshair. The
  right stick doesn't turn it. Picture: `match_shot.gd --moment=goalie`, then render `player.json`.
- **Join screen.** The goal is each side's fourth spot (#251; before, the last choice of the class step), at the back on
  the outside; whoever takes it plays the goalie, with no class to pick. Nobody on it: the AI plays the goal. A person
  joins on a skater's spot while one is free, so nobody lands in goal by accident.
- **Practice: the Goalie drill** (`goalie_drill.gd`): the other team's Ranger (the Sniper until #242) carries the puck to one of ten spots
  and shoots at a random place in the net at a random power; SAVES and GOALS on the HUD.
- **Online.** Online version 11: the intent carries the save move and the cover press. The host runs the goalie like a
  local person's.
- **Checks.** sim_tests' `_person_goalie` (slide, each save, cover, catch and hold, pass, clear, the 3 s whistle, the
  AI back without a person), flow_check's goalie steps, log_check's Goalie drill match, net_check's `goalie`.

## Skate tracks (#184)

The owner: "could we add tracks behind players as they skate?", and to Claude's plan of thin scratch marks that fade:
"yes let's do that". `scripts/view/skate_tracks.gd` (`SkateTracks`), a view only: it reads the drawn skaters' fields
(pos, vel, facing, state, stride, push, lean, crossover) and never changes them; the sim, online play and the play log
know nothing of it. Numbers are Claude's (constants at the top of the file):

- **Striding.** Each skate draws a thin pale blue-grey line (2.2 cm, alpha 0.3), a mark every 0.6 m it travels, 12 cm
  either side of the skater's middle. The pushing skate swings out up to 14 cm over its half of the stride and draws a
  little wider and stronger, so the strides show. Slower than 0.8 m/s leaves nothing; so does GETUP, a pin,
  a save move or being out of play. DOWN, the skates leave nothing and the body a smear (#445, "Hits: which way and how hard").
- **Sharp turns.** Past a lean of 0.5 (or crossovers) the lines widen into carves (up to 6 cm, stronger); past a lean of
  0.8 at over 5 m/s a little puff of snow flies off the outside skate (at most every 0.9 s a skater; six one-shot
  particle emitters used in turn).
- **Hockey stops.** Short wide scrapes (20 cm and 15 cm, the blades across the slide, one skate ahead of the other),
  streaky, alpha 0.72; the skater view's own snow spray (the STOP burst) goes with them.
- **Fading and the cap.** A mark fades out over 25 s (smoothstep). At most 4096 marks: one MultiMesh of flat quads
  (one draw call) written in place as a ring, the oldest overwritten when it's full (a bot match lays about 125 a second,
  so about 30 s fit). The fade is worked out on the GPU from each mark's birth time (instance custom data) and a `now`
  uniform: a frame costs only the marks laid in it. Cheap on the Steam Deck.
- **On the ice.** 6 mm above it: the lines are painted into the ice texture at y = 0, so nothing z-fights. Game makes one
  a match (practice too) beside the arena, so both arenas have them.
- **Replays.** A goal's replay lays no marks (`sync(..., false)`): the marks from live play stay and keep fading, and
  nothing is laid twice. (The replayed skaters skate over marks they already left.)
- **Pictures.** Every `match_shot.gd` moment draws them; `--moment=tracks` (after 15 s of bot play, 0.3 s into a team 0
  hockey stop) writes `tracks.json` (behind and above the stopper) and `tracks_top.json`. The GLB carries them baked as a
  plain mesh (`SkateTracks.bake`, six see-through steps: no soft edges or streaks), so Blender's look differs from the
  game's. `docs/match/tracks_top.jpg` (castle, from above) and `tracks_tavern.jpg` (a hockey stop's scrape behind the
  stopper, two skate lines leading in).
- **Checks.** sim_tests' `_skate_tracks`: marks while striding, wider carves and puffs in a turn, wide scrapes in a stop,
  only the body's smear while down, the fade, the cap, and no skater field touched.

## The skater fill (#327)

Sean: "The lighting on all the characters is very desaturated". Why: every arena's key light is high (the castle's sun
62 degrees up), so a standing skater's sides got about half the light the ice gets, and much of the rest was the night's
coloured ambient (the castle's lilac, the elves' blue): the painted colours came out dim and tinted grey-purple. The
materials were plain (no metal, full roughness, nothing tinting them in `skater_view.gd`), and the tone mapping (filmic,
white 6) hardly changes saturation at these levels, so neither was the cause.

The fix (Claude's choice): two directional lights, from either end of the rink 35 degrees up, no shadows, a fifth of the
usual shine, that light only what is on render layer 20 (`SkaterView.LIGHT_LAYER`; every mesh of a SkaterView is put on
it, `SkaterView.lit_by_fill`). `RinkView.skater_fill(parent, colour)`, `FILL_ENERGY` 1.0 each (0.55 hardly showed, 1.2
began to flatten the painted shading), `FILL_UP`, `FILL_SPECULAR`; the castle's warm white, the tavern's warmer, the
elves' pale moonlight. The ice, boards, crowd and sky are untouched, so nothing is blown out. A player's camera sees
the backs lit by the end behind them, the broadcast camera the sides. The join screen keeps its lamp as well; the
compendium has its own candlelit world and no fill.

Since #472 the two are a warm side (`FILL_WARM` 1.35, from one side of the rink) and a weaker, cooler one (`FILL_COOL`
0.5) from the other, so a skater has a lit and a shadow side for both teams' cameras; `skater_fill(parent, warm, cool)`,
`FILL_WARM_FROM`, `FILL_COOL_FROM`. The skaters' measured colour must not fall under what #327 left (`light_shot.py
--stats`, "skater colour"); numbers in `docs/rink/README.md`, "Lighting".

Pictures: `render_shot.py` links lights marked `"skaters"` (the exporters mark them by their cull mask) to the meshes
under a node named `Skater...` (Blender's light linking). Blender's view transform is not Godot's filmic and glow isn't
drawn, so how rich it really reads needs a look in the game. rink_check's light budgets don't count the fill.

## Hats for a hat trick (#300)

The owner: "Let's also add hats for a hat trick." A skater's third goal of the match, and the sixth, the ninth ...: the
crowd throws its hats on the ice. The rest is Claude's: `scripts/view/hat_shower.gd` (`HatShower`), constants at its top.

- **Who gets one.** The sim counts (`Match.goals_by`, skater id -> goals) and the `goal` event carries the scorer's goal
  number, `n`. An own goal counts for nobody, practice never counts, a goalie's goal counts like anyone's, a bot's hat
  trick like a person's. Online the event goes to every client as it is, so everyone's hats fall for the same goal (and
  the same hats: the seed is the scorer and `n`).
- **When** (seconds of the goal's pause). 0: GOAL!, the horn and cheer, the first hats leave the stands at 0.1, a gasp.
  0.8: a second, louder cheer. 0.9: HAT TRICK! in gold, the scorer and their goals under it (`Hud.hat_trick`). 1.3 to 3:
  the hats come down. Then the goal replay (`HatShower.LEAD`, 3.0, or once the scorer's celebration is over, #436), without the hats (they
  weren't there yet). After it, or after a skip, 1.0 s of live ice with the hats lying on it (`TAIL`, 0.3 for another
  goal); over the last 0.35 s they shrink away, so they are gone when the skaters line up. The whole pause is 0.7 s longer
  than another goal's, only for a hat trick (`HatShower.hold`, into `Match.goal_hold`). Online that is the host's
  pause for everyone; a client that skips its replay sees the hats lie there until the host's pause ends, and a skip
  never holds anyone up. The replay's ring stops recording once it has the goal and the celebration after it (#436), so the late start still shows
  all 2.8 s before it. A hat trick's pause is about 16 s with the belly slide, 13 s with the knee, since #436 (11.5 before).
- **How they fly.** 120 hats, each thrown from where that arena's crowd is (the castle's stands, the tavern's floor and
  gallery rail, the elven terraces and upper galleries, not the avenue of trees), high enough to come over the glass,
  most toward the goal's end and round the goal, some all round the rink. They tumble, land the way they will lie (on the
  brim, upside down or on their side), hop once, slide a little and lie there, never on the boards or in a net. They
  touch nothing: a view only. One flying close past a camera fades out (inside 2.2 m), so it never covers the picture.
- **The hats.** Five, built in code (`HatShower._build`) and painted by `tools/make_hats.py` (Pillow, free, one sheet,
  `assets/fx/hats.png`): a plum wizard's hat with gold stars, a russet felt cap with a feather, a straw hat with a wine
  ribbon, a jester's cap with bells, an iron kettle helm. Neither team's colour, no green (the Greenskins'). One and a
  half times life size so they read from the player's camera.
- **Cost.** Six draw calls (a MultiMesh a kind, one for the soft shadows; no shadow maps), made as the match starts, so
  nothing is loaded at the goal; hidden otherwise. 320 to 660 triangles a hat. Placing all 120 takes about 1 ms a
  frame for the 3 s they move (measured headless on a busy PC; their flights are worked out a few a frame), nothing once they lie still. The first match of a run
  builds the five shapes and loads their paint (0.2 s).
- **Pictures.** `match_shot.gd -- <out> --moment=hattrick [--after=1.9|3.6] [--arena=...]` (the player camera behind the
  scorer, `hats.json` from behind the net, `hats_top.json`, `hats_low.json` along the ice; `--kinds` a row of every hat,
  `kinds.json`): `docs/match/hats_air.jpg`, `docs/match/hats_kinds.jpg`.
- **Checks.** sim_tests' `_hat_tricks` (the count) and `_hat_shower` (over the glass, off the boards and nets, down in
  time, gone after, in every arena); flow_check's `hat trick:` steps (three goals in split screen).

## The menus' look: oak and ice (#219)

The owner: "how is the UI made? is it images or something? I want to make it look better but don't know where to
start", then "let's do 3 mockups first combining wood and ice", and of the three: "go with 1, it looks slick af." The
pick is `docs/ui/concepts/front_oak.jpg` (Gemini, about $0.20 for the three).

- **Painted pieces, stretched by 9-slice.** `assets/ui/`: `plank.png` (a dark oak plank, iron corner brackets,
  snow and icicles along its top), `plank_lit.png` (the same lit amber from inside: focus), `beam.png` (the title's
  ice-glazed beam), `panel.png` (a dark board in an oak frame with iron corners) and `lantern.png`. Gemini made them
  on flat green (about $0.40), cut out with Pillow (the green keyed to alpha, its spill taken off the edges only).
  `UiTheme.wood()` turns one into a StyleBoxTexture: its painted corners and ends stay as painted, only the plain middle
  stretches (the plank's margins take in its icicles), so text stays sharp at any window size.
- **Where they go.** Every Button is a plank (focus lays the lit plank over it, with the lantern hung on it as its
  icon); hover brightens it, a press darkens the lit one. Every PanelContainer is the oak frame. Settings rows
  (`UiOption`, `Row`) are dark boards edged in iron, lit amber in focus: a plank's corners would cover their words.
  Buttons narrower than 170 (arrows, the keypad) keep the small flat look (`Chip`). Keycaps, cards and the HUD are
  unchanged.
- **The front menu** is a dark column down the left (`UiTheme.SPRUCE`): the title carved into the beam, the subtitle
  on a plank, the planks under it, the arena left in view on the right (the dim over it 0.12, was 0.5).
- **One font everywhere.** Fira Sans Bold (SIL Open Font License, `assets/fonts/OFL.txt`) for headings, buttons and
  banners, bundled so the Steam Deck looks like the PC (it fell back to the system's Palatino before). It is a little
  taller than Palatino: the banner is 74 (78). Only the compendium has others (#286).
- **Pictures.** `tools/ui_shot.gd` records a painted box (its picture and margins) and a bundled face, and
  `tools/ui_shot.py` stretches the same pictures the same way, so its PNGs show the wood. Every screen at 1600x900,
  1280x720 and 1280x800 has no layout problem but practice's footer, which already overlapped on master.
- **Every part (#222).** The owner, of the join screen: "update all parts of the menu UI to match the new style. this
  is still out of place". Cards (practice's, the pause controls) are the oak frame at half size
  (`assets/ui/card.png`, `UiTheme.card_box()`); the join screen's planks at the skaters' feet (#251) the plank made small
  (`sign.png`, and the lit one in grey, `sign_glow.png` / `plank_glow.png`, to take a team's colour); the small buttons
  (`Chip`: arrows, keypad) dark oak edged in iron, lit amber in focus; keycaps and gamepad caps oak; the HUD's panels
  oak and iron; the join screen's button under a cursor the lit plank in the team's colour; the address field oak.
- Not done: a sound on each move and buttons that slide in (the next ideas from the same question).

## The compendium (#284, #286)

The owner: "let's also make a compendium on the main menu. make it similar to the html page created yesterday in terms of
content, but only focus on in-game mechanics and classes descriptions. give me 3d models, a spider chart of strengths and
weaknesses, ability names and descriptions, etc."

![The compendium: a class](ui/compendium_paladin_1280x800.jpg)
![The compendium: how to play](ui/compendium_play_shooting_1280x800.jpg)

COMPENDIUM, under LEARN on the front menu since #562 (at first between HOST / JOIN and SETTINGS: its planks are 54 high instead of 60, so six rows clear
the prompts). Two sections, `Compendium` (`scripts/view/compendium.gd`):

- **Classes.** A row of the classes a person can pick (`UiText.classes()`; hidden ones stay hidden). On the left the class
  stands in an arch, the page's picture, in its team's colour, the Realm's body in blue or the Greenskins' in orange, turning slowly; the
  right stick or a drag of the mouse turns it by hand, and 2.5 s later it goes on by itself. Beside it: weight, what it's
  for, the spider chart, its ability without the puck, the one with it and its passive, good against / watch out for.
- **How to play.** Thirteen topics, each a few short lines with the buttons of the device in use (the gamepad's or the
  keyboard's: it changes as soon as the other one is touched), three with a drawing (the meter, the net, the rink),
  the others with an emblem.

**An ancient tome** (#286, the owner: "for the compendium, let's change the UI and background to look like a page in an
ancient tome. the content is organized very well though! nice job"). What is on each page and its order stayed; the planks
and the arena went. Only the compendium looks like this: the other menus keep oak and ice.

- **The book** lies open on a dark table and fills the screen: stained parchment, ragged edges, leather and brass corners
  at the rim, a gutter down the middle that no text crosses (so the classes stand four to a page). The art is painted by
  `tools/make_tome.py` (numpy and Pillow, no pictures from anywhere else) into `assets/ui/tome/`; run `--import` after it.
- **Ink on the page**: sepia for the text, oxblood for names and facts, faded blue for the notes
  (`CompendiumArt.SEPIA`, `RUBRIC`, `AZURE`). Ink rules and flourishes part the pieces, each heading starts with a letter on
  gold leaf, and the chart, symbols, meter, net and rink are pen drawings (`compendium_art.gd`).
- **Picked and focused**: the section and BACK are silk ribbons over the top edge, red for the one that's open, blue for the
  others, gold with the focus. A class or topic is an inked heading: the focus is always gold leaf, and the picked one,
  when the focus is elsewhere, is red on a tint. Both have a red line under them.
- **Two fonts of its own** (SIL Open Font License, licences beside them): IM Fell English SC for headings, Alegreya at
  weight 600 for everything else. `HEAD_FONT`, `BODY_FONT` and `BODY_WEIGHT` in `compendium_art.gd` are the only place to
  change them; what they lack comes from Fira Sans Bold.
- **Contrast**: every word is at least 4.5 : 1 against the darkest parchment behind it. flow_check measures it on the art.
- **A page turn**: the new writing fades in over 0.2 s (`TURN_T`). The focus, the picked name and the keys never wait for it.

**The words** are all in `CompendiumText` (`scripts/view/compendium_text.gd`), one place to change when the game does. The
numbers in them are not typed there: they are read from `Match` and `Skater.ROLES` when the page is built. Cooldowns come
from `Match.ability_cooldown`, and for the with-the-puck abilities, which it doesn't know, from `PUCK_COOLDOWNS`; a
flow_check step uses each in a match and compares. The Rogue's sneak attack has no numbers on its page.

**The chart** (`CompendiumText.AXES`, `axis_value`, `chart`) has seven axes, each a real number of the game:

| Axis | What it is |
|---|---|
| Speed | `ROLES.sprint`, flat out, m/s |
| Quickness | `ROLES.push`, how hard it pushes off, m/s² |
| Turning | `ROLES.turn` |
| Stamina | `ROLES.stamina` / `Skater.SPRINT_DRAIN`: seconds of sprint from full |
| Toughness | `ROLES.weight` |
| Shielding | `Match.shield_slow`: the share of its speed kept while shielding the puck |
| Shot | `Match.shot_speed_for` at full power: its slap shot, m/s |

Each runs from the lowest of the playable classes (0) to the highest (1), so the shape says how a class compares, and the
real number stands under the axis's name. A 0 is drawn a little out from the middle (`CompendiumArt.FLOOR`), so the weakest
is still a shape. The dashed line is the average of all of them.

**The model** is the join screen's stage (`JoinStage`) with one place, a camera, a world and a light of its own:
`ClassStage`, in a viewport with nothing else in it, so the arena's light and colours never reach it, and the arena isn't
drawn while the book is open. `assets/ui/tome/engraving.gdshader` gives it the page's look: an ink outline, some hatching in
the shadows, colours a little towards sepia. Small classes are drawn up to 1.18 times larger to fill the arch. The page is
there at once and the model follows, read on a thread; both factions' bodies of the class are kept ready, so switching is
instant, and the other classes are read while the person looks. Game makes it when the screen opens and frees it, models
and all, when it closes (`show_class_stage`).

**Getting round it** (`Compendium._neighbours`): whatever has the focus is shown at once. Left / right the classes (the ends
join up), down to the faction, up to the two sections and BACK; up / down the topics. LB / RB or Q / E switch the section,
Y / F the faction, B / Esc goes back to the front menu. The page is laid out on 1600 x 900 in the middle of the canvas, so it
is the same on every screen; `Compendium.overflow` names a piece whose words no longer fit, which flow_check asks of every
page. Pictures: ui_shot's `compendium`, `compendium_<class>[_greenskins]` (`_faction`: the focus on the faction), `compendium_play_<topic>`, each with `_pad`
at the end for a gamepad's buttons, and `--stage` for the model.

## Box score (#295)

The owner: "Let's add some rocket league style scoreboard and box score to the game. track things like shots, shots on
goal, goals, assists, kills, blocks, and steals. All of these contribute to a total score (not the game score) to show
your impact on the game."

`scripts/sim/box_score.gd` (`BoxScore`, `Match.box`) keeps a line for each of the eight, bots and goalies too. It reads
each tick's events after the tick has been played: it never changes the play, the random numbers or an event. A new
match, a rematch too, starts a new one; overtime counts; practice keeps none.

| count | worth | what it takes |
|---|---|---|
| goal | 100 | the scorer the game names; an own goal is nobody's |
| assist | 50 | up to two teammates, the last to have had the puck before the scorer, with no opponent having had it since. A puck knocked loose, blocked or off the goalie hasn't been had by the one who touched it. The goalie can earn one |
| shot | 10 | every shot off the stick, a tip too |
| on goal | 10 more | the shot was going in (#55) and reached the goalie, or went in. A goal off a pass or a knocked puck is a shot and a shot on goal too, so a team's shots on goal are always the other goalie's saves plus its own goals |
| kill | 30 | an opponent's head off (the bat, the smite) or burst (a check, the blast shot, an arrow); a knockdown isn't |
| block | 30 | an opponent's shot stopped by a skater on its way: off the body, down on a knee, knocked away with the stick, frozen, off a Bulwark's ward or his big body, or taken on the blade while it was going in. Not one back off the boards or a post |
| steal | 15 | the puck taken or knocked off a carrier by the stick, the body or the Rogue's fingers |
| save | 25 | the goalie's, of a shot on goal; taken back if that shot then trickles in |

`BoxScore.POINTS` is the one place the worths live (the compendium's page reads it). They were set on bot matches
(`selfplay`, whose report ends with the box score a match by class and where a skater's points come from). Six games of
the usual line-up (seed 3): a skater makes about 310 a match, 34% of it goals, 19% assists, 13% shots, 11% on goal, 11%
kills, 11% steals, 1% blocks (bots hardly block); the Barbarian 343, the Ranger 320, the Rogue 261, a goalie 179.
Kills and blocks began at 25.

- **The scoreboard** (`ScoreBoard`, in `Hud`): up while Back (Select) or Tab is held in a match, play going on under
  it, also over a goal's replay (it doesn't skip it). One board over the whole screen in split screen too: a quarter of
  a Steam Deck's screen is too small for the table. The game's score and clock stay above it; the views' crosshairs, icons
  and name tags step aside. Each team under its faction's name and colour, the most points first, people's lines in
  amber. Two people can hold it; it goes with the last. Only people in the match hold it up (with only bots, any device).
  **Back no longer pauses a match**: Start and Esc do. On the pause menu Back still resumes.
- **The final score** has the same table, and the MVP: the most points on the side that won (a tie: more goals, then
  more assists, then the line-up's order). A goalie can be it.
- **The points as you earn them** (`PointPops`, in each `CrossHair`): "+100 GOAL" over the cooldown icons, on their side
  of the crosshair, in that person's view only, gone in 2.2 s; the newest lowest, four at most. People only.
- **Online** (version 46) the host counts. The counts are part of the snapshot's match object, so a client has them with
  every change and in every keyframe, however late it joins or whatever was lost; its board, points and final score are
  the host's numbers.
- **The play log**'s `end` line has the box score (`box`, `mvp`).
- **Pictures**: `ui_shot.gd --only=board1,board2,board4,over,over2,over_host,pops1,pops1_left,pops2,pops4`;
  `docs/ui/scoreboard_1280x800.jpg`, `box_score_1280x800.jpg`, `points_1280x800.jpg` and more.

## What the skaters say (#246)

The owner: "in the background, spin up some 11labs tasks to make voices for each class. things like scoring a goal,
taking a hit, stealing a puck, etc."

- **The cast**: 18 voices, one per body: the eight classes on both sides and the two goalies. The Sniper and the Dangler
  have none (they are being hidden). Who, why and every line: `tools/voice_lines.json`; 25 lines a class (the orc
  warlord 22: he has no ability), 7 a goalie. Voices from the ElevenLabs library, none cloned or made to sound like
  anybody. Every line is Claude's, in character, medieval, nothing crude, until the owner says otherwise.
- **The moments** (`scripts/voices.gd`, `MOMENTS`): scores, a teammate scores, conceded, takes a hit (stumble, knock-back,
  pin), knocked down, lands a big one (a burst or a head off nearly always, a knockdown sometimes), steals, uses the
  ability (Y), uses it with the puck, blocks a shot, saves, wins, loses. Not built: one-timers and pass calls (the shot's
  own crack says it, and a call would sound like a teammate asking for the puck).
- **Restraint**: one voice at a time in the whole rink. A goal (0.6 s in, after the horn's first blast) and the end
  always speak and cut anybody off; the rest have a chance, wait 1.5-3.5 s after the last voice, and 6-12 s after that
  skater's own. Small moments more than 22 m from everyone watching keep quiet (34 m for falls and abilities); a
  person's own skater speaks up 1.3 times as often. Never the same take twice running. The same scorer again within 20 s
  (a drill) is silent half the time. In a goal's replay nobody starts; the side that let it in may have its word after.
- **How often** (sound_check, two bot matches of voiced classes, seen from the puck): 57 lines in 484 s,
  7.1 a minute, 21% of the time: abilities 22, goals 9 of 9, conceded 6, saves 7, falls 4, big hits 3, grunts 2, the ends 4.
- **A view only**: it listens to the events Audio gets, with its own random numbers, so the sim doesn't change, and
  online each PC picks its own takes (two people may hear different lines for one goal): no new messages.
- **The sound**: one player on its own bus, Voices (Settings' Voices volume, 90% at first; 0 off), straight to Master with
  the arena's small reverb, quieter with distance but less than a skate is, since a shout carries. Each line is cut
  (at most 3.2 s, gaps shortened) and levelled to -17 dBFS.

## The announcer (#428)

The owner: "let's add a few announcers. make sure each game has the same "announcer pack" with the same voices. One
will sound like medieval english, one will sound like Elvish and be unintelligible. Make them simple, for example
"Passes to the Orc", or "The Ranger shoots, scores!"."

- **The packs** (`tools/announcer_lines.json`, made by `tools/make_voices.py --lines=announcer`): Medieval English, a
  town crier anyone can follow, and Elvish, a made-up tongue nobody can: the same calls in its own sounds, one fixed
  word for each piece so a goal always sounds like a goal. One voice a pack, from the ElevenLabs library. 39 pieces a
  pack: 21 names (13 classes, 6 races, the two sides) and 18 calls. Claude's picks: the words, the voices, English as
  the default.
- **One pack a match** (`Game.announcer_pack`): Settings' Announcer row (Medieval English, Elvish, Random each match,
  Off) is read as the match is made and kept to its end. Online the host picks and START carries it (PROTO 60), so
  every PC hears the same; a PC set to Off hears nothing, and a host set to Off still sends English to its guests.
  Practice has none.
- **The calls** (`scripts/announcer.gd`, `CALLS`), each a few pieces strung together: the opening drop ("Hear ye, hear
  ye! Let the match begin!"), a draw won ("the Monk wins the draw!"), a pass now and then ("Passes to the Orc"), a shot
  ("the Ranger shoots...") and its goal ("... scores!", or "the Goblin scores!" when the shot wasn't called, "Goal!" for
  an own goal, and "A hat trick!" on a third), hard saves ("Saved!", and
  "What a save!" for a great one only: "Livelier sound", #484), the post, big hits, steals,
  blocks, dekes, one minute left, sudden death, and the end ("The match is ended! The Realm wins the day!"). A skater is
  named by class ("the Ranger") or, now and then, by race where there is one ("the Orc", "the Elf"; humans and the
  dragonborn by class only).
- **Restraint**: one call at a time and never over a skater (scripts/voices.gd): the skaters wait while it talks, it
  waits for them; only a goal or the end cuts a skater's smaller line short (and may run over the goal's replay). A goal
  and the end always come, the rest by chance after a rest (1 s after a shot-sized call, 3 s for small ones, 5 s for a
  pass). Nothing else starts in a replay or the pause. On the Voices bus (Settings' Voices volume), not on the ice.
- **How often** (sound_check, two bot matches, every piece counted as 0.6 s): 55 calls in 508 s, 6.5 a minute, 13% of
  the time: goals 11 of 11, shots 10, saves 7, passes 6, big hits 5, dekes 4, draws 3, steals 2, the post 1, the openings,
  last minutes and ends 2 each.
- **Until the audio is made** (ElevenLabs is paid: the cost waits for a yes), the game calls in silence: a call missing
  any piece is let go whole, holds nobody up, and sound_check reports the files as EXPECTED-MISSING.

## Rumble and cues for clarity (#394)

The owner, on the design review's "Feel pass: rumble, hit-stop, distinct save sounds, 'why I lost the puck' callouts":
"Yes, definitely add rumble and more sounds for in-game clarity".

- **Rumble** (`scripts/view/rumble.gd`, `Rumble`): Game hands it every sim event, as it does Audio (never a replay's). A
  pattern goes only to the pad of the person the moment is about: `Game.players` are this PC's own people, so a bot, the
  keyboard, another PC's person online or a split-screen partner's moment never buzzes your pad. Every pattern is short
  (0.05-0.42 s) and subtle; a bigger one still running isn't cut off by a smaller one (`rank`). The table (Full; "weak" the
  small fast motor, "strong" the big slow one):

  | moment | pattern | weak / strong | length |
  |---|---|---|---|
  | your check lands (or your arrow, smite, blast hits) | hit_landed | 0.45 / 0.2 | 0.08 s |
  | you take a head off or burst someone | kill_landed | 0.55 / 0.4 | 0.14 s |
  | checked, rebuffed, staggered | hit_taken | 0.25 / 0.55 | 0.16 s |
  | knocked down, pinned | knocked_down | 0.35 / 0.85 | 0.28 s |
  | thrown by a check (#445): again as you land | knocked_down, 50-90% by the throw | | |
  | your check throws him 0.6 or more (#445) | kill_landed, 90% | | |
  | your head off, exploded | killed | 0.5 / 1.0 | 0.42 s |
  | your shot released | shot | 0.4 / 0.25 times 40-100% by power | 0.09 s |
  | a PERFECT or GREAT release | perfect | 0.7 / 0, twice, 0.09 s apart | 0.05 s each |
  | a one-timer connects, your tip | one_timer | 0.55 / 0.4 | 0.11 s |
  | the puck onto your blade | receive | 0.18 / 0 | 0.05 s |
  | you score | goal | 0.4 / 0.6, twice, 0.45 s apart | 0.35 s each |
  | your team scores | goal_team | 0.25 / 0.35 | 0.25 s |
  | the goalie saves your shot | saved | 0 / 0.35 | 0.12 s |
  | you in goal make a save | save_made | 0.2 / 0.4 | 0.1 s |
  | rooted, or your puck frozen off you | frozen | 0.3 / 0.5 | 0.3 s |
  | stolen, knocked loose | puck_lost | 0.3 / 0.2 | 0.12 s |

  Settings' Rumble row (Controls, after Puck cam on L3): Off / Light (half) / Full, Full by default (Claude's pick), saved;
  stepping it buzzes the pad that stepped it at the new strength. `Input.start_joy_vibration`: Xbox pads and the Steam Deck.
- **Cues** (`Audio.CUES`, `Audio.cue`): short sounds heard only for this PC's own people's moments, at full volume
  wherever on the ice they are, all made from sounds the game already has (no new files, nothing paid):
  - puck lost (stolen, knocked loose, pickpocketed, frozen off your stick): the steal's clack, low, and the menu's back
    click pitched down;
  - pass picked off (your pass taken by the other team): the receive's tap, low, and the back click;
  - Y ready (the ability off its cooldown, when the icon flashes): the menu's select click, high, with a faint high
    smite bell;
  - denied (Y silenced, or nothing to freeze / shield / wrap round): the back click, low and dull;
  - fizzle (an armed rocket, guided shot, blast or wrap lost before it went): the magic pull slowed right down, and the
    back click;
  - beaten (you bit on a fake, a deke took you in (#521), or a dangle pulled the puck from under your stick check): the deke's whoosh, high, and the
    back click.
  The puck shield taking a stick check on the body is a low clack for everyone near (it was silent).
  Already heard before, so no cue: the perfect release (its glassy ring, #329), the goalie freezing the puck (the
  whistle), a poke check (the stick's swish), a shot blocked (the pad thud).
- **Not built**: hit-stop (the owner's review row named it; this ticket was rumble and sound). A cue that would want a real
  recording instead of a re-pitched one, if the owner wants to spend: a short "denied" thunk-buzz (a muffled wooden knock
  with a low hum, 0.2 s), a "Y ready" shimmer (a soft rising magical chime, 0.4 s).
- Checks: sound_check's rumble and cue lines (every event real, every pattern on one, each moment on the right pad only,
  Light and Off, the double tick, every cue for a person's skater only, the Y chime once); flow_check's Rumble row.

## The magic walls and livelier sound (#484)

The owner: "showing the invisible walls above the rink as an opaque magic dome". Agreed with them: straight walls with no
roof (a roof would promise a bounce that isn't there: only gravity brings a puck down), see-through, lit where it matters.

- **What was there**: the puck bounces off the boards' line at any height (`Puck._walls`), glass (3.4 m) or not. Nothing
  showed it, and it clacked like glass.
- **The walls** (`scripts/view/ward_wall.gd`, `WardWall`; how they look and are drawn: `docs/rink/README.md`): a faint row
  of runes on the glass's top rail; a ring of runes from the spot a puck hits, 1.5 to 3.4 m wide and brighter by its speed
  into the wall, gone in 0.85 s, four at once; a faint glow by a loose puck up there within 3.5 m of the wall.
- **Where it comes from**: the `boards` event's own place (`WardWall.off_ward`: higher than `GLASS_H`), so the sim and what
  is sent online are as they were, and a client sees and hears the same. A goal's replay shows the hits again: each
  remembers the replay tick it came on (`Replay.ticks`, `at_tick`). Bots hardly ever lift a puck that high (one hit in seven
  whole matches): it is people's shots that meet it.
- **Its sound** (`ward_chime`, free: `tools/synth_ward.py`): a soft knock that opens into rising glassy bells, higher and louder
  the harder the hit.
- **Livelier sound**: ten sounds (`Audio.MORE`: shot, pass, catch, boards, glass, the magic wall, save, check, knockdown, stick
  check) have two more takes in every set (`assets/audio/sfx/more/`, made for free from the set's own by
  `tools/synth_takes.py`), played in turn at random and never one twice running, so the Sound set and the favourites picked
  on the design page still choose the character. What the moment is changes the rest: a pass and a catch by the puck's speed
  (both up by about 3 dB), a hard shot has wood under it, a hard one on the planks rattles the glass, a check sounds by both
  bodies, a save by glove, blocker or pad.
- **"What a save!"** (`Announcer.great_save`) wants two of three: a shot of 36 m/s or more, one from within 5 m, a glove,
  blocker or pad that got there by a move the goalie had started. 17% of the saves loud enough to call; it was 26 m/s and up,
  which was 95% of them (109 saves, six bot matches).
- **The crowd**: a low groan for a shot of 24 m/s or more that meets the end boards within 5 m of the middle, unstopped (it
  shares the gasp's 8 s rest); the murmur up 3 dB in the last minute of a one-goal game and in overtime, and 2 dB while the
  puck is loose or the attackers' near a net. None of it in practice.
- **Checks**: rink_check's `magic walls` lines (the shader compiles, on the glass's line, the puck comes back at every height,
  rings only over the glass, gone in time, the replay), sound_check's #484 lines, `python tools/sfx_check.py`.

## The tournament (#306)

The owner: "Go ahead and make a barebones version of the tournament." The idea it starts from: "The core is a 32-team,
5-round hockey tournament. Each team belongs to a different lord, and the winner becomes king of the realm. You start a
campaign by picking your character, your two teammates, and a lord. Rival teams are randomized in terms of strength and
composition. One opponent may be a bunch of weaklings with low stats and no synergy, another may be elite players who
complement each other well. Games between NPCs are simulated quickly. We expect earlier rounds to have weaker opponents,
but sometimes the first game may be against the hardest team." It is there to find out whether playing through the bracket
is fun. Not in it: gold, cards, levels, gear, lords' gifts or portraits, online (`docs/GAME_DESIGN.md`, section 12).

**A run.** LORDS' TOURNAMENT, one of PLAY's cards (#562). The start screen: your class, two teammates, your faction, one of eight
lords by crest. The bracket: 32 crests, everyone's scores so far, your path in gold, the next opponent's three classes and
stars, PLAY. The match is the normal one (3 minutes, sudden death, the box score after it) with CONTINUE in REMATCH's place.
Then the bracket again, with the round's other results. One loss ends the run: who beat you, in which round, and who took
the crown. Five wins and your lord is king or queen of the realm.

- **The parts.** `scripts/sim/tournament.gd` (`Tournament`): the teams, the draw, the games nobody plays, the save; plain
  data, the same every time from its seed. `scripts/view/tournament_view.gd` (`TournamentView`): the screens, among the
  menus' own. `scripts/view/heraldry.gd` (`Heraldry`): crests, stars, crown and bracket lines, drawn in code. Game's `tour_*`
  functions run it.
- **The draw** is shuffled and never arranged. Early rounds are easier on their own, since strong teams knock out
  the weak ones: over 300 draws a rival's worth rises every round, and the best team of all came first 16 times.
- **The stars** (1-5 each; 3 is the plain game, tick for tick). You and your teammates always play at plain numbers.
  - *Strength*: the three skaters' top speed, sprint, push, turning, shot, stamina and weight times 0.95, 0.975, 1, 1.045 and 1.09
    (`Tournament.FORM`). The size class stays the class's own, so who can burst whom doesn't change.
  - *Skill*: how well the bots play (`WITS`). One and two stars: shots stray more, checks and
    abilities come a moment late, a puck changing hands is noticed late, passes are risky and they fall for dekes. Four and
    five are quick to see it, careful with the puck, hard to deke and pull it from a stick check more often; their hands are
    only a little better than an Expert bot's (#333: the head, not laser hands).
  - *Teamwork*: from the three classes only. A team wants someone in front of the net (Barbarian, Paladin, Monk), a
    shooter from range (Ranger, Cleric) and someone who wins pucks (Rogue, Sorcerer, Druid). All three 5; a front man
    and a shooter 4; any other two 3; one 2; the same class twice, one less. It changes no numbers in a match: what it is
    worth there is what the classes do together. The start screen shows your own team's.
  - The goalies are the same for everyone. The bots' level is the run's own (#330, the start screen's Bots row), on top of
    the stars (see "The tournament online").
- **Games nobody plays** are drawn from the stars: the odds of a win are 1 / (1 + e^-d), d the difference of the two teams'
  stars times `WORTH`, set by hand between the matches below (it calls a 1-star team's chance against an average one 21%, the
  matches say 18%; a 5-star team's 79%, the matches say 78%). The score goes with it: wider
  the surer the win was, one game in six to sudden death, never a tie.
- **The arenas** change by round: tavern, elven galleries, tavern, elven galleries, and the final in the castle. The rivals
  always wear the other faction's bodies.
- **People on the couch** can take the teammates: with another device plugged in, the bracket has a row for each (Bot, or
  the device). They are asked again after a restart.
- **The save** is `user://tournament.json`, written when a run begins and after every match (at the final horn, #485), removed
  when the run ends. Runs with user arguments never read or write it (`Settings.keeps_file`). Leaving a match midway keeps
  the run, and that match starts over.
- **The play log**'s start line has `tournament`: the round, the rival and its stars ({} in any other match).

Measured 16 Dec with `tools/tournament_sim.gd`: an average team (3, 3, 3) against these, bots on both sides, classes drawn at
random. The aim was about 80-85%, 50% and 20-25%.

| rival | average team won | goals | matches |
|---|---|---|---|
| 1, 1, 1 | 82% | 3.9 - 1.8 | 60 |
| 3, 3, 3 | 42% (the same numbers on both sides: the gap from 50% is chance) | 3.0 - 3.4 | 60 |
| 5, 5, 5 | 22.5% (35% and 10% on two seeds) | 2.2 - 4.0 | 120 |

Sixty matches are noisy (about 6 points either way, and twice that happens). Measuring stopped there (the owner: balance
runs only when asked for). If the best teams feel too easy or too hard, `Tournament.FORM`'s last number is the knob. Teamwork 1 against 5, all else even: 45% - 55% in 40
matches, so little or nothing. 80 pairs of teams as the tournament draws
them, with a slightly weaker 5 (1.07), came out about as foreseen. Not measured: 2 and 4 stars, skill 4 and 5 alone, strength and skill alone at today's
numbers, and a person against any of them.

Picked by Claude, not yet confirmed by the owner: the names and crests, the teamwork rule, which eight lords can be picked,
the order of the arenas, that the person's team is worth three stars, no say for the Bot difficulty setting, and that a
teammate's place can be taken between rounds.

Pictures: ui_shot's `tour_home`, `tour_start`, `tour_bracket`, `tour_later`, `tour_over`, `tour_out`, `tour_crown`;
`docs/ui/tournament_*.jpg`.

## Watching a match (#349)

The owner: "Give me a way to view a bot match between two perfect teams". WATCH A MATCH, under LEARN since #562 (SETTINGS and QUIT share a
row now, so the column is no longer), or `play.bat --watch`.

- **Played ahead of time.** The perfect team (docs/ceiling/play.md) tries some 50 plans before a move: a second of two such teams takes
  about ten seconds on four cores. `tools/perfect_match.gd` plays it once and keeps it; the game plays the recording.
- **What is kept is what was seen**, not the inputs: what an online guest is sent (`NetSnap`: the match, the puck, the eight skaters,
  each tick's events), 60 times a second, so the camera, HUD, sounds, voices, hats and goal replays work as in any match. A
  later change to the rules doesn't spoil it: the file names its fields and states, what the game no longer has is left
  out. About 7 KB a second. Positions are kept to a quarter of a millimetre.
- **The buttons**, along the bottom all the while: pause (Space / A), back and on 10 s (the arrows / LB RB or the d-pad), half, normal and double
  speed (up and down / Y), leave (Esc / B); a click on one does the same. The line over them shows how far it is and the goals
  so far, not the ones to come. Tab / Back holds the scoreboard up. At the end the final score: WATCH AGAIN or the menu.
- **Nothing of the player's is touched**: no play log, settings, tournament or line-up.
- **A file that can't be shown** (damaged, from a newer game, a class this one hasn't got) says so in words and goes back to the menu. It is
  read as data only: a checksum, every length checked, no objects decoded.

Picked by Claude, not yet confirmed by the owner: the button's name and place, the keys, that goals to come aren't marked.

Pictures: ui_shot's `front_watch`, `watch`, `watch_goal`, `watch_over`.

## Not in the first build

Online play, replays, set plays, more factions. (Sound and music came in on 12 Dec: four soundtrack
options and four takes of every sound, picked in Settings; see `docs/sound_board.html`.)

## Match logs from friends (#399)

The owner's verdict on the design review (18 Dec): "Collect play logs from every friend who installs (ask first);
replace bot balance with these": "Yes". The play log (`scripts/play_log.gd`, #68) already records everything a person
does; `scripts/log_share.gd` (`LogShare`) sends each match's part of it to a channel of the owner's Discord.

- **Ask first.** The first launch of a build that can send asks once, over the front menu (Menus' "share" screen): "Send
  match logs to the developers to help balance the game? They hold your inputs, game settings and what happened in matches,
  never your name or files." YES / NO, saved (`Settings` "share_logs", "share_asked", section `privacy`); Esc / B leaves it
  unanswered and it asks again next launch. Off until answered. Settings' last row, "Share match logs", changes it;
  DEFAULTS leaves the answer alone (`Settings.KEEP`). Turning it off deletes whatever waits to be sent.
- **What goes.** After each match with a person in it (the play log logs only those: never bot-only matches, never a
  recorded one) and, on quit, the match still open: that match's lines (the session line first, so each file stands
  alone, its command-line args with any path made `<path>`), every line through `LogShare.scrub` (home folder paths
  `<home>`, the user's and the PC's names `<name>`, emails `<email>`, IP addresses `<ip>`: `tools/privacy_check.py`'s
  rules), gzipped, as `<date>_<time>_<install>_m<n>.jsonl.gz` with one message line, for example
  `Frostbreak build 412 3f2a... 2026-12-18 ... | install 9c41e07a | match 3 | 3:12` (`practice (Shooting) 1` for
  practice; `| part 1 of 2` when split). The install id is 16 random hex digits made on the first run
  (`user://install_id.txt`), not the PC's name. A file stays under 8 MB (`PART_MAX`; Discord takes 10 MB from a
  webhook): a bigger match is split by lines, a part still too big is skipped and the next part's message says so. A
  match is about 3 KB a second of log, a few hundred KB gzipped.
- **How.** The file is made off the main thread (`WorkerThreadPool`) into `user://log_outbox/` (the `.jsonl.gz` and a
  `.json` with its message); one `HTTPRequest` on its own thread posts the oldest (multipart: `payload_json` with no
  mentions allowed, and the file). Sent ones are deleted; a failure leaves the queue for the next launch (no retries in
  a loop). The outbox keeps at most 50 MB, the oldest dropped. On quit the match is queued at once and sent next launch.
- **The address is a secret.** The repo is public, so the Discord webhook's URL is never in it. The release workflow
  (`.github/workflows/release.yml`, the build job, on master only) writes the GitHub Actions secret
  `FROSTBREAK_LOG_WEBHOOK` into `log_hook.txt` at the repo root (git ignores it; both export presets pack it, as
  `build_stamp.txt`). Without it (dev runs, `play.bat`, forks, pull requests, a build made here) the game never asks
  and never sends. Nothing prints or logs the URL ("the log upload" in messages). Anyone with a build could dig it out
  of the game's files and post to the channel: if that happens, delete the webhook in Discord, make a new one and set
  the secret again (the next release carries it; older builds' uploads then fail quietly and keep their queue).
- **Only your own people, and a way off Discord (#555).** An online match's log is the host's and has everybody's controls;
  those of people on other PCs stay out of what is sent (`LogShare.own_line`), since they weren't the ones asked. A file
  over 30 days old is dropped. The address file may say `collector https://...`: each file is then posted as it is to a service
  of our own, which can refuse one (400, 413, 415, 422: dropped) or close (410: the queue emptied). The choice of service
  and a draft privacy policy: `docs/launch/`.
- **Never in tests and tool runs** (anything after `--`): `LogShare.plain_launch`. Checks: sim_tests `_log_share`,
  flow_check's `share:` steps.
- **Reading them.** A webhook can't read the channel back, so there is no fetch tool: in Discord, open the channel and
  download the attachments (each message's file: click it, or right-click and Save), into a folder of your own outside
  the repo (they are other people's play). Then `python tools/session_report.py <folder>` reads every `.jsonl.gz` in it,
  oldest first (or name files one by one). The file name's install id groups one friend's matches.

## Releases and updates

The owner (ticket #9): "create a simple update function so that the game downloads the latest version when out of date
with github". Ported from Slampipe's updater; the Steam Deck since #237 (the owner: "make a steam deck build
similar to how we've done it in the past. include a simple way to update it on the deck"). For friends since #350 (the
owner: "Let's make a windows executable in GitHub too so that friends can playtest. Make it so it checks for updates
automatically when we make changes in GitHub. I want a shareable url I can drop in discord and I want this to be as
friendly as possible to non-technical people.").

- **The link to share:** https://munkeemann.github.io/fantasy-hockey/play/ (`docs/play/index.html`). Its button gets
  `Frostbreak-Setup.exe` out of the newest release, always at
  https://github.com/munkeemann/fantasy-hockey/releases/latest/download/Frostbreak-Setup.exe . The installer
  (`tools/installer/`) puts the game in the person's own programs folder (`%LOCALAPPDATA%\Programs\Frostbreak`), no
  administrator asked, where the game can replace its own files. It isn't signed, so Windows warns about it.
- **What the player sees.** A Windows build asks GitHub, 2 s after it starts, which release is the newest. It never
  holds anything up (the request runs on a thread, or through Windows' curl.exe when an antivirus blocks Godot's secure
  connection, and gives up after 15 s), and if it fails or the build is up to date, nothing shows. When a newer one
  is out, a gold-framed board on the front menu's open side says **A NEW VERSION IS OUT**, with **UPDATE** on it (up or
  right from PLAY; it never takes the focus by itself, and it is nowhere but on the front menu). A press downloads the
  release's zip (a bar and "81 MB of 203 MB"; menus and matches carry on meanwhile), checks its size and SHA-256, puts its
  files in place of the running ones and starts the new build once the front menu shows (a match is never cut
  short), where it says "You're on the new version now (build N)". If anything fails, the game is exactly as it was
  and the board says why, with TRY AGAIN. Settings and play logs are untouched. It stays one press and not silent: it's
  about 200 MB.
- **When it looks.** At the start; again when the front menu is up and the last look is 20 minutes old
  (`Updater.RECHECK`); and when an online join fails because the two games are different versions, on both PCs (at most
  once in 2 minutes, `ASK_GAP`; sooner than that it waits). Never during a match: a host who is playing asks once the
  menus are back (`ASK_ON`). GitHub answers 60 questions an hour from one address. UPDATE pressed on an answer older than 5
  minutes (`FRESH`), and TRY AGAIN, look up the newest release first: releases come often and the old ones are deleted, so
  the one it knew may be gone. If that look-up fails, it downloads the one it knew anyway. Whether the game's own release
  still exists makes no difference.
- **Its words** never say GitHub ("the download site"), zip or checksum: friends read them.
- **Never from the editor.** A run from the editor or `play.bat` is not an exported build and has no build stamp: the
  updater is off there, asks nothing and touches no file.
- **Version.** Every exported build carries `build_stamp.txt`: `<N> <commit>[+changes] <YYYY-MM-DD> <rules>`, where N,
  the build number, is the commit count of what was built (`git rev-list --count HEAD`), so every later master build has a
  higher one, and `<rules>` the fingerprint online play compares (below). The window title says "Frostbreak (build N)". A release is newer when its N is higher; the same or a
  lower N is never offered.
- **Release layout** (what the game reads from `https://api.github.com/repos/munkeemann/fantasy-hockey/releases/latest`,
  no token: the repo is public): a release tagged `build-<N>` with four files: `Frostbreak-Setup.exe` (the installer,
  for people who don't have the game: the updater never takes it), `Frostbreak-windows-build-<N>.zip` (a `Frostbreak/`
  folder with `Frostbreak.exe`, `steady_locale.dll`, `README.txt` and `build.txt`), `Frostbreak-steamdeck-build-<N>.tar.gz`
  and `frostbreak-build.json` (`{build, commit, date, rules, files: {windows: {name, size, sha256}, ...}}`). Without
  the JSON the game falls back to the number in the tag. Drafts and pre-releases are never "latest".
- **Building and publishing.** GitHub does both: every push to master that changes the game (`paths` in
  `.github/workflows/release.yml`) runs sim_tests and update_tests, builds both games and the installer, really installs,
  runs, reinstalls and removes it (`tools/installer/try_build.py`), runs the Deck's game on Linux, and only then publishes
  (`tools/installer/release.py`): a draft, checked against what was sent, then made public and "latest" in one step.
  Documents, tools and tests alone make no release; nor does an installer fix: start that one with `gh workflow run
  release.yml`. That is also how to try again after a failure (not "Re-run", which builds the old commit). On a pull request
  that changes the workflow, the installer or the build tools the same runs, without publishing. It deletes its own older
  releases but the newest 5, none younger than a day; a release made by hand stays. GitHub refuses a release from a commit
  whose workflows aren't master's any more; release.py then starts a fresh run on master by itself.
- **What's new,** on the release and on the players' page, is what commit messages say in lines starting `For players:`
  ("For players: The Monk's burst is shorter."). A squashed pull request keeps its commits' messages, so the line can be in
  any of them. Pull requests' titles are for developers and never shown. No such line since the last release: no such
  section.
- **A build here.** To try one: `python tools/build_win.py` exports the "Windows" preset (`export_presets.cfg`) into `build/` (ignored by git) and
  writes the zip and the JSON. It stops if the builder's home folder, user name or git email is in the tracked files, the
  exe, the zip or the JSON (`tools/privacy_check.py`).
- **What stays out of a build** (#546, "Keep the original models out of releases"): the original skater models
  (`assets/skaters_original/`; since #527 everybody is drawn low poly unless a developer switches), like the tools, the tests and
  the developer chat, by both presets' `exclude_filter`; `build_win.dev_stop` stops a build that has them. A release therefore
  has no Character models row, draws low poly even where a settings file says Original (the file keeps its word, for a PC that
  also runs the project), and still has every skin, the goblin lass and the cutpurse both. Goalies and sticks are in the low-poly
  models themselves, so nothing of the originals is missed.
- **How it's checked.** `tests/update_tests.gd` (the version compare, GitHub's JSON, unpacking and swapping files in a
  fake folder, when it looks, the front menu's board) and `python tools/update_check.py` (two real exported builds against
  a fake GitHub on 127.0.0.1, installed where the installer puts them: the older one finds the newer, downloads it,
  replaces itself and restarts into it, from the front menu and headless; a silent GitHub doesn't hold up the menu; cut,
  stalled, damaged and missing downloads and a folder it can't write in all leave the game as it was; then the exported
  game and the checkout join each other online).

### Who can play with whom (#350)

Until #350 both PCs needed the same commit. A commit that only changed documents then kept two equal games apart, and an
exported game could never join one run from the checkout at all: online play read the stamp's build number as the commit.

- **What must match:** the online version (`Net.PROTO`) and the rules' **fingerprint**, one word of 12 hex digits over
  the sources both ends must agree on (`Net.RULES`): all of `scripts/sim/` and `scripts/net/`; `scripts/game.gd`, which
  fills and reads the messages and sets the match up from them; `scripts/settings.gd`, whose lists the arena, ice and
  difficulty numbers point into; `scripts/view/ui_text.gd`, whose classes and factions the tournament and the join screen
  go by. (Of the last 117 commits that changed the game, the three single files changed in only a few that left sim and net
  alone.) Looks, sounds, the other screens and the documents can differ. The word can't tell a comment from a rule: a
  comment changed in those files counts.
- **Two ways to the same word.** `tools/rules_print.py` (line ends made one, sorted by path, SHA-256) writes it into a
  build's stamp, because an exported game's scripts are compiled; a game run from the checkout works it out from its files
  at the start (`Net.rules_print`), so changes nobody committed count by themselves. update_tests compares the two.
- **Without the word** on either side (a build or a game from before #350) the commits decide, as before. PROTO wasn't bumped for it:
  HELLO's `build` gained `rules` and `dev`, REFUSE gained `version`, `proto` and `build`, which older games read past.
- **Turned away, in plain words.** Whose game is older comes from the online version, then the build number (a checkout
  asks git for its commit count when it goes online). The friend's join screen says "Your game is older than the host's",
  looks for the update, and has UPDATE beside CONNECT, in focus, once there is one; if theirs is the newest one out, it
  says the host's isn't out yet. If the host's is the older one it says so, and to ask the host to press UPDATE. The host's
  join screen says under the address that somebody couldn't join and why, and what to do as the updater knows it (a host with
  the newest version out, whose friend runs one that isn't out yet, isn't sent to an UPDATE that isn't there); in a match
  it's a short toast. On the
  tournament's bracket (INVITE ONLINE) the host isn't told, only the friend.
- **Checked** by update_tests (the stamp, the fingerprint, the words, the join screen) and net_check (`export in`, `export
  host`, `older`, `newer`, `version`, `protocol`).

### Fair play online (#547, #548)

The host runs the match and other PCs only send what their people press, so most of what matters was never theirs to say.
Two things came on top.

**What another PC sends is checked before it counts** (`scripts/net/net_guard.gd`, one place for all of it; its header says
what a new message needs).

- Every message has a longest size, a rate, and a kind for each field; what doesn't fit is left out, and what isn't known
  never reaches the game. A PC that keeps sending what no game sends, or far too much, or never says who it is, is hung up
  on. It may come back: this is no ban.
- **A bad line never costs anybody their place.** The limits hold 30 s of input arriving at once.
- **A person's input is played as a person's**: it always has an aim, from a camera that can be there. Before a PC's first
  input, in its pause menu, gone quiet or back after a drop, all is as before (nothing, or a bot).
- **The hold a PC says** (#329) counts as far as the host's own count, the round trip it measures and how unevenly the
  packets come allow it; past that, as the nearest that fits. In the tests people on lines of up to 200 ms, uneven, with
  5% lost or stalling, keep 97% or more of the gold shots they saw.
- **Flags for tests** do nothing in an exported game (`scripts/launch_flags.gd`): only the players' own do.

**What looks odd is written down for a person to look at** (`fair` lines in the play log; FAIR PLAY in
`tools/session_report.py`). Nothing is done about it, nobody is told on the screen, and a flag is no proof.

- The host (`scripts/net/fair_watch.gd`) notes for each person on another PC, over all the matches since it began to host:
  their timing at the draw, on their own screen's time, their gold shots, and how they aim.
- **Being good is never enough.** The drop is always timed the same, so a person can learn to tap with it, and a practised
  one can hit most gold bands. So a flag needs both a very good result and one more even than a hand is, over enough
  tries. Made-up people taken to be as even as anybody gets (0.02 s in timing something they see coming) are not
  flagged in 3000 evenings. The numbers are guesses until real evenings are read: change them in FairWatch.
- A guest's game (`scripts/net/host_watch.gd`) counts goals and the box score from the events and holds them against the
  host's at the end, and notes what can't happen: a score that goes down, a clock, puck or skater that jumps, a goal with
  the puck far from the net. Bot matches of every class give none.
- **Later:** a verified Steam account for everyone in a match, and bans, need the game's own Steam ID.

**Checked** by sim_tests (`tests/net_guard_tests.gd`, `tests/host_watch_tests.gd`) and net_check `--guard`.

### Removing, blocking and reporting (#551)

Needed before strangers play together. PLAYERS (on the join screen, in the party, in a match's pause menu with other PCs in the
game, and always on JOIN) lists the other PCs, here now or earlier since the game was started. Picking one gives what can be done.

- **REMOVE** (the host; in a party that is the leader). A PC goes as a whole, whoever sits at it. It asks once, with NO in focus.
  They read "The host removed you from this game. You can still join other games, or host your own."; in a match a bot takes the
  skater for good; no place is kept, so the way back after a drop (#529) doesn't open, and their game doesn't try again by itself.
  They stay out until the host closes the game (a new hosting starts afresh) or presses LET THEM COME BACK. Somebody whose line
  had dropped can be kept out as well. Anybody else who drops still gets their skater back.
- **BLOCK** (anybody). A list in a file on their own PC (`user://blocked.txt`), by Steam id. A blocked person isn't let into a
  game you host, their invitations don't show, they aren't on the lists of friends, and before you go into a game they host you
  are asked. When one is a guest in the same game somewhere else, you are told. They read only "That game isn't open to you."
  Blocking a guest of your own game puts them out too. BLOCKED PEOPLE shows the list and unblocks.
- **Who is who.** Only Steam's own line says for sure whose game is on the other end, so a block goes by that and by nothing
  else. Somebody who joined by address has no such thing: BLOCK isn't offered, and the screen says why. The host tells its guests
  the Steam ids of the others (PEOPLE); who the host is, a guest takes from its own line.
- **SAVE A REPORT** writes a small text file (`user://reports/`): when, what was on, the name shown, the Steam id, a reason out of
  four. **It is sent nowhere**, and the screen says so before and after: where reports should go, and who reads them, is the
  owners' to decide. `Reports.write` is the place to add a sending to.
- **Mute: nothing to mute.** The game has no voice and no text chat, and no emotes or pings; all that comes from another person is
  their Steam name. Should any of those come, MUTE has to cover each of them (voice, written words, emotes and pings, and the
  name if that is what offends), per person, on the one PC, at once, from this same list; and a blocked person is muted without
  asking.
- **A damaged list** still blocks everybody who can be read in it; the file is kept as it was (`blocked_damaged.txt`) before a whole
  one takes its place, and the screen says that somebody may be missing.
- **For matchmaking**: `Blocked.has(steam_id)`.
- **Claude's picks**: the reasons, the words, that a removal lasts for the hosting and not longer, that PLAYERS isn't on the
  tournament's bracket (it is in a tournament match's pause menu; STOP INVITING is on the bracket).
- **Checked** by sim_tests (`tests/people_tests.gd`), `tools/people_check.gd`, pad_check and net_check `--people`.

### Your own skater, online (#448)

The host alone runs the match. Until #448 a joined person saw their own skater, like everything else, as the host's
snapshots showed it: the round trip plus the few ticks a client draws behind them (`DELAY`), some 0.25 s from the stick to
the first centimetres on a line of 100 ms. Now a client draws its own people's skaters where the host will have them.

- **How.** Each snapshot's packet says which of the person's intents the host last used (online version 63). The client
  (`scripts/net/own_skater.gd`, `Net.own`) takes the newest snapshot of the skater and steps it on by the intents sent
  since, through the match's own code (the meter's slow-down, `Skater.skate`, the boards and the nets), on a match of its
  own, thrown back onto the newest snapshot every tick.
- **The host still decides everything**: the puck, hits, abilities, goals, the clock. What is worked out is only drawn. The
  mirror match, which the play log, the sounds, the HUD and the box score read, stays the host's.
- **When the host disagrees** (a shove, a bot in the way) the difference dies away over some ticks, at most `SLIDE` 0.12 m
  of it a tick; past `JUMP` 2.5 m, or after a blink, the skater is there at once.
- **Not guessed**: floored, getting up, pinned, out of play, the wrap-around, celebrations, face-offs, whistles, the host's
  pause, a bot playing for a quiet PC, and goalies: there the host's version is drawn, gone over to in the same way. Nor
  the presses (body check, stick check, deke, ability, kneel): they start when a snapshot shows them, and are carried on
  from there, so that a check at full speed doesn't pull the person back by the lag.
- **The puck** a person carries is drawn on the blade they see. Taken, let go or stolen, it goes over to or from the host's
  place in about 0.2 s (`PUCK_EASE`). A loose puck and everybody else are drawn behind, as before, so the person's own
  skater is ahead of them by the lag: a pass is caught, and a hit lands, where the host has them.
- **Shots.** The camera and the crosshair follow the drawn skater, which is where the host has it as the shot leaves, so a
  shot leaves the blade the person saw let go. The meter is still the mirror's.
- **Checked** by sim_tests (`tests/own_skater_tests.gd`) and net_check's part E, over a line of 100 ms there and back with
  jitter and lost packets (`--net-lag`).

### The Steam Deck, and what is still missing

- **The Steam Deck** (#237, as Slampipe's). `python tools/build_deck.py` exports the "Linux (Steam Deck)" preset (the
  Windows-only `native/` helper left out) into `build/frostbreak-deck/` and packs `Frostbreak-steamdeck-build-<N>.tar.gz`
  (a `Frostbreak/` folder with `Frostbreak.x86_64`, marked runnable, and `README.txt` from
  `tools/build_readme_deck.txt`: installing it in Desktop Mode, adding it to Steam as a non-Steam game, the Gamepad
  controller template, the Deck's button names). It adds `files.linux` to the same `frostbreak-build.json`
  (`build_win.write_info` keeps the other system's entry for the same commit). On the
  Deck the updater picks the `.tar.gz` (`Updater.ASSETS`, `platform`), unpacks it itself (`UpdateInstall.unpack_tar_gz`)
  and renames each new file over the old one (Linux allows that even for the running program: no `.old` files). It
  doesn't restart itself: started from inside the game the new build would run outside Steam's view of it and could
  lose the Deck's controller layout, so the button turns into **QUIT TO FINISH** and the person presses Play in Steam
  again. Same file name, so Steam's entry, the layout, settings and logs stay. Checked: update_tests' `deck` lines (a
  `.tar.gz` built in the test, unpacked and swapped in a fake folder, junk refused, the button), and by hand in WSL:
  the exported build runs headless (`--update-check` says `linux`), and `--update-now` against a fake release on
  127.0.0.1 downloaded, checked and installed a 200 MB `.tar.gz` with nothing left over. `--update-platform=linux
  --update-target=PATH` makes a Windows build install as the Deck does, onto a fake folder.
- **Not yet:** release notes on the update button.

### The Steam build (#559)

"Let Steam handle updates in the Steam build". Steam keeps the games it installs up to date itself; a game that also replaced
its own files there would fight it (Steam would put its own back, or call the folder damaged).

- **The switch.** `python tools/build_win.py --steam` (and `build_deck.py --steam`) ends the build's stamp in the word `steam`
  (`<N> <commit> <date> <rules> steam`). `Updater.by_steam` reads it: the updater is then off as in a run from the project. It
  asks nothing (not at the start, not on the front menu, not when a join is turned away, not with `--update-check` or
  `--update-now`), offers no UPDATE, downloads nothing and leaves the game's folder alone. Without the word nothing differs: the
  release workflow doesn't use the flag, and its builds are as before.
- **The folder** (`build/frostbreak-steam/`, `build/frostbreak-deck-steam/`) holds the game and its libraries only: no README (it
  tells of UPDATE), no zip, no `frostbreak-build.json`.
- **Online** the two kinds of build play together when their rules are the same, as always. Turned away for the version, a
  person with the Steam build reads "quit, let Steam update the game and start it again" where others read of UPDATE.
- **Still to wire, once Frostbreak has a number of its own on Steam** (an account with Steam, the owners' to make): that number
  in `SteamLink.APP_ID` (480, Valve's "Spacewar", till then), and "Steam invites" on by default in this build (off now because
  Spacewar's controller layout takes the gamepad, #536); the upload itself (Steam's own tool with a depot for Windows and one
  for Linux, and who may run it); on the Deck Steam then installs and updates the game like any other; and whether the GitHub
  releases go on beside it (somebody with a Steam build must be able to meet the same rules there: put both out from the same
  commit).
- **Checked** by update_tests' `steam:` lines.

## The camp (#312)

The owner: "yeah let's do that. Gold depends on in-game performance and strength of team beaten. make it like everyone
else is betting on games and we make more for winning as the underdog. Give power ups your best shot, and use gemini to
make the art for the cards. also stick with like the tome/scroll theme from the compendium for the cards. make sure they
all have a consistent style." It is step 2 of the campaign (GAME_DESIGN.md, section 12). Every number is Claude's first
guess; no balance run has been made (only when the owner asks).

**Rules** (`scripts/sim/camp.gd`; the run's `gold`, `cards` and `night` are Tournament's and saved with it; a run saved
before the camp goes on with an empty purse):

- The crowd's odds: `Tournament.my_chance()` (the stars as in the simulated games, plus `Camp.WORTH` a card of yours,
  minus `Camp.NIGHT` a night of the rival's), put on the nearest rung of `Camp.LADDER`. A win pays `STAKE` (50) x (1 +
  odds), in fives. They are settled before the round is, so the bracket's promise is what is paid.
- Your play: `TIP` (0.2) gold a point of the box score's total (#295; the best of the people on this PC), `BEST` (25) if one of
  them has the most points on the winning side. A loss pays nothing: the run is over.
- The cards: `Camp.deal` gives each page three different ones, the first always common so there is something to afford, none
  the skater has, none lending a passive its class has. One a page a night; `DRAW` (25) deals the unbought pages anew.
- What they do: `Camp.equip` gives the skater its own stats (`Skater.form`, as a rival's strength) and `Skater.boon` for the
  waits (`Skater.quicken`, at the end of a tick, cuts a wait that began in it) and the breath. The royal cards only put a
  passive's key (`attract`, `thorns`, `pickpocket`, `tip`, `steadfast`, `silence`) into those stats.
- Rivals camp too: `NIGHT_FORM` (1.2%) on their basic stats a night.

**The screen** (`scripts/view/camp_view.gd`): a campfire (#313, below); it was first a spread of the compendium's book. The
cards are scrolls, in the compendium's fonts and inks. A rank shows in the price's silk: blue, red, gold. Gold leaf lies
behind the card in focus.

**The pictures** (Gemini, gemini-3.1-flash-image, 19 pictures, about $1.30 at the earlier rate): `boots` was drawn first, with a picture of the
compendium as `--ref` ("as if by a monk in the old tome shown in the reference picture: sepia pen and ink with fine
cross-hatching, muted watercolour washes in oxblood red, azure blue, ochre and sage green, small touches of gold leaf
[...] one single object large in the middle [...] plain warm cream parchment"); every other one with `boots` as its `--ref`
("another illustration for the same set [...] by the same hand: identical style, the same sepia pen outline weight
[...] Subject (instead of the boots): ..."). `tools/make_cards.py` takes the parchment out and cuts the scroll to shape.

### The campfire (#313)

The owner: "can you change the camp to a campfire scene? like we're chilling around the fire with our hockey sticks in the
background while a travelling vendor showcases his wares from a cart? make them generic characters from the game for now,
it doesn't have to be the characters in the party". Two concepts were drawn, from the side and from behind the skaters;
he picked "B, from behind". The rules, prices and gold are #312's.

- The scene is laid out on the painting's own 1600 x 900 and covers the screen: on a taller one (the Deck) it loses a little
  at the sides, on a wider one the sides fade into the dark. Layers, back to front: the night with the cart, snow, the
  fire's light (flickering), the stones, two copies of one painted flame swaying in `flames.gdshader`, sparks, the three
  skaters, then the cards and the parchments. It only moves while it is the screen up.
- A card has room for two lines (`brief` in `Camp.CARDS`); the strip at the foot says the whole of it for the one in focus,
  and what that skater carries. Cards that can't be had any more tonight hang in the shade.
- The paintings (Gemini, gemini-3.1-flash-image, 14 pictures with the concepts and the tries, about $1): it would not
  paint the cart wide enough for six cards from words, so it got a stretched sketch of its own concept to redraw "from
  scratch as a crisp finished painting with the same composition and proportions"; the skaters and the stones apart, on
  magenta, the flames on black. `tools/make_camp.py` cuts them out.
- The goblin came out of the stretched sketch too tall ("why the goblin so tall", #316): repainted short, on a crate, with
  the Rogue's portrait as a second `--ref` and the rest of the picture kept.

`docs/ui/tournament_camp_*.jpg` (drawn by ui_shot: no fire light, snow or sparks in them).

## The tournament online (#318)

The owner: "can you add online multiplayer support for tournament?" The first of the game design document's steps: friends
take the two teammate places in one person's run. Several teams of people in one bracket is a later step.

- **The host's run.** INVITE ONLINE on the bracket hosts (`Game.tour_invite`); the address is under the title. The connection
  stays up from the bracket to the match, the final score, the camp and the bracket again, until the host goes back to the
  front menu or presses STOP INVITING. Only the host's PC plays the run's steps and saves it.
- **What is sent.** TOUR: the run as it is saved (`Tournament.to_dict`), who plays the two teammates, and the screen to go to
  ("" for none); whenever one of them changes, and to whoever joins between matches. TOUR_ASK, from a guest: take or give up
  a teammate, or buy card `i` of the teammates' page, with its id (so a card dealt away a moment before isn't bought by
  mistake). START has the run as it was at the match's start, so the guest's PC makes the rival's stars and the cards the same.
- **A guest** gets the first free teammate by itself when it comes in, and can switch on the bracket. One who joins in the
  middle of a match watches it, and has a teammate from the next. The host can put a bot or another person there.
- **The gold and the cards.** One purse. The points that earn tips are the best of all the people's, online or not, and so
  is "best on the ice". The host may buy any card; a guest only the teammates' card that is for their own skater.
- **Leaving.** A guest who goes is a bot from that moment. If the host goes, the guests are back on their menu with a word
  about it. A guest's own saved run is never read, written or lost: it waits behind the host's (`_tour_own`).
- **Online version 48.** Checked by net_check's part D (three games: one friend from the start, one joining mid-match, a card
  bought, the second match built the same on all three) and flow_check's "online run" steps.
- **The bots' level and everyone's class (#330).** Sean: "Players should be able to select bot difficultly and everyone should
  be able to select characters when in hosted tournament mode". The start screen has a Bots row (Expert, Hard, Normal,
  Easy, #271; it begins at the Settings level). The level belongs to the run (`Tournament.difficulty`, in the save and in
  TOUR) and every match of it plays by it; the bracket says it under the title, to the guests too. It comes on top of the
  stars (Claude's pick): the level is how well every bot aims, teammates and rivals alike, as in any match, and a rival's
  stars still make it stronger or weaker than the next one. The odds and the gold don't change with it. The bracket's
  YOUR CLASS row changes the class of the skater the person plays, the host's own or a guest's teammate, between matches;
  it stays until changed. The team's teamwork stars follow the classes; cards stay with the skater (a borrowed passive
  the new class has already does nothing more). A guest asks (TOUR_ASK "role", "spot"); the host takes it only from the
  one who plays that teammate. Bot teammates keep the classes picked at BEGIN. Online version 49; net_check's `tour class`
  (the host and both friends change class at the camp: the second match has the new classes and Hard bots on all three).

`docs/ui/tournament_host.jpg`, `docs/ui/tournament_guest.jpg`, `docs/ui/tournament_guest_camp.jpg` (drawn by ui_shot).

## The scorer's celebrations (#433)

The owner: "make me some animations for celebrating a score. one will be skating towards center ice and sliding on the
belly like a penguin. the other is dropping to one knee and pumping a fist. look up references to these for help."

- Who: the scorer (`Match.last_scorer`, not an own goal). `Match._goal` sets his `Skater.cheer`: `CHEER_SLIDE` on the
  match's odd goals (the first one too), `CHEER_KNEE` on the even ones (Claude's pick: alternating, so both are seen,
  and deterministic for online games and replays). His teammates keep the team's cheer (`CHEER_TEAM`, the old clip).
  `set_state` puts `cheer` back, so a celebration lasts exactly as long as its CELEBRATE.
- The belly slide (references: Theo Fleury's 1991 overtime slide from centre ice, Ovechkin's head-first slide at goal
  895, a penguin tobogganing): `Skater._cheer` skates him toward centre ice (his way turns `SLIDE_TURN`, braking while
  it's far round, then striding), and he dives once the slide would carry him to centre ice, between `SLIDE_RUN_MIN`
  (0.5 s) and `SLIDE_RUN_MAX` (1.5 s), with `SLIDE_LUNGE`; then `cheer_t` counts from the dive and the ice slows him
  `SLIDE_DRAG`. The view strides underneath until the dive, then plays `celebrate_slide` from `cheer_t` (dive 0.4 s,
  arms swept back, kicks and a wiggle that settle by 2.6 s, held).
- The knee (Ovechkin's one-knee fist pump: down on the back knee, gliding a few feet, the fist yanked down): he drops at
  once and glides on, slowed `KNEE_DRAG`; `celebrate_knee` is down by 0.3 s, pumps at 0.62, 1.07 and 1.52 s and ends
  with the fist punched high, held. The stick stays in the top hand in both.
- Online version 61: `cheer` and `cheer_t` are skater fields, so they ride the snapshots and recorded matches.

## The cross-check and the stagger (#505)

Sean: "When a character uses a basic hit, I want an animation to play where they push forward while holding the stick and do
a cross check. I also want an animation where when a player gets hit they are staggered slightly. [...] Right now they kind
of just wobble back and forth and it looks strange. It should also lock out actions for 0.5 seconds (maybe less, I'm not sure
if that will be too strong). That should affect heavies less also."

- **The rule** (`Match._reel`, `Skater.reel`): a body check that ends in a stumble or a knock-back staggers him for
  `REEL` 0.5 s, a heavy 0.25 s (Claude's number): no shot, pass, body or stick check, deke, dangle, block or ability, and
  a shot, pass or slap he was winding up is lost. He can still skate, as sluggishly as before (`stun` as it was), and the puck
  stays with him on a stumble. A button held all the while counts from the moment he is over it. A move of a class's own
  already under way (a swing, a smite, a bow) finishes. A check that bounces off, a pin, a fall and a burst are as
  before; so are the pushes that aren't body checks (the arrow, the smite, the thorns, the Barbarian's passive).
- **Which way he faces** (`Skater.thrown_back`): while a hit has hold of him his body doesn't turn. It used to turn to the
  way he slid, so one hit from the front had his back to the checker a third of a second later: most of the strange look.
- **The checker** keeps `SPENT` 0.3 of his speed (half before), so the two come apart instead of sliding on together.
- **The cross-check, drawn** (`scripts/view/cross_check.gd`, `CrossCheck`): over the "check" clip's legs, for every look: the
  stick level across the chest, then shoved out as the check lands (`hit_any`), or 0.14 s in when it meets nobody.
- **The stagger, drawn** (`HitReact._stagger`): thrown back once, one shoulder further than the other, a skate stepping out
  and the other after it, and upright again; it no longer goes past upright and back. A heavy goes 0.6 as far; a check that
  bounces off is a small jolt.
- **A deke doesn't stop it** (#521, Sean: "I was noticing a lot of issues with using the cross check. It seems like
  sometimes it doesn't work"; his session's log: of 78 presses 32 did nothing, 17 of them in open play, every one just
  after the carrier's deke had beaten him, #390. Then: "change the deke to not stop cross checks. It should stop poke
  checks but not cross checks"): a deke takes a defender's stick check for 0.7 s and most of his speed, and he can body
  check at once, person or bot. So can one who bites on the fake into a dangle (`Match._fake_bite`, #218). A stick
  check pressed while either has him beaten does nothing, and says so: FAKED OUT and the "no" sound (the `poke_none`
  event; Sean: "a good idea to keep for poke checks"). Being beaten by a deke has its own sound. The play log's `body`
  lines say `why` a press did nothing.
- Online version 66: `reel` rides the snapshots. (67: the block's two fixes, #507.)
- Checks: sim_tests' `_reeled`, skater_check's `CROSS` lines. Pictures: `tools/skaters/hit_shot.gd` (`--press=1` for the
  cross-check's own start).

## Hits: which way and how hard (#445)

The owner: "Let's add some animations for the direction and force of impact for checks. Like if it barely doesnt kill you it
sends you flying. It would be fun to see barbarian yeet someone". Numbers are Claude's.

- **One place floors a skater**: `Match._floor(o, n, secs, by, force)`, for the body check, the arrow, the smite and
  the blast (the dragon's breath too until #508: it staggers now): DOWN for `secs`, `down_dir` the way of the hit, `hit_force` how hard, whatever he was winding up
  stopped.
- **How hard** (`Skater.hit_force`, 0..1): a check's is how near its score was to a kill (`Match.near_kill`: 0 at
  `KNOCKDOWN` 11, 1 at `EXPLODE_AT` 20), the Barbarian's 1.5 times that (`YEET`, at most 1). An arrow 0.3, a smite 1 at
  the edge of its killing circle down to 0 at its rim, a blast 0.8.
- **The flight** (`Skater.air_time`, `air_h`, `flying`): from `FLY_FROM` 0.25 on he leaves the ice, 0.3 to 0.75 s and 0.15
  to 1.7 m up by the force, never more than 62% of his time down. It is inside the DOWN he already had: the time out of
  play, the push along the ice, the boards and that nobody can hit him are as before, so the balance is too.
- **Drawn** (`scripts/view/hit_react.gd`, `HitReact`), in code over every look's own fall and getup clips. Floored, the
  body turns so its head goes the way of the hit: on his front if struck from behind (`PRONE`), else on his back, off his
  side onto it, and once he's down his legs sink onto the ice. The top hand stays on the stick, and nothing goes through
  the ice or the boards. Beheaded and exploded look as before.
- **Sent flying, a ragdoll** (#455, the owner: "make the 'goes flying' do ragdoll physics instead of a set spin";
  `scripts/view/ragdoll.gd`): 18 points for his joints with his own bone lengths, thrown from the pose he was hit in, spinning
  4 to 12 rad/s by the force. How it twists comes from who he is and which way and how hard he was hit, so no two throws look
  alike. His middle stays on the sim's flight and slide, mostly within 20 cm of its spot; boards, glass and nets stop
  him; he lies flat by 0.42 s after landing and gets up from the way he lies, the shortest way round. The stick stays in his
  top hand. It is only drawn: nothing in the sim or in what is sent knows of it. It runs in steps of 1/120 s on
  `Skater.state_t` from the start of the fall, with no random numbers, so a client, a replay, slow motion and one who joins
  half way see the same fall (one who joins half way through a fall against the boards or a net may see him land another
  way: where he was hit is only worked back from where he is now). Hit in the middle of a move, or floored again while he
  gets up, he goes over to the fall from how he was drawn, over 0.12 s.
- **Down when his side scores** (#455): a teammate of the scorer who is down finishes the fall, gets up and then cheers. The
  scorer himself cheers at once; if he was down the ragdoll lets go over 0.2 s.
- **Staggered** (a stumble, a knock-back; `Skater.rock`): the back bends away from the hit, the head follows late, one
  skate steps out to catch him, then the other (#505), and the stick goes with both hands. A whiffed one-timer, with no hit behind it, still wobbles.
- **On the ice** (`SkateTracks._slide`): three puffs of snow where a thrown skater lands and the wide smear of his slide.
- **Heard and felt**: the check's crack is up to 3 dB louder and deeper by the force; a thrown skater's thud comes as he
  lands, with a scrape; the crowd gasps from 0.7. The pads: "Rumble and cues". The HUD says SENT FLYING! from 0.6, YEET!
  if the Barbarian did it.
- Online version 62: `hit_force` is a skater field, so it rides the snapshots; the `check` event has `throw` and `air`.
- **Checks and pictures.** sim_tests' `_floored`, skater_check's `HITS` and `FALLS` lines (150 throws each for nine looks; only
  those with `--falls`), sound_check. `tools/skaters/hit_shot.gd`
  plays a real check and exports it moment by moment (its header has the flags).

## The Riftweaver's slingshot (#460)

The owner: "I want the puck to curve when it passes near him like it's slingshotting off his gravitational orbit." The rule
as played is on his page (`docs/classes/riftweaver.md`); this is how it works.

- **The bend** (`Riftweaver.bend`): each sub-step of the puck's flight (`Puck.glide`), for each well in `Puck.wells`, set
  every tick by `Riftweaver.tick`. Without a Riftweaver on the ice that list is empty and nothing at all changes. The turn
  is per metre travelled and stops exactly abreast of him, so it doesn't depend on how the steps fall.
- **The promise to the crosshair**: the puck goes exactly where the crosshair is, so a shot is solved as it leaves
  (`Riftweaver.let_go`, `solve`). First its straight flight to the crosshair's point (`Match.aim_pt`); if that passes no
  well, it flies straight. Else straight at it the bend carries it past to one side, and `SOLVE_OFF` the other way to the other:
  between the two is the way round, found roughly, then in the puck's own steps to 3 mm, its height too. The last word is a
  whole flight with posts and boards: more than 2.5 cm off, and it flies straight instead.
- **It follows him** (`Riftweaver._follow`): a shot takes 0.3 to 0.8 s, and he has skated 1.5 m (median, up to 4) by the time
  it goes by, so round the spot he left it would swing round empty ice. Each tick the well goes to where he is now (at most
  `FOLLOW` 0.4 m), and the puck is steered by what that changes, at most `FOLLOW_TURN`. When that isn't enough (he skates
  across its line) the well waits: the way it is on still lands. 346 random shots past one or two moving or blinking ones
  in the real Match: the worst landed 1.3 cm off.
- **The lock** (`Puck.rift_lock`): the wells it was solved round, whose they are and where it is bound, till anything touches it
  (`flight_t` starts again) or it hits the boards or a post. Then it is a loose puck and bends round where they are.
- **The goalie** (`Goalie.guided_path`, `curve_off`) reads it as he reads the Cleric's guided shot, by the way it will really go;
  `Puck.would_score` flies the bent way for the on-target count.
- **Sent online**: one new puck field, `rift_turn` (how far it has turned so far, for the trail), and two events, `warp` and
  `sling`. The solve stays with the host.
- **Checks**: `_rift_pass`, `_rift_shots` and `_rift_mate` in `tests/class_kit_tests.gd`.

## Graphics options (#549)

The ticket: "Graphics options: quality, resolution, frame cap, V-sync". Settings' VIDEO page; `scripts/graphics.gd` does it.

| | Low | Medium | High |
|---|---|---|---|
| Edges | the cheap filter (FXAA) | 2 samples a pixel | 4 samples, as before |
| The arena's cast shadows | none (the soft spots under skaters and puck stay) | a map of 2048 px, plainer edge | 4096 px, as before |
| Glow round lamps, fires, spells | no | yes | yes |
| Moving, modelled fans | none | half | all |
| Flakes off the skates, in the blizzard | 40% | 70% | all |

- **3D resolution** draws the 3D picture at 50 to 100% of the window and sharpens it up (FSR 1); words and menus stay sharp.
- **Frame limit** none, or 30 to 240 a second. The sim runs in 60 steps a second whatever the picture does.
- **Window size** is for the window; full screen is always the screen's own. A size larger than the screen is cut to fit.
- **Nobody's game changes by updating**: a PC starts on High, 100%, no limit, V-sync on, which is what the game did before. A
  Steam Deck starts on Medium with a limit of 60 (Claude's picks: a small chip, and a battery).
- What is left out, on purpose: a switch for each effect (three levels are easier to choose from), and an "Ultra".
- How fast each is can't be measured headless: `tools/options_check.gd` checks what is drawn, not the milliseconds.

![The VIDEO page](ui/settings_video_1280x800.png)

## Buttons of one's own (#550)

The ticket: "Button remapping for keyboard and controller". Settings, BUTTONS. The tables under "Controls" are the usual ones.

- **Each device has its own**: the keyboard and mouse, gamepad 1, gamepad 2. Two people on one PC change theirs apart. A
  gamepad is known by its number, not by who holds it.
- **A clash is a swap**: Sprint on X gives the stick check Sprint's old RT. The line under the buttons says what moved. So no action
  is ever without a button and no two that can be used at once share one. The keyboard has a second place for each action; a
  button that is another action's only one can't go there (it would leave that action with none).
- **Shared as before**: a skater's and a goalie's buttons, a match's scoreboard and practice's puck back. A swap carries on into
  whatever else it touches, a goalie's buttons too.
- **Fixed**: pause (Esc, Start), every menu and join screen button, F1, F11, both sticks, the mouse's aim, a gamepad's saves in goal
  (the right stick; LT + RT follow Clear and Sprint). That is why the menus can't be broken: they never read a changed button.
- **Calling it off**: Esc, Start, or 8 seconds without a press.
- **The triggers** can be anything and anything can be Shoot. The shot's meter fills by the time it is held, not by how far a trigger
  is pulled, so it is the same from a button. Precision's slower aim follows Shoot.
- **Every prompt names the person's own**: practice's columns, the crosshair's icons, the faceoff, the tutorial, the drills, the
  compendium, the class lines, the pause card (the keyboard's, and the gamepad in use). A letter key goes by what is printed there on
  this PC's keyboard.
- Picking a button for the gamepad's puck cam turns "Puck cam on L3" (#109) on. Settings' DEFAULTS leaves the buttons alone.

![The buttons of a gamepad after a swap](ui/buttons_swap_1280x800.png)

## Fewer than three a side (#563)

A tournament of players can go without bots, so a side can be one, two or three skaters, and a player who drops out isn't replaced.
`Match.sit_out(id, out)` takes a skater off the ice or lets it back on, before the first faceoff or at any tick;
`Match.sits_out(id)` says which. The state is `Skater.sitting`, so snapshots, keyframes and replays carry it like any other field.

- Off the ice it stands on the bench behind its own end boards (`bench_spot`). A puck it carried is left loose with half
  its speed; what it was holding up ends (#301), and its smoke and arrow with it. It counts as `out_of_play`, and
  `team_skaters` leaves it out, so nobody passes to it, aims at it, hits it or marks it. Its waits stand still.
- The usual centre takes the faceoff, else the next in line; a lone skater is always on the dot. With two, the other stands
  in the back place, behind the draw, not out wide (Claude's pick). A centre who leaves during a faceoff is replaced on the dot.
- Back on (Claude's pick): during a faceoff's countdown, in its place at once; else at once by the boards at its own blue line,
  on the side away from the puck. Never offside there, and nobody waits minutes for a whistle.
- The others see no model, name tag, skate marks or (unless it had points) scoreboard row. On its own screen it gets the
  broadcast camera and no crosshair.
- Practice's bench (`Match.benched`, #268) is a separate thing and unchanged. The goalies never sit out.

## Finding a match (#553)

Sean, when the party's lobby was made: "When everyone ready up the start button will put your party into a queue where they find a match".

- **Today**: finding other players isn't open, since the game has no number of its own on Steam (it borrows Valve's test number, where
  strangers would be other people's experiments). UNRANKED's screen says so before START, and START plays at once: the party on one side, bots in
  every other place. RANKED says it isn't open and doesn't start. After the match the party is back in its lobby.
- **Who plays whom** (`MatchMaker`): two sides of three. A party is always whole and on one side; several may share a side. Full matches
  come first; otherwise whoever has waited longest gets the match with the most people. After 30 seconds (`FILL`) bots take the
  empty places. Other versions never meet, nor do blocked people, not even as opponents. The same parties give the same answer on every
  PC, in whatever order they are seen.
- **How they find each other** (`MatchSearch`): there is no server of ours. The leader's PC keeps a Steam lobby that searches find and friends
  don't see. It says only: game, mode, version, how many people, since when, their Steam ids. The biggest party hosts (the fewest
  people move). The others say they want it, the host says go, and only then does anybody move, all of a party together. Nobody presses
  anything: each PC brings its people, their class, hand and look along.
- **When it goes wrong**: whoever doesn't answer for 10 seconds is left out for a while. A host waits 25 seconds for the others and plays with
  the parties that are whole; the rest go home. Going home is always the same: the leader's PC opens the party again and its friends come back
  by themselves, for up to 40 seconds. If nobody left on purpose they look again, keeping the time they had waited.
- **B at any time**: looking, gathering or on the way. On the way the PC turns round as soon as it is in, so the rest of its party
  comes home too; whoever pressed it readies up again before the next try. After a minute at the most of looking there is a match with bots.
- **In the match**: the host's arena, ice, bots' level and faction count, as in any hosted match. The host's pause menu doesn't stop the others.
- **After it** every party goes back to its own lobby. BACK TO YOUR PARTY at the final score goes there sooner. If the host leaves in the middle, the match is
  over (as in any online match) and the others are back in their lobby.
- **Not there**: skill (nobody is rated), who was played before, a match somebody can come into late, a choice of region (Steam's own
  distance: nearby first, after 15 seconds farther). Whoever the leader has blocked, or
  removed from the party (#551), is never matched with it. Their friends' lists stay on the friends' PCs: one who blocked the host turns the
  party round on the way; for anybody else they blocked there is PLAYERS' "YOU BLOCKED THEM" once they are in.
- **When we have our own number** (docs/launch/steam-id.md): changing `SteamLink.APP_ID` opens it. Before a release with it: two PCs with two
  Steam accounts, then four, as in docs/launch/test-round.md. Nothing of it has run on the real Steam yet, only on a stand-in.

## A tournament between people (#563)

Sean: "I want to add a new play mode where players can set up their own tournaments with no bots. They should be able to select number of
teams and invite teams of players to set it up." Everything below that he didn't say is Claude's pick, to be overruled.

- **The hall.** Whoever opens it picks 2 to 8 teams and 1, 2 or 3 players a team. Each team has a lord's name and crest. INVITE opens it to
  friends, through Steam or with an address, as everywhere else. Whoever comes in gets a seat in the team with the fewest people and can take any
  other free one; several people on one PC each take one with their own device. START needs somebody on every team. A team with free seats
  may start: it plays with fewer, and the screen says so.
- **The bracket** is drawn by lot: 2, 4 or 8 places. With 3, 5, 6 or 7 teams some go through the first round without a match, never two of them
  against each other. One loss and out.
- **The matches** are played one after the other on the PC that set it up, as any match it hosts (its arena, ice and rules). Whoever isn't in
  it watches it live. Between matches everybody can change class. The host starts each.
- **Bots (#566, Sean: "I want to be able to set bots for the tournament mode")** are the host's pick, none at first. "Bots on free seats"
  steps None, Easy, Normal, Hard, Expert: with a level every free seat has a bot, all of that level, no class twice on a team. Q / E
  (LB / RB) on a free seat, or its arrows, set that one's: each class, or nobody; the first one set so comes alone, at the Settings
  level. Whoever takes a seat has it instead of its bot, and the bot is back when they leave. With bots on, one stands in for a person whose PC is
  gone, as their class. A match between bots alone is there to watch, or SKIP gives it a score by lot (a win by 1 to 3, both teams alike).
  `Cup.bots` (the level, 0 none), `Cup.fill` (the classes), `Cup.bot_at`, `CupRun.bot_on`; both go to the other PCs with the Cup.
- **Without bots** a free seat is a skater less, in the faceoffs too. The goalies are the AI's, as in every match where nobody
  takes the goal.
- **Somebody drops out**: their skater leaves the ice, and is back as soon as their PC is (it tries by itself for a while, as after any
  drop). A team with nobody left gives the match up after 30 seconds; one with nobody there when its match is due gives that up too. While
  somebody is in their pause menu their skater stands still. If the host leaves, it is over for everybody.
- **The size of it**: up to 23 other PCs (8 teams of 3; 5 in any other game). Tried with three at once on one PC; how the host's line does with
  many more nobody has tried.
- **Not there**: matches side by side, a lost tournament picked up again after the host's game closed, seeding, names and crests of one's own,
  people in goal.
