class_name ClassFx
extends Node3D
## The December classes' effects, drawn (#386 the Dragon-Knight, #387 the Bulwark, #389 the Riftweaver, #388 the Bard):
## one child of a SkaterView while any of them shows on that skater (showing), worked out from the skater's own fields
## each frame, so replays and online clients draw them too. Simple meshes in the style of the other effects (unshaded,
## glowing, see-through); world-placed (its transform undoes the view's each frame, so the skater's turning doesn't
## swing them; not top_level, so a GLB export of the scene places them right too).
## - The Dragon-Knight: his breath, his fire shot and his scorched ice are a DragonFire child (#439: puffs of a baked
##   fire simulation, scripts/view/dragon_fire.gd), fed from his fields and this view's own history of where he skated
##   fast in the last TRAIL_LIFE (as the sim's trail); on anyone scorched, flames up the legs
##   and smoke behind (#456: a DragonFire of their own, `burn`); on a staggered goalie,
##   three sparks circling its head.

const FIRE := Color(1.0, 0.45, 0.08)
const FIRE_CORE := Color(1.0, 0.85, 0.3)
const TRAIL_N := 16
const MOUTH_H := 1.45           # m: the breath leaves this high and slopes to the ice at its end
const WARD := Color(0.45, 0.75, 1.0)
const WARD_CORE := Color(0.85, 0.95, 1.0)
const RIFT := Color(0.6, 0.35, 1.0)
const SONG := Color(1.0, 0.8, 0.3)
## The warp: the screen behind the sphere, pulled in toward its middle (most at the middle, none at its rim), a faint
## violet rim. Unshaded, no depth write: it bends what is behind it only.
const WARP_SHADER := """shader_type spatial;
render_mode unshaded, depth_draw_never, cull_back, shadows_disabled;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float pull = 0.02;
void fragment() {
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec2 off = NORMAL.xy * (1.0 - rim) * pull;
	vec3 back = textureLod(screen, SCREEN_UV - off, 0.0).rgb;
	ALBEDO = mix(back, vec3(0.55, 0.3, 0.95), smoothstep(0.75, 1.0, rim) * 0.35);
	ALPHA = 1.0 - smoothstep(0.85, 1.0, rim) * 0.6;
}
"""
const WALL_H := 1.7             # m: how tall the ward stands (the sim's WARD_HIGH is a little more: pucks just over it)

var _t := 0.0
var _fire: DragonFire          # the Dragon-Knight's breath, fire shot and scorched ice (#439: scripts/view/dragon_fire.gd)
var _hist: Array = []           # [pos, age]
var _burn: DragonFire          # flames up a scorched skater's legs (#456)
var _sparks: Array[MeshInstance3D] = []
var _wall: MeshInstance3D
var _rim: MeshInstance3D
var _glow: MeshInstance3D
var _soak: MeshInstance3D
var _warp: MeshInstance3D
var _song: MeshInstance3D
var _strum: MeshInstance3D
var _note: MeshInstance3D
var _gone: MeshInstance3D
var _come: MeshInstance3D
static var _mats := {}


## Whether a ClassFx has anything to draw for `s` now.
static func showing(s: Skater) -> bool:
	return DragonKnight.is_dragon(s) or s.scorch_t > 0.0 or s.stagger_t > 0.0 or Bulwark.is_bulwark(s) \
			or Riftweaver.is_riftweaver(s) or Bard.is_bard(s) or s.inspire > 0.0


static func mat(c: Color, alpha: float) -> StandardMaterial3D:
	var key := "%s|%.2f" % [c.to_html(), alpha]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = Color(c, alpha)
		m.no_depth_test = false
		_mats[key] = m
	return _mats[key]


func build(id: int) -> void:
	name = "ClassFx%d" % id


func _mesh(m: Mesh, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi


func update(s: Skater, dt: float) -> void:
	_t += dt
	global_transform = Transform3D.IDENTITY
	_dragon(s, dt)
	_scorched(s, dt)
	_stagger(s)
	_bulwark(s)
	_rift(s)
	_bard(s)


## The Bard (#388): a faint gold ring on the ice as far as his song reaches (wider and brighter through the chord, a
## second ring sweeping out as he strums), and on an inspired teammate a small gold note turning over its head.
func _bard(s: Skater) -> void:
	if _song == null:
		var t := TorusMesh.new()
		t.inner_radius = 0.97
		t.outer_radius = 1.0
		t.rings = 48
		t.ring_segments = 3
		_song = _mesh(t, mat(SONG, 0.35))
		_strum = _mesh(t, mat(SONG, 0.6))
		var q := SphereMesh.new()
		q.radius = 0.09
		q.height = 0.14
		_note = _mesh(q, mat(SONG, 0.9))
	var bard := Bard.is_bard(s) and not s.out_of_play()
	_song.visible = bard
	_strum.visible = bard and s.chord_t > 0.0
	if bard:
		var r := Bard.reach(s)
		_song.global_transform = Transform3D(Basis().scaled(Vector3(r, 1.0, r)), s.pos + Vector3(0.0, 0.03, 0.0))
		if s.chord_t > 0.0:
			var k := fmod(Bard.CHORD_TIME - s.chord_t, 0.75) / 0.75
			var rr := maxf(r * k, 0.2)
			_strum.global_transform = Transform3D(Basis().scaled(Vector3(rr, 1.0, rr)), s.pos + Vector3(0.0, 0.05, 0.0))
	_note.visible = s.inspire > 0.0 and not s.out_of_play()
	if _note.visible:
		_note.global_transform = Transform3D(Basis(), s.pos + Vector3(0.0, 2.15 + 0.05 * sin(Time.get_ticks_msec() * 0.006), 0.0))


## The Riftweaver (#389): the warp, a small sphere round his middle that bends the picture behind it (a screen-space
## refraction, WARP_SHADER: the owner's "warps the space around him like a black hole ... Make it visual distortion too"),
## and his blink: a violet ring closing where he was and one opening where he is, over BLINK_FX.
func _rift(s: Skater) -> void:
	if not Riftweaver.is_riftweaver(s):
		return
	if _warp == null:
		var sm := SphereMesh.new()
		sm.radius = Riftweaver.WARP_R
		sm.height = Riftweaver.WARP_R * 2.0
		sm.radial_segments = 24
		sm.rings = 12
		var sh := Shader.new()
		sh.code = WARP_SHADER
		var mt := ShaderMaterial.new()
		mt.shader = sh
		_warp = _mesh(sm, mt)
		var t := TorusMesh.new()
		t.inner_radius = 0.5
		t.outer_radius = 0.62
		t.rings = 24
		t.ring_segments = 4
		_gone = _mesh(t, mat(RIFT, 0.8))
		_come = _mesh(t, mat(RIFT, 0.8))
	_warp.visible = not s.out_of_play()
	_warp.global_transform = Transform3D(Basis(), s.pos + Vector3(0.0, 0.95, 0.0))
	var on := s.blink_t >= 0.0
	_gone.visible = on
	_come.visible = on
	if on:
		var k := clampf(s.blink_t / Riftweaver.BLINK_FX, 0.0, 1.0)
		_gone.global_transform = Transform3D(Basis().scaled(Vector3(1.0 - k, 0.3, 1.0 - k) * 1.2 + Vector3(0.01, 0.0, 0.01)),
				s.blink_from + Vector3(0.0, 0.9, 0.0))
		_come.global_transform = Transform3D(Basis().scaled(Vector3(0.4 + k, 0.3, 0.4 + k)), s.pos + Vector3(0.0, 0.08, 0.0))


## The Bulwark (#387): his ward, a wall of pale blue light WARD_HALF either side, WARD_OUT in front of him along
## ward_dir, with a brighter rim; his blade's glow while the ward pass is armed, a ring of light round the puck while
## it flies; a flash at his feet when a puck dies on him (absorb_t).
func _bulwark(s: Skater) -> void:
	if not Bulwark.is_bulwark(s):
		return
	if _wall == null:
		var b := BoxMesh.new()
		b.size = Vector3(Bulwark.WARD_HALF * 2.0, WALL_H, 0.04)
		_wall = _mesh(b, mat(WARD, 0.28))
		var rim := BoxMesh.new()
		rim.size = Vector3(Bulwark.WARD_HALF * 2.0 + 0.08, 0.06, 0.07)
		_rim = _mesh(rim, mat(WARD_CORE, 0.8))
		var sm := SphereMesh.new()
		sm.radius = 0.16
		sm.height = 0.32
		_glow = _mesh(sm, mat(WARD_CORE, 0.55))
		var t := TorusMesh.new()
		t.inner_radius = 0.55
		t.outer_radius = 0.8
		t.rings = 24
		t.ring_segments = 4
		_soak = _mesh(t, mat(WARD, 0.6))
	var up := s.ward_t > 0.0 and s.ward_dir != Vector3.ZERO
	_wall.visible = up
	_rim.visible = up
	if up:
		var n := s.ward_dir
		var x := Vector3.UP.cross(n).normalized()
		var basis := Basis(x, Vector3.UP, n)
		var k := clampf(s.ward_t / 0.25, 0.0, 1.0) * clampf((Bulwark.WARD_TIME - s.ward_t) / 0.12, 0.0, 1.0)
		var c := Vector3(s.pos.x, 0.0, s.pos.z) + n * Bulwark.WARD_OUT
		_wall.global_transform = Transform3D(Basis(x, Vector3.UP * maxf(k, 0.05), n), c + Vector3(0.0, WALL_H * 0.5 * k, 0.0))
		_rim.global_transform = Transform3D(basis, c + Vector3(0.0, WALL_H * k + 0.03, 0.0))
	var glow := s.ward_armed or s.ward_out
	_glow.visible = glow
	if glow:
		var at := SkaterView.puck_at if (s.ward_out or s.has_puck) else s.pos + s.blade()
		_glow.global_transform = Transform3D(Basis().scaled(Vector3.ONE * (1.0 + 0.15 * sin(_t * 12.0))), at + Vector3(0.0, 0.05, 0.0))
	_soak.visible = s.absorb_t > 0.0
	if _soak.visible:
		var a := 1.0 - s.absorb_t / 0.35
		_soak.global_transform = Transform3D(Basis().scaled(Vector3(0.6 + a * 0.6, 0.2, 0.6 + a * 0.6)), Vector3(s.pos.x, 0.06, s.pos.z))


func _dragon(s: Skater, dt: float) -> void:
	if not DragonKnight.is_dragon(s):
		return
	if _fire == null:
		_fire = DragonFire.new()
		_fire.build(s.id)
		add_child(_fire)
	# scorched ice: where he has skated fast lately (this view's own history of him, as the sim's trail)
	var v := Vector2(s.vel.x, s.vel.z).length()
	var flat := Vector3(s.pos.x, 0.0, s.pos.z)
	for h in _hist:
		h[1] += dt
	while not _hist.is_empty() and float(_hist[0][1]) > DragonKnight.TRAIL_LIFE:
		_hist.pop_front()
	var laid := false
	if v > DragonKnight.TRAIL_SPEED and not s.out_of_play() and (_hist.is_empty()
			or (_hist[_hist.size() - 1][0] as Vector3).distance_to(flat) >= DragonKnight.TRAIL_GAP):
		_hist.append([flat, 0.0])
		laid = true
		if _hist.size() > TRAIL_N:
			_hist.pop_front()
	var view := get_parent() as SkaterView
	var mouth := view.mouth_at(s) if view != null else s.pos + Vector3(0.0, MOUTH_H, 0.0) + s.forward() * 0.3
	var at := SkaterView.puck_at if s.fire_out or s.has_puck else s.pos + s.blade()
	_fire.update(s, dt, mouth, at, _hist, laid)


## The fire as plain quads for a GLB picture (DragonFire.bake), turned to face `cam`; null when there is none.
func bake_fire(cam: Vector3) -> MeshInstance3D:
	var legs := _burn.bake(cam) if _burn != null and _burn.visible else null
	var own := _fire.bake(cam) if _fire != null else null
	if own != null and legs != null:
		own.add_child(legs)
	return own if own != null else legs


func _scorched(s: Skater, dt: float) -> void:
	var on := s.scorch_t > 0.0 and not s.out_of_play()
	if on and _burn == null:
		_burn = DragonFire.new()
		_burn.build(s.id, true)
		add_child(_burn)
	elif not on and _burn != null:
		_burn.queue_free()   # (not just hidden: what is left of it would show again where he was at the next scorch)
		_burn = null
	if on:
		_burn.burn(s, dt, _legs(s))


## [left skate, left knee, right skate, right knee] of `s` as drawn (its pose's bones; about there without a skeleton).
func _legs(s: Skater) -> Array:
	var view := get_parent() as SkaterView
	var sk: Skeleton3D = view._skel if view != null else null
	var out := []
	for n in ["LeftFoot", "LeftLeg", "RightFoot", "RightLeg"]:
		var b := sk.find_bone(n) if sk != null else -1
		if b >= 0:
			out.append(sk.global_transform * sk.get_bone_global_pose(b).origin)
		else:
			out.append(s.pos + s.right() * (-0.14 if n.begins_with("Left") else 0.14) + Vector3(0.0, 0.08 if n.ends_with("Foot") else 0.5, 0.0))
	return out


func _stagger(s: Skater) -> void:
	var on := s.stagger_t > 0.0
	if on and _sparks.is_empty():
		var sm := SphereMesh.new()
		sm.radius = 0.07
		sm.height = 0.14
		for i in 3:
			_sparks.append(_mesh(sm, mat(FIRE_CORE, 0.9)))
	for i in _sparks.size():
		var f := _sparks[i]
		f.visible = on
		if on:
			var a := _t * 7.0 + i * TAU / 3.0
			f.global_transform = Transform3D(Basis(), s.pos + Vector3(cos(a) * 0.45, 2.15 + 0.05 * sin(a * 2.0), sin(a) * 0.45))
