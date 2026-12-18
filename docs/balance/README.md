# How balanced are the classes?

Measured three times: 15 December 2026 (ticket 243, before any tuning), 16 December (ticket 288, after that day's balance
round) and later on 16 December (tickets 291, 292 and 294: the heavies' turning, their bots, the new stick check).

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
| A new class, several classes at once, or before a release | on GitHub (below), 7 min; or here `run`, then `save <dir> full` and `report` | 50 min with `--jobs=10` (75 with 4) |

Times are wall-clock on the owner's PC with 4 Godots at once (`--jobs=4`) while other work was running. The full run had a fifth for its first 41 minutes.

- **Cooldowns:** the one-press test presses Y once, so it can't feel a cooldown except in "a minute of cooldown". For a
  cooldown, add `--matches`.
- **`--quick`** can only show big changes: a class's win share is good to about 8 to 12 points, against 3 to 4 in the full run.
- **A new class:** add it to the lists at the top of `tools/balance/kit.gd`, `tools/balance/report.py` and
  `tools/balance_suite.py`, and its abilities to `BANDS` in `tools/balance/abilities.gd`.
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

or the repo's Actions page, "Balance suite", "Run workflow". `size=quick` is the small one. The full suite took 6.5 minutes there on 16 December, the quick one 3. Each machine plays a twentieth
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
