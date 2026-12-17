# The ceiling: how far above the bots can one player be? (#335)

17 Dec. One skater of three is played by a program that uses the pad as a person does: it points the camera, really holds LT
and A, passes with the stick. Its two teammates and all three opponents are today's bots (Expert).
Barbarian, Ranger and Rogue on both sides, whole matches on seeds no training had seen. Brackets are 95% ranges.

**Measured against the bots of that morning**: before pucks bounced off bodies (#338) and before bots had to see the puck and turn to
one-time it (#342, #343). Checked again by someone else on 12 fresh matches: the perfect player won 9, +3.2 goals a match.

## The short answer

| the one player | matches | won | goals a match, for and against | difference |
|---|---|---|---|---|
| a bot in the same place | - | 50% | 3.0 and 3.0 | 0 |
| **perfect**: acts at once, aims exactly | 24 | **88%** (21) | 5.4 and 2.3 | **+3.1** [+2.0, +4.2] |
| **human limits**: 0.25 s late, aim 1 degree off | 33 | 45% (15) | 3.2 and 3.5 | -0.3 [-1.2, +0.6] |
| ... a person's aim, but acts at once | 9 | 78% (7) | 4.3 and 2.4 | +1.9 [-0.4, +4.1] |
| ... 0.25 s late, but exact aim | 9 | 44% (4) | 4.7 and 4.3 | +0.3 [-2.2, +2.8] |

- There is a lot of room above the bots: with the same two teammates, one skater turns an even match into 5-2.
- With a person's limits the same thinking came out **about level** with the bots. That is what this player managed, not
  the best a person can do: a good person reads plays earlier than it does.
- **Being late seems to cost more than a shaky aim** (the last two rows), but 9 matches each can't settle it.
- It is not a learned player. **Training stalled** (below). What works is looking ahead: four times a second, with the
  puck, it tries about 14 plans in copies of the match, 1.4 s on, and takes the best one. A small trained network
  only judges how good the end of each copy looks.

By class, perfect (6 matches each): Ranger +6.0 [+4.7, +7.2], Barbarian +2.2 [+0.7, +3.5], Rogue +1.7 [-0.8, +4.3].
With human limits (11 each) all three are within the noise of 0: Ranger 0.0, Rogue +0.1, Barbarian -1.0 [-2.7, +0.7].

## What it does differently

Perfect (18 matches) beside the bots (16 matches, 96 skaters):

| | bots | perfect |
|---|---|---|
| shots a match | 3.8 | 6.1 |
| shots that score | 26% | 45% |
| ... when the goalie isn't set | 36% | 68% |
| ... with the goalie set | 19% | 31% |
| passes that go to the other team | 31% | 14% |
| passes a match | 8.1 | 6.6 |
| dangles a match | 0.8 | 3.9 |

It holds the puck about as long as the bots do (about half a second, median) and skates in much the same places. The
difference is what it does in that time.

1. **It moves the puck before it shoots or passes.** When the bot would pass, it passed 8% of the time and kept skating 63% of
   the time. When the bot would shoot, it shot straight away 16% of the time and wound up, or moved first, 60%.
2. **It shoots when the goalie is moving, not when there is a lane.** Same spots, twice the goals from inside 9 m
   (64% against 34%).
3. **It carries through space**: 43% of its choices are another way to skate, mostly up the lanes, into the slot or back out
   to open ice.

### What each habit is worth

Each time it chose something other than the bot's choice, both were tried again on fresh copies. Goals, over the bot's choice
(perfect, 18 matches):

| habit | each time | times a match |
|---|---|---|
| winding up first, then shooting | +0.36 [+0.23, +0.49] | 1.8 |
| shooting now | +0.24 [+0.14, +0.33] | 3.3 |
| **another way to carry it, all together** | +0.12 | **23** |
| a deke | +0.11 [+0.07, +0.15] | 4.4 |
| a pass the bot didn't see | +0.10 [+0.08, +0.12] | 6.2 |
| a dangle | +0.09 [+0.05, +0.13] | 4.0 |

Best single choice: **the moment of the shot**. Worth most over a match: **how it carries the puck**, because there are so many of
those. These are estimates by the same judge that picks, and they don't add up to the real difference (they sum to
+6, twice the real one). Use the order, not the decimals. Whole matches with one habit switched off were not played.

### Face-offs

Pressing X the instant the puck lands won the Ranger every draw (13 a match, 0 lost), which no person can do. Draws alone, with the bot's
own choices everywhere else: +1.2 goals a match [-0.3, +2.5] (20 matches each way). So perhaps a goal of the Ranger's +6 is this.

## Is there a cheap trick that always wins?

None found. Hand-built habits, perfect hands, the bot's choices otherwise:

| habit | matches | won | difference |
|---|---|---|---|
| (the bot's own choices) | 51 | 49% | 0.0 [-0.5, +0.6] |
| carry it in yourself and shoot | 38 | 58% | +0.4 [-0.3, +1.0] |
| get ahead, then never shoot, keep it away | 18 | 67% | +0.6 [-0.2, +1.4] |
| Ranger: only the rocket from 20-27 m | 12 | 67% | +0.7 [-0.3, +1.7] |
| keep the puck, hardly pass | 39 | 41% | -0.2 [-0.9, +0.4] |
| chase bodies, not the puck | 36 | 36% | -0.7 [-1.4, 0.0] |
| wait at the far post for the pass | 38 | 29% | **-1.2** [-2.0, -0.5] |

**One to watch: the Ranger's rocket from far out.** From over 18 m the perfect Ranger scored 17 of 32, nearly always past a
set goalie. The bots' Ranger gets 10 of 37 with it, the hand-built version 8 of 30. The quick *snap* with the rocket armed
went in 8 times of 9 from 20-23 m; the bots never use it. With human limits: 2 of 12. Few shots, and picked by a player that could
see they would go in, so test it on its own before changing anything.

## Training stalled, honestly

- Learning by trial (policy gradient, three runs of about 360 matches) never beat the bots: the best of it lost by about 1 goal
  a match.
- Learning from 407,000 recorded steps, held close to the bot's habits, got level with them, no better.
- Why: goals are rare, and what comes of one choice drowns in the noise. The network explains 8% of what happens next. One
  thing is clear from it: **nearly every random change to what a bot does makes it worse.** The bots' rules are decent;
  what they lack is looking at what comes next.

## What this means for harder bots

Brains, not aim: a person's aim with quick decisions still looked ahead of the bots (9 matches, so not certain). These are ideas from what the player did.
None has been tried in `bot.gd`. In the order I would try them:

1. **Look one second ahead before letting go of the puck.** Compare "pass now", "shoot now" and "skate 0.4 s that way first" by where the
   goalie, the nearest defender and the receiver will be. Simple rules will do; it needn't copy the match.
2. **Shoot at the moment, not at the lane.** Raise the bar for shooting at a set goalie; lower it while he is sliding across. If he's set, carry
   across or wind up and move him first.
3. **Pass less, lose fewer.** A third of the bots' passes go to the other team. Keep it unless the receiver gets there
   clearly first. This is already in the plan in `docs/BOTS.md`; the ceiling player says the same.
4. **Dangle and deke to make the lane**, not only to escape a check.
5. **Levels by reaction and by how far they look**, not by aim. Reaction is the strong dial: 0.25 s seems to take this player from
   far ahead to level. Easy late and acting on what it sees, Hard quicker and looking a second ahead, all with human hands.
6. **So measure after each step.** Giving the bots human reactions (the plan in `docs/BOTS.md`) will make them weaker, perhaps
   by more than looking ahead wins back.

## What to trust

- Small samples: the perfect player's lead is certain, its size is not. Differences between classes are only clear for the Ranger.
- It knows exactly how these bots think, since it plays them out in its copies. Against people, or the new bots, it would be worse.
- It looks 1.4 s ahead, so it can't find slow plans, and without the puck it plays as the bot does. The real ceiling is higher.
- The human player's first 4 matches were lost badly (-5.0) and are left out: it aimed so close to the posts that a degree of wobble missed.
  It then aimed further in. Halfway through (after 18 of the 33) it also learned to plan from where things will be 0.25 s on; no clear change.
- Not tried here: the other five classes, three such players together (one match of it: below), checks and abilities without the puck.

## Two perfect teams (#349)

Both sides three such players sharing their plans (`tools/zone_play.gd`'s crew), perfect eyes and hands, the game's own goalies. They
judge by goals for and against over the whole rink. One match, to watch in the game (WATCH A MATCH), so a taste, not a measurement:

| each side, in 3 minutes | two perfect teams (1 match, 10-4) | two Expert teams (12 matches) |
|---|---|---|
| goals | 7.0 | 2.4 |
| shots | 19.5 | 12.4 |
| one-timers (goals from them) | 4.5 (4.5) | 0.8 (0.3) |
| passes (that got there) | 27.5 (17.5) | 12.3 (8.5) |
| body checks | 27.0 | 10.0 |
| dangles | 12.0 | 2.4 |
| steals | 8.0 | 4.7 |
| saves | 7.5 | 8.7 |

- They forecheck, fall back and clear like a team: without the puck mostly "chase it", "goal side of him", "back to our net" and
  a body check. The longest anybody held the puck was 4.1 s.
- **Each side expects bots.** In its head the other three play on as Expert bots, so it doesn't foresee what the other crew
  does. That is probably part of why goals come so easily (not tested); sides that could read each other might defend better.

`tools/perfect_match.gd` (its header has the switches); four processes share the work and the match comes out the same as with one.

## Do it again

`python tools/ceiling_play.py eval --dir=RUN --n=6 --arms=perfect,human,hands` (2 to 5 minutes of one core a match). One match:
`tools/ceiling_play.gd -- --demo`. The judge is `tools/ceiling_play.bin`.
