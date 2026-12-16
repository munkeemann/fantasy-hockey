# Frostbreak: game design

What Frostbreak is, how it plays, and where each part stands. It is written for people: the owner, the owner's friend Sean,
who files many of the tickets, and anyone who joins. How things are built (numbers, code, how the parts talk) is in
[DESIGN.md](DESIGN.md) and [CONTRACTS.md](CONTRACTS.md); how we work and how to run the game is in
[CLAUDE.md](../CLAUDE.md).

Written 13 Dec 2026 from master, the open pull requests and the open tickets, and brought up to date the same evening
(ticket 140), and again on 15 Dec (ticket 240). "Frostbreak" is a working title.

**How to read it.** Every feature carries one of these labels:

- **In the game**: on master. You can play it now.
- **In review, PR N**: built and checked, waiting to be merged.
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
hockey tournament with the throne as the prize. More in section 12, with the owner's plans for weights and classes.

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
| Top speed / sprinting | 9.8 / 12.2 m/s | 10 / 12.5 m/s | 11 / 14 m/s | 10.4 / 13 m/s | 9.6 / 12 m/s | 10.7 / 13.6 m/s | 10.2 / 12.8 m/s | 10.9 / 13.8 m/s | 10.8 / 13.7 m/s | 10.3 / 12.9 m/s |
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

A medium takes the faceoffs, so the Ranger in the usual line-up (ticket 167: tap X the moment the puck hits the ice). A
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

## 4. Controls

### Today (on master)

| Action | Gamepad | Keyboard + mouse |
|---|---|---|
| Skate | Left stick | WASD |
| Aim (turns the camera) | Right stick | Mouse |
| Shoot (hold for power; exactly at the crosshair) | LT | Left mouse or Q |
| Pass (hold for power; the left stick's way) / block on one knee (hold; no puck, ticket 154) | A | Space |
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

Body checks, stick checks, passes and dekes go where the left stick points (straight ahead when it's centred); the right stick
aims shots. The owner (ticket 12): "change the check and hit to be relative to the LS input, not the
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

- **Front menu:** UPDATE (only when a newer build is out), PLAY, PRACTICE, HOST / JOIN, COMPENDIUM, SETTINGS.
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
- **Skating backwards** (ticket 216; RB / Z held, without the puck): the skater keeps facing the way it faced when the
  button went down, and the left stick moves it any way (back, sideways, forwards) without turning it. Slower: 65% of
  the class's top speed and less than half its push off the mark; no sprint. Let go and it skates and turns as usual.
  Bots use it to back off a carrier skating at them in their own half (gap control), facing him. The owner: "is there
  a way we could add backwards skating next? do we have any free buttons?", then on RB: "sure"; and "leave RB as the
  skate backwards button otherwise for now" (with the puck RB is the dangles, ticket 218, in section 12).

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
- Hold A without the puck to block (ticket 154, Sean: "Implement a blocking action that crouches your character down
  to one knee in order to block shots easier."): your skater drops to one knee with the stick laid across the ice in
  front and stays down while you hold it; let go and it gets up. Down there it slows to a stop and turns slowly, but a
  shot along the ice or up to about chest height across a wider span than standing hits it (a high one goes over).
  Bots do it too when they stand in a shooter's lane. (Before, A without the puck called for a pass.)
- Hold LT without the puck and a pass reaching you goes at once, where the crosshair is: a one-timer. Goalies slide at a limited speed, so a pass across and a one-timer beats them.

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

- **Gone** (ticket 86): A is the pass now. The class moves it took with it are listed in section 12, "The moves the
  Dash took", for the owner to bring back as a Y ability or a passive if wanted.

- **In the game** (PR 72): Y (V on the keyboard) is the class ability. A's class move was renamed "Dash" then. The
  owner (ticket 62): "rename what is currently on A to "Dash", since that's what they are for the most part. "Class
  ability" will go to Y and be more like a fantasy ability." What the Dash did per class: section 12,
  "The moves the Dash took".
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
  crack the reach; bots smite to take a head too. Its passive, from section 12 (the owner hasn't changed it): steadfast,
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
  included; then it thaws, loose and still. Out of range, nothing happens and no cooldown is spent. 10 s between
  freezes. Bots freeze an opponent's puck in reach, never their own team's. It looks like an ice flower:
  crystal petals snap shut round the puck, shiver as the thaw nears, then spring open and shatter (ticket 257, the
  owner's pick, look 2 of `docs/concept/freeze_puck.jpg`). Its passive (ticket 126, the owner: "let's make her have a longer range for
  picking up the puck (with magic attraction)"): a loose puck on the ice within 2.75 m of her blade (everyone else's
  reach is 0.6 m) slides to her stick along a wavy ribbon of pale blue magic with sparkles (the owner's pick, look 2),
  gently, in about half a second; never a puck on a stick, in a goalie's hold or frozen, nor one in a crease, in the air
  or going faster than 9 m/s (passes and shots go by). All numbers are Claude's.
- **In the game** (ticket 163): the Sorcerer's mirrors, her Y with the puck. The owner: "Sorceress - make two mirror
  copies of the sorceress near her on either side, all facing the opposing net. moving LS left or right will switch her
  to that side, while moving it forward or neutral will have her remain. the mirrors copy her moves exactly, but only
  the true one has the puck." Three of her stand in a row across the ice, 1.75 m apart, all facing the net; the left
  stick picks where the real one stands (left, right, or the middle for forward or centred). The copies move exactly as
  she does, each with a puck on its stick, but only hers is real: her shot is the only shot. A body check or stick check
  on a copy goes through it and pops it. They last 4 s, or until she shoots, passes or loses the puck. Her name tag and
  the puck marker hide meanwhile. Bots use it carrying into a defender, and a defending bot guesses which one to chase
  (the real one 40% of the time). The freeze's 10 s cooldown. All numbers are Claude's.
- **In the game** (ticket 131): where a skater comes back after losing its head, bursting from a body check or bursting
  from an arrow. The owner: "exploded/decapitated players now respawn on their defensive dots rather than center ice".
  Three seconds after it's taken out (ticket 157; it was one second) it stands on one of the two faceoff dots in its own
  end, facing up the ice: the dot on the side of the ice where it fell (Claude's choice: easy to predict, and you come
  back near the play you left). If someone stands on that dot, the other one; if both are taken, a spot beside one,
  toward the middle. A person's camera goes behind them there at once, as at a faceoff. Before ticket 131 it was the
  centre dot. So a big hit or a head-off now costs the victim the trip back up the ice, and puts a defender back in
  front of his own net.
- **In the game** (tickets 160, 141, 156, 173, 174, 175): the barbarian's blast shot, the Druid's roots, and the Monk's,
  the Rogue's and the Cleric's abilities. Each is in section 12's class table and on its class page.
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
- With the puck behind the net it hugs the near post and tracks the puck along the goal line (Sean, ticket 1).
- **In the game** (ticket 105): it steps out to cut the angle. The owner: "goalies can move further out of the paint
  towards the shooter to cut off the angle where beneficial". With an opponent carrying the puck between 4 and 16 m
  out, it comes out along the line from the puck to the middle of its net, up to the crease's edge (2.4 m out), most
  from 7 to 12 m. It comes out less when a pass across to an open shooter would beat it back, when the carrier is
  skating across too fast to follow, and never within 2.2 m of him; it shuffles back in as he closes, skates by or
  passes. Save % stays near the target (further out, 2.8 m, it covers nearly every shot and saves 83%).
- **In the game** (ticket 106): it leaves its net for a loose puck. The owner: "goalies can exit the paint briefly to
  collect a puck that was shot down the ice. they choose to do this when no other players are near." When a slow
  puck slides into its end (up to 12 m from its net, round the back of the net too) and it would get there before
  any of its teammates and well before any opponent, it skates out (slower than any skater), stops it, and leaves it
  dead for a teammate close by, passes it to an open one, or covers it if an opponent is close or nobody is there to
  take it. Then it skates straight back. If an opponent closes in on the way out, it turns back. In bot matches it
  happens rarely (bots crowd every loose puck); it is meant for pucks people dump in.
- It catches high or soft shots and covers a slow loose puck. The owner (ticket 7): "the goalie should try to cover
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
  numbers and putting the puck on the winner's stick (rather than drawing it back to a winger) are Claude's.
- 3-minute matches; a tie goes to sudden-death overtime.
- No penalties. The puck never leaves the rink: netting above the glass keeps it in.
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
holding LT one-times it. The HUD counts tips in, tips saved and misses. **Passing**: two teammates on new spots each
time, one marked TARGET; pass to it with A. The HUD counts catches and misses and shows the pass's speed, and the
target passes it back. **One-timers**: a teammate passes across to you from a new spot each time (PASS COMING); hold
LT as it comes to one-time it. Goals, saves, wide and fumbles are counted.

**Puck back.** In practice, Back (the gamepad's Select) or G puts the puck on your stick wherever you are: out of a
goalie's glove, out of the net, from down the ice. Play goes straight on. The owner (ticket 85): "in practice tool,
pressing select brings the puck back to you". In practice Back no longer pauses; Start and Esc do. In a match Back
is the scoreboard (ticket 295).

- **In the game** (PR 60, Sean): the controls list moved from the bottom to two columns down the sides. The owner
  (ticket 57): "That space is currently over flowing and hard to read."

### Online

**In the game.** The owner (ticket 17): "add simple multiplayer like we did with slampipe". One PC hosts; others join
by address, each keeping its couch and split screen. Both need the same build. A PC that goes quiet is replaced by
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

## 10. Releases and the updater

**In the game.** The first release, build 380, came out on 14 Dec 2026 for Windows and the Steam Deck. The owner (ticket
9): "create a simple update function so that the game downloads the latest version when out of date with github".

- A Windows build checks GitHub quietly at start. When a newer build is out, the front menu offers UPDATE TO BUILD N:
  it downloads, checks, swaps in and restarts, never mid-match. If anything fails, the game stays as it was.
- Publishing a release is the owner's call (steps: [DESIGN.md](DESIGN.md), "Releases and updates").
- The Steam Deck build (ticket 237) has UPDATE too: it swaps the new build in, then the button says QUIT TO FINISH, and
  you press Play in Steam again.

## 11. What's coming

| | What | Status |
|---|---|---|
| [PR 58] | Goalie save % in the testing report (Sean) | in the game |
| [PR 59] | A 12.5% bigger rink, solid faceoff dots (Sean) | in the game |
| [PR 60] | Practice controls in two columns (Sean) | in the game |
| [PR 61] | Hit and poke check on separate buttons (Sean) | in the game |
| [ticket 75] | Body check on LB, five outcomes by size and force | in the game |
| [ticket 76] | A check into the boards ties the skater up | in the game |
| [ticket 77] | Stick check on X (swept with the left stick since ticket 294) | in the game |
| [ticket 78] | A class balance checker | in the game |
| ticket 85 | Practice: Select brings the puck back | in the game |
| ticket 86 | Pass on A along the left stick; LT only shoots; the Dash goes | in the game |
| ticket 87 | Practice: a checking drill with three dummies | in the game |
| ticket 199 | Practice: tip-in, passing and one-timer drills | in the game |
| ticket 212 | Easy passing: a Developer toggle that aims A's pass at the teammate nearest the stick, led | in the game |
| ticket 218 | Dangles on RB with the puck: toe drag, puck across, shield, between the legs, a fake into a dangle | in the game |
| ticket 216 | Skating backwards on RB, without the puck | in the game |
| ticket 217 | Snap, wrist and slap shots from LT (speeds: ticket 228) | in the game |
| ticket 154 | Block: A without the puck drops to one knee (Sean) | in the game |
| ticket 157 | A skater taken out comes back after 3 seconds (Sean) | in the game |
| ticket 165 | Cooldown icons for the class ability and the body check (Sean) | in the game |
| ticket 167 | The faceoff mini game: tap X once the puck lands | in the game |
| ticket 185 | Four looks for the ice | in the game |
| ticket 200 | Join screen: change the bots' classes | in the game |
| ticket 203 | The elven galleries, a third arena | in the game |
| ticket 295 | A scoreboard to hold up (Back / Tab), a box score with an MVP, points as you earn them | in the game |
| ticket 251 | Join screen: the skaters at centre ice; pick a side, a spot, a class | in the game |
| ticket 209 | Bots keep a point man and a last man back | in the game |
| tickets 219, 222 | Menus and HUD in oak and ice | in the game |
| ticket 237 | A Steam Deck build, with UPDATE on the Deck | in the game |
| ticket 88 | Left-handed skaters: the camera over the left shoulder | in the game |
| ticket 89 | A goal replay, slow motion near the end | in the game |
| ticket 115 | The Ranger (medium): bow-stick, ability, passive | in the game |
| ticket 123 | The Paladin (heavy): stick, ability, passive | in the game |
| ticket 124 | The Fighter as a class (medium, the old Sniper): replaced by the Shaman; his body stays, hidden since ticket 242 | gone |
| ticket 242 | The Sniper and the Dangler hidden, the Bruiser renamed the Barbarian | in the game |
| ticket 176 | The Shaman, in the Fighter's place: waiting for the owner's design | planned |
| ticket 173 | The Monk (medium): stick, abilities, passive (in place of ticket 125) | in the game |
| ticket 141 | The Druid (medium): stick, ability, passive | in the game |
| ticket 126 | The Sorcerer (light, a gnome; a goblin for the Greenskins): stick, ability, passive | in the game |
| ticket 163 | The Sorcerer's mirrors: two copies of her, Y with the puck | in the game |
| tickets 160, 161, 162, 164 | Y with the puck: the barbarian's blast, the Paladin's holy light, the Ranger's rocket, the Druid's penguin | in the game |
| ticket 168 | The barbarian's passive, rebuff | in the game |
| ticket 174 | The Rogue (light): stick, abilities, passive (in place of ticket 127) | in the game |
| ticket 175 | The Cleric (light): stick, abilities, passive (in place of ticket 128) | in the game |
| ticket 31 | Skater animations: the barbarian's hands celebrating, the hunch while gliding | in the game |
| ticket 245 | Stick-handling: the stick held at the hip, the puck worked side to side; the Realm's Monk first (the plan for the rest: `docs/skaters/animation_plan.md`) | in the game |

## 12. Bigger ideas for later

**Future ideas, the owner's (ticket 82, 13 Dec).** The weights and classes have been built since, all but the Shaman
(ticket 176). The tournament has no ticket yet: tickets come when a piece is picked up.

### The story: a tournament for the throne

> "The lore and story of this game is that the realm is rife with conflict, with multiple factions vying for power.
> but instead of waging war and losing lives, each faction will participate in a hockey tournament with the throne as
> the ultimate prize."

- Every match is a game in that tournament. Today's two teams, the Realm and the Greenskins, are its first two
  factions; more factions bring more teams.
- It points toward a tournament mode one day: a bracket of factions, with the throne for the winner of the final.

### Three weights, and classes within them

> "I want 3 weights (heavy, medium, light) and within differnet classes. Heavy will be barbarian and paladin to start.
> medium will be fighter, monk, and ranger. light will be sorcerer, rogue, and cleric."

| Weight | Classes, to start | A model in `assets/characters` today |
|---|---|---|
| Heavy | barbarian, paladin | the barbarian and the paladin (both in the game; the paladin's Realm knight from Meshy, ticket 123) |
| Medium | fighter (the Shaman takes his place, ticket 176), monk, ranger; the druid (the owner's ninth class, ticket 141) | the fighter (the Realm's Sniper, hidden since ticket 242) and the ranger (in the game, ticket 115); the druid (in the game: the Realm's elf, the Greenskins' orc, ticket 141); the monk (in the game: a human monk and an orc monk from Meshy, ticket 173) |
| Light | sorcerer, rogue, cleric | the rogue (in the game: the Realm's halfling and the Greenskins' goblin cutpurse from Meshy, ticket 174; the Realm's Dangler, hidden since ticket 242, keeps the D&D game's), the sorcerer (in the game: the Realm's gnome sorceress from Meshy, the Greenskins' goblin, ticket 126) and the cleric (in the game: a Meshy halfling cleric and goblin temple monk, ticket 175) |

- **The weight is the body:** speed, turning, stamina, how hard a skater hits and how hard it is to knock over. Those
  are today's three classes' numbers (section 3), and the body check (ticket 75) makes size count in every hit.
- **The class is what a skater can do:** one active ability and one passive. Two skaters of the same weight play
  differently because of their class, not their strength. That's the balance rule (ticket 78): "the difference is
  playstyle rather than strength."

### Every class: one active ability (Y) and one passive

**Class pages** (ticket 138): one page per class, `docs/classes/` ([the index](classes/README.md)).

> "Each will have a unique active and passive class ability. for example barbarian's active is beheading with his
> sword-stick, and his passive is he can't be exploded. we still need to figure out the rest."

| Class | Active (Y) | Passive |
|---|---|---|
| [Barbarian](classes/barbarian.md) | the beheading swing with the sword-stick (in the game, PR 73); with the puck, Blast: his next shot bursts a light or medium defender in its way (floors a heavy) and flies on, never a goalie (in the game, ticket 160) | rebuff: an opponent medium or light skater who bumps into him is knocked back a little, on its feet, puck kept (in the game, ticket 168; it replaces "can't be exploded", which every heavy shares anyway) |
| [Paladin](classes/paladin.md) | smite: the stick slammed on the ice beheads an opponent within 1.5 m of the strike, throws back every other within 4 m (the crack's rim) and knocks the puck off them, floors a light (in the game, tickets 123, 155); with the puck, holy light: 2 s that checks, stick checks and bumps can't move him or take his puck (in the game, tickets 161, 177) | steadfast: can't be pinned against the boards (in the game, ticket 123) |
| [Fighter](classes/fighter.md) (dropped as a class: the Shaman takes his place, planned, ticket 176) | waiting for the owner's design | waiting for the owner's design |
| [Monk](classes/monk.md) | flurry: nine quick jabs of the stick swept across the half circle in front of him, knocking loose any puck they touch (out to 1.8 m, 2 m at a jab's end); with the puck, a burst: 1.4 times his speed for 3 s (in the game, tickets 173, 253) | tips: a teammate's low shot passing within 0.9 m of his blade goes exactly to his crosshair on the net, or, in front of the net with no aim on it, to the side the goalie leaves open, whichever way he faces (in the game, tickets 173, 253) |
| [Ranger](classes/ranger.md) | an arrow off the bow-stick: bursts a light, floors a medium, staggers a heavy (in the game, ticket 115) | faster full-power shots: 42 m/s at the meter's top (in the game, ticket 115); with the puck, Y arms the rocket for her next shot: up to 50 m/s by the shot's type, a fifth of the drag, deadly from centre ice (in the game, tickets 162, 198, 278) |
| [Sorcerer](classes/sorcerer.md) | freeze: the puck within 3 m of her freezes for 1.5 s; whoever had it loses it, and nobody can take it till it thaws (in the game, ticket 159, in place of ticket 126's ice wall); with the puck, mirrors: two copies of her either side, the left stick picks which spot is real, a check pops a copy (in the game, ticket 163) | magic attraction: a loose puck within 2.75 m of her blade slides to her stick (in the game, ticket 126) |
| [Druid](classes/druid.md) | Entangling Roots: a line of glowing vines bursts through the ice from him the way he aims (12 m, 1.5 m wide) and holds every opponent skater on it in place, on its feet, 1.5 s (a heavy 1.1 s; never one in holy light); always casts without the puck, 16.5 s apart (in the game, tickets 141, 156); with the puck, the penguin: 6 s as a penguin with 15% better speed, acceleration, turning, shot, stamina and weight (in the game, ticket 164) | thorns: a stick check on him tangles the checker's stick, a 0.5 s stumble (Claude's suggestion, in the game, ticket 141) |
| [Rogue](classes/rogue.md) | smoke bomb: a cloud 4 m across for 2 s where the crosshair is (up to 15 m) hides the puck, and a shot through it is read later by the goalie; with the puck, sneak attack: behind their net and skating across, he wraps it round the post into the near corner by himself, wherever he aims (in the game, tickets 174 and 283) | pickpocket: beside or behind an opponent carrier, a 25% a second chance to lift its puck (in the game, ticket 174) |
| [Cleric](classes/cleric.md) | holy shield: the Paladin's holy light on a teammate (the one in her crosshair, else the nearest within 11.25 m) for 2 s; with the puck, Y arms her next shot to curve to the opponents' net's corner nearest the crosshair, a golden trail behind it (in the game, tickets 175, 198) | silence: opponents within 4 m of her can't use Y (in the game, ticket 175) |

**Claude's suggestions to pick from (not decisions).** Each keeps the owner's rules: the puck goes exactly where the
crosshair is, and what an action does must be visible.

- **Paladin** (the owner picked his own active in ticket 123, above; Claude's passive kept). Active: a holy charge, a straight rush that runs through stick checks and lands a full-force body
  check. Passive: steadfast, can't be pinned against the boards.
- **Fighter** (dropped for the Shaman, ticket 176). Active: second wind, stamina refilled at once. Passive: shield arm,
  a hit from the same weight or lighter only makes him stumble.
- **Monk** (the owner picked his own in ticket 173, above; this was Claude's first idea). Active: flurry, three quick
  stick checks in a row. Passive: sure hands, a stick check can't knock the puck off his stick.
- **Ranger** (the owner picked his own in ticket 115, above; this was Claude's first idea). Active: hunter's mark, an opponent glows for everyone on the team (through walls) for a few seconds.
  Passive: long shot, a shot keeps its speed over any distance.
- **Sorcerer** (the owner kept Claude's frost wall as the ice wall and picked her own passive in ticket 126, above, then swapped the wall for a puck freeze in ticket 159).
  Active: frost wall, a short wall of ice that blocks a lane for two seconds. Passive: blink, a quick turn also slides
  a metre sideways.
- **Rogue** (the owner picked his own in ticket 174, above; this was Claude's first idea). Active: shadow step, gone from sight (and from bots) for a second and a half. Passive: pickpocket, a
  stick check that touches the puck puts it on the rogue's stick (everyone else's only knocks it loose).
- **Cleric** (the owner picked both in ticket 175, above; Claude's earlier suggestion was a revive and a stamina
  blessing).

### The moves the Dash took (ticket 86)

Ticket 86 made A the pass, so these class moves vanished. Each could come back as a class's Y ability or passive; the
clips (the spin, the poke jab) are still in the game.

| Class | Move | What it did |
|---|---|---|
| Sniper | dash | a quarter-second burst to 1.25 x top speed, every 1.5 s |
| Bruiser | hip check (no puck) | everyone within 2.4 m checked at once, at most a knockdown, every 2 s |
| Bruiser | power stride (with the puck) | a 0.6 s burst; couldn't be poked, and checks on him counted 0.4 |
| Dangler | poke check (no puck) | a jab 1.9 m out that took the puck off a carrier in front, every 0.9 s |
| Dangler | spin-o-rama (with the puck) | a 0.4 s full turn round a defender, checks on him halved; shoot pressed mid-spin shot as it ended (ticket 29) |

Claude's thoughts, not decisions: the spin-o-rama fits a Rogue's or Monk's active; the hip check a heavy
class's active (Paladin, Fighter); the power stride a passive ("can't be poked while sprinting with the puck").

### Open questions

- **Names.** Answered by ticket 242: the Bruiser is the Barbarian, the Sniper and the Dangler are hidden, and the weights
  are heavy, medium and light.
- **Factions and classes.** Does every faction field every class, or does each faction have its own list? Today
  every class anyone can pick has a body and the same moves on both sides.
- **Models.** Every class so far has its models (the monk's came with ticket 173). The Shaman (ticket 176) will need
  his.
- **Bots** know when to use every active so far; the Shaman's will need the same.

### Skill moves: more shots and dangles (ticket 108)

The owner (13 Dec): "come up with some ideas for snap shots, wrist shots, and "dangles" as well as the existing dekes
and slapshots. It feels like there's a lot of skill expression from real hockey we're missing here".

**Ideas, Claude's, for the owner to pick from.** In the game since: the three shots and screens (tickets 217, 196) and
the dangles (ticket 218). Not built: tips for everyone, the backhand, the passes and "Also worth a look" below. Every
one keeps the crosshair rule: a person's puck goes exactly where the crosshair is. So shot types can't differ by
accuracy. They differ by **how fast the puck leaves, how hard it is, and how much warning the goalie gets**. The
goalie's reaction starts when it can read the shot, so a quick release beats a hard one from far out, and a big wind-up
gives the goalie time.

**Today's controls, for reference:** LT shoots (the meter), A passes, X dekes with the puck, Y is the class ability,
LB body checks, B stops, RT sprints. RB skates backwards without the puck (ticket 216) and dangles with it (ticket 218), and L3 is
the puck cam.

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

- **The goalie's read:** its reaction time counts from the start of the wind-up the goalie can see. A snap shot gives
  it almost none, a slap shot the most. This is what makes the three different.
- **Screens:** a skater between the shooter and the goalie hides the wind-up, so the goalie reacts late. That makes
  standing in front of the net worth something.
- **Tips:** a skater in front with the stick on the ice redirects a shot that passes close to the blade, about 20 cm.
  The new direction follows the tipper's crosshair, so a person aims the tip. Goalies react late to a tip. (Built so
  far for the Monk only, his passive, ticket 173: 0.9 m from his blade, exactly to his crosshair on the net.)
- **Backhand:** a shot at a crosshair on the skater's backhand side is a little softer but just as exact.
- **One-timers** stay as they are, and pair with the snap shot: no wind-up, straight off a pass.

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

#### Passing skill (A)

- **Saucer pass:** hold A past the meter's top and the pass lifts over sticks on the ice, landing a few metres on.
  That beats a stick check across the lane.
- **Drop pass:** A with the left stick straight back leaves the puck where it is for a trailing teammate.

#### Also worth a look

- **Shooting in stride on the off foot:** a shot timed with the skating stride (the stride event exists) comes off a
  bit harder. A small reward for rhythm.
- **Lacrosse-style "Michigan" goal** as a Y ability for a light class, from behind the net.
- **Rebounds:** goalies already give rebounds on hard shots. A HUD tick for "rebound" would teach crashing the net.

**A suggested order** if building (the shots, screens and RB dangles are in the game now): snap / wrist / slap with the
goalie's read first (no new buttons), then screens and tips, then the RB dangles (toe drag and puck across first), then
the saucer pass. Each is its own ticket. The goalie tickets (103-106) change the goalie's reactions, so the read-time
idea should land after them.

### More hockey and more D&D (ticket 296)

The owner (16 Dec): "also think about other hockey mechanics that are missing from the game, and how we could add them.
do the same for D&D."

**Ideas, Claude's, for the owner to pick from; none is decided or built.** Nearly every pad button is taken, so each uses a
button's free moment, or the D-pad, which does nothing during a match. The puck still goes exactly where the crosshair is.
Size is the work: S under an hour, M a few hours, L a day of rounds.

#### Hockey

| Mechanic | How it would work | What it adds | Size |
|---|---|---|---|
| **Tips for everyone** | In front of their net, hold LT as a teammate's shot passes the blade: it deflects to the crosshair. About 0.3 m from the blade; the Monk keeps his 0.9 m and needs no button | A reason to stand in front, and for shots from the point | S |
| **Saucer pass** | Hold A past the meter's top: the pass lifts over sticks and kneeling blockers and lands flat a few metres on | An answer to a stick or a block in the lane | S |
| **Drop pass** | Tap A with the left stick straight back: the puck stays where it is for the mate behind | Two-man rushes | S |
| **Stick lift** | X from behind or beside an opponent without the puck lifts their stick for 0.6 s: no pass taken, no one-timer, no tip | Defence away from the puck, and the answer to tips | M |
| **Winning the draw to someone** | The left stick as X wins the faceoff picks where the puck goes: back, or to a wing | Set plays; today the winner just has it | S |
| **Pulling the goalie** | Losing in the last 45 s, D-pad down: the goalie skates off and a fourth skater (a bot) comes on, the net empty | The best last minute in sport | M |
| **Penalty shot** | Flooring a skater from behind who is alone on the goalie: the play stops and they go in alone | Breakaways finish; a first, small rule. A toggle | M |
| **Shootout** | Overtime still level after 2 minutes: best of three, one at a time, and its own mode on the menu | A quick mode for two people on one couch | M |
| **Dropping the gloves** | After a kill or a pin, both hold LB: the play stops for a short punch-up (tap X on the beat). The winner's team starts with abilities ready | A show, rarely; once a match | L |
| **Hat trick** | Three goals by one skater: the crowd throws its hats on the ice | Pure fun, no rule | S |

Left out on purpose: line changes (three skaters a side, no bench), minor penalties (two against three for long is no fun
to sit through; a kill already gives three seconds of it) and more stoppages.

#### D&D

| Mechanic | How it would work | What it adds | Size |
|---|---|---|---|
| **Levels in a match** | The total score of the scoreboard (ticket 295) is experience. At 150 and 400 points a level: pick one of two perks with the D-pad, play going on (a longer reach, a quicker ability, a harder check). Gone after the match. The team behind gets a little more for each play, so a lead doesn't snowball | Every play counts toward something, and matches differ | L |
| **Saving throws** | When roots, the smite's outer ring or the smoke is about to land, B in the last quarter second saves: half the effect. The weight decides how long that moment is per ability | Abilities get an answer that is skill, not luck | M |
| **Concentration** | Burst, penguin, mirrors and holy light on a mate are held spells: a body check that floors the caster ends them | A reason to hit the caster; a balance lever for the strongest classes | S |
| **Counterspell** | Your Y in the moment an opponent within 6 m starts an ability fizzles both, both on cooldown | Mind games between casters | M |
| **Flanking** | Two teammates on opposite sides of the carrier: their stick checks reach a little further and free the puck more surely | Rewards defending together; pairs with the Rogue | S |
| **Bardic inspiration** | Taking a pass within 2 s of a teammate's steal or block gives a glowing die: the next shot is read a touch later. Spent by shooting | Team play you can see. Also the seed of a Bard class | M |
| **Helping the fallen** | A skater taken out leaves a spirit where it fell; a teammate skating through it brings them back there at once instead of after 3 s | Rescue or keep attacking: a choice | M |
| **Treasure on the ice** | Once or twice a match a chest slides out at centre: a potion of speed, a scroll (ability ready), an iron puck (heavy, hard to stop). Who breaks it open has it | Swing moments, something to fight over. A toggle | M |
| **Lair actions** | Once a match the arena acts, the horn warning first: the alehouse's patrons roll a barrel across, the elven stream freezes a slick of faster ice, the castle's portcullis drops a wall for 5 s | The three arenas play differently. A toggle | L |
| **Natural 20** | The die decides nothing. A goal earned by skill on skill (a deke, a dangle or a tip, then in) rolls a 20 on the scoreboard and the crowd goes mad | D&D's best moment, without luck in the sim | S |

Left out on purpose: dice that decide hits or shots (the owner's rule: no random spread for people) and health points
(a check's five outcomes do that job already).

**Claude's order**, if asked: tips for everyone, the saucer pass and concentration first (small, and they use what is
there), then pulling the goalie, then levels in a match once the scoreboard is in: that one could become what sets the
game apart.

## 13. Decided by Claude, not yet confirmed by the owner

Claude makes sensible default choices instead of stopping to ask, and says which were its own. These still wait for a
yes or a no: tick what you're happy with and say what to change.

**The game and its rules**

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
  1 s, the old race; the winner gets the puck on the stick, not drawn back to a winger.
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
  up; down there it stops a puck 0.9 m either side of its middle up to 0.95 m high (a puck over that goes over); a slow
  puck it keeps, a hard shot bounces back off it; it can't sprint, check or stick-check and turns slowly. Bots kneel in
  a shooter's lane 2.5-7 m from him. The call for a pass it replaced is gone.
- [ ] Precision aim at 40% speed by default.
- [ ] The class moves on A are gone (ticket 86): the Sniper's dash, the old Bruiser's hip check and power stride, the
  Dangler's poke and spin-o-rama. Bring any back (section 12)?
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
  at 0.3 speed (about 5.8 s on screen; the goal's pause is 7.3 s instead of 3.5); a side camera inside the boards;
  every goal, the overtime winner too; any button but pause skips it (offline straight to the faceoff, online only
  your own screen's replay); the sound effects stay quiet during it (no replayed sounds; the crowd and music go on).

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
