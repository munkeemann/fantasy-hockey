class_name SnowSpray
extends MultiMeshInstance3D
## Shaved ice off the skates (#466, "soft snow instead of white squares"), as a real hockey stop throws it: a low, soft
## cloud of fine mist (a few large, thin puffs that spread, hang and drift on), with small flakes in it that fall, shrink
## and settle; all of it fades to nothing. It flies the way the skater slides, about knee high and thin enough that a puck
## in it still shows. A light stop is a wisp and a few flakes. One of these to a skater (SkaterView: a hockey stop, a
## landing, a respawn) and a few for hard turns (SkateTracks).
##
## One draw call a spray: a MultiMesh with room for MAX from the start, only as many drawn as fly (nothing is made while
## it runs), hidden when they are gone; the quad, the material and its small texture (tools/make_snow_puff.py) are shared by
## all. The flakes are moved here, from the views' own time (step): they slow with a replay and stand still in a pause.
## A view only: it never touches the sim, and its dice are its own.

const TEX := "res://assets/fx/snow_puff.png"
const GRID := 2                # the sheet is 2 x 2: two flakes, then two puffs
const FLAKES := 26             # at full force ...
const PUFFS := 10              # ... and these large, thin ones: the mist
const MAX := FLAKES + PUFFS
const FLAKE_SIZE := Vector2(0.03, 0.08)   # m across, smallest and largest
const PUFF_SIZE := Vector2(0.75, 1.3)      # (spread out, at full force)
const FLAKE_LIFE := Vector2(0.4, 0.75)     # s
const PUFF_LIFE := Vector2(0.6, 0.85)
const PUFF_ALPHA := 0.62        # (thin: a puck in it still shows)
const WITH_PUCK := 0.5         # of that, off a skater with the puck: it is right in his snow
const FLAKE_G := 7.5           # m/s2 the flakes fall ...
const PUFF_G := 0.8            # ... and the mist, which hangs
const FLAKE_DRAG := 1.4        # of its speed lost a second to the air
const PUFF_DRAG := 1.7
const FULL_SPEED := 11.0       # m/s: a stop from here is a full one ...
const LIGHT := 0.55            # ... for a heavy; the lightest skater throws this much of it
const LINE := 0.38             # m each way along the skates, turned across the slide

static var _mat: StandardMaterial3D
static var _quad: QuadMesh

var source := Vector3.ZERO     # where the snow leaves the ice now (a stop: under the sliding skater, SkaterView moves it) ...
var slide := Vector3.ZERO      # ... and how fast he slides there, m/s
var thin := 1.0                # of PUFF_ALPHA, how much of the mist shows (WITH_PUCK)
var _n := 0
var _t := 0.0                  # s since it was thrown
var _end := 0.0
var _way := Vector3.FORWARD
var _fan := 0.0                # radians either side of _way
var _force := 0.0
var _born := PackedFloat32Array()    # s after the throw it leaves the ice; INF: never (the stop was let go)
var _out := PackedByteArray()        # it has left
var _life := PackedFloat32Array()
var _size := PackedFloat32Array()
var _roll := PackedFloat32Array()
var _pos := PackedVector3Array()
var _vel := PackedVector3Array()
var _rng := RandomNumberGenerator.new()


static var share := 1.0         # the share of the flakes thrown (#549: Graphics, by Settings "quality")


static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_mat.billboard_keep_scale = true
		_mat.particles_anim_h_frames = GRID
		_mat.particles_anim_v_frames = GRID
		_mat.particles_anim_loop = false
		_mat.vertex_color_use_as_albedo = true
		_mat.albedo_texture = load(TEX) as Texture2D
		_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR   # (no .import files kept: no mipmaps; it is small and soft)
	return _mat


func _init(id := 0) -> void:
	name = "Spray"
	top_level = true           # the snow stays where it was thrown, whoever threw it
	_rng.seed = 4660 + id
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2.ONE
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = _quad
	multimesh.instance_count = MAX
	multimesh.visible_instance_count = 0
	material_override = material()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-9.0, -0.5, -9.0), Vector3(18.0, 4.0, 18.0))   # (round where it was thrown)
	visible = false
	for a in [_born, _life, _size, _roll]:
		a.resize(MAX)
	_out.resize(MAX)
	_pos.resize(MAX)
	_vel.resize(MAX)


## How hard a hockey stop from `speed` m/s throws (0..1): the speed, and the skater's weight (Skater.weight(): 0.7 the
## light ones, 1.6 and more the heavies).
static func stop_force(speed: float, weight: float) -> float:
	return pow(clampf(speed / FULL_SPEED, 0.0, 1.0), 1.4) * lerpf(LIGHT, 1.0, clampf((weight - 0.7) / 0.9, 0.0, 1.0))


## Throws it up at `at`: `force` 0..1 (how many, how far), along `way` within `fan` radians either side (PI: all round),
## from a skater sliding at `sliding` m/s, over `over` s (a stop: as long as he brakes; most of it leaves at once).
func throw(at: Vector3, way: Vector3, force: float, fan := 0.9, sliding := Vector3.ZERO, over := 0.05) -> void:
	source = Vector3(at.x, 0.0, at.z)
	slide = Vector3(sliding.x, 0.0, sliding.z)
	_way = Vector3(way.x, 0.0, way.z).normalized() if Vector2(way.x, way.z).length() > 0.01 else Vector3.BACK
	_fan = fan
	_force = clampf(force, 0.0, 1.0)
	_t = 0.0
	_end = 0.0
	position = source
	var puffs := maxi(1, roundi(lerpf(1.0, PUFFS, _force) * share))
	_n = puffs + roundi(lerpf(7.0, FLAKES, _force) * share)
	for i in _n:
		var puff := i < puffs  # (drawn first: the flakes over them)
		var u := float(i) / puffs if puff else float(i - puffs) / (_n - puffs)
		_born[i] = over * u * u
		_out[i] = 0
		_life[i] = _range(PUFF_LIFE if puff else FLAKE_LIFE)
		# mostly small ones
		_size[i] = lerpf(PUFF_SIZE.x, PUFF_SIZE.y, _rng.randf()) if puff else lerpf(FLAKE_SIZE.x, FLAKE_SIZE.y, pow(_rng.randf(), 2.0))
		_size[i] *= lerpf(0.4 if puff else 0.75, 1.0, _force)
		_roll[i] = _rng.randf_range(-0.5, 0.5)   # (a little: the painted light stays above)
		_end = maxf(_end, _born[i] + _life[i])
		var kind := (2 if puff else 0) + i % 2
		multimesh.set_instance_custom_data(i, Color(_roll[i], 0.0, (kind + 0.5) / float(GRID * GRID), 0.0))
	multimesh.visible_instance_count = _n
	visible = true
	step(0.0)


## The stop was let go: what has not left the ice stays there.
func cut() -> void:
	for i in _n:
		if _out[i] == 0:
			_born[i] = INF


func flying() -> int:
	return _n


## A frame of the views' time on (0: a pause).
func step(dt: float) -> void:
	if _n == 0:
		return
	_t += dt
	if _t >= _end:
		_n = 0
		multimesh.visible_instance_count = 0
		visible = false
		return
	for i in _n:
		if _t < _born[i] or _t >= _born[i] + _life[i]:
			_draw_one(i)
			continue
		var puff := _is_puff(i)
		if _out[i] == 0:
			_leave(i, puff)
		else:
			var v := _vel[i]
			v *= exp(-(PUFF_DRAG if puff else FLAKE_DRAG) * dt)
			v.y -= (PUFF_G if puff else FLAKE_G) * dt
			var p := _pos[i] + v * dt
			var low := _low(i, puff)
			if p.y < low:
				p.y = low
				v.y = maxf(v.y, 0.0)
				if not puff:           # on the ice: it slides a little and lies
					v *= exp(-5.0 * dt)
			_vel[i] = v
			_pos[i] = p
		_draw_one(i)


## The least height of its middle: a puff's foot stays out of the ice as it spreads.
func _low(i: int, puff: bool) -> float:
	return _look(i).x * 0.3 if puff else _size[i] * 0.3


func _is_puff(i: int) -> bool:
	return _size[i] > FLAKE_SIZE.y


## Flake i as drawn now: where, how large (m), how solid (0..1), its cell of the sheet. (The checks and pictures too.)
func flake(i: int) -> Dictionary:
	var look := _look(i)
	return {"pos": _pos[i], "size": look.x, "alpha": look.y, "roll": _roll[i], "cell": (2 if _is_puff(i) else 0) + i % 2}


## x its size, y how solid it is.
func _look(i: int) -> Vector2:
	var k := (_t - _born[i]) / _life[i]
	if k < 0.0 or k >= 1.0:
		return Vector2.ZERO
	if _is_puff(i):   # it spreads as it thins away
		return Vector2(_size[i] * lerpf(0.4, 1.0, 1.0 - pow(1.0 - k, 2.0)), PUFF_ALPHA * thin * smoothstep(0.0, 0.08, k) * pow(1.0 - k, 1.2))
	return Vector2(_size[i] * lerpf(1.0, 0.35, k), 1.0 - smoothstep(0.45, 1.0, k))


func _leave(i: int, puff: bool) -> void:
	_out[i] = 1
	var turn := _rng.randf_range(-_fan, _fan)
	if not puff and _fan < PI:
		turn *= absf(turn) / _fan          # the flakes thickest in the middle of the fan, the mist spread over all of it
	var way := _way.rotated(Vector3.UP, turn)
	var across := Vector3(_way.z, 0.0, -_way.x)
	var far := lerpf(0.45, 1.0, _force)
	# his own slide, and the push of the edge on top (it flies ahead of him)
	var fast := _rng.randf_range(0.8, 3.4) if puff else _rng.randf_range(0.8, 4.2)
	var up := _rng.randf_range(0.0, 0.5) if puff else _rng.randf_range(0.6, 2.4)
	_vel[i] = slide * (1.0 if puff else 0.95) + way * (fast * far) + Vector3.UP * (up * far)
	var from := across * _rng.randf_range(-LINE, LINE) + way * 0.16
	_pos[i] = source + from + Vector3.UP * _low(i, puff)


func _draw_one(i: int) -> void:
	var look := _look(i)
	multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * maxf(look.x, 0.0001)),
			_pos[i] - position if look.x > 0.0 else Vector3.ZERO))
	multimesh.set_instance_color(i, Color(1.0, 1.0, 1.0, look.y))


func _range(r: Vector2) -> float:
	return _rng.randf_range(r.x, r.y)
