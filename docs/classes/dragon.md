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
orange plate with a skull tabard. Both have a tail on three bones of its own (`tools/skaters/dragon_tail.py`, #457, the
owner: "his tail pokes out funny beneath his cape. fix that."): it hangs from the hips, trails behind him and swings a
little late with his strides, stops and turns, clear of the ice, his skates and the cape. The Realm's comes out from under
the cape's hem and runs to a point, blue scales over a paler belly like his head, never in the team colour; the
Greenskins' is his own green one. Team colour shades the Realm's tabard and cape (his blue head
left alone: `team_shade.py`'s "keep") and the Greenskins' orange plate. Each carries half a battle axe, its cutting edge the blade,
bitten by a gold dragon (Realm) or a horned dragon skull (Greenskins): modelled in code by
`tools/skaters/make_dragon_sticks.py`. Both use the hip carry (`CARRY`, arms `ARM_SCALE` 1.25) with the lower hand over
the shaft and the top hand beneath it (`GRIP_UNDER`; the owner: "make sure his dominant hand is lower on the shaft, with
the hand on top. his off hand is near the top of the shaft, beneath the stick").

## Active (Y, without the puck): Fire breath

Numbers in `scripts/sim/dragon_knight.gd`.

- He breathes toward the crosshair (a bot: its target), flat on the ice: a cone 60 degrees wide (`BREATH_HALF` 30 either
  side) reaching `BREATH_LEN` 6 m from his middle, about four times the ice it covered before ticket 508 (45 degrees, 3.5 m).
  He turns to face it, and drags a little (`BREATH_DRAG`) while he breathes.
- The fire reaches out over `BREATH_HIT` 0.18 s; then every opponent skater in the cone (not goalies, not teammates) is
  **staggered** as by a light body check (`Match.REEL`: 0.5 s, a heavy 0.25 s, with nothing but skating) and **slowed**: he
  loses 30% (`BREATH_SLOW`) of the speed he has over 0.25 s, then his top speed stays 30% lower, `BREATH_SLOW_TIME` 2 s in
  all, his legs aflame (`Skater.singe_t`). He keeps the puck. The scorched ice's slow doesn't add to it.
  Ticket 508, Sean: "I want to change the Dragon Knight's breath attack to be significantly larger, but instead of just
  killing people I want it to have the light hit stagger and slow them by 30%" (it burst lights and mediums and floored
  heavies). The cone's size and the 2 s are Claude's.
- A Paladin in holy light or anyone in a Cleric's holy shield shrugs it off (`Match.untouchable`).
- **Cooldown:** 15 s (`BREATH_COOLDOWN`; 20 for a day, ticket 475). One wait for both: the fire shot after it waits too.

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
- An opponent skater within `TRAIL_R` 0.55 m of one is **scorched** for `SCORCH_TIME` 0.8 s, renewed while it stays on the
  fire: over the first `BITE_TIME` 0.25 s it loses 25% (`SCORCH_SLOW`) of the speed it has, whatever that is, skating or
  gliding, and can't push; then its top speed stays 25% lower, braked `SCORCH_BRAKE` 9 m/s/s while still above that
  (`DragonKnight.bite`). The share is of its own speed because about half of those caught are already slower than the
  lowered top speed.
  Not him, not his teammates, not goalies; nor one down, pinned or thrown. Holy light and a Cleric's holy shield shrug it
  off, and put it out. Ticket 456 (the owner: "it seems like the dragon's trail doesn't slow people"): at first it was
  0.5 s of the lower top speed alone, which a skater already at speed hardly lost anything to, and a glider nothing.
  Metres behind after 1.5 s: a sprinting Rogue 4.2 (gliding 4.2), a Barbarian 3.8 (3.7); skating at 7 m/s 3.0 and 2.7,
  gliding at 7 m/s 2.3. A fire only catches once it is
  `TRAIL_SKIP` 0.25 s old, so the skater right behind or beside him as he passes isn't hit by it.

## Tuning so far

selfplay `--games=6 --seed=3 --lineup=frg,hrg` (a Dragon-Knight in the Barbarian's place on one side only): with a 9 s
wait and a 4 m breath his side won 5 of 6 (21-9 goals; 7.5 skaters burst a game); 12 s, 6 of 6 (24-8); 15 s and 3.5 m,
2 of 6 (20-20; 8 breaths, 5.3 bursts and 2.5 heavies floored a game), problems 0. Since ticket 508 (the big breath that
staggers): his side won 4, drew 1, lost 1 (28-16), 11 breaths and 16 opponents caught a game. Six games are few: a balance run
when the owner asks.

## How bots use it

- **Breath:** a carrier (theirs) in the cone in reach, or two opponents in it: it aims at them and breathes.
- **Fire shot:** with the puck, within 16 m of their net it arms now and then (`BOT_FIRE_CHANCE`); armed, it shoots
  from within 11 m in front of the net.
- Its habit (`BotMind.HABITS`): a heavy who hits a little less than the Barbarian. Its tournament job: front.

## The view

His fire (#439, the owner: "can you use the claude 3d modeling to create better animations for his fire breath and
fire trail?") is `scripts/view/dragon_fire.gd` (`DragonFire`, a child of his `ClassFx`): every flame is a puff of a real
fire simulation, one ball of fuel burnt by Blender's Mantaflow in the background (`python tools/make_fire_flipbook.py`)
and baked into two 8 x 8 flipbooks, `assets/fx/fire_puff.png` (the flame) and `assets/fx/smoke_puff.png` (its
smoke); each puff plays it over its life, so it ignites, rolls, breaks up and goes to smoke. The breath is a gout of
them from his mouth (`SkaterView.mouth_at`, the head bone) spread across the cone, reaching its end by `BREATH_HIT`,
sloping to the ice there and licking along it, with embers and a flickering light, done by `BREATH_FX`; the fire puck
sheds puffs that stay where they were shed (a trail of fire behind it in flight) and has a light of its own; the scorched
ice burns low from every point of his trail, dying out over `TRAIL_LIFE`, and leaves a scorch mark
(`assets/fx/scorch.png`) that fades over 3 s. Drawn as four MultiMeshes with the engine's particle billboards (a few
draw calls per Dragon-Knight); `DragonFire.bake` makes plain quads of it for the pictures. His clip `breath`
(`skate_poses.breath`): rears back, then throws the head and chest forward and down at `BREATH_HIT`, held till 0.48 s,
back by `BREATH_FX`; the legs glide and the stick stays in his carry. Pictures: `match_shot.gd --moment=breath
[--alone] --after=0.08|0.18|0.35|0.6`, `--moment=fireshot --after=0.6`, `--moment=trail --after=1.0` (each with a
`<moment>_fire.json` close camera). A scorched skater (ticket 456) burns for as long as it is slowed (`DragonFire.burn`, from `Skater.scorch_t`): a flare where
it crossed the trail, flames from its skates to its knees streaming back off it, a dark wisp of smoke behind; its person
gets the word SCORCHED, a short rumble and a sizzle (`sizzle`, free synth: `tools/synth_sizzle.py`). `ClassFx` itself:
sparks round a staggered goalie's head. Other sounds
are the game's own (`scripts/audio.gd`: the smite's boom and the stop's hiss for the breath, the boards for the fire
puck off a goalie). Icons: a cone of fire, and a puck with flames (`CooldownIcons`).
