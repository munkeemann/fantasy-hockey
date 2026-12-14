class_name SmiteFx
extends Node3D
## The Paladin's smite, drawn (#123; the owner's pick, look 2 of docs/concept/paladin_smite.jpg: "a pillar of golden
## light shooting up from where the stick strikes, and a sun-shaped crack spreading across the ice in rays about 4 m
## out, so the crack shows the reach"). A view piece of its own so the look can be swapped: SkaterView makes one while
## its skater's smite_t is showing and drops it after; everything here is worked out from smite_t, smite_at and
## smite_c alone (no particles, no state of its own), so a client, a replay and the picture tools all see the same.
##
## - the pillar: a column of golden light up from the strike point, bright white at its core, brief (PILLAR_TIME);
## - a flash where the blade hit, gone in FLASH_TIME;
## - the crack: a sun of jagged rays cut into the ice round the strike point, glowing gold in the cracks, the long rays
##   ending on a thin rim crack; it spreads out in SPREAD s and fades over Match.SMITE_FX (about 1.5 s). #155: the rim
##   is laid exactly at Match.SMITE_R (CRACK_EDGE), the smite's reach, and centred where the sim measures from
##   (smite_c, the strike point), so the marks on the ice are the reach;
## - the kill ring (#155): a faint gold ring at Match.SMITE_KILL_R round the strike point, inside which heads come off;
## - sparks of gold and chips of ice thrown up from the strike, falling back (SPARK_TIME).
## Meshes only (the pictures' GLB export keeps meshes and local transforms), placed in the owner view's frame.

const GOLD := Color(1.0, 0.68, 0.15)
const CORE := Color(1.0, 0.97, 0.85)
const ICE := Color(0.85, 0.93, 1.0)
const PILLAR_H := 7.0          # m
const PILLAR_R := 0.55         # m at its widest (the outer glow)
const PILLAR_TIME := 0.5       # s it shows: up in a blink, then thinning and fading
const FLASH_TIME := 0.25
const FLASH_R := 0.9
const SPREAD := 0.14           # s for the crack to reach its full size
const CRACK_HOLD := 0.45       # s at full strength before it fades to nothing at Match.SMITE_FX
const SPARKS := 26
const CHIPS := 10
const SPARK_TIME := 0.8
const G := 9.8
const CRACK := "res://assets/fx/smite_crack.png"
const CRACK_EDGE := 0.96       # the crack's rim, a share of the texture's half-width (tools/make_smite_crack.py EDGE)
const KILL_RING_W := 0.07      # m: the kill ring's width
const KILL_RING_A := 0.55      # its strength (additive gold), fading with the crack

static var _crack_tex: Texture2D

var _pillar: MeshInstance3D
var _core: MeshInstance3D
var _flash: MeshInstance3D
var _crack: MeshInstance3D
var _ring: MeshInstance3D
var _light: OmniLight3D
var _bits: Array = []          # [node, launch velocity (world), spin axis, life]
var _mats: Array = []          # [material, base colour] to fade


## Builds the pieces; `seed_id` keeps each Paladin's sparks the same every time (the skater's id).
func build(seed_id: int) -> void:
	name = "SmiteFx"
	var crack_mat := _mat(Color(1, 1, 1, 1), false)
	crack_mat.albedo_texture = crack_texture()
	_crack = MeshInstance3D.new()
	_crack.name = "Crack"
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * crack_size()
	_crack.mesh = q
	_crack.material_override = crack_mat
	add_child(_crack)
	_ring = MeshInstance3D.new()
	_ring.name = "KillRing"
	var tm := TorusMesh.new()
	tm.inner_radius = Match.SMITE_KILL_R - KILL_RING_W * 0.5
	tm.outer_radius = Match.SMITE_KILL_R + KILL_RING_W * 0.5
	tm.rings = 48
	tm.ring_segments = 4
	_ring.mesh = tm
	_ring.material_override = _mat(GOLD.lightened(0.2), true)
	add_child(_ring)
	_pillar = _cyl("Pillar", PILLAR_R, GOLD, true)
	_core = _cyl("PillarCore", PILLAR_R * 0.4, CORE, true)
	_flash = MeshInstance3D.new()
	_flash.name = "Flash"
	var sp := SphereMesh.new()
	sp.radius = 1.0
	sp.height = 2.0
	sp.radial_segments = 16
	sp.rings = 8
	_flash.mesh = sp
	_flash.material_override = _mat(CORE, true)
	add_child(_flash)
	_light = OmniLight3D.new()
	_light.name = "SmiteLight"
	_light.light_color = GOLD
	_light.omni_range = 9.0
	add_child(_light)
	var rng := RandomNumberGenerator.new()
	rng.seed = 52361 + seed_id * 7717
	for i in SPARKS + CHIPS:
		var chip := i >= SPARKS
		var mi := MeshInstance3D.new()
		mi.name = ("Chip%d" if chip else "Spark%d") % i
		var bm := BoxMesh.new()
		bm.size = Vector3(0.07, 0.05, 0.09) if chip else Vector3(0.035, 0.035, 0.16)
		mi.mesh = bm
		mi.material_override = _mat(ICE if chip else GOLD.lightened(0.3), not chip)
		add_child(mi)
		var a := rng.randf() * TAU
		var out := rng.randf_range(2.0, 5.5) if not chip else rng.randf_range(1.2, 3.0)
		var up := rng.randf_range(3.0, 6.5) if not chip else rng.randf_range(2.0, 4.0)
		_bits.append([mi, Vector3(cos(a) * out, up, sin(a) * out), Vector3(rng.randf(), rng.randf(), rng.randf()).normalized(),
				rng.randf_range(0.55, 1.0) * SPARK_TIME])


## Each frame: `s` the Paladin (smite_t >= 0), `owner_xf` the owner view's transform this frame (this node sits in that
## frame, so everything is placed from the world back into it).
func update(s: Skater, owner_xf: Transform3D) -> void:
	var t := maxf(s.smite_t, 0.0)
	var inv := owner_xf.affine_inverse()
	var at := s.smite_at
	at.y = 0.0
	# the crack, round the strike point, a hair over the ice; its rim at SMITE_R
	var grow := clampf(t / SPREAD, 0.0, 1.0)
	grow = 1.0 - (1.0 - grow) * (1.0 - grow)
	var fade := 1.0 if t < CRACK_HOLD else clampf((Match.SMITE_FX - t) / (Match.SMITE_FX - CRACK_HOLD), 0.0, 1.0)
	var c := Vector3(s.smite_c.x, 0.012, s.smite_c.z)
	_crack.transform = inv * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * maxf(grow, 0.02)), c)
	_set_alpha(_crack, fade)
	_ring.transform = inv * Transform3D(Basis.IDENTITY.scaled(Vector3(maxf(grow, 0.02), 0.15, maxf(grow, 0.02))),
			c + Vector3(0.0, 0.004, 0.0))
	_set_alpha(_ring, KILL_RING_A * fade)
	# the pillar and its core, from the strike point up
	var pk := clampf(1.0 - t / PILLAR_TIME, 0.0, 1.0)
	var rise := clampf(t / 0.05, 0.05, 1.0)
	var thin := 0.35 + 0.65 * pk
	for n in [_pillar, _core]:
		var cyl := n as MeshInstance3D
		cyl.visible = true
		var h := PILLAR_H * rise
		cyl.transform = inv * Transform3D(Basis.IDENTITY.scaled(Vector3(thin, h, thin)), at + Vector3(0.0, h * 0.5, 0.0))
	_set_alpha(_pillar, 0.8 * pk)
	_set_alpha(_core, 0.95 * pk)
	# the flash at the blade
	var fk := clampf(1.0 - t / FLASH_TIME, 0.0, 1.0)
	var fr := FLASH_R * (0.5 + 0.8 * (1.0 - fk))
	_flash.transform = inv * Transform3D(Basis.IDENTITY.scaled(Vector3(fr, fr * 0.6, fr) * maxf(fk, 0.01)), at + Vector3(0.0, 0.15, 0.0))
	_set_alpha(_flash, fk)
	_light.position = inv * (at + Vector3(0.0, 1.5, 0.0))
	_light.light_energy = 6.0 * pk
	# sparks and chips: thrown up and out from the strike, falling back, shrinking away
	for b in _bits:
		var n2: MeshInstance3D = b[0]
		var life: float = b[3]
		var v: Vector3 = b[1]
		var k := clampf(1.0 - t / life, 0.0, 1.0)
		var p := at + Vector3(0.0, 0.1, 0.0) + v * t + Vector3(0.0, -0.5 * G * t * t, 0.0)
		p.y = maxf(p.y, 0.03)
		n2.transform = inv * Transform3D(Basis(b[2], t * 12.0).scaled(Vector3.ONE * maxf(k, 0.01)), p)


## The crack decal's side, m: its rim (CRACK_EDGE of the half-width) lands exactly on Match.SMITE_R (#155).
static func crack_size() -> float:
	return Match.SMITE_R * 2.0 / CRACK_EDGE


## The sun-shaped crack: assets/fx/smite_crack.png (tools/make_smite_crack.py: jagged rays out to the edge of the
## reach, some forking, dark in the ice with a gold glow along them, a burst of light in the middle).
static func crack_texture() -> Texture2D:
	if _crack_tex == null and ResourceLoader.exists(CRACK):
		_crack_tex = load(CRACK)
	return _crack_tex


func _cyl(n: String, r: float, col: Color, add: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var cm := CylinderMesh.new()
	cm.top_radius = r * 0.7
	cm.bottom_radius = r
	cm.height = 1.0
	cm.radial_segments = 16
	cm.cap_top = false
	cm.cap_bottom = false
	mi.mesh = cm
	mi.material_override = _mat(col, add)
	add_child(mi)
	return mi


func _mat(col: Color, add: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mats.append([m, col])
	return m


func _set_alpha(mi: MeshInstance3D, a: float) -> void:
	var m := mi.material_override as StandardMaterial3D
	var c := m.albedo_color
	c.a = clampf(a, 0.0, 1.0)
	m.albedo_color = c
