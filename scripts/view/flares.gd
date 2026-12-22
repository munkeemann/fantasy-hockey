class_name Flares
extends MeshInstance3D
## An arena's fires leaping up for a moment (#485): over each fire taller, wider flame cards and a soft glow behind them, all
## in one mesh with the arena's own flame and halo materials, laid again each frame while they show and hidden otherwise.

const CARDS := 3               # flame cards crossed over each fire
const GLOW_DIM := 0.42         # the halo at level 1 (its vertex alpha)

var fires: Array = []          # [[the fire's foot, how tall, how wide], ...]
var _mesh := ArrayMesh.new()
var _flame: Material
var _glow: Material


func _init(p_fires: Array, flame: Material, glow: Material) -> void:
	name = "Flares"
	fires = p_fires
	_flame = flame
	_glow = glow
	mesh = _mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


## level: 0 none, 1 a goal's; t: s since it began (each fire leaps in its own time).
func show_at(level: float, t: float) -> void:
	visible = level > 0.001
	if not visible:
		return
	var f := RinkView.Pack.new()
	var g := RinkView.Pack.new()
	for i in fires.size():
		var at: Vector3 = fires[i][0]
		var ph := i * 2.399
		var leap := level * (0.82 + 0.13 * sin(t * 11.0 + ph) + 0.09 * sin(t * 19.0 + ph * 1.7))
		var tall := float(fires[i][1]) * leap
		var wide := float(fires[i][2]) * (0.45 + 0.4 * minf(leap, 1.2))
		for k in CARDS:
			var a := PI / CARDS * k + 0.25
			var r := Vector3(cos(a), 0.0, sin(a)) * wide * 0.5
			var top := Vector3(sin(t * 7.0 + ph + k), 0.0, cos(t * 6.0 + ph)) * 0.08 * tall + Vector3(0.0, tall, 0.0)
			f.quad([at - r, at + r, at + r + top, at - r + top], Vector3(-sin(a), 0.0, cos(a)),
					[Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
		var mid := at + Vector3(0.0, tall * 0.4, 0.0)
		var size := float(fires[i][1]) * 1.15 * (0.6 + 0.4 * minf(leap, 1.3))
		var c := Color(1.0, 0.55, 0.22, minf(GLOW_DIM * leap, 0.7))
		for k in 2:
			var a := PI * 0.5 * k + 0.4
			var r := Vector3(cos(a), 0.0, sin(a)) * size
			var h := Vector3(0.0, size, 0.0)
			g.quad([mid - r - h, mid + r - h, mid + r + h, mid - r + h], Vector3(-sin(a), 0.0, cos(a)),
					[Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], c)
	_mesh.clear_surfaces()
	for p in [[f, _flame], [g, _glow]]:
		var pk: RinkView.Pack = p[0]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = pk.v
		arr[Mesh.ARRAY_NORMAL] = pk.n
		arr[Mesh.ARRAY_TEX_UV] = pk.uv
		arr[Mesh.ARRAY_COLOR] = pk.col
		arr[Mesh.ARRAY_INDEX] = pk.idx
		_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		_mesh.surface_set_material(_mesh.get_surface_count() - 1, p[1])
