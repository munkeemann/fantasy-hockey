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
| a halfling rogue in a feathered cap and a hooded cloak (`realm_rogue`, a Meshy model, about 1.3 m on the ice); the cloak takes the team colour | a goblin tavern lass (`greenskins_rogue_lass`, the default skin since #361) or the goblin cutpurse (`greenskins_rogue`, a Meshy model, about 1.3 m; the tunic takes the team colour): a person picks with L / Y (`Skins`, `docs/DESIGN.md` "Skins") |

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

## With the puck (Y): Sneak attack, a wrap-around

Ticket 283, the owner: "Change the sneak attack to be sort of an automated wrap-around attempt. look this up. as long as
he's behind the opposing net and moving laterally, pressing y will cause him to wrap around the goal and try to sneak it
into the close corner. ignore crosshair aim for this one. and try to animate it too." It took the place of ticket 174's
sneak attack (a shot the goalie read late if it had just slid).

- **When:** with the puck, behind the goal line he attacks, skating across at 1.5 m/s or more, not yet past the post he
  is heading for. He can start up to 4.5 m outside the other post. Anywhere else nothing happens and no cooldown is
  spent; the HUD says GET BEHIND THE NET or SKATE ACROSS BEHIND THE NET.
- **What happens:** it runs by itself. He skates along the back of the net and round the post he was heading for, lets go
  with his bottom hand, reaches the stick round the post and tucks the puck in low, just inside that post (20.47 m/s; 16 before ticket 365). About half a
  second to a second from Y to the shot. Where the crosshair or the left stick points has no say.
- **The goalie** slides to that post too, but through its own net it follows the puck 0.16-0.56 s late. So the further he
  comes from, and the faster, the better it works.
- **What stops it:** a body check, a stick check, roots, a freeze: anything that takes his puck or his feet.
- Cooldown: 10 s from Y, shared with the smoke bomb.

Measured against the AI goalie with nobody defending, 160 tries each, started at 4 and at 9 m/s:

| Started | Goals |
|---|---|
| 4.5 m to the far side of the middle | 58% / 60% |
| 2.5 m to the far side | 49% / 58% |
| 1 m to the far side | 34% / 48% |
| 0.3 m to the far side | 18% / 36% |
| already on the near half | hardly ever: the goalie is on that post |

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
- **Sneak attack:** near the net with the puck and Y ready, on 40% of his carries he takes it in behind the net and wraps
  it round.
- **Pickpocket** is passive: a bot gets it by playing defence near the carrier.

In selfplay (`--lineup=hgl,hml`, 6 games, seed 3): 3.3 bombs a game, 6 shots through smoke (2 goals), 2 pickpockets
(the sneak attack of then is gone).

## Effect and sound

- `scripts/view/rogue_fx.gd` (`RogueFx`): the bomb, a black iron ball with a burning fuse, on its lob; the burst's
  flash and a soot ring on the ice; then 44 grey-violet puffs filling the cloud, swelling and drifting, thinning out
  over the last 0.45 s. The dagger glint on his blade on the way round the net.
- The wrap-around's clips, `wrap` (the net on his stick side) and `wrap_b` (across his body, the backhand), 0.62 s: low
  beside the post, the far leg driving out, the stick at full reach round the post in one hand, the other arm out for
  balance, from photographs of wrap-around goals. The shot leaves 0.22 s in.
- `PuckView.smoke_hides` (set by the game from `RogueFx.covers`) hides the puck and its marker in a cloud.
- Sounds, from the game's own: the bomb leaves his hand with the pass's flick (high, quiet); it bursts with the ice
  shatter's pop (low) and the hockey stop's spray slowed into a hiss; starting a wrap-around rings the post's clang,
  quiet and high; a pickpocket is a steal.

## Counters: what beats it

- The smoke only hides: skate round the cloud, or shoot from outside it. The goalie isn't fooled by shots that don't
  cross it.
- The wrap-around is a set path: meet him at the post with a check or a stick, or keep him from getting behind the net. A
  goalie already on that post saves it.
- Pickpocket needs him beside or behind you: face him, or pass before he closes in.
- He is a light: a heavy floors him with an average check, and a Ranger's arrow bursts him.

## Tickets

- Ticket 82: the weights and classes.
- Ticket 127: the class planned (ticket 174 took its place).
- Ticket 174: the class built.
- Ticket 283: the sneak attack became a wrap-around.
- Ticket 301: concentration leaves his smoke alone: it's a thrown thing, and stands when he is floored (Claude's choice).
