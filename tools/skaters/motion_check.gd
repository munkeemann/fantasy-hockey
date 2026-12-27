extends SceneTree
## Dev tool (headless, no window): skates a look through the real sim and the game's own view, move after move, and
## measures what a picture can't show (tickets 442 to 446): both hands on the stick every frame, nothing jumping from one
## frame to the next (hands, skates, the puck as drawn), also from a wind-up into a deke, a stop or a fall, the skates
## out of the ice, the blade at the puck while a shot is drawn, the legs moving under it.
##   Godot_console --headless --path . --script res://tools/skaters/motion_check.gd -- --look=realm_monk [--verbose=1]
## Ends with "MOTION ok" or the failures.
##   ... -- --hands [--part=1/3] [--look=realm_monk] [--clips=1] [--verbose=1]
## Every look but the goalies, both stick sides, with the puck and without (#463): both hands within HAND_OFF of the shaft
## standing, curving both ways, stopping, in dekes and dangles, a check, shots and a one-timer, no elbow pops, and the stick's top no nearer his face than the clips have it. --clips=1: as the clips have
## the hands, without TwoHands. Ends with "HANDS ok" or the failures.
##   ... -- --sizes [--part=1/4] [--look=realm_monk]
## Every look instead (or one, or a part of them), both hands, at SIZE_RATE steps a second: dekes both ways, dangles,
## wind-ups and shots, one after another, and no bone may leave its rest size (#453, #454: the squashed arm, the thin
## head); and the top elbow of a look that stickhandles steady and under his shoulder (#453). Ends with "SIZES ok" or the failures.

##   ... -- --turns [--part=1/6] [--look=realm_monk] [--verbose=1]
## Every look but the goalies, both stick sides, with the puck and without (#513): from a left turn into a right one and back,
## slowly and as fast as a thumb goes, nothing of him jumps against his body from one frame to the next, much as the Realm
## Monk (the one Sean named). Ends with "TURNS ok" or the failures.

const DT := 1.0 / 60.0
const HAND_OFF_SHAFT := 0.03    # m: how much further from the shaft a hand may be than in the glide
const JUMP := 0.17              # m a frame: the most a hand or a skate moves against the body
const SLAP_JUMP := 0.40         # ... and in the slap's own swing: the hands really are that fast there
const PUCK_JUMP := 0.07         # ... and the puck as drawn, against the sim's
const UNDER := 0.03             # m a skate's ankle may be lower than in the glide
const LEGS := 0.8               # m/s: the least the skates move against the body winding up at speed

const SIZE_RATE := 165.0        # steps a second for --sizes: rounding that builds up does it by the frame (the owner's screen)
const SIZE_OFF := 0.05          # a bone's size (or its place on its parent) may be this share off its rest at most

var _done := false


func _process(_d: float) -> bool:
	Settings.put("models", "original")     # (each look as it is asked for: <look> the original, <look>_lowpoly the low-poly one, #527)
	if _done:
		return true
	_done = true
	var look := "realm_monk"
	var verbose := false
	var sizes := false
	var hands := false
	var turns := false
	var part := "1/1"
	var one := ""
	SkaterView.no_clear = "--noclear" in OS.get_cmdline_user_args()      # (without StickClear, to compare: #511)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--look="):
			look = a.get_slice("=", 1)
			one = look
		sizes = sizes or a == "--sizes"
		hands = hands or a == "--hands"
		turns = turns or a == "--turns"
		SkaterView.no_two = SkaterView.no_two or a == "--clips=1"
		if a.begins_with("--part="):
			part = a.get_slice("=", 1)
		verbose = verbose or a == "--verbose=1"
	if turns:
		_turns(one, part, verbose)
	elif hands:
		_both_hands(one, part, verbose)
	elif sizes:
		_sizes(one, part)
	else:
		_run(look, verbose)
	return false


func _run(look: String, verbose: bool) -> void:
	var root := Node3D.new()
	get_root().add_child(root)
	var fails: Array[String] = []
	for side in [1.0, -1.0]:
		var v := SkaterView.new()      # (a new one each: the first ends floored)
		root.add_child(v)
		v.setup(look, 0, Color.WHITE)
		var rig: DekeHands = v._deke_hands
		var sk := rig._skel
		var s := Skater.new()
		s.role = look.get_slice("_", 1)
		s.look = look
		s.stick_side = side
		var ev: Array[Dictionary] = []
		var home := {}            # each hand's distance to the shaft in the glide
		var low := 0.0
		var prev := {}
		var was := Vector3.INF    # where the puck was drawn from the sim's
		var worst := {}
		var legs := []
		# [name, frames, intent's way, backward, has the puck, what winds up]
		var script := [["glide", 60, Vector3.ZERO, false, false, ""], ["start", 50, Vector3(0, 0, 1), false, false, ""],
			["stride", 120, Vector3(0, 0, 1), false, false, ""], ["turn left", 45, Vector3(1, 0, 0.2), false, false, ""],
			["turn right", 60, Vector3(-0.6, 0, 1), false, false, ""], ["stride 2", 60, Vector3(0, 0, 1), false, false, ""],
			["stop", 36, Vector3.ZERO, false, false, "stop"], ["backwards", 110, Vector3(0, 0, -1), true, false, ""],
			["with the puck", 120, Vector3(0, 0, 1), false, true, ""], ["wrist", 45, Vector3(0, 0, 1), false, true, "wrist"],
			["wrist away", 40, Vector3(0, 0, 1), false, false, "shoot"], ["with the puck 2", 50, Vector3(0, 0, 1), false, true, ""],
			["slap", 60, Vector3(0, 0, 1), false, true, "slap"], ["slap away", 40, Vector3(0, 0, 1), false, false, "shoot"],
			["with the puck 3", 50, Vector3(0, 0, 1), false, true, ""], ["pass", 30, Vector3(0, 0, 1), false, true, "pass"],
			["pass away", 40, Vector3(0, 0, 1), false, false, "shoot"], ["glide 2", 60, Vector3.ZERO, false, false, ""],
			# out of a wind-up into something else: a deke, a stop, a knockdown
			["with the puck 4", 50, Vector3(0, 0, 1), false, true, ""], ["wrist 2", 40, Vector3(0, 0, 1), false, true, "wrist"],
			["deke", 27, Vector3(0, 0, 1), false, true, "deke"], ["with the puck 5", 50, Vector3(0, 0, 1), false, true, ""],
			["wrist 3", 40, Vector3(0, 0, 1), false, true, "wrist"], ["stop 2", 24, Vector3.ZERO, false, true, "stop"],
			["with the puck 6", 60, Vector3(0, 0, 1), false, true, ""], ["wrist 4", 40, Vector3(0, 0, 1), false, true, "wrist"],
			["knocked down", 20, Vector3.ZERO, false, false, "down"]]
		for part in script:
			for f in int(part[1]):
				var it := Intent.new()
				it.move = part[2]
				it.backward = part[3]
				s.has_puck = part[4]
				var u := f / 45.0
				s.charge = clampf(u, 0.0, 1.0) if part[5] in ["wrist", "slap"] else -1.0
				s.charge_t = f * DT if part[5] in ["wrist", "slap"] else -1.0
				s.slap_t = (f - 45) * DT if part[5] == "slap" and f >= 45 else -1.0
				s.pass_charge = clampf(u, 0.0, 1.0) if part[5] == "pass" else -1.0
				# (#443: straight ahead, then across him to the backhand, to the forehand)
				var way := s.vel.normalized().rotated(Vector3.UP, {"wrist 2": -1.0, "wrist 3": 1.0}.get(part[0], 0.0) * side) if s.vel.length() > 0.5 else s.forward()
				if part[5] in ["wrist", "slap"]:
					it.aim = way
					s.shot_way = way
				if f == 0 and part[5] == "stop":
					s.set_state(Skater.State.STOP)
				if f == 0 and part[5] == "shoot":
					s.shot_kind = {"wrist away": Match.WRIST, "slap away": Match.SLAP}.get(part[0], "")
					s.set_state(Skater.State.SHOOT)
				if f == 0 and part[5] == "down":
					s.pos = Vector3.ZERO      # (he has skated far out of any rink by now, and a floored body is kept inside the boards: HitReact)
				if f == 0 and part[5] in ["deke", "down"]:
					s.deke_dir = 1.0
					s.set_state(Skater.State.DEKE if part[5] == "deke" else Skater.State.DOWN)
				if (part[5] == "shoot" and f == int(Match.SHOOT_TIME / DT)) or (f == 0 and part[5] == "" and s.state != Skater.State.SKATE):
					s.set_state(Skater.State.SKATE)
				ev.clear()
				s.state_t += DT
				s.skate(it, DT, ev, Vector3(0, 0, 40))
				s.pos += s.vel * DT
				v.sync(s, DT)
				var Xi := v.global_transform.affine_inverse() * sk.global_transform
				var bp := Xi * sk.get_bone_global_pose(rig._stick)
				var d := bp.basis.y.normalized()
				var now := {}
				for h in ["r", "l"]:
					var p: Vector3 = (Xi * sk.get_bone_global_pose(rig._arm[h].hand)).origin
					var along := (p - bp.origin).dot(d)
					var off := (p - bp.origin - d * along).length()
					now["hand " + h] = p
					if part[0] == "glide" and f == 50:
						home[h] = off
					elif home.has(h) and part[5] != "down":      # (knocked down he lets go)
						_most(worst, "hand %s off the stick" % h, off - float(home[h]), HAND_OFF_SHAFT, part[0], f)
						_most(worst, "hand %s along the stick" % h, along, rig._len * 0.62, part[0], f)
				for g in ["r", "l"]:
					var p: Vector3 = (Xi * sk.get_bone_global_pose(rig._leg[g].hand)).origin
					now["skate " + g] = p
					if part[0] == "glide" and f == 50:
						low = p.y
					elif low > 0.0 and absf(s.lean) < 0.05 and part[5] != "down":
						_most(worst, "skate %s in the ice" % g, low - p.y, UNDER, part[0], f)
				for n in now:
					if part[5] == "down" and n.begins_with("hand"):
						continue              # (thrown up as he goes down)
					if prev.has(n) and not v._flipped:
						_most(worst, n + " jumps", (now[n] as Vector3).distance_to(prev[n]),
								SLAP_JUMP if part[0] == "slap away" and f < 6 else JUMP, part[0], f)
						if part[0] == "slap" and n.begins_with("skate"):
							legs.append((now[n] as Vector3).distance_to(prev[n]) / DT)
				if s.has_puck and was != Vector3.INF:
					_most(worst, "the puck jumps", (v.puck_shift - was).length(), PUCK_JUMP, part[0], f)
				was = v.puck_shift if s.has_puck else Vector3.INF
				if part[0] in ["wrist", "pass"] and f > 12:
					var heel := v.global_transform * (bp.origin + d * rig._len)
					var pk := s.blade() + v.puck_shift
					heel.y = 0.0
					pk.y = 0.0
					if part[0] == "wrist":      # drawn back from it, away from where the shot goes (#443)
						var back := (heel - pk).dot(s.shot_way)
						if f > 20 and f < 25:
							_most(worst, "the blade not behind the puck", back + 0.15, 0.0, part[0], f)
						heel -= s.shot_way * back
					if part[0] != "wrist" or not s.square_up():      # (past GREAT the slap's wind-up has it)
						_most(worst, "blade from the puck", heel.distance_to(pk), 0.24, part[0], f)
				prev = now
		var hand := "left stick" if side > 0.0 else "right stick"
		var mean := 0.0
		for x in legs:
			mean += float(x) / legs.size()
		if mean < LEGS:
			fails.append("%s: the legs move %.1f m/s under a wind-up at speed" % [hand, mean])
		if verbose:
			print("%s: legs %.2f m/s under the wind-up" % [hand, mean])
		for n in worst:
			var w: Array = worst[n]
			var line := "%s: %s %.3f (at most %.2f) in %s, frame %d" % [hand, n, w[0], w[1], w[2], w[3]]
			if verbose:
				print(line)
			if float(w[0]) > float(w[1]):
				fails.append(line)
		fails.append_array(_elbow(root, look, side, verbose))
	for l in fails:
		print("  FAIL ", l)
	print("MOTION %s %s" % [look, "ok" if fails.is_empty() else "%d failures" % fails.size()])


func _most(worst: Dictionary, n: String, x: float, limit: float, part: String, f: int) -> void:
	if not worst.has(n) or x - limit > float(worst[n][0]) - float(worst[n][1]):
		worst[n] = [x, limit, part, f]


# ---------------------------------------------------------------- the top arm while he strides with the puck (#453)
const ELBOW_JUMP := 0.025       # m a frame at 60, against the body, striding and gliding with the puck
const ELBOW_OVER_FROG := 0.30   # the frog's shoulder joints sit low in his body, under the hood: his elbow is level with what shows of the shoulder
const ELBOW_OVER := 0.15        # m over the shoulder (or the hand, where that is higher: the Druid's arms start low), on the steepest part of the stride (#509: it is level with it, Sean's drawings; 0.06 when it pointed down)
const ELBOW_TURN := 0.066       # ... and setting off, turning and skating backwards (the shoulder itself moves up to 2.3 cm), on a 1.8 m body (more on a bigger one); 0.064 the Realm Riftweaver as his arm stopped spinning, #513


## A look that stickhandles (StickHands) skating with the puck: the elbow of the arm on top of the stick neither flaps nor
## comes up to his shoulder. The failures.
func _elbow(root: Node3D, look: String, side: float, verbose: bool) -> Array[String]:
	var fails: Array[String] = []
	var v := SkaterView.new()
	root.add_child(v)
	v.setup(look, 0, Color.WHITE)
	if v._hands == null:
		v.queue_free()
		return fails
	var arm: Dictionary = v._deke_hands._arm.r
	var sk := v._skel
	var s := Skater.new()
	s.role = look.get_slice("_", 1)
	if not Skater.ROLES.has(s.role):       # (the Druid's penguin)
		s.role = "medium"
	s.look = look
	s.stick_side = side
	s.has_puck = true
	var ev: Array[Dictionary] = []
	var worst := {}
	var prev := Vector3.INF
	for part in [["standing", 40, Vector3.ZERO], ["setting off", 50, Vector3(0, 0, 1)], ["striding", 190, Vector3(0, 0, 1)],
			["gliding", 120, Vector3.ZERO], ["turning left", 60, Vector3(1, 0, 0.2)], ["turning right", 60, Vector3(-0.6, 0, 1)],
			["backwards", 90, Vector3(0, 0, -1)]]:
		var steady: bool = part[0] in ["striding", "gliding"]
		for f in int(part[1]):
			var it := Intent.new()
			it.move = part[2]
			it.backward = part[0] == "backwards"
			ev.clear()
			s.state_t += DT
			s.skate(it, DT, ev, Vector3(0, 0, 40))
			s.pos += s.vel * DT
			v.sync(s, DT)
			var Xi := v._mirror_node.global_transform.affine_inverse() * sk.global_transform    # (without his lean into a turn)
			var el := Xi * sk.get_bone_global_pose(arm.lo).origin
			var sh := Xi * sk.get_bone_global_pose(arm.up).origin
			if prev != Vector3.INF and v._hands.weight > 0.999 and not v._flipped:
				_most(worst, "the top elbow jumps" if steady else "the top elbow jumps, turning", el.distance_to(prev),
						ELBOW_JUMP if steady else ELBOW_TURN * maxf(v._deke_hands._size, 1.0), part[0], f)
				if steady:
					_most(worst, "the top elbow over his shoulder", el.y - maxf(sh.y, (Xi * sk.get_bone_global_pose(arm.hand).origin).y), ELBOW_OVER_FROG if look.contains("greenskins_druid") else ELBOW_OVER, part[0], f)
			prev = el
			if f % 20 == 10:          # paused (no time passes): he stays as he was
				v.sync(s, 0.0)
				_most(worst, "the top elbow jumps as the game is paused", (v._mirror_node.global_transform.affine_inverse() * sk.global_transform
						* sk.get_bone_global_pose(arm.lo).origin).distance_to(el), 0.005, part[0], f)
	for n in worst:
		var w: Array = worst[n]
		var line := "%s: %s %.3f (at most %.3f) in %s, frame %d" % ["left stick" if side > 0.0 else "right stick", n, w[0], w[1], w[2], w[3]]
		if verbose:
			print(line)
		if float(w[0]) > float(w[1]):
			fails.append(line)
	v.queue_free()
	return fails


# ---------------------------------------------------------------- every bone keeps its size (#453, #454)
## [name, seconds, what he does]: once round takes about 9 s, long enough for the old rounding to show on every look.
const SIZE_PLAN := [["carry", 0.3, ""], ["deke", 0.38, "deke"], ["carry", 0.2, ""], ["deke the other way", 0.38, "deke_l"],
		["toe drag", 0.4, "toe"], ["carry", 0.15, ""], ["across", 0.5, "across"], ["carry", 0.15, ""],
		["shield", 0.4, "shield"], ["carry", 0.15, ""], ["wrist wind-up", 0.5, "wrist"], ["wrist shot", 0.3, "shoot"],
		["carry", 0.2, ""], ["slap wind-up", 0.8, "slap"], ["slap shot", 0.3, "shoot"]]
const SIZE_ROUNDS := 2


func _sizes(one: String, part: String) -> void:
	var looks := _looks(one, part)
	var bad := 0
	var n := 0
	var root := Node3D.new()
	get_root().add_child(root)
	for i in looks.size():
		n += 1
		for side in [1.0, -1.0]:
			var off := _size_off(root, looks[i], side)
			if float(off[0]) > SIZE_OFF:
				bad += 1
				print("  FAIL %s, %s: %d bones off their rest size, first %s in %s after %.1f s; at worst %s, %.0f%% off (at most %.0f%%)" % [
						looks[i], "left stick" if side > 0.0 else "right stick", off[5], off[1], off[2], off[3], off[4], float(off[0]) * 100.0, SIZE_OFF * 100.0])
			for l in _elbow(root, looks[i], side, false):
				bad += 1
				print("  FAIL %s, %s" % [looks[i], l])
	if n == 0:
		bad += 1
		print("  FAIL no look to check")
	print("SIZES %d looks %s" % [n, "ok" if bad == 0 else "%d failures" % bad])
	quit(0 if bad == 0 else 1)


## The worst any bone of the look got off its rest size: [share, the first bone over, in what, when, the worst bone, how many].
func _size_off(root: Node3D, look: String, side: float) -> Array:
	var dt := 1.0 / SIZE_RATE
	var v := SkaterView.new()
	root.add_child(v)
	v.setup(look, 0, Color.WHITE)
	var sk := v._skel
	# a size or a place a clip moves itself (the Ranger's arrow, the hips, the stick) is the clip's
	var moved := {}
	for clip in v._player.get_animation_list():
		var an := v._player.get_animation(clip)
		for t in an.get_track_count():
			var bone := String(an.track_get_path(t).get_concatenated_subnames())
			if an.track_get_type(t) in [Animation.TYPE_SCALE_3D, Animation.TYPE_POSITION_3D]:
				moved[[an.track_get_type(t), bone]] = true
	var s := Skater.new()
	s.role = look.get_slice("_", 1)
	if not Skater.ROLES.has(s.role):
		s.role = "medium"
	s.look = look
	s.stick_side = side
	var ev: Array[Dictionary] = []
	var it := Intent.new()
	it.move = Vector3(0, 0, 1)
	var out := [0.0, "", "", 0.0, "", 0]
	var over := {}
	var time := 0.0
	for step in SIZE_PLAN.size() * SIZE_ROUNDS:
		var plan: Array = SIZE_PLAN[step % SIZE_PLAN.size()]
		var what: String = plan[2]
		s.has_puck = what != "shoot"
		s.slap_t = -1.0
		s.dangle = {"toe": Skater.DANGLE_TOE, "across": Skater.DANGLE_ACROSS, "shield": Skater.DANGLE_SHIELD}.get(what, 0)
		s.deke_dir = -1.0 if what == "deke_l" else 1.0
		s.shot_kind = (Match.SLAP if String(plan[0]).begins_with("slap") else Match.WRIST) if what == "shoot" else ""
		s.set_state({"deke": Skater.State.DEKE, "deke_l": Skater.State.DEKE, "shoot": Skater.State.SHOOT}.get(what, Skater.State.SKATE))
		var u := 0.0
		while u < float(plan[1]):
			u += dt
			time += dt
			s.charge = clampf(u / 0.5, 0.0, 1.0) if what in ["wrist", "slap"] else -1.0
			s.shot_way = s.forward().rotated(Vector3.UP, 1.0 if step % 2 == 0 else -1.0)      # (#443: across him, one way and the other)
			s.charge_t = u if what in ["wrist", "slap"] else -1.0
			if what == "slap" and u > 0.5:
				s.slap_t = u - 0.5
			s.dangle_t = u if s.dangle != 0 else -1.0
			var to_f := Skater.HAND_F
			var to_z := s.carry_z()
			match what:
				"toe": to_z = Match.toe_z(s)
				"across": to_f = -(Match.BACKHAND + Match.BACKHAND_REACH)
				"shield": to_z = Match.shield_z(s)
			s.hand_f = move_toward(s.hand_f, to_f, dt * 5.0)
			s.hand_z = move_toward(s.hand_z, to_z, dt * 5.0)
			ev.clear()
			s.state_t += dt
			s.skate(it, dt, ev, Vector3(0, 0, 40))
			s.pos = Vector3.ZERO
			v.sync(s, dt)
			for b in sk.get_bone_count():
				var bone := String(sk.get_bone_name(b))
				var rest := sk.get_bone_rest(b)
				var far := 0.0
				if not moved.has([Animation.TYPE_SCALE_3D, bone]):
					var a := sk.get_bone_pose_scale(b)
					var r := rest.basis.get_scale()
					far = maxf(absf(a.x / r.x - 1.0), maxf(absf(a.y / r.y - 1.0), absf(a.z / r.z - 1.0)))
				if not moved.has([Animation.TYPE_POSITION_3D, bone]) and rest.origin.length() > 1e-4:
					far = maxf(far, sk.get_bone_pose_position(b).distance_to(rest.origin) / rest.origin.length())
				if not is_finite(far):
					far = 1e9
				if far > SIZE_OFF:
					if over.is_empty():
						out[1] = bone
						out[2] = plan[0]
						out[3] = time
					over[bone] = true
				if far > float(out[0]):
					out[0] = far
					out[4] = bone
	out[5] = over.size()
	v.queue_free()
	return out


func _looks(one: String, part: String) -> Array[String]:
	var all: Array[String] = []
	for f in DirAccess.get_files_at(Skins.ORIGINAL_DIR) + DirAccess.get_files_at(Skins.DIR):
		if f.ends_with(".json") and f.get_basename().get_slice("_", 0) in ["realm", "greenskins"] and (one == "" or f.get_basename() == one):
			all.append(f.get_basename())
	var out: Array[String] = []
	for i in all.size():
		if i % maxi(int(part.get_slice("/", 1)), 1) == int(part.get_slice("/", 0)) - 1:
			out.append(all[i])
	return out


# ---------------------------------------------------------------- both hands on the stick, every look (#463)
const HAND_OFF := 0.17          # m from the wrist to the shaft at most (a grip is 0.04 to 0.08)
const HANDS_ELBOW := 0.182      # m a frame at 60 an elbow moves against its shoulder at most, skating (#443: 0.18; the first Greenskin Druid turning back out of a slap: 0.181; #509: 0.14; the elbows are up and out, with further to go) ...
const HANDS_QUICK := 0.22       # ... and in a deke, a dangle or a check (over in a sixth of a second: the shoulder itself goes 0.19 a frame; the paladin's check clip itself 0.18)
const HANDS_BULWARK := 0.265    # ... the Greenskins Bulwark's (the original model) in a check: 0.25 to 0.26 at most moments of the puck's swing, before #513 too, when
                                # the plan happened to check at one of the others
const HANDS_FACE := 0.02        # m nearer his face the stick may be than the clip has it (where that is nearer than TwoHands.HEAD_CLEAR)
const HANDS_APART := 0.33       # of the stick: the owner's photos, "one hand is near the top of the shaft and the dominant hand is about 1/3 of the way down" ...
const HANDS_NEAR := 0.10        # ... and this much nearer each other at most, skating, stopping and in a deke
const HANDS_TOP := 0.17         # of the stick: the top hand no further down it than this (it rides down as the stick swings over the puck)
const HANDS_SETTLE := 10        # frames into a move, by when the one before has faded out: the two above count from here
const HANDS_FAST := ["deke", "deke_l", "toe", "across", "shield", "out"]
## (The real skating's look, the Monk, has no TwoHands: the owner approved him as he is. Not held to this: his elbows in a
## deke, 0.27, and his dangles: the lower hand 0.23 off in the toe drag and the shield, an elbow 0.27.)
## [name, frames, the way he wants to go, what he does]; each with the puck and without
const HANDS_PLAN := [["standing", 40, Vector3.ZERO, ""], ["setting off", 50, Vector3(0, 0, 1), ""], ["curving left", 70, Vector3(1, 0, 0.2), ""],
		["curving right", 100, Vector3(-1, 0, 0.0), ""], ["straight on", 50, Vector3(0, 0, 1), ""], ["hockey stop", 30, Vector3.ZERO, "stop"],
		["standing after it", 40, Vector3.ZERO, ""], ["straight on 2", 60, Vector3(0, 0, 1), ""], ["deke +1", 27, Vector3(0, 0, 1), "deke"],
		["after deke +1", 30, Vector3(0, 0, 1), ""], ["deke -1", 27, Vector3(0, 0, 1), "deke_l"], ["after deke -1", 30, Vector3(0, 0, 1), ""],
		["gliding", 60, Vector3.ZERO, ""], ["check", 20, Vector3(0, 0, 1), "check"], ["after the check", 20, Vector3(0, 0, 1), ""],
		["backhand wind-up", 32, Vector3(0, 0, 1), "wrist"], ["backhand", 20, Vector3(0, 0, 1), "shoot"], ["after the backhand", 30, Vector3(0, 0, 1), ""],
		["across wind-up", 32, Vector3(0, 0, 1), "wrist"], ["across shot", 20, Vector3(0, 0, 1), "shoot"], ["after the shot across", 30, Vector3(0, 0, 1), ""],
		["slap round wind-up", 68, Vector3(0, 0, 1), "slap"], ["slap round", 20, Vector3(0, 0, 1), "shoot"], ["after the slap round", 40, Vector3(0, 0, 1), ""],
		["wrist wind-up", 40, Vector3(0, 0, 1), "wrist"], ["wrist shot", 20, Vector3(0, 0, 1), "shoot"], ["after the shot", 30, Vector3(0, 0, 1), ""],
		["slap wind-up", 68, Vector3(0, 0, 1), "slap"], ["slap shot", 20, Vector3(0, 0, 1), "shoot"], ["after the slap", 30, Vector3(0, 0, 1), ""],
		["one-timer ready", 40, Vector3(0, 0, 1), "one"], ["straight on 3", 30, Vector3(0, 0, 1), ""], ["toe drag", 25, Vector3(0, 0, 1), "toe"],
		["out of the toe drag", 20, Vector3(0, 0, 1), "out"], ["puck across", 30, Vector3(0, 0, 1), "across"], ["back from across", 20, Vector3(0, 0, 1), "out"],
		["shield", 25, Vector3(0, 0, 1), "shield"], ["out of the shield", 20, Vector3(0, 0, 1), "out"]]


func _both_hands(one: String, part: String, verbose: bool) -> void:
	var root := Node3D.new()
	get_root().add_child(root)
	var bad := 0
	var n := 0
	var looks := _looks(one, part)
	for look in looks:
		if look.contains("goalie"):        # (his other hand is the catching glove: never on the stick)
			continue
		n += 1
		for side in [1.0, -1.0]:
			for puck in [true, false]:
				var worst := _hands_off(root, look, side, puck)
				var who := "%s, %s, %s" % [look, "left stick" if side > 0.0 else "right stick", "with the puck" if puck else "without"]
				var line := ""
				for m in worst:
					var w: Array = worst[m]
					line += "  %s %.2f" % [m, w[0]]
					if float(w[0]) > float(w[1]):
						bad += 1
						print("  FAIL %s: %s %.3f m (at most %.2f) %s, frame %d" % [who, m, w[0], w[1], w[2], w[3]])
				if verbose:
					print(who, ":", line)
	if looks.is_empty():
		bad += 1
	print("HANDS %d looks %s" % [n, "ok" if bad == 0 else "%d failures" % bad])
	quit(0 if bad == 0 else 1)


## What of him was furthest from where it should be, move by move: {move: [m, the limit, what, frame]}.
func _hands_off(root: Node3D, look: String, side: float, puck: bool) -> Dictionary:
	var v := SkaterView.new()
	root.add_child(v)
	v.setup(look, 0, Color.WHITE)
	var alone := SkaterView.new()      # as the clips have him: how near his face the stick comes by itself
	root.add_child(alone)
	alone.setup(look, 0, Color.WHITE)
	var as_told := SkaterView.no_two
	var rig := v._deke_hands
	var sk := v._skel
	var s := Skater.new()
	s.role = look.get_slice("_", 1)
	if not Skater.ROLES.has(s.role):
		s.role = "medium"
	s.look = look
	s.stick_side = side
	s.has_puck = puck
	var ev: Array[Dictionary] = []
	var worst := {}
	var prev := {}
	for step in HANDS_PLAN:
		var what: String = step[3]
		s.deke_dir = -1.0 if what == "deke_l" else 1.0
		s.set_state({"stop": Skater.State.STOP, "deke": Skater.State.DEKE, "deke_l": Skater.State.DEKE, "check": Skater.State.CHECK, "shoot": Skater.State.SHOOT}.get(what, Skater.State.SKATE))
		s.shot_kind = (Match.SLAP if String(step[0]).begins_with("slap") else Match.WRIST) if what == "shoot" else ""
		s.has_puck = puck and not what in ["shoot", "one"]
		s.one_timer = what == "one"
		s.dangle = {"toe": Skater.DANGLE_TOE, "across": Skater.DANGLE_ACROSS, "shield": Skater.DANGLE_SHIELD}.get(what, 0) if puck else 0
		var to := {"toe": Vector2(Skater.HAND_F, Match.toe_z(s)), "across": Vector2(-Match.BACKHAND - Match.BACKHAND_REACH, s.carry_z()),
				"shield": Vector2(Skater.HAND_F, Match.shield_z(s))}.get(what if puck else "", Vector2(Skater.HAND_F, s.carry_z())) as Vector2
		var it := Intent.new()
		it.move = step[2]
		for f in int(step[1]):
			s.charge = Match.meter(f * DT) if what in ["wrist", "slap"] and puck else -1.0      # (at the game's own pace)
			s.charge_t = f * DT if s.charge >= 0.0 else -1.0
			s.slap_t = f * DT - Match.FILL if what == "slap" and f * DT >= Match.FILL and puck else -1.0
			if what in ["wrist", "slap"]:      # (#443: to the backhand, across him, or straight ahead)
				var name := String(step[0])
				var turn := -1.1 if name.begins_with("back") or name.begins_with("slap round") else 1.1 if name.begins_with("across") else 0.0
				it.aim = Vector3(0, 0, 1).rotated(Vector3.UP, turn * side)
				s.shot_way = it.aim if puck else Vector3.ZERO
			s.dangle_t = f * DT if s.dangle != 0 else -1.0
			s.hand_f = move_toward(s.hand_f, to.x, DT * 5.0)
			s.hand_z = move_toward(s.hand_z, to.y, DT * 5.0)
			ev.clear()
			s.state_t += DT
			s.skate(it, DT, ev, Vector3(0, 0, 40))
			s.pos = Vector3.ZERO
			v.sync(s, DT)
			if v._two != null:
				SkaterView.no_two = true
				alone.sync(s, DT)
				SkaterView.no_two = as_told
				var least := minf(_face_clear(alone, v._two), TwoHands.HEAD_CLEAR * rig._size)
				_most(worst, step[0] + " (face)", least - _face_clear(v, v._two), HANDS_FACE, "nearer his face the stick is than in the clip", f)
			var bp := sk.get_bone_global_pose(rig._stick)
			var m := sk.global_transform.basis.y.length()
			var d := bp.basis.y.normalized()
			if what in ["", "stop", "deke", "deke_l"] and f >= HANDS_SETTLE:
				var top := (sk.get_bone_global_pose(rig._arm.r.hand).origin - bp.origin).dot(d) * m / rig._len
				var low := (sk.get_bone_global_pose(rig._arm.l.hand).origin - bp.origin).dot(d) * m / rig._len
				_most(worst, step[0] + " (apart)", HANDS_APART - (low - top), HANDS_NEAR, "(of the stick) nearer each other the hands are than a third of it", f)
				_most(worst, step[0] + " (top)", top, HANDS_TOP, "(of the stick) the top hand from its end", f)
			for h in ["r", "l"]:
				var p := sk.get_bone_global_pose(rig._arm[h].hand).origin - bp.origin
				var along := clampf(p.dot(d) * m, 0.0, rig._len)
				if v._real and what in HANDS_FAST and not what.begins_with("deke"):
					continue
				_most(worst, step[0], (p * m - d * along).length(), HAND_OFF, "the %s hand from the stick" % ("top" if h == "r" else "lower"), f)
				var el := (v._mirror_node.global_transform.affine_inverse() * sk.global_transform).basis \
						* (sk.get_bone_global_pose(rig._arm[h].lo).origin - sk.get_bone_global_pose(rig._arm[h].up).origin)
				if prev.has(h) and not v._flipped and what != "shoot" and not (v._real and what in HANDS_FAST):
					_most(worst, step[0] + " (elbow)", el.distance_to(prev[h]), (HANDS_BULWARK if what == "check" and look == "greenskins_bulwark" else HANDS_QUICK) if what in HANDS_FAST + ["check"] else HANDS_ELBOW, "the %s elbow in a frame" % ("top" if h == "r" else "lower"), f)
				prev[h] = el
	v.queue_free()
	alone.queue_free()
	return worst


## How far the stick, its modelled top end too, is from his face (m).
func _face_clear(v: SkaterView, two: TwoHands) -> float:
	var rig := v._deke_hands
	var sk := v._skel
	var m := sk.global_transform.basis.y.length()
	var bp := sk.get_bone_global_pose(rig._stick)
	var d := bp.basis.y.normalized()
	var face := (sk.get_bone_global_pose(rig._head).origin + sk.get_bone_global_pose(rig._face).origin) * 0.5
	return two._clear(face, bp.origin + d * rig._len / m, d, 1.0 / m).length() * m


# ---------------------------------------------------------------- from a left turn into a right one, every look (#513)
## [name, frames, the way he wants to go]; each with the puck and without, on both stick sides
const TURNS_PLAN := [["setting off", 90, Vector3(0, 0, 1)], ["left", 45, Vector3(1, 0, 0.3)], ["right", 45, Vector3(-1, 0, 0.3)],
		["left again", 30, Vector3(1, 0, 0.3)], ["right again", 30, Vector3(-1, 0, 0.3)], ["flick left", 12, Vector3(1, 0, 0.3)],
		["flick right", 12, Vector3(-1, 0, 0.3)], ["flick left 2", 12, Vector3(1, 0, 0.3)], ["flick right 2", 12, Vector3(-1, 0, 0.3)],
		["straight", 50, Vector3(0, 0, 1)], ["gliding", 30, Vector3.ZERO], ["left from a glide", 40, Vector3(1, 0, 0.0)],
		["right from a glide", 40, Vector3(-1, 0, 0.0)], ["straight 2", 40, Vector3(0, 0, 1)]]

## m a frame at 60 on a 1.8 m body, at most (in brackets the Monk's own; before #513 the others' worst). The blade's is the hop
## over the puck; a hand's goes with it. The arms' own turns are degrees a frame (24 the Monk's upper arm before; others' forearms went
## right round, 180), a twitch how much that turn changes from one frame to the next.
const TURNS_MOST := {"head": 0.06, "skate": 0.12, "knee": 0.075, "elbow": 0.12, "hand": 0.17, "blade": 0.19,
		"upper arm": 28.0, "forearm": 28.0, "wrist": 28.0, "twitch": 30.0}      # (0.042, 0.112, 0.065, 0.07, 0.086, 0.105; 0.345, 0.233, 0.254, 0.419, 0.223, 0.256)


func _turns(one: String, part: String, verbose: bool) -> void:
	var root := Node3D.new()
	get_root().add_child(root)
	var n := 0
	var bad := 0
	for look in _looks(one, part):
		if look.contains("goalie"):
			continue
		n += 1
		var all := {}
		for side in [1.0, -1.0]:
			for puck in [true, false]:
				var got := _turn_jumps(root, look, side, puck, verbose)
				for k in got:
					if not all.has(k) or float(got[k][0]) > float(all[k][0]):
						all[k] = got[k]
		var line := "TURN %-34s" % look
		for k in all:
			line += " %s %.3f (%s %d)" % [k, all[k][0], all[k][1], all[k][2]]
			if float(all[k][0]) > float(TURNS_MOST[k]):
				bad += 1
				print("  FAIL %s: its %s moves %.3f (m, or degrees) in a frame (at most %.3f) in %s, frame %d" % [look, k, all[k][0], TURNS_MOST[k], all[k][1], all[k][2]])
		if verbose or one != "":
			print(line)
	if n == 0:
		bad += 1
	print("TURNS %d looks %s" % [n, "ok" if bad == 0 else "%d failures" % bad])
	quit(0 if bad == 0 else 1)


## How far each of him moves in one frame at most, against his body, m on a 1.8 m body: {what: [m, move, frame]}.
func _turn_jumps(root: Node3D, look: String, side: float, puck: bool, verbose: bool) -> Dictionary:
	var v := SkaterView.new()
	root.add_child(v)
	v.setup(look, 0, Color.WHITE)
	var rig := v._deke_hands
	var sk := v._skel
	var s := Skater.new()
	s.role = look.get_slice("_", 1)
	if not Skater.ROLES.has(s.role):
		s.role = "medium"
	s.look = look
	s.stick_side = side
	s.has_puck = puck
	var ev: Array[Dictionary] = []
	var bones := {"hand": [rig._arm.r.hand, rig._arm.l.hand], "elbow": [rig._arm.r.lo, rig._arm.l.lo],
			"skate": [rig._leg.r.hand, rig._leg.l.hand], "knee": [rig._leg.r.lo, rig._leg.l.lo], "head": [rig._head]}
	var worst := {}
	var prev := {}
	var spun := {}
	var rates := {}
	for step in TURNS_PLAN:
		var it := Intent.new()
		it.move = step[2]
		for f in int(step[1]):
			ev.clear()
			s.state_t += DT
			s.skate(it, DT, ev, Vector3(0, 0, 40))
			s.pos = Vector3.ZERO
			v.sync(s, DT)
			var X := v._mirror_node.global_transform.affine_inverse() * sk.global_transform
			var now := {}
			for k in bones:
				for i in bones[k].size():
					now["%s %d" % [k, i]] = X * sk.get_bone_global_pose(bones[k][i]).origin
			var bp := X * sk.get_bone_global_pose(rig._stick)
			now["blade 0"] = bp.origin + bp.basis.y.normalized() * rig._len
			for k in now:
				if prev.has(k) and step[0] != "setting off" and not v._flipped:
					var d := (now[k] as Vector3).distance_to(prev[k]) / rig._size
					var g: String = k.get_slice(" ", 0)
					if verbose and d > 0.06:
						print("  %s side %d puck %s: %s %.3f, %s frame %d cross %.2f act %.2f lean %.2f" % [look, side, puck, k, d, step[0], f, v._w.cross, v._w.act, s.lean])
					if not worst.has(g) or d > float(worst[g][0]):
						worst[g] = [d, step[0], f]
			prev = now
			# ... and how far each part of his arms turns, degrees: spinning in its place it goes nowhere
			for h in ["r", "l"]:
				for b in [["upper arm", rig._arm[h].up], ["forearm", rig._arm[h].lo], ["wrist", rig._arm[h].hand]]:
					var q := DekeHands._quat((X * sk.get_bone_global_pose(b[1])).basis)
					var key: String = b[0] + " " + h
					if spun.has(key) and step[0] != "setting off" and not v._flipped:
						var deg := rad_to_deg(q.angle_to(spun[key]))
						if verbose and deg > 12.0:
							print("  %s side %d puck %s: %s turns %.0f, %s frame %d cross %.2f lean %.2f" % [look, side, puck, key, deg, step[0], f, v._w.cross, s.lean])
						if not worst.has(b[0]) or deg > float(worst[b[0]][0]):
							worst[b[0]] = [deg, step[0], f]
						# a twitch: turning one way and at once another, degrees a frame more or less than the frame before
						var turn: Quaternion = q * (spun[key] as Quaternion).inverse()
						if turn.w < 0.0:
							turn = -turn
						var rate := turn.get_axis() * turn.get_angle() if deg > 0.01 else Vector3.ZERO
						if rates.has(key):
							var jerk := rad_to_deg(rate.distance_to(rates[key]))
							if verbose and jerk > 12.0:
								print("  %s side %d puck %s: %s twitches %.0f, %s frame %d cross %.2f lean %.2f" % [look, side, puck, key, jerk, step[0], f, v._w.cross, s.lean])
							if not worst.has("twitch") or jerk > float(worst.twitch[0]):
								worst["twitch"] = [jerk, step[0], f]
						rates[key] = rate
					spun[key] = q
	v.queue_free()
	return worst
