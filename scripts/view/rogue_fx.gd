class_name RogueFx
extends Node3D
## The Rogue's smoke bomb and sneak attack (since #283 a wrap-around), drawn (#174, the owner: "Throw a smoke bomb that obscures vision for 2
## seconds (hides puck ...)", "Next shot is "sneak attack""). A view piece of its own so the look can be swapped:
## SkaterView makes one while its skater has a bomb in the air, a cloud standing or a wrap-around under way, and drops it
## after; everything is worked out from his fields (bomb_t, bomb_from, smoke_at, smoke_t, wrap_side), so a client, a replay
## and the picture tools all see the same.
##
## - the bomb: a small black iron ball with a burning fuse, lobbed from his hand to where it lands (Match.bomb_pos);
## - the cloud: a pop of light and a ring of soot on the ice where it bursts, then PUFFS billowing grey-violet puffs
##   filling Match.SMOKE_R round and Match.SMOKE_H high, thick in the middle (the puck in there is hidden: PuckView),
##   swelling and drifting, thinning out over the last FADE_OUT of Match.SMOKE_LIFE;
## - the dagger glint: while his next shot is armed, a white-gold four-point star flashing on his blade.
## Meshes only (the pictures' GLB export keeps meshes and local transforms), placed in the owner view's frame.

const SMOKE := Color(0.60, 0.58, 0.65)      # grey with a little violet: a rogue's smoke, not a fire's
const SMOKE_DARK := Color(0.40, 0.38, 0.45)
const GLINT := Color(1.0, 0.95, 0.75)
const PUFFS := 44
const FILL_TIME := 0.25        # s for the cloud to billow out to its size
const FADE_OUT := 0.45         # s at the end it thins out
const POP_TIME := 0.18         # s the burst's flash lasts
const BOMB_R := 0.09           # m
# a piece not showing is shrunk to nothing, not hidden (the pictures' GLB export can't carry hidden nodes)
const NONE := Transform3D(Basis(Vector3(0.0001, 0, 0), Vector3(0, 0.0001, 0), Vector3(0, 0, 0.0001)), Vector3(0.0, -5.0, 0.0))

var _bomb: MeshInstance3D
var _fuse: MeshInstance3D
var _pop: MeshInstance3D
var _soot: MeshInstance3D
var _puffs: Array = []         # [node, offset on the ice (Vector2, of SMOKE_R), height share, size, phase, dark]
var _glint: Array = []         # the star's two blades
var _glint_light: OmniLight3D


## Builds the pieces; `seed_id` keeps each Rogue's cloud the same every time (the skater's id).
func build(seed_id: int) -> void:
	name = "RogueFx"
	_bomb = MeshInstance3D.new()
	_bomb.name = "SmokeBomb"
	_bomb.mesh = _sphere(BOMB_R, 12, 6)
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.08, 0.08, 0.09)
	bm.metallic = 0.6
	bm.roughness = 0.45
	_bomb.material_override = bm
	add_child(_bomb)
	_fuse = MeshInstance3D.new()
	_fuse.name = "Fuse"
	_fuse.mesh = _sphere(0.035, 8, 4)
	_fuse.material_override = _mat(Color(1.0, 0.6, 0.2), BaseMaterial3D.BLEND_MODE_ADD)
	add_child(_fuse)
	_pop = MeshInstance3D.new()
	_pop.name = "SmokePop"
	_pop.mesh = _sphere(1.0, 16, 8)
	_pop.material_override = _mat(Color(1.0, 0.85, 0.6), BaseMaterial3D.BLEND_MODE_ADD)
	add_child(_pop)
	_soot = MeshInstance3D.new()
	_soot.name = "Soot"
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 0.01
	cm.radial_segments = 24
	_soot.mesh = cm
	_soot.material_override = _mat(Color(0.05, 0.05, 0.07), BaseMaterial3D.BLEND_MODE_MIX)
	add_child(_soot)
	var rng := RandomNumberGenerator.new()
	rng.seed = 17474 + seed_id * 3121
	for i in PUFFS:
		var mi := MeshInstance3D.new()
		mi.name = "Puff%d" % i
		mi.mesh = _sphere(1.0, 20, 10)
		var dark := rng.randf() < 0.35
		mi.material_override = _mat(SMOKE_DARK if dark else SMOKE, BaseMaterial3D.BLEND_MODE_MIX)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		# spread through the cloud: more in the middle and low, a few high
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 0.8
		var hs := pow(rng.randf(), 1.4)
		_puffs.append([mi, Vector2(cos(a), sin(a)) * r, hs, rng.randf_range(0.40, 0.70), rng.randf(), dark])
	for k in 2:
		var g := MeshInstance3D.new()
		g.name = "Glint%d" % k
		var bx := BoxMesh.new()
		bx.size = Vector3(0.36, 0.035, 0.035)
		g.mesh = bx
		g.material_override = _mat(GLINT, BaseMaterial3D.BLEND_MODE_ADD)
		add_child(g)
		_glint.append(g)
	_glint_light = OmniLight3D.new()
	_glint_light.name = "GlintLight"
	_glint_light.light_color = GLINT
	_glint_light.omni_range = 1.5
	add_child(_glint_light)


## Is anything of it showing for `s` (SkaterView keeps one while so).
static func showing(s: Skater) -> bool:
	return s.bomb_t >= 0.0 or s.smoke_t >= 0.0 or s.wrap_side != 0.0


## How thick the cloud is `t` s after it burst (0..1): up over FILL_TIME, out over the last FADE_OUT.
static func thickness(t: float) -> float:
	var k := clampf(t / FILL_TIME, 0.0, 1.0)
	var left := Match.SMOKE_LIFE - t
	if left < FADE_OUT:
		k *= clampf(left / FADE_OUT, 0.0, 1.0)
	return k


## Is the puck at `p` hidden by any drawn skater's cloud (#174: PuckView.smoke_hides; Game and the picture tools ask with
## the skaters as drawn, so a replay hides it the same way).
static func covers(skaters: Array, p: Vector3) -> bool:
	for s: Skater in skaters:
		if s != null and s.smoke_t >= 0.0 and s.smoke_t < Match.SMOKE_LIFE - FADE_OUT * 0.5 and p.y < Match.SMOKE_H \
				and Vector2(p.x - s.smoke_at.x, p.z - s.smoke_at.z).length() <= Match.SMOKE_R:
			return true
	return false


## Each frame: `s` the Rogue, `owner_xf` the owner view's transform this frame (this node sits in that frame, so
## everything is placed from the world back into it).
func update(s: Skater, owner_xf: Transform3D) -> void:
	var inv := owner_xf.affine_inverse()
	# the bomb in the air
	var flying := s.bomb_t >= 0.0
	_bomb.transform = NONE
	_fuse.transform = NONE
	if flying:
		var bp := Match.bomb_pos(s)
		_bomb.transform = inv * Transform3D(Basis(Vector3(1, 0.3, 0).normalized(), s.bomb_t * 14.0), bp)
		var fl := 0.8 + 0.4 * sin(s.bomb_t * 60.0)
		_fuse.transform = inv * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * fl), bp + Vector3(0.0, BOMB_R + 0.02, 0.0))
	# the cloud
	var on := s.smoke_t >= 0.0
	_pop.transform = NONE
	_soot.transform = NONE
	for pf in _puffs:
		(pf[0] as MeshInstance3D).transform = NONE
	if on:
		var t := s.smoke_t
		var k := thickness(t)
		var at := Vector3(s.smoke_at.x, 0.0, s.smoke_at.z)
		var pk := clampf(1.0 - t / POP_TIME, 0.0, 1.0)
		var pr := 0.4 + 1.6 * (1.0 - pk)
		_pop.transform = inv * Transform3D(Basis.IDENTITY.scaled(Vector3(pr, pr * 0.7, pr)), at + Vector3(0.0, 0.3, 0.0))
		_set_alpha(_pop, 0.8 * pk)
		var sr := Match.SMOKE_R * (0.5 + 0.5 * clampf(t / FILL_TIME, 0.0, 1.0))
		_soot.transform = inv * Transform3D(Basis.IDENTITY.scaled(Vector3(sr, 1.0, sr)), at + Vector3(0.0, 0.006, 0.0))
		_set_alpha(_soot, 0.35 * k)
		var grow := 0.35 + 0.65 * clampf(t / FILL_TIME, 0.0, 1.0)
		for pf in _puffs:
			var mi: MeshInstance3D = pf[0]
			var off: Vector2 = pf[1]
			var ph := float(pf[4])
			var sway := Vector2(sin(t * 1.3 + ph * TAU), cos(t * 1.1 + ph * TAU)) * 0.12
			var o := (off * grow + sway) * Match.SMOKE_R
			var size := float(pf[3]) * Match.SMOKE_R * (0.6 + 0.25 * t / Match.SMOKE_LIFE) * grow
			var h := 0.35 + float(pf[2]) * (Match.SMOKE_H - 0.9) + t * 0.15
			mi.transform = inv * Transform3D(Basis.IDENTITY.scaled(Vector3(size, size * 0.8, size)), at + Vector3(o.x, h, o.y))
			_set_alpha(mi, (0.9 if bool(pf[5]) else 0.8) * k)
	# the dagger glint
	for g in _glint:
		(g as MeshInstance3D).transform = NONE
	_glint_light.light_energy = 0.0
	if s.wrap_side != 0.0:
		var b := s.blade() + Vector3(0.0, 0.12, 0.0)
		var tw := s.state_t + s.had_t
		var flash := 0.55 + 0.45 * absf(sin(tw * 5.0))
		for i in _glint.size():
			var ang := tw * 2.0 + i * PI * 0.5
			var g: MeshInstance3D = _glint[i]
			g.transform = inv * Transform3D(Basis(Vector3.FORWARD, ang).scaled(Vector3(flash, 1.0, 1.0)), b)
			_set_alpha(g, flash)
		_glint_light.position = inv * b
		_glint_light.light_energy = 1.5 * flash


static func _sphere(r: float, seg: int, rings: int) -> SphereMesh:
	var sp := SphereMesh.new()
	sp.radius = r
	sp.height = r * 2.0
	sp.radial_segments = seg
	sp.rings = rings
	return sp


func _mat(col: Color, blend: BaseMaterial3D.BlendMode) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_BACK
	m.blend_mode = blend
	return m


func _set_alpha(mi: MeshInstance3D, a: float) -> void:
	var m := mi.material_override as StandardMaterial3D
	var c := m.albedo_color
	c.a = clampf(a, 0.0, 1.0)
	m.albedo_color = c
