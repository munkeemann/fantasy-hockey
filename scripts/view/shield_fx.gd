class_name ShieldFx
extends Node3D
## The Cleric's holy shield on a teammate, drawn (#175, the owner: "place holy shield around ally, protecting them for
## 2s similar to the Paladins active"). The Paladin's gold (scripts/view/holy_fx.gd, smite_fx.gd's GOLD and CORE), as a
## bubble instead of his glow: SkaterView makes one while its skater is shielded (Skater.shielded(): holy_t running,
## shield_by a Cleric) and drops it after; everything is worked out from holy_t and where the skater is, so a client, a
## replay and the picture tools all see the same.
##
## - a flash as it lands (FLASH_TIME), the bubble growing out from the body over GROW;
## - the bubble: a faint gold shell round the whole body with a brighter rim band turning slowly round it, and a second
##   band crossing it; a halo ring on the ice under it;
## - a gold light on the skater; all of it flickers over the last FLICKER s (it's about to end) and fades out at the end.
## Meshes only (the pictures' GLB export keeps meshes and local transforms), placed in the owner view's frame.

const GOLD := SmiteFx.GOLD
const CORE := SmiteFx.CORE
const GROW := 0.18             # s for the bubble to grow out to its size
const FADE_OUT := 0.3          # s at the end
const FLICKER := 0.5           # s before the end it flickers
const FLASH_TIME := 0.3
const SPIN := 1.4              # rad/s the bands turn
const POP := 0.22              # s a bubble cut short takes to pop (#301: its Cleric was floored): it jumps out and is gone

var _shell: MeshInstance3D
var _rim: MeshInstance3D
var _rim2: MeshInstance3D
var _ring: MeshInstance3D
var _flash: MeshInstance3D
var _light: OmniLight3D
var seen := 0.0                # holy_t as last drawn (SkaterView: cut short, or run out?)


func build() -> void:
	name = "ShieldFx"
	_shell = _sphere("Bubble", GOLD.lightened(0.1))
	_rim = _band("BubbleBand")
	_rim2 = _band("BubbleBand2")
	_ring = MeshInstance3D.new()
	_ring.name = "ShieldHalo"
	var tm := TorusMesh.new()
	tm.inner_radius = 0.93
	tm.outer_radius = 1.0
	tm.rings = 48
	tm.ring_segments = 6
	_ring.mesh = tm
	_ring.material_override = _mat(GOLD.lightened(0.25))
	add_child(_ring)
	_flash = _sphere("ShieldFlash", CORE)
	_light = OmniLight3D.new()
	_light.name = "ShieldLight"
	_light.light_color = GOLD
	_light.omni_range = 4.0
	add_child(_light)


## How bright it is `t` s in (0..1): flickering over the last FLICKER, out over the last FADE_OUT.
static func strength(t: float) -> float:
	var k := 1.0
	var left := Match.SHIELD_TIME - t
	if left < FADE_OUT:
		k *= clampf(left / FADE_OUT, 0.0, 1.0)
	if left < FLICKER:
		k *= 0.6 + 0.4 * cos(t * 38.0)
	return k


## Each frame: `s` the shielded skater, `owner_xf` the owner view's transform this frame (this node sits in that frame,
## so everything is placed from the world back into it).
func update(s: Skater, owner_xf: Transform3D) -> void:
	seen = maxf(s.holy_t, 0.0)
	_draw(s, owner_xf, seen, 0.0)


## `pt` s into its pop (#301, SkaterView): the bubble jumps outward and its bands fly apart, gone by POP.
func pop(s: Skater, owner_xf: Transform3D, pt: float) -> void:
	_draw(s, owner_xf, seen, clampf(pt / POP, 0.0, 1.0))


func _draw(s: Skater, owner_xf: Transform3D, t: float, gone: float) -> void:
	var inv := owner_xf.affine_inverse()
	var h := Match.body_h(s)
	var r := maxf(h * 0.55, 0.8)                     # round the whole body, skates to head
	var mid := Vector3(s.pos.x, h * 0.5, s.pos.z)
	var k := strength(t) if gone <= 0.0 else 1.6 * (1.0 - gone)
	var grow := clampf(t / GROW, 0.0, 1.0)
	grow = 1.0 - (1.0 - grow) * (1.0 - grow)
	var rr := r * (0.35 + 0.65 * grow) * (1.0 + 0.025 * sin(t * 6.0)) * (1.0 + 0.45 * sqrt(gone))
	var squash := Vector3(rr, rr * h / (2.0 * r) * 1.08, rr)   # a little taller than wide for a tall body
	_shell.transform = inv * Transform3D(Basis.IDENTITY.scaled(squash), mid)
	_set_alpha(_shell, 0.16 * k)
	var b1 := Basis(Vector3.UP, t * SPIN) * Basis(Vector3.RIGHT, 1.2)
	var b2 := Basis(Vector3.UP, -t * SPIN * 0.8 + 1.3) * Basis(Vector3.FORWARD, 1.0)
	_rim.transform = inv * Transform3D(b1.scaled(squash), mid)
	_set_alpha(_rim, 0.55 * k)
	_rim2.transform = inv * Transform3D(b2.scaled(squash), mid)
	_set_alpha(_rim2, 0.4 * k)
	_ring.transform = inv * Transform3D(Basis.IDENTITY.scaled(Vector3(rr, 1.0, rr)), Vector3(s.pos.x, 0.02, s.pos.z))
	_set_alpha(_ring, 0.8 * k)
	var fk := clampf(1.0 - t / FLASH_TIME, 0.0, 1.0)
	var fr := r * (0.6 + 0.7 * (1.0 - fk))
	_flash.transform = inv * Transform3D(Basis.IDENTITY.scaled(Vector3(fr, fr * 1.2, fr) * maxf(fk, 0.01)), mid)
	_set_alpha(_flash, 0.65 * fk)
	_light.position = inv * (mid + Vector3(0.0, 0.3, 0.0))
	_light.light_energy = 2.0 * k + 4.0 * fk


func _sphere(n: String, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var sp := SphereMesh.new()
	sp.radius = 1.0
	sp.height = 2.0
	sp.radial_segments = 24
	sp.rings = 12
	mi.mesh = sp
	mi.material_override = _mat(col)
	add_child(mi)
	return mi


## A thin band round the bubble's middle (a torus a unit across, its tube flat), tilted and turned by update().
func _band(n: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var tm := TorusMesh.new()
	tm.inner_radius = 0.985
	tm.outer_radius = 1.015
	tm.rings = 48
	tm.ring_segments = 6
	mi.mesh = tm
	mi.material_override = _mat(CORE.lerp(GOLD, 0.5))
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
