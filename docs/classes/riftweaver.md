# The Riftweaver (light)

**In the game** (ticket 389), on his own Meshy models. A person picks it on the join screen or in
practice. All numbers are Claude's first guesses.
[All classes](README.md)

## The owner's words

> "Riftweaver. For both, quickly teleport 10 ft in direction of LS. This can be used to get ahead, avoid a check, or even
> teleport from behind the net to shoot." (ticket 389)

> "Riftweaver passive isn't great either. let's do "warps the space around him like a black hole, altering vision and
> puck trajectories". Make it visual distortion too. But a very small area, like 2 ft radius."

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
- **Cooldown:** 6 s (`BLINK_COOLDOWN`), the same with the puck.

## Passive: Warp

- A loose puck moving faster than 1 m/s within `WARP_R` 0.61 m (2 ft) of his middle has its way turned toward him, up
  to `WARP_TURN` 3 rad/s, its speed kept: a puck that slips past him curves in a little. Not one he has just shot or
  passed (0.2 s).
- The picture bends there too: a small sphere round him pulls in what is behind it (a screen-space shader in
  `scripts/view/class_fx.gd`), with a faint violet rim.

## How bots use it

- **With the puck:** an opponent within 2.6 m ahead on his way to their net (5 m out or more): he blinks past him, on
  the side away from him, when at least 2 m of it is clear.
- **Without:** a loose puck 2.5-5 m off that an opponent is nearer to: he blinks to it.
- Habit (`BotMind.HABITS`): a little more after loose pucks. Tournament job: puck.

## Code

`scripts/sim/riftweaver.gd` behind `Kits`; sim tests in `tests/class_kit_tests.gd` (`_riftweaver`); selfplay's `w`;
`match_shot.gd --moment=blink`.
