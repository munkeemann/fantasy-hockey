# The Sorcerer (light)

**Built** (ticket 126); her active changed from an ice wall to a puck freeze in ticket 159. A person picks it on the join
screen or in practice. All numbers are Claude's. [All classes](README.md)

## The owner's words

> "light will be sorcerer, rogue, and cleric." (ticket 82)

> "Next class is sorcerer, it's a light gnome" (ticket 126)

> "Light goblin for greenskins" (ticket 126)

> "2 and 1 respectively. I like ice wall for the active. Make sure it's not long rang though. For passive let's make her have a longer range for picking up the puck (with magic attraction)" (ticket 126)

> "let's update mage so her active is different. let's have her freeze the puck for a moment if she's within a short range. handlers lose control and it can't be picked up until it's unfrozen." (ticket 159)

## Weight

Light: its own entry, `Skater.ROLES["sorcerer"]`, size 0 and weight 0.7 (as the Dangler), a touch slower and
softer-shooting than the Dangler.

| Top / sprint | Push | Turn | Weight | Shot | Stamina | Size | Pull reach |
|---|---|---|---|---|---|---|---|
| 10.7 / 13.6 m/s | 13.5 m/s/s | 3.4 | 0.7 | 30 m/s | 1.6 (about 5.3 s of sprint) | 0 | 2.75 m from her blade |

Her hockey stop brakes at 19 m/s/s. Light-only rules (the light's longer, quicker poke, a heavy bot hunting a light
carrier, a light dodging a bigger skater head-on) go by `Skater.weight_of`, so they hold for her too.

## Bodies per faction

| The Realm | The Greenskins |
|---|---|
| a gnome sorceress made for the game (Meshy, rigged by Meshy; `realm_sorcerer`, 1.3 m on the ice): a blue hooded robe and cape, white braids, leather gloves and boots, star and gear charms. The robe takes the team colour | the D&D game's female goblin (`greenskins_sorcerer`, 1.3 m), the owner's "light goblin"; her purple tunic takes the team colour |
| ![The Realm's gnome sorceress](../concept/sorcerer_gnome_realm.jpg) | |

Both have the freeze and the pull: they are the class's, not one character's.

## The stick

Each carries a Meshy staff-stick, the owner's picks of the concept art, fitted by
`tools/skaters/prep_sorcerer_stick.py` (stood on the blade, textures cut to 1024 px).

| The Realm: a twisting pale-wood staff, an ice orb in brass coils at the top, an ice blade | The Greenskins: crooked dark wood, a green-white ice shard on top, an ice blade |
|---|---|
| ![The Realm's staff-stick](../concept/sorcerer_stick_realm.jpg) | ![The Greenskins' staff-stick](../concept/sorcerer_stick_greenskins.jpg) |

## Active (Y): Freeze

Numbers from `scripts/sim/match.gd` (`CAST_*`, `FREEZE_*`). It took the place of her ice wall (ticket 126) in
ticket 159.

- **Y** (V), only without the puck (the stick is the staff).
- **Range:** the puck's middle within 4 m of hers, on the ice. Short range: about two skater lengths.
- **What happens, at once:** the puck freezes where it is.
  - Whoever had it loses it, right where it was on his blade. A shot or pass he was winding up goes nowhere.
  - A puck sliding or flying stops dead; a lifted one drops to the ice. A shot in flight ends there.
- **Frozen for 1.5 s:** nothing moves it and nobody takes it. That covers its old carrier skating over it, anyone
  standing on it, the goalie (no cover, no play), a stick check, and her own pull.
- **Then it thaws:** loose and still, for whoever gets there first. Standing on it, you have it the next frame.
- **Out of range:** no cast and no cooldown spent; the HUD says TOO FAR. The same with the puck in a goalie's hold or
  a net (NOT NOW), or frozen already (ALREADY FROZEN).
- **The move:** the staff comes up in both hands and sweeps down to strike the ice (the `cast` clip, 0.7 s). She turns
  toward the puck (6 rad/s) and slows a little (2.5 m/s every second), gliding on.
- **Cooldown:** 10 s (as the Ranger's arrow and the Paladin's smite). A thin gold bar under the crosshair fills while
  it recharges (the Paladin's bar, ticket 123).

She ends the cast facing the puck, so a puck that thaws within her pull's reach (2.75 m of her blade) slides straight
to her. Freeze it from close in, and it is usually hers.

Measured in the sim tests: a loose puck 3.8 m off sliding at 6 m/s freezes the frame Y is pressed, moves 0 m while
frozen and thaws 1.50 s later; a carrier 3 m off loses it, skates over it and can't take it, and a teammate standing on
it takes it the frame it thaws; a goalie with it frozen in front of him doesn't cover it; 4.3 m off, Y does nothing and
spends nothing; Y held freezes every 10.0 s.

## Passive: magic attraction

A longer reach for the puck: a loose puck on the ice within 2.75 m of her blade (everyone else's is 0.6 m from the
blade or 0.7 m from the body) slides to her stick. Its way bends toward her blade (30 m/s every second) until it glides
there at 5.5 m/s plus her own speed, then she takes it as anyone does: from 2.6 m out she has it in about half a
second, never more than 9 cm a frame. A gentle pull, not a jump.

- **Loose pucks only:** never off a stick, never out of a goalie's hold.
- **Not** a puck in either crease (the goalie's to cover), one in the air (over 0.55 m), one going faster than 9 m/s
  (passes and shots go by), or while she can't play it (down, mid-move, or just lost it).
- Two Sorcerers in reach: the nearer blade draws it.

It all runs in the sim, so it is the same on every screen online, in bot matches and in replays.

## How bots use it

A Sorcerer bot plays as a Dangler and, with the freeze ready and the puck in her range:

- **an opponent skater carrying it:** she freezes it now and then (8% of ticks);
- **a loose puck an opponent will reach first** (one within 2 m of it, nearer than she and her teammates): 5% of ticks.

Never her own team's puck. The pull needs nothing from the bot: it's how she picks up. Bots play the usual three
classes; the Sorcerer plays when a person picks it, or a tool's line-up asks (selfplay `--lineup=sml,hsl`).

BOTSTATS

## Effect and sound

The owner's picks, look 2 of both concepts:

![Ice wall and magic attraction: the concepts](../concept/sorcerer_effects.jpg)

- **The freeze** (`scripts/view/frozen_puck_view.gd`, its own piece, drawn by the puck's view): the wall's look made
  small. A clump of jagged ice spikes bursts up round the puck in 0.12 s, leaning outward, with a glassy dome over the
  puck, a frosty patch and cracks on the ice. Over the last 0.3 s the spikes sink and tip outward as they melt and the
  frost fades. The HUD says FROZEN! to her and to the carrier it came off, with a small camera kick.
- **The pull** (`scripts/view/attract_ribbon_view.gd`, its own piece): a swirling, wavy ribbon of pale blue magic with
  sparkles, curving from the puck to her blade, two strands twisting round each other, the waves travelling toward
  her. It is drawn over the ice, not added to it (an added glow hardly shows on white ice).
- **Sound** (free synth, `tools/synth_ice.py`, the wall's sounds reused): her skates dig in as the staff comes up (the
  hockey stop's scrape, low and soft); the ice bursts up round the puck with a crack and grind, pitched up (a smaller
  burst than the wall's); it thaws with a soft glassy crash and tinkles; her magic drawing a puck is a rising shimmer.

## Counters: what beats it

- **Keep away from her:** the freeze reaches 4 m. Carry wide of her, or pass before you get close.
- **Wait by it:** it thaws in 1.5 s, loose and still. Be the one standing on it.
- **Pass hard:** a puck over 9 m/s goes past her pull (though she can still freeze it in range).
- **She can't freeze while she has the puck,** and the pull never takes a carried puck.
- **She's a light:** a body check knocks her about, a hard one floors her.
- **The cooldown** (10 s).

## Tickets

- Ticket 82: the weights and classes.
- Ticket 126: the class, with the ice wall as her active.
- Ticket 159: the freeze in place of the ice wall.
- Ticket 123: the Paladin, whose ability bar and Meshy body path she shares.

## Open questions

- All numbers above (4 m, 1.5 s, 10 s), once the owner has played it.
- Should she be able to freeze a puck her own teammate is carrying? Today a person can (bots never do).
