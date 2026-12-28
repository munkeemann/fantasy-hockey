class_name Ending
extends Node
## The last moments on the ice (#485): SECS from the final horn to the score screen. The winners throw their arms up, their
## best player (the match's MVP) down on one knee; the losers glide on with their heads down. Each person sees their own
## skater, from the front, in their own view; with nobody playing here the picture closes in on the MVP.
##
## The match is over and its numbers stand: this skates a copy of it (`m`), from exactly where everyone was, so nothing
## here can change the real one, its log or its box score. Only for a match that ended on the clock: one won by a goal
## (overtime, or the last goal as time ran out) has had its celebration and replay.
##
## Game: begins it at the horn (_begin_ending), ticks it, draws from its `m`, and shows the score over it (_show_over), the
## ice behind standing still from then on. Online every PC skates its own; the host's button or time ends it for all
## (Net's STATUS "done"), WAIT s later a client goes on by itself.

const SECS := 3.2
const LEAST := 0.7             # s before a button ends it (one pressed as the horn went doesn't)
const WAIT := 1.5
const BOW := {"neck": 0.42, "head": 0.38}   # rad: how far a loser's head hangs ...
const BOW_IN := 0.7            # ... s till it does

var m: Match                   # the copy that skates on
var winner := -1               # the team, -1: nobody
var best := -1                 # the winners' MVP
var t := 0.0
var cams := {}                 # skater id -> GoalCam: the way each person's own camera goes
var wide: GoalCam = null       # nobody playing here: this one, full screen
var _set := {}                 # skater id -> {bone: [its turn as the clip has it, as bowed]}


## props: the skaters' fields (Game's, every one). people: the ids playing on this PC.
func begin(live: Match, props: Array[String], hands: Dictionary, people: Array, from: Dictionary, broadcast: Camera3D) -> void:
	name = "Ending"
	var lines := [[], []]
	for s in live.skaters:
		if not s.is_goalie():
			lines[s.team].append(s.role)
	m = Match.new(lines, (live.factions as Array).duplicate(), {}, 1, hands)
	NetSnap.apply(m, NetSnap.grab(live))
	for s in m.skaters:
		var o: Skater = live.skaters[s.id]
		for p in props:
			var v: Variant = o.get(p)
			s.set(p, v.duplicate(true) if v is Array or v is Dictionary else v)
		s.no_pick = 60.0       # (nobody plays the puck any more)
	m.phase = Match.Phase.OVER
	if live.score[0] != live.score[1]:
		winner = 0 if live.score[0] > live.score[1] else 1
		best = live.box.mvp(winner)
		if best < 0:
			best = winner * 3
	var h := m.puck.holder
	if h >= 0:
		m.puck.pos = m.skaters[h].blade()
		m.puck.holder = -1
		m.puck.vel = m.skaters[h].vel
		m.skaters[h].has_puck = false
	for id in people:
		var c := GoalCam.new()
		c.begin(from.get(id), m.skaters[id])
		cams[id] = c
	if people.is_empty():
		wide = GoalCam.new()
		add_child(wide)
		wide.begin(broadcast, m.skaters[star()])


## Whom the full-screen picture is on: the MVP, in a draw nobody in particular.
func star() -> int:
	var who := best if best >= 0 else 0
	if m.sits_out(who):          # #563: he left: one of his side who is on the ice
		var on := m.team_skaters(m.skaters[who].team)
		return on[0].id if not on.is_empty() else 6 + m.skaters[who].team
	return who


func tick(dt: float) -> void:
	t += dt
	for s in m.skaters:
		if s.team == winner and s.state in [Skater.State.SKATE, Skater.State.STOP, Skater.State.GOALIE, Skater.State.BUTTERFLY]:
			s.set_state(Skater.State.CELEBRATE)
			if s.id == best and not s.is_goalie():
				s.cheer = Skater.CHEER_KNEE
	var none: Array = []
	for s in m.skaters:
		none.append(Intent.new())
	m.step(none, dt)


## Every frame, dt 0 once the score is up: the cameras (after SplitScreen.update has placed them).
func look(drawn: Array, split: SplitScreen, dt: float) -> void:
	if wide != null:
		wide.follow(drawn[star()], dt)
	for id in cams:
		var pc := split.cams.get(id) as Camera3D
		if pc != null:
			var c: GoalCam = cams[id]
			c.follow(drawn[id], dt)
			pc.global_transform = c.transform
			pc.fov = c.fov


## Every frame, after the views' own pose: the losers' heads down.
func bow(views: Array, drawn: Array) -> void:
	if winner < 0:
		return
	var k := smoothstep(0.0, BOW_IN, t)
	for i in views.size():
		var v := views[i] as SkaterView
		var s: Skater = drawn[i]
		if v == null or s.team == winner or v._skel == null or s.state in [Skater.State.HEADLESS, Skater.State.EXPLODED]:
			continue
		if not _set.has(i) or _set[i].skel != v._skel:
			_set[i] = {"skel": v._skel, "bones": {}}
			for b in v._skel.get_bone_count():
				var nm := v._skel.get_bone_name(b).to_lower()
				for part in BOW:
					if nm == part or nm == part + "_01":
						_set[i].bones[b] = [Quaternion.IDENTITY, Quaternion(0, 0, 0, 0), float(BOW[part])]
		var g := v._skel.global_transform.basis
		var across := Vector3(cos(s.facing), 0.0, -sin(s.facing))
		for b in _set[i].bones:
			var e: Array = _set[i].bones[b]
			var now: Quaternion = v._skel.get_bone_pose_rotation(b)
			if not now.is_equal_approx(e[1]):       # (a frame whose clip didn't move it still has our turn)
				e[0] = now
			v._skel.set_bone_pose_rotation(b, e[0])
			var to: Basis = g.inverse() * Basis(across, float(e[2]) * k) * g * v._skel.get_bone_global_pose(b).basis
			DekeHands.face_to(v._skel, b, to)
			e[1] = v._skel.get_bone_pose_rotation(b)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for id in cams:
			(cams[id] as GoalCam).free()
		cams.clear()
