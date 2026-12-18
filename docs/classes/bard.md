# The Bard (light)

**In the game** (ticket 388), on his own Meshy models. A person picks it on the join screen or in
practice. The cooldown and the bots are Claude's first guesses.
[All classes](README.md)

## The owner's words

> "Bard. Y without puck: Strums a power chord on his lute, increasing his passive range by 15 ft and power by an
> additional 10% for 3 seconds. Passive: Allies within 15 ft gain +10% to all stats. Hockey stick: Has a narrow lute
> with strings near the bottom of the shaft and frets near the top." (ticket 388)

> "Not Bard Y, i'll revisit that." (Y with the puck) "Bard: 1 for both."

## Weight

Light: `Skater.ROLES["bard"]`, size 0, the Cleric's legs and a slightly softer shot.

| Top / sprint | Push | Turn | Weight | Shot | Stamina | Size |
|---|---|---|---|---|---|---|
| 10.8 / 13.7 m/s | 13.5 m/s/s | 3.5 | 0.7 | 29.5 m/s | 1.6 | 0 |

His hockey stop brakes at 20 m/s/s.

## Bodies per faction

The concept's look 1 for both sides, made and rigged by Meshy (`LOOKS` `realm_bard`, `greenskins_bard`, both 1.3 m): the
Realm's a halfling in a blue doublet and feathered cap, the Greenskins' a goblin jester in orange and green motley
(team colour shades the doublet and the motley's orange). Stick: look 1 for both, a lute whose body runs down into the
blade (`prep_stick.py` rows; a second peg box Meshy left floating beside the Greenskins' neck is dropped, `loose`).

## Passive: Inspire

- A teammate skater (not a goalie, not the Bard himself) within `INSPIRE_R` 4.57 m (15 ft) of him has his stats lifted
  `INSPIRE_K` 10%: top speed and sprint, push (acceleration), turning, shot speed, stamina and weight (his body checks
  hit harder and he is harder to move), through `Skater.stats()` (`Bard.lifted`; the class table is untouched).
- His passes leave 10% harder (`Bard.let_go`).
- Seen: a faint gold ring on the ice as far as his song reaches, a small gold note over each teammate it lifts.

## Y without the puck: Power chord

- For `CHORD_TIME` 3 s his song reaches `CHORD_R` 4.57 m (15 ft) further, 9.14 m in all, and lifts `CHORD_K` 10% more,
  20% in all. A second ring sweeps out from him while it plays.
- The sound: the Ranger's bowstring three times at once, root, fifth and octave.
- **Cooldown:** 12 s (`CHORD_COOLDOWN`, Claude's).

## Y with the puck

Nothing yet (the owner will revisit it); no wait is spent. The compendium says so.

## How bots use it

- **Chord:** two teammates within its 30 ft, or a teammate carrier there that the plain song doesn't reach.
- Habit (`BotMind.HABITS`): stays a little nearer home. Tournament job: range.

## Code

`scripts/sim/bard.gd` behind `Kits`; sim tests in `tests/class_kit_tests.gd` (`_bard`); selfplay's `n`;
`match_shot.gd --moment=chord`.
