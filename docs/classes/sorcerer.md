# The Sorcerer (light)

**In the game** (ticket 126); her active changed from an ice wall to a puck freeze in ticket 159; her active with the
puck, the mirrors, came in ticket 163. A person picks it on the join screen or in practice. All numbers are Claude's.
[All classes](README.md)

## The owner's words

> "light will be sorcerer, rogue, and cleric." (ticket 82)

> "Next class is sorcerer, it's a light gnome" (ticket 126)

> "Light goblin for greenskins" (ticket 126)

> "2 and 1 respectively. I like ice wall for the active. Make sure it's not long rang though. For passive let's make her have a longer range for picking up the puck (with magic attraction)" (ticket 126)

> "let's update mage so her active is different. let's have her freeze the puck for a moment if she's within a short range. handlers lose control and it can't be picked up until it's unfrozen." (ticket 159)

> "sorcerer freeze reduce range by 25%" (ticket 279)

> "Sorceress - make two mirror copies of the sorceress near her on either side, all facing the opposing net. moving LS left or right will switch her to that side, while moving it forward or neutral will have her remain. the mirrors copy her moves exactly, but only the true one has the puck." (ticket 163)

## Weight

Light: its own entry, `Skater.ROLES["sorcerer"]`, size 0 and weight 0.7 (as the Dangler), a touch slower and
softer-shooting than the Dangler.

| Top / sprint | Push | Turn | Weight | Shot | Stamina | Size | Pull reach |
|---|---|---|---|---|---|---|---|
| 10.7 / 13.6 m/s | 13.5 m/s/s | 3.4 | 0.7 | 30 m/s | 1.6 (about 5.3 s of sprint) | 0 | 2.5 m from her blade (2.75 before ticket 451) |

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
`tools/skaters/prep_stick.py` (stood on the blade, textures cut to 1024 px).

| The Realm: a twisting pale-wood staff, an ice orb in brass coils at the top, an ice blade | The Greenskins: crooked dark wood, a green-white ice shard on top, an ice blade |
|---|---|
| ![The Realm's staff-stick](../concept/sorcerer_stick_realm.jpg) | ![The Greenskins' staff-stick](../concept/sorcerer_stick_greenskins.jpg) |

## Active (Y): Freeze

Numbers from `scripts/sim/match.gd` (`CAST_*`, `FREEZE_*`). It took the place of her ice wall (ticket 126) in
ticket 159.

- **Y** (V), only without the puck (the stick is the staff).
- **Range:** the puck's middle within 3 m of hers, on the ice (ticket 279; 4 m before).
- **What happens, at once:** the puck freezes where it is.
  - Whoever had it loses it, right where it was on his blade. A shot or pass he was winding up goes nowhere.
  - A puck sliding or flying stops dead; a lifted one drops to the ice. A shot in flight ends there.
- **Frozen for 1.2 s** (ticket 451; 1.5 s before): nothing moves it and nobody takes it. That covers its old carrier skating over it, anyone
  standing on it, the goalie (no cover, no play), a stick check, and her own pull.
- **Then it thaws:** loose and still, for whoever gets there first. Standing on it, you have it the next frame.
- **Concentration** (ticket 301): the ice lasts only while she stays up. Knocked down or killed, it shatters at once
  and the puck is live; the cooldown stays spent. A stumble, a knock-back or a pin doesn't end it.
- **Out of range:** no cast and no cooldown spent; the HUD says TOO FAR. The same with the puck in a goalie's hold or
  a net (NOT NOW), or frozen already (ALREADY FROZEN).
- **The move:** the staff comes up in both hands and sweeps down to strike the ice (the `cast` clip, 0.7 s). She turns
  toward the puck (6 rad/s) and slows a little (2.5 m/s every second), gliding on.
- **Cooldown:** 15 s (ticket 303, the owner: "increase the timer on her freeze by 50%"; 10 s before). The ability icon beside the crosshair (a snowflake)
  counts it down (ticket 165).

She ends the cast facing the puck, so a puck that thaws within her pull's reach (2.5 m of her blade) slides straight
to her. Freeze it from close in, and it is usually hers.

Measured in the sim tests: a loose puck 3.8 m off sliding at 6 m/s freezes the frame Y is pressed, moves 0 m while
frozen and thaws 1.50 s later; a carrier 3 m off loses it, skates over it and can't take it, and a teammate standing on
it takes it the frame it thaws; a goalie with it frozen in front of him doesn't cover it; 4.3 m off, Y does nothing and
spends nothing; Y held freezes every 15.0 s.

## Active with the puck (Y): Mirrors

Numbers from `scripts/sim/mirrors.gd` (`Mirrors`), ticket 163. Y without the puck is still her freeze.

- **Y** (V) with the puck: three of her stand in a row across the ice, 3.5 m apart (ticket 303: twice as far as before; her place and one each side), all
  turned to face the net she attacks. She keeps her speed, now heading at that net.
- **Which one is real:** the left stick as Y goes down. Left (more to the side than forward, at least a third of the
  way) and she takes the left spot; right, the right spot; forward or centred, she stays in the middle. The two
  mirrors take the other spots. Over 0.3 s the three slide out from her to their spots (she slides too when she
  switched sides).
- **The mirrors copy her exactly:** her speed, her way, her facing, her stride, her clip (a shot's wind-up, a deke,
  anything), each at its spot across the ice. Each has a puck on its stick. Only she has the real one: shots and passes
  come from her, and the puck's rules only know her.
- **Illusions:** a body check or a stick check on a mirror goes straight through it, and that mirror pops (gone in a
  shimmer); the checker gets nothing, and she keeps the puck. Skating into one does nothing. The puck ignores them.
- **They last 4 s,** or until she shoots, passes or loses the puck, is knocked down or killed (concentration, ticket
  301), or play stops; then the ones left vanish.
- **No tells:** while they are up her name tag and the gold puck marker over her are hidden (they would give her away).
- **The goalie guesses too** (ticket 400, the owner: "the goalie has 3 spots to guard instead of 1, at least for a moment
  until he recognizes the true skater"): it guards one of the three, the real one 40% of the time (each mirror 30%),
  until 1 s after the cast, when it recognizes her. While it guards a mirror it squares up to that mirror's puck, and a shot
  she takes then is read 0.15 s late and never counts as one it was set for. `Mirrors.goalie_spot`, `GOALIE_SEES`,
  `GOALIE_LATE`; `Goalie.seen_puck`. In the balance suite's holes drill, her shots with the mirrors up scored 17% (10%
  before; 10% plain). In the bots' shooting drill, 61% (25% before; 47% plain).
- **Cooldown:** 10 s to her next Y, against 15 s after a freeze: one wait for both moves, so spending Y on the attack costs
  her less (ticket 303, the owner: "There needs to be a tradeoff between offensive and defensive use of abilities"). With the puck the icon shows her mirrors (ticket 165).

Measured in the sim tests: the stick left, right, forward, centred, diagonal-forward and back-left give the left,
right, middle, middle, middle and left spots, the row exactly 3.5 m apart and all facing the net; as she skates 16.7 m
and turns, the copies stay exactly on their offsets; a body check through a mirror pops it and never touches her; a
stick check at a mirror's puck pops it and steals nothing; her shot is the only shot and the mirrors go with it; they
end at 4.0 s.

## Passive: magic attraction

A longer reach for the puck: a loose puck on the ice within 2.5 m of her blade (everyone else's is 0.6 m from the
blade or 0.7 m from the body) slides to her stick. Its way bends toward her blade (30 m/s every second) until it glides
there at 5.5 m/s plus her own speed, then she takes it as anyone does: from its edge she has it in about half a
second, never more than 9 cm a frame. A gentle pull, not a jump.

- **Loose pucks only:** never off a stick, never out of a goalie's hold.
- **Not** a puck in either crease (the goalie's to cover), one in the air (over 0.55 m), one going faster than 9 m/s
  (passes and shots go by), or while she can't play it (down, mid-move, or just lost it).
- Two Sorcerers in reach: the nearer blade draws it.

It all runs in the sim, so it is the same on every screen online, in bot matches and in replays.

## How bots use it

A Sorcerer bot plays as any light and, with the freeze ready and the puck in her range:

- **an opponent skater carrying it:** she freezes it now and then (8% of ticks);
- **a loose puck an opponent will reach first** (one within 2 m of it, nearer than she and her teammates): 5% of ticks.

Never her own team's puck. The pull needs nothing from the bot: it's how she picks up.

With the puck, carrying into a defender ahead within 5 m, she puts up her mirrors now and then (6% of ticks; the stick
left, right or centred at random). Defending against a Sorcerer with mirrors up, the bot that presses her goes for the
one it guessed: the real one 40% of the time, each mirror 30% (a popped one drops out of the guess), and checks it. Bots play the usual three
classes (the Barbarian, the Ranger, the Rogue); the Sorcerer plays when a person picks it, for themselves or for a bot (the join screen, ticket 200), or a
tool's line-up asks (selfplay `--lineup=sml,hsl`).

## Effect and sound

The owner's picks: the ice flower (look 2) for the freeze, and the ribbon (look 2) for the pull:

![The frozen puck: the concepts](../concept/freeze_puck.jpg)

![The freeze in the game, moment by moment](../match/freeze_flower.jpg)

![Ice wall and magic attraction: the concepts](../concept/sorcerer_effects.jpg)

- **The freeze** (`scripts/view/frozen_puck_view.gd`, its own piece, drawn by the puck's view; ticket 257):
  an ice flower. Seven crystal petals burst open out of the ice round the puck, snow and frost flying out, and a
  quarter of a second after she casts they have snapped shut over it. The puck hangs inside the clear bud for everyone
  to see. Just before it thaws the bud shivers and glows, so you can time your stick; then the petals spring open and
  break into shards, and the puck is loose. The HUD says FROZEN! to her and to the carrier it came off, with a small camera kick.
- **The pull** (`scripts/view/attract_ribbon_view.gd`, its own piece): a swirling, wavy ribbon of pale blue magic with
  sparkles, curving from the puck to her blade, two strands twisting round each other, the waves travelling toward
  her. It is drawn over the ice, not added to it (an added glow hardly shows on white ice).
- **The mirrors** (`scripts/view/mirror_view.gd`, its own piece, a child of her view): two more of her, her own model
  and team colour, drawn from her own fields, so they move as she does frame for frame, each with a puck on its stick
  (with its shadow). Appearing, each grows from a sliver to her width as it slides out, in a pale pillar of light;
  popping (or at the end), it thins to a sliver in 0.35 s while the pillar flares, a ring of light spreads on the ice
  and glints rise. The HUD says MIRRORS! to her and ILLUSION! to whoever popped one. Sounds: her pull's shimmer, higher
  and quicker, as they go up; a small glassy crash (the thaw's, pitched up) as one pops; a soft one as they end.
- **Sound** (free synth, `tools/synth_ice.py`, the wall's sounds reused): her skates dig in as the staff comes up (the
  hockey stop's scrape, low and soft); the ice bursts up round the puck with a crack and grind, pitched up (a smaller
  burst than the wall's); it thaws with a soft glassy crash and tinkles; her magic drawing a puck is a rising shimmer.

## Counters: what beats it

- **Keep away from her:** the freeze reaches 3 m. Carry wide of her, or pass before you get close.
- **Wait by it:** it thaws in 1.2 s, loose and still. Be the one standing on it.
- **Pass hard:** a puck over 9 m/s goes past her pull (though she can still freeze it in range).
- **She can't freeze while she has the puck,** and the pull never takes a carried puck.
- **She's a light:** a body check knocks her about, a hard one floors her, and that ends her freeze (ticket 301): the
  ice breaks and the puck is anyone's.
- **The cooldown** (15 s after a freeze, 10 s after the mirrors).
- **The mirrors:** check them. A check on a mirror pops it, so a guess that misses still narrows it down, and in 4 s
  they're gone. Her shot gives her away (it only comes from her); the puck itself doesn't follow the copies.

## Tickets

- Ticket 82: the weights and classes.
- Ticket 126: the class, with the ice wall as her active.
- Ticket 159: the freeze in place of the ice wall.
- Ticket 163: the mirrors, Y with the puck.
- Ticket 257: the frozen puck's ice flower.
- Ticket 301: concentration: floored or killed, her freeze and her mirrors end.
- Ticket 400: the goalie guards one of the three for a moment.
- Ticket 123: the Paladin, whose ability bar and Meshy body path she shares.

## Open questions

- All numbers above (3 m, 1.2 s), once the owner has played it.
- Should she be able to freeze a puck her own teammate is carrying? Today a person can (bots never do).
- The mirrors (Claude's choices, but the 3.5 m between them, the owner's): 4 s, her speed turned at the net as they go up, only checks pop them
  (skating through one doesn't), her name tag and the puck marker hidden meanwhile, bots guessing the real one 40%.
