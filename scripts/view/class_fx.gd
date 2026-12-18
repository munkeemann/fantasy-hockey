class_name ClassFx
extends Node3D
## The December classes' effects, drawn (#386 the Dragon-Knight, #387 the Bulwark, #389 the Riftweaver, #388 the Bard):
## one child of a SkaterView while any of them shows on that skater (showing), worked out from the skater's own fields
## each frame, so replays and online clients draw them too. Simple meshes in the style of the other effects (unshaded,
## glowing, see-through); world-placed (its transform undoes the view's each frame, so the skater's turning doesn't
## swing them; not top_level, so a GLB export of the scene places them right too).
## - The Dragon-Knight: his breath, a cone of fire along breath_dir that reaches out over DragonKnight.BREATH_HIT and
##   fades by BREATH_FX; his fire shot, flames round the puck (SkaterView.puck_at) while it is armed on his blade or
##   burning in flight (fire_out); scorched ice, little flames where he skated in the last TRAIL_LIFE (this view's own
##   history of him, as the sim's trail); on anyone scorched, embers at the skates; on a staggered goalie, three sparks
##   circling its head.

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
var _cone: MeshInstance3D
var _core: MeshInstance3D
var _puck_fire: Array[MeshInstance3D] = []
var _flames: Array[MeshInstance3D] = []
var _hist: Array = []           # [pos, age]
var _embers: MeshInstance3D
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


## A cone along +y, its tip at the origin, 1 m long, radius 1 at its end.
static func _cone_mesh() -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 1.0
	c.bottom_radius = 0.02
	c.height = 1.0
	c.radial_segments = 20
	c.rings = 1
	return c


static func _flame_mesh() -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = 0.12
	c.height = 0.35
	c.radial_segments = 8
	c.rings = 1
	return c


func update(s: Skater, dt: float) -> void:
	_t += dt
	global_transform = Transform3D.IDENTITY
	_dragon(s, dt)
	_scorched(s)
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
	if _cone == null:
		_cone = _mesh(_cone_mesh(), mat(FIRE, 0.55))
		_core = _mesh(_cone_mesh(), mat(FIRE_CORE, 0.7))
		for i in 3:
			_puck_fire.append(_mesh(_flame_mesh(), mat(FIRE if i != 1 else FIRE_CORE, 0.8)))
		for i in TRAIL_N:
			_flames.append(_mesh(_flame_mesh(), mat(FIRE, 0.75)))
	# the breath
	var on := s.breath_t >= 0.0 and s.breath_dir != Vector3.ZERO
	_cone.visible = on
	_core.visible = on
	if on:
		var reach := clampf(s.breath_t / DragonKnight.BREATH_HIT, 0.0, 1.0)
		var fade := clampf((DragonKnight.BREATH_FX - s.breath_t) / 0.3, 0.0, 1.0)
		var length := DragonKnight.BREATH_LEN * reach
		var from := s.pos + Vector3(0.0, MOUTH_H, 0.0) + s.breath_dir * 0.3
		var to := s.pos + s.breath_dir * (DragonKnight.BREATH_LEN * reach) + Vector3(0.0, 0.35, 0.0)
		var axis := (to - from).normalized()
		var r := maxf(length, 0.05) * tan(DragonKnight.BREATH_HALF) * maxf(fade, 0.05)
		var flick := 1.0 + 0.08 * sin(_t * 40.0)
		_cone.global_transform = _along(from, axis, (to - from).length(), r * flick)
		_core.global_transform = _along(from, axis, (to - from).length() * 0.75, r * 0.45 * flick)

	# the fire puck: armed on his blade, or burning in flight
	var burn := s.fire_armed or s.fire_out
	for i in _puck_fire.size():
		var f := _puck_fire[i]
		f.visible = burn
		if burn:
			var at := SkaterView.puck_at if s.fire_out or s.has_puck else s.pos + s.blade()
			var off := Vector3(cos(_t * 9.0 + i * 2.1), 0.0, sin(_t * 9.0 + i * 2.1)) * 0.05
			var h := 1.0 + 0.35 * sin(_t * 23.0 + i * 1.7)
			f.global_transform = Transform3D(Basis().scaled(Vector3(1.0, h * (1.4 if i == 1 else 1.0), 1.0)),
					at + off + Vector3(0.0, 0.17 * h, 0.0))
	# scorched ice: where he has skated fast lately
	var v := Vector2(s.vel.x, s.vel.z).length()
	var flat := Vector3(s.pos.x, 0.0, s.pos.z)
	for h in _hist:
		h[1] += dt
	while not _hist.is_empty() and float(_hist[0][1]) > DragonKnight.TRAIL_LIFE:
		_hist.pop_front()
	if v > DragonKnight.TRAIL_SPEED and not s.out_of_play() and (_hist.is_empty()
			or (_hist[_hist.size() - 1][0] as Vector3).distance_to(flat) >= DragonKnight.TRAIL_GAP):
		_hist.append([flat, 0.0])
		if _hist.size() > TRAIL_N:
			_hist.pop_front()
	for i in _flames.size():
		var f := _flames[i]
		f.visible = i < _hist.size()
		if f.visible:
			var age: float = _hist[i][1]
			var k := clampf(1.0 - age / DragonKnight.TRAIL_LIFE, 0.0, 1.0)
			var wob := 1.0 + 0.3 * sin(_t * 19.0 + i * 1.3)
			f.global_transform = Transform3D(Basis().scaled(Vector3(k + 0.2, (k + 0.1) * wob * 1.3, k + 0.2)),
					(_hist[i][0] as Vector3) + Vector3(0.0, 0.17 * (k + 0.1) * wob * 1.3, 0.0))


## A transform that lays _cone_mesh's tip at `from`, its axis along `axis`, `length` long and `r` wide at its end.
static func _along(from: Vector3, axis: Vector3, length: float, r: float) -> Transform3D:
	var y := axis
	var x := y.cross(Vector3.UP)
	if x.length() < 0.01:
		x = Vector3.RIGHT
	x = x.normalized()
	var z := x.cross(y).normalized()
	var b := Basis(x * r, y * length, z * r)
	return Transform3D(b, from + axis * length * 0.5)


func _scorched(s: Skater) -> void:
	var on := s.scorch_t > 0.0
	if on and _embers == null:
		var t := TorusMesh.new()
		t.inner_radius = 0.35
		t.outer_radius = 0.5
		t.rings = 20
		t.ring_segments = 4
		_embers = _mesh(t, mat(FIRE, 0.7))
	if _embers != null:
		_embers.visible = on
		if on:
			var k := clampf(s.scorch_t / DragonKnight.SCORCH_TIME, 0.0, 1.0)
			_embers.global_transform = Transform3D(Basis().scaled(Vector3(1.0, 0.15, 1.0) * (0.8 + 0.2 * k)),
					s.pos + Vector3(0.0, 0.05, 0.0))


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
