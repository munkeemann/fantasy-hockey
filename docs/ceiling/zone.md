# Scoring from the offensive zone: what do perfect players do that the bots don't? (#346)

17 Dec. The owner: "Very little scoring once you establish offensive control, most scoring comes from breakaway. I want more passing and
shooting in the offensive zone. How does a team's perfect players do this?"

**The test.** The attackers start with the puck, settled in the offensive zone, against three Hard bots and their goalie. It plays until
a goal, the whole puck out over the blue line, or a whistle (30 s at most; only one attempt of all got there). Ten set-ups, each mirrored. Barbarian, Ranger and Rogue on both
sides. Every arm plays the same starts. Brackets are 95% ranges.

## The short answer

| who attacks | attempts | goal | left the zone | covered |
|---|---|---|---|---|
| Expert bots | 400 | **13%** [10-16] | 76% | 11% |
| Hard bots | 400 | **11%** [8-14] | 79% | 11% |
| **perfect**: three players with one mind, no reaction time, exact aim | 60 | **90%** [80-95] | 8% | 2% |
| **human limits**: the same three, 0.25 s late, aim 1 degree off | 60 | **45%** [33-58] | 50% | 5% |

- **The zone isn't the problem; the bots' play in it is.** The same starts are worth 3 to 7 times as much.
- **The perfect team passes inward, to a man in front of the net who hits it first time.** The bots pass back out to the blue line.
- A shot straight at the goalie from where you stand is the weakest plan of all.

## How they score

| | Expert | Hard | perfect | human limits |
|---|---|---|---|---|
| goals | 50 | 44 | 54 | 27 |
| goals straight off a mate's pass, or his shot taken in front | 24% | 45% | **65%** | **81%** |
| feeds before the goal: none / 1 / 2 or more | 24 / 19 / 7 | 14 / 20 / 10 | 17 / 32 / 5 | 5 / 15 / 7 |
| goals hit first time | 4 (8%) | 1 (2%) | **36 (67%)** | **21 (78%)** |
| seconds to the goal, median | 3.2 | 3.8 | 1.6 | 4.8 |
| attempts with no shot at all | 49% | 52% | 0 | 37% |
| passes toward a man 12 m or more out | **86%** (250/291) | 78% (264/338) | 10% (4/41) | 16% (7/45) |
| passes that reach a mate | 63% | 60% | 83% | 62% |
| ... of those, across the middle | 10% (18/183) | 11% | 35% (12/34) | 54% (15/28) |
| shots at goal from under 5 m: how many, in | 84, 26% | 81, 30% | 37, all in | 28, 75% |
| ... goalie moving, in | 29% | 31% | 82% (47/57) | 71% (25/35) |
| ... goalie set, in | 13% | 11% | 41% (7/17) | 12% (2/17) |
| attempts in which the others got the puck | 58% | 58% | 15% | 65% |

"Feed": a pass a mate took, or a shot at the net a mate took before anyone stopped it. Shots taken that way don't count as shots at goal.

- **One feed, not a cycle.** Perfect goals come after one pass or none. With human limits it takes longer and more tries, and the goal is the same one.
- **They move the goalie first.** 87% of the perfect team's goals beat a goalie who wasn't set.
- **A shot from the blue line is a pass.** Of the perfect team's 19 shots from 12 m or more, 2 went straight in, and after 12 more a goal came within 2 s,
  put in by a man in front or off a rebound. For Expert it was 5 and 3 of 73.
- Goals by kind, perfect: one-timer 16, off a mate's shot 9, carried in and shot 8, rebound 8, feed from behind the net 6, class
  ability 3, straight from the point 2, other passes 2. The Barbarian, who waits in front, scored 33 of the 54.

**When nothing is open** (45 of the 60 attempts began so: the best plan's copies came out below 0.5 of a goal): they skate with it for a moment to pull a
defender or the goalie, then look again four times a second. Half had a good plan (0.8) within 0.7 s; 39 of the 45 scored. They rarely went back to the
point. With human limits it began so in 29, took 2.9 s, and they lost the puck on the way as often as the bots do.

### The plays, step by step (perfect team)

Left and right as the attackers see it. Read from the traces of these nine goals.

1. **Cross-ice, first time.** Barbarian on the right half wall, 12 m out. He passes through the middle at once; the Ranger waits on the left side of
   the slot with the stick ready and hits it first time while the goalie is still coming across. 1.2 s.
2. **Shot for the stick.** Ranger on the left wall near the blue line, 20 m out. Snaps it at the net; the Barbarian in front takes it 3 m out
   and puts it past the goalie. 0.9 s.
3. **Give and go.** Barbarian low on the right passes across to the Ranger on the left, who gives it straight back; the Barbarian's man has
   drifted after the puck, and he one-times it from 5 m. 1.4 s.
4. **Tic-tac-toe.** Rogue carries down from the point on the left, one man chasing, another stepping up to him. Pass to the Ranger in the high slot, who
   one-times it at the net, where the Barbarian at the goalie's other side one-times it again. 1.9 s.
5. **Behind the net and out the other side.** Ranger carries behind the net, the goalie follows post to post, the pass comes out to the Barbarian 1 m in front. 1.4 s.
6. **Out from the corner and back.** Rogue carries from behind the net up the left side, his man goes with him, he turns and passes across the
   crease: the Barbarian scores from 2 m. 1.9 s.
7. **Drive, then slip it.** Rogue skates off the left half wall at the net, two men close on him, he slides it to the Barbarian in the slot. 1.0 s.
8. **Wait for the rebound.** Barbarian walks across the top from the right, dangles past his man, shoots from 10 m; the save drops to the Rogue, already going to
   the far post, who hits it first time. 1.9 s.
9. **Lose it, win it, pass.** The Barbarian is knocked out of the play and loses it; a Hard bot's pass back comes loose off their own goalie, the Rogue takes it low on
   the left and at once finds the Ranger in front. 4.1 s.

The same plays turn up with human limits, later: one Rogue carried for 2 s without an opening, sent the puck to himself round behind the net, and from the right corner
found the Barbarian alone in front (4.9 s).

## Where the bots' attempts die

| the last time they let go of the puck | Expert | Hard |
|---|---|---|
| **a pass nobody got, out over the blue line** | **88 (22%)** | **80 (20%)** |
| body-checked off it | 47 (12%) | 47 (12%) |
| stick-checked off it | 28 (7%) | 19 (5%) |
| shot saved by a set goalie | 47 (12%) | 41 (10%) |
| shot saved by a moving goalie | 34 (9%) | 36 (9%) |
| carried out over the line | 35 (9%) | 42 (11%) |
| shot wide or high | 23 (6%) | 23 (6%) |
| loose puck or a bump | 23 (6%) | 15 (4%) |
| pass picked off | 15 (4%) | 35 (9%) |
| shot blocked by a skater | 10 (3%) | 18 (5%) |
| *goal* | *50 (13%)* | *44 (11%)* |

- **Their own passes to the point man are the biggest single leak.** 86 of Expert's 88 lost ones went his way and missed him by about a metre, and he stands
  beside the line. Only 64% of passes to him are caught.
- A bot stands within 5 m of the net 71% of the time his team has the puck, and hardly ever gets it: 23 passes caught by a nearer man in 400 attempts.
- Out over the line by their own pass or skates: 31% of all their attempts, with nobody taking it from them.
- Why they pass that way (read in `Bot._best_pass` and `BotMind.pass_ok`, not tested): a pass is only allowed when no defender could get near
  it, and the man in front always has one on him; a mate closer than 4 m is never passed to; and a pressed man low in the zone gets a bonus for the point.

## Which habit costs most

The bots' own choices for everything, but one kind of plan chosen by looking ahead (`--may`). "The bot's own choices" goes through the same hands, so compare with that row.

| may look ahead for | perfect hands | human limits |
|---|---|---|
| nothing: the bot's own choices | 20% [16-24] (400) | 6% [4-9] (400) |
| shots only (when, where, how long to wind up) | 40% [26-55] (40) | 8% [3-20] (40) |
| carrying only (skating with it, dekes, dangles) | 82% [68-91] (40) | 22% [12-38] (40) |
| **passes, and a mate ready to one-time them** | **95%** [83-99] (40) | **30%** [18-45] (40) |
| everything | 90% [80-95] (60) | 45% [33-58] (60) |
| everything but one-timers | 85% [71-93] (40) | not run |

- **Passing to a ready stick is enough by itself** with perfect hands, and the best single thing with human limits, though there it can't be told from carrying
  (30% and 22%, ranges overlap).
- **Better shot choices alone hardly help.** Bots that just shoot more, or aim better, won't fix the zone.
- A perfect player can also skate through everyone. With human limits he mostly can't, so that 82% is no model for people.
- One-timers aren't the only way in: without choosing them the perfect team still scored 85%. But 21 of the 27 goals with human limits were hit first time. **If one-timers must be
  timed by hand, run this again.**

## Rushes and settled play in whole matches

Expert bots, 28 matches before and 28 after the rebound and one-timer change (#342, #343); `tools/selfplay.gd`'s RUSH OR ZONE table, definitions in `tools/shot_kinds.gd`.

| | before | after |
|---|---|---|
| goals a match | 6.5 | 4.6 |
| "breakaway" in the old GOAL KINDS table (nobody in the shooting lane) | 37% of goals | 70% |
| **goals off a rush** (under 5 s after crossing the blue line) | **74%** | **68%** |
| ... with no defender nearer the net than the shooter | 63% | 55% |
| **goals from settled play** (5 s or more) | **4%** | **7%** |
| share of their time with the puck in that end that is settled | 6% | 8.5% |
| goals a minute with the puck there: first 5 s / after | 6.3 / 4.6 | 4.5 / 3.9 |

- "Breakaway" went from 37% to 70% mostly because second chances off rushes vanished (52 goals to 4), not because there are more breakaways (402 such shots both times).
- **What is missing is time in the zone.** Second for second, settled play scores nearly as well (9 goals, so roughly), but there is hardly any of it.
- The settled share depends on the limit: 1% at 8 s, 7% at 5 s, 21% at 3 s. Even counting pressure kept up after losing the puck and winning it back it is about 10%.

## What to trust

- **Certain:** the gap between the bots and both look-ahead teams; that the bots pass out and those teams pass in; where the bots' attempts die.
- **Rough:** any exact share for the perfect and human arms (60 attempts, or 40), the order of goal kinds, and passing against carrying with human limits.
- **"Perfect" is a ceiling no person reaches.** It acts at once, one mind moves all three, and it knows how the bots think because it plays them
  out in copies 1.4 s ahead. "Human limits" is later and less exact but still one mind, three pairs of hands that never misunderstand each other. So 45% isn't what three people would do.
- It finds quick plays, so it may miss slow ones: nothing here says cycling the puck is bad.
- The set-ups' names say where they were drawn. 1.5 s of gliding follows, so half the attempts begin 12 m or more from the net (perfect scored in 28 of 32
  from there, in 26 of 28 from nearer).
- Are the drawn starts too kind? Played on from 29 real moments in Expert v Hard matches instead, perfect scored 27 of 29 and Expert 19 of 87 (a separate check, with a script that wasn't kept).
- An attempt ends as soon as the puck is out, though a real team could bring it straight back.
- Not tried: other classes, other line-ups, weaker defenders, changing a bot. No bot was changed for this.

## After the bots learnt it (#360, 17 Dec)

Ideas 1, 3 and 5 below went in (#360; `docs/BOTS.md`, "Zone play and the rush"): mates skate onto passes, stand ready by the
net and are fed by how far the goalie must turn; the point is a safety, not a target; a set goalie is moved first. (The
carrier's stop at their blue line and the last man giving ground were taken out after review: `docs/BOTS.md`.)
The same test, 400 attempts each, the code just before #360 in brackets (it scored less than the table above, 13% / 11%, after #347's goalies):

| | Expert | Hard |
|---|---|---|
| goal | **17%** [14-21] (10%) | **11%** [8-14] (7.5%) |
| left the zone | 68% (77%) | 74% (82%) |
| passes caught | 82% (65%) | 70% (62%) |
| passes toward a man 12 m+ out | 68% (85%) | 59% (78%) |
| one-timers, scored | 34, 15 (8, 4) | 24, 11 (2, 1) |
| own pass / carry out over the line | 6% / 10% (20% / 8%) | 6% / 9% (20% / 11%) |
| goals with a pass or feed just before | 47% (20%) | 70% (43%) |

Still short of the plan's 25-30% for Expert, and one-timers come 0.09 a start (aim 0.2). The goalie set before the shot
still saves nearly everything that isn't a feed (7% in).

18 Dec, with the review's fixes and master's 0.2 s goalie, faster shots (#363-#365) and the goalie that reads the skater
(#356) merged, 200 attempts each, master the same day in brackets: goals Expert 12% (10%), Hard 15% (10%); passes caught
74% / 70% (43% / 42%); own pass out over the line 8.5% / 7.5% (31% / 30.5%), own carry out 12.5% / 11% (10.5% / 14%);
one-timers 2 / 1 (feeds a mate in front took: 17 / 23). The table above is the pre-merge code.

## Ideas for the bots (before #360)

1. Pass to the man in front when his stick is free, though a defender stands near him; that is what both teams above live on.
2. He keeps his stick ready for a shot from the point as well as for a pass.
3. Pass to the point man's stick where he stands, not led over the line, and only when he has room; he moves in to meet it.
4. Shoot from the point low for a stick in front, not to beat the goalie.
5. Nothing open: carry a second longer across or behind the net to move the goalie, and don't skate out over the line.

Then run the test again: `--arm=expert --n=400` takes two minutes.

## Do it again

```
python tools/zone_play.py --arm=expert,hard --n=400 --trace --dir=RUN      # 2 minutes each with 3 processes
python tools/zone_play.py --arm=perfect,human --n=60 --trace --dir=RUN     # 16 and 38 minutes on a busy PC
python tools/zone_play.py --arm=perfect --n=40 --may=pass,onetimer --tag=feeds --dir=RUN      # one habit; --may=none, --ban=onetimer
python tools/zone_play.py --how RUN/*.jsonl                                # the tables above, side by side
$GODOT --headless --path . --script res://tools/zone_play.gd -- --selftest
```

`GODOT` says which Godot to start. Definitions are in `tools/zone_play.gd`'s header. The results here: seed 1, attempts 0 to 399, 59 or 39.
