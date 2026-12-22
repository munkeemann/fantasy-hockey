# The Cleric (light)

**In the game** (tickets 175, 198). A person picks it on the join
screen or in practice. All numbers are Claude's. [All classes](README.md)

## The owner's words

> "light will be sorcerer, rogue, and cleric." (ticket 82)

> "Cleric: Active - place holy shield around ally, protecting them for 2s similar to the Paladins active. With puck -
> Holy magic guides the shot to the corner of the opposing net closest to the crosshairs. it leaves a golden trail as
> it curves. Passive - Silence: prevents nearby opponents from using active abilities" (ticket 175)

> "For "with puck" actives that power up the shot, make it power up the next shot rather than actually shooting."
> (ticket 198)

> "Cleric shield reduce range by 25%" (ticket 280)

## Weight

Light: its own entry, `Skater.ROLES["cleric"]`, size 0 and weight 0.7 (as the Dangler and the Sorcerer), a shade
slower than the Dangler and the Sorcerer's soft shot.

| Top / sprint | Push | Turn | Weight | Shot | Stamina | Size |
|---|---|---|---|---|---|---|
| 10.8 / 13.7 m/s | 13.5 m/s/s | 3.5 | 0.7 | 30 m/s | 1.6 (about 5.3 s of sprint) | 0 |

Her hockey stop brakes at 19 m/s/s. Her silence's reach is in the same entry (`"silence": 5.0`).

## Bodies per faction

| The Realm | The Greenskins |
|---|---|
| a Meshy halfling cleric made for the game (`realm_cleric`, `assets/characters/realm_cleric_anims.glb`, 1.2 m on the ice): a blue robe that takes the team colour, a holy book on the belt | a Meshy goblin temple monk (`greenskins_cleric`, `greenskins_cleric_anims.glb`, 1.3 m): orange robes that take the team colour |

The concept art is `docs/concept/cleric.jpg`. Both are rigged by Meshy like the Paladin's knight; `team_shade.py`
shades the robe of each.

## The stick

Each carries a Meshy stick made with the character: the Realm's white staff-stick with a censer hanging from it, the
Greenskins' wrapped in prayer cloth. `tools/skaters/prep_stick.py` (background Blender; `--preview` renders it)
stands each on its blade into `assets/sticks/realm_cleric_stick.glb` / `greenskins_cleric_stick.glb`, the files
`STICK_MODELS` names; textures cut to 1024 px.

## Active (Y), without the puck: holy shield

The teammate in her crosshair (a person's: the camera's ray, up to 22.5 m, passing within 0.5 m of the body), or with
nobody there the nearest teammate within 11.25 m (30 and 15 m before ticket 280), gets the Paladin's holy light for 3 s (2 s before ticket 477, the owner: "Yeah bump it to 3 for now"; `Skater.holy_t`, with
`shield_by` naming her): no body check knocks him down, back, over or into the boards, no stick check takes his puck and
no bump moves him, and (ticket 177's `Match.untouchable`) arrows, roots, swings, smites and
blasts shrug off him too. It lands at once; she turns to him and raises the stick meanwhile (the `bless` clip, 0.6 s, slowing
a little). Never herself and never a goalie (Claude's choices). Nobody to shield: no cast, no cooldown, the HUD says NO
TEAMMATE. Cooldown 8 s (ticket 451; 10 s before, the Paladin's).

**Concentration** (ticket 301): the shield lasts only while SHE stays up. Knocked down or killed, the bubble on her
teammate pops at once; the cooldown stays spent. A stumble, a knock-back or a pin doesn't end it. (A shielded Paladin who
lights up himself is in his own light from then on: her fall doesn't end that.)

Constants: `Match.SHIELD_RANGE`, `SHIELD_RANGE_AIM`, `SHIELD_SLACK`, `SHIELD_TIME`, `SHIELD_COOLDOWN`, `BLESS_TIME`; `Match.shield_target`,
`_shield`.

## Active (Y), with the puck: the guided shot

Y arms her next shot (ticket 198): no shot, a gold glow on her blade, GUIDED SHOT READY on her HUD, the cooldown spent
then; losing the puck, passing it or being knocked down or killed (ticket 301) loses the charge (CHARGE LOST). Her next shot (LT, held and let go, at the meter's
speed, exactly at the crosshair as any shot) is guided. In flight the puck curves to
the corner of the opponents' net nearest where the crosshair points (0.32 m inside the post and the bar; a low corner
0.2 m off the ice), on a circle's arc from the way it left, held up against gravity so it arrives. A crosshair more than
52 degrees off the corner's way is brought in to that. Any touch (a save, a block, a stick, the boards, a post), the
goal line or 2 s ends the magic, and the puck flies on as any puck. The same cooldown as the shield (one cooldown for both).

The goalie (ticket 347) follows the curve, but misjudges it. The owner: "have the goalie track curving shots but less accurately ... I want a very curvy shot close to the net to be hard to stop.
But a shot from the opposite goal should be stoppable". He takes the puck to have come round further than it
has, by more the harder it is still bending and the less he has watched it, and his guess closes in as it comes. So the
curve is worth it close in:

- From 4-6 m, the crosshair 45 degrees or more off the net, it beats a set goalie about three times in four.
- From 8 m about four times in ten, from 12 m the same or less; from 18 m about one in ten (at most one in six).
- From 25 m and further, up to the far goal, he stops nearly every one, however it is aimed.
- Aimed at the net it hardly bends, and is stopped like any shot of hers.
- Seeing the gold glow he stays back in his net instead of stepping out: there is no angle to cut.

Constants: `Match.GUIDE_POWER` (a bot's shot), `GUIDE_IN`, `GUIDE_LOW`, `GUIDE_OFF`, `GUIDE_MAX`;
`Match.guide_corner`, `_guide_arm`, `_guided_shot`; `Puck.steer`, `Puck.guide_at`, `Puck.fly_ahead`;
`Goalie.guided_path`, `curve_off`, `CURVE_MISS`, `CURVE_WATCH`.

## Passive: silence

An opponent skater within 5 m of her (middle to middle; 4 m before ticket 451) can't use Y: the press does nothing, spends no cooldown, and
the HUD says SILENCED (a `silenced` event). Any Y move, with the puck or without; one already under way goes on. Only
while she's in play and on her feet; goalies have no Y. `Match.silencer`.

## How bots use it

- The shield: a teammate carrying the puck within 11.25 m with an opponent closing in on him (the Paladin's holy-light
  test), now and then (12% a tick).
- The guided shot (`scripts/sim/cleric_bot.gd`, ticket 481; the owner: "for both cleric and rift maker give bots strategies
  to take advantage of the curve"). Measured one shooter against the goalie, then in bot matches:
  - **Where she aims it**: past the post on the side away from her, low, 26 degrees outside the corner from 8 m and closer
    up to 46 from 11 m on. The goalie takes a bending puck to have come round further than it has, so a wide curve across
    him pulls him off the post it is bound for. In the middle she takes the side he leaves more open. A high
    corner did no better.
  - **When**: Y as soon as the curve beats her plain shot (half the ticks, less on the lower levels): 7-16 m out, no
    sharper than 60 degrees, a curve free of opponents and mates. Not within 9 m straight in front (20 degrees) with the lane open:
    there her plain shot scores as often. With a man in that lane she goes round him, on whichever side is free.
  - **Setting it up**: with Y ready, from 19 m in and nobody within 2.5 m, she carries the puck to a spot 9 m out and 23
    degrees off to her side before she arms it, for 3 s at most.
  - **Her misses**: how wide she aims is off by about 10 degrees (Expert) to 19 (Easy), and 15% (Expert) to 42% (Easy) of
    the time she reads the goalie wrong and takes the other post.
  - She shoots it at 90% of the meter (ticket 451). A guided shot let go in a gold band is a perfect one (ticket 364).
  - What it did (22 Dec, Expert bots, before and after):

| Scored | Before | After | Her plain shot |
|---|---|---|---|
| alone against the goalie, 7-14 m (1,200 shots each, the same moments) | 33% | 43% | 26% |
| ... the goalie set as it left | 26% | 34% | 21% |
| ... the goalie not set | 42% | 51% | 37% |
| a man 4 m in front of her in the lane (450 each, set or skating in) | 12% | 36% | 0% |
| bot matches, three Clerics against three Danglers (20 and 24 games) | 14 of 85 (16%) | 49 of 103 (48%) | 16-21% |
| bot matches, one Cleric a game (36 games each) | 13 of 47 (28%) | 16 of 43 (37%) | 14-24% |

With one Cleric a team she still gets only about one guided shot a game: the shield (8 a game) uses the same cooldown.
Her team's goals and results didn't move by more than chance there.

- Otherwise she plays as any light. A bot near an opponent Cleric doesn't press Y at all. Selfplay's `c`:
  `--lineup=hmc,hml`.

## Effect and sound

- The shield: `scripts/view/shield_fx.gd`, a gold bubble round the teammate with two bands turning on it, a halo ring
  on the ice and a gold light; it flashes as it lands and flickers in its last half second. The Paladin's gold.
- The blessing: `scripts/view/cleric_fx.gd`, a thin gold beam from her raised stick to the teammate for the first 0.4 s.
- The silence: the same file, a faint pale-gold ring on the ice at her 5 m reach, hidden while she is down or out.
- The armed shot: `scripts/view/charge_fx.gd`, a gold glow round her blade with motes circling it (the Ranger's is
  green).
- The guided shot: `scripts/view/guided_trail.gd`, a golden ribbon along the puck's path, brightest at the puck, fading
  behind it and fading out once the magic ends (the owner: "a golden trail as it curves").
- Sounds (no new files): the shield rings the holy light's bell higher, the guided shot hums the Sorcerer's pull low, a
  silenced press is a dull muffled tap.
- HUD words: HOLY SHIELD! / SHIELDED!, NO TEAMMATE, GUIDED SHOT READY, GUIDED!, CHARGE LOST, SILENCED.

Pictures: `scene_shot.gd -- <out> --look=realm_cleric --cells=bless_raise,bless_up,bless_back,shielded`, and in a match
`match_shot.gd -- <out> --moment=guided [--after=0.25]` (`guided.json` the curve from the side, `guided_net.json`
behind her) or `--moment=shield` (`shield.json`).

## Counters: what beats it

- Knock HER down: the shield on her teammate pops (ticket 301).
- The shield only helps the one teammate for 3 s, and a carrier can still lose the puck to a goalie, a pass picked off
  or a shot blocked.
- The guided shot is only her own soft shot (up to 30 m/s) and from further out the goalie reads the curve in
  time: get her away from the net; a skater in the way ends the magic; armed, a check that takes her puck (or her pass) loses the charge.
- The silence needs her within 5 m: a skater stays away from her before using Y, or knocks her down (then she
  silences nobody).

## Tickets

- Ticket 82: the weights and classes.
- Ticket 128: the class plan.
- Ticket 175: the Cleric.
- Ticket 198: Y with the puck arms the next shot instead of shooting.
- Ticket 280: the shield reaches 25% less far.
- Ticket 301: concentration: floored or killed, her shield and her armed shot end.
- Ticket 347: the goalie follows the guided shot's curve, less surely the harder it bends.
- Ticket 400: a bot aims its guided shot wide of the post, low, so it curves in.
- Ticket 481: bots pick the moment and the post for the guided shot, and carry the puck to a spot for it.

## Open questions

- Whether the guided shot should have a cooldown of its own (today it shares the shield's).
- Whether the shield should reach further than 11.25 m with nobody in the crosshair.
- The numbers: shield and guided shot cooldown 8 s, silence 5 m, a bot's guided shot 90% power.
