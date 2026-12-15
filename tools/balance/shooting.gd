extends "res://tools/balance/kit.gd"
## The balance suite: shooting (ticket 243). Goals and save % by spot, shot type and goalie, plain and with Y.

const PARTS := {"shoot": "_part_shoot"}
# Shooting: spots as (angle off straight out, degrees, + to the goalie's glove side; metres from the goal's middle).
const SPOTS := {"close": [0.0, 5.0], "slot": [0.0, 9.0], "wing_glove": [45.0, 9.0], "wing_blocker": [-45.0, 9.0],
	"sharp": [68.0, 7.0], "point": [20.0, 20.0], "long": [0.0, 27.0]}
const TYPES := ["snap", "wrist", "slap"]
const MOVING_SPOTS := ["slot", "wing_glove", "point"]
const SHOTS := 60              # reps a class, type, spot and goalie mode (at scale 1)
const ARMED := ["barbarian", "ranger", "rogue", "cleric", "druid"]   # whose Y with the puck changes the shot itself


func _part_shoot() -> void:
	var n := reps(SHOTS)
	var job := 0
	for k in n:
		for spot in SPOTS:
			for ty in TYPES:
				for moving in [false, true]:
					if moving and not spot in MOVING_SPOTS:
						continue
					job += 1
					if not mine(job, 1):
						continue
					for c in TEN:
						mine(job, 1)
						_shot_rep(c, ty, spot, moving, "plain")
						if c in ARMED:
							mine(job, 1)
							_shot_rep(c, ty, spot, moving, "armed")
					# the Rogue's smoke: it helps whoever shoots, so a neutral shooter through a standing cloud
					mine(job, 1)
					_shot_rep("sniper", ty, spot, moving, "smoke")
	# Through a defender standing in the lane (what the Barbarian's blast is for).
	for k in n * 4:
		for spot in ["slot", "wing_glove", "point"]:
			job += 1
			for c in NINE:
				if mine(job, 1):
					_shot_rep(c, "wrist", spot, false, "plain", true)
			if mine(job, 1):
				_shot_rep("barbarian", "wrist", spot, false, "armed", true)


## One shot by class `c`. `how`: plain, armed (Y pressed with the puck just before) or smoke (a cloud in front of the
## net). "moving": he skates across the spot as he shoots, so the goalie is sliding with him.
func _shot_rep(c: String, ty: String, spot: String, moving: bool, how: String, through := false) -> void:
	var m := _mk([c, "rogue" if how == "smoke" else "sniper", "sniper"], ["sniper", "sniper", "sniper"],
		[1, 2, 4, 5] if through else [1, 2, 3, 4, 5])
	var s := m.skaters[0]
	var goal := Rink.target_goal(0)
	var ang := deg_to_rad(float(SPOTS[spot][0]))
	var d := float(SPOTS[spot][1])
	var at := Vector3(-sin(ang) * d + rr.randf_range(-0.5, 0.5), 0.0, goal.z - cos(ang) * d + rr.randf_range(-0.5, 0.5))
	var across := Vector3(cos(ang), 0.0, -sin(ang)) * (1.0 if rr.randf() < 0.5 else -1.0)
	var start := at - across * 5.0 if moving else at
	if moving and Rink.board_sd(start) > -1.0:
		across = -across
		start = at - across * 5.0
	s.pos = start
	_face(s, goal)
	m.give_puck(s)
	var foe := m.skaters[3]
	if through:
		foe.pos = s.pos + _flat(goal - s.pos).normalized() * 3.5 + Vector3(rr.randf_range(-0.25, 0.25), 0.0, 0.0)
		_face(foe, s.pos)
	for i in 40:
		_step(m, _none(m))
	if how == "armed":
		var its := _none(m)
		its[0].ability = true
		_step(m, its)
	if moving:
		s.vel = across * _top(c) * 0.6
		for i in 120:
			if (at - s.pos).dot(across) <= 0.3:
				break
			var its := _none(m)
			its[0].move = across
			_step(m, its)
	if how == "smoke":
		var r := m.skaters[1]
		r.smoke_at = goal + _flat(s.pos - goal).normalized() * Bot.SMOKE_OUT
		r.smoke_t = 0.0
	var res := _fly(m, s, func(its: Array) -> void:
		if s.has_puck:
			its[0].shoot = true
			its[0].target = Bot._shot_spot(m, s)
			its[0].power = 1.0
			its[0].shot_type = {"snap": Match.SNAP, "wrist": Match.WRIST, "slap": Match.SLAP}[ty]
			if moving:
				its[0].move = across)
	var on := false
	var hit := false
	var shot := false
	for e in res["seen"]:
		if e["kind"] == "shot" and not shot:
			shot = true
			on = e["on_target"]
		if e["kind"] == "sneak" and e["hit"]:
			hit = true
	var key := "shoot|%s|%s|%s|%s|%s" % [c, ty, spot, "moving" if moving else "set", how]
	if through:
		key = "through|%s|%s|%s" % [c, spot, how]
		add(key, "foe_out", b01(foe.out_of_play() or foe.tied_up()))
	add(key, "goal", b01(res["goal"]))
	add(key, "on", b01(on))
	if res["goal"] or res["saved"]:
		add(key, "save", b01(not res["goal"]))
	add(key, "speed", res["speed"])
	if c == "rogue" and how == "armed":
		add(key, "opening", b01(hit))
