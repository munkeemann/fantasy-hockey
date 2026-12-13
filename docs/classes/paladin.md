# The Paladin (heavy)

**Being built** (ticket 123), on its own branch; not in the game on master yet. The numbers below are that branch's,
Claude's, and are **to confirm when ticket 123 lands**. [All classes](README.md)

## The owner's words

> "Heavy will be barbarian and paladin to start." (ticket 82)

> "For his ability lets make him smite the area around him, knocking people back and knocking light players down."
> (ticket 123)

## Weight

Heavy (size 2, as the Bruiser). On the ticket 123 branch it is its own entry, `Skater.ROLES["paladin"]`: a touch slower
than the Bruiser and steadier. To confirm when ticket 123 lands:

| Top / sprint | Push | Turn | Weight | Shot | Stamina | Size |
|---|---|---|---|---|---|---|
| 8.8 / 10.8 m/s | 9.0 m/s/s | 2.3 | 1.6 | 30 m/s | 1.1 | 2 |

## Bodies per faction

| The Realm | The Greenskins |
|---|---|
| a new white-and-gold plate knight (Meshy, rigged) | the orc berserker |

## The stick

The owner's picks of the concept art:

- **The Realm:** white steel and gold, a sun-marked warhammer head above the blade.
- **The Greenskins:** a bronze-plated shaft with a war hammer on top and a scowling sun medallion.

Both are Meshy models. The concept pictures (the two sticks, the knight and the smite) come with ticket 123's branch,
as `docs/concept/paladin_stick_realm.jpg`, `paladin_stick_greenskins.jpg`, `paladin_knight_realm.jpg` and
`paladin_smite.jpg`; embed them here once it lands.

## Active (Y): Smite

The owner picked smite look 2: a pillar of light and a sun-shaped crack in the ice. All numbers to confirm when ticket
123 lands:

- **The move:** the stick comes up overhead in both hands (the wind-up anyone can read) and slams blade-first on the
  ice 0.4 s after Y; 0.85 s in all. He can still turn slowly in the wind-up (3 rad/s), and slows, feet planted.
- **The reach:** about 4 m, his middle to theirs; the crack on the ice shows it.
- **A hit**, on every opponent skater in reach: thrown straight away from him at 9 m/s at his feet, falling to 5 m/s
  at the edge, times 1.0 for a light, 0.8 for a medium, 0.5 for a heavy.

  | Target | What happens |
  |---|---|
  | light | knocked down for 1.1 s, loses the puck |
  | medium | knocked back (slowed and wobbling, as a body check's knock-back) |
  | heavy | stumbles |

  A medium or heavy thrown at 5.5 m/s or more loses the puck (a medium within about 2 m of him, never a heavy). One
  pinned to the boards is freed by it.
- **Never** a goalie (goalies are immune), a teammate, or anyone already down or out of play.
- **Cooldown:** 10 s (as the Ranger's arrow).

## Passive: steadfast

Can't be pinned on the boards (Claude's suggestion in section 12, kept). On the ticket 123 branch: a body check that
would pin him to the boards (ticket 76's pin) is shrugged off instead: he braces, wobbles, keeps the puck and his
speed, and the checker bounces off. In open ice he takes checks as any heavy does. To confirm when ticket 123 lands.

## How bots use it

On the ticket 123 branch (to confirm): a Paladin bot plays as a Bruiser and smites when, at the strike, two or more
opponents will be within 85% of the reach (15% of ticks), or one in reach has the puck, or a loose puck within 2.5 m
of him has an opponent in reach nearer it than his teammates (8% of ticks). Never for a goalie.

## Effect and sound

- **Look:** a pillar of light and a sun-shaped crack in the ice where the stick strikes, a ring of holy light bursting
  out; the light shows for about 1.6 s and the crack fades over it.
- **Sound** (to confirm): his skates dig in as the stick goes up (the hockey stop's scrape, low); the strike is its own
  boom, crack and bell (free synth); each skater it floors thuds down; two or more hit gets the crowd's gasp and a
  cheer.

## Counters: what beats it

- **The wind-up** (0.4 s overhead): get out of the 4 m ring.
- **Size.** A heavy is only shoved and keeps the puck; a medium at the edge keeps it too.
- **The cooldown** (10 s), and he's planted through the move.
- **Open ice.** Steadfast only matters at the boards: in the middle he takes checks as any heavy.
- **The goalie** is immune.

## Tickets

- Ticket 82: the weights and classes.
- Ticket 123: the class (building now).
- Ticket 76: the pin he can't be held by.

## Open questions

- All numbers above, once ticket 123 is reviewed and merged.
- Can a Smite stack with a teammate's body check or the barbarian's swing on a floored skater?
- Steadfast reads "pinned" as ticket 76's pin (Claude's reading). Is that what the owner meant?
