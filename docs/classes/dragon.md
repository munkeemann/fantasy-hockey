# The Dragon-Knight (heavy)

**In the game** (ticket 386), on his own Meshy models. A person picks it on the join screen or in
practice. All numbers are Claude's first guesses.
[All classes](README.md)

## The owner's words

> "Dragon-Knight. Y with puck: Sets puck on fire, which briefly staggers goalie if it makes the save. Rebound is
> uncontrolled and goalie is slower to react to shots for next 1 second. Y without puck: Fire breath in a 45 degree cone
> towards cursor. Explodes lights and mediums, knocks down heavies. Look: Use the dragon model we have already, make him
> team color. Hockey stick: blade is half of a battle axe." (ticket 386)

> "I like the scorched ice passive a lot! let's do that." "Dragon knight; 3 but make them the same size and don't give
> them sticks yet."

## Weight

Heavy: `Skater.ROLES["dragon"]`, size 2, between the Barbarian and the Paladin.

| Top / sprint | Push | Turn | Weight | Shot | Stamina | Size |
|---|---|---|---|---|---|---|
| 9.7 / 12.1 m/s | 9.0 m/s/s | 2.5 | 1.55 | 30.5 m/s | 1.0 | 2 |

His hockey stop brakes at 13 m/s/s.

## Bodies per faction

The concept's look 3 for both sides, made by Meshy and rigged by Meshy (`assets/characters/realm_dragon_anims.glb`,
`greenskins_dragon_anims.glb`; `tools/skaters/build_all.py` `LOOKS` `realm_dragon` / `greenskins_dragon`), one size,
2.1 m: the Realm's a blue dragonborn in plate under a blue lion tabard and cape, the Greenskins' a green one in spiked
orange plate with a skull tabard, his tail out behind. Team colour shades the Realm's tabard and cape (his blue head
left alone: `team_shade.py`'s "keep") and the Greenskins' orange plate. Each carries half a battle axe, its cutting edge the blade,
bitten by a gold dragon (Realm) or a horned dragon skull (Greenskins): modelled in code by
`tools/skaters/make_dragon_sticks.py`. Both use the hip carry (`CARRY`, arms `ARM_SCALE` 1.25) with the lower hand over
the shaft and the top hand beneath it (`GRIP_UNDER`; the owner: "make sure his dominant hand is lower on the shaft, with
the hand on top. his off hand is near the top of the shaft, beneath the stick").

## Active (Y, without the puck): Fire breath

Numbers in `scripts/sim/dragon_knight.gd`.

- He breathes toward the crosshair (a bot: its target), flat on the ice: a cone 45 degrees wide (`BREATH_HALF` 22.5 either
  side) reaching `BREATH_LEN` 3.5 m from his middle (4 m at first). He turns to face it, and drags a little (`BREATH_DRAG`) while he breathes.
- The fire reaches out over `BREATH_HIT` 0.18 s; then every opponent skater in the cone (not goalies, not teammates) is hit:
  a light or medium **bursts** (the body check's explode, back in `Match.BURST_TIME`); a heavy is **knocked down**
  (`BREATH_DOWN` 1 s) and loses the puck.
- A Paladin in holy light or anyone in a Cleric's holy shield shrugs it off (`Match.untouchable`).
- **Cooldown:** 15 s (`BREATH_COOLDOWN`). One wait for both: the fire shot after it waits too.

## With the puck (Y): Fire shot

- Y arms his next shot (as the Barbarian's blast): the wait starts then; a pass or losing the puck loses it.
- The shot burns (`Puck.fire`). If a goalie stops it, he **can't hold it**: it comes off him hot (half the shot's speed,
  `FIRE_KEEP`, flung wide to either side, `FIRE_WIDE`), and he is **staggered** for `STAGGER_TIME`
  1 s: every shot in that time he reads `STAGGER_LATE` 0.12 s later (`Goalie._start_read`, `DragonKnight.late`).
- It goes out once it is touched, saved, scores or slows under `FIRE_MIN` 5 m/s.
- **Cooldown:** 9 s (`FIRE_COOLDOWN`).

## Passive: Scorched ice

- Skating faster than `TRAIL_SPEED` 2.5 m/s he leaves little fires on the ice every `TRAIL_GAP` 0.35 m, each burning
  `TRAIL_LIFE` 1 s.
- An opponent skater within `TRAIL_R` 0.55 m of one is **scorched**: 25% slower (`SCORCH_SLOW`) for `SCORCH_TIME` 0.5 s,
  renewed while it stays on the fire. Not him, not his teammates, not goalies. A fire only catches once it is
  `TRAIL_SKIP` 0.25 s old, so the skater right behind or beside him as he passes isn't hit by it.

## Tuning so far

selfplay `--games=6 --seed=3 --lineup=frg,hrg` (a Dragon-Knight in the Barbarian's place on one side only): with a 9 s
wait and a 4 m breath his side won 5 of 6 (21-9 goals; 7.5 skaters burst a game); 12 s, 6 of 6 (24-8); 15 s and 3.5 m,
2 of 6 (20-20; 8 breaths, 5.3 bursts and 2.5 heavies floored a game), problems 0. Six games are few: a balance run
when the owner asks.

## How bots use it

- **Breath:** a carrier (theirs) in the cone in reach, or two opponents in it: it aims at them and breathes.
- **Fire shot:** with the puck, within 16 m of their net it arms now and then (`BOT_FIRE_CHANCE`); armed, it shoots
  from within 11 m in front of the net.
- Its habit (`BotMind.HABITS`): a heavy who hits a little less than the Barbarian. Its tournament job: front.

## The view

`scripts/view/class_fx.gd` (`ClassFx`): the breath's cone of fire, flames on the armed and burning puck, the scorched
ice's little flames where he skated, embers at a scorched skater's skates, sparks round a staggered goalie's head. Sounds
are the game's own (`scripts/audio.gd`: the smite's boom and the stop's hiss for the breath, the boards for the fire
puck off a goalie). Icons: a cone of fire, and a puck with flames (`CooldownIcons`).
