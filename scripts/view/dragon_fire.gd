class_name DragonFire
extends Node3D
## The Dragon-Knight's fire drawn (#439, the owner: "the current fire looks like ass" ... "can you use the claude 3d
## modeling to create better animations for his fire breath and fire trail?"): a child of his ClassFx, world-placed.
## Every flame is a puff of a real fire simulation: tools/make_fire_flipbook.py has Blender (Mantaflow, background)
## burn one ball of fuel and bakes it into two 8 x 8 flipbooks, assets/fx/fire_puff.png (the flame) and
## assets/fx/smoke_puff.png (its smoke), both blended (added, the flame washed out on the white ice), the same 64 frames: a puff is drawn with both, its frames played over
## its life, so each one ignites, rolls, breaks up and goes to smoke as the simulation did. The puffs are this view's
## own little particle system (seeded per skater, drawn as four MultiMeshes with the engine's own particle
## billboards: no custom shader), so it costs a few draw calls per Dragon-Knight, and bake() turns it into plain
## textured quads for the GLB pictures (tools/match_shot.gd).
## - The breath (DragonKnight: BREATH_LEN, BREATH_HALF, BREATH_HIT, BREATH_FX): a bright jet at his mouth
##   (SkaterView.mouth_at) and a gout of puffs spread across the 45 degree cone toward where he aims, reaching about its
##   end (6 m) by BREATH_HIT (aimed from where his skating takes him), sloping down to the ice and licking along it,
##   growing as they go, the flame giving way to smoke; embers thrown out; a flickering orange light. The puffs stop
##   leaving his mouth BREATH_STOP before BREATH_FX and burn out by it (the smoke drifts a moment on).
## - The fire shot: flames shed by the puck while it is armed on his blade or burning in flight, keeping some of its
##   speed (they wreathe it and stream back off it: a comet's tail in flight), embers, a small light on the puck.
## - Scorched ice: low flames dancing up from each point of his trail, smaller as the point burns out over
##   DragonKnight.TRAIL_LIFE; a scorch mark burnt into the ice under each one (it fades over SCORCH_LIFE, longer than the
##   fire: only the fire scorches, as in the sim); a light over the burning trail.
## - A scorched skater (#456; an instance of its own, build(id, true), fed by burn): where he crossed the trail a flare
##   goes up, so the Dragon-Knight sees it caught him; flames lick up his legs from the skates to the knee for as long as
##   he is slowed (Skater.scorch_t), streaming back off him, and a dark wisp of smoke trails behind. Low and behind him:
##   never over the puck on his blade.

const FIRE_SHEET := "res://assets/fx/fire_puff.png"
const SMOKE_SHEET := "res://assets/fx/smoke_puff.png"
const SCORCH_TEX := "res://assets/fx/scorch.png"
const GRID := 8                 # the flipbooks' frames a side (tools/make_fire_flipbook.py GRID)
const FILL := 0.55              # of a flipbook cell's width the puff's fire fills: a puff of radius r is a quad r / FILL wide
const FIRE_PHASE := 0.36        # of the flipbook the flame lasts (make_fire_flipbook.py: about 23 of its 64 frames)
const MAX_FIRE := 520
const MAX_EMBERS := 90
const MAX_SCORCH := 40
const SCORCH_LIFE := 3.0        # s a scorch mark stays on the ice (fading over its last second)
const ICE_Y := 0.22             # m: a breath puff's middle comes no lower than this (it licks along the ice instead)
const BREATH_RATE := 480.0      # puffs a second while the breath pours out
const BREATH_DRAG := 14.0       # 1/s: a breath puff slows this fast (it reaches about all its way by BREATH_HIT)
const BREATH_LEAD := 0.15      # s ahead of his skating a breath puff is aimed (about its flight to its end)
const BREATH_OVER := 1.12      # of the way to its end a breath puff travels in all
const JET_RATE := 120.0         # the jet's puffs a second at his mouth while he breathes
const BREATH_STOP := 0.24       # s before DragonKnight.BREATH_FX the last puffs leave his mouth
const PUCK_RATE := 80.0         # flames a second off the burning puck (twice that in full flight)
const TRAIL_RATE := 14.0        # puffs a second from each burning point of the trail
const FIRE_LIGHT := Color(1.0, 0.52, 0.18)
const ADD_GLOW := 1.0           # the embers' added strength (vertex alpha x this; the pictures' FireAdd materials too)
const BURN_RATE := 130.0       # flames a second off a scorched skater's legs
const BURN_SMOKE := 40.0        # ... and puffs of smoke behind him
const BURN_TALL := 1.6          # x their width: the flames on the legs are tongues, not balls
const BURN_FADE := 0.22         # s: they die down over the last of the slow
const BURN_SOFT := 0.06         # m: SOFT for the flames on the legs (they are against the legs: SOFT would hide them)
const FLARE := 14               # flames thrown up where he crossed the trail
const SOFT := 0.35              # m: the puffs fade out this close to what is behind them (no hard line where they cut the ice)

static var _fire_mat: StandardMaterial3D
static var _smoke_mat: StandardMaterial3D
static var _ember_mat: StandardMaterial3D
static var _scorch_mat: StandardMaterial3D
static var _burn_mat: StandardMaterial3D

var _t := 0.0
var _rng := RandomNumberGenerator.new()
# puffs: [pos, vel, age, life, r0, r1, rot, spin, drag, lift, heat (colour/alpha k), kind]; kind 0 breath, 1 puck, 2 trail,
# 3 the breath's jet at his mouth, 4 a scorched skater's legs and the flare where he crossed, 5 the smoke behind him
var _puffs: Array = []
var _embers: Array = []         # [pos, vel, age, life, size]
var _scorch: Array = []         # [pos, age, rot, size]
var _spawn := Vector3.ZERO      # carried fractions of a puff: breath, puck, (trail per point below)
var _fire_mm: MultiMeshInstance3D
var _smoke_mm: MultiMeshInstance3D
var _ember_mm: MultiMeshInstance3D
var _scorch_mm: MultiMeshInstance3D
var _breath_light: OmniLight3D
var _puck_light: OmniLight3D
var _trail_light: OmniLight3D
var _was_breath := -1.0
var _puck_was := Vector3.INF
var _fade := 1.0                # everything's strength (a scorched skater's flames dying down)


## `legs`: for a scorched skater's flames (burn), not the Dragon-Knight's own fire (update).
func build(id: int, legs := false) -> void:
	name = "%s%d" % ["LegFire" if legs else "DragonFire", id]
	_rng.seed = 4390 + id
	_smoke_mm = _multi(smoke_mat(), MAX_FIRE, true)
	_fire_mm = _multi(burn_mat() if legs else fire_mat(), MAX_FIRE, true)
	_ember_mm = _multi(ember_mat(), MAX_EMBERS, true)
	_scorch_mm = _multi(scorch_mat(), MAX_SCORCH, false)
	_breath_light = _light(5.5)
	_puck_light = _light(2.8)
	_trail_light = _light(3.5)


static func _tex(path: String) -> Texture2D:
	return load(path) as Texture2D


static func _puff_mat(path: String, add: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if add else BaseMaterial3D.BLEND_MODE_MIX
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true   # (#456: without it the game drew every puff and ember 1 m wide, whatever its size)
	m.particles_anim_h_frames = GRID
	m.particles_anim_v_frames = GRID
	m.particles_anim_loop = false
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _tex(path)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR   # (the .import files are not kept: no mipmaps)
	m.proximity_fade_enabled = true
	m.proximity_fade_distance = SOFT
	return m


static func fire_mat() -> StandardMaterial3D:
	if _fire_mat == null:
		_fire_mat = _puff_mat(FIRE_SHEET, false)   # (blended: added on the white ice it washes out)
	return _fire_mat


static func burn_mat() -> StandardMaterial3D:
	if _burn_mat == null:
		_burn_mat = _puff_mat(FIRE_SHEET, false)
		_burn_mat.proximity_fade_distance = BURN_SOFT
	return _burn_mat


static func smoke_mat() -> StandardMaterial3D:
	if _smoke_mat == null:
		_smoke_mat = _puff_mat(SMOKE_SHEET, false)
	return _smoke_mat


static func ember_mat() -> StandardMaterial3D:
	if _ember_mat == null:
		_ember_mat = _puff_mat(FIRE_SHEET, true)
	return _ember_mat


static func scorch_mat() -> StandardMaterial3D:
	if _scorch_mat == null:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = _tex(SCORCH_TEX)
		_scorch_mat = m
	return _scorch_mat


func _multi(m: Material, n: int, custom: bool) -> MultiMeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	if not custom:
		q.orientation = PlaneMesh.FACE_Y
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = custom
	mm.mesh = q
	mm.instance_count = n
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-80, -5, -80), Vector3(160, 20, 160))   # (world-placed puffs anywhere on the rink)
	add_child(mi)
	return mi


func _light(reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = FIRE_LIGHT
	l.omni_range = reach
	l.omni_attenuation = 1.4
	l.shadow_enabled = false
	l.visible = false
	add_child(l)
	return l


## Each frame, from the skater's own fields (so replays and online clients draw it too). `mouth`: where the flames
## leave his helm (SkaterView.mouth_at, the head bone in its pose); `puck_at`: where the burning puck is drawn.
## `hist`: the trail's points, [flat pos, age] (ClassFx's history of him); `new_point`: one was laid this frame.
func update(s: Skater, dt: float, mouth: Vector3, puck_at: Vector3, hist: Array, new_point: bool) -> void:
	_t += dt
	global_transform = Transform3D.IDENTITY
	_breath(s, dt, mouth)
	_puck(s, dt, puck_at)
	_trail(dt, hist, new_point)
	_step(dt)
	_draw()


# --- the breath ---

func _breath(s: Skater, dt: float, mouth: Vector3) -> void:
	var on := s.breath_t >= 0.0 and s.breath_dir != Vector3.ZERO
	if on and s.breath_t < _was_breath:
		_spawn.x = 0.0
	_was_breath = s.breath_t if on else -1.0
	var pouring := on and s.breath_t < DragonKnight.BREATH_FX - BREATH_STOP
	if pouring:
		# the first frame throws a big lump out at once (the gout), then a steady stream
		_spawn.x += BREATH_RATE * dt + (10.0 if s.breath_t <= dt + 0.0001 else 0.0)
		while _spawn.x >= 1.0:
			_spawn.x -= 1.0
			_breath_puff(s, mouth)
		# the jet at his mouth: small, bright, short-lived puffs that only get a metre or so out, so the fire pours
		# from his jaws rather than starting out in the air
		_spawn.z += JET_RATE * dt
		while _spawn.z >= 1.0:
			_spawn.z -= 1.0
			var jw := _cone_way(s.breath_dir, 0.35)
			var go := _rng.randf_range(0.5, 1.4)
			var jv := (jw * go + Vector3(0.0, -0.35 * go, 0.0)) * 12.0
			_add_puff([mouth + s.breath_dir * 0.05, jv + Vector3(s.vel.x, 0.0, s.vel.z), 0.0, _rng.randf_range(0.16, 0.24),
					0.06, _rng.randf_range(0.16, 0.26), _rng.randf() * TAU, _rng.randf_range(-4.0, 4.0), 12.0, 0.0,
					1.0, 3])
		if _rng.randf() < 0.8:
			_ember(mouth + s.breath_dir * 0.4, _cone_way(s.breath_dir, 0.9) * _rng.randf_range(5.0, 9.0)
					+ Vector3(0.0, _rng.randf_range(-1.0, 1.5), 0.0), _rng.randf_range(0.5, 0.9))
	_breath_light.visible = on and s.breath_t < DragonKnight.BREATH_FX
	if _breath_light.visible:
		var reach := clampf(s.breath_t / DragonKnight.BREATH_HIT, 0.0, 1.0)
		var fade := clampf((DragonKnight.BREATH_FX - s.breath_t) / 0.3, 0.0, 1.0)
		_breath_light.global_position = s.pos + s.breath_dir * (0.6 + 1.4 * reach) + Vector3(0.0, 1.3, 0.0)
		_breath_light.light_energy = (2.0 + 0.6 * sin(_t * 37.0) + 0.4 * sin(_t * 59.0 + 1.3)) * fade * maxf(reach, 0.3)


## A way in the breath's cone: `way` turned by up to `share` of BREATH_HALF either side (flat).
func _cone_way(way: Vector3, share: float) -> Vector3:
	var a := _rng.randf_range(-1.0, 1.0)
	a = signf(a) * pow(absf(a), 0.8)   # (a little more of them toward the edges than a plain spread: the cone fills)
	return way.rotated(Vector3.UP, a * DragonKnight.BREATH_HALF * share)


func _breath_puff(s: Skater, mouth: Vector3) -> void:
	var way := _cone_way(s.breath_dir, 1.0)
	var length := DragonKnight.BREATH_LEN * sqrt(_rng.randf_range(0.05, 0.85))   # (the whole cone, as thick near him as far off)
	var start := mouth + s.breath_dir * 0.15 + Vector3(_rng.randf_range(-0.05, 0.05), _rng.randf_range(-0.05, 0.05), 0.0)
	# (aimed from where he will be when it gets there: he skates on while he breathes, and the sim's cone is his)
	var end := s.pos + Vector3(s.vel.x, 0.0, s.vel.z) * BREATH_LEAD + way * length
	end.y = ICE_Y
	# drag only: it travels (v0 / drag) in all, BREATH_OVER of the way to its end (about all of it by BREATH_HIT, the
	# farthest puffs' flames reaching BREATH_LEN), then licks along the ice
	var v0 := (end - start) * BREATH_DRAG * BREATH_OVER
	var life := _rng.randf_range(0.42, 0.56)
	# about a third of the cone's width there: many of them side by side fill it
	var r1 := (0.14 + length * tan(DragonKnight.BREATH_HALF) * 0.19) * _rng.randf_range(0.75, 1.1)
	_add_puff([start, v0, 0.0, life, 0.1, r1, _rng.randf() * TAU, _rng.randf_range(-3.0, 3.0), BREATH_DRAG,
			_rng.randf_range(1.5, 3.0), _rng.randf_range(0.8, 1.0), 0])


# --- the fire shot ---

func _puck(s: Skater, dt: float, at: Vector3) -> void:
	var burn := s.fire_armed or s.fire_out
	_puck_light.visible = burn
	if not burn:
		_spawn.y = 0.0
		_puck_was = Vector3.INF
		return
	# the puck's own speed (from where it was drawn last frame): the flames shed keep some of it, so they wreathe it
	# and stream back off it rather than standing where it was
	var pv := (at - _puck_was) / maxf(dt, 0.001) if _puck_was != Vector3.INF else Vector3.ZERO
	if pv.length() > 40.0:
		pv = Vector3.ZERO    # (a jump: a faceoff, a replay's cut)
	_puck_was = at
	var fast := clampf(pv.length() / 20.0, 0.0, 1.0)
	_spawn.y += PUCK_RATE * (1.0 + fast) * dt
	while _spawn.y >= 1.0:
		_spawn.y -= 1.0
		var j := Vector3(_rng.randf_range(-0.06, 0.06), _rng.randf_range(0.0, 0.05), _rng.randf_range(-0.06, 0.06))
		var keep := _rng.randf_range(0.4, 1.0)
		_add_puff([at + j - pv * dt * _rng.randf(), pv * keep + Vector3(j.x * 4.0, _rng.randf_range(0.6, 1.4), j.z * 4.0),
				0.0, _rng.randf_range(0.22, 0.32), 0.1, _rng.randf_range(0.2, 0.3) * (1.0 + 0.3 * fast), _rng.randf() * TAU,
				_rng.randf_range(-4.0, 4.0), 5.0, 1.5, _rng.randf_range(0.75, 1.0), 1])
	if _rng.randf() < 0.35:
		_ember(at, Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(0.8, 2.2), _rng.randf_range(-1.0, 1.0)),
				_rng.randf_range(0.35, 0.6))
	_puck_light.global_position = at + Vector3(0.0, 0.3, 0.0)
	_puck_light.light_energy = 1.4 + 0.5 * sin(_t * 41.0) + 0.3 * sin(_t * 67.0)


# --- scorched ice ---

func _trail(dt: float, hist: Array, new_point: bool) -> void:
	if new_point and not hist.is_empty():
		var p: Vector3 = hist[hist.size() - 1][0]
		if _scorch.size() >= MAX_SCORCH:
			_scorch.pop_front()
		_scorch.append([p, 0.0, _rng.randf() * TAU, _rng.randf_range(0.75, 1.0)])
	var mid := Vector3.ZERO
	var heat := 0.0
	for h in hist:
		var k := clampf(1.0 - float(h[1]) / DragonKnight.TRAIL_LIFE, 0.0, 1.0)
		if k <= 0.0:
			continue
		var p: Vector3 = h[0]
		mid += p * k
		heat += k
		# a burning point's flames: as many and as tall as it is still hot
		if _rng.randf() < TRAIL_RATE * dt * (0.4 + 0.6 * k):
			var off := Vector3(_rng.randf_range(-0.22, 0.22), 0.0, _rng.randf_range(-0.22, 0.22))
			_add_puff([p + off + Vector3(0.0, 0.06, 0.0), Vector3(off.x, _rng.randf_range(0.7, 1.3) * (0.5 + 0.5 * k), off.z),
					0.0, _rng.randf_range(0.32, 0.45) * (0.6 + 0.4 * k), 0.07, _rng.randf_range(0.21, 0.33) * (0.55 + 0.45 * k),
					_rng.randf_range(-0.4, 0.4), _rng.randf_range(-1.5, 1.5), 1.5, 2.0, 0.6 + 0.4 * k, 2])
		if _rng.randf() < 1.2 * dt * k:
			_ember(p + Vector3(0.0, 0.1, 0.0), Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(0.8, 1.6),
					_rng.randf_range(-0.4, 0.4)), _rng.randf_range(0.4, 0.7))
	_trail_light.visible = heat > 0.4
	if _trail_light.visible:
		_trail_light.global_position = mid / heat + Vector3(0.0, 0.5, 0.0)
		_trail_light.light_energy = minf(heat * 0.25, 1.4) * (0.85 + 0.15 * sin(_t * 29.0))
	for sc in _scorch:
		sc[1] += dt
	while not _scorch.is_empty() and float(_scorch[0][1]) > SCORCH_LIFE:
		_scorch.pop_front()


# --- a scorched skater (#456) ---

## Each frame while `s` is scorched: `legs` is [left skate, left knee, right skate, right knee] as drawn.
func burn(s: Skater, dt: float, legs: Array) -> void:
	_t += dt
	global_transform = Transform3D.IDENTITY
	var vel := Vector3(s.vel.x, 0.0, s.vel.z)
	var back := -vel.normalized() if vel.length() > 0.5 else -s.forward()
	var left := maxf(s.scorch_t, s.singe_t)   # (his trail, or his breath: #508)
	if left > _was_breath + 0.1 and (s.scorch_t > DragonKnight.SCORCH_TIME - 0.15 or s.singe_t > DragonKnight.BREATH_SLOW_TIME - 0.15):   # (just caught; not a replay cut to later)
		_flare(Vector3(s.pos.x, 0.0, s.pos.z))
	_was_breath = left
	var k := clampf(left / BURN_FADE, 0.0, 1.0)
	_fade = k
	_spawn.x += BURN_RATE * dt * (0.3 + 0.7 * k)
	while _spawn.x >= 1.0:
		_spawn.x -= 1.0
		var leg := 2 * _rng.randi_range(0, 1)
		var up := pow(_rng.randf(), 1.5)       # (more of them low, at the skate)
		var at: Vector3 = (legs[leg] as Vector3).lerp(legs[leg + 1], up) + back * _rng.randf_range(0.0, 0.08)
		at += s.right() * _rng.randf_range(-0.06, 0.06)
		_add_puff([at, vel * _rng.randf_range(0.8, 1.0) + Vector3(0.0, _rng.randf_range(0.6, 1.3), 0.0), 0.0,
				_rng.randf_range(0.17, 0.28), 0.06, _rng.randf_range(0.115, 0.185) * (1.0 - 0.3 * up), _rng.randf_range(-0.4, 0.4),
				_rng.randf_range(-2.0, 2.0), 1.2, 1.5, _rng.randf_range(0.8, 1.0), 4])
	_spawn.y += BURN_SMOKE * dt * k
	while _spawn.y >= 1.0:
		_spawn.y -= 1.0
		var from: Vector3 = ((legs[1] as Vector3) + (legs[3] as Vector3)) * 0.5
		_add_puff([from + back * _rng.randf_range(0.15, 0.35), vel * _rng.randf_range(0.2, 0.4) + Vector3(0.0, _rng.randf_range(0.5, 0.9), 0.0),
				0.0, _rng.randf_range(0.4, 0.6), 0.08, _rng.randf_range(0.14, 0.22), _rng.randf_range(-0.6, 0.6),
				_rng.randf_range(-1.0, 1.0), 2.0, 0.6, _rng.randf_range(0.7, 0.95), 5])
	if _rng.randf() < 16.0 * dt * k:
		_ember(legs[1], vel * 0.5 + Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(0.8, 1.8), _rng.randf_range(-0.6, 0.6)),
				_rng.randf_range(0.3, 0.5))
	_trail_light.visible = true
	_trail_light.global_position = s.pos + back * 0.3 + Vector3(0.0, 0.45, 0.0)
	_trail_light.light_energy = 1.3 * k * (0.85 + 0.15 * sin(_t * 29.0))
	_step(dt)
	_draw()


## The trail flares up where he crossed it.
func _flare(at: Vector3) -> void:
	for i in FLARE:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / FLARE + _rng.randf_range(-0.2, 0.2))
		_add_puff([at + way * _rng.randf_range(0.1, 0.4) + Vector3(0.0, 0.1, 0.0), way * 0.5 + Vector3(0.0, _rng.randf_range(1.2, 2.6), 0.0),
				0.0, _rng.randf_range(0.4, 0.6), 0.1, _rng.randf_range(0.24, 0.38), _rng.randf_range(-0.4, 0.4),
				_rng.randf_range(-1.5, 1.5), 2.0, 1.5, 1.0, 4])
		_ember(at + Vector3(0.0, 0.15, 0.0), way * _rng.randf_range(0.8, 2.0) + Vector3(0.0, _rng.randf_range(1.5, 3.2), 0.0),
				_rng.randf_range(0.4, 0.7))


# --- the puffs ---

func _add_puff(p: Array) -> void:
	if _puffs.size() >= MAX_FIRE:
		_puffs.pop_front()
	_puffs.append(p)


func _ember(at: Vector3, vel: Vector3, life: float) -> void:
	if _embers.size() >= MAX_EMBERS:
		_embers.pop_front()
	_embers.append([at, vel, 0.0, life, _rng.randf_range(0.05, 0.09)])


func _step(dt: float) -> void:
	var keep: Array = []
	for p in _puffs:
		p[2] += dt
		if float(p[2]) >= float(p[3]):
			continue
		var pos: Vector3 = p[0]
		var vel: Vector3 = p[1]
		vel *= exp(-float(p[8]) * dt)
		if float(p[2]) > 0.12:
			vel.y += float(p[9]) * dt   # the hot gas rising as it slows
		pos += vel * dt
		# (the flipbook's flame stands about 1.3 of its width's radius below its middle)
		var floor_y := maxf(ICE_Y, float(look(p)[1]) * 1.3) if int(p[11]) == 0 else float(look(p)[1]) * 1.2 * tall(p)
		if int(p[11]) != 0:
			pos.y = maxf(pos.y, floor_y)   # (a flame on the ice stands on it, not half through it)
		elif pos.y < floor_y:
			# down on the ice: it licks along it, spreading out instead of going under
			pos.y = floor_y
			var flat := Vector3(vel.x, 0.0, vel.z)
			vel = flat * 1.15 + flat.cross(Vector3.UP).normalized() * _rng.randf_range(-0.6, 0.6) * absf(vel.y) \
					if flat.length() > 0.01 else Vector3.ZERO
		p[0] = pos
		p[1] = vel
		p[6] = float(p[6]) + float(p[7]) * dt
		keep.append(p)
	_puffs = keep
	var ek: Array = []
	for e in _embers:
		e[2] += dt
		if float(e[2]) >= float(e[3]):
			continue
		var ev: Vector3 = e[1]
		ev *= exp(-2.2 * dt)
		ev += Vector3(sin(_t * 7.0 + float(e[3]) * 40.0), 1.2, cos(_t * 6.0 + float(e[3]) * 31.0)) * dt
		e[1] = ev
		e[0] = (e[0] as Vector3) + ev * dt
		ek.append(e)
	_embers = ek


## A puff's look at its age: [phase 0-1 of the flipbook, radius, fire alpha, smoke alpha].
static func look(p: Array) -> Array:
	var u := clampf(float(p[2]) / float(p[3]), 0.0, 0.999)
	var grow := 1.0 - pow(1.0 - u, 2.2)
	var r := lerpf(float(p[4]), float(p[5]), grow)
	var k := float(p[10])
	var kind := int(p[11])
	var fire := k * clampf(u / 0.04, 0.0, 1.0) * (1.0 - smoothstep(0.65, 1.0, u))
	var smoke := k * clampf((u - 0.15) / 0.3, 0.0, 1.0) * (1.0 - smoothstep(0.7, 1.0, u)) \
			* float([0.55, 0.3, 0.12, 0.0, 0.1, 0.9][kind])
	if kind == 5:
		return [0.4 + 0.35 * u, r, 0.0, smoke]     # (the sheet's smoke after the flame: dark, then thinning to grey)
	# the simulated puff burns through the sheet's first FIRE_PHASE, then it is smoke: the breath's puffs burn out and
	# go on into the smoke; the trail's and the puck's are flame all their short lives
	var phase := u * FIRE_PHASE * float([1.45, 0.95, 0.95, 0.6, 0.95][kind])
	return [phase, r, fire, smoke]


## How tall a puff is drawn, times its width.
static func tall(p: Array) -> float:
	return BURN_TALL if int(p[11]) == 4 else 1.0


func _draw() -> void:
	var fm := _fire_mm.multimesh
	var sm := _smoke_mm.multimesh
	var n := _puffs.size()
	for i in n:
		var p: Array = _puffs[i]
		var lk := look(p)
		var w := float(lk[1]) / FILL * 2.0
		var xf := Transform3D(Basis().scaled(Vector3(w, w * tall(p), w)), p[0])
		var cd := Color(float(p[6]), 0.0, float(lk[0]), 0.0)
		fm.set_instance_transform(i, xf)
		fm.set_instance_custom_data(i, cd)
		fm.set_instance_color(i, Color(1.0, 1.0, 1.0, float(lk[2]) * _fade))
		sm.set_instance_transform(i, xf)
		sm.set_instance_custom_data(i, cd)
		sm.set_instance_color(i, Color(1.0, 1.0, 1.0, float(lk[3]) * _fade))
	fm.visible_instance_count = n
	sm.visible_instance_count = n
	var em := _ember_mm.multimesh
	for i in _embers.size():
		var e: Array = _embers[i]
		var u := float(e[2]) / float(e[3])
		var w := float(e[4]) * (1.0 - u * 0.5) / FILL
		em.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(w, w, w)), e[0]))
		em.set_instance_custom_data(i, Color(0.0, 0.0, 0.05, 0.0))
		em.set_instance_color(i, Color(1.0, 0.8, 0.5, (1.0 - u) * (0.75 + 0.25 * sin(_t * 30.0 + i))))
	em.visible_instance_count = _embers.size()
	var cm := _scorch_mm.multimesh
	for i in _scorch.size():
		var sc: Array = _scorch[i]
		var a := clampf((SCORCH_LIFE - float(sc[1])) / 1.0, 0.0, 1.0) * clampf(float(sc[1]) / 0.15, 0.0, 1.0)
		var w := float(sc[3])
		cm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(sc[2])).scaled(Vector3(w, 1.0, w)),
				(sc[0] as Vector3) + Vector3(0.0, 0.014 + 0.001 * (i % 4), 0.0)))
		cm.set_instance_color(i, Color(1.0, 1.0, 1.0, a * 0.8))
	cm.visible_instance_count = _scorch.size()


## How many puffs, embers and scorch marks are drawn now (the pictures' log line, tests).
func counts() -> Vector3i:
	return Vector3i(_puffs.size(), _embers.size(), _scorch.size())


## How far ahead of `from` along flat unit `way` the breath's flames are now (the farthest puff's middle plus its
## radius) and how wide either side (the pictures' log line: the drawn cone against the sim's).
func breath_reach(from: Vector3, way: Vector3) -> Vector2:
	var far := 0.0
	var wide := 0.0
	for p in _puffs:
		if int(p[11]) != 0 or float(look(p)[2]) < 0.2:
			continue
		var d := (p[0] as Vector3) - from
		d.y = 0.0
		var r := float(look(p)[1])
		far = maxf(far, d.dot(way) + r)
		wide = maxf(wide, absf(d.dot(way.cross(Vector3.UP))) + r)
	return Vector2(far, wide)


# --- the pictures ---

## The fire as plain textured quads turned to face `cam` (the GLB exporter carries neither MultiMeshes nor particle
## billboards): one mesh, its surfaces the fire, the smoke, the embers and the scorch marks, each in a few strengths.
func bake(cam: Vector3) -> MeshInstance3D:
	var am := ArrayMesh.new()
	var fire := []
	var smoke := []
	for p in _puffs:
		var lk := look(p)
		var w := float(lk[1]) / FILL * 2.0
		fire.append([p[0], w, float(p[6]), float(lk[0]), float(lk[2]) * _fade, tall(p)])
		smoke.append([p[0], w, float(p[6]), float(lk[0]), float(lk[3]) * _fade])
	var embers := []
	for e in _embers:
		var u := float(e[2]) / float(e[3])
		embers.append([e[0], float(e[4]) * (1.0 - u * 0.5) / FILL, 0.0, 0.05, 1.0 - u])
	_bake_layer(am, smoke, cam, SMOKE_SHEET, false, "Smoke")
	_bake_layer(am, fire, cam, FIRE_SHEET, false, "Fire")
	_bake_layer(am, embers, cam, FIRE_SHEET, true, "Embers")
	var marks := []
	for sc in _scorch:
		var a := clampf((SCORCH_LIFE - float(sc[1])) / 1.0, 0.0, 1.0) * clampf(float(sc[1]) / 0.15, 0.0, 1.0) * 0.8
		marks.append([sc[0], float(sc[3]), float(sc[2]), -1.0, a])
	_bake_layer(am, marks, cam, SCORCH_TEX, false, "Scorch")
	if am.get_surface_count() == 0:
		return null
	var mi := MeshInstance3D.new()
	mi.name = "FireQuads"
	mi.mesh = am
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## One layer's quads ([pos, width, rotation, phase (-1: flat on the ice), alpha, height x width (1 left out)]) in STEPS strengths.
static func _bake_layer(am: ArrayMesh, quads: Array, cam: Vector3, sheet: String, add: bool, what: String) -> void:
	const STEPS := 6
	var img := Image.load_from_file(ProjectSettings.globalize_path(sheet))
	var tex := ImageTexture.create_from_image(img)
	for st in STEPS:
		var lo := float(st) / STEPS
		var hi := float(st + 1) / STEPS
		var verts := PackedVector3Array()
		var uvs := PackedVector2Array()
		for q in quads:
			var a := float(q[4])
			if a <= 0.02 or a < lo or (a >= hi and st < STEPS - 1):
				continue
			var c: Vector3 = q[0]
			var w := float(q[1]) * 0.5
			var right: Vector3
			var up: Vector3
			if float(q[3]) < 0.0:
				right = Vector3.RIGHT.rotated(Vector3.UP, float(q[2])) * w
				up = Vector3.FORWARD.rotated(Vector3.UP, float(q[2])) * w
				c.y = 0.014
			else:
				var f := (c - cam).normalized()
				var r0 := f.cross(Vector3.UP).normalized()
				var u0 := r0.cross(f).normalized()
				var rot := float(q[2])
				right = (r0 * cos(rot) + u0 * sin(rot)) * w
				up = (u0 * cos(rot) - r0 * sin(rot)) * w * (float(q[5]) if q.size() > 5 else 1.0)
			var uv0 := Vector2.ZERO
			var uv1 := Vector2.ONE
			if float(q[3]) >= 0.0:
				var fr := clampi(int(floor(float(q[3]) * GRID * GRID)), 0, GRID * GRID - 1)
				uv0 = Vector2(fr % GRID, fr / GRID) / GRID
				uv1 = uv0 + Vector2.ONE / GRID
			var p0 := c - right + up
			var p1 := c + right + up
			var p2 := c + right - up
			var p3 := c - right - up
			verts.append_array(PackedVector3Array([p0, p1, p2, p0, p2, p3]))
			uvs.append_array(PackedVector2Array([uv0, Vector2(uv1.x, uv0.y), uv1, uv0, uv1, Vector2(uv0.x, uv1.y)]))
		if verts.is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_TEX_UV] = uvs
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var m := StandardMaterial3D.new()
		var k := clampf((lo + hi) * 0.5, 0.0, 1.0)
		# (glTF has no added blending: tools/rink/render_shot.py adds a FireAdd_<strength %>_ material, as the game does)
		m.resource_name = "FireAdd_%d_" % roundi(k * ADD_GLOW * 100.0) if add else "%s%d" % [what, st]
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_texture = tex
		m.albedo_color = Color(1.0, 1.0, 1.0, k)
		am.surface_set_material(am.get_surface_count() - 1, m)
