# The Ranger (medium)

**In the game** (tickets 115, 122, 162, 198). A person picks it on the join screen or in practice.
[All classes](README.md)

## The owner's words

> "Let's also start the next class. I want the Ranger to be an elf with a cloak. Their passive is faster speed on
> max-strength shots. Their active is drawing an arrow from their quiver and shooting an enemy with their hockey stick,
> which is also a bow (sort of like the barbarian's sword stick). The arrow travels fast, and if it hits it blows up
> small enemies, knocks down mediums, and stumbles heavies." (ticket 115)

> "yes keep her. also we're going to make her a custom meshy bow-stick. give me some concept art first" (ticket 122,
> on the orc huntress)

> "For "with puck" actives that power up the shot, make it power up the next shot rather than actually shooting. For
> ranger specifically it feels weak, like a regular shot. I want ranger to be the steph curry of this game; you get a
> body on her at center ice or she'll make you pay" (ticket 198)

> "lower ranger rocket speed bonus on the shot by 75% for snapshot, 50% for wrist, and 25% for slap shot" (ticket 278)

## Weight

Medium: its own entry, `Skater.ROLES["ranger"]`, size 1 (as the Sniper), its numbers between the Sniper's and the
Dangler's. Claude's numbers.

| Top / sprint | Push | Turn | Weight | Shot | Stamina | Size |
|---|---|---|---|---|---|---|
| 10.4 / 13.0 m/s | 12.5 m/s/s | 3.1 | 0.9 (a little lighter than the Sniper's 1.0) | 34 m/s; 42 at the meter's top | 1.4 (about 4.7 s of sprint) | 1 |

Its hockey stop brakes at 18 m/s/s (the Sniper 17, the Dangler 20).

## Bodies per faction

| The Realm | The Greenskins |
|---|---|
| the D&D game's wood elf ranger (`realm_ranger`): her own hooded cloak and quiver, her greens turned the Realm's blue | the orc huntress (`greenskins_ranger`), a lean huntress in a leather jerkin; the build gives her a hooded cloak and a quiver. Claude's pick; the owner kept her (ticket 122) |

Both have the arrow: it is the class's, not one character's.

## The stick

The bow-stick: a hunter's-yew bow that is itself the stick, its lower limb running down into the hockey blade, with
"the bow string beneath the stick rather than above it" (the owner, ticket 122). Raised to shoot, it turns half round so
the string faces the archer and the blade points at the target. Meshy models `elf_bow_stick.glb` and
`orc_bow_stick.glb`, fitted by `tools/skaters/prep_stick.py`.

| The Realm: a pale carved elven bow, a blue string | The Greenskins: a dark rune-cut orc bow, claws, feathers, rag wraps |
|---|---|
| ![The Realm's bow-stick](../concept/ranger_bow_realm.jpg) | ![The Greenskins' bow-stick](../concept/ranger_bow_greenskins.jpg) |

## Active (Y): the arrow

Numbers from `scripts/sim/match.gd` (`BOW_*`, `ARROW_*`), all Claude's.

- **Y** (V), only without the puck: the stick is the bow.
- **The draw:** the hand goes to the quiver and the bow-stick comes up, turning to face the aim (6 rad/s), slowing a
  little (2 m/s/s). The arrow leaves the string 0.45 s after Y; the whole move takes 0.75 s.
- **The aim:** a person's arrow goes exactly through the crosshair's point, as a shot does. Aimed behind the archer, it
  goes the way the archer faces.
- **Flight:** 45 m/s, straight (across the rink's width in about 0.6 s, faster than any shot), from shoulder height
  (1.45 m), for at most 1.5 s.
- **A hit** on the first opponent skater in its path, by size:

  | Target | What happens |
  |---|---|
  | light (size 0) | bursts, as a body check's burst: drops the puck, out of play, back on an own end-zone dot (ticket 131) after 3.0 s (ticket 157) |
  | medium (size 1) | knocked down for 1.2 s, the puck knocked loose, pushed 3 m/s along the arrow |
  | heavy (size 2) | stumbles: slowed and wobbling 0.6 s, keeps the puck |

- It passes teammates and anyone down or out of play. A goalie's pads stop it dead, no harm done. A miss sticks in the
  boards or the ice for 1 s (in a skater it stumbled or floored, until it gets up); over the glass it's gone.
- **Cooldown:** 10 s from one arrow to the next (longer than the swing's 5.25: it reaches across the rink).

## With the puck (Y): the rocket, the deadeye

Ticket 162, the owner: "Ranger - Extremely fast shot that loses less speed over time"; ticket 198 made it arm the next
shot and made her deadly from range. Numbers from `scripts/sim/match.gd` (`ROCKET_SPEED`, `RANGE_*`) and
`scripts/sim/puck.gd` (`ROCKET_DRAG`), all Claude's.

- **Y** (V) **with the puck** arms her next shot: no shot, a green glow on her blade, ROCKET READY on her HUD. The
  cooldown is spent as she arms it. Losing the puck or passing it loses the charge (CHARGE LOST), as the barbarian's
  blast; so does being knocked down or killed, a shot she is winding up with it (concentration, ticket 301).
- **Her next shot** (LT, held and let go, exactly through the crosshair as always) is the rocket. How much
  faster it leaves than the same shot without it depends on the shot (ticket 278, `ROCKET_SHARE`): a snap gets a quarter
  of the bonus, a wrist shot half, a slap three quarters. The whole bonus is up to 50 m/s from 26 m out and up to her
  full-power 42 from 10 m in, in between in a straight line; a shot already faster than that gets none, never less than
  its own speed. (Before, every armed shot left at that speed.)

  | Leaves at (m/s) | Without the rocket | Armed, 10 m out | Armed, 26 m out | Before ticket 278, 10 / 26 m |
  |---|---|---|---|---|
  | Snap | 25.6 | 29.7 | 31.7 | 42 / 50 |
  | Wrist shot, the meter half way | 28.6 | 35.3 | 39.3 | 42 / 50 |
  | Wrist shot, the meter's top | 31.6 | 36.8 | 40.8 | 42 / 50 |
  | Slap | 48.3 | 48.3 | 49.6 | 42 / 50 |

  Since ticket 365 (Sean: "Bump up the speed of all shots by about 10 MPH") every number in this table is 4.47 m/s higher
  (the whole bonus up to 54.47 m/s, `ROCKET_SPEED`, from her 46.47 full-power speed). Let go in a gold band (ticket 364,
  Sean: "A perfect shot should also boost the speed of abilities") the rocket leaves at the perfect boost of her armed shot
  at the meter's top (`Match.boosted`), and since ticket 467 1.8 m/s (4 mph, `ROCKET_PERFECT`) more, so that Y is felt on a
  perfect shot from anywhere (the owner's note: "wrist shot speed is 123 with or without Y active"): a perfect wrist
  57.0 m/s from 10 m, 57.9 from 26 m (her plain perfect wrist 55.2), a perfect slap 66.7 / 68.2 (plain 64.9).

  The puck keeps **0.2** of its usual drag till anything touches it or it bounces.
- **The deadeye:** the further out she shoots it, the harder it is to read. From 10 m out it grows to all of it at
  26 m: there the goalie reads it late nine times in ten (#270: until then it doesn't move for it; #274: always in time
  to move, a reaction plus 0.08 s before it gets there), and misreads where it crosses by 0.55 m more (#274; 0.15
  before). From 25-30 m at a goalie set in its net, about a
  third of her rockets score (the sim test: 32% of 144 corner shots; her full-power shot from there: 10%); from 18-20 m
  about a quarter. In bot matches her rockets score as before #270 (36-41%). Close in (8 m) no edge: about as any shot of hers.
  Since ticket 278 the deadeye matters more than the speed from range: at a set goalie a bot's armed wrist shot at the corners scores
  32% from 25 m and 29% from 30 m, though it leaves 10 m/s slower than before (16% and 28% then), a snap 31% and 30%, a
  slap 11% and 13% (the goalie sees its wind-up); from 8 m none of them more than 1%.
  The edge is in the puck, not the goalie's numbers, so it holds if the goalie's reactions are retuned (with them 30%
  quicker it was still about 4 in 10).
- **Cooldown:** the arrow's 10 s, one cooldown for both (with the puck the ability icon beside the crosshair shows the rocket, ticket 165).
- **Look and sound:** arming: a green glow round the blade with motes circling it, a soft high bowstring; the shot: the
  puck's streak long, thick and bright green, the shot's crack and the bowstring's whoosh, low; DEADEYE! on her HUD
  from about 18 m out.

## Passive: the full-power shot

The owner: "faster speed on max-strength shots". Let go with the meter in its top 5% (`Match.FULL_POWER`, 0.95: about
75 ms round the top for a person) and the shot leaves at **42 m/s**, faster than the Sniper's 38. Anywhere else it's the
Ranger's own scale, up to 34 m/s. Since the three shots (ticket 217) the full-power shot is the **slap**: LT held to the
meter's top winds it up (the goalie sees that) and it leaves at 48 m/s (ticket 228: every slap is 15% above the
class's shot, hers above her 42); a wrist shot runs from 26 to about 32 m/s up the meter, a snap 26 m/s.

## How bots use it

The Ranger is the medium of the bots' usual line-up since ticket 242 (it was the Sniper, now hidden), so there is one on
every side nobody changes, and she takes the faceoffs; people pick her for themselves or for a bot (the join screen,
ticket 200), and tools by `r` (selfplay `--lineup=hrg,hrg`, `balance_check`'s R). In `scripts/sim/bot.gd` (`_arrow_at`), Claude's numbers:

- **The arrow:** at an opponent who has the puck, or is within 3 m of a loose one; 5 to 28 m away (closer, a check does
  the job; further, the target has time to turn); within 1.6 rad either side of the way it faces; no teammate within
  1.2 m of the line. It leads the target by the draw and the flight and aims at 55% of its height. Even lined up it
  shoots on only 0.8% of the ticks: a few arrows a match, not one every cooldown.
- **The rocket** (`_rocket_at`): with the cooldown ready, 18 to 32 m out (about the blue line to beyond centre ice) in
  front of the net with an angle and a lane, she arms it on 5% of the ticks while lined up; armed, she shoots it (a hard wrist shot) at the
  open side of the net from the first spot within 32 m with an angle and a lane.
- **Defending her** (`_ranger_threat`): a Ranger carrying the puck more than 14 m from their net with the rocket ready
  or armed gets no room: the nearest defender skates straight at her, sprinting.
- **The passive:** a bot's slap (ticket 217: from 10 m out with nobody within 5 m) is always at the top; its hard wrist
  shot (from beyond 7 m) asks for the meter's top half the time (`TOP_CHANCE`), otherwise 0.9 (both times `WRIST_TOP`).

## Effect and sound

- **Look:** the `bow` clip (reach, nock, full draw, loose, follow-through); the nocked arrow and the drawn string are in
  the model (the `fb_arrow` and `fb_string` bones). Once loosed the arrow is drawn by the archer's view: 0.95 m long,
  with a streak behind it in flight, stuck where it lands. A burst light skater is the body check's cartoon puff.
- **Sound** (`scripts/audio.gd`): the arrow tapped onto the string as the draw starts (a soft, low tap); the string's
  twang and whoosh on the loose (free synth, `tools/synth_bow.py`); a thock where it strikes. A hit that floors adds the
  knockdown's thud; one that bursts adds a deeper thud, the crowd's gasp and a cheer. A miss in the boards or the ice
  thocks too.

## Counters: what beats it

- **The draw.** 0.45 s with the bow raised: turn, cut across the line, or close in (a bot won't shoot under 5 m).
- **Size.** A heavy only stumbles and keeps the puck.
- **Bodies in the way.** It hits the first opponent it meets: a teammate can take it for the carrier.
- **The cooldown.** 10 s, and the Ranger can't shoot it while carrying the puck (Y with the puck is the rocket,
  which spends the same cooldown).
- **The rocket** needs room: get a body on her at centre ice and she has to pass (losing the charge) or shoot it
  through you. It is a shot: a body in the lane blocks it, the goalie still saves about half from range, and close in
  it is little more than the same shot without it. A rocket armed leaves no arrow for 10 s.
- **The goalie** blocks it with no harm.
- **The passive** needs the slap (ticket 217): its wind-up slows her and the goalie sees it coming; any other shot is a
  soft 30 m/s or less.

## Tickets

- Ticket 62: Y becomes the class ability.
- Ticket 115: the class, the elf and the orc huntress, the arrow, the passive, bots, online.
- Ticket 122: the hunter's-yew bow-sticks from concept art to Meshy; the orc huntress kept.
- Ticket 131: the respawn on the own end-zone dots.
- Ticket 162: the rocket, Y with the puck.
- Ticket 198: the rocket arms the next shot; the deadeye from range; bots arm it far out and press her there.
- Ticket 217: the three shots from LT; her full-power shot is the slap.
- Ticket 242: the Sniper hidden; she is the bots' usual medium.
- Ticket 301: concentration: floored or killed, the armed rocket is lost.
- Ticket 278: the rocket's speed bonus by shot type: a quarter for a snap, half for a wrist shot, three quarters for a slap.

## Open questions

- **Bots** play her by default since ticket 242 (the usual line-up's medium). Her rocket scores a good share of bot
  matches' goals: is that right for the class every match now has on both sides?
- **Balance.** `balance_check` has Ranger match-ups (RRR v HHH, MMM, LLL; HRL v HML) but no verdict is recorded in the
  design document yet.
- **Several medium classes.** The Druid and the Monk came with their own `ROLES` entries too: does the Ranger stay its
  own `ROLES` entry with its own numbers, or move to the shared medium body?
