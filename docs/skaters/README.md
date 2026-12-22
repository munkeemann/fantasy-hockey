# Skaters

The eight looks are Spoken Realms characters (`spoken-realms/assets/meshy/<name>_anims.glb`) on skates, with a stick
in their own hands (team-coloured tape on it) and a ring on the ice under each (`scripts/view/skater_view.gd`). No
team-coloured mitts, wrist cuffs or shoulder caps since #49 (the owner: "players now have these weird colored blobs on
them and idk why they're there. if anything, color should be shading on the uniforms, not blobs. please get rid of
them.").

| look | character | height on the ice |
|---|---|---|
| realm_heavy | hero_barbarian | 2.00 m |
| realm_medium | hero_fighter | 1.88 m |
| realm_light | hero_rogue | 1.78 m |
| realm_goalie | **mon_dark_knight** (not npc_guard: the guard is a slight man in a tabard and cannot fill a net; the dark knight is the realm's only big, fully armoured body) | 2.30 m |
| greenskins_heavy | mon_orc_warlord | 2.20 m |
| greenskins_medium | mon_orc | 2.02 m |
| greenskins_light | mon_goblin | 1.30 m |
| greenskins_goalie | mon_troll | 2.55 m |

Goalies wear leg pads with bands of the team's colour round them, a catching glove (left) and a blocker (right), and carry a
goalie stick. Since #486 that gear is modelled in code, `tools/skaters/goalie_gear.py`: the Realm's steel plate over
leather, the Greenskins' stitched hide and bone, at the sizes and places the plain blocks had (they match what the sim's goalie
covers; `goalie_cover.py` measures it). `blender -b --factory-startup --python tools/skaters/goalie_gear.py -- <dir>
[--draft]` draws the pieces alone. The troll in goal is a bog green with a straw mane (`recolor.py`, `blue>bog`): the D&D
game's troll is blue, so the Greenskins' goalie read as the blue side's. His furs, belts and loincloth carry the team's colour.

## How they are made

`python tools/skaters/build_all.py [looks] [--kaykit]` (background Blender, below-normal priority), then
Godot `--headless --import`.

- `tools/skaters/skate_poses.py`: every clip written as poses: where the skates go on the ice, the stick (its
  blade's heel on the ice at the puck, `Skater.blade()`, or held by the top hand), the hands on the stick, the
  body's lean. A stride cycle is a left push (stride 0) then a right push (0.5): the pushing skate carries the weight
  and goes out to the side and back on its inside edge, toe turned out, flicks off, and recovers low under the body.
- `tools/skaters/build_skater.py`: the clips are solved on each skeleton (an adaptation of Spoken Realms'
  `retarget.py` + `make_emotes.py`): body bones turn by the pose's angles from their own rest, arms and legs bend by
  a two-bone solver to reach the skate and grip points measured on that body, and a skate runner is never let
  through the ice. So a goblin's and a troll's skates stay on the ice and both hands stay on the stick. Run on
  KayKit's Rig_Medium (`--kaykit`) it writes `tools/skaters/Rig_Medium_Skate.glb`: the same clips on the mannequin
  they were authored on. Skaters' clips hold the stick on the character's left, goalies' in the right (blocker)
  hand with the catching glove on the left (a goalie look also has the skating clips, holding the stick on the left
  like everyone's, though the sim keeps goalies in their own states); the view mirrors the model when
  `Skater.stick_side` puts the puck on the other side, so the blade always lies where the sim draws the puck. The stride runs half a cycle on in the mirror,
  so stride 0 is always the left skate's push; a spin-o-rama swaps the stick over halfway round.
- Short arms (#31, the owner: "he loses his hands when celebrating and is hunched over while gliding"): the poses
  are written for a person's arms and these characters' are shorter, so the build carries the stick's top higher
  for each body (`CARRY`: the lift, then the stick's length and lie, measured from the glide so the blade lies flat),
  slides the hands along the shaft to grips they reach, moves a stick held in the air toward the shoulders, and lets
  the bottom hand go to the side when it can't reach the shaft at all (standing still, the hockey stop, the start of
  a windup). `REACH` lists any clip where a hand still stops short of the stick and `INSIDE` any where the shaft
  passes through the chest or head (a few centimetres in the check: the stick tucked in at the hip). Each
  character's own hand closes round the shaft (`GRIP`, #49: the hands are open and have no finger bones, so the
  build bends the mesh, the fingers wrapping round the shaft toward the palm; `hands_close_before_after.jpg`); a
  goalie's catching glove has the hand squeezed flat inside its back (`GLOVE`), its cuff on the forearm. Every pose bends at the hips with a flat back (`skate_poses.flat_back`), and
  `UPRIGHT` in `build_all.py` stands a look taller (the barbarian, 20 degrees; the goblin lass, 15, #401). The celebration raises the stick
  high in the top hand with the other fist pumping: held across in both hands, short arms put the shaft over the face.
- Clip lengths: the view plays each action clip over the sim's time for that state (`Match.CHECK_TIME`, `DEKE_TIME`,
  `STICK_TIME`, `GETUP_TIME`, `SHOOT_TIME` after the blade meets the puck, 0.45 s for a save); the fall
  plays in real time and stays down for as long as the skater does.
- The props (`Gear` mesh, skinned): steel runners on dark holders under each boot, a wooden stick with a leather
  grip and team-coloured tape on the blade and knob (material `fb_team`, which the view tints; also the stripes on
  a goalie's gear). A goalie's gear itself is a mesh of its own (`GoalieGear`, material `fb_gear`, one painted picture).

Clips: idle, skate_stride, skate_glide, crossover, crossover_r, hockey_stop, shoot_windup, shoot_release,
one_timer_ready, check, deke, deke_l, spin, spin_r, poke, fall, getup, celebrate, celebrate_slide and celebrate_knee
(#433: the scorer's belly slide from its dive, flat on the belly with the arms back like flippers, the `prone` pose key
keeping `UPRIGHT` off it; and his one-knee fist pump; skaters only); goalies also goalie_stance,
goalie_butterfly, goalie_save (glove side, high), goalie_save_r (blocker side, pad stacked).

## Modelled sticks

Most classes carry a Meshy stick in place of the built wooden one (`STICK_MODELS` in `tools/skaters/build_all.py`).
A raw Meshy model lies at any slant, its blade either way, so `tools/skaters/prep_stick.py` (#406; background Blender)
stands each one up the way the build wants it (Z up, the blade bending toward +X, the shaft from the top hand to the
heel straight up on x = 0, on z = 0) and names its landmarks as glTF extras (`fb_hand_z`, `fb_bend_z`, `fb_shaft_x/y`,
`fb_guard_w`, `fb_fit_ice`, a bow's `fb_grip_z`). Every stick is one row of its `STICKS` table:

    "realm_paladin": dict(hand=(-0.009, 0.38), heel=(-0.030, -0.35), bend=-0.35, flip=True),

reads `assets/sticks/realm_paladin_stick_meshy.glb` and writes `assets/sticks/realm_paladin_stick.glb`. The numbers are
in the raw model's units, measured off it: `hand` the top hand's grip (x, z), `heel` where the shaft meets the blade,
`bend` the height the shaft bends into the blade. Everything else is optional, with its default: `flip` (False: the
blade already bends toward +X), `stand` (0: degrees about Y first, for a model lying on its side), `line` ("upright";
"shaft" for a model made at a slant, heights read along the leaning shaft), `bend=None` with `drop` (the bend at the
heel, less `drop`), `guard_w` (0.25), `mid_x` (0.03; None leaves `fb_shaft_y` 0), `join` (True: every mesh in the file),
`loose` (None; a size: drop pieces floating apart from the rest smaller across than that, for a stray fragment Meshy
left in the air) and `string` (a bow: its ties, colour and bow grip; the baked string is replaced). The table's header
comment says each in full.

Adding a stick is one row:

1. Save the Meshy model as `assets/sticks/<key>_stick_meshy.glb` (`<key>` is `<faction>_<class>`) and cut its texture
   to 1024 px: `python tools/skaters/shrink_glb_texture.py`.
2. Add a row with rough numbers and measure: `$BLENDER -b --factory-startup --python tools/skaters/prep_stick.py --
   <key> --profile` prints slices (the middle and width in x every 2 cm of z) and the loose pieces (any marked FLOATS
   is a fragment: give the row `loose`), `-- <key> --raw <dir>` renders the raw model over a 0.05 grid.
3. Fit it: `-- <key> --preview <dir>` writes the GLB and a picture with marks at the hand and the bend; adjust the row
   until they sit right.
4. Name the GLB for the look in `STICK_MODELS` and rebuild the look (`python tools/skaters/build_all.py <look>`).

`-- paladin` fits both factions' Paladin sticks, `-- realm` every Realm row, nothing every row; `--out <dir>` writes
the GLBs somewhere else (to compare with the committed ones), `--loose <size>` tries a size on every picked stick.
Each stick is fitted from a clean Blender scene, so its output doesn't depend on which others ran with it.

## Checking them (headless)

- `Godot_console --headless --path . --script res://tools/skaters/skater_check.gd -- --check`: every look loads,
  every clip exists, sync() runs through every state on both stick sides, the stick's blade lies on the ice at
  `Skater.blade()` while skating, a goalie's stick hand is on the puck's side, and a spin swaps the stick halfway
  round without changing the way it turns.
- `sh tools/skaters/sheets.sh [looks]`: the sheets in this folder, through the game's own view
  (`scene_shot.gd` exports the posed views to GLB, `render_shot.py` renders them in background Blender):
  `poses_<look>.jpg` (every state; the black dot is the puck at `Skater.blade()`), `stride_side.jpg` /
  `stride_back.jpg` / `stride_goblin_back.jpg` (eight moments of one stride cycle), `goalies.jpg`,
  `team_from_behind.jpg` (every look from behind, before and after #486),
  `poses_realm_medium_left_shot.jpg` (stick_side -1, the unmirrored model).
