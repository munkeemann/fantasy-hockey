# The Druid (medium)

**In the game** (tickets 141, 156, 164). A person picks it on the join
screen or in practice. All numbers are Claude's. [All classes](README.md)

## The owner's words

> "Let's do Druid next. Medium elf for the realm. Hockey stick isn't just a leafy staff with a hockey blade. Active is
> roots that instantly trip player in crosshairs. Passive idk" (ticket 141)

> "3, 1, 2. For sticks and animations" (ticket 141: the Realm stick 3, the Greenskins stick 1, the roots look 2)

> "9th class" (ticket 141)

> "The Druid's ability doesn't do anything despite the fact that it says it adds roots. Make roots hold nearby
> characters in place for a short time." (Sean, ticket 156)

> "Instead of the druid ability just being in an area around him, make it a line ability where he is aiming" (Sean,
> ticket 156)

> "druid roots increase cooldown by 50%" (ticket 281)

## Weight

Medium: its own entry, `Skater.ROLES["druid"]`, size 1 and weight 1.0 (as the Sniper), a touch quicker than the
Sniper with a softer shot.

| Top / sprint | Push | Turn | Weight | Shot | Stamina | Size |
|---|---|---|---|---|---|---|
| 10.2 / 12.8 m/s | 12.0 m/s/s | 3.0 | 1.0 | 33 m/s | 1.3 (about 4.3 s of sprint) | 1 |

His hockey stop brakes at 17.5 m/s/s (the Sniper 17, the Ranger 18).

## Bodies per faction

| The Realm | The Greenskins |
|---|---|
| the D&D game's male elf (`realm_druid`, `body_elf_m`, 1.95 m on the ice), clearly not the Realm's Ranger: a purple tunic that takes the team colour, its white trim turned a pale bark tan, and a hooded earth-brown cloak with no quiver | a stout frog man (`greenskins_druid`, 2.09 m with his hat; ticket 468, the owner's pick, below): a lily pad for a hat, a hooded poncho of woven orange reed that takes the team colour, a belt hung with gourds and herb pouches; his olive skin and the lily pad stay green |

> "Let's make a new model for the greenskin Druid. He looks too much like a regular orc right now." "Use Claude 3d
> modeling for these instead of meshy" (ticket 468)

![The Greenskins' Druid](../concept/druid_greenskins.jpg)

The frog man is modelled, painted and rigged in code (`tools/skaters/make_greenskins_druid.py`, on `body_kit.py`).

The elf's cloak is the Ranger's build-made one (`build_all.py`'s `CLOAK`), in earth-brown cloth (`CLOAK_CLOTH`, `--cloak-cloth
earth`) and without the quiver (`NO_QUIVER`, `--no-quiver`). Both Druids have the roots and the thorns: they are the class's,
not one character's.

## The stick

Each carries a Meshy staff-stick, the owner's picks of the concept art, fitted by `tools/skaters/prep_stick.py`
(stood on the blade, textures cut to 1024 px). Not a leafy staff with a blade stuck on: the blade is part of the wood.

| The Realm (pick 3): peeling birch bound in vine, an antler whose main tine lies flat on the ice as the blade | The Greenskins (pick 1): gnarled swamp wood with moss and mushrooms, a root bent into the blade |
|---|---|
| ![The Realm's staff-stick](../concept/druid_stick_realm.jpg) | ![The Greenskins' staff-stick](../concept/druid_stick_greenskins.jpg) |

## Active (Y): Entangling Roots

Numbers from `scripts/sim/match.gd` (`ROOTS_*`). Ticket 156 changed it from a crosshair trip to a line that holds.

**Why it seemed to do nothing before (ticket 156):** the old roots needed the crosshair's ray within 0.35 m of an
opponent's body. Played without aiming at someone, that was so only about 7% of the time (measured headless in a
match); a miss gave a half-second NO TARGET and nothing else. With the puck, which is how practice starts, Y did
nothing at all, not even a word. In Free skate there is nobody to root anyway.

- **Always casts:** Y (V) without the puck always casts and always starts the 16.5 s cooldown, even if nobody is held.
- **Aim:** where he is aiming. A person's line goes from him toward the spot where the crosshair meets the ice (aiming
  above the horizon: the crosshair's direction laid on the ice). A bot's toward the opponent it picked.
- **The line:** at the stamp, 0.13 s after Y (8 frames), vines burst up along a straight line on the ice from where he
  is, 12 m long, cut short by the boards, 1.5 m wide (0.75 m either side). Every opponent skater whose body touches
  that band is held: never a goalie, never a teammate, nobody already down, and never one in holy light (the
  Paladin's, or a Cleric's shield, ticket 177: the vines can't hold him, a "holy_block"; lit up while held, he shrugs
  them off at once).
- **Held in place:** its skates can't move. It stops (from full speed in about 0.4 s), can't skate, skate backwards
  (RB without the puck, ticket 216), sprint, body check or deke, but stays on its feet, turns toward its stick, keeps
  the puck and can pass, shoot, stick check and dangle (RB with the puck, ticket 218: the toe drag, the puck across,
  between the legs and the shield only move the puck on his blade, so they still work; Claude's call). No trip, no
  puck knocked loose any more.

  | Light | Medium | Heavy |
  |---|---|---|
  | 1.5 s | 1.5 s | 1.1 s (tears free sooner) |

  A knockdown, a pin or a faceoff frees it early.
- **Concentration** (ticket 301): the hold lasts only while he stays up. Knocked down or killed, everyone he holds is
  free at once, the vines sinking back; the cooldown stays spent. A stumble, a knock-back or a pin doesn't end it.
- **Only without the puck** (both hands on the staff to stamp it). With the puck Y is his penguin (below, ticket 164);
  the two share one wait, 16.5 s after the roots and 11 s after the penguin, so the roots are never ready while he is a
  penguin.
- **Silence:** within 4 m of an opponent Cleric Y does nothing (SILENCED, no cooldown; ticket 175), the roots and the
  penguin alike.
- **The move:** he points the stick the way he aims and stamps the blade down (the `roots` clip: pointed by 0.07 s,
  stamped at 0.10 s, held, back by 0.5 s). He turns that way as he does and glides on, slowing.
- **Cooldown:** 16.5 s. The ability icon beside the crosshair (vines) counts it down (ticket 165). 11 s before ticket 281.

Measured in the sim tests: the line bursts 8 ticks after Y, 12 m long; a light, a medium and a heavy on it are held
1.5 / 1.5 / 1.1 s, stop and stay put while their sticks push and sprint is held, turn to their sticks, stay on their
feet, can't body check, and skate off once freed; a held carrier keeps the puck and shoots; nobody 1.4 m beside the
line, 0.9 m past its end or behind him is held, and the cooldown still runs; aimed off to the side the line goes that
way; a goalie and a teammate on the line are never held; aimed at the boards 5 m off the line stops at 4.5 m; Y held on
open ice casts every 16.5 s.

## With the puck (Y): the penguin

Ticket 164, the owner: "Druid - shape shift into a penguin that has increased basic stats". Numbers are
Claude's (`Match.PENGUIN_TIME`, `Skater.PENGUIN_BOOST`).

![The penguin: the owner's pick, look 2](../concept/druid_penguin.jpg)

- **Y (V) with the puck:** he turns into a stocky rockhopper penguin (feather crest, antler-and-leaf crown) in a puff
  of leaves and feathers, keeping the puck and his staff-stick. The Realm's is navy with a blue scarf (`realm_penguin`),
  the Greenskins' grey with an orange tabard and mushrooms (`greenskins_penguin`); Meshy models, the owner's look 2,
  1.6 m on the ice.
- **For 6 s, 15% better:** top and sprint speed, acceleration, turning, shot power, stamina and weight:

  | | Top / sprint | Push | Turn | Weight | Shot | Stamina |
  |---|---|---|---|---|---|---|
  | Himself | 10.2 / 12.8 m/s | 12.0 | 3.0 | 1.0 | 33 m/s | 1.3 |
  | Penguin | 11.7 / 14.7 m/s | 13.8 | 3.45 | 1.15 | 38 m/s | 1.5 |

  (With the puck everyone skates at 93% of top speed: 10.9 m/s as the penguin.) The extra weight makes him harder to
  knock down or check off the puck. He stays a medium.
- **Ends early:** knocked down (or burst, or beheaded) he turns back at once, with a puff; a faceoff turns him back too.
- **Cooldown:** 11 s from the shift to his next Y (`PENGUIN_COOLDOWN`; the roots' is longer since ticket 281). Without the puck Y is still the roots.
- **Bots** shift as they carry the puck into the offensive zone (from 2 m before the blue line).

Measured in the sim tests: from a standstill with the puck, 9.8 m/s after 2 s as the penguin (8.6 himself); a full
shot 37.9 m/s (33.0); back to himself after 6.0 s; Y held shifts again 11.0 s after the first.

## Passive: Thorns

Claude's suggestion (the owner: "Passive idk"); one line in `ROLES` (`"thorns": true`) and the `THORNS_*` numbers, so
it's easy to change or swap.

- A stick check whose blade sweeps over his body, or that knocks his puck loose, tangles the checker's stick in
  thorns: it stumbles 0.5 s (slowed to 60%, wobbling) and can't pick up the puck for 0.5 s. Once a stick check.
- A check that would knock his puck loose still does: the thorns only make the checker pay for it, so the puck is
  usually anyone's.

## How bots use it

A Druid bot plays as any medium and, with the roots ready and no puck, looks down the line toward each opponent 1.5 to
12 m away and casts that way when the line would hold:

- **the puck carrier in his own half** (2% of ticks while it lasts, so within about a second), or
- **a skater about to take a pass:** a loose, moving puck from its own team whose path passes within 1.2 m of it in
  the next second (8% of ticks).

The thorns need nothing from the bot. Bots play the usual three classes (the Barbarian, the Ranger, the Rogue); the Druid plays when a person picks it, for
themselves or for a bot (the join screen, ticket 200), or a tool's line-up asks (selfplay `--lineup=hdl,mdl`).

In bot matches (a Druid on each side, HDL v MDL, 20 games on seeds 100 / 200, problems 0; master's crosshair trip in
brackets): 8.2 / 7.8 goals a game (8.1 / 8.7), save % 49.1 / 51.8 (50.3 / 45.6), 20.1 / 21.3 casts a game (18.4 /
17.7 trips), 1.07 / 1.06 skaters held a cast, 72% / 73% of casts held the carrier, about 3% held nobody, two at once
1 cast in 10. With the bots casting at every carrier anywhere (5% of ticks) and at any two opponents they cast 30
times a game and scored 10.9 / 10.2 goals a game: Claude cut that back to the carrier in his own half and passes.
After the merge with the penguin and the newer master (14 Dec 2026; HDL v MDL, 20 games, seed 100, problems 0): 4.4
goals a game (master's goalies and shots have changed since), save % 77.4, 17.7 casts a game, 1.08 held a cast, 207
of 354 casts held the carrier, 18 held nobody; 6.5 penguin shifts a game.

## Effect and sound

The owner's pick, look 2:

![Entangling Roots: the concept](../concept/druid_roots.jpg)

- **The line of roots** (`scripts/view/roots_line_fx.gd`, its own piece, ticket 156): a wave of green vines lit from
  inside runs out from him along the line in 0.16 s, three across its width every 0.6 m, knee high, with leaves; a
  glowing band on the ice shows the line's whole reach and width, a dark crack with a green glow runs down its middle,
  ice chips fly up at the wave's front, a green light runs with it. It all sinks back by 1.0 s.
- **Held skaters** (`scripts/view/roots_fx.gd`, ticket 141's look): the ice cracks round its feet with a pulsing green
  glow and seven vines burst up and wrap its skates, shin to knee high; they hold for as long as it's held and sink
  back over 0.35 s when it's freed. The HUD says ROOTED! (ROOTED x2! for two) with a small camera kick at each.
- **The thorns** (`scripts/view/thorns_fx.gd`, its own piece): a knot of thorns and glowing green curls flickering
  round where the checker's blade touched him, fading over 0.6 s. The HUD says THORNS! when a person is in it.
- **Sound:** the stamp is the puck-taking tap, soft; the roots are free synth (`tools/synth_roots.py`: ice cracking, a
  woody groan, a rustle of leaves), heard from the line's middle (no knockdown thud since ticket 156: nobody falls); the thorns are the arrow's thock and the steal's clack.

## Counters: what beats it

- **Stay off his line:** beyond 12 m, or out to the side of where he's aiming; a held skater can still pass, so get
  the puck to a teammate who isn't held.
- **Keep the puck moving:** a held carrier keeps the puck and can still pass and shoot.
- **Hit him first:** he's a medium; a body check doesn't get tangled (only a stick check does). Floor him and whoever
  he holds is free (ticket 301).
- **Use a body check, not a stick check,** to take his puck.
- **The cooldown** (16.5 s after the roots, 11 s after the penguin), and he can't cast with the puck.
- **Holy light** (the Paladin's Y with the puck, a Cleric's shield): the vines can't hold him.
- **A Cleric near him** (4 m): her silence stops his Y.
- **Goalies** never are held.

## Tickets

- Ticket 82: the weights and classes.
- Ticket 141: the class.
- Ticket 156: the roots hold a line of skaters in place instead of tripping the one in the crosshair.
- Ticket 164: the penguin, his Y with the puck.
- Ticket 281: the roots' cooldown half as long again; the penguin keeps its 11 s.
- Ticket 301: concentration: floored or killed, his hold ends. (The penguin ended on a knockdown already.)
- Ticket 115: the Ranger, whose crosshair aiming and build-made cloak he shares.
- Ticket 123: the Paladin, whose ability bar he shares.

## Open questions

- All numbers above, once the owner has played it: the line (12 m long, 1.5 m wide), the hold (1.5 s, a heavy 1.1 s),
  the cooldowns.
- Thorns is Claude's: keep it, or another passive?
- The penguin's 6 s, 15% and ending when knocked down are Claude's.
- The orc body for the Greenskins is Claude's pick.
- From the front the Realm elf's hood can read a little like long hair, and the robe a little "monk".
