class_name SkaterLight
extends RefCounted
## The two lights that go with a skater, not with the arena (#472): a thin light along its outline and a soft dark patch
## under its feet. No lights in Godot's sense: one more draw of the body, and one small see-through square on the ice.
## docs/rink/README.md, "Lighting".

# The edge light, so a skater stands off the crowd and the boards however it is turned to the eye: only where the surface
# turns right away from it (POWER: lower spread over faces and arms and turned skin blue), stronger where it faces up, in
# the arena's sky colour with TEAM of its own team's.
const AMOUNT := 1.6
const POWER := 5.0
const TEAM := 0.6
const EDGE_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
uniform vec3 edge_col : source_color = vec3(1.0);
uniform float amount = 1.6;
uniform float power = 5.0;
void fragment() {
	vec3 n = normalize(NORMAL);
	float turned = 1.0 - clamp(dot(n, normalize(VIEW)), 0.0, 1.0);
	float up = 0.5 + 0.5 * (INV_VIEW_MATRIX * vec4(n, 0.0)).y;
	ALBEDO = edge_col * (amount * pow(turned, power) * up);
}
"""
const FOOT_SHADE := 0.5        # the dark patch (the sun's shadow falls away from the feet): its middle ...
const FOOT_WIDE := 1.35        # ... and how wide, in the ring's radii each way

static var _foot_mat: StandardMaterial3D = null
static var _edge_mats := {}    # a side -> the edge light's material (-1: a colour that is no team's)
static var _sky := Color(0.75, 0.8, 1.0)


## The arena's own colour for the edge light (every arena says it as it is built).
static func sky(col: Color) -> void:
	_sky = col
	for side in _edge_mats:
		(_edge_mats[side] as ShaderMaterial).set_shader_parameter("edge_col", _edge_col(side))


static func _edge_col(side: int) -> Color:
	return _sky.lerp(RinkView.TEAM_COLORS[side], TEAM) if side >= 0 else _sky


## For the picture tools (tools/rink/light_shot.py): amount, power, the team's share, the arena's colour.
static func info() -> Array:
	return [AMOUNT, POWER, TEAM, _sky.r, _sky.g, _sky.b]


## The edge light over the body `root` in team colour `color` (not the stick, the skates or a stand-in under its class's
## glaze).
static func edge(root: Node, color: Color) -> void:
	var side := RinkView.TEAM_COLORS.find(color)
	if not _edge_mats.has(side):
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = EDGE_SHADER
		m.set_shader_parameter("amount", AMOUNT)
		m.set_shader_parameter("power", POWER)
		m.set_shader_parameter("edge_col", _edge_col(side))
		_edge_mats[side] = m
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.material_overlay != null or mi.skin == null:
			continue
		for i in mi.mesh.get_surface_count():
			var sm := mi.mesh.surface_get_material(i)
			if sm != null and not sm.resource_name.begins_with("fb_"):
				mi.material_overlay = _edge_mats[side]
				break


## The dark patch under a skater, on its `ring` (radius `r`, squashed flat) so that it goes where the ring does.
static func foot_shade(ring: Node3D, r: float) -> void:
	var shade := MeshInstance3D.new()
	shade.name = "FootShade"
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * r * FOOT_WIDE * 2.0
	shade.mesh = q
	shade.position.y = -0.003 / 0.04     # 3 mm under the ring, on the ice
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _foot_mat == null:
		_foot_mat = StandardMaterial3D.new()
		_foot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_foot_mat.albedo_texture = load("res://assets/rink/blob.png") as Texture2D
		_foot_mat.albedo_color = Color(0.0, 0.02, 0.08, FOOT_SHADE)
		_foot_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_foot_mat.render_priority = -1
	shade.material_override = _foot_mat
	ring.add_child(shade)
