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
