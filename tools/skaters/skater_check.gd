extends SceneTree
## Headless check of the skater views (no window):
##   Godot_console --headless --path . --script res://tools/skaters/skater_check.gd -- --check
## Every look loads through SkaterView (not the fallback capsule), has every clip, and sync() runs through every
## state (both stick sides, both carve and deke directions) with finite bone poses; while skating, the stick's blade
## heel lies on the ice within reach of Skater.blade() (the puck sits on the blade 0.14 m from its heel), and through a
## deke both ways the drawn blade stays on the puck as it goes out and back (its DEKE line; #44), and on a dangle's
## puck across on the backhand (#218, the DEKE line's "across"), pulled in by the toe drag and out beside the skates
## in the shield (#414: "toe", "shield"). A missing look must
## fall back to the capsule without errors. Every skater (not the goalies) has the block on one knee (#154): held down,
## the stick's blade heel lies on the ice and no bone goes through it (its BLOCK line).

const LOOKS := ["realm_heavy", "realm_medium", "realm_light", "realm_goalie",
		"greenskins_heavy", "greenskins_medium", "greenskins_light", "greenskins_goalie",
		"realm_ranger", "greenskins_ranger",   # the Ranger (#115)
		"realm_paladin", "greenskins_paladin",   # the Paladin (#123)
		"realm_sorcerer", "greenskins_sorcerer",   # the Sorcerer (#126)
		"realm_druid", "greenskins_druid",   # the Druid (#141)
		"realm_penguin", "greenskins_penguin",   # the Druid's penguin (ticket 164)
		"realm_cleric", "greenskins_cleric",   # the Cleric (#175)
		"realm_rogue", "greenskins_rogue",   # the Rogue (#174)
		"greenskins_rogue_lass",   # the Greenskins Rogue's second look, the goblin lass (#361)
		"realm_monk", "greenskins_monk",   # the Monk (#173)
		"realm_bulwark", "greenskins_bulwark", "realm_riftweaver", "greenskins_riftweaver", "realm_bard", "greenskins_bard"]   # (#503: not checked before)
## Looks whose model and clips are checked (#439: the Dragon-Knight's breath clip) but not the stickhandling: his
## two-handed battle-axe hold (#438) has the bottom hand under the shaft, not the photo's carry _check_carry holds to.
const CLIP_ONLY_LOOKS := ["realm_dragon", "greenskins_dragon"]
const LOW := "_lowpoly"     # the low-poly models (#503) are checked as their originals are, those that are built
const ROLE_OF := {"penguin": "druid"}    # a look's class when its name doesn't say it (ticket 164: the Druid's penguin)
const SKATER_CLIPS := ["idle", "skate_stride", "skate_glide", "crossover", "crossover_r", "hockey_stop", "shoot_windup",
		"shoot_release", "one_timer_ready", "check", "deke", "deke_l", "spin", "spin_r", "poke", "fall", "getup",
		"celebrate"]
const GOALIE_CLIPS := ["goalie_stance", "goalie_butterfly", "goalie_save", "goalie_save_r", "goalie_glove",
		"goalie_blocker", "goalie_pad_l", "goalie_pad_r", "goalie_five"]   # the save moves: #104
const DT := 1.0 / 60.0

var fails := 0
var _done := false


func _process(_delta: float) -> bool:
	if _done:
		return true
	_done = true
	_run()
	return false


func _run() -> void:
	Settings.put("models", "original")     # (each look as it is asked for: <look> the original, <look>_lowpoly the low-poly one, #527)
	var root := Node3D.new()
	get_root().add_child(root)
	if "--falls" in OS.get_cmdline_user_args():      # (only the ragdoll, while working on it)
		_check_falls(root)
		print("CHECK %s (%d failures)" % ["ok" if fails == 0 else "FAILED", fails])
		quit(0 if fails == 0 else 1)
		return
	for look in _looks(LOOKS + CLIP_ONLY_LOOKS):
		_check_look(root, look)
	# a look that does not exist: the capsule, and sync still runs
	var v := SkaterView.new()
	root.add_child(v)
	v.setup("nowhere_medium", 1, Color(1.0, 0.45, 0.1))
	var s := _skater("medium", 1)
	for st in Skater.State.values():
		s.set_state(st)
		v.sync(s, DT)
	_expect(v.fallback, "missing look falls back to the capsule")
	_check_shift(root)
	_check_mirrors(root)
	_check_carry(root)
	_check_hits(root)
	_check_cross(root)
	_check_falls(root)
	_check_tail(root)
	_check_snow(root)
	print("CHECK %s (%d failures)" % ["ok" if fails == 0 else "FAILED", fails])
	quit(0 if fails == 0 else 1)


## The looks to check, each with its low-poly model: all of them, or with --part=2/4 every fourth from the second on (the parts side by
## side are the whole check), or with --look=lowpoly those with that in their names.
func _looks(all: Array) -> Array:
	var out := []
	for look in all:
		out.append(look)
		if ResourceLoader.exists("res://assets/skaters/%s.glb" % (look + LOW)):
			out.append(look + LOW)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			var p := a.trim_prefix("--part=").split("/")
			out = range(int(p[0]) - 1, out.size(), int(p[1])).map(func(i): return out[i])
		elif a.begins_with("--look="):
			out = out.filter(func(l): return String(l).contains(a.trim_prefix("--look=")))
	return out


## Stickhandling (ticket 245: scripts/view/stick_hands.gd), for every look built with the hip carry, both stick sides:
## standing, gliding and striding with the puck, the puck is drawn within StickHands.SWING of the sim's (well inside a
## stick check's reach, Match.STICK_R), the blade's middle is beside the drawn puck, its heel on the ice but for the hop
## over the puck, both hands are on the shaft (the bottom one about two fifths of the way down, #509), and through a wind-up, a
## shot, a deke, a dangle and a check and back no hand jumps (its fastest frame, in the skater's own frame: the shot's own swing moves a hand some 0.16 m
## a frame, a hand popping off the shaft and back 0.2 m and more).
func _check_carry(root: Node3D) -> void:
	for look in _looks(LOOKS):
		var v := SkaterView.new()
		root.add_child(v)
		v.setup(look, 0, Color(0.2, 0.55, 1.0))
		if v.fallback or v._hands == null:
			v.queue_free()
			continue
		var skel := v._model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var stick := skel.find_bone("fb_stick")
		var info: Dictionary = JSON.parse_string(FileAccess.open("res://assets/skaters/%s.json" % look, FileAccess.READ).get_as_text())
		var stick_len: float = info.get("stick_len", 1.0)
		var size: float = float(info.get("height", 1.8)) / 1.8
		var blade := _blade_points(v._model, skel, stick, stick_len)
		for side in [1.0, -1.0]:
			var s := _skater(String(ROLE_OF.get(look.get_slice("_", 1), look.get_slice("_", 1))), 0)
			s.stick_side = side
			s.has_puck = true
			var worst := {"shift": 0.0, "blade": 0.0, "low": 0.0, "high": 0.0, "top": 0.0, "bottom": 0.0, "jump": 0.0, "through": 0.0, "over": 1.0, "under": 1.0}
			var grips := []
			var plan := [
				["stand", 60, {"vel": Vector3.ZERO, "push": 0.0}],
				["stride", 100, {"vel": Vector3(0, 0, 8), "push": 1.0}],
				["glide", 80, {"vel": Vector3(0, 0, 7), "push": 0.0}],
				["wind-up", 30, {"charge": 0.0}],
				["shot", 18, {"state": Skater.State.SHOOT, "charge": -1.0}],
				["glide", 30, {"state": Skater.State.SKATE}],
				["deke", 27, {"state": Skater.State.DEKE, "deke_dir": 1.0}],
				["glide", 30, {"state": Skater.State.SKATE}],
				["across", 30, {"hand_f": -(Match.BACKHAND + Match.BACKHAND_REACH), "hand_z": Match.backhand_z(s)}],
				["glide", 30, {"hand_f": Skater.HAND_F, "hand_z": s.carry_z()}],
				["check", 30, {"state": Skater.State.CHECK}],
				["glide", 30, {"state": Skater.State.SKATE}],
			]
			var last := {}
			for step in plan:
				var hand0 := Vector2(s.hand_f, s.hand_z)
				for k in step[2]:
					if k == "state":
						s.set_state(step[2][k])
					else:
						s.set(k, step[2][k])
				for i in int(step[1]):
					s.state_t = i * DT
					if s.charge >= 0.0:
						s.charge = minf(1.0, s.charge + DT * 1.5)
					if s.push > 0.0:
						s.stride = fposmod(s.stride + DT * 1.4, 1.0)
					if step[2].has("hand_f"):         # the puck goes over there as fast as the game takes it (Match.ACROSS_TIME), not in one frame
						var over := smoothstep(0.0, 1.0, minf(1.0, (i + 1) * DT / Match.ACROSS_TIME))
						s.hand_f = lerpf(hand0.x, step[2].hand_f, over)
						s.hand_z = lerpf(hand0.y, step[2].hand_z, over)
					v.sync(s, DT)
					var gt := skel.global_transform
					var bp := skel.get_bone_global_pose(stick)
					var top := gt * bp.origin
					var heel := gt * (bp * Vector3(0.0, stick_len / gt.basis.y.length(), 0.0))
					var d := (heel - top).normalized()
					var carried: bool = step[0] in ["stand", "stride", "glide"] and v._hands.weight > 0.999
					worst.shift = maxf(worst.shift, v.puck_shift.length() - v.shot_back.length())   # (ticket 446: a wind-up draws the puck back on the blade)
					for h in [["top", "RightHand"], ["bottom", "LeftHand"]]:
						var hp := gt * skel.get_bone_global_pose(skel.find_bone(h[1])).origin
						var along := (hp - top).dot(d)
						if carried:
							worst[h[0]] = maxf(worst[h[0]], (hp - (top + d * along)).length())
							if h[0] == "bottom":
								grips.append(along / stick_len)
						var loc := (hp - s.pos).rotated(Vector3.UP, -s.facing)
						if last.has(h[0]):
							worst.jump = maxf(worst.jump, (loc - last[h[0]]).length())
						last[h[0]] = loc
					if carried:
						var toe := Vector3(d.x, 0.0, d.z).normalized()
						var mid := heel + toe * StickHands.BLADE_HALF * size
						var pk := s.blade() + v.puck_shift
						worst.blade = maxf(worst.blade, Vector2(mid.x - pk.x, mid.z - pk.z).length())
						worst.low = minf(worst.low, heel.y)
						worst.through = maxf(worst.through, _blade_in_puck(gt * bp, blade, pk))
						for a in [["RightForeArm", "RightHand", "over", 1.0], ["LeftForeArm", "LeftHand", "under", -1.0]]:
							var hb := skel.find_bone(a[1])
							var turn := (gt * skel.get_bone_global_pose(hb)).basis.orthonormalized() * (gt * skel.get_bone_global_rest(hb)).basis.orthonormalized().inverse()
							var face := turn * Vector3.DOWN       # the rest pose's palms face down
							if a[2] == "over":
								# the back of the hand outward, the wrist outside the shaft (#509's close-up): the palm looks in
								worst.over = minf(worst.over, face.dot(gt.basis.x.normalized()))
							else:
								# across: toward the top hand's side of him, the back of the hand outside (ticket 263's photo)
								worst.under = minf(worst.under, -face.dot(gt.basis.x.normalized()))
						worst.high = maxf(worst.high, heel.y)
			print("CARRY %-16s side %+d: puck drawn %.0f cm from the sim's at most; blade's middle to the drawn puck %.0f cm; heel %.0f..%.0f cm up; hands off the shaft %.0f / %.0f cm (the wrist sits %.0f); bottom hand at %.0f-%.0f%% of the shaft; a hand's fastest frame %.0f cm" % [
					look, int(side), worst.shift * 100.0, worst.blade * 100.0, worst.low * 100.0, worst.high * 100.0, worst.top * 100.0,
					worst.bottom * 100.0, StickHands.HAND_OFF * size * 100.0, float(grips.min()) * 100.0, float(grips.max()) * 100.0,
					worst.jump * 100.0])
			_expect(worst.shift <= StickHands.SWING + 0.005 and worst.shift < Match.STICK_R * 0.5,
					"%s side %+d: the puck is drawn within %.2f m of the sim's (%.3f)" % [look, int(side), StickHands.SWING, worst.shift])
			_expect(worst.blade < StickHands.FACE + v._hands.wide + 0.05, "%s side %+d: the blade is beside the drawn puck (%.2f m)" % [look, int(side), worst.blade])
			_expect(worst.low > -0.03 and worst.high < StickHands.LIFT + 0.04, "%s side %+d: the blade on the ice but for the hop (%.2f..%.2f m)" % [
					look, int(side), worst.low, worst.high])
			_expect(worst.top < 0.10 * size and worst.bottom < 0.10 * size, "%s side %+d: both hands on the shaft (%.2f / %.2f m off)" % [
					look, int(side), worst.top, worst.bottom])
			_expect(float(grips.min()) > 0.27 and float(grips.max()) < 0.52, "%s side %+d: the bottom hand about two fifths of the way down (%.2f..%.2f)" % [
					look, int(side), grips.min(), grips.max()])
			_expect(blade.size() > 50 and worst.through < 0.01, "%s side %+d: the blade goes over the puck, not through it (%.1f cm in, %d points)" % [
					look, int(side), worst.through * 100.0, blade.size()])
			# (0.48, #513: the frog's low-poly one 0.489 as the swing keeps its step; the shaft lies flatter across a small body, the Greenskins' Rogue lass 0.54)
			_expect(worst.over > 0.3 and worst.under > 0.48, "%s side %+d: the top hand's back outward, its palm in (%.2f), the bottom one on its outer side, palm across to the top hand's side (%.2f)" % [
					look, int(side), worst.over, worst.under])
			print("CARRY %-16s side %+d: the blade %.1f cm into the drawn puck at most; the top palm's in %.2f at least, the bottom palm's across %.2f at least" % [
					look, int(side), worst.through * 100.0, worst.over, worst.under])
			_expect(worst.jump < 0.20, "%s side %+d: no hand jumps through the moves (%.2f m in a frame)" % [look, int(side), worst.jump])
		v.queue_free()


## Points all over the drawn stick's blade end (past 9 tenths of the shaft), in the stick bone's own space.
func _blade_points(model: Node3D, skel: Skeleton3D, stick: int, stick_len: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var from := stick_len * 0.9 / skel.global_transform.basis.y.length()
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if m.skin == null:
			continue
		var bind := -1
		for i in m.skin.get_bind_count():
			if m.skin.get_bind_name(i) == "fb_stick" or m.skin.get_bind_bone(i) == stick:
				bind = i
		if bind < 0:
			continue
		for su in m.mesh.get_surface_count():
			var ar := m.mesh.surface_get_arrays(su)
			var vs: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
			var bo: PackedInt32Array = ar[Mesh.ARRAY_BONES]
			var we: PackedFloat32Array = ar[Mesh.ARRAY_WEIGHTS]
			var ix: PackedInt32Array = ar[Mesh.ARRAY_INDEX]
			var per := bo.size() / maxi(1, vs.size())
			for t in range(0, ix.size() - 2, 3):
				var tri := PackedVector3Array()
				for c in 3:
					var i := ix[t + c]
					for j in per:
						if bo[i * per + j] == bind and we[i * per + j] > 0.5:
							var q: Vector3 = m.skin.get_bind_pose(bind) * vs[i]
							if q.y > from:
								tri.append(q)
				if tri.size() == 3:
					out.append_array(tri)
					out.append((tri[0] + tri[1] + tri[2]) / 3.0)
					for c in 3:
						out.append((tri[c] + tri[(c + 1) % 3]) * 0.5)
	return out


## How deep (m) any of the blade's points is inside the puck as it is drawn, standing on the ice at pk.
func _blade_in_puck(xf: Transform3D, pts: PackedVector3Array, pk: Vector3) -> float:
	var r := Rink.PUCK_R * PuckView.VIS
	var h := Rink.PUCK_H * PuckView.VIS
	var deep := 0.0
	for p in pts:
		var q := xf * p
		deep = maxf(deep, minf(r - Vector2(q.x - pk.x, q.z - pk.z).length(), h - q.y))
	return deep


## Hits as drawn (#445: scripts/view/hit_react.gd), for every skater look: floored from the front, behind and a side, just
## dropped and thrown as hard as it goes, both stick sides, through DOWN, GETUP and back to skating, sliding on as the sim
## has him. Thrown, his middle rises over 1.4 m and all of him leaves the ice; not thrown, he never does. He comes to lie on
## the ice (his middle under 0.45 m, his head the way of the hit), over the sim's own spot, nothing of him through the ice,
## the top hand on the stick all along, and no jump: not sliding, and no faster into the getup and out of it than the
## clips by themselves move (`alone`: the same fall without the layer, which is quick). And a knock-back:
## the head goes the way of the hit, both hands stay on the stick (each as the clip has it), no jump.
func _check_hits(root: Node3D) -> void:
	for look in _looks(LOOKS + CLIP_ONLY_LOOKS):
		if look.contains("goalie"):
			continue
		var alone := 0.0
		var v := SkaterView.new()
		root.add_child(v)
		v.setup(look, 0, Color(0.2, 0.55, 1.0))
		var skel := v._model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var id := {}
		for b in ["Hips", "Head", "RightHand", "LeftHand", "RightFoot", "LeftFoot", "RightLeg", "LeftLeg", "fb_stick"]:
			id[b] = skel.find_bone(b)
		var at := func(b: String) -> Vector3: return skel.global_transform * skel.get_bone_global_pose(id[b]).origin
		var off_stick := func(b: String) -> float:
			var bp := skel.global_transform * skel.get_bone_global_pose(id["fb_stick"])
			var d := bp.basis.y.normalized()
			var r: Vector3 = at.call(b) - bp.origin
			return (r - d * r.dot(d)).length()
		var size := v._deke_hands._size
		var worst := {"up": 99.0, "clear": 99.0, "drop_up": 0.0, "lies": 0.0, "head": 1.0, "over": 0.0, "through": 0.0, "grip": 0.0,
				"land": 0.0, "getup": 0.0, "rock": 99.0, "rock_grip": 0.0, "rock_jump": 0.0,
				"far": 0.0, "slide": 0.0, "rise": 0.0}          # (sent flying, a ragdoll: _check_falls)
		for side in [1.0, -1.0]:
			for deg in [999.0, 180.0, 0.0, 90.0, -90.0]:
				for force in [0.0, 1.0]:
					var layer := v._hit
					if deg == 999.0:
						v._hit = null
					var s := _skater("light", 0)
					s.stick_side = side
					s.pos = Vector3.ZERO
					s.facing = deg_to_rad(deg)
					if deg == 999.0:
						s.facing = PI
					s.vel = Vector3(0, 0, 5)
					for i in 40:
						v.sync(s, DT)
					s.set_state(Skater.State.DOWN)
					s.down_dir = Vector3(0, 0, 1)
					s.hit_force = force
					s.hold_t = 1.25
					var air := s.air_time()
					var peak := 0.0
					var clear := 0.0
					var last := {}
					for i in 130:
						s.state_t += DT
						s.pos += s.vel * DT
						s.vel *= 0.97
						if s.state == Skater.State.DOWN and s.state_t >= s.hold_t:
							s.set_state(Skater.State.GETUP)
						elif s.state == Skater.State.GETUP and s.state_t >= Match.GETUP_TIME:
							s.set_state(Skater.State.SKATE)
						v.sync(s, DT)
						var low := INF
						for b in ["Head", "RightFoot", "LeftFoot", "RightLeg", "LeftLeg", "RightHand", "LeftHand", "Hips"]:
							var p: Vector3 = at.call(b)
							low = minf(low, p.y)
							var loc := p - s.pos
							if last.has(b):
								var jump: float = (loc - last[b]).length()
								if deg == 999.0:
									if i * DT > s.hold_t - 0.05 and b in ["Head", "Hips"]:
										alone = maxf(alone, jump)
								elif s.state == Skater.State.DOWN and i * DT > maxf(air, 0.4) + 0.04 and i * DT < s.hold_t - 0.05:
									worst["slide" if force > 0.0 else "land"] = maxf(worst["slide" if force > 0.0 else "land"], jump)
								elif i * DT > s.hold_t - 0.05 and b in ["Head", "Hips"]:
									worst["rise" if force > 0.0 else "getup"] = maxf(worst["rise" if force > 0.0 else "getup"], jump)
							last[b] = loc
						if deg == 999.0:
							continue
						worst.through = minf(worst.through, low)
						worst.grip = maxf(worst.grip, off_stick.call("RightHand"))
						if s.flying():
							peak = maxf(peak, (at.call("Hips") as Vector3).y)
							clear = maxf(clear, low)
						elif s.state == Skater.State.DOWN and force == 0.0:
							worst.drop_up = maxf(worst.drop_up, low)
						if s.state == Skater.State.DOWN and absf(s.state_t - s.hold_t + 0.05) < DT:
							var hips: Vector3 = at.call("Hips")
							worst.lies = maxf(worst.lies, hips.y)
							worst["far" if force > 0.0 else "over"] = maxf(worst["far" if force > 0.0 else "over"], Vector2(hips.x - s.pos.x, hips.z - s.pos.z).length())
							var h: Vector3 = at.call("Head") - hips
							if force == 0.0:              # (thrown, his head may lie any way)
								worst.head = minf(worst.head, Vector3(h.x, 0.0, h.z).normalized().z)
					v._hit = layer
					if force > 0.0 and deg != 999.0:
						worst.up = minf(worst.up, peak)
						worst.clear = minf(worst.clear, clear)
			# a knock-back on his feet, from each side: against the same skater not hit
			for deg in [180.0, 0.0, 90.0, -90.0]:
				var s := _skater("light", 0)
				s.stick_side = side
				s.pos = Vector3.ZERO
				s.facing = deg_to_rad(deg)
				for i in 40:
					v.sync(s, DT)
				var was: Vector3 = at.call("Head") - at.call("RightFoot")
				var grip0: float = maxf(off_stick.call("RightHand"), off_stick.call("LeftHand"))
				s.rock(Vector3(0, 0, 1), Match.KNOCKBACK_TIME, Match.KNOCKBACK_WOBBLE)
				var far := 0.0
				var last := {}
				for i in 60:
					v.sync(s, DT)
					far = maxf(far, (at.call("Head") as Vector3).z)
					worst.rock_grip = maxf(worst.rock_grip, maxf(off_stick.call("RightHand"), off_stick.call("LeftHand")) - grip0)
					for b in ["Head", "Hips", "RightHand", "LeftHand", "RightFoot", "LeftFoot"]:
						var p: Vector3 = at.call(b)
						if last.has(b):
							worst.rock_jump = maxf(worst.rock_jump, (p - last[b]).length())
						last[b] = p
					s.wobble = maxf(s.wobble - DT, 0.0)
				var head0: Vector3 = at.call("Head")
				worst.rock = minf(worst.rock, far - head0.z)
				_expect((was - (at.call("Head") - at.call("RightFoot"))).length() < 0.12, look + ": after a stagger he stands as before")
		print("HITS %-18s size %.2f thrown %.2f m up, clear of the ice by %.2f; lies %.2f m up, head %.2f along the hit, %.2f m off the sim's spot; lowest %.2f; stick hand %.3f m off it; frames: sliding %.3f, getting up %.3f (the clips alone %.3f); knock-back: head %.2f m, hands %.3f off the stick, frame %.3f"
				% [look, size, worst.up, worst.clear, worst.lies, worst.head, worst.over, worst.through, worst.grip, worst.land, worst.getup, alone,
				worst.rock, worst.rock_grip, worst.rock_jump])
		_expect(worst.up > 1.4 and worst.clear > 0.5, "%s: thrown, he flies (%.2f m up, %.2f m clear)" % [look, worst.up, worst.clear])
		_expect(worst.drop_up < 0.45 * maxf(size, 1.0), "%s: just dropped, he stays on the ice (%.2f m)" % [look, worst.drop_up])
		_expect(worst.lies < 0.45 * maxf(size, 1.0) and worst.head > 0.9 and worst.over < 0.45,
				"%s: he lies on the ice where the sim has him, his head the way of the hit (%.2f m up, %.2f, %.2f m off)" % [look,
				worst.lies, worst.head, worst.over])
		_expect(worst.through > -0.05, "%s: nothing of him through the ice (%.2f m)" % [look, worst.through])
		_expect(worst.grip < 0.14 * maxf(size, 1.0), "%s: the top hand stays on the stick (%.3f m)" % [look, worst.grip])
		_expect(worst.land < 0.16 and worst.getup < alone + 0.05, "%s: no jump sliding (%.3f m a frame) or getting up (%.3f)" % [look,
				worst.land, worst.getup])
		print("     thrown: %.2f m off the sim's spot, frames: down %.3f, getting up %.3f" % [worst.far, worst.slide, worst.rise])
		_expect(worst.far < 0.6 and worst.slide < 0.4 and worst.rise < alone + 0.2, "%s: thrown, he ends on the sim's spot (%.2f m), no jump down (%.3f m a frame) or getting up (%.3f)" % [
				look, worst.far, worst.slide, worst.rise])
		_expect(worst.rock > 0.17 * size and worst.rock_grip < 0.06 and worst.rock_jump < 0.2,
				"%s: a knock-back throws his head the way of the hit (%.2f m), hands on the stick (%.3f m), no jump (%.3f)" % [look,
				worst.rock, worst.rock_grip, worst.rock_jump])
		v.queue_free()


## The falls of skaters sent flying (#455: scripts/view/ragdoll.gd): FALLS a look, thrown every way at every force, sliding on
## as the sim has them, both stick hands, one in four along the boards or beside a net. In every one he keeps his lengths, stays
## out of the ice, the boards and the nets, bends no further than a back and a neck go, is never jerked, ends lying still on the
## sim's spot, and falls the same at 200 frames a second, played slowly and joined half way. And a few as drawn, through the
## getting up: no bone's size changes, the stick stays in his top hand, nothing under the ice, no jump (the getup clip itself has
## hands and knees at 30 m/s; cut short by a goal he went at 100 before). "Odd" (`is_odd`): a point
## faster than 20 m/s, still moving as he gets up, over 0.6 m from the spot on the way or 0.35 at the end (longer than the sim's
## body, he lies further off along the boards), not flat, or a length, the neck or the back far past its limit: under 1 in 100.
const FALL_LOOKS := ["realm_ranger", "greenskins_rogue", "greenskins_rogue_lass", "realm_heavy", "greenskins_heavy", "realm_dragon", "realm_monk",
		"greenskins_druid", "realm_paladin", "realm_penguin", "realm_bulwark", "greenskins_bulwark"]
const FALLS := 150

func _fall(rag: Ragdoll, at: Transform3D, s: Skater, dt: float, out: Dictionary, from := 0.0, turned_off := 0.0) -> PackedVector3Array:
	s.set_state(Skater.State.DOWN)
	var faces := s.facing
	var was := PackedVector3Array()
	while s.state_t < s.hold_t:
		var left := minf(dt, s.hold_t - s.state_t)
		var sp := s.vel.length()                      # (slides as Skater.skate has it)
		s.pos += s.vel * left
		s.vel = s.vel.limit_length(maxf(sp - 6.0 * left, 0.0))
		var kept := Rink.keep_in(s.pos, Rink.SKATER_R)
		if kept["hit"]:
			s.pos = kept["pos"]
			s.vel -= (kept["normal"] as Vector3) * s.vel.dot(kept["normal"])
		for g in [Rink.own_goal(0), Rink.own_goal(1)]:
			var b := Rink.net_box(g)
			var lo: Vector3 = b[0]
			var hi: Vector3 = b[1]
			if s.pos.x > lo.x - 0.45 and s.pos.x < hi.x + 0.45 and s.pos.z > lo.z - 0.45 and s.pos.z < hi.z + 0.45:
				s.pos -= s.vel * left
				s.vel = Vector3.ZERO
		s.state_t += left
		s.facing = faces + turned_off * pow(OwnSkater.SETTLE, s.state_t / DT)
		if s.state_t < from:
			continue
		rag.run(s, at)
		if out.is_empty():
			continue
		var m := rag.measure()
		for k in ["off", "neck", "waist", "far"]:
			out[k] = maxf(out[k], m[k])
		out.low = minf(out.low, m.low)
		var p := rag.points()
		var turned := Transform3D(Basis(Vector3.UP, s.facing), s.pos)
		for i in Ragdoll.N:
			if not p[i].is_finite():
				out.off = INF
			var w := turned * p[i]
			if i < Ragdoll.BODY or s.state_t > 0.1:      # (skating at the boards his stick may be through them: it comes in)
				out.wall = maxf(out.wall, Rink.board_sd(w))
			for g in [Rink.own_goal(0), Rink.own_goal(1)]:
				if i < Ragdoll.BODY and s.state_t > 0.1 and Rink.in_net(w, g):      # (he may stand with a hand on it)
					out.net = maxf(out.net, 1.0)
			if i < Ragdoll.BODY and not was.is_empty():
				var v := p[i].distance_to(was[i]) / maxf(left, DT * 0.5)
				out.speed = maxf(out.speed, v)
				if s.state_t > s.hold_t - 0.1:
					out.late = maxf(out.late, v)
		was = p.duplicate()
		out.high = maxf(out.high, (p[Ragdoll.LH].y + p[Ragdoll.RH].y) * 0.5)
	return rag.points().duplicate()


## Fall number `n`, as the match would give it.
func _thrown(n: int) -> Skater:
	var s := _skater("light", n % 2)
	var a := n * 2.399
	s.id = n % 6
	s.stick_side = 1.0 if n % 3 else -1.0
	s.facing = n * 1.13
	s.down_dir = Vector3(sin(a), 0.0, cos(a))
	s.hit_force = lerpf(Match.FLY_FROM, 1.0, fposmod(n * 0.381966, 1.0))
	s.hold_t = 1.2 + 0.1 * (n % 3) if s.hit_force > 0.6 else [1.0, 1.1, 1.2, 1.3][n % 4]   # (the breath's 1.0 is the shortest throw)
	s.pos = Vector3.ZERO
	if n % 8 == 3:                                    # into the boards
		s.pos = Vector3(Rink.HALF_W - 0.6 - (n % 5) * 0.5, 0.0, (n % 7) - 3.0)
		s.down_dir = Vector3(1.0, 0.0, sin(a)).normalized()
	elif n % 8 == 7:                                  # against the net's side or its back
		s.pos = Vector3(Rink.NET_W * 0.5 + 0.7, 0.0, Rink.GOAL_Z + 0.6) if n % 16 == 7 else Vector3(0.4, 0.0, Rink.GOAL_Z + Rink.NET_DEPTH + 0.6)
		s.down_dir = Vector3(-1.0, 0.0, 0.2 * sin(a)).normalized() if n % 16 == 7 else Vector3(0.2 * sin(a), 0.0, -1.0).normalized()
	s.vel = s.down_dir * (3.0 + n % 6)
	return s


func _check_falls(root: Node3D) -> void:
	var talk := "--falls" in OS.get_cmdline_user_args()
	var odds := 0
	var looks := 0
	for look in _looks(FALL_LOOKS):
		if talk and not OS.get_cmdline_user_args()[-1].contains(look) and OS.get_cmdline_user_args()[-1] != "--falls":
			continue
		var v := SkaterView.new()
		root.add_child(v)
		v.setup(look, 0, Color.WHITE)
		var rag := v._hit._rag
		_expect(rag != null, look + ": has its ragdoll")
		if rag == null:
			continue
		var size := v._deke_hands._size
		var all := {}
		var odd := 0
		var apart := 0.0
		var joined := 0.0
		var own := 0.0
		for n in FALLS:
			var s := _thrown(n)
			v.sync(s, DT)                                 # (which hand he shoots with)
			v._lean_node.transform = Transform3D.IDENTITY
			var at := v._hit._skeleton_in(v)
			var o := {"off": 0.0, "low": 9.0, "neck": 0.0, "waist": 0.0, "far": 0.0, "speed": 0.0, "late": 0.0, "high": 0.0,
					"wall": -99.0, "net": 0.0}
			var open: bool = n % 4 != 3
			var end := _fall(rag, at, s, DT, o)
			o["end_far"] = rag.measure().far
			o["end_up"] = (end[Ragdoll.LH].y + end[Ragdoll.RH].y) * 0.5
			var is_odd: bool = o.speed > 20.0 or o.late > 1.0 or (open and o.far > 0.6) or o.end_far > (0.35 if open else 0.8) or o.end_up > 0.3 * size \
					or o.neck > 120.0 or o.waist > 120.0 or o.off > 0.15 * size or o.low < -0.025 or o.wall > 0.1 or o.net > 0.0
			if is_odd:
				odd += 1
				if talk:
					print("   odd %s #%d force %.2f way %d %s: %s" % [look, n, s.hit_force, Ragdoll._fall_of(s)[1] * 2, "" if open else "(wall or net)", o])
			for k in o:
				if not all.has(k):
					all[k] = []
				all[k].append(o[k])
			if n % 10 == 0 and open:                    # the same fall at another frame rate, and joined half way
				for how in [[1.0 / 200.0, 0.0], [1.0 / 60.0, 0.6]]:
					rag._key = []
					var s2 := _thrown(n)
					var e2 := _fall(rag, at, s2, how[0], {}, how[1])
					for i in Ragdoll.N:
						if how[1] > 0.0:
							joined = maxf(joined, end[i].distance_to(e2[i]))
						else:
							apart = maxf(apart, end[i].distance_to(e2[i]))
				# and a person's own, online: drawn turned off from where the host has him, less every tick (OwnSkater), still one fall
				var o3 := {"off": 0.0, "low": 9.0, "neck": 0.0, "waist": 0.0, "far": 0.0, "speed": 0.0, "late": 0.0, "high": 0.0,
						"wall": -99.0, "net": 0.0}
				_fall(rag, at, _thrown(n), DT, o3, 0.0, 0.5 if n % 20 == 0 else -0.5)
				own = maxf(own, o3.speed)
		var line := "FALLS %-21s odd %d of %d; same fall within %.3f m at 200 frames, %.3f joined half way, his own online %.1f m/s; %d us a step;" % [look, odd, FALLS, apart, joined, own,
				rag.cost / maxi(rag.ran, 1)]
		for k in all:
			var a: Array = all[k]
			a.sort()
			line += " %s %.2f/%.2f" % [k, a[a.size() / 2], a[0] if k == "low" else a[-1]]
		print(line)
		odds += odd
		_expect(odd * 50 <= FALLS, "%s: %d odd falls of %d" % [look, odd, FALLS])
		_expect(apart < 0.01 and joined < 0.01, "%s: the same fall at 200 frames a second (%.3f m) and joined half way (%.3f m)" % [look, apart, joined])
		_expect(own < 25.0, "%s: his own fall online never starts over (%.1f m/s)" % [look, own])
		_check_drawn_falls(v, look, size)
		v.queue_free()
		looks += 1
	print("FALLS in all: %d odd of %d" % [odds, looks * FALLS])
	_expect(odds * 100 < looks * FALLS, "odd falls: %d of %d" % [odds, looks * FALLS])


## Five of them as SkaterView draws them, from skating through the fall and up again, one cut short by a goal and one floored again
## as he gets up.
func _check_drawn_falls(v: SkaterView, look: String, size: float) -> void:
	var skel := v._hit._skel
	var names := ["Hips", "Head", "RightHand", "LeftHand", "RightFoot", "LeftFoot", "RightLeg", "LeftLeg", "RightForeArm", "LeftForeArm"]
	var stick := skel.find_bone("fb_stick")
	var w := {"low": 9.0, "grip": 0.0, "size": 0.0, "speed": 0.0, "jump": 0.0, "cut": 0.0, "again": 0.0, "off": 0.0}
	for n in [1, 5, 8, 12, 18, 24, 26]:
		var s := _thrown(n)
		s.pos = Vector3.ZERO
		for i in 40:
			v.sync(s, DT)
		s.set_state(Skater.State.DOWN)
		var cut: bool = n == 24
		var twice := 0
		var last := {}
		for i in 150:
			if s.state == Skater.State.DOWN and s.state_t >= s.hold_t:
				s.set_state(Skater.State.GETUP)
			elif n == 26 and twice == 0 and s.state == Skater.State.GETUP and s.state_t > 0.2:
				twice = i
				s.set_state(Skater.State.DOWN)
			elif s.state == Skater.State.GETUP and s.state_t >= Match.GETUP_TIME:
				s.set_state(Skater.State.SKATE)
			elif cut and s.state == Skater.State.DOWN and s.state_t > 0.5:
				s.set_state(Skater.State.CELEBRATE)
			v.sync(s, DT)
			var to_world := skel.global_transform
			var b := to_world * skel.get_bone_global_pose(stick)
			var d := b.basis.y.normalized()
			for name: String in names:
				var p := to_world * skel.get_bone_global_pose(skel.find_bone(name)).origin
				if s.state != Skater.State.CELEBRATE:
					w.low = minf(w.low, p.y)
				if name == "RightHand" and s.state != Skater.State.CELEBRATE:
					var r := p - b.origin
					w.grip = maxf(w.grip, (r - d * r.dot(d)).length())
				if last.has(name):
					var by: float = p.distance_to(last[name]) / DT
					if twice > 0 and i - twice < 9:
						w.again = maxf(w.again, by)
					elif s.state == Skater.State.DOWN:
						w.speed = maxf(w.speed, by)
					elif s.state == Skater.State.GETUP:
						w.jump = maxf(w.jump, by)
					elif s.state == Skater.State.CELEBRATE and s.state_t < 0.25:
						w.cut = maxf(w.cut, by)
				last[name] = p
			for k in skel.get_bone_count():
				if skel.get_bone_name(k) == "fb_arrow":
					continue      # (a bow's arrow is hidden by its size: the Rangers, #501)
				w.size = maxf(w.size, (skel.get_bone_pose_scale(k) - skel.get_bone_rest(k).basis.get_scale()).length())
			if s.state == Skater.State.DOWN and s.state_t > 0.2:
				var pts := v._hit._rag.points()
				for e in [["LeftHand", Ragdoll.LW], ["RightHand", Ragdoll.RW], ["LeftFoot", Ragdoll.LA], ["RightFoot", Ragdoll.RA]]:
					var p := v.global_transform.affine_inverse() * (to_world * skel.get_bone_global_pose(skel.find_bone(e[0])).origin)
					w.off = maxf(w.off, p.distance_to(pts[e[1]]))
			s.state_t += DT
	print("DRAWN %-21s lowest %.3f, stick %.3f m off the hand, bone sizes %.4f, a point at %.1f m/s, getting up %.1f, cut short %.1f, floored again %.1f, %.3f m off the ragdoll" % [look, w.low, w.grip,
			w.size, w.speed, w.jump, w.cut, w.again, w.off])
	_expect(w.low > -0.05 and w.grip < 0.14 * maxf(size, 1.0) and w.size < 0.001, "%s: a fall as drawn: lowest %.3f, the stick %.3f m off the hand, sizes %.4f" % [look, w.low, w.grip, w.size])
	_expect(w.speed < 33.0 and w.jump < 55.0 and w.cut < 55.0 and w.again < 40.0, "%s: no jump in a fall (%.1f m/s), getting up (%.1f), cut short (%.1f) or floored again (%.1f)" % [look, w.speed, w.jump, w.cut, w.again])


## The Dragon-Knights' tails (#457: tools/skaters/dragon_tail.py): everything of the model that reaches out behind him
## hangs on the tail's own bones (it was tied to his left leg, and came through the Realm's cape), and skating, stopping,
## checking and cheering, on both stick sides, no point of it goes into the ice and its tip stays behind him.
func _check_tail(root: Node3D) -> void:
	for look in _looks(CLIP_ONLY_LOOKS):
		var v := SkaterView.new()
		root.add_child(v)
		v.setup(look, 0, Color(0.2, 0.55, 1.0))
		var skel := v._model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var at := skel.find_bone("fb_tail3")
		_expect(at >= 0 and skel.find_bone("fb_tail1") >= 0, "%s: his tail has bones of its own" % look)
		if at < 0:
			v.queue_free()
			continue
		var pts := []          # [the point as bound to a bone, that bone, its weight] x 4 a point of the tail
		var strays := 0
		var tip := 0           # which of them is its tip (the furthest behind him at rest)
		var tip_z := INF
		for n in v._model.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi.skin == null or mi.name == &"Stick" or mi.name == &"Gear":
				continue
			var a := mi.mesh.surface_get_arrays(0)
			var pv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var per := int(a[Mesh.ARRAY_BONES].size() / float(pv.size()))
			for i in pv.size():
				var on := 0.0
				var binds := []
				for k in per:
					var w: float = a[Mesh.ARRAY_WEIGHTS][i * per + k]
					if w <= 0.0:
						continue
					var j := int(a[Mesh.ARRAY_BONES][i * per + k])
					var b := mi.skin.get_bind_bone(j)
					if b < 0:
						b = skel.find_bone(mi.skin.get_bind_name(j))
					if skel.get_bone_name(b).begins_with("fb_tail"):
						on += w
					binds.append([mi.skin.get_bind_pose(j) * pv[i], b, w])
				if pv[i].z < -0.26 and pv[i].y < 1.3 and on < 0.5:      # (a cape hangs up to 0.25 behind)
					strays += 1
				if on >= 0.5:
					if pv[i].z < tip_z:
						tip_z = pv[i].z
						tip = pts.size()
					pts.append(binds)
		_expect(strays == 0 and pts.size() > 100, "%s: what reaches out behind him is on the tail's bones (%d points are not)" % [look, strays])
		for side in [1.0, -1.0]:
			var s := _skater("dragon", 0)
			s.stick_side = side
			var low := INF
			var near := -INF
			for step in [[Skater.State.SKATE, {"vel": Vector3(0, 0, 8), "push": 1.0}, 60], [Skater.State.SKATE, {"crossover": true, "lean": 0.9}, 45],
					[Skater.State.SKATE, {"lean": -0.9}, 45], [Skater.State.STOP, {"crossover": false, "lean": 0.0}, 24],
					[Skater.State.CHECK, {}, 30], [Skater.State.CELEBRATE, {}, 40]]:
				s.set_state(step[0])
				for k in step[1]:
					s.set(k, step[1][k])
				for i in int(step[2]):
					s.state_t = i * DT
					s.stride = fposmod(s.stride + DT * 1.4, 1.0)
					v.sync(s, DT)
					if i % 6 != 0:
						continue
					var gt := skel.global_transform
					for p in pts:
						var y := 0.0
						for b in p:
							y += (gt * skel.get_bone_global_pose(b[1]) * (b[0] as Vector3)).y * float(b[2])
						low = minf(low, y)
					if s.state == Skater.State.SKATE and i >= 18:
						var end := Vector3.ZERO
						for b in pts[tip]:
							end += gt * skel.get_bone_global_pose(b[1]) * (b[0] as Vector3) * float(b[2])
						var out := end - gt * skel.get_bone_global_pose(skel.find_bone("Hips")).origin
						near = maxf(near, out.dot(s.forward()))
			print("TAIL  %-18s side %+d: its lowest point %.3f m up, its tip %.2f m or more behind his hips" % [look, int(side), low, -near])
			_expect(low > -0.01, "%s side %+d: the tail stays out of the ice (%.3f m)" % [look, int(side), low])
			_expect(near < -0.3, "%s side %+d: skating, the tail trails behind him (%.2f m)" % [look, int(side), -near])
		if look.begins_with("realm_dragon"):
			_check_cape(v, skel)
		v.queue_free()


## The Realm's tail comes out from under his cape's hem, never through its cloth: standing, striding, crossing over,
## stopping, checking and cheering, no more than a few points of its skin lie just outside the cape.
func _check_cape(v: SkaterView, skel: Skeleton3D) -> void:
	var body: MeshInstance3D = null
	for n in v._model.find_children("*", "MeshInstance3D", true, false):
		if (n as MeshInstance3D).skin != null and not n.name in [&"Stick", &"Gear", &"Tail"]:
			body = n
	var tail := v._model.find_child("Tail", true, false) as MeshInstance3D
	_expect(body != null and tail != null, "realm_dragon: his body and his tail are there")
	if body == null or tail == null:
		return
	var a := body.mesh.surface_get_arrays(0)
	var pv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var up := PackedInt32Array(range(pv.size()))       # the model's pieces: the two tall ones behind him are the cape
	var low := v.look.ends_with("_lowpoly")     # (#503: its facets share no points, so points in one place are joined first)
	var first := {}
	if low:
		for i in pv.size():
			var spot := Vector3i((pv[i] * 10000.0).round())
			up[i] = first.get_or_add(spot, i)
	for i in idx.size():
		var p := idx[i]
		var q := idx[i - i % 3]
		while up[p] != p:
			up[p] = up[up[p]]
			p = up[p]
		while up[q] != q:
			up[q] = up[up[q]]
			q = up[q]
		up[p] = q
	var box := {}
	for i in pv.size():
		var r := i
		while up[r] != r:
			r = up[r]
		up[i] = r
		box[r] = (box[r] as AABB).expand(pv[i]) if box.has(r) else AABB(pv[i], Vector3.ZERO)
	var tris := PackedInt32Array()
	for i in range(0, idx.size(), 3):
		var b: AABB = box[up[idx[i]]]
		if b.size.y > 1.2 and b.size.x > 0.35 and b.end.z < 0.12 and minf(pv[idx[i]].y, pv[idx[i + 1]].y) < 0.9:
			tris.append_array([idx[i], idx[i + 1], idx[i + 2]])
	_expect(tris.size() > (60 if low else 300), "%s: his cape is found (%d)" % [v.look, tris.size() / 3])
	var worst := 0
	var at := ""
	for step in [["standing", Skater.State.SKATE, {"vel": Vector3.ZERO, "push": 0.0}], ["striding", Skater.State.SKATE, {"vel": Vector3(0, 0, 8), "push": 1.0}],
			["crossing over", Skater.State.SKATE, {"crossover": true, "lean": 0.9}], ["stopping", Skater.State.STOP, {"crossover": false, "lean": 0.0}],
			["checking", Skater.State.CHECK, {}], ["cheering", Skater.State.CELEBRATE, {}]]:
		var s := _skater("dragon", 0)
		s.set_state(step[1])
		for k in step[2]:
			s.set(k, step[2][k])
		for i in 24:
			s.state_t = i * DT
			s.stride = fposmod(s.stride + DT * 1.4, 1.0)
			v.sync(s, DT)
		var cloth := _skinned(body, skel)
		var skin := _skinned(tail, skel)
		var back := -(skel.global_transform.basis * skel.get_bone_global_pose(skel.find_bone("Hips")).basis).z
		var on := PackedVector3Array()
		var out := PackedVector3Array()
		for i in range(0, tris.size(), 3):
			var p := cloth[tris[i]]
			var q := cloth[tris[i + 1]]
			var r := cloth[tris[i + 2]]
			var n := (q - p).cross(r - p).normalized()
			n = -n if n.dot(back) < 0.0 else n
			for w in [Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(0.5, 0.5, 0), Vector3(0, 0.5, 0.5), Vector3(0.5, 0, 0.5), Vector3.ONE / 3.0]:
				on.append(p * w.x + q * w.y + r * w.z)
				out.append(n)
		var through := 0
		for p in skin:
			var best := INF
			var j := 0
			for i in on.size():
				var d := p.distance_squared_to(on[i])
				if d < best:
					best = d
					j = i
			var h := (p - on[j]).dot(out[j])
			if h > 0.004 and h < 0.1 and h > 0.85 * sqrt(best):
				through += 1
		if through > worst:
			worst = through
			at = step[0]
	print("TAIL  %-18s at most %d points of its skin out through the cape %s" % [v.look, worst, at])
	_expect(worst <= 6, "%s: his tail stays under the cape (%d points through it, %s)" % [v.look, worst, at])


## A mesh's points as the skeleton's pose bends them, in the world.
func _skinned(mi: MeshInstance3D, skel: Skeleton3D) -> PackedVector3Array:
	var a := mi.mesh.surface_get_arrays(0)
	var pv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var per := int(a[Mesh.ARRAY_BONES].size() / float(pv.size()))
	var xf := []
	for j in mi.skin.get_bind_count():
		var b := mi.skin.get_bind_bone(j)
		b = skel.find_bone(mi.skin.get_bind_name(j)) if b < 0 else b
		xf.append(skel.global_transform * skel.get_bone_global_pose(b) * mi.skin.get_bind_pose(j))
	var out := PackedVector3Array()
	for i in pv.size():
		var p := Vector3.ZERO
		for k in per:
			var w: float = a[Mesh.ARRAY_WEIGHTS][i * per + k]
			if w > 0.0:
				p += (xf[a[Mesh.ARRAY_BONES][i * per + k]] as Transform3D) * pv[i] * w
		out.append(p)
	return out


## The snow off the skates (#466: SnowSpray): a painted texture that is clear at the edges of each of its pieces (no bare
## square); a real stop through the view throws it the way he slides, more of it for a heavy at speed than for a slow
## light one; its flakes shrink and all of it fades to nothing, low over the ice, stands still in a pause and is not drawn once gone.
func _check_snow(root: Node3D) -> void:
	var mat := SnowSpray.material()
	_expect(mat.albedo_texture != null and mat.vertex_color_use_as_albedo, "the snow has a texture and can fade")
	if mat.albedo_texture == null:
		return
	var img := mat.albedo_texture.get_image()
	var cell := img.get_width() / SnowSpray.GRID
	var edge := 0.0
	for y in img.get_height():
		for x in img.get_width():
			if x % cell in [0, cell - 1] or y % cell in [0, cell - 1]:
				edge = maxf(edge, img.get_pixel(x, y).a)
	_expect(edge < 0.02, "the snow's pieces are clear at the edge of their squares (%.2f)" % edge)
	var thrown := {}
	for role: String in ["heavy", "light"]:
		var v := SkaterView.new()
		root.add_child(v)
		v.setup("nowhere_" + role, 0, Color(0.2, 0.55, 1.0))
		var s := _skater(role, 0)
		s.vel = Vector3(0.0, 0.0, 10.0 if role == "heavy" else 4.0)
		v.sync(s, DT)
		_expect(v._spray.flying() == 0 and not v._spray.visible, "no snow from a %s just gliding" % role)
		s.set_state(Skater.State.STOP)
		var last := 1.0
		var low := 1.0
		var top := 0.0
		var ahead := 0.0
		var largest := []
		var still := true
		var frames := 0
		while frames < 200:
			s.vel = s.vel.move_toward(Vector3.ZERO, float(Skater.STOP_DECEL[role]) * DT)
			s.pos += s.vel * DT
			v.sync(s, DT)
			if v._spray.flying() == 0:
				break
			thrown[role] = v._spray.flying()
			frames += 1
			last = 0.0
			var big := 0.0
			for i in v._spray.flying():
				var f := v._spray.flake(i)
				if f.alpha <= 0.0:
					continue
				last = maxf(last, f.alpha)
				if int(f.cell) < SnowSpray.GRID:
					big = maxf(big, f.size)   # (the flakes; the mist spreads as it thins)
				top = maxf(top, (f.pos as Vector3).y + f.size * 0.3)
				low = minf(low, (f.pos as Vector3).y)
				if frames == 12:
					ahead += signf((f.pos as Vector3).z - s.pos.z)
			largest.append(big)
			if frames == 12:
				var at: Vector3 = v._spray.flake(0).pos
				v.sync(s, 0.0)
				still = at == v._spray.flake(0).pos
		_expect(frames > 15 and frames < 90 and not v._spray.visible, "a %s's snow is gone, and not drawn, in under 1.5 s (%d frames)" % [role, frames])
		_expect(last < 0.1 and largest[-1] < largest[4] * 0.5, "a %s's snow shrinks and fades to nothing (last frame %.2f solid, flakes %.3f m)" % [role, last, largest[-1]])
		_expect(low > 0.0 and top < 0.75, "a %s's snow stays above the ice and low (%.3f to %.2f m)" % [role, low, top])
		_expect(ahead > 0.0, "a %s's snow flies the way he slides" % role)
		_expect(still, "the snow stands still in a pause")
		v.queue_free()
	_expect(int(thrown.heavy) >= int(thrown.light) * 2, "a heavy's hard stop throws far more than a light one's slow stop (%d, %d)" % [thrown.heavy, thrown.light])
	print("  snow: a heavy at 10 m/s %d pieces, a light at 4 m/s %d" % [thrown.heavy, thrown.light])


## The body check as a cross-check (#505: scripts/view/cross_check.gd), every look, both stick sides, a hit that lands and
## one that doesn't: the stick level across him and shoved well out ahead of the shoulders, clear of the ice, both hands on
## it (no further off it than while he glides), no jump, and he carries it as before after.
func _check_cross(root: Node3D) -> void:
	for look in _looks(LOOKS + CLIP_ONLY_LOOKS):
		if look.contains("goalie"):
			continue
		var v := SkaterView.new()
		root.add_child(v)
		v.setup(look, 0, Color(0.2, 0.55, 1.0))
		var ik := v._deke_hands
		var skel := ik._skel
		var hands := {"r": ik._arm["r"].hand, "l": ik._arm["l"].hand}
		var at := func(i: int) -> Vector3: return skel.global_transform * skel.get_bone_global_pose(i).origin
		var stick := func() -> Transform3D: return skel.global_transform * skel.get_bone_global_pose(ik._stick)
		var off := func(i: int) -> float:
			var bp: Transform3D = stick.call()
			var d := bp.basis.y.normalized()
			var r: Vector3 = at.call(i) - bp.origin
			return (r - d * r.dot(d)).length()
		var size := ik._size
		var worst := {"level": 0.0, "out": 99.0, "off": 0.0, "jump": 0.0, "apart": 99.0, "back": 0.0, "low": 99.0}
		for side in [1.0, -1.0]:
			for lands in [true, false]:
				var s := _skater("light", 0)
				s.stick_side = side
				s.pos = Vector3.ZERO
				s.facing = 0.0
				s.vel = Vector3(0, 0, 6)
				for i in 40:
					v.sync(s, DT)
				var grip := {"r": off.call(hands.r), "l": off.call(hands.l)}
				var was: Vector3 = at.call(hands.r)
				s.set_state(Skater.State.CHECK)
				s.hit_any = false
				var last := {}
				for i in 70:
					s.state_t += DT
					if s.state == Skater.State.CHECK:
						s.hit_any = lands and s.state_t > 0.06
						if s.state_t >= Match.CHECK_TIME:
							s.set_state(Skater.State.SKATE)
					v.sync(s, DT)
					for h in hands:
						var p: Vector3 = at.call(hands[h])
						if last.has(h):
							worst.jump = maxf(worst.jump, (p - last[h]).length())
						last[h] = p
						worst.off = maxf(worst.off, float(off.call(hands[h])) - float(grip[h]))
					if s.state == Skater.State.CHECK and s.state_t > 0.24:
						var bp: Transform3D = stick.call()
						worst.level = maxf(worst.level, absf(bp.basis.y.normalized().y))
						worst.apart = minf(worst.apart, (last.r - last.l).length() / size)
						worst.low = minf(worst.low, minf(last.r.y, last.l.y) / size)
						for h in hands:
							worst.out = minf(worst.out, (last[h].z - (at.call(ik._arm[h].up) as Vector3).z)
									/ (float(ik._arm[h].a) + float(ik._arm[h].b)) / absf(skel.global_transform.basis.get_scale().x))
				worst.back = maxf(worst.back, (was - (at.call(hands.r) as Vector3)).length())
		print("CROSS %-26s arms out %.2f of their length, level within %.2f, hands %.2f m apart, %.2f m up, %.3f m off the stick, frame %.3f m, back within %.2f m"
				% [look, worst.out, worst.level, worst.apart, worst.low, worst.off, worst.jump, worst.back])
		_expect(worst.out > 0.6 and worst.level < 0.25 and worst.low > 0.5, "%s: a body check shoves the stick out level across him (%.2f, %.2f, %.2f m up)" % [
				look, worst.out, worst.level, worst.low])
		_expect(worst.off < 0.05 and worst.apart > 0.25, "%s: both hands on it, apart (%.3f m off it, %.2f m)" % [look, worst.off, worst.apart])
		_expect(worst.jump < 0.3 and worst.back < 0.15, "%s: no jump in it (%.3f m a frame), and he carries it as before after (%.2f m)" % [
				look, worst.jump, worst.back])
		v.queue_free()


func _expect(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL ", what)


func _skater(role: String, team: int) -> Skater:
	var s := Skater.new()
	s.role = role
	s.team = team
	s.pos = Vector3(1.0, 0.0, 2.0)
	s.facing = 0.7
	return s


## The Druid's shape shift (ticket 164): a Druid's view draws his penguin while penguin_t > 0 (the model rebuilt as that
## look, not the fallback, with the shift's puff), syncs through the states shifted, and is himself again after.
func _check_shift(root: Node3D) -> void:
	for faction in ["realm", "greenskins"]:
		var v := SkaterView.new()
		root.add_child(v)
		v.setup(faction + "_druid", 1, Color(1.0, 0.45, 0.1))
		var s := _skater("druid", 1)
		s.look = faction + "_druid"
		s.penguin_t = 3.0
		s.shift_t = 0.0
		v.sync(s, DT)
		var puff := v.find_children("ShiftPuffFx", "", false, false).size() == 1
		var drawn := v.look
		var clips: bool = v._len.has("skate_stride") and v._len.has("shoot_release")
		for st in [Skater.State.SKATE, Skater.State.SHOOT, Skater.State.DEKE, Skater.State.STOP, Skater.State.CHECK]:
			s.set_state(st)
			for i in 10:
				s.state_t = i * DT
				s.shift_t = minf(s.shift_t + DT, Match.SHIFT_FX - 0.01)
				v.sync(s, DT)
		s.set_state(Skater.State.SKATE)
		s.penguin_t = 0.0
		s.shift_t = -1.0
		v.sync(s, DT)
		_expect(drawn == faction + "_penguin" and not v.fallback and clips and puff and v.look == faction + "_druid"
				and v.base_look == faction + "_druid" and v.find_children("ShiftPuffFx", "", false, false).is_empty(),
				"%s_druid shifts into %s (puff %s, clips %s) and back to %s" % [faction, drawn, puff, clips, v.look])


## The Sorcerer's mirrors (#522, Sean: "It looked like the characters flew in from far away instead of just appearing"): cast far
## from centre ice, turned any way, each copy stands at its spot with every bone, the stick's too, on it from the first
## frame, and her fake puck on its blade.
func _check_mirrors(root: Node3D) -> void:
	for look in _looks(["realm_sorcerer", "greenskins_sorcerer"]):
		var v := SkaterView.new()
		root.add_child(v)
		v.setup(look, 0, Color(0.2, 0.55, 1.0))
		var far := 0.0
		var puck := 0.0
		for side in [1.0, -1.0]:
			var s := _skater("sorcerer", 0)
			s.stick_side = side
			s.pos = Vector3(4.8 * side, 0.0, 17.4)
			s.facing = 0.6 + side
			s.vel = s.forward() * 8.0
			s.has_puck = true
			s.mirror_live = 5
			s.mirror_side = s.right()
			for i in 40:
				s.pos += s.vel * DT
				s.mirror_t = i * DT
				SkaterView.puck_at = s.blade()
				v.sync(s, DT)
				for j in [-1, 1]:
					var at := Mirrors.spot_pos(s, j)
					var c: SkaterView = v._mirror_view._copies[j]
					var skel: Skeleton3D = c._deke_hands._skel
					for b in skel.get_bone_count():
						far = maxf(far, (skel.global_transform * skel.get_bone_global_pose(b).origin).distance_to(at))
					if (v._mirror_view._pucks[j] as Node3D).visible:
						puck = maxf(puck, (v._mirror_view._pucks[j] as Node3D).global_position.distance_to(s.blade() - s.pos + at))
		_expect(far < 2.2 and puck < 0.01, "MIRRORS %s: every bone of her copies within %.2f m of where they stand (2.2), the fake puck %.3f m off" % [
				look, far, puck])
		v.queue_free()


func _check_look(root: Node3D, look: String) -> void:
	var role := String(ROLE_OF.get(look.get_slice("_", 1), look.get_slice("_", 1)))
	var goalie := role == "goalie"
	var v := SkaterView.new()
	root.add_child(v)
	var col := Color(0.2, 0.55, 1.0)
	v.setup(look, 0, col)
	_expect(not v.fallback, look + " loads (not the fallback)")
	if v.fallback:
		return
	for n in v._model.find_children("*", "MeshInstance3D", true, false):   # the stick's tape and grip in the team's colour (#503)
		var mi := n as MeshInstance3D
		for i in (mi.mesh.get_surface_count() if mi.mesh != null else 0):
			var m := mi.mesh.surface_get_material(i)
			if m != null and m.resource_name.begins_with("fb_team"):
				_expect(mi.get_surface_override_material(i) == SkaterView.team_material(col), "%s: %s of its %s is the team's colour" % [
						look, m.resource_name, mi.name])
	var want: Array = SKATER_CLIPS.duplicate()
	if goalie:
		want += GOALIE_CLIPS
	var ability := String(Skater.ABILITIES.get(look.trim_suffix("_lowpoly"), ""))
	if look.begins_with("realm_monk"):   # real skating and shots of their own (#442, #446); the others at their next rebuild
		want += ["skate_start", "skate_back", "wrist_windup", "wrist_release", "snap_release", "pass_windup", "pass_release"]
	if ability == "swing":
		want.append("swing")   # the barbarian's bat swing (#63); other looks get the clip at their next rebuild
	if ability == "arrow":
		want.append("bow")     # the Ranger's arrow off the bow-stick (#115)
	if ability == "freeze":
		want.append("cast")    # the Sorcerer's freeze: the staff raised and swept down (#126, #159)
	if ability == "smite":
		want.append("smite")   # the Paladin's overhead slam (#123)
	if ability == "roots":
		want.append("roots")   # the Druid's point and stamp (#141)
	if ability == "smoke":
		want += ["wrap", "wrap_b"]   # the Rogue's wrap-around (#283), forehand and backhand
		want.append("throw")   # the Rogue's smoke bomb thrown overhand (#174)
	if ability == "shield":
		want.append("bless")   # the Cleric's stick raised to a teammate (#175)
	if ability == "flurry":
		want.append("flurry")  # the Monk's jabs across the half circle (#173)
	if ability == "breath":
		want.append("breath")  # the Dragon-Knight rears back and throws his head forward breathing fire (#439)
	if not goalie:
		want.append("block")   # down on one knee to block (#154)
		want += ["celebrate_slide", "celebrate_knee"]   # the scorer's belly slide and one-knee fist pump (#433)
	var missing := []
	for c in want:
		if not v._len.has(c):
			missing.append(c)
	_expect(missing.is_empty(), "%s has every clip (missing %s)" % [look, missing])
	var skel := v._model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var stick := skel.find_bone("fb_stick")
	_expect(stick >= 0, look + " has the fb_stick bone")
	var info := {}
	var f := FileAccess.open("res://assets/skaters/%s.json" % look, FileAccess.READ)
	if f:
		info = JSON.parse_string(f.get_as_text())
	var stick_len: float = info.get("stick_len", 1.0)
	var s := _skater(role, 0)
	var worst := {}
	var deke_worst := {}
	var flurry_worst := {}
	for side in [1.0, -1.0]:
		s.stick_side = side
		var runs := [
			["glide", Skater.State.SKATE, {"vel": Vector3(0, 0, 5), "push": 0.0}],
			["stride", Skater.State.SKATE, {"vel": Vector3(0, 0, 7), "push": 1.0}],
			["carve+", Skater.State.SKATE, {"vel": Vector3(0, 0, 8), "push": 0.4, "lean": 0.9, "crossover": true}],
			["carve-", Skater.State.SKATE, {"vel": Vector3(0, 0, 8), "push": 0.4, "lean": -0.9, "crossover": true}],
			["idle", Skater.State.SKATE, {"vel": Vector3.ZERO, "push": 0.0}],
			["windup", Skater.State.SKATE, {"has_puck": true, "charge": 0.0}],
			["one_timer", Skater.State.SKATE, {"has_puck": false, "one_timer": true}],
			["shoot", Skater.State.SHOOT, {}],
			["stop", Skater.State.STOP, {"vel": Vector3(0, 0, 6)}],
			["check", Skater.State.CHECK, {}],
			["home", Skater.State.SKATE, {"vel": Vector3(0, 0, 5)}],   # (no deke for 0.7 s after a check: one cooldown)
			["deke+", Skater.State.DEKE, {"deke_dir": 1.0, "has_puck": true}],
			["deke-", Skater.State.DEKE, {"deke_dir": -1.0, "has_puck": true}],
			# a dangle's puck across to the backhand (#218: a light skater's spot, Match.BACKHAND*), held
			["across", Skater.State.SKATE, {"has_puck": true, "hand_f": -(Match.BACKHAND + Match.BACKHAND_REACH),
					"hand_z": Match.backhand_z(s)}],
			# #414: the toe drag pulled in close and the shield beside the skates, held (DekeHands moves the body for them)
			["toe", Skater.State.SKATE, {"has_puck": true, "hand_f": Match.TOE_F, "hand_z": Match.toe_z(s)}],
			["shield", Skater.State.SKATE, {"has_puck": true, "hand_f": -Match.shield_out(s),
					"hand_z": Match.shield_z(s)}],
			["stick", Skater.State.STICK, {} if goalie else {"stick_dir": Vector3(0, 0, 1), "sweep_from": Vector3(0.35, 0, Match.POKE_FROM)}],
			["down", Skater.State.DOWN, {"down_dir": Vector3(1, 0, 0)}],
			["getup", Skater.State.GETUP, {}],
			["celebrate", Skater.State.CELEBRATE, {}],
			["headless", Skater.State.HEADLESS, {"head_dir": Vector3(1, 0, 0)}],   # #63
			["back on", Skater.State.SKATE, {}],
		]
		if ability == "swing":
			runs.insert(runs.size() - 2, ["swing", Skater.State.SWING, {}])
		if ability == "arrow":
			runs.insert(runs.size() - 2, ["bow", Skater.State.BOW, {}])
		if ability == "freeze":
			runs.insert(runs.size() - 2, ["cast", Skater.State.CAST, {}])
		if ability == "smite":
			runs.insert(runs.size() - 2, ["smite", Skater.State.SMITE, {}])
		if ability == "roots":
			runs.insert(runs.size() - 2, ["roots", Skater.State.ROOTS, {}])
		if ability == "smoke":
			runs.insert(runs.size() - 2, ["throw", Skater.State.THROW, {}])
			runs.insert(runs.size() - 2, ["wrap+", Skater.State.WRAP, {"wrap_side": 1.0, "wrap_t": 0.0, "has_puck": true}])
			runs.insert(runs.size() - 2, ["wrap-", Skater.State.WRAP, {"wrap_side": -1.0, "wrap_t": 0.0, "has_puck": true}])
		if ability == "shield":
			runs.insert(runs.size() - 2, ["bless", Skater.State.BLESS, {}])
		if ability == "flurry":
			runs.insert(runs.size() - 2, ["flurry", Skater.State.FLURRY, {}])
		if ability == "breath":
			runs.insert(runs.size() - 2, ["breath", Skater.State.SKATE, {"breath_dir": Vector3(0, 0, 1)}])
		if not goalie:
			runs.insert(runs.size() - 2, ["block", Skater.State.BLOCK, {}])      # #154: down, then held
			runs.insert(runs.size() - 2, ["block_up", Skater.State.BLOCK_UP, {}])
			# the scorer's celebrations (#433): the belly slide from its dive, the knee from the goal
			runs.insert(runs.size() - 2, ["slide", Skater.State.CELEBRATE, {"cheer": Skater.CHEER_SLIDE, "cheer_t": 0.0}])
			runs.insert(runs.size() - 2, ["knee", Skater.State.CELEBRATE, {"cheer": Skater.CHEER_KNEE}])
		if goalie:
			runs += [
				["goalie", Skater.State.GOALIE, {}],
				["butterfly", Skater.State.BUTTERFLY, {}],
				["save+", Skater.State.SAVE, {"save_dir": 1.0, "save_high": true}],
				["save-", Skater.State.SAVE, {"save_dir": -1.0}],
				["save0", Skater.State.SAVE, {"save_dir": 0.0}],
				["glove", Skater.State.SAVE, {"save_move": Goalie.Move.GLOVE, "move_t": 0.25}],   # #104
				["blocker", Skater.State.SAVE, {"save_move": Goalie.Move.BLOCKER, "move_t": 0.25}],   # #104
				["pad_l", Skater.State.SAVE, {"save_move": Goalie.Move.PAD_L, "move_t": 0.25}],   # #104
				["pad_r", Skater.State.SAVE, {"save_move": Goalie.Move.PAD_R, "move_t": 0.25}],   # #104
				["five", Skater.State.SAVE, {"save_move": Goalie.Move.FIVE, "move_t": 0.25}],   # #104
			]
		for run in runs:
			s.set_state(run[1])
			s.vel = Vector3.ZERO
			s.push = 0.0
			s.lean = 0.0
			s.crossover = false
			s.charge = -1.0
			s.one_timer = false
			s.has_puck = false
			s.hand_f = Skater.HAND_F
			s.hand_z = s.carry_z()
			s.wrap_side = 0.0
			s.wrap_t = -1.0
			s.breath_t = -1.0
			s.breath_dir = Vector3.ZERO
			var heads := {}
			for k in run[2]:
				s.set(k, run[2][k])
			for i in 50:
				s.state_t = i * DT
				s.stride = fmod(i * DT * 1.3, 1.0)
				if run[0] == "windup":
					s.charge = minf(1.0, i * DT * 1.5)
				var wrapping: bool = run[0] in ["wrap+", "wrap-"]
				if wrapping:
					# #283: the puck's way round the post, as Wraparound.step moves it
					s.wrap_t = minf(s.state_t, Wraparound.TIME - 0.001)
					var wk := clampf(s.wrap_t / Wraparound.REACH_T, 0.0, 1.0)
					s.hand_f = lerpf(Skater.HAND_F, 0.78 if Wraparound.forehand(s) else -0.78, wk * wk)
					s.hand_z = lerpf(s.carry_z(), 1.07, wk)
				if run[0] == "breath":
					s.breath_t = i * DT if i * DT < DragonKnight.BREATH_FX else -1.0
				v.sync(s, DT)
				if run[0] == "breath" and i in [6, 15, 24]:
					# #439: where the mouth is (SkaterView.mouth_at): reared back, then thrown forward at the flames
					heads[i] = v.mouth_at(s)
				if wrapping and s.state_t <= Wraparound.REACH_T + 0.001:
					var bpw := skel.get_bone_global_pose(stick)
					var gtw := skel.global_transform
					var heel_w := gtw * (bpw * Vector3(0.0, stick_len / gtw.basis.y.length(), 0.0))
					var dw := Vector2(heel_w.x - s.blade().x, heel_w.z - s.blade().z).length()
					var wn := "wrap %s" % ("forehand" if Wraparound.forehand(s) else "backhand")
					if dw > float(deke_worst.get(wn, [0.0])[0]):
						deke_worst[wn] = [snappedf(dw, 0.01), i]
				if run[0] in ["deke+", "deke-"] and not goalie and s.state_t < Match.DEKE_TIME:
					# the drawn blade follows the puck across and back (#44: the hand stays, the puck moves)
					var bpd := skel.get_bone_global_pose(stick)
					var gtd := skel.global_transform
					var heel_d := gtd * (bpd * Vector3(0.0, stick_len / gtd.basis.y.length(), 0.0))
					var dd := Vector2(heel_d.x - s.blade().x, heel_d.z - s.blade().z).length()
					var dk := "%s side %+d" % [run[0], int(side)]
					if dd > float(deke_worst.get(dk, [0.0])[0]):
						deke_worst[dk] = [snappedf(dd, 0.01), i]
				if run[0] in ["across", "toe", "shield"] and not goalie and i >= 30:
					# the drawn blade follows a dangle's puck across to the backhand (#218: the deke's clip held)
					var bpa := skel.get_bone_global_pose(stick)
					var gta := skel.global_transform
					var heel_a := gta * (bpa * Vector3(0.0, stick_len / gta.basis.y.length(), 0.0))
					var da := Vector2(heel_a.x - s.blade().x, heel_a.z - s.blade().z).length()
					var ak := "%s side %+d" % [run[0], int(side)]
					if da > float(deke_worst.get(ak, [0.0])[0]):
						deke_worst[ak] = [snappedf(da, 0.01), i]
				if run[0] == "flurry" and s.state_t >= Match.FLURRY_FROM + 0.02 and s.state_t <= Match.FLURRY_TO:
					# the drawn blade is where the sim's flurry checks (#173: Match.flurry_at), along its path
					var bpf := skel.get_bone_global_pose(stick)
					var gtf := skel.global_transform
					var heel_f := gtf * (bpf * Vector3(0.0, stick_len / gtf.basis.y.length(), 0.0))
					var want_f := s.pos + Match.flurry_at(s, s.state_t)
					var df := Vector2(heel_f.x - want_f.x, heel_f.z - want_f.z).length()
					var fk := "side %+d" % int(side)
					if df > float(flurry_worst.get(fk, [0.0])[0]):
						flurry_worst[fk] = [snappedf(df, 0.01), i]
				for b in skel.get_bone_count():
					var o := skel.get_bone_global_pose(b).origin
					if not (is_finite(o.x) and is_finite(o.y) and is_finite(o.z)):
						_expect(false, "%s %s bone %s finite" % [look, run[0], skel.get_bone_name(b)])
						break
			if run[0] == "block":
				# #154: held down on the knee: the blade heel on the ice, nothing through it (a knee, a skate)
				var bpk := skel.get_bone_global_pose(stick)
				var gtk := skel.global_transform
				var heel_k := gtk * (bpk * Vector3(0.0, stick_len / gtk.basis.y.length(), 0.0))
				var low := INF
				var low_name := ""
				for b in skel.get_bone_count():
					var y := (gtk * skel.get_bone_global_pose(b).origin).y
					if y < low and skel.get_bone_name(b) != "fb_stick":
						low = y
						low_name = skel.get_bone_name(b)
				var top_k := (gtk * skel.get_bone_global_pose(v._head_bone) * Vector3.ZERO).y if v._head_bone >= 0 else -1.0
				print("BLOCK %-18s side %+d: blade heel %.2f m up; lowest bone %s %.2f m; the head's bone %.2f m up (size %d)" % [
						look, int(side), heel_k.y, low_name, low, top_k, s.size()])
				_expect(absf(heel_k.y) < 0.08 and low > -0.04, "%s side %+d: on one knee, the blade on the ice (%.2f m) and nothing through it (%s %.2f m)" % [
						look, int(side), heel_k.y, low_name, low])
			if run[0] == "headless" and not goalie:
				# #63: the head is off (its bone shrunk to nothing) and its copy is flying
				_expect(v._head_bone >= 0 and v._head_fly != null and skel.get_bone_pose_scale(v._head_bone).x < 0.01
						and v._head_fly.get_parent() == v, "%s side %+d: headless, the head is off and flying" % [look, int(side)])
			if run[0] == "breath" and heads.size() == 3:
				# #439: reared back at 0.1 s, the head thrown forward and down by the flames (0.25 s), still out at 0.4 s
				var fw := s.forward()
				var rear: Vector3 = heads[6]
				var out: Vector3 = heads[15]
				var hold: Vector3 = heads[24]
				var gain := (out - rear).dot(fw)
				print("BREATH %-16s side %+d: mouth %.2f m up reared, %.2f m up and %.2f m further forward thrown, %.2f held" % [
						look, int(side), rear.y, out.y, gain, (hold - rear).dot(fw)])
				_expect(gain > 0.12 and out.y < rear.y, "%s side %+d: the breath throws the head forward and down (%.2f m)" % [
						look, int(side), gain])
			if run[0] == "back on" and not goalie and v._head_bone >= 0:
				_expect(skel.get_bone_pose_scale(v._head_bone).is_equal_approx(Vector3.ONE) and v._head_fly.get_parent() == null,
						"%s side %+d: back on the ice, the head is back on" % [look, int(side)])
			if run[0] in ["glide", "stride", "idle", "carve+", "carve-"] and not goalie:
				var bp := skel.get_bone_global_pose(stick)
				var gt := skel.global_transform
				var heel := gt * (bp * Vector3(0.0, stick_len / gt.basis.y.length(), 0.0))
				var d := Vector2(heel.x - s.blade().x, heel.z - s.blade().z).length()
				var key := "%s side %+d" % [run[0], int(side)]
				worst[key] = [snappedf(d, 0.01), snappedf(heel.y, 0.01)]
				# (real skating, ticket 442: without the puck the stick swings with the stride, over the ice)
				var far := 0.42 if v._real and run[0] == "stride" else 0.3
				_expect(d < far and absf(heel.y) < 0.08, "%s %s: blade heel %.2f m from Skater.blade(), %.2f m up" % [
						look, key, d, heel.y])
			if goalie and run[0] in ["goalie", "butterfly"]:     # the stick on the side the sim puts the puck
				var bp := skel.get_bone_global_pose(stick)
				var gt := skel.global_transform
				var heel := gt * (bp * Vector3(0.0, stick_len / gt.basis.y.length(), 0.0))
				var grip := gt * bp.origin
				_expect((grip - s.pos).dot(s.right()) * side > 0.0, "%s %s side %+d: the stick hand on the puck's side" % [
						look, run[0], int(side)])
	print("LOOK %-18s clips %d  heel vs blade() %s" % [look, v._len.size(), worst])
	if not flurry_worst.is_empty():
		print("FLURRY %-16s blade heel vs Match.flurry_at, worst [m, frame]: %s" % [look, flurry_worst])
		for fk in flurry_worst:   # the sim checks FLURRY_R 0.4 round its point; the drawn heel within 0.35 of it
			_expect(float(flurry_worst[fk][0]) < 0.35, "%s flurry %s: the drawn blade is where the sim's jabs (%.2f m at frame %d)" % [
					look, fk, flurry_worst[fk][0], flurry_worst[fk][1]])
	if not deke_worst.is_empty():
		print("DEKE %-18s blade heel vs Skater.blade(), worst [m, frame]: %s" % [look, deke_worst])
		for dk in deke_worst:     # the puck sits 0.14 m along the blade from the heel; the skating check allows 0.3
			_expect(float(deke_worst[dk][0]) < 0.32, "%s %s: the drawn blade stays on the puck (%.2f m at frame %d)" % [
					look, dk, deke_worst[dk][0], deke_worst[dk][1]])
