# The Ranger (medium)

**In the game** (tickets 115, 122). A person picks it on the join screen or in practice. [All classes](README.md)

## The owner's words

> "Let's also start the next class. I want the Ranger to be an elf with a cloak. Their passive is faster speed on
> max-strength shots. Their active is drawing an arrow from their quiver and shooting an enemy with their hockey stick,
> which is also a bow (sort of like the barbarian's sword stick). The arrow travels fast, and if it hits it blows up
> small enemies, knocks down mediums, and stumbles heavies." (ticket 115)

> "yes keep her. also we're going to make her a custom meshy bow-stick. give me some concept art first" (ticket 122,
> on the orc huntress)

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
`orc_bow_stick.glb`, fitted by `tools/skaters/prep_bow_stick.py`.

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
  | light (size 0) | bursts, as a body check's burst: drops the puck, out of play, back on an own end-zone dot after 1.0 s (ticket 131) |
  | medium (size 1) | knocked down for 1.2 s, the puck knocked loose, pushed 3 m/s along the arrow |
  | heavy (size 2) | stumbles: slowed and wobbling 0.6 s, keeps the puck |

- It passes teammates and anyone down or out of play. A goalie's pads stop it dead, no harm done. A miss sticks in the
  boards or the ice for 1 s (in a skater it stumbled or floored, until it gets up); over the glass it's gone.
- **Cooldown:** 10 s from one arrow to the next (longer than the swing's 7: it reaches across the rink).

## With the puck (Y): the rocket

Ticket 162, the owner: "Ranger - Extremely fast shot that loses less speed over time". Numbers from
`scripts/sim/match.gd` (`ROCKET_SPEED`) and `scripts/sim/puck.gd` (`ROCKET_DRAG`), all Claude's.

- **Y** (V) **with the puck** shoots at once, exactly through the crosshair's point as LT's shot does; the meter has no
  say. (Claude's choice: a shot at once, not arming the next LT shot: Y stays one press, one action.)
- **54 m/s** off the stick (her full-power shot 42, the Sniper's 38), and the puck keeps **0.2** of its usual drag till
  anything touches it or it bounces: after 20 m about 53 m/s, where a 42 m/s shot is down to about 40.
- **Cooldown:** the arrow's 10 s, one bar for both.
- **Look and sound:** the puck's streak long, thick and bright green; the shot's crack and the bowstring's whoosh, low.
- **Goalies** still save it: half the goal grid's rockets go in (as many as 38 m/s shots); in bot matches about two in
  three were saved.

## Passive: the full-power shot

The owner: "faster speed on max-strength shots". Let go with the meter in its top 5% (`Match.FULL_POWER`, 0.95: about
75 ms round the top for a person) and the shot leaves at **42 m/s**, faster than the Sniper's 38. Anywhere else it's the
Ranger's own scale, up to 34 m/s.

## How bots use it

Bots play the usual three classes; the Ranger plays when a person picks it or a tool's line-up asks for it (selfplay
`--lineup=hrl,hrl`, `balance_check`'s R). Then, in `scripts/sim/bot.gd` (`_arrow_at`), Claude's numbers:

- **The arrow:** at an opponent who has the puck, or is within 3 m of a loose one; 5 to 28 m away (closer, a check does
  the job; further, the target has time to turn); within 1.6 rad either side of the way it faces; no teammate within
  1.2 m of the line. It leads the target by the draw and the flight and aims at 55% of its height. Even lined up it
  shoots on only 0.8% of the ticks: a few arrows a match, not one every cooldown.
- **The rocket** (`_rocket_at`): with the cooldown ready, 9 to 21 m out in front of the net with an angle and a
  lane, 4% of the ticks while lined up, at the open side of the net.
- **The passive:** a bot's hard shot (from beyond 7 m) hits the meter's top half the time (`TOP_CHANCE`), as a person
  would; otherwise it lets go at 0.9.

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
- **The rocket** is a shot: the goalie still saves about half, a body in the lane blocks it, and a rocket spent leaves
  no arrow for 10 s.
- **The goalie** blocks it with no harm.
- **The passive** needs timing: miss the top 5% and the shot is a soft 34 m/s or less.

## Tickets

- Ticket 62: Y becomes the class ability.
- Ticket 115: the class, the elf and the orc huntress, the arrow, the passive, bots, online.
- Ticket 122: the hunter's-yew bow-sticks from concept art to Meshy; the orc huntress kept.
- Ticket 131: the respawn on the own end-zone dots.
- Ticket 162: the rocket, Y with the puck.

## Open questions

- **Bots** don't pick the Ranger on their own. Should they, now that there are four classes?
- **Balance.** `balance_check` has Ranger match-ups (RRR v HHH, MMM, LLL; HRL v HML) but no verdict is recorded in the
  design document yet.
- **Two medium classes.** With the Fighter and the Monk to come, does the Ranger stay its own `ROLES` entry with its
  own numbers, or move to the shared medium body?
