class_name DevOverlay
extends Node3D
## Settings' Developer overlays (#169, the owner: "make a developer mode toggle that turns on indicators for passing
## direction (an arrow coming from the players skates), a shooting arc, and a small console showing logs relevant to the
## players experience"). One of these per person playing a skater on this PC (Game makes them while the setting is On;
## the console is scripts/view/dev_console.gd). A view only: it reads the sim and never changes it.
##
## - The pass arrow: flat on the ice from the skater's skates the exact way a pass on A would go now (Match.pass_way:
##   the left stick's way relative to the skater, straight ahead with it centred; the STICK_GRACE push too). It shows
##   while the skater carries the puck: ARROW_REST m long, and while A is held it grows with the pass's meter
##   (Skater.pass_charge) up to ARROW_FULL m at a full pass.
## - The shot's arc: while LT is held with the puck (Skater.charge, the meter filling), the flight the shot would have if
##   let go now, at the crosshair and the meter: Match.shot_velocity (what the release uses) from the blade, and a
##   throwaway Puck stepped forward with the sim's own physics (gravity, drag, the ice, the posts and the bar), drawn
##   as dots DOT_GAP m apart, ending where it crosses a goal line, hits the boards or stops (FLIGHT_MAX s at most).
##   Nobody else is on the ice in it: a goalie or a skater in the way is the player's to see.
## Each person's pieces sit on their own render layer (LAYER_BIT0 + their skater id) and each camera's cull mask
## (mask_for) shows only its own person's: in split screen every cell sees its own arrow and arc and nobody else's.
## The numbers are Claude's picks.

const LAYER_BIT0 := 10         # skater id's overlay on render layer 11 + id (bit 10 + id)
const IDS := 8                 # skaters and goalies (Match.skaters)
const ARROW_Y := 0.03          # m above the ice
const ARROW_START := 0.25      # m from the middle of the skates to the arrow's tail
const ARROW_REST := 3.0        # m: carrying the puck, A not held
const ARROW_FULL := 10.0       # m: A held to a full pass
const SHAFT_W := 0.16
const HEAD_W := 0.55
const HEAD_L := 0.7
const ARROW_COL := Color(1.0, 0.55, 0.08, 0.75)       # amber (it must read on white ice), fainter while A isn't held ...
const ARROW_HELD := Color(1.0, 0.6, 0.1, 0.95)        # ... and solid while it charges
const DOT_GAP := 0.6           # m between the arc's dots
const DOT_R := 0.07
const FLIGHT_MAX := 2.5        # s of flight followed
const STOPPED := 0.5           # m/s: a puck on the ice slower than this has stopped
const ARC_COL := Color(0.1, 0.5, 1.0, 0.95)           # a strong blue (frost white would vanish on the ice)
const END_COL := Color(0.9, 0.15, 0.1, 0.95)          # the last dot, red: where it ends

var skater_id := -1
var arrow: MeshInstance3D
var arc: MeshInstance3D
var arrow_len := 0.0           # what's drawn (tools): the arrow's length (0: none) ...
var arrow_way := Vector3.ZERO  # ... and its way
var arrow_from := Vector3.ZERO
var arc_points := PackedVector3Array()   # ... the arc's dots (empty: none)
var arc_end := ""              # ... and how it ends: "goal" (into a net), "boards", "stopped", "time"
var _mat_rest: StandardMaterial3D
var _mat_held: StandardMaterial3D
var _mat_arc: StandardMaterial3D
var _mat_end: StandardMaterial3D
static var _dot: Array = []    # a small sphere's arrays (built once)


func setup(id: int) -> void:
	skater_id = id
	name = "DevOverlay%d" % id
	_mat_rest = _mat(ARROW_COL)
	_mat_held = _mat(ARROW_HELD)
	_mat_arc = _mat(ARC_COL)
	_mat_end = _mat(END_COL)
	arrow = MeshInstance3D.new()
	arrow.name = "PassArrow%d" % id
	arc = MeshInstance3D.new()
	arc.name = "ShotArc%d" % id
	for mi: MeshInstance3D in [arrow, arc]:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = layer_of(id)
		mi.visible = false
		add_child(mi)


## The render layer bit of skater id's overlay.
static func layer_of(id: int) -> int:
	return 1 << (LAYER_BIT0 + clampi(id, 0, IDS - 1))


## A camera's cull mask: everything but the overlays, plus skater id's own (-1: none, the broadcast and replay cameras).
static func mask_for(id: int) -> int:
	var all := 0
	for i in IDS:
		all |= layer_of(i)
	var mask := 0xFFFFF & ~all
	if id >= 0 and id < IDS:
		mask |= layer_of(id)
	return mask


## The pass arrow's length for the pass's meter (Skater.pass_charge: -1 A not held, else Match.PASS_TAP..1).
static func arrow_length(pass_charge: float) -> float:
	if pass_charge < 0.0:
		return ARROW_REST
	return lerpf(ARROW_REST, ARROW_FULL, clampf(inverse_lerp(Match.PASS_TAP, 1.0, pass_charge), 0.0, 1.0))


## The shot's predicted flight if `s` let go now at the crosshair (aim_from, aim) and `power` (the meter): {points
## (the puck's centre each tick, from the blade), end ("goal", "boards", "stopped", "time"), v (as it leaves)}. Pure:
## a throwaway Puck, the match untouched.
static func shot_path(m: Match, s: Skater, aim_from: Vector3, aim: Vector3, power: float) -> Dictionary:
	var v := m.shot_velocity(s, aim_from, aim, power)
	var p := Puck.new()
	p.pos = m.blade_spot(s)
	p.vel = v
	var pts := PackedVector3Array([p.pos])
	var ev: Array = []
	var t := 0.0
	var end := "time"
	while t < FLIGHT_MAX:
		ev.clear()
		p.advance(Match.DT, ev)
		t += Match.DT
		pts.append(p.pos)
		if p.in_goal >= 0:
			end = "goal"
			break
		var hit := false
		for e in ev:
			if e["kind"] == "boards":
				hit = true
		if hit:
			end = "boards"
			break
		if not p.airborne() and p.vel.length() < STOPPED:
			end = "stopped"
			break
	return {"points": pts, "end": end, "v": v}


## Points along a path DOT_GAP apart (the first and the last kept).
static func dots(path: PackedVector3Array, gap := DOT_GAP) -> PackedVector3Array:
	var out := PackedVector3Array()
	if path.is_empty():
		return out
	out.append(path[0])
	var run := 0.0
	for i in range(1, path.size()):
		run += path[i].distance_to(path[i - 1])
		if run >= gap:
			out.append(path[i])
			run = 0.0
	if out[out.size() - 1] != path[path.size() - 1]:
		out.append(path[path.size() - 1])
	return out


## Every drawn frame. s: the sim's skater (its way, meters and puck); at: where it's drawn (interpolated); it: the
## person's last intent (the left stick; null: straight ahead); aim_from / aim: their crosshair's ray now (ZERO: none).
func sync(m: Match, s: Skater, at: Vector3, it: Intent, aim_from: Vector3, aim: Vector3) -> void:
	var carrying := m != null and s.has_puck and not s.is_goalie() and not s.out_of_play()
	arrow_len = 0.0
	if carrying:
		arrow_way = m.pass_way(s, it) if it != null else s.forward()
		arrow_len = arrow_length(s.pass_charge)
		arrow_from = Vector3(at.x, 0.0, at.z)
		arrow.mesh = arrow_mesh(arrow_from, arrow_way, arrow_len)
		arrow.material_override = _mat_held if s.pass_charge >= 0.0 else _mat_rest
	arrow.visible = carrying
	var shooting := carrying and s.charge >= 0.0 and aim != Vector3.ZERO
	arc_points = PackedVector3Array()
	arc_end = ""
	if shooting:
		var path := shot_path(m, s, aim_from, aim, maxf(Match.held_power(s), Match.MIN_POWER))   # #217: the shot it'd be
		arc_points = dots(path["points"])
		arc_end = path["end"]
		arc.mesh = dots_mesh(arc_points, _mat_arc, _mat_end)
	arc.visible = shooting


## Nothing drawn (the replay, a pause in the views).
func hide_all() -> void:
	arrow.visible = false
	arc.visible = false
	arrow_len = 0.0
	arc_points = PackedVector3Array()


## A flat arrow on the ice from `from` (ARROW_START out) along `way`, `length` m to its tip.
static func arrow_mesh(from: Vector3, way: Vector3, length: float) -> ArrayMesh:
	var f := Vector3(way.x, 0.0, way.z).normalized()
	var r := Vector3(f.z, 0.0, -f.x)
	var base := Vector3(from.x, ARROW_Y, from.z) + f * ARROW_START
	var tip := base + f * maxf(length - ARROW_START, HEAD_L + 0.1)
	var neck := tip - f * HEAD_L
	var v := PackedVector3Array([base - r * SHAFT_W * 0.5, base + r * SHAFT_W * 0.5, neck + r * SHAFT_W * 0.5,
			neck - r * SHAFT_W * 0.5, neck - r * HEAD_W * 0.5, neck + r * HEAD_W * 0.5, tip])
	var n := PackedVector3Array()
	for i in v.size():
		n.append(Vector3.UP)
	var idx := PackedInt32Array([0, 2, 1, 0, 3, 2, 4, 6, 5])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


## A small sphere at each point (the last one in end_mat).
static func dots_mesh(points: PackedVector3Array, mat: Material, end_mat: Material) -> ArrayMesh:
	if _dot.is_empty():
		var sm := SphereMesh.new()
		sm.radius = DOT_R
		sm.height = DOT_R * 2.0
		sm.radial_segments = 8
		sm.rings = 4
		_dot = sm.get_mesh_arrays()
	var mesh := ArrayMesh.new()
	if points.is_empty():
		return mesh
	var sv: PackedVector3Array = _dot[Mesh.ARRAY_VERTEX]
	var sn: PackedVector3Array = _dot[Mesh.ARRAY_NORMAL]
	var si: PackedInt32Array = _dot[Mesh.ARRAY_INDEX]
	for part in 2:
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var idx := PackedInt32Array()
		var from := 0 if part == 0 else points.size() - 1
		var to := points.size() - 1 if part == 0 else points.size()
		for k in range(from, to):
			var o := v.size()
			for j in sv.size():
				v.append(sv[j] + points[k])
				n.append(sn[j])
			for j in si:
				idx.append(o + j)
		if v.is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_INDEX] = idx
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat if part == 0 else end_mat)
	return mesh


static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = Color(c.r, c.g, c.b)
	m.emission_energy_multiplier = 0.5
	return m
