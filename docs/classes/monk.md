# The Monk (medium)

**In the game** (ticket 173). A person picks it on the join screen or in practice. All numbers are Claude's.
[All classes](README.md)

## The owner's words

> "Monk: Active - A flurry of poke checks in a 180 degree arc in front of him that have a higher chance of dislodging
> the puck. With puck - Significant speed boost for 2 seconds. Passive - better range and accuracy when trying to tip
> a shot-pass on the net." (ticket 173)

> "medium will be fighter, monk, and ranger." (ticket 82)

## Weight

Medium: its own entry, `Skater.ROLES["monk"]`, size 1, a touch lighter than the Sniper (0.95) and quicker on his
skates, with a softer shot.

| Top / sprint | Push | Turn | Weight | Shot | Stamina | Size |
|---|---|---|---|---|---|---|
| 10.3 / 12.9 m/s | 12.5 m/s/s | 3.1 | 0.95 | 32 m/s | 1.4 (about 4.7 s of sprint) | 1 |

His hockey stop brakes at 18 m/s/s (the Ranger's). `"tip": 1.5` in his `ROLES` entry is his passive (below).

## Bodies per faction

| The Realm | The Greenskins |
|---|---|
| a human monk (`realm_monk`, 1.85 m on the ice): shaven head, cream robe and trousers, a blue sash and tabard with a sun on it (the team colour), wrapped forearms and shins | an orc monk (`greenskins_monk`, 2.0 m): grey-green skin, topknot, prayer beads, an orange robe (the team colour), wrapped shins |

Both from the concept (`docs/concept/monk.jpg`, look 1), made and rigged by Meshy (paid for already), textures cut to
1024 px. Both have the flurry, the burst and the tips: they are the class's, not one character's.

![The Monk: the concept](../concept/monk.jpg)

## The stick

Each carries the concept's staff-stick (Meshy), fitted by `tools/skaters/prep_stick.py` (Meshy made them lying at
a slant: stood up about 55 degrees, the heel found, the blade bent onto the ice): the Realm's a pale wooden staff
bound in cloth, the Greenskins' a bamboo staff with a bent bamboo blade.

The Realm's Monk is the first skater with the new stick-handling (ticket 245): the top hand at the end of the stick by
his hip, over it, the other a third of the way down on the stick's outer side, leaning over it (ticket 263, after the owner's photo), and with the puck he works it side to side in
his stride, the blade lifting over it. Only how it's drawn: the puck the game plays with is where it always was.

![The grip: the top hand over the stick, the lower one on its outer side](../skaters/monk_grip.jpg)

## Active (Y, without the puck): Flurry

Numbers from `scripts/sim/match.gd` (`FLURRY_*`).

- **The move:** 0.6 s. From 0.06 s to 0.5 s the stick, in his top hand, sweeps four times across the half circle in
  front of him (from his stick side across and back, twice), jabbing out and back nine times along the way, out to
  1.65 m from his middle at each jab's end and back to 0.9 m between (`Match.flurry_at`: the sim's blade; the
  `flurry` clip, baked at 60 frames a second, draws it there: `skater_check` measures the drawn blade within 0.26 m
  of it). He glides on, facing the way he faced.
- **What it does:** a puck its blade passes within 0.4 m of, on the ice, loose or on an opponent's stick (not a
  goalie's), pops loose as the stick check's does (ticket 77: away from him, and he can't take it himself for a
  moment). Once a flurry. Bodies: nothing.
- **"Higher chance of dislodging the puck":** a stick check's touch always knocks a puck loose; what can miss is the
  touch. The plain stick check is one push 1.6 m out with a 0.3 m blade, aimed by the left stick. The
  flurry covers the whole half circle in front of him, out to 1.8 m everywhere (2 m at a jab's end) with a 0.4 m
  blade, several times over, without aiming. Measured: a carrier's puck anywhere on that half circle, 0.9 to 1.8 m
  out, 28 of 28 knocked loose; a stick check straight ahead from the same spot gets 2 of them.
- **A Paladin in holy light, or anyone in a Cleric's holy shield** (`Match.untouchable`) turns it away (tickets 161,
  175), as from a stick check.
- **Within an opponent Cleric's silence** (ticket 175) his Y does nothing, the flurry and the burst alike: no
  cooldown spent.
- **Cooldown:** 7.5 s (ticket 253, the owner: "reduce his cooldown without the puck by 25%"; 10 s before). He has one wait for both: after a flurry 7.5 s, after a burst 10 s. The ability icon beside the crosshair (three stick jabs; with the puck, the burst's chevrons) counts it down (ticket 165).

## With the puck (Y): Burst

- For 3 s his top speeds (skating and sprinting) and his stride's push are 1.4 times his own: with the puck 13.4 m/s
  skating and 16.8 m/s on a sprint (the Dangler's sprint is 14 without it). It lasts the whole 3 s, puck or not
  (ticket 253, the owner: "increase his active with puck to 3s"; 2 s before).
- Measured: 1.5 s after Y he's skating at more than 1.25 times the speed of a Monk who didn't press it.
- **Cooldown:** 10 s, the flurry waiting too.

## Passive: Tips

The game had no tips (docs/GAME_DESIGN.md section 13 has them for everyone as an idea); this is the Monk's, built first and
kept small (`Match._tips`, `TIP_*`).

- A teammate's **shot** (LT, not an A pass), at 12 m/s or more and no higher than 1 m, passing within **0.9 m** of
  his blade (or reaching his body, a shot from behind him) is redirected while he is free, **whichever way he faces** (ticket 253, the owner:
  "make it so his passive automatically redirects on net even if he isn't facing the net. he needs to be the ultimate
  "don't let this little dude in front of the net" class").
- With no aim at the net it goes low inside the post the goalie leaves more open, if he is within 11 m of that goal
  and the puck is in front of it (`Match.tip_auto`, `TIP_AUTO`; Claude's numbers).
- With his crosshair **on the goalie** the same: that is no aim (ticket 276, the owner: "Yes let's do that"; the goalie's parts
  within 0.1 m of the line from the puck to the spot, `TIP_OFF`).
- **No further than 11 m out** from the net he attacks (`TIP_AUTO`), aimed or not (ticket 403, the owner chose: "shorten it to
  about a normal tip's reach"). Before, an aimed tip worked from anywhere: the tip simulator's far spot, 12.5 m out, tipped
  every shot he aimed. A held-LT tip-in by anyone else has no distance limit of its own, so Claude took the 11 m his unaimed
  tip already used (about the faceoff dots, the bots' `TIP_READY` too). Further out he takes the shot or it goes by, as
  anyone's would; LT held, it is his one-timer as before.
- With his crosshair on the net past the goalie (a bot: its target there) it leaves his blade **exactly toward his crosshair** (the game's crosshair rule: no spread), at 85%
  of its speed (18 m/s at least; 22.47 since ticket 365's faster shots). It becomes his shot.
- **A bot's Monk** (#343) reads a pass or a rebound in under half the time other bots need, sees nearly all round, and always tips a
  mate's shot (`docs/DESIGN.md`, "Rebounds and one-timers").
- **Holding LT** he leaves the shot to his one-timer, like anyone (ticket 276), which for a person goes the moment the puck gets to his
  held stick (ticket 375). A bot Monk times a let-go (ticket 348) and is the best at it: 0.15 s either side of the right moment (others 0.1), and a miss costs him 0.24 s (others 0.4). He still tips one that goes by just
  outside a blade's reach, or one too hot to take (32 m/s).
- Otherwise (more than 11 m from the net, too slow, too high, a pass) he takes the puck or it bounces off as anyone's would.
- "Better range": 0.9 m is 1.5 times the 0.6 m at which any skater takes a loose puck on the blade. "Better accuracy":
  the tip goes exactly where he aims.
- Measured: a shot 0.5 m past his blade is tipped exactly to his crosshair; 1.15 m off it isn't; a Sniper in his place
  doesn't tip, nor does he a lifted shot or a pass.

## How bots use it

(Ticket 302, the owner: "work on the monk bot. have him use his Y to dislodge pucks more often, use his "with puck" Y to
get breakaways, and when his team is in the offensive zone he like to stand in front for tip ins.") A Monk bot plays as any
medium, and:

- **flurries** (Y without the puck) the moment its blade would reach the carrier's puck within a quarter of a second and
  one of his own would be first to it; in his own zone wherever the puck goes. Ready, he is the one who presses the
  carrier a little more often, and while he flurries his mates go for the puck;
- **bursts** (Y with the puck) when there is a lane to the net nobody can cut off at that speed, straight or round them,
  12 to 52 m out. He skates it, cuts across the front of the net and shoots from 4.5 m;
- **stands in front of their net** while his team has the puck near or in the zone, outside the crease on the goalie's
  line to the puck, LT held: passes that reach him he one-times (with 0.7 of other bots' timing error, #348), mates' shots he tips. Now and then a mate with a
  lane shoots low at his blade. A mate has the point (a heavy, if he is the only other one), and he skates back as soon as
  the puck is lost.

Measured (16 Dec, the new bots against the old in one match, the same line-up; new, old in brackets): a lone Monk a
match flurries 4.2 times (2.2) and frees 2.2 pucks (1.5), his team getting 1.0 of them (0.35); bursts 1.8 times (2.0)
for 1.5 breakaways (0.9); scores 2.2 goals (0.8), 1.3 of them one-timers and tips in front of the net (0.03). His team:
+0.35 goals a match (+-0.49, 104 matches); three Monks +1.33 (+-0.74, 48 matches). More in `docs/DESIGN.md`, "Bots: the
Monk (#302)".

Bots play the usual three classes (the Barbarian, the Ranger, the Rogue); the Monk plays when a person picks it, for themselves or for a bot (the join screen,
ticket 200), or a tool's line-up asks (selfplay `--lineup=hkl,hkl`: `k` for the Monk).

Before ticket 302: in bot matches (6 games, seed 3, problems 0): a Monk on each side (HKL v HKL) 16.5 goals a game, save % 46.5, 7.5
flurries a game (40 of 45 knocked a puck loose), 11.7 bursts a game, 8 tips in all. A Monk on team 0 only (HKL v
HML): 16.5 goals a game, 59 to 40 for the Monk's side, save % 42.7. The usual three of the time (HML v HML) on the same seed:
12.0 goals a game, 36 to 36, save % 48.2 (the low save % is the master's, a known issue). The bots' bursts turn
more rushes into breakaways: with a Monk on each side, 136 breakaway shots against 105.

The Monk's side scores more in bot play. Seed 7, goals over 6 games: HML v HML 41 to 43; a Monk on team 0 56 to 35, on
team 1 31 to 42. For comparison on the same seed, a Druid on team 0 63 to 23, a Ranger 41 to 26. Claude raised the
cooldown from 8 s to 10 s for it (with 8 s: 62 to 29 on seed 3). The knobs: `MONK_BURST_SPEED`, `FLURRY_COOLDOWN`,
and the bots' numbers at the top of `scripts/sim/bot.gd`.

## Effect and sound

All in one jade "ki" colour (`scripts/view/monk_fx.gd`, its own piece):

- **The flurry:** a pale trail behind the blade along the sim's path (the last 0.07 s of it), and a faint half disc
  on the ice over the half circle it covers. The HUD says FLURRY! when a person is in it and the puck comes loose.
- **The burst:** jade wind streaks trailing off him, a ring of light on the ice under him and a light on him,
  flickering over the last 0.4 s. The HUD says BURST! for the one who pressed it.
- **A tip:** a quick flash and a ring where his stick met the puck. TIPPED! for the shooter and the Monk.
- **Sound** (all sounds the game has): the flurry, the deke's stick taps, high; a puck knocked loose, the steal's
  clack; the burst, the magic pull's whoosh, low, and a hard stride; a tip, the receive's tap, sharp, and the crowd's
  gasp.

## Counters: what beats it

- **Keep the puck away from his front:** the flurry covers the half circle in front of him, nothing behind or beside.
- **Pass, don't carry, past him,** or go round him; once it's used, 7.5 s with no flurry and no burst (10 s after a burst).
- **Close the lane:** a bot bursts only when nobody can get across in time; stay goal side of him, not beside him.
- **Body-check him:** he's a medium, a touch lighter than the Sniper.
- **Cover the man in front of the net:** his tips need a teammate's low shot to pass near him.

## Tickets

- Ticket 82: the weights and classes.
- Ticket 125: the class planned (ticket 173 took its place).
- Ticket 173: the class.
- Ticket 245: the stick-handling (the Realm's Monk first).
- Ticket 261: its grip, and the blade clear of the puck as it goes over.
- Ticket 263: the lower hand and the stance matched to the owner's photo.
- Ticket 276: a crosshair on the goalie picks the corner; LT gives a real one-timer (`docs/shots/tip_sim.md`).
- Ticket 301: concentration leaves his burst alone: it's his own legs, and runs on as before (Claude's choice).
- Ticket 302: the bots' flurries, bursts and tips.
- Ticket 403: tips only within 11 m of the net, aimed or not.
- Ticket 77: the stick check, whose knock-loose the flurry uses.

## Open questions

- All numbers above, once the owner has played it: the flurry's reach (1.65 m) and blade (0.4 m), the burst (1.4
  times, 3 s), the 7.5 s and 10 s cooldowns, the tip's reach (0.9 m) and the 85% it keeps.
- Tips are the Monk's only: section 13 has weaker tips for everyone as an idea. Build those too?
- A tip only on a shot, not a pass ("shot-pass"): should a hard pass across the slot tip as well?
