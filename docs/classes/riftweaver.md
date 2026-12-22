# The Riftweaver (light)

**In the game** (ticket 389), on his own Meshy models. A person picks it on the join screen or in
practice. All numbers are Claude's first guesses.
[All classes](README.md)

## The owner's words

> "Riftweaver. For both, quickly teleport 10 ft in direction of LS. This can be used to get ahead, avoid a check, or even
> teleport from behind the net to shoot." (ticket 389)

> "Riftweaver passive isn't great either. let's do "warps the space around him like a black hole, altering vision and
> puck trajectories". Make it visual distortion too. But a very small area, like 2 ft radius."

> "rift maker passive seems nonexistent. I want the puck to curve when it passes near him like it's slingshotting off his
> gravitational orbit" (ticket 460)

> "i like the light refractions! but let's make it envelope his character model entirely instead of a sphere around part
> of his midsection" (his note on 18 December, ticket 454)

> "riftweaver: 1 for both models, 1 for both sticks"

## Weight

Light: `Skater.ROLES["riftweaver"]`, size 0, a touch slower than the Rogue.

| Top / sprint | Push | Turn | Weight | Shot | Stamina | Size |
|---|---|---|---|---|---|---|
| 10.7 / 13.5 m/s | 13.4 m/s/s | 3.4 | 0.7 | 30.5 m/s | 1.6 | 0 |

His hockey stop brakes at 19 m/s/s.

## Bodies per faction

The concept's look 1 for both sides (a hooded celestial mage for the Realm, 1.8 m; a hooded goblin wreathed in rift
energy for the Greenskins, 1.3 m), made and rigged by Meshy (`LOOKS` `realm_riftweaver`, `greenskins_riftweaver`;
team colour shades the mage's blue hood and trim, the goblin's brown cloak). Stick: look 1 for both, a gold sun over a
rune-written blue shaft and a horned skull on black runed wood (`prep_stick.py` rows).

## Y, with or without the puck: Blink

- He is gone from where he stood and `BLINK_DIST` 3.05 m (10 ft) further the way the left stick points (straight ahead
  when it is centred), the same tick, his speed kept, and the puck still on his stick if he had it.
- Never into the boards (his middle stays `BOARD_ROOM` 0.55 m inside them), a net or the cage behind it, or either
  goalie's crease (and `CREASE_ROOM` 0.3 m round it): the blink is cut short, `BLINK_STEP` 0.15 m at a time, to the last clear spot. Shorter than
  `BLINK_MIN` 1 m and nothing happens and no wait is spent.
- From behind the other team's net, toward the slot: he comes out in front of the goal line, beside the crease, the
  puck on his stick.
- A violet ring closes where he was and another opens where he is (`BLINK_FX` 0.4 s); the Sorcerer's pull, quick and
  high, where he was, and a soft crack of ice where he comes out.
- **Cooldown:** 9 s (`BLINK_COOLDOWN`; 6 before ticket 478, the owner: "Yeah up the riftweaver cd"), the same with the puck.

## Passive: Warp

- The slingshot (ticket 460; it was a 2 ft pull, less than the reach he takes a puck in, so nobody ever saw it). A puck
  within `WARP_R` 3 m (10 ft) of his middle swings round him and leaves faster. A pass at 20 m/s going by 1.6 m from him turns
  about 38 degrees, one 2 m from him about 24; slower pucks turn more, harder ones less. He still takes what comes to
  his stick or body.
- How it turns: `WARP_K` 0.32 rad a metre at the rim (`WARP_RIM` 0.8 m) for a 20 m/s puck going straight across him, falling to
  nothing at the edge, less by the square root of its speed. Coming in it is never bent to pass nearer than the rim, going
  away never past a circle round him. It gains 35% of its speed a radian, at most a quarter, and never past 32 m/s.
  Nothing on a puck slower than 2 m/s.
- **Loose pucks, rebounds and the other side's passes** bend for real.
- **Shots, anyone's,** swing round him and still land where the crosshair is: as one leaves, the sim works out how far
  off to the side it must start (`Riftweaver.solve`). While it flies the pull goes with him as he skates (after a blink it
  slides over to him), and the puck is steered back a little each tick, so it still lands there (`Riftweaver._follow`). When there is no such way (a post in it, more than 26 degrees off) it flies straight.
- **His own side's passes** are worked out the same way and keep their speed, so they arrive where they were sent. A pass
  to him, and his own shots and passes, fly straight. So do a Cleric's guided shot and a faceoff won.
- The goalie follows a bent shot by its real way, with a small misread while it still bends (`Goalie.RIFT_MISS`).
- What it looks like: a violet trail on the puck while it swings, a faint ring on the ice at his well's edge with ripples
  running in from it, a hum that rises and a snap as the puck leaves.
- The picture bends round all of him: an egg-shaped lens from his skates to over his head, sized to his body as he
  stands, crouches or falls (`ClassFx.WARP_SHADER`). He is sharp in the middle, the world bends toward its violet rim, and it flares
  when a puck slings round him. It never bends the picture under the crosshair or round the puck.

## How bots use it

- **Passing past one:** a bot counts an opposing Riftweaver as covering 2 m, not 1.2 m (`BotMind.PASS_RIFT`).
- **With the puck:** an opponent within 2.6 m ahead on his way to their net (5 m out or more): he blinks past him, on
  the side away from him, when at least 2 m of it is clear.
- **Without:** a loose puck 2.5-5 m off that an opponent is nearer to: he blinks to it.
- Habit (`BotMind.HABITS`): a little more after loose pucks. Tournament job: puck.

## Code

`scripts/sim/riftweaver.gd` behind `Kits`; sim tests in `tests/class_kit_tests.gd` (`_riftweaver`, `_rift_pass`, `_rift_shots`,
`_rift_mate`); selfplay's `w`;
`match_shot.gd --moment=blink`.
