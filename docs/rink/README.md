# The rink and the arena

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
- **Boards**: oak planks on Rink's outline (board_sd = 0) up to BOARD_H, a dark wooden cap; kick plates in the
  defending team's colour (blue in the -z half, orange in the +z half, changing at the centre line).
- **Glass** 2 cm behind the boards' face up to GLASS_H, iron posts every ~2.4 m, a slim iron rail along the top (it
  shows where the puck can leave).
- **Nets**: red posts and crossbar, centres exactly at `Rink.posts()` and NET_H, radius POST_R; the white frame and
  the netting fill `Rink.net_box()` (sides, back, top), so everything solid in the sim is drawn.
- **Arena**: flagstone walkway, a bowl of 10 stone rows with a painted crowd on each (aisles up the bowl), braziers on
  the parapet (Spoken Realms `prop_brazier`, with fire cards), the fortress wall with merlons and 18 team banners
  (blue at -z, orange at +z), four corner towers (`bld_tower`), the keep behind -z (`bld_keep`, blue roofs) and the
  gatehouse behind +z (`bld_gatehouse`, orange roofs), a dusk sky with stylised peaks.
- **Lights**: one high key light (only the boards and the nets cast shadows from the arena), four warm omni lights by
  the corner braziers, ambient; flames are emission. A WorldEnvironment (sky, fog, filmic, glow) is part of build().
- **Puck**: drawn 1.6x real size (6 cm radius, 4 cm thick: a true puck is 2-3 pixels from centre ice), its bottom on
  the ice; the crest pressed into both faces so the spin shows; a soft shadow blob straight under it that widens and
  fades as it rises (the body casts no shadow of its own, so there's exactly one); a faint dark streak behind it from
  9 m/s, full at 24 m/s.

Cost: 19 mesh nodes (about 20 draws), ~122k triangles (the 13 braziers are 54k of them: the first thing to cut if the
Deck needs it), 16 materials, 5 lights; build() takes ~0.35 s.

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
