# The tip-in simulator (ticket 267)

The owner: "Didn't you make specific shooting tests too? Can you make some shooting tests for tip ins and check the
monk?" The shot simulator (`shot_sim.md`) is a lone shooter; the balance suite's tips drill is one tipper 4.5 m out,
squared up and aiming. `tools/tip_sim.gd` stands a tipper at six spots in front of the net, turned four ways, while a
teammate shoots from six places with a snap, a wrist shot and a slap, against the match's own goalie.

```
$GODOT --headless --path . --script res://tools/tip_sim.gd -- --reps=108 --at=blade --md=<file>   (about 12 min; --at=net the other half)
```

**What it leaves out:** the tipper stands still, nobody defends him, and his crosshair is a stand-in for a person's
(straight ahead, or on the open corner). It compares tippers; it doesn't say how often a match gives the chance.

## After ticket 403, 18 Dec 2026 (seed 1, 2592 shots a tipper, `--at=blade --tippers=monk,monk_lt,ranger_lt`)

The owner chose "shorten it to about a normal tip's reach": the Monk tipped shots in from the far spot, 12.5 m out, whenever
he aimed. Now he tips only within `TIP_AUTO` 11 m of the net, aimed or not (Claude's number: anyone else's held-LT tip-in
has no distance limit, and 11 m was already his unaimed tip's). Shots meant for him; goals, then tipped (on net), taken:

| | Monk before | Monk after | Monk, LT held before | Monk, LT held after | Ranger, LT held |
|---|---|---|---|---|---|
| everything | 43%; 80% (100%), 5% | 43%; 72% (100%), 11% | 50% | 51% | 51% |
| far 12.5 m | 2%; 50% (100%), 30% | 0%; 0% (0%), 67% | 29% | 34% | 66% |
| far 12.5 m, facing middle | 0%; 100% (100%), 0% | 0%; 0% (0%), 74% | 27% | 37% | 74% |
| far 12.5 m, facing corner | 7%; 100% (100%), 0% | 0%; 0% (0%), 73% | 28% | 30% | 70% |

Every spot from 8 m in is the same before and after. At 12.5 m he takes the shot on his stick instead (or, LT held,
one-times it like anyone: the "tipped" column for LT held counts his one-timers too).

## After ticket 276, 16 Dec 2026 (seed 1, 2592 shots a tipper in each half)

Both weak spots below (2 and 3) are fixed. The same shots on master just before and after (master's goalie and crosshair
had changed since the 15 Dec tables, tickets 269 to 274, so the "before" here differs from them). Shots meant for him:

| goals | before | after | Ranger, LT held |
|---|---|---|---|
| Monk, nothing pressed: everything | 32% | 37% | |
| crosshair on the middle of the net | 10% | 30% | |
| crosshair on the open corner | 39% | 40% | |
| side on / his back to the net | 42% / 36% | 42% / 36% | |
| Monk, LT held: everything | 39% | 54% | 53% |
| ... slot 4.5 m | 68% | 76% | 65% |
| ... high slot 8 m | 36% | 74% | 69% |
| ... far 12.5 m | 15% | 24% | 45% |

Shots at the net itself: 12% to 13%, LT held 14% to 16% (the Ranger 16%, nobody 8%). At 12.5 m he is still well behind
the Ranger with LT held: not looked into. Bot matches with a Monk a side (`--lineup=hkg,hkg`, 20 games, seed 100) didn't
move: 6.0 to 6.1 goals a game, save % 72.8 both, 3 and 2 tips in all.

## The reading, 15 Dec 2026 (seed 1, 2592 shots a tipper in each half)

Shots meant for him (past his blade), goals:

| | old Monk (before ticket 253) | Monk now |
|---|---|---|
| everything | 9% | 27% |
| side on to the net | 0% | 38% |
| his back to the net | 0% | 31% |
| crosshair on the open corner | 35% | 35% |
| crosshair on the middle of the net | 3% | 4% |

1. **The tip without aiming works.** Side on or with his back to the net he went from never to about a third. The same
   shots with nobody there, or past a Ranger who presses nothing, score 0%. Best is the slot, 4.5 m out (54%); 12.5 m
   out is past `Match.TIP_AUTO` and he only tips when aiming. Shots at the net itself: 3% before, 7% now, 2% with nobody.
2. **Looking at the goalie spoils it.** With the crosshair resting on the middle of the net he scores 4%: that counts as
   an aim, so the puck goes into the goalie or misses the net, instead of to the corner he'd have picked
   by himself. The old Monk did the same.
3. **Holding LT, he is worse than anyone else.** LT held is a one-timer: a Ranger scores 51%, the Monk 35%. His passive
   takes the puck first and sends it on at 85% of its speed, at least 18 m/s, in place of a full one-timer. With his
   passive switched off in the code (a try, not kept) the same Monk scores 46%; from 8 m out 65% against 27%.

## The tables, 15 Dec (before ticket 276): shots meant for him (past his blade)

| Everything | shots | Monk: goal | Monk, LT held: goal | Ranger: goal | Ranger, LT held: goal | nobody: goal | Monk: tipped (on net), taken | Monk, LT held: tipped (on net), taken | Ranger: tipped (on net), taken | Ranger, LT held: tipped (on net), taken |
|---|---|---|---|---|---|---|---|---|---|---|
| all | 2592 | 27% | 35% | 0% | 51% | 0% | 77% (95%), 6% | 77% (100%), 0% | 0% (0%), 65% | 61% (100%), 0% |

| Where he stands | shots | Monk: goal | Monk, LT held: goal | Ranger: goal | Ranger, LT held: goal | nobody: goal | Monk: tipped (on net), taken | Monk, LT held: tipped (on net), taken | Ranger: tipped (on net), taken | Ranger, LT held: tipped (on net), taken |
|---|---|---|---|---|---|---|---|---|---|---|
| doorstep 2.2 m | 432 | 15% | 28% | 0% | 31% | 0% | 39% (96%), 0% | 40% (100%), 0% | 0% (0%), 30% | 28% (100%), 0% |
| beside the post | 432 | 27% | 33% | 0% | 37% | 0% | 74% (94%), 0% | 67% (100%), 0% | 0% (0%), 57% | 52% (100%), 0% |
| slot 4.5 m | 432 | 54% | 66% | 0% | 64% | 0% | 100% (91%), 0% | 87% (100%), 0% | 0% (0%), 76% | 70% (100%), 0% |
| slot's edge | 432 | 36% | 47% | 0% | 65% | 0% | 100% (92%), 0% | 87% (100%), 0% | 0% (0%), 78% | 72% (100%), 0% |
| high slot 8 m | 432 | 25% | 27% | 0% | 69% | 0% | 100% (100%), 0% | 89% (100%), 0% | 0% (0%), 78% | 70% (100%), 0% |
| far 12.5 m | 432 | 3% | 11% | 0% | 42% | 0% | 50% (100%), 35% | 89% (100%), 0% | 0% (0%), 73% | 73% (100%), 0% |

| Which way he faces | shots | Monk: goal | Monk, LT held: goal | Ranger: goal | Ranger, LT held: goal | nobody: goal | Monk: tipped (on net), taken | Monk, LT held: tipped (on net), taken | Ranger: tipped (on net), taken | Ranger, LT held: tipped (on net), taken |
|---|---|---|---|---|---|---|---|---|---|---|
| middle | 648 | 4% | 36% | 0% | 54% | 0% | 83% (83%), 0% | 79% (100%), 0% | 0% (0%), 67% | 65% (100%), 0% |
| corner | 648 | 35% | 37% | 0% | 51% | 0% | 81% (99%), 0% | 80% (100%), 0% | 0% (0%), 63% | 61% (100%), 0% |
| side | 648 | 38% | 35% | 0% | 50% | 0% | 73% (100%), 11% | 72% (100%), 0% | 0% (0%), 65% | 58% (100%), 0% |
| away | 648 | 31% | 33% | 0% | 50% | 0% | 72% (100%), 12% | 75% (100%), 0% | 0% (0%), 66% | 60% (100%), 0% |

| Where the shot comes from | shots | Monk: goal | Monk, LT held: goal | Ranger: goal | Ranger, LT held: goal | nobody: goal | Monk: tipped (on net), taken | Monk, LT held: tipped (on net), taken | Ranger: tipped (on net), taken | Ranger, LT held: tipped (on net), taken |
|---|---|---|---|---|---|---|---|---|---|---|
| point left | 432 | 31% | 42% | 0% | 56% | 0% | 76% (97%), 6% | 77% (100%), 0% | 0% (0%), 66% | 64% (100%), 0% |
| point middle | 432 | 25% | 31% | 0% | 47% | 0% | 80% (94%), 6% | 75% (100%), 0% | 0% (0%), 66% | 60% (100%), 0% |
| point right | 432 | 19% | 26% | 0% | 42% | 0% | 74% (89%), 5% | 70% (100%), 0% | 0% (0%), 59% | 50% (100%), 0% |
| left circle | 432 | 38% | 47% | 0% | 61% | 0% | 79% (99%), 6% | 80% (100%), 0% | 0% (0%), 68% | 67% (100%), 0% |
| right circle | 432 | 18% | 27% | 0% | 47% | 0% | 73% (92%), 6% | 75% (100%), 0% | 0% (0%), 63% | 58% (100%), 0% |
| sharp angle | 432 | 30% | 39% | 0% | 56% | 0% | 81% (99%), 7% | 82% (100%), 0% | 0% (0%), 69% | 68% (100%), 0% |

| The shot | shots | Monk: goal | Monk, LT held: goal | Ranger: goal | Ranger, LT held: goal | nobody: goal | Monk: tipped (on net), taken | Monk, LT held: tipped (on net), taken | Ranger: tipped (on net), taken | Ranger, LT held: tipped (on net), taken |
|---|---|---|---|---|---|---|---|---|---|---|
| snap | 864 | 17% | 24% | 0% | 57% | 0% | 76% (95%), 7% | 76% (100%), 0% | 0% (0%), 72% | 66% (100%), 0% |
| wrist | 864 | 25% | 33% | 0% | 55% | 0% | 78% (96%), 6% | 77% (100%), 0% | 0% (0%), 70% | 65% (100%), 0% |
| slap | 864 | 39% | 49% | 0% | 42% | 0% | 77% (94%), 4% | 77% (100%), 0% | 0% (0%), 54% | 53% (100%), 0% |

| Spot and facing | shots | Monk: goal | Monk, LT held: goal | Ranger: goal | Ranger, LT held: goal | nobody: goal | Monk: tipped (on net), taken | Monk, LT held: tipped (on net), taken | Ranger: tipped (on net), taken | Ranger, LT held: tipped (on net), taken |
|---|---|---|---|---|---|---|---|---|---|---|
| doorstep 2.2 m, facing middle | 108 | 3% | 20% | 0% | 27% | 0% | 24% (85%), 0% | 31% (100%), 0% | 0% (0%), 22% | 22% (100%), 0% |
| doorstep 2.2 m, facing corner | 108 | 10% | 27% | 1% | 30% | 0% | 25% (96%), 0% | 29% (100%), 0% | 0% (0%), 19% | 19% (100%), 0% |
| doorstep 2.2 m, facing side | 108 | 34% | 35% | 0% | 35% | 0% | 60% (97%), 0% | 52% (100%), 0% | 0% (0%), 45% | 40% (100%), 0% |
| doorstep 2.2 m, facing away | 108 | 12% | 31% | 0% | 31% | 0% | 48% (100%), 0% | 50% (100%), 0% | 0% (0%), 35% | 31% (100%), 0% |
| beside the post, facing middle | 108 | 5% | 33% | 0% | 44% | 0% | 72% (79%), 0% | 66% (100%), 0% | 0% (0%), 62% | 54% (100%), 0% |
| beside the post, facing corner | 108 | 24% | 27% | 0% | 31% | 0% | 60% (94%), 0% | 62% (100%), 0% | 0% (0%), 46% | 44% (100%), 0% |
| beside the post, facing side | 108 | 37% | 35% | 0% | 41% | 0% | 78% (100%), 0% | 69% (100%), 0% | 0% (0%), 52% | 54% (100%), 0% |
| beside the post, facing away | 108 | 43% | 35% | 1% | 32% | 0% | 86% (100%), 0% | 72% (100%), 0% | 0% (0%), 67% | 56% (100%), 0% |
| slot 4.5 m, facing middle | 108 | 10% | 69% | 1% | 61% | 0% | 100% (64%), 0% | 90% (100%), 0% | 0% (0%), 77% | 69% (100%), 0% |
| slot 4.5 m, facing corner | 108 | 67% | 64% | 0% | 64% | 0% | 100% (100%), 0% | 94% (100%), 0% | 0% (0%), 75% | 74% (100%), 0% |
| slot 4.5 m, facing side | 108 | 79% | 69% | 0% | 66% | 0% | 100% (100%), 0% | 82% (100%), 0% | 0% (0%), 77% | 69% (100%), 0% |
| slot 4.5 m, facing away | 108 | 59% | 61% | 0% | 67% | 0% | 100% (100%), 0% | 82% (100%), 0% | 0% (0%), 75% | 70% (100%), 0% |
| slot's edge, facing middle | 108 | 1% | 54% | 0% | 75% | 0% | 100% (69%), 0% | 97% (100%), 0% | 0% (0%), 81% | 83% (100%), 0% |
| slot's edge, facing corner | 108 | 61% | 62% | 0% | 72% | 0% | 100% (100%), 0% | 98% (100%), 0% | 0% (0%), 84% | 82% (100%), 0% |
| slot's edge, facing side | 108 | 45% | 36% | 0% | 49% | 0% | 100% (100%), 0% | 71% (100%), 0% | 0% (0%), 69% | 55% (100%), 0% |
| slot's edge, facing away | 108 | 38% | 35% | 0% | 64% | 0% | 100% (100%), 0% | 81% (100%), 0% | 0% (0%), 76% | 67% (100%), 0% |
| high slot 8 m, facing middle | 108 | 3% | 29% | 0% | 82% | 0% | 100% (100%), 0% | 96% (100%), 0% | 0% (0%), 86% | 83% (100%), 0% |
| high slot 8 m, facing corner | 108 | 33% | 31% | 0% | 67% | 0% | 100% (100%), 0% | 97% (100%), 0% | 0% (0%), 77% | 69% (100%), 0% |
| high slot 8 m, facing side | 108 | 33% | 23% | 0% | 62% | 0% | 100% (100%), 0% | 81% (100%), 0% | 0% (0%), 75% | 63% (100%), 0% |
| high slot 8 m, facing away | 108 | 31% | 23% | 0% | 66% | 0% | 100% (100%), 0% | 82% (100%), 0% | 0% (0%), 72% | 67% (100%), 0% |
| far 12.5 m, facing middle | 108 | 0% | 11% | 0% | 38% | 0% | 100% (100%), 0% | 97% (100%), 0% | 0% (0%), 76% | 78% (100%), 0% |
| far 12.5 m, facing corner | 108 | 12% | 11% | 0% | 44% | 0% | 100% (100%), 0% | 98% (100%), 0% | 0% (0%), 78% | 77% (100%), 0% |
| far 12.5 m, facing side | 108 | 0% | 10% | 0% | 46% | 0% | 0% (0%), 69% | 79% (100%), 0% | 0% (0%), 69% | 69% (100%), 0% |
| far 12.5 m, facing away | 108 | 0% | 12% | 0% | 40% | 0% | 0% (0%), 71% | 81% (100%), 0% | 0% (0%), 71% | 69% (100%), 0% |

## The tables: shots at the net

| Everything | shots | Monk: goal | Monk, LT held: goal | Ranger: goal | Ranger, LT held: goal | nobody: goal | Monk: tipped (on net), taken | Monk, LT held: tipped (on net), taken | Ranger: tipped (on net), taken | Ranger, LT held: tipped (on net), taken |
|---|---|---|---|---|---|---|---|---|---|---|
| all | 2592 | 7% | 10% | 3% | 11% | 2% | 12% (77%), 1% | 12% (77%), 0% | 0% (0%), 8% | 6% (100%), 0% |

| Where he stands | shots | Monk: goal | Monk, LT held: goal | Ranger: goal | Ranger, LT held: goal | nobody: goal | Monk: tipped (on net), taken | Monk, LT held: tipped (on net), taken | Ranger: tipped (on net), taken | Ranger, LT held: tipped (on net), taken |
|---|---|---|---|---|---|---|---|---|---|---|
| doorstep 2.2 m | 432 | 8% | 11% | 3% | 12% | 3% | 13% (86%), 0% | 12% (60%), 0% | 0% (0%), 6% | 6% (100%), 0% |
| beside the post | 432 | 2% | 3% | 2% | 5% | 2% | 9% (89%), 0% | 7% (100%), 0% | 0% (0%), 5% | 4% (100%), 0% |
| slot 4.5 m | 432 | 12% | 20% | 3% | 20% | 1% | 16% (74%), 0% | 17% (59%), 0% | 0% (0%), 12% | 10% (100%), 0% |
| slot's edge | 432 | 8% | 11% | 3% | 15% | 3% | 20% (74%), 0% | 17% (95%), 0% | 0% (0%), 12% | 11% (100%), 0% |
| high slot 8 m | 432 | 10% | 12% | 4% | 14% | 3% | 15% (69%), 0% | 15% (75%), 0% | 0% (0%), 9% | 8% (100%), 0% |
| far 12.5 m | 432 | 2% | 2% | 1% | 2% | 1% | 2% (90%), 4% | 3% (87%), 0% | 0% (0%), 4% | 0% (0%), 0% |

| Which way he faces | shots | Monk: goal | Monk, LT held: goal | Ranger: goal | Ranger, LT held: goal | nobody: goal | Monk: tipped (on net), taken | Monk, LT held: tipped (on net), taken | Ranger: tipped (on net), taken | Ranger, LT held: tipped (on net), taken |
|---|---|---|---|---|---|---|---|---|---|---|
| middle | 648 | 5% | 11% | 4% | 11% | 3% | 12% (33%), 0% | 12% (79%), 0% | 0% (0%), 6% | 5% (100%), 0% |
| corner | 648 | 6% | 9% | 3% | 10% | 2% | 11% (74%), 0% | 11% (77%), 0% | 0% (0%), 6% | 6% (100%), 0% |
| side | 648 | 10% | 10% | 3% | 13% | 2% | 13% (98%), 1% | 12% (75%), 0% | 0% (0%), 10% | 8% (100%), 0% |
| away | 648 | 8% | 8% | 2% | 10% | 1% | 13% (100%), 1% | 12% (76%), 0% | 0% (0%), 9% | 7% (100%), 0% |

| Where the shot comes from | shots | Monk: goal | Monk, LT held: goal | Ranger: goal | Ranger, LT held: goal | nobody: goal | Monk: tipped (on net), taken | Monk, LT held: tipped (on net), taken | Ranger: tipped (on net), taken | Ranger, LT held: tipped (on net), taken |
|---|---|---|---|---|---|---|---|---|---|---|
| point left | 432 | 3% | 1% | 3% | 1% | 2% | 0% (0%), 0% | 0% (0%), 0% | 0% (0%), 0% | 0% (0%), 0% |
| point middle | 432 | 21% | 22% | 3% | 26% | 3% | 40% (76%), 4% | 41% (68%), 0% | 0% (0%), 28% | 22% (100%), 0% |
| point right | 432 | 8% | 12% | 5% | 10% | 3% | 6% (75%), 0% | 7% (59%), 0% | 0% (0%), 3% | 1% (100%), 0% |
| left circle | 432 | 5% | 6% | 5% | 6% | 4% | 0% (0%), 0% | 0% (0%), 0% | 0% (0%), 0% | 0% (0%), 0% |
| right circle | 432 | 6% | 11% | 0% | 16% | 0% | 20% (76%), 0% | 17% (96%), 0% | 0% (0%), 12% | 11% (100%), 0% |
| sharp angle | 432 | 0% | 7% | 0% | 9% | 0% | 8% (89%), 0% | 7% (100%), 0% | 0% (0%), 5% | 4% (100%), 0% |

| The shot | shots | Monk: goal | Monk, LT held: goal | Ranger: goal | Ranger, LT held: goal | nobody: goal | Monk: tipped (on net), taken | Monk, LT held: tipped (on net), taken | Ranger: tipped (on net), taken | Ranger, LT held: tipped (on net), taken |
|---|---|---|---|---|---|---|---|---|---|---|
| snap | 864 | 7% | 9% | 4% | 11% | 4% | 11% (74%), 1% | 13% (61%), 0% | 0% (0%), 8% | 6% (100%), 0% |
| wrist | 864 | 7% | 9% | 3% | 12% | 2% | 12% (77%), 1% | 11% (74%), 0% | 0% (0%), 9% | 7% (100%), 0% |
| slap | 864 | 8% | 11% | 1% | 10% | 0% | 13% (81%), 1% | 12% (96%), 0% | 0% (0%), 7% | 6% (100%), 0% |

| Spot and facing | shots | Monk: goal | Monk, LT held: goal | Ranger: goal | Ranger, LT held: goal | nobody: goal | Monk: tipped (on net), taken | Monk, LT held: tipped (on net), taken | Ranger: tipped (on net), taken | Ranger, LT held: tipped (on net), taken |
|---|---|---|---|---|---|---|---|---|---|---|
| doorstep 2.2 m, facing middle | 108 | 10% | 12% | 4% | 10% | 5% | 12% (77%), 0% | 8% (67%), 0% | 0% (0%), 6% | 3% (100%), 0% |
| doorstep 2.2 m, facing corner | 108 | 6% | 10% | 4% | 10% | 3% | 8% (67%), 0% | 11% (58%), 0% | 0% (0%), 5% | 4% (100%), 0% |
| doorstep 2.2 m, facing side | 108 | 7% | 10% | 3% | 15% | 3% | 15% (88%), 0% | 15% (63%), 0% | 0% (0%), 7% | 10% (100%), 0% |
| doorstep 2.2 m, facing away | 108 | 8% | 10% | 3% | 13% | 2% | 17% (100%), 0% | 12% (54%), 0% | 0% (0%), 6% | 6% (100%), 0% |
| beside the post, facing middle | 108 | 1% | 2% | 1% | 3% | 1% | 8% (89%), 0% | 8% (100%), 0% | 0% (0%), 4% | 3% (100%), 0% |
| beside the post, facing corner | 108 | 4% | 4% | 4% | 4% | 2% | 6% (57%), 0% | 3% (100%), 0% | 0% (0%), 3% | 3% (100%), 0% |
| beside the post, facing side | 108 | 3% | 5% | 2% | 8% | 2% | 11% (100%), 0% | 9% (100%), 0% | 0% (0%), 7% | 6% (100%), 0% |
| beside the post, facing away | 108 | 2% | 2% | 2% | 4% | 2% | 8% (100%), 0% | 7% (100%), 0% | 0% (0%), 7% | 6% (100%), 0% |
| slot 4.5 m, facing middle | 108 | 4% | 27% | 4% | 23% | 2% | 13% (14%), 0% | 19% (67%), 0% | 0% (0%), 10% | 8% (100%), 0% |
| slot 4.5 m, facing corner | 108 | 9% | 19% | 2% | 19% | 0% | 13% (57%), 0% | 16% (65%), 0% | 0% (0%), 10% | 9% (100%), 0% |
| slot 4.5 m, facing side | 108 | 19% | 18% | 3% | 19% | 3% | 17% (100%), 0% | 16% (47%), 0% | 0% (0%), 14% | 11% (100%), 0% |
| slot 4.5 m, facing away | 108 | 18% | 17% | 2% | 19% | 1% | 21% (100%), 0% | 18% (58%), 0% | 0% (0%), 13% | 11% (100%), 0% |
| slot's edge, facing middle | 108 | 4% | 15% | 4% | 16% | 3% | 19% (5%), 0% | 17% (94%), 0% | 0% (0%), 8% | 8% (100%), 0% |
| slot's edge, facing corner | 108 | 3% | 11% | 3% | 14% | 4% | 19% (90%), 0% | 19% (95%), 0% | 0% (0%), 11% | 11% (100%), 0% |
| slot's edge, facing side | 108 | 17% | 13% | 3% | 18% | 2% | 23% (100%), 0% | 17% (89%), 0% | 0% (0%), 15% | 11% (100%), 0% |
| slot's edge, facing away | 108 | 9% | 5% | 2% | 11% | 2% | 17% (100%), 0% | 18% (100%), 0% | 0% (0%), 13% | 12% (100%), 0% |
| high slot 8 m, facing middle | 108 | 6% | 9% | 6% | 14% | 6% | 16% (6%), 0% | 16% (71%), 0% | 0% (0%), 10% | 9% (100%), 0% |
| high slot 8 m, facing corner | 108 | 10% | 10% | 5% | 16% | 1% | 14% (73%), 0% | 14% (73%), 0% | 0% (0%), 8% | 8% (100%), 0% |
| high slot 8 m, facing side | 108 | 15% | 13% | 4% | 15% | 4% | 15% (100%), 0% | 15% (88%), 0% | 0% (0%), 7% | 8% (100%), 0% |
| high slot 8 m, facing away | 108 | 10% | 15% | 1% | 13% | 1% | 16% (100%), 0% | 16% (71%), 0% | 0% (0%), 9% | 6% (100%), 0% |
| far 12.5 m, facing middle | 108 | 4% | 3% | 4% | 3% | 4% | 4% (100%), 0% | 3% (100%), 0% | 0% (0%), 0% | 0% (0%), 0% |
| far 12.5 m, facing corner | 108 | 2% | 2% | 0% | 0% | 0% | 6% (83%), 0% | 6% (86%), 0% | 0% (0%), 0% | 0% (0%), 0% |
| far 12.5 m, facing side | 108 | 2% | 2% | 2% | 2% | 2% | 0% (0%), 8% | 2% (50%), 0% | 0% (0%), 8% | 0% (0%), 0% |
| far 12.5 m, facing away | 108 | 0% | 2% | 0% | 2% | 0% | 0% (0%), 8% | 3% (100%), 0% | 0% (0%), 8% | 0% (0%), 0% |

## The old Monk: shots meant for him (past his blade)

| Everything | shots | Monk: goal | Monk, LT held: goal | Monk: tipped (on net), taken | Monk, LT held: tipped (on net), taken |
|---|---|---|---|---|---|
| all | 2592 | 9% | 35% | 40% (90%), 33% | 77% (100%), 0% |

| Where he stands | shots | Monk: goal | Monk, LT held: goal | Monk: tipped (on net), taken | Monk, LT held: tipped (on net), taken |
|---|---|---|---|---|---|
| doorstep 2.2 m | 432 | 3% | 28% | 10% (84%), 22% | 40% (100%), 0% |
| beside the post | 432 | 7% | 33% | 29% (84%), 33% | 67% (100%), 0% |
| slot 4.5 m | 432 | 19% | 66% | 50% (82%), 38% | 87% (100%), 0% |
| slot's edge | 432 | 16% | 47% | 50% (85%), 36% | 87% (100%), 0% |
| high slot 8 m | 432 | 9% | 27% | 50% (100%), 37% | 89% (100%), 0% |
| far 12.5 m | 432 | 3% | 11% | 50% (100%), 35% | 89% (100%), 0% |

| Which way he faces | shots | Monk: goal | Monk, LT held: goal | Monk: tipped (on net), taken | Monk, LT held: tipped (on net), taken |
|---|---|---|---|---|---|
| middle | 648 | 3% | 36% | 79% (82%), 4% | 79% (100%), 0% |
| corner | 648 | 35% | 37% | 81% (99%), 0% | 80% (100%), 0% |
| side | 648 | 0% | 35% | 0% (0%), 64% | 72% (100%), 0% |
| away | 648 | 0% | 33% | 0% (0%), 66% | 75% (100%), 0% |

## The old Monk: shots at the net

| Everything | shots | Monk: goal | Monk, LT held: goal | Monk: tipped (on net), taken | Monk, LT held: tipped (on net), taken |
|---|---|---|---|---|---|
| all | 2592 | 3% | 10% | 5% (46%), 5% | 12% (77%), 0% |

| Where he stands | shots | Monk: goal | Monk, LT held: goal | Monk: tipped (on net), taken | Monk, LT held: tipped (on net), taken |
|---|---|---|---|---|---|
| doorstep 2.2 m | 432 | 4% | 11% | 3% (43%), 4% | 12% (60%), 0% |
| beside the post | 432 | 2% | 3% | 2% (50%), 5% | 7% (100%), 0% |
| slot 4.5 m | 432 | 4% | 20% | 6% (36%), 7% | 17% (59%), 0% |
| slot's edge | 432 | 3% | 11% | 10% (48%), 7% | 17% (95%), 0% |
| high slot 8 m | 432 | 5% | 12% | 7% (38%), 4% | 15% (75%), 0% |
| far 12.5 m | 432 | 2% | 2% | 2% (90%), 4% | 3% (87%), 0% |

| Which way he faces | shots | Monk: goal | Monk, LT held: goal | Monk: tipped (on net), taken | Monk, LT held: tipped (on net), taken |
|---|---|---|---|---|---|
| middle | 648 | 4% | 11% | 9% (13%), 1% | 12% (79%), 0% |
| corner | 648 | 6% | 9% | 11% (74%), 0% | 11% (77%), 0% |
| side | 648 | 3% | 10% | 0% (0%), 10% | 12% (75%), 0% |
| away | 648 | 2% | 8% | 0% (0%), 9% | 12% (76%), 0% |
