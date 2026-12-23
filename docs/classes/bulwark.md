# The Bulwark (heavy)

**In the game** (ticket 387), on bodies of his own (ticket 469). A person picks it on the join screen or in
practice. All numbers are Claude's first guesses.
[All classes](README.md)

## The owner's words

> "Bulwark. Y without puck: Creates a magic shield held in front of him (tracks with crosshairs) for 2 seconds. The
> shield has a wider hitbox and is used to deflect pucks. Look: He's a fat mage who wears transparent magical armor over
> a robe. Hockey stick: Wizards staff." (ticket 387)

> "I like bulwark too. maybe a sound effect when the puck hits him that shows it he absorbed the impact lol." "Bulwark:
> 1 for both."

Y with the puck and the passive were left open; the passive is Claude's (below), to be overruled; Y with the puck came with
ticket 476.

## Weight

Heavy: `Skater.ROLES["bulwark"]`, size 2, the heaviest and slowest skater.

| Top / sprint | Push | Turn | Weight | Shot | Stamina | Size |
|---|---|---|---|---|---|---|
| 9.4 / 11.7 m/s | 8.6 m/s/s | 2.3 | 1.7 | 29.5 m/s | 0.95 | 2 |

His hockey stop brakes at 12.5 m/s/s.

## Bodies per faction

> "And redo the bulwark model too. Get rid of his armor and just make him a big fat mage." "Use Claude 3d modeling for
> these instead of meshy" (ticket 469)

The widest skater there is, his belly the widest thing on him. The owner's picks of the concept pictures, modelled, painted
and rigged in code (`tools/skaters/make_realm_bulwark.py`, `make_greenskins_bulwark.py`, on `body_kit.py`); his tall hat
counts in his height (`LOOKS`):

| The Realm (`realm_bulwark`, 2.2 m) | The Greenskins (`greenskins_bulwark`, 2.35 m) |
|---|---|
| a jolly fat old wizard: a white beard, a blue robe with gold stars at the hem and cuffs, a sash, a tall bent hat | a fat old goblin warlock: a grey beard, his belly bare, a torn rust-orange robe with moss on the shoulders, a patched hat with a skull at its tip |
| ![The Realm's Bulwark](../concept/bulwark_realm.jpg) | ![The Greenskins' Bulwark](../concept/bulwark_greenskins.jpg) |

Team colour shades the robes, the sash and the hats. Sticks, kept from his first look: look 1, a crystal on a staff over a hockey
blade (`tools/skaters/prep_stick.py` rows `realm_bulwark`, `greenskins_bulwark`; a chip Meshy left floating off the
Greenskins' toe is dropped, `loose`).

## Active (Y, without the puck): Ward

Numbers in `scripts/sim/bulwark.gd`.

- A wall of pale blue light `WARD_OUT` 0.75 m in front of him, 4 m wide (`WARD_HALF` 2 m either side; 2 m wide before
  ticket 470, the owner: "widen his shield significantly, about twice the width for now"), for `WARD_TIME` 2 s. It turns toward the crosshair (a bot's: toward the puck) at up to `WARD_TURN` 7 rad/s while he skates on.
- A loose puck that reaches it from in front, under `WARD_HIGH` 1.9 m, bounces off as off a mirror, keeping `WARD_KEEP` 70%
  of its speed: shots, passes, rebounds, either side's. A shot from the other side
  counts as a block. Pucks from behind it pass through it.
- Never puts a puck down through the boards or past the net's front, where the wide wall reaches into them.
- Down early if he is knocked down or out.
- **Cooldown:** 9 s (`WARD_COOLDOWN`).

### Turning shots on net (ticket 470)

The owner: "have him deflect shots on goal on offense using his shield. Like have him put the shield up at an angle so it
goes on net."

- Stand on the far side of the shot's way from where it should go, and put the crosshair halfway between the shooter and
  the net. The puck leaves at the angle it came in at.
- **How forgiving** (26 m/s shots 2.5 to 4 m wide of the middle of an empty net, from the point, the middle and the dot;
  Y pressed 0.6 s before the shot, measured in 2 degree steps): how much of the crosshair's circle still scores is 8 to 26
  degrees 3 m out from the goal line (18 on average, 9 either way), 6 to 16 at 5 m (12, 6 either way), 8 to 10 at 8 m; from
  the dot at 8 m, 6 or less, the shot running almost along the wall.
- A teammate's shot coming at the front of the ward is left to it by his own stick (`Bulwark.cant_take`), and for
  `WARD_NO_PICK` 0.2 s after it bounces: the blade, out in front of the ward, took nearly every one that came in where he
  faces. Not while he holds LT for a one-timer. Passes and opponents' shots his stick still takes, as before.
- **Credit**, as the Monk's tip: a teammate's shot or pass that is on net off the ward is the Bulwark's shot on goal (the
  goalie reads it anew, a save counts), a goal is his and the shooter gets the assist. Off the ward and not on net it is
  nobody's new shot. An opponent's shot off the ward or his big body is a block on the scoreboard too.

## With the puck (Y): Blizzard (ticket 476)

> "let's have him slow everyone in a wide area around him when he has the puck. make it a blizzard animation, and reduce
> enemy speed by 50% for 3S if they're in the area"

It took the place of the ward pass (Claude's stopgap: a pass no opponent could touch).

- A storm `STORM_R` 7 m round him (14 m across; the rink is 29 wide) for `STORM_TIME` 3 s. It goes where he goes, and blows
  on if he passes, shoots or loses the puck.
- Every opponent in it skates at half speed (`CHILL_SLOW` 50% of the top speed, sprinting and gliding too; one going faster is
  braked to it in about 0.3 s, `CHILL_BRAKE`), until it ends or they get out (`CHILL_OUT` 0.5 m past its edge). Nobody for more than 3 s. Not
  goalies, not his own side. Holy light keeps it off.
- He skates 25% faster while it blows (`STORM_SPEED`; ticket 499). The balance run after ticket 476 left him last, 42% of his matches
  won, and the owner: "Buff it now". Till then the slow lasted out of the storm too; slowed defenders stayed in his passing lanes.
- Floored or killed, he loses it and everyone is free at once (concentration, ticket 301).
- **Cooldown:** 12 s (`STORM_COOLDOWN`), the ward's wait too, as every class's one wait.
- The owner's: the slow, its time, the blizzard. Claude's, to be overruled: the 7 m, the 12 s, that it is called with Y, that it follows
  him, his 25%, that a knockdown ends it.

## Passive: Big body (Claude's)

- Standing or gliding slower than `BIG_STILL` 2 m/s (4 mph), a loose puck at 3 m/s or more that hits him within `BIG_R`
  0.75 m of his middle (wider than any skater's body) dies at his feet: it keeps no speed of its own. He covers
  more of the net than anyone.
- The sound: a deep, soft thud (the boards' boom pitched right down and a muffled tap), and a ring of light at his
  feet.
- A blast (the Barbarian's) is not soaked: it floors him as any heavy.

## How bots use it

- **Ward:** an opponent carrier within 12 m and 18 m of his net, him in its lane to the net (within 1.6 m of the line),
  winding up or within 6 m; or a hard shot (8 m/s or more) coming straight at him from 10 m. Before any kneeling block.
- **Ward on offence** (ticket 470): within 11 m of their net, a teammate's shot going wide that will meet the ward within
  0.6 s: once he has seen it (his reaction time) he raises the ward turned to send it on net, and holds still. Never for
  a shot that is on net already.
- **Blizzard:** carrying, with an opponent within 4 m or two within 5.5 m (6% a tick, so within about a quarter of a second).
- Habit (`BotMind.HABITS`): stays home like the Paladin, a little less. Tournament job: front.

## The view

`scripts/view/class_fx.gd`: the ward (a pale blue wall with a bright rim over the top and down both ends, fainter ribs every
metre, rising and falling; drawn only as far as the boards), the ring at his feet when a puck dies on him. Icons: an arc with a puck off it,
and a snowflake in a whirl of wind. The blizzard is `scripts/view/blizzard_fx.gd`: snow and gusts of mist whirling round him,
ribbons of wind, frost on the ice under it and a ring in his side's colour at its edge; on whoever it slowed, flakes round the legs and frost at the
skates. Its howl is synthesised for free (`tools/synth_blizzard.py`); the other sounds are the game's own.
