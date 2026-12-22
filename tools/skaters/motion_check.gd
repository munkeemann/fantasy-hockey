extends SceneTree
## Dev tool (headless, no window): skates a look through the real sim and the game's own view, move after move, and
## measures what a picture can't show (tickets 442 to 446): both hands on the stick every frame, nothing jumping from one
## frame to the next (hands, skates, the puck as drawn), also from a wind-up into a deke, a stop or a fall, the skates
## out of the ice, the blade at the puck while a shot is drawn, the legs moving under it.
##   Godot_console --headless --path . --script res://tools/skaters/motion_check.gd -- --look=realm_monk [--verbose=1]
## Ends with "MOTION ok" or the failures.

const DT := 1.0 / 60.0
const HAND_OFF_SHAFT := 0.03    # m: how much further from the shaft a hand may be than in the glide
const JUMP := 0.17              # m a frame: the most a hand or a skate moves against the body
const SLAP_JUMP := 0.40         # ... and in the slap's own swing: the hands really are that fast there
const PUCK_JUMP := 0.07         # ... and the puck as drawn, against the sim's
const UNDER := 0.03             # m a skate's ankle may be lower than in the glide
const LEGS := 0.8               # m/s: the least the skates move against the body winding up at speed

var _done := false


func _process(_d: float) -> bool:
	if _done:
		return true
	_done = true
	var look := "realm_monk"
	var verbose := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--look="):
			look = a.get_slice("=", 1)
		verbose = verbose or a == "--verbose=1"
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
				s.charge_t = u if part[5] in ["wrist", "slap"] else -1.0
				s.slap_t = (f - 45) * DT if part[5] == "slap" and f >= 45 else -1.0
				s.pass_charge = clampf(u, 0.0, 1.0) if part[5] == "pass" else -1.0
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
	for l in fails:
		print("  FAIL ", l)
	print("MOTION %s %s" % [look, "ok" if fails.is_empty() else "%d failures" % fails.size()])


func _most(worst: Dictionary, n: String, x: float, limit: float, part: String, f: int) -> void:
	if not worst.has(n) or x - limit > float(worst[n][0]) - float(worst[n][1]):
		worst[n] = [x, limit, part, f]
