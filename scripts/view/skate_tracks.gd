class_name SkateTracks
extends Node3D
## Skate tracks (#184, the owner: "could we add tracks behind players as they skate?"): thin pale scratch marks the
## skates cut in the ice behind every skater, fading over about LIFE s. A view only: it reads the drawn skaters' fields
## (pos, vel, facing, state, stride, push, lean, crossover) and never changes them; the sim knows nothing of it.
##   striding: each skate draws a thin line; the pushing skate's swings out to the side as it pushes, a little
##     brighter and wider, so a stride's strokes show
##   a sharp turn (lean past CARVE_AT, or crossovers): wider, brighter carve lines, and past PUFF_AT a little puff of
##     snow off the outside skate
##   a hockey stop (STOP): short, wide, streaky scrapes across the way it slid (the skater view sprays the snow)
##   floored (#445): the wide smear of the body sliding, from where he lands; one thrown through the air (Skater.flying)
##     lands in a burst of snow
## Cheap on the Steam Deck: every mark is one instance of a single MultiMesh (one draw call), written in place in a
## ring of CAP: the oldest is overwritten when the ring is full. The fade is worked out on the GPU from each mark's
## birth time (INSTANCE_CUSTOM) and the `now` uniform, so a frame costs only the few marks laid in it.
## Game makes one a match (practice too), in both arenas (it sits on the ice: Y, above the painted lines); goal replays
## lay no marks (Game calls sync with lay = false: the marks from live play stay, still fading).

const CAP := 4096              # marks at most (the ring: about 25 s of six skaters skating hard)
const LIFE := 25.0             # s until a mark is gone (it fades all the way)
const Y := 0.006               # m above the ice (the lines are painted into the ice texture at y = 0: no z-fighting)
const FOOT := 0.12             # m from the middle to each skate
const SEG := 0.6               # m a skate goes before its mark is laid (one mark a segment)
const SEG_STOP := 0.18         # m, in a hockey stop: short scrapes
const MIN_SPEED := 0.8         # m/s: slower than this leaves nothing
const JUMP := 1.5              # m: a skate further than this from its last point (a faceoff, a respawn) starts afresh
const GLIDE_W := 0.022         # m: a gliding skate's line ...
const GLIDE_A := 0.30          # ... and how strong it is (alpha at its birth)
const PUSH_W := 0.02           # m wider at full push (the pushing skate) ...
const PUSH_A := 0.22           # ... and that much stronger
const PUSH_OUT := 0.14         # m the pushing skate swings out at full push (mid-stroke)
const CARVE_AT := 0.5          # |lean| from which the lines widen into carves
const CARVE_W := 0.04          # m wider at full lean
const CARVE_A := 0.22
const STOP_W := 0.2            # m: a hockey stop's scrape (the blade across the way it slides) ...
const STOP_A := 0.72
const STOP_GAP := 0.2          # m between the two skates in a stop (front and back, along the slide)
const SLIDE_W := 0.5           # m: a body sliding on the ice (#445) ...
const SLIDE_A := 0.5           # ... at SLIDE_FAST m/s and over, fainter as it slows
const SLIDE_FAST := 7.0
const SLIDE_FROM := 0.3        # s after he's floored (not thrown) his body is on the ice
const PUFF_AT := 0.8           # |lean| (and PUFF_SPEED m/s) for a little puff of snow off the outside skate ...
const PUFF_SPEED := 5.0
const PUFF_EVERY := 0.9        # ... at most this often a skater
const PUFFS := 6               # puff emitters, used in turn
const COLOR := Color(0.6, 0.66, 0.74)   # pale blue-grey: on the near-white ice a white mark would not show

## What marks a skater in this state leaves (DOWN: _slide; GETUP, PINNED, HEADLESS, EXPLODED and SAVE: none).
const MARKING := [Skater.State.SKATE, Skater.State.STOP, Skater.State.SHOOT, Skater.State.CHECK, Skater.State.DEKE,
	Skater.State.GOALIE, Skater.State.BUTTERFLY, Skater.State.CELEBRATE,
	Skater.State.SWING, Skater.State.STICK, Skater.State.BOW, Skater.State.SMITE, Skater.State.CAST, Skater.State.ROOTS]

const SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 tint : source_color;
uniform float now;
uniform float life;
varying float v_a;
varying float v_streak;
varying float v_seed;
void vertex() {
	float age = now - INSTANCE_CUSTOM.x;
	float k = clamp(age / life, 0.0, 1.0);
	v_a = INSTANCE_CUSTOM.y * (1.0 - smoothstep(0.0, 1.0, k));
	v_streak = INSTANCE_CUSTOM.z;
	v_seed = INSTANCE_CUSTOM.w;
}
void fragment() {
	float across = abs(UV.x * 2.0 - 1.0);
	float a = v_a * (1.0 - across * across);
	// a hockey stop's scrape: streaks along the slide, some lanes fainter
	float lane = fract(sin(floor(UV.x * 9.0) * 12.9898 + v_seed * 78.233) * 43758.5453);
	a *= mix(1.0, 0.35 + 0.65 * lane, v_streak);
	ALBEDO = tint.rgb;
	ALPHA = a;
}
"""

var _mm: MultiMesh
var _mmi: MultiMeshInstance3D
var _mat: ShaderMaterial
var _now := 0.0
var _next := 0                 # the ring's next slot
var _laid := 0                 # marks laid so far (all time)
# each slot's mark, for the picture tools (bake) and the checks
var _a := PackedVector3Array()
var _b := PackedVector3Array()
var _w := PackedFloat32Array()
var _str := PackedFloat32Array()
var _born := PackedFloat32Array()
var _kind := PackedByteArray()  # 0 glide, 1 push, 2 carve, 3 stop, 4 a body sliding (#445)
# per skater: [left skate's last point, right's], whether they hold one, the last puff
var _last: Array = []
var _has: Array = []
var _puff_t: Array = []
var _flew: Array = []          # in the air, thrown, the frame before (#445)
var _puffs: Array[CPUParticles3D] = []
var _puff_next := 0
var puffs_made := 0            # (the checks)


func _init() -> void:
	name = "SkateTracks"
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_custom_data = true
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE
	_mm.mesh = pm
	_mm.instance_count = CAP
	_mm.visible_instance_count = 0
	_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER
	_mat.shader = sh
	_mat.set_shader_parameter("tint", COLOR)
	_mat.set_shader_parameter("life", LIFE)
	_mat.set_shader_parameter("now", 0.0)
	_mmi = MultiMeshInstance3D.new()
	_mmi.name = "Marks"
	_mmi.multimesh = _mm
	_mmi.material_override = _mat
	_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# a fixed box over the whole rink (the marks move about; no need to recompute it)
	_mmi.custom_aabb = AABB(Vector3(-Rink.HALF_W - 1.0, -0.5, -Rink.HALF_L - 1.0),
			Vector3(Rink.HALF_W * 2.0 + 2.0, 1.0, Rink.HALF_L * 2.0 + 2.0))
	add_child(_mmi)
	_a.resize(CAP)
	_b.resize(CAP)
	_w.resize(CAP)
	_str.resize(CAP)
	_born.resize(CAP)
	_kind.resize(CAP)
	for i in PUFFS:
		var p := _make_puff()
		_puffs.append(p)
		add_child(p)


## Called every drawn frame with the drawn skaters (Game's copies) and the frame's time. lay = false (a goal replay):
## the clock runs on (the marks keep fading), nothing is laid, and the skaters' last points are forgotten.
func sync(skaters: Array, dt: float, lay := true) -> void:
	_now += dt
	_mat.set_shader_parameter("now", _now)
	while _last.size() < skaters.size():
		_last.append([Vector3.ZERO, Vector3.ZERO])
		_has.append(false)
		_puff_t.append(-99.0)
		_flew.append(false)
	for i in skaters.size():
		var s: Skater = skaters[i]
		if not lay or s == null:
			_has[i] = false
			continue
		_skater(i, s)


## Removes every mark (a new match).
func clear() -> void:
	_next = 0
	_laid = 0
	_mm.visible_instance_count = 0
	for i in _has.size():
		_has[i] = false


## How many marks are drawn (at most CAP).
func count() -> int:
	return mini(_laid, CAP)


## How strong mark slot k is now (0: faded out), as the shader works it out (the checks).
func alpha(k: int) -> float:
	var t := clampf((_now - _born[k]) / LIFE, 0.0, 1.0)
	return _str[k] * (1.0 - smoothstep(0.0, 1.0, t))


## The marks on show: [{a, b, w, alpha, kind}] (the checks; newest last).
func marks() -> Array:
	var out := []
	var n := count()
	for j in n:
		var k := (_next - n + j + CAP) % CAP
		out.append({"a": _a[k], "b": _b[k], "w": _w[k], "alpha": alpha(k), "kind": _kind[k]})
	return out


func now() -> float:
	return _now


## The marks as a plain mesh, for the picture tools' glTF export (it can't carry the MultiMesh's shader): a few
## see-through materials, one per step of strength. Returns null with no marks.
func bake() -> MeshInstance3D:
	var steps := 6
	var am := ArrayMesh.new()
	var any := false
	for st in steps:
		var verts := PackedVector3Array()
		var lo := float(st) / steps
		var hi := float(st + 1) / steps
		for k in count():
			var a := alpha(k)
			if a <= 0.02 or a < lo * 0.8 or a >= hi * 0.8 + (1.0 if st == steps - 1 else 0.0):
				continue
			var q := _corners(k)
			verts.append_array(PackedVector3Array([q[0], q[1], q[2], q[0], q[2], q[3]]))
		if verts.is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = Color(COLOR, (lo + hi) * 0.5 * 0.8 * 0.75)   # (0.75: the shader's soft edges, on average)
		am.surface_set_material(am.get_surface_count() - 1, m)
		any = true
	if not any:
		return null
	var mi := MeshInstance3D.new()
	mi.name = "SkateMarks"
	mi.mesh = am
	return mi


# --- laying ---

## A floored skater (#445): nothing while he falls or flies, a burst of snow where a throw lands him, then the smear of
## his body along the ice.
func _slide(i: int, s: Skater, speed: float) -> void:
	var fly := s.flying()
	var landed: bool = _flew[i] and not fly
	_flew[i] = fly
	if fly or (s.air_time() <= 0.0 and s.state_t < SLIDE_FROM) or speed < MIN_SPEED:
		_has[i] = false
		return
	var way := Vector3(s.vel.x, 0.0, s.vel.z) / speed
	if landed:
		for a in [0.0, 0.9, -0.9]:
			_puff(s.pos + way.rotated(Vector3.UP, a) * 0.3, way.rotated(Vector3.UP, a))
	if not _has[i]:
		_last[i] = [s.pos, s.pos]
		_has[i] = true
		return
	var from: Vector3 = _last[i][0]
	if from.distance_to(s.pos) >= SEG_STOP * 2.0:
		_lay(from, s.pos, SLIDE_W, SLIDE_A * clampf(speed / SLIDE_FAST, 0.25, 1.0), 4)
		_last[i] = [s.pos, s.pos]


func _skater(i: int, s: Skater) -> void:
	var speed := Vector2(s.vel.x, s.vel.z).length()
	if s.state == Skater.State.DOWN:
		_slide(i, s, speed)
		return
	_flew[i] = false
	if not s.state in MARKING or speed < MIN_SPEED:
		_has[i] = false
		return
	var right := s.right()
	var stop := s.state == Skater.State.STOP
	var way := Vector3(s.vel.x, 0.0, s.vel.z) / speed
	var feet := [Vector3.ZERO, Vector3.ZERO]
	var lean := absf(s.lean)
	for f in 2:
		var side := -1.0 if f == 0 else 1.0
		if stop:
			# skates across the slide: one ahead of the other along it
			feet[f] = s.pos + way * (STOP_GAP * 0.5 * side)
		else:
			var p := s.pos + right * (FOOT * side)
			var pushing := _pushing(s, f)
			if pushing > 0.0:
				p += right * (side * PUSH_OUT * pushing)
			feet[f] = p
	var pts: Array = _last[i]
	if not _has[i] or (pts[0] as Vector3).distance_to(feet[0]) > JUMP or (pts[1] as Vector3).distance_to(feet[1]) > JUMP:
		_last[i] = [feet[0], feet[1]]
		_has[i] = true
		return
	var seg := SEG_STOP if stop else SEG
	for f in 2:
		var from: Vector3 = pts[f]
		var to: Vector3 = feet[f]
		if from.distance_to(to) < seg:
			continue
		var w := GLIDE_W
		var a := GLIDE_A
		var kind := 0
		if stop:
			w = STOP_W * (1.0 if f == 0 else 0.75)
			a = STOP_A
			kind = 3
		else:
			var pushing := _pushing(s, f)
			if pushing > 0.0:
				w += PUSH_W * pushing
				a += PUSH_A * pushing
				kind = 1
			if lean > CARVE_AT or s.crossover:
				var c := clampf((lean - CARVE_AT) / (1.0 - CARVE_AT), 0.0, 1.0) if lean > CARVE_AT else 0.5
				w += CARVE_W * c
				a += CARVE_A * c
				kind = 2
		_lay(from, to, w, minf(a, 0.9), kind)
		pts[f] = to
	# a little puff of snow off the outside skate in a hard turn
	if not stop and lean > PUFF_AT and speed > PUFF_SPEED and _now - float(_puff_t[i]) > PUFF_EVERY:
		_puff_t[i] = _now
		var outside := -right * signf(s.lean)
		_puff(s.pos + outside * FOOT, outside + way * 0.3)


## How hard skate f (0 left, 1 right) is pushing now: 0..1 over its half of the stride cycle (0 = the left skate's
## push starts, 0.5 = the right's), times push.
func _pushing(s: Skater, f: int) -> float:
	if s.push <= 0.05:
		return 0.0
	var ph := s.stride if f == 0 else fmod(s.stride + 0.5, 1.0)
	if ph >= 0.5:
		return 0.0
	return sin(ph * 2.0 * PI) * s.push


func _lay(from: Vector3, to: Vector3, w: float, a: float, kind: int) -> void:
	var k := _next
	_next = (_next + 1) % CAP
	_laid += 1
	_a[k] = from
	_b[k] = to
	_w[k] = w
	_str[k] = a
	_born[k] = _now
	_kind[k] = kind
	var d := to - from
	d.y = 0.0
	var ln := d.length()
	var dir := d / ln if ln > 0.0 else Vector3.FORWARD
	var across := Vector3(dir.z, 0.0, -dir.x)
	# PlaneMesh: x and z in -0.5..0.5, facing +y; x across the mark (w), z along it (a little longer: no gaps)
	var bs := Basis(across * w, Vector3.UP, dir * (ln + w * 0.5))
	var mid := (from + to) * 0.5
	_mm.set_instance_transform(k, Transform3D(bs, Vector3(mid.x, Y, mid.z)))
	_mm.set_instance_custom_data(k, Color(_now, a, 1.0 if kind >= 3 else 0.0, float(_laid % 97) / 97.0))
	_mm.visible_instance_count = count()


func _corners(k: int) -> Array:
	var from := _a[k]
	var to := _b[k]
	var d := to - from
	d.y = 0.0
	var ln := d.length()
	var dir := d / ln if ln > 0.0 else Vector3.FORWARD
	var across := Vector3(dir.z, 0.0, -dir.x) * (_w[k] * 0.5)
	var ext := dir * (_w[k] * 0.25)
	var up := Vector3(0.0, Y, 0.0)
	var a := Vector3(from.x, 0.0, from.z) - ext + up
	var b := Vector3(to.x, 0.0, to.z) + ext + up
	return [a - across, b - across, b + across, a + across]


# --- snow puffs (sharp turns) ---

func _make_puff() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Puff"
	p.emitting = false
	p.one_shot = true
	p.amount = 12
	p.lifetime = 0.45
	p.explosiveness = 0.8
	p.local_coords = false
	p.spread = 30.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 3.2
	p.gravity = Vector3(0.0, -9.8, 0.0)
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.0
	var q := QuadMesh.new()
	q.size = Vector2(0.05, 0.05)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color(0.93, 0.97, 1.0, 0.85)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q.material = m
	p.mesh = q
	return p


func _puff(at: Vector3, way: Vector3) -> void:
	var p := _puffs[_puff_next]
	_puff_next = (_puff_next + 1) % PUFFS
	puffs_made += 1
	p.position = Vector3(at.x, 0.05, at.z)
	p.direction = (way.normalized() + Vector3(0.0, 0.6, 0.0)).normalized()
	if p.is_inside_tree():
		p.restart()
