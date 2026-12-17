# The ceiling: the best shots in the game (#334)

17 December. A search played about 85,000 shots through the real match code, shooting as a person does (a crosshair and
a held trigger, with a steady hand's 0.4 degrees of wobble). It kept the best shot of each different kind for all eight
classes, then tried each again on new random numbers. Every row and number is in `shots.csv`.

**Measured before pucks bounced off bodies (#338, the same day).** The rates alone against the goalie still hold; the ones
against six bots are probably a little lower now. Checked again with bodies in the way, 40 tries each against the goalie: the
Cleric's shot aimed behind her 40 of 40 from 33, 14 and 10 m, aimed at the corner 0, 2 and 0.

How to read the rates:

- **Alone** is the shooter against the computer goalie only, 200 tries unless it says otherwise.
- **Six bots** is the same shot with three ordinary defenders, the nearest starting 5 m away, 50 tries. A shot that
  never got away counts as a miss.
- **Off by** is the same shot with the crosshair that many degrees wrong, or let go early or late, 40 tries each.

## In short

1. **The Cleric's guided shot is broken when you aim away from the net.** Armed, with the crosshair behind her, she
   scored 200 of 200 from centre ice. Aimed at the corner, as intended, the same shot scored 25 of 200 at best.
2. **Sean's shot off the back of his own net is real.** 194 of 200 alone with a slap shot, 42 of 50 against six bots
   with a snap shot.
3. **The goalie does not react to a pass.** Passing (A) the puck into the net beats shooting from 9 to 15 m out
   in front, but it needs the stick within about a degree.
4. The rest is good hockey: move the goalie, then shoot at what it left. Defenders stop most of it.

**Since then** (ticket 347, 17 Dec): the goalie follows the guided shot's curve (less surely close in, as the owner wants it) and
reads a pass going in like a shot, so 1 and 3 no longer work as written below. The whole swing again
(`sky --n=6`, 10,080 shots): to the side and above level 482 of 3,840 (13%, 49% before), behind her and above level 163 of
1,440 (11%, 82% before). What is left is close in: 39% from 7 m, 21% from 14 m, 1% from 24 m and further (45 degrees or more
off the net).

## Exploit: the Cleric's guided shot

**How:** with the puck press Y, turn the camera round until the crosshair is behind you and level or higher, tap LT.
The puck leaves sideways or upward, curls over the rink and drops into the net.

| Cleric, Y armed, standing still, snap shot | Alone | Off by 4 degrees | Six bots |
|---|---|---|---|
| Own half, crosshair on her own net | 200 of 200 | 45% | 50 of 50 |
| Own half, crosshair straight ahead, as high as it goes | 200 of 200 | 93% | 50 of 50 |
| Centre ice, crosshair behind her and up | 200 of 200 | 100% | 36 of 50 |
| 14 m out, crosshair behind her and up | 200 of 200 | 100% | 38 of 50 |
| 7 m out, crosshair 90 degrees to the side | 200 of 200 | 100% | 27 of 50 |
| 14 m out, crosshair on the top corner (as intended) | 25 of 200 | not tested | 1 of 50 |
| 10 m out, crosshair on the top corner (as intended) | 0 of 200 | not tested | 6 of 50 |

Letting go 150 ms early or late changed nothing in the first five rows.

Swinging the crosshair all the way round from ten spots (10,080 shots):

- within 20 degrees of the net, at normal heights: 64 of 1,800 scored (4%)
- 45 to 130 degrees to the side, above level: 1,872 of 3,840 (49%)
- behind her, above level: 1,186 of 1,440 (82%), and 1,048 of 1,152 (91%) leaving out her own end

**Why it works**

- Any crosshair direction still picks a corner of their net (`Match.guide_corner`, match.gd:2662).
- However far off the aim is, the puck is turned to leave at most 52 degrees off the line to that corner
  (`GUIDE_OFF`, match.gd:2701). So a backward aim gives the widest curve the game allows, for free.
- The goalie reads a guided puck as flying straight at the corner (`Goalie.read_vel`, goalie.gd:789) and stands on that
  straight line. The puck is on a curve and comes in from about 52 degrees to the side or from above.
- From far out the curve peaks 4 to 12 m up, over most defenders.

**Recommendations** (nothing is changed here)

- Have the goalie read where the curve will really arrive. This is the actual fault.
- Cut `GUIDE_OFF` to about 20 degrees, and don't guide a shot aimed more than about 45 degrees from their net.
- Then look at the shot aimed as intended. At 0 to 12% from 10 to 14 m it looks too weak, so fixing only the exploit
  would leave her ability poor.

## Sean's shot: off the back of his own net

**It was not in the play logs.** Every match from 13 to 16 December on this PC was checked. Only the local player is in
them: an online friend's play is recorded on the host's PC, so Sean's is probably on his. The shot below is a
re-creation, not his exact one.

| Cleric, Y armed, behind or beside her own net | Alone | Off by 1 degree | Off by 2 degrees | Six bots |
|---|---|---|---|---|
| Slap shot into the side of the net, after a toe drag | 200 of 200 (187 off the net) | 100% | 70% | 1 of 50 |
| Slap shot into the net, standing | 194 of 200 | not tested | not tested | 0 of 50 |
| Snap shot into the back of the net | 161 of 200 | 20% | 15% | 42 of 50 |

The slap shots fail against bots because the long wind-up is never left alone.

**Why it works:** the magic should end when the puck hits something. A post and the boards end it, but a bounce off the
outside of a net makes no event (`Puck._cage`, puck.gd:269), so the guiding carries on
(`Match._puck`, match.gd:4028). The puck then flies the whole rink on the wide curve described above.

There are two versions. The real bounce needs a steady hand. Just aiming at your own net from a little up the ice
needs none, and it scores more. If it was the second, Sean may have seen the puck pass the net without touching it.

**Recommendation:** end the guiding on any net bounce if you want the rule to be consistent. It is a rare, funny shot.
Fixing what the goalie reads would take most of its power and could leave the trick in.

## A hole in the rules: passing into the net

**How:** stand in front, hold A for about half a second with the left stick at a low corner, let go.

Standing still, goalie set, at the low corner (Paladin, Cleric and Barbarian together, 180 tries each):

| From | Pass | Snap shot | Wrist shot | Slap shot |
|---|---|---|---|---|
| 5 m out | 49% | 21% | 0% | 0% |
| 10 m out | 67% | 11% | 13% | 0% |
| 15 m out | 48% | 9% | 14% | 0% |
| 21 m out | 6% | 14% | 10% | 11% |

**Why it works:** only a shot records who shot it (`Match._let_go`, match.gd:3532). The goalie ignores a loose puck with
no shooter, both for sliding across and for its save move (goalie.gd:506 and 706). It stops a pass only by being in
the way.

**How hard:** the stick has to be very exact. The Cleric's pass went from 61% to 40% at 1 degree off and 5% at 2
degrees. Against six bots the passes scored 0 to 18%. From 4 m to the side it was no better than shooting.

**Recommendation:** let the goalie read a pass that is going in as it reads a shot, perhaps a little later.

## Strong and fair: the best shot for each class

All of these move the goalie first or use a gap it leaves. Distances are from the goal line.

| Class | What to do | Alone | Off by 1 / 2 degrees | Six bots |
|---|---|---|---|---|
| Paladin | Cut across the crease from the side, moving out. Just past the middle, tap LT low to the side you are heading for | 198 of 200 | 93% / 28% | 34 of 50 |
| Monk | Deke (X) across the front, then snap low inside the far post from the doorstep | 197 of 200 | 75% / 40% | 12 of 50 |
| Ranger | Y, cut across 5 m out with a deke, short wrist shot back where you came from | 193 of 200 | 83% / 25% | 8 of 50 |
| Ranger | Hold LT 1.5 s as a fake while skating in, then snap low from 6 m out on the left | 198 of 200 | 70% / 75% | 4 of 50 |
| Sorcerer | Deke (X) across the front, snap from 1 m out | 200 of 200 | 95% / 38% | 8 of 50 |
| Barbarian | 3 m in front: fake, then snap along the ice to the far corner | 197 of 200 | 68% / 40% | 0 of 50 |
| Rogue | Y while skating behind the net: the wrap-around | 175 of 200 | 90% / 88% | 3 of 50 |
| Rogue | Full speed across the front, quick wrist shot back the other way | 133 of 200 | 38% / 33% | 7 of 50 |
| Druid | No great shot alone. Best: a wrist shot from 17 m after a fake | 70 of 200 | not tested | 5 of 50 |

- **Strong and easy:** the Paladin's cut across the crease. It is the only fair one that beats six bots most of the
  time. Letting go 50 ms too early drops it to 30%. Up to 100 ms late costs nothing.
- **Easy but well defended:** the Rogue's wrap-around. Aim doesn't matter, and it almost never gets away in traffic.
- **Real skill:** the Monk's deke. 100 ms late and it never scored.

**One-timers and tips.** With a perfect feed in front, a one-timer scored on 194 to 200 of 200 for the Paladin, Ranger,
Cleric, Druid and Rogue. The Monk's best scored 146 of 200 and the Sorcerer's 50 of 60. The Monk's tips of a teammate's
shot scored 198 to 200 of 200. Against six bots the best was the Paladin's, 17 of 50. The
Barbarian's best scored only 16 of 60; the search tried few, so don't read that as a weakness.

## What did not turn up

- No class but the Cleric showed a good shot off a net or the boards. The search looked for them for 7 minutes on three
  processors. The nearest were a Rogue snap off their net (3 of 8) and a Ranger rocket off the boards (1 of 5).
- Long shots are weak. Standing still from the far end to just past centre, the Druid's shots scored 0 to 10%.
- One odd one: a Druid wrist shot from his own end went in 53 of 200 times alone. It fell to nothing at 1 degree off and
  scored 0 of 50 against bots.

## Limits

- Only the computer goalie was tested, not a person in goal. The six-bot test starts from a made-up set-up, not from
  real match play, and has 50 tries a shot, so read it as roughly plus or minus 14 points.
- A search shows what it found. Other good shots may exist, and the time given to each class was short.
- Rebounds were counted when they went in, but not searched for on their own.
- "Alone" means no defender, so it is a ceiling and not what to expect in a match. In the logs the local player's
  guided shots scored 8 of 22.
