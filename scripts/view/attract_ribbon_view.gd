class_name AttractRibbonView
extends Node3D
## The Sorcerer's magic attraction (#126; the owner's pick, look 2 of docs/concept/sorcerer_effects.jpg): a swirling,
## wavy ribbon of pale blue magic with sparkles, curving from the puck to her blade while her passive draws a loose
## puck in (Skater.pull_t >= 0). A view piece of its own so another look can take its place: SkaterView builds one for
## a skater whose class attracts and calls place() every frame with the puck and the blade, in its own frame.
##
## The ribbon is a strip of quads rebuilt every frame (an ArrayMesh): its middle line runs puck to blade, bent into
## WAVES side-to-side waves that travel toward her, a second fainter strand twisting round it; its width swells in the
## middle and thins at both ends. Sparkles drift along it toward the blade. It fades in over FADE_IN s.
## Drawn mixed over the ice, not added to it: the ice is near white, so an added glow would hardly show; the main strand
## is a deeper sky blue (GLOW), the second a pale one (PALE), so it reads on the white ice and is pale blue magic.

const SEGS := 40
const WAVES := 1.6             # waves along the ribbon
const AMP := 0.28              # m: how far it swings to the side, at most (less on a short ribbon)
const WIDTH := 0.13            # m: the ribbon's width at its middle
const SPEED := 2.2             # waves a second, travelling puck to blade
const H := 0.09                # m above the ice (over the puck)
const SPARKS := 10
const FADE_IN := 0.12
const GLOW := Color(0.36, 0.68, 1.0)
const PALE := Color(0.78, 0.93, 1.0)

var _mesh := ArrayMesh.new()
var _ribbon: MeshInstance3D
var _sparks: Array[MeshInstance3D] = []
var _mat: StandardMaterial3D


func _init() -> void:
	name = "AttractRibbon"
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.vertex_color_use_as_albedo = true
	_ribbon = MeshInstance3D.new()
	_ribbon.mesh = _mesh
	_ribbon.material_override = _mat
	add_child(_ribbon)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_color = Color(0.6, 0.88, 1.0, 0.95)
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var q := QuadMesh.new()
	q.size = Vector2(0.075, 0.075)
	for k in SPARKS:
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = sm
		add_child(mi)
		_sparks.append(mi)


## Each frame: the ribbon from `puck` to `blade` (both in the parent's frame), `t` s into the pull; t < 0 hides it.
func place(t: float, puck: Vector3, blade: Vector3) -> void:
	visible = t >= 0.0
	_mesh.clear_surfaces()
	if not visible:
		return
	var a := Vector3(puck.x, H, puck.z)
	var b := Vector3(blade.x, H, blade.z)
	var d := b - a
	var l := d.length()
	if l < 0.05:
		visible = false
		return
	var f := d / l
	var side := f.cross(Vector3.UP)
	var amp := AMP * clampf(l / 2.5, 0.25, 1.0)
	var fade := clampf(t / FADE_IN, 0.0, 1.0)
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	for strand in 2:
		var ph := 0.0 if strand == 0 else PI * 0.6
		var w := WIDTH * (1.0 if strand == 0 else 0.55)
		var alpha := (0.85 if strand == 0 else 0.7) * fade
		var hue := GLOW if strand == 0 else PALE
		var prev: Array = []
		for k in SEGS + 1:
			var u := float(k) / float(SEGS)
			var p := _at(a, f, side, l, amp, u, t, ph)
			var nxt := _at(a, f, side, l, amp, minf(u + 0.01, 1.0), t, ph) - _at(a, f, side, l, amp, maxf(u - 0.01, 0.0), t, ph)
			var across := nxt.cross(Vector3.UP).normalized() if nxt.length() > 1e-5 else side
			var twist := cos(u * TAU * 1.5 - t * 6.0 + ph)
			var half := w * 0.5 * sin(PI * u) * (0.55 + 0.45 * absf(twist)) + 0.004
			var c := Color(hue.r, hue.g, hue.b, alpha * (0.35 + 0.65 * sin(PI * u)))
			var lift := Vector3(0.0, half * twist * 0.6, 0.0)
			var cur := [p - across * half + lift, p + across * half - lift, c]
			if not prev.is_empty():
				for v in [prev[0], prev[1], cur[0], cur[0], prev[1], cur[1]]:
					verts.append(v)
				for cc in [prev[2], prev[2], cur[2], cur[2], prev[2], cur[2]]:
					cols.append(cc)
			prev = cur
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_COLOR] = cols
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	for k in _sparks.size():
		var u := fmod(float(k) / float(SPARKS) + t * 0.9, 1.0)
		var p := _at(a, f, side, l, amp, u, t, 0.0)
		var jig := side * 0.08 * sin(float(k) * 7.3 + t * 9.0) + Vector3(0.0, 0.05 + 0.05 * sin(float(k) * 3.1 + t * 7.0), 0.0)
		_sparks[k].position = p + jig
		var s := (0.5 + 0.5 * sin(float(k) * 5.0 + t * 14.0)) * sin(PI * u) * fade
		_sparks[k].scale = Vector3.ONE * maxf(s, 0.05)


## A point on the ribbon's middle line `u` (0 at the puck, 1 at the blade) along it: waves travelling to her, pinned at
## both ends.
static func _at(a: Vector3, f: Vector3, side: Vector3, l: float, amp: float, u: float, t: float, ph: float) -> Vector3:
	var wave := sin(u * TAU * WAVES - t * TAU * SPEED + ph) * sin(PI * u)
	return a + f * (l * u) + side * (amp * wave)
