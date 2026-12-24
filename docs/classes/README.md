# The classes

One page per class (ticket 138, the owner: "add pages to the design document for each class"). The plan behind them
is in `docs/GAME_DESIGN.md` section 3, "Weight and class". When a class changes, its page
changes in the same commit.

> "I want 3 weights (heavy, medium, light) and within differnet classes. Heavy will be barbarian and paladin to start.
> medium will be fighter, monk, and ranger. light will be sorcerer, rogue, and cleric."

- **The weight is the body:** speed, turning, stamina, how hard a skater hits and how hard it is to knock over.
- **The class is what it can do:** one active ability (Y, V on the keyboard) and one passive.

| Class | Weight | Where it stands | In one line |
|---|---|---|---|
| [Barbarian](barbarian.md) | heavy | in the game (the Barbarian on both sides, called the Bruiser until ticket 242; tickets 63, 160, 168) | a slow baseball-bat swing of the war-cleaver that takes an opponent's head off; with the puck, Blast: his next shot bursts through the first defender in its way (ticket 160); rebuff: a medium or light opponent who bumps him is knocked back (ticket 168) |
| [Paladin](paladin.md) | heavy | in the game (tickets 123, 155, 161) | Smite: the hammer-stick slammed on the ice, a pillar of light and a sun-shaped crack 4 m out, beheading an opponent within 1.5 m, throwing every other back and flooring a light; with the puck, 2 s of holy light; can't be pinned on the boards |
| [Fighter](fighter.md) | medium | planned, ticket 176: the Shaman takes his place (ticket 124 dropped); his body is the Realm's Sniper, hidden since ticket 242 | the hardest shot; the Shaman's abilities are waiting for the owner's design |
| [Monk](monk.md) | medium | in the game (ticket 173) | Flurry: nine quick jabs of the stick swept across the half circle in front, knocking loose any puck they touch; with the puck a 3 s burst of speed (1.4 x); tips a teammate's shot on net from 0.9 m, to his crosshair or, facing anywhere, to the open side (ticket 253) |
| [Ranger](ranger.md) | medium | in the game (tickets 115, 122, 162, 198) | an arrow off the bow-stick that bursts a light, floors a medium, stumbles a heavy; 42 m/s at the meter's top |
| [Druid](druid.md) | medium | in the game (tickets 141, 156, 164) | Entangling Roots: a line of glowing vines bursts through the ice the way he aims (12 m) and holds every opponent on it in place, on its feet, 1.5 s (ticket 156); with the puck, the penguin: 6 s shape-shifted with 15% better basic stats (ticket 164); thorns: a stick check on him tangles the checker |
| [Sorcerer](sorcerer.md) | light | in the game (ticket 126; freeze, ticket 159; mirrors, ticket 163) | Freeze: the puck within 3 m of her freezes for 1.2 s, the carrier loses it and nobody can take it till it thaws; magic attraction: a loose puck within 2.75 m of her blade slides to her stick |
| [Cleric](cleric.md) | light | in the game (tickets 175, 198) | Holy shield: the Paladin's holy light on a teammate for 3 s; with the puck a guided shot that curves to the net's corner nearest the crosshair, a golden trail behind it; silence: opponents within 4 m can't use Y |
| [Rogue](rogue.md) | light | in the game (ticket 174) | Smoke bomb: a 4 m cloud for 2 s at the crosshair (15 m) hides the puck and slows the goalie's read of a shot through it; with the puck, a sneak attack: behind their net and skating across, he wraps it round into the near corner by himself; pickpocket: beside or behind a carrier, 25% a second to lift its puck |
| [Dragon-Knight](dragon.md) | heavy | in the game (ticket 386) | Fire breath: a 60 degree cone of fire 6 m toward the crosshair staggers everyone in it and slows them 30% for 2 s; with the puck a fire shot a goalie can't hold, which staggers him 1 s; scorched ice: opponents crossing his trail are slowed |
| [Bulwark](bulwark.md) | heavy | in the game (ticket 387) | Ward: a 4 m wall of light in front of him for 2 s that turns with the crosshair and bounces pucks off, a teammate's wide shot onto the net when it is angled right; with the puck a blizzard 7 m round him for 3 s: opponents in it skate at half speed and he 25% faster; big body: standing, a puck that hits him dies at his feet |
| [Riftweaver](riftweaver.md) | light | in the game (ticket 389) | Blink: 10 ft the left stick's way, with or without the puck, never into the boards, a net or a crease; warp: a puck within 10 ft of him slingshots round him and leaves faster (shots still land on the crosshair), and the picture bends round all of him |
| [Bard](bard.md) | light | in the game (ticket 388) | Inspire: teammates within 15 ft get +10% to every stat; power chord: for 3 s it reaches 15 ft further and lifts 10% more; nothing yet with the puck |

## How the code holds them today

- **The December classes** (tickets 386-389, from the Dragon-Knight on) keep their rules in files of their own
  (`scripts/sim/dragon_knight.gd` ...) behind one dispatcher, `scripts/sim/kits.gd` (`Kits`), which `match.gd`,
  `goalie.gd` and `bot.gd` call with one line per hook (Y, every tick, each puck sub-step, a goalie's save, a shot or pass
  leaving, who may not touch the puck, cooldowns; the bots with and without the puck). Their tests are
  `tests/class_kit_tests.gd`, their effects `scripts/view/class_fx.gd` (`ClassFx`), online version 59. A class whose model
  isn't built yet can be drawn as a stand-in (`scripts/view/class_art.gd`, `ClassArt`: another look's body under a glaze
  of the class's colour; empty since the four December classes' Meshy models were built in); once
  `assets/skaters/<look>.glb` exists it is drawn instead.

The class data is `Skater.ROLES` in `scripts/sim/skater.gd`; the abilities are `Skater.ABILITIES`, keyed by look
(faction and class), in `scripts/sim/match.gd` with the bots' side in `scripts/sim/bot.gd`.

- `heavy`, `medium` and `light` in `ROLES` are the three weights' bodies the game started with. `heavy` is the
  **Barbarian** (called the Bruiser until ticket 242; the key stays `heavy`): the human barbarian on the Realm, the orc
  warlord on the Greenskins.
- `medium` and `light`, the **Sniper** and the **Dangler**, are **hidden** (ticket 242, the owner: "hide the old Dangle
  and Sniper types"): `"hidden": true` in `ROLES` keeps them off every list people and bots choose from
  (`UiText.classes()`). Their bodies (the fighter and the hero rogue on the Realm, the orc and the goblin on the
  Greenskins) and numbers stay for tools, old play logs and these comparisons; take the flag off and they are back.
- Bots play the Barbarian, the Ranger and the Rogue (`Match.USUAL`) unless someone picks another class.
- `Skater.ABILITIES` is keyed by the body (the look), and both factions' bodies of a class have the same moves:
  `realm_heavy` (the barbarian) and `greenskins_heavy` (the orc warlord, ticket 254) both have the swing.
- `ranger` is the first class with its own `ROLES` entry (a medium, size 1) and the same ability on both factions.
  `Skater.weight_of` turns a class into its weight from its `size`.

| `ROLES` | Top / sprint (m/s) | Push | Turn | Weight | Shot (m/s) | Stamina | Size |
|---|---|---|---|---|---|---|---|
| `heavy` (Barbarian) | 10.0 / 12.4 | 9.5 | 2.55 | 1.6 | 30 | 1.0 | 2 |
| `medium` (Sniper) | 10.0 / 12.5 | 11.5 | 2.8 | 1.0 | 38 | 1.2 | 1 |
| `light` (Dangler) | 11.0 / 14.0 | 14.0 | 3.6 | 0.7 | 31 | 1.7 | 0 |
| `ranger` | 10.4 / 13.0 | 12.5 | 3.1 | 0.9 | 34 (42 at the meter's top) | 1.4 | 1 |
| `paladin` (ticket 123) | 9.6 / 12.0 | 9.0 | 1.7 | 1.6 | 30 | 1.1 | 2 |
| `sorcerer` (ticket 126) | 10.7 / 13.6 | 13.5 | 3.4 | 0.7 | 30 | 1.6 | 0 |
| `druid` (ticket 141) | 10.2 / 12.8 | 12.0 | 3.0 | 1.0 | 33 | 1.3 | 1 |
| `rogue` (ticket 174) | 10.9 / 13.8 | 13.8 | 3.5 | 0.7 | 31 | 1.6 | 0 |
| `cleric` (ticket 175) | 10.8 / 13.7 | 13.5 | 3.5 | 0.7 | 30 | 1.6 | 0 |
| `monk` (ticket 173) | 10.3 / 12.9 | 12.5 | 3.1 | 0.95 | 32 | 1.4 | 1 |
| `dragon` (ticket 386) | 9.7 / 12.1 | 9.0 | 2.5 | 1.55 | 30.5 | 1.0 | 2 |
| `bulwark` (ticket 387) | 9.4 / 11.7 | 8.6 | 2.3 | 1.7 | 29.5 | 0.95 | 2 |
| `riftweaver` (ticket 389) | 10.7 / 13.5 | 13.4 | 3.4 | 0.7 | 30.5 | 1.6 | 0 |
| `bard` (ticket 388) | 10.8 / 13.7 | 13.5 | 3.5 | 0.7 | 29.5 | 1.6 | 0 |

(Push: the stride's mean thrust, m/s/s. Stamina: the tank; a sprint drains 0.3 a second divided by it, so a Barbarian
sprints about 3 s from full, a Rogue about 5.3. The two heavies also stop longer. The Sniper and the Dangler are hidden, ticket 242.)

## Rules every class keeps

- The owner's balance rule (ticket 78): "we want to make sure there's similar balance and the difference is playstyle
  rather than strength."
- The puck goes exactly where the crosshair is, and what an action does must be visible.
- Goalies stay out of the class abilities (Claude's choice, so far for the swing, the arrow and the smite; the Druid's
  roots too, ticket 141; the Cleric's shield and silence, ticket 175; a Rogue never picks a goalie's pocket, ticket 174).
- A skater taken out of play (a head off, a burst) is back 3 s later (ticket 157) on one of its own end-zone faceoff
  dots (ticket 131).
- Dangles (ticket 218, RB with the puck) are everyone's, by weight: a light class's take the puck furthest (x 1.0), a
  medium's x 0.85, a heavy's x 0.7 (`Match.DANGLE_REACH`), and the shield slows a light skater most (to 82% of its top
  speed, a medium 88%, a heavy 95%: it pairs with a heavy). Between the legs is the Rogue's (and the hidden Dangler's) only
  (`Match.LEGS_ROLES`). `docs/DESIGN.md`, "Dangles".

## Each page has

The owner's words; weight; bodies per faction; the stick; active (Y) and passive with the numbers; how bots use it;
the effect and sound; counters (what beats it); the tickets that built it; open questions. Anything not decided is
marked as a suggestion.
