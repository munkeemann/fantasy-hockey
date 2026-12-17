# The shot simulator (#170): one full run

**Since #217 the tool shoots the game's own three shots** (`snap`, `wrist50`, `wrist100`, `slap`): the newest run and
its reading are in "After #217" at the end of this page, and `docs/shots/shot_sim.csv` holds its rows. The first run
below is kept as it was: then the game had one shot (`game35` / `game70` / `game100`) and snap, wrist and slap were
only the tool's model.

**Since #329** (17 Dec) there are two more, `pwrist` and `pslap`, the perfect shots, and no plain shot is read late by a
roll. The runs below are from before: `docs/DESIGN.md`, "Perfect shots (#329)", has the numbers after.

The owner: "make a simulator to test different types of shots. snap, wrist, and slap. then from different angles,
aimed at different "holes" on the goalie. I have some ideas about weak spots that are being exploited."

`tools/shot_sim.gd` puts one shooter alone against the goalie, whose AI plays as it does in matches. The goalie settles
against the carrier for 1.5 s, cutting the angle as usual, then reads the shot. The shooter fires from 18 spots at 9
holes round the goalie, a few times each with a little jitter. The run below used the master of 14 Dec (after the
class-ability puck hook, ticket 160), the Sniper shooting (top speed 38 m/s), 6 trials per cell, the goalie set and then
moving: 11,664 shots in about 10 minutes. It wrote `docs/shots/shot_sim.csv`, one row per type x spot x hole x goalie.

```
$GODOT --headless --path . --script res://tools/shot_sim.gd -- --trials=6 --both --csv=docs/shots/shot_sim.csv
```

## Read this first: what the tool models

- **The game has one shot.** LT's meter sets the speed (`Match.shot_speed_for`: 22 m/s at the bottom, the class's
  top speed at the top). The goalie reads every shot from the moment the puck leaves the stick. The `game35`, `game70`
  and `game100` rows are exactly that shot at 35%, 70% and 100% of the meter. **They are what happens in the game
  today.**
- **Snap, wrist and slap are this tool's model**, taken from the ideas in `docs/GAME_DESIGN.md` ("Skill moves", ticket
  108). None of them is in the game. Each one has a speed, a lift and a warning. The warning is the time the goalie
  sees the shot coming before the puck leaves (the wind-up). It comes straight off the goalie's read and slide times
  (`Goalie.read_at` / `react_at`). Snap: 70% of the meter, no warning. Wrist: 50%, 0.06 s. Slap: full power, 0.25 s,
  never read late, and it crosses the goal line at most 1.2 m up. These numbers are Claude's.
- **Holes** are points just past the edges of the goalie's parts (`Goalie.parts`) as it stands when the shot leaves.
  They are given in the goalie's own terms: the glove is on its left, the blocker on its right. The pad holes (`pad_l`,
  `pad_r`) are along the ice just outside each pad. `short` and `long` are the gaps between its outer edge and the near
  or far post, 0.85 m up. From straight on, `short` is the glove side. Every shot is aimed at the goal line, in line
  with its hole and kept inside the net. A hole that is only open on a line over the bar or wide of a post is not
  really there from that spot.
- **Time** is the time the goalie had: its warning plus the puck's flight until it reached the goalie.
- **Moving:** the goalie slides across at 4 m/s as the shot leaves. The hole is placed where the goalie is at that
  moment, and the goalie keeps sliding. So in the moving runs the low holes are hit by chance, not by aim: read those
  rows as "a shot at a goalie that is still moving", not as an aimed hole.

## What it found (Claude's reading)

1. **The five-hole against a set goalie is the exploit.** From 5 m, every shot of today's game (`game35`, `game70`,
   `game100`) goes in 6 times out of 6 from all five angles, with 0.09-0.13 s for the goalie. From 8 m a full-meter
   shot still scores every time from every angle. There are two reasons. First, the pads leave 14 cm
   between them (`STAND` `pad_l` -0.07 and `pad_r` 0.07, above the stick's 0.10 m), and a puck counts as a point, with
   no width. Second, the goalie closes that gap only with its FIVE move, which is fully out only `MOVE_REACT_SET` +
   `MOVE_OUT` = 0.23 s after the release. Squaring up (`shot_line`) slides the goalie to put the puck's line through
   its middle, which is exactly where the gap is. Over every type and spot, the five-hole lets in 56% of shots against
   a set goalie. No other hole lets in more than 11%.
2. **The low corners from straight out at 8 m.** `pad_l` and `pad_r` from `straight-8` score 6 of 6 at full meter,
   and `pad_r` 6 of 6 at 70%. The snap model scores 6 of 6 on `pad_l` there too.
3. **Slow shots from the point.** From 18 m straight out, `game35` scores 3 of 6 on `pad_l` and 5 of 6 on `pad_r`.
   The wrist model scores 4 of 6 and 5 of 6 there. The five-hole from 18 m goes in a third to two thirds of the time,
   even for the slap model with 0.45 s to react. A likely reason (not yet checked): the save move is timed from when
   the goalie reads the shot, not from when the puck arrives. The limb is held out until `MOVE_HOLD` (0.45 s) and then
   comes back, so on a slow or early-read shot from far out the limb is on its way back when the puck gets there.
4. **The blocker side from 45 degrees at 8 m.** `blocker_high` from `blocker45-8` scores 6 of 6 at full meter (4 of 6
   for the snap model).
5. **A goalie that is still moving gives up the low holes.** Nothing scores 90% when it moves. Its weakest holes are
   the low ones: the pads 23%, `blocker_low` 21%, `glove_low` 19%. From 5 m the low holes and the sides go in 44-50%.
   Against a set goalie those same holes let in 4-11%.

How the types compare (all spots and holes, goalie set / moving), save %: `game100` 84.4 / 79.2, `game70` 85.7 / 80.1,
`game35` 89.8 / 83.5, snap 84.6 / 79.4, wrist 90.6 / 84.7, slap 97.0 / 94.2. With the warning modelled the way
GAME_DESIGN describes it, the slap shot hardly ever scores without a screen, and the snap shot plays like today's shot
at 70%.

## The run's output

```
shot_sim (#170): Sniper shooting (top 38 m/s), 18 spots x 9 holes x 6 types x 6 trials, goalie set/moving
THE SHOT TYPES ARE THIS TOOL'S MODEL (the game has one shot; see the header of tools/shot_sim.gd):
  snap     33.2 m/s  warning 0.00 s  tap and let go: 70% of the meter, no wind-up to read
  wrist    30.0 m/s  warning 0.06 s  half the meter; the goalie sees the puck drawn back (0.06 s)
  slap     38.0 m/s  warning 0.25 s  full meter; a 0.25 s wind-up the goalie reads; flat (crosses at most 1.2 m up)
  game35   27.6 m/s  warning 0.00 s  today's shot, 35% of the meter
  game70   33.2 m/s  warning 0.00 s  today's shot, 70% of the meter
  game100  38.0 m/s  warning 0.00 s  today's shot, full meter
11664 shots in 616.4 s

==== goalie set ====
Maps: goal % of on-target shots per spot (rows) and hole (columns); x = every shot missed (a post or the bar)
snap     spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5          100    0    0    0    0   33   17    0   50
         glove45-5           100    0    0    0    0    0    0   17    0
         blocker45-5         100    0    0    0    0    0    0    0   33
         glove-sharp-5       100   33    0    0    0    0    0    0    0
         blocker-sharp-5     100    0    0    0    0    0    0    0    0
         straight-8           83    0   17   50   50  100   67   50   83
         glove45-8           100    0   33    0   33   33   50    0    0
         blocker45-8         100    0    0   67   83    0  100    0    0
         glove-sharp-8        67    x    0    0    0    0    0    0    0
         blocker-sharp-8      83    0    0    0    0    0    0    0    0
         straight-12          67   17    0    0    0    0   17   33    0
         glove45-12           33    0    0    0    0   17    0    0    0
         blocker45-12         67    0    0    0    0    0    0    0    0
         glove-sharp-12       50    0    0    0    0    0    0    0    0
         blocker-sharp-12     33    0    0    0    0    0    0    0    0
         straight-18           0    0    0    0    0    0    0    0    0
         glove45-18           50   33    0    0    0    0    0    0    0
         blocker45-18         83    0    0    0    0    0    0    0    0
wrist    spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5           83    0   17   33    0   17   50    0   17
         glove45-5           100    0   33    0    0   67   50    0    0
         blocker45-5         100    0    0   17   17    0   67    0    0
         glove-sharp-5       100    0   50    0    0    0    0    0    0
         blocker-sharp-5     100    0    0    0    0    0    0    0    0
         straight-8           67    0    0    0    0    0    0    0    0
         glove45-8            17    0   17    0    0    0    0    0    0
         blocker45-8           0    0    0    0    0    0    0    0    0
         glove-sharp-8         0    0    0    0    0    0    0    0    0
         blocker-sharp-8       0    0    0    0    0    0    0    0    0
         straight-12          50   17    0    0    0    0   17    0    0
         glove45-12           67    0    0    0    0    0    0    0    0
         blocker45-12          0    0    0   17    0    0    0    0    0
         glove-sharp-12       33    0    0    0    0    0    0    0    0
         blocker-sharp-12      0    0    0    0    0    0    0    0    0
         straight-18          50    0    0    0    0   67   83    0    0
         glove45-18           33    0    0    0    0    0    0    0    0
         blocker45-18         33    0    0    0    0    0    0    0    0
slap     spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5           50    0    0    0    0    0    0    0    0
         glove45-5            33    0    0    0    0    0    0    0    0
         blocker45-5           0    0    0    0    0    0    0    0    0
         glove-sharp-5        33    0   50    0    0    0    0    0    0
         blocker-sharp-5      33    0    0    0    0    0    0    0    0
         straight-8            0    0    0    0    0    0    0    0    0
         glove45-8             0    0   17    0    0    0    0    0    0
         blocker45-8           0    0    0    0   33    0    0    0    0
         glove-sharp-8         0    0    0    0    0    0    0    0    0
         blocker-sharp-8       0    0    0    0    0    0    0    0    0
         straight-12          33    0    0    0    0    0    0    0    0
         glove45-12           17    0    0    0    0    0    0    0    0
         blocker45-12         17    0    0    0   17    0    0    0    0
         glove-sharp-12        0    0    0    0    0    0    0    0    0
         blocker-sharp-12      0    0    0    0    0    0    0    0    0
         straight-18          33    0    0    0   33    0    0    0    0
         glove45-18           33    0    0    0   17    0    0    0    0
         blocker45-18         33    0    0    0    0    0    0    0    0
game35   spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5          100    0    0    0    0    0    0    0    0
         glove45-5           100    0    0    0    0    0    0   50    0
         blocker45-5         100    0    0    0    0    0    0    0   33
         glove-sharp-5       100   33    0    0    0    0    0   17    0
         blocker-sharp-5     100    0    0    0    0    0    0    0    0
         straight-8           83    0    0    0   17   33   50    0    0
         glove45-8            67    0   33    0    0   50    0    0    0
         blocker45-8          67    0    0   67   33    0   17    0    0
         glove-sharp-8        67    0    0    0    0    0    0    0    0
         blocker-sharp-8      17    0    0    0    0    0    0    0    0
         straight-12          17    0    0    0    0    0    0    0    0
         glove45-12           17    0    0    0    0    0    0    0   17
         blocker45-12         33   17    0    0    0    0    0    0    0
         glove-sharp-12       17    0    0    0    0    0    0    0    0
         blocker-sharp-12      0    0    0    0    0    0    0    0    0
         straight-18          33    0    0    0    0   50   83    0    0
         glove45-18           33    0    0    0    0    0    0    0    0
         blocker45-18         67    0    0    0    0    0    0    0    0
game70   spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5          100    0    0    0    0   17    0    0    0
         glove45-5           100    0    0    0    0   17    0    0    0
         blocker45-5         100    0    0    0    0    0    0    0   33
         glove-sharp-5       100   50    0    0    0   17    0    0    0
         blocker-sharp-5     100    0    0    0    0    0    0    0    0
         straight-8           83    0   33   50   67   67  100   17   67
         glove45-8           100    0   50    0   17   67   50    0    0
         blocker45-8          67    0    0   50   50    0   67    0    0
         glove-sharp-8        83    0    0    0    0    0    0    0    0
         blocker-sharp-8     100    0    0    0    0    0    0    0    0
         straight-12          33    0    0    0    0    0   17    0   17
         glove45-12           50   33    0   17    0    0    0    0   17
         blocker45-12          0    0    0    0    0    0    0    0    0
         glove-sharp-12       33    0    0    0    0    0    0    0    0
         blocker-sharp-12     17    0    0    0    0    0    0    0    0
         straight-18          50    0    0    0    0    0   17    0    0
         glove45-18           17   17    0    0   17   33    0    0    0
         blocker45-18         67    0    0    0    0    0   17    0    0
game100  spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5          100    0    0    0    0   33    0    0   33
         glove45-5           100   33    0    0    0   33    0   17    0
         blocker45-5         100    0    0    0    0    0    0    0    0
         glove-sharp-5       100   83   17    0    0    0    0   33    0
         blocker-sharp-5     100    0    0    0    0    0    0    0    0
         straight-8          100    0   33   67    0  100  100    0   50
         glove45-8           100    0   50    0    0  100   33    0    0
         blocker45-8         100    0    0  100    0    0  100    0    0
         glove-sharp-8       100    0    0    0    0    0    0    0    0
         blocker-sharp-8     100    0    0    0    0    0    0    0    0
         straight-12          50    0    0    0    0    0   17    0    0
         glove45-12           67   33   17   17    0    0   17    0    0
         blocker45-12         33   33    0    0    0    0    0    0    0
         glove-sharp-12       17    0    0    0    0    0    0    0    0
         blocker-sharp-12     17    0    0    0    0    0    0    0    0
         straight-18          67    0    0    0    0    0    0    0    0
         glove45-18           50   17    0    0    0    0    0    0    0
         blocker45-18         33    0    0    0    0    0    0    0    0

By type and hole (all spots): save %, goals / on target, misses, the average time the goalie had (s)
type     hole           save%    goals/on   miss   time
snap     five            26.9    79/108        0   0.24
snap     glove_high      95.1     5/102        6   0.24
snap     glove_low       97.1     3/105        3   0.23
snap     blocker_high    93.1     7/102        6   0.24
snap     blocker_low     90.5    10/105        3   0.24
snap     pad_l           89.8    11/108        0   0.23
snap     pad_r           85.7    15/105        3   0.24
snap     short           94.4     6/108        0   0.23
snap     long            90.7    10/108        0   0.24
snap     ALL             84.6   146/951       21   0.24
wrist    five            53.7    50/108        0   0.31
wrist    glove_high      99.1     1/107        1   0.31
wrist    glove_low       93.3     7/104        4   0.31
wrist    blocker_high    96.0     4/99         9   0.31
wrist    blocker_low     99.0     1/103        5   0.31
wrist    pad_l           91.7     9/108        0   0.31
wrist    pad_r           84.8    16/105        3   0.31
wrist    short          100.0     0/108        0   0.31
wrist    long            99.1     1/108        0   0.31
wrist    ALL             90.6    89/950       22   0.31
slap     five            82.4    19/108        0   0.44
slap     glove_high     100.0     0/108        0   0.44
slap     glove_low       96.3     4/107        1   0.44
slap     blocker_high   100.0     0/101        7   0.45
slap     blocker_low     94.3     6/105        3   0.44
slap     pad_l          100.0     0/108        0   0.44
slap     pad_r          100.0     0/108        0   0.44
slap     short          100.0     0/108        0   0.44
slap     long           100.0     0/108        0   0.44
slap     ALL             97.0    29/961       11   0.44
game35   five            43.5    61/108        0   0.28
game35   glove_high      97.2     3/108        0   0.29
game35   glove_low       98.0     2/102        6   0.28
game35   blocker_high    96.2     4/104        4   0.29
game35   blocker_low     97.1     3/103        5   0.28
game35   pad_l           92.6     8/108        0   0.28
game35   pad_r           91.3     9/104        4   0.28
game35   short           96.3     4/108        0   0.29
game35   long            97.2     3/106        2   0.29
game35   ALL             89.8    97/951       21   0.28
game70   five            33.3    72/108        0   0.24
game70   glove_high      94.2     6/103        5   0.24
game70   glove_low       95.1     5/103        5   0.23
game70   blocker_high    93.3     7/104        4   0.24
game70   blocker_low     91.5     9/106        2   0.23
game70   pad_l           88.0    13/108        0   0.23
game70   pad_r           85.2    16/108        0   0.23
game70   short           99.1     1/108        0   0.23
game70   long            92.5     8/107        1   0.24
game70   ALL             85.7   137/955       17   0.23
game100  five            25.9    80/108        0   0.21
game100  glove_high      88.9    12/108        0   0.20
game100  glove_low       93.3     7/105        3   0.20
game100  blocker_high    89.2    11/102        6   0.23
game100  blocker_low    100.0     0/104        4   0.20
game100  pad_l           85.2    16/108        0   0.21
game100  pad_r           85.7    15/105        3   0.21
game100  short           97.2     3/108        0   0.21
game100  long            95.4     5/108        0   0.21
game100  ALL             84.4   149/956       16   0.21

Weakest holes (all types and spots): goal % of on-target shots
  five           55.7%  (361 of 648, time 0.29 s)
  pad_r          11.2%  (71 of 635, time 0.28 s)
  pad_l           8.8%  (57 of 648, time 0.28 s)
  blocker_high    5.4%  (33 of 612, time 0.29 s)
  blocker_low     4.6%  (29 of 626, time 0.28 s)
  glove_low       4.5%  (28 of 626, time 0.28 s)
  glove_high      4.2%  (27 of 636, time 0.29 s)
  long            4.2%  (27 of 645, time 0.29 s)
  short           2.2%  (14 of 648, time 0.29 s)

Weakest spots and holes (all types together; at least 4 on target): the top 12
  straight-5 at five                88.9%  (32 of 36, time 0.16 s)
  glove45-5 at five                 88.9%  (32 of 36, time 0.16 s)
  blocker-sharp-5 at five           88.9%  (32 of 36, time 0.16 s)
  glove-sharp-5 at five             88.9%  (32 of 36, time 0.16 s)
  blocker45-5 at five               83.3%  (30 of 36, time 0.16 s)
  straight-8 at five                69.4%  (25 of 36, time 0.21 s)
  glove45-8 at five                 63.9%  (23 of 36, time 0.21 s)
  blocker45-8 at five               55.6%  (20 of 36, time 0.21 s)
  blocker45-18 at five              52.8%  (19 of 36, time 0.54 s)
  glove-sharp-8 at five             52.8%  (19 of 36, time 0.21 s)
  straight-8 at pad_r               52.8%  (19 of 36, time 0.21 s)
  blocker-sharp-8 at five           50.0%  (18 of 36, time 0.21 s)

Likely exploits: a type, spot and hole that scores 90% or more (at least 4 on target)
  snap     straight-5         five          100.0%  (6 of 6, time 0.10 s)
  snap     glove45-5          five          100.0%  (6 of 6, time 0.11 s)
  snap     blocker45-5        five          100.0%  (6 of 6, time 0.11 s)
  snap     glove-sharp-5      five          100.0%  (6 of 6, time 0.11 s)
  snap     blocker-sharp-5    five          100.0%  (6 of 6, time 0.12 s)
  snap     straight-8         pad_l         100.0%  (6 of 6, time 0.17 s)
  snap     glove45-8          five          100.0%  (6 of 6, time 0.17 s)
  snap     blocker45-8        five          100.0%  (6 of 6, time 0.17 s)
  snap     blocker45-8        pad_r         100.0%  (6 of 6, time 0.17 s)
  wrist    glove45-5          five          100.0%  (6 of 6, time 0.18 s)
  wrist    blocker45-5        five          100.0%  (6 of 6, time 0.18 s)
  wrist    glove-sharp-5      five          100.0%  (6 of 6, time 0.18 s)
  wrist    blocker-sharp-5    five          100.0%  (6 of 6, time 0.18 s)
  game35   straight-5         five          100.0%  (6 of 6, time 0.13 s)
  game35   glove45-5          five          100.0%  (6 of 6, time 0.13 s)
  game35   blocker45-5        five          100.0%  (6 of 6, time 0.13 s)
  game35   glove-sharp-5      five          100.0%  (6 of 6, time 0.13 s)
  game35   blocker-sharp-5    five          100.0%  (6 of 6, time 0.13 s)
  game70   straight-5         five          100.0%  (6 of 6, time 0.11 s)
  game70   glove45-5          five          100.0%  (6 of 6, time 0.10 s)
  game70   blocker45-5        five          100.0%  (6 of 6, time 0.11 s)
  game70   glove-sharp-5      five          100.0%  (6 of 6, time 0.11 s)
  game70   blocker-sharp-5    five          100.0%  (6 of 6, time 0.11 s)
  game70   straight-8         pad_r         100.0%  (6 of 6, time 0.17 s)
  game70   glove45-8          five          100.0%  (6 of 6, time 0.17 s)
  game70   blocker-sharp-8    five          100.0%  (6 of 6, time 0.17 s)
  game100  straight-5         five          100.0%  (6 of 6, time 0.09 s)
  game100  glove45-5          five          100.0%  (6 of 6, time 0.10 s)
  game100  blocker45-5        five          100.0%  (6 of 6, time 0.10 s)
  game100  glove-sharp-5      five          100.0%  (6 of 6, time 0.10 s)
  game100  blocker-sharp-5    five          100.0%  (6 of 6, time 0.09 s)
  game100  straight-8         five          100.0%  (6 of 6, time 0.14 s)
  game100  straight-8         pad_l         100.0%  (6 of 6, time 0.15 s)
  game100  straight-8         pad_r         100.0%  (6 of 6, time 0.15 s)
  game100  glove45-8          five          100.0%  (6 of 6, time 0.14 s)
  game100  glove45-8          pad_l         100.0%  (6 of 6, time 0.15 s)
  game100  blocker45-8        five          100.0%  (6 of 6, time 0.15 s)
  game100  blocker45-8        blocker_high  100.0%  (6 of 6, time 0.15 s)
  game100  blocker45-8        pad_r         100.0%  (5 of 5, time 0.15 s)
  game100  glove-sharp-8      five          100.0%  (6 of 6, time 0.14 s)
  game100  blocker-sharp-8    five          100.0%  (6 of 6, time 0.14 s)
  41 in all

==== goalie moving ====
Maps: goal % of on-target shots per spot (rows) and hole (columns); x = every shot missed (a post or the bar)
snap     spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5            0    0   50   50   50   50   50   50   50
         glove45-5             0   50   50    0   50   50   50   50   33
         blocker45-5           0    0   17   50    0   50   50    0   50
         glove-sharp-5         0   17   33    0    0   33    0   50    0
         blocker-sharp-5       0    0    0    0    0    0    0    0    0
         straight-8            0   50   50   50   50   50   50   50   50
         glove45-8             0   50   50   50   50   50   50   50   50
         blocker45-8           0   50   50   50   50   50   40   33   50
         glove-sharp-8         0    0    0    0    0    0   50    0    0
         blocker-sharp-8       0    0    0    0    0   50    0    0    0
         straight-12           0    0    0    0   50   17    0   17   50
         glove45-12            0   33   33   17    0    0   17    0    0
         blocker45-12          0    0    0   17   33    0   17    0   33
         glove-sharp-12        0    0    0    0    0    0    0    0    0
         blocker-sharp-12      0    0    0    0    0    0    0    0    0
         straight-18          50   17    0    0    0   33   17    0   33
         glove45-18           83   50   17   33    0   17   33    0    0
         blocker45-18         67   83    0   33    0   17   17    0    0
wrist    spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5            0    0   50   50   50   50   50   50   50
         glove45-5             0   50   50    0   50   50   50   50   50
         blocker45-5           0    0   50   50   50   50   50    0   50
         glove-sharp-5         0   33   17    0    0   17    0   17    0
         blocker-sharp-5       0    0    0    0    0   17    0    0    0
         straight-8            0   33   17   17   50   50   50   33   33
         glove45-8             0   17   50   17   50   50   33   33    0
         blocker45-8           0   17   17   33   50   17   40    0   33
         glove-sharp-8         0    0    0    0    0    0   17    0    0
         blocker-sharp-8       0    0    0    0    0   17    0    0    0
         straight-12           0   17    0    0   67    0    0   33    0
         glove45-12            0    0   50    0   50    0    0    0   33
         blocker45-12          0    0    0    0   33    0    0    0    0
         glove-sharp-12        0    0    0    0    0    0   17    0    0
         blocker-sharp-12      0    0    0    0    0    0    0    0    0
         straight-18          33    0    0    0    0    0   50    0    0
         glove45-18           50    0    0    0    0    0   33    0    0
         blocker45-18         33    0    0    0    0   50    0    0    0
slap     spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5            0    0   33    0   17   17   17   17   17
         glove45-5             0    0   50    0    0   33   17   17    0
         blocker45-5           0    0   17    0    0    0   17    0    0
         glove-sharp-5         0    0   17    0   17    0    0    0    0
         blocker-sharp-5       0    0    0    0    0   17    0    0    0
         straight-8            0    0   33    0    0    0    0    0    0
         glove45-8             0    0   50    0   17    0    0    0    0
         blocker45-8           0    0   17    0    0    0    0    0    0
         glove-sharp-8         0    0    0    0    0    0    0    0    0
         blocker-sharp-8       0    0    0    0    0    0    0    0    0
         straight-12           0    0   50    0   17    0    0    0    0
         glove45-12            0    0   33    0   33    0    0    0    0
         blocker45-12          0    0    0    0   33    0    0    0    0
         glove-sharp-12        0    0    0    0    0    0   33    0    0
         blocker-sharp-12      0    0    0    0    0   17    0    0    0
         straight-18          17    0    0    0    0   33   50    0    0
         glove45-18           33    0    0    0    0    0   50    0    0
         blocker45-18         67    0    0    0   17   17    0    0    0
game35   spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5            0    0   50   50   50   50   50   50   50
         glove45-5             0   50   33    0   50   50   50   50   17
         blocker45-5           0    0   17   50   17   50   50    0   50
         glove-sharp-5         0   33   33    0    0   17    0   17    0
         blocker-sharp-5       0    0    0    0    0    0    0    0    0
         straight-8            0   50   50   50   50   50   50   50   50
         glove45-8             0   50   50   50   50   50   50   50   33
         blocker45-8           0   50   33   50   50   50   40   33   50
         glove-sharp-8         0    0    0    0    0   25   50   17    0
         blocker-sharp-8       0    0    0    0    0   17    0    0    0
         straight-12           0    0    0    0   17    0   17    0    0
         glove45-12            0    0    0    0   33   17    0    0    0
         blocker45-12          0    0    0    0   17    0    0    0   17
         glove-sharp-12        0    0    0    0    0    0   33    0    0
         blocker-sharp-12      0    0    0    0    0   17    0    0    0
         straight-18          17    0    0    0    0   33   33    0    0
         glove45-18           50    0    0    0    0    0   17    0    0
         blocker45-18         33    0    0    0    0   33    0    0    0
game70   spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5            0    0   50   50   50   50   50   50   50
         glove45-5             0   50   50    0   50   50   50   50   33
         blocker45-5           0    0   17   50   17   50   50    0   50
         glove-sharp-5         0   20   17    0    0   17    0   17    0
         blocker-sharp-5       0    0    0    0    0    0    0    0    0
         straight-8            0   50   50   50   50   50   50   50   50
         glove45-8             0   50   50   50   50   50   50   50   50
         blocker45-8           0   50   50   50   50   50   25   33   50
         glove-sharp-8         0    0    0    0    0    0   50    0    0
         blocker-sharp-8       0    0    0    0    0   50    0    0    0
         straight-12           0    0    0    0   50   33    0   17   50
         glove45-12            0   17   17    0   33   33    0    0   17
         blocker45-12          0   17    0    0   33   17   17    0   17
         glove-sharp-12        0    0    0    0   17    0   17    0   17
         blocker-sharp-12      0    0    0    0    0    0    0    0    0
         straight-18          50   33    0   17    0    0   33    0    0
         glove45-18           50   33   33    0    0   33    0    0    0
         blocker45-18         83   33    0   17    0    0   33    0    0
game100  spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5            0    0   50   50   50   50   50   50   50
         glove45-5             0   50   33    0   50   50   50   50   17
         blocker45-5           0    0   17   50   33   50   50    0   50
         glove-sharp-5         0   20   50    0    0    0    0    0    0
         blocker-sharp-5       0    0    0    0    0   17    0    0    0
         straight-8            0   50   50   50   50   50   50   50   50
         glove45-8             0   50   50   50   50   50   50   50   50
         blocker45-8           0   33   50   50   50   50   25   17   50
         glove-sharp-8         0    0    0    0    0    0   67    0    0
         blocker-sharp-8       0    0    0    0    0   50    0    0    0
         straight-12           0    0   17   33   50   17   50   33   50
         glove45-12            0   17   50   17   33   50   17   50   33
         blocker45-12          0   17   17   17   50   50   33   17   50
         glove-sharp-12        0    0    0   17    0    0   33    0   17
         blocker-sharp-12      0   17    0    0    0    0    0    0    0
         straight-18          50    0    0    0    0    0    0    0    0
         glove45-18           83    0    0    0    0    0    0    0    0
         blocker45-18         67    0    0    0    0    0    0    0    0

By type and hole (all spots): save %, goals / on target, misses, the average time the goalie had (s)
type     hole           save%    goals/on   miss   time
snap     five            88.9    12/108        0   0.23
snap     glove_high      77.6    24/107        1   0.24
snap     glove_low       79.6    21/103        5   0.24
snap     blocker_high    79.4    21/102        6   0.24
snap     blocker_low     80.0    20/100        8   0.24
snap     pad_l           73.1    28/104        4   0.24
snap     pad_r           74.5    26/102        6   0.24
snap     short           83.3    18/108        0   0.24
snap     long            77.8    24/108        0   0.24
snap     ALL             79.4   194/942       30   0.24
wrist    five            93.5     7/108        0   0.31
wrist    glove_high      90.7    10/108        0   0.32
wrist    glove_low       82.5    18/103        5   0.31
wrist    blocker_high    90.5    10/105        3   0.32
wrist    blocker_low     73.0    27/100        8   0.32
wrist    pad_l           79.4    22/107        1   0.31
wrist    pad_r           77.7    23/103        5   0.32
wrist    short           88.0    13/108        0   0.32
wrist    long            86.0    15/107        1   0.32
wrist    ALL             84.7   145/949       23   0.32
slap     five            93.5     7/108        0   0.44
slap     glove_high     100.0     0/108        0   0.44
slap     glove_low       82.7    18/104        4   0.44
slap     blocker_high   100.0     0/106        2   0.44
slap     blocker_low     91.4     9/105        3   0.47
slap     pad_l           92.6     8/108        0   0.44
slap     pad_r           89.7    11/107        1   0.44
slap     short           98.1     2/108        0   0.44
slap     long            99.1     1/108        0   0.44
slap     ALL             94.2    56/962       10   0.45
game35   five            94.4     6/108        0   0.27
game35   glove_high      86.8    14/106        2   0.28
game35   glove_low       84.8    16/105        3   0.29
game35   blocker_high    85.4    15/103        5   0.29
game35   blocker_low     79.6    20/98        10   0.29
game35   pad_l           74.3    27/105        3   0.29
game35   pad_r           74.8    26/103        5   0.29
game35   short           85.2    16/108        0   0.29
game35   long            85.0    16/107        1   0.29
game35   ALL             83.5   156/943       29   0.29
game70   five            89.8    11/108        0   0.23
game70   glove_high      79.8    21/104        4   0.24
game70   glove_low       80.4    20/102        6   0.24
game70   blocker_high    83.5    17/103        5   0.24
game70   blocker_low     76.0    24/100        8   0.24
game70   pad_l           72.4    29/105        3   0.24
game70   pad_r           74.5    25/98        10   0.24
game70   short           85.2    16/108        0   0.24
game70   long            78.7    23/108        0   0.24
game70   ALL             80.1   186/936       36   0.24
game100  five            88.9    12/108        0   0.20
game100  glove_high      85.4    15/103        5   0.21
game100  glove_low       77.9    23/104        4   0.20
game100  blocker_high    81.0    20/105        3   0.21
game100  blocker_low     75.5    25/102        6   0.23
game100  pad_l           72.1    29/104        4   0.21
game100  pad_r           71.7    28/99         9   0.21
game100  short           82.4    19/108        0   0.21
game100  long            76.9    25/108        0   0.21
game100  ALL             79.2   196/941       31   0.21

Weakest holes (all types and spots): goal % of on-target shots
  pad_r          22.7%  (139 of 612, time 0.29 s)
  pad_l          22.6%  (143 of 633, time 0.29 s)
  blocker_low    20.7%  (125 of 605, time 0.30 s)
  glove_low      18.7%  (116 of 621, time 0.29 s)
  long           16.1%  (104 of 646, time 0.29 s)
  blocker_high   13.3%  (83 of 624, time 0.29 s)
  glove_high     13.2%  (84 of 636, time 0.29 s)
  short          13.0%  (84 of 648, time 0.29 s)
  five            8.5%  (55 of 648, time 0.28 s)

Weakest spots and holes (all types together; at least 4 on target): the top 12
  glove45-18 at five                58.3%  (21 of 36, time 0.54 s)
  blocker45-18 at five              58.3%  (21 of 36, time 0.54 s)
  glove45-8 at glove_low            50.0%  (18 of 36, time 0.21 s)
  straight-5 at glove_low           47.2%  (17 of 36, time 0.16 s)
  glove45-5 at pad_l                47.2%  (17 of 36, time 0.16 s)
  blocker45-5 at pad_r              44.4%  (16 of 36, time 0.16 s)
  glove45-5 at short                44.4%  (16 of 36, time 0.18 s)
  glove45-5 at pad_r                44.4%  (16 of 36, time 0.16 s)
  glove45-5 at glove_low            44.4%  (16 of 36, time 0.17 s)
  straight-5 at long                44.4%  (16 of 36, time 0.18 s)
  straight-5 at short               44.4%  (16 of 36, time 0.18 s)
  straight-5 at pad_r               44.4%  (16 of 36, time 0.17 s)

Likely exploits: a type, spot and hole that scores 90% or more (at least 4 on target)
  none
wrote docs/shots/shot_sim.csv (1944 rows)

```

## After #196 (the quick goalie with the smaller pads)

6 trials, both goalies (`docs/shots/shot_sim.csv`): no likely exploits (no type, spot and hole at 90%+). Holes,
goal % of on-target shots: blocker low 18.3, pad left 17.9, pad right 17.2, glove low 17.1, long side 15.3, short side
12.0, blocker high 11.6, glove high 10.7, five-hole 7.9 (56% before). The weakest spot and hole: the five-hole from
18 m at 45 degrees, about 50% (the late read on a hard shot from far out), and full-power shots from 5 m, 40-47%
(0.16 s to the goalie).

## After #217 (the game's three shots)

The owner: "let's do this from the design doc next". `tools/shot_sim.gd` now asks for each shot the way a bot does
(`Intent.shot_type`), so the speed, the goalie's warning (`Puck.warn`) and the late read are the game's own: `snap`
(SNAP_POWER 0.7, no warning), `wrist50` and `wrist100` (half the meter and its top, times WRIST_TOP 0.85; warned
0.05 s), `slap` (the class's top speed after the 0.3 s wind-up the goalie sees; never read late). Master of 14 Dec
with backwards skating (ticket 216) merged, a Sniper, 6 trials, both goalies, 7,776 shots in 7.5 minutes. In the
`--moving` runs a slap's goalie starts sliding as the wind-up starts, so by the time the puck leaves it has stopped:
read the slap's moving rows as a set goalie's.

Claude's reading:

1. **Save %, set / moving:** snap 88.2 / 82.0, wrist50 96.3 / 88.3, wrist100 94.0 / 84.0, slap 96.8 / 96.8. The
   goalie's time: snap 0.23 s, wrist 0.26-0.31, slap 0.49. The slap seen coming hardly scores without a screen (none
   here), as the design says; the snap is the shot that beats a goalie.
2. **Likely exploits (90%+): the snap at the five-hole of a set goalie from 5 m at an angle** (glove45-5,
   blocker45-5, glove-sharp-5, blocker-sharp-5: 6 of 6) **and at pad_r from blocker45-5** (6 of 6), the goalie having
   0.11 s. This is not new with #217: the same tool's old `game70` / `game100` on master score the five-hole from those
   spots 15 / 18 and 18 / 18 times (checked on master's own tool). The snap is master's shot at 70% of the meter with
   no warning, so it keeps it. Against a moving goalie nothing scores 90%.
3. **Holes against a set goalie** (all types): five-hole 31%, everything else 6% or less. Against a moving one the low
   holes 14-16%, the five-hole 9%.
4. **The ticket's lever on it:** a wrist shot or a slap from the same spots is read sooner and scores far less
   (wrist50 at the five-hole: 27% of all five-hole shots), so the close-in five-hole is now the snap's.

```
shot_sim (#170): Sniper shooting (top 38 m/s), 18 spots x 9 holes x 4 types x 6 trials, goalie set/moving
THE GAME'S THREE SHOTS (#217; see the header of tools/shot_sim.gd):
  snap     33.2 m/s  warning 0.00 s  LT tapped: Match.SNAP_POWER of the meter, no wind-up to read
  wrist50  28.8 m/s  warning 0.05 s  LT let go half way up the meter (x WRIST_TOP); the puck drawn back
  wrist100 35.6 m/s  warning 0.05 s  LT let go at the meter's top, just before the slap (WRIST_TOP)
  slap     38.0 m/s  warning 0.30 s  LT held to the top: the class's top speed after the wind-up the goalie sees
7776 shots in 446.1 s

==== goalie set ====
Maps: goal % of on-target shots per spot (rows) and hole (columns); x = every shot missed (a post or the bar)
snap     spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5           67    0    0   83    0   67   83    0    0
         glove45-5           100   50    0    0    0   67   33    0    0
         blocker45-5         100    0    0   67    0    0  100    0    0
         glove-sharp-5       100   50    0    0    0    0    0    0    0
         blocker-sharp-5     100    0    0    0    0    0    0    0    0
         straight-8           67    0    0    0    0    0    0    0    0
         glove45-8            50    0   67    0    0    0    0    0    0
         blocker45-8          50    0    0    0   50    0    0    0    0
         glove-sharp-8         0    0    0    0    0    0    0    0    0
         blocker-sharp-8       0    0    0    0    0    0    0    0    0
         straight-12          67   17    0    0    0    0   17   33    0
         glove45-12           33    0    0    0    0   17    0    0    0
         blocker45-12         67    0    0    0    0    0    0    0    0
         glove-sharp-12       50    0    0    0    0    0    0    0    0
         blocker-sharp-12     33    0    0    0    0    0    0    0    0
         straight-18           0   17    0    0    0    0    0    0    0
         glove45-18           50   33    0    0    0    0    0    0    0
         blocker45-18         83    0    0   17    0    0    0    0    0
wrist50  spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5            0    0    0    0    0    0    0    0    0
         glove45-5            50    0    0    0    0    0    0    0    0
         blocker45-5          67    0    0    0    0    0    0    0    0
         glove-sharp-5        67    0   33    0    0    0    0    0    0
         blocker-sharp-5      33    0    0    0    0    0    0    0    0
         straight-8           17    0    0    0    0    0    0    0    0
         glove45-8             0    0    0    0    0    0    0    0    0
         blocker45-8           0    0    0    0    0    0    0    0    0
         glove-sharp-8         0    0    0    0    0    0    0    0    0
         blocker-sharp-8       0    0    0    0    0    0    0    0    0
         straight-12          50    0    0    0    0    0    0    0    0
         glove45-12           67   17   17    0    0    0    0    0    0
         blocker45-12          0    0    0   17    0    0    0    0    0
         glove-sharp-12       33    0    0    0    0    0    0    0    0
         blocker-sharp-12      0    0    0    0    0   17    0    0    0
         straight-18          50    0    0    0    0    0    0    0    0
         glove45-18           17    0    0    0    0    0    0    0    0
         blocker45-18         33    0    0    0    0    0    0    0    0
wrist100 spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5           50    0   33    0    0    0    0    0    0
         glove45-5            33    0   33    0    0   33    0    0    0
         blocker45-5          17    0    0    0    0    0   33    0    0
         glove-sharp-5        67    0   50    0    0   17    0    0    0
         blocker-sharp-5      33    0    0    0    0    0    0    0    0
         straight-8            0    0    0    0    0    0    0    0    0
         glove45-8             0    0   17    0    0    0    0    0    0
         blocker45-8           0    0    0    0   33    0    0    0    0
         glove-sharp-8         0    0    0    0    0    0    0    0    0
         blocker-sharp-8       0    0    0    0    0    0    0    0    0
         straight-12          50   17    0   17    0   17   17    0   33
         glove45-12           50   17    0    0    0    0   17    0   33
         blocker45-12         17   17    0    0   17   17    0    0    0
         glove-sharp-12        0    0    0    0    0    0    0    0    0
         blocker-sharp-12     17    0    0    0    0   17    0    0    0
         straight-18          50    0    0    0    0    0    0    0    0
         glove45-18           33    0   33    0    0    0    0    0    0
         blocker45-18         33    0    0    0    0    0    0    0    0
slap     spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5            0    0    0    0    0    0    0    0    0
         glove45-5             0    0   17    0    0    0    0    0    0
         blocker45-5          33    0    0    0    0    0    0    0    0
         glove-sharp-5         0    0   50    0    0    0    0    0    0
         blocker-sharp-5      17    0    0    0    0    0    0    0    0
         straight-8           33    0    0    0    0    0    0    0    0
         glove45-8            33    0    0    0    0    0    0    0    0
         blocker45-8          17    0    0   17   17    0    0    0    0
         glove-sharp-8        17    0    0    0    0    0    0    0    0
         blocker-sharp-8       0    0    0    0    0    0    0    0    0
         straight-12          17    0    0    0    0    0    0    0    0
         glove45-12           33    0   33    0    0    0    0    0    0
         blocker45-12         17    0    0    0   17    0    0    0    0
         glove-sharp-12        0    0    0    0    0    0    0    0    0
         blocker-sharp-12      0    0    0    0    0    0    0    0    0
         straight-18          17    0    0    0   50   17    0    0    0
         glove45-18           17    0    0    0    0    0    0    0    0
         blocker45-18         33    0    0    0    0   17    0    0    0

By type and hole (all spots): save %, goals / on target, misses, the average time the goalie had (s)
type     hole           save%    goals/on   miss   time
snap     five            43.5    61/108        0   0.23
snap     glove_high      90.7    10/108        0   0.23
snap     glove_low       96.2     4/105        3   0.23
snap     blocker_high    90.1    10/101        7   0.24
snap     blocker_low     97.1     3/105        3   0.23
snap     pad_l           91.7     9/108        0   0.23
snap     pad_r           86.7    14/105        3   0.23
snap     short           98.1     2/108        0   0.23
snap     long           100.0     0/108        0   0.23
snap     ALL             88.2   113/956       16   0.23
wrist50  five            73.1    29/108        0   0.31
wrist50  glove_high      99.1     1/107        1   0.31
wrist50  glove_low       97.1     3/104        4   0.31
wrist50  blocker_high    99.0     1/105        3   0.31
wrist50  blocker_low    100.0     0/104        4   0.31
wrist50  pad_l           99.1     1/108        0   0.30
wrist50  pad_r          100.0     0/106        2   0.30
wrist50  short          100.0     0/107        1   0.31
wrist50  long           100.0     0/108        0   0.31
wrist50  ALL             96.3    35/957       15   0.31
wrist100 five            75.0    27/108        0   0.26
wrist100 glove_high      97.2     3/107        1   0.26
wrist100 glove_low       90.6    10/106        2   0.26
wrist100 blocker_high    99.1     1/107        1   0.26
wrist100 blocker_low     97.1     3/105        3   0.26
wrist100 pad_l           94.4     6/108        0   0.26
wrist100 pad_r           96.2     4/104        4   0.26
wrist100 short          100.0     0/108        0   0.26
wrist100 long            96.3     4/108        0   0.26
wrist100 ALL             94.0    58/961       11   0.26
slap     five            84.3    17/108        0   0.49
slap     glove_high     100.0     0/108        0   0.49
slap     glove_low       94.2     6/103        5   0.49
slap     blocker_high    99.0     1/105        3   0.49
slap     blocker_low     95.3     5/106        2   0.49
slap     pad_l           98.1     2/108        0   0.49
slap     pad_r          100.0     0/108        0   0.49
slap     short          100.0     0/108        0   0.49
slap     long           100.0     0/108        0   0.49
slap     ALL             96.8    31/962       10   0.49

Weakest holes (all types and spots): goal % of on-target shots
  five           31.0%  (134 of 432, time 0.32 s)
  glove_low       5.5%  (23 of 418, time 0.32 s)
  pad_r           4.3%  (18 of 423, time 0.32 s)
  pad_l           4.2%  (18 of 432, time 0.32 s)
  glove_high      3.3%  (14 of 430, time 0.32 s)
  blocker_high    3.1%  (13 of 418, time 0.33 s)
  blocker_low     2.6%  (11 of 420, time 0.32 s)
  long            0.9%  (4 of 432, time 0.32 s)
  short           0.5%  (2 of 431, time 0.32 s)

Weakest spots and holes (all types together; at least 4 on target): the top 12
  glove-sharp-5 at five             58.3%  (14 of 24, time 0.20 s)
  blocker45-5 at five               54.2%  (13 of 24, time 0.20 s)
  glove45-12 at five                45.8%  (11 of 24, time 0.37 s)
  blocker45-18 at five              45.8%  (11 of 24, time 0.57 s)
  straight-12 at five               45.8%  (11 of 24, time 0.38 s)
  glove45-5 at five                 45.8%  (11 of 24, time 0.20 s)
  blocker-sharp-5 at five           45.8%  (11 of 24, time 0.20 s)
  glove-sharp-5 at glove_low        33.3%  (8 of 24, time 0.20 s)
  blocker45-5 at pad_r              33.3%  (8 of 24, time 0.20 s)
  glove45-18 at five                29.2%  (7 of 24, time 0.57 s)
  straight-18 at five               29.2%  (7 of 24, time 0.57 s)
  straight-8 at five                29.2%  (7 of 24, time 0.24 s)

Likely exploits: a type, spot and hole that scores 90% or more (at least 4 on target)
  snap     glove45-5          five          100.0%  (6 of 6, time 0.11 s)
  snap     blocker45-5        five          100.0%  (6 of 6, time 0.11 s)
  snap     blocker45-5        pad_r         100.0%  (6 of 6, time 0.11 s)
  snap     glove-sharp-5      five          100.0%  (6 of 6, time 0.11 s)
  snap     blocker-sharp-5    five          100.0%  (6 of 6, time 0.12 s)
  5 in all

==== goalie moving ====
Maps: goal % of on-target shots per spot (rows) and hole (columns); x = every shot missed (a post or the bar)
snap     spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5            0    0   50   50   50   50   50   50   50
         glove45-5             0   50   33    0   50   50   50   50   17
         blocker45-5           0    0   33   50   33   50   50    0   50
         glove-sharp-5         0   33   33    0    0   17    0    0    0
         blocker-sharp-5       0    0    0    0    0    0    0    0    0
         straight-8            0   50   50   50   50   50   50   50   50
         glove45-8             0   50   50   50   50   50   50   50   50
         blocker45-8           0   50   50   50   50   50   50   17   50
         glove-sharp-8         0    0    0    0    0    0   50    0    0
         blocker-sharp-8       0    0    0    0    0   50    0    0    0
         straight-12           0    0   17   17   17    0   33   17   17
         glove45-12            0   17   17    0   33   17    0   33    0
         blocker45-12          0    0    0    0   33    0   17    0   17
         glove-sharp-12        0    0    0   17    0    0   33    0   33
         blocker-sharp-12      0    0    0    0    0    0    0    0    0
         straight-18          50    0    0    0    0    0    0    0    0
         glove45-18           33    0    0    0    0    0    0    0   17
         blocker45-18         83    0    0    0    0    0    0    0    0
wrist50  spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5            0    0   50   50   50   50   50   50   50
         glove45-5             0   50   50    0   50   50   50   50   50
         blocker45-5           0    0   33   50   50   50   33    0   50
         glove-sharp-5         0   33   33    0    0    0    0   17    0
         blocker-sharp-5       0    0    0    0    0    0    0    0    0
         straight-8            0   17    0   17   33   17   17   50   17
         glove45-8             0   17   33    0   33   50   33   33   50
         blocker45-8           0    0   17   17   17    0   17    0   17
         glove-sharp-8         0    0   40    0    0    0   33    0    0
         blocker-sharp-8       0    0    0    0    0   17    0    0    0
         straight-12           0    0    0    0   17    0   17    0    0
         glove45-12            0   17   33    0   17    0   17    0    0
         blocker45-12          0    0    0    0   33    0    0    0    0
         glove-sharp-12        0    0    0    0    0    0   17    0    0
         blocker-sharp-12      0    0    0    0    0    0    0    0    0
         straight-18          33    0    0    0    0    0    0    0    0
         glove45-18            0    0    0    0    0    0    0    0    0
         blocker45-18         33    0    0    0    0    0    0    0    0
wrist100 spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5            0    0   50   50   50   50   50   50   50
         glove45-5             0   50   33    0   50   50   50   50   33
         blocker45-5           0    0   17   50   50   50   50    0   50
         glove-sharp-5         0   25   33    0    0    0    0    0    0
         blocker-sharp-5       0    0    0    0    0    0    0    0    0
         straight-8            0   50   33   33   50   50   50   50   50
         glove45-8             0   50   50   50   33   33   50   50   33
         blocker45-8           0   33    0   50   17   50   50   17   33
         glove-sharp-8         0    0   25    0    0    0   33    0    0
         blocker-sharp-8       0    0    0    0    0   33    0    0    0
         straight-12           0    0   17    0   50    0    0   17   17
         glove45-12            0   33   33   17   17    0    0    0    0
         blocker45-12          0   17    0   17   17    0   17    0   17
         glove-sharp-12        0    0    0    0    0    0    0    0    0
         blocker-sharp-12      0    0    0    0    0   17    0    0    0
         straight-18          67    0    0    0    0    0    0    0    0
         glove45-18           33    0    0    0    0    0    0    0    0
         blocker45-18         67    0    0    0    0   17    0    0    0
slap     spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5            0    0    0    0    0    0    0    0    0
         glove45-5            17    0    0    0    0    0    0    0    0
         blocker45-5          17    0    0    0    0    0    0    0    0
         glove-sharp-5        17    0   50    0    0    0    0    0    0
         blocker-sharp-5      17    0    0    0    0    0    0    0    0
         straight-8           17    0    0    0    0    0    0    0    0
         glove45-8             0    0   17    0    0    0    0    0    0
         blocker45-8           0    0    0    0   33    0    0    0    0
         glove-sharp-8        33    0    0    0    0    0    0    0    0
         blocker-sharp-8       0    0    0    0    0    0    0    0    0
         straight-12          17    0    0    0    0    0    0    0    0
         glove45-12           17   17   33    0    0    0    0    0    0
         blocker45-12         17    0    0   17   17    0    0    0    0
         glove-sharp-12        0    0    0    0    0    0    0    0    0
         blocker-sharp-12      0    0    0    0    0    0    0    0    0
         straight-18          33    0    0    0   17    0   33    0    0
         glove45-18           33    0    0    0    0    0    0    0    0
         blocker45-18         33    0    0    0    0   17    0    0    0

By type and hole (all spots): save %, goals / on target, misses, the average time the goalie had (s)
type     hole           save%    goals/on   miss   time
snap     five            90.7    10/108        0   0.23
snap     glove_high      85.7    15/105        3   0.24
snap     glove_low       80.8    20/104        4   0.24
snap     blocker_high    83.5    17/103        5   0.24
snap     blocker_low     78.4    22/102        6   0.24
snap     pad_l           78.1    23/105        3   0.24
snap     pad_r           75.5    26/106        2   0.24
snap     short           85.2    16/108        0   0.24
snap     long            80.2    21/106        2   0.24
snap     ALL             82.0   170/947       25   0.24
wrist50  five            96.3     4/108        0   0.31
wrist50  glove_high      92.6     8/108        0   0.32
wrist50  glove_low       83.7    17/104        4   0.32
wrist50  blocker_high    92.5     8/106        2   0.32
wrist50  blocker_low     82.4    18/102        6   0.32
wrist50  pad_l           87.0    14/108        0   0.31
wrist50  pad_r           83.5    17/103        5   0.32
wrist50  short           88.9    12/108        0   0.32
wrist50  long            87.0    14/108        0   0.32
wrist50  ALL             88.3   112/955       17   0.32
wrist100 five            90.7    10/108        0   0.26
wrist100 glove_high      85.7    15/105        3   0.27
wrist100 glove_low       83.7    17/104        4   0.26
wrist100 blocker_high    84.6    16/104        4   0.27
wrist100 blocker_low     80.0    20/100        8   0.27
wrist100 pad_l           80.4    21/107        1   0.27
wrist100 pad_r           79.6    21/103        5   0.27
wrist100 short           87.0    14/108        0   0.26
wrist100 long            83.8    17/105        3   0.27
wrist100 ALL             84.0   151/944       28   0.27
slap     five            85.2    16/108        0   0.49
slap     glove_high      99.1     1/108        0   0.49
slap     glove_low       94.2     6/103        5   0.49
slap     blocker_high    99.0     1/104        4   0.50
slap     blocker_low     96.3     4/107        1   0.49
slap     pad_l           99.1     1/108        0   0.49
slap     pad_r           98.1     2/107        1   0.49
slap     short          100.0     0/108        0   0.49
slap     long           100.0     0/108        0   0.49
slap     ALL             96.8    31/961       11   0.49

Weakest holes (all types and spots): goal % of on-target shots
  pad_r          15.8%  (66 of 419, time 0.33 s)
  blocker_low    15.6%  (64 of 411, time 0.33 s)
  glove_low      14.5%  (60 of 415, time 0.33 s)
  pad_l          13.8%  (59 of 428, time 0.33 s)
  long           12.2%  (52 of 427, time 0.33 s)
  blocker_high   10.1%  (42 of 417, time 0.33 s)
  short           9.7%  (42 of 432, time 0.33 s)
  five            9.3%  (40 of 432, time 0.32 s)
  glove_high      9.2%  (39 of 426, time 0.33 s)

Weakest spots and holes (all types together; at least 4 on target): the top 12
  blocker45-18 at five              54.2%  (13 of 24, time 0.57 s)
  straight-18 at five               45.8%  (11 of 24, time 0.57 s)
  blocker45-5 at pad_l              37.5%  (9 of 24, time 0.20 s)
  blocker45-5 at blocker_high       37.5%  (9 of 24, time 0.21 s)
  blocker45-5 at long               37.5%  (9 of 24, time 0.22 s)
  glove-sharp-5 at glove_low        37.5%  (9 of 24, time 0.21 s)
  glove45-5 at short                37.5%  (9 of 24, time 0.22 s)
  glove45-5 at pad_r                37.5%  (9 of 24, time 0.21 s)
  glove45-5 at pad_l                37.5%  (9 of 24, time 0.22 s)
  glove45-5 at blocker_low          37.5%  (9 of 24, time 0.20 s)
  glove45-8 at glove_low            37.5%  (9 of 24, time 0.25 s)
  glove45-5 at glove_high           37.5%  (9 of 24, time 0.21 s)

Likely exploits: a type, spot and hole that scores 90% or more (at least 4 on target)
  none
wrote docs/shots/shot_sim.csv (1296 rows)
```

## After #227 (a set goalie closes its five-hole in close)

```
==== goalie set ====
Maps: goal % of on-target shots per spot (rows) and hole (columns); x = every shot missed (a post or the bar)
snap     spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5            0    0    0   83    0   67   83    0    0
         glove45-5             0   50    0    0    0   67   33    0    0
         blocker45-5           0    0    0   67    0    0  100    0    0
         glove-sharp-5         0   50    0    0    0    0    0    0    0
         blocker-sharp-5       0    0    0    0    0    0    0    0    0
         straight-8            0    0    0    0    0    0    0    0    0
         glove45-8             0    0   67    0    0    0    0    0    0
         blocker45-8           0    0    0    0   50    0    0    0    0
         glove-sharp-8         0    0    0    0    0    0    0    0    0
         blocker-sharp-8       0    0    0    0    0    0    0    0    0
         straight-12           0   17    0    0    0    0   17   33    0
         glove45-12            0    0    0    0    0   17    0    0    0
         blocker45-12          0    0    0    0    0    0    0    0    0
         glove-sharp-12        0    0    0    0    0    0    0    0    0
         blocker-sharp-12      0    0    0    0    0    0    0    0    0
         straight-18           0   17    0    0    0    0    0    0    0
         glove45-18            0   33    0    0    0    0    0    0    0
         blocker45-18          0    0    0   17    0    0    0    0    0
wrist50  spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5            0    0    0    0    0    0    0    0    0
         glove45-5             0    0    0    0    0    0    0    0    0
         blocker45-5           0    0    0    0    0    0    0    0    0
         glove-sharp-5         0    0   33    0    0    0    0    0    0
         blocker-sharp-5       0    0    0    0    0    0    0    0    0
         straight-8            0    0    0    0    0    0    0    0    0
         glove45-8             0    0    0    0    0    0    0    0    0
         blocker45-8           0    0    0    0    0    0    0    0    0
         glove-sharp-8         0    0    0    0    0    0    0    0    0
         blocker-sharp-8       0    0    0    0    0    0    0    0    0
         straight-12           0    0    0    0    0    0    0    0    0
         glove45-12            0   17   17    0    0    0    0    0    0
         blocker45-12          0    0    0   17    0    0    0    0    0
         glove-sharp-12        0    0    0    0    0    0    0    0    0
         blocker-sharp-12      0    0    0    0    0   17    0    0    0
         straight-18           0    0    0    0    0    0    0    0    0
         glove45-18            0    0    0    0    0    0    0    0    0
         blocker45-18          0    0    0    0    0    0    0    0    0
wrist100 spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5            0    0   33    0    0    0    0    0    0
         glove45-5             0    0   33    0    0   33    0    0    0
         blocker45-5           0    0    0    0    0    0   33    0    0
         glove-sharp-5         0    0   50    0    0   17    0    0    0
         blocker-sharp-5       0    0    0    0    0    0    0    0    0
         straight-8            0    0    0    0    0    0    0    0    0
         glove45-8             0    0   17    0    0    0    0    0    0
         blocker45-8           0    0    0    0   33    0    0    0    0
         glove-sharp-8         0    0    0    0    0    0    0    0    0
         blocker-sharp-8       0    0    0    0    0    0    0    0    0
         straight-12           0   17    0   17    0   17   17    0   33
         glove45-12            0   17    0    0    0    0   17    0   33
         blocker45-12          0   17    0    0   17   17    0    0    0
         glove-sharp-12        0    0    0    0    0    0    0    0    0
         blocker-sharp-12      0    0    0    0    0   17    0    0    0
         straight-18           0    0    0    0    0    0    0    0    0
         glove45-18            0    0   33    0    0    0    0    0    0
         blocker45-18          0    0    0    0    0    0    0    0    0
slap     spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5            0    0    0    0    0    0    0    0    0
         glove45-5             0    0   17    0    0    0    0    0    0
         blocker45-5           0    0    0    0    0    0    0    0    0
         glove-sharp-5         0    0   50    0    0    0    0    0    0
         blocker-sharp-5       0    0    0    0    0    0    0    0    0
         straight-8            0    0    0    0    0    0    0    0    0
         glove45-8             0    0    0    0    0    0    0    0    0
         blocker45-8           0    0    0   17   17    0    0    0    0
         glove-sharp-8         0    0    0    0    0    0    0    0    0
         blocker-sharp-8       0    0    0    0    0    0    0    0    0
         straight-12           0    0    0    0    0    0    0    0    0
         glove45-12            0    0   33    0    0    0    0    0    0
         blocker45-12          0    0    0    0   17    0    0    0    0
         glove-sharp-12        0    0    0    0    0    0    0    0    0
         blocker-sharp-12      0    0    0    0    0    0    0    0    0
         straight-18           0    0    0    0   50   17    0    0    0
         glove45-18            0    0    0    0    0    0    0    0    0
         blocker45-18          0    0    0    0    0   17    0    0    0

By type and hole (all spots): save %, goals / on target, misses, the average time the goalie had (s)
type     hole           save%    goals/on   miss   time
snap     five           100.0     0/108        0   0.23
snap     glove_high      90.7    10/108        0   0.23
snap     glove_low       96.2     4/105        3   0.23
snap     blocker_high    90.1    10/101        7   0.24
snap     blocker_low     97.1     3/105        3   0.23
snap     pad_l           91.7     9/108        0   0.23
snap     pad_r           86.7    14/105        3   0.23
snap     short           98.1     2/108        0   0.23
snap     long           100.0     0/108        0   0.23
snap     ALL             94.6    52/956       16   0.23
wrist50  five           100.0     0/108        0   0.30
wrist50  glove_high      99.1     1/107        1   0.31
wrist50  glove_low       97.1     3/104        4   0.31
wrist50  blocker_high    99.0     1/105        3   0.31
wrist50  blocker_low    100.0     0/104        4   0.31
wrist50  pad_l           99.1     1/108        0   0.30
wrist50  pad_r          100.0     0/106        2   0.30
wrist50  short          100.0     0/107        1   0.31
wrist50  long           100.0     0/108        0   0.31
wrist50  ALL             99.4     6/957       15   0.30
wrist100 five           100.0     0/108        0   0.25
wrist100 glove_high      97.2     3/107        1   0.26
wrist100 glove_low       90.6    10/106        2   0.26
wrist100 blocker_high    99.1     1/107        1   0.26
wrist100 blocker_low     97.1     3/105        3   0.26
wrist100 pad_l           94.4     6/108        0   0.26
wrist100 pad_r           96.2     4/104        4   0.26
wrist100 short          100.0     0/108        0   0.26
wrist100 long            96.3     4/108        0   0.26
wrist100 ALL             96.8    31/961       11   0.26
slap     five           100.0     0/108        0   0.49
slap     glove_high     100.0     0/108        0   0.49
slap     glove_low       94.2     6/103        5   0.49
slap     blocker_high    99.0     1/105        3   0.49
slap     blocker_low     95.3     5/106        2   0.49
slap     pad_l           98.1     2/108        0   0.49
slap     pad_r          100.0     0/108        0   0.49
slap     short          100.0     0/108        0   0.49
slap     long           100.0     0/108        0   0.49
slap     ALL             98.5    14/962       10   0.49

Weakest holes (all types and spots): goal % of on-target shots
  glove_low       5.5%  (23 of 418, time 0.32 s)
  pad_r           4.3%  (18 of 423, time 0.32 s)
  pad_l           4.2%  (18 of 432, time 0.32 s)
  glove_high      3.3%  (14 of 430, time 0.32 s)
  blocker_high    3.1%  (13 of 418, time 0.33 s)
  blocker_low     2.6%  (11 of 420, time 0.32 s)
  long            0.9%  (4 of 432, time 0.32 s)
  short           0.5%  (2 of 431, time 0.32 s)
  five            0.0%  (0 of 432, time 0.32 s)

Weakest spots and holes (all types together; at least 4 on target): the top 12
  blocker45-5 at pad_r              33.3%  (8 of 24, time 0.20 s)
  glove-sharp-5 at glove_low        33.3%  (8 of 24, time 0.20 s)
  blocker45-8 at blocker_low        25.0%  (6 of 24, time 0.24 s)
  glove45-5 at pad_l                25.0%  (6 of 24, time 0.20 s)
  glove45-8 at glove_low            20.8%  (5 of 24, time 0.24 s)
  straight-5 at blocker_high        20.8%  (5 of 24, time 0.20 s)
  straight-5 at pad_r               20.8%  (5 of 24, time 0.20 s)
  straight-5 at pad_l               16.7%  (4 of 24, time 0.20 s)
  blocker45-5 at blocker_high       16.7%  (4 of 24, time 0.20 s)
  glove-sharp-5 at glove_high       12.5%  (3 of 24, time 0.20 s)
  glove45-12 at glove_low           12.5%  (3 of 24, time 0.36 s)
  straight-18 at blocker_low        12.5%  (3 of 24, time 0.57 s)

Likely exploits: a type, spot and hole that scores 90% or more (at least 4 on target)
  snap     blocker45-5        pad_r         100.0%  (6 of 6, time 0.11 s)
  1 in all

==== goalie moving ====
Maps: goal % of on-target shots per spot (rows) and hole (columns); x = every shot missed (a post or the bar)
snap     spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5            0    0   50   50   50   50   50   50   50
         glove45-5             0   50   33    0   50   50   50   50   17
         blocker45-5           0    0   33   50   33   50   50    0   50
         glove-sharp-5         0   33   33    0    0   17    0    0    0
         blocker-sharp-5       0    0    0    0    0    0    0    0    0
         straight-8            0   50   50   50   50   50   50   50   50
         glove45-8             0   50   50   50   50   50   50   50   50
         blocker45-8           0   50   50   50   50   50   50   17   50
         glove-sharp-8         0    0    0    0    0    0   50    0    0
         blocker-sharp-8       0    0    0    0    0   50    0    0    0
         straight-12           0    0   17   17   17    0   33   17   17
         glove45-12            0   17   17    0   33   17    0   33    0
         blocker45-12          0    0    0    0   33    0   17    0   17
         glove-sharp-12        0    0    0   17    0    0   33    0   33
         blocker-sharp-12      0    0    0    0    0    0    0    0    0
         straight-18          50    0    0    0    0    0    0    0    0
         glove45-18           33    0    0    0    0    0    0    0   17
         blocker45-18         83    0    0    0    0    0    0    0    0
wrist50  spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5            0    0   50   50   50   50   50   50   50
         glove45-5             0   50   50    0   50   50   50   50   50
         blocker45-5           0    0   33   50   50   50   33    0   50
         glove-sharp-5         0   33   33    0    0    0    0   17    0
         blocker-sharp-5       0    0    0    0    0    0    0    0    0
         straight-8            0   17    0   17   33   17   17   50   17
         glove45-8             0   17   33    0   33   50   33   33   50
         blocker45-8           0    0   17   17   17    0   17    0   17
         glove-sharp-8         0    0   40    0    0    0   33    0    0
         blocker-sharp-8       0    0    0    0    0   17    0    0    0
         straight-12           0    0    0    0   17    0   17    0    0
         glove45-12            0   17   33    0   17    0   17    0    0
         blocker45-12          0    0    0    0   33    0    0    0    0
         glove-sharp-12        0    0    0    0    0    0   17    0    0
         blocker-sharp-12      0    0    0    0    0    0    0    0    0
         straight-18           0    0    0    0    0    0    0    0    0
         glove45-18            0    0    0    0    0    0    0    0    0
         blocker45-18         17    0    0    0    0    0    0    0    0
wrist100 spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5            0    0   50   50   50   50   50   50   50
         glove45-5             0   50   33    0   50   50   50   50   33
         blocker45-5           0    0   17   50   50   50   50    0   50
         glove-sharp-5         0   25   33    0    0    0    0    0    0
         blocker-sharp-5       0    0    0    0    0    0    0    0    0
         straight-8            0   50   33   33   50   50   50   50   50
         glove45-8             0   50   50   50   33   33   50   50   33
         blocker45-8           0   33    0   50   17   50   50   17   33
         glove-sharp-8         0    0   25    0    0    0   33    0    0
         blocker-sharp-8       0    0    0    0    0   33    0    0    0
         straight-12           0    0   17    0   50    0    0   17   17
         glove45-12            0   33   33   17   17    0    0    0    0
         blocker45-12          0   17    0   17   17    0   17    0   17
         glove-sharp-12        0    0    0    0    0    0    0    0    0
         blocker-sharp-12      0    0    0    0    0   17    0    0    0
         straight-18          67    0    0    0    0    0    0    0    0
         glove45-18           33    0    0    0    0    0    0    0    0
         blocker45-18         67    0    0    0    0   17    0    0    0
slap     spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5            0    0    0    0    0    0    0    0    0
         glove45-5            17    0    0    0    0    0    0    0    0
         blocker45-5          17    0    0    0    0    0    0    0    0
         glove-sharp-5        17    0   50    0    0    0    0    0    0
         blocker-sharp-5      17    0    0    0    0    0    0    0    0
         straight-8           17    0    0    0    0    0    0    0    0
         glove45-8             0    0   17    0    0    0    0    0    0
         blocker45-8           0    0    0    0   33    0    0    0    0
         glove-sharp-8        33    0    0    0    0    0    0    0    0
         blocker-sharp-8       0    0    0    0    0    0    0    0    0
         straight-12           0    0    0    0    0    0    0    0    0
         glove45-12            0   17   33    0    0    0    0    0    0
         blocker45-12          0    0    0   17   17    0    0    0    0
         glove-sharp-12        0    0    0    0    0    0    0    0    0
         blocker-sharp-12      0    0    0    0    0    0    0    0    0
         straight-18           0    0    0    0   17    0   33    0    0
         glove45-18            0    0    0    0    0    0    0    0    0
         blocker45-18          0    0    0    0    0   17    0    0    0

By type and hole (all spots): save %, goals / on target, misses, the average time the goalie had (s)
type     hole           save%    goals/on   miss   time
snap     five            90.7    10/108        0   0.23
snap     glove_high      85.7    15/105        3   0.24
snap     glove_low       80.8    20/104        4   0.24
snap     blocker_high    83.5    17/103        5   0.24
snap     blocker_low     78.4    22/102        6   0.24
snap     pad_l           78.1    23/105        3   0.24
snap     pad_r           75.5    26/106        2   0.24
snap     short           85.2    16/108        0   0.24
snap     long            80.2    21/106        2   0.24
snap     ALL             82.0   170/947       25   0.24
wrist50  five            99.1     1/108        0   0.31
wrist50  glove_high      92.6     8/108        0   0.32
wrist50  glove_low       83.7    17/104        4   0.32
wrist50  blocker_high    92.5     8/106        2   0.32
wrist50  blocker_low     82.4    18/102        6   0.32
wrist50  pad_l           87.0    14/108        0   0.31
wrist50  pad_r           83.5    17/103        5   0.32
wrist50  short           88.9    12/108        0   0.32
wrist50  long            87.0    14/108        0   0.32
wrist50  ALL             88.6   109/955       17   0.32
wrist100 five            90.7    10/108        0   0.26
wrist100 glove_high      85.7    15/105        3   0.27
wrist100 glove_low       83.7    17/104        4   0.26
wrist100 blocker_high    84.6    16/104        4   0.27
wrist100 blocker_low     80.0    20/100        8   0.27
wrist100 pad_l           80.4    21/107        1   0.27
wrist100 pad_r           79.6    21/103        5   0.27
wrist100 short           87.0    14/108        0   0.26
wrist100 long            83.8    17/105        3   0.27
wrist100 ALL             84.0   151/944       28   0.27
slap     five            93.5     7/108        0   0.49
slap     glove_high      99.1     1/108        0   0.49
slap     glove_low       94.2     6/103        5   0.49
slap     blocker_high    99.0     1/104        4   0.50
slap     blocker_low     96.3     4/107        1   0.49
slap     pad_l           99.1     1/108        0   0.49
slap     pad_r           98.1     2/107        1   0.49
slap     short          100.0     0/108        0   0.49
slap     long           100.0     0/108        0   0.49
slap     ALL             97.7    22/961       11   0.49

Weakest holes (all types and spots): goal % of on-target shots
  pad_r          15.8%  (66 of 419, time 0.33 s)
  blocker_low    15.6%  (64 of 411, time 0.33 s)
  glove_low      14.5%  (60 of 415, time 0.33 s)
  pad_l          13.8%  (59 of 428, time 0.33 s)
  long           12.2%  (52 of 427, time 0.33 s)
  blocker_high   10.1%  (42 of 417, time 0.33 s)
  short           9.7%  (42 of 432, time 0.33 s)
  glove_high      9.2%  (39 of 426, time 0.33 s)
  five            6.5%  (28 of 432, time 0.32 s)

Weakest spots and holes (all types together; at least 4 on target): the top 12
  blocker45-18 at five              41.7%  (10 of 24, time 0.57 s)
  blocker45-5 at blocker_high       37.5%  (9 of 24, time 0.21 s)
  blocker45-5 at pad_l              37.5%  (9 of 24, time 0.20 s)
  glove-sharp-5 at glove_low        37.5%  (9 of 24, time 0.21 s)
  glove45-8 at glove_low            37.5%  (9 of 24, time 0.25 s)
  glove45-5 at short                37.5%  (9 of 24, time 0.22 s)
  glove45-5 at pad_r                37.5%  (9 of 24, time 0.21 s)
  glove45-5 at pad_l                37.5%  (9 of 24, time 0.22 s)
  glove45-5 at blocker_low          37.5%  (9 of 24, time 0.20 s)
  straight-8 at short               37.5%  (9 of 24, time 0.25 s)
  glove45-5 at glove_high           37.5%  (9 of 24, time 0.21 s)
  straight-5 at long                37.5%  (9 of 24, time 0.22 s)

Likely exploits: a type, spot and hole that scores 90% or more (at least 4 on target)
  none
wrote docs/shots/shot_sim.csv (1296 rows)
```

## After #228 (snap the slowest, wrist between, slap the fastest)

No likely exploits left (the snap at the right pad from 5 m went with the slower snap).

```
==== goalie set ====
Maps: goal % of on-target shots per spot (rows) and hole (columns); x = every shot missed (a post or the bar)
snap     spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5            0    0   33    0    0    0   50    0    0
         glove45-5             0    0   17    0    0   33   67    0    0
         blocker45-5           0    0    0   33    0    0   17    0    0
         glove-sharp-5         0   17   50    0    0    0    0    0    0
         blocker-sharp-5       0    0    0    0    0    0    0    0    0
         straight-8            0    0    0    0    0    0    0    0    0
         glove45-8             0    0    0    0    0    0    0    0    0
         blocker45-8           0    0    0    0   50    0    0    0    0
         glove-sharp-8         0    0    0    0    0    0    0    0    0
         blocker-sharp-8       0    0    0    0    0    0    0    0    0
         straight-12           0    0    0    0    0    0    0    0    0
         glove45-12            0    0    0    0    0    0    0    0    0
         blocker45-12          0    0    0    0    0    0    0    0    0
         glove-sharp-12        0    0    0    0    0    0    0    0    0
         blocker-sharp-12      0    0    0    0    0    0    0    0    0
         straight-18           0    0    0    0    0    0    0    0    0
         glove45-18            0    0    0    0    0    0    0    0    0
         blocker45-18          0    0    0    0    0    0    0    0    0
wrist50  spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5            0    0    0    0    0    0    0    0    0
         glove45-5             0    0   17    0    0    0    0    0    0
         blocker45-5           0    0    0    0    0    0    0    0    0
         glove-sharp-5         0    0   33    0    0    0    0    0    0
         blocker-sharp-5       0    0    0    0    0    0    0    0    0
         straight-8            0    0    0    0    0    0    0    0    0
         glove45-8             0    0    0    0    0    0    0    0    0
         blocker45-8           0    0    0    0    0    0    0    0    0
         glove-sharp-8         0    0    0    0    0    0    0    0    0
         blocker-sharp-8       0    0    0    0    0    0    0    0    0
         straight-12           0    0    0    0    0    0   17    0    0
         glove45-12            0   17   17    0    0   17    0    0    0
         blocker45-12          0    0    0   17    0    0    0    0    0
         glove-sharp-12        0    0    0    0    0    0    0    0    0
         blocker-sharp-12      0    0    0    0    0   17    0    0    0
         straight-18           0    0    0    0    0    0    0    0    0
         glove45-18            0    0    0    0    0    0    0    0    0
         blocker45-18          0    0    0    0    0    0    0    0    0
wrist100 spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5            0    0   33    0    0    0    0    0    0
         glove45-5             0    0   33    0    0   33    0    0    0
         blocker45-5           0    0    0    0    0    0   17    0    0
         glove-sharp-5         0    0   50    0    0    0    0    0    0
         blocker-sharp-5       0    0    0    0    0    0    0    0    0
         straight-8            0    0    0    0    0    0    0    0    0
         glove45-8             0    0   17    0    0    0    0    0    0
         blocker45-8           0    0    0    0   33    0    0    0    0
         glove-sharp-8         0    0    0    0    0    0    0    0    0
         blocker-sharp-8       0    0    0    0    0    0    0    0    0
         straight-12           0   17    0   17    0   17   17    0   33
         glove45-12            0   17    0    0    0    0   17    0   33
         blocker45-12          0   33    0    0   33    0    0    0    0
         glove-sharp-12        0    0    0    0    0    0    0    0    0
         blocker-sharp-12      0    0    0    0    0   17    0    0    0
         straight-18           0    0    0    0    0    0    0    0    0
         glove45-18            0    0   17    0    0    0    0    0    0
         blocker45-18          0    0    0    0    0    0    0    0    0
slap     spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5            0    0    0    0    0    0    0    0    0
         glove45-5             0    0   50    0   33    0    0    0    0
         blocker45-5           0    0    0    0   17    0    0    0    0
         glove-sharp-5         0    0   33    0    0    0    0    0    0
         blocker-sharp-5       0    0    0    0    0    0    0    0    0
         straight-8            0    0    0    0    0    0    0    0    0
         glove45-8             0    0   17    0    0    0    0    0    0
         blocker45-8           0    0    0   17   17    0    0    0    0
         glove-sharp-8         0    0    0    0    0    0    0    0    0
         blocker-sharp-8       0    0    0    0    0    0    0    0    0
         straight-12           0    0    0    0    0    0    0    0    0
         glove45-12            0    0   33    0    0    0    0    0    0
         blocker45-12          0    0    0    0   50    0    0    0    0
         glove-sharp-12        0    0    0    0    0    0    0    0    0
         blocker-sharp-12      0    0    0    0    0    0    0    0    0
         straight-18           0    0    0    0   17    0    0    0    0
         glove45-18            0    0    0    0   33    0    0    0    0
         blocker45-18          0    0    0    0    0    0    0    0    0

By type and hole (all spots): save %, goals / on target, misses, the average time the goalie had (s)
type     hole           save%    goals/on   miss   time
snap     five           100.0     0/108        0   0.28
snap     glove_high      99.1     1/108        0   0.28
snap     glove_low       94.2     6/103        5   0.28
snap     blocker_high    98.0     2/101        7   0.29
snap     blocker_low     97.0     3/100        8   0.29
snap     pad_l           98.1     2/108        0   0.28
snap     pad_r           92.5     8/106        2   0.28
snap     short          100.0     0/108        0   0.28
snap     long           100.0     0/106        2   0.28
snap     ALL             97.7    22/948       24   0.28
wrist50  five           100.0     0/108        0   0.28
wrist50  glove_high      99.1     1/107        1   0.29
wrist50  glove_low       96.2     4/105        3   0.29
wrist50  blocker_high    99.0     1/104        4   0.30
wrist50  blocker_low    100.0     0/103        5   0.29
wrist50  pad_l           98.1     2/108        0   0.29
wrist50  pad_r           99.1     1/107        1   0.29
wrist50  short          100.0     0/107        1   0.29
wrist50  long           100.0     0/108        0   0.29
wrist50  ALL             99.1     9/957       15   0.29
wrist100 five           100.0     0/108        0   0.26
wrist100 glove_high      96.3     4/107        1   0.26
wrist100 glove_low       91.5     9/106        2   0.26
wrist100 blocker_high    99.0     1/105        3   0.27
wrist100 blocker_low     96.3     4/107        1   0.26
wrist100 pad_l           96.3     4/108        0   0.26
wrist100 pad_r           97.1     3/105        3   0.26
wrist100 short          100.0     0/108        0   0.26
wrist100 long            96.3     4/108        0   0.26
wrist100 ALL             97.0    29/962       10   0.26
slap     five           100.0     0/108        0   0.46
slap     glove_high     100.0     0/108        0   0.47
slap     glove_low       92.2     8/103        5   0.47
slap     blocker_high    99.0     1/105        3   0.47
slap     blocker_low     90.6    10/106        2   0.47
slap     pad_l          100.0     0/108        0   0.46
slap     pad_r          100.0     0/106        2   0.47
slap     short          100.0     0/108        0   0.47
slap     long           100.0     0/108        0   0.47
slap     ALL             98.0    19/960       12   0.47

Weakest holes (all types and spots): goal % of on-target shots
  glove_low       6.5%  (27 of 417, time 0.33 s)
  blocker_low     4.1%  (17 of 416, time 0.33 s)
  pad_r           2.8%  (12 of 424, time 0.33 s)
  pad_l           1.9%  (8 of 432, time 0.32 s)
  glove_high      1.4%  (6 of 430, time 0.33 s)
  blocker_high    1.2%  (5 of 415, time 0.33 s)
  long            0.9%  (4 of 430, time 0.32 s)
  five            0.0%  (0 of 432, time 0.32 s)
  short           0.0%  (0 of 431, time 0.32 s)

Weakest spots and holes (all types together; at least 4 on target): the top 12
  glove-sharp-5 at glove_low        41.7%  (10 of 24, time 0.20 s)
  glove45-5 at glove_low            29.2%  (7 of 24, time 0.20 s)
  blocker45-8 at blocker_low        25.0%  (6 of 24, time 0.24 s)
  blocker45-12 at blocker_low       20.8%  (5 of 24, time 0.37 s)
  straight-5 at glove_low           16.7%  (4 of 24, time 0.20 s)
  glove45-5 at pad_r                16.7%  (4 of 24, time 0.20 s)
  glove45-5 at pad_l                16.7%  (4 of 24, time 0.20 s)
  glove45-12 at glove_low           12.5%  (3 of 24, time 0.37 s)
  straight-5 at pad_r               12.5%  (3 of 24, time 0.20 s)
  blocker45-5 at blocker_high        8.3%  (2 of 24, time 0.20 s)
  glove45-18 at blocker_low          8.3%  (2 of 24, time 0.59 s)
  glove45-12 at glove_high           8.3%  (2 of 24, time 0.37 s)

Likely exploits: a type, spot and hole that scores 90% or more (at least 4 on target)
  none

==== goalie moving ====
Maps: goal % of on-target shots per spot (rows) and hole (columns); x = every shot missed (a post or the bar)
snap     spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5            0    0   50   50   50   50   50   50   50
         glove45-5             0   50   50    0   50   50   50   50   17
         blocker45-5           0    0   33   50   17   50   50    0   50
         glove-sharp-5         0   50    0    0    0    0    0   17    0
         blocker-sharp-5       0    0    0    0    0    0    0    0    0
         straight-8            0   17   33   33   33   50   50   50   50
         glove45-8             0   50   50   33   50   50   17   50   50
         blocker45-8           0   17   50   17   33   33   50    0   50
         glove-sharp-8         0    0    0    0    0    0   67    0    0
         blocker-sharp-8       0    0    0    0    0   33    0    0    0
         straight-12           0    0    0   17    0    0   33    0   17
         glove45-12            0   17   17    0    0    0    0    0    0
         blocker45-12          0    0    0    0   17    0    0    0    0
         glove-sharp-12        0    0    0    0    0    0   33    0    0
         blocker-sharp-12      0    0    0    0    0    0    0    0    0
         straight-18           0    0    0    0    0   17    0    0    0
         glove45-18            0    0    0    0    0    0    0    0    0
         blocker45-18          0    0    0    0    0   33    0    0    0
wrist50  spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5            0    0   50   50   50   50   50   50   50
         glove45-5             0   50   50    0   50   50   50   50   17
         blocker45-5           0    0   17   50   33   50   50    0   50
         glove-sharp-5         0   50   33    0    0    0    0   50    0
         blocker-sharp-5       0    0    0    x    0    0    0    0    0
         straight-8            0   17   17   33   50   17   17   50   50
         glove45-8             0   33   33   17   33   50   33   33   50
         blocker45-8           0   17   33   33   17   17   17    0   17
         glove-sharp-8         0    0    0    0    0    0   50    0    0
         blocker-sharp-8       0    0    0    0    0   17    0    0    0
         straight-12           0    0   33    0   17    0   17    0    0
         glove45-12            0   17   33    0   50    0   17    0   17
         blocker45-12          0   17    0    0   17    0    0    0    0
         glove-sharp-12        0    0    0    0    0    0   17    0    0
         blocker-sharp-12      0    0    0    0    0    0    0    0    0
         straight-18           0   17   17    0    0    0    0    0    0
         glove45-18            0   17    0    0    0    0    0    0    0
         blocker45-18          0    0    0    0    0    0   17    0    0
wrist100 spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5            0    0   50   50   50   50   50   50   50
         glove45-5             0   50   33    0   50   50   50   50   33
         blocker45-5           0    0   17   50   50   50   50    0   50
         glove-sharp-5         0   40   33    0    0    0    0    0    0
         blocker-sharp-5       0    0    0    0    0    0    0    0    0
         straight-8            0   50   33   33   50   50   50   50   50
         glove45-8             0   50   50   33   33   33   50   50   33
         blocker45-8           0   33    0   50   17   50   40   17   33
         glove-sharp-8         0    0   25    0    0    0   17    0    0
         blocker-sharp-8       0    0    0    0    0   33    0    0    0
         straight-12           0    0   17    0   50    0    0   17   17
         glove45-12            0   33   33   17   17    0    0    0    0
         blocker45-12          0   17    0   17   17    0   17    0   17
         glove-sharp-12        0    0    0    0    0    0    0    0    0
         blocker-sharp-12      0    0    0    0    0   17    0    0    0
         straight-18          67    0    0    0    0    0    0    0    0
         glove45-18           33    0    0    0    0    0    0    0    0
         blocker45-18         67    0    0    0    0   17    0    0    0
slap     spot                 5H   GH   GL   BH   BL   PL   PR   SS   LS
         straight-5            0    0   33    0    0    0    0    0    0
         glove45-5            17    0   17    0    0    0    0    0    0
         blocker45-5          17    0    0    0   17    0    0    0    0
         glove-sharp-5        17    0   50    0    0    0    0    0    0
         blocker-sharp-5      17    0    0    0    0    0    0    0    0
         straight-8           17    0    0    0    0    0    0    0    0
         glove45-8             0    0   17    0    0    0    0    0    0
         blocker45-8           0    0    0    0   33    0    0    0    0
         glove-sharp-8        33    0    0    0    0    0    0    0    0
         blocker-sharp-8       0    0    0    0    0    0    0    0    0
         straight-12           0    0    0    0    0    0    0    0    0
         glove45-12            0    0    0    0    0    0    0    0    0
         blocker45-12          0    0    0    0   17    0    0    0    0
         glove-sharp-12        0    0    0    0    0    0    0    0    0
         blocker-sharp-12      0    0    0    0    0   17    0    0    0
         straight-18           0    0    0    0    0    0    0    0    0
         glove45-18            0    0    0    0   33    0    0    0    0
         blocker45-18          0    0    0    0    0    0    0    0    0

By type and hole (all spots): save %, goals / on target, misses, the average time the goalie had (s)
type     hole           save%    goals/on   miss   time
snap     five           100.0     0/108        0   0.28
snap     glove_high      88.7    12/106        2   0.30
snap     glove_low       83.7    17/104        4   0.29
snap     blocker_high    88.5    12/104        4   0.30
snap     blocker_low     85.0    15/100        8   0.29
snap     pad_l           79.0    22/105        3   0.29
snap     pad_r           77.1    24/105        3   0.30
snap     short           88.0    13/108        0   0.30
snap     long            84.3    17/108        0   0.30
snap     ALL             86.1   132/948       24   0.29
wrist50  five           100.0     0/108        0   0.29
wrist50  glove_high      87.0    14/108        0   0.30
wrist50  glove_low       81.4    19/102        6   0.30
wrist50  blocker_high    89.2    11/102        6   0.31
wrist50  blocker_low     81.4    19/102        6   0.30
wrist50  pad_l           86.0    15/107        1   0.30
wrist50  pad_r           80.8    20/104        4   0.30
wrist50  short           87.0    14/108        0   0.30
wrist50  long            86.1    15/108        0   0.30
wrist50  ALL             86.6   127/949       23   0.30
wrist100 five            90.7    10/108        0   0.26
wrist100 glove_high      84.8    16/105        3   0.27
wrist100 glove_low       83.7    17/104        4   0.27
wrist100 blocker_high    85.6    15/104        4   0.28
wrist100 blocker_low     79.8    20/99         9   0.27
wrist100 pad_l           80.4    21/107        1   0.27
wrist100 pad_r           81.4    19/102        6   0.27
wrist100 short           87.0    14/108        0   0.27
wrist100 long            84.1    17/107        1   0.27
wrist100 ALL             84.2   149/944       28   0.27
slap     five            93.5     7/108        0   0.47
slap     glove_high     100.0     0/108        0   0.47
slap     glove_low       93.2     7/103        5   0.47
slap     blocker_high   100.0     0/105        3   0.47
slap     blocker_low     94.3     6/105        3   0.47
slap     pad_l           99.1     1/108        0   0.46
slap     pad_r          100.0     0/106        2   0.47
slap     short          100.0     0/108        0   0.47
slap     long           100.0     0/108        0   0.47
slap     ALL             97.8    21/959       13   0.47

Weakest holes (all types and spots): goal % of on-target shots
  pad_r          15.1%  (63 of 417, time 0.34 s)
  blocker_low    14.8%  (60 of 406, time 0.33 s)
  glove_low      14.5%  (60 of 413, time 0.33 s)
  pad_l          13.8%  (59 of 427, time 0.33 s)
  long           11.4%  (49 of 431, time 0.34 s)
  glove_high      9.8%  (42 of 427, time 0.34 s)
  short           9.5%  (41 of 432, time 0.34 s)
  blocker_high    9.2%  (38 of 415, time 0.34 s)
  five            3.9%  (17 of 432, time 0.33 s)

Weakest spots and holes (all types together; at least 4 on target): the top 12
  straight-5 at glove_low           45.8%  (11 of 24, time 0.22 s)
  blocker45-5 at pad_l              37.5%  (9 of 24, time 0.20 s)
  blocker45-5 at blocker_high       37.5%  (9 of 24, time 0.22 s)
  blocker45-5 at pad_r              37.5%  (9 of 24, time 0.22 s)
  glove45-8 at glove_low            37.5%  (9 of 24, time 0.25 s)
  blocker45-5 at long               37.5%  (9 of 24, time 0.22 s)
  glove45-5 at short                37.5%  (9 of 24, time 0.23 s)
  glove45-5 at pad_r                37.5%  (9 of 24, time 0.21 s)
  glove45-5 at pad_l                37.5%  (9 of 24, time 0.22 s)
  glove45-5 at blocker_low          37.5%  (9 of 24, time 0.21 s)
  glove45-5 at glove_low            37.5%  (9 of 24, time 0.21 s)
  glove45-5 at glove_high           37.5%  (9 of 24, time 0.22 s)

Likely exploits: a type, spot and hole that scores 90% or more (at least 4 on target)
  none
wrote docs/shots/shot_sim.csv (1296 rows)
```


## After #270 (good shots from range go in sometimes)

Sean: "Generally scoring from medium distance (near the hash marks in front of the net) or from long range (near the
blue line) seems way too hard without a perfect shot, even when using powers." The goalie no longer tracks a shot it
hasn't read (`Goalie.unread`), and reads a hard shot late more often from 6-24 m (`late_read`, `late_by`); see
`docs/DESIGN.md`, "Good shots from range go in sometimes (#270)". The tool has two new flags for it: `--dists=` (the
spots' distances, 5,8,12,18 by default) and `--ability=rocket|guided|blast` (the shooter is that class, its
with-the-puck ability armed; the blast puts a defender 3 m out in the shot's path); and a "By distance" table.

The usual run (`--trials=6 --both`), before (the branch's base) and after, goal % of on-target shots by distance, all
angles and holes, and with `--dists=20` for the blue line:

```
               5 m     8 m    12 m    18 m    20 m
set, before    3.8%    0.8%    2.5%    0.6%    1.9%
set, after     3.8%    2.0%    6.5%    5.7%    5.1%
moving, before 18.5%  16.5%    4.1%    3.1%    6.5%
moving, after  18.5%  17.6%   10.9%   12.7%   14.4%
```

No likely exploits before or after. The new run by type (set, then moving):

```
By distance (all angles and holes): goal % of on-target shots
type          5 m      8 m     12 m     18 m
snap         7.4%     1.5%     6.1%    11.1%
wrist50      1.1%     1.9%     8.8%     3.7%
wrist100     3.8%     3.4%     9.0%     6.2%
slap         3.0%     1.1%     1.9%     1.9%
ALL          3.8%     2.0%     6.5%     5.7%

By distance (all angles and holes): goal % of on-target shots
type          5 m      8 m     12 m     18 m
snap        22.3%    23.8%    13.3%    13.6%
wrist50     24.5%    19.4%    16.5%    17.9%
wrist100    23.2%    25.8%    13.0%    17.9%
slap         4.2%     2.2%     0.8%     1.2%
ALL         18.5%    17.6%    10.9%    12.7%
```

```
Weakest holes (all types and spots): goal % of on-target shots
  glove_low       7.2%  (30 of 416, time 0.32 s)
  pad_r           7.1%  (30 of 424, time 0.32 s)
  pad_l           6.3%  (27 of 432, time 0.32 s)
  blocker_high    5.5%  (23 of 415, time 0.33 s)
  blocker_low     5.5%  (23 of 416, time 0.32 s)
  glove_high      3.5%  (15 of 427, time 0.32 s)
  short           2.1%  (9 of 431, time 0.32 s)
  long            2.1%  (9 of 431, time 0.32 s)
  five            0.0%  (0 of 432, time 0.32 s)

Weakest holes (all types and spots): goal % of on-target shots
  blocker_low    18.9%  (76 of 402, time 0.33 s)
  glove_low      18.2%  (75 of 413, time 0.33 s)
  pad_r          17.7%  (73 of 413, time 0.33 s)
  pad_l          16.7%  (71 of 425, time 0.33 s)
  long           14.7%  (63 of 430, time 0.33 s)
  glove_high     13.9%  (59 of 423, time 0.33 s)
  short          13.9%  (60 of 432, time 0.33 s)
  blocker_high   13.8%  (57 of 414, time 0.34 s)
  five            9.0%  (39 of 432, time 0.32 s)

```

With the abilities (`--trials=4 --both --dists=8,12,18,20 --types=wrist100 --ability=...`), goal % at 8 / 12 / 18 /
20 m, before -> after:

```
          set goalie                                   moving goalie
rocket    2.2 / 8.6 / 1.9 / 0.0  -> 3.4 / 10.5 / 24.1 / 25.0    29.3 / 11.4 / 16.7 / 16.7 -> 29.9 / 15.4 / 36.1 / 33.3
guided    0.0 / 3.9 / 2.8 / 2.8  -> 0.0 /  6.1 / 15.7 /  8.3    23.3 /  3.9 /  7.4 /  2.8 -> 43.9 / 40.6 / 24.1 / 16.7
blast    10.6 / 0.0 / 0.9 / 2.8  -> 11.7 / 7.2 /  0.9 /  0.0    22.8 /  1.1 /  2.8 /  0.0 -> 24.0 / 13.7 / 22.2 / 13.9
sneak     1.1 / 0.0 / 1.9 / 0.0  -> 2.2 /  5.8 /  6.5 /  0.0    14.7 /  6.1 /  0.9 /  0.0 -> 16.4 / 15.5 / 22.2 / 13.9
```

Their "likely exploits" at 4 trials are single cells of 4 of 4: before, the blast at straight-8 blocker_low; after, the
rocket at glove45-18 long (set) and straight-20 five-hole (moving). Four shots is too few to call either an exploit.

Reading (Claude's): from 5 m nothing changed; from the hash marks and the blue line a good shot now goes in about one
time in sixteen against a set goalie and one in eight against a moving one, and the abilities help most from
there. The slap is still read off its wind-up (never late) and scores no more than before.
