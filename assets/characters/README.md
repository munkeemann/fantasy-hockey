# Characters

Every animated character from the user's D&D game (Spoken Realms), copied here so the whole cast is in this repo for whoever works on Frostbreak next, whether or not a team uses it yet. 61 characters (and two made for Frostbreak, at the end), each one file `<name>_anims.glb`: the Meshy model (about 10k triangles, one 2048 px texture), rigged on Meshy's humanoid skeleton, with the KayKit Rig_Medium clips retargeted onto it (idle, walk, run, attacks, emotes...).

- **Godot ignores this folder** (the `.gdignore` file), so the 140 MB of models don't slow the editor's import. The game uses the skaters built from them in `assets/skaters/`. To look at one in Godot, copy it somewhere outside this folder (or delete `.gdignore` for a while).
- **Make a new skater** from any of them: add a look to `LOOKS` in `tools/skaters/build_all.py` (character name, height on the ice, goalie or not, an optional `tools/skaters/recolor.py` rule), then `python tools/skaters/build_all.py <look>` and `godot --headless --import`. It runs Blender in the background (set `BLENDER` to your blender.exe if it isn't on the PATH). Humanoids work best; beasts have other skeletons.
- `kaykit/Rig_Medium_General.glb`: KayKit's mannequin, which the skating clips are authored on (`build_all.py --kaykit`). KayKit by Kay Lousberg (www.kaylousberg.com), CC0.
- Heights below are the D&D game's (metres); the hockey game sets its own per look.

## Heroes (6)

| file | height | in Frostbreak | description |
|---|---|---|---|
| `hero_barbarian_anims.glb` | 1.95 | realm_heavy (recoloured: human skin) | Half-orc barbarian hero with green skin, fur shoulder mantle, leather kilt, tribal tattoos, black topknot, bare muscular arms, small tusks |
| `hero_cleric_anims.glb` | 1.40 |  | Dwarf cleric hero in chainmail with a white and gold surcoat bearing a sun symbol, braided red beard, sturdy boots, holy pendant |
| `hero_fighter_anims.glb` | 1.80 | realm_medium | Human fighter hero in polished steel plate armor with a blue tabard and a short cape, short brown hair, determined face, longsword sheathed at the hip |
| `hero_ranger_anims.glb` | 1.80 | realm_ranger (recoloured: blue cloak) | Wood elf ranger hero in green and brown leather with a short hooded cape, quiver of arrows on the back, bracers, braided hair |
| `hero_rogue_anims.glb` | 1.75 | realm_light (recoloured: blue cloak) | Half-elf rogue hero in dark leather armor with a deep green hooded cloak, hood down, belt of pouches, two dagger sheaths at the hips, sly grin |
| `hero_wizard_anims.glb` | 1.80 |  | Elf wizard hero in flowing purple robes with gold trim, tall pointed hat, long silver hair, belt with scroll cases and a small spellbook |

## Townsfolk (9)

| file | height | in Frostbreak | description |
|---|---|---|---|
| `npc_bandit_anims.glb` | 1.75 |  | Scruffy human bandit in mismatched leather armor with a red bandana over the lower face and a hood |
| `npc_cultist_anims.glb` | 1.75 |  | Cultist in a black hooded robe with dark red trim and a pale bone mask, rope belt with a ritual dagger sheath |
| `npc_guard_anims.glb` | 1.80 |  | Town guard in chainmail and a red tabard with an open-faced steel helmet and leather gloves |
| `npc_innkeeper_anims.glb` | 1.70 |  | Stout jolly human innkeeper with a stained apron over a linen shirt, rolled sleeves, bald head and a bushy mustache |
| `npc_merchant_anims.glb` | 1.70 |  | Traveling merchant in a colorful patchwork coat and a wide-brimmed feathered hat, big belt pouches and a backpack stacked with wares |
| `npc_noble_anims.glb` | 1.80 |  | Human noble lord in a rich burgundy doublet with a fur-trimmed cape, gold chain of office and a neat pointed beard |
| `npc_priest_anims.glb` | 1.70 |  | Elderly human priest in white and gold robes with a long white beard and a sun pendant |
| `npc_villager_f_anims.glb` | 1.65 |  | Human village woman in a simple green dress with an apron, a shawl and a headscarf |
| `npc_villager_m_anims.glb` | 1.75 |  | Human peasant farmer man in a simple brown tunic, patched trousers and a straw hat |

## Monsters (17)

| file | height | in Frostbreak | description |
|---|---|---|---|
| `mon_dark_knight_anims.glb` | 2.10 | realm_goalie | dark knight |
| `mon_dragon_anims.glb` | 3.60 |  | beast: dragon |
| `mon_gargoyle_anims.glb` | 1.80 |  | gargoyle |
| `mon_giant_wasp_anims.glb` |  |  |  |
| `mon_goblin_anims.glb` | 1.15 | greenskins_light | goblin |
| `mon_goblin_shaman_anims.glb` | 1.20 |  | goblin shaman |
| `mon_harpy_anims.glb` | 1.60 |  | beast: harpy |
| `mon_imp_anims.glb` | 0.90 |  | imp |
| `mon_lich_anims.glb` | 2.10 |  | lich |
| `mon_orc_anims.glb` | 2.00 | greenskins_medium | orc |
| `mon_orc_berserker_anims.glb` | 2.10 | greenskins_paladin (a stand-in) | orc berserker |
| `mon_orc_warlord_anims.glb` | 2.20 | greenskins_heavy | orc warlord |
| `mon_skeleton_anims.glb` | 1.70 |  | skeleton |
| `mon_skeleton_warrior_anims.glb` | 1.85 |  | skeleton warrior |
| `mon_slime_anims.glb` | 0.90 |  | beast: slime |
| `mon_troll_anims.glb` | 2.80 | greenskins_goalie | troll |
| `mon_wolf_anims.glb` | 1.00 |  | beast: wolf |

## Beasts and animals (9)

| file | height | in Frostbreak | description |
|---|---|---|---|
| `beast_bear_anims.glb` | 1.50 |  | Big brown bear on all fours with thick fur and a heavy head |
| `beast_cat_anims.glb` | 0.60 |  | One ginger cat standing with its tail up |
| `beast_chicken_anims.glb` | 0.55 |  | One plump white farm chicken with a red comb, standing |
| `beast_goat_anims.glb` | 1.10 |  | One grumpy white goat with curved horns and a small beard, standing |
| `beast_goose_anims.glb` | 0.95 |  | One angry white goose with an orange beak, neck stretched, wings slightly open, standing |
| `beast_horse_anims.glb` | 2.10 |  | One sturdy brown horse with a black mane, standing |
| `beast_pig_anims.glb` | 0.85 |  | One round pink farm pig, standing |
| `beast_rat_anims.glb` | 0.60 |  | Giant sewer rat with mangy brown fur, a long pink tail and yellow teeth |
| `beast_spider_anims.glb` | 1.10 |  | Giant cave spider with a fat dark purple abdomen, hairy legs and glowing green eyes |

## Player-race bodies (the D&D game's character creator) (18)

| file | height | in Frostbreak | description |
|---|---|---|---|
| `body_bearfolk_anims.glb` | 1.40 |  | bearfolk |
| `body_bonefolk_anims.glb` | 1.70 |  | bonefolk |
| `body_dragonborn_anims.glb` | 1.95 |  | dragonborn |
| `body_dwarf_f_anims.glb` | 1.35 |  | dwarf f |
| `body_dwarf_m_anims.glb` | 1.40 |  | dwarf m |
| `body_elf_f_anims.glb` | 1.78 |  | elf f |
| `body_elf_m_anims.glb` | 1.85 | realm_druid (white trim recoloured bark tan; a brown leather hooded cloak modelled on by the build) | elf m |
| `body_frogfolk_anims.glb` | 1.30 |  | frogfolk |
| `body_gnome_m_anims.glb` | 1.15 |  | gnome m |
| `body_goblin_f_anims.glb` | 1.20 | greenskins_sorcerer | goblin f |
| `body_goblin_m_anims.glb` | 1.20 |  | goblin m |
| `body_halfling_f_anims.glb` | 1.20 |  | halfling f |
| `body_human_f_anims.glb` | 1.70 |  | human f |
| `body_human_m_anims.glb` | 1.80 |  | human m |
| `body_orc_f_anims.glb` | 1.85 | greenskins_ranger (a hooded cloak and a quiver modelled on by the build) | orc f |
| `body_orc_m_anims.glb` | 1.95 | none (greenskins_druid until #468) | orc m |
| `body_tiefling_f_anims.glb` | 1.75 |  | tiefling f |
| `body_tiefling_m_anims.glb` | 1.82 |  | tiefling m |

## The Drowned (Gull Point) (2)

| file | height | in Frostbreak | description |
|---|---|---|---|
| `drowned_pilot_anims.glb` | 1.85 |  | Drowned harbour pilot risen from the sea, the leader of the drowned, an undead man but not a skeleton: grey-green waterlogged skin, pale clouded eyes, a grizzled wet beard, a long dark navy double-breasted pilot's coat with tarnished brass buttons reaching below the knees, a flat-topped peaked pilot's cap, a small brass whistle hanging on a cord round the neck, seaweed draped over the shoulders, sea-worn boots. Eerie and stern, not gory, no blood, no wounds |
| `drowned_sailor_anims.glb` | 1.78 |  | Drowned fisherman risen from the sea, an undead man but not a skeleton: grey-green waterlogged swollen skin, pale clouded eyes, lank wet dark hair, a torn yellow-ochre oilskin coat over a ragged knitted jumper, strands of seaweed and a few barnacles on the shoulders, sea-worn leather boots. Eerie and sad, not gory, no blood, no wounds |

## Modelled in code for Frostbreak (3)

Not from Meshy: `tools/skaters/make_<look>.py` on `tools/skaters/body_kit.py` (background Blender), on the same skeleton
(#468, #469). Change the script and run it again, not the file.

| file | height | in Frostbreak | description |
|---|---|---|---|
| `realm_bulwark_anims.glb` | 2.20 | realm_bulwark | Fat old wizard: white beard, blue robe with gold stars, tall bent hat |
| `greenskins_bulwark_anims.glb` | 2.35 | greenskins_bulwark | Fat old goblin warlock: bare belly, torn rust robe, moss on the shoulders, patched hat with a skull |
| `greenskins_druid_anims.glb` | 2.09 | greenskins_druid | Stout frog man: lily-pad hat, hooded poncho of woven orange reed, gourds and pouches at his belt |

## Made for Frostbreak (8)

Not from the D&D game: Meshy models rigged by Meshy on the same skeleton, so the skater build takes them like the rest.

| file | height | in Frostbreak | description |
|---|---|---|---|
| `paladin_knight_anims.glb` | 1.95 | realm_paladin | Paladin knight in white steel plate with gold trim, an open-faced helmet, a blue tabard with a gold sun (#123; texture cut to 1024 px; its one clip is Meshy's, unused) |
| `gnome_sorceress_anims.glb` | 1.10 | realm_sorcerer | Gnome sorceress in a blue hooded robe and cape, white braids, leather gloves and boots, star and gear charms (#126; texture cut to 1024 px; its one clip is Meshy's, unused) |
| `realm_rogue_anims.glb` | 1.2 | realm_rogue | Halfling rogue in a feathered cap, a blue hooded cloak and leather jerkin, daggers at the belt (#174; texture cut to 1024 px; its clips are Meshy's, unused) |
| `greenskins_rogue_anims.glb` | 1.3 | greenskins_rogue | Goblin cutpurse in an orange tunic, leather straps and pouches (#174; texture cut to 1024 px; its clips are Meshy's, unused) |
| `realm_cleric_anims.glb` | 1.2 | realm_cleric | Halfling cleric in a blue robe with gold trim, a holy book on the belt (#175; `docs/concept/cleric.jpg`; texture cut to 1024 px) |
| `greenskins_cleric_anims.glb` | 1.3 | greenskins_cleric | Goblin temple monk in orange robes (#175; `docs/concept/cleric.jpg`; texture cut to 1024 px) |
| `realm_monk_anims.glb` | 1.85 | realm_monk | Human monk: shaven head, cream robe and trousers, a blue sash and tabard with a sun, wrapped forearms and shins (#173; texture cut to 1024 px) |
| `greenskins_monk_anims.glb` | 2.00 | greenskins_monk | Orc monk: grey-green skin, topknot, prayer beads, an orange robe, wrapped shins (#173; texture cut to 1024 px) |
