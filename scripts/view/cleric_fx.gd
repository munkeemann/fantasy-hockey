class_name ClericFx
extends Node3D
## The Cleric's own light, drawn (#175): her passive's reach, and her blessing as she casts the shield. SkaterView makes
## one for a Cleric (Skater.ROLES "silence") and keeps it; everything is worked out from her fields (state, state_t,
## bless_at, pos), so a client, a replay and the picture tools all see the same.
##
## - silence (the owner: "Silence: prevents nearby opponents from using active abilities"): a faint pale-gold ring on
##   the ice at her reach (ROLES "silence", 4 m), breathing slowly, with a softer inner ring; hidden while she is out
##   of play or down (then she silences nobody: Match.silencer);
## - the blessing (BLESS, the first BEAM_TIME s): a thin beam of gold light from her raised stick to where the teammate
##   was (bless_at) and a flash round her hands.
## Meshes only (the pictures' GLB export keeps meshes and local transforms), placed in the owner view's frame.

const GOLD := SmiteFx.GOLD
const CORE := SmiteFx.CORE
const RING_A := 0.22           # the silence ring's alpha (faint: it's always there)
const BEAM_TIME := 0.4         # s of the cast the beam shows
const BEAM_R := 0.05           # m

var _ring: MeshInstance3D
var _inner: MeshInstance3D
var _beam: MeshInstance3D
var _glow: MeshInstance3D


func build() -> void:
	name = "ClericFx"
	_ring = _torus("SilenceRing", 0.97, 1.0, GOLD.lerp(CORE, 0.5))
	_inner = _torus("SilenceRingInner", 0.90, 0.92, GOLD)
	_beam = MeshInstance3D.new()
	_beam.name = "BlessBeam"
	var cm := CylinderMesh.new()
	cm.top_radius = BEAM_R
	cm.bottom_radius = BEAM_R * 1.8
	cm.height = 1.0
	cm.radial_segments = 8
	_beam.mesh = cm
	_beam.material_override = _mat(CORE)
	add_child(_beam)
	_glow = MeshInstance3D.new()
	_glow.name = "BlessGlow"
	var sp := SphereMesh.new()
	sp.radius = 1.0
	sp.height = 2.0
	sp.radial_segments = 12
	sp.rings = 6
	_glow.mesh = sp
	_glow.material_override = _mat(GOLD)
	add_child(_glow)


## Each frame: `s` the Cleric, `owner_xf` the owner view's transform this frame.
func update(s: Skater, owner_xf: Transform3D) -> void:
	var inv := owner_xf.affine_inverse()
	var reach := float(Skater.ROLES.get(s.role, {}).get("silence", 4.0))
	var on := not s.out_of_play() and s.state != Skater.State.DOWN and s.state != Skater.State.GETUP
	var at := Vector3(s.pos.x, 0.025, s.pos.z)
	var breathe := 0.5 + 0.5 * sin(float(s.id) + _phase(s))
	_ring.transform = inv * Transform3D(Basis.IDENTITY.scaled(Vector3(reach, 1.0, reach)), at)
	_set_alpha(_ring, (RING_A * (0.75 + 0.25 * breathe)) if on else 0.0)
	_inner.transform = inv * Transform3D(Basis.IDENTITY.scaled(Vector3(reach, 1.0, reach)), at)
	_set_alpha(_inner, (RING_A * 0.45) if on else 0.0)
	# the blessing's beam
	var k := 0.0
	if s.state == Skater.State.BLESS and s.state_t < BEAM_TIME:
		k = sin(PI * clampf(s.state_t / BEAM_TIME, 0.0, 1.0))
	var from := s.pos + Vector3(0.0, Match.body_h(s) + 0.2, 0.0) + s.forward() * 0.3
	var to := Vector3(s.bless_at.x, 1.1, s.bless_at.z)
	var d := to - from
	if k > 0.01 and d.length() > 0.3:
		var y := d.normalized()
		var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
		var z := x.cross(y)
		_beam.transform = inv * Transform3D(Basis(x * k, y * d.length(), z * k), from + d * 0.5)
		_set_alpha(_beam, 0.8 * k)
	else:
		_beam.transform = inv * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001), s.pos)
		_set_alpha(_beam, 0.0)
	var gr := 0.12 + 0.08 * k   # m: a small light round her hands, not a ball over her
	_glow.transform = inv * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * maxf(gr * k, 0.001)), from)
	_set_alpha(_glow, 0.5 * k)


## The ring's slow breathing, from the skater's own clock-free fields (her stride runs while she skates; standing, it
## holds still), so a picture and a replay show the same.
func _phase(s: Skater) -> float:
	return s.stride * TAU


func _torus(n: String, inner: float, outer: float, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var tm := TorusMesh.new()
	tm.inner_radius = inner
	tm.outer_radius = outer
	tm.rings = 96
	tm.ring_segments = 4
	mi.mesh = tm
	mi.material_override = _mat(col)
	add_child(mi)
	return mi


func _mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m


func _set_alpha(mi: MeshInstance3D, a: float) -> void:
	var m := mi.material_override as StandardMaterial3D
	var c := m.albedo_color
	c.a = clampf(a, 0.0, 1.0)
	m.albedo_color = c
