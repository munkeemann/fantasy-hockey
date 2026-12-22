class_name GuidedTrail
extends Node3D
## The Cleric's guided shot's golden trail (#175, the owner: "it leaves a golden trail as it curves"). A PuckView child:
## while the puck is guided (Puck.guide_t >= 0) it remembers where the puck has been, and draws a ribbon of gold light
## along that path, bright at the puck and thinning and fading behind it; once the magic ends the whole trail fades
## over FADE. Two crossed ribbons (one flat, one upright) so it reads from any camera, one ArrayMesh rebuilt each frame.
## It sits in the puck view's frame (the points are placed back from the world into it), so the pictures' GLB export
## sees a plain mesh.

const GOLD := SmiteFx.GOLD
const CORE := SmiteFx.CORE
const STEP := 0.12             # m between points kept
const MAX_POINTS := 80         # about 10 m of trail
const WIDTH := 0.22            # m across at the puck
const LIFE := 0.5              # s a point lasts once laid
const FADE := 0.6              # s the whole trail takes to fade once the magic ends

var _pts: Array = []           # [world position, age s]
var _mesh_i: MeshInstance3D
var _mat: StandardMaterial3D
var rift := false             # #460: a violet one instead, while the puck swings round a Riftweaver (Puck.rift_turn)
var _off := -1.0               # s since the magic ended, -1 while it's on (or nothing to show)


func _init() -> void:
	name = "GuidedTrail"
	_mesh_i = MeshInstance3D.new()
	_mesh_i.name = "GuidedTrailMesh"
	_mesh_i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.vertex_color_use_as_albedo = true
	_mesh_i.material_override = _mat
	add_child(_mesh_i)


func _on(p: Puck) -> bool:
	return p.holder < 0 and absf(p.rift_turn) > 0.02 if rift else p.guide_t >= 0.0


## Each frame: `p` the puck, `dt` this frame's time (0 when paused).
func sync(p: Puck, dt: float) -> void:
	for q in _pts:
		q[1] = float(q[1]) + dt
	if _on(p):
		if _off >= 0.0:
			_pts.clear()           # a new guided shot
		_off = -1.0
		if _pts.is_empty() or (p.pos - (_pts[_pts.size() - 1][0] as Vector3)).length() >= STEP:
			_pts.append([p.pos, 0.0])
			if _pts.size() > MAX_POINTS:
				_pts.pop_front()
	elif not _pts.is_empty():
		_off = 0.0 if _off < 0.0 else _off + dt
		if _off >= FADE:
			_pts.clear()
			_off = -1.0
	while not _pts.is_empty() and float(_pts[0][1]) > LIFE:
		_pts.pop_front()
	_build(p)


func _build(p: Puck) -> void:
	if _pts.size() < 2:
		_mesh_i.mesh = null
		return
	var fade := 1.0 if _off < 0.0 else clampf(1.0 - _off / FADE, 0.0, 1.0)
	var pts: Array = []
	for q in _pts:
		pts.append(q)
	if _on(p):
		pts.append([p.pos, 0.0])   # up to the puck itself
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	var n := pts.size()
	for ribbon in 2:
		var base := v.size()
		for i in n:
			var w: Vector3 = pts[i][0]
			var ahead: Vector3 = pts[mini(i + 1, n - 1)][0]
			var behind: Vector3 = pts[maxi(i - 1, 0)][0]
			var dir := (ahead - behind)
			dir = dir.normalized() if dir.length() > 1e-4 else Vector3.FORWARD
			var side := dir.cross(Vector3.UP)
			side = side.normalized() if side.length() > 1e-4 else Vector3.RIGHT
			var across := side if ribbon == 0 else dir.cross(side).normalized()
			var u := float(i) / float(n - 1)              # 0 the tail, 1 the puck
			var life := clampf(1.0 - float(pts[i][1]) / LIFE, 0.0, 1.0)
			var wd := WIDTH * (0.25 + 0.75 * u)
			var a := life * fade * (0.3 + 0.7 * u)
			var col := ClassFx.RIFT.lerp(Color(0.9, 0.8, 1.0), u * 0.5) if rift else GOLD.lerp(CORE, u * 0.6)
			col.a = a * (0.9 if ribbon == 0 else 0.6)
			var local := w - p.pos
			v.append(local + across * wd)
			v.append(local - across * wd)
			c.append(col)
			c.append(col)
		for i in n - 1:
			var a0 := base + i * 2
			idx.append_array([a0, a0 + 1, a0 + 2, a0 + 1, a0 + 3, a0 + 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_mesh_i.mesh = mesh
