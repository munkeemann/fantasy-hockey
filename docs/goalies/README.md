# The goalies: how NHL goalies play, how ours play, what to change (#340)

The owner, 17 Dec: "It seems like they don't react to long shots, they get stuck in the corner, they don't handle the
puck realistically on dump ins. ... look at how nhl goalies play, how ours play, and how to improve goalie behavior."

Nothing in the game was changed for this report. **Version:** every number here is from master as of the merge of the
shot search (commit cd115fa, 17 Dec, before the round of #342 / #343), unless a line says "newer build": that is commit
6d76723, the round that made read saves' rebounds wider, has the goalie hold a shot it read and met with its body
(`SMOTHER`) and has bots one-time less. The numbers come from `tools/goalie_probe.gd` (new: it stages the
situations bot matches hardly ever produce), from 20-game bot runs, and from the owner's own play logs of 15 and 16 Dec
(44 minutes of match play, 272 shots on target).

**Since then** (17 Dec): change 1 is in the game (#328: `--part=stuck` never home 0 and stood over it 0 in all three
cases, 36 and 2 before). Change 2 is in too (#329): no plain shot is read late by a roll (`LATE_MAX` is the rocket's
and the guided shot's only), and a perfect shot, let go in a gold band on the meter, fools the goalie into moving the wrong way instead of
freezing it. The tables after it: `docs/DESIGN.md`, "Perfect shots (#329)". Change 4, steps (a) and (b), is in too (#352): an easy dump stops dead, it freezes only with an
opponent within 1 s and only in front of its net, passes only where nobody can step in front, else clears (never into its
own cage). `--part=dump --n=24`, goals of 216 dumps with the attackers first in 15 (34 before), in a race 5 (9); whistles
there 61 (45) and 54 (32). Step (c), stopping rims behind the net, was built and left out: 11 goals in 48 rims with
attackers chasing against 5 staying home. Change 5, the post, is in (#352): with the puck in the corner or by the goal
line it stands on its post, never outside it, and comes off it step by step up to 46 degrees (`--part=post`: jams 0 / 0 /
0 of 48, 5 / 5 / 9 before). Bot matches, 20 games on seeds 100 / 200: whistles 5.5 / 5.8 a game (4.4 / 5.5 before).
The rest of this page is as it was before.

The goalie reads the skater since #356: "Skating across", below.

Tables are in `docs/goalies/data/`, the four prototypes in
`docs/goalies/prototypes/` (evidence only, not merged).

**Since then:** changes 3 and 3b below are built (ticket 347, 17 Dec): the goalie follows the Cleric's guided shot on its real path,
misjudging it while it bends hard (the owner: "a very curvy shot close to the net to be hard to stop"), and reads any loose
puck going in. Numbers: `docs/DESIGN.md`, "The goalie reads the puck's real way (#347)"; `--part=curve` of the probe is its
table. The text below is the goalie before it.

## The one-page version

**1. "They don't react to long shots." True, and it is on purpose: it is a dice roll.**
- A long shot is either read on time or, by a roll the player can't see (#270), read late.
- Read on time, the goalie slides about a metre and saves it nearly every time: from 12 to 20 m, 7 goals in 302 shots.
- Read late (about one in six from 12 to 20 m), it stands planted for a third of a second or more and is beaten two
  times in three: 38 goals in 58.
- So nearly every long goal you see is a goalie standing still. In your own games, 9 of the 14 goals from 14 m or more
  had a goalie that moved less than 25 cm; in all 47 saves from there it moved.
- Past 24 m a plain shot is never read late and never goes in (3 of 540). Only the Ranger's rocket scores from there.
- Sean's idea (329, a "perfect" zone for a much faster shot) is the right direction, but speed alone will not do it:
  a set goalie reaches every corner in about 0.19 s. From 20 m even a 90 m/s shot (twice a slap) scored 0 of 24. The
  perfect shot also has to take something from the goalie's reach or its read. Details and a table for him below.

**2. "They get stuck in the corner." True. It is one bug, and it is in your logs.**
- After skating out to a puck that lies on or behind the goal line (the corners, beside the net), the goalie turns
  for home and hangs beside its post, on the goal line, 1 m outside the post. It stays there until a whistle or a shot.
- Staged: stuck after 36 of 83 trips, every one of them a puck at or behind the goal line. With a two-line fix: 0 of 83.
- Your 16 Dec afternoon session has it twice in one match: 14 s and 20 s beside the net while play was at the far end.
- Cause: `Goalie._waypoint` (goalie.gd:431-434) sends it to a point behind the post, then to one in front, then back
  to the first as soon as it has moved 0.4 m. This is Sean's 328. The cause and a tested fix are written up for him.
- A second, smaller one: when it "leaves" a puck for a teammate who doesn't come, it stands over it and leaves it again
  60 times a second.

**3. "They don't handle the puck realistically on dump-ins." True, in four ways.**
- A puck rimmed round the boards goes all the way round behind the net untouched: 45 of 48. A real goalie stops it
  behind the net and sets it for a defender. Ours can't see it coming: its look-ahead stops at the boards.
- A long soft dump at the net is kicked out as a rebound like a hard shot. A real goalie stops it dead and plays it.
- With forecheckers coming it skates out to its own rebound and passes up the middle, through them: the attackers had
  the puck first 23 times in 24, and scored on 7.
- When it does go out and has nobody to pass to, it covers the puck wherever it is, up to 12 m from its net: a whistle.

**What I would change, in order**
1. Fix the skate-back trap (Sean's 328). Tiny. No effect on save %.
2. Long shots without dice, together with Sean's 329: no random late read; real screens; a perfect shot that beats the
   reach. Small to medium. Save % up 2 to 3 points first, then spent on the goals players earn.
3. The goalie follows a puck it can see. The Cleric's guided shot aimed away from the net scores 24 of 24 from any
   distance, with up to 1.7 s in the air, because the goalie reads it as flying straight. Reading its real path: 0 or 1
   of 24 from 18 m out, and a quick one from close in still scores. With it, the goalie reads any puck heading into
   its net, not only shots (A's pass at a corner scores 168 of 192 today; 0 with the fix). Small to medium.
4. Dump-ins: stop easy pucks dead, freeze only under pressure, never pass through a forechecker, then stop rims. Medium.
5. Seal the post: stop drifting outside it when the puck is in the corner. Small.
6. Make the reaction visible: a goalie that slides is drawn in one standing pose. Art work, needs your eyes.

**What I could not check**: anything on screen. All of this is headless. Whether a save that happens looks like a
reaction is read from the code (one looped stance while it slides), not seen.

---

## 1. How NHL goalies play

Kept to what matters to an arcade 3v3. Sources are linked; times marked "derived" are arithmetic on the source's figures.

**The numbers**
- League save percentage: .904 (2022-23), .903, .900, then .896 in 2025-26, the first season under .900 in about 30
  years ([Hockey-Reference](https://www.hockey-reference.com/leagues/stats.html),
  [NHL.com](https://www.nhl.com/news/unmasked-dont-blame-goalies-for-lower-save-percentage)).
- By distance (NHL EDGE zones): long range (beyond 43 ft, 13 m) about .970, mid range (29-43 ft) .889, high danger
  (inside 29 ft, 9 m) about .802 ([EDGE glossary](https://www.nhl.com/nhl-edge/glossary),
  [long](https://www.nhl.com/news/unmasked-examining-drop-in-nhl-save-percentage),
  [mid](https://nhl.com/news/nhl-edge-stats-toronto-maple-leafs-have-case-for-best-goalie-tandem),
  [high](https://www.dailyfaceoff.com/news/which-nhl-goaltenders-have-been-the-best-against-high-danger-chances-in-2023-24)).
- Shootouts score about 33%, breakaways about 26% in one small hand-tracked sample
  ([Arctic Ice Hockey](https://www.arcticicehockey.com/2-on-1s-breakaways-and-shootouts-1550397407/)).

**Reaction time: they do not react, they read.** A 90 mph shot from the blue line (60 ft) arrives in about 0.46 s, from
20 ft in 0.15 s; human reaction is 0.18-0.20 s ([Exploratorium](https://annex.exploratorium.edu/hockey/saves2.html)).
So close shots are saved on position and anticipation. Elite goalies lock their eyes on the puck and blade for almost
a second before the release, and that early fix mattered more than distance
([Panchuk and Vickers, summary](https://www.eurekalert.org/news-releases/724536)). Reading the release lets them make
one move, not several ([OMHA](https://www.omha.net/news_article/show/467070)).

**Long shots: seen, they are stopped.** With more than half a second of clear sight and no pass across the middle,
goalies stop about 97%. What beats them from range is what takes the sight or the set away: a screen, a tip, a pass
across the "Royal Road" (the line down the middle of the zone) just before the shot. Shots after such a pass made 76%
of goals in Steve Valiquette's tracking, and leave rebound goals 1 time in 3.5 against 1 in 25
([The Hockey News](https://www.thehockeynews.com/blog/whats-the-next-dimension-of-analytics-former-nhl-goalie-steve-valiquette-knows/));
a shot after a pass across scores 15.5% against 6.7% after a pass from behind the net
([NHL.com, Seattle](https://www.nhl.com/kraken/news/analytics-with-alison-dangerous-passes-327627898)). Screened, they
stay set and use other cues instead of scrambling ([NHL.com](https://www.nhl.com/news/goalies-unique-ways-of-dealing-with-mayhem)).
I found no published save percentage for screened shots alone.

**Depth and angle.** Further out cuts the angle; deeper buys time and shortens the trip across. Many settle about
three quarters of the way out, and the trend is deeper, because pucks now move side to side more
([Deadspin](https://deadspin.com/how-to-play-the-toughest-position-in-sports-1742342331/),
[NHL.com](https://www.nhl.com/news/unmasked-shorter-goalies-enjoying-some-advantages)). On a rush with a pass option
they give ground and get ready to slide ([Human Kinetics](https://us.humankinetics.com/blogs/excerpt/defend-against-common-plays-off-the-opposition-rush)).
The order before a shot: on the angle, then depth, then square ([OMHA](https://www.omha.net/news_article/show/467070)).

**Side to side.** The T-push covers distance, the shuffle keeps them square for small moves, the butterfly slide
crosses the crease already down. They want to beat the pass on their feet and slide only when late
([NHL.com](https://nhl.com/news/unmasked-goalie-skating-key-to-position)).

**The post.** With the puck below the circles or behind the net they seal the post: the reverse-VH (the pad on the ice
against the post, the back leg driving), the older VH, or the overlap. The known weakness is dropping into it too early:
the short side high opens ([NHL.com](https://www.nhl.com/news/rvh-goalie-technique-under-microscope-318463586),
[NHL.com](https://www.nhl.com/news/mastering-sharp-angle-shots-mandatory-skill-for-nhl-goaltenders-297449578)).

**Rebounds and freezing.** Pucks are steered to the corners, shots into the body are swallowed
([OMHA](https://www.omha.net/news_article/show/467070)). A goalie may freeze the puck under pressure; with nobody near
it is a delay-of-game penalty, and so is racing out of the crease to fall on a loose puck
([delay of game](https://en.wikipedia.org/wiki/Delay_of_game_(ice_hockey)),
[Scouting the Refs](https://scoutingtherefs.com/2016/12/16258/wings-mrazek-gives-goal-attempting-cover-puck-outside-crease/)).

**Dump-ins.** The goalie has five choices with a loose puck: leave it, pass it, clear it, set it somewhere safe, or
cover it; a stopped puck is set for the defender's forehand ([OMHA](https://www.omha.net/news_article/show/318622)).
They leave the net to stop a dump-in behind it, but usually not for one rimmed high on the glass, which can jump out in
front; the standard play is a clean 3-4 m pass ([NHL.com](https://www.nhl.com/news/unmasked-goalie-puck-handling-skills-can-provide-big-boost)).
Calls are short: "leave it", "over", "up", "rim"
([Human Kinetics](https://us.humankinetics.com/blogs/excerpt/characteristics-of-an-effective-puck-handling-goaltender)).
Behind the goal line they may play it only inside the trapezoid ([NHL rules, summary](https://en.wikipedia.org/wiki/National_Hockey_League_rules)).
The risk is hesitation behind the net: it has decided a Stanley Cup Final game
([The Coaches Site](https://members.thecoachessite.com/article/get-your-goalie-breakout-calls-dialled-before-disaster-strikes)).
I found no published count of how often goalies play the puck, or how fast they get back.

**What to take, and what not** (my judgment)
- Take: lateral movement, screens and one-timers as the ways to score from range; a set goalie that looks calm and a
  moving one that visibly opens up; depth as a trade; the post sealed; rims stopped; easy pucks controlled.
- Don't take: 97% on long shots (in 3v3 the point shot must stay worth taking; ours is tuned to about 75% overall);
  frequent freezes (each one is a faceoff); the trapezoid and delay-of-game penalties; goalie interference reviews.

## 2. How ours plays

All in `scripts/sim/goalie.gd` (`Goalie.step`), line numbers as of this commit.

| situation | what ours does | where |
|---|---|---|
| Depth | Stands on the line from the puck to the middle of the net, 0.7 to 1.9 m out, further the further the puck (`home_depth`). Against a carrier 4-16 m out it steps out to 2.4 m at most, less if a pass across would beat it back (`cut_angle`). | 564, 573 |
| Tracking | (Before #356, "Skating across" below.) Follows the puck's position every tick at up to 7.1 m/s, 32 m/s² (a standing start to full speed in 0.22 s). | 239-261 |
| Reading a shot | 0.08 s after the release when set (0.165 s when moving, later through a screen by a flat 0.05 s, earlier by the wind-up it saw) it squares to the shot's line (`shot_line`). A limb goes out 0.12 s before the puck arrives, fully out in 0.07 s (`ai_move`). | 504, 704 |
| Long shots | By a roll, up to 20% of hard shots from 6-24 m are read 0.36 s or more late (`late_read`, `late_by`); it plants and keeps its facing meanwhile (`unread`). Never past 24 m. The Ranger's rocket: up to 90% late. | 254-259, 539, 666 |
| Screens | A skater within 0.45 m of the line, within 6 m of it: no quick read, 0.05 s later, a slap's wind-up hidden. | 743 |
| The post | Puck behind the goal line: drops to the butterfly and slides along the line inside the posts. | 244-246 |
| Rebounds | Glove catches, chest smothers, a puck under 7 m/s is held: whistle. Else pads and blocker kick it out, wider and softer when it read the shot; off the body it drops dead. | 873 |
| Freezing | Covers a slow puck within 1.1 m, in front of the goal line, within 3 m of the net's middle: whistle. | 675, 689 |
| Loose pucks | Skates out (6.5 m/s) for a slow puck within 12 m it reaches 0.7 s before any opponent and before any teammate (`roam_plan`). There: cover if an opponent is within 0.9 s, else leave it for a teammate within 6 m, else pass, else cover. Then skates back (`_roam`, mode 2). | 291, 347, 445 |
| A pass at the net | Not a shot (`shot_by` is -1), so no squaring and no limb: it is stopped only where the goalie already stands. | 506, 706 |

Three things in that table are worth knowing before reading the complaints:

- **Its reaction time costs it nothing on a shot read on time.** It follows the puck from the first tick whether or
  not it has "read" it. Measured: it starts sliding 0.02 to 0.10 s after the release.
- **Its reach from full depth covers the net.** At 1.9 m out, a shot from 20 m bound for a corner crosses it 1.13 m
  from its middle. The kicked pad reaches 1.30 m, the glove 1.27, the blocker 1.23, in 0.07 s. So a set goalie needs
  about 0.19 s in all (`--part=speed`, below) and nothing slower beats it.
- **So the only thing that scores from range on a set goalie is the roll.** That is why #270 added it, and why the
  owner sees it.

### Complaint 1: long shots

`--part=long --n=6`: the Ranger from 8 to 36 m, straight on and from 30 degrees, at the four corners and one shot beside
the body, 60 on-target shots a cell. Full table: `data/long.csv`.

| from | shot | flight s | goals | read late | first slides after | slides | stood still till the puck was there | goals: late / on time |
|---|---|---|---|---|---|---|---|---|
| 12 m | snap 26 m/s | 0.35 | 10% | 15% | 0.02 s | 0.82 m | 15% | 67% / 0% |
| 16 m | snap | 0.53 | 15% | 17% | 0.02 s | 0.93 m | 17% | 90% / 0% |
| 20 m | snap | 0.68 | 17% | 10% | 0.10 s | 1.07 m | 10% | 100% / 7% |
| 25 m | snap | 0.90 | 2% | 0% | 0.10 s | 1.06 m | 0% | - / 2% |
| 12 m | wrist 32 m/s | 0.28 | 12% | 18% | 0.02 s | 0.49 m | 18% | 64% / 0% |
| 16 m | wrist | 0.43 | 10% | 22% | 0.02 s | 0.76 m | 18% | 46% / 0% |
| 20 m | wrist | 0.55 | 12% | 15% | 0.05 s | 1.04 m | 13% | 44% / 6% |
| 25-36 m | wrist | 0.72-1.10 | 1 of 180 | 0% | 0.05 s | 1.05-1.11 m | 0% | - / 1% |
| 12-36 m | slap 48 m/s | 0.18-0.70 | 0 of 360 | 0% | 0.02 s | 0.30-1.11 m | 0% | - / 0% |
| 20 m | rocket 39 m/s | 0.45 | 23% | 40% | 0.05 s | 0.68 m | 38% | 58% / 0% |
| 25 m | rocket | 0.55 | 22% | 62% | 0.40 s | 0.39 m | 0% | 16% / 30% |
| 30 m | rocket | 0.67 | 18% | 90% | 0.52 s | 0.35 m | 0% | 19% / 17% |
| 36 m | rocket | 0.82 | 25% | 92% | 0.63 s | 0.34 m | 0% | 24% / 40% |

"Stood still": it slid less than 15 cm and had no limb out 0.05 s before the puck arrived. The share that stood still
is the share read late, to the shot.

Reading it:
- **It is the late read, not a miss and not only the picture.** From 12 to 20 m, snap and wrist: 58 of 360 read late,
  38 of those goals; 302 read on time, 7 goals. A slap is never read late (its wind-up is seen) and never scores.
- **The owner's logs say the same.** 67 on-target shots from 14 m or more in matches: 14 goals (21%). In 9 of the 14
  the goalie moved under 25 cm in the half second of flight. In the 47 saves it always moved, 0.7-1.0 m in the middle.
- **Past 24 m** nothing is read late (`LATE_FADE`), so nothing scores but the rocket. The rocket from 25 m and more is
  read 0.4-0.6 s after it leaves, with 0.15 s left: the goalie gets 35 cm.
- **#274's cap works** ("always in time to move"): from 25 m on, no rocket met a goalie that stood still. Inside 22 m
  the cap doesn't apply, and that is where the statues are.
- **Even a save may not look like a reaction.** While it slides, the view plays the one looped standing clip
  (`skater_view.gd:381-383`): the body glides a metre in a fifth of a second without a push, and the limb flicks out in
  0.07 s. Not checked on screen.

**How fast would a shot have to be?** (`--part=speed`: the four corners, a set goalie, read on time, no wind-up seen,
24 shots a cell; under each the flight time.)

| from | 34 m/s | 42 | 50 | 58 | 66 | 76 | 90 |
|---|---|---|---|---|---|---|---|
| 8 m | 4% (0.24 s) | 38% (0.19) | 46% (0.16) | 42% | 50% | 50% | 42% |
| 12 m | 0% | 0% | 0% (0.24) | 4% (0.21) | 46% (0.18) | 50% | 50% |
| 16 m | 0% | 0% | 0% | 0% | 0% (0.24) | 4% (0.21) | 8% (0.18) |
| 20 m | 0% | 0% | 0% | 0% | 0% | 0% | 0% (0.22) |
| 25, 30 m | 1 of 48 | 0% | 0% | 0% | 0% | 0% | 0% |

It is a cliff at about 0.19 s of flight, whatever the distance. Today's fastest shot is the slap at 48 m/s (the Ranger's;
the rocket up to 50). **For 329 this means: a "much faster" shot scores from where today's shots already nearly do
(inside 12 m), and from the blue line it would need over 100 m/s.**

### Complaint 2: stuck

`--part=stuck`: a dead puck on 125 spots round the net for 8 s, then the puck is taken to the far end and the goalie
gets 10 s to come home. `data/stuck.csv`. Case a, nobody near, two teammates to pass to in the neutral zone:

```
 m in front of     x:  -11  -8 -5.5 -3.5 -2.3   0  2.3  3.5  5.5   8   11
 the goal line
    -3.0                .   +    +    X    X    -   X    X    +    +    .
    -2.0                .   +    +    X    -    -   -    X    +    +    .
    -1.0                X   X    +    X    -    .   -    X    +    X    X
    -0.5                X   X    X    X    -    .   -    X    X    X    X
    -0.2                X   X    X    X    -    .   -    X    X    X    X
     0.1                X   X    X    X    -    -   -    X    X    X    X
     0.5                +   +    +    +    -    -   -    +    +    +    +
     1.0                +   +    +    +    -    -   -    +    +    +    -
     2.0                -   +    +    +    +    -   +    +    +    +    -
     4.0                -   +    +    +    +    +   +    +    +    +    -
     7.0                -   -    -    +    +    +   +    +    -    -    -
   + went, passed it, came home    X never came home    - stayed in    . no spot
```

- It skated out for 83 of the 125 and passed all 83. It never came home from 36: every puck less than 0.3 m in front
  of the goal line or behind it, outside the posts, unless the way home missed the post by a wide margin.
- **Where it ends up:** x = 2.5 m (1 m outside the post), 0.1 m behind the goal line, shuffling at under 1 m/s, in the
  skaters' skating pose, facing its own net's side.
- **The cause** (`goalie.gd:419-434`, `_waypoint`): skating back, it must go round the post when one end of its path is
  behind the goal line and the other in front. It heads for a point 0.5 m behind the line beside the post (line 431).
  Within 0.4 m of that it is given the point 0.5 m in front instead (432-433). As soon as it has moved 0.4 m toward
  that one (it is then 0.1 m behind the line, still "behind": the test is 0.3 m in front, line 423) it is given the
  first point again. It oscillates there for good.
- **What ends it** (`_roam`, 291-304): a shot read as on net (293-295), any stoppage (216), or a new puck to skate out
  for. Nothing else: there is no time limit on the skate back.
- **In bot matches** (`--part=games`, 10 games, seed 100): 3 trips out, 1 of them stuck for 12.8 s at (-2.5, -0.1).
  No goal against. Bots crowd loose pucks, so trips are rare; a person's games have more dump-ins.
- **In the owner's logs**: one match of the 16 Dec 13:39 session, the Realm's goalie at (-2.5, -0.1) for 14.0 s and at
  (2.5, -0.1) for 20.25 s, logged as "skate", with the puck up to 59 m away. Both followed a trip to a puck beside
  the net.

**Prototype 1** (`prototypes/1_skate_back.patch`, 7 lines in `_waypoint`): once it is outside the post, or at the near
point, it goes on to the far point and is never sent back. Never home: 36 of 83 before, **0 of 83** after.

Two more of the same kind:
- **It stands over a puck it has "left".** `_roam_play` leaves a dead puck for a teammate within 6 m (471-473, 484-492)
  and sets the skate back. Next tick the puck still lies there and it is still first to it, so it sets out again
  (299-301) and leaves it again: 48 `goalie_out` / `goalie_play` pairs in under a second in the owner's log, and for as
  long as the teammate (a person, perhaps) doesn't come. Staged: at 2 of 125 spots with a teammate standing 5.5 m off.
  Prototype 1 also has it remember the puck it left: 0 of 125.
- **In its stance it drifts outside the post.** Against a carrier in the corner in front of the goal line it follows
  the line from the puck to the middle of the net, and stepping out to cut the angle isn't clamped to the posts
  (247-248: the clamp is skipped when `cut_angle` answered). 2.3% of all goalie time in bot matches, up to 0.8 m
  outside the post (2.31 m from the middle). In the owner's logs 15 spells of it, up to 2.5 s. No goal came of it in 62,
  but a pass to the slot then has the whole net. A real goalie seals the post here.

### Complaint 3: dump-ins

`--part=dump --n=8`: from the red line, 10 s each. Alone: nobody chases. Race: six bots, defenders nearer. Beaten: the
attackers get there first. `data/dump.csv`.

| dump | what the puck does | what ours does | a real goalie |
|---|---|---|---|
| Rimmed hard (LT, 34 m/s) or soft (A, 24 m/s) along the side boards | Rounds the corner, passes behind the net at 10-20 m/s, carries on up the far side. | Nothing. Round untouched 45 of 48. Later, when it has stopped, it may skate to it (6 of 16 alone) and then gets stuck (all 6). | Goes behind the net early, stops it against the boards, leaves it for a defender or moves it on. Lets a hard high one go. |
| Into the corner, hard | Bounces out toward the slot or the far side. | Stays in (48 of 48 with skaters about). | The same. |
| Into the corner, soft | Dies in the corner. | Alone, goes and passes (7 of 8). With anyone about, stays. | Stays, or beats a slow forechecker to it. |
| At the net, hard or soft (LT) or a pass (A) | Arrives at 9-24 m/s along the ice. | Saves it (71 of 72) and kicks a rebound out past its crease, then skates out after its own rebound and passes: 54 of 72. Froze it 9 times. | Stops it dead with the stick or catches it. Nobody near: sets it for a defender. Pressure: freezes it. |
| Just wide of the net (LT) | Off the end boards, back out in front or round. | Stays; alone, sometimes goes after it and gets stuck (2 of 8). | Reads it off the boards, steers it to a corner. |

The costly one is the dump at the net with the attackers first in ("beaten", 24 dumps): it passed 20 times, up the ice
to a defender who was behind the forecheckers. An attacker had the puck first 23 times, and 7 were goals within 10 s.

Causes:
- **The rim is invisible to it.** `roam_plan` projects the puck in a straight line and stops at the boards
  (goalie.gd:363-369), and won't go for a puck faster than 10 m/s where it would meet it (`ROAM_PUCK`, 380).
- **An easy puck is saved like a shot.** `save` holds only a puck under 7 m/s (883); a 10 m/s dump along the ice comes
  off the pads at `READ_KEEP` and lands just outside `COVER_ZONE` (3 m), where it may not be covered.
- **Its pass ignores who is coming.** `_roam_play` picks the open teammate furthest up the ice (462-466); the lane
  test looks only at where opponents stand now (`_lane_blocked`), and the pass is slow (18 m/s at most, 499).
- **Covering is allowed anywhere within 12 m** when pressed (469-470, 481-483).

**Prototype 4** (`prototypes/4_stop_the_rim.patch`, on top of 1): `roam_plan` flies a copy of the puck with its own
physics, boards and all, and behind the net a puck up to 24 m/s may be stopped.

| rim | round behind the net untouched, before | after | who has it first, after |
|---|---|---|---|
| soft, alone | 8 of 8 | 1 of 8 | a defender 7 of 8, off the goalie's pass |
| soft, race | 7 of 8 | 0 of 8 | defender 5, goalie 1, attacker 2 |
| soft, beaten | 8 of 8 | 0 of 8 | **attacker 8 of 8, 6 goals** (none before) |
| hard, all | 22 of 24 | 19 of 24 | it goes out 24 of 24 and is too late for 19 |

So the look-ahead works, and the judgment round it is the real job: with attackers first in, going out and passing
gives up a goal three times in four. The prototype also slows the sim (a 20-game run did not finish in its usual time).

### Other faults found on the way

- **A pass at the net** (`--part=net`): A's pass along the ice at the far corner scored 168 of 192 from 8 to 29 m; the
  same puck as a shot 5 of 192. Known from `docs/ceiling/shots.md`. **Prototype 2** (`2_read_any_puck_at_the_net.patch`:
  any loose puck coming at the net at 6 m/s or more is read like a shot, 0.05 s later): **0 of 192**. A 20-game bot run
  gave save % 68.9 against 70.3 and 7.3 goals against 6.8, inside what 20 games wobble by (about 2 points): 2 goals in
  each run came from no shot at all. Bots don't do this, people will.
- **The Cleric's guided shot aimed away from the net**: its own section below.
- **A shot off a teammate's body in front**: 0 goals in 67. Fine.
- **The screen is nearly worthless past 16 m**: through a skater 3 m in front, on-time shots from 16-25 m scored 0-16%.
- **Rebounds**: the newer build (6d76723) already has the goalie hold a shot it read and met with its body, and sends
  read saves wider. Nothing more is proposed for shots here; what is left is the slow dump along the ice that comes off
  a pad (4a below), which that change does not cover. On the newer build's code the long, stuck and guided parts gave
  the same numbers to the shot as above (rerun 17 Dec); dump, net, speed and the bot runs were not rerun on it.
- **`read_late` is never cleared for a pass** (`_let_go`'s pass branch, match.gd:3545-3549). Harmless today because a
  pass is never read; it would matter the day prototype 2 is built.

### The Cleric's guided shot aimed away from the net

The owner, 17 Dec: "I'd rather improve the goalie so it can stop this. A real nhl goalie would stop a shot on a 3 second
fixed path about 100% of the time". The shot stays as it is; this is about the goalie.

`--part=guided --n=6`: the Cleric, Y armed, straight out from the net, shot as a person shoots it (the crosshair's ray;
half snaps, half wrist shots), the lone AI goalie, 24 a cell. "Off": how far the goalie's middle was from the puck,
across the net, when the puck went in or was stopped.

| from | crosshair at the net | 70 degrees to the side | behind her and up | flight, behind and up | off, behind and up |
|---|---|---|---|---|---|
| 6 m | 0 of 24 | 24 of 24 | 24 of 24 | 0.27 s | 0.64 m |
| 8 m | 1 | 24 | 24 | 0.35 s | 0.32 m |
| 12 m | 5 | 5 | 24 | 0.53 s | 0.70 m |
| 18 m | 7 | 4 | 24 | 0.82 s | 0.69 m |
| 26 m | 0 | 0 | 24 | 1.20 s | 0.71 m |
| 36 m | 0 | 0 | 24 | 1.72 s | 0.72 m |

Aimed behind her and up it scores every time from anywhere, with up to 1.7 s in the air. The same on the newer build.

**Why the goalie misses it**
- **It reads a straight line that the puck is not on.** `Goalie.read_vel` (goalie.gd:791-794) answers for a guided
  puck: its speed, straight from where it is now to the corner it is bound for. `shot_line` (504), `cross` and
  `arrive_in` (the save move's where and when) all use that. So the goalie stands on the line from the puck to the
  corner and faces along it, the whole flight long.
- **The puck comes in from somewhere else.** `Match._guided_shot` (match.gd:2713) lets it leave up to 52 degrees off
  that line (`GUIDE_OFF`), and `Puck.steer` bends it back with a turn that tightens as it nears the corner. Aimed
  away, it leaves at the full 52 degrees and high, flies a wide arc, and arrives across the goalie's front or dropping
  from above, about 0.7 m from the goalie's middle: past the outside of a pad or over a shoulder.
- **It reads height as a straight line too.** The straight read puts the puck at the corner's height all the way; the
  real one is 4-12 m up for most of a long flight and falls in. The move it picks is for the wrong height.
- **When**: it reads at its usual reaction time (0.08 s set) plus `GUIDE_LATE` 0.04 s. Time is not the problem: it has
  0.5 to 1.7 s and spends it standing in the wrong place.
- Aimed at the net the curve is slight and the straight read is nearly right: 13 of 144.

**Prototype 5** (`prototypes/5_follow_the_guided_shot.patch`): the goalie flies a copy of the guided puck with the
puck's own steering and physics (`seen_path`, as `Puck.would_score` does), stands in that path half a metre before
where it crosses the goal line, faces back along its last stretch (up the ice when it drops in from above), and times
and picks its save move from where and when that path meets it. Nothing else changed: the same reaction time, slide
speed and reach.

| behind her and up, goals | 6 m | 8 m | 12 m | 18 m | 26 m | 36 m |
|---|---|---|---|---|---|---|
| today | 24 of 24 | 24 | 24 | 24 | 24 | 24 |
| prototype 5 | 24 | 24 | 8 | 1 | 0 | 0 |
| flight | 0.27 s | 0.35 s | 0.5 s | 0.8 s | 1.2 s | 1.7 s |

70 degrees to the side: 24 / 24 / 5 / 3 / 0 / 0 (today 24 / 24 / 5 / 4 / 0 / 0). At the net: unchanged.

So from 18 m out, where it has the time, it is there: 1 goal in 144, the owner's "about 100%". From 12 m (half a
second) 8 of 24. From 6-8 m it still scores every time: it takes 0.2 s to read and has 0.25-0.35 s in all, which is the
"quick guided shot from close in" keeping its chance, though 24 of 24 is more than a chance.

**The fix to build** (change 3 in the list below)
1. `seen_path`, computed once when the guided shot leaves and again only if the guiding ends (`_guide_end`): the
   prototype recomputes it several times a tick and is seven times slower.
2. `shot_line`, `cross` and `arrive_in` read that path for a guided puck. Delete the straight read in `read_vel`.
3. For the close ones, cut the read's delay as the flight gets longer than a straight shot's: a puck curving for
   0.3 s has been visibly on its way for 0.3 s. I would scale the unread time by straight-line time over real
   flight time, and tune it until 6-8 m aimed away scores about what her shot aimed at the net does from there.
4. The same path for any puck that is not flying straight: `seen_path` is `Puck` physics, so a lob dropping in and a
   puck coming off the end boards cost nothing more (changes 4 and 8 use it too).

**Before / after test**: `goalie_probe.gd -- --part=guided --n=6` (1 min today). Before: the "today" row. Done when,
aimed behind and up, 18 m and beyond score at most 1 in 24, 12 m at most a third, at the net is unchanged, and
6-8 m is still above zero. Then `python tools/ceiling_shots.py sky --n=6` (4 min; `docs/ceiling/shots.md` has 82% from
behind her today) and sim_tests' goal grid. Nothing in bot matches should move: bots aim the guided shot at the net.

### Skating across (#356)

The owner: "I'd prefer if the goalie tried to match or predict the skater like a human. Then the shooter can maybe play a
mind game, slow down, and shoot the other direction." What was built: `docs/DESIGN.md`, "The goalie reads the skater".
`--part=across`: a Ranger skates across in front of the net at 6 m/s for 1.5 s with real stick and brakes, turns to the net
for the last 0.3 s, and takes a wrist shot (power 0.8) with the puck 5, 8 or 12 m out; 48 shots for each hand, way and
corner, so 192 a number here. Goals %, before (master 1372224; `--noread` gives the same) -> after. Ahead: the corner he
is skating to; back: the side he left. Past: where the goalie stood against the puck's line as the shot left, + his way
(- trailing him). "Stops dead": brakes 0.4 s (a stop) and stands 0.25 s; "bursts": stands, then skates across for the last 0.45 s.

| puck out | he | ahead, low | back, low | ahead, high | back, high | goalie past (m) |
|---|---|---|---|---|---|---|
| 5 m | shoots on the move | 94 -> **56** | 82 -> **53** | 40 -> 2 | 10 -> 36 | -0.15 -> +0.03 |
| 5 m | brakes 0.25 s first | 86 -> **34** | 83 -> **72** | 24 -> 0 | 18 -> 72 | -0.04 -> +0.22 |
| 5 m | brakes 0.35 s first | 88 -> **48** | 84 -> **78** | 24 -> 1 | 17 -> 61 | +0.01 -> +0.28 |
| 5 m | cuts back 0.25 s first | 91 -> **45** | 90 -> **72** | 26 -> 0 | 14 -> 62 | -0.08 -> +0.15 |
| 5 m | cuts back 0.35 s first | 88 -> **47** | 82 -> **69** | 34 -> 3 | 16 -> 58 | -0.05 -> +0.18 |
| 5 m | stops dead, stands 0.25 s | 44 -> **32** | 48 -> **60** | 4 -> 2 | 20 -> 36 | +0.07 -> +0.20 |
| 5 m | bursts across | 47 -> **47** | 43 -> **43** | 10 -> 10 | 11 -> 11 | -0.09 -> -0.09 |
| 8 m | shoots on the move | 1 -> **26** | 0 -> **32** | 0 -> 4 | 0 -> 23 | -0.14 -> +0.04 |
| 8 m | brakes 0.25 s first | 0 -> **22** | 1 -> **53** | 0 -> 2 | 0 -> 47 | -0.04 -> +0.22 |
| 8 m | brakes 0.35 s first | 0 -> **22** | 1 -> **57** | 0 -> 7 | 0 -> 40 | +0.02 -> +0.28 |
| 8 m | cuts back 0.25 s first | 1 -> **23** | 1 -> **56** | 0 -> 4 | 0 -> 43 | -0.08 -> +0.15 |
| 8 m | cuts back 0.35 s first | 0 -> **22** | 0 -> **45** | 0 -> 6 | 0 -> 39 | -0.05 -> +0.18 |
| 8 m | stops dead, stands 0.25 s | 1 -> **1** | 0 -> **0** | 0 -> 0 | 0 -> 0 | +0.06 -> +0.18 |

Standing still: no goals from anywhere, before or after; bursting across from 8 m: none. From 12 m: none, before or after. By hand and way: `docs/goalies/data/across.csv`.
- Before, nothing he did with his skates mattered: from 5 m a goalie still sliding was beaten at both low corners, from
  8 m at neither.
- Now shooting on the move from 5 m is about a coin toss either way, and braking or cutting back first opens the side
  the goalie left (about 3 in 4; the side it slid to 1 in 3 to 1 in 2). From 8 m a shot on the move goes in about 1 in 4,
  the mind game about every other time.
- Stopping dead: from 5 m the side it left goes in 60% (48 before), the side it slid to 32% (44). It sees he has stopped
  after 0.1-0.22 s, is back on his line 0.2 s later and set on the way: set at the shot 59% of the time (49 before). Toned
  down at the owner's word: first it edged back slowly and went in 94%, set 1 time in 5.
- Bursting across from standing is exactly as before (the goalie plays the puck, no early read).

## 3. What to change, ranked

Save % on this version: 70.3 on seed 100 (20 games, run here; `CLAUDE.md` has 69.1 for the commit before), 6.8 goals a
game, 25 goals from 8 m or more. On the newer build the coordinator reports 72.8 and 4.8. Target about 75. One 20-game
run wobbles by about 2 points, so the bot-match figures below show direction, not size.

| # | change | the player sees | where | size | save % | risk |
|---|---|---|---|---|---|---|
| 1 | **The skate-back trap** (328) and the "left" puck | The goalie always comes straight home. | `_waypoint` 419-434; `_roam` 299; a time limit on mode 2 as a belt | XS | none | Low. Prototype 1: 36 of 83 to 0. |
| 2 | **Long shots without dice** (with 329) | No more goalies frozen for no reason. Long goals come from a screen, a pass across, or a perfect shot. | `LATE_MAX` 141; `ai_move` 715-717; 329's shot in `match.gd` | S-M | +2 to 3 at first (#270's own figure), then tuned back | Medium: long goals vanish until the earned ways are tuned in. |
| 3 | **Follow a puck it can see** (the guided shot) | The goalie glides to the post the curving puck is coming to and is set there. From range it is stopped. | `read_vel` 791, `shot_line` 504, `cross`, `arrive_in`; a cached `seen_path` | S-M | none in bot games | Low-medium. Prototype 5: 24 of 24 to 0-1 of 24 from 18 m out. Close in needs step 3 above. |
| 3b | **Read any puck going in** | A pass at the corner is saved like a shot. Tips and bounces get a save attempt. | `shot_line` 506, `ai_move` 706, clear `read_late` on a pass | S | none in bot games | Low. Prototype 2: 168 of 192 to 0. Takes a cheap trick from people who found it. |
| 4 | **Dump-ins** in three steps: (a) an easy puck is stopped dead; freeze only with an opponent within about 1 s, else set it; no cover beyond the crease, clear it instead. (b) Pass only to a teammate no opponent can step in front of, else leave it or put it round the boards. (c) Stop rims, going only when it is back before an opponent can shoot. | The goalie plays the puck like a third defender, and stays home when it should. | `save` 883; `_roam_play` 445-499; `roam_plan` 347-406 | M | small either way | Medium-high for (c): done naively it gave 6 goals in 8. Do (a) and (b) first. |
| 5 | **Seal the post** | With the puck in the corner the goalie is on its post, not outside it. | clamp at 247-248 for `cut_angle` too; below about 20 degrees off the goal line, hug the post | S | small, up | Low. Watch wrap-arounds (#283). |
| 6 | **A visible reaction** | A push and a slide across, a drop into the butterfly slide when late, the head following the puck. | goalie clips in `tools/skaters/skate_poses.py`, `skater_view.gd:381` | M (art) | none | Needs the owner's eyes. |
| 8 | Look-ahead with the boards for everything (rebounds off the end boards too) | It turns to a puck coming back off the boards. | `roam_plan`, `step` | S after 4c | none | Cost: compute it when the puck's path changes, not every tick. |

### Change 2 and Sean's 329

His words: "Instead of slowing down the goalies reaction time when shooting from distance, make a small zone on the
shooting bar where if you get it in the 'perfect' zone it will do a significantly faster shot."

I agree with the first half and have a warning about the second.

- **Drop the roll** (`LATE_MAX` 0). It is the thing the owner is seeing, it cannot be earned, and it cannot be seen
  coming. #270 measured save % 74.6 / 71.1 without it against 70.4 / 68.9 with: about 3 points, in the direction of
  the target.
- **Speed alone will not replace it.** See the table above: the goalie needs 0.19 s, so the perfect shot helps only
  inside about 12 m, where shots already score. From 20 m no speed under 100 m/s scores.
- **So the perfect shot should also beat the reach, and say so on screen.** Three ways, any of which keeps his idea (the
  player earns it on the meter, nothing random):
  1. The perfect shot is misread more: add to `Puck.read_err` (as smoke and the sold fake do, match.gd:3533). The goalie
     moves, the wrong way or short. This looks best: a reaction that fails.
  2. The perfect shot's limb is late: the move starts later than `MOVE_LEAD` allows (102). The goalie slides but the
     glove is behind the puck.
  3. Keep `late_by` for the perfect shot only. It is the same frozen goalie as today, but earned. The easiest; the
     worst to look at.
- **Make the screen real** as the second earned way. **Prototype 3** (`3_no_dice_real_screens.patch`): no roll, and a
  screened shot is not seen until it is 80% of the way to the skater in the way (today a flat 0.05 s).

| through a screen 3 m in front, goals | 12 m | 16 m | 20 m | 25 m |
|---|---|---|---|---|
| snap, today | 14% | 10% | 18% | 8% |
| snap, prototype 3 | 20% | 2% | 0% | 0% |
| wrist, today | 15% | 12% | 12% | 10% |
| wrist, prototype 3 | 65% | 26% | 16% | 2% |
| slap, today | 80% | 22% | 14% | 0% |
| slap, prototype 3 | 80% | 74% | 80% | 72% |

  80% is too much (the share is the knob; about half would be my start), but it shows the screen can carry long-range
  scoring by itself: a heavy in front, a slap from the point. Bot matches with prototype 3, 20 games on seed 100: save %
  **70.8** (70.3), goals a game 6.3 (6.8), goals from 8 m or more 14 (25). Bots shoot only through clear lanes, so they
  hardly use screens; people would.
- **Leave the rocket's deadeye** as it is for now: it is an ability, it has #274's cap, and from 25 m its goalie always
  moves. From 12-20 m its late reads are the same statues; give it the same treatment as the perfect shot later.
- One more thing I tried and would not do: making the goalie wait for its reaction time before it follows a shot
  (today it follows at once). With the roll off it moved goals from range to 4-8 m (76 against 61) and save % was 68.6.

### Order of work

1 now (it is a bug, and it is in the owner's games). 3 and 3b next (they share the code: what the goalie reads a puck
from). 2 with Sean, since 329 is his.
4a and 4b, then 5. 4c and 6 after people have played those.

## The probe

`tools/goalie_probe.gd`, usage in its header. `--part=long | speed | net | curve | stuck | dump | post | games | across | all`, `--n=`,
`--part=guided`, `--seed=`, `--screen=3`, `--csv=docs/goalies/data`. A report, no pass mark: compare with the tables here. About 38 min
for everything.

## What I could not verify

- Anything on screen: whether a slide reads as a reaction, how the stuck goalie looks. Headless only.
- The owner's two hours with Sean: the logs on this PC hold 44 minutes of match play for 15-16 Dec; an online game
  hosted elsewhere is not logged here in full.
- Screens and passes across in real play: bots rarely make them, so their numbers are staged.
- The dump-in cases start from made-up positions; 8 trials a cell is enough to see 45 of 48, not to tune by.
- Prototype 5 in a match, and with a person in goal or skaters in the way; its close-in tuning (step 3) is a proposal,
  not tried.
- Prototype 4's effect on a full match (too slow to finish a 20-game run), and prototypes 1 and 2 against the full
  checks: each was run only against the probe and, for 2 and 3, one 20-game bot run.
- From the research: no published save percentage for screened shots alone, no count of goalie puck touches, and the
  NHL rulebook itself could not be opened (rule summaries are from secondary sources).
