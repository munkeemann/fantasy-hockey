# The Druid (medium)

**In review** (ticket 141): built on its own branch, waiting for the owner's review. A person picks it on the join
screen or in practice. All numbers are Claude's. [All classes](README.md)

## The owner's words

> "Let's do Druid next. Medium elf for the realm. Hockey stick isn't just a leafy staff with a hockey blade. Active is
> roots that instantly trip player in crosshairs. Passive idk" (ticket 141)

> "3, 1, 2. For sticks and animations" (ticket 141: the Realm stick 3, the Greenskins stick 1, the roots look 2)

> "9th class" (ticket 141)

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
| the D&D game's male elf (`realm_druid`, `body_elf_m`, 1.95 m on the ice), clearly not the Realm's Ranger: a purple tunic that takes the team colour, its white trim turned a pale bark tan, and a hooded earth-brown cloak with no quiver | the D&D game's male orc (`greenskins_druid`, `body_orc_m`, 2.0 m; Claude's pick): a slate tunic that takes the team colour, gold trim turned moss, the same hooded earth-brown cloak |

The cloak is the Ranger's build-made one (`build_all.py`'s `CLOAK`), in earth-brown cloth (`CLOAK_CLOTH`, `--cloak-cloth
earth`) and without the quiver (`NO_QUIVER`, `--no-quiver`). Both have the roots and the thorns: they are the class's,
not one character's.

## The stick

Each carries a Meshy staff-stick, the owner's picks of the concept art, fitted by `tools/skaters/prep_druid_stick.py`
(stood on the blade, textures cut to 1024 px). Not a leafy staff with a blade stuck on: the blade is part of the wood.

| The Realm (pick 3): peeling birch bound in vine, an antler whose main tine lies flat on the ice as the blade | The Greenskins (pick 1): gnarled swamp wood with moss and mushrooms, a root bent into the blade |
|---|---|
| ![The Realm's staff-stick](../concept/druid_stick_realm.jpg) | ![The Greenskins' staff-stick](../concept/druid_stick_greenskins.jpg) |

## Active (Y): Entangling Roots

Numbers from `scripts/sim/match.gd` (`ROOTS_*`).

- **Aim:** the crosshair, as the Ranger's arrow. Y (V) roots the first opponent skater the crosshair's ray meets or
  passes within 0.35 m of (an upright body, its own height), up to 18 m from him. Teammates and goalies are passed over
  (goalies are immune); nobody already down. A bot's goes to the opponent its point is on.
- **No target:** nothing happens. No cast, no cooldown spent; the HUD says NO TARGET. (Claude's pick of the ticket's
  two choices: no fizzle effect.)
- **Only without the puck** (both hands on the staff to stamp it).
- **The move:** he points the stick at the target and stamps the blade down (the `roots` clip: pointed by 0.07 s,
  stamped at 0.10 s, held, back by 0.5 s). He turns toward the target as he does and glides on, slowing.
- **The trip, instant:** the target is locked at the press, and the roots burst up under it at the stamp, 0.13 s after
  Y (8 frames). It is floored (the knockdown's DOWN, then the usual 0.45 s getting up), keeping 30% of its speed, and
  loses the puck (knocked off its stick to lie near its feet). Every weight goes down:

  | Light | Medium | Heavy |
  |---|---|---|
  | 1.2 s down | 1.0 s | 0.7 s |

  A target that went down or out of play in that eighth of a second is spared (the vines still burst).
- **Cooldown:** 11 s. The ability icon beside the crosshair (vines) counts it down (ticket 165).

Measured in the sim tests: a trip lands 8 ticks after Y; down 1.2 / 1.0 / 0.7 s by weight; 17.7 m roots, 18.3 m
doesn't; a crosshair 0.7 m from the target's middle (0.25 m off its body) roots, 1.4 m off doesn't; the puck comes loose; a goalie in the crosshair is
never rooted (no cast); a teammate in front is passed over for the opponent behind; Y held roots every 11.0 s.

## With the puck (Y): the penguin

Ticket 164 (in review), the owner: "Druid - shape shift into a penguin that has increased basic stats". Numbers are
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
- **Cooldown:** the roots' 11 s, from the shift. Without the puck Y is still the roots.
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

A Druid bot plays as a Sniper and, with the roots ready and no puck, roots (Y toward the target) an opponent 2 to 17 m
away and roughly in front of him:

- **a carrier rushing his net:** in his own half, skating at his net at 3 m/s or more (1.2% of ticks while it lasts,
  so about once in a 1.4 s rush), or
- **a skater about to take a pass:** a loose, moving puck from its own team whose path passes within 1.2 m of it in
  the next second (12% of ticks).

The thorns need nothing from the bot. Bots play the usual three classes; the Druid plays when a person picks it, or a
tool's line-up asks (selfplay `--lineup=hdl,mdl`).

In bot matches (6 games, seed 3, problems 0): a Druid on each side (HDL v MDL) 5.0 goals a game, save % 69.5,
17.5 roots a game, every one a trip (73 of 104 knocked a puck loose), thorns 6 a game. With every new class on the
ice (Sorcerer, Druid, Dangler v Paladin, Druid, Ranger) 4.3 goals, save % 75.2, 14.8 roots a game. The usual three
(HML v HML) on the same seed: 5.2 goals, save % 76.3. Before Claude halved the bots' eagerness (a rushing carrier
3% of ticks, a pass 25%) they rooted 21 times a game.

## Effect and sound

The owner's pick, look 2:

![Entangling Roots: the concept](../concept/druid_roots.jpg)

- **The roots** (`scripts/view/roots_fx.gd`, its own piece): the ice cracks round the target with a pulsing green glow
  in the cracks, and seven green vines lit from inside burst up in 0.14 s, curling round and in to the skates, shin to
  knee high, leaves along them; ice chips and leaf bits fly up and fall back; a brief green light. The vines follow the
  tripped skater and sink back into the ice over the last 0.35 s of 1.7 s. The HUD says ROOTED! with a small camera
  kick.
- **The thorns** (`scripts/view/thorns_fx.gd`, its own piece): a knot of thorns and glowing green curls flickering
  round where the checker's blade touched him, fading over 0.6 s. The HUD says THORNS! when a person is in it.
- **Sound:** the stamp is the puck-taking tap, soft; the roots are free synth (`tools/synth_roots.py`: ice cracking, a
  woody groan, a rustle of leaves), with the knockdown's thud; the thorns are the arrow's thock and the steal's clack.

## Counters: what beats it

- **Stay out of his crosshair:** behind a teammate of his, beyond 18 m, or skating across it.
- **Keep the puck moving:** a carrier rushing his net and a skater taking a pass are the bots' moments, and a quick
  pass gets rid of the puck before it's lost.
- **Hit him first:** he's a medium; a body check doesn't get tangled (only a stick check does).
- **Use a body check, not a stick check,** to take his puck.
- **The cooldown** (11 s), and he can't root with the puck.
- **Goalies** never are.

## Tickets

- Ticket 82: the weights and classes.
- Ticket 141: the class (in review).
- Ticket 164: the penguin, his Y with the puck (in review).
- Ticket 115: the Ranger, whose crosshair aiming and build-made cloak he shares.
- Ticket 123: the Paladin, whose ability bar he shares.

## Open questions

- All numbers above, once the owner has played it: the range (18 m), the trip times, the 11 s cooldown.
- Thorns is Claude's: keep it, or another passive?
- The penguin's 6 s, 15% and ending when knocked down are Claude's.
- The orc body for the Greenskins is Claude's pick.
- From the front the Realm elf's hood can read a little like long hair, and the robe a little "monk".
