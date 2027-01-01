# The rink and the arenas

Three arenas round the same rink: the castle (below, the first), the tavern (#51, further down) and the elven
galleries (#203, last). Settings' Arena row and the join screen's ARENA button cycle them; online the host's is played.
The elven arena's three concept looks and Meshy estimate (#197) are in `docs/rink/elven_arena_plan.md`.

## Concept (12 Dec 2026)

Three directions from Gemini (`spoken-realms/tools/make_image.py`, `docs/rink/concepts/`):

| | |
|---|---|
| `a_fortress_courtyard.jpg` | **Picked.** A frozen courtyard inside a mountain fortress at dusk: a bowl of stone stands, braziers, blue and orange banners on the walls, towers, snowy peaks over the battlements. |
| `b_dwarven_ice_hall.jpg` | A dwarven ice hall under the mountain: carved pillars, chandeliers, rune-lit stands. |
| `c_northern_lights_lake.jpg` | A frozen lake in a pine forest under northern lights, timber grandstands. |

Why the courtyard: it reads as an *arena* from every camera (stands all round, the team colours on the walls at each
end), it keeps the ice the brightest, cleanest thing in the picture (stone and dusk round it, warm fire as accents), it
gives each end its own landmark (so you know which way you're attacking), and it's cheap to build: stepped stone,
flat banners, emission flames and a painted sky. The hall was a close second (the cleanest ice of the three) but its
ceiling closes the world in and its pillars would cut across the side views. `crest_src.jpg` is a fourth Gemini
picture, the Frostbreak crest (centre ice, the banners, the puck).

## What's built (`scripts/view/rink_view.gd`, `scripts/view/puck_view.gd`)

- **Ice**: one rounded rectangle at y = 0 with `assets/rink/ice.jpg` (2048 x 4096, painted by
  `tools/rink/make_rink_textures.py` from `scripts/sim/rink.gd`'s constants): red centre line, blue lines, goal lines,
  blue creases, faceoff circles with hash and L marks (NHL style, #56), solid red faceoff dots, goalie trapezoids, the crest at centre ice
  (turned to read from the broadcast side, -x). Fine scratches up close through a tiling detail texture.
- **Ice looks (#185; the numbers are Claude's)**: Settings' Ice row (Classic, the above and the default; Polished; Worn;
  Frozen lake; applied at once by `RinkView.set_ice`, online the host's) or `--ice=classic|polished|worn|lake` for one
  run (the game and `tools/match_shot.gd` alike).
  The three others are `assets/rink/ice.gdshader` with `RinkView.ICE_LOOKS`' settings over `ice_marks.png` (the
  markings alone, painted last so they stay crisp), `ice_layers.png` (scratches, cracks, bubbles, cloud; tiling) and
  `ice_snow.png` (snow along the boards and in the creases): five texture reads, no screen-space effects (Steam Deck).
  1 polished: glossy clear coat, the boards and kick plates faintly mirrored (a ray against the rink's box, not SSR),
  fine scuffs. 2 worn: dense white skate cuts, snow at the boards and creases, matte. 3 lake: deep blue-green water
  under a clear layer, cracks and bubbles in it (parallax by the eye ray), snow at the boards, the lines on top.
  Pictures: glTF can't carry the shader, so `tools/rink/render_shot.py` swaps in `tools/rink/ice_bake.py` (the
  shader's twin in numpy, worked out per camera); the lighting and the sky's sheen are Blender's.
- **Boards**: oak planks on Rink's outline (board_sd = 0) up to BOARD_H, a dark wooden cap; kick plates in the
  defending team's colour (blue in the -z half, orange in the +z half, changing at the centre line).
- **Glass** 2 cm behind the boards' face up to GLASS_H, iron posts every ~2.4 m, a slim iron rail along the top (it
  shows where the puck can leave).
- **Nets**: red posts and crossbar, centres exactly at `Rink.posts()` and NET_H, radius POST_R; the white frame and
  the netting fill `Rink.net_box()` (sides, back, top), so everything solid in the sim is drawn.
- **Arena**: flagstone walkway, a bowl of 10 stone rows with a crowd on each (aisles up the bowl; "The crowd" below), braziers on
  the parapet (Spoken Realms `prop_brazier`, with fire cards), the fortress wall with merlons and 18 team banners
  (blue at -z, orange at +z), four corner towers (`bld_tower`), the keep behind -z (`bld_keep`, blue roofs) and the
  gatehouse behind +z (`bld_gatehouse`, orange roofs), a dusk sky with stylised peaks.
- **Lights**: one high key light (only the boards and the nets cast shadows from the arena), four warm omni lights by
  the corner braziers, ambient; flames are emission. A WorldEnvironment (sky, fog, filmic, glow) is part of build().
  The skater fill (#327, #472): two soft directional lights, a warm side and a weaker cool side, that light only the
  skaters (`RinkView.skater_fill`, `SkaterView.LIGHT_LAYER`); every arena adds them in its own colours. See
  `docs/DESIGN.md`, "The skater fill". How the whole picture is lit, and what it costs: "Lighting" below.
- **Puck**: drawn 1.6x real size (6 cm radius, 4 cm thick: a true puck is 2-3 pixels from centre ice), its bottom on
  the ice; the crest pressed into both faces so the spin shows; a soft shadow blob straight under it that widens and
  fades as it rises (the body casts no shadow of its own, so there's exactly one); a faint dark streak behind it from
  9 m/s, full at 24 m/s.

Cost: 19 mesh nodes (about 20 draws), ~122k triangles (the 13 braziers are 54k of them: the first thing to cut if the
Deck needs it), 16 materials, 5 lights; build() takes ~0.35 s.

## The magic walls over the glass (#484, `scripts/view/ward_wall.gd`)

The puck comes back off the boards' line at any height; over the glass (3.4 m) nothing showed it. `WardWall` stands there: a
faint row of runes along the top rail, a ring of them from the spot a puck hits, a faint glow near a puck up there. Game puts
it up as a child of the arena and feeds it the match's events; `build()` leaves it out, so the picture exports don't have it.

- **An arena's look**: `RinkView.ward_look()` names a row of `WardWall.LOOKS` (colours, how many gaps, how bright at rest) and its
  picture `assets/rink/ward_<look>.png` (16 shapes; red the strokes, green their glow), drawn by
  `python tools/rink/make_ward_runes.py`: chiselled frost-blue runes in the castle, amber chalk marks in the tavern (a tally, a
  tankard, a horseshoe, a six-petal flower), silver leaf script on one running stem for the elves.
- **The shader** (`assets/rink/ward_wall.gdshader`): only adds light; the side between the camera and the ice keeps 30% of it,
  worked out from the camera drawing it (so in split screen each picture has its own); nothing within 1.2 m of the camera;
  a hole round the puck when it is behind the wall.
- **Cost**: one draw, 176 triangles. At rest it covers a strip 0.45 m high; its top edge goes up only beside a hit or
  the puck. Not measured on a Steam Deck.
- **Pictures**: glTF can't carry the shader, so `python tools/rink/ward_shot.py <gbuffer dir> <cam> <out.png> --look=
  [--hit=x,y,z,speed,age] [--puck=x,y,z,glow]` works out the same sums and adds them to a `light_shot.py` picture. Change the
  shader and it together.

![The castle's wall a quarter of a second after a hard shot hit it](ward_castle.jpg)
![The tavern's](ward_tavern.jpg)
![The elves'](ward_elven.jpg)

## Lighting (#472)

One idea for every arena: the ice is the brightest thing in the picture and everything round it steps back, each arena in
its own colour (castle: warm sun, blue dusk, fire; tavern: lantern light on ice that stays white; elven: moon and lanterns).

| what | where | what it costs |
|---|---|---|
| **The light pool**: the ice falls off from a bright middle to the boards and the ends, a warm patch by each fire | `RinkView._pool` into the ice's vertex colours; `_pool_edge`, `_pool_warm`, `_pool_r`, `_pool_fires` per arena; `pool_amt` per ice look (0.3 on the dark lake, or the puck is lost there) | nothing to draw (1,856 more triangles in the ice) |
| **The key light stops at the ice**: the castle's stands and the elven galleries lie in shade | `SHADE_LAYER`, the key's `light_cull_mask` | a little less than before |
| **Firelight on the castle's stands and crowd** | baked in their vertex colours, `_firelit`, `FIRE_*`, `BACK_ROWS` | nothing to draw; shorter pieces of stone |
| **Sky, wall and towers down** | `SKY_ENERGY`, `WALL_STONE`, `TOWER_TINT` | nothing |
| **A lit and a shadow side on the skaters** (evened out in #517, below) | `RinkView.skater_fill`, `FILL_*` | nothing: the same two lights without shadows |
| **A thin light along a skater's outline** | `SkaterLight.edge`: `AMOUNT`, `POWER` (lower spreads over faces and turns skin blue), `TEAM` | one more unlit draw of each body: 8 in a match |
| **A soft dark patch under a skater** | `SkaterLight.foot_shade` | one small see-through square each: 8 |
| **Halos round the tavern's lanterns** | `TavernView._halos` | one draw |
| **Film curve and glow**: white at 5 (6), glow from 1.4 so the fires glow and the ice does not | `FILMIC_WHITE`, `glow_hdr_threshold` | nothing |
| Moonlight let through the elven boards' shadow, so the puck shows in it | the key's `shadow_opacity` 0.7 | nothing |

Lights before and after: the same, castle 7, tavern and elven 9 (each 1 with shadows, 2 for the skaters only). No new
screen effect. Not measured: the frame rate on a Steam Deck.

Left out: SSAO, SSIL, SSR, automatic exposure and more lamps (each costs every pixel, SSAO hardly showed on this art);
AgX (it crushed the dark kit colours); StandardMaterial's rim (it ignores shadow and distance, so a brazier would light a
whole skater's edge).

Measured with `tools/rink/light_shot.py --stats` on one bot-match moment (lightness L*, 0 to 100; before -> after):

| | castle | tavern | elven |
|---|---|---|---|
| ice, the player's view | 85 -> 86 | 80 -> 86 | 76 -> 84 |
| the ice's darkest 3 m square there | 83 -> 71 | 75 -> 67 | 50 -> 51 |
| puck against the ice round it (player) | 66 -> 68 | 63 -> 65 | 67 -> 72 |
| the skater hardest to tell from behind them (player) | 2.6 -> 7.7 | 1.8 -> 8.3 | 4.1 -> 11.8 |
| skaters' colour, player / close up | 21.7 -> 22.8 / 17.1 -> 16.9 | 24.3 -> 23.9 / 21.2 -> 20.8 | 20.9 -> 22.6 / 15.8 -> 16.3 |
| blue against orange, player / close up | 47 -> 49 / 11 -> 17 | 44 -> 46 / 9 -> 16 | 45 -> 44 / 12 -> 16 |

The price of the pool: right at the boards the ice is darker than it was, so the puck stands out about 12 less there in
the castle (65 -> 52) and 13 less in the tavern (58 -> 46); the frozen lake, the darkest ice, has always given about 23.

To try a change: `docs/manual/pipelines.md`, "Judging a change to the lights". What the pictures can't say: how it holds up
in motion, the game's own shadow edges, and what it costs.

### High lamps, and ice that throws the light back (#517)

Sean, 25 Dec: "I still feel that the characters have too many shadows on them. I think having bright lights high above the
stadium, along with highly light-reflective ice is the key to getting that right."

- **Four great lamps** over the ice in every arena (`RinkView._high_lamps`, `HIGH_*`): candle chandeliers on chains in the
  castle and from the tie beams in the tavern, floating globes in the elven arena. Real lights without shadows; they
  leave the stands dim (`SHADE_LAYER`) and stay as they are in a goal's moment. The key light is down to 1.1 for it.
- **The ice** is glossier (roughness 0.15, was 0.24), so the lamps show in it. The "polished" look was tried as the usual
  ice: it greys it.
- **The skaters**: the fill's two sides come from high up and are equally strong, a third light is the ice's own from
  below (`FILL_ICE`), and no shadow falls on a skater (`SkaterView.lit_by_fill`). Theirs on the ice stays.

Lightness of the player's own skater (player's view, one bot-match moment), darkest twentieth / middle (0 to 100): castle
10 / 28 -> 22 / 45, tavern 12 / 29 -> 23 / 45, elven 8 / 27 -> 20 / 44; the ice about as bright as before. The price: a
skater stands out from the ice by about 26 instead of 36 (it was 8 to 12 at worst before #472). Lights: castle 12,
tavern and elven 14 with the skaters' three (they were 7 and 9). Not measured: the frame rate on a Steam Deck.

### Looked at on a real card (#570)

The first pictures by the graphics card itself (`tools/real_shot.py`) showed what the renders can't:

- **The great lamps burnt white holes in the ice** right beside the player in all three arenas. Roughness 0.22 (was 0.15)
  and `HIGH_SHINE` 0.2 (was 0.4) leave long soft streaks. Dropped: roughness 0.3 (no shine left), larger lamps
  (`light_size`: far bigger holes), the "polished" look (grey), SSR (three to four ms of the card's time for hardly a
  difference).
- **The lamps themselves did not shine**: an unshaded material leaves its emission out, so the elves' globes were grey discs.
  Their colour is now over the glow's threshold (`LAMP_BRIGHT`), with a halo each (`_lamp_halos`).
- **A little contrast and colour** after the film curve (`_grade`), every arena: free, the same pass does it.
- **The castle's mountains** had stairs for edges: `make_rink_textures.py --only=sky` draws them in facets at three times the
  size and shrinks them.

## A goal's moment (#485)

`ArenaMoments` (`scripts/view/arena_moments.gd`) says how much of it shows (`level`: 0 as ever, 1 a goal, 1.5 an overtime
winner) and calls the arena's own `moment(team, level, t)`:

- **Castle**: the braziers' fires leap to about 3 m (`Flares`) and the wall banners ripple, the scoring team's side most.
- **Tavern**: the two hearths and the wall torches leap, the lanterns' glass and halos flare (`LANTERN_MORE`).
- **Elven**: every lantern, its halo and the light it throws turn the scoring team's colour.

All of it is out in the stands; the lamps over the ice go up by `LAMP_MORE` (0.45) at most, and the ice stays the brightest
thing. The nets are cut into small squares and the banners into strips, so both can be laid again while they move
(`ArenaMoments.relay`); `EDGE` keeps the netting on its frame.

Cost: nothing but the finer meshes when nothing happens (rink check's triangles). While it shows: 2 more draws (the flares'
flames and their glow; none in the elven galleries) and one netting and, in the castle, the banners uploaded each frame.

## Pictures (Blender renders of the exported scene, `tools/rink/render_all.py`)

| | |
|---|---|
| `broadcast.jpg` | the side view from a gantry over the -x stands |
| `behind.jpg` | behind and above the -z net, looking up the ice |
| `skater.jpg` | third person at skater height (2.5 m up, 4 m behind centre ice) toward the +z net: team 0's view |
| `skater_back.jpg` | the same toward the -z net: team 1's view (the keep end) |
| `net.jpg` | close to the +z net |
| `puck.jpg` | a puck at rest and a lifted shot in flight (its shadow on the ice below it) |
| `corner.jpg` | from the walkway in a corner: boards, glass, posts, braziers, stands |
| `top.jpg` | straight down over centre ice: the whole rink's markings, boards and stands (#56) |
| `circle.jpg` | straight down over an end-zone faceoff circle: the solid dot, the hash marks and the L marks (#56) |

Not reproduced by the renders (Godot only): the ice's scratch detail texture, glow, additive flames, the flame
flicker, alpha-to-coverage on the netting.

## Tools

- `python tools/rink/make_rink_textures.py [--only=ice,sky,...]`: every texture in `assets/rink/` (seeded: a rerun
  writes the same pictures). Rerun after changing `rink.gd`; `rink_check` notices if you forget.
- `python tools/rink/copy_props.py`: copies the four Spoken Realms models into `assets/rink/props/` with smaller
  textures (512 / 1024).
- `godot --headless --path . --script res://tools/rink/rink_check.gd -- --check`: builds the rink and a puck and
  checks them against Rink (ice, boards, kick plates, glass, posts, crossbar, net box, markings, props, puck).
- `python tools/rink/render_all.py [--cams=...] [--small]`: the pictures above (Godot export + background Blender,
  below-normal priority).
- `python tools/rink/render_all.py --arena=tavern [--small]`: the tavern's pictures, `docs/rink/tavern_<camera>.png`.

## The crowd (#483, 22 Dec 2026)

The owner, on what to polish next: "bringing life to the arena ... fleshing out the crowd and arenas". The numbers are
Claude's.

- **The castle's crowd**: 2294 painted fans, each its own card, on `assets/rink/fans/crowd.png`: 16 of the Realm in blue
  and 16 of the Greenskins in orange, seven folk and a hand-banner bearer to a half mirrored and dimmed at random, in
  five poses (sitting, standing, arms up twice, hands on the head). Blue behind the -z goal, orange behind the +z one,
  mixed over the middle third (`CrowdLife.side_at`); when the factions change ends, so do they. The stands' shade and the
  braziers' firelight are in their vertex colours as in the stone. 13 animated ones stand at the parapet (`FRONT_EACH`).
- **Moods** (`scripts/view/crowd_life.gd`): each side of the crowd has six numbers (arms up, on their feet, hands on
  heads, hop, lean, pace) easing toward a mood: `REST`, `RUSH` and `DREAD` (a rush comes in; ours, theirs), `TENSE` (the
  last minute, a goal in it), `WILD` and `SAD` (a goal, the end), `ROAR` and `WINCE` (a big hit), `GROAN` and `RELIEF`
  (a post, a big save), `QUIET` (practice). The painted fans' shader (`CrowdLife.SHADER`, one for the three arenas)
  gives each its own threshold and pace (UV2: `CrowdLife.mark`), so they never move in step; the animated ones change
  clip and speed by the same numbers, a little late each.
- **At the glass**: 12 animated fans in team colours evenly round every arena's boards (`CrowdLife.GLASS`). A hit within
  1.3 m of the boards has those within 8 m bang on the glass for about 2 s. They stand in the player camera's walkway, so
  their shader (`FAN_SHADER`) thins them out in front of a camera that is outside the boards.
- **Not the sim's**: driven by the match's events and state only, so it is the same online, in a watched match and in a
  replay (which has them come in before the goal and jump after it).

## Characters to spot (#487, 22 Dec 2026)

One or two in every arena with a life of their own (`scripts/view/arena_cast.gd`, `ArenaCast`; the arena's `life.cast`).
The owner on the idea: "i like all of those. go ahead". The places, the paces and the numbers are Claude's.

- **The castle's drummers**: a troll at a war drum on a timber stage in the stands behind each net, both on the same beat,
  for neither side. Mallets on the drum in practice, a slow stroke at rest (not heard: the music plays), 2.2 strokes a
  second on a rush, 1.6 in a close last minute and overtime, 3.4 at a goal (`PLAYS`). The strokes heard are `war_drum`
  (`tools/synth_drum.py`, free), the nearer drum's only, quiet and quieter with distance; none in a replay.
- **The castle's dragon**: dark against the sky, 42 m across, 118 m out and 43 m up, past one end, round the +x side and
  past the other in about 50 s, a few wing beats and a glide. It comes when 20, 90 and 160 s of a match have been played
  and after an overtime winner, at the end the puck went in; never in practice. One mesh; its shader bends the wings.
- **The tavern's barmaids**: one along the rail of each end gallery with a tray of tankards, serving the row behind her at
  four stops. A puck at 7 m/s or more into the glass or the magic wall within 7.5 m of her: she ducks, then looks
  what that was (in practice too). At a goal she stops and watches. No guests on her way (`keep_off_tavern`).
- **The elves' lantern bearers**: two on the flat roof over each end's arcade, against the night sky. (In the upper gallery
  itself, where they were first, arches, hanging lanterns and banners hid them.) At a goal they turn to the ice and
  raise their lanterns, which take the scorer's colour with the arena's own.
- **Feet**: the walks were made to go back evenly under a planted foot (`cast_pose.py`, `steady`), 1.15 m/s at the clip's
  own pace (`ArenaCast.STRIDE`); the rink check measures the slide.
- **Cost**: castle 2 skinned figures and 2 drums (6 draws) and the dragon while it flies; tavern 2 figures, elven 4 and
  their halos, taken off those arenas' own patrons (`MAX_REAL`), so the number of skinned figures is as it was. No shadows.
- **Pictures**: `rink_shot.gd --cast=<rest|rush|goal|duck>[:<s>]` and `--fly=<m>` (the dragon that far along its way).

## The tavern: the Rowdy Alehouse (#51, 13 Dec 2026)

The owner: "Next, let's make a new arena. this is a rink in the middle of a giant tavern with two levels. in the
background are bars, patrons, tables, etc." Of three Gemini concepts (`docs/concept/tavern_1.jpg` to `tavern_3.jpg`,
side by side in `tavern_options.jpg`): "#3 look amazing. estimate meshy cost and proceed if i approve", then on the
estimate: "yes, proceed with the new arena".

`docs/concept/tavern_3.jpg` is the look: a crowded, ramshackle alehouse round the rink, tables pushed up near the
boards with patrons standing on the benches, a bard on a barrel, serving maids with trays of tankards, a bar in each
corner, barrels stacked high, a hearth; an uneven timber gallery packed with cheering patrons; hanging lanterns, warm
smoky light, dark beams overhead; blue banners at the -z end (team 0), orange at +z (team 1).

### What's built (`scripts/view/tavern_view.gd`: `TavernView`, a `RinkView`)

- **The rink** is RinkView's, untouched: ice, boards, kick plates, glass, nets (every size from `Rink`), so the game
  plays the same in both arenas.
- **The hall** (built in code, merged by material): a floor of nailed floorboards (`assets/rink/tavern/floor.jpg`,
  painted by `make_rink_textures.py`'s `tavern_floor`; the same planks, tinted, make the walls and timbers); plank walls on a stone footing with timber posts and
  plates, 48 x 82 m inside (11 m out from the boards all round), 10.5 m to the eaves, 16 m to the ridge; trusses every
  6 m (tie beam, king post, rafters, struts, braces), purlins and a ridge beam; a **gallery** 4.2 m up on three sides
  (the far +x side and both ends, 4.5 m deep) on rough leaning posts with braces, an uneven plank floor, two raised
  steps for the rows behind, a rail (some patrons sit on it), **stairs** up to the end galleries along the near wall;
  **team banners** on the end walls, over the end galleries' rails and along the side walls.
- **The ground floor**: a clear aisle 3.2 m wide round the boards (the player camera's room, as the castle's walkway:
  `rink_check` keeps it clear), then 28 long tables all round with a bench each side, tankards and candles on them,
  patrons standing on the rink-side benches; serving maids with trays between the tables; the bard on a barrel at
  centre ice on the near side, playing his lute; a bar in each corner (counter, kegs, barrels, crates, a barkeep);
  barrel racks stacked against the walls (4.6 m high on the near wall), round tables with chairs under the galleries
  and by the near wall, a big hearth under the far gallery and one on the near wall.
- **Light**: a warm high key light (the only shadows, as in the castle: boards, nets, skaters), six warm omni lights
  (the two hearths, the four bars), warm ambient and fog, glow; hanging iron lanterns (their glass glows, a soft halo round each), torches on
  the gallery posts and walls, candles and the hearth fires as emission (the castle's flicker).
- **Patrons**: 50 animated ones, 12 of them the fans at the glass (Spoken Realms characters, see below): some on the rink-side benches, the
  maids, the bard, the four barkeeps, every eleventh place along the gallery rail and a few sitting on it, each
  looping its clip (cheer, wave, drink, talk ...) from a random point at a slightly different speed, no shadows.
  Behind them 638 painted ones (`assets/rink/tavern/crowd.png`, 16 patrons in five poses): three on
  each other bench, a standing crowd behind the tables all round, three rows on the galleries. How they live:
  "The crowd" above.
- **The broadcast camera** stands outside the near (-x) wall, above the eaves (x -30, 17 m up). The walls and roof are
  one-sided, so from there they vanish and the hall reads as a cutaway; the near gallery is left out so the ground
  floor shows. The roof timbers over the near half would still cross its view, so they are drawn only for a camera
  inside the hall (the "NearTimber" mesh: a shader in the game, each split-screen cell for its own camera; the
  picture tools hide it from a camera outside).

### Assets (`assets/rink/tavern/`, made by `python tools/rink/tavern_assets.py`)

- `props/`: Spoken Realms props (bar counter, barrels, keg, crates, long table, round table, bench, chair, fireplace,
  a tankard) and five bought from Meshy for this arena (#51): a lantern on a chain, a lute, a barrel rack, a tray of
  tankards, a wall torch sconce. Each Meshy one was made from a Gemini reference picture
  (`docs/concept/tavern_<name>.jpg`; the tray's was made twice, the first had a hand in it), image-to-3D with smart
  topology, 15 credits each, 75 in all (619 before, 544 after; no retries needed). Their raw downloads stay in `src/`
  (Godot ignores it). Props placed many times are decimated (`tools/rink/slim_prop.py`: long table 1500 triangles,
  bench 700, chair 800, lantern 1000, barrel rack 2500 ...).
- `patrons/`: 22 Spoken Realms characters made lean by `tools/rink/build_patron.py` (3000 triangles, a 512 px
  texture, the clips cheer, drink, idle, idle_b, interact, sit, talk, wave): humans, dwarves, elves, orcs, a goblin,
  a halfling, a gnome, tieflings, a dragonborn, villagers, a bandit, a guard, a cleric, the innkeeper; two maids
  carrying the Meshy tray (a "tray" clip) and the bard (the merchant in his feathered hat) with the Meshy lute (a
  "lute" clip, strumming). They keep their Spoken Realms sizes (a dwarf comes up to a human's shoulder).
- `crowd.png`: 16 of the patrons drawn flat in five poses by `tools/rink/crowd_sheet.py`.

### Cost

| | castle | tavern |
|---|---|---|
| mesh nodes | 44 (19 static, 25 fans) | 81 (31 static, 50 patrons) |
| draws (mesh surfaces) | 44 | 89 (the maids and the bard have two) |
| skinned meshes | 25 | 50 (24 bones each) |
| triangles | 196k (fans 63k) | 537k (patrons 150k) |
| lights | 1 key + 4 omni | 1 key + 6 omni |
| shadow casters | boards, nets | the same |
| build() | ~0.9 s | ~0.9 s |

The skaters and the puck come on top of both. In Forward+ the opaque draws are drawn twice (depth prepass), and the
key light's two shadow splits draw the boards and nets again. The 50 patrons' animation is the tavern's main CPU cost:
the first thing to trim for the Steam Deck (fewer real patrons, more painted).

### Pictures (`python tools/rink/render_all.py --arena=tavern`, `tools/match_shot.gd -- <out> --arena=tavern`)

| | |
|---|---|
| `tavern_player.png` | the player camera in a bot match (team 0's carrier in the attacking zone) |
| `tavern_game_broadcast.png` | the game's broadcast camera (outside the near wall, 17 m up) at centre ice |
| `tavern_match_broadcast.png` | the broadcast view of the same match moment |
| `tavern_hall.png` | from the -z gallery's near end over its rail: both levels, the far gallery's crowd, the roof |
| `tavern_floor.png` | the ground floor behind the +x tables, along the side: benches, patrons, the gallery above |
| `tavern_skater.png` | third person at centre ice toward the +z end: the orange end gallery |
| `tavern_castle_broadcast.png` | the castle from the same broadcast camera, unchanged |

Not in the renders (Godot only): the crowd's movement (each stands as its mood has it then), the flame flicker, glow, the animation (patrons are posed as their
clip has them at that moment).

## The elven galleries (#203, 14 Dec 2026)

The owner, on the three concepts of #197: "#2 for the pictures looks amazing! i love the river running under the
rink", and on the Meshy estimate: "120, no hand held lantern". `docs/concept/elven_arena_2.jpg` is the look: two tiers
of white arched galleries round both ends and the far corners, packed with elves holding lanterns; the far side opens
onto an avenue of great trees with lantern posts, a stream and an arched footbridge running into the woods; a stream
runs under the rink, with a small fall under the near terrace; a moonlit night sky; blue banners at the -z end (team 0),
orange at +z (team 1).

### What's built (`scripts/view/elven_view.gd`: `ElvenView`, a `RinkView`)

- **The rink** is RinkView's, untouched, as in the tavern.
- **The ground**: pale stone paving (`assets/rink/elven/stone.jpg`, `make_rink_textures.py`'s `elven_stone`) out to the
  galleries' backs and the terrace, lawn (`grass.jpg`) beyond, cut by the stream's channel.
- **The stream** crosses under the rink at centre ice (|z| < 2 m): a channel cut 0.9 m below the near terrace and 0.5 m
  below the far side, dark culverts under the boards on both sides with stone lintels, a fall of 1.6 m into a pool on
  the near side and one from the avenue into the far channel. The water is a scrolling shader in the game
  (`elven_water`, `elven_fall`); the pictures show the plain texture.
- **The galleries**: Meshy gallery bays (two tiers of white arches, 9 m tall) 6.5 m out from the boards round both ends
  and the far side's corners (the far side is open for 13.5 m each side of centre ice: the avenue), Meshy rotundas at
  the four corners and where the far galleries meet the avenue; a balustrade and two hanging lanterns at every bay; in
  code the upper floor, stepped rows behind, a back wall and a roof (built to the bays' measured sizes).
- **The near side** is kept low so the broadcast camera sees across: a terrace with a balustrade 3.6 m out from the
  boards, standing elves behind it, the stream's fall at centre ice.
- **The avenue**: a Meshy archway over the stream where it leaves the far side, pairs of Meshy great trees and lantern
  posts along it, the Meshy footbridge over the stream 32 m out; 34 more trees all round as woods (none on the near
  side behind the broadcast camera).
- **Light**: a moonlit painted sky (`sky.jpg`: night gradient, stars, the moon toward the +z end and two painted
  treelines); a pale silver moon light on the ice alone (#472; the galleries lie in blue shade), the only shadows (boards,
  nets, skaters; let through a little so the puck shows in them), 52 degrees up so the boards'
  shadows stay short; six warm omni lights among the galleries; amber glow cards round every lantern (`glow.png`),
  the lanterns themselves emissive; blue fog.
- **Elves**: 36 animated (`MAX_REAL`; five lean elves, each holding the hanging lantern's model out at head height in
  their "lantern" clip, plus cheer, wave, talk, idle) on the gallery rails, both tiers, and the near terrace, each
  looping from a random point, no shadows. Behind them 618 painted ones (`crowd.png`: 10 elves, half holding
  lanterns, in five poses) filling both tiers and the terrace. 12 more in team colours at the glass; how they all
  live: "The crowd" above.

### Assets (`assets/rink/elven/`, made by `python tools/rink/elven_assets.py`)

- `src/`: the eight Meshy props as downloaded (textures cut to 1024 px; Godot ignores the folder): gallery bay, gallery
  corner (rotunda), balcony balustrade, archway over the stream, arched footbridge, hanging lantern, lantern post, great
  old tree. Each made from a Gemini reference picture (`docs/concept/elven_<name>.jpg`, 8 pictures, the arena concept
  given as the style reference), image-to-3D meshy-t2 with smart topology and texture, 15 credits each: 120 in all
  (134 before, 14 after; no retries).
- `props/`: the same, textures 512-1024 px, the many-placed ones decimated (bay 3500 triangles, balustrade 1200,
  lantern 600, lantern post 1200, tree 3000).
- `patrons/`: elf_m, elf_f (the D&D game's elves), ranger, wizard, rogue (its heroes), made lean by `build_patron.py`
  (3000 triangles, 512 px) with `--lantern=props/hanging_lantern.glb`: the lantern skinned to the right hand, held up
  in every clip.
- `crowd.png` (`crowd_sheet.py`), `sky.jpg`, `stone.jpg`,
  `grass.jpg`, `water.jpg`, `fall.png`, `glow.png` (`make_rink_textures.py --only=elven_...`).

### Cost (rink check's STATS line)

71 mesh nodes, 117 surfaces (46 of them skinned elves, the lantern a second surface on each), 600k triangles, 32
materials, 7 lights (the moon and six warm omni), built in about 0.7 s: about the tavern's (80 nodes, 88 surfaces, 540k
triangles). As in the tavern the animated elves are the main CPU cost, the first thing to trim for the Steam Deck.

### Pictures (`python tools/rink/render_all.py --arena=elven`, `tools/match_shot.gd -- <out> --arena=elven`)

| | |
|---|---|
| `elven_game_broadcast.png` | the game's broadcast camera at centre ice: the far galleries, the avenue, the stream under the near boards |
| `elven_skater.png` | third person at centre ice toward the +z end: the orange end's galleries, the moon |
| `elven_skater_back.png` | the same toward the -z end: the blue end |
| `elven_end.png` | high behind the -z end, up the ice to the far end and the woods |
| `elven_above.png` | high over the near +z corner: the galleries round the end, the avenue, the stream |
| `elven_falls.png` | on the near terrace by the stream: the fall, the elves, the far galleries |
| `elven_avenue.png` | from the far boards up the avenue: the archway, the stream, the trees, the lantern posts |

Not in the renders (Godot only): the water's and falls' movement, the crowd's, glow, the animation.
