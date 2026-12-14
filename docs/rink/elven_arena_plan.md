# The elven arena: concept and Meshy estimate (#197)

The owner: "Elven arena using Rivendell as inspiration. woods, white stone, a river, moonlit sky. concept art first and
then meshy estimate"

**Built (#203, 14 Dec 2026): look 2, the galleries.** The owner: "#2 for the pictures looks amazing! i love the river
running under the rink", and on the estimate: "120, no hand held lantern". What was spent: Meshy 120 credits for the
eight props of look 2's table below (134 before, 14 after; every model usable first time, no retries), and 8 Gemini
reference pictures (`docs/concept/elven_<prop>.jpg`, about $0.09 each). No hand-held lantern model: the elves hold the
hanging lantern's model. What was built, the assets and the pictures: "The elven galleries" in `docs/rink/README.md`.
The rest of this page is the plan as it was written before the build.

This page is the three looks, what each would need, and what it would cost. "Rivendell" was used only as a mood word in the prompts; the looks are our own (no named places,
characters or emblems from the books or films).

## The three looks (`docs/concept/elven_arena_1.jpg` to `_3.jpg`)

Gemini (`tools/make_image.py`, gemini-3.1-flash-image, 16:9, `docs/concept/tavern_3.jpg` given as the style and camera
reference), cut to 1024 px. In every one the rink is the game's usual rink (boards, glass, nets), blue banners at the
-z end and orange at +z.

| | |
|---|---|
| `elven_arena_1.jpg` **The river bend** | A white colonnade of leaf-shaped arches with lattice roofs along the far side and the blue end; a river winds out of the woods round the orange end, with stepped waterfalls, a white footbridge and a small fall by the near corner. Elves watch from a curved white stone terrace and balustrade on the near side. Big old trees, full moon, lanterns on curled brackets. Open and calm. |
| `elven_arena_2.jpg` **The galleries** | Two tiers of white arched galleries round both ends and the far corners, packed with elves holding lanterns; the far side opens onto an avenue of huge trees with a stream, a bridge and lantern posts running into the woods; a stream with falls runs under the near terrace. Reads most like an arena (crowd all round), like the castle's bowl. |
| `elven_arena_3.jpg` **The valley floor** | The rink on a terraced valley floor; behind the far side tall grey-white cliffs with thin waterfalls into a misty river, domed pavilions and spires on the cliffs; white colonnades and a tracery archway at the blue end, columns with orange banners at the other; a few elves on curved stone steps on the near side. The most dramatic backdrop, the fewest people. (The picture leaves a gap in the glass by some steps; the game's rink stays RinkView's whatever the art shows.) |

## What every look shares (no Meshy)

| piece | how | credits |
|---|---|---|
| The rink (ice, boards, glass, nets) | RinkView, untouched, as the tavern does (`ElvenView extends RinkView`) | 0 |
| Moonlit sky dome: deep blue, stars, a big soft moon | painted by `tools/rink/make_rink_textures.py` (a new `elven_sky`, as the castle's `sky.jpg`) | 0 |
| Distant woods and hills | painted into the sky, plus flat tree cards in two depths | 0 |
| Light | a cool silver-blue key light (the "moon", the only shadows: boards, nets, skaters), warm omni lights at a few lantern clusters, blue fog, glow | 0 |
| White stone terraces, steps, paths, retaining walls | built in code like the castle's bowl (curved stepped meshes), a pale stone texture painted by `make_rink_textures.py` | 0 |
| The river | a mesh along a curve in code with a water shader (scrolling normals, moon sheen, foam at the banks); a few texture reads, no screen-space effects (Steam Deck) | 0 |
| Waterfalls | scrolling-texture cards over the stone steps, a foam card and a mist sprite at the foot (the flame cards' trick) | 0 |
| Team banners | the castle's `banner.png` cloth on poles | 0 |
| Elven spectators, animated | `assets/rink/tavern/patrons/elf_m.glb` and `elf_f.glb` already exist (lean, 8 clips: cheer, wave, idle ...); more from `assets/characters` (`hero_ranger`, `body_elf_m/f`, the cleric) through `tools/rink/build_patron.py` | 0 |
| Elven spectators, painted | a new crowd sheet of the elves only (`tools/rink/render_crowd.py`), flipping between two frames as in the tavern | 0 |
| Trees | Spoken Realms' `diorama/leafy_tree.glb`, `hollow_tree.glb`, `reuse/prop_oak.glb`, scaled up with the leaves tinted silver-green (need a look in a render first) | 0 |
| Rocks by the water | Spoken Realms' `reuse/prop_rock.glb`, `diorama/rock_wall.glb`, `diorama/cliff.glb` | 0 |

Spoken Realms also has `meshy/prop_stone_arch.glb`, `prop_lantern_post.glb` and `prop_statue.glb`. They were made for
another place (rough stone, plain iron), so they may not read as elven: render them first; any that fit save 15
credits off the tables below.

## Meshy props per look

Each is Meshy image-to-3D with smart topology (meshy-t2 / t2.5, textured): 15 credits, made from a Gemini reference
picture of the prop alone (about $0.09 each, as #51 did), then shrunk and, where placed many times, decimated
(`copy_props.py`, `slim_prop.py`). Architecture is made as modules repeated in code (one arch bay placed 12 times),
since Meshy makes one object, not a building.

### Look 1, the river bend

| prop | why | credits |
|---|---|---|
| Colonnade bay: two slender columns, a leaf-shaped arch, a lattice roof piece | the long gallery on the far side and the blue end, repeated | 15 |
| Grand tracery archway / small pavilion front | the landmark at the blue end | 15 |
| White stone footbridge with curved rails | over the river at the orange end | 15 |
| Balustrade section, curved rail on short posts | the near terrace's edge and the riverside, repeated | 15 |
| Hanging lantern on a curled bracket | along the colonnade and the terraces | 15 |
| Lantern post, elven | along the paths and the river | 15 |
| Banner column (white column, leaf finial, cross-arm) | holds the team banners at each end | 15 |
| Great old tree (wide roots, silver leaves), optional | a hero tree or two by the corners if the Spoken Realms trees don't read big enough | 15 |
| **Total** | 7 props, 8 with the tree | **105 (120)** |

Rough build time: about 5-6 hours of Claude's work after the yes (props and references 1 h, the hall-equivalent in
code with the river and falls 2.5 h, spectators and crowd sheet 1 h, pictures, checks and docs 1 h).

### Look 2, the galleries

| prop | why | credits |
|---|---|---|
| Two-tier gallery bay (arched balcony over an arched loggia) | round both ends and the corners, repeated; the biggest risk (Meshy may blur the two tiers: maybe build the floors in code and use Meshy only for the arch front) | 15 |
| Gallery corner / rotunda bay | turns the galleries round the corners | 15 |
| Balcony balustrade section | both tiers' rails, repeated | 15 |
| Open archway over the stream | the near-side centre and the opening to the woods | 15 |
| Arched footbridge | in the tree avenue | 15 |
| Hanging lantern | in every gallery arch | 15 |
| Lantern post | down the avenue into the woods | 15 |
| Great old tree | the avenue's huge trunks are the look; the Spoken Realms trees are probably too small | 15 |
| Hand-held lantern for spectators | skinned to a hand like the tavern maids' tray (could reuse the hanging lantern's model: then 0) | 15 (0) |
| **Total** | 8-9 props | **120 (135)** |

Rough build time: about 7-8 hours. Two gallery floors full of spectators are the tavern again in white stone; the
crowd (hundreds of lantern-holding elves, about 50 animated) is the main cost to the Steam Deck, as in the tavern.

### Look 3, the valley floor

| prop | why | credits |
|---|---|---|
| Domed pavilion / gazebo with tracery | on the cliffs and by the blue end, repeated in sizes | 15 |
| Slender spire tower | on the cliff tops | 15 |
| Tracery archway gate | the blue end's landmark | 15 |
| Colonnade bay | the arcades at both ends | 15 |
| Banner column | the orange end's banners | 15 |
| Lantern post | round the terraces | 15 |
| Cliff face with ledges, optional | only if Spoken Realms' `cliff.glb` / `rock_wall.glb` won't stretch to tall pale cliffs; most of the cliffs and falls can be painted into the backdrop | 15 |
| Great old tree, optional | as look 1 | 15 |
| **Total** | 6 props, 8 with both options | **90 (120)** |

Rough build time: about 6 hours (big painted backdrop and the falls' mist; few spectators).

## Recommendation: look 1, the river bend

- It shows all four of the owner's words clearly: woods all round, white stone galleries and terraces, a real river
  with falls and a bridge, and an open sky with the moon (look 2's river is a small stream; look 3 has few woods).
- Each end has its own landmark (the archway and colonnade at the blue end, the river, bridge and falls at the orange
  end), which the castle's notes valued: you always know which way you're attacking.
- It stays light on the Steam Deck: a terrace of spectators on one side, not galleries full of them as the tavern
  and look 2 have, and the river and falls are shaders, not geometry.
- Mid-priced: 105 credits (120 with a hero tree), against the tavern's 75.
- It can borrow look 3's backdrop at no cost: pale cliffs with thin falls painted into the sky beyond the trees.

All the numbers above (credits per prop, which props are needed, the build times) are Claude's estimates; the
Meshy prices are the Meshy MCP's table (meshy-t2 / t2.5 image-to-3D with texture: 15). A failed or unusable model
costs another 15; the tavern needed no retries.
