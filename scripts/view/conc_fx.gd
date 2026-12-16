class_name ConcFx
extends Node3D
## A broken spell's cue over its caster (#301, concentration: Match._conc_broken): floored or killed with something still
## held up (a frozen puck, roots, a shield, mirrors, an armed shot), a ring of her class's magic flashes over her and
## snaps in two: the halves tip over and fall away as bits fly off the breaks. The spell's own ending (the ice
## shattering, the vines sinking) is drawn where the spell was, this says whose it was. A view piece of its own:
## SkaterView makes one while its skater's conc_t is showing (Match.CONC_FX) and drops it after; worked out from conc_t,
## the class and where the skater is alone, so a client, a replay and the picture tools see the same. Meshes only,
## placed in the owner view's frame; plain (not additive) colours, so it reads on white ice.

const COLORS := {"sorcerer": Color(0.2, 0.62, 1.0), "druid": Color(0.16, 0.72, 0.2), "cleric": Color(1.0, 0.7, 0.08),
		"ranger": Color(0.2, 0.85, 0.3), "heavy": Color(1.0, 0.42, 0.08)}
const PLAIN := Color(0.7, 0.45, 1.0)
const HIGH := 2.15             # m over the ice: over a standing head, and well over one who is down
const R := 0.46                # m: the ring
const THICK := 0.055           # m: its tube
const WHOLE := 0.14            # s it shows whole, flashing, before it snaps
const APART := 0.75            # m/s each half goes out
const FALL := 2.6              # m/s/s down
const TIP := 2.6               # rad/s the halves tip over
const BITS := 12

static var _half_mesh: ArrayMesh

var _mat: StandardMaterial3D
var _halves: Array = []        # [node, its side: -1 / +1]
var _bits: Array = []          # [node, start (on the ring, at a break), velocity, spin axis, size]


func build(seed_id: int, role: String) -> void:
	name = "ConcFx"
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = COLORS.get(role, PLAIN)
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if _half_mesh == null:
		_half_mesh = _half()
	for sd in [-1.0, 1.0]:
		_halves.append([_piece(_half_mesh, "Half%d" % int(sd)), sd])
	var rng := RandomNumberGenerator.new()
	rng.seed = 3010 + seed_id * 811
	var shard := PrismMesh.new()
	shard.size = Vector3(0.09, 0.16, 0.03)
	for i in BITS:
		var end := 1.0 if i % 2 == 0 else -1.0      # the two breaks: at the ring's front and back
		var v := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(0.6, 2.0), end * rng.randf_range(0.4, 1.4))
		var axis := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), 0.4).normalized()
		_bits.append([_piece(shard, "Bit%d" % i), Vector3(0.0, 0.0, end * R), v, axis, rng.randf_range(0.6, 1.1)])


## Each frame: `s` the caster (conc_t >= 0), `owner_xf` the owner view's transform this frame.
func update(s: Skater, owner_xf: Transform3D) -> void:
	var t := maxf(s.conc_t, 0.0)
	var inv := owner_xf.affine_inverse()
	var mid := Vector3(s.pos.x, HIGH, s.pos.z)
	var b := maxf(t - WHOLE, 0.0)                                   # s since it snapped
	var left := clampf((Match.CONC_FX - t) / 0.4, 0.0, 1.0)        # it fades over the last 0.4 s
	var swell := 0.5 + 0.5 * clampf(t / 0.06, 0.0, 1.0) + 0.25 * sin(PI * clampf(t / WHOLE, 0.0, 1.0))
	for h in _halves:
		var sd: float = h[1]
		var p := mid + Vector3(sd * APART * b, -0.5 * FALL * b * b, 0.0)
		var turn := Basis(Vector3.BACK, -sd * TIP * b) * Basis(Vector3.UP, 0.0 if sd > 0.0 else PI)
		(h[0] as Node3D).transform = inv * Transform3D(turn.scaled(Vector3.ONE * swell), p)
	for e in _bits:
		var vel: Vector3 = e[2]
		var q: Vector3 = mid + (e[1] as Vector3) + vel * b + Vector3(0.0, -0.5 * 5.0 * b * b, 0.0)
		q.y = maxf(q.y, 0.03)
		var sz := float(e[4]) * clampf(b * 30.0, 0.001, 1.0) * maxf(left, 0.001)
		(e[0] as Node3D).transform = inv * Transform3D(Basis(e[3] as Vector3, t * 11.0).scaled(Vector3.ONE * sz), q)
	_mat.albedo_color.a = left


func _piece(mesh: Mesh, n: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Half a ring lying flat: the +x side, its ends at z = -R and +R (a little short: the crack), sharpening to points.
static func _half() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 16
	var sides := 6
	for i in segs + 1:
		var u := float(i) / segs
		var a := lerpf(-PI * 0.5 + 0.07, PI * 0.5 - 0.07, u)
		var out := Vector3(cos(a), 0.0, sin(a))
		var r := THICK * clampf(minf(u, 1.0 - u) * 9.0, 0.15, 1.0)
		for k in sides:
			var c := TAU * k / sides
			st.add_vertex(out * (R + cos(c) * r) + Vector3.UP * sin(c) * r)
	for i in segs:
		for k in sides:
			var p0 := i * sides + k
			var p1 := i * sides + (k + 1) % sides
			for v in [p0, p1, p0 + sides, p1, p1 + sides, p0 + sides]:
				st.add_index(v)
	st.generate_normals()
	return st.commit()
