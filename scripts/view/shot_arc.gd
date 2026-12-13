class_name ShotArc
extends Node3D
## Practice's shot arcs (#35, the owner: "In the practice mode also show the arc of the shot"): the path of the
## person's last shots (ShotDrill.arc), drawn as a thin glowing tube through the air with its shadow on the ice under
## it, so how high it flew reads from any camera. The newest is bright; the two before it stay, fainter, to compare
## with. Only in practice (Game makes it there); drawn after the puck has flown, never ahead of a shot: no aim help.

const KEEP := 3                # arcs on show: the newest and the two before it
const RADIUS := 0.028          # m: the tube (the puck is 7.6 cm across)
const SIDES := 6
const SHADOW_W := 0.05         # m: the shadow's width on the ice
const SHADOW_Y := 0.012        # just above the ice
const COLOR := Color(1.0, 0.82, 0.35)          # warm gold, like the HUD's
const SHADOW := Color(0.05, 0.04, 0.03, 0.45)
const FADE := [1.0, 0.45, 0.22]                # the newest, then older

var _arcs: Array[MeshInstance3D] = []          # newest first
var _shadows: Array[MeshInstance3D] = []
var _id := -1                                  # the ShotDrill.arc_id on show
var _n := 0                                    # how many points the newest has drawn


## Called every drawn frame with the drill's arc: a new id starts a new arc (the others fade back), more points grow it.
func sync(points: PackedVector3Array, id: int) -> void:
	if id != _id:
		if id <= 0:
			return
		_id = id
		_n = 0
		_push()
	if points.size() == _n or _arcs.is_empty():
		return
	_n = points.size()
	_arcs[0].mesh = tube(points, RADIUS, SIDES)
	_shadows[0].mesh = ribbon(points, SHADOW_W, SHADOW_Y)


## How many arcs are drawn, and the newest's point count (tools).
func state() -> Dictionary:
	return {"arcs": _arcs.size(), "points": _n, "id": _id}


func clear() -> void:
	for n in _arcs + _shadows:
		n.queue_free()
	_arcs.clear()
	_shadows.clear()
	_id = -1
	_n = 0


func _push() -> void:
	var a := MeshInstance3D.new()
	a.name = "Arc%d" % _id
	a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(a)
	var s := MeshInstance3D.new()
	s.name = "ArcShadow%d" % _id
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(s)
	_arcs.push_front(a)
	_shadows.push_front(s)
	while _arcs.size() > KEEP:
		_arcs.pop_back().queue_free()
		_shadows.pop_back().queue_free()
	for i in _arcs.size():
		_arcs[i].material_override = _mat(Color(COLOR, FADE[i]), true)
		_shadows[i].material_override = _mat(Color(SHADOW, SHADOW.a * FADE[i]), false)


static func _mat(c: Color, glow: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if c.a < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow:
		m.emission_enabled = true
		m.emission = Color(c.r, c.g, c.b)
		m.emission_energy_multiplier = 0.6 * c.a
	return m


## A tube of `sides` round the path (points closer than 2 cm apart are skipped).
static func tube(points: PackedVector3Array, r: float, sides: int) -> ArrayMesh:
	var pts := _thin(points)
	var mesh := ArrayMesh.new()
	if pts.size() < 2:
		return mesh
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	var side := Vector3.ZERO
	for i in pts.size():
		var t := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var ref := Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT
		var s := ref.cross(t).normalized() if side == Vector3.ZERO else (side - t * side.dot(t)).normalized()
		if s == Vector3.ZERO:
			s = ref.cross(t).normalized()
		side = s
		var u := t.cross(s).normalized()
		for k in sides:
			var a := TAU * float(k) / float(sides)
			var n := s * cos(a) + u * sin(a)
			verts.append(pts[i] + n * r)
			norms.append(n)
	for i in pts.size() - 1:
		for k in sides:
			var a0 := i * sides + k
			var a1 := i * sides + (k + 1) % sides
			var b0 := a0 + sides
			var b1 := a1 + sides
			idx.append_array([a0, b0, a1, a1, b0, b1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = idx
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


## A flat strip on the ice under the path (its shadow), w wide, at height y.
static func ribbon(points: PackedVector3Array, w: float, y: float) -> ArrayMesh:
	var flat := PackedVector3Array()
	for p in points:
		flat.append(Vector3(p.x, y, p.z))
	var pts := _thin(flat)
	var mesh := ArrayMesh.new()
	if pts.size() < 2:
		return mesh
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in pts.size():
		var t := pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]
		var s := Vector3(-t.z, 0.0, t.x).normalized() * w * 0.5
		verts.append_array([pts[i] - s, pts[i] + s])
		norms.append_array([Vector3.UP, Vector3.UP])
	for i in pts.size() - 1:
		var a := i * 2
		idx.append_array([a, a + 2, a + 1, a + 1, a + 2, a + 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = idx
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


static func _thin(points: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in points:
		if out.is_empty() or out[out.size() - 1].distance_to(p) > 0.02:
			out.append(p)
	return out
