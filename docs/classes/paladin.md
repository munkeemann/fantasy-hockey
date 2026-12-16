# The Paladin (heavy)

**In the game** (tickets 123, 155, 161, 177). A person picks it on the join
screen or in practice. All numbers are Claude's. [All classes](README.md)

## The owner's words

> "Heavy will be barbarian and paladin to start." (ticket 82)

> "For his ability lets make him smite the area around him, knocking people back and knocking light players down."
> (ticket 123)

Sean (ticket 155): "The Paladin's ability only seems to work at a very short range. Make it so that when you use it
very close they are killed (similar to how the barbarian works), but if they are further away (within the boundary of
where the marks are on the ground) they are knocked away and lose the puck."

> "Paladin - cannot be knocked down, exploded, poke checked, or bumped for 2 seconds as he's filled with holy light"
> (ticket 161: his Y with the puck)

> "he should shrug these off too. he shrugs off everything for 2s" (ticket 177: the other classes' abilities)

> "let's bump the paladin and barbarian speed up to near medium-weight speed. but make it harder for them to change
> direction. that will be the downside of their increased weight." (ticket 285)

> "i want them to be slower to turn relative to the field, but not slower than they were before. I think their lack of mobility is a huge factor in their win rate right now."
> (ticket 291)

## Weight

Heavy: its own entry, `Skater.ROLES["paladin"]`, size 2 and weight 1.6 (as the Barbarian), a touch slower and
steadier than the Barbarian.

| Top / sprint | Push | Turn | Weight | Shot | Stamina | Size |
|---|---|---|---|---|---|---|
| 9.6 / 12.0 m/s (8.8 / 10.8 before ticket 285) | 9.0 m/s/s | 2.6 (2.3 before ticket 285, 1.7 with it) | 1.6 | 30 m/s | 1.1 (about 3.7 s of sprint) | 2 |

Its hockey stop brakes at 13 m/s/s. Measured sprinting, alone (before ticket 285, then the Sniper): 30 m from rest 3.6 s
(3.8; 3.3), a 90 degree turn 1.03 s and 7.5 m wide (1.05 s, 6.9 m; 1.02 s, 7.7 m), turning right round 1.7 s (1.7; 1.7).
Heavy-only rules (the heavy check's reach, the bots' habits with a heavy) go by
`Skater.weight_of`, so they hold for him too.

## Bodies per faction

| The Realm | The Greenskins |
|---|---|
| a white-and-gold plate knight made for the game (Meshy, rigged; `realm_paladin`, 1.98 m; a blue tabard like the fighter's on the blue team, the plate warmed toward peach on the orange team). The owner's pick of the concept | the D&D game's orc berserker in spiked black plate (`greenskins_paladin`, 2.2 m). Claude's pick, until the owner says otherwise |
| ![The Realm's knight](../concept/paladin_knight_realm.jpg) | |

Both have the smite and the holy light: they are the class's, not one character's.

## The stick

Each carries a Meshy hammer-stick, the owner's picks of the concept art, fitted by
`tools/skaters/prep_paladin_stick.py` (stood on the blade, textures cut to 1024 px).

| The Realm: white steel and gold, a sun-marked warhammer head above the blade | The Greenskins: a bronze-plated shaft with a war hammer on top and a scowling sun medallion |
|---|---|
| ![The Realm's hammer-stick](../concept/paladin_stick_realm.jpg) | ![The Greenskins' hammer-stick](../concept/paladin_stick_greenskins.jpg) |

## Active (Y without the puck): Smite

Numbers from `scripts/sim/match.gd` (`SMITE_*`).

- **Y** (V), without the puck (ticket 161: with the puck Y is the holy light, below).
- **The move:** the stick comes up overhead in both hands (a wind-up anyone can read) and slams blade-first on the
  ice 0.4 s after Y; 0.85 s in all. He faces the left stick's way as Y goes down, can still turn that way slowly
  (3 rad/s) in the wind-up, and slows (4 m/s every second), feet planted.
- **Where it's measured from** (ticket 155): the strike point, where the stick hits the ice (1.2 m in front of him,
  a little to his stick side), to the opponent's middle (where its skates are). The pillar of light rises there and
  the crack is centred there.
- **Close in, the kill ring: 1.5 m** (Claude's number, ticket 155). The head comes off, exactly as the barbarian's
  swing does it: the puck dropped, out of play, back on an own end-zone dot after the head-off time. Every size. A
  faint gold ring on the ice shows it.
- **Out to the marks: 4 m**, the crack's edge (a thin rim crack that the long rays run into). The sim and the view
  share the one number (`Match.SMITE_R`; `smite_fx.gd` lays the rim exactly there), so they can't drift. Everyone
  between the kill ring and the rim is thrown straight away from the strike and **loses the puck**, every size: 10 m/s
  just past the kill ring falling to 6 m/s at the rim, times 1.0 for a light, 0.8 for a medium, 0.5 for a heavy.
  Whatever they were doing ends (one pinned to the boards is freed).

  | Target | Kill ring (to 1.5 m) | Out to the rim (1.5-4 m) | The puck |
  |---|---|---|---|
  | light | head off | knocked down for 1.1 s | always lost |
  | medium | head off | knocked back (slowed and wobbling, as a body check's knock-back) | always lost |
  | heavy | head off | stumbles | always lost |

  A puck knocked loose squirts away along the throw. Past the rim, nothing.
- **Never** a goalie (goalies stay out of the class abilities), a teammate, or anyone already down, getting up or out
  of play.
- **Cooldown:** 10 s (as the Ranger's arrow). The ability icon beside the crosshair (a hammer) counts it down (ticket 165).

Measured in the sim tests (distances from the strike point): every size 1 m out loses its head and the puck; a
light 1.4 m out loses its head, 1.6 m out is floored, 3.9 m out floored, 4.1 m out untouched; 2.5 m out a light is
thrown 8.1 m/s, 3 m out a medium 6.0 and a heavy 3.8; a heavy 3.8 m out still loses the puck (thrown 3.2 m/s). A
goalie 0.8 m from the strike is untouched, and so is a teammate in the kill ring.

Why it felt short-ranged before ticket 155 (measured): the reach was 4 m from his middle and the crack was drawn round
his middle, but the long rays ran out at random lengths (half of them stopped at 2.5-3.4 m, the farthest mark at
3.76 m), so the edge was hard to read, and the pillar of light, where the eye looks, was 1.2 m in front of him. And
out there it hardly did anything: only a light lost the puck; a medium kept it beyond about 2 m and a heavy always
did, and a heavy at the edge was only nudged at 2.5 m/s.

## Active (Y with the puck): Holy light

**In the game** (ticket 161). Numbers from `scripts/sim/match.gd` (`HOLY_*`), Claude's but the owner's 2 s.

- **Y** (V) with the puck: he is filled with holy light for **2 s** (`Match._holy_light`, `Skater.holy_t`). No
  wind-up: he keeps skating, steering and carrying the puck as usual, and can pass or shoot meanwhile; the light lasts
  the full 2 s whether he keeps the puck or not.
- **While it lasts** he is the steadfast brace everywhere, not only at the boards:
  - **Body checks** bounce off whatever their force: no stumble, knock-back, knockdown, explode or pin, no wobble; he
    keeps the puck and his speed, and the checker is stopped dead and pushed back off him (up to 2.5 m/s). The play
    log's check line says `holy` (with `would`: what it would have been).
  - **Stick checks** can't knock his puck loose: the blade meets it and it stays on his stick (a `holy_block` event).
  - **Bumps** don't move him: a skater running into him takes the whole shove and bounces off. Goalies shove as ever.
  - **The class abilities** too (ticket 177, the owner: "he shrugs off everything for 2s"): an arrow glances off him
    and falls (no burst, floor or stagger); the Druid's roots don't take him as a target (the crosshair passes over
    him), and if he lights up after they locked on, the vines burst and can't hold him; the barbarian's swing rings
    off (his head stays on); an enemy Paladin's smite doesn't throw or floor him; the barbarian's blast shot (ticket
    160) doesn't burst through him or floor him (the blast is spent on him and the puck comes to him as any shot); the
    barbarian's rebuff (ticket 168) doesn't knock him back. He keeps the puck through all of them; each but the rebuff
    is a `holy_block` event (`how`: `arrow`, `roots`, `swing`, `smite`, `blast`).
  - **Not the freeze:** the Sorcerer freezes the puck, not him, so a puck on his stick freezes and he loses it like
    anyone.
  - One check does all of this, `Match.untouchable`: every hit path asks it, and a new ability's will too.
- **Cooldown:** the smite's 10 s (one cooldown for both of his Y moves).

Measured in the sim tests: a Barbarian's 13 m/s check floors a Paladin and takes the puck; in holy light it bounces off,
he keeps the puck and doesn't move; the check that explodes a Dangler can't; a hard check into the boards doesn't pin
him; 0.01 s after the 2 s it lands again. A stick check that knocks his puck loose without the light leaves it on his
stick with it. A Dangler at 7 m/s moves him 0.84 m without the light, not at all with it.

## Passive: steadfast

Can't be pinned on the boards (Claude's suggestion in GAME_DESIGN section 12, kept). "Pinned" is the body check's pin
(ticket 76), the only thing in the game that holds a skater on the boards. A check that would pin him is shrugged
off instead: he braces, wobbles, keeps the puck and his speed (less any push into the boards), and the checker
bounces off. The play log's check line says `brace`. In open ice he takes checks as any heavy does. In the sim tests
a Barbarian in the same spot is held 1.48 s; the Paladin isn't held at all.

## How bots use it

A Paladin bot plays as a heavy (ticket 292; the owner: "they probably do best near the net; obstructing goalie vision
and shooting rebounds on offense, clearing bodies and pucks from the net of defense. slamming people into the boards,
etc."): in front of the net while his team attacks, outside the crease and on the goalie's line to the puck, shooting
rebounds as he takes them, with a lighter mate at the point; and a body check on anyone in reach when it frees the puck,
pins him or (near the puck or a net) floors him. Numbers and what was tried: [the design document](../DESIGN.md), "Bots:
the heavies". With the smite ready, he looks at where everyone will be at the strike and where
the stick will land (it turns toward the way it smites), and smites when:

- an opponent it can face will be well inside the kill ring (80% of it; 6% of ticks), facing that one, or
- two or more opponents will be within 85% of the reach (4% of ticks), or
- one in reach has the puck, or the puck is loose by him with an opponent in reach nearer it than any of his
  teammates (3% of ticks, was 2%: the smite always frees the puck now),

never while he has the puck (ticket 161), and never counting an opponent in holy light (ticket 177). Otherwise it
faces the carrier or the crowd's middle. Carrying the puck, with the light ready, it lights up when an opponent skater
is within 3.5 m coming at him at 1 m/s or more, or within 1.8 m (15% of ticks: about a tenth of a second to react;
`Bot._holy_at`).

Ticket 161, 6 games, seed 3, PML v PML: 5.2 holy lights a game, 18 checks and stick checks turned away in all, 10.2
smites a game, problems 0 (before ticket 155's ranges). Bots play the usual three classes (the Barbarian, the Ranger, the Rogue); the Paladin plays when a person picks
it, for themselves or for a bot (the join screen, ticket 200), or a tool's line-up asks (selfplay `--lineup=pml,pml`).

In bot matches (6 games, seed 3, problems 0): a Paladin on each side (PML v PML) 4.3 goals a game, save % 77.1,
9 smites a game, half of them reaching two or more; PRL v PHL 6.2 goals, save % 72.7, 13.7 smites. The usual three of the time
(HML v HML) on the same seed: 5.2 goals, save % 76.3.

After ticket 155 (PML v PML, 20 games, seeds 100 / 200, before in brackets): 30.1 / 29.6 smites a game (9.2 / 10.1),
heads off 10.3 / 11.1 a game (none), knocked away 23.5 / 21.1 (hit 13.4 / 14.3), pucks knocked loose 137 / 155 (32 /
37), goals 10.1 / 10.6 a game (9.8 / 11.2), save % 48.2 / 47.8 (51.6 / 47.9), problems 0. With a 1.5 m kill ring
there is nearly always someone worth smiting, so the bots smite about every time it's ready (10 s): two Paladins
take about 10 heads a game, against the barbarian's 1.7. Worth Sean's feel in play.
Merged with the holy light (tickets 161, 177; PML v PML, 20 games, seed 100): 25.6 smites a game, 9.2 heads off,
20.3 knocked away, 4.8 holy lights a game, 4.3 goals a game, save % 75.0 / 80.1, problems 0.

## Effect and sound

The owner's pick, look 2 of the concept: a pillar of golden light shooting up from where the stick strikes, and a
sun-shaped crack spreading across the ice in rays 4 m out, so the crack shows the reach. Since ticket 155 the long rays
end on a thin rim crack at exactly 4 m from the strike point, and a faint gold ring marks the 1.5 m kill ring.

![Smite: the concepts](../concept/paladin_smite.jpg)

- **Look** (`scripts/view/smite_fx.gd`, its own piece): a pillar of gold light 7 m up, white at its core, gone in
  0.5 s; a flash at the blade; the crack (`assets/fx/smite_crack.png`, made by `tools/make_smite_crack.py`) spreading
  out in 0.14 s, held, and faded by 1.6 s; gold sparks and ice chips thrown up and falling back. The HUD says SMITE!
  when it reaches someone, with a camera kick.
- **Sound** (free synth, `tools/synth_smite.py`): his skates dig in as the stick goes up (the hockey stop's scrape,
  low); the strike is its own deep boom, ice crackle and bell; each light it floors thuds down; two or more reached
  gets the crowd's gasp and a cheer.
- **Holy light** (ticket 161; `scripts/view/holy_fx.gd`, its own piece, from `Skater.holy_t`): the smite's gold as a
  soft aura round him for the 2 s: a flash as it starts, two breathing shells of gold light round his body, a gold halo
  ring on the ice under him, gold motes rising, a gold light on him; it flickers over the last 0.5 s and fades out.
  The HUD says HOLY LIGHT! to the person who pressed it. Sound: the smite's sound, softer and higher; a stick check
  that can't take his puck rings off it (the post's clang, quiet). Pictures: `scene_shot.gd -- <out>
  --look=realm_paladin --cells=holy_start,holy,holy_end`.

## Counters: what beats it

- **The wind-up** (0.4 s overhead): get out of the 4 m reach, and above all out of the 1.5 m in front of him.
- **Size.** A heavy at the edge is only shoved (though it loses the puck).
- **The cooldown** (10 s), and he's planted through the move.
- **Open ice.** Steadfast only matters at the boards: in the middle he takes checks as any heavy.
- **The goalie** is immune.
- **Holy light** (with the puck): wait the 2 s out (it flickers before it ends) or take the passing lane; nothing
  gets at him meanwhile, except the Sorcerer's freeze, which takes the puck off him. Bots don't spend a swing, an
  arrow or a smite on him while it lasts.

## Tickets

- Ticket 82: the weights and classes.
- Ticket 123: the class.
- Ticket 161: the holy light, Y with the puck.
- Ticket 177: the holy light shrugs off the class abilities too.
- Ticket 155: the kill ring and the knock-away with the puck lost out to the marks; the reach measured from the
  strike point and the crack's rim drawn exactly on it.
- Ticket 76: the pin he can't be held by.
- Ticket 301: concentration has nothing to end in his holy light: nothing can floor him in it.

## Open questions

- All numbers above, once the owner has played it. The kill ring's 1.5 m (ticket 155) is Claude's, as is measuring
  from the strike point rather than his middle.
- Steadfast reads "pinned" as ticket 76's pin (Claude's reading). Is that what the owner meant?
- The Greenskins' body (the orc berserker) is Claude's pick: keep it, or a Meshy orc paladin?
- Can a smite stack with a teammate's body check or the barbarian's swing on a floored skater? (Today a floored
  skater is passed over by the smite; others' hits work as usual.)
