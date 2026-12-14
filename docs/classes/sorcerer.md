# The Sorcerer (light)

**In review** (ticket 126): built on its own branch, waiting for the owner's review. A person picks it on the join
screen or in practice. All numbers are Claude's. [All classes](README.md)

## The owner's words

> "light will be sorcerer, rogue, and cleric." (ticket 82)

> "Next class is sorcerer, it's a light gnome" (ticket 126)

> "Light goblin for greenskins" (ticket 126)

> "2 and 1 respectively. I like ice wall for the active. Make sure it's not long rang though. For passive let's make her have a longer range for picking up the puck (with magic attraction)" (ticket 126)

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

Both have the ice wall and the pull: they are the class's, not one character's.

## The stick

Each carries a Meshy staff-stick, the owner's picks of the concept art, fitted by
`tools/skaters/prep_sorcerer_stick.py` (stood on the blade, textures cut to 1024 px).

| The Realm: a twisting pale-wood staff, an ice orb in brass coils at the top, an ice blade | The Greenskins: crooked dark wood, a green-white ice shard on top, an ice blade |
|---|---|
| ![The Realm's staff-stick](../concept/sorcerer_stick_realm.jpg) | ![The Greenskins' staff-stick](../concept/sorcerer_stick_greenskins.jpg) |

## Active (Y): Ice wall

Numbers from `scripts/sim/match.gd` (`CAST_*`, `WALL_*`).

- **Y** (V), only without the puck (the stick is the staff).
- **The move:** the staff comes up in both hands and sweeps down to strike the ice ahead of her 0.35 s after Y
  (the `cast` clip); 0.7 s in all. She turns toward where the wall will rise (6 rad/s) and slows a little (2.5 m/s
  every second), gliding on.
- **Where:** across her way, close in front, never long range. A person's rises 2.2 m ahead along the left stick
  (straight ahead with it centred); a bot's toward its point, 1.5 to 3 m out.
- **The wall:** 3 m long, 1.2 m high, 0.5 m thick at the foot. It stands 2 s, then shatters.
- **It blocks:** a skater bumps off it (no harm: no fall, no stun; the speed into it is lost, a little bounce), and the
  puck bounces off it (55% of its speed into the wall back, 85% along it). A puck lifted over 1.2 m flies over.
- **Room, always:** every point of the wall keeps 1 m from the boards, both nets and both creases, from any other wall,
  and from every skater on the ice, goalies included (0.5 m past their bodies). Where something is in the way the wall
  is cut to the longest clear stretch, so a skater always fits round both ends and the crease is never sealed. With
  less than 1.2 m clear it fizzles: a puff of ice, and the cooldown drops to 1 s.
- **Cooldown:** 10 s (as the Ranger's arrow and the Paladin's smite). The ability icon beside the crosshair (ice
  spikes) counts it down (ticket 165; a fizzled wall's 1 s shows as a new, short turn of its sweep).

Measured in the sim tests: the wall rises 0.35 s after Y, 2.20 m ahead and 3.00 m long, and stands 2.00 s; a bot's
toward a point 10 m off rises 3.0 m out, toward one 0.8 m off 1.5 m out; Y held casts every 10.0 s; a skater at 8 m/s
stops against it on its feet; a puck at 15 m/s comes back at 7.8 m/s; 400 random walls (by the boards, the nets, among
skaters): 305 rose, every one with its room, 95 fizzled.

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

A Sorcerer bot plays as a Dangler and, with the wall ready and an opponent skater carrying the puck, now and then
(6% of ticks) raises it:

- **a rush:** the carrier 3.5 to 7.5 m away and closing on her at 3 m/s or more, or
- **a passing lane:** she stands within 1 m of the line from the carrier to one of its teammates, the carrier 3.5 m or
  more away.

The wall rises half way to the carrier, 1.5 to 3 m out. The pull needs nothing from the bot: it's how she picks up.
Bots play the usual three classes; the Sorcerer plays when a person picks it, or a tool's line-up asks (selfplay
`--lineup=hls,hsl`).

In bot matches (4 games, seed 3, problems 0): a Sorcerer on each side (HLS v HSL) 6.8 goals a game, save % 72.3, 13.8
walls a game (5 of 55 fizzled), 55 skaters bumped, 22.8 pucks drawn a game; one Sorcerer against the usual three (HLS
v HML) 7.3 goals, save % 71.8, 9.5 walls, 10.5 pucks drawn. Two lights a side (HLL v HLL) on the same seed: 7.0 goals;
the usual three (HML v HML): 5.5, save % 74.7.

## Effect and sound

The owner's picks, look 2 of both concepts:

![Ice wall and magic attraction: the concepts](../concept/sorcerer_effects.jpg)

- **The wall** (`scripts/view/ice_wall_view.gd`, its own piece): jagged ice spikes with cracks, rising out of the ice in
  0.14 s and shattering into falling shards over the last 0.22 s. The HUD says ICE WALL! for a person's, with a
  small camera kick.
- **The pull** (`scripts/view/attract_ribbon_view.gd`, its own piece): a swirling, wavy ribbon of pale blue magic with
  sparkles, curving from the puck to her blade, two strands twisting round each other, the waves travelling toward
  her. It is drawn over the ice, not added to it (an added glow hardly shows on white ice).
- **Sound** (free synth, `tools/synth_ice.py`): her skates dig in as the staff comes up (the hockey stop's scrape, low
  and soft); the wall bursts up with a crack and grind and shatters with a glassy crash and tinkles (a fizzle, a
  smaller one); a skater bumping it is the boards' thud, softer, and the puck off it a light knock; her magic drawing
  a puck is a rising shimmer.

## Counters: what beats it

- **Go round it.** 3 m long with room at both ends, always; or wait out its 2 s.
- **The cast** (0.35 s, the staff up): read it and change lanes.
- **Lift the puck over it**, or pass hard: a puck over 9 m/s goes past her pull.
- **Keep it on your stick:** the pull never takes a carried puck. And she can't raise a wall while she has the puck.
- **She's a light:** a body check knocks her about, a hard one floors her.
- **The cooldown** (10 s).

## Tickets

- Ticket 82: the weights and classes.
- Ticket 126: the class (in review).
- Ticket 123: the Paladin, whose ability bar and Meshy body path she shares.

## Open questions

- All numbers above, once the owner has played it.
- Line-ups with a Sorcerer score more in bot matches (about 7 goals a game against 5.5 for the usual three; two lights
  a side score 7.0 too): the walls hold defenders off and the pull wins loose pucks. Shorter reach, a longer
  cooldown, or fine as it is?
- Should her own wall stop her pull (today a puck on the far side of her wall is drawn into it and bounces)?
- Section 12 once suggested the wizard model for the sorcerer; the owner's gnome replaces that.
