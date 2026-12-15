# The Barbarian (heavy)

**In the game.** The heavy the game started with, called the Bruiser until ticket 242 (the owner: "officially rename
Bruiser to Barbarian"). What follows is the Realm's; the Greenskins' Barbarian is the orc warlord, below. [All classes](README.md)

## The owner's words

> "Let's start with the barbarian. I want it's Y to take a slow, hard swing with it's stick like a baseball bat. if it
> makes contact with an opponent, it removes their head and they respawn at center ice after one second."
> (ticket 63)

> "for example barbarian's active is beheading with his sword-stick, and his passive is he can't be exploded."
> (ticket 82, section 12 of the design document)

## Weight

Heavy: the heaviest body (`Skater.ROLES["heavy"]`). Slow to start, hard to stop, hits hardest.

| Top / sprint | Push | Turn | Weight | Hardest shot | Stamina | Size |
|---|---|---|---|---|---|---|
| 9.0 / 11.0 m/s | 9.0 m/s/s | 2.2 (the widest) | 1.6 (the heaviest skater) | 30 m/s | 1.0 (about 3 s of sprint) | 2 |

He carries the stick low (ticket 38, from the owner's photo) and stands a little taller than the D&D model (ticket 31).

## Bodies per faction

| The Realm | The Greenskins |
|---|---|
| the barbarian (look `realm_heavy`) | the orc warlord (`greenskins_heavy`): the same body and numbers, no class ability and no passive yet |

The ability belongs to the character, not the weight (`Skater.ABILITIES`): the orc warlord is meant to get his own one
day, not the swing.

## The stick

The war-cleaver (ticket 27): a sword blade for a shaft, a hockey blade at the end. The owner: "Use meshy to make a new
hockey stick for the heavy. It's got a sword blade for a shaft but a hockey blade at the end." Of three Gemini
concepts (a knight's greatsword, an orc war-cleaver, a dwarven runeblade) the owner picked the second: "Do #2 and add
it to the barbarian". Meshy model: `assets/sticks/war_cleaver_meshy.glb`.

![The picked concept: the war-cleaver](../concept/heavy_stick_2.jpg)

![The three options](../concept/heavy_stick_options.jpg)

## Active (Y): the bat swing

Numbers from `scripts/sim/match.gd` (`SWING_*`), all Claude's.

- **Y** (V on the keyboard), only without the puck: the stick has to be free.
- He faces where the left stick points (straight ahead when it's centred) and can still turn that way slowly in the
  wind-up (3 rad/s), then he's committed. He slows through the swing (3 m/s/s), feet planted.
- **Timing:** a 0.45 s wind-up anyone can read; the swing itself 0.2 s, the stick sweeping level at head height from
  93 degrees to his stick side to 93 degrees to the other; a follow-through; 1.0 s for the whole move.
- **Reach:** 1.9 m, his middle to theirs (the stick's end is about 1.7 m out, plus the head it meets).
- **A hit:** any opponent skater the stick sweeps past within reach loses its head. It drops the puck where it is
  (loose, still), is knocked along the swing, lies headless out of play for 3.0 s (#157; 1.0 s before), then is back whole on one of its own
  end-zone dots (ticket 131; before, centre ice).
- **Never** a teammate, a goalie, or a skater already down or out of play.
- **Cooldown:** 7 s from one swing's start to the next, hit or miss.

## Active with the puck (Y): Blast (ticket 160)

> "Barbarian - it makes his next shot explode through the first defender it hits (not including the goalie)" (ticket 160)

Numbers from `scripts/sim/match.gd` (`BLAST_*`), all Claude's.

- **Y with the puck** charges his next shot: an ember glow and sparks on his blade, "SHOT CHARGED!" on his screen.
  It spends the same 7 s cooldown as the swing (one cooldown for both).
- The charged shot glows in flight. The **first opposing skater** it reaches, one that would block it or catch it, or
  whose body it meets in the air (up to 1.8 m, ticket 201), is blasted: a **light or medium bursts** (as a huge body
  check; back on an own end-zone dot 3 s later, ticket 157), a
  **heavy is knocked down** (1.2 s). A fireball goes off where it went through, and the puck carries on at 80% of its
  speed, still his shot, on its own path: no bounce, no turn.
- **His crosshair looks through opponents while the shot is charged** (ticket 208, the owner: "it still seems to bounce
  off of whoever it hits. i want it to fly on it's original path instead"): aimed at the net past a defender, the
  crosshair is on the net, not his body, so the shot flies at the net, bursts the defender in its lane, and flies on
  into the net. (Before, the crosshair stopped on his body and the shot climbed at his chest, then sailed on up over
  the net, which looked like a bounce off him.) Teammates and the goalie still catch the crosshair.
- **Goalies** are never blasted: they save it as any shot, and that spends it. So does a teammate's touch, a stick
  check, a freeze, or the puck slowing right down.
- **Lost:** if he's knocked off the puck, or passes it, before he shoots (the cooldown stays spent).
- **Bots:** with the puck in range (within about 15 m of the net, from a decent angle) and an opponent in his lane,
  now and then he charges it, then shoots hard from the first good spot, through the traffic. About 1.5 a game.
- **Look and sound:** the glow and sparks, then an orange fireball and flying sparks (`scripts/view/blast_fx.gd`); a
  burst defender's own burst on top. A low magic hum on the charge; the check's crack and the boards' boom, deep, on
  the blast.

## Passive: Rebuff (ticket 168)

> "barbarian passive is that he lightly knocks back any medium or light character that contacts him" (ticket 168)

Numbers from `scripts/sim/match.gd` (`REBUFF_*`), all Claude's.

- Any opponent **medium or light** skater whose body touches his is knocked back a little, straight away from him: at
  least 3.5 m/s away, sluggish for 0.25 s, rocking for 0.35 s. It stays on its feet and **keeps the puck** ("lightly").
- **Never** a heavy, a goalie, or a teammate (Claude's choice: the owner's "any" could mean teammates too; the switch
  is `Match.REBUFF_MATES`).
- Once a pair every 0.6 s, so a skater leaning on him isn't knocked every tick. Not while he is down, getting up or
  pinned.
- A check on him is still a check; a rebuff is the bump.
- Only the barbarian (`Skater.REBUFF_LOOKS`), not the orc warlord.
- Sound: a light thud (the body check's crack, low and soft). In bot matches about 13 a game.

### Before ticket 168: "can't be exploded"

The owner's first idea ("he can't be exploded"). There is no rule of his own for it. He is
safe from bursting anyway, because he is a heavy:

- a body check from a smaller skater can never explode a bigger one (ticket 75: "a light can never explode a heavy");
- a Ranger's arrow only stumbles a heavy.

The one gap is another heavy: two skaters of the same size can explode each other on a big enough check (a score of
20; between heavies that needs a closing speed of about 20 m/s, more than two sprinting Barbarians reach, so it
practically never happens). The same protection covers the orc warlord and the Paladin. See open questions.

## How bots use it

`scripts/sim/bot.gd`, `_swing_at`; Claude's numbers: "often enough to be seen a few times a match, rarely enough that
the match stays hockey".

- Only when the swing is ready, he can act, and play is on.
- A target: an opponent who has the puck, or is within 3 m of a loose puck (or of a teammate's).
- He looks 0.55 s ahead (the wind-up and half the swing), both skating on: if the target will be within the 1.9 m reach
  in front of him (and is within 3.4 m now), he swings at it a quarter of the ticks it stays lined up.
- Otherwise he plays as any heavy, as the orc warlord does.
- In bot matches (13 Dec): about 2.7 to 3.2 swings and 1.3 to 1.7 heads off a game. In `tools/balance_check.gd` the
  swing gives the Realm no edge (+0 points, give or take 18; it was +27 before the stick check).
- A known quirk (ticket 90's leads): at a faceoff he swings at the other centre instead of taking the draw, and wins
  only 6.5% of them.

## Effect and sound

- **Look:** the `swing` clip (wind-up, swing, follow-through). On a hit the victim's head bone shrinks to nothing and a
  copy of the head pops off the shoulders and flies away along the swing, tumbling, then shrinks away; the body is
  knocked along and lies on the ice (`scripts/view/skater_view.gd`).
- **Sound** (`scripts/audio.gd`, all from sounds the game already has): his skates dig in for the wind-up (the hockey
  stop's scrape, low); a whoosh as the stick comes round; a hit is the big check's crack and thud, deep, with the
  crowd's gasp and a cheer a third of a second later; the head popping back on at its dot is a soft menu ping.

## Counters: what beats it

- **The wind-up.** 0.45 s of a big, slow wind-up: skate out of the 1.9 m reach, or past him, and he's committed.
- **The puck.** He can't swing while he carries it: make him carry it. And a pass away from a carrier he's lining up
  leaves him nothing to swing at.
- **The cooldown.** A miss costs him 7 s, and he's slowed and planted through the whole second.
- **Being down.** A skater already on the ice is passed over.
- **The goalie** is never hit.
- **Speed.** He turns the widest and starts the slowest; a light skater can stay out of reach.

## Tickets

- Ticket 27: the war-cleaver (concept art, Meshy).
- Tickets 31 and 38: hands on the stick, standing taller, carrying it low.
- Ticket 62: Y becomes the class ability.
- Ticket 63: the bat swing (PR 73).
- Ticket 75: the body check and bursting (where "can't be exploded" comes from).
- Tickets 78 and 90: the balance check and the numbers.
- Ticket 131: the respawn on the own end-zone dots.
- Ticket 160: Blast, his ability with the puck.
- Ticket 168: the passive, Rebuff.
- Ticket 242: the Bruiser officially renamed the Barbarian, on both sides.

## Open questions

- **Blast by size.** A heavy defender is knocked down, not burst (Claude's call): should it burst him too?
- **The passive's reach.** Rebuff leaves his teammates alone and never costs the puck (Claude's choices): should a
  teammate bounce off him too, or a hard bump jar the puck loose?
- **The orc warlord.** Since ticket 242 he is a Barbarian too, with no ability and no passive. Does he get the human's
  (his model already has the `swing` clip), or a move of his own?
- **Faceoffs.** The bot swinging instead of taking the draw.
- **Respawn.** The owner's words say centre ice; ticket 131 moved it to the own end-zone dots.
