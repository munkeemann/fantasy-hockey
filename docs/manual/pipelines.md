# Frostbreak: the asset pipelines in detail

Moved out of `CLAUDE.md` (#397). The short version, and the rules that apply to all of them, are in `CLAUDE.md`,
"Pipelines". When a pipeline changes, change it here in the same commit.

## Pipelines

**True pictures and frame times** (#570; Windows, a real graphics card): `python tools/real_shot.py <out> hud1,ice_low,live
[--arena=tavern] [--quality=2]` runs the game on a hidden desktop, so nobody sees a window, and writes a PNG a scene and
`timings.csv` (the median, the slowest hundredth, triangles, draw calls, the card's own ms). Every scene of `ui_shot.gd`, and
`ice_<view>` and `live` (`tools/real_shot.gd`). `--try=shine:0.2,rough:0.22` tries a light setting before it is written down.
One run at a time; it refuses while a full-screen game is open.

- **Where a built skater goes** (#546, `skater_files.py`): a `<look>_lowpoly` into `assets/skaters/`, which is what the game and
  its releases draw; a `<look>` into `assets/skaters_original/`, which only the project has (and the design page). So a new class
  needs its low-poly model before it can go out: flow_check says so when it is missing.
- **New or changed skater**: add or edit a look in `LOOKS` in `tools/skaters/build_all.py` (character, height on
  the ice, goalie or not, an optional `tools/skaters/recolor.py` rule), run `python tools/skaters/build_all.py <look>`
  (background Blender), then `--import` and the skater check. At the end the build runs
  `tools/skaters/team_shade.py`, which writes each look's uniform in both team colours (`<look>_team0.jpg`
  blue, `_team1.jpg` orange; #50): it finds the uniform in the character's painted texture by colour (a rule per look in
  its `UNIFORM`: the fighter's tabard, the rogue's cloak, the orc's trousers, the warlord's plate...) and shades it
  toward the team colour, keeping the painted light and dark; cloth the same colour as the skin (the barbarian's fur
  cape) is picked by whole pieces of the model instead (`uv_islands.py`). `skater_view.gd` puts the side's texture on
  the body, so swapping factions puts the Realm in orange. Dark cloth is brightened as
  a whole (`LIT`, #486): teammates are seen from behind, metres away, where it read black in blue and brown in orange.
  Look at a new look from there in both colours: `scene_shot.gd ... --view=mate --cells=glide --res=250,270 --ortho=2.6 --h=1.0`
  (`docs/skaters/team_from_behind.jpg`: before and after #486).
  After changing a rule: `team_shade.py <look> --preview=<dir>`
  writes the masks, then `--import` and render both sides (`scene_shot.gd ... --swap=1` for the other colour). Skating
  clips are authored as poses in
  `tools/skaters/skate_poses.py` and solved on each character's own skeleton. Pose sheets:
  `sh tools/skaters/sheets.sh <look>` writes `docs/skaters/poses_<look>.jpg`; for close-ups of chosen moments,
  `tools/skaters/scene_shot.gd` takes `--cells=glide,celebrate --res=W,H --ortho=m --h=m --cols=N`.
  The poses are written for a person's long arms; these characters' arms are short (#31: "he loses his hands"). So
  the build carries the stick higher for each body (its `CARRY` line: how much, and the stick's length and lie that
  follow), slides the hands along the shaft to grips they reach, lets the bottom hand go when it can't reach the
  shaft at all (standing, hockey stop), and closes each character's own hand round the shaft (`GRIP`; #49 took off
  the team-coloured mitts, wrist cuffs and shoulder caps: the owner, "players now have these weird colored blobs on
  them ... please get rid of them"). The hands are open and have no finger bones, so the build bends the mesh: the
  palm eases back off the shaft and the fingers wrap round it toward the palm, up to 290 degrees (`curl_hand`;
  squeezing the hand into a ball, as inside the old mitt, read as a lump). A goalie's pads, catching
  glove, blocker and stick paddle are modelled by `tools/skaters/goalie_gear.py` (#486; shapes and painting from `body_kit.py`),
  called by the build with their sizes and places; the glove's hand is squeezed flat inside its back (`GLOVE`), the blocker
  hand grips like a skater's under the board.
  Goalies (#102): both are built `GOALIE_H` tall (2.05 m); `tools/skaters/goalie_cover.py` (background Blender, then
  `--report` with Pillow) measures how much of the net each leaves open, straight on, standing and in the butterfly,
  and the box that covers as much. Blender 5.3's glTF export adds a colour profile (an APP2 block) to the embedded
  JPEG that Godot 4.7 can't read (the skater draws white); `build_all.py` runs `glb_jpeg_fix.py` on every build to
  turn it into a comment block.
  The save moves (#104): `goalie_glove`, `goalie_blocker`, `goalie_pad_l`, `goalie_pad_r`, `goalie_five` in
  `skate_poses.GOALIE_CLIPS` (`save_glove`, `save_blocker`, `save_pad`, `save_five`, blended from the stance by
  `move_k`, the sim's timing: keep `MOVE_OUT` / `MOVE_HOLD` / `MOVE_BACK` the same in both). Authored with the glove on
  the model's +x; `skater_view.gd` picks the clip from `save_move` (mirrored like the other twins) and plays it at
  `move_t`. Pictures: `scene_shot.gd -- <out> --sheet=goalie` (both goalies, stance and the five moves:
  `docs/skaters/goalies.jpg`), or `--look=realm_goalie --cells=g_stance,g_glove_out,g_glove,g_blocker,g_pad_l,g_pad_r,g_five
  --view=front --cols=7`.
  The build's `REACH` line lists the
  clips where a hand still stops short of the stick (none today) and `INSIDE` those where the shaft goes through
  the chest or head (only the check, by a few centimetres: the stick tucked in at the hip); look at the pictures of
  anything new there. Every pose bends at the hips with a flat back (`skate_poses.flat_back`), and a look that
  still reads hunched stands taller with `UPRIGHT` in `build_all.py` (the barbarian, 20 degrees).
  The barbarian carries the stick low (#38, the owner's photo: "I want them to hold the stick like this"): `CARRY`
  "low" in `build_all.py` puts the top hand out at the side of the hip at the belt, and while the stick is carried
  the chest turns toward it, the bottom hand's shoulder drops and the knees bend more (`skate_poses.carry_body`).
  His arms were too short to reach a stick held that low (a quarter of his height; a person's are a third), so
  `ARM_SCALE` stretches them 30% before anything is measured (its `ARMS` line); the `CARRY low` line says how far
  above the hips the top hand ended up. Since 22 Dec every skater but the goalies has the hip carry instead (#463, the owner: "Their hands are
  way too close together. ... See how one hand is near the top of the shaft and the dominant hand is about 1/3 of the way down?"): `CARRY` "hip"
  for all of `LOOKS`, `ARM_SCALE` a person's arms on each body (at most 1.4 times its own, a penguin's wing 1.5; a new look needs its row), and
  `motion_check --hands` holds it: the hands no nearer than 0.23 of the stick, the top one within 0.16 of its end. A bow's wood is
  drawn onto the straight line the hands slide along, its string kept off it, and its limb made shorter above the hand
  (`prep_stick.py`, `wood` and `tip`). A fat blade stands further from the puck (`BLADE_WIDE`, which the skater check asks for). Only the looks in `REAL` (the Monk) get the real skating's clips;
  the others are built `--classic` (`skate_classic.py`, the stride, crossovers and stop from before it) until the owner approves him.
  `docs/skaters/carry_before_after.jpg` shows the change. The D&D game's model has the same short arms (same file,
  same bones); they only show once he holds a stick low with both hands.
  The `LETGO` line lists, per clip, the frames where the bottom hand lets go. A clip that lets go for a frame or two
  and takes hold again reads as the hand popping off in a match (#38: once every stride), so look at that line after
  any pose change: whole clips (idle, crossover, hockey stop) are fine, isolated frames are not. While carrying the
  puck the hands may close to a fist apart before the bottom one lets go; a pose marked `lets_go` (the hockey stop)
  and goalies keep the wider gap. In a one-off move (not a loop) of a skater, once the bottom hand lets go it stays
  off until its last let-go frame, and a let-go of a frame or two in the move's second half stays off to the end
  (#42: the wide deke): the hand takes hold again as the move blends back into skating. In the game
  (`skater_view.gd`) a new action that starts after the last one faded out fades in from the skating, not through
  the old clip's last frame (a deke after a shot lifted the blade).
  Left and right shots (#44): the clips are made for one hand and `skater_view.gd` mirrors the model for the other
  (`Skater.stick_side`, which each skater keeps all match, the player's choice on the join screen). Mirroring also
  moves small details (the fighter's sword goes to the other hip); `docs/skaters/hands.jpg` shows every skater both
  ways. The deke moves the puck, not the hands: skater_check's `DEKE` line measures the drawn blade against
  `Skater.blade()` through a deke both ways (it fails past 0.32 m). Since #390 the puck sweeps 0.7-0.75 m across
  (`Match.DEKE_REACH` / `DEKE_BACK`) and `scripts/view/deke_hands.gd` (`DekeHands`, every look) lays the blade on it each
  frame on top of the deke clip (baked for the old 0.5 / 0.15 m: `CLIP_REACH` / `CLIP_BACK`, equal to `skate_poses`'),
  the hands going with the shaft, the chest and head turned toward the puck. Since #414 it also moves the body for each
  deke and dangle (its `MOVES` table: the hips over the puck's side with both legs solved back onto the skates, the
  shoulder dip, the lean, the head up or down, the top hand across, the blade rolled), and draws the toe drag, the puck
  across and the shield over the skating clips instead of the held deke clip (between the legs keeps it). Pictures of
  any moment: `scene_shot.gd -- <out> --look=realm_heavy --cells=deke@0.06,deke@0.18,dekel@0.18 --view=front --cols=4
  --ortho=2.8 --h=0.7`, and the dangles `--cells=toe@0.06,across@0.1,shield@0.3,shieldb@0.3`.
  Class ability clips (#63): `swing` (the barbarian's bat swing) is in `skate_poses.CLIPS`, so every look gets it at
  its next rebuild, but only looks with that ability need it (`Skater.ABILITIES`; skater_check asks for it only
  there). Only `realm_heavy` was rebuilt with it. A new ability's clip: add it to `CLIPS`, time the sim on the clip's
  own numbers, rebuild that look and add a cell to `scene_shot.gd` to look at it. Pictures: `scene_shot.gd -- <out>
  --look=realm_heavy --cells=swing_windup,swing_start,swing_contact,swing_end,swing_follow --cols=5`, and a victim's
  head coming off with `--look=<any> --cells=glide,headless,headless2`.
  The block on one knee (#154): `block` in `skate_poses.CLIPS` for every skater (not the goalies; `block_pose`, down by
  `KNEEL_AT` 0.2 s and held; the stick in the top hand rolled `BLOCK_ROLL` so its blade lies flat, the free glove up).
  `skater_view.gd` plays its way down over `Match.BLOCK_DOWN` and back up over `BLOCK_RISE`; skater_check's `BLOCK`
  line (the blade heel on the ice, no bone through it). Pictures (`--looks=` lists several looks):
  `scene_shot.gd -- <out> --looks=realm_medium,greenskins_light --cells=glide,block_down,block,block_up --view=three
  --cols=4 --h=0.6 --ortho=2.4`; `docs/skaters/block.jpg` (front), `block_side.jpg`, `block_moves.jpg`,
  `block_left.jpg` (left shots). Merging master (14 Dec) brought the Meshy looks made since (the Rogues, Clerics, Monks
  and the Druids' penguins); all eight were rebuilt with `block` (`build_all.py realm_rogue greenskins_rogue ...`),
  which also gave each every other clip in `CLIPS` (throw, bless, flurry); `docs/skaters/block_meshy.jpg` (the Rogues
  and the Monks, `--looks=realm_rogue,greenskins_rogue,realm_monk,greenskins_monk`).
  The hip carry and stickhandling (ticket 245, the owner: "skating with the puck, so the handler moves slightly side
  to side in front of them, moving the stick over the puck to switch sides", "have the dominant hand about 1/3 of the
  way down the shaft and the other hand near the top"; in the game on `realm_monk` only so far (the owner: "Put stick handling on now"), the plan and the rollout in
  `docs/skaters/animation_plan.md`): `CARRY` "hip" in `build_all.py` (the top hand at the butt beside the hip, the
  bottom hand a third down, a deeper ready stance standing: `skate_poses.HIP_*`, the look's .json says `"carry":
  "hip"`), with `ARM_SCALE` where the arms are short. For such a look `skater_view.gd` makes a `StickHands`
  (`scripts/view/stick_hands.gd`): while the skater carries the puck it draws the puck up to `SWING` (0.11 m) either
  side of the sim's in the stride's rhythm (`SkaterView.puck_shift`, `PuckView.carry_shift`: a view thing only, the
  sim, online and replays untouched), lays the stick from the drawn puck to the top hand, hops the blade over the
  puck and solves both arms onto the shaft each frame; it fades out under an action clip (`1 - _w.act`).
  The grip and stance are the owner's photo of a skater carrying the puck (ticket 263: "the bottom hand is too far under.
  Use this as your gold standard"; not in the repo, it's someone else's): the top hand at the waist (over the stick then; its wrist outside it since #509), its
  elbow out; the lower hand on the shaft's outer side, the back of the hand outside, the thumb toward the blade; the body
  tipped over the stick, knees deep, eyes down (`skate_poses.HIP_OUT_*`, the same as StickHands' `OUT_*`; `HIP_LEAN`,
  `HIP_CROUCH`, `HIP_LOOK`, `HIP_ELBOW`). Every skater that gets the hip carry is held to it. "Make sure the stick goes over the
  puck instead of through it": the blade is up (`LIFT`) before it goes across (`HOP_UP`, `HOP_OVER`). The hop would push
  the stick's butt, and the top arm with it, up and back in three or four frames (#453, "monk's arm looks weird"): the top
  hand holds the shaft `TOP_GRIP` below the butt and lets it run through as the blade hops (`HOP_EASE`), so the elbow
  stays out behind him (`ELBOW_TOP`) and moves about 2 cm a frame at most; and the forearm takes `WRIST_SHARE` of the
  lower hand's turn. motion_check holds the elbow to it.
- **Both hands on the stick** (#463, the owner: "He shouldn't take his hand off his stick unless poking"): the clips still
  let the lower hand go where a look's arms were too short (`build_skater.solve_in_reach`), so `scripts/view/two_hands.gd`
  (`TwoHands`) lays it back on the shaft in the view, last of all the layers, for every look but the Monk (his own clips
  hold on) and the goalies (the other hand is the catching glove). The grip is the look's own from its glide clip, slid up
  to where the arm reaches; still short, the chest turns (`CHEST_MAX`), then the stick tilts in about its blade, which
  stays on the puck. The stick's top (measured off its mesh: a staff's crystal too) comes no nearer his face than the clip
  has it or `HEAD_CLEAR`: the hands go closer together, the chest turns up to `CHEST_TIGHT`, the top tilts away. An elbow swings round no faster than `SWING`. `FREE` lists the clips he may let go in (the poke, the
  celebrations, the abilities, the block on one knee, the wrap-around, falls): a new ability's clip goes in there.
  Check: `motion_check.gd -- --hands` (`--clips=1`: the clips alone, to compare); pictures: `scene_shot.gd ... --clips=1`.
- **The stick's length and the elbows** (#509, Sean, with a sizing chart and photos: "Use this sizing chart for each player's
  stick", "the elbows need to be up, not bent inwards"). `skate_poses.STICK_CHART` holds the chart (a body's height, the
  shortest stick of its row, inches; beyond it the last row's line goes on). `build_skater.fit_hold` looks for the top
  hand's place beside the hip, nearest `TOP_LIKE`, where the stick is that long, both arms keep some bend (`TOP_BEND`,
  `LOW_BEND`) and the shaft goes in front of the body, not through it (`shaft_in_body`: the body skinned into the glide and
  both strides). Failing that a stick 2.5% shorter, and again; `build_all.STICK_MOST` holds the two Bulwarks shorter. The
  build prints it ("CARRY hip: the stick 1.46 m, 100% of the chart's 1.46; ... 0 cm in the body"). The puck
  rides by size ahead of him (`Skater.CARRY_Z`, the sim's; `build_all.py` reads it there and passes `--carry-z`): change it
  and every look has to be built again.
  - **Never through him** (#511): whatever the clips do, in the game `scripts/view/stick_clear.gd` swings the shaft round
    the body's own shape. `python tools/skaters/body_check.py [looks] [--low] [--save=f.json | --against=f.json]` plays every
    move and says how many cm of the shaft are inside the body in each (Blender in the background).
  - **The hands** are 0.37 of the stick apart (0.33 where that is all that fits: `grip_gap` in the look's .json), wider with the
    puck out on the stick side, closer across his front (`StickHands.GAP_SLIDE`). The top wrist is outside the shaft, the back
    of the hand outward (`HIP_OUT_TOP`, the same as `OUT_TOP`). The Dragon-Knights keep their palm-up grip.
  - **The elbows**: the top one out from the shoulder and level with it (`ELBOW_LEVEL`), the lower one out from the body
    (`HIP_ELBOW`, `HIP_ELBOW_LOW`, the same as StickHands' `ELBOW_*`), held partly up through a move (`ELBOW_HELD`). The view
    fades out of a move over `SkaterView.ACT_OUT` (0.3 s), for the top hand has further to go back. An elbow snapping in
    `--hands` nearly always means that hand passes right by its shoulder: move the hand (`SHOULDER_CLEAR`).
- **Moving a bone from the view** (`deke_hands.gd`, `skate_legs.gd`, `stick_hands.gd`, `two_hands.gd`, `hit_react.gd`): only through
  `DekeHands.face_to` (its turn) or, for the hips and the stick, `DekeHands.place` (its place and turn), never
  `set_bone_global_pose`: that writes a size too, the clips never set it back, and the rounding builds up frame by frame
  until an arm is squashed flat (#453, #454). `motion_check.gd -- --sizes [--part=1/3]` checks every look at 165 frames a
  second.
  skater_check's `CARRY` lines check it on both stick sides (the blade's own mesh against the drawn puck, the palms). Numbers: `tools/skaters/carry_measure.gd -- --look=<look>
  [--role=monk]`. Frame strips and clips: `tools/skaters/carry_strip.gd -- <out_dir> --name=<n> --look=<look>
  --mode=cycle|run|stand|moves --view=three|front|side|back|player|top [--side=-1] [--fps --from --to]`, rendered by
  `render_shot.py ... --frames=<dir> [--frame0=N]` (ten frames a run: many skinned characters in one scene render
  slowly) and put side by side into a GIF by `python tools/skaters/make_clip.py`.
- **A move measured from footage of real skaters** (#450, `docs/skaters/footage.md`): put the clips outside the repo, one
  folder a move, one clip an angle (`hockey-footage/stride/side.mp4`, `back.mp4`, `front34.mp4`).
  1. `python tools/skaters/footage.py ready` says what is missing (the tracker lives in a Python of its own:
     `FOOTAGE_PYTHON`, `FOOTAGE_MODEL`; the tool never downloads it).
  2. `python tools/skaters/footage.py compare <folder>` (with `GODOT` set, against today's clip) writes `report.md`,
     `plots.png`, `figures.png` and `measures.json` to `build/footage/<move>`.
  3. Read the differences from the top, decide which of the suggested constants to try in `skate_poses.py`, build, look at
     pictures. A leg straighter than ours is told but not suggested, and so is a hand: the owner's calls.
  After a pose change that the self-test's own clips should follow: `footage.py ours` (Godot), then `--selftest`.
- **The Ranger** (#115, the owner: "I want the Ranger to be an elf with a cloak ... their hockey stick, which is also a
  bow"): `realm_ranger` is the D&D game's wood elf ranger (`hero_ranger`: her own hooded cloak and quiver, greens
  recoloured blue). `greenskins_ranger` is the orc huntress (`body_orc_f`), given a hooded cloak and a quiver by the
  build (`CLOAK` in `build_all.py`, `build_skater.py --cloak`, its `CLOAK` and `QUIVER` lines). The cloak and hood are
  shells measured off her own body, skinned like the body under them, and textured with a patch of her painted
  leather, so her `team_shade.py` rule shades them as the uniform (the owner kept the orc huntress, #122). Each
  carries her own hunter's-yew bow-stick (#122, the owner's picks: `docs/concept/ranger_bow_realm.jpg`,
  `ranger_bow_greenskins.jpg`, "the bow string beneath the stick rather than above it"): the stick is the bow, its
  lower limb running into the blade, the string on the side away from the blade. Meshy made them
  (`assets/sticks/elf_bow_stick_meshy.glb`, `orc_bow_stick_meshy.glb`, textures cut to 1024 px JPEG by
  `python tools/skaters/shrink_glb_texture.py`); `tools/skaters/prep_stick.py` (#406, background Blender; rows
  `orc_bow`, `elf_bow`) stands each up, deletes the string and knots Meshy baked in, strings a plain `fb_bow_string` between the upper limb's tie and the
  lower tie and writes `elf_bow_stick.glb` / `orc_bow_stick.glb`, the files `STICK_MODELS` names. Its `STICKS` rows
  hold the landmarks measured off each model (top hand, heel, bend, and in `string` the bow grip and the two ties); its
  `--preview <dir>` renders each. A modelled stick may name its own landmarks as glTF extras (`fb_hand_z`, `fb_guard_w`, `fb_bend_z`,
  `fb_shaft_x/y`; `fb_grip_z` the bow hand, the arrow resting just above it; `fb_fit_ice` sizes the whole model to
  touch the ice instead of lengthening a sword's middle) instead of having them measured as a sword's; materials named
  `fb_*` keep their names (`fb_team` is tinted). The old built bow-stick (`make_bow_stick.py`, a horn bow lashed to a
  wooden stick, #115) is in git history. Looks in `BOW` build with `--bow`: the string (material `fb_bow_string`) is
  skinned to an `fb_string` bone that the `bow` clip draws to the bottom hand, and a nocked arrow on an `fb_arrow`
  bone shows only from 0.15 s to the loose (its scale is keyed to 0.001 in every other frame of every clip; its `BOW`
  line). The `bow` clip (`skate_poses.bow`, 0.75 s) has the quiver reach to 0.15 s, the nock at 0.28 s, full draw at
  0.40 s, the loose at 0.45 s (`Match.BOW_LOOSE`) and the follow-through; the raised stick turns about its shaft
  (`stick_roll`): half round for a bow strung under the stick (`BOW_ROLL_UNDER`, set by the build's `P.bow_under`; its
  `BOW` line says "under"), so the string faces the archer and the blade the target; 50 degrees for one strung on the
  blade's side (`BOW_ROLL`), to keep the blade out of the body. The loosed arrow is the view's (`skater_view.gd` `_arrow`,
  from the archer's `arrow_*` fields). Pictures: `scene_shot.gd -- <out> --look=realm_ranger
  --cells=bow_reach,bow_nock,bow_full,bow_loose,bow_follow --cols=5 [--view=side]`, and in a match `match_shot.gd
  --moment=arrow --at=draw|flight|hit --tier=explode|down|stumble [--faction=greenskins]` with `arrow.json`. Its two
  sounds are free synth: `python tools/synth_bow.py`, then `python tools/make_sfx.py --set=bowstring:1,2,3,4` and
  `--set=arrow_thunk:1,2,3,4`.
- **The Paladin** (#123, the owner: "For his ability lets make him smite the area around him, knocking people back
  and knocking light players down"): `realm_paladin` is a Meshy plate knight made for the game (the owner's pick,
  `docs/concept/paladin_knight_realm.jpg`; `assets/characters/paladin_knight_anims.glb`, `LOOKS` 1.98 m);
  `greenskins_paladin` the D&D game's orc berserker (`mon_orc_berserker`, 2.2 m). Each carries a Meshy hammer-stick
  (`assets/sticks/realm_paladin_stick_meshy.glb`, `greenskins_paladin_stick_meshy.glb`, the owner's picks in
  `docs/concept/paladin_stick_*.jpg`), stood up by `tools/skaters/prep_stick.py` (background Blender) into
  the files `STICK_MODELS` names. `team_shade.py` bands take an optional 6th number (a saturation cap) and 7th (a
  weight) for the knight's plate. The `smite` clip (`skate_poses`, 0.85 s; its strike at 0.40 s must match
  `Match.SMITE_WINDUP` / `SMITE_TIME`) is an overhead hammer slam (#143, the owner: "Can you do a better
  animation for the smite?"): he sinks, loads the stick up and back over his head (back arched, weight on the back
  skate), slams it down in a lunge that speeds up all the way (`pose_lerp`, not the smooth keys, so it lands hard),
  the head hitting the ice at `SMITE_SPOT` (`Match.smite_spot`, where the light rises), sinks a little further and
  holds, then rises to the carry. Any moment: `scene_shot.gd --cells=smite@0.25,smite@0.40`. The
  effect is the owner's look 2 (`docs/concept/paladin_smite.jpg`): `scripts/view/smite_fx.gd` (a pillar of gold
  light, a flash, sparks and ice chips) and the sun-shaped crack decal `assets/fx/smite_crack.png`
  (`python tools/make_smite_crack.py`, Pillow; its rim, `EDGE`, must match `SmiteFx.CRACK_EDGE`: that puts the marks'
  edge exactly on `Match.SMITE_R`, #155; a faint ring shows `SMITE_KILL_R`). The sound is free synth: `python tools/synth_smite.py`, then
  `python tools/make_sfx.py --set=smite:1,2,3,4`. Pictures: `scene_shot.gd -- <out> --look=realm_paladin
  --cells=smite_raise,smite_top,smite_strike,smite_hold,smite_back --cols=5 [--view=side]`, and in a match
  `match_shot.gd -- <out> --moment=smite [--after=0.12] [--tier=kill] [--faction=greenskins]` (the player camera behind him;
  `smite.json` from the side, `smite_top.json` from above). His holy light (#161, Y with the puck) is
  `scripts/view/holy_fx.gd` (`scene_shot.gd --cells=holy_start,holy,holy_end`). Rules, numbers and bots: `docs/DESIGN.md`,
  "The Paladin's smite" and "The Paladin's holy light", and `docs/classes/paladin.md`.
- **The Sorcerer** (#126, the owner: "Next class is sorcerer, it's a light gnome", "Light goblin for greenskins"):
  `realm_sorcerer` is a Meshy gnome sorceress made for the game (the owner's pick,
  `docs/concept/sorcerer_gnome_realm.jpg`; `assets/characters/gnome_sorceress_anims.glb`, as the Paladin's knight,
  `LOOKS` 1.3 m); `greenskins_sorcerer` the D&D game's female goblin (`body_goblin_f`, 1.3 m). Each carries a Meshy
  staff-stick with an ice blade (`assets/sticks/realm_sorcerer_stick_meshy.glb`, `greenskins_sorcerer_stick_meshy.glb`,
  the owner's picks in `docs/concept/sorcerer_stick_*.jpg`), stood up by `tools/skaters/prep_stick.py`
  (background Blender; `--preview` renders it) into the files `STICK_MODELS` names. The `cast` clip (`skate_poses`,
  0.7 s, `Match.CAST_TIME`) raises the staff in both hands and sweeps it down to the ice ahead as she freezes the
  puck (#159). The effects are separate view pieces: `scripts/view/frozen_puck_view.gd` (#257, the owner's look 2 of
  `docs/concept/freeze_puck.jpg`: an ice flower that snaps shut round the puck, holds it up in its bud and shatters as
  it thaws; PuckView draws it from `Puck.frozen`; one Meshy petal, `assets/fx/src/ice_petal_meshy.glb`, bowed by
  `tools/prep_ice_petal.py` in background Blender; the frost `tools/make_ice_frost.py`; a strip of moments:
  `--moment=freeze` with `--after=0.06`, `0.18`, `0.28`, `0.8`, `1.46`, `1.62`) and, the owner's look 2 of
  `docs/concept/sorcerer_effects.jpg`,
  `scripts/view/attract_ribbon_view.gd` (a wavy pale-blue ribbon with sparkles from the puck to her blade; it needs
  `SkaterView.puck_at`, set before the views sync). Her mirrors (#163, Y with the puck): the sim is
  `scripts/sim/mirrors.gd` (`Mirrors`: plain `mirror_*` fields on her, no new Skater entries), the view
  `scripts/view/mirror_view.gd` (`MirrorView`: a SkaterView per copy, synced from a copy of her fields). The sounds are free synth: `python tools/synth_ice.py`, then
  `python tools/make_sfx.py --set=ice_rise:1,2,3,4`, `--set=ice_shatter:1,2,3,4` and `--set=magic_pull:1,2,3,4`
  (one `--set` a run). Pictures: `scene_shot.gd -- <out> --look=realm_sorcerer
  --cells=cast_raise,cast_up,cast_sweep,cast_strike,cast_back --cols=5 --view=side`, and in a match
  `match_shot.gd -- <out> --moment=freeze|attract [--after=0.5|0.15] [--faction=greenskins]` (the player camera behind
  her; `freeze.json`, `freeze_close.json` and `attract.json` closer), and `--moment=mirrors [--spot=left|middle|right]
  [--after=0.6] [--pop]` (`mirrors.json` from ahead, `mirrors_top.json`, `mirrors_pop.json` with `--pop`). Rules, numbers and bots: `docs/DESIGN.md`, "The
  Sorcerer's freeze and magic attraction", and `docs/classes/sorcerer.md`.
- **The Druid** (#141, the owner: "Medium elf for the realm. Hockey stick isn't just a leafy staff with a hockey
  blade. Active is roots that instantly trip player in crosshairs"): `realm_druid` is the D&D game's male elf
  (`body_elf_m`, `LOOKS` 1.95 m; his white trim recoloured `white>bark`), `greenskins_druid` a frog man modelled in code
  (#468, 2.09 m, "Bodies modelled in code" below). The elf wears the Ranger's build-made hooded cloak (`CLOAK`) in earth-brown cloth
  (`CLOAK_CLOTH`, `build_skater.py --cloak-cloth earth`) and without its quiver (`NO_QUIVER`, `--no-quiver`). Each
  carries a Meshy staff-stick (`assets/sticks/realm_druid_stick_meshy.glb`: birch and vine, the antler's main tine
  flat on the ice as the blade; `greenskins_druid_stick_meshy.glb`: swamp wood, moss and mushrooms; the owner's picks
  in `docs/concept/druid_stick_*.jpg`), stood up by `tools/skaters/prep_stick.py` (background Blender;
  `--preview` renders it) into the files `STICK_MODELS` names. The `roots` clip (`skate_poses`, 0.5 s: the stick
  pointed the way he aims, stamped at 0.10 s, held, back) goes with `Match.ROOTS_HIT` / `ROOTS_TIME`. The effects are
  the owner's look 2 (`docs/concept/druid_roots.jpg`), separate view pieces: `scripts/view/roots_line_fx.gd` (#156: the
  line of roots on the Druid), `scripts/view/roots_fx.gd` (the vines round a held skater's feet) and
  `scripts/view/thorns_fx.gd`. The roots' sound is free synth: `python tools/synth_roots.py`, then
  `python tools/make_sfx.py --set=roots:1,2,3,4`. Pictures: `scene_shot.gd -- <out> --look=realm_druid
  --cells=roots_point,roots_stamp,roots_hold,roots_back --cols=4 --view=side`, and in a match `match_shot.gd -- <out>
  --moment=roots [--tier=light|medium|heavy] [--after=0.35] [--faction=greenskins]` (#156: the line straight ahead, the
  --tier skater 9 m out and another 5 m out held, a third beside the line free; the player camera behind him;
  `roots.json` the held skater's feet close up, `roots_wide.json` the whole line from the side, `roots_top.json` from
  above behind him) or `--moment=thorns` (`thorns.json`). Rules, numbers and bots: `docs/DESIGN.md`, "The Druid's
  roots and thorns", and `docs/classes/druid.md`.
  His penguin (ticket 164, the owner: "Druid - shape shift into a penguin that has increased basic stats"; Y with the
  puck): `realm_penguin` / `greenskins_penguin` are Meshy penguins made for it (the owner's look 2,
  `docs/concept/druid_penguin.jpg`; `assets/characters/<look>_anims.glb`, rigged by Meshy like the knight and the gnome,
  textures cut to 1024 px; `LOOKS` 1.6 m), each carrying its Druid's staff-stick (`STICK_MODELS`); the default lifted
  carry reaches the flippers (`REACH` none). The Greenskins' orange beak is the tabard's colour: `team_shade.py`'s
  `keep` rule leaves the model's pieces round it alone. `skater_view.gd` rebuilds the view as `Skater.drawn_look()`
  while he is shifted (`_shape`) and draws the puff (`scripts/view/shift_puff_fx.gd`, from `shift_t`). Pictures:
  `scene_shot.gd -- <out> --sheet=poses --look=realm_penguin` (`docs/skaters/poses_*_penguin.jpg`), and in a match
  `match_shot.gd -- <out> --moment=penguin [--after=0.15|1.0] [--faction=greenskins]` (`penguin.json` close, from the
  front). Rules and numbers: `docs/DESIGN.md`, "The Druid's penguin".
- **The Rogue** (#174, the owner: "Throw a smoke bomb that obscures vision for 2 seconds ... With puck - Next shot is
  "sneak attack" ... passive - chance to "pickpocket" nearby enemy puck handlers on defense"): `realm_rogue` is a
  Meshy halfling rogue (`assets/characters/realm_rogue_anims.glb`, `LOOKS` 1.3 m), `greenskins_rogue` a Meshy goblin
  cutpurse (`greenskins_rogue_anims.glb`, 1.3 m), both rigged by Meshy (paid; no more spending needed); the concept
  is `docs/concept/rogue.jpg`; `team_shade.py` colours the halfling's cloak and the goblin's tunic. Each carries a
  Meshy stick (`assets/sticks/realm_rogue_stick_meshy.glb`: a knife's blade as the hockey blade;
  `greenskins_rogue_stick_meshy.glb`: a crooked branch with a hook lying on the ice), stood up by
  `tools/skaters/prep_stick.py` (background Blender; `--preview` renders it) into the files `STICK_MODELS`
  names. The `throw` clip (`skate_poses`, 0.6 s: the bottom hand to the pouch, wound back over the shoulder, let go
  at 0.30 s in front, back to the shaft) goes with `Match.SMOKE_THROW` / `SMOKE_TIME`. The effects are a view piece,
  `scripts/view/rogue_fx.gd` (the bomb's lob, the cloud, the dagger glint on his way round the net); the puck
  in a cloud isn't drawn (`PuckView.smoke_hides`, from `RogueFx.covers`). Sounds are the game's own (the pass, the ice
  shatter, the stop's spray, the post), no new files. Pictures: `scene_shot.gd -- <out> --look=realm_rogue
  --cells=throw_pouch,throw_back,throw_let_go,throw_follow,wrap@0.22,wrapb@0.22 --cols=6 --view=three`, and in a match
  `match_shot.gd -- <out> --moment=smoke [--after=0.7]` (the player camera behind him; `smoke.json` side on, him and
  the cloud; `smoke_close.json` the cloud, the carrier in it hidden). Rules, numbers and bots: `docs/DESIGN.md`, "The
  Rogue's smoke bomb, sneak attack and pickpocket" and "The Rogue's wrap-around" (#283: its clips `wrap` / `wrap_b`,
  timed on `Wraparound.REACH_T` / `TIME`; `match_shot.gd --moment=wrap`), and `docs/classes/rogue.md`.
- **The Cleric** (#175, the owner: "Cleric: Active - place holy shield around ally ... With puck - Holy magic guides the
  shot to the corner of the opposing net closest to the crosshairs. it leaves a golden trail as it curves. Passive -
  Silence"): both bodies are Meshy characters made for the game and paid for with the ticket (`docs/concept/cleric.jpg`;
  `assets/characters/realm_cleric_anims.glb`, a halfling cleric in a blue robe, `LOOKS` 1.2 m;
  `greenskins_cleric_anims.glb`, a goblin temple monk in orange robes, 1.3 m), rigged by Meshy like the Paladin's
  knight; `team_shade.py` shades each robe. Their Meshy sticks (`assets/sticks/realm_cleric_stick_meshy.glb`, white with
  a hanging censer; `greenskins_cleric_stick_meshy.glb`, wrapped in prayer cloth) are stood up by
  `tools/skaters/prep_stick.py` (background Blender; `--preview` renders it; their rows have no `flip`: Meshy
  already made the blade toward +X) into the files `STICK_MODELS` names. The `bless` clip (`skate_poses`, 0.6 s,
  `Match.BLESS_TIME`) raises the stick high toward the teammate and back. The effects are view pieces:
  `scripts/view/shield_fx.gd` (the gold bubble on a shielded skater), `cleric_fx.gd` (her faint 4 m silence ring and
  the blessing's beam) and `guided_trail.gd` (the golden ribbon behind a guided puck, a PuckView child); the armed
  shot's gold glow on her blade (#198) is `charge_fx.gd`'s, as the Ranger's green one. No new sound
  files: the smite's bell, the Sorcerer's pull and the receive's tap, pitched. Pictures: `scene_shot.gd -- <out>
  --look=realm_cleric --cells=bless_raise,bless_up,bless_back,shielded --cols=4`, and in a match `match_shot.gd --
  <out> --moment=guided [--after=0.25]` (`guided.json`, `guided_net.json`) or `--moment=shield` (`shield.json`). Rules,
  numbers and bots: `docs/DESIGN.md`, "The Cleric's holy shield, guided shot and silence", and `docs/classes/cleric.md`.
- **The Monk** (#173, the owner: "Monk: Active - A flurry of poke checks in a 180 degree arc in front of him ... With
  puck - Significant speed boost for 2 seconds. Passive - better range and accuracy when trying to tip a shot-pass on
  the net"): `realm_monk` (1.85 m) and `greenskins_monk` (2.0 m) are Meshy's rigged models of the concept
  (`docs/concept/monk.jpg`, look 1; `assets/characters/*_monk_anims.glb`, textures cut to 1024 px), team colour on
  the Realm's sash and tabard and the orc's robe (`team_shade.py`). Their staff-sticks (`assets/sticks/*_monk_stick_meshy.glb`)
  are stood up by `tools/skaters/prep_stick.py` (background Blender, `--preview`; Meshy made them at a slant, so their
  rows use `line="shaft"`).
  The `flurry` clip (`skate_poses`, 0.6 s, one hand on the stick: the blade where `Match.flurry_at` puts the sim's)
  is baked at 60 fps (a `CLIPS` entry's fourth item; the others 30) so its 20-a-second jabs show; `skater_check`
  measures the drawn blade against the sim's (`FLURRY` line). The effects: `scripts/view/monk_fx.gd` (the blade's
  trail, the half disc, the burst's wind, the tip's flash). Sounds the game has. Pictures: `scene_shot.gd -- <out>
  --look=realm_monk --cells=flurry@0.08,flurry@0.18,flurry@0.28,burst --cols=4`, and in a match `match_shot.gd --
  <out> --moment=flurry [--after=0.2] [--faction=greenskins]` (the player camera behind him; `flurry.json` from his
  side, `flurry_top.json` from above). Rules, numbers and bots: `docs/DESIGN.md`, "The Monk's flurry, burst and tips",
  and `docs/classes/monk.md`.
- **The December classes' models** (#386 the Dragon-Knight, #387 the Bulwark, #389 the Riftweaver, #388 the Bard):
  Meshy's rigged models of the owner's picks (the Bulwarks' since replaced, #469; `assets/characters/<faction>_<class>_anims.glb`, textures cut to 1024 px
  by `shrink_glb_texture.py`), built like the Monks (`LOOKS` `realm_dragon` ... `greenskins_bard`; heights in
  `docs/classes/<class>.md`), with a `team_shade.py` rule each. The Dragon-Knights carry the plain built stick; the
  other six sticks are `prep_stick.py` rows. A row's `loose` drops whole clusters of pieces floating apart from the
  stick (pieces hold together when a vertex of one lies on or just inside another's surface, `clusters`), so the
  Greenskins Bard's stray peg box, its own strings and pegs, goes as one even though it lies inside the stick's box.
  Until a class's look is built, `scripts/view/class_art.gd` (`ClassArt.STAND_INS`) can draw a stand-in for it.
  Sheets: `scene_shot.gd -- <out> --looks=realm_bard,greenskins_bard --cells=glide,stride,carry,windup,release
  --view=side --cols=5` (`carry`: skating with the puck), and `--swap=1` for each in the other side's colour.
- **Bodies modelled in code** (#468, #469; the owner: "Use Claude 3d modeling for these instead of meshy", "And make that
  the default for new models"): `tools/skaters/make_<look>.py`, one a body (`realm_bulwark`, `greenskins_bulwark`,
  `greenskins_druid`), on the shared `tools/skaters/body_kit.py`: `$BLENDER -b --factory-startup --python
  tools/skaters/make_<look>.py -- [--preview <dir>] [--draft] [--only robe,hat] [--dry]` writes
  `assets/characters/<look>_anims.glb` in 2 to 4 minutes, free, then `build_all.py <look>` as any body. From a concept picture
  the owner picked: measure the joints and heights off it (`Joints`), write each part (robe, belly, hat, face, beard, hands)
  as a distance function of soft shapes melted together (`smin`), folds and wrinkles as displacement, a `paint` function
  that colours its points in 3D (weave, stars, patches, stitches), and which bones carry it (`J.torso`, `J.arm`, `J.skirt`).
  The kit meshes it, thins it to its triangle budget (about 20,000 a body), unwraps it, adds the shade in creases, light
  from above and worn edges to a 1024 px texture, and builds the skeleton with Meshy's bone names. `--preview` renders
  front, three-quarter, side, back and face: put them beside the concept and go round at least three times. Learnt: a
  skirt goes with the thighs (`most` 0.9 or more) or the knees come through it; no legs modelled above what the hem hides;
  a ball belly swallows the shaft and the hands: `HOLD_OUT` (`--hold-out`) puts the top hand further out and ahead, with
  `ARM_SCALE` a little up, till `motion_check --hands` passes and the pictures show the shaft between the hands (both arms
  straight, or arms much longer than a person's, fail it: the elbow jumps);
  `headfront` starts out at the face, not in the neck, or the ragdoll can't tell which way he looks and his neck twists
  round (put a new body in `FALL_LOOKS` of `skater_check.gd`); a modelled stick on a short body may lie as flat bent
  backwards, its toe then short of the puck: `BEND_LEAST`, then `BLADE_WIDE`.
- **Low-poly models** (#501, #503; Sean: "a fantasy, a bit cartoony, and low poly", "Keep her the same size and using the same
  skeleton", "Start doing the same thing for all of the characters"): `<look>_lowpoly`, one for every look, drawn for everybody at
  once by the Developer page's Character models (`Settings.MODELS`, `model_of`; the low-poly ones are the default since #527,
  and a settings file from before gets them once; a release has only these, #546). A script each,
  `tools/skaters/make_<look>_lowpoly.py`, body and stick, from the parts in `lowpoly_people.py` (`Person`: legs, boots, arms,
  hands, face, hair, hood, cape, skirt, plate, fitted to any skeleton; `Stick`) on `lowpoly_kit.py` (`Low`: flat facets, one
  colour a facet). The body goes on the original's own armature, 2,500 to 6,000 triangles. `$BLENDER -b --factory-startup --python
  tools/skaters/make_<look>_lowpoly.py`; `lowpoly_look.py -- <look> <out.jpg> [--stick]` beside the original; `build_all.py
  <look>_lowpoly` (it takes its original's height, arm scale and so on; `LOW_SET` for exceptions, `LOW_STICK` for a shared stick);
  `lowpoly_pose.py -- <look> <out.jpg>` in its clips and both team colours. The uniform is modelled BLUE for both factions and
  nothing else is (`team_shade.py` LOW); a stick's team colour is `TEAM`. A new class: its low-poly model too, or `flow_check`
  says it is missing. In a `scene_shot` picture give falls a sheet of their own: a cell far from the middle is outside the
  boards, and the ragdoll leaves it.
  The low-poly goalies' gear is `tools/skaters/lowpoly_gear.py` (#570): `goalie_gear.py`'s pieces at the same sizes and places,
  in flat facets and the bodies' colours (`fb_gear`), the bands the team's (`fb_team`); `build_skater.py` takes it for every
  `_lowpoly` goalie. `Person.legs(under=)` colours and narrows the part of a bare thigh a kilt covers (the Realm Barbarian): a
  bent leg that still comes through the cloth then shows no skin.
- **The Dragon-Knights' tails** (#457): `TAIL` in `build_all.py`, `tools/skaters/dragon_tail.py`. The build gives the tail
  three bones (`fb_tail1` to `fb_tail3`, under the hips), models the Realm's new one and bakes the swing into every clip;
  read its `TAILFIT` line (how deep, cm, the tail still is in the ice, the legs or the cape, clip by clip); the
  skater check's `TAIL` lines measure the same on the built model, the cape's cloth included. Both looks
  are built `--classic`, like every look but the Monk: their skating clips are the ones from before his real skating.
- **The Dragon-Knight's fire** (#439): `python tools/make_fire_flipbook.py` (free, background Blender, about 15 min:
  Mantaflow burns one ball of fuel, Cycles renders its flame, smoke and heat each frame into `build/fire_frames/`;
  `--pack-only` re-packs those for free) writes `assets/fx/fire_puff.png` (1024 px, 8 x 8 frames of the flame),
  `smoke_puff.png` (512 px, its smoke) and `scorch.png` (the burnt-ice mark); `--import` after. They are drawn by
  `scripts/view/dragon_fire.gd` (puffs played through the flipbook; numbers at its top). Pictures:
  `match_shot.gd --moment=breath|fireshot|trail` and render `<moment>_fire.json` (the fire's quads face that camera).
  The flames on a scorched skater's legs (#456) are `DragonFire.burn`; its sizzle is free synth:
  `python tools/synth_sizzle.py`, then `python tools/make_sfx.py --set=sizzle:1,2,3,4`.
- **More takes of a sound** (#484): `python tools/synth_takes.py [--only=shot,pass]` makes two more of every set's file for the
  sounds in its `KNOCKS` (the same list as `Audio.MORE`) in `assets/audio/sfx/more/`, free, numpy; `make_sfx.py` runs it by
  itself for each sound whose sets it writes. The magic wall's chime: `python tools/synth_ward.py`, then
  `python tools/make_sfx.py --set=ward_chime:1,2,3,4`. `python tools/sfx_check.py` measures them all.
- **The magic walls' runes** (#484): `python tools/rink/make_ward_runes.py [--sheet=<png>]`; pictures with `ward_shot.py`
  (`docs/rink/README.md`, "The magic walls").
- **A modelled stick** (#27): concept art with `python tools/make_image.py` (Gemini, paid; three options to pick
  from in `docs/concept/`), then Meshy image-to-3D of the pick (smart topology, about 15 credits) saved in
  `assets/sticks/` (Godot ignores the folder), then name it for the look in `STICK_MODELS` in
  `tools/skaters/build_all.py` and rebuild the look. The build stands it on the `fb_stick` bone by itself: the top
  hand on the hilt's grip, the hockey blade bent to lie flat at that body's lie and sized to touch the ice where the
  built stick's heel does (its `STICKMODEL` line says how). The model must stand on its blade, Z up, with the blade
  bending toward +X, as Meshy makes it from a picture of the stick leaning across the frame. Both Barbarians carry
  the war-cleaver (`war_cleaver_meshy.glb`; the orc warlord since #325, Sean: "Barbarian on greenskins should have barbarian weapon"), the Rangers their bow-sticks (#122),
  the Paladins their hammer-sticks (#123), the Sorcerers their staff-sticks (#126), the Druids theirs (#141), the Clerics
  theirs (#175), the Rogues theirs (#174), the Monks theirs (#173), each a row in `tools/skaters/prep_stick.py` (#406;
  one script for every Meshy stick: a new one is one row, see `docs/skaters/README.md`, "Modelled sticks");
  the other skaters keep the built wooden stick with team-coloured tape. Cut a Meshy model's 2K texture to 1024 px
  (`shrink_glb_texture.py`) before committing it: the build keeps no more (`--tex 1024`) and the repo is public.
- **Pictures of a hit** (#445): `$GODOT --headless --path . --script res://tools/skaters/hit_shot.gd -- <out_dir> --name=yeet
  --by=heavy --on=light --cells=front:7.3@0.1,front:7.3@0.4` plays a real check a cell (from where, the run in m/s, seconds
  after it lands); then `render_shot.py` on the .glb and .json.
- **Pictures of a real match moment**: `$GODOT --headless --path . --script res://tools/match_shot.gd -- <out_dir>
  --moment=carry|shot|faceoff|swing|burst|pin|stick|replay|goalcam|cut|roam|goalie|penguin [--seed=N] [--hand=left|right]` (`--hand`: team 0 shoots that side, the
  camera over that shoulder; faceoff: an end-zone line-up, add `--max=180`; cut: team 1's goalie out cutting the
  angle on a carrier, #105, with `cut.json` (side on) and `cut_top.json` (from above); roam: team 1's goalie out of
  its net reaching a loose puck, #106, with `roam.json` and `roam_top.json`; swing: a head
  coming off, with a close side camera `swing.json`; burst: a staged body check that explodes a Rogue, #75, with
  `burst.json`; blast: the barbarian's charged shot, #160, `--at=charge|hit --tier=explode|down`, with `blast.json`; pin: one that pins a Rogue to the boards, #76, with `pin.json`; stick: a stick check that knocks a
  Rogue's puck loose, #77, with `stick.json`; replay: a goal's replay at `--at` seconds from the goal, #89, with
  `replay.json`; goalcam: the goal camera on the scorer `--after` s into the pause, #434, with `goalcam.json`; goalie: a person in team 0's goal, `player.json` the goalie camera, #103; tracks: the skate tracks, #184,
  after a team 0 hockey stop, with `tracks.json` and `tracks_top.json`) exports the scene and three cameras; then
  `$BLENDER -b --factory-startup --python tools/rink/render_shot.py -- <out_dir>/match.glb <out_dir>/player.json
  player.png <out_dir>/end.json end.png`. Look at the PNGs. It also writes `net.json` / `own_net.json`: close-ups of
  each net and its goalie. Rink-only pictures: `python tools/rink/render_all.py`. Both take `--arena=tavern` for the
  tavern (its pictures: `docs/rink/tavern_*.png`) and `--arena=elven` for the elven galleries (`docs/rink/elven_*.png`).
- **Judging a change to the lights** (#472): Blender's lamps and tone curve are not Godot's, so `render_shot.py` can't say
  how a light will look. `$BLENDER -b --factory-startup --python tools/rink/light_gbuffer.py -- <out_dir>/match.glb
  <dir> <out_dir>/player.json ...` draws what the lights fall on, then `python tools/rink/light_shot.py <dir> player
  out.png --stats` lights it with Godot's own sums and measures the puck, the skaters and the ice; `--set=sun=1.8` tries
  a change in seconds. `docs/rink/README.md`, "Lighting".
- **The castle's crowd and the fans in team colours** (#483): `python tools/rink/fan_assets.py [--crowd]
  [--fans[=human_m,orc_m]] [--preview=<folder>]` (background Blender, nothing from outside the repo): characters from
  `assets/characters` with their cloth dyed blue or orange (`tools/skaters/team_shade.py`'s way), a scarf or a hand
  banner, drawn flat in five poses on `assets/rink/fans/crowd.png` (`crowd_sheet.py`, `render_crowd.py`), and ten of
  them made lean (`build_patron.py --fan=`, 2400 triangles) with the clips roar, slump and bang. The poses are IK,
  `fan_pose.py`. Then `--import` and the rink check (its castle crowd, moods and glass lines). A picture tool shows the
  crowd's mood of the moment by `RinkView.bake_crowd()` before it exports.
- **The goalies' waterskin** (#533): `$BLENDER -b --factory-startup --python tools/rink/waterskin.py -- assets/rink/waterskin.glb`
  (`--look <png>` for a picture of it), then `--import`. Flat facets, a vertex colour each (#570), no texture.
- **The arenas' own characters** (#487): `python tools/rink/cast_assets.py [--props] [--drummer] [--maid] [--bearer]` (background
  Blender, nothing from outside the repo) into `assets/rink/cast/`: the drum, mallet, lantern staff and dragon are modelled
  by `cast_props.py`, the bodies come from `assets/characters` through `build_patron.py --cast=`, their clips from
  `cast_pose.py`. Then `--import` and the rink check. The drum's sound: `python tools/synth_drum.py`, then
  `python tools/make_sfx.py --set=war_drum:1,2,3,4`.
- **The tavern's assets** (#51): `python tools/rink/tavern_assets.py [--props] [--patrons[=maid,bard]] [--crowd]`
  (background Blender; finds Spoken Realms through `--sr=` or `SPOKEN_REALMS`, else beside the repo): Spoken Realms
  props and the five Meshy ones in `assets/rink/tavern/src/` copied with smaller textures and decimated
  (`slim_prop.py`); 22 Spoken Realms characters made lean as patrons (`build_patron.py`: 3000 triangles, 512 px, eight
  clips; the maids' tray and the bard's lute are Meshy props skinned to a hand or the chest, with clips baked by IK);
  the crowd sheet (`crowd_sheet.py`). Then `--import` and the rink check, which checks every arena (the tavern keeps
  the player camera's aisle round the boards clear, 30-50 animated patrons).
- **The elven arena's assets** (#203): `python tools/rink/elven_assets.py [--props] [--patrons[=elf_m,ranger]]
  [--crowd]` (background Blender, nothing from Spoken Realms): the eight Meshy props in `assets/rink/elven/src/`
  (textures already 1024 px) copied with smaller textures and the many-placed ones decimated; five elves from
  `assets/characters` made lean (`build_patron.py --lantern=`: the hanging lantern's model held out in a "lantern" clip,
  the owner: "no hand held lantern" model bought); the crowd sheet (`crowd_sheet.py`, half of
  them lantern bearers). The textures: `python tools/rink/make_rink_textures.py --only=elven_sky,elven_stone,elven_grass,
  elven_water,elven_fall,elven_glow`. Then `--import` and the rink check (its `elven` lines: the aisle, 30-50 animated
  elves, the stream under the boards, the broadcast camera's room).
- **Pictures of the menus and the HUD**: `$GODOT --headless --path . --script res://tools/ui_shot.gd -- <out_dir>
  [--size=1920x1080,1280x720] [--only=practice_hud]` (the cooldown icons, #165: `cd1`, `cd1_ready`, `cd2`, `cd4`,
  `cd_practice`, `cd_puck`; `--icons` also writes the sheet of every symbol, `icons.json`, drawn as `icons.png`) dumps each screen's layout (and lists text off the screen or on
  other text); `--stage [--arena=elven]` also writes the join screen's (or the compendium's, #284) 3D, `<scene>_stage.glb` and a camera a size, `<scene>_<size>_stage.json`
  (render them with `tools/rink/render_shot.py` to `<scene>_<size>_stage.png` and the next step puts the planks over it, #251);
  `python tools/ui_shot.py <out_dir>` draws them as PNGs (needs Pillow). UI pictures live in `docs/ui`.
- **The game for friends** (#350): the link to share is https://munkeemann.github.io/fantasy-hockey/play/ . A merge to
  master that changes the game becomes a release by itself (`.github/workflows/release.yml`: tests, builds, tries the
  installer, publishes `build-<N>`), and everybody's game then offers UPDATE. So master is what friends play: merge only
  what's checked. Nothing to upload by hand. An installer fix alone publishes nothing: `gh workflow run release.yml`, which is
  also how to try a failed one again. **When a change is something players notice, put a line `For players: <what's new, in
  their words>` in its commit message** (one line a thing; what the screen shows, no ticket talk): only those lines become
  "What's new" on the release and the page. What friends read (the page, the installer, the game's update words) never
  says GitHub, zip or build where it can be helped, and never claims more than is so: the installer isn't signed and
  Windows says so. Master's builds carry the match logs' webhook (#399) from the secret `FROSTBREAK_LOG_WEBHOOK`
  (Settings, Secrets and variables, Actions), written into the git-ignored `log_hook.txt`; without it they ask nobody
  and send nothing. Never commit, print or log the URL.
- **A Windows build here**: `python tools/build_win.py` (with `GODOT` set) writes `build/` (ignored by git):
  `build/frostbreak/`, `Frostbreak-windows-build-<N>.zip` and `frostbreak-build.json`. N is the commit count, baked in
  with the rules' fingerprint as `build_stamp.txt`; privacy checks run on every build. Test exported builds headless
  with a user arg, e.g. `Frostbreak.exe --headless -- --update-check`. `docs/DESIGN.md`, "Releases and updates".
- **Steam Deck build** (#237, as Slampipe's): `python tools/build_deck.py` writes `build/frostbreak-deck/` and
  `Frostbreak-steamdeck-build-<N>.tar.gz`, and adds it to `frostbreak-build.json`; the release workflow builds it too. Installing on the Deck: its README (`tools/build_readme_deck.txt`).
  Its pictures and name in Steam (#492): `docs/play/deck/` (`on-steam.sh`, run once on the Deck), made by `tools/deck/make_art.py`.
  On the Deck UPDATE installs and then asks to quit (QUIT TO FINISH): the game is started again from Steam. Try the
  Linux build headless in WSL (`./Frostbreak.x86_64 --headless -- --update-check`). `docs/DESIGN.md`, "Releases and
  updates".
- **The build for Steam** (#559): `python tools/build_win.py --steam` and `python tools/build_deck.py --steam` write
  `build/frostbreak-steam/` and `build/frostbreak-deck-steam/`, the folders to hand to Steam, with our own updater off. No zip and no
  `frostbreak-build.json`: never put one on a release. What is still to do before one can go up: `docs/DESIGN.md`, "The Steam build".
- **Music and sound effects** (ElevenLabs, paid; tools adapted from Slampipe's): the Frostbreak Theme, the default
  (#250, the owner's own track: kept whole, "whole" in `make_music.py`'s TRACKS, looping back to
  `Audio.MUSIC_LOOP_AT`), and four soundtrack options
  (`tools/make_music.py` writes the raw track, `tools/loop_music.py` cuts the seamless loop the game plays) and four
  takes of every sound (`tools/make_sfx.py`), one per "sound set". The referee's whistle (#107) is free: `python
  tools/synth_whistle.py` synthesises its four raw takes, then `python tools/make_sfx.py --set=whistle:1,2,3,4`. In the game, Settings has Music 1-5, Sound set 1-4
  and the two volumes; `scripts/audio.gd` plays everything from the match's events. `docs/sound_board.html` (open it
  straight from the repo) plays the five tracks and every sound's four sets side by side. Free changes:
  `python tools/make_sfx.py --set=shot:3,1,2,4` (which take plays as which set), `--prep` (re-level). Paid:
  `--retake=shot:2` (a new take in set 2's place), `--more=...`. Raw takes and raw music stay in `src/` folders so
  re-cutting is free. Check with `tools/sound_check.gd` and `python tools/sfx_check.py`.
  Then always `python tools/fit_sfx.py` (#570; also after `synth_takes.py`), and `--import`: it cuts a quiet lead-in so the
  blow comes at the file's start, lifts the middle of a catch and a save that the Deck's small speakers would lose, and
  levels further takes to their set's own. Only the files the game plays change, never `src/`; `src/fitted.json` notes what is done.
  The mix as it plays (#570): `tools/mix_check.gd -- --check --out=PATH` records every bus while bots play (silent, real
  time), and `python tools/mix_check.py PATH` says how loud it is, what the limiter does and how far speech stands over the rest. Aims:
  about -16 LUFS at the default volumes, true peak under -1 dBTP (`Audio.CEILING_DB`), speech over the music and the effects
  (`Audio.TALK_DB` dips the crowd, its cheers and the music). A voice line more than 3 dB off the others goes in `Audio.VOICE_TRIM`.
  Cues for clarity (#394, `Audio.CUES`): short layers of sounds the game has, heard only for this PC's own people's
  moments (puck lost, pass picked off, Y ready, Y denied, an armed shot fizzled, beaten by a deke); `Audio.cue(name, id)`.
- **The skaters' voices** (#246, the owner: "make voices for each class. things like scoring a goal, taking a hit,
  stealing a puck, etc."; ElevenLabs text-to-speech, paid, about 6 credits a line): who speaks for each body and every
  word is `tools/voice_lines.json` (edit it there; [tags] say how, unspoken); `python tools/make_voices.py --dry`, then
  `--only=realm_monk[:goal]` makes what has no take or new words, `--retake=<line>` another take. Free: `--swap=<line>:<take>`,
  `--drop=<line>`, `--prep`. It writes `assets/audio/voices/<look>_<moment>_<n>.ogg` and `voices.json` (what there is, for
  the game and the design page); raw takes in its `src/`. `--stt` reads them back with speech-to-text (cheap) and lists
  garbled ones. Needs `BLENDER` (it encodes). In the game `scripts/voices.gd` speaks them from the match's events: one
  voice at a time, chances, priorities and rests at its top (`MOMENTS`, `REST`); Settings' Voices volume, 0 off. A new
  class: a `cast` entry per body, then `--import`; sound_check asks for every class's. The Sniper and the Dangler have
  none (they are being hidden). `docs/DESIGN.md`, "What the skaters say".
- **The announcer packs** (#428): every piece each pack says is `tools/announcer_lines.json` (the Elvish with its
  English in `means`); the same tool with `--lines=announcer` (`--dry` first, `--only=english[:scores]`, `--retake=`,
  `--prep` ...) writes `assets/audio/announcer/<pack>_<piece>_1.ogg` and `announcer.json`. `scripts/announcer.gd`
  strings the pieces into calls; a new class or body needs a `who_` piece there (`CLASS_PIECE`, `BODY_PIECE`) and in
  every pack (sound_check asks). `docs/DESIGN.md`, "The announcer".
- **Balance, the suite** (#243): every class in every part of the game, each ability on against off, and 3v3 matches with a
  fitted ranking: `tools/balance_suite.py`, the drills in `tools/balance/` (contract: `kit.gd`), report and saved numbers in
  `docs/balance/`. Which command after which change: `docs/balance/README.md`.
- **Balance**: change numbers in `scripts/sim/` (class table `Skater.ROLES`, constants at the top of `match.gd`,
  `goalie.gd`, `bot.gd`), then run selfplay with a few seeds and compare with the newest numbers in `docs/history.md`. To see whether a
  class is stronger rather than just different (#78, the owner: "we want to make sure there's similar balance and the
  difference is playstyle rather than strength"), run `tools/balance_check.gd`. It plays the single-class teams against
  each other (HHH v MMM, HHH v LLL, MMM v LLL; H Barbarian, M Sniper, L Dangler: the last two hidden since #242, kept
  here as the plain medium and light), their one-of-each line-up (HML) against each, and
  every two-of-one-plus-one line-up (HHM ... LLM) against HML. Each pairing is played from both ends and with
  the factions both ways (until #254 only the Realm's Barbarian had the swing; now both do, and the factions are
  looks only). It prints the strength per match-up (wins, win share and goal difference with 95% intervals;
  LOPSIDED when the win-share interval lies wholly outside 40-60% or the goal-difference interval wholly beyond 1 goal
  a game, "leans" when an interval only misses 50% or 0), the style per class, the swing's edge and a `VERDICT` line,
  and writes `build/balance/*.json`. `--only=HHH,MMM` runs one match-up; also `--games=N`, `--seed=N`,
  `--factions=greenskins` or `realm`. The Ranger (#115, R): `RANGER`, four more
  match-ups in the default set (RRR v HHH, MMM, LLL, and HRL v HML: the Ranger in the Sniper's place), alone with
  `--set=ranger`; the style table has Ranger and Rogue columns (G in a line-up: today's usual one is HRG).
  Its 13 Dec `--quick` baseline (seed 1) is in `docs/history.md`, "Class balance".
- **Friends' logs from Discord** (#425, the owner: "yeah do step 3"): the game posts friends' match logs into the
  #logs channel by webhook (#399), which can only write. A read-only bot reads them back:
  `python tools/fetch_logs.py` downloads new `.jsonl.gz` attachments into `frostbreak-logs` in the home folder
  (`--dir=` for another), skipping ones already there; `--report` runs `session_report.py` on the new ones,
  `--all --report` on the whole folder. Setup, once per PC:
  1. discord.com/developers/applications: New Application, then Bot: Reset Token and copy it. Leave Public Bot off.
     Turn on Message Content Intent (Privileged Gateway Intents): without it Discord blanks the messages' attachments.
  2. OAuth2, URL Generator: scope `bot`, permissions View Channels and Read Message History only. Open the link,
     add the bot to the server. In #logs' permissions, make sure the bot (or its role) can see the channel; take
     View Channels away from it on the other channels if wanted.
  3. Discord, Settings, Advanced: Developer Mode on; right-click #logs, Copy Channel ID.
  4. In PowerShell, as the owner (the token is a secret: never in the repo, a chat or a log):
     `setx FROSTBREAK_DISCORD_TOKEN "<token>"` and `setx FROSTBREAK_LOGS_CHANNEL "<channel id>"`, then open a new
     terminal (and restart Claude Code) so they are seen.
  **A second person** (Sean, or anyone with the repo) makes a bot of their own, so nobody's token is passed on:
  1. Step 1 above, on their own Discord account. In the application's Installation page set Install Link to None.
  2. Adding the bot takes Manage Server on the Discord server. With it, do step 2 yourself. Without it: turn Public Bot
     on, copy the application's ID (General Information) into
     `https://discord.com/oauth2/authorize?client_id=<application id>&scope=bot&permissions=66560` (View Channels and
     Read Message History, nothing else) and send that link to the owner, who opens it and picks the server. Then turn
     Public Bot off again. The link and the application's ID aren't secrets; the token is.
  3. The owner checks the new bot can see #logs (step 2 above).
  4. Steps 3 and 4 above on their own PC, typed by the person, not by Claude: the token never goes into a chat with
     Claude either.
  5. Claude checks it with `python tools/fetch_logs.py`: "N new, N in the folder" is working; otherwise it says what is
     wrong (401 the token, 403 the bot can't see the channel, 404 the channel's ID). Messages found but always 0 files
     means Message Content Intent is off.
  The logs are friends' matches, sent with their yes: keep them on the PC, never in the repo or a ticket.
