# Contracts between the sim, the views and the shell

The sim (`scripts/sim/`) is pure maths and owns the game's truth. Views (`scripts/view/`) read sim fields every frame
and never write them. The shell (`scripts/game.gd`, `controls.gd`, menus, HUD, cameras) builds Intents and calls
`Match.step`. Fields marked VIEW in `skater.gd` and `puck.gd` are the whole read surface; if a view needs more, ask
the lead (don't add sim fields from a view branch).

Units: metres, seconds, radians. Ice is y = 0. x across, z along. Team 0 defends -z and attacks +z. Rink shape:
`scripts/sim/rink.gd` (constants and helpers).

## Match (scripts/sim/match.gd)

```
var m := Match.new(lineup, factions, humans, seed, hands)   # lineup [[3 roles], [3 roles]], factions ["realm","greenskins"], humans {skater index: person}, hands {skater index: +1 right / -1 left} (#44; the rest Match.usual_hand)
m.step(intents: Array[Intent], dt := 1/60)      # fixed 60 Hz; intents indexed like m.skaters
m.skaters: Array[Skater]                         # 0-2 team 0, 3-5 team 1, 6 team 0's goalie, 7 team 1's goalie
m.puck: Puck
m.score: [int, int]; m.clock: float (seconds left); m.overtime: bool
m.phase: Match.Phase FACEOFF | PLAY | GOAL | OVER | WHISTLE; m.phase_t; m.faceoff_t (seconds to the drop)
m.draw_aim(s, want) -> {way, to}                # #299: where centre s's draw goes with the stick pushed `want`
m.drop, m.draw_land_t, m.draw_c, m.draw_react   # #167: the draw (the puck let go; s since it landed, -1 before; the
                                                 # centres taking it; bots' tap times after the landing)
m.faceoff_pos: Vector3                           # the next (or this) faceoff's spot: centre ice, an end-zone dot (#28) or a
                                                 # neutral-zone dot (#107: after an offside)
m.icing, m.offside: bool                         # #107: the rules on (Game sets them from Settings; online the host's;
                                                 # never in practice). m.delayed[t]: a delayed offside against team t
m.last_scorer: int
m.events: Array[Dictionary]                      # this tick only
m.stats: {name: [team 0, team 1]}                # counts: shots, goals, saves, passes, ... (match.gd _init); #55: on_target by
                                                 # the shooting team, ot_saved / ot_goals / ot_blocked / ot_other (how the
                                                 # on-target shots ended) by the defending team: goalie t's save % is
                                                 # ot_saved[t] / (ot_saved[t] + ot_goals[t]); #107: icings, offsides (by the
                                                 # offending team), offsides_delayed, tag_ups; #154: kneels, kneel_blocks
                                                 # (shots of the other team stopped by a skater down on one knee)
m.box: BoxScore                                  # #295: everyone's counts (count(id, BoxScore.GOALS ...), points(id), order(team),
                                                 # mvp(winner)), fed from this tick's events at the end of step; none in
                                                 # practice; a client's are the host's (NetSnap). It adds no events: a new
                                                 # way to stop a shot, take a puck or kill must send the events it reads
Bot.think(m, i) -> Intent                        # a bot's intent for skater i (scripts/sim/bot.gd)
```

Events (`kind` plus fields), for views, sounds and the HUD:

| kind | fields | when |
|---|---|---|
| `faceoff` | `pos` (centre ice or an end-zone dot), `centres` ([team 0's, team 1's] taking the draw) | the countdown ends and the puck is let go over the dot (#167: the phase stays FACEOFF for the draw) |
| `draw_go` | `pos`, `centres` | #167: the dropped puck touched the ice: the signal to tap X (the HUD's NOW!, the faceoff clack) |
| `draw_jump` | `who` (a centre), `team`, `early` (before the landing; false: still locked out), `lock` (s) | #167: a tap too soon: locked out `lock` s, each tap meanwhile starts it again |
| `draw` | `who` (the winner; -1 nobody tapped), `team`, `react` (s from the landing to its tap; -1), `how` ("tap", "tie": both in one tick, a coin toss; "none": nobody tapped in DRAW_WAIT s, "practice": the old rule, the puck loose on the dot), `lost` (the other centre), `jumps` ([team 0's, team 1's]), `pos`, `way` (#299, where the winner's stick sent it: "keep", "back", "left", "right", "forward"; "" nobody won), `to` (the teammate it goes to; -1) | #167: the draw is decided, play on (PLAY); "keep": a winner has the puck on its stick (a `receive` with `draw` true follows); sent on, a `pass` with `draw` true follows |
| `whistle` | `who` (goalie; -1 for a rule's call), `why` ("catch" / "cover"; #107: "icing" / "offside", with `team`, the offending team), `pos` (the puck), `dot` (the faceoff's spot) | a goalie froze the puck, or (#107) icing or offside was called: play stops (WHISTLE), then the line-up at `dot` (#28) |
| `offside_delayed` | `team` (the attackers), `pos` | #107: the puck went into `team`'s attacking zone, passed or shot in, with one of them over the line: the whistle comes if one of them touches it in the zone |
| `onside` | `team` | #107: every attacker tagged up (back to the blue line): the delayed offside is waved off |
| `stride` | `who`, `foot` (-1 left, +1 right), `power` 0..1 | a skate pushes off (scrape sound, ice chips) |
| `stop` | `who`, `power` | a hockey stop starts (snow spray) |
| `shot` | `who`, `power`, `lifted`, `one_timer`, `on_target` (#55: with nobody on the ice it would cross the goal line of the net it attacks between the posts and under the bar; `Puck.would_score` flies a copy of the puck with the same physics), `blast`, `type` (#217: `snap`, `wrist`, `slap`, `one_timer`, or "" for a tip), `warn` (s of wind-up the goalie saw, 0 through a screen), `hidden` (a screen hid the wind-up), `perfect` (#329: let go in a gold band of the meter); a one-timer's also (#348) `timing` (s LT was let go off perfect, below 0 early; 0 for a person's held LT, #375), `window` (s it had either side), `timed` (the power that gave), `d` (m from the puck to the blade as it was let go, 0 for a late one) | a shot leaves the stick |
| `whiff` | `who`, `why`: `early` / `late` / `far`, `t` (s off perfect, below 0 early, 0 for far), `d` (m from the puck to the blade as LT was let go), `pos` (the blade) | a bot's one-timer swing meets nothing (#348; a person's let-go never swings since #375) |
| `swing_held` | `who` | LT was held past the window with the puck taken: no one-timer, an ordinary shot's meter runs (#348) |
| `slap_windup` | `who` | #217: a slap shot's wind-up starts (a person's meter at its top, or a bot's slap): `Skater.slap_t` counts from here |
| `shot_end` | `who` (shooter), `team` (shooter's), `on_target`, `result`: `goal`, `save` (its goalie stopped it, and it didn't go in before anyone else touched it), `block` (a defending skater stopped or took it), `other` (a teammate touched it, the whistle, the next release, the match ended) | a shot ends (#55); the same tick as the `goal` / the touch |
| `pass` | `who`, `to` (-1 if not at anyone; a person's pass on A: the teammate nearest along its line, a hint), `way` and `stick` (a person's pass on A, #86: the way it was sent on the ice, unit; `stick` true when the left stick steered it, false straight ahead) | a pass leaves the stick |
| `kneel` | `who` | A held without the puck: down on one knee to block shots (#154; `Skater.State.BLOCK`). The call for a pass (#86's `call` event and `Skater.call_t`) went with it |
| `kneel_up` | `who` | it gets up from the block (#154; `Skater.State.BLOCK_UP`): A let go, the puck came or play stopped |
| `block` | `who`, `pos`, `kneel` (#154: true when it was down on one knee), `body` (#338: true off its body) | a skater stopped a puck coming too hard to take, or one its stick can't reach met its body: it bounces off them |
| `receive` | `who` | someone takes the puck on their stick |
| `early` | `who`, `key` ("body", "check", "pass"), `ago` (s) | #572: a person's press up to 0.1 s too soon is done now; for the play log, nothing shown |
| `fetch` | `who` | practice only: Back / G put the puck on `who`'s stick wherever it was (#85, `Match.fetch_puck`) |
| `boards` | `pos`, `speed` | the puck hits the boards or glass |
| `post` | `pos` | the puck rings off a post or the crossbar |
| `save` | `who` (goalie), `pos`, `dead` (only when true, #352) | a goalie stops it (`dead`: an easy puck, stopped dead in front of it, no rebound) |
| `cover` | `who` (goalie), `pos` | a goalie drops on a slow loose puck in front of its net and holds it (#7) |
| `goalie_out` | `who` (goalie), `pos` (where it means to meet the puck) | a goalie skates out of its net for a loose puck nobody else will reach first (#106) |
| `goalie_play` | `who` (goalie), `how` ("leave", "pass", "clear", "cover"), `to` (the teammate, -1 for a clear, a cover, or a "leave" with no way to clear it but through its own net), `pos` (the puck) | the AI goalie plays a loose puck, out of its net or in its crease (#352): leaves it dead for a teammate, passes it (a `pass` event follows), clears it, or covers it (`cover`, `whistle` follow) (#106) |
| `check` | `who`, `target`, `force` (the score, `Match.hit_score`), `down` (bool: a knockdown or an explode), `tier` ("nothing", "stumble", "back", "down", "explode"; #75; "pin": into the boards, #76, with `pin` (seconds) and `would` (the tier in open ice)), `closing` (m/s, `Match.hit_closing`), `by` ("body", or "hip": the old Dash), `loose` (only when true) | a check lands (`loose`: it jarred the puck off its carrier, #54) |
| `steal` | `who`, `from`, `by` | a poke check (`by` "poke") or a hit (`by` "hit") takes the puck off its carrier (#54); a stick check (`by` "stick", #77) knocks it loose (`who` didn't take it) |
| `goal` | `team` (scoring team), `who` (scorer, -1 own goal), `n` (that scorer's goals this match, this one too: 3, 6 ... a hat trick, #300; 0 for an own goal and in practice) | the puck crosses the line |
| `swing` | `who` | the barbarian's bat swing starts (#63; `Skater.State.SWING`) |
| `head_off` | `who` (the swinger), `target`, `pos`, `dir` (the way the head flies, `Skater.head_dir`), `puck` (he had it) | a swing connects: `target` is HEADLESS for `Match.HEAD_TIME` |
| `burst` | `who` (the checker), `target`, `pos`, `dir` (the hit's way; the bits fly along it, `Skater.down_dir`), `puck` (it had it) | a body check explodes its target (#75): `target` is EXPLODED for `Match.BURST_TIME` |
| `pin` | `who` (the checker), `target`, `pos`, `normal` (the boards' inward normal there), `time` (s), `puck` (it had it) | a body check pins its target to the boards (#76): `target` is PINNED for `time` |
| `stick` | `who`, `dir` (the way on the ice, `Skater.stick_dir`) | a stick check starts (#77; `Skater.State.STICK`) |
| `stick_hit` | `who`, `from` (the carrier, -1 for a loose puck), `pos`, `vel` (the puck's, after) | the stick check's blade touches the puck and pops it away (#77) |
| `respawn` | `who`, `pos` | back from a head-off or an explode (a check's or an arrow's), whole, on an end-zone dot in its own zone (#131; the other dot, or a step toward the middle, when one is taken) |
| `over` | `winner` | the match ends |

## Skater views (scripts/view/skater_view.gd, branch `skaters`)

```
class_name SkaterView extends Node3D
func setup(look: String, team: int, color: Color) -> void   # builds the model, stick, skates, team colour
func sync(s: Skater, dt: float) -> void                      # every rendered frame: pose from the VIEW fields
```

Looks (`Skater.look`): `<faction>_<role>`, factions `realm` and `greenskins`, roles `heavy`, `medium`, `light`,
`goalie` (and the later classes'). A view draws `Skater.drawn_look()`, which is `look` except while the Druid is
shifted into his penguin (ticket 164: `realm_penguin`, `greenskins_penguin`; `Skater.PENGUIN_LOOKS`), and for a
look with skins (#361, `Skins.TABLE`) the skin it wears, `Skater.skin` (`drawn_skin()`; "" draws `look`). Game sets it
as the match is made (`Skins.dress`); online START's people carry each person's "skin" and LOBBY's people their picks
("skins", {look: skin}). Team colours: team 0 `Color(0.2, 0.55, 1.0)` (blue), team 1 `Color(1.0, 0.45, 0.1)` (orange)
(`RinkView.TEAM_COLORS`). `setup` shades the uniform only for those two colours (each has its own texture, #50); any
other colour tints only the ring and the stick tape.

The skater's model faces +z at facing = 0 (Godot's Node3D faces -z: the view rotates by `facing` so that
`Vector3(sin(facing), 0, cos(facing))` is where it looks). The puck on a stick sits at `Skater.blade()` (0.35 m
to the stick side and by size ahead, `Skater.CARRY_Z`: 0.80 m a light, 1.05 a medium, 1.15 a heavy, 0.85 a goalie); the stick's blade should be drawn there.

## Rink view (scripts/view/rink_view.gd, branch `rink`)

```
class_name RinkView extends Node3D
func build() -> void            # ice + markings, boards, glass, nets, lights, the arena round it
func set_wall_fade(on: bool)    # the game's shader overrides (boards and glass thin out near a camera outside them)
class_name TavernView extends RinkView    # the tavern (#51): the same rink, another arena round it
class_name PuckView extends Node3D
func sync(p: Puck, dt: float) -> void
```

`Game.build_arena(a)` puts up the arena Settings' "arena" names (1 Castle: RinkView, 2 Tavern: TavernView) as the
node "Rink"; online a client builds the host's (LOBBY and START carry "arena"). The sim never sees which.

## Shell (branch `shell`)

`scripts/game.gd` (main scene), `controls.gd` (devices -> Intent), `view/player_cam.gd`, `view/cross_hair.gd`,
`view/split_screen.gd`, `view/hud.gd`, `view/menus.gd`, `view/ui_theme.gd`, `settings.gd`. Adapted from Slampipe
(the Slampipe repo, `../slampipe` beside this one). Controls in docs/DESIGN.md.

## Play log (scripts/play_log.gd, #68)

`game.gd` calls three things and the log finds the rest itself: `PlayLog.open(m, people, practice)` as a match starts
(after the drill is set up; null when nothing is logged), `log.tick(m, intents)` after every `Match.step`, with the
intents the step used, and `log.close(m)` when the match ends or is left. One file per launch of the game,
`user://sessions/<time>/log.jsonl`, every match in it; only with a person playing, and in tool runs only with `--log`,
`--log-dir=PATH` or `PlayLog.log_dir`. It reads, never writes: the match (skaters, puck, events, `stats`), the
intents, `Aim.resolve` (re-run with the skaters where they stood as the tick began), the game node's `drill`,
`menus.screen`, `mode` and cameras, the devices' sticks through `Input`, and `Settings`. If the sim marks a pass that
went the left stick's way (`"stick": true` on the event, the pass on A, #86), the release record says so (`how`
"stick"; "ahead" with the stick centred; "crosshair" for shoot). The records are listed in the script's header; `tools/session_report.py` reads them (and version 1 logs) and
`tools/log_check.gd -- --check` checks them.

## Finding a match (scripts/net/match_maker.gd, match_search.gd, #553)

`MatchMaker.plan(parties, now, fill)` is pure: parties `{id, n, key, since, ids, blocked, ...}` in, `[{host, sides, n, go}]` out, the same whatever the order
they come in. `MatchSearch` (`Party.seek`) is the only one that talks to Steam about it. Its lobby's data: `game`, `mode`, `key` (online version and rules), `n`,
`since`, `host`, `ids`, and once it wants a match `pick`, `go` (`token;ids`), `with`. All of that is written by strangers: `MatchSearch._read` checks it.
Messages (online version 75): MOVE, a leader to its own party's PCs, `{to, token}` (`NetGuard.read_move`); HELLO `match`, `of`, `people`, `quit`; BYE `again`;
LOBBY `search`. `MatchSearch.blocked(steam_id)`: `Blocked.has`
or removed from this party (`People.is_out`).
