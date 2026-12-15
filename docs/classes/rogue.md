# The Rogue (light)

**In the game** (ticket 174). A person picks it on the join screen or in practice. All numbers are Claude's.
[All classes](README.md)

## The owner's words

> "Rogue: Active - Throw a smoke bomb that obscures vision for 2 seconds (hides puck and makes it harder for goalie to
> react if puck is shot through cloud). With puck - Next shot is "sneak attack" that is harder to react to, but only if
> shooting while the goalie is or has recently slid across. passive - chance to "pickpocket" nearby enemy puck
> handlers on defense" (ticket 174)

> "light will be sorcerer, rogue, and cleric." (ticket 82)

## Weight

Light: its own entry, `Skater.ROLES["rogue"]`, size 0 and weight 0.7 (as the Dangler), a hair slower than the Dangler
and quicker than the Sorcerer.

| Top / sprint | Push | Turn | Weight | Shot | Stamina | Size |
|---|---|---|---|---|---|---|
| 10.9 / 13.8 m/s | 13.8 m/s/s | 3.5 | 0.7 | 31 m/s | 1.6 (about 5.3 s of sprint) | 0 |

His hockey stop brakes at 19.5 m/s/s.

## Bodies per faction

| The Realm | The Greenskins |
|---|---|
| a halfling rogue in a feathered cap and a hooded cloak (`realm_rogue`, a Meshy model, about 1.3 m on the ice); the cloak takes the team colour | a goblin cutpurse (`greenskins_rogue`, a Meshy model, about 1.3 m); the tunic takes the team colour |

The concept, look 2: ![The Rogues](../concept/rogue.jpg)

The Realm's Dangler (`realm_light`, the hero rogue) is a body of its own, hidden since ticket 242: the Rogue is the light the bots play.

## The stick

Each carries a Meshy stick fitted by `tools/skaters/prep_rogue_stick.py` (stood on the blade, textures cut to
1024 px): the Realm's has a knife's blade for its hockey blade; the Greenskins' is a crooked branch ending in a
cutpurse's hook, the hook lying on the ice as the blade.

## Active (Y): Smoke bomb

Numbers from `scripts/sim/match.gd` (`SMOKE_*`).

- **Aim:** the crosshair's spot on the ice, up to 15 m from him (aimed further, it lands at 15 m).
- **Only without the puck** (with the puck Y is the sneak attack, below).
- **The move:** he takes a bomb from his belt and throws it overhand (the `throw` clip, 0.6 s), turning toward the
  spot; it leaves his hand 0.30 s after Y and flies at 18 m/s (at least 0.2 s) in a lob.
- **The cloud:** where it lands it bursts into smoke 2.0 m round (about 4 m across) and 2.4 m high, for 2.0 s.
- **It hides the puck:** a puck in the cloud (and under 2.4 m) isn't drawn at all, nor its marker; bots don't see it
  either: they go for it where it was last seen outside the cloud (a carrier's own bot still knows it has it).
- **A shot through the cloud:** a shot whose path to the goal line passes through a standing cloud is read 0.15 s
  later by the goalie, with 0.15 m more error in its read.
- **Cooldown:** 10 s (shared with the sneak attack).

## With the puck (Y): Sneak attack

- Y with the puck arms his next shot (no cooldown spent if one is already armed). A white-gold glint flashes on his
  blade while it is armed; the HUD says SNEAK ATTACK READY.
- **The shot:** if the goalie he shoots at is sliding across (1.2 m/s or more sideways) or slid within the last
  0.5 s, it is a sneak attack: the goalie reads it 0.015 s later (a frame), with 0.04 m more error: a little, but against a
  goalie already moving the wrong way it is enough. If not, it's a normal shot
  and the charge is spent. The HUD says SNEAK ATTACK! or NO OPENING.
- Cooldown: 10 s from arming.

Measured in the sim tests: 40 shots on a sliding goalie, 24 goals (60%) as sneak attacks against 16 (40%) without
(tuned to land in 55-65%; the first numbers, 0.2 s and 0.12 m, scored 40 of 40); shot 0.35 s
after the slide stopped still counts, 0.80 s after doesn't.

## Dangles (ticket 218)

Like the Dangler, the Rogue can put the puck **between the legs** (RB tapped with the left stick ahead): the owner's
table gave it to "the Dangler only", and the helper's brief read the Rogue as today's Dangler, so both light puck
handlers have it (Claude's reading: `Match.LEGS_ROLES`; the Dangler is hidden since ticket 242, so today only he has
it). His other dangles reach as far as any
light class's. `docs/DESIGN.md`, "Dangles".

## Passive: Pickpocket

`ROLES`' `"pickpocket": true` and the `PICK_*` numbers.

- On an opponent skater carrying the puck (never a goalie), within 1.8 m of him (middle to middle), beside or behind
  the carrier (not in front of him), he has a 25% a second chance to lift the puck onto his own stick. A steal, with a
  `pickpocket` event; the HUD says PICKPOCKET! to him and to the one robbed.
- Not the same carrier again for 3 s; never a Paladin in holy light.

Measured: beside a carrier for a second, 43 of 200 times (22%).

## How bots use it

He is the light of the bots' usual line-up since ticket 242 (it was the Dangler), so there is one on every side nobody
changes.

- **Smoke:** a teammate carrying the puck in the zone they attack, 4.5-16 m from the net: 3% a tick, a bomb 3.5 m out
  from the goal line toward the carrier, so the goalie loses sight of the shot.
- **Sneak attack:** carrying the puck within 15 m of the net and the goalie sliding: arm it; armed and the goalie
  sliding (or just slid) with a lane: shoot.
- **Pickpocket** is passive: a bot gets it by playing defence near the carrier.

In selfplay (`--lineup=hgl,hml`, 6 games, seed 3): 3.3 bombs a game, 6 shots through smoke (2 goals), 7 sneak attacks
all on a sliding goalie (3 goals), 2 pickpockets.

## Effect and sound

- `scripts/view/rogue_fx.gd` (`RogueFx`): the bomb, a black iron ball with a burning fuse, on its lob; the burst's
  flash and a soot ring on the ice; then 44 grey-violet puffs filling the cloud, swelling and drifting, thinning out
  over the last 0.45 s. The dagger glint on his blade while the sneak attack is armed.
- `PuckView.smoke_hides` (set by the game from `RogueFx.covers`) hides the puck and its marker in a cloud.
- Sounds, from the game's own: the bomb leaves his hand with the pass's flick (high, quiet); it bursts with the ice
  shatter's pop (low) and the hockey stop's spray slowed into a hiss; arming the sneak attack rings the post's clang,
  quiet and high; a pickpocket is a steal.

## Counters: what beats it

- The smoke only hides: skate round the cloud, or shoot from outside it. The goalie isn't fooled by shots that don't
  cross it.
- The sneak attack needs the goalie to slide: a goalie that stays square makes it a normal shot.
- Pickpocket needs him beside or behind you: face him, or pass before he closes in.
- He is a light: a heavy floors him with an average check, and a Ranger's arrow bursts him.

## Tickets

- Ticket 82: the weights and classes.
- Ticket 127: the class planned (ticket 174 took its place).
- Ticket 174: the class built.
