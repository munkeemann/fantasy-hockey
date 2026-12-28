# Frostbreak: game design

What Frostbreak is, how it plays, and where each part stands. It is written for people: the owner, the owner's friend Sean,
who files many of the tickets, and anyone who joins. How things are built (numbers, code, how the parts talk) is in
[DESIGN.md](DESIGN.md) and [CONTRACTS.md](CONTRACTS.md); how we work and how to run the game is in
[CLAUDE.md](../CLAUDE.md).

Written 13 Dec 2026 from master, the open pull requests and the open tickets, and brought up to date the same evening
(ticket 140), again on 15 Dec (ticket 240) and on 16 Dec (ticket 304: what's next, the campaign). "Frostbreak" is a working title.

**How to read it.** Every feature carries one of these labels:

- **In the game**: on master. You can play it now.
- **In review, PR N**: built and checked, waiting to be merged.
- **In progress**: being built now.
- **Planned, ticket N**: filed, not built yet.
- **Gone** / **Was in the game**: taken out or replaced since.

Numbers are this repo's GitHub pull requests and issues (tickets); some are linked. The owner's own words are
quoted with their ticket. Choices Claude made that the owner hasn't confirmed are a checklist at the end.

## 1. The pitch

> "a 3v3 fantasy hockey game in an arcade style. look to my slampipe game for inspiration. instead of robots we're
> using the fantasy models from the D&D game. for shooting the puck, keep the same LT for shot power and RS for aim.
> make them skate instead of run. the arena is a hockey rink."
>
> The owner, 12 Dec 2026

- **Arcade hockey.** Three skaters a side and a goalie, short matches, big hits, a fast puck. Real hockey's feel
  (momentum, carving turns, hockey stops, one-timers, dekes) without its rulebook.
- **Couch first.** Everyone at the PC plays one skater on a split screen, with the keyboard and mouse or a gamepad.
  Bots fill the empty places. Online play joins couches together.
- **Skill, not help.** The puck goes exactly where you aim, and a hit depends on speed and size. The game never aims
  for you.
- **Fantasy.** Barbarians, orcs and goblins from the owner's D&D game (Spoken Realms), in arenas from that world.
- **Slampipe's bones.** The owner's 3v3 robot ball game gave us the controls, the shooting, the three classes, the play
  logs and the updater.

Mechanics come before polish: feel first, then art and menus.

**The story** (the owner's, ticket 82): the realm is rife with conflict, and instead of waging war its factions play a
hockey tournament with the throne as the prize. The plan for it: section 12.

## 2. The teams

**In the game.** Two factions, each with one skater for each of the ten classes (two of them, the Sniper and the
Dangler, hidden since ticket 242: nobody can pick them) and a goalie:

| | The Realm | The Greenskins |
|---|---|---|
| Barbarian (heavy) | barbarian | orc warlord |
| Sniper (medium) | fighter | orc |
| Dangler (light) | rogue | goblin |
| Ranger (medium; ticket 115) | elf ranger | orc huntress (the owner kept her, ticket 122) |
| Paladin (heavy; ticket 123) | a white-and-gold plate knight (Meshy, made for the game) | orc berserker |
| Sorcerer (light; ticket 126) | a gnome sorceress in a blue hooded robe (Meshy, made for the game) | goblin woman |
| Druid (medium; ticket 141) | a male elf in a hooded earth-brown cloak | orc |
| Rogue (light; ticket 174) | a halfling in a feathered cap (Meshy, made for the game) | goblin cutpurse (Meshy) |
| Cleric (light; ticket 175) | a halfling cleric in a blue robe (Meshy, made for the game) | goblin temple monk (Meshy) |
| Monk (medium; ticket 173) | a human monk in a cream robe (Meshy, made for the game) | orc monk (Meshy) |
| Goalie (AI, or a person: ticket 103) | dark knight | troll |

- The characters keep the D&D game's soft, hand-painted look.
- One team plays in blue, the other in orange (each side's faction is picked on the join screen, ticket 114). The colour is shading on
  each skater's own uniform, plus a ring on the ice, the stick's tape and a goalie's pad stripes. The owner (ticket
  50): "if anything, color should be shading on the uniforms, not blobs."
- The barbarian carries a war-cleaver with a hockey blade (ticket 27); the Rangers a bow-stick (ticket 115): since
  ticket 122 a hunter's-yew bow that is itself the stick, its lower limb running down into the hockey blade, with "the
  bow string beneath the stick rather than above it" (the owner's pick of the concepts:
  `docs/concept/ranger_bow_realm.jpg`, a pale carved elven bow with a blue string; `ranger_bow_greenskins.jpg`, a dark
  rune-cut orc bow with claws, feathers and rag wraps); each newer class its own stick (below, and on its page);
  everyone else a wooden one. Raised to shoot, the bow turns half round so the string faces the archer and the blade
  points at the target.
- The Ranger (ticket 115, the owner: "I want the Ranger to be an elf with a cloak"): the Realm's is the D&D game's wood
  elf ranger, her own hooded cloak and quiver, her greens turned the Realm's blue. The Greenskins had no ranger, so
  Claude picked the D&D game's orc woman (a lean huntress in a leather jerkin: nothing like the bare-chested orc Sniper
  or the goblin) and the build gives her a hooded cloak and a quiver. The owner kept her (ticket 122: "keep the orc
  huntress").
- The Paladin (ticket 123): the Realm's is a Meshy plate knight in white steel and gold (the owner's pick,
  `docs/concept/paladin_knight_realm.jpg`); the Greenskins' the D&D game's orc berserker, spiked black plate (Claude's
  pick, until the owner says otherwise). Each carries a Meshy hammer-stick: the Realm's white steel and gold, a
  sun-marked warhammer head above the blade (`docs/concept/paladin_stick_realm.jpg`); the Greenskins' a bronze-plated
  shaft with a war hammer on top (`paladin_stick_greenskins.jpg`).
- The Sorcerer (ticket 126, the owner: "Next class is sorcerer, it's a light gnome", "Light goblin for greenskins"):
  the Realm's is a Meshy gnome sorceress, a blue hooded robe and cape, white braids, star charms (the owner's pick,
  `docs/concept/sorcerer_gnome_realm.jpg`); the Greenskins' the D&D game's goblin woman, sized as a light. Each
  carries a Meshy staff-stick with an ice blade: the Realm's a twisting pale-wood staff with an ice orb in brass coils
  (`docs/concept/sorcerer_stick_realm.jpg`); the Greenskins' crooked dark wood with a green-white ice shard on top
  (`sorcerer_stick_greenskins.jpg`).
- The Cleric (ticket 175): Meshy characters made for the game (`docs/concept/cleric.jpg`): the Realm's a halfling
  cleric in a blue robe with a holy book, the Greenskins' a goblin temple monk in orange robes. Their Meshy sticks: the
  Realm's white with a censer hanging from it, the Greenskins' wrapped in prayer cloth.
- Bots play the usual three classes (Barbarian, Ranger, Rogue) unless someone changes a bot's class on the join screen
  (ticket 200); then they play any of the eight anyone can pick.
- **Gone** from every list of classes (ticket 242, the owner: "hide the old Dangle and Sniper types, and officially
  rename Bruiser to Barbarian"): the Sniper and the Dangler, the plain medium and light the game started with. Nobody
  can pick them, and bots don't play them. They are only hidden: their bodies and numbers stay (below), to compare with
  and in case they come back. The heavy they played beside, the Bruiser, is now called the Barbarian on both sides; the
  Greenskins' is the orc warlord, with the same moves (ticket 254).

## 3. The classes

The owner's rule (ticket 78): "we want to make sure there's similar balance and the difference is playstyle rather
than strength."

**In the game**, apart from what's marked otherwise:

| | Barbarian (heavy) | Sniper (medium) | Dangler (light) | Ranger (medium, ticket 115) | Paladin (heavy, ticket 123) | Sorcerer (light, ticket 126) | Druid (medium, ticket 141) | Rogue (light, ticket 174) | Cleric (light, ticket 175) | Monk (medium, ticket 173) |
|---|---|---|---|---|---|---|---|---|---|---|
| In a line | slow to start, fast once going, hard to stop and turn, hits hardest | the hardest shot | fastest, trickiest, fragile | an arrow on Y; the fastest full-power shot | smite on Y; can't be pinned to the boards | freezes the puck on Y; loose pucks slide to her stick | a line of roots on Y holds opponents in place; thorns on whoever stick checks him | a smoke bomb on Y hides the puck; picks a carrier's pocket | a holy shield for a teammate on Y; silences opponents near her | a flurry of jabs on Y; tips teammates' shots |
| Top speed / sprinting | 10 / 12.4 m/s | 10 / 12.5 m/s | 11 / 14 m/s | 10.4 / 13 m/s | 9.6 / 12 m/s | 10.7 / 13.6 m/s | 10.2 / 12.8 m/s | 10.9 / 13.8 m/s | 10.8 / 13.7 m/s | 10.3 / 12.9 m/s |
| Turns | widest | in between | tightest | between the Sniper and the Dangler | a touch tighter than the Barbarian | a touch wider than the Dangler | a touch tighter than the Sniper | a hair wider than the Dangler | a hair wider than the Dangler | as the Ranger |
| Sprint from full stamina | about 3 s | about 4 s | about 6 s | about 4.7 s | about 3.7 s | about 5.3 s | about 4.3 s | about 5.3 s | about 5.3 s | about 4.7 s |
| Shot speed (a slap leaves 15% faster, ticket 228) | 30 m/s | 38 m/s | 31 m/s | 34 m/s; 42 m/s with the meter at its top (its passive) | 30 m/s | 30 m/s | 33 m/s | 31 m/s | 30 m/s | 32 m/s |
| Weight (hitting, staying up) | heaviest | in between | lightest | a medium (size as the Sniper), a little lighter | a heavy, as the Barbarian | a light, as the Dangler | a medium, as the Sniper | a light, as the Dangler | a light, as the Dangler | a medium, a touch lighter than the Sniper |
| A (all classes, since ticket 86) | pass along the left stick; without the puck, block on one knee (ticket 154) | the same | the same | the same | the same | the same | the same | the same | the same | the same |
| Class ability (Y) | the barbarian's bat swing, and with the puck his blast shot (both factions) | none yet | none yet | the arrow; with the puck, the rocket (both factions) | the smite; with the puck, the holy light (both factions) | the freeze; with the puck, the mirrors (both factions) | the roots; with the puck, the penguin (both factions) | the smoke bomb; with the puck, the sneak attack (both factions) | the holy shield; with the puck, the guided shot (both factions) | the flurry; with the puck, the burst (both factions) |
| Shoots from, until the person picks | right | left | right | right | right | right | right | right | right | right |

(The Sniper and the Dangler are hidden, ticket 242: their columns are what the others are compared with.)

The two heavies' speed is ticket 285, the owner: "let's bump the paladin and barbarian speed up to near medium-weight
speed. but make it harder for them to change direction. that will be the downside of their increased weight." That turned out too hard on them, and ticket 291 gave
the turning back: "i want them to be slower to turn relative to the field, but not slower than they were before. I think their lack of mobility is a huge factor in their win rate right now." At full speed a quarter turn takes them what it did before they got faster, the longest of all classes, and they
stop longer than anyone.

A medium takes the faceoffs, so the Ranger in the usual line-up (ticket 167: tap X the moment the puck hits the ice; ticket 299: the left stick says where it goes). A
body check that knocks the carrier back or harder jars the puck loose. Since the checking tickets (75 and 76) heavier
players have the edge in every hit and pin lighter ones to the boards longer.

### How even they are (ticket 90)

The owner (13 Dec): "for balance, leave it alone for now since they're near even. just add the numbers to the design
doc". No numbers were tuned for this.

`tools/balance_check.gd` (ticket 78) has bots play one-class teams against each other, then mixed teams against a
one-of-each team (HML). Every pairing is played from both ends and as both factions. Measured on master after the
poke button and the bigger rink (13 Dec, quick run: 20 games a match-up, so each win % is give or take about 20
points):

| A v B | A won-lost-drawn | A's win % [95%] | goals a game, A minus B | verdict |
|---|---|---|---|---|
| HHH v MMM | 12-8-0 | 60 [39-78] | +0.60 | even |
| HHH v LLL | 11-9-0 | 55 [34-74] | -0.15 | even |
| MMM v LLL | 6-14-0 | 30 [15-52] | -1.20 | leans LLL |
| HML v HHH | 9-11-0 | 45 [26-66] | -0.55 | even |
| HML v MMM | 14-6-0 | 70 [48-86] | +1.15 | leans HML |
| HML v LLL | 7-13-0 | 35 [18-57] | -0.60 | even |
| HHM v HML | 8-12-0 | 40 [22-61] | -1.60 | leans HML |
| HHL v HML | 11-9-0 | 55 | +0.15 | even |
| MMH v HML | 9-10-1 | 47.5 | -0.65 | even |
| MML v HML | 8-12-0 | 40 | -0.05 | even |
| LLH v HML | 9-11-0 | 45 | -0.45 | even |
| LLM v HML | 10-10-0 | 50 | +0.65 | even |

(H heavy / Barbarian, M medium / Sniper, L light / Dangler: the line-ups of the time, before ticket 242 hid the last two.)

- **Strength: even.** No match-up is lopsided (a win share sure to be outside 40-60%, or a goal difference sure to be
  over 1 a game); three lean by 1 to 1.6 goals a game. Over all their games the all-Dangler team won 60%, the
  all-Barbarian team 57%, the all-Sniper team 33%, the weakest.
- **The barbarian's swing:** no edge now (+0 points, give or take 18). Before the poke button it was +27.
- **Style: the classes play differently**, by 25% or more on 14 of 20 stats. Per skater a game:

| | Barbarian | Sniper | Dangler |
|---|---|---|---|
| Shots / % scored | 3.0 / 26% | 3.7 / 31% | 5.8 / 24% |
| Goals | 0.77 | 1.15 | 1.38 |
| Passes / % caught | 6.0 / 74% | 7.0 / 69% | 6.7 / 65% |
| Checks landed | 6.6 | 5.9 | 2.6 |
| Knockdowns given / taken | 3.8 / 0.2 | 0.6 / 2.0 | 0.2 / 2.5 |
| Dekes | 4.1 | 7.7 | 1.1 |
| Pokes / steals | 0.3 / 1.6 | 1.6 / 2.8 | 9.5 / 3.5 |
| Faceoffs won | 16% | 49% | 72% |
| Average speed | 6.4 m/s | 7.1 m/s | 7.7 m/s |

**Leads for later, not acted on** (things that make a class stronger, not only different):
- Bots never use the Sniper's Dash, and the all-Sniper team is the weakest.
- The barbarian bot swings at the other centre at a faceoff instead of taking the draw: he wins 6.5% of them.
- Faceoffs were a race to the dropped puck, so the quickest starter won them (the Dangler 72%, the Barbarian 16%).
  Since ticket 167 they are a tap of X instead (below), so these numbers are from before it.
- The Barbarian's hip check (A without the puck) can't miss and floors a lighter skater nearly every time.
- The Dangler's poke reaches further and comes back sooner than the others'.
- The Sniper's 38 m/s shot is faster than a goalie can catch high, so it rebounds instead of being frozen.

Changes since these numbers move some of them anyway: the Dash is gone (ticket 86, so the Dash, hip check and poke
leads are moot), body checks moved to LB with five outcomes (ticket 75), checks into the boards pin (ticket 76), and the
stick check replaced the poke (ticket 77).
Rerun `$GODOT --headless --path . --script res://tools/balance_check.gd -- --quick` (about 20 minutes) for new numbers.

**Weight and class.** The owner (ticket 82): "I want 3 weights (heavy, medium, light) and within differnet classes."

- **The weight is the body:** speed, turning, stamina, how hard a skater hits and how hard it is to knock over.
- **The class is what a skater can do:** an ability without the puck, one with it, and a passive. Each has a page:
  [the index](classes/README.md).

## 4. Controls

### Today (on master)

| Action | Gamepad | Keyboard + mouse |
|---|---|---|
| Skate | Left stick | WASD |
| Aim (turns the camera) | Right stick | Mouse |
| Shoot (hold for power; exactly at the crosshair) | LT | Left mouse or Q |
| Pass (hold for power; the left stick's way; a tap with it straight back is a drop pass, ticket 298) / block on one knee (hold; no puck, ticket 154) | A | Space |
| Sprint | RT | Shift |
| Body check (no puck) | LB | E |
| Stick check (no puck; the left stick aims it) / deke (with the puck) | X | Right mouse (WASD aims it) |
| Hockey stop | B | Ctrl or C |
| Skate backwards (hold; without the puck, ticket 216) | RB | Z or the mouse's back side button |
| Dangle (with the puck, ticket 218: tap with the left stick back, to a side or ahead; hold to shield) | RB | Z or the mouse's back side button |
| Class ability | Y | V |
| Quick turn (camera 180 degrees) | R3 | R or middle mouse |
| Puck cam on / off | L3 (only with Settings' "Puck cam on L3" on; off by default, ticket 109) | F |
| Pause | Start | Esc |
| Scoreboard (hold, in a match; ticket 295) | Back (Select) | Tab |
| Puck back (practice only) | Back (Select) | G |

Body checks, stick checks, passes and dekes go where the left stick points (straight ahead when it's centred, or when it's
pulled back while skating backwards, ticket 344); the right stick aims shots. The owner (ticket 12): "change the check and hit to be relative to the LS input, not the
crosshairs."

### In goal (ticket 103)

| Action | Gamepad | Keyboard + mouse |
|---|---|---|
| Slide across the crease | Left stick | WASD |
| Glove save | Right stick up-left | Q |
| Blocker save | Right stick up-right | E |
| Left pad / right pad | Right stick down-left / down-right | Z / C |
| Five-hole (butterfly) | Right stick straight down, or LT + RT | X |
| Cover a loose puck / freeze the held one | X | F |
| Play a slow loose puck; pass (hold for power; the left stick's way) | A | Space |
| Clear the held puck (lifted, hard) | LT | Left mouse or R |
| Pause | Start | Esc |
| Scoreboard (hold) | Back (Select) | Tab |

A flick of the right stick past halfway starts a save; let it come back to the middle before the next. The keyboard's
saves are Claude's pick: Q E Z C sit round the WASD hand like the net's four corners, X in the middle.

RB (held, without the puck) skates backwards (ticket 216); with the puck it dangles (ticket 218, below).

**How the check buttons got here.** Sean's PR 61 split the check button first: the hit on X / E (still the deke with
the puck) and a poke check for every class on RB / right mouse. Tickets 75 and 77 built on it: the hit moved to LB,
and X became the stick check, which freed RB.

### Menus

- **Front menu:** UPDATE (only when a newer build is out), PLAY (then ranked and unranked, each a party of up to three that readies up together: unranked plays against bots for now, finding other players and ranked matches are still to come; or bots), PRACTICE, HOST / JOIN, COMPENDIUM, SETTINGS.
- **Compendium** (ticket 284; since ticket 286 the open pages of an ancient tome): Classes shows each class in 3D (either faction's body, turned with the right stick or a
  drag), a spider chart against the average class, its two abilities and its passive with their numbers, what it is good
  against and what to watch out for. How to play explains the game in 14 short topics with the buttons of the device in
  use. LB / RB or Q / E switch between the two, Y / F the faction, B / Esc goes back.
- **Join screen** (ticket 251, the owner: "have them in-game at center ice though and load the actual models. let players
  enter the game, choose a side, select a spot, then cycle between classes"): both sides' skaters stand at centre ice in
  the arena picked, facing each other across the red line, a plank at each one's feet with its class and who plays it.
  A / Space joins. Left / right picks your side, A. Left / right picks your spot: one of the three skaters or the goal
  behind them (ticket 103), A. Left / right walks the classes, the skater changing in front of you, A. Down to START, A.
  B goes back a step. Everyone on their own pad at once, up to four people; the mouse works too (click a skater to take
  its spot). Your spot is your place in the line-up. A spot somebody has can't be taken; a bot's can, and the bot is back
  when you leave it. A team can hold any mix of classes, two of the same too. Your panel along the bottom shows your
  class's speed, shot and hit, set against the other classes. Each side's faction is a picker (ticket 114, the owner:
  "Realm and Greenskins should be changeable, but for now just leave those two as the only options. later we'll want
  to add more factions"); the two sides can't be the same faction, so with two a pick swaps them. The arena's plank at
  the top changes the arena round them, and the BOTS plank beside it the bots' level (ticket 271: Expert, Hard, Normal,
  Easy; up from the faction to the arena, then LB / RB or Q / E across). X / H switches your shooting hand at any step. Start / Enter starts at once.
- **Buttons** (Settings, BUTTONS; ticket 550): any action of a match on any key or button, for each device on its own; two actions
  trade places, never share. The menus' own buttons stay.
- **Settings:** music, sound set, volumes, the online port, Puck cam on L3 (ticket 109: off by default), and a
  Developer page (shooting mode, precision aim speed, icing and offside (ticket 107), Easy passing (ticket 212),
  Developer overlays (ticket 169), directional passing until ticket 86), the Arena: the castle, the tavern or the
  elven galleries (ticket 203), the Ice (ticket 185): Classic, Polished, Worn or Frozen lake, and Bot difficulty
  (ticket 271): Expert (the default), Hard, Normal or Easy.
- **Developer overlays** (ticket 169, the owner: "make a developer mode toggle that turns on indicators for passing
  direction (an arrow coming from the players skates), a shooting arc, and a small console showing logs relevant to
  the players experience"): off by default. On, each person sees on their own view an arrow on the ice from their
  skates showing exactly where a pass on A would go (growing while A is held), the predicted flight of the shot as
  dots while LT is held, and a small fading log in the corner of their own plays: shots and passes with their speed,
  checks given and taken, steals, abilities, saves and goals. Practice and matches; a view only.
- **Easy passing** (ticket 212, the owner: "i think passing is still too difficult. can you make a developer toggle for
  "Easy passing" where it aims a the teammate nearest your LS input, adjusting for their trajectory?"): off by default.
  On, your pass on A goes to the teammate nearest the way your left stick points (straight ahead with it centred),
  within 60 degrees, aimed at where he'll be when the puck gets there, at the speed you held it for. Nobody that way:
  the usual pass. It is each player's own (online too), not the host's.

## 5. How it plays

### Skating, sprint and the hockey stop

**In the game.** The owner: "make them skate instead of run."

- Speed builds stride by stride and gliding keeps it. Turns carve: the faster you go, the wider the turn, and a tight
  turn at speed costs speed. Carrying the puck costs a little top speed.
- **Sprint** (RT / Shift): harder strides that use stamina. Run out and you can't sprint until about a third is back;
  it refills whenever you aren't sprinting.
- **Hockey stop** (B / Ctrl): skates across, a spray of snow, stopped in about 0.6 s. The Barbarian takes longest.
- **Skating backwards** (ticket 216; RB / Z held, without the puck): the skater turns to face the other team's end, a little
  toward the puck when it's up-ice (ticket 344, the owner: "we only really want it for getting back on defense, staying
  between the puck and the goal so you can still check and poke"), and the left stick moves it any way (back, sideways,
  forwards) without turning it. Pulled back, straight or at an angle, the stick doesn't send checks at your own net: they go out in front. Slower:
  65% of the class's top speed and less than half its push off the mark; no sprint. Let go and it skates and turns as usual.
  Bots use it to back off a carrier skating at them in their own half (gap control), facing him. The owner: "is there
  a way we could add backwards skating next? do we have any free buttons?", then on RB: "sure"; and "leave RB as the
  skate backwards button otherwise for now" (with the puck RB is the dangles, ticket 218, below).

### The camera and the puck

**In the game.** The camera sits behind the shoulder of the side you shoot from, with a crosshair in the middle: the
right shoulder for a right shot, the left for a left one (the owner, ticket 88: "if the skater is left handed, the
camera should be over the left should instead"). Either way the puck goes exactly where the crosshair is. Quick turn
swings it round (toward that shoulder: to the right for a right shot, to the left for a left one) to follow a play, and the puck cam keeps the puck in view (Sean, ticket 3; the owner, ticket 15: "have Y mapped to
"focus on puck", which will help track the puck"). A camera against the boards passes through them and the wall in
front fades (ticket 5). The puck is drawn bigger than real, with a marker that moves to whoever carries it (ticket 2).

### Shooting: the power meter and the fake

**In the game.**

- Hold LT: the meter fills in 0.75 s, then falls over the next 0.75 s. How long you hold it picks one of three shots
  (ticket 217, below: "Three shots from one button"): **tap** it (let go within 0.15 s) for a **snap** shot, **hold**
  it and let go part way up for a **wrist** shot at the meter's power, hold it to the **full** meter for a **slap**
  shot (the bar turns ember on its way down: the slap is wound up until it empties). The HUD says SNAP, WRIST or SLAP
  beside the bar. (Before ticket 217 a tap was the softest shot, 22 m/s, and the top the hardest; ticket 130 raised the
  bottom from 14 m/s.)
- Hold it to the bottom and nothing leaves the stick: a fake. You keep the puck.
- **Precision aim** (a Developer setting): while LT is held the right stick aims slower, 40% by default. The owner
  (ticket 33): "holding LT slows down how quickly you aim with RS, which makes it easier to make small adjustments".

#### Three shots from one button (LT), by how it is held

**In the game** (ticket 217, the owner: "let's do this from the design doc next"). How it plays and the numbers
(Claude's): `docs/DESIGN.md`, "Three shots from one button (#217)". In short (speeds from ticket 228: snap slowest,
wrist between, slap fastest): a tap leaves at once, the slowest shot, the goalie reading it as quickly as any shot; a
wrist shot runs from the snap's speed up the meter (the goalie sees the puck drawn back
0.05 s); the slap's wind-up starts at the meter's top and lasts at least 0.3 s, the skater slowing to 55% of its top
speed, and it leaves 15% above the class's shot speed with the goalie reading it from the wind-up's start and never late,
unless a skater screens it. Bots pick one. One-timers and tips are as they were.

| Shot | How | What it does | Why pick it |
|---|---|---|---|
| **Snap shot** | Tap LT and let go within 0.15 s | Leaves at once, mid power (about 70% of full), no wind-up the goalie can read | Beats a goalie who isn't set, off a pass or out of a deke |
| **Wrist shot** | Hold LT and let go part way up the meter, as today | The meter's power; the skater keeps skating at full speed while it charges | Shoot in stride, keep the play moving |
| **Slap shot** | Hold LT to the top of the meter while gliding or standing | A visible wind-up, the hardest puck (the class's top speed), the skater slows | Power from the point; the goalie sees it coming, so it needs a screen or a tip |

- **Perfect shots** (in the game, ticket 329; Sean: "make a small zone on the shooting bar where if you get it in the
  'perfect' zone it will do a significantly faster shot"; the owner: "add one for wrist shots in addition to slap shots"):
  two small bands on the meter. The wrist shot's, bronze, is on the way up: the GREAT shot, quick, no wind-up, as fast as
  a slap (ticket 370). The slap's, gold, is the meter's peak as it turns (ticket 364, Sean: "I want the "perfect" shot to be
  at the peak of the triangle"): the PERFECT shot, the fastest in the game. Let go in a band, an armed shot (the rocket, the guided shot, the blast) is
  boosted too (364). Every shot leaves about 10 mph faster since ticket 365, passes as they were. From far out either can send the goalie the wrong way; aimed at its
  body it is saved. A plain shot from far out is never read late by luck any more. `docs/DESIGN.md`, "Perfect shots (#329)".
- **The goalie's read:** its reaction time counts from the start of the wind-up the goalie can see. A snap shot gives
  it almost none, a slap shot the most. This is what makes the three different.
- **Screens:** a skater between the shooter and the goalie hides the wind-up, so the goalie reacts late. That makes
  standing in front of the net worth something.
- **Tips:** a skater in front with the stick on the ice redirects a shot that passes close to the blade, about 20 cm.
  The new direction follows the tipper's crosshair, so a person aims the tip. Goalies react late to a tip. (Built so
  far for the Monk only, his passive, ticket 173: 0.9 m from his blade, exactly to his crosshair on the net.)
- **One-timers**: hold LT and a pass or shot reaching your stick goes at once (ticket 375, below), and pair with the snap shot: no wind-up, straight off a pass.

### The crosshair rule

**In the game.** The owner's rule from Slampipe: **the puck goes exactly where the crosshair is.** No aim assist, no
random spread.

- Crosshair on something (the net, a teammate, the ice; it looks through goalies to the net behind them, #269): the puck passes exactly through that point, along
  the ice if the point is on the ice, otherwise on an arc.
- Crosshair on open air: a lifted shot along the crosshair's line at the power you held.
- Nothing shows where a shot will go before it goes. Bots have no crosshair; they pick a target.
- Passes are A's (below): they go the left stick's way, not the crosshair's.

### Passing and one-timers

**In the game.**

- **In the game** (ticket 86): A passes. Hold it and let go: the puck slides along the ice exactly the way the left
  stick points from your skater (up is straight ahead, right its right), straight ahead with the stick centred. A tap
  is a soft pass (15 m/s); held 0.75 s it's a hard one (24 m/s). The owner: "get rid of the dash and switch it with
  pass. pass is based on LS input. LT is now only to shoot and takes no input from LS."
- **Drop pass** (ticket 298, the owner: "let's add drop pass though"): tap A with the left stick pulled straight back
  and the puck stays where it is for a teammate coming behind, while you skate on. Hold A and it's the pass back as
  before. Anyone can take the puck, opponents too; you can't have it back for a second unless someone else touches it.
  Bots drop it now and then when someone closes in from the front and a teammate is right behind.
- Hold A without the puck to block (ticket 154, Sean: "Implement a blocking action that crouches your character down
  to one knee in order to block shots easier."): your skater drops to one knee with the stick laid across the ice in
  front and stays down while you hold it; let go and it gets up. Down there it slows to a stop and turns slowly, but a
  shot along the ice or up to about chest height across a wider span than standing hits it (a high one goes over).
  Bots do it too when they stand in a shooter's lane. (Before, A without the puck called for a pass.)
- The puck bounces off bodies (ticket 338, the owner: "make it so the puck hitting a skaters hitbox deflects off of them"):
  a lifted shot off a chest or a head glances away, either team's, so shoot round people or over the small ones. Off an
  opponent it is a blocked shot for them. The Barbarian's charged shot still blasts the first opponent in its way.
- **One-timers** (ticket 348, the owner: "for one timers, make it so you have to actually time the arrival of the puck instead of
  making it automatic. If the puck is too far away you whiff."): hold LT without the puck to draw the stick back, and let go as
  the puck gets to you. It goes at once, exactly where the crosshair is; the nearer to the right moment, the harder. You have about
  a tenth of a second either side, less for a puck faster than a pass; the Monk has half as much again. Outside that, or with the
  puck out of reach, you swing at nothing and can't play the puck for 0.4 s. Still holding LT as it comes, you just take the pass.
  Bots time theirs too, and miss some, the easy ones most. Goalies slide at a limited speed, so a pass across and a one-timer beats them.
  For people that timing went with ticket 375 (Sean: "A tip in for a person makes more sense to just hold and it will instantly
  release for you"; the owner: "let's go with sean's idea on one-timers and tips, he's the hockey expert here"): **hold LT** without
  the puck and a pass or shot reaching your stick goes at once, at the crosshair, as hard as a perfectly timed one. Letting go early
  just lowers the stick (no whiff), spamming LT is no better than holding it, and a puck too far from your stick goes by. Bots
  keep the timing above.

### Directional passing (gone)

A Developer setting, off by default, until ticket 86 made every pass go the left stick's way on A.

- **Was in the game** (ticket 52): with the crosshair anywhere but a goal and the left stick pushed, the puck slides the
  way the stick points. The owner: "if the crosshairs are not aimed at the goal and there is input on LS, make the puck
  travel in the LS direction."
- **Was in the game** (PR 69): it works when the stick and LT are let go together (the game remembers the last firm push
  for 0.2 s), and in practice's Shooting drill. The owner (ticket 67): "directional passing didn't work in practice
  mode."
- **Was in the game** (PR 71): the stick's way is taken relative to the skater, not the camera. The owner (ticket 70):
  "i want it to go in the direction of LS exactly, relative to the character."

### Body checks

- **In the game** (ticket 165, Sean: "I also want a cooldown timer for hitting."): a small fist icon beside the
  crosshair counts the check's 1 s down and lights up when it's ready (see "Cooldown icons" under the class ability).

- **In the game.** LB / E without the puck (ticket 75): a lunge where the left stick points. The force is your speed into the other skater,
  less their speed away, weighed by size. A big hit sends them sprawling; a light one bumps. A miss leaves you sluggish.
- **Was in the game** (PR 61, Sean): the hit got its own button, X / E, before ticket 75 moved it to LB. The owner
  (ticket 54): "Make hitting a separate button from a poke check".
- **In the game** (ticket 75): the body check on LB, with five outcomes by force and size difference: nothing (bounces
  off), stumble, knocked back (the puck jarred loose), knocked down, or exploded (a cartoon puff, back on the ice 3 s
  later, ticket 157, on an end-zone dot in its own zone, ticket 131). A smaller skater never explodes a bigger one, at
  most knocks it down. The owner: "give advantage to heavier characters, so for example a light can never explode a
  heavy, and a heavy knocks down a light for an average impact."
- **In the game** (ticket 505): the body check is a cross-check, the stick shoved out in both hands. A lighter hit staggers
  the one it lands on: for half a second (a heavy a quarter) he can skate but not shoot, pass, check or use an ability.
  Sean: "It should also lock out actions for 0.5 seconds (maybe less, I'm not sure if that will be too strong). That should
  affect heavies less also."
- **In the game** (ticket 445): a hit shows which way it came from and how hard it was. A skater knocked down falls away
  from it: onto his back from the front, onto his front from behind, over his side from a side; one only rocked is thrown
  the same way and catches himself with a step. The nearer a knockdown was to exploding him, the further he's sent flying,
  up to 1.7 m up, tumbling loose like a rag doll, never twice the same (ticket 455), and he lands in a heap and a puff
  of snow, slides, and gets up from the way he lies. The Barbarian throws hardest (YEET!). He's down no
  longer than before. The owner: "Like if it barely doesnt kill you it sends you flying. It would be fun to see barbarian
  yeet someone".
- **In the game** (ticket 76): a check into the boards pins the skater (up to 2.5 s) and the puck squirts loose along
  the boards. A heavy pins a light longest. The owner: "body checking someone into the boards ties them up, again
  giving advantage to heaver players."

### Poke checks and the stick check

- **Was in the game.** Only the Dangler poked (A without the puck): a jab that took the puck off a carrier in front.
  Gone with the Dash (ticket 86).
- **Was in the game** (PR 61, Sean): every class poked, on RB / right mouse. Replaced by the stick check (ticket 77).
- **In the game** (ticket 77): the stick check on X / right mouse without the puck, swept the way the left stick
  points (straight ahead when centred), like the body check. If the blade touches the puck,
  it pops loose; the checker doesn't win it. The heavies reach furthest (1.9 m; a medium 1.6 m, a light 1.4 m)
  and the lights wait least (0.8 s; a medium 1.2 s, a heavy 1.6 s). The owner: "making contact with the puck will knock it
  loose", and (ticket 294) "similar to body check, should be determined by LS instead of RS. Light skaters should have less
  reach than heavies, but quicker recharge time."

A carrier in the middle of a deke or a puck across is easier to stick check if it goes toward the checker: deke away from a stick, not into it. The owner (ticket 294): "if i try to dangle to the left past a defender on my
left and he pokes me, that makes sense because i'm leaving the puck unprotected in front of him".

### Dekes and the spin-o-rama

**In the game.**

- **The deke** (X / right mouse with the puck): a quick jog to the side the left stick points, shoulders square,
  ending 1.6 to 1.9 m over (the lights furthest). The puck goes out wide on the blade. The owner (ticket 42): "Look at
  how dekes work in the nhl with respect to angle and distance. Then replicate that in this game."
- **Gone** with the Dash (ticket 86): **the spin-o-rama** (the Dangler, A with the puck), a quick spin of about 0.4 s,
  steered by the left stick, with the puck kept on the stick (Sean, ticket 4). Press shoot during it and the shot leaves
  as the spin ends. The owner (ticket 29): "he should be able to shoot the puck at the end if he presses the shoot
  button mid way."

#### Dangles: the puck moving round the body (RB with the puck; without it RB skates backwards, ticket 216)

**In the game** (ticket 218). The owner: "and this one for when you have the puck. leave RB as the skate backwards
button otherwise for now". All five are built as in the table below. A **tap** of RB (let go within 0.2 s) dangles by
the way the left stick points as RB goes down, relative to the skater: back, the toe drag; a side, the puck across to
that side; ahead, between the legs (the Rogue; for the others ahead or centred is the puck across to the
other side). **Held** past 0.2 s it is the shield, as long as it's held. The stick check hits the puck where it really
is, so a check aimed where it was misses. Between the legs was the Dangler's and, Claude's reading, the
Rogue's; with the Dangler hidden (ticket 242) the Rogue has it alone. Numbers and rules: `docs/DESIGN.md`, "Dangles". Bots tap one now and then against a stick check, and heavies
shield when pressed.

The stick check (X) now hunts for the puck itself, so where the carrier holds it matters. Dangles move the puck to
where the checker's stick isn't.

| Dangle | How | What it does |
|---|---|---|
| **Toe drag** | RB with the left stick pointing back | Pulls the puck back in close: a stick check aimed at where it was misses |
| **Puck across** | RB with the stick to the side | Moves the puck forehand to backhand (or back) in front of the skates, quicker than a deke but no skating step |
| **Puck shield** | Hold RB | Carries the puck on the far side of the body: slower, but stick checks from that side can't reach it. Pairs with a heavy class |
| **Between the legs** | RB with the stick forward (the Rogue only) | Kicks the puck through the skater's legs past a defender's stick; a short loose moment |
| **Fake shot into a dangle** | The meter's bottom fake, then RB | Today's fake gets a follow-up: the goalie or defender bites, the puck moves |

- **Dekes stay on X** with the puck. A deke moves the whole skater. A dangle moves only the puck, so the two chain:
  deke right, puck across left, shoot.
- **Reach:** each class's dangles follow its stick, so the lights' reach widest. That keeps the classes different
  in style, not strength.

### Dash (A, gone) and the class ability (Y)

- **Cooldown icons** (ticket 165, Sean: "The next thing I want to add is a small icon for using a power with a more
  visible cooldown timer. I also want a cooldown timer for hitting."): beside the meters under the crosshair, on the
  side away from your skater, the icon of what Y would do right now (a gold symbol on a dark round plate: without the
  puck the class ability, the bat, the arrow, the hammer, a snowflake for the freeze, the vines, the smoke bomb, the
  shield, the flurry's jabs; with the puck the with-the-puck ability, the blast's burst, the rocket puck, the holy
  light's sun, the mirrors' diamonds, the penguin, the guided shot's curve, the sneak attack's dagger, the burst's
  chevrons; one cooldown for both, so only the symbol changes) and a smaller fist for the body check; a skater without
  an ability has the fist only. While one recharges it dims under a dark sweep that unwinds clockwise, with the seconds left in the middle ("7",
  under 3 s "2.4"); when it's ready it flashes and lights up. Its button is under it (Y / V, LB / E). Each person's view
  has its own, in split screen too; none in goal. They replaced the thin gold bar (Claude's call).

- **Gone** (ticket 86): A is the pass now. The class moves it took with it are listed in
  [DESIGN.md](DESIGN.md), "Pass on A", for the owner to bring back as a Y ability or a passive if wanted.

- **In the game** (PR 72): Y (V on the keyboard) is the class ability. A's class move was renamed "Dash" then. The
  owner (ticket 62): "rename what is currently on A to "Dash", since that's what they are for the most part. "Class
  ability" will go to Y and be more like a fantasy ability." What the Dash did per class:
  [DESIGN.md](DESIGN.md), "Pass on A".
- **In the game** (PR 73): the first ability, the barbarian's bat swing. The owner (ticket 63): "take a slow, hard swing
  with it's stick like a baseball bat. if it makes contact with an opponent, it removes their head and they respawn at
  center ice after one second." (Now 3 s, ticket 157, on its own end-zone dot, ticket 131.) A wind-up everyone can see,
  about a second in all, 5.25 s between swings and 2.375 m of reach (ticket 282, the owner: "barbarian swing increase range
  by 25%, reduce cooldown by 25%"; 7 s and 1.9 m before). Never teammates or goalies, and not while carrying the puck.
- **In the game** (ticket 115): the Ranger's arrow. The owner: "Their active is drawing an arrow from their quiver and
  shooting an enemy with their hockey stick, which is also a bow (sort of like the barbarian's sword stick). The arrow
  travels fast, and if it hits it blows up small enemies, knocks down mediums, and stumbles heavies." Y draws an arrow
  from the quiver and raises the bow-stick (0.45 s, turning to the aim), then looses it at 45 m/s exactly toward the
  crosshair (a bot: at a puck carrier, leading him). On an opponent: a light skater bursts and is back on an
  end-zone dot in its own zone after 3 s (ticket 157; the same respawn as a head-off, ticket 131); a medium one is knocked down; a heavy one staggers (slowed, a
  wobble, keeps the puck). It passes teammates; a goalie's pads stop it, no harm done (Claude's choice: goalies stay
  out of the abilities); a miss sticks in the boards or the ice for a second. 10 s between arrows; not with the puck.
  Its passive (the owner: "faster speed on max-strength shots"): let go with the meter in its top 5% and the shot
  leaves at 42 m/s, faster than the Sniper's 38; anywhere else it's the Ranger's own 34 m/s or less.
- **In the game** (tickets 162, 198): the Ranger's rocket, Y with the puck. The owner: "Ranger - Extremely fast shot
  that loses less speed over time", then (#198) "make it power up the next shot rather than actually shooting ... I want
  ranger to be the steph curry of this game; you get a body on her at center ice or she'll make you pay". Y arms her
  next shot (a green glow on the blade; lost with the puck or a pass); that shot goes through the crosshair faster
  than it would without the rocket (ticket 278, the owner: "lower ranger rocket speed bonus on the shot by 75% for
  snapshot, 50% for wrist, and 25% for slap shot": from 26 m a snap leaves at 32 m/s, a wrist shot at 38 to 41, a slap at
  50; 50 for all of them before), keeps a fifth of its usual drag till it is touched or bounces, and the further out she
  shoots it the likelier the goalie reads it late: from 25-30 m about a third score at a set goalie, close in hardly more
  than the same shot without it. It spends the arrow's 10 s cooldown (Claude's numbers).
- **In the game** (tickets 123, 155): the Paladin's smite. The owner: "For his ability lets make him smite the area
  around him, knocking people back and knocking light players down." Y raises the stick overhead in both hands (0.4 s, a
  wind-up anyone can read; he can still turn toward the left stick in it) and slams it blade-first on the ice: a pillar
  of golden light shoots up where it strikes and a sun-shaped crack spreads across the ice in rays 4 m out, the reach,
  fading over about 1.5 s, with sparks (the owner's pick, look 2 of `docs/concept/paladin_smite.jpg`). Every opponent
  skater within 4 m of him is thrown straight away from him, hardest close in (9 m/s at his feet, 5 m/s at the edge, for
  a light; a medium 0.8 of that, a heavy half): a light is knocked flat (down 1.1 s) and loses the puck; a medium is
  knocked back (slowed and wobbling, as a body check's knock-back) and loses the puck when thrown 5.5 m/s or harder
  (within about 2 m of him); a heavy only stumbles and keeps it. Goalies and teammates are untouched; he keeps a puck he
  has. Since ticket 161 the smite is Y without the puck only. 10 s between smites. An icon beside the crosshair counts
  any class ability's cooldown down (ticket 165, below). Bots smite when two or more opponents will be in reach, or to
  free a puck (an opponent by him has it, or is nearest a loose one). Ticket 155 changed that (Sean: "The Paladin's
  ability only seems to work at a very short range. Make it so that when you use it very close they are killed (similar
  to how the barbarian works), but if they are further away (within the boundary of where the marks are on the ground)
  they are knocked away and lose the puck."): measured from where the stick strikes, within 1.5 m (Claude's number) an
  opponent's head comes off as with the barbarian's swing; out to the crack's rim at 4 m every opponent is knocked away
  and loses the puck, whatever its size; past the rim, nothing. A faint gold ring shows the kill ring and a thin rim
  crack the reach; bots smite to take a head too. Its passive (Claude's, the owner hasn't changed it): steadfast,
  can't be pinned against the boards. In the game, "pinned" is the body check's pin (ticket 76): a check that would pin
  him is shrugged off instead: he braces against the boards, wobbles, and keeps his speed and the puck; the checker
  bounces off. In open ice he takes checks like any heavy. All numbers are Claude's.
- **In the game** (ticket 164): the Druid's penguin, his Y with the puck. The owner: "Druid - shape shift into a penguin
  that has increased basic stats". In a puff of leaves and feathers he turns into a stocky rockhopper penguin with a
  feather crest and an antler-and-leaf crown (the owner's pick, look 2: `docs/concept/druid_penguin.jpg`; the Realm's
  navy with a blue scarf, the Greenskins' grey with an orange tabard), keeping the puck and his staff-stick. For 6 s
  his top and sprint speed, acceleration, turning, shot power, stamina and weight are 15% better (harder to knock down
  or off the puck); he stays a medium. Knocked down he turns back at once, and at a faceoff. His next Y is 11 s
  after the shift (16.5 s after the roots: ticket 281, the owner: "druid roots increase cooldown by 50%"); without the puck Y is still the roots. Bots shift as they carry the puck into the offensive zone. All
  numbers are Claude's.
- **In the game** (tickets 161, 177): the Paladin's holy light, his Y with the puck. The owner: "Paladin - cannot be
  knocked down, exploded, poke checked, or bumped for 2 seconds as he's filled with holy light". For 2 s he glows gold
  (an aura round him, a halo on the ice) and skates on with the puck: body checks bounce off him whatever their force
  (no stumble, knock-back, knockdown, explode or pin), stick checks can't knock his puck loose, and skaters bumping into
  him bounce off without moving him. It shares the smite's 10 s cooldown. Ticket 177 (the owner: "he should shrug these
  off too. he shrugs off everything for 2s"): the class abilities can't get at him either (an arrow glances off, roots
  can't trip him, a swing can't take his head, a smite can't throw him); only the Sorcerer's freeze, which acts on the
  puck, still takes it off his stick. Bots use it carrying the puck when an opponent closes in.
- **In the game** (ticket 126, the active changed in ticket 159): the Sorcerer's freeze and magic attraction. The owner,
  in ticket 159: "let's update mage so her active is different. let's have her freeze the puck for a moment if she's
  within a short range. handlers lose control and it can't be picked up until it's unfrozen." (Her first active, in
  ticket 126, was an ice wall.) Y (only without the puck), with the puck within 3 m of her (ticket 279, the owner: "sorcerer freeze reduce range by
  25%"; 4 m before): it freezes where it is at
  once. Whoever had it loses it; it stops dead on the ice; for 1.5 s nothing moves it and nobody takes it, the goalie
  included; then it thaws, loose and still. Out of range, nothing happens and no cooldown is spent. 15 s from
  a freeze to her next Y (ticket 303; 10 s before). Bots freeze an opponent's puck in reach, never their own team's. It looks like an ice flower:
  crystal petals snap shut round the puck, shiver as the thaw nears, then spring open and shatter (ticket 257, the
  owner's pick, look 2 of `docs/concept/freeze_puck.jpg`). Its passive (ticket 126, the owner: "let's make her have a longer range for
  picking up the puck (with magic attraction)"): a loose puck on the ice within 2.5 m of her blade (everyone else's
  reach is 0.6 m) slides to her stick along a wavy ribbon of pale blue magic with sparkles (the owner's pick, look 2),
  gently, in about half a second; never a puck on a stick, in a goalie's hold or frozen, nor one in a crease, in the air
  or going faster than 9 m/s (passes and shots go by). All numbers are Claude's.
- **In the game** (ticket 163): the Sorcerer's mirrors, her Y with the puck. The owner: "Sorceress - make two mirror
  copies of the sorceress near her on either side, all facing the opposing net. moving LS left or right will switch her
  to that side, while moving it forward or neutral will have her remain. the mirrors copy her moves exactly, but only
  the true one has the puck." Three of her stand in a row across the ice, 3.5 m apart (ticket 303; 1.75 m before), all facing the net; the left
  stick picks where the real one stands (left, right, or the middle for forward or centred). The copies move exactly as
  she does, each with a puck on its stick, but only hers is real: her shot is the only shot. A body check or stick check
  on a copy goes through it and pops it. They last 4 s, or until she shoots, passes or loses the puck. Her name tag and
  the puck marker hide meanwhile. Bots use it carrying into a defender, and a defending bot guesses which one to chase
  (the real one 40% of the time). Her next Y comes 10 s later, against 15 s after a freeze.
- **In the game** (ticket 131): where a skater comes back after losing its head, bursting from a body check or bursting
  from an arrow. The owner: "exploded/decapitated players now respawn on their defensive dots rather than center ice".
  Three seconds after it's taken out (ticket 157; it was one second) it stands on one of the two faceoff dots in its own
  end, facing up the ice: the dot on the side of the ice where it fell (Claude's choice: easy to predict, and you come
  back near the play you left). If someone stands on that dot, the other one; if both are taken, a spot beside one,
  toward the middle. A person's camera goes behind them there at once, as at a faceoff. Before ticket 131 it was the
  centre dot. So a big hit or a head-off now costs the victim the trip back up the ice, and puts a defender back in
  front of his own net.
- **In the game** (tickets 160, 141, 156, 173, 174, 175): the barbarian's blast shot, the Druid's roots, and the Monk's,
  the Rogue's and the Cleric's abilities. Each is on its class page.
- **In the game** (ticket 301): concentration. The owner: "I also like concentration for "channeled" actives. If a ranger
  charges her shot, or a mage freezes a puck, knocking them to the ground or blowing them up ends the spell." What a
  skater holds up after casting it ends the moment she's knocked down or killed: the Sorcerer's frozen puck and mirrors,
  the Druid's roots, the Cleric's shield on a teammate, and the charged next shot of the Ranger, the Cleric and the
  Barbarian. The wait stays spent. A stumble, a bump or a pin doesn't end anything. A ring of magic snaps in two over the
  caster, so everyone sees why. Claude's choices: the Rogue's smoke, the Monk's burst, the Druid's penguin (it already
  ended on a knockdown), the Paladin's holy light and a shot already in the air are left as they were.
- **In the game** (ticket 302): how a computer Monk plays. The owner: "have him use his Y to dislodge pucks more often, use
  his "with puck" Y to get breakaways, and when his team is in the offensive zone he like to stand in front for tip ins."
  He flurries when a teammate would get the freed puck, bursts when nobody can cut him off on the way to the net, and
  stands in front of the net with LT held while a teammate with a clear lane shoots low at his stick. With a heavy beside
  him, the heavy takes the point (Claude's choice).
- **Planned, ticket 176**: the Shaman, in the Fighter's place. Its abilities are waiting for the owner's design.

### Goalies

**In the game.** The computer plays any goal nobody took. A person can play goalie: the owner (ticket 103): "add a
goalie mode where the user can play as the goalie". Take the goal on the join screen (each side's fourth spot),
or practice's Goalie drill. In goal you slide across the crease with the left stick and flick the right stick toward a
corner for a save: glove, blocker, either pad or the five-hole. Cover a loose puck in reach for a whistle; with the
puck held, pass it out (A) or clear it high and hard (LT), or freeze it for a faceoff. Hold it past 3 seconds and the
whistle goes. The camera sits behind and above your own net. Online too; if a person in goal leaves, the computer takes
the goal back. Controls: section 4, "In goal".

- A goalie slides across its crease to stay between the puck and the net, at a limited speed: move the puck to score.
- Shots hit its body and rebound. It saves with its limbs (ticket 104, the owner: "goalies can try to make saves top
  right, bottom right, top left, bottom left, or "5 hole" by moving their limbs in that direction"): five save moves,
  the glove up to the top left, the blocker up to the top right, a pad kicked out along the ice to the bottom left or
  right, and the pads closed on the five-hole. A save only happens where a limb (or the body) really is at that moment:
  a move takes 0.1 s to get out, holds, then comes back, and it can't start another until it's done. The computer's
  goalie starts its move a moment after the shot (about 0.18 s) toward where it reads the puck is going, and sometimes
  misreads it, so a quick shot from close in, or one to the corner it guessed wrong, goes in. Only the glove catches
  (and a high shot into its chest); the blocker turns a puck away to the corner. Bots' shots: about 75% saved.
- With the puck behind the net it hugs the near post and tracks the puck along the goal line (Sean, ticket 1). With the
  puck in the corner or near the goal line it stands on that post, on its feet, never outside it (ticket 352).
- **In the game** (ticket 105): it steps out to cut the angle. The owner: "goalies can move further out of the paint
  towards the shooter to cut off the angle where beneficial". With an opponent carrying the puck between 4 and 16 m
  out, it comes out along the line from the puck to the middle of its net, up to the crease's edge (2.4 m out), most
  from 7 to 12 m. It comes out less when a pass across to an open shooter would beat it back, when the carrier is
  skating across too fast to follow, and never within 2.2 m of him; it shuffles back in as he closes, skates by or
  passes. Save % stays near the target (further out, 2.8 m, it covers nearly every shot and saves 83%).
- **In the game** (ticket 356): it reads the skater. The owner: "I'd prefer if the goalie tried to match or predict the
  skater like a human. Then the shooter can maybe play a mind game, slow down, and shoot the other direction." It goes
  across with a carrier, where his skating was taking him a moment ago (0.2 s). Keep going and it is there with him.
  Brake or cut back and it slides on past him, then pushes back; meanwhile the side it left is open, from close in about
  three times in four and from 8 m about half the time. Stop dead and it plants where it slid to and edges back. Speed
  up and it falls behind, as it always did. It falls for a fake once: fake again within 1.5 s and it stops guessing and
  just goes with you. Moving only the puck (a dangle, a deke) doesn't send it.
- **In the game** (ticket 106): it leaves its net for a loose puck. The owner: "goalies can exit the paint briefly to
  collect a puck that was shot down the ice. they choose to do this when no other players are near." When a slow
  puck slides into its end (up to 12 m from its net, round the back of the net too) and it would get there before
  any of its teammates and well before any opponent, it skates out (slower than any skater), stops it, and leaves it
  dead for a teammate close by, passes it to an open one, or clears it off the boards and out. Then it skates straight back (it used to get stuck beside its post after a puck behind the goal line: Sean's
  ticket 328, fixed). If an opponent closes in on the way out, it turns back. In bot matches it
  happens rarely (bots crowd every loose puck); it is meant for pucks people dump in.
- **In the game** (ticket 352): it plays an easy puck, such as a long dump along the ice, instead of kicking it out like a
  shot. The owner: "they don't handle the puck realistically on dump ins". It stops it dead, then freezes it only if an
  opponent is about a second away and it is in front of its net; otherwise (behind its net or out of its crease too) it
  leaves it for a teammate, passes it where no opponent can step in, or clears it, never into its own net.
- **In the game** (ticket 347): the computer's goalie follows a curving shot (the Cleric's guided one), but less surely. The
  owner: "I want a very curvy shot close to the net to be hard to stop. But a shot from the opposite goal should be
  stoppable". From 4-6 m a hard curve beats a set goalie about three times in four, from 8 m about four in ten; from
  18 m he stops about nine in ten and from further out every one tried. He also goes for any other puck on its way into the net, so passing (A) the puck at a corner is no
  longer a goal he watches.
- It catches high or soft shots and, with an opponent close, covers a slow loose puck. The owner (ticket 7): "the goalie should try to cover
  the puck if they stop it and it is slow enough to be within reach". Either one blows the whistle.
- The net is scaled to our big goalies. The owner (ticket 11): "The goal should be larger, with approximately the same
  ratio of open net."
- **In the game** (PR 58, Sean): a save % report. The owner (ticket 55): "trying to maintain the goalie having around a
  75% save chance makes sense". It measured the bots' goalies at about 68%; the save moves (ticket 104) were then tuned
  to about 75%.

### Faceoffs and match rules

**In the game.**

- The owner (ticket 28): "I want to add faceoffs that happen when one of these things happen. A goal is scored, the
  goalie catches the puck, or the goalie covers the puck after a rebound."
- At the start and after a goal: centre ice. After a catch or cover: the whistle, a one-second pause, then the end-zone
  dot on the side the puck was frozen. The puck drops and the centres play the draw (below).
- The draw (ticket 167: "make a mini game for the faceoffs. whichever center taps X soonest after the puck hits the
  ice wins control"): the moment the dropped puck touches the ice, NOW! flashes and it clacks. The first centre to tap
  X after that wins the puck on their stick. Tapping before it lands is a jump: TOO SOON!, locked out for 0.3 s, and
  every tap meanwhile starts that again, so mashing loses. Nobody taps within a second: the puck lies on the dot and
  the first stick to it has it (always so in practice). Bots react in 0.20 to 0.35 seconds, a light a touch quicker,
  a heavy a touch slower. The HUD says who won and how quick, and the play log keeps every reaction time. The
  numbers are Claude's.
- Aiming the draw (ticket 299: "LS is direction and X is still to win"): the winner's left stick at the tap picks where
  the puck goes. Back: to the defender's stick. Left or right: to the teammate on that side. Forward: loose past the
  other centre, who can't take it for a second; a gamble, the winner still has it three seconds later a bit less than
  half the time. Centred: on their own stick, as before. Bots mostly go back, sometimes to a wing, and forward now and
  then in the end they attack.
- 3-minute matches; a tie goes to sudden-death overtime.
- No penalties. The puck never leaves the rink: over the glass stand magic walls, a faint row of runes that flares where
  a puck hits it and rings like a bell (ticket 484).
- Icing and offside (ticket 107: "add icing and offsides as toggles in developer settings"): off by default, the
  arcade game. Turned on from the Developer page, they are the real rules made simple for 3v3. Icing: a puck shot or
  passed from your own side of the red line that crosses the far goal line untouched; the faceoff is in your end.
  Offside: carrying the puck over the blue line with a teammate already over it is called at once; passing or shooting
  it in is a delayed offside, called if an attacker then touches it in the zone and waved off when everyone tags up
  (skates back to the line); the faceoff is just outside that blue line. Never in practice; online, the host's
  settings rule. The HUD says ICING or OFFSIDE and the referee's whistle blows. Bots hold at the line and tag up.

## 6. Modes

### Match

**In the game.** Everyone at the PC joins on the join screen and picks a side, a spot and a class, the screen splits, and bots play the rest. Each
person picks the hand they shoot from. The owner (ticket 44): "Let players choose if they want to be left or right
handed in the pregame screen."

**Goal replays.** The owner (ticket 89): "for goals, add a brief replay with slow mo near the end". After a goal the
GOAL! banner shows on the live ice for a moment, then a replay of the three seconds before the goal from a camera low
on the side of the ice, following the puck; it slows to a third of the speed for the last second as the puck goes in.
"REPLAY" shows in the corner, and any button skips it. The score and clock stand still; the faceoff follows. In split
screen everyone watches the one replay; online each PC shows its own. Not in practice.

**The box score.** The owner (ticket 295): "Let's add some rocket league style scoreboard and box score to the game.
track things like shots, shots on goal, goals, assists, kills, blocks, and steals. All of these contribute to a total
score (not the game score) to show your impact on the game." Hold Back (Select) or Tab in a match for the scoreboard:
both teams, everyone's counts and score, the best first, people's lines lit. The final score shows the same table with
the MVP marked, the best of the winners. "+100 GOAL" pops up beside your own crosshair as you earn it. A goal is worth
100, an assist 50, a kill 30, a block 30, a save 25, a steal 15, a shot 10 and 10 more on goal. Not in practice. What
counts as what: [DESIGN.md](DESIGN.md), "Box score".

**Hats for a hat trick.** The owner (ticket 300): "Let's also add hats for a hat trick." A skater's third goal of the
match (and the sixth, the ninth) and the crowd throws its hats on the ice: wizard's hats, feathered caps, straw hats,
jester's caps and iron helms tumble in over the glass from the stands all round, with HAT TRICK! and the scorer's name
on the screen and a bigger roar. The replay waits for them, then they lie on the ice a moment before the faceoff clears
them. Anyone can have one, bots and goalies too; own goals don't count, and there are none in practice.

### Tournament

**In the game, barebones** (ticket 306, the owner: "Go ahead and make a barebones version of the tournament"). LORDS' TOURNAMENT
behind PLAY on the front menu: pick your class, two teammates, a faction and one of eight lords, then play five rounds through a
bracket of 32 lords' teams. One loss ends the run; win the final and your lord wears the crown. The bracket shows the next
rival's classes and its stars, one to five, for strength, skill and teamwork; the other matches are simulated. The run is
kept between matches, and a match left midway starts over. People on other pads, or friends online (ticket 318), can play
the teammates. The start screen also picks how good the bots are for the whole run (Expert to Easy, on top of each
rival's stars), and between matches everyone picks the class of the skater they play (ticket 330, Sean: "Players should
be able to select bot difficultly and everyone should be able to select characters when in hosted tournament mode").
The names, crests, teamwork rule and star strengths are Claude's; how strong the stars are is
only roughly measured. Details: [DESIGN.md](DESIGN.md), "The tournament (#306)".

**The camp** (ticket 312, the owner: "make it like everyone else is betting on games and we make more for winning as the
underdog"). After every win but the last you camp for the night: three skaters around a fire, sticks in the snow, and a
travelling goblin with his wares on a cart (ticket 313):

![The camp](ui/tournament_camp_1920x1080.jpg)


- **The crowd bets on every match.** The bracket shows its odds. A win pays at those odds: about 60 gold when you were the
  clear favourite, 100 at even money, 200 at 3 to 1 against you, 300 at 5 to 1.
- **Coins for your play:** one gold for every five points of your total score, and 25 more if you were the best on the ice.
- **Cards:** three for you and three for your teammates. Buy one of each, or deal new ones for 25 gold. What you don't
  spend is kept. Cards last until the tournament ends.

| Rank | Price | Cards |
|---|---|---|
| Common | 60 | Whetstone (4% faster), Ox-hide Guard (15% heavier), Full Waterskin (sprints 30% longer), Hare's Foot (up to speed 15% quicker), Keen Edges (turns 15% tighter), Oaken Shaft (shoots 8% harder) |
| Fine | 100 | Sands of Haste (Y ready 25% sooner), Quicksilver Grips (checks ready 35% sooner), Winged Skates (sprints 9% faster), Giant's Draught (30% heavier, shoots 5% harder), Dragon's Breath (full-power shots 15% harder), Smith's Bellows (breath back 70% quicker) |
| Royal | 160 | Another class's passive: Calling Gauntlet (Sorcerer), Bramble Shield (Druid), Thief's Ring (Rogue), Prayer Beads (Monk), Oath of the Wall (Paladin), Veil of Silence (Cleric) |

Rivals camp too: each night makes them about 1% better at everything. All these numbers are Claude's first guesses, not
measured yet.

### Practice

**In the game.** Alone on the ice with the puck and both goalies. A Drill row picks **Free skate** (the whole rink),
**Shooting**: shots from the spot between the end-zone dots, put back after each one, with a shot count, or
**Checking**: three dummies of the other team to hit. The owner
(ticket 35): "make a practice mode which is just shooting from a spot between the dots and you reset after each shot.
In the practice mode also show the arc of the shot". In both drills a gold line traces the last three shots' flights,
only once each shot is over.

**Checking.** The owner (ticket 87): "make a practice scenario for testing. Put one enemy dummy against the boards so
I can practice checking against the boards. have one skating top speed back and forth, up and down the rink in a line.
have one dummy stationary near center ice." One dummy stands with its back to the side boards in the zone you attack;
one sprints flat out up and down the rink on a line, turning round at each end; one stands just past centre ice facing
you. Dummies only skate: they never chase, check or take the puck. Hit them with the body check or the stick check like
anyone else; a body check into the boards pins the boards dummy there; a dummy knocked down, pinned or burst gets
free and skates back to its place. The HUD says CHECKING.

**Goalie.** You in goal (ticket 103). The other team's Ranger carries the puck to one of ten spots round the zone and
shoots at a random place in the net at a random power, then the next spot. The HUD counts saves and goals, and a
word says SAVE, GOAL or WIDE after each shot. Not yet: a shooting drill against a person in the far net.

**Tip-ins, Passing, One-timers.** The owner (ticket 199): "make some quick practice modes for tip ins, passing, and
one-timers. that will help me fine tune those parts of the game." Your own teammates stand in as dummies; each drill
loops by itself with a count on the HUD and a word after every rep. **Tip-ins**: you stand in the slot; a teammate on
the blue line winds up (SHOT COMING) and shoots low at your stick. The Monk tips it toward his crosshair; anyone
who lets go of LT as it comes one-times it. The HUD counts tips in, tips saved and misses. **Passing**: two teammates on new spots each
time, one marked TARGET; pass to it with A. The HUD counts catches and misses and shows the pass's speed, and the
target passes it back. **One-timers**: a teammate passes across to you from a new spot each time (PASS COMING); hold
LT and let go as it gets to you to one-time it. The word after each says how early or late you were. Goals, saves, wide and fumbles
(whiffs among them) are counted.

**Puck back.** In practice, Back (the gamepad's Select) or G puts the puck on your stick wherever you are: out of a
goalie's glove, out of the net, from down the ice. Play goes straight on. The owner (ticket 85): "in practice tool,
pressing select brings the puck back to you". In practice Back no longer pauses; Start and Esc do. In a match Back
is the scoreboard (ticket 295).

- **In the game** (PR 60, Sean): the controls list moved from the bottom to two columns down the sides. The owner
  (ticket 57): "That space is currently over flowing and hard to read."

### Online

**In the game.** The owner (ticket 17): "add simple multiplayer like we did with slampipe". One PC hosts; others join
by address, each keeping its couch and split screen. Everyone needs the same version (ticket 350). A PC that goes quiet is replaced by
bots. Setup: the README, "Playing online".

### Play logs and testing

- **In the game.** Each session a person plays is logged and can be summarised; bots play whole matches to check
  every change.
- **In the game** (ticket 68): logs as complete as Slampipe's. The owner: "make sure there's
  logging like we have in the basketball game if it doesn't yet exist."
- **In the game** ([ticket 78]): a class balance checker: one-class bot teams against each other, then mixes. The
  owner: "So 3 teams of all one class vs each other, then different mixes." Its numbers: section 3, "How even they are".

## 7. Arenas

- **The rink. In the game.** About NHL shape: 67.5 x 29.25 m, rounded corners, boards and glass, NHL markings.
  Sean's PR 59 made it 12.5% bigger than the first 60 x 26 m, set by one number; nets, goalies and skaters kept
  their size. The owner (ticket 56): "The rink seems a bit small compared to the skater's speed. I like the speed, but
  maybe scale up the whole rink by around 10% or 15%".
- **The castle courtyard. In the game,** the default. A frozen courtyard in a mountain fortress at dusk: stone stands
  with a painted crowd, braziers, team banners, a keep behind one end and a gatehouse behind the other.
- **The Rowdy Alehouse. In the game.** The owner (ticket 51): "a rink in the middle of a giant tavern with two
  levels. in the background are bars, patrons, tables, etc." A timber hall with a gallery, corner bars, hearths, a
  bard and 50 animated patrons round the same rink. Chosen in Settings or on the join screen; online, the host's.
- **The elven galleries. In the game** (ticket 203, the owner, of the concepts: "#2 for the pictures looks amazing! i
  love the river running under the rink"). Two tiers of white arched galleries with lantern-holding elves, an avenue of
  great trees, and a stream under the rink. Chosen the same way.
- **The ice. In the game** (ticket 185, the owner: better looking ice, then "let's add all 3 and have the ice selectable
  in settings"). Four looks in Settings' Ice row, in every arena: Classic (the default), Polished arena ice, Worn game
  ice and a Frozen lake. Changes at once, mid-match too; online, the host's.

## 8. Art direction

**In the game**, as rules for everything new:

- **Medieval fantasy only:** wood, iron, stone, banners, torches. Nothing modern.
- **One clear idea per object.** No random scatter of props.
- **Actions read:** a check visibly lands; a shot looks like a shot.
- **The D&D characters as they are,** soft and hand-painted, with team colour as shading. The owner (ticket 49):
  "players now have these weird colored blobs on them ... please get rid of them."
- **Hands on the stick.** The barbarian holds his low, from the owner's photo (ticket 38): "I want them to hold the
  stick like this". Left-handed skaters are mirrored.
- **Concept art first** for a big visual change: the castle, the tavern and the barbarian's stick were each picked
  from three pictures.

Not planned yet: more factions, set plays. (Goal replays came with ticket 89, section 6.)

## 9. Sound and music

**In the game.** The Frostbreak Theme, the owner's own track (ticket 250: "add this as the default option for the game
music"), four other soundtracks (folk rock, war drums, celtic punk, castle rock) and four takes of every sound, to
compare in play: Settings, Music 1-5 and Sound set 1-4; [the sound board](sound_board.html) plays them side by side.
The owner (ticket 247): "put the sounds in there so I can listen to them, choose my favorite, and have that reflected in
the game". `design.bat` opens the design page with saving on: a favourite picked there for a sound always plays, whatever
the sound set, and a running game follows within a second. The picks are this PC's own until they are made the default.
Strides, stops, shots, hits, the horn and a crowd that swells on a goal, quieter the further from your skater. They
are made with ElevenLabs, a paid service, so new ones need a yes first.

**In the game.** Every class speaks (ticket 246), the owner: "make voices for each class. things like scoring a goal,
taking a hit, stealing a puck, etc." Sixteen voices, one for each class and side, and one for each goalie: the Realm's
Barbarian is a booming Norseman, the Greenskins' Sorcerer a goblin who could not be less impressed. A goal always gets a
shout from the scorer; hits, falls, abilities, steals and saves only now and then, one voice at a time, none in a
replay. Settings has a Voices volume (0 turns them off).

**The announcer.** The owner (ticket 428): "let's add a few announcers ... One will sound like medieval english, one will
sound like Elvish and be unintelligible." A herald calls the match in short pieces: "The Ranger shoots... scores!",
"Passes to the Orc", "Off the post!", "The match is ended! The Greenskins win the day!". Two packs, Medieval English and
an Elvish nobody understands; Settings picks one, a random one each match, or Off, and a match keeps its pack (online,
the host's). It never talks over itself or the skaters.

## 10. Releases and the updater

**In the game.** The first release, build 380, came out on 14 Dec 2026 for Windows and the Steam Deck. The owner (ticket
9): "create a simple update function so that the game downloads the latest version when out of date with github".

- For friends (ticket 350): one page to share, https://munkeemann.github.io/fantasy-hockey/play/ , with an installer. Every
  merge to master that changes the game is tested, built and published by itself ([DESIGN.md](DESIGN.md), "Releases and
  updates"). The owner: "I want this to be as friendly as possible to non-technical people."
- The game looks for a newer version quietly, at the start and now and then on the front menu. When there is one, a board
  there says so, with UPDATE on it: it downloads, checks, swaps in and restarts, never mid-match. If anything fails, the
  game stays as it was.
- The Steam Deck build (ticket 237) has UPDATE too: it swaps the new build in, then the button says QUIT TO FINISH, and
  you press Play in Steam again.

## 11. What's coming

Only what isn't in the game yet. What is in it is in sections 2 to 10.

| | What | Status |
|---|---|---|
| ticket 176 | The Shaman, in the Fighter's place: waiting for the owner's design | planned |

## 12. Campaign and progression

**Planned.** The owner's idea (16 Dec, ticket 304). The barebones tournament (ticket 306) and its camp (ticket 312) are built (section 6); the pictures are mockups. What is the
owner's and what is Claude's is marked.

> "The core is a 32-team, 5-round hockey tournament. Each team belongs to a different lord, and the winner becomes king
> of the realm. You start a campaign by picking your character, your two teammates, and a lord."

The story behind it (the owner, ticket 82):

> "The lore and story of this game is that the realm is rife with conflict, with multiple factions vying for power.
> but instead of waging war and losing lives, each faction will participate in a hockey tournament with the throne as
> the ultimate prize."

### Starting a campaign

![Mockup: choosing your skater, two teammates and a lord](concept/campaign_start.jpg)

- You pick three things: your own character, two teammates, and the lord you play for.
- **Claude's suggestion for the lord:** a crest, a colour and one small gift for the whole run, such as a third more gold
  for beating a stronger team, or a first look at the next two opponents. The gift should change how you plan, not how
  hard you shoot.
- **Claude's suggestion for the art:** eight lords to choose from, with a portrait each. The other 24 need only a crest,
  a name and one line.

### The tournament

![Mockup: the bracket, 32 crests and one crown](concept/campaign_bracket.jpg)

- 32 teams, five rounds: 32, 16, 8, 4, 2. Lose and you are out; win five and your lord is king.
- Games between the other teams are simulated quickly (the owner). **Claude's suggestion:** a result drawn from the two
  teams' strengths, with a score to read on the bracket, rather than bots playing it out unseen.
- About five minutes a match with faceoffs and replays would make a full run roughly half an hour (Claude's guess, to
  be timed).

### Rival teams

![Mockup: scouting the next opponent](concept/campaign_scout.jpg)

> "Rival teams are randomized in terms of strength and composition. One opponent may be a bunch of weaklings with low
> stats and no synergy, another may be elite players who complement each other well. [...] We expect earlier rounds to
> have weaker opponents, but sometimes the first game may be against the hardest team."

**The bracket does this by itself.** Claude simulated 40,000 random draws. Strong teams tend to win their simulated
games, so the teams still standing get harder without any rigging. It depends on how often the better team wins, so
each number is a range:

| Round | Your opponent's place among the 31 rivals, on average | Chance that it is the strongest of all |
|---|---|---|
| 1 | 16th | 3% |
| 2 | 11th to 13th | 5 to 6% |
| 3 | 8th to 11th | 8 to 11% |
| 4 | 5th to 8th | 13 to 21% |
| Final | 3rd to 6th | 19 to 36% |

What could make a team strong or weak (Claude's suggestion):

- **Strength:** their stats, a little under or over the class's own.
- **Skill:** how well the bots play. Expert, Hard, Normal and Easy are in the game already.
- **Teamwork:** how well the three classes fit. A front man with a shooter at the point is a pair; three Rogues are not.
- You see all three before the match, and beating a stronger team pays more.

### Two paths for getting stronger

The two the owner started from; the game takes both (below).

**Path one, roguelite (the owner's).** Between rounds you spend experience and gold: raise stats, shorten cooldowns, pick
up gear, improve an ability or swap it for a better one. It all ends with the run.

![Mockup: spending gold between rounds](concept/campaign_rogue.jpg)

**Path two, a lasting character (the owner's).** Growth happens on the character, outside the tournament.

> "When I play D&D I don't level up in the middle of combat; i level up when at the end of the night while we're
> camping. In order to maintain parity, it could be something like each round your character improves, but leveling up
> widens the selection of your choices."

![Mockup: levelling up at camp, which opens new choices](concept/campaign_camp.jpg)

### The path: both, each with one job

**Decided by the owner** (16 Dec, ticket 304): Claude's split of both paths. Gold buys power for one run, experience buys
choices for good. The details under the table are Claude's, to be tuned in play.

| | Gold | Experience |
|---|---|---|
| Earned | In the tournament: a win, an upset, your score on the scoreboard | Every match, won or lost |
| Spent | At camp, on the night between two rounds | After the tournament, as levels |
| Buys | Power: a stat, a shorter cooldown, gear, a better ability | Choices: new cards that can turn up at camp, new abilities to start with |
| Lasts | Until the run ends | For good |

- **It stays fair.** A level 20 character starts a tournament exactly as strong as a level 1 character. It has more
  kinds of cards to find, not better ones, and everyone is offered three at a time.
- **It fits the D&D rhythm.** The night between rounds is the camp, so nobody grows in the middle of a fight.
- **Only four nights.** Five rounds leave four chances to grow, so each must feel big. Two picks a night, one for you and
  one for a teammate, gives eight in a run.
- **Rivals grow too:** a team that gets through a round picks a card as well.
- **Losing must be worth something.** At a 60% chance a match, a run wins the crown 8% of the time and ends after 2.3
  matches on average; at 80% it is 33%. So experience comes from every match, and the lord could grant one second
  chance a run.
- **Never for sale:** aim. The puck goes exactly where the crosshair is, for everyone, at every level.

### The nearest game: Tape to Tape

The owner (16 Dec, ticket 306): "also note that this may veer into Tape-to-tape's territory as game, even though the core
gameplay is different."

[Tape to Tape](https://store.steampowered.com/app/1566200) is a roguelite hockey game on Steam, rated Very Positive. By its
store page you choose your path through a campaign, hire unique players, find synergies between them, pick abilities,
bribe referees and visit a shop, the Blademaster. It plays with friends on one couch, not over the internet on its own.

So "a hockey roguelite" is taken as a pitch. What is ours (Claude's reading), to lean on when a choice comes up:

- **The play itself:** behind the skater's shoulder, aiming every shot, with classes that cast spells and take heads off.
- **A bracket, not a route:** 32 lords, one crown, and you can see who is left and how strong they are.
- **You stay the same hero:** their draw is hiring a squad; ours is one character whose choices grow from run to run.
- **Online:** friends in one campaign, and one day a bracket of people.

Leave to them: a map of stops to pick from, referees to bribe, a roster of odd hired players.

### Online

> ""Quick play" would be individual matches, "Tournament" would be 32 teams vying for the crown."

- **Quick play** is today's online match: no upgrades, everyone equal.
- **Tournament**, in steps (Claude's suggestion). **In the game** (ticket 318): up to two friends take the two teammate places
  in your run, with INVITE ONLINE on the bracket. They see your bracket and campfire, and may buy the card hung up for
  their own skater from the shared gold; the host does the rest. Then
  several teams of people in one bracket, with bots filling the rest of the 32.
- A bracket of people needs things today's online play doesn't have: many matches at once (now one PC hosts one match),
  and something to do while the slowest match finishes. A full one would be 96 people.

### What to build first

Claude's order. Each step is playable, and the first shows whether the idea is fun before the rest is paid for. Steps 1 (ticket 306),
2 (ticket 312) and 5 (ticket 318) are in the game. Sizes: S
under an hour, M a few hours, L a day of rounds, XL more.

| Step | What | Size |
|---|---|---|
| 1 | Pick three skaters, a bracket of random rivals, simulated games, five matches and a crown. No upgrades | L |
| 2 | Camp: gold and three cards a pick | L |
| 3 | Lords: eight to choose from, crests and gifts | M |
| 4 | Levels that open new cards and abilities, saved between runs | L |
| 5 | Friends as teammates, on the couch and online | M |
| 6 | The online tournament | XL |

### Open questions

- **Losing:** does one loss end the run, or is there one second chance?
- **Your teammates:** do they stay the same three all run, or can you swap one at camp?
- **Factions and classes:** can any lord field any class, or does each have its own list? Today every class has a body
  on both sides.
- **Goalies:** do they get stronger too, or stay the same for every team?

## 13. Bigger ideas for later

**Ideas, Claude's, for the owner to pick from; none is decided or built** (tickets 108 and 296). The owner: "also think
about other hockey mechanics that are missing from the game, and how we could add them. do the same for D&D." Nearly every
pad button is taken, so each uses a button's free moment, or the D-pad, which does nothing during a match. The puck still
goes exactly where the crosshair is. Size is the work: S under an hour, M a few hours, L a day of rounds.

### Hockey

| Mechanic | How it would work | What it adds | Size |
|---|---|---|---|
| **Tips for everyone** | In front of their net, hold LT as a teammate's shot passes the blade: it deflects to the crosshair. About 0.3 m from the blade; the Monk keeps his 0.9 m and needs no button | A reason to stand in front, and for shots from the point | S |
| **Stick lift** | X from behind or beside an opponent without the puck lifts their stick for 0.6 s: no pass taken, no one-timer, no tip | Defence away from the puck, and the answer to tips | M |
| **Pulling the goalie** | Losing in the last 45 s, D-pad down: the goalie skates off and a fourth skater (a bot) comes on, the net empty | The best last minute in sport | M |
| **Shootout** | Overtime still level after 2 minutes: best of three, one at a time, and its own mode on the menu | A quick mode for two people on one couch | M |
| **Dropping the gloves** | After a kill or a pin, both hold LB: the play stops for a short punch-up (tap X on the beat). The winner's team starts with abilities ready | A show, rarely; once a match | L |
| **Backhand** | A shot at a crosshair on the skater's backhand side leaves a little softer, just as exact | A reason to bring the puck across first | S |
| **Off the skating stride** | A shot let go as the foot pushes off comes out a bit harder | A small reward for rhythm | S |
| **The "Michigan"** | From behind the net, the puck lifted on the blade and tucked under the bar: a Y ability for a light class | A show-stopper | M |

**No penalty shots, ever.** The owner (16 Dec): "we want shooting someone to be a strategy for breakaways". The saucer pass
and the dump-in need nothing new, as the owner said: a weak LT away from the net is the one, a high LT at the corner the
other.

Left out on purpose: line changes (three skaters a side, no bench), minor penalties (two against three for long is no fun
to sit through; a kill already gives three seconds of it) and more stoppages.

### D&D

| Mechanic | How it would work | What it adds | Size |
|---|---|---|---|
| **Levels in a match** | The total score of the scoreboard (ticket 295) is experience. At 150 and 400 points a level: pick one of two perks with the D-pad, play going on (a longer reach, a quicker ability, a harder check). Gone after the match. The team behind gets a little more for each play, so a lead doesn't snowball | Every play counts toward something, and matches differ. The campaign's camp (section 12) may do this better | L |
| **Saving throws** | When roots, the smite's outer ring or the smoke is about to land, B in the last quarter second saves: half the effect. The weight decides how long that moment is per ability | Abilities get an answer that is skill, not luck | M |
| **Counterspell** | Your Y in the moment an opponent within 6 m starts an ability fizzles both, both on cooldown | Mind games between casters | M |
| **Flanking** | Two teammates on opposite sides of the carrier: their stick checks reach a little further and free the puck more surely | Rewards defending together; pairs with the Rogue | S |
| **Bardic inspiration** | Taking a pass within 2 s of a teammate's steal or block gives a glowing die: the next shot is read a touch later. Spent by shooting | Team play you can see. Also the seed of a Bard class | M |
| **Helping the fallen** | A skater taken out leaves a spirit where it fell; a teammate skating through it brings them back there at once instead of after 3 s | Rescue or keep attacking: a choice | M |
| **Treasure on the ice** | Once or twice a match a chest slides out at centre: a potion of speed, a scroll (ability ready), an iron puck (heavy, hard to stop). Who breaks it open has it | Swing moments, something to fight over. A toggle | M |
| **Lair actions** | Once a match the arena acts, the horn warning first: the alehouse's patrons roll a barrel across, the elven stream freezes a slick of faster ice, the castle's portcullis drops a wall for 5 s | The three arenas play differently. A toggle | L |
| **Natural 20** | The die decides nothing. A goal earned by skill on skill (a deke, a dangle or a tip, then in) rolls a 20 on the scoreboard and the crowd goes mad | D&D's best moment, without luck in the sim | S |

Left out on purpose: dice that decide hits or shots (the owner's rule: no random spread for people) and health points
(a check's five outcomes do that job already).

**Claude's order**, if asked: tips for everyone first (small, and it uses what is there), then pulling the goalie.

## 14. Decided by Claude, not yet confirmed by the owner

Claude makes sensible default choices instead of stopping to ask, and says which were its own. These still wait for a
yes or a no: tick what you're happy with and say what to change.

**The game and its rules**

- [ ] What concentration (ticket 301) leaves out: the Rogue's smoke, the Monk's burst, the Druid's penguin, the Paladin's
  holy light, a shot already in the air.
- [ ] The factions: the Realm (dark knight in goal) against the Greenskins (troll in goal), every class on both.
- [ ] Team colours are blue and orange.
- [ ] Icing and offside are off by default (ticket 107); on, they are Claude's simplified rules: no hybrid icing and no
  "could have played it" waiver; any touch (a goalie's too) waves icing off; offside counts both skates over (a
  skater's middle 25 cm past the line); a delayed offside with tag-up for a puck passed or shot in, an immediate one
  when carried in; in under a delayed offside is no goal; the faceoffs at the end-zone dot on the side the icing
  came from, and the neutral-zone dot on the puck's side.
- [ ] The referee's whistle (ticket 107) is a synthesised pea whistle (free), and it now blows for a goalie freezing
  the puck too.
- [ ] The box score (ticket 295): what each count is worth (above, "Match"), saves counted for goalies, up to two
  assists a goal as in hockey, a goalie can be the MVP, and an MVP tie goes to more goals, then more assists. Back
  no longer pauses a match (Start and Esc do).
- [ ] Easy passing (ticket 212): a 60 degree cone round the stick's way, led by the teammate's velocity now (no
  guess at turns), up to 3 s of puck travel; each player's own setting, not the host's.
- [ ] No penalties: nothing is a foul, not even taking a head off or (ticket 75) exploding someone.
- [ ] 3-minute matches, sudden-death overtime on a tie.
- [ ] The rink: 67.5 x 29.25 m, 12.5% bigger than the first 60 x 26 m ([PR 59]; you said 10 to 15%), without growing
  the nets, creases or goalies.
- [ ] Faceoffs (ticket 167): tap X once the puck lands; 0.3 s lockout for a jump; bots 0.20-0.35 s; nobody within
  1 s, the old race; the winner gets the puck on the stick with the left stick centred.
- [ ] Aiming the draw (ticket 299): back and the wings 13 m/s to the teammate's stick; forward 5 m/s past the other
  centre, who can't take it for 1 s.
- [ ] At an end-zone faceoff, each team has a winger on the boards side; the defenders' other winger stands in front
  of their net, the attackers' back at the point.

**Goalies**

- [ ] The net (2.35 x 1.55 m) and the goalie's blocking shape a little wider than drawn, which kept scoring near 5
  goals a match.
- [ ] A goalie goes for a loose puck slower than 2.5 m/s, close in front of its net.
- [ ] Save % ([PR 58]): a shot banked off the boards isn't on target; off the post and in counts, off the post and out
  doesn't; a shot into your own net never counts.

**Shooting and passing**

- [ ] The pass on A (ticket 86): no aim assist (it goes exactly the stick's way); a tap 15 m/s, full 24 m/s after
  0.75 s, no fake; the body faces the crosshair while A charges; A without the puck is the block (ticket 154, below);
  LT on a teammate or the ice is a shot-speed puck, not a pass; the Directional passing setting is gone.
- [ ] Its let-go ([PR 69], kept for A): the last push is remembered for 0.2 s; a push counts from half way; only
  pushes while A is held count.
- [ ] The block on one knee (ticket 154; Claude's numbers): hold A without the puck; 0.15 s to get down, 0.25 s to get
  up; down there it stops a puck 0.9 m either side of its middle up to 0.95 m high, whichever way it faces (a puck over that glances off its body up to
  1.0 / 1.25 / 1.4 m by weight, else goes over; ticket 507); a slow
  puck it keeps, a hard shot bounces back off it; it can't sprint, check or stick-check and turns slowly. Bots kneel in
  a shooter's lane 2.5-7 m from him. The call for a pass it replaced is gone.
- [ ] Precision aim at 40% speed by default.
- [ ] The class moves on A are gone (ticket 86): the Sniper's dash, the old Bruiser's hip check and power stride, the
  Dangler's poke and spin-o-rama. Bring any back?
- [ ] Shooting hand: X / H switch it, it's kept per device, and until a person picks, every class shoots
  right (a bot in the middle place, the usual line-up's Ranger, left).

**Checks and moves**

- [ ] The deke: a 40-degree cut of about 0.4 s. Nobody publishes measured NHL numbers; these are worked out from rink
  and body sizes and coaching advice.
- [ ] Sean's poke ([PR 61]), whose reach and wait the stick check (ticket 77) kept until ticket 294: now a light 1.4 m and
  0.8 s between, a medium 1.6 m and 1.2 s, a heavy 1.9 m and 1.6 s.
- [ ] The body check ([ticket 75]): "an average impact" is the typical landed hit in bot matches; an explosion is a
  cartoon puff with no gore; equal sizes need a big hit to knock down and a huge one to explode; E on the keyboard.
- [ ] Pinned on the boards ([ticket 76]): the checker can skate away any time.
- [ ] The stick check ([ticket 77]): in the middle of a deke the puck is hit from 0.55 m instead of 0.3 m (ticket 294); a touched puck pops loose but doesn't go to the checker; RB is left free.
- [ ] V is the keyboard's class ability key ([PR 72]).
- [ ] Puck cam on L3 (ticket 109) is off by default, since you hit it by accident; F always works.
- [ ] The bat swing ([PR 73]): its timings, 5.25 s between swings, 2.375 m reach (ticket 282); it never hits teammates or goalies; no
  swing while carrying the puck; the victim comes back on an end-zone dot in his own zone (ticket 131).
- [ ] Respawns (ticket 131): on the own end-zone dot on the side of the ice where the skater fell (not the one away from
  the puck); the other dot if someone is on it; the camera turns to face up the ice at once.

**Arenas and screens**

- [ ] The castle stays the default; the arena is chosen in Settings and on the join screen; online, the host's is
  played ([PR 79]).
- [ ] Classic stays the default ice; the other three looks are Settings' choice; online, the host's (ticket 185).
- [ ] Bot difficulty (ticket 271): Expert, the bots of before, stays the default; each level below aims about 5 points
  less often on target (a random aim error on the bots' shots, Claude's tuning); goalies and practice drills unchanged;
  online, the host's.
- [ ] The tavern's raw Meshy models (17 MB) are kept in the repo so they can be rebuilt for free ([PR 79]).
- [ ] The practice columns leave out the shooting hand, which can't change during play ([PR 60]).
- [ ] Goal replays (ticket 89): 1.2 s of the live goal first; 3 s of play before the goal and 0.4 s after, the last 0.9 s
  at 0.3 speed (about 5.8 s on screen; the goal's pause is 7.3 s instead of 3.5); since tickets 434 and 436 the live goal and the
  replay both run to the end of the scorer's celebration (a pause of about 15 s for the slide, 12 s for the knee); a side camera inside the boards;
  every goal, the overtime winner too; any button but pause skips it (offline straight to the faceoff, online only
  your own screen's replay); the sound effects stay quiet during it (no replayed sounds; the crowd and music go on).
- [ ] Hats for a hat trick (ticket 300): every third goal by one skater, not only the first three; 120 hats of five kinds;
  the hats fall first and the replay comes after them, so a hat trick's pause is 2.5 s longer than another goal's, online
  too.

**Open questions the tickets leave unanswered**

- [ ] [PR 59] puts the outer hash marks on the faceoff circles further apart (the NHL's spacing), while you asked for
  "closer together"; the inner marks are now closer. Is that what you meant?
- [ ] With the body check on LB ([ticket 75]), what should LB do while you carry the puck?
- [x] With a stick check for everyone on X ([ticket 77]), does the Dangler keep its poke on A without the puck, and
  should Dash stay a different move for each class? Answered by ticket 86: A is the pass, the Dash is gone.

[PR 58]: https://github.com/munkeemann/fantasy-hockey/pull/58
[PR 59]: https://github.com/munkeemann/fantasy-hockey/pull/59
[PR 60]: https://github.com/munkeemann/fantasy-hockey/pull/60
[PR 61]: https://github.com/munkeemann/fantasy-hockey/pull/61
[PR 69]: https://github.com/munkeemann/fantasy-hockey/pull/69
[PR 71]: https://github.com/munkeemann/fantasy-hockey/pull/71
[PR 72]: https://github.com/munkeemann/fantasy-hockey/pull/72
[PR 73]: https://github.com/munkeemann/fantasy-hockey/pull/73
[PR 79]: https://github.com/munkeemann/fantasy-hockey/pull/79
[ticket 68]: https://github.com/munkeemann/fantasy-hockey/issues/68
[ticket 75]: https://github.com/munkeemann/fantasy-hockey/issues/75
[ticket 76]: https://github.com/munkeemann/fantasy-hockey/issues/76
[ticket 77]: https://github.com/munkeemann/fantasy-hockey/issues/77
[ticket 78]: https://github.com/munkeemann/fantasy-hockey/issues/78
