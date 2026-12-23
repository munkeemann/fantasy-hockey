extends SceneTree
## Dev tool (headless, no window): plays a bot match until a moment worth seeing, with the game's own views following
## it (rink, every skater, the puck, the player's camera on one skater), then exports the scene as one GLB plus camera
## JSONs in tools/rink/rink_shot.gd's format, for tools/rink/render_shot.py to render in background Blender.
##   Godot_console --headless --path . --script res://tools/match_shot.gd -- <out_dir> [--seed=3] [--moment=carry|shot|faceoff|swing|burst|pin|stick|replay|goalcam|cut|roam|goalie|arrow|rocket|smite|freeze|attract|roots|thorns|mirrors|penguin|tracks|guided|shield|smoke|flurry|wrap|hattrick|ending]
##       [--min=6] [--max=90] [--after=0.12] [--arena=castle|tavern|elven] [--hand=left|right] [--at=-0.15]
## --hand (#88): every team 0 skater shoots that side, so the player's camera is over that shoulder (default: each
##   class's usual hand).
## --arena=tavern (#51): the moment in the tavern; a camera outside the hall gets its "hide" list (TavernView.CUTAWAY).
## --arena=elven (#203): the moment in the elven galleries.
## carry: team 0's carrier inside the attacking zone (the player's camera on it, aimed at the far goal).
## shot: --after seconds after a team 0 shot leaves the stick (the camera stays on the shooter).
## rocket: as shot, for the Ranger's rocket (ticket 162: Y with the puck; the Ranger in team 0's middle place).
## drill: practice's Shooting drill (#35): team 0's Ranger on the spot between the dots takes three shots (low along
##   the ice, a wrist shot high, one lifted over the bar); the picture is as the third ends, the three arcs drawn
##   (scripts/view/shot_arc.gd). Also writes side.json: from the side of the slot, how high each flew.
##   --spot=<name> (#378: ShotDrill.SPOT_NAMES, e.g. left-dot, right-goal-line) shoots from that spot instead.
## faceoff: an end-zone line-up after a goalie froze the puck (#28), a second before the drop (the camera on team 0's centre).
## swing: --after seconds (0.3 by default) after team 0's barbarian takes a head off with his bat swing (#63): the head
##   in the air, the body on the ice (the camera behind him, the way he swung; --max 180 by default). Also writes
##   swing.json: close, side on to him and the one who lost his head.
## burst: --after seconds (0.25 by default) after a body check explodes its target (#75), staged: once the match is in
##   play past --min (3 s by default), team 0's Barbarian is put 1.6 m from team 1's Rogue at 10 m/s and presses LB (a
##   lunge of 13 m/s, a score of 24: an explode). The camera behind him; burst.json: close, side on to the two.
## pin: --after seconds (0.5 by default) after a body check pins its target to the boards (#76), staged as burst but
##   with team 1's Rogue 1 m off the right-hand boards with the puck, skating along them, and the Barbarian coming from
##   the ice side at the median hit. pin.json: close, from the ice, on the two at the boards.
## stick: --after seconds (0.1 by default) after a stick check knocks a carrier's puck loose (#77), staged as burst:
##   team 0's Ranger, gliding, with team 1's Rogue crossing 1.2 m in front of him with the puck; the stick check is
##   aimed at the puck as a person would push the left stick (Bot._stick_at). stick.json: close, side on to the two.
## cut: a goalie out cutting the angle (#105), staged: once in play past --min (3 s by default), team 0's Ranger with the
##   puck --carrier m out in front of team 1's net (9 by default, at x 2.5), standing; the rest of both teams far up
##   the ice. The picture is 1.2 s later, the goalie stepped out. cut.json: side on to the goalie and its crease;
##   cut_top.json: from above the net.
## conc (#301): team 1's caster floored with her spell up, staged: --spell=freeze (the Sorcerer, the default), roots (the
##   Druid, two held) or shield (the Cleric); team 0's Barbarian body checks her 0.5 s into it. The picture is --after s
##   (0.3 by default) past the break, the cue over her, the spell's ending; the camera behind him. conc.json: close, from
##   the side; conc_top.json: from higher up, the spell in it too.
## roam: a goalie out of its net for a loose puck (#106), staged: a puck sliding slow into team 1's end (8.5 m/s from
##   24 m out), nobody near it, team 1's Rogue open on the far wing; the picture is as the goalie gets to the puck
##   (--after 0 by default; 0.6 for the pass away). roam.json and roam_top.json as for cut.
## replay: a goal's replay (#89; scripts/view/replay.gd): the first goal after --min seconds is recorded as the game
##   does, its replay played through the views up to --at seconds of play from the goal (-0.15 by default: slow motion,
##   the puck about to go in; -2 for the full-speed part; up to Replay.after(), 4.8 for a belly slide, 3.2 for a knee: the pan to the scorer celebrating,
##   #434) and replay.json is the replay camera there.
## goalcam (#434): the first goal after --min seconds (not an own goal), --after s into its pause (1.0 by default: the
##   goal camera eased in on the scorer, scripts/view/goal_cam.gd); goalcam.json is that camera. --big=goal|winner: with the
##   arena's answer (#485, ArenaMoments) as it is then; big.json from the ice, big_net.json the net from behind it, big_wall.json the wall over the end.
## ending (#485): the last look on the ice (Ending) as if the match ended after --min seconds, --after s into it (1.6 by
##   default); ending.json is on the winners' MVP, ending_lost.json on one who lost.
## flurry (#173): the Monk in team 0's middle place flurries at team 1's Ranger crossing 2 m ahead of him with the
##   puck; --after s into the flurry (0.2 by default: the blade mid-jab, its trail across the half circle). The player
##   camera behind him; flurry.json from his other side (the carrier's on his stick side), a little in front,
##   flurry_top.json from above. --faction=greenskins: the orc monk.
## wrap (#283): the Rogue in team 0's middle place skates across behind team 1's net (--from=-2.5 m toward the post) and
##   presses Y; --after s from the reach round the post starting (0.2 by default; negative: on the way round). The player
##   camera behind him; wrap.json from in front of the net on his side, wrap_top.json from above. --faction=greenskins:
##   the goblin. --way=-1: round the other post.
## goalie (#103): a person in team 0's goal (sliding with the puck side to side), the player's camera the goalie camera
##   behind and over its net; --after seconds (0.2 by default) after a team 1 shot leaves the stick, past --min.
## penguin (ticket 164): the Druid in team 0's middle place, carrying the puck up the ice, shifts into his penguin on Y;
##   --after s past the shift (0.15: the puff of leaves and feathers; 1.0: the penguin skating on);
##   --faction=greenskins for the orc's. The player camera behind him; penguin.json close, three-quarter from the front.
## tracks (#184): the skate tracks (scripts/view/skate_tracks.gd) after --min seconds of bot play (15 by default):
##   --after seconds (0.3 by default) after a team 0 skater's hockey stop starts, the camera behind it. tracks.json:
##   from behind and above the stopper; tracks_top.json: from high above. Every moment draws the tracks; the GLB gets
##   them baked as a plain mesh (SkateTracks.bake: the exporter can't carry the game's MultiMesh and shader).
## hattrick (#300): once team 0 has the puck close in after --min it goes in, taken as that skater's third: the crowd's hats, --after s
##   past it (1.9 by default: many in the air; 3.6: lying on the ice). The player camera behind the scorer; hats.json up
##   the ice from the net, hats_top.json from above, hats_low.json along the ice. --kinds: one of each hat in a row at
##   centre ice instead (each also lying over), kinds.json close up.
## --dev (#169): Settings' Developer overlays drawn on the camera's skater (with the puck): the pass arrow (the left
##   stick --stick=x,y, right-forward by default) and the shot's arc for LT held at --meter (0.75) at the crosshair.
## Writes match.glb, player.json, broadcast.json, end.json, net.json and own_net.json (each net and its goalie, close,
## from the slot) and moment.txt (clock, score, who).

const DT := 1.0 / 60.0

var _done := false


func _process(_delta: float) -> bool:
	if _done:
		return true
	_done = true
	_run()
	return false


## #386 on, the December classes' moments: --moment=<one> puts that class in team 0's middle place (`--after` s past Y).
## breath: the Dragon-Knight breathes fire on three of team 1 in front of him (the Rogue bursts, the Ranger bursts, the
## Barbarian is floored), his scorched ice behind him. Cameras <moment>.json from his left, <moment>_top.json from above.
## --alone: the three of team 1 kept out of the way (the fire seen whole). #439: fireshot: the Dragon-Knight arms the
## fire puck and shoots it up the ice (--after s past Y; the shot leaves at FIRE_SHOOT), the camera fireshot.json beside
## the puck's flight; trail: he skates fast in a long curve, laying his scorched ice (--after s past the start).
## ward: the Bulwark's ward up, team 1's Ranger shooting at it from 7 m ahead (--after s past Y: 0.45, the puck coming off).
## storm: the Bulwark, the puck his, calls his blizzard on three of team 1 closing on him (#476; --after=1.2).
const KIT_MOMENTS := {"breath": "dragon", "fireshot": "dragon", "trail": "dragon", "ward": "bulwark", "storm": "bulwark", "blink": "riftweaver",
		"chord": "bard"}
const FIRE_SHOOT := 0.25        # s after Y (fireshot) the armed shot leaves


## Stages a KIT_MOMENTS moment: everyone out of the way, its class (team 0's middle) skating up the ice, Y pressed.
func _kit_stage(m: Match, moment: String, intents: Array) -> int:
	var k: Skater = m.team_skaters(0)[1]
	for o in m.skaters:
		o.has_puck = false
		if not o.is_goalie():
			o.pos = Vector3(-9.0 + 3.0 * (o.id % 3), 0.0, -14.0 - 2.0 * (o.id / 3))
			o.vel = Vector3.ZERO
			o.state = Skater.State.SKATE
			(intents[o.id] as Intent).clear()
	k.pos = Vector3(-2.0, 0.0, 2.0)
	k.facing = 0.0
	k.vel = Vector3(0.0, 0.0, 5.0)
	k.ability_cd = 0.0
	m.puck.pos = Vector3(8.0, Rink.PUCK_H, 8.0)
	m.puck.vel = Vector3.ZERO
	m.puck.holder = -1
	var foes := m.team_skaters(1)
	match moment:
		"breath":
			# his trail behind him: he has been skating up the ice
			for i in 8:
				k.trail.append(Vector3(-2.0, 0.0, 2.0 - 0.35 * (8 - i)))
				k.trail_t.append(m._time - 0.1 * (8 - i))
			foes[2].pos = k.pos + Vector3(0.4, 0.0, 2.2)    # the Rogue
			foes[1].pos = k.pos + Vector3(-0.9, 0.0, 3.2)   # the Ranger
			foes[0].pos = k.pos + Vector3(1.0, 0.0, 3.4)    # the Barbarian
			for f in foes:
				f.facing = PI
			if "--alone" in OS.get_cmdline_user_args():
				for f in foes:
					f.pos = Vector3(9.0 - 2.0 * (f.id % 3), 0.0, -12.0)
		"fireshot":
			m.give_puck(k)
			k.vel = Vector3(0.0, 0.0, 3.0)
		"trail":
			k.pos = Vector3(-6.0, 0.0, -6.0)
			k.vel = Vector3(0.0, 0.0, 8.0)
			(intents[k.id] as Intent).ability = false
			return k.id
		"ward":
			k.vel = Vector3(0.0, 0.0, 0.5)
			foes[1].pos = k.pos + Vector3(0.4, 0.0, 7.0)    # the Ranger, the puck on her stick
			foes[1].facing = PI
			m.give_puck(foes[1])
		"storm":
			m.give_puck(k)
			for i in 3:
				foes[i].pos = k.pos + [Vector3(1.6, 0.0, 3.6), Vector3(-3.4, 0.0, 2.4), Vector3(3.6, 0.0, -1.6)][i]
				foes[i].facing = atan2(k.pos.x - foes[i].pos.x, k.pos.z - foes[i].pos.z)
		"blink":
			# the puck on his stick, a Barbarian closing in front: he blinks past on the right
			m.give_puck(k)
			foes[0].pos = k.pos + Vector3(0.0, 0.0, 2.0)
			foes[0].facing = PI
			(intents[k.id] as Intent).move = Vector3(-0.5, 0.0, 1.0).normalized()
		"chord":
			# two teammates skating with him, one 3 m off, one 7 m (in the chord's reach, not his plain song's)
			var mates := m.team_skaters(0)
			mates[0].pos = k.pos + Vector3(3.0, 0.0, 0.5)
			mates[2].pos = k.pos + Vector3(-7.0, 0.0, 1.0)
			for t in [mates[0], mates[2]]:
				t.vel = Vector3(0.0, 0.0, 5.0)
				t.facing = 0.0
	(intents[k.id] as Intent).ability = true
	(intents[k.id] as Intent).target = k.pos + Vector3(0.0, 0.0, 3.0)
	return k.id


## Each tick after the stage: what the class keeps doing (ward: the Ranger shoots at the ward once it is up).
var _kit_t := 0.0


func _kit_hold(m: Match, moment: String, intents: Array, who: int) -> void:
	var k: Skater = m.skaters[who]
	if moment == "fireshot" and k.has_puck and k.fire_armed and k.state_t >= 0.0:
		_kit_t += DT
		if _kit_t >= FIRE_SHOOT:
			m.release(k, Rink.target_goal(0) + Vector3(0.6, 0.25, 0.0), 22.0, true)
	elif moment == "fireshot":
		_kit_t += DT
	if moment == "trail":   # a long curve to his left at speed
		(intents[k.id] as Intent).move = Vector3(0.55, 0.0, 1.0).normalized().rotated(Vector3.UP, -_kit_t * 0.9)
		_kit_t += DT
	if moment == "ward":
		var r: Skater = m.team_skaters(1)[1]
		if r.has_puck and m.skaters[who].ward_t > 0.0 and m.skaters[who].ward_t < Bulwark.WARD_TIME - 0.15:
			m.release(r, m.skaters[who].pos + Vector3(0.0, 0.7, 0.0), 22.0, true)


## #476: the blizzard from where a person playing him sees it (behind and above), which its baked snow faces.
func _storm_cam(s: Skater) -> Vector3:
	return s.pos - s.forward() * 4.6 + Vector3(0.0, 3.0, 0.0)


## #439: where the Dragon-Knight's fire is seen from close up (its baked quads face it), and what it looks at.
func _fire_cam(moment: String, k: Skater, puck: Vector3) -> Vector3:
	match moment:
		"fireshot":
			return Vector3(puck.x, 0.0, puck.z) - k.right() * 4.0 - k.forward() * 2.0 + Vector3(0.0, maxf(puck.y, 0.3) + 0.8, 0.0)
		"trail":
			return k.pos - k.forward() * 5.5 - k.right() * 3.5 + Vector3(0.0, 3.2, 0.0)
	return k.pos + k.forward() * 2.2 - k.right() * 4.6 + Vector3(0.0, 1.9, 0.0)


func _fire_look(moment: String, k: Skater, puck: Vector3) -> Vector3:
	match moment:
		"fireshot":
			return puck - k.forward() * 1.6
		"trail":
			return k.pos - k.forward() * 1.5 + Vector3(0.0, 0.4, 0.0)
	return k.pos + k.forward() * 1.9 + Vector3(0.0, 0.9, 0.0)


func _flag(name: String, default: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + name + "="):
			return a.get_slice("=", 1)
	return default


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 and not args[0].begins_with("--") else "user://match_shots"
	var moment := _flag("moment", "carry")
	var min_t := float(_flag("min", "3" if moment in ["burst", "pin", "stick", "cut", "roam"] else ("15" if moment == "tracks" else "6")))
	var max_t := float(_flag("max", "180" if moment == "swing" else "90"))
	var after := float(_flag("after", {"swing": "0.3", "burst": "0.25", "pin": "0.5", "stick": "0.1", "cut": "1.2",
			"roam": "0.0", "goalie": "0.2", "freeze": "0.5", "attract": "0.15", "roots": "0.35",
			"thorns": "0.1", "tracks": "0.3", "penguin": "0.15", "guided": "0.3", "shield": "0.35", "mirrors": "0.1" if "--pop" in OS.get_cmdline_user_args() else "0.6", "smoke": "0.7", "flurry": "0.2", "wrap": "0.2", "conc": "0.3", "hattrick": "1.9", "goalcam": "1.0", "ending": "1.6"}.get(moment, "0.12")))
	var hands := {}
	var hand := _flag("hand", "")
	if hand != "":
		for i in 3:
			hands[i] = -1.0 if hand == "left" else 1.0
	# arrow (#115): the Ranger in team 0's middle place looses an arrow at a team 1 skater 12 m ahead, by --tier
	# (explode: the light one, down: the medium, stumble: the heavy); --at=draw (mid-draw), flight (the arrow on its
	# way) or hit (--after s past the hit); --faction=greenskins puts the orc huntress on team 0. Camera arrow.json.
	var tier := _flag("tier", "explode")
	var at_what := _flag("at", "hit")
	var fac0 := _flag("faction", "realm")
	# smite (#123): the Paladin in team 0's first place smites the three of team 1 brought round him (the light 2 m to
	# his right, the medium 2.8 m to his left, the heavy 3.4 m ahead: all three between the kill ring and the crack's
	# edge, #155, so knocked away); --tier=kill puts the light 1 m in front of the strike point instead (its head comes
	# off); --after s past the strike (0.12: the pillar up, the crack spreading); --faction=greenskins puts the orc
	# berserker on team 0. The player camera is behind him;
	# smite.json from the side, smite_top.json from above.
	# freeze (#159): the Sorcerer in team 0's first place freezes the puck team 1's medium carries at her from 3 m ahead;
	# --after s past the freeze (0.5: the ice up, the carrier past it). attract (#126): a loose puck set 2.4 m off
	# her blade, ahead and to her stick side; --after s into her pull (0.15: the ribbon out, the puck on its way). The player camera
	# is behind her; freeze.json and attract.json closer, from her stick side. --faction=greenskins: the goblin.
	# blast (#160): the barbarian in team 0's first place charges his shot (Y with the puck) and shoots it straight up
	# the ice through a team 1 skater 6 m ahead, by --tier (explode: the light one, down: the heavy); --at=charge (his
	# blade glowing, 0.3 s after Y) or hit (--after s past the blast). blast.json from the side.
	# roots (#141, #156): the Druid in team 0's middle place casts his line of roots straight ahead; team 1's --tier
	# skater (light, medium, heavy) 9 m out on the line and another 5 m out are held, a third 2.6 m beside the line at
	# 7 m (on -x, away from the cameras) is not; --after s past the burst (0.35: the line's vines up, the held skaters' feet wrapped). thorns: the Druid
	# carries the puck and team 1's Barbarian stick checks it loose; --after s past the thorns. The player camera behind
	# him; roots.json the --tier skater's feet close up, roots_wide.json the whole line from the side, roots_top.json
	# from above and behind him; thorns.json close up from the side.
	# guided (#175): the Cleric in team 0's last place, the puck on her stick 11 m out and 3 m to the side of team 1's
	# net, shoots it guided at the far top corner; --after s past the release (0.3: the trail curving in). The player
	# camera behind her; guided.json side on from above the slot, guided_net.json behind her at the net. shield: she
	# shields team 0's Barbarian 6 m ahead of her, a team 1 skater closing on him; --after s past the cast (0.35: the
	# beam fading, the bubble up); shield.json side on.
	# mirrors (#163): the Sorcerer in team 0's first place carries the puck up the ice at 6 m/s at team 1's Ranger 9 m
	# ahead and puts up her mirrors, the stick --spot=left|middle|right (left: she takes the left spot); --after s past
	# the cast (0.6: the three spread out and skating). --pop: team 1's Ranger body checks the copy on her right (the
	# left one when she took the right) as they reach it; --after s past the pop (0.1: the shimmer). The player camera
	# behind her; mirrors.json from ahead (the three facing the camera, the net behind it), mirrors_top.json from above
	# behind, mirrors_pop.json the popped one close up. --faction=greenskins: the goblin.
	var mir_spot: int = {"left": -1, "middle": 0, "right": 1}.get(_flag("spot", "left"), -1)
	var mir_pop := "--pop" in args
	var wrap_at := 0.0     # wrap (#283): s since his reach round the post started, and since Y
	var wrap_go := 0.0
	# smoke (#174): the Rogue in team 0's middle place throws a smoke bomb 9 m ahead, onto a loose puck team 1's medium
	# skates in after; --after s past the burst (0.7: the cloud full, the puck in it not drawn). The player camera
	# behind him; smoke.json from the side, the cloud and him in the picture.
	var mid_role: String = {"arrow": "ranger", "rocket": "ranger", "roots": "druid", "thorns": "druid", "penguin": "druid",
			"smoke": "rogue", "flurry": "monk", "wrap": "rogue", "tips": "monk"}.get(moment, KIT_MOMENTS.get(moment, "ranger"))
	var last_role := "cleric" if moment in ["guided", "shield"] else "rogue"
	var m := Match.new([["paladin" if moment == "smite" else ("sorcerer" if moment in ["freeze", "attract", "mirrors"] else "heavy"), mid_role, last_role],
			[{"roots": "druid", "shield": "cleric"}.get(_flag("spell", "freeze"), "sorcerer"), "ranger", "rogue"] if moment == "conc" else Match.USUAL],
			[fac0, "greenskins" if fac0 == "realm" else "realm"], {6: 0} if moment == "goalie" else {}, int(_flag("seed", "3")), hands)
	Skins.dress(m, {})   # #361: every skater in its default skin, as a bot in a match
	var world := Node3D.new()
	world.name = "World"
	get_root().add_child(world)
	var tavern := _flag("arena", "castle") == "tavern"
	var elven := _flag("arena", "castle") == "elven"
	# (the exporter draws the first skinned character in a wrong pose, below: a patron or a fan would be first here)
	var spare_path := ElvenView.ELV + "patrons/elf_m.glb" if elven else TavernView.TAV + "patrons/human_m.glb"
	var spare_fan := (load(spare_path) as PackedScene).instantiate() as Node3D
	spare_fan.position = Vector3(0, -200, 0)
	world.add_child(spare_fan)
	var rink: RinkView = TavernView.new() if tavern else (ElvenView.new() if elven else RinkView.new())
	world.add_child(rink)
	rink.build()
	# (the exporter draws the first skinned character of a scene in a wrong pose: a throwaway one goes first, far off)
	var spare := SkaterView.new()
	world.add_child(spare)
	spare.setup("realm_medium", 0, Color.WHITE)
	var ss := Skater.new()
	ss.pos = Vector3(0, -200, 0)
	spare.sync(ss, DT)
	var views: Array[SkaterView] = []
	for s in m.skaters:
		var v := SkaterView.new()
		v.name = "Skater%d" % s.id
		world.add_child(v)
		v.setup(s.drawn_skin(), s.team, RinkView.team_color(s.team))
		views.append(v)
	var tracks := SkateTracks.new()   # #184
	world.add_child(tracks)
	var hats := HatShower.new()       # #300
	world.add_child(hats)
	hats.setup(3 if elven else (2 if tavern else 1))
	var pv := PuckView.new()
	pv.name = "Puck"
	world.add_child(pv)
	var cam := PlayerCam.new()
	cam.name = "Cam"
	world.add_child(cam)
	cam.fit_aspect(16.0 / 9.0)
	var who := 0
	var victim := -1
	var shot_at := -1.0
	var t := 0.0
	var found := false
	var staged := false
	var staged_at := 0.0
	var arcs: ShotArc = null
	var rp: Replay = null
	var replay_cam := []
	var box_pop := -9          # mirrors --pop (#163): the spot of the copy that popped
	var gc: GoalCam = null
	var goal_cam := []
	var went_in := []          # #485: --big: [the team, the puck, its way] as it went in
	var lost_cam := []
	if moment == "goalcam":
		gc = GoalCam.new()
		world.add_child(gc)
	if moment == "replay":
		rp = Replay.new()
		world.add_child(rp)
		var props: Array[String] = []
		for prop in Skater.new().get_property_list():
			if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				props.append(String(prop.name))
		rp.setup(props)
	if moment == "goalie":
		who = 6
		cam.goalie_team = 0   # #103: the goalie camera
		cam.reset_behind(m.skaters[who])
	if moment == "drill":
		who = 1
		var d := ShotDrill.new(who, true, maxi(ShotDrill.spot_of(_flag("spot", "between the dots")), 0))
		d.begin(m)
		for s in m.skaters:
			if s.id != who and not s.is_goalie():
				s.pos = Vector3(-9.0 + 4.0 * s.id, 0.0, -Rink.GOAL_Z - 1.0)   # at the far end, out of the picture
				views[s.id].visible = false
		arcs = ShotArc.new()
		arcs.name = "ShotArc"
		world.add_child(arcs)
		cam.reset_behind(m.skaters[who], true)
		var shots := [[Vector3(0.55, 0.05, Rink.GOAL_Z), 30.0], [Vector3(-0.75, 1.0, Rink.GOAL_Z), 26.0],
				[Vector3(0.2, 1.9, Rink.GOAL_Z), 24.0]]
		for k in shots.size():
			var resets := d.reset_count
			for tick in 30:   # a moment on the spot first
				_drill_tick(m, d, views, pv, cam, arcs)
			m.events.clear()
			m.release(m.skaters[who], shots[k][0], shots[k][1], true)
			d.after_step(m, 0.0)
			for tick in 300:
				_drill_tick(m, d, views, pv, cam, arcs)
				if d.state == ShotDrill.State.OVER and k == shots.size() - 1:
					break
				if d.reset_count != resets:
					break
			print("DRILL shot %d: %s, %d points, top %.2f m" % [k + 1, d.result, d.arc.size(), _top(d.arc)])
		found = true
		t = max_t
	if moment in ["tips", "passing", "onetimers"]:
		# #199: practice's skill drills, the person in team 0's middle place (the Monk for tips): its second rep, the
		# point shot on its way to his blade (tips), the pass on its way to the target (passing) or the feed on its way
		# across (onetimers). The player camera behind the person; <moment>_top.json from above the drill.
		who = 1
		m.practice = true
		var sd := SkillDrill.new(["tips", "passing", "onetimers"].find(moment), who)
		sd.begin(m)
		for s in m.skaters:
			if not s.is_goalie() and s.id != who and not sd.is_dummy(s.id):
				s.pos = Vector3(-9.0 + 4.0 * s.id, 0.0, -Rink.GOAL_Z - 1.0)   # at the far end, out of the picture
				views[s.id].visible = false
		cam.reset_behind(m.skaters[who])
		for tick in 60 * 20:
			var its: Array = []
			for s in m.skaters:
				its.append(Intent.new())
			var me: Skater = m.skaters[who]
			var it: Intent = its[who]
			var g := Rink.own_goal(1) + Vector3(-0.9, 0.4, 0.0)
			it.aim_from = me.pos - me.forward() * 4.0 + Vector3(0.0, 2.6, 0.0)
			it.aim = (g - it.aim_from).normalized()
			if moment == "onetimers":
				it.shoot = true   # (#375: LT held, it goes as it comes)
			if moment == "passing" and me.has_puck and sd.target >= 0 and sd.state == SkillDrill.State.FLY:
				var to := m.skaters[sd.target].blade() - m.blade_spot(me)
				me.facing = atan2(to.x, to.z)
				it.pass_held = tick % 40 < 4
			sd.before_step(m, its)
			m.step(its, DT)
			sd.after_step(m, DT)
			for i in m.skaters.size():
				views[i].sync(m.skaters[i], DT)
			pv.sync(m.puck, DT)
			cam.set_look(PlayerCam.yaw_for_team(me.team), 0.02)
			cam.set_hand(me.stick_side)
			cam.follow(me.pos, me.vel, DT)
			var flying := m.puck.holder < 0 and sd.state == SkillDrill.State.FLY
			if sd.reps >= 2 and flying and (moment != "passing" or sd.t > 0.25) \
					and (moment == "passing" or m.puck.pos.distance_to(me.blade()) < 5.0):
				break
		var spots := []
		for id in sd.ids:
			spots.append("%d (%.1f, %.1f)" % [id, m.skaters[id].pos.x, m.skaters[id].pos.z])
		print("SKILL %s: rep %d, %s; person (%.1f, %.1f); dummies %s; target %d; puck (%.1f, %.2f, %.1f)" % [moment,
				sd.reps, sd.text(), m.skaters[who].pos.x, m.skaters[who].pos.z, ", ".join(spots), sd.target, m.puck.pos.x,
				m.puck.pos.y, m.puck.pos.z])
		found = true
		t = max_t
	while t < max_t:
		var intents: Array = []
		for s in m.skaters:
			intents.append(Bot.think(m, s.id))
		if moment == "arrow":
			if not staged and t >= min_t and m.phase == Match.Phase.PLAY:
				staged = true
				var ra: Skater = m.team_skaters(0)[1]
				var tg: Skater = m.team_skaters(1)[{"explode": 2, "down": 1, "stumble": 0}.get(tier, 2)]
				for o in m.skaters:
					o.has_puck = false
					if not o.is_goalie():
						o.pos = Vector3(-9.0 + 3.0 * (o.id % 3), 0.0, -14.0 - 2.0 * (o.id / 3))
						o.vel = Vector3.ZERO
						o.state = Skater.State.SKATE
				m.puck.holder = -1
				m.puck.pos = Vector3(8.0, Rink.PUCK_H * 0.5, -8.0)
				m.puck.vel = Vector3.ZERO
				ra.pos = Vector3(-3.0, 0.0, -4.0)
				ra.facing = 0.0
				ra.ability_cd = 0.0
				tg.pos = ra.pos + Vector3(0.6, 0.0, 12.0)
				tg.facing = PI
				who = ra.id
				victim = tg.id
				var ia: Intent = intents[ra.id]
				ia.clear()
				ia.ability = true
				ia.target = tg.pos + Vector3(0.0, Match.body_h(tg) * 0.55, 0.0)
				var it_t: Intent = intents[tg.id]
				it_t.clear()
			elif staged:
				var ra2: Skater = m.skaters[who]
				(intents[who] as Intent).clear()
				(intents[victim] as Intent).clear()
				if shot_at < 0.0:
					for e in m.events:
						if (at_what == "hit" and e.kind == "arrow_hit") or (at_what == "flight" and e.kind == "arrow"):
							shot_at = t
					if at_what == "draw" and ra2.state == Skater.State.BOW and ra2.state_t >= Match.BOW_LOOSE - 0.06:
						found = true
						break
				elif t - shot_at >= (after if at_what == "hit" else 0.1):
					found = true
					break
		if moment == "smite":
			if not staged and t >= min_t and m.phase == Match.Phase.PLAY:
				staged = true
				var pa: Skater = m.team_skaters(0)[0]
				for o in m.skaters:
					o.has_puck = false
					if not o.is_goalie():
						o.pos = Vector3(-9.0 + 3.0 * (o.id % 3), 0.0, -14.0 - 2.0 * (o.id / 3))
						o.vel = Vector3.ZERO
						o.state = Skater.State.SKATE
				m.puck.holder = -1
				m.puck.pos = Vector3(8.0, Rink.PUCK_H * 0.5, -8.0)
				m.puck.vel = Vector3.ZERO
				pa.pos = Vector3(-2.0, 0.0, 2.0)
				pa.facing = 0.0
				pa.ability_cd = 0.0
				var rows := [[2, Vector3(-2.0, 0.0, 0.6) if tier != "kill" else Vector3(0.5, 0.0, 2.1)],
						[1, Vector3(2.8, 0.0, 0.4)], [0, Vector3(0.3, 0.0, 3.4)]]
				for r in rows:
					var o2: Skater = m.team_skaters(1)[int(r[0])]
					o2.pos = pa.pos + (r[1] as Vector3)
					o2.facing = atan2(pa.pos.x - o2.pos.x, pa.pos.z - o2.pos.z)
				who = pa.id
				victim = m.team_skaters(1)[1].id
				var ip: Intent = intents[pa.id]
				ip.clear()
				ip.ability = true
				for o3 in m.team_skaters(1):
					(intents[o3.id] as Intent).clear()
				cam.reset_behind(pa)
			elif staged:
				var pa2: Skater = m.skaters[who]
				for o4 in m.skaters:
					if not o4.is_goalie():
						(intents[o4.id] as Intent).clear()
				if shot_at < 0.0:
					for e in m.events:
						if e.kind == "smite_strike":
							shot_at = t
				elif t - shot_at >= after:
					found = true
					break
				cam.set_look(pa2.facing, PlayerCam.PITCH_START)
				cam.follow(pa2.pos, Vector3.ZERO, DT)
		if moment == "mirrors":
			if not staged and t >= min_t and m.phase == Match.Phase.PLAY:
				staged = true
				var sm: Skater = m.team_skaters(0)[0]
				for o in m.skaters:
					o.has_puck = false
					if not o.is_goalie():
						o.pos = Vector3(-9.0 + 3.0 * (o.id % 3), 0.0, -14.0 - 2.0 * (o.id / 3))
						o.vel = Vector3.ZERO
						o.state = Skater.State.SKATE
				sm.pos = Vector3(-2.0, 0.0, 2.0)
				sm.facing = 0.0
				sm.vel = Vector3(0.0, 0.0, 6.0)
				sm.ability_cd = 0.0
				m.give_puck(sm)
				m.puck.pos = m.blade_spot(sm)
				var dm: Skater = m.team_skaters(1)[1]
				dm.pos = sm.pos + Vector3(0.5, 0.0, 9.0)
				dm.facing = PI
				who = sm.id
				for o3 in m.skaters:
					if not o3.is_goalie():
						(intents[o3.id] as Intent).clear()
				var itm := intents[sm.id] as Intent
				itm.ability = true
				itm.move = sm.right() * float(mir_spot) if mir_spot != 0 else Vector3(0.0, 0.0, 1.0)
				cam.reset_behind(sm)
			elif staged:
				var sm2: Skater = m.skaters[who]
				var dm2: Skater = m.team_skaters(1)[1]
				for o4 in m.skaters:
					if not o4.is_goalie():
						(intents[o4.id] as Intent).clear()
				(intents[sm2.id] as Intent).move = Vector3(0.0, 0.0, 1.0)
				var tgt := 1 if sm2.mirror_spot != 1 else -1
				if mir_pop and victim < 0 and sm2.mirror_t >= 0.25 and Mirrors.live(sm2, tgt):
					# the Ranger comes at the copy from ahead, and checks it as they meet
					var at_m := Mirrors.spot_pos(sm2, tgt)
					if dm2.state != Skater.State.CHECK:
						dm2.pos = at_m + Vector3(0.0, 0.0, 1.7)
						dm2.facing = PI
						dm2.vel = Vector3(0.0, 0.0, -3.0)
						dm2.cooldown = 0.0
						(intents[dm2.id] as Intent).body = true
						(intents[dm2.id] as Intent).move = Vector3(0.0, 0.0, -1.0)
				if shot_at < 0.0:
					for e in m.events:
						if e.kind == "mirrors" and not mir_pop:
							shot_at = t
						if e.kind == "mirror_pop" and mir_pop:
							shot_at = t
							victim = -1
							box_pop = int(e.spot)
				elif t - shot_at >= after:
					found = true
					break
				cam.set_look(sm2.facing, PlayerCam.PITCH_START)
				cam.follow(sm2.pos, sm2.vel, DT)
		if moment in ["freeze", "attract"]:
			if not staged and t >= min_t and m.phase == Match.Phase.PLAY:
				staged = true
				var sc: Skater = m.team_skaters(0)[0]
				for o in m.skaters:
					o.has_puck = false
					if not o.is_goalie():
						o.pos = Vector3(-9.0 + 3.0 * (o.id % 3), 0.0, -14.0 - 2.0 * (o.id / 3))
						o.vel = Vector3.ZERO
						o.state = Skater.State.SKATE
				sc.pos = Vector3(-2.0, 0.0, 2.0)
				sc.facing = 0.0
				sc.ability_cd = 0.0
				sc.no_pick = 0.0
				m.puck.holder = -1
				m.puck.vel = Vector3.ZERO
				if moment == "freeze":
					var md: Skater = m.team_skaters(1)[1]
					md.pos = sc.pos + Vector3(0.4, 0.0, 3.0)
					md.facing = PI
					md.vel = Vector3(0.0, 0.0, -5.0)
					m.give_puck(md)
					m.puck.pos = m.blade_spot(md)
					(intents[sc.id] as Intent).clear()
					(intents[sc.id] as Intent).ability = true
				else:
					m.puck.pos = sc.blade() + sc.forward() * 1.7 + sc.right() * sc.stick_side * 1.7
					m.puck.pos.y = Rink.PUCK_H * 0.5
				who = sc.id
				for o3 in m.skaters:
					if not o3.is_goalie() and o3.id != sc.id:
						(intents[o3.id] as Intent).clear()
				cam.reset_behind(sc)
			elif staged:
				var sc2: Skater = m.skaters[who]
				for o4 in m.skaters:
					if not o4.is_goalie():
						(intents[o4.id] as Intent).clear()
				if moment == "freeze":
					if shot_at < 0.0:
						for e in m.events:
							if e.kind == "freeze":
								shot_at = t
					elif t - shot_at >= after:
						found = true
						break
				elif sc2.pull_t >= after:
					found = true
					break
				cam.set_look(sc2.facing, PlayerCam.PITCH_START)
				cam.follow(sc2.pos, Vector3.ZERO, DT)
		if moment == "blast":
			if not staged and t >= min_t and m.phase == Match.Phase.PLAY:
				staged = true
				var ba: Skater = m.team_skaters(0)[0]
				for o in m.skaters:
					o.has_puck = false
					if not o.is_goalie():
						o.pos = Vector3(-9.0 + 3.0 * (o.id % 3), 0.0, -14.0 - 2.0 * (o.id / 3))
						o.vel = Vector3.ZERO
						o.state = Skater.State.SKATE
				ba.pos = Vector3(-2.0, 0.0, 2.0)
				ba.facing = 0.0
				ba.ability_cd = 0.0
				m.give_puck(ba)
				m.puck.pos = m.blade_spot(ba)
				var tg3: Skater = m.team_skaters(1)[0 if tier == "down" else 2]
				tg3.pos = ba.pos + Vector3(0.0, 0.0, 6.0)
				tg3.facing = PI
				who = ba.id
				victim = tg3.id
				for o3 in m.skaters:
					if not o3.is_goalie():
						(intents[o3.id] as Intent).clear()
				(intents[ba.id] as Intent).ability = true
				cam.reset_behind(ba)
			elif staged:
				var ba2: Skater = m.skaters[who]
				for o4 in m.skaters:
					if not o4.is_goalie():
						(intents[o4.id] as Intent).clear()
				if at_what == "charge":
					if ba2.blast and m.phase_t > 0.0 and shot_at < 0.0:
						shot_at = t
					elif shot_at >= 0.0 and t - shot_at >= 0.3:
						found = true
						break
				elif ba2.blast and ba2.has_puck:
					m.release(ba2, Vector3(ba2.pos.x, 0.0, Rink.GOAL_Z), 30.0, true)
				elif shot_at < 0.0:
					for e in m.events:
						if e.kind == "blast_hit":
							shot_at = t
				elif t - shot_at >= after:
					found = true
					break
				cam.set_look(ba2.facing, PlayerCam.PITCH_START)
				cam.follow(ba2.pos, Vector3.ZERO, DT)
		if moment in ["roots", "thorns", "penguin"]:
			if not staged and t >= min_t and m.phase == Match.Phase.PLAY:
				staged = true
				var dr: Skater = m.team_skaters(0)[1]
				var tg2: Skater = m.team_skaters(1)[{"light": 2, "medium": 1, "heavy": 0}.get(_flag("tier", "medium"), 1)
						if moment == "roots" else 0]
				for o in m.skaters:
					o.has_puck = false
					if not o.is_goalie():
						o.pos = Vector3(-9.0 + 3.0 * (o.id % 3), 0.0, -14.0 - 2.0 * (o.id / 3))
						o.vel = Vector3.ZERO
						o.state = Skater.State.SKATE
				m.puck.holder = -1
				m.puck.pos = Vector3(8.0, Rink.PUCK_H * 0.5, -8.0)
				m.puck.vel = Vector3.ZERO
				dr.pos = Vector3(-3.0, 0.0, -4.0)
				dr.facing = 0.0
				dr.ability_cd = 0.0
				who = dr.id
				victim = tg2.id
				for o3 in m.skaters:
					if not o3.is_goalie():
						(intents[o3.id] as Intent).clear()
				if moment == "penguin":
					victim = -1
					m.give_puck(dr)
					dr.vel = Vector3(0.0, 0.0, 6.0)
					var ip: Intent = intents[dr.id]
					ip.ability = true
				elif moment == "roots":
					tg2.pos = dr.pos + Vector3(0.6, 0.0, 9.0)
					tg2.facing = PI
					tg2.vel = Vector3(0.0, 0.0, -4.0)
					var others: Array = m.team_skaters(1).filter(func(o5): return o5 != tg2)
					(others[0] as Skater).pos = dr.pos + Vector3(-0.5, 0.0, 5.0)     # on the line too: held
					(others[0] as Skater).facing = PI
					(others[0] as Skater).vel = Vector3(0.0, 0.0, -3.0)
					(others[1] as Skater).pos = dr.pos + Vector3(-2.6, 0.0, 7.0)     # beside it (away from the cameras): free
					(others[1] as Skater).facing = PI
					var ir: Intent = intents[dr.id]
					ir.ability = true
					ir.target = dr.pos + Vector3(0.0, 0.0, 10.0)
				else:
					m.give_puck(dr)
					var pk := m.blade_spot(dr)
					var rt := dr.right() * dr.stick_side
					tg2.pos = Vector3(pk.x, 0.0, pk.z) + rt * 1.2
					tg2.facing = atan2(-rt.x, -rt.z)
					tg2.poke_cd = 0.0
					var ic: Intent = intents[tg2.id]
					ic.check = true
					ic.move = Bot._stick_at(tg2, pk)
				cam.reset_behind(dr)
			elif staged:
				var dr2: Skater = m.skaters[who]
				for o4 in m.skaters:
					if not o4.is_goalie():
						(intents[o4.id] as Intent).clear()
				if moment == "penguin":
					(intents[dr2.id] as Intent).move = Vector3(0.0, 0.0, 1.0)   # he skates on up the ice
				if shot_at < 0.0:
					for e in m.events:
						if e.kind == moment:
							shot_at = t
				elif t - shot_at >= after:
					found = true
					break
				cam.set_look(dr2.facing, PlayerCam.PITCH_START)
				cam.follow(dr2.pos, Vector3.ZERO, DT)
		if moment == "smoke":
			if not staged and t >= min_t and m.phase == Match.Phase.PLAY:
				staged = true
				var rg: Skater = m.team_skaters(0)[1]
				var md2: Skater = m.team_skaters(1)[1]
				for o in m.skaters:
					o.has_puck = false
					if not o.is_goalie():
						o.pos = Vector3(-9.0 + 3.0 * (o.id % 3), 0.0, -14.0 - 2.0 * (o.id / 3))
						o.vel = Vector3.ZERO
						o.state = Skater.State.SKATE
				rg.pos = Vector3(-2.0, 0.0, -2.0)
				rg.facing = 0.0
				rg.ability_cd = 0.0
				m.puck.holder = -1
				m.puck.pos = rg.pos + Vector3(0.4, Rink.PUCK_H * 0.5, 9.0)
				m.puck.vel = Vector3.ZERO
				md2.pos = rg.pos + Vector3(2.6, 0.0, 12.5)
				md2.facing = PI + 0.5
				md2.vel = Vector3(-1.2, 0.0, -2.0)
				who = rg.id
				victim = md2.id
				for o3 in m.skaters:
					if not o3.is_goalie():
						(intents[o3.id] as Intent).clear()
				var isk: Intent = intents[rg.id]
				isk.ability = true
				isk.target = Vector3(m.puck.pos.x, 0.0, m.puck.pos.z)
				cam.reset_behind(rg)
			elif staged:
				var rg2: Skater = m.skaters[who]
				for o4 in m.skaters:
					if not o4.is_goalie():
						(intents[o4.id] as Intent).clear()
				if shot_at < 0.0:
					for e in m.events:
						if e.kind == "smoke":
							shot_at = t
				elif t - shot_at >= after:
					found = true
					break
				cam.set_look(rg2.facing, PlayerCam.PITCH_START)
				cam.follow(rg2.pos, Vector3.ZERO, DT)
		if moment in ["guided", "shield"]:
			if not staged and t >= min_t and m.phase == Match.Phase.PLAY:
				staged = true
				var cl: Skater = m.team_skaters(0)[2]
				for o in m.skaters:
					o.has_puck = false
					if not o.is_goalie():
						o.pos = Vector3(-9.0 + 3.0 * (o.id % 3), 0.0, -14.0 - 2.0 * (o.id / 3)) * Vector3(1, 1, signf(Rink.target_goal(0).z) * -1.0)
						o.vel = Vector3.ZERO
						o.state = Skater.State.SKATE
				m.puck.holder = -1
				m.puck.vel = Vector3.ZERO
				var goal := Rink.target_goal(0)
				var outw := Vector3(0.0, 0.0, -signf(goal.z))   # from the net toward the middle of the rink
				cl.ability_cd = 0.0
				who = cl.id
				for o3 in m.skaters:
					if not o3.is_goalie():
						(intents[o3.id] as Intent).clear()
				var ic2: Intent = intents[cl.id]
				ic2.ability = true
				if moment == "guided":
					cl.pos = goal + outw * 11.0 + Vector3(3.0, 0.0, 0.0)
					cl.facing = atan2(goal.x - cl.pos.x, goal.z - cl.pos.z)
					m.give_puck(cl)
					m.puck.pos = m.blade_spot(cl)
					ic2.target = goal + Vector3(-Rink.NET_W * 0.5, Rink.NET_H, 0.0)   # the far top corner
				else:
					var br: Skater = m.team_skaters(0)[0]
					cl.pos = Vector3(-2.0, 0.0, 0.0)
					cl.facing = atan2(outw.x * -1.0, -outw.z)
					br.pos = cl.pos - outw * 6.0
					br.facing = cl.facing
					m.give_puck(br)
					m.puck.pos = m.blade_spot(br)
					var op: Skater = m.team_skaters(1)[1]
					op.pos = br.pos - outw * 2.2 + Vector3(1.2, 0.0, 0.0)
					op.facing = atan2(br.pos.x - op.pos.x, br.pos.z - op.pos.z)
					victim = br.id
				cam.reset_behind(cl)
			elif staged:
				var cl2: Skater = m.skaters[who]
				for o4 in m.skaters:
					if not o4.is_goalie():
						(intents[o4.id] as Intent).clear()
				if shot_at < 0.0:
					for e in m.events:
						if e.kind == moment:
							shot_at = t
				elif t - shot_at >= after:
					found = true
					break
				cam.set_look(cl2.facing, PlayerCam.PITCH_START)
				cam.follow(cl2.pos, Vector3.ZERO, DT)
		if moment == "conc":
			var bb: Skater = m.team_skaters(0)[0]
			var cs: Skater = m.team_skaters(1)[0]
			for o in m.skaters:
				if not o.is_goalie():
					(intents[o.id] as Intent).clear()
			if not staged and t >= min_t and m.phase == Match.Phase.PLAY:
				staged = true
				staged_at = t
				for o in m.skaters:
					o.has_puck = false
					if not o.is_goalie():
						o.pos = Vector3(-9.0 + 3.0 * (o.id % 3), 0.0, -14.0 - 2.0 * (o.id / 3))
						o.vel = Vector3.ZERO
						o.state = Skater.State.SKATE
				bb.pos = Vector3(-2.0, 0.0, -2.6)
				bb.facing = 0.0
				cs.pos = Vector3(-1.4, 0.0, 2.6)
				cs.facing = PI * 0.5
				cs.ability_cd = 0.0
				m.puck.holder = -1
				m.puck.vel = Vector3.ZERO
				m.puck.pos = Vector3(1.0, Rink.PUCK_H * 0.5, 3.4)
				var sp := _flag("spell", "freeze")
				if sp == "roots":
					m.team_skaters(0)[1].pos = Vector3(2.4, 0.0, 2.6)
					m.team_skaters(0)[2].pos = Vector3(4.4, 0.0, 2.4)
				elif sp == "shield":
					m.team_skaters(1)[1].pos = Vector3(1.6, 0.0, 3.6)
				(intents[cs.id] as Intent).ability = true
				(intents[cs.id] as Intent).target = Vector3(8.0, 0.0, 2.6) if sp == "roots" else Vector3(1.6, 0.0, 3.6)
				who = bb.id
				victim = cs.id
				cam.reset_behind(bb)
			elif staged and shot_at < 0.0:
				var way := Vector3(cs.pos.x - bb.pos.x, 0.0, cs.pos.z - bb.pos.z)
				if t - staged_at > 0.4:
					(intents[bb.id] as Intent).move = way.normalized()
					if way.length() > 2.3:
						bb.vel = way.normalized() * 7.0      # (a run up)
					elif not bb.hit_any and bb.state == Skater.State.SKATE:
						(intents[bb.id] as Intent).body = true
				for e in m.events:
					if e.kind == "conc_end":
						shot_at = t
						print("CONC: %s ended, %s by %s" % [e.what, Skater.State.keys()[cs.state], bb.look])
			elif staged and t - shot_at >= after:
				found = true
				break
			if staged:
				cam.set_look(0.0, PlayerCam.PITCH_START)
				cam.follow(bb.pos, Vector3.ZERO, DT)
		if moment == "flurry":
			if not staged and t >= min_t and m.phase == Match.Phase.PLAY:
				staged = true
				var mk: Skater = m.team_skaters(0)[1]
				var cr: Skater = m.team_skaters(1)[1]
				for o in m.skaters:
					o.has_puck = false
					if not o.is_goalie():
						o.pos = Vector3(-9.0 + 3.0 * (o.id % 3), 0.0, -14.0 - 2.0 * (o.id / 3))
						o.vel = Vector3.ZERO
						o.state = Skater.State.SKATE
				mk.pos = Vector3(-2.0, 0.0, 2.0)
				mk.facing = 0.0
				mk.vel = Vector3(0.0, 0.0, 1.5)
				mk.ability_cd = 0.0
				cr.pos = mk.pos + Vector3(1.6, 0.0, 1.5)
				cr.facing = -PI * 0.5
				cr.vel = Vector3(-3.0, 0.0, 0.0)
				m.give_puck(cr)
				m.puck.pos = m.blade_spot(cr)
				who = mk.id
				victim = cr.id
				for o3 in m.skaters:
					if not o3.is_goalie():
						(intents[o3.id] as Intent).clear()
				(intents[mk.id] as Intent).ability = true
				cam.reset_behind(mk)
			elif staged:
				var mk2: Skater = m.skaters[who]
				for o4 in m.skaters:
					if not o4.is_goalie():
						(intents[o4.id] as Intent).clear()
				if mk2.state == Skater.State.FLURRY and mk2.state_t >= after:
					found = true
					break
				cam.set_look(mk2.facing, PlayerCam.PITCH_START)
				cam.follow(mk2.pos, Vector3.ZERO, DT)
		if KIT_MOMENTS.has(moment):   # #386 on: a December class's ability, staged (_kit_stage)
			if not staged and t >= min_t and m.phase == Match.Phase.PLAY:
				staged = true
				who = _kit_stage(m, moment, intents)
				shot_at = t
				cam.reset_behind(m.skaters[who])
			elif staged:
				for o5 in m.skaters:
					if not o5.is_goalie():
						(intents[o5.id] as Intent).clear()
				_kit_hold(m, moment, intents, who)
				if t - shot_at >= after:
					found = true
					break
				cam.set_look(m.skaters[who].facing, PlayerCam.PITCH_START)
				cam.follow(m.skaters[who].pos, Vector3.ZERO, DT)
		if moment == "wrap":
			if not staged and t >= min_t and m.phase == Match.Phase.PLAY:
				staged = true
				var wr: Skater = m.team_skaters(0)[1]
				var way_x := float(_flag("way", "1"))
				for o in m.skaters:
					o.has_puck = false
					if not o.is_goalie():
						o.pos = Vector3(-9.0 + 3.0 * (o.id % 3), 0.0, 2.0 - 2.0 * (o.id / 3))
						o.vel = Vector3.ZERO
						o.state = Skater.State.SKATE
				wr.pos = Rink.target_goal(0) + Vector3(float(_flag("from", "-2.5")) * way_x, 0.0, 2.2 * Rink.attack_sign(0))
				wr.facing = atan2(way_x, 0.0)
				wr.vel = Vector3(7.0 * way_x, 0.0, 0.0)
				wr.ability_cd = 0.0
				m.give_puck(wr)
				m.puck.pos = m.blade_spot(wr)
				who = wr.id
				for o3 in m.skaters:
					if not o3.is_goalie():
						(intents[o3.id] as Intent).clear()
				(intents[wr.id] as Intent).ability = true
				cam.reset_behind(wr)
			elif staged:
				var wr2: Skater = m.skaters[who]
				for o4 in m.skaters:
					if not o4.is_goalie():
						(intents[o4.id] as Intent).clear()
				wrap_at += DT if wr2.state == Skater.State.WRAP and wr2.wrap_t >= 0.0 else 0.0
				wrap_go += DT
				if (after >= 0.0 and wrap_at >= after) or (after < 0.0 and wrap_go >= -after) or wrap_go > 3.0:
					found = true
					break
				cam.set_look(wr2.facing, PlayerCam.PITCH_START)
				cam.follow(wr2.pos, Vector3.ZERO, DT)
		if moment in ["burst", "pin", "stick"] and not staged and t >= min_t and m.phase == Match.Phase.PLAY:
			staged = true
			var h: Skater = m.team_skaters(0)[1 if moment == "stick" else 0]
			var l: Skater = m.team_skaters(1)[2]
			var way := Vector3(0.0, 0.0, 1.0)
			h.pos = Vector3(-4.0, 0.0, 3.0)
			h.vel = Vector3(0.0, 0.0, 10.0)
			l.pos = h.pos + Vector3(0.0, 0.0, 1.6)
			l.vel = Vector3.ZERO
			l.facing = PI * 0.5
			if moment == "pin":
				way = Vector3(1.0, 0.0, 0.0)
				l.pos = Vector3(Rink.HALF_W - 1.0, 0.0, 3.0)
				l.vel = Vector3(0.0, 0.0, 3.0)
				l.facing = 0.0
				m.give_puck(l)
				h.pos = l.pos - way * 1.4
				h.vel = way * (Match.HIT_MEDIAN - Match.CHECK_LUNGE)
			if moment == "stick":
				h.vel = way * 2.0
				l.pos = h.pos + Vector3(-0.9, 0.0, 1.2)
				l.vel = Vector3(3.0, 0.0, 0.0)
				l.facing = PI * 0.5
				for o in m.skaters:
					o.has_puck = false
				m.give_puck(l)
				m.puck.pos = m.blade_spot(l)
			h.facing = atan2(way.x, way.z)
			h.poke_cd = 0.0
			h.cooldown = 0.0
			who = h.id
			for o in m.skaters:          # everyone else well clear, for a clean picture
				if o != h and o != l and not o.is_goalie():
					o.pos = Vector3(-9.0 + 3.0 * (o.id % 3), 0.0, -14.0 - 2.0 * (o.id / 3))
					o.vel = Vector3.ZERO
			var ih: Intent = intents[h.id]
			ih.clear()
			ih.move = way
			if moment == "stick":
				ih.check = true
				ih.move = Bot._stick_at(h, m.puck.pos + (l.vel - h.vel) * Bot.STICK_LEAD)
			else:
				ih.body = true
		if moment == "goalie":
			var gi := Intent.new()   # the person in goal: the camera's aim ray, sliding with the puck side to side
			gi.aim = cam.aim_dir()
			gi.aim_from = cam.aim_from()
			gi.move = Vector3(clampf((m.puck.pos.x * 0.35 - m.skaters[6].pos.x) * 2.0, -1.0, 1.0), 0.0, 0.0)
			intents[6] = gi
		if moment in ["cut", "roam"] and m.phase == Match.Phase.PLAY and t >= min_t:
			var gk := m.goalie(1)
			var goal := Rink.own_goal(1)
			if not staged:
				staged = true
				for o in m.skaters:
					o.has_puck = false
					o.vel = Vector3.ZERO
					if not o.is_goalie():   # everyone well up the ice, for a clean picture
						o.pos = Vector3(-9.0 + 4.5 * (o.id % 3), 0.0, -16.0 - 2.5 * (o.id / 3))
						o.set_state(Skater.State.SKATE)
				m.puck.holder = -1
				gk.pos = goal + Vector3(0.0, 0.0, -0.8)
				gk.vel = Vector3.ZERO
				if moment == "cut":
					var c: Skater = m.team_skaters(0)[1]
					c.pos = goal + Vector3(2.5, 0.0, -float(_flag("carrier", "9")))
					c.facing = atan2(goal.x - c.pos.x, goal.z - c.pos.z)
					m.give_puck(c)
					who = c.id
				else:
					var mate: Skater = m.team_skaters(1)[2]
					mate.pos = goal + Vector3(-9.0, 0.0, -16.0)
					m.puck.pos = goal + Vector3(1.0, Rink.PUCK_H * 0.5, -24.0)
					m.puck.vel = Vector3(0.3, 0.0, 8.5)
					m.puck.last_team = 0
					m.puck.shot_by = -1
					who = m.team_skaters(0)[1].id
				shot_at = t
			for it in intents:
				(it as Intent).clear()
			if moment == "roam" and m.goalie_roam[1] == 1 and gk.pos.distance_to(Vector3(m.puck.pos.x, 0.0, m.puck.pos.z)) < 2.0 \
					and victim < 0:
				victim = gk.id
				shot_at = t
		m.step(intents, DT)
		t += DT
		for e in m.events:       # #483: the crowd's moods, as Game feeds them
			rink.life.event(e, m, false)
		rink.life.watch(m, false)
		rink.life.advance(DT)
		SkaterView.puck_at = m.puck.pos   # (#126: the Sorcerer's ribbon ends on the puck)
		PuckView.smoke_hides = RogueFx.covers(m.skaters, m.puck.pos)   # (#174: in a Rogue's smoke it isn't drawn)
		for i in m.skaters.size():
			views[i].sync(m.skaters[i], DT)
		pv.sync(m.puck, DT)
		tracks.sync(m.skaters, DT, rp == null or not rp.active)
		if moment == "hattrick":
			hats.sync(DT)
			if shot_at < 0.0 and t >= min_t:
				for e in m.events:
					if e.kind == "goal" and int(e.who) >= 0 and int(e.who) < 3:
						shot_at = t
						who = int(e.who)
						if not "--kinds" in args:
							hats.start((m.puck.pos + m.skaters[who].pos) * 0.5, 300)
			if shot_at >= 0.0:
				if t - shot_at >= after:
					found = true
					print("HATS: %d in the air, %d on the ice, %.1f s after the goal" % [hats.flying(), hats.on_ice(), t - shot_at])
					break
			else:
				for q in m.team_skaters(0):
					if q.has_puck:
						who = q.id
				var net := Rink.target_goal(0)
				if t >= min_t and m.skaters[who].has_puck and m.skaters[who].pos.distance_to(net) < 11.0:   # (staged: in it goes)
					m.skaters[who].has_puck = false
					m.puck.holder = -1
					m.puck.pos = net + Vector3(0.6, m.puck.rest_y(), -Rink.attack_sign(0) * 0.05)
					m.puck.vel = Vector3(0.0, 0.0, Rink.attack_sign(0) * 8.0)
					m.puck.last_touch = who
					m.puck.last_team = 0
					m._last_by_team[0] = who
			var gw := Rink.target_goal(0) - m.skaters[who].pos
			cam.set_look(lerp_angle(cam.yaw, atan2(gw.x, gw.z), 1.0 - exp(-4.0 * DT)) if shot_at < 0.0 else cam.yaw, PlayerCam.PITCH_START)
			cam.set_hand(m.skaters[who].stick_side)
			cam.follow(m.skaters[who].pos, m.skaters[who].vel, DT)
			continue
		if rp != null:
			rp.record(m)
			if shot_at < 0.0 and t >= min_t:
				for e in m.events:
					if e.kind == "goal":
						shot_at = t
						rp.mark_goal(m.last_scorer, Replay.cheer_of(m))
						who = maxi(m.last_scorer, 0)
			if shot_at >= 0.0 and m.phase_t >= Replay.lead(rp.cheer) and rp.ready_to_start() and rp.recorded_all():
				replay_cam = _replay_to(rp, views, pv, float(_flag("at", "-0.15")))
				found = true
				break
			continue
		if gc != null:
			if shot_at < 0.0 and t >= min_t and m.phase == Match.Phase.GOAL and m.last_scorer >= 0:
				shot_at = t
				who = m.last_scorer
				went_in = [m.skaters[who].team, m.puck.pos, m.puck.vel]
				gc.begin(cam, m.skaters[who])
			elif shot_at >= 0.0:
				gc.follow(m.skaters[who], DT)
				if m.phase_t >= after:
					var hf := rad_to_deg(2.0 * atan(tan(deg_to_rad(gc.fov) * 0.5) * 16.0 / 9.0))
					goal_cam = [gc.global_position, gc.global_position - gc.global_basis.z * 10.0, hf]
					print("GOALCAM %.2f s into the goal, scorer %d at (%.1f, %.1f), camera (%.1f, %.1f, %.1f), %.1f m away"
							% [m.phase_t, who, m.skaters[who].pos.x, m.skaters[who].pos.z, gc.global_position.x,
							gc.global_position.y, gc.global_position.z, gc.global_position.distance_to(m.skaters[who].pos)])
					found = true
					break
			continue
		if moment == "ending":
			if t < min_t or m.phase != Match.Phase.PLAY:
				continue
			if m.score[0] == m.score[1]:
				m.score[0] += 1
			var props: Array[String] = []
			for prop in Skater.new().get_property_list():
				if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
					props.append(String(prop.name))
			var end := Ending.new()
			end.begin(m, props, {}, [0], {}, null)
			var lost := 3 if end.winner == 0 else 0
			var gcs := [GoalCam.new(), GoalCam.new()]
			gcs[0].begin(null, end.m.skaters[end.star()])
			gcs[1].begin(null, end.m.skaters[lost])
			for k in roundi(after * 60.0):
				end.tick(DT)
				for s in end.m.skaters:
					views[s.id].sync(s, DT)
				end.bow(views, end.m.skaters)
				gcs[0].follow(end.m.skaters[end.star()], DT)
				gcs[1].follow(end.m.skaters[lost], DT)
			pv.sync(end.m.puck, DT)
			for k in 2:
				var g: GoalCam = gcs[k]
				var shot := [g.position, g.position - g.basis.z * 10.0, rad_to_deg(2.0 * atan(tan(deg_to_rad(g.fov) * 0.5) * 16.0 / 9.0))]
				if k == 0:
					goal_cam = shot
				else:
					lost_cam = shot
				g.free()
			who = end.star()
			end.free()
			found = true
			break
		if moment == "smite":
			continue     # (#123: staged above; the camera stays behind the Paladin)
		if moment in ["wall", "attract", "roots", "thorns", "mirrors", "penguin", "guided", "shield", "smoke", "flurry", "wrap", "conc"] \
				or KIT_MOMENTS.has(moment):
			continue     # (#126, #141, #175, #174, #173: staged above; the camera stays behind the Sorcerer / the Druid / the Cleric / the Rogue / the Monk)
		if moment == "goalie":
			cam.follow(m.skaters[6].pos, m.skaters[6].vel, DT)
			if shot_at < 0.0 and t >= min_t:
				for e in m.events:
					if e.kind == "shot" and m.skaters[int(e.who)].team == 1:
						shot_at = t
			elif shot_at >= 0.0 and t - shot_at >= after:
				found = true
				break
			continue
		# who the camera follows: team 0's carrier, else team 0's skater nearest the puck (until the moment is chosen)
		if shot_at < 0.0:
			var best := 1e9
			for s in m.team_skaters(0):
				var d := s.pos.distance_to(m.puck.pos) - (100.0 if s.has_puck else 0.0)
				if d < best:
					best = d
					who = s.id
		var me: Skater = m.skaters[who]
		var to := Rink.target_goal(0) - me.pos
		var want := atan2(to.x, to.z)
		cam.set_look(lerp_angle(cam.yaw, want, 1.0 - exp(-4.0 * DT)), PlayerCam.PITCH_START)
		cam.set_hand(me.stick_side)
		cam.follow(me.pos, me.vel, DT)
		if moment == "tracks":
			if t < min_t:
				continue
			if shot_at < 0.0:
				for e in m.events:
					if e.kind == "stop" and m.skaters[int(e.who)].team == 0 and not m.skaters[int(e.who)].is_goalie():
						shot_at = t
						who = int(e.who)
			elif t - shot_at >= after:
				found = true
				break
			continue
		if moment == "faceoff":
			if m.phase == Match.Phase.FACEOFF and not m.faceoff_pos.is_zero_approx() and m.faceoff_t < 1.0:
				who = m.centre(0).id
				cam.reset_behind(m.skaters[who])
				cam.follow(m.skaters[who].pos, Vector3.ZERO, DT)
				found = true
				break
			continue
		if moment in ["burst", "pin", "stick"]:
			if shot_at < 0.0:
				for e in m.events:
					if (e.kind == moment and moment != "stick") or (moment == "stick" and e.kind == "stick_hit"
							and int(e.get("from", -1)) >= 0):
						shot_at = t
						who = int(e.who)
						victim = int(e.get("target", e.get("from", -1)))
			elif t - shot_at >= after:
				cam.reset_behind(m.skaters[who])
				cam.set_look(m.skaters[who].facing, PlayerCam.PITCH_START)
				cam.follow(m.skaters[who].pos, Vector3.ZERO, DT)
				found = true
				break
			continue
		if moment in ["cut", "roam"]:
			if staged and (moment == "cut" or victim >= 0) and t - shot_at >= after:
				found = true
				break
			continue
		if moment == "swing":
			if shot_at < 0.0:
				for s in m.team_skaters(0):
					if s.ability() == "swing":
						who = s.id
				for e in m.events:
					if e.kind == "head_off" and int(e.who) == who and t >= min_t:
						shot_at = t
						victim = int(e.target)
			elif t - shot_at >= after:
				cam.reset_behind(m.skaters[who])
				cam.set_look(m.skaters[who].facing, PlayerCam.PITCH_START)   # behind him, the way he swung
				cam.follow(m.skaters[who].pos, Vector3.ZERO, DT)
				found = true
				break
			continue
		if t < min_t or (m.phase != Match.Phase.PLAY and shot_at < 0.0):
			continue      # (once the shot is away, a goal still gets its picture, not the faceoff after it)
		if moment == "shot" or moment == "rocket":   # rocket: the Ranger's (ticket 162), as shot
			if shot_at < 0.0:
				for e in m.events:
					if e.kind == moment and m.skaters[int(e.who)].team == 0:
						shot_at = t
						who = int(e.who)
			elif t - shot_at >= after:
				found = true
				break
		else:
			var c: Skater = m.skaters[who]
			if c.has_puck and c.pos.z * Rink.attack_sign(0) > Rink.BLUE_Z + 2.0:
				found = true
				break
	var s0: Skater = m.skaters[who]
	var note := "moment=%s found=%s t=%.2f clock=%.1f score=%d-%d who=%d (%s %s) pos=(%.1f, %.1f) puck=(%.1f, %.2f, %.1f) v=%.1f" % [
			moment, found, t, m.clock, m.score[0], m.score[1], who, s0.look, Skater.State.keys()[s0.state], s0.pos.x,
			s0.pos.z, m.puck.pos.x, m.puck.pos.y, m.puck.pos.z, m.puck.vel.length()]
	print(note)
	for s in m.skaters:
		print("  %d %-18s %-9s pos=(%5.1f, %5.1f) v=%4.1f puck=%s" % [s.id, s.look, Skater.State.keys()[s.state],
				s.pos.x, s.pos.z, s.vel.length(), s.has_puck])
	DirAccess.make_dir_recursive_absolute(out)
	if "--dev" in OS.get_cmdline_user_args() and s0.has_puck:
		# #169, Settings' Developer overlays on the skater the player camera is on: LT held at --meter (0.75) with the
		# crosshair where the camera looks (the shot's arc), the left stick pushed --stick (right-forward by default:
		# the pass arrow the way a pass would go)
		# (the crosshair on the far net if a pitch of the camera puts it there, about 0.6 m up)
		var to_net := Rink.target_goal(s0.team) - s0.pos
		for k in 60:
			cam.set_look(atan2(to_net.x, to_net.z), cam.pitch)
			cam.follow(s0.pos, Vector3.ZERO, DT)
		var best := 99.0
		var best_p := cam.pitch
		for k in 120:
			var p := PlayerCam.PITCH_MIN + (PlayerCam.PITCH_MAX - PlayerCam.PITCH_MIN) * float(k) / 119.0
			cam.set_look(cam.yaw, p)
			var hit := Aim.resolve(m, s0, cam.aim_from(), cam.aim_dir())
			if String(hit["kind"]) == "net" and absf((hit["point"] as Vector3).y - 0.6) < best:
				best = absf((hit["point"] as Vector3).y - 0.6)
				best_p = p
		cam.set_look(cam.yaw, best_p)
		var dit := Intent.new()
		dit.aim = cam.aim_dir()
		dit.aim_from = cam.aim_from()
		var st := _flag("stick", "0.7,-0.7").split(",")
		var ax := cam.ground_axes()
		dit.move = (ax[0] as Vector3) * float(st[0]) + (ax[1] as Vector3) * -float(st[1])
		s0.charge = float(_flag("meter", "0.75"))
		var dov := DevOverlay.new()
		world.add_child(dov)
		dov.setup(s0.id)
		dov.sync(m, s0, s0.pos, dit, dit.aim_from, dit.aim)
		print("DEV: arrow %.1f m way (%.2f, %.2f), arc %d dots, ends %s, aim %s" % [dov.arrow_len, dov.arrow_way.x,
				dov.arrow_way.z, dov.arc_points.size(), dov.arc_end, Aim.resolve(m, s0, dit.aim_from, dit.aim)["kind"]])
	var big := _flag("big", "")
	if big != "" and not went_in.is_empty():   # #485: the arena as it answers the goal now
		var mo := ArenaMoments.new()
		world.add_child(mo)
		mo.setup(rink)
		mo.goal(went_in[0], went_in[1], went_in[2], big)
		for k in roundi(m.phase_t * 60.0):
			mo.sync(DT, true)
		print("BIG: level %.2f, the net %.2f m out, puck in at %s going %s" % [mo.level, mo.give, went_in[1], went_in[2]])
	rink.bake_crowd()
	print("CROWD: moods %s and %s (arms up, on their feet, hands on heads, hop, lean, pace), %d hits on the glass" % [
			rink.life.now[0].map(func(x: float) -> float: return snappedf(x, 0.01)),
			rink.life.now[1].map(func(x: float) -> float: return snappedf(x, 0.01)), rink.life.bangs])
	# every skater its own skin (instances of one look share theirs, and the exporter would bind them all to one rig)
	for n in world.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.skin != null:
			mi.skin = mi.skin.duplicate()
	var env := RinkView.shot_info(world)
	var e := rink.env_node.environment
	env["ambient"] = [e.ambient_light_color.r, e.ambient_light_color.g, e.ambient_light_color.b, e.ambient_light_energy]
	var lights := RinkView.shot_lights(world)   # (and takes them out of the scene)
	var we := rink.env_node
	we.get_parent().remove_child(we)
	we.free()
	var cp := cam.global_position
	var cf := cam.forward()
	var vfov := cam.fov
	var hfov := rad_to_deg(2.0 * atan(tan(deg_to_rad(vfov) * 0.5) * 16.0 / 9.0))
	world.remove_child(cam)
	cam.free()
	if rp != null:
		world.remove_child(rp)
		rp.free()
	print("TRACKS: %d marks (%d laid in %.1f s), %d snow puffs" % [tracks.count(), tracks._laid, t, tracks.puffs_made])
	var baked := tracks.bake()
	world.remove_child(tracks)
	tracks.free()
	world.add_child(hats.bake([cp, Rink.target_goal(0) + Vector3(4.5, 3.4, 2.6 * Rink.attack_sign(0))]))
	for k in HatShower.KINDS:
		(env["no_shadow"] as Array).append("Hats_%s_" % k)   # (the game draws them without: their soft shadows instead)
	(env["no_shadow"] as Array).append("HatShadows_")
	world.remove_child(hats)
	hats.free()
	if "--kinds" in args:
		world.add_child(HatShower.row(Vector3(0.0, 0.0, 6.0)))
	if baked != null:
		world.add_child(baked)
	# #439: the Dragon-Knight's fire as plain quads turned to the moment's camera (the exporter carries neither its
	# MultiMeshes nor particle billboards; its lights were taken above)
	var fire_cam := cp
	if KIT_MOMENTS.has(moment):
		var kc: Skater = m.skaters[who]
		fire_cam = _fire_cam(moment, kc, m.puck.pos)
	for n in world.find_children("KitFx", "ClassFx", true, false):
		var fb := (n as ClassFx).bake_fire(fire_cam)
		if KIT_MOMENTS.has(moment) and n.get_parent() is SkaterView:
			var snow_of: Skater = null
			for o in m.skaters:
				if snow_of == null or o.pos.distance_to((n.get_parent() as Node3D).global_position) < snow_of.pos.distance_to((n.get_parent() as Node3D).global_position):
					snow_of = o
			for w in n.find_children("Snow", "MultiMeshInstance3D", true, false):
				(w as Node3D).visible = false
			for q in (n as ClassFx).bake_snow(snow_of, _storm_cam(m.skaters[who]) if moment == "storm" else fire_cam):
				world.add_child(q)
		for d in n.find_children("*", "DragonFire", true, false):
			var ks: Skater = m.skaters[who] if KIT_MOMENTS.has(moment) else m.skaters[0]
			print("FIRE: %s puffs/embers/scorch %s; breath flames reach %s m ahead, either side (the sim: %.1f, %.2f)" % [
					n.get_parent().name, (d as DragonFire).counts(), (d as DragonFire).breath_reach(ks.pos, ks.breath_dir),
					DragonKnight.BREATH_LEN, DragonKnight.BREATH_LEN * tan(DragonKnight.BREATH_HALF)])
			(d as Node3D).visible = false
		if fb != null:
			world.add_child(fb)
	var doc := GLTFDocument.new()
	doc.visibility_mode = GLTFDocument.VISIBILITY_MODE_EXCLUDE
	var state := GLTFState.new()
	var err := doc.append_from_scene(world, state)
	var path := out.path_join("match.glb")
	if err == OK:
		err = doc.write_to_filesystem(state, path)
	print("MATCH -> %s err=%d" % [path, err])
	var look_at := cp + cf * 12.0
	var focus := s0.pos
	var side := 1.0 if focus.x <= 0.0 else -1.0
	var cams := {
		"side": [Vector3(-9.0, 1.6, (ShotDrill.spot(0).z + Rink.GOAL_Z) * 0.5), Vector3(0.0, 0.7, (ShotDrill.spot(0).z
				+ Rink.GOAL_Z) * 0.5 + 0.5), 50.0],
		"player": [cp, look_at, hfov],
		"broadcast": [Vector3(-25.0 * Rink.SCALE, 17.0 * Rink.SCALE, focus.z * 0.8), Vector3(0.0, 0.0, focus.z * 0.8), 55.0],
		"end": [Vector3(focus.x + side * 5.0, 3.2, focus.z - Rink.attack_sign(0) * 9.0),
				Vector3(focus.x * 0.4, 0.9, focus.z + Rink.attack_sign(0) * 4.0), 60.0],
		"net": [Rink.target_goal(0) + Vector3(-1.6, 1.5, -Rink.attack_sign(0) * 7.0),
				Rink.target_goal(0) + Vector3(0.0, 0.9, Rink.attack_sign(0) * 0.2), 45.0],
		"own_net": [Rink.own_goal(0) + Vector3(1.6, 1.5, Rink.attack_sign(0) * 7.0),
				Rink.own_goal(0) + Vector3(0.0, 0.9, -Rink.attack_sign(0) * 0.2), 45.0],
	}
	if moment == "hattrick":   # #300
		var hg := Rink.target_goal(0)
		var hs := Rink.attack_sign(0)
		cams["hats"] = [hg + Vector3(4.5, 3.4, 2.6 * hs), hg + Vector3(-1.0, 1.6, -12.0 * hs), 75.0]
		cams["hats_top"] = [hg + Vector3(0.0, 24.0, -12.0 * hs), hg + Vector3(0.0, 0.0, -9.5 * hs), 60.0]
		cams["hats_low"] = [hg + Vector3(-5.0, 0.9, -12.0 * hs), hg + Vector3(0.5, 0.3, -3.0 * hs), 55.0]
		cams["kinds"] = [Vector3(0.0, 2.2, 1.8), Vector3(0.0, 0.25, 6.4), 58.0]
	if moment == "wrap":   # #283: from in front of the net on his side, and from above
		var gw := Rink.target_goal(0)
		var wx := float(_flag("way", "1"))
		var up := Rink.attack_sign(0)
		cams["wrap"] = [gw + Vector3(3.6 * wx, 2.0, -4.2 * up), gw + Vector3(0.9 * wx, 0.6, 0.3 * up), 45.0]
		cams["wrap_top"] = [gw + Vector3(0.0, 8.5, -1.5 * up), gw + Vector3(0.0, 0.0, 0.4 * up), 45.0]
	if moment == "conc":
		var cq := m.skaters[victim].pos
		cams["conc"] = [cq + Vector3(-5.0, 2.0, -1.2), cq + Vector3(0.6, 1.1, 0.2), 50.0]
		cams["conc_top"] = [cq + Vector3(0.6, 5.5, -5.5), cq + Vector3(0.9, 0.8, 0.3), 50.0]
		victim = -1
	if moment in ["cut", "roam"]:
		var gk := m.goalie(1)
		var goal := Rink.own_goal(1)
		var gp := gk.pos
		var sx := 1.0 if gp.x <= 0.5 else -1.0
		cams[moment] = [Vector3(gp.x + sx * 9.0, 2.4, gp.z - 2.0), Vector3(gp.x * 0.5, 0.6, (gp.z + goal.z) * 0.5), 50.0]
		cams[moment + "_top"] = [goal + Vector3(0.0, 15.0, -9.0), goal + Vector3(0.0, 0.0, -5.0), 60.0]
		print("GOALIE %s: %.2f m from the middle of its goal line, state %s, roam %d; puck (%.1f, %.1f)" % [moment,
				gp.distance_to(goal), Skater.State.keys()[gk.state], m.goalie_roam[1], m.puck.pos.x, m.puck.pos.z])
		victim = -1
	if KIT_MOMENTS.has(moment):   # #386 on: from his left, a little in front, and from above behind
		var kz: Skater = m.skaters[who]
		var kf := kz.forward()
		var kr := kz.right()
		cams[moment] = [kz.pos + kf * 3.0 - kr * 6.5 + Vector3(0.0, 2.6, 0.0), kz.pos + kf * 2.0 + Vector3(0.0, 0.8, 0.0), 55.0]
		cams[moment + "_top"] = [kz.pos - kf * 4.5 + Vector3(0.0, 8.0, 0.0), kz.pos + kf * 2.5, 55.0]
		if moment == "storm":
			cams["storm_play"] = [_storm_cam(kz), kz.pos + kf * 5.0 + Vector3(0.0, 0.6, 0.0), 62.0]
			cams["storm_wide"] = [kz.pos - kf * 10.0 - kr * 6.0 + Vector3(0.0, 7.5, 0.0), kz.pos + Vector3(0.0, 0.5, 0.0), 55.0]
		if moment in ["breath", "fireshot", "trail"]:   # #439: the fire close up (the GLB's fire faces this camera)
			cams[moment + "_fire"] = [_fire_cam(moment, kz, m.puck.pos), _fire_look(moment, kz, m.puck.pos), 50.0]
		victim = -1
	if victim >= 0:
		var a := m.skaters[who].pos
		var b := m.skaters[victim].pos
		var mid := (a + b) * 0.5
		var across := Vector3(b.z - a.z, 0.0, a.x - b.x).normalized()
		if (mid + across).length() > mid.length():
			across = -across     # (from the middle of the rink's side, not from against the boards)
		cams[moment if moment in ["burst", "pin", "stick", "arrow", "roots", "thorns", "blast"] else "swing"] = [mid + across * 5.5 + Vector3(0.0, 1.5, 0.0),
				mid + Vector3(0.0, 1.2, 0.0), 50.0]
		if moment == "arrow":     # #115: the two are 12 m apart: the whole flight from further off, and each close up
			var fw := (b - a).normalized()
			cams["arrow"] = [mid + across * 13.0 + Vector3(0.0, 2.0, 0.0), mid + Vector3(0.0, 1.0, 0.0), 55.0]
			cams["archer"] = [a + across * 3.2 + fw * 1.6 + Vector3(0.0, 1.6, 0.0), a + fw * 0.6 + Vector3(0.0, 1.3, 0.0), 45.0]
			cams["target"] = [b + across * 3.5 - fw * 1.0 + Vector3(0.0, 1.5, 0.0), b + Vector3(0.0, 0.9, 0.0), 45.0]
		if moment == "roots":    # #156: the held skater's feet close up, the whole line from the side, and from above behind him
			var dz: Skater = m.skaters[who]
			var la := dz.roots_from if dz.roots_t >= 0.0 else a
			var lb := dz.roots_at if dz.roots_t >= 0.0 else b
			var lm := (la + lb) * 0.5
			var fw2 := (lb - la).normalized()
			var ac2 := Vector3(fw2.z, 0.0, -fw2.x)
			if ac2.x < 0.0:
				ac2 = -ac2    # (the +x side, away from the skater left beside the line)
			cams["roots"] = [b + ac2 * 3.0 - fw2 * 1.5 + Vector3(0.0, 1.3, 0.0), b + Vector3(0.0, 0.3, 0.0), 45.0]
			cams["roots_wide"] = [lm + ac2 * 11.0 + Vector3(0.0, 3.0, 0.0), lm + Vector3(0.0, 0.3, 0.0), 60.0]
			cams["roots_top"] = [la - fw2 * 5.0 + Vector3(0.0, 9.0, 0.0), lm, 60.0]
		if moment == "smoke":    # #174: side on, him and the cloud; and the cloud close up
			var sk2: Skater = m.skaters[who]
			var ca := Vector3(sk2.smoke_at.x, 0.0, sk2.smoke_at.z)
			var m3 := (a + ca) * 0.5
			var ac := Vector3(ca.z - a.z, 0.0, a.x - ca.x).normalized()
			if (m3 + ac).length() > m3.length():
				ac = -ac
			cams["smoke"] = [m3 + ac * 10.0 + Vector3(0.0, 2.6, 0.0), m3 + Vector3(0.0, 1.0, 0.0), 55.0]
			cams["smoke_close"] = [ca + ac * 6.0 - (ca - a).normalized() * 2.0 + Vector3(0.0, 1.8, 0.0), ca + Vector3(0.0, 1.0, 0.0), 50.0]
		if moment == "smite":    # #123: side on, the crack's whole reach in the picture, and from above
			var pa3: Skater = m.skaters[who]
			cams["smite"] = [a + Vector3(-8.5, 3.2, -2.5), pa3.smite_c + Vector3(0.0, 0.8, 0.5), 55.0]
			cams["smite_top"] = [pa3.smite_c + Vector3(0.0, 13.0, -6.0), pa3.smite_c, 50.0]
		if moment == "flurry":   # #173: from his other side, a little in front, and from above
			var mk3: Skater = m.skaters[who]
			var fw3 := mk3.forward()
			var sd3 := mk3.right() * mk3.stick_side
			cams["flurry"] = [a + fw3 * 2.2 - sd3 * 4.0 + Vector3(0.0, 2.4, 0.0), a + fw3 * 0.9 + Vector3(0.0, 0.5, 0.0),
					50.0]
			cams["flurry_top"] = [a + fw3 * 0.8 + Vector3(0.0, 7.5, -1.5), a + fw3 * 0.8, 50.0]
		if moment == "pin":
			var inward := Rink.board_normal(b)
			cams["pin"] = [b + inward * 6.0 + Vector3(0.0, 1.8, -2.5), b + Vector3(0.0, 0.9, 0.0), 45.0]
	if moment == "tracks":                        # #184: behind and above the stopper, and from high above
		var way := s0.vel.normalized() if s0.vel.length() > 0.5 else s0.forward()
		cams["tracks"] = [s0.pos - way * 6.5 + Vector3(0.0, 4.5, 0.0), s0.pos + way * 1.5, 55.0]
		cams["tracks_top"] = [s0.pos - way * 3.0 + Vector3(0.0, 14.0, 0.0), s0.pos - way * 1.0, 60.0]
	if moment == "freeze":                        # #159: three-quarter on from her stick side, her and the frozen puck
		var wr := s0.right() * s0.stick_side
		cams["freeze"] = [s0.pos - s0.forward() * 1.5 + wr * 3.0 + Vector3(0.0, 1.8, 0.0), m.puck.pos + Vector3(0.0, 0.15, 0.0), 50.0]
		cams["freeze_close"] = [m.puck.pos + wr * 1.1 + Vector3(0.0, 0.7, -0.6), m.puck.pos + Vector3(0.0, 0.08, 0.0), 45.0]
	if moment == "guided":                        # #175: the curve from above the slot's side, and behind her at the net
		var gl := Rink.target_goal(0)
		var ow := Vector3(0.0, 0.0, -signf(gl.z))
		cams["guided"] = [gl + ow * 6.0 + Vector3(9.0, 4.5, 0.0), gl + ow * 5.0 + Vector3(0.0, 0.5, 0.0), 55.0]
		cams["guided_net"] = [s0.pos - (gl - s0.pos).normalized() * 2.5 + Vector3(0.0, 1.8, 0.0), gl + Vector3(0.0, 0.6, 0.0), 45.0]
	if moment == "shield":                        # #175: side on, the Cleric and the shielded Barbarian
		var bs: Skater = m.skaters[victim] if victim >= 0 else s0
		var md := (s0.pos + bs.pos) * 0.5
		cams["shield"] = [md + Vector3(7.0, 2.4, 0.0), md + Vector3(0.0, 0.8, 0.0), 50.0]
	if moment == "mirrors":                       # #163: from ahead (the three face the net, so the camera), and above
		var fw3 := s0.mirror_side.cross(Vector3.UP).normalized() * -1.0
		if fw3.dot(Rink.target_goal(0) - s0.pos) < 0.0:
			fw3 = -fw3
		var mid3 := Mirrors.spot_pos(s0, 0) if s0.mirror_t >= 0.0 else s0.pos
		cams["mirrors"] = [mid3 + fw3 * 5.5 + Vector3(0.0, 2.6, 0.0) - s0.mirror_side * 2.2, mid3 + Vector3(0.0, 0.7, 0.0), 50.0]
		cams["mirrors_top"] = [mid3 - fw3 * 5.5 + Vector3(0.0, 6.5, 0.0), mid3 + fw3 * 1.0, 55.0]
		if box_pop != -9:
			var pp := Mirrors.spot_pos(s0, box_pop)
			cams["mirrors_pop"] = [pp + fw3 * 3.0 + s0.mirror_side * float(box_pop if box_pop != 0 else 1) * 2.5
					+ Vector3(0.0, 1.5, 0.0), pp + Vector3(0.0, 0.8, 0.0), 50.0]
		print("MIRRORS: real spot %d, live %d, t %.2f, pops %s" % [s0.mirror_spot, s0.mirror_live, s0.mirror_t, str(s0.mirror_pop)])
	if moment in ["tips", "passing", "onetimers"]:   # #199: from above and behind the person, the dummies in the picture
		var pts: Array = [s0.pos]
		for s in m.team_skaters(0):
			pts.append(s.pos)
		var lo := Vector3(INF, 0.0, INF)
		var hi := Vector3(-INF, 0.0, -INF)
		for q in pts:
			lo = Vector3(minf(lo.x, q.x), 0.0, minf(lo.z, q.z))
			hi = Vector3(maxf(hi.x, q.x), 0.0, maxf(hi.z, q.z))
		var c := (lo + hi) * 0.5
		var span := maxf(hi.x - lo.x, hi.z - lo.z) + 8.0
		cams[moment + "_top"] = [c + Vector3(0.0, span * 0.9, -Rink.attack_sign(0) * span * 0.55), c, 60.0]
	if moment == "attract":                       # #126: side on, close, the ribbon from the puck to her blade
		var bl := s0.blade()
		var mid2 := (bl + m.puck.pos) * 0.5
		var ar := s0.right() * s0.stick_side
		cams["attract"] = [mid2 + ar * 2.2 - s0.forward() * 1.6 + Vector3(0.0, 2.8, 0.0), mid2, 50.0]
	if moment == "penguin":                       # ticket 164: close, three-quarter from the front, his stick side
		var pr := s0.right() * s0.stick_side
		cams["penguin"] = [s0.pos + s0.forward() * 3.4 + pr * 1.8 + Vector3(0.0, 1.3, 0.0), s0.pos + Vector3(0.0, 0.75, 0.0), 45.0]
	if not replay_cam.is_empty():
		cams["replay"] = replay_cam
	if not goal_cam.is_empty():
		cams["goalcam" if moment == "goalcam" else "ending"] = goal_cam
	if not lost_cam.is_empty():
		cams["ending_lost"] = lost_cam
	if big != "" and not went_in.is_empty():
		var bg := Vector3(0.0, 0.0, signf((went_in[1] as Vector3).z) * Rink.GOAL_Z)
		var bs2 := signf(bg.z)
		cams["big"] = [Vector3(4.0, 2.4, bg.z - 24.0 * bs2), bg + Vector3(-3.0, 3.2, 0.0), 80.0]
		cams["big_wall"] = [Vector3(3.0, 3.5, bg.z - 6.0 * bs2), Vector3(-7.0, 7.5, bg.z + 22.0 * bs2), 70.0]
		cams["big_net"] = [bg + Vector3(4.2, 0.9, 2.2 * bs2), bg + Vector3(0.0, 0.75, 1.0 * bs2), 45.0]
	for nm in cams:
		var c: Array = cams[nm]
		var p: Vector3 = c[0]
		var lk: Vector3 = c[1]
		var info := {"cam_pos": [p.x, p.y, p.z], "cam_look": [lk.x, lk.y, lk.z], "fov": c[2], "lights": lights,
			"env": env}
		if tavern and (absf(p.x) > TavernView.HALL_X or absf(p.z) > TavernView.HALL_Z):
			info["hide"] = TavernView.CUTAWAY
		var f := FileAccess.open(out.path_join(nm + ".json"), FileAccess.WRITE)
		f.store_string(JSON.stringify(info))
		f.close()
	var nf := FileAccess.open(out.path_join("moment.txt"), FileAccess.WRITE)
	nf.store_string(note + "\n")
	nf.close()
	quit(0 if err == OK else 1)


## A goal's replay (#89) played through the views up to `at` seconds of play from the goal; its camera there as
## [place, a point it looks at, horizontal fov].
func _replay_to(rp: Replay, views: Array[SkaterView], pv: PuckView, at: float) -> Array:
	var draw: Array[Skater] = []
	for i in views.size():
		draw.append(Skater.new())
	var puck := Puck.new()
	rp.start()
	rp.pose(draw, puck)
	rp.place_cam(puck.pos, 0.0)
	while rp.u < at:
		if not rp.advance(DT):
			break
		rp.pose(draw, puck)
		for i in views.size():
			views[i].sync(draw[i], DT * rp.speed)
		pv.sync(puck, DT * rp.speed)
		rp.place_cam(puck.pos, DT)
	var c := rp.cam
	print("REPLAY at %.2f s from the goal, speed %.2f, %.0f%% through; puck (%.2f, %.2f, %.2f); camera (%.1f, %.1f, %.1f)"
			% [rp.u, rp.speed, rp.progress() * 100.0, puck.pos.x, puck.pos.y, puck.pos.z, c.global_position.x,
			c.global_position.y, c.global_position.z])
	if rp.scorer >= 0:   # #434: the pan to the scorer
		var sp: Vector3 = draw[rp.scorer].pos
		print("REPLAY panned %.0f%% to the scorer %d at (%.1f, %.1f), %.1f m from the camera" % [rp.pan() * 100.0,
				rp.scorer, sp.x, sp.z, c.global_position.distance_to(sp)])
	var hfov := rad_to_deg(2.0 * atan(tan(deg_to_rad(c.fov) * 0.5) * 16.0 / 9.0))
	return [c.global_position, c.global_position - c.global_basis.z * 10.0, hfov]


## One tick of the drill moment: the match (nobody pushes a stick), the drill, the views, the camera behind the shooter.
func _drill_tick(m: Match, d: ShotDrill, views: Array[SkaterView], pv: PuckView, cam: PlayerCam, arcs: ShotArc) -> void:
	var its: Array = []
	for s in m.skaters:
		its.append(Intent.new())
	d.before_step(m, its)
	m.step(its, DT)
	d.after_step(m, DT)
	for i in m.skaters.size():
		views[i].sync(m.skaters[i], DT)
	pv.sync(m.puck, DT)
	arcs.sync(d.arc, d.arc_id)
	var me: Skater = m.skaters[d.who]
	cam.set_look(me.facing, 0.02)   # (#378: at the net from the spot)
	cam.set_hand(me.stick_side)
	cam.follow(me.pos, me.vel, DT)


func _top(arc: PackedVector3Array) -> float:
	var top := 0.0
	for p in arc:
		top = maxf(top, p.y)
	return top
