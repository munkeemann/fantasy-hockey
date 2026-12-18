# The Bulwark (heavy)

**In the game** (ticket 387), on his own Meshy models. A person picks it on the join screen or in
practice. All numbers are Claude's first guesses.
[All classes](README.md)

## The owner's words

> "Bulwark. Y without puck: Creates a magic shield held in front of him (tracks with crosshairs) for 2 seconds. The
> shield has a wider hitbox and is used to deflect pucks. Look: He's a fat mage who wears transparent magical armor over
> a robe. Hockey stick: Wizards staff." (ticket 387)

> "I like bulwark too. maybe a sound effect when the puck hits him that shows it he absorbed the impact lol." "Bulwark:
> 1 for both."

Y with the puck and the passive were left open; both are Claude's (below), to be overruled.

## Weight

Heavy: `Skater.ROLES["bulwark"]`, size 2, the heaviest and slowest skater.

| Top / sprint | Push | Turn | Weight | Shot | Stamina | Size |
|---|---|---|---|---|---|---|
| 9.4 / 11.7 m/s | 8.6 m/s/s | 2.3 | 1.7 | 29.5 m/s | 0.95 | 2 |

His hockey stop brakes at 12.5 m/s/s.

## Bodies per faction

The concept's look 1 for both sides, made and rigged by Meshy (`LOOKS` `realm_bulwark` 2.0 m, `greenskins_bulwark`
2.2 m): the Realm's a broad man in a pale blue warded coat over a white and blue robe, the Greenskins' an orc in a
glowing teal ward-cloak (team colour shades the coat and the cloak). Sticks: look 1, a crystal on a staff over a hockey
blade (`tools/skaters/prep_stick.py` rows `realm_bulwark`, `greenskins_bulwark`; a chip Meshy left floating off the
Greenskins' toe is dropped, `loose`).

## Active (Y, without the puck): Ward

Numbers in `scripts/sim/bulwark.gd`.

- A wall of pale blue light `WARD_OUT` 0.75 m in front of him, 2 m wide (`WARD_HALF` 1 m either side), for `WARD_TIME`
  2 s. It turns toward the crosshair (a bot's: toward the puck) at up to `WARD_TURN` 7 rad/s while he skates on.
- A loose puck that reaches it from in front, under `WARD_HIGH` 1.9 m, bounces off as off a mirror, keeping `WARD_KEEP` 70%
  of its speed: shots, passes, rebounds, either side's (not a ward pass of his own side's). A shot from the other side
  counts as a block. Pucks from behind it pass through it.
- Down early if he is knocked down or out.
- **Cooldown:** 9 s (`WARD_COOLDOWN`).

## With the puck (Y): Ward pass (Claude's)

- Y arms his next pass (the blade glows blue); a shot or losing the puck loses it.
- For `WARD_PASS_TIME` 1.5 s after it leaves, no opponent can take it, poke it, flurry it, block it or have it bounce off
  them: it goes through the other side (`Kits.cant_take` in `Match`'s `_pickups`, `_sticks`, `_flurries`,
  `_kneel_blocks`, `_body_hits`). Goalies play it as any puck.
- **Cooldown:** 8 s (`WARD_PASS_COOLDOWN`).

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
- **Ward pass:** with an opponent within 6 m, now and then (3% a tick), then the pass as usual.
- Habit (`BotMind.HABITS`): stays home like the Paladin, a little less. Tournament job: front.

## The view

`scripts/view/class_fx.gd`: the ward (a pale blue wall with a bright rim, rising and falling), the blue glow on his
blade and round the puck of a ward pass, the ring at his feet when a puck dies on him. Icons: an arc with a puck off it,
and an arrow in a ring. Sounds are the game's own.
