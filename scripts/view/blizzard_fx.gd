class_name BlizzardFx
extends Node3D
## The Bulwark's blizzard, drawn (#476, the owner: "make it a blizzard animation"): a child of his ClassFx while one blows
## (Skater.storm_t), world-placed. Snow whirls round him out to the storm's edge (Bulwark.STORM_R): small flakes and big
## thin gusts of mist, ribbons of wind sweeping round at three heights, frost spreading over the ice under it, and a ring
## at its edge, tinted in his side's colour, that shows how far it reaches. It bursts out from him as he calls it (OPEN) and thins
## away at the end (FADE). Everything is worked out from storm_t alone, so replays, slow motion and online games show
## the same storm; the snow itself on the graphics card (SNOW_SHADER). Near the camera the snow fades out, and it leaves a clear eye round him (EYE): the puck and the way
## ahead still show. `build_chill`: the small one on whoever it slowed (Skater.chill_t): flakes round the legs and a frosted patch at the skates.

const SHEET := SnowSpray.TEX
const FROST := "res://assets/fx/ice_frost.png"
const FLAKES := 850
const GUSTS := 84
const CHILL_FLAKES := 16
const OPEN := 0.4               # s it takes to blow out to its edge
const FADE := 0.5               # s it thins away over at the end
const EYE := 1.3                # m round him nearly clear of snow
const HIGH := 3.0               # m it stands
const SPIN := 2.6               # rad/s it whirls half way out (faster further in)
const SNOW := Color(0.93, 0.97, 1.0)
const MIST := Color(0.66, 0.80, 0.98)
const EDGE := Color(0.55, 0.85, 1.0)
const GUST_A := 0.42
const FROST_A := 0.8
const EDGE_W := 1.6             # m the glow at its edge reaches in
const SEGS := 48                # round the edge and the frost
const BANDS := 21                # ribbons of wind

## The snow: every piece placed here from its own four numbers (INSTANCE_CUSTOM) and `left`, as flake() works it out for
## the pictures; turned to the camera, faded near it, and cut at the boards (`at`: where the storm is; Rink.board_sd).
const SNOW_SHADER := """shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D sheet : source_color, filter_linear;
uniform float left = 0.0;
uniform float whole = 3.0;
uniform float reach = 7.0;
uniform float opening = 0.4;
uniform float fading = 0.5;
uniform float eye = 1.3;
uniform float high = 3.0;
uniform float spin = 2.6;
uniform float gust_a = 0.4;
uniform vec3 snow : source_color = vec3(1.0);
uniform vec3 mist : source_color = vec3(0.8);
uniform vec3 at = vec3(0.0);
uniform vec3 rink = vec3(14.0, 33.0, 8.0);
varying float show;
varying float is_gust;
void vertex() {
	vec4 q = INSTANCE_CUSTOM;
	is_gust = COLOR.r;
	float t = whole - left;
	float g = 1.0 - pow(1.0 - clamp(t / opening, 0.0, 1.0), 3.0);
	float r = max(mix(eye + 0.9 * is_gust, reach - mix(0.1, 0.7, is_gust), q.x) * g, 0.2);
	float a = q.y - t * spin * q.w * (1.35 - 0.7 * q.x);
	float y = mix(0.1 + mod(q.z - t * 0.22 * q.w, 1.0) * high, 0.45 + q.z * 1.7 + 0.2 * sin(t * 2.0 + q.y), is_gust);
	float size = mix(0.07 + 0.11 * mod(q.w * 9.0, 1.0), 1.7 + 1.5 * q.z, is_gust);
	vec3 p = at + vec3(cos(a) * r, y, sin(a) * r);
	vec2 c = abs(p.xz) - rink.xy + rink.z;
	float sd = length(max(c, 0.0)) + min(max(c.x, c.y), 0.0) - rink.z;
	float near = smoothstep(1.2, 4.5, distance(p, CAMERA_POSITION_WORLD));
	show = mix(0.95, gust_a, is_gust) * clamp(left / fading, 0.0, 1.0) * min(g * 1.5, 1.0) * near * (1.0 - step(-0.1, sd));
	vec3 view_at = (VIEW_MATRIX * vec4(p, 1.0)).xyz + vec3(VERTEX.xy * size * step(0.004, show), 0.0);
	POSITION = PROJECTION_MATRIX * vec4(view_at, 1.0);
	UV = UV * 0.5 + vec2(COLOR.g, COLOR.b);
}
void fragment() {
	vec4 tex = texture(sheet, UV);
	ALBEDO = tex.rgb * mix(snow, mist, is_gust);
	ALPHA = tex.a * show;
}
"""

## The ribbons of wind: their own colours, faded near the camera (none across the picture right by it), cut at the boards.
const WIND_SHADER := """shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
uniform float strength = 1.0;
uniform vec3 rink = vec3(14.0, 33.0, 8.0);
varying vec3 p;
void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 c = abs(p.xz) - rink.xy + rink.z;
	float sd = length(max(c, 0.0)) + min(max(c.x, c.y), 0.0) - rink.z;
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * strength * smoothstep(2.5, 7.0, distance(p, CAMERA_POSITION_WORLD)) * (1.0 - step(-0.1, sd));
}
"""

static var _shader: Shader
static var _wind_shader: Shader
static var _quad: QuadMesh

var _r := Bulwark.STORM_R
var _small := false
var _mm: MultiMeshInstance3D
var _n := 0
var _flakes := FLAKES           # ... of them flakes, the rest gusts
var _seed := PackedVector4Array()       # each flake: how far out (0..1), its place round, its height (0..1), its own pace
var _wind: Array[MeshInstance3D] = []
var _ice: MeshInstance3D
var _ice_mat: StandardMaterial3D
var _edge_mat: StandardMaterial3D
var _wind_mat: ShaderMaterial


func _snow_mat() -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SNOW_SHADER
	var m := ShaderMaterial.new()
	m.shader = _shader
	for k: Array in [["sheet", load(SHEET)], ["whole", Bulwark.STORM_TIME], ["reach", _r], ["opening", OPEN], ["fading", FADE],
			["eye", EYE], ["high", HIGH], ["spin", SPIN], ["gust_a", GUST_A], ["snow", SNOW], ["mist", MIST],
			["rink", Vector3(Rink.HALF_W, Rink.HALF_L, Rink.CORNER_R)]]:
		m.set_shader_parameter(k[0], k[1])
	return m


func build(id: int, chill := false) -> void:
	name = "Chill" if chill else "Blizzard"
	_small = chill
	var rng := RandomNumberGenerator.new()
	rng.seed = 7411 + id
	_flakes = roundi(FLAKES * SnowSpray.share)   # (#549: fewer on a lower quality)
	_n = CHILL_FLAKES if chill else _flakes + GUSTS
	for i in _n:
		_seed.append(Vector4(sqrt(rng.randf()), rng.randf() * TAU, rng.randf(), rng.randf_range(0.8, 1.25)))
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2.ONE
	_mm = MultiMeshInstance3D.new()
	_mm.name = "Snow"
	_mm.multimesh = MultiMesh.new()
	_mm.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_mm.multimesh.use_colors = true
	_mm.multimesh.use_custom_data = true
	_mm.multimesh.mesh = _quad
	_mm.multimesh.instance_count = _n
	_mm.material_override = SnowSpray.material() if chill else _snow_mat()
	_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var out := 1.5 if chill else _r + 1.5
	_mm.custom_aabb = AABB(Vector3(-out, -0.5, -out), Vector3(out * 2.0, HIGH + 1.5, out * 2.0))
	for i in _n:
		if chill:
			_mm.multimesh.set_instance_custom_data(i, Color(0.0, 0.0, (cell(i) + 0.5) / 4.0, 0.0))
		else:
			var q := _seed[i]
			_mm.multimesh.set_instance_transform(i, Transform3D.IDENTITY)
			_mm.multimesh.set_instance_custom_data(i, Color(q.x, q.y, q.z, q.w))
			_mm.multimesh.set_instance_color(i, Color(float(_gust(i)), (cell(i) % 2) * 0.5, (cell(i) / 2) * 0.5))
	add_child(_mm)
	_ice_mat = _plain(Color(1.0, 1.0, 1.0, FROST_A), false)
	_ice_mat.render_priority = -2      # (under the shadows and the rings at the skates)
	_ice_mat.albedo_texture = load(FROST) as Texture2D
	_edge_mat = _plain(EDGE, true)
	_ice = _piece("Frost", ArrayMesh.new())
	if chill:
		_frost(0.62, 1.0, EDGE)
		return
	if _wind_shader == null:
		_wind_shader = Shader.new()
		_wind_shader.code = WIND_SHADER
	_wind_mat = ShaderMaterial.new()
	_wind_mat.shader = _wind_shader
	_wind_mat.set_shader_parameter("rink", Vector3(Rink.HALF_W, Rink.HALF_L, Rink.CORNER_R))
	for k in 3:
		var w := _piece("Wind%d" % k, _ribbons(k, rng))
		w.material_override = _wind_mat
		_wind.append(w)


func _piece(n: String, mesh: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _plain(c: Color, verts: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = verts
	m.albedo_color = c
	return m


## Whether piece `i` is a gust of mist (else a flake).
func _gust(i: int) -> bool:
	return i >= _flakes and not _small


## Its picture on SnowSpray's sheet: two flakes, then two puffs.
func cell(i: int) -> int:
	return (2 if _gust(i) else 0) + i % 2


## The arcs of wind at height `k` of 3: each a thin ribbon a part of the way round, fading to nothing at both ends.
func _ribbons(k: int, rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in BANDS / 3:
		var r := _r * rng.randf_range(0.76, 0.98)
		var a0 := TAU * (b + rng.randf() * 0.6) / (BANDS / 3)
		var long := rng.randf_range(1.1, 1.9)
		var y := 0.5 + 0.8 * k + rng.randf_range(-0.2, 0.3)
		var wide := rng.randf_range(0.05, 0.13)
		const N := 18
		for i in N:
			var q := []
			for e in 2:
				var u := float(i + e) / N
				var a := a0 + long * u
				var p := Vector3(cos(a), 0.0, sin(a)) * r * (1.0 - 0.1 * u) + Vector3(0.0, y + 0.35 * u, 0.0)
				var al := sin(PI * u) * 0.6
				q.append([p + Vector3(0.0, wide * sin(PI * u), 0.0), al])
				q.append([p - Vector3(0.0, wide * sin(PI * u), 0.0), al])
			for j: int in [0, 2, 1, 1, 2, 3]:
				st.set_color(Color(MIST.lightened(0.25), q[j][1]))
				st.add_vertex(q[j][0])
	return st.commit()


## How far out the storm has blown (0..1), and how thick it still is, `left` s before its end.
static func grown(left: float) -> float:
	var u := clampf((Bulwark.STORM_TIME - left) / OPEN, 0.0, 1.0)
	return 1.0 - pow(1.0 - u, 3.0)


static func thick(left: float) -> float:
	return clampf(left / FADE, 0.0, 1.0)


## Piece `i` of the storm `left` s before its end: {pos (from him), size, alpha}.
func flake(i: int, left: float) -> Dictionary:
	var q := _seed[i]
	var t := Bulwark.STORM_TIME - left
	if _small:
		var a1 := q.y - t * 5.0 * q.w
		return {"pos": Vector3(cos(a1), 0.0, sin(a1)) * (0.3 + 0.3 * q.x) + Vector3(0.0, 0.1 + fposmod(q.z + t * 0.35 * q.w, 1.0) * 1.1, 0.0),
				"size": 0.05 + 0.05 * q.x, "alpha": 0.95 * clampf(left / 0.3, 0.0, 1.0)}
	var gust := _gust(i)
	var g := grown(left)
	var r := maxf(lerpf(EYE + (0.9 if gust else 0.0), _r - (0.7 if gust else 0.1), q.x) * g, 0.2)
	var a := q.y - t * SPIN * q.w * (1.35 - 0.7 * q.x)          # (the way the ribbons go round)
	var y := 0.1 + fposmod(q.z - t * 0.22 * q.w, 1.0) * HIGH
	if gust:
		y = 0.45 + q.z * 1.7 + 0.2 * sin(t * 2.0 + q.y)
	var size := (1.7 + 1.5 * q.z) if gust else 0.07 + 0.11 * fposmod(q.w * 9.0, 1.0)
	return {"pos": Vector3(cos(a) * r, y, sin(a) * r), "size": size, "alpha": (GUST_A if gust else 0.95) * thick(left) * minf(g * 1.5, 1.0)}


## Each frame, round `at` (his place on the ice): `left` s of it still to blow; `side`: his team's colour.
func update(at: Vector3, left: float, side := EDGE) -> void:
	global_transform = Transform3D(Basis.IDENTITY, Vector3(at.x, 0.0, at.z))
	if _small:
		for i in _n:
			var f := flake(i, left)
			_mm.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * float(f.size)), f.pos))
			_mm.multimesh.set_instance_color(i, Color(SNOW, f.alpha))
		_ice_mat.albedo_color.a = FROST_A * clampf(left / 0.3, 0.0, 1.0)
		return
	var sm := _mm.material_override as ShaderMaterial
	sm.set_shader_parameter("left", left)
	sm.set_shader_parameter("at", global_position)
	var k := thick(left)
	var g := grown(left)
	_frost(_r * g, k, side)
	var t := Bulwark.STORM_TIME - left
	for i in _wind.size():
		_wind[i].transform = Transform3D(Basis(Vector3.UP, t * (2.2 + 0.5 * i)).scaled(Vector3(g, 1.0, g)), Vector3.ZERO)
	_wind_mat.set_shader_parameter("strength", k)


## The frost on the ice out to `r`, cut short at the boards, and (the storm's) the ring at its edge.
func _frost(r: float, k: float, side: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := PackedVector3Array()
	var cut := PackedByteArray()
	for i in SEGS + 1:
		var way := Vector3(cos(TAU * i / SEGS), 0.0, sin(TAU * i / SEGS))
		var l := r
		if not _small and Rink.board_sd(global_position + way * r) > -0.05:
			var lo := 0.0
			for step in 7:
				var mid := (lo + l) * 0.5
				if Rink.board_sd(global_position + way * mid) > -0.05:
					l = mid
				else:
					lo = mid
			l = lo
		rim.append(way * l)
		cut.append(int(l < r - 0.01))
	for i in SEGS:
		for p: Vector3 in [Vector3.ZERO, rim[i], rim[i + 1]]:
			st.set_uv(Vector2(0.5 + p.x / maxf(r, 0.01) * 0.5, 0.5 + p.z / maxf(r, 0.01) * 0.5))
			st.add_vertex(p + Vector3(0.0, 0.016, 0.0))
	var mesh := st.commit(_clear())
	_ice_mat.albedo_color.a = FROST_A * k
	mesh.surface_set_material(0, _ice_mat)
	if not _small:
		var se := SurfaceTool.new()
		se.begin(Mesh.PRIMITIVE_TRIANGLES)
		var any := false
		for i in SEGS:
			if cut[i] or cut[i + 1]:
				continue                   # (no edge along the boards: they are the edge)
			any = true
			var q := []
			for p: Vector3 in [rim[i], rim[i + 1]]:
				q.append([p * (1.0 - EDGE_W / maxf(r, EDGE_W + 0.1)), 0.0])
				q.append([p, 0.85])
			for j: int in [0, 1, 2, 1, 3, 2]:
				se.set_color(Color(1.0, 1.0, 1.0, float(q[j][1])))
				se.add_vertex((q[j][0] as Vector3) + Vector3(0.0, 0.022, 0.0))
		if any:
			se.commit(mesh)
			_edge_mat.albedo_color = Color(EDGE.lerp(side, 0.55), k)
			mesh.surface_set_material(1, _edge_mat)


func _clear() -> ArrayMesh:
	var m := _ice.mesh as ArrayMesh
	m.clear_surfaces()
	return m


## The snow as plain quads facing `cam`, for a GLB picture (the exporter carries no MultiMesh), one material a strength.
func bake(cam: Vector3, left: float) -> MeshInstance3D:
	const STEPS := 5
	for w in _wind:
		w.material_override = _plain(Color(1.0, 1.0, 1.0, thick(left)), true)      # (nor a shader)
	var am := ArrayMesh.new()
	var tex := ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(SHEET)))
	for gust: bool in [false, true]:
		for s in STEPS:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var any := false
			for i in _n:
				var f := flake(i, left)
				var c: Vector3 = global_position + (f.pos as Vector3)
				var al := float(f.alpha) * (1.0 if _small else clampf((c.distance_to(cam) - 1.2) / 3.3, 0.0, 1.0))
				if _gust(i) != gust or mini(int(al * STEPS), STEPS - 1) != s or al < 0.03 or (not _small and Rink.board_sd(c) > -0.1):
					continue
				any = true
				var look := (c - cam).normalized()
				var x := look.cross(Vector3.UP).normalized() * float(f.size) * 0.5
				var y := x.cross(look).normalized() * float(f.size) * 0.5
				var at := Vector2(cell(i) % 2, cell(i) / 2) * 0.5
				for q: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
					st.set_uv(at + Vector2(0.25 + q.x * 0.25, 0.25 - q.y * 0.25))
					st.add_vertex(c + x * q.x + y * q.y)
			if not any:
				continue
			st.commit(am)
			var m := _plain(Color(MIST if gust else SNOW, (s + 0.5) / STEPS), false)
			m.resource_name = "%s%d" % ["Gust" if gust else "Flake", s]
			m.albedo_texture = tex
			am.surface_set_material(am.get_surface_count() - 1, m)
	var mi := MeshInstance3D.new()
	mi.name = "SnowQuads"
	mi.mesh = am
	return mi
