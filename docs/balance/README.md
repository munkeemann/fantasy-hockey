# How balanced are the classes?

Measured three times: 15 December 2026 (ticket 243, before any tuning), 16 December (ticket 288, after that day's balance
round) and later on 16 December (tickets 291, 292 and 294: the heavies' turning, their bots, the new stick check).

Measured four times more since: 21 December, and three times on 22 December with **the Dragon-Knight, the Bulwark, the Riftweaver and the Bard** for
the first time; and on 26 December, before launch. How those four are measured: "The December classes", below.

## 26 December: before launch, with every class (ticket 556)

The full suite on GitHub's machines, at the version with shots across the body (299561e). Bots play it, so it can't say how a class
feels in a person's hands.

| Class | Win share | Goals a match |
|---|---|---|
| Sorcerer | **57%** [54, 60] | +0.43 |
| Riftweaver | **55%** [52, 59] | +0.33 |
| Druid | **54%** [51, 57] | +0.25 |
| Cleric | **53%** [50, 56] | +0.21 |
| Paladin | **51%** [48, 54] | +0.05 |
| Monk | **50%** [47, 53] | -0.08 |
| Bard | **48%** [44, 52] | -0.06 |
| Ranger | **48%** [45, 50] | -0.21 |
| Dragon-Knight | **46%** [42, 50] | -0.15 |
| Rogue | **45%** [42, 49] | -0.24 |
| Bulwark | **44%** [41, 48] | -0.34 |
| Barbarian | **42%** [39, 45] | -0.42 |

- **Tried and not kept**: 660 of the 3v3s played again with a faster Barbarian (10.2 / 12.6 m/s, push 10.0, turn 2.6) and 17 s
  instead of 15 between the Sorcerer's freezes. Barbarian 42% to 46%, +0.20 goals a match [-0.13, +0.52]: may be luck.
  Sorcerer 57% to 57%, +0.04 [-0.23, +0.30]: nothing. No class's numbers were changed.
- **Goalies let in more than on 16 December**, the last run whose drills were saved. Everything between the two runs is in this, so it can't say which change did it. The
  Barbarian's drills: one-timers with a full meter score 93% (61% before), shots on the move 50% (30%), on a set goalie 32%
  (7%). Whole bot matches (selfplay, seeds 3 / 4 / 5, 6 games each): save % 70.0 / 68.5 / 66.4, 68% together, against the owner's
  target of about 75%; 6.5 / 6.8 / 7.3 goals a game. Left alone: it is the owners' to decide.

## 22 December, night: the Bulwark's blizzard, and the Dragon-Knight as he was

The owner: "then rerun the balance test". The same suite and match-ups as the evening's (below), after two changes: the
Bulwark's blizzard (ticket 476) in place of his ward pass, and the Dragon-Knight's breath back to its full width and 15 s (ticket 495).

| Class | Evening | Night | Goals a match, evening | Night | Beyond luck? |
|---|---|---|---|---|---|
| Riftweaver | 58% | **58%** [54, 62] | +0.48 | +0.44 | no |
| Dragon-Knight | 51% | **57%** [53, 60] | -0.01 | +0.34 | just short of it |
| Sorcerer | 56% | **56%** [53, 59] | +0.35 | +0.35 | same matches |
| Cleric | 53% | **53%** [50, 56] | +0.26 | +0.26 | same matches |
| Druid | 53% | **53%** [50, 55] | +0.08 | +0.08 | same matches |
| Bard | 47% | **51%** [47, 55] | -0.25 | -0.14 | no |
| Monk | 50% | **50%** [48, 53] | +0.03 | +0.03 | same matches |
| Ranger | 48% | **48%** [46, 51] | -0.21 | -0.21 | same matches |
| Paladin | 48% | **48%** [45, 51] | -0.06 | -0.06 | same matches |
| Rogue | 47% | **47%** [44, 50] | -0.12 | -0.12 | same matches |
| Barbarian | 45% | **45%** [43, 49] | -0.32 | -0.32 | same matches |
| Bulwark | 39% | **42%** [38, 46] | -0.69 | -0.60 | no |

- "Same matches": the first eight are measured without the December classes, so nothing they play in changed.
- The Dragon-Knight is about where he was that morning (59%, +0.45).
- The blizzard catches somebody every time it is used, but moves the score by nothing that can be measured (-0.02 goals a use
  [-0.09, +0.04]). These are bots: nobody has measured what a person makes of three slowed opponents.
- His passes under pressure get there less often with it up: 54% [50, 58] against 66% [62, 69] without. Probably (not checked) because the
  defender this drill puts in the lane is slowed too, and so stays in it longer.

## 22 December, evening: after three classes were tuned

The owner: "Run it again with the changes". The same suite and the same match-ups as that morning's (below), after: the Riftweaver's
blink waits 9 s instead of 6; the Dragon-Knight's breath is half as wide and waits 20 s; the Cleric's shield holds 3 s instead of 2 and
her bots curve the guided shot.

| Class | Morning | Evening | Goals a match, morning | Evening | Beyond luck? |
|---|---|---|---|---|---|
| Riftweaver | 62% | **58%** [54, 62] | +0.76 | +0.48 | in goals, just; not in wins |
| Sorcerer | 56% | **56%** [53, 59] | +0.38 | +0.35 | no |
| Cleric | 44% | **53%** [50, 56] | -0.35 | +0.26 | yes |
| Druid | 53% | **53%** [50, 55] | +0.12 | +0.08 | no |
| Dragon-Knight | 59% | **51%** [47, 55] | +0.45 | -0.01 | yes |
| Monk | 52% | **50%** [48, 53] | +0.09 | +0.03 | no |
| Ranger | 49% | **48%** [46, 51] | -0.11 | -0.21 | no |
| Paladin | 51% | **48%** [45, 51] | +0.09 | -0.06 | no |
| Bard | 50% | **47%** [43, 51] | -0.11 | -0.25 | no |
| Rogue | 48% | **47%** [44, 50] | -0.03 | -0.12 | no |
| Barbarian | 46% | **45%** [43, 49] | -0.19 | -0.32 | no |
| Bulwark | 41% | **39%** [35, 43] | -0.58 | -0.69 | no |

- The scale is relative: the Cleric is one of the eight the average is made of, so her step up moves the others down a little.
- The Cleric's two changes went in together: this run can't say which of them did it.
- Left at the ends: the Riftweaver and the Sorcerer above, the Bulwark and the Barbarian below. The Bulwark's with-the-puck
  ability is on hold (the owner).
- After this run the owner put the Dragon-Knight's breath back as it was in the morning (ticket 495): measured in the night's run
  (above).

## 22 December: the four new classes

The owner: "Then run the new test suite on GitHub to pick up how the new classes fare". The full suite on GitHub (1,472 matches),
with the tuning of ticket 451 in it, the Riftweaver's gravity, the new checks and the Bulwark's 4 m ward (ticket 470). 50% is as good
as an average one of the first eight; the brackets are where luck alone could put it.

| Class | 21 Dec | 22 Dec | Goals a match against an average skater |
|---|---|---|---|
| Riftweaver | new | **62%** [58, 66] | +0.76 |
| Dragon-Knight | new | **59%** [55, 62] | +0.45 |
| Sorcerer | 60% | **56%** [53, 59] | +0.38 |
| Druid | 53% | **53%** [50, 56] | +0.12 |
| Monk | 52% | **52%** [49, 55] | +0.09 |
| Paladin | 53% | **51%** [48, 55] | +0.09 |
| Bard | new | **50%** [47, 54] | -0.11 |
| Ranger | 50% | **49%** [46, 52] | -0.11 |
| Rogue | 48% | **48%** [45, 51] | -0.03 |
| Barbarian | 43% | **46%** [44, 49] | -0.19 |
| Cleric | 43% | **44%** [41, 47] | -0.35 |
| Bulwark | new | **41%** [37, 45] | -0.58 |

- **Riftweaver:** nearly all of it is his blink. Three of him who use Y beat three who don't in 16 of 16 matches, by 5.1 goals (the next
  best is the Sorcerer's 2.9). A blink to a loose puck is worth +0.14 goals a use, one past a defender +0.09.
- **Dragon-Knight:** his breath does its job 98% of the time, takes opponents out for 2.3 s a use and is worth +0.17 goals. His
  fire puck is worth nothing or a little less (-0.06).
- **Bulwark:** the slowest end to end (6.7 s; the Dragon-Knight 6.4, the light ones 5.2). His ward up in the lane blocks 87% of shots (75%
  without), but pressed as a carrier comes at him it seldom meets a puck (5% of uses) and is worth nothing. His matches do go better
  with Y than without (+0.8 goals in 16 matches, few enough for luck). Turning a mate's wide shot in is in the matches only as often as
  his bots find it.
- **Bard:** average, and hard to judge from bots: his song lifts his mates.
- **The tuning of ticket 451:** the Sorcerer came down from 60% to 56% and the Barbarian went up from 43% to 46%, as meant; the Cleric stayed
  at 44%. Each of those steps is within what luck can do.

These are bots' matches: what a person gets out of a class can differ. Nothing was tuned after this run. The saved run
(`results_full.json`) is still 16 December's; the tables further down are its too.

## 21 December: the shots' and bots' rounds, and a small tuning after it

The owner: "Can you run balance suite quick?" The full suite on GitHub on master as it stood that evening, the same 948 matches,
against "Later on 16 December" below. In between: shots about 10 mph faster, one-timers and tips by holding LT, goalies that read a
guided shot's curve, the blast through kneeling defenders, bots that play the zone and contain a wide carrier.

| Class | 16 Dec, later | 21 Dec | His own matches |
|---|---|---|---|
| Sorcerer | 59% | **60%** [56, 63] | no change |
| Paladin | 49% | **53%** [49, 56] | can't tell: +0.39 goals [-0.00, +0.78] |
| Druid | 52% | **53%** [50, 55] | no change |
| Monk | 45% | **52%** [48, 55] | **better**, +0.69 goals [+0.32, +1.06] |
| Ranger | 50% | **50%** [47, 53] | no change |
| Rogue | 51% | **48%** [45, 51] | no change |
| Cleric | 50% | **43%** [40, 46] | **worse**, -0.59 goals [-0.94, -0.23] |
| Barbarian | 45% | **43%** [40, 46] | no change |

The Sorcerer's freeze was worth +0.19 goals a use; the Cleric's shield fell from +0.18 to -0.01, and her guided shot no longer beat a
plain one on a moving goalie (45% against 50%); the Barbarian's swing connected 48% of the time (61%).

**Tuned after it** (ticket 451, the owner: "Yes, tune them"), small steps, **not measured yet**: the Sorcerer's freeze lasts 1.2 s (1.5) and
her pull reaches 2.5 m (2.75); the Cleric's Y comes back in 8 s (10), her silence reaches 5 m (4) and her bots shoot the guided shot at 90%
of the meter (75%); the Barbarian skates 10.0 / 12.4 m/s (9.8 / 12.2), pushes 9.5 (9.0), turns 2.55 (2.5: the same quarter turn at the new
speed) and follows a target faster in his swing's wind-up, 4 rad/s (3). In 24 bot matches of the usual
line-ups (seeds 100 on) goals went from 7.2 to 8.3 a game and the save % from 70.8 to 67.9, barely more than luck.

## Later on 16 December: the heavies catch up

The owner: "let's up the turning radius on heavies. ... I think their lack of mobility is a huge factor in their win rate right
now", "Also think about bot strategy for them. ... they probably do best near the net", and the stick check on the left
stick with a reach by weight. The full suite on GitHub after each step, the same 948 matches, win shares:

| Class | Before | Turning only | + the stick check | + heavy bots at the net: now | His own matches, before to now |
|---|---|---|---|---|---|
| Sorcerer | 64% | | 62% | **59%** [56, 62] | worse, -0.44 goals [-0.79, -0.09] |
| Druid | 58% | | 53% | **52%** [49, 55] | no change |
| Rogue | 52% | | 55% | **51%** [48, 54] | can't tell: -0.24 [-0.62, +0.14] |
| Cleric | 56% | | 53% | **50%** [47, 54] | no change |
| Ranger | 53% | | 50% | **50%** [47, 53] | can't tell: -0.28 [-0.63, +0.06] |
| Paladin | 40% | 42% | 44% | **49%** [46, 52] | **better**, +0.56 goals [+0.20, +0.93] |
| Barbarian | 28% | 40% | 37% | **45%** [42, 48] | **better**, +0.94 goals [+0.59, +1.29] |
| Monk | 50% | | 47% | **45%** [42, 47] | worse, -0.47 goals [-0.84, -0.10] |

From 28-64% to 45-59%: the closest the eight have been. The lowest are now the Monk and the Barbarian, the highest still the
Sorcerer. These are bots' matches: what a person gets out of a class can differ.

## 16 December: where the balance round brought them

The owner: "can you run the balance suite again and show me where these changes brought classes compared to last time?"
The full suite again, the same moments and the same 948 matches, 49.8 minutes with 10 Godots at once.

![Every class, 15 December against 16 December](shift_1216.png)

Between the two runs: the round of 16 December (the Ranger's rocket by shot type, the Sorcerer's freeze 3 m, the Cleric's
shield by itself only within 11.25 m, the Druid's waits 10% longer, the Barbarian's swing 25% longer and sooner after it,
the heavies' speed, the Rogue's wrap-around), and also the Monk's new burst, flurry and tips, the orc warlord's abilities and
the goalies' work on long shots. So not every shift below is the round's.

| | Class | 15 Dec | 16 Dec | Goals a match, 15 Dec | 16 Dec | His own matches against last time |
|---|---|---|---|---|---|---|
| 1 | Sorcerer | 67% | 63% [60, 66] | +0.66 | +0.66 | no change that luck can't explain |
| 2 | Druid | 56% | 57% [53, 61] | +0.33 | +0.29 | no change |
| 3 | Rogue | 54% | 57% [54, 60] | +0.12 | +0.29 | +0.35 goals [+0.09, +0.60], but see the second set below |
| 4 | Ranger | 52% | 55% [52, 58] | +0.21 | +0.14 | can't tell: -0.27 [-0.55, +0.01] |
| 5 | Cleric | 52% | 55% [51, 58] | +0.06 | +0.24 | can't tell: +0.27 [-0.01, +0.55] |
| 6 | Monk | 48% | 50% [47, 53] | -0.19 | +0.03 | can't tell: +0.23 [-0.04, +0.50] |
| 7 | Paladin | 39% | 38% [34, 42] | -0.43 | -0.59 | **worse**, -0.30 goals [-0.58, -0.02] |
| 8 | Barbarian | 33% | 28% [24, 32] | -0.75 | -1.06 | **worse**, -0.33 goals [-0.60, -0.05] |
| | Orc warlord | 31% | 27% [22, 32] | -0.85 | -1.11 | 48 matches: loosely measured |

The win shares are against the average of all eight, so when one class falls the others rise a little without having changed.
The last column is the surer test: his own matches, the very same ones, then and now.

**The same code once more, on GitHub's machines** (ticket 290; its matches come out differently there, so it is a second,
independent set of 948), win shares of the two sets: Sorcerer 63 / 64%, Druid 57 / 58, Cleric 55 / 56, Rogue 57 / 52,
Ranger 55 / 53, Monk 50 / 50, Paladin 38 / 40, Barbarian 28 / 28. Against 15 December the Barbarian lost 0.33 and 0.26 goals a
match and the Paladin 0.30 and 0.14, the Cleric gained 0.27 and 0.32, and **the Rogue's +0.35 did not come back (+0.05): call it
luck.** Two or three points of win share are nothing even in the full suite.

- **The middle closed up.** Six classes lie between 50% and 63%.
- **The Sorcerer is still first, by less.** Three of her won 80% of their matches against the other classes' teams (91%).
- **The heavies are further behind.** See "The heavies' speed" below.
- **The Rogue's wrap-around works**, though not enough to show in whole matches: it does its job 67% of the time (the sneak attack before it 44%) and is worth +0.20 goals
  a press (-0.04); his one-on-one rushes score 24% (15%).
- **The Barbarian's swing** went from -0.06 to +0.04 goals a press [change +0.01, +0.19].
- **The Ranger's rocket from close in** scores 51% (64%), at a set goalie 18% (30%).
- More goals in all: 5.5 a match (4.6), save % 74.6 (77.9).

Three of one class against three of another, 10 matches a pair (wins of the row's team; a draw is half):

| | Bar | Pal | Mon | Ran | Dru | Sor | Cle | Rog | All | 15 Dec |
|---|---|---|---|---|---|---|---|---|---|---|
| Barbarian | - | 5 | 0 | 0 | 1 | 0 | 0 | 0 | 9% | 12% |
| Paladin | 5 | - | 3 | 0 | 4 | 0 | 0 | 2 | 20% | 21% |
| Monk | 10 | 7 | - | 3 | 3 | 2 | 6 | 1 | 46% | 43% |
| Ranger | 10 | 10 | 7 | - | 2 | 2 | 9 | 3 | 61% | 53% |
| Druid | 9 | 6 | 7 | 8 | - | 5 | 3 | 8 | 66% | 64% |
| Sorcerer | 10 | 10 | 8 | 8 | 5 | - | 8 | 7 | 80% | 91% |
| Cleric | 10 | 10 | 4 | 1 | 7 | 2 | - | 7 | 59% | 59% |
| Rogue | 10 | 8 | 9 | 7 | 2 | 3 | 3 | - | 60% | 58% |

### The heavies' speed

The round made the two heavies nearly as fast as a medium and, as their downside, slower to turn, reverse and stop (ticket
285). Which of the two hurt? Their one-on-one rushes again, with one half taken back at a time (nobody using Y, rushes
scored):

| | Before: old speed, old turning | New speed, old turning | 16 Dec: new speed, slow turning |
|---|---|---|---|
| Barbarian | 26% | 23% | **9%** |
| Paladin | 22% | 19% | **9%** |

The turning, nearly all of it. The speed by itself gained nothing there, and no more loose pucks either (about 20% and 30%
won in all three): those races are short, and the push off the line is as it was. So the owner gave the turning back (ticket
291), and their bots are to play to their strengths (ticket 292).

[tables.md](tables.md), the CSVs, `abilities.png` and `ranking.png` are the latest run (the top of this page). **Everything from here down is the
15 December report**, kept for its reading of the parts; where a number differs, tables.md is the newer one.

# The 15 December report

Ticket 243, measured 15 December 2026. The owner: "let's create and run a balance suite that compares all classes,
including their abilities. this includes shooting from multiple spots, tip ins, blocking shots, passing, checking, and
finally 3v3 matches between many different combinations of classes."

This ticket only measures. No number in the game was changed. The game measured is the one of 15 December before the
Monk's and the orc warlord's new abilities, so it is the "before" for those.

## The short answer

**Not balanced yet, as bots play it.**

- **Strongest: the Sorcerer, clearly.** Put her in an average player's place and an even match becomes 67% won (between
  63% and 70%). A team of three Sorcerers won 91% of its matches against the other classes' teams of three. Switching
  off her Y alone took three Sorcerers from even to losing 16 of 16.
- **Weakest: the two heavies, clearly.** The Barbarian makes an even match 33% won (29% to 37%), the Paladin 39% (36% to
  43%). The Greenskins' orc warlord is about as weak as the Barbarian (31%, loosely measured).
- **The other five are close.** The Druid is a little above average and the Rogue just above. The Ranger, the Cleric and
  the Monk can't be told from even by wins.

**Why.** The Sorcerer's freeze takes the puck off whoever has it, every time, with no aim, from 4 m, and bots use it six
times a match. The heavies win every shoving contest and lose every race: they win about 1 loose puck in 4 from a neutral
skater, take about half as many shots as the rest, and need 6.9 s from net to net against 5.1 s for a light. The
Barbarian's own two abilities showed no gain in goals in any test.

**How sure.** The order top to bottom is solid for bots. One-class teams and mixed teams, two separate sets of matches,
gave nearly the same order. It is not proof for people: a person aims better, times Y better and passes differently. See
"What isn't reliable".

## The ranking

580 whole 3v3 bot matches. "Win share": how often a team wins an otherwise even match with one skater of this class in an
average one's place. "Goals": what that skater adds a match. Brackets: where the true number is 95% likely to be. If the
bracket holds 50% (or 0), the answer is "can't tell".

| | Class | Win share | Goals a match | Verdict |
|---|---|---|---|---|
| 1 | Sorcerer | 67% [63, 70] | +0.66 [+0.54, +0.77] | too strong |
| 2 | Druid | 56% [53, 59] | +0.33 [+0.20, +0.46] | a little strong |
| 3 | Rogue | 54% [51, 57] | +0.12 [-0.01, +0.24] | just above even by wins; can't tell by goals |
| 4 | Ranger | 52% [49, 56] | +0.21 [+0.07, +0.36] | can't tell by wins; above even by goals |
| 5 | Cleric | 52% [49, 55] | +0.06 [-0.07, +0.19] | even |
| 6 | Monk | 48% [44, 52] | -0.19 [-0.32, -0.06] | can't tell by wins; below even by goals |
| 7 | Paladin | 39% [36, 43] | -0.43 [-0.54, -0.31] | weak |
| 8 | Barbarian | 33% [29, 37] | -0.75 [-0.87, -0.64] | too weak |
| | Orc warlord (no ability) | 31% [23, 38] | -0.85 [-1.17, -0.55] | weak; only 48 matches |

The Sniper and the Dangler are being hidden from the game. They are not ranked. They only appear as neutral opponents.

Three of one class against three of another, 10 matches a pair (wins of the row's team; a draw is half):

| | Bar | Pal | Mon | Ran | Dru | Sor | Cle | Rog | All |
|---|---|---|---|---|---|---|---|---|---|
| Barbarian | - | 3.5 | 2 | 2 | 0 | 0 | 0 | 1 | 12% |
| Paladin | 6.5 | - | 2 | 3 | 0 | 0 | 1 | 2 | 21% |
| Monk | 8 | 8 | - | 3 | 3 | 0 | 4 | 4 | 43% |
| Ranger | 8 | 7 | 7 | - | 4 | 1.5 | 7 | 2.5 | 53% |
| Druid | 10 | 10 | 7 | 6 | - | 0 | 4 | 8 | 64% |
| Sorcerer | 10 | 10 | 10 | 8.5 | 10 | - | 6 | 9 | 91% |
| Cleric | 10 | 9 | 6 | 3 | 6 | 4 | - | 3 | 59% |
| Rogue | 9 | 8 | 6 | 7.5 | 2 | 1 | 7 | - | 58% |

Ten matches a pair is few: read the last column, not the single squares. The Cleric is the only class that held the
Sorcerer close to even, as you'd expect from her silence.

## The parts

Every class played the very same moments. Every number with its bracket: [tables.md](tables.md); for a spreadsheet:
`classes.csv`, `ranking.csv`.

### Shooting

What the drill shoots (#377, the owner: "make sure we're testing all shooting abilities in the shooting tests. those are
important too. make sure we're shooting from different spots as well."):

- **Spots:** fifteen. The eight from before (close in, the slot, both wings, high, a sharp angle, the point, long) and
  seven from the owner's picture, placed from the rink's own marks: both end-zone faceoff dots, the slot between the
  circles, the tops of both circles toward the blue line, and both corners low by the goal line, near the boards.
- **Goalies:** the drill from before shoots the eight old spots at a set goalie and the four close ones at a moving
  goalie and after a pass across, as the bots aim (now with every shooting ability armed, below).
- **Every opening, every spot (the holes drill, #377):** "make sure you're taking a statistically significant number
  of shots from each position ... with and without Y active. Make sure you're also aiming them at every opening.
  Finally have some skating shots too." All fifteen spots, each at a set goalie, a goalie sliding with a shooter
  skating across, and a shooter skating in at the net at speed ("skating"); 100 shots a spot, class and goalie
  (about +-10 points), aimed by turns at the shot simulator's nine openings (five-hole, glove and blocker high and
  low, both pads' low corners, short and long side), snaps and wrist shots by turns. Keys `holes|class|spot|goalie|hole|how`.
- **Every with-the-puck ability that changes a shot, Y first, in both drills:** the Ranger's rocket, the Cleric's
  guided shot (in the holes drill shot as a person shoots it, LT held 0.42 s along a crosshair's ray 2 m
  outside the post on the opening's side, so it curves in; before #400 a bot's guided shot always left at the net's
  middle, `Match._release_intent`, whatever it aimed at), the Druid's
  penguin, the Sorcerer's mirrors (not after a pass across: she slides before she has it), the Barbarian's blast
  straight at the net with no defender (and still through a defender, `through`, which now also counts whether the
  goalie's screen test saw the defender: `screened`), and the Rogue's smoke, shot by a teammate through her cloud (her
  own Y with the puck is the wrap-around).
- **The guided aim (`guided|cleric|spot|goalie|aim`):** the Cleric's armed wrist shot aimed as a bot aims it (just
  inside a post before #400, leaving at the net's middle; since #400 `Bot.guided_spot`: "bot"), as a person through the bot's spot ("p_post") or 0 to 3 m outside
  the post, low or high ("w1_low" ...), from six spots at a set and a moving goalie, with her plain shot beside it, a
  bot's ("plain") and a person's ("p_plain").
- **And of the December classes (#447):** the Dragon-Knight's fire puck, and the Riftweaver's blink: he stands 3 m to the side,
  blinks to the spot and shoots at once (as the mirrors; not after a pass across).
- **Not here, and why:** the Paladin's holy light (2 s nothing knocks him down: no change to the shot), the Monk's burst
  (a faster stride, no change to the shot) and the Rogue's wrap-around (a shot of its own from behind the net: the
  abilities part, "sneak").
- **In the report:** the rows from before keep to the spots they had, so old runs still compare. New rows: every spot
  and opening at each goalie, plain and with Y first, and a teammate's shot through the Rogue's smoke; in `tables.md`
  goals by spot for each goalie (plain / Y first) and the guided shot by aim.
- **Kneeling defender (#400):** `kneel|barbarian|spot|plain/armed`: the through-a-defender shot with him down on a
  knee to block it, as bots do. `--drills=shoot,holes,guided,person,through` plays only those drills (a measurement of
  one change, #400; the reps and seeds are the same).
- **Size:** the shooting part is now about four times what it was (40 chunks): run it on GitHub's machines
  (`gh workflow run balance.yml --ref <branch> -f size=full -f parts=shoot`), not here.

The numbers below are the 15 December run, from before #377.

Snaps and wrist shots at a goalie on the move, from four spots close in, 1,280 shots a class.

| | Barbarian | Paladin | Monk | Ranger | Druid | Sorcerer | Cleric | Rogue |
|---|---|---|---|---|---|---|---|---|
| Scored, plain (%) | 28 | 27 | 32 | 37 | 35 | 26 | 26 | 29 |
| Scored, Y first (%) | - | - | - | 64 | 43 | - | 20 | 35 |

- Plain shots differ only by shot speed. The four slowest shooters (Barbarian, Paladin, Sorcerer, Cleric) are the same
  shooter.
- The Ranger's rocket is by far the best shot in the game: +27 points here [+24, +31], and 30% at a goalie who is set
  and waiting, where plain shots score 5 to 6%.
- The Cleric's guided shot made a bot's shot worse: -6 points [-9, -3]. With a person's way of aiming, which misses the
  net about half the time, it helped: +6 [+1, +12]. It can't miss the net.
- The Rogue's smoke is strong if a shot really goes through it: +32 points [+25, +39] at a set goalie, shot by a neutral
  teammate. The Sorcerer's mirrors gave +14 [+9, +20] at a set goalie.
- Slaps scored almost nothing from close in for anyone (0 to 1%): the goalie reads the wind-up. No screens were tested.
- A defender standing in the lane stops every plain shot. Only the Barbarian's blast gets through (21% scored).

### Tip-ins and one-timers

- Everyone scores the same share of point shots aimed at their blade, 54 to 56%, if they hold LT. The Monk touches more
  of them (84% against 67%) but his tip is slower than a one-timer, so it evens out.
- Without LT the Monk still scores 52%; anyone else 1%. That is what his passive is worth.
- One-timers at the full meter follow shot speed: Ranger 90%, Druid 74, Monk 69, Rogue 64, the rest 57. Every feed
  arrives here and nobody defends, so compare classes only. At a middling meter, which a person gets far more often, it
  is 36% against 21 to 32%.

### Passing

- With nobody near, passing is the same for everyone, as far as this can tell: 79 to 84% of moving passes caught.
- Under pressure the heavies are better: 70% against 59 to 66% for the rest (+9 points [+6, +12]). They are harder to
  knock off the puck.
- Y helps a little under pressure for the Paladin (+6 [+1, +11]) and the Cleric's shield on a passer (+6 [0, +11]). For
  the Monk, the Druid and the Sorcerer: can't tell.

### Checking

Body checks in open ice, how often the puck comes loose (and how often the carrier goes down):

| Attacker | on a heavy | on a medium | on a light |
|---|---|---|---|
| heavy | 52% (9%) | 73% (38%) | 80% (45%) |
| medium | 37% (0%) | 55% (13%) | 60% (25%) |
| light | 21% (0%) | 44% (4%) | 58% (20%) |

- This is where the heavies earn their keep: they free the puck most and lose it least (34% of checks, lights 63%).
- Along the boards the Paladin never really lost the puck (under 1%); the Barbarian lost it 73% of the time, like
  everyone else. That is the biggest gap between the two heavies.
- A carrier who is floored is out 1.7 s, pinned 1.3 s, blown up 3 s. The checker is busy for 0.3 s, or 0.7 s after a miss.
- Holy light works: under 1% of body checks got the puck. The penguin didn't clearly help against checks.
- Stick checks: lights free the puck 85 to 86% of the time, mediums and heavies 59 to 68%. The Druid's thorns help him
  keep it: he loses it 64% of the time against 72 to 78%.

### Blocking shots

- Already in the lane, every class blocks the same. Kneeling stops everything within 0.9 m of you and nothing past
  1.2 m. Standing stops only low shots.
- Racing into the lane, only skating matters: heavies 76%, mediums 85 to 87, lights 89.

### Skating (seconds, net to net)

| | Barbarian | Paladin | Monk | Ranger | Druid | Sorcerer | Cleric | Rogue |
|---|---|---|---|---|---|---|---|---|
| Without the puck | 6.9 | 6.9 | 5.5 | 5.5 | 5.7 | 5.2 | 5.2 | 5.1 |
| With the puck | 7.3 | 7.3 | 5.9 | 5.9 | 6.1 | 5.5 | 5.4 | 5.4 |
| With the puck and Y | - | - | 5.0 | - | 5.1 | - | - | - |

Loose pucks, a race from the same distance against a neutral skater: heavies win 23 to 24%, the Sorcerer 45%, mediums 54 to
58%, the Cleric and the Rogue 64 to 65% (nobody using Y). The Sorcerer is as fast as the other lights and has a magnet, so her
45% is odd. The suite doesn't say why.

### Abilities

Each Y pressed once, on purpose, at a fair moment, against the very same moment without it. What it changed in goals over
the next 6 s:

![What one press of Y is worth](abilities.png)

- **Clearly worth it:** the Ranger's rocket, the Sorcerer's freeze, the Cleric's shield, the Druid's roots and penguin,
  the Paladin's smite and holy light.
- **Can't tell from nothing:** the Ranger's arrow, the mirrors, the smoke, the Monk's burst and flurry, the sneak attack,
  the Barbarian's swing.
- **Cost goals in bots' hands:** the Barbarian's blast and the Cleric's guided shot. Once armed, bots shoot from the first
  good spot instead of carrying it closer. That is at least partly the bot, not the ability.
- The swing does take a head: an opponent is out for 1.4 s more on average. But it turned into no goals, and the moment
  for it came in only 12% of rushes.
- The smoke covered a shot in only 6% of fair throws. It is strong when it does, and it nearly never does.
- In whole matches (three with Y against three without, 16 matches each) Y clearly won goals for the Sorcerer (+3.1 a
  match), the Ranger (+2.6), the Druid (+2.4) and the Paladin (+1.1). For the Barbarian, the Monk, the Rogue and the Cleric
  it can't be told from nothing.
- Pressing Y at every chance instead of now and then: the Barbarian won 75% of 16 matches that way, the Rogue gained 0.7
  goals a match, the Druid lost 0.8. The rest can't be told. 16 matches is few, so take these as hints.

How often a bot uses Y in a match:

| | Barbarian | Paladin | Monk | Ranger | Druid | Sorcerer | Cleric | Rogue |
|---|---|---|---|---|---|---|---|---|
| Y pressed | 3.6 | 13.5 | 3.5 | 8.1 | 10.1 | 9.8 | 8.5 | 3.8 |
| of those with the puck | 0.6 | 2.4 | 1.9 | 1.5 | 3.2 | 3.7 | 1.2 | 1.7 |

- **Bots use these badly or rarely:** the Barbarian's two, the Monk's flurry, the Rogue's smoke, the Cleric's guided shot.
  A person would likely get more out of all of them. So the Barbarian, the Monk and the Rogue may be better than their
  rank, and the Cleric's guided shot better than its score.
- **Bots use these well:** the freeze, the shield, the roots, holy light. They need no aim, so a person gains less.

## What isn't reliable

- **Bots, not people.** The rank is of a class together with how well its bot plays it. The abilities that need aim or
  timing are undersold, the ones that don't are not.
- **Abilities in whole matches** are measured loosely (about 1 goal a match either way). Trust the one-press test more.
- **The one-press test is staged:** two a side, one good moment. "Net goals a minute of cooldown" in the tables assumes
  every cooldown finds such a moment. It won't.
- **The Sorcerer's lead may shrink against people**, who can pass before she is within 4 m. Bots don't.
- **One-on-one rushes** had both skaters' Y on or off together, so they don't show one class's Y by itself.
- **The person's aim** comes from one person's 59 shots in one session.
- **Nobody screens the goalie**, so slaps and the Ranger's hard slap are undersold.
- **Drills were tuned after a first look.** Some spots, distances and set-ups were changed after a small try-out showed
  they couldn't tell classes apart. The full run was then done once, and nothing was left out of it.

### How repeatable it is

- **The same seed gives the same numbers,** to the last digit, however the work is cut up.
- **Another seed gives the same picture.** Two quick runs on different seeds: 12 of 250 numbers differed by more than their
  brackets allow. Luck alone gives about 12.
- **The ends of the ranking held each time** (the full run, then quick runs on seeds 1 and 2): Sorcerer 67, 66 and 73%;
  Barbarian 33, 35 and 35%; Paladin 39, 40 and 42%.
- **The middle shuffled:** Cleric 52, 55 and 60%; Monk 48, 46 and 36%. Don't read an order into the middle from a quick run.

### Checks on the suite itself

- Sim tests: 731 passed, 0 failed.
- Against the older tools: six matches came out identical, game for game, to `selfplay.gd`. Save % at a set goalie from 12 m
  was 86 to 92% against 75 to 100% by hole in `shot_sim.gd`. Close in with the goalie moving, this suite's shooters score more (save % 17
  against 50), because they aim at the side the goalie leaves open.
- The ranking's maths was tried on made-up results with known strengths: its 95% brackets held the truth 94 to 95% of the
  time.
- Matches: 4.7 goals and 22 shots a match, 78% saves, 13% to overtime.
- Swapping the factions changed nothing for any class but the Barbarian (then he is the orc).

### Things that look like bugs (not touched)

- **Blocking side-on:** a skater kneeling sideways to the shot lets pucks through part of his own block: 25% blocked
  against 69% facing it. The "going away" test in `Match._kneel_blocks` looks like the cause.
- **The Ranger's rocket as a slap:** close in it is slower than her plain slap (42 against 48 m/s), because the rocket
  leaves out the slap's boost.

## Possible tuning changes (suggestions only, none made)

1. **Sorcerer:** make the freeze cost more. One of: a longer cooldown (10 s to about 14), a shorter reach (4 m to about
   3), or a shorter freeze (1.5 s to 1).
2. **Barbarian and Paladin:** help them get to the puck. A little more push off the line would do more than more hitting,
   which they already win.
3. **Barbarian:** make the swing easier to land (a shorter wind-up than 0.45 s, or more reach than 1.9 m). Have his bot carry the
   blast closer before shooting. Do the bot first: it may be most of the problem.
4. **Cleric:** a faster guided shot (bots shoot it at 28 m/s), and have her bot shoot it closer in.
5. **Rogue:** a longer or wider smoke, or bots that shoot through it.
6. **Ranger and Druid:** leave them until 1 and 2 are done. Their lead is small.

Change one thing at a time, then run the check for it (next).

## The December classes

The Dragon-Knight, the Bulwark, the Riftweaver and the Bard (ticket 447) play everything the other eight do, from the same
seeds. **The old classes' numbers don't move for them:** the drills' tries are seeded one by one, so the old ones come out the
same to the last digit; a class's averages over its opponents ("body checks", "one-on-one rushes") stay averages over the first eight, for the
new ones too; and their 3v3 matches are added beside the old 948, none of which changed.

- **3v3 matches, 524 more** (1,472 in all): `single_new` (three of a new class against three of each other class, 38 pairs,
  228 matches), `mixed_new` (100 line-ups of new and old classes together, 200 matches) and Y on against off (96, under the
  old names `bot_v_off` and `eager_v_bot`).
- **The ranking:** the eight are fitted first, from their own 580 matches as ever, then the new ones in a second go against the
  same average of the eight. So 50% still means "as good as an average one of the first eight". A saved run without the new
  classes gives the same ranking as before; set against one, a new class's numbers are printed as they stand.
- **What Y is worth** (the one-press test): the fire breath, the fire puck, the ward, the blizzard, the blink past a
  defender (`blink`), the blink to a loose puck (`blink_loose`: a stage of its own, a loose puck with an opponent nearer) and
  the power chord. Two abilities of one class can have different waits here, so "a minute of cooldown" uses each one's own.
- **Checks:** the Riftweaver also meets them with his blink; since a blink's work is that the check never comes, tables.md has
  how often a checker got to him at all, with it and without.
- **Blocking:** the Bulwark also races into the lane on his feet with his ward up ("ward"), beside kneeling and standing. That row says
  most about the ward: in the one-press test bots raise it as a carrier comes at them, who then seldom shoots (a small try: 0 of 37
  caught a puck).
- **Not measured:** the Bard has no Y with the puck. His song lifts his teammates, so in the drills where he is alone it does
  nothing: only the matches, the passing and the one-press test see it. The scorched ice, the big body and the warp are
  passives, always on.

## Which command after which change

`python tools/balance_suite.py ...` with `GODOT` set. **The full suite is not a step for every change.** Each check plays
the saved run's very moments again and prints old against new: what wasn't touched comes out the same to the last digit,
and what moved is marked CHANGED (more than luck explains) or "inside the noise".

| What you changed | Command | Took |
|---|---|---|
| One ability's number or cooldown | `check --ability=burst` | 3 min |
| One class (speed, shot, its moves) | `check --class=monk` | 6 min |
| ... and how it does in 3v3 | `check --class=monk --matches` | 17 min (6 for the drills, 11 for his 258 matches) |
| One part of the game (tips, passing, checks, blocks, shots) | `check --part=tips` | 5 min (tips; by their size 1 to 14 for the others) |
| The goalie, the bots, the puck: anything everyone feels | `check --quick` | 12 to 13 min |
| A new class, several classes at once, or before a release | on GitHub (below), 15 to 18 min; or here `run`, then `save <dir> full` and `report` | about 75 min with `--jobs=10` |

Times are wall-clock on the owner's PC with 4 Godots at once (`--jobs=4`) while other work was running. The full run had a fifth for its first 41 minutes. They are from before
the December classes: a check of a whole part or of everything now takes about half as long again (the last row is an estimate).

- **Cooldowns:** the one-press test presses Y once, so it can't feel a cooldown except in "a minute of cooldown". For a
  cooldown, add `--matches`.
- **`--quick`** can only show big changes: a class's win share is good to about 8 to 12 points, against 3 to 4 in the full run.
- **A new class:** add it to `C` and to `NEW` in `tools/balance/kit.gd` and to `NEW` in `tools/balance/report.py` and
  `tools/balance_suite.py` (never to the older lists: the saved numbers hang on them), its abilities to `ABILITIES` in
  `report.py` and to `BANDS` and `_hit_of` in `tools/balance/abilities.gd` (and to `_eager` in `kit.gd` if its bot throws dice for it), and
  to `ARMED` (shooting) or `PRESS_Y` (passing) where it belongs there. A new class in `NEW` changes the December classes' own
  match-ups (`single_new`, `mixed_new`): give it sets of its own if a saved run of theirs is to stay comparable.
- **After a change is kept,** the saved numbers are old. Run the full suite once the round of changes is done, not after
  each, and `save` it.
- **Tried on a real change:** the orc warlord's new abilities, already on master, against these numbers. The check saw it:
  his four one-on-one numbers moved, all inside the noise, and the rest stayed the same to the last digit.
- `results_full.json` and `results_quick.json` are the saved runs. How it works: the top of `tools/balance_suite.py` and
  `tools/balance/kit.gd`.

### All pieces at once, on GitHub's machines

The owner: "how do we break this up to run all pieces at once? you mentioned something about github?" (ticket 290). The repo
is public, so GitHub's machines are free, 20 at a time, and this PC stays free too:

```
gh workflow run balance.yml -f size=full
gh workflow run balance.yml --ref my-branch -f size=full -f classes=barbarian,paladin -f parts=match
```

or the repo's Actions page, "Balance suite", "Run workflow". `size=quick` is the small one. The full suite took 6.5 minutes there on 16 December, the quick one 3,
and with more shooting in it 11.5 on the 18th and 13 on the 21st. The December classes are half as much play again: expect
15 to 18 minutes; only theirs (`-f classes=dragon,bulwark,riftweaver,bard`) 6 to 8. Each machine plays a twentieth
(`run --share=3/20`); the last job prints old against new on the run's own page. It writes nothing to the repo: to keep a
run, `gh run download <id> -n balance-run -D build/balance_suite/<name>`, then `save <dir> full` and `report`.

- It plays the branch as it is on GitHub: push first.
- **Every drill comes out as on a Windows PC, to the last digit; the matches don't.** Linux rounds the last digit of a sine
  differently, and a match is long enough for that to grow into another game. So `results_full.json` and `results_quick.json`
  are GitHub's runs from 16 December on: compare whole matches with a run made there. Old matches against new ones on a
  Windows PC: make both runs on it (`compare <new dir> <old dir>`).
- It is started by hand only, never by a push or a pull request.

**What made the first run slow:** the matches. 948 of them took half of the 5.5 hours of computing; each is about 11 s of one
process, because six bots and two goalies think 60 times a second. The rest is the sheer number of tries needed to tell
classes apart. The PC was 80 to 95% busy at the time. Most of the afternoon went on building and checking the drills, not on the run.
