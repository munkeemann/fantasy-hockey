# The bots: what's wrong, and the plan to make them fun (#331)

The owner, 16 Dec: "if you were a game designer creating a solo game, how would you train them and calibrate them to be
fun? sometimes it feels like they make boneheaded decisions or get stuck. sometimes they hit a crazy shot with perfect
accuracy."

All six steps of the plan are in (#333, 17 Dec; the owner: "actually do all of those"). What changed and what it did to the
numbers comes first; the diagnosis and the plan it came from are below. The code is `scripts/sim/bot_mind.gd` (`BotMind`),
its numbers at the top.

## What changed (17 Dec)

- **Hands**: a bot's shot strays, more when pressed, across the body, off a pass, at speed or with the puck just received.
- **A wind-up**: the stick goes back and the body turns to the net 0.14-0.22 s before a snap, 0.3-0.38 s before a wrist
  shot. You can read it, block it, hit him.
- **Passes** are checked against every opponent's way to the puck's path for as long as it slides, and led by its real travel time.
  A carrier nobody forces keeps the puck, looks for 0.7 s, then gives it to a clearly better placed mate.
- **Nobody waits for you**: a puck or a carrier you leave alone for 0.35 s is the next bot's.
- **Eyes**: a puck changing hands is noticed after 0.18 s (Expert) to 0.4 s (Easy); until then he goes on as he was.
- **A mind made up**: whoever is going for a loose puck or on the carrier keeps the job unless a mate is clearly nearer.
- **Dekes work**: an opponent in front of you goes the wrong way for 0.38 s, 30% of the time (Expert) to 70% (Easy).
- **Teammates look for you first** when they pass.
- **Levels and stars** are reaction, risky passes, falling for dekes, and how often a check or Y comes; the aim's old 5-point
  steps stay on top. Nothing looks at the score to help or hold back anyone.
- **Habits**: the Barbarian goes for hits others wouldn't, the Ranger shoots from up to 18 m, the Rogue hangs on to the
  puck, the Sorcerer and the Cleric give it up early, the Paladin stays home, the Druid is first to a loose puck.
  Since #481 the Cleric carries the puck to a spot for her guided shot, and shoots it when the curve beats a plain shot
  (`ClericBot`; `docs/classes/cleric.md`, "How bots use it").

The usual line-up, 10 games on seed 100 a level (about 300 shots each):

| | before (Expert) | Expert | Hard | Normal | Easy | aim (Expert) |
|---|---|---|---|---|---|---|
| on target | 98% | 85% | 84% | 77% | 78% | about 85% |
| ... pressed / free | 97 / 98% | 81 / 86% | 84 / 85% | 84 / 78% | 71 / 83% | 72 / 90% |
| one-timers scored | 50% | 33% | 37% | 21% | 39% | 25-30% |
| over 60 degrees across the body | 22% | 8% | 6% | 6% | 8% | under 5% |
| puck kept, median | 0.65 s | 1.2 s | 1.1 s | 1.0 s | 1.0 s | 1.2-1.5 s |
| passes given away | 21% | 12% | 18% | 24% | 27% | 10-12% |
| ... over 15 m | 37% | 16% | 24% | 43% | 43% | 20% |

Pressed shots and one-timers are 31-76 a level, so those rows jump about. Goals 6.8 a game and save % 70.5 (seed 3, 6 games) are where
they were, so the goalies are unchanged. One level against another (`--versus=`, 24 games each, seed 500): Expert beat Hard 16-8, Hard
beat Normal 17-6, Expert beat Easy 15-8 by 1.5 goals a game; Normal and Easy came out level (12-11).

Since then (#342, #343, 17 Dec) they also have to see a puck and turn to the net to one-time it, and need a moment to find their own rebound:
`docs/DESIGN.md`, "Rebounds and one-timers". The one-timers row above is from before that. Since #348 they time
them as well (`BotMind.LEVELS` "timing") and whiff some: "The one-timer's timing" there.

Not done: bots still start too many hockey stops standing in front of the net (about 160 a minute of that job) and near the blue
line (Sean's ticket 324). Whether it is more fun only people playing can say.

## Zone play and the rush (#360, 17 Dec)

The owner (#346): "Very little scoring once you establish offensive control, most scoring comes from breakaway. I want more
passing and shooting in the offensive zone." The plan came from `docs/ceiling/zone.md`: perfect players pass inward to a
man in front who hits it first time; the bots passed back out to the point, and their last man back was beaten outside
his zone with nobody behind him. Two halves, built side by side and merged (`scripts/sim/bot.gd`, each with its own block
of numbers at the top).

**Offence** (in the zone):
- The mate a pass is for skates onto its line to meet it (`_meet_pass`), and a pass leads only a mate who is skating.
- The point is a safety, not a target: a pressed carrier passes back to it only when nothing else is on, and never leads
  it out over the line. Mates from 3 m count as a pass (4 m before: the man in front was never fed).
- Mates near the net stand turned to it, open to the puck (`_ready_stance`); the stick goes back only once a pass comes.
  While a mate's shot is on its way the man in front squares up to the net (`_net_front`), so a rebound off either pad
  is in his view: opened up, one on his blind side took him 22 ticks longer to put back (sim_tests' #292 cases).
- A feed to that man (`_feed`) is priced by how far round it turns the goalie, how open he is, how near the net, and his
  eyes for a one-timer (the Monk first). Bots try it before the usual pass, and from behind the net. Only from where he
  can see it as he faces the net: the passer within 83 degrees of his way to it (`FEED_SEES`).
- A one-timer only on a puck coming from within `BotMind.SEES` (100 degrees, the Monk's eyes wider) of the way he
  faces (`BotMind.can_one_time`): #343 asked that he see it; before, a bot turned to the net still one-timed a pass
  from behind his shoulder. This holds for every bot one-timer, not only feeds.
- A set goalie is moved first: from 5.5 m to shooting range with time, the carrier goes across the slot before he shoots
  (`_move_goalie`; a person in goal counts as set while lined up with the puck and still).
- Passes are judged with the goalie in them again (sliding at 4 m/s), the last 1.4 m aside (`BotMind.PASS_END`).
- Tried and taken out: a carrier stopping or turning along their blue line rather than skating out over it
  (`_keep_in_zone`); with it and without, zone_play's carries out were the same (45 / 41 of 400), and it braked at the line.

**Defence** (against the rush):
- At our blue line the presser steps up on a carrier wide of the dots (`_step_up`).
- Tried and taken out: the last man giving ground in time (`_give_ground`: 4 m plus 1 s of the closing speed, straight
  back, no lunge). The review found the rush deadlier with it; measured (selfplay, 28 games, seed 100) it let in 116 rush
  goals against 94 without it. `_step_up` stayed: 94 with it, 99 without.
- The backcheck (`_backcheck`): the defender behind the rush sprints back to 4 m goal side of the attacker nearest our
  net other than the carrier (`_mark_of`). Not when there is no last man back (the Ranger's rocket ready out wide, #209):
  then the second man takes the carrier's shooting lane first, as before.
- Slower levels read the backcheck later (react). None of it runs in practice drills.
- Containing a carrier (#412, `_contain`): the presser of a carrier coming into our zone keeps a gap on his inside,
  between him and our net, backwards where he can, and angles a wide one into the boards; he closes once the carrier
  is at the boards, slows or nears the net, and steps up on one coming straight at him (the deke's chance).
  `docs/DESIGN.md`, "The deke", has the numbers. Not in practice drills either.

**Numbers**, 18 Dec, after the review's fixes and with master's #356 and Sean's round (#363, #364, #365, #370, #324)
merged in; master the same day in brackets. `zone_play --arm=expert,hard --n=200` (Expert or Hard attackers v Hard defenders):

| | Expert | Hard | aim (Expert) |
|---|---|---|---|
| goals | 12% (10%) | 15% (10%) | 25-30% |
| passes caught | 74% (43%) | 70% (42%) | 75%+ |
| passes picked off | 13% (8%) | 20% (16%) | |
| one-timers / feeds a mate in front took | 2 / 17 | 1 / 23 | 0.2 a start |
| own pass / carry out over the line | 8.5% / 12.5% (31% / 10.5%) | 7.5% / 11% (30.5% / 14%) | under 8% together |
| goals off a feed, pass or shot | 46% | 30% | 50%+ |

Whole matches, `selfplay --games=20 --seed=100`:

| | master | #360 |
|---|---|---|
| goals a game | 5.8 | 6.0 |
| save % | 67.0 | 71.7 |
| "breakaway" goals (GOAL KINDS) | 61% | 57% |
| "pass" goals | 18% | 25% |
| goals off a rush / in the zone (RUSH OR ZONE) | 79% / 7% | 74% / 8% |
| one-timers met a game (ONE-TIMERS TIMED) | 1.5 | 2.4 |
| settled possessions a game, ending in a goal | 2.9, 14% | 3.0, 16% |
| possessions in their end ending out of it | 9% | 6% |

- Passing in the zone is the clear gain: 74% of passes caught (43%), the pass out over their blue line nearly gone, more
  pass and one-timer goals. Zone goals are up only a little and still far from the plan's 25-30%.
- Hard attackers scored more than Expert in this run (15% v 12%, inside each other's ranges at 200 attempts): the new moves
  are the same at every level, so zone play no longer tells the levels apart.
- Save % is 71.7 against master's 67.0 on the same seed: master's round (the 0.2 s goalie, faster shots) set the level.

# The diagnosis and the plan (16 Dec)

## What was measured (16 Dec)

People: the play logs of 15 and 16 Dec, 17 matches with a person in them, 37 minutes of play; 83 shots by people, 212 by bots
(14 matches on Expert, 3 from before there were levels). Bots alone: `tools/bot_probe.gd`, 6 games each of four line-ups on seeds 40
and 80, Expert. A small sample for the people's side: good for the size of a gap, not for a decimal.

| | people | bots |
|---|---|---|
| shots on target | 80% | 98% |
| ... with an opponent within 2 m | 71% (24 shots) | 97% (38) |
| ... with nobody within 4 m | 87% (31) | 98% (93) |
| shots scored | 18% | 27% |
| puck kept, median | 2.0 s | 0.75 s |
| passes given to the other team | 5% (4 of 83) | 21% (105 of 501) |

Bots alone (551 shots, seed 40):
- about 9 in 10 shots cross the goal line within 40 cm of a post;
- 43% leave within 0.3 s of getting the puck; 22% leave more than 60 degrees off the way the body faces; the 13% that
  leave more than 90 degrees off are still 92% on target, and 23% score;
- one-timers: 99% on target, half of them score;
- passes over 15 m (seed 80): 37% go to the other team; shorter ones 16%.
- The man at the point starts a hockey stop about 340 times a minute, the one in front of the net about 150-215.
- Who chases a loose puck flips to another bot and back within a second about 15 times a minute.
- Pushing into something and not moving: under 0.2 s a minute. So "stuck" is hardly ever that.

## Why

- **Hands.** `Bot._shot_spot` picks the corner the goalie leaves open and misses by 4 cm + 1.1 cm a metre at most. Pressure,
  speed, balance, a puck just received or a shot across the body change nothing. The full-power wrist shot leaves on the
  tick it is chosen; a person holds LT for it.
- **Eyes.** A bot reads the whole rink as it is now, 60 times a second. Others' sticks react the tick the puck changes hands.
- **No memory.** Every tick is decided afresh, so jobs, the way round a defender and stop / go flip back and forth.
- **Passing.** A lane is clear if nobody is near it now and in 0.3 s. A long pass is in the air for a second.
- **Waiting for a person.** A teammate's job goes to the quickest skater, people included. If that's you and you don't go,
  nobody does: 27 times of a second or more in the 17 matches.
- **The levels.** Hard, Normal and Easy only blur the aim. Easy still reacts at once, and its shots under pressure were 95% on target
  (19 shots). The tournament's 4 and 5 star teams go the wrong way: their miss is cut to 60% and 25%.

## The plan

Not machine learning: a trained bot learns to win, not to be fun to play, and finds odd exploits. The bots stay rules;
people's play logs are what they are calibrated to.

1. **Human hands.** The miss grows with pressure, speed, distance, a shot across the body and a puck just received, and a
   big share of it is wide or at the goalie's chest. Set up and unpressured they are still dangerous. A bot turns to the
   net and winds up 0.2-0.35 s, so it can be read, blocked and hit.
2. **No silly passes, nobody waiting.** A pass is judged by whether an opponent can get to it before the receiver. The
   carrier keeps it when nobody is on him. A bot goes for a puck a person leaves. Holding a spot is a glide, not a stop a tick.
3. **Human eyes and a mind made up.** 0.2-0.3 s before a turnover or a pass is noticed; a job or a move is kept for half a
   second or more unless something big happens.
4. **Teammates are not opponents.** Teammates look for you first, give you the puck back, cover when you go up. Opponents
   make mistakes you can see and use: a defender bites on a deke, a tired one is slow back.
5. **Levels and stars that change the head, not the hand.** Level = reaction, how good a choice, how hard the
   pressing, how well they play together. The best team is quick and plays together; it doesn't have laser hands.
   No secret rubber-banding: the tournament has odds and gold on the result.
6. **Characters.** Each class a habit you learn to read: the Barbarian hits too often, the Ranger shoots from far, the Rogue
   holds the puck too long.

## Targets, read off the probe and the logs

| | now | aim |
|---|---|---|
| on target, all / pressed / free (Expert) | 98 / 97 / 98% | about 85 / 72 / 90% |
| one-timers scored | 50% | 25-30% |
| shots more than 60 degrees across the body | 22% | under 5% |
| puck kept, median | 0.65 s | 1.2-1.5 s |
| passes given away / over 15 m | 21 / 37% | 10-12 / 20% |
| hockey stops at the point, a minute | 340 | under 10 |
| reaction to a turnover | 0 s | 0.2-0.3 s |
| a loose puck left to a person who isn't going, longest | 3.2 s | 0.5 s |

After each step: the probe, then people play. The goalies may need to be a little weaker once bots miss more.

## Feeding the person (#396, 18 Dec)

The owner: "Teammate bots that feed the human; raise human puck time toward 20%". In the play logs (45 matches with one
person and two bot mates, 12-17 Dec) the person had the puck 15.1% of play (51% of their team's puck time: a person holds
it longer, 2.4 s a carry) but caught only 12% of their bot mates' passes (53 of 447), where a third man gets half. In 37%
of the bot mates' carries the person was open (nobody within 3 m), 3-28 m away and not far back at some point.

`Bot._person_pass`: a bot carrier with the puck `PERSON_LOOK` s (times its hold habit) gives it, `PERSON_CHANCE` a tick, to
a person mate who is open (`PERSON_OPEN` m), no more than `PERSON_BACK` m back, with a lane that has time to spare
(`BotMind.pass_ok`, not forced), and is placed as well as the carrier (with `PASS_PERSON`) or skating for the net at
`PERSON_RUN` m/s. Shots come first, as before. With no person on the team nothing of it runs and `m.rng` is not drawn:
selfplay `--games=6 --seed=3` prints the same, line for line.

selfplay `--person=N` makes skater N a stand-in person (a bot's play). `--mixed --games=8 --seed=3 --person=1`:

| | before | after |
|---|---|---|
| the stand-in's time with the puck, of play | 9.3% | 13.4% |
| ... of its team's puck time | 33% | 44% |
| its bot mates' passes it caught | 50% (60 of 120) | 62% (88 of 143) |
| its team's goals / shots (8 games) | 19 / 67 | 22 / 93 |

About 3.5 more passes a game to the person; at a person's 2.4 s a carry that is 8-9 s of 180, from 15% toward 20%. Read
the next play logs (`python tools/session_report.py`, time with the puck) to see it.
