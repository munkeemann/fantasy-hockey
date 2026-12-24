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
## The lens round a Riftweaver (#454's note, "make it envelope his character model entirely instead of a sphere around part of
## his midsection"): an egg round all of him. r is how near its middle a look through it passes, 0 .. 1 at its rim, on any
## egg: nothing bends inside r 0.6 (he stays sharp, head to feet), the world round him is pulled in most at 0.82, and
## turned a little, with a faint violet rim; `flare` (a puck slinging round him) makes both stronger. In metres at his distance, so it looks the
## same near and far. Not bent: the ice at his feet, round the puck (where it is and where it would show twice), and under
## the crosshair (the middle of the picture). Drawn before every other see-through thing (LENS_FIRST): the screen's
## copy has none of them, so the rings on the ice and the puck's streak come on top, unbent.
const WARP_SHADER := """shader_type spatial;
render_mode unshaded, depth_draw_never, cull_back, shadows_disabled;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float pull = 0.1;
uniform float flare = 0.0;
uniform vec3 puck = vec3(0.0, -50.0, 0.0);
varying vec3 at;
void vertex() {
	at = VERTEX;
}
void fragment() {
	vec3 cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 look = normalize(at - cam);
	vec3 q = cam - look * dot(cam, look);
	float r = min(length(q), 1.0);
	vec4 world = MODEL_MATRIX * vec4(q, 1.0);
	vec2 away = (VIEW_MATRIX * MODEL_MATRIX * vec4(q, 0.0)).xy;
	away /= max(length(away), 0.0001);
	vec2 lens = abs(vec2(PROJECTION_MATRIX[0][0], PROJECTION_MATRIX[1][1])) * 0.5;
	vec2 metre = vec2(lens.x, -lens.y) / max(-(VIEW_MATRIX * world).z, 0.3);
	float k = smoothstep(0.6, 0.82, r) * (1.0 - smoothstep(0.82, 1.0, r)) * (1.0 + 0.8 * flare);
	vec2 uv = SCREEN_UV + (away + vec2(-away.y, away.x) * (0.35 + 0.5 * flare)) * pull * k * metre;
	float show = smoothstep(0.54, 0.62, r) * (1.0 - smoothstep(0.96, 1.0, r)) * smoothstep(0.1, 0.6, world.y);
	vec3 pv = (VIEW_MATRIX * vec4(puck, 1.0)).xyz;
	if (pv.z < -0.1) {
		vec2 pm = vec2(lens.x, -lens.y) / -pv.z;
		vec2 pu = vec2(0.5) + pv.xy * pm;
		show *= smoothstep(0.18, 0.4, min(length((SCREEN_UV - pu) / pm), length((uv - pu) / pm)));
	}
	show *= smoothstep(0.03, 0.09, length((SCREEN_UV - vec2(0.5)) * vec2(lens.y / lens.x, 1.0)));
	float rim = smoothstep(0.74, 0.96, r) * (0.2 + 0.45 * flare);
	ALBEDO = mix(textureLod(screen, uv, 0.0).rgb, vec3(0.55, 0.3, 0.95), rim);
	ALPHA = show;
}
"""
const LENS_FIRST := -100         # its render priority
const LENS_OVER := 0.4           # m of it over his head and under his feet
const WELL_RING := 0.13          # how bright the ring at his well's edge always is
const WALL_H := 1.7             # m: how tall the ward stands (the sim's WARD_HIGH is a little more: pucks just over it)
const WALL_RIBS := 5            # upright bars of light along it, the two ends among them (#470: 1 m apart at 4 m wide)

var _t := 0.0
var _fire: DragonFire          # the Dragon-Knight's breath, fire shot and scorched ice (#439: scripts/view/dragon_fire.gd)
var _hist: Array = []           # [pos, age]
var _burn: DragonFire          # flames up a scorched skater's legs (#456)
var _sparks: Array[MeshInstance3D] = []
var _wall: MeshInstance3D
var _rim: MeshInstance3D
var _ribs: Array[MeshInstance3D] = []
var _storm: BlizzardFx          # his blizzard (#476: scripts/view/blizzard_fx.gd) ...
var _chill: BlizzardFx          # ... and the frost on whoever it slowed
var _soak: MeshInstance3D
var _warp: MeshInstance3D
# The ring at his well's edge, and two running in as a puck slings round him (#460).
var _well: Array[MeshInstance3D] = []
var _flare := 0.0
var _egg := [Vector3.ZERO, Vector3.UP, 0.0]   # the lens: its middle from him, half his height his way up, the tallest he
                                              # has stood (_lens)
var _song: MeshInstance3D
var _strum: MeshInstance3D
var _note: MeshInstance3D
var _gone: MeshInstance3D
var _come: MeshInstance3D
static var _mats := {}


## Whether a ClassFx has anything to draw for `s` now.
static func showing(s: Skater) -> bool:
	return DragonKnight.is_dragon(s) or s.scorch_t > 0.0 or s.singe_t > 0.0 or s.chill_t > 0.0 or s.stagger_t > 0.0 or Bulwark.is_bulwark(s) \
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
	_blizzard(s)
	_rift(s, dt)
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


## The Riftweaver (#389): the warp, a lens round all of him that bends the picture behind it (WARP_SHADER: the owner's
## "warps the space around him like a black hole ... Make it visual distortion too"), sized to his body as it stands,
## crouches or lies; a faint ring on the ice at his well's edge (#460), with ripples running in from it and the lens
## flaring while a puck slings round him (Skater.warp_in); and his blink: a violet ring closing where he was and one
## opening where he is, over BLINK_FX.
func _rift(s: Skater, dt: float) -> void:
	if not Riftweaver.is_riftweaver(s):
		return
	if _warp == null:
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		sm.radial_segments = 32
		sm.rings = 16
		var sh := Shader.new()
		sh.code = WARP_SHADER
		var mt := ShaderMaterial.new()
		mt.shader = sh
		mt.render_priority = LENS_FIRST
		_warp = _mesh(sm, mt)
		var ring := TorusMesh.new()
		ring.inner_radius = 0.985
		ring.outer_radius = 1.0
		ring.rings = 64
		ring.ring_segments = 3
		for i in 3:
			_well.append(_mesh(ring, mat(RIFT, 0.0).duplicate()))
		var t := TorusMesh.new()
		t.inner_radius = 0.5
		t.outer_radius = 0.62
		t.rings = 24
		t.ring_segments = 4
		_gone = _mesh(t, mat(RIFT, 0.8))
		_come = _mesh(t, mat(RIFT, 0.8))
	var here := not s.out_of_play()
	_flare = move_toward(_flare, 1.0 if s.warp_in and here else 0.0, dt * (12.0 if s.warp_in else 2.5))
	_lens(s, dt)
	_warp.visible = here
	var wm := _warp.material_override as ShaderMaterial
	wm.set_shader_parameter("flare", _flare)
	wm.set_shader_parameter("puck", SkaterView.puck_at)
	for i in 3:
		var k := fposmod(_t * 1.6 + 0.5 * i, 1.0) if i > 0 else 0.0
		var r := lerpf(Riftweaver.WARP_R, 0.7, k)
		_well[i].visible = here and (i == 0 or _flare > 0.01)
		_well[i].global_transform = Transform3D(Basis().scaled(Vector3(r, 0.3, r)), Vector3(s.pos.x, 0.03, s.pos.z))
		(_well[i].material_override as StandardMaterial3D).albedo_color = Color(RIFT, WELL_RING + 0.5 * _flare if i == 0 else 0.6 * _flare * (1.0 - k))
	var on := s.blink_t >= 0.0
	_gone.visible = on
	_come.visible = on
	if on:
		var k := clampf(s.blink_t / Riftweaver.BLINK_FX, 0.0, 1.0)
		_gone.global_transform = Transform3D(Basis().scaled(Vector3(1.0 - k, 0.3, 1.0 - k) * 1.2 + Vector3(0.01, 0.0, 0.01)),
				s.blink_from + Vector3(0.0, 0.9, 0.0))
		_come.global_transform = Transform3D(Basis().scaled(Vector3(0.4 + k, 0.3, 0.4 + k)), s.pos + Vector3(0.0, 0.08, 0.0))


## The lens's place and size: from under his feet to over his head in the pose he is drawn in, as wide as his look is tall
## (never the well's radius).
func _lens(s: Skater, dt: float) -> void:
	var foot := s.pos
	var top := s.pos + Vector3(0.0, 1.8, 0.0)
	var view := get_parent() as SkaterView
	var sk: Skeleton3D = view._skel if view != null else null
	if sk != null:
		var at := {}
		for n in ["head_end", "LeftFoot", "RightFoot"]:
			var b := sk.find_bone(n)
			if b >= 0:
				at[n] = sk.global_transform * sk.get_bone_global_pose(b).origin
		if at.size() == 3:
			top = at["head_end"]
			foot = ((at["LeftFoot"] as Vector3) + (at["RightFoot"] as Vector3)) * 0.5
	var up := (top - foot) * 0.5
	if up.length() < 0.2:
		up = Vector3(0.0, 0.2, 0.0)
	var first: bool = float(_egg[2]) == 0.0
	var k := 1.0 if first else 1.0 - exp(-10.0 * dt)
	_egg[2] = maxf(_egg[2], minf(up.length() * 2.0, 2.2))
	_egg[0] = (_egg[0] as Vector3).lerp((top + foot) * 0.5 - s.pos, k)      # (from him: it never trails behind)
	_egg[1] = (_egg[1] as Vector3).lerp(up, k)
	var y: Vector3 = _egg[1]
	var tall := maxf(y.length(), 0.1)
	y /= tall
	var x := y.cross(s.forward())
	x = x.normalized() if x.length() > 0.05 else s.right()
	var wide := 0.32 + 0.35 * float(_egg[2])
	_warp.global_transform = Transform3D(Basis(x * wide, y * (tall + LENS_OVER), x.cross(y) * wide), s.pos + (_egg[0] as Vector3))


## The Bulwark (#387): his ward, a wall of pale blue light WARD_HALF either side, WARD_OUT in front of him along
## ward_dir, with a brighter rim over the top and down both ends and fainter ribs between (#470), cut short where it
## meets the boards; a flash at his feet when a puck dies on him (absorb_t).
func _bulwark(s: Skater) -> void:
	if not Bulwark.is_bulwark(s):
		return
	if _wall == null:
		var b := BoxMesh.new()
		b.size = Vector3(1.0, WALL_H, 0.04)       # (1 m long: drawn as long as it has room)
		_wall = _mesh(b, mat(WARD, 0.28))
		var rim := BoxMesh.new()
		rim.size = Vector3(1.0, 0.06, 0.07)
		_rim = _mesh(rim, mat(WARD_CORE, 0.8))
		for i in WALL_RIBS:
			var end := i == 0 or i == WALL_RIBS - 1
			var rib := BoxMesh.new()
			rib.size = Vector3(0.06, WALL_H, 0.07) if end else Vector3(0.03, WALL_H, 0.05)
			_ribs.append(_mesh(rib, mat(WARD_CORE, 0.8 if end else 0.22)))
		var t := TorusMesh.new()
		t.inner_radius = 0.55
		t.outer_radius = 0.8
		t.rings = 24
		t.ring_segments = 4
		_soak = _mesh(t, mat(WARD, 0.6))
	var up := s.ward_t > 0.0 and s.ward_dir != Vector3.ZERO
	_wall.visible = up
	_rim.visible = up
	for rib in _ribs:
		rib.visible = up
	if up:
		var n := s.ward_dir
		var x := Vector3.UP.cross(n).normalized()
		var k := clampf(s.ward_t / 0.25, 0.0, 1.0) * clampf((Bulwark.WARD_TIME - s.ward_t) / 0.12, 0.0, 1.0)
		var c := Vector3(s.pos.x, 0.0, s.pos.z) + n * Bulwark.WARD_OUT
		var from := -ward_room(c, -x)
		var to := ward_room(c, x)
		var long := maxf(to - from, 0.1)
		var rise := Basis(x, Vector3.UP * maxf(k, 0.05), n)
		var mid := c + x * (from + to) * 0.5
		_wall.global_transform = Transform3D(Basis(x * long, rise.y, n), mid + Vector3(0.0, WALL_H * 0.5 * k, 0.0))
		_rim.global_transform = Transform3D(Basis(x * (long + 0.06), Vector3.UP, n), mid + Vector3(0.0, WALL_H * k + 0.03, 0.0))
		for i in _ribs.size():
			_ribs[i].global_transform = Transform3D(rise, c + x * lerpf(from, to, float(i) / float(_ribs.size() - 1))
					+ Vector3(0.0, WALL_H * 0.5 * k, 0.0))
	_soak.visible = s.absorb_t > 0.0
	if _soak.visible:
		var a := 1.0 - s.absorb_t / 0.35
		_soak.global_transform = Transform3D(Basis().scaled(Vector3(0.6 + a * 0.6, 0.2, 0.6 + a * 0.6)), Vector3(s.pos.x, 0.06, s.pos.z))


## The Bulwark's blizzard round him, and the frost on a skater it slowed (#476).
func _blizzard(s: Skater) -> void:
	var blows := s.storm_t > 0.0
	if blows and _storm == null:
		_storm = BlizzardFx.new()
		_storm.build(s.id)
		add_child(_storm)
	elif not blows and _storm != null:
		_storm.queue_free()
		_storm = null
	if blows:
		_storm.update(s.pos, s.storm_t, UiTheme.team_3d(s.team))
	var cold := s.chill_t > 0.0 and not s.out_of_play()
	if cold and _chill == null:
		_chill = BlizzardFx.new()
		_chill.build(s.id, true)
		add_child(_chill)
	elif not cold and _chill != null:
		_chill.queue_free()
		_chill = null
	if cold:
		_chill.update(s.pos, s.chill_t)


## The blizzard's and the frost's snow as plain quads for a GLB picture (BlizzardFx.bake).
func bake_snow(s: Skater, cam: Vector3) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if _storm != null:
		out.append(_storm.bake(cam, s.storm_t))
	if _chill != null:
		out.append(_chill.bake(cam, s.chill_t))
	return out


## How far the ward is drawn from its middle `c` along `way`, m: WARD_HALF, or less where the boards cut it (#470: 4 m wide,
## it stood through them into the crowd).
static func ward_room(c: Vector3, way: Vector3) -> float:
	var l := Bulwark.WARD_HALF
	while l > 0.0 and Rink.board_sd(c + way * l) > -0.03:
		l -= 0.05
	return maxf(l, 0.0)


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
	var on := (s.scorch_t > 0.0 or s.singe_t > 0.0) and not s.out_of_play()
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
