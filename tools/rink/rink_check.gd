extends SceneTree
## Headless check of the rink view (no window):
##   Godot_console --headless --path . --script res://tools/rink/rink_check.gd -- --check
## Builds RinkView and a PuckView and checks them against Rink (scripts/sim/rink.gd): the ice covers the rink and stops
## under the boards; the boards' inner face is Rink's outline (board_sd = 0) from the ice to BOARD_H, the kick plates
## in the defending team's colour; the glass stands on the boards up to GLASS_H; each net's posts and crossbar are
## round Rink.posts() / NET_H with radius POST_R, and the white frame and netting fill Rink.net_box; the painted
## markings were made from these same constants (assets/rink/layout.json); the Spoken Realms props loaded; the puck's
## bottom sits on the ice, its shadow stays on the ice when it flies, the streak shows only at speed.
## Then the same rink checks for the tavern (TavernView, #51; its lines start "tavern"), its props and patrons, and
## that it keeps the player camera's aisle round the boards clear, as the castle's walkway does; then the elven
## galleries (ElvenView, #203; lines "elven"): the same, its elves, the stream under the rink, the broadcast camera's
## room over the near terrace.
## Prints CHECK lines, a STATS line per arena (what it costs to draw: draws are mesh surfaces, each skinned patron one
## of them; shadows add the boards and nets again), and exits 1 if anything failed.

var _ok := true


func _check(good: bool, what: String) -> void:
	_ok = _ok and good
	print("CHECK %s %s" % ["ok  " if good else "FAIL", what])


func _verts(mi: MeshInstance3D) -> Array:
	var out := [PackedVector3Array(), PackedVector3Array(), PackedColorArray()]
	if mi == null or mi.mesh == null:
		return out
	for s in mi.mesh.get_surface_count():
		var arr := mi.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		out[0].append_array(v)
		out[1].append_array(n)
		var c = arr[Mesh.ARRAY_COLOR]
		if c != null and (c as PackedColorArray).size() == v.size():
			out[2].append_array(c)
		else:
			for i in v.size():
				out[2].append(Color.WHITE)
	return out


func _tri_area(mi: MeshInstance3D) -> float:
	var area := 0.0
	var arr := mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for i in range(0, idx.size(), 3):
		area += (v[idx[i + 1]] - v[idx[i]]).cross(v[idx[i + 2]] - v[idx[i]]).length() * 0.5
	return area


## Colours equal as vertex colours keep them (8 bits a channel).
func _same(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.01 and absf(a.g - b.g) < 0.01 and absf(a.b - b.b) < 0.01


## How far p is outside the box [bmin, bmax] along its worst axis (0 inside).
## The castle's crowd (#483): the painted fans, blue behind team 0's end and orange behind team 1's, and what the moods do
## to them: at rest most sit and next to nobody has an arm up; a goal puts the scoring side's arms up and the other
## side's hands on their heads, and it all dies down again; a check into the boards has the fans there bang on the glass;
## practice stays quiet; and the factions change ends.
func _castle_crowd(rink: RinkView) -> void:
	var n := _fans(rink, "")
	var life := rink.life
	var crowd := rink.get_node_or_null("Crowd") as MeshInstance3D
	var arr := crowd.mesh.surface_get_arrays(0)
	var marks := PackedVector2Array()
	var ends := [0, 0, 0, 0]       # team 0's and all of them behind -z's goal, team 1's and all behind +z's
	for i in range(0, (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), 4):
		var mark: Vector2 = arr[Mesh.ARRAY_TEX_UV2][i]
		marks.append(mark)
		var z: float = arr[Mesh.ARRAY_VERTEX][i].z
		if absf(z) > Rink.GOAL_Z:
			var end := 0 if z < 0.0 else 2
			ends[end + 1] += 1
			if (int(mark.y) & 1) == end / 2:
				ends[end] += 1
	_check(marks.size() > 1200 and marks.size() < 4000 and ends[0] > ends[1] * 0.85 and ends[2] > ends[3] * 0.85 and n >= 20 and n <= 32,
			"castle crowd: %d painted fans, %d of %d behind the -z goal are team 0's, %d of %d behind the +z one team 1's; %d animated" % [
			marks.size(), ends[0], ends[1], ends[2], ends[3], n])
	var m := Match.new([Match.USUAL, Match.USUAL], ["realm", "greenskins"])
	var run := func(secs: float, practice: bool) -> Array:
		for i in int(secs * 60.0):
			life.watch(m, practice)
			life.advance(1.0 / 60.0)
		var up := [0, 0]
		var sad := [0, 0]
		var of := [0, 0]
		var sitting := 0
		for mark in marks:
			var side := int(mark.y) & 1
			var pose := int(life.drawn(mark)[0])
			of[side] += 1
			up[side] += 1 if pose == 2 or pose == 3 else 0
			sad[side] += 1 if pose == 4 else 0
			sitting += 1 if pose == 0 else 0
		return [100 * up[0] / of[0], 100 * up[1] / of[1], 100 * sad[0] / of[0], 100 * sad[1] / of[1], 100 * sitting / marks.size()]
	var calm: Array = run.call(4.0, false)
	m.phase = Match.Phase.PLAY      # (as a client hears of it: the goal, then the pause)
	life.event({"kind": "goal", "team": 1, "who": 3}, m, false)
	life.watch(m, false)
	m.phase = Match.Phase.GOAL
	var goal: Array = run.call(2.5, false)
	m.phase = Match.Phase.FACEOFF
	var after: Array = run.call(6.0, false)
	m.phase = Match.Phase.GOAL
	life.event({"kind": "goal", "team": 0, "who": 0}, m, true)
	var practice: Array = run.call(4.0, true)
	m.phase = Match.Phase.FACEOFF
	_check(calm[0] < 12 and calm[1] < 12 and calm[4] > 60 and goal[1] > 80 and goal[2] > 50 and goal[0] < 12 and goal[3] < 5 and after[1] < 15
			and after[4] > 50 and practice[0] < 5 and practice[1] < 5,
			"crowd moods (%% arms up 0, 1; hands on heads 0, 1; seated): calm %s, team 1 scores %s, 6 s later %s, a practice goal %s" % [
			calm, goal, after, practice])
	var at := life.glass[2].position
	life.event({"kind": "pin", "who": 0, "target": 3, "pos": at * 0.96}, m, false)
	var banging := life.fans.filter(func(f: Dictionary) -> bool: return f["is"] == "bang")
	var close := banging.all(func(f: Dictionary) -> bool: return f.node.position.distance_to(at) < CrowdLife.BANG_R + 1.5)
	run.call(4.0, false)
	var still := life.fans.filter(func(f: Dictionary) -> bool: return f["is"] == "bang").size()
	_check(banging.size() >= 1 and close and still == 0,
			"glass: a hit on the boards has %d of the %d fans there bang on it, %d still at it 4 s later" % [banging.size(), life.glass.size(), still])
	life.turn(["greenskins", "realm"])
	var same := life.fans.size() == n and life.turned
	life.turn(["realm", "greenskins"])
	_check(same and life.fans.size() == n, "crowd: the factions change ends and back, %d animated fans still" % life.fans.size())


## Every arena's fans at the glass: on their feet between the boards and WALK, looping, no shadows, in the shader that takes
## them out of a camera's way. Returns how many animated fans in team colours loop.
func _fans(rink: RinkView, pre: String) -> int:
	var life := rink.life
	var good := 0
	var bad_place := 0
	rink.set_wall_fade(true)
	for g in life.glass:
		var d := Rink.board_sd(g.position)
		if d < RinkView.BOARD_T + 0.25 or d > 1.0 or absf(g.position.y) > 0.01:
			bad_place += 1
	var looping := 0
	for f in life.fans:
		if not f.has("dressed"):
			continue
		var ap: AnimationPlayer = f.ap
		if ap.is_playing() and ap.get_animation(ap.current_animation).loop_mode == Animation.LOOP_LINEAR:
			looping += 1
		for mi in f.node.find_children("*", "MeshInstance3D", true, false):
			if (mi as MeshInstance3D).material_override is ShaderMaterial and (mi as MeshInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				good += 1
	rink.set_wall_fade(false)
	_check(life.glass.size() == CrowdLife.GLASS and bad_place == 0 and good == looping and looping >= CrowdLife.GLASS,
			"%sfans at the glass: %d (want %d), %d out of place, %d of %d in the shader that clears a camera's way" % [pre, life.glass.size(),
			CrowdLife.GLASS, bad_place, good, looping])
	return looping


func _box_out(p: Vector3, bmin: Vector3, bmax: Vector3) -> float:
	var d := maxf(maxf(bmin.x - p.x, p.x - bmax.x), maxf(maxf(bmin.y - p.y, p.y - bmax.y), maxf(bmin.z - p.z, p.z - bmax.z)))
	return maxf(d, 0.0)


## Distance from p to the segment a-b.
func _seg_d(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _init() -> void:
	await process_frame
	var t0 := Time.get_ticks_msec()
	var rink := RinkView.new()
	root.add_child(rink)
	rink.build()
	var ms := Time.get_ticks_msec() - t0
	await process_frame
	_arena(rink, "", ["Braziers", "Towers", "Keep", "Gatehouse"])
	_castle_crowd(rink)
	_stats(rink, ms, "castle")
	_ice_looks(rink, "")
	_ward(rink, "", "castle")
	_cast(rink, "")
	root.remove_child(rink)
	rink.free()

	t0 = Time.get_ticks_msec()
	var tav := TavernView.new()
	root.add_child(tav)
	tav.build()
	ms = Time.get_ticks_msec() - t0
	await process_frame
	_arena(tav, "tavern ", TavernView.PROP_NODES)
	_tavern(tav)
	_ice_looks(tav, "tavern ")
	_ward(tav, "tavern ", "tavern")
	_cast(tav, "tavern ")
	_stats(tav, ms, "tavern")
	root.remove_child(tav)
	tav.free()

	t0 = Time.get_ticks_msec()
	var elv := ElvenView.new()
	root.add_child(elv)
	elv.build()
	ms = Time.get_ticks_msec() - t0
	await process_frame
	_arena(elv, "elven ", ElvenView.PROP_NODES)
	_elven(elv)
	_ice_looks(elv, "elven ")
	_ward(elv, "elven ", "elven")
	_cast(elv, "elven ")
	_stats(elv, ms, "elven")
	root.remove_child(elv)
	elv.free()

	# Puck.
	var pv := PuckView.new()
	root.add_child(pv)
	var puck := Puck.new()
	pv.sync(puck, 1.0 / 60.0)
	var body := pv.get_node("PuckBody") as MeshInstance3D
	var bottom := pv.position.y + body.position.y + body.get_aabb().position.y
	var shadow := pv.get_node("PuckShadow") as Node3D
	var streak := pv.get_node("PuckStreak") as Node3D
	var rest_ok := absf(bottom) < 1e-4 and not streak.visible
	puck.pos = Vector3(3, 1.2, 10)
	puck.vel = Vector3(0, 4, 30)
	puck.spin = 20.0
	pv.sync(puck, 1.0 / 60.0)
	var shadow_y := pv.position.y + shadow.position.y
	_check(rest_ok and absf(shadow_y - 0.004) < 1e-4 and streak.visible,
			"puck: bottom on the ice at rest (%.5f), shadow on the ice when lifted (y %.4f), streak at 30 m/s only" % [bottom, shadow_y])

	print("CHECKS %s" % ("ALL PASS" if _ok else "FAILED"))
	quit(0 if _ok else 1)


## The checks every arena shares (the rink is RinkView's in both), their lines prefixed with `pre`, and its props.
func _arena(rink: RinkView, pre: String, props: Array) -> void:
	var node := func(n: String) -> MeshInstance3D: return rink.get_node_or_null(n) as MeshInstance3D

	# Ice.
	var ice: MeshInstance3D = node.call("Ice")
	var iv: Array = _verts(ice)
	var worst_out := -1e9
	var worst_y := 0.0
	for p: Vector3 in iv[0]:
		worst_out = maxf(worst_out, Rink.board_sd(p))
		worst_y = maxf(worst_y, absf(p.y))
	var R := Rink.CORNER_R + 0.06
	var want := (2.0 * (Rink.HALF_W + 0.06)) * (2.0 * (Rink.HALF_L + 0.06)) - (4.0 - PI) * R * R
	var got := _tri_area(ice) if ice != null else 0.0
	_check_in(pre, ice != null and worst_out < 0.061 and worst_out > 0.059 and worst_y < 1e-6 and absf(got - want) / want < 0.003,
			"ice: flat on y = 0, reaches %.3f m under the boards (want 0.06), %.1f m2 of %.1f m2" % [worst_out, got, want])

	# Boards: the inward-facing part of the planks and the kick plates lies on the outline, ice to BOARD_H.
	for nm in ["Boards", "BoardTrim"]:
		var bv: Array = _verts(node.call(nm))
		var on_face := 0
		var off := 0.0
		var top := 0.0
		var low := 1e9
		var wrong_team := 0
		for i in (bv[0] as PackedVector3Array).size():
			var p: Vector3 = bv[0][i]
			var nn: Vector3 = bv[1][i]
			if nn.dot(Rink.board_normal(p)) > 0.95 and absf(Rink.board_sd(p)) < 0.02:
				on_face += 1
				off = maxf(off, absf(Rink.board_sd(p)))
				if nm == "BoardTrim" and p.y < RinkView.KICK_H - 1e-4:
					var c: Color = bv[2][i]
					var team := 0 if p.z < -0.01 else 1 if p.z > 0.01 else -1
					if team >= 0 and not _same(c, RinkView.team_color(team).darkened(0.1)):
						wrong_team += 1
				top = maxf(top, p.y)
				low = minf(low, p.y)
		if nm == "Boards":
			_check_in(pre, on_face > 100 and off < 1e-4 and absf(top - Rink.BOARD_H) < 1e-4 and absf(low - RinkView.KICK_H) < 1e-4,
					"boards: %d inner-face corners, %.5f m off Rink's outline, planks from %.3f to %.3f m (BOARD_H %.2f)" % [on_face, off, low, top, Rink.BOARD_H])
		else:
			_check_in(pre, on_face > 100 and off < 0.0015 and low < 1e-4 and wrong_team == 0,
					"kick plates: from the ice (%.3f m) on the outline (%.4f m off), %d corners in the wrong team's colour" % [low, off, wrong_team])

	# Glass.
	var gv: Array = _verts(node.call("Glass"))
	var g_off := 0.0
	var g_lo := 1e9
	var g_hi := -1e9
	for p: Vector3 in gv[0]:
		g_off = maxf(g_off, absf(Rink.board_sd(p) - RinkView.GLASS_O))
		g_lo = minf(g_lo, p.y)
		g_hi = maxf(g_hi, p.y)
	_check_in(pre, gv[0].size() > 100 and g_off < 1e-4 and g_lo >= Rink.BOARD_H and absf(g_hi - Rink.GLASS_H) < 1e-4,
			"glass: %.3f m behind the boards' face (%.5f off), from %.2f to %.2f m (GLASS_H %.2f)" % [RinkView.GLASS_O, g_off, g_lo, g_hi, Rink.GLASS_H])

	# Nets.
	for team in 2:
		var goal := Rink.own_goal(team)
		var tag := "Plus" if goal.z > 0.0 else "Minus"
		var fv: Array = _verts(node.call("NetFrame" + tag))
		var posts := Rink.posts(goal)
		var up := Vector3(0, Rink.NET_H, 0)
		var segs := [[posts[0], posts[0] + up], [posts[1], posts[1] + up], [posts[0] + up, posts[1] + up]]
		var red := 0
		var red_off := 0.0
		var seen := [0, 0, 0]
		var red_top := 0.0
		var box: Array = Rink.net_box(goal)
		var bmin: Vector3 = box[0]
		var bmax: Vector3 = box[1]
		var out_box := 0.0
		var back := 1e9
		for i in (fv[0] as PackedVector3Array).size():
			var p: Vector3 = fv[0][i]
			var c: Color = fv[2][i]
			back = minf(back, absf(absf(p.z) - (Rink.GOAL_Z + Rink.NET_DEPTH)))
			if not _same(c, RinkView.NET_RED):
				out_box = maxf(out_box, _box_out(p, bmin, bmax))   # the white frame (the posts stand half in front of the box)
			else:
				red += 1
				var best := 1e9
				for k in 3:
					var d := _seg_d(p, segs[k][0], segs[k][1])
					best = minf(best, d)
					if absf(d - Rink.POST_R) < 1e-4:
						seen[k] += 1                              # each tube's skin is at POST_R...
				red_off = maxf(red_off, best - Rink.POST_R)       # ...and nothing red sticks out past it
				red_top = maxf(red_top, p.y)
		_check_in(pre, red > 0 and red_off < 1e-4 and seen[0] > 0 and seen[1] > 0 and seen[2] > 0 and absf(red_top - (Rink.NET_H + Rink.POST_R)) < 1e-3,
				"net %s: posts and crossbar skins at POST_R round Rink.posts()/NET_H (%d/%d/%d corners, %.5f m past), bar top %.3f m (want %.3f)" % [
				tag, seen[0], seen[1], seen[2], maxf(red_off, 0.0), red_top, Rink.NET_H + Rink.POST_R])
		var nv: Array = _verts(node.call("Netting" + tag))
		for p: Vector3 in nv[0]:
			out_box = maxf(out_box, _box_out(p, bmin, bmax))
		_check_in(pre, out_box < 1e-3 and back < 1e-3 and nv[0].size() > 0,
				"net %s: frame and netting inside Rink.net_box (%.4f m out), the frame reaches the back (%.4f m short)" % [tag, out_box, back])

	# Markings painted from the same constants.
	var lay = JSON.parse_string(FileAccess.get_file_as_string("res://assets/rink/layout.json"))
	var same: bool = lay is Dictionary and is_equal_approx(lay["HALF_W"], Rink.HALF_W) and is_equal_approx(lay["HALF_L"], Rink.HALF_L) \
			and is_equal_approx(lay["BLUE_Z"], Rink.BLUE_Z) and is_equal_approx(lay["GOAL_Z"], Rink.GOAL_Z) \
			and is_equal_approx(lay["CREASE_R"], Rink.CREASE_R) and is_equal_approx(float(lay.get("CREASE_SIDE", 0.0)), Rink.CREASE_SIDE) and is_equal_approx(lay["FACEOFF_R"], Rink.FACEOFF_R) \
			and is_equal_approx(lay["END_DOT"][0], Rink.END_DOT.x) and is_equal_approx(lay["END_DOT"][1], Rink.END_DOT.y)
	_check_in(pre, same, "ice markings painted from Rink's constants (assets/rink/layout.json; if not, run tools/rink/make_rink_textures.py)")

	# Props.
	for nm in props:
		var mi: MeshInstance3D = node.call(nm)
		var tris := 0
		if mi != null and mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				tris += (mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		_check_in(pre, mi != null and tris > 1000 and mi.get_aabb().position.y > -0.05,
				"prop %s: %d triangles, standing on y = %.2f" % [nm, tris, mi.get_aabb().position.y if mi != null else 0.0])


## The ice looks (#185): every look builds ice.gdshader's material with its three textures, and every setting a look
## names is one of the shader's uniforms (a typo would be dropped without a word).
func _ice_looks(rink: RinkView, pre: String) -> void:
	var sh := load(RinkView.TEX + "ice.gdshader") as Shader
	var code := sh.code if sh != null else ""
	for look in RinkView.ICE_LOOKS:
		var m := rink._ice_mat(look)
		var missing := []
		for k in RinkView.ice_params(look):
			if code.find(" " + String(k) + " ") < 0 and code.find(" " + String(k) + ";") < 0:
				missing.append(k)
		var texs := 0
		for t in ["marks_tex", "layers_tex", "snow_tex"]:
			if m.get_shader_parameter(t) is Texture2D:
				texs += 1
		_check(m.shader == sh and missing.is_empty() and texs == 3,
				"%sice look %s: ice.gdshader, 3 textures (%d), unknown settings %s" % [pre, look, texs, missing])
	# Settings' Ice row (#185) lays each look on the ice standing, and back to the classic ice.jpg.
	var seen := []
	for look in ["classic"] + RinkView.ICE_LOOKS.keys() + ["classic"]:
		rink.set_ice(look)
		seen.append(rink.ice_now())
	_check(seen == ["classic"] + RinkView.ICE_LOOKS.keys() + ["classic"] and Settings.ICE_KEYS == ["classic"]
			+ RinkView.ICE_LOOKS.keys(), "%sset_ice lays every look on the ice: %s (Settings' Ice keys %s)" % [pre,
			"/".join(PackedStringArray(seen)), "/".join(PackedStringArray(Settings.ICE_KEYS))])


## The magic walls over the glass (#484, WardWall): in the arena's own look, on the glass's line from its top up, one draw;
## its shader compiles (a broken one has no parameters); a puck that meets the boards above the glass, and only there,
## starts a ring where it hit, four show at once, gone after LIFE; a replay shows it again at its own tick; the glow is
## for a loose puck up there near the wall. Taken down again (Game puts it up, the pictures' exports have none).
func _ward(rink: RinkView, pre: String, look: String) -> void:
	var ward := WardWall.new()
	rink.add_child(ward)
	ward.build(rink.ward_look())
	var mi := ward.get_node("Runes") as MeshInstance3D
	var v := _verts(mi)
	var off := 0.0
	var low := 1e9
	for p: Vector3 in v[0]:
		off = maxf(off, absf(Rink.board_sd(p) - RinkView.GLASS_O))
		low = minf(low, p.y)
	var names := []
	for u in ward.mat.shader.get_shader_uniform_list():
		names.append(String(u.name))
	var all := ["runes", "tint", "hot", "gaps", "rest", "base", "cell", "around", "cells", "hit_at", "hit_how", "puck"]
	var tex := ward.mat.get_shader_parameter("runes") as Texture2D
	_check_in(pre, rink.ward_look() == look and off < 0.03 and absf(low - Rink.GLASS_H) < 1e-4 and mi.mesh.get_surface_count() == 1
			and all.all(func(n: String) -> bool: return names.has(n)) and tex != null and tex.get_width() == 1024,
			"magic walls: %s, on the glass's line (%.3f m off) from %.2f m up, %d triangles in one draw, the shader compiles (%d parameters)" % [
			look, off, low, (v[0] as PackedVector3Array).size() / 3, names.size()])
	# a puck that flies over the glass comes back off the wall, and its event is the walls'
	var seen := []
	for y: float in [0.5, 2.0, 5.0, 9.0]:
		var pk := Puck.new()
		pk.pos = Vector3(Rink.HALF_W - 0.6, y, 3.0)
		pk.vel = Vector3(24.0, 2.0, 0.0)
		var ev := []
		for i in 6:
			pk.advance(1.0 / 60.0, ev)
		for e: Dictionary in ev:
			ward.event(e, 100)
		seen.append([ev.size() >= 1 and pk.vel.x < 0.0, ward.hits.size()])
	var strong := func() -> int:   # rings on the wall now
		var at: Projection = ward.mat.get_shader_parameter("hit_at")
		var n := 0
		for i in 4:
			n += int(at[i].w > 0.0)
		return n
	var pk2 := Puck.new()
	ward.sync(pk2, 0.1)
	var two: int = strong.call()
	for i in 5:
		ward.event({"kind": "boards", "pos": Vector3(Rink.HALF_W, 5.0, i), "speed": 10.0 + i, "glass": true}, 200)
	ward.sync(pk2, 0.0)
	var four: int = strong.call()
	ward.sync(pk2, WardWall.LIFE)
	var none: int = strong.call()
	ward.sync_replay(pk2, 99.0)
	var before: int = strong.call()
	ward.sync_replay(pk2, 112.0)
	var again: int = strong.call()
	ward.clear()
	_check_in(pre, seen == [[true, 0], [true, 0], [true, 1], [true, 2]] and two == 2 and four == 4 and none == 0 and before == 0
			and again == 2 and WardWall.LIFE < 1.0,
			"magic walls: the puck comes back at every height, a ring only over the glass (%s); %d at once of 7, all gone in %.2f s, a replay shows its %d again" % [
			str(seen), four, WardWall.LIFE, again])
	var glow := [WardWall.glow_at(Vector3(Rink.HALF_W - 0.5, 5.0, 0.0), false), WardWall.glow_at(Vector3(Rink.HALF_W - 0.5, 5.0, 0.0), true),
			WardWall.glow_at(Vector3(Rink.HALF_W - 0.5, 1.0, 0.0), false), WardWall.glow_at(Vector3(0.0, 5.0, 0.0), false)]
	_check_in(pre, glow[0] > 0.8 and glow[1] == 0.0 and glow[2] == 0.0 and glow[3] == 0.0,
			"magic walls: they glow by a loose puck up there and near only (%s)" % str(glow))
	rink.remove_child(ward)
	ward.free()


## The arena's own characters (#487, ArenaCast): there, out of the aisle round the boards and off the ice wherever they go,
## clear of the painted crowd, their feet holding the floor as they walk; and what each does: the drummers' strokes by
## what the match is doing (both on one beat, none in practice), the dragon's flights; the maid ducking from a puck on the
## glass near her and from no other; the lantern bearers' lanterns up at a goal, facing the ice.
func _cast(rink: RinkView, pre: String) -> void:
	var life := rink.life
	var cast := life.cast
	var m := Match.new([Match.USUAL, Match.USUAL], ["realm", "greenskins"])
	m.phase = Match.Phase.PLAY
	life.rest()
	var near := [1e9]
	var strokes := [0]
	var slide := []            # how fast the lower foot goes over the floor while its owner walks along at a steady pace
	var foot := {}
	var run := func(secs: float, practice := false) -> void:
		for i in int(secs * 60.0):
			life.watch(m, practice)
			life.advance(1.0 / 60.0)
			strokes[0] += cast.struck().size()
			for a in cast.actors:
				near[0] = minf(near[0], Rink.board_sd(a.node.position))
				a.ap.advance(1.0 / 60.0)
				if cast.kind == "castle" or i % 3 != 0:
					continue
				var sk := a.node.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
				var feet := []
				for b in ["LeftToeBase", "RightToeBase"]:
					feet.append(sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b)).origin)
				var was: Array = foot.get(a.node, [])
				var k := 0 if feet[0].y < feet[1].y else 1
				if a.clip == "walk_" and was.size() == 3 and was[2] and a.speed > 0.6 and absf(feet[0].y - feet[1].y) > 0.05:
					slide.append(Vector2(feet[k].x - was[k].x, feet[k].z - was[k].z).length() * 20.0)
				foot[a.node] = feet + [a.clip == "walk_" and a.speed > 0.6]
	var fans := (rink.get_node("Crowd") as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var crowd := func() -> float:      # m from a character to the nearest painted fan on its floor (99: none there)
		var best := 99.0
		for a in cast.actors:
			var p: Vector3 = a.node.position
			for i in range(0, fans.size(), 4):
				if absf(fans[i].y - p.y) < 1.2:
					var c := Geometry3D.get_closest_point_to_segment(Vector3(p.x, fans[i].y, p.z), fans[i], fans[i + 1])
					best = minf(best, Vector2(c.x - p.x, c.z - p.z).length())
		return best
	match cast.kind:
		"castle":
			var got := []
			for what in ["practice", "rest", "rush", "late", "goal"]:
				m.clock = 30.0 if what == "late" else 170.0
				m.skaters[0].pos = Vector3(0, 0, 16)
				m.skaters[0].vel = Vector3(0, 0, 8)
				m.skaters[0].has_puck = what == "rush"
				m.puck.pos = m.skaters[0].pos if what == "rush" else Vector3.ZERO
				if what == "goal":
					life.event({"kind": "goal", "team": 1, "who": 3}, m, false)
					m.phase = Match.Phase.GOAL
				run.call(1.0, what == "practice")
				strokes[0] = 0
				run.call(10.0, what == "practice")
				got.append([strokes[0], cast.actors[0].clip, cast.actors[1].clip])
				if what in ["practice", "rest"] and strokes[0] > 0:
					got.append("heard")
			_check_in(pre, cast.actors.size() == 2 and str(got) == str([[0, "rest", "rest"], [0, "slow", "slow"], [44, "beat", "beat"],
					[32, "beat", "beat"], [68, "wild", "wild"]]) and near[0] > RinkView.WALK and crowd.call() > 1.0,
					"drummers: 2, strokes heard in 10 s in practice, at rest, on a rush, in a close last minute, at a goal (two drums) %s; %.1f m from the boards, %.1f m from the fans" % [
					got, near[0], crowd.call()])
			life.rest()
			m.phase = Match.Phase.PLAY
			m.skaters[0].has_puck = false
			m.clock = Match.LENGTH
			cast.flights = 0
			var low := 1e9
			var close := 1e9
			var ends := {}
			for i in int(Match.LENGTH * 60.0):
				m.clock -= 1.0 / 60.0
				life.watch(m, false)
				life.advance(1.0 / 60.0)
				if cast.u >= 0.0:
					low = minf(low, cast.dragon.position.y)
					close = minf(close, Vector2(cast.dragon.position.x, cast.dragon.position.z).length())
					if absf(cast.dragon.position.x) < 20.0:
						ends[signf(cast.dragon.position.z)] = true
			var of_match := cast.flights
			life.rest()
			run.call(2.0, true)
			var hidden := not cast.dragon.visible
			m.overtime = true
			life.event({"kind": "goal", "team": 1, "who": 3}, m, true)
			run.call(2.0, true)
			var practice := cast.flights - of_match
			life.event({"kind": "goal", "team": 1, "who": 3}, m, false)
			run.call(2.0)
			var names := []
			for un in (cast.dragon.material_override as ShaderMaterial).shader.get_shader_uniform_list():
				names.append(String(un.name))
			_check_in(pre, of_match == 3 and hidden and practice == 0 and cast.flights == of_match + 1 and cast.dragon.visible and low > 30.0
					and close > 90.0 and ends.size() == 2 and names.has("beat") and names.has("seen"),
					"dragon: %d flights in 3 minutes of play, past both ends %s, %.0f m up and %.0f m out at least; none in practice; one for an overtime winner; the shader compiles %s" % [
					of_match, ends.keys(), low, close, names])
			life.rest()
		"tavern":
			run.call(60.0)
			var clear: float = crowd.call()
			slide.sort()
			var far := cast.ducks
			var a: Dictionary = cast.actors[0]
			life.event({"kind": "boards", "glass": true, "speed": 20.0, "pos": Vector3(a.at, 4.0, -a.end * Rink.HALF_L)}, m, false)     # (the other end's ducks)
			life.event({"kind": "boards", "glass": false, "speed": 20.0, "pos": Vector3(a.at, 0.5, a.end * Rink.HALF_L)}, m, false)
			var still: bool = a.clip != "duck" and a.state != "duck"
			life.event({"kind": "boards", "glass": true, "speed": 20.0, "pos": Vector3(a.at, 4.0, a.end * Rink.HALF_L)}, m, false)
			run.call(0.2)
			var down: bool = a.clip == "duck"
			run.call(4.0)
			var up: bool = a.clip != "duck"
			life.event({"kind": "goal", "team": 0, "who": 0}, m, false)
			m.phase = Match.Phase.GOAL
			run.call(2.0)
			var watching: bool = a.clip == "tray" and (a.node.basis.z as Vector3).z * a.end < -0.95
			_check_in(pre, cast.actors.size() == 2 and near[0] > RinkView.WALK and clear > 0.4 and far == 0 and still and down and up and watching
					and slide.size() > 40 and slide[slide.size() / 2] < 0.25,
					"maids: 2, %.1f m from the boards at least, %.2f m from the painted guests, a planted foot slides %.2f m/s; ducks from the glass near her only %s, up again %s, watches a goal %s" % [
					near[0], clear, slide[slide.size() / 2], still and down, up, watching])
		"elven":
			run.call(60.0)
			var clear: float = crowd.call()
			slide.sort()
			var carried: float = cast.actors[0].halo.global_position.y
			life.event({"kind": "goal", "team": 0, "who": 0}, m, false)
			m.phase = Match.Phase.GOAL
			run.call(2.5)
			var up := 0
			for a in cast.actors:
				var out := Rink.board_normal(a.node.position)
				if a.clip == "raise" and absf((a.node.basis.z as Vector3).dot(out)) > 0.95 and a.halo.global_position.y > carried + 0.4:
					up += 1
			m.phase = Match.Phase.PLAY
			run.call(3.0)
			var on := cast.actors.filter(func(a: Dictionary) -> bool: return a.clip == "walk_").size()
			_check_in(pre, cast.actors.size() == 4 and near[0] > RinkView.WALK and clear > 0.4 and up == 4 and on == 4 and slide.size() > 40
					and slide[slide.size() / 2] < 0.25,
					"lantern bearers: 4, %.1f m from the boards at least, %.2f m from the painted elves, a planted foot slides %.2f m/s; %d raise their lanterns to the ice at a goal, %d walk on after" % [
					near[0], clear, slide[slide.size() / 2], up, on])
	life.rest()


func _check_in(pre: String, good: bool, what: String) -> void:
	_check(good, pre + what)


## The tavern's own: its patrons (how many, looping, no shadows), the aisle round the boards (the player camera's room:
## nothing within RinkView.WALK of the boards below a camera's height but the rink itself), the hall round the
## broadcast camera (it must stand outside, where the one-sided walls vanish), few lights.
func _tavern(tav: TavernView) -> void:
	var n := tav.patrons.size()
	var looping := 0
	var shadows := 0
	var too_close := 1e9
	for pt in tav.patrons:
		var aps := pt.find_children("*", "AnimationPlayer", true, false)
		if not aps.is_empty():
			var ap := aps[0] as AnimationPlayer
			if ap.is_playing() and ap.get_animation(ap.current_animation).loop_mode == Animation.LOOP_LINEAR:
				looping += 1
		for mi in pt.find_children("*", "GeometryInstance3D", true, false):
			if (mi as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				shadows += 1
		too_close = minf(too_close, Rink.board_sd(pt.position))
	n += tav.life.glass.size() + tav.life.cast.actors.size()
	looping += tav.life.cast.actors.filter(func(a: Dictionary) -> bool: return a.ap.is_playing()).size()
	looping += _fans(tav, "tavern ")
	_check(n >= 30 and n <= 50 and looping == n and shadows == 0,
			"tavern patrons: %d animated (want 30 to 50), %d looping, %d meshes casting shadows" % [n, looping, shadows])
	var rink_parts := ["Ice", "Boards", "BoardTrim", "Glass", "GlassPosts", "NetFrameMinus", "NetFramePlus", "NettingMinus",
			"NettingPlus", "Floor"]
	var cam_top := 6.5
	var worst := 1e9
	var worst_at := ""
	for c in tav.get_children():
		if not c is MeshInstance3D or rink_parts.has(String(c.name)):
			continue
		var mi := c as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			for v: Vector3 in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				var p := mi.transform * v
				if p.y < cam_top and Rink.board_sd(p) < worst:
					worst = Rink.board_sd(p)
					worst_at = "%s at (%.1f, %.1f, %.1f)" % [c.name, p.x, p.y, p.z]
	_check(worst >= RinkView.WALK and too_close >= RinkView.WALK,
			"tavern aisle: nothing within %.1f m of the boards below %.1f m (closest %.2f m: %s; patrons %.2f m)" % [
			RinkView.WALK, cam_top, worst, worst_at, too_close])
	var bc := Vector3(BroadcastCam.BACK, BroadcastCam.HEIGHT, 0.0)
	var lights := tav.find_children("*", "Light3D", true, false).filter(func(l): return (l as Light3D).light_cull_mask != SkaterView.LIGHT_LAYER).size()   # (#327: the skater fill lights only the skaters)
	var crowd := tav.get_node_or_null("Crowd") as MeshInstance3D
	var sprites := 0
	if crowd != null:
		sprites = (crowd.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 4
	var near := tav.get_node_or_null("NearTimber") as MeshInstance3D
	var near_x := -1e9
	if near != null:
		for p: Vector3 in near.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			near_x = maxf(near_x, p.x)
	_check(absf(bc.x) > TavernView.HALL_X and lights <= 12 and sprites > 200 and near != null and near_x < 0.3,
			"tavern hall: broadcast camera outside the near wall (x %.0f, wall %.0f), %d lights, %d painted patrons, near roof timbers to x %.2f" % [
			bc.x, -TavernView.HALL_X, lights, sprites, near_x])


## The elven galleries' own (#203): its elves (how many, looping, no shadows), the aisle round the boards (nothing within
## RinkView.WALK of the boards above the ice's level and below a camera's height but the rink itself: the stream's
## channel is cut below the ground), few lights, the painted crowd, the stream crossing under the boards on both sides
## with its fall and the shaders the game swaps in, and nothing of the arena within reach of the broadcast camera's path
## (it slides along the near side, x = BACK, at HEIGHT, as the puck goes up and down the ice).
func _elven(elv: ElvenView) -> void:
	var n := elv.patrons.size()
	var looping := 0
	var shadows := 0
	var too_close := 1e9
	for pt in elv.patrons:
		var aps := pt.find_children("*", "AnimationPlayer", true, false)
		if not aps.is_empty():
			var ap := aps[0] as AnimationPlayer
			if ap.is_playing() and ap.get_animation(ap.current_animation).loop_mode == Animation.LOOP_LINEAR:
				looping += 1
		for mi in pt.find_children("*", "GeometryInstance3D", true, false):
			if (mi as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				shadows += 1
		too_close = minf(too_close, Rink.board_sd(pt.position))
	n += elv.life.glass.size() + elv.life.cast.actors.size()
	looping += elv.life.cast.actors.filter(func(a: Dictionary) -> bool: return a.ap.is_playing()).size()
	looping += _fans(elv, "elven ")
	_check(n >= 30 and n <= 50 and looping == n and shadows == 0,
			"elven elves: %d animated (want 30 to 50), %d looping, %d meshes casting shadows" % [n, looping, shadows])
	var rink_parts := ["Ice", "Boards", "BoardTrim", "Glass", "GlassPosts", "NetFrameMinus", "NetFramePlus", "NettingMinus",
			"NettingPlus"]
	var cam_top := 6.5
	var worst := 1e9
	var worst_at := ""
	var bc := Vector3(BroadcastCam.BACK, BroadcastCam.HEIGHT, 0.0)
	var cam_room := 1e9
	var cam_at := ""
	for c in elv.get_children():
		if not c is MeshInstance3D or rink_parts.has(String(c.name)):
			continue
		var mi := c as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			for v: Vector3 in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				var p := mi.transform * v
				if p.y > 0.05 and p.y < cam_top and Rink.board_sd(p) < worst:
					worst = Rink.board_sd(p)
					worst_at = "%s at (%.1f, %.1f, %.1f)" % [c.name, p.x, p.y, p.z]
				var q := Vector3(bc.x, bc.y, clampf(p.z, -Rink.HALF_L, Rink.HALF_L))
				if p.distance_to(q) < cam_room:
					cam_room = p.distance_to(q)
					cam_at = "%s at (%.1f, %.1f, %.1f)" % [c.name, p.x, p.y, p.z]
	_check(worst >= RinkView.WALK and too_close >= RinkView.WALK,
			"elven aisle: nothing within %.1f m of the boards from the ice to %.1f m (closest %.2f m: %s; elves %.2f m)" % [
			RinkView.WALK, cam_top, worst, worst_at, too_close])
	_check(cam_room > 8.0, "elven broadcast camera: nothing within 8 m of its path (closest %.1f m: %s)" % [cam_room, cam_at])
	var lights := elv.find_children("*", "Light3D", true, false).filter(func(l): return (l as Light3D).light_cull_mask != SkaterView.LIGHT_LAYER).size()   # (#327: the skater fill lights only the skaters)
	var crowd := elv.get_node_or_null("Crowd") as MeshInstance3D
	var sprites := 0
	if crowd != null:
		sprites = (crowd.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 4
	_check(lights <= 12 and sprites > 200, "elven lights and crowd: %d lights, %d painted elves" % [lights, sprites])
	# the stream: water reaching the boards' feet on both sides, under the ice's level, a fall, the shaders on in the game
	var water := elv.get_node_or_null("Water") as MeshInstance3D
	var reach := [1e9, 1e9]
	var low := -1e9
	if water != null:
		for p: Vector3 in water.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			low = maxf(low, p.y)
			var side := 0 if p.x < 0.0 else 1
			reach[side] = minf(reach[side], absf(absf(p.x) - Rink.HALF_W))
	var falls := elv.get_node_or_null("Falls") as MeshInstance3D
	elv.set_wall_fade(true)
	var live: bool = water != null and falls != null and water.material_override is ShaderMaterial \
			and falls.material_override is ShaderMaterial
	elv.set_wall_fade(false)
	_check(water != null and falls != null and reach[0] < 0.5 and reach[1] < 0.5 and low < -0.1 and live,
			"elven stream: under the boards on both sides (%.2f m, %.2f m from their faces), water at most y %.2f, falls, shaders in the game %s" % [
			reach[0], reach[1], low, live])


func _stats(rink: Node, ms: int, tag: String) -> void:
	var meshes := 0
	var tris := 0
	var mats := {}
	for n in rink.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		meshes += 1
		for s in mi.mesh.get_surface_count():
			tris += (mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			var m := mi.mesh.surface_get_material(s)
			if m:
				mats[m] = true
	var lights := rink.find_children("*", "Light3D", true, false)
	var skinned := 0
	var surfaces := 0
	for n in rink.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh != null:
			surfaces += mi.mesh.get_surface_count()
			if mi.skin != null or mi.get_parent() is Skeleton3D:
				skinned += 1
	print("STATS %s: %d mesh nodes, %d surfaces (draws, before shadows), %d of them skinned, %d triangles, %d materials, %d lights, built in %d ms" % [
			tag, meshes, surfaces, skinned, tris, mats.size(), lights.size(), ms])
