class_name ElvenView
extends RinkView
## The elven arena, the lantern galleries (#203; #197 drew three looks, the owner: "#2 for the pictures looks amazing! i
## love the river running under the rink"): the same rink as the castle (RinkView's ice, boards, glass and nets, every
## size from Rink) in a moonlit elven valley. docs/concept/elven_arena_2.jpg is the look; docs/rink/elven_arena_plan.md
## the plan and what was built; docs/rink/README.md the pictures.
##
##   terrace     pale stone paving round the rink: a clear aisle WALK wide round the boards (the player camera's room,
##               as in the castle), a stone balustrade just past it, standing elves behind it
##   galleries   two tiers of white arched bays (Meshy, one model repeated) round both ends and the four corners, a
##               rotunda at each corner; a balustrade in every upper arch with elves at it, many holding lanterns; a
##               hanging lantern in every arch; painted elves on raised rows behind; blue banners at the -z end (team 0),
##               orange at +z (team 1)
##   the woods   on the far (+x) side the galleries open onto an avenue of great trees running into the woods: lantern
##               posts, a stream down the middle under a tall archway, an arched footbridge; woods all round beyond
##   the river   the stream runs under the rink: it comes out of a culvert under the near (-x) boards, falls into a pool
##               below the near terrace (in front of the broadcast camera), and goes in under the far boards. Water
##               and falls are scrolling-texture shaders on cards (set_wall_fade(true), the game; the picture tools'
##               GLB keeps plain materials)
##   sky         a moonlit night (assets/rink/elven/sky.jpg: the moon toward +z, team 0's view up the ice); a cool
##               silver-blue moon key light (the only shadows: boards, nets, skaters), warm lights at the corner
##               rotundas and the ends' lantern clusters, lanterns' glass and halos glowing
##
## Cost, as the tavern: static meshes merged by material (code-built ones and each model with all its copies: one draw
## each); MAX_REAL animated elves at most (skinned, one draw each, no shadows), the rest of the crowd sprites in one
## mesh; LIGHTS warm omni lights. The broadcast camera stands over the near (-x) terrace, where nothing stands tall.

const ELV := "res://assets/rink/elven/"
const GAL_O := 6.5                      # the galleries' front, out from the boards' face
const BAY_H := 9.0                      # one gallery bay this tall (the Meshy model's own shape gives the rest) ...
const BAY_W := 4.82                     # ... this wide (0.536 of its height) ...
const BAY_D := 2.09                     # ... this deep (0.232)
const UP_Y := 5.4                       # the bay's upper floor (0.6 of its height)
const DEEP := 4.2                       # the galleries' floors behind the bays
const ROT_H := 12.5                     # the corner rotundas
const BAL_O := 3.6                      # the terrace's balustrade, out from the boards (past the WALK aisle)
const CH := 2.0                         # the stream's half width
const AVENUE := 13.5                    # the far side opens onto the avenue for |z| below this
const NEAR_WATER := -0.9                # the stream's water under the near terrace ...
const POOL := -2.5                      # ... the pool below its fall ...
const FALL_O := 4.6                     # ... (the fall this far out from the near boards)
const FAR_WATER := -0.5                 # ... the water coming in under the far boards ...
const AVENUE_WATER := -0.25             # ... and down the avenue, past a small fall under the archway
const ARCH_X := Rink.HALF_W + 10.0      # the archway over the stream at the avenue's mouth
const BRIDGE_X := Rink.HALF_W + 32.0    # the footbridge
const POOL_END := -42.0                 # where the pool goes on under the near ground
const EDGE := 150.0                     # the ground's extent
const FOG := Color(0.1, 0.14, 0.24)
const FOG_D := 0.0042
const MOON_DIR := Vector3(0.28, 0.0, 1.0)    # toward the painted moon, flat (elven/sky.jpg: u 0.06)
const KEY_UP := 52.0                    # the key light's height in degrees (the painted moon is lower: long shadows
										# from the boards would cross the ice)
const LIGHTS := 6
const STONE := Color(0.95, 0.96, 1.0)   # tints of assets/rink/elven/stone.jpg
const STONE_DIM := Color(0.78, 0.8, 0.86)
const LANTERN_WARM := Color(1.0, 0.68, 0.34)
const LANTERN_GLOW := 1.7               # their glass ...
const HALO_GLOW := 1.5                  # ... and halos shine this much
const LANTERN_MORE := 0.8               # by this share more at a goal

const CROWD_CELLS := 10                 # crowd.png: 5 elves plain, then the 5 holding lanterns; CrowdLife.POSES down
const CROWD_LIT := 5                    # cells from here on hold a lantern ...
const LIT_AT := Vector2(-0.56, 1.45)    # ... this far across the half width (from its left edge's side) and up
const CROWD_W := 1.25
const CROWD_H := 2.5
const ELVES := ["elf_m", "elf_f", "ranger", "wizard", "rogue"]
const CHEERS := ["cheer", "wave", "talk", "idle_b", "cheer"]
## The models merged into the arena (assets/rink/elven/props), for tools/rink/rink_check.gd.
const PROP_NODES := ["GalleryBays", "Rotundas", "Balustrades", "Archway", "Footbridge", "Lanterns", "LanternPosts", "Trees"]
const MAX_REAL := 32                    # animated elves at most, CrowdLife.GLASS more at the glass, 4 of ArenaCast's (30 to 50 in all)

const WATER_SHADER := """
shader_type spatial;
render_mode cull_back;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float speed = 0.35;
void fragment() {
	vec3 a = texture(tex, UV + vec2(0.0, speed * TIME)).rgb;
	vec3 b = texture(tex, UV * 1.37 + vec2(0.31, 0.17) + vec2(0.05, speed * 1.6 * TIME)).rgb;
	vec3 c = mix(a, b, 0.5) * COLOR.rgb;
	ALBEDO = c * 0.75;
	ROUGHNESS = 0.06;
	SPECULAR = 0.75;
	EMISSION = c * 0.1;
}
"""

const FALL_SHADER := """
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_opaque, unshaded;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float speed = 1.4;
void fragment() {
	vec4 a = texture(tex, UV + vec2(0.0, -speed * TIME));
	vec4 b = texture(tex, UV * vec2(1.3, 0.8) + vec2(0.4, -speed * 1.35 * TIME));
	vec4 c = max(a, b);
	ALBEDO = c.rgb * COLOR.rgb * 0.85;
	ALPHA = c.a * COLOR.a;
}
"""

var patrons: Array[Node3D] = []         # the animated elves (tools count them)
var _rng := RandomNumberGenerator.new()
var _props := {}                        # node -> [model, Array[Transform3D]], merged at the end
var _scenes := {}
var _real := 0
var _lit_mat: Material = null           # the elves' lanterns, glowing


func build() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_flames.clear()
	_moment_reset()
	patrons.clear()
	_props.clear()
	_real = 0
	_rng.seed = 203
	_new_life()
	_environment()
	# The light pool on the ice (RinkView._pool): deep blue at the boards, soft lantern light every so often along them.
	_pool_edge = Color(0.32, 0.41, 0.6)
	_pool_warm = Color(0.6, 0.36, 0.12)
	_pool_r = 2.4
	_pool_fires = _fire_spots()
	_ice()
	_boards()
	_glass()
	for team in 2:
		_net(Rink.own_goal(team))
	var lit := get_children()
	var stone := Pack.new()
	var grass := Pack.new()
	var dark := Pack.new()
	var water := Pack.new()
	var falls := Pack.new()
	var glow := Pack.new()
	var banners := Pack.new()
	var crowd := Pack.new()
	_ground(stone, grass)
	_stream(stone, dark, water, falls)
	_galleries(stone)
	_terrace()
	_banners(banners)
	_avenue(glow)
	_woods()
	_lanterns(glow)
	_elves(crowd, glow)
	_new_cast().elven(_mat("glow"))
	life.at_glass([CrowdLife.ELVES, CrowdLife.ELVES], func(_at: Vector3) -> Vector3: return Vector3.ONE * 0.8, SHADE_LAYER,
			func(at: Vector3) -> bool: return absf(at.z) < CH + 0.8)      # (the stream)
	_emit(stone, "estone", "Stonework")
	_emit(grass, "grass", "Lawns")
	_emit(dark, "paint", "Culverts")
	_emit(water, "water", "Water")
	_emit(falls, "falls", "Falls")
	_emit(glow, "glow", "Glows")
	_emit(banners, "banner", "Banners")
	_emit(crowd, "ecrowd", "Crowd")
	for node in _props:
		var xf: Array[Transform3D] = []
		xf.assign(_props[node][1])
		_merge_model(ELV + "props/" + String(_props[node][0]) + ".glb", xf, node, false)
	for nm in ["Lanterns", "LanternPosts"]:
		var lm := get_node_or_null(nm) as MeshInstance3D
		if lm != null and lm.mesh.get_surface_count() > 0:
			var g := _glowing(lm.mesh.surface_get_material(0), LANTERN_GLOW)
			if g != null:
				lm.mesh.surface_set_material(0, g)     # (on the mesh, so the picture tools' export has it)
	_in_shade(lit)       # #472: the moon is on the ice; the galleries lie in blue shade, lit by their lanterns


# --- materials --------------------------------------------------------------------------------------------------------

func _elv_tex(file: String) -> Texture2D:
	var key := "elv/" + file
	if _texs.has(key):
		return _texs[key]
	var path := ELV + file
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path) as Texture2D
	if t == null and FileAccess.file_exists(path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null and not img.is_empty():
			img.generate_mipmaps()
			t = ImageTexture.create_from_image(img)
	_texs[key] = t
	return t


func _mat(key: String) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	match key:
		"estone":       # white marble (tools/rink/make_rink_textures.py), tinted per piece
			m.albedo_texture = _elv_tex("stone.jpg")
			m.vertex_color_use_as_albedo = true
			m.roughness = 0.7
		"grass":
			m.albedo_texture = _elv_tex("grass.jpg")
			m.vertex_color_use_as_albedo = true
			m.roughness = 0.95
		"water":        # the plain look (pictures); the game's flows (WATER_SHADER)
			m.albedo_texture = _elv_tex("water.jpg")
			m.vertex_color_use_as_albedo = true
			m.roughness = 0.08
			m.metallic_specular = 0.75
		"falls":
			m.albedo_texture = _elv_tex("fall.png")
			m.vertex_color_use_as_albedo = true
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"glow":         # lantern halos: additive, unshaded
			m.albedo_texture = _elv_tex("glow.png")
			m.vertex_color_use_as_albedo = true
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.emission_enabled = true
			m.emission = LANTERN_WARM
			m.emission_energy_multiplier = HALO_GLOW
		"ecrowd":
			m.albedo_texture = _tex_mipped("elven/crowd.png")
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.5
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.vertex_color_use_as_albedo = true
			m.roughness = 1.0
			m.metallic_specular = 0.2
		_:
			return super._mat(key)
	_mats[key] = m
	return m


## A copy of a model's material whose texture shines through as emission (the lanterns' amber glass glows, their
## silver cage barely does).
func _glowing(src_mat: Material, energy: float) -> Material:
	var src := src_mat as StandardMaterial3D
	if src == null:
		return null
	var m := src.duplicate() as StandardMaterial3D
	m.emission_enabled = true
	m.emission_texture = src.albedo_texture
	m.emission = LANTERN_WARM
	m.emission_energy_multiplier = energy
	return m


func ward_look() -> String:
	return "elven"


## A goal's moment (#485): every lantern, its halo and the light it throws turn the scoring team's colour.
func moment(team: int, level: float, t: float) -> void:
	var c := team_color(team)
	_lamps_up(level, c)
	var k := minf(level, 1.0)
	var more := 1.0 + LANTERN_MORE * level * (0.92 + 0.08 * sin(t * 5.0))
	var glow := _mat("glow")
	glow.albedo_color = Color.WHITE.lerp(c, k) * Color(more, more, more, 1.0)
	glow.emission = LANTERN_WARM.lerp(c, k)
	glow.emission_energy_multiplier = HALO_GLOW * more
	for nm in ["Lanterns", "LanternPosts"]:
		var lm := get_node_or_null(nm) as MeshInstance3D
		if lm == null or lm.mesh.get_surface_count() == 0:
			continue
		var glass := lm.mesh.surface_get_material(0) as StandardMaterial3D
		if glass != null and glass.emission_enabled:
			glass.emission = LANTERN_WARM.lerp(c, k)
			glass.emission_energy_multiplier = LANTERN_GLOW * more
	life.cast.lamp(LANTERN_WARM.lerp(c, k), more)


func set_wall_fade(on: bool) -> void:
	super.set_wall_fade(on)
	var shaders := [["Water", "elv_water", WATER_SHADER, "water.jpg"], ["Falls", "elv_falls", FALL_SHADER, "fall.png"]]
	for s in shaders:
		var mi := get_node_or_null(String(s[0])) as MeshInstance3D
		if mi == null:
			continue
		if on and not _mats.has(s[1]):
			var sh := Shader.new()
			sh.code = s[2]
			var m := ShaderMaterial.new()
			m.shader = sh
			m.set_shader_parameter("tex", _elv_tex(String(s[3])))
			_mats[s[1]] = m
		mi.material_override = _mats[s[1]] if on else null


func _crowd_rows() -> int:
	return CrowdLife.POSES


func _crowd_live() -> ShaderMaterial:
	return life.painted(_tex_mipped("elven/crowd.png"))


# --- light --------------------------------------------------------------------------------------------------------------

func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.05, 0.1)
	var pano := _elv_tex("sky.jpg")
	if pano != null:
		var sky_mat := PanoramaSkyMaterial.new()
		sky_mat.panorama = pano
		var sky := Sky.new()
		sky.sky_material = sky_mat
		sky.radiance_size = Sky.RADIANCE_SIZE_64
		env.sky = sky
		env.background_mode = Environment.BG_SKY
		env.background_energy_multiplier = 0.7
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.52, 0.85)
	env.ambient_light_energy = 0.6
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = FILMIC_WHITE
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = FOG
	env.fog_density = FOG_D
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.4      # over the lit ice (RinkView): the lanterns glow, not it
	_grade(env)
	env_node = WorldEnvironment.new()
	env_node.name = "Environment"
	env_node.environment = env
	add_child(env_node)
	# The moon: cool silver, near white so the ice is (#472), from the painted moon's side (higher, see KEY_UP); the only
	# shadows. It stops at the ice (_in_shade).
	var key := DirectionalLight3D.new()
	key.name = "Sun"
	var flat := MOON_DIR.normalized()
	var toward := (flat * cos(deg_to_rad(KEY_UP)) + Vector3.UP * sin(deg_to_rad(KEY_UP))).normalized()
	key.basis = Basis.looking_at(-toward, Vector3.UP)
	key.light_energy = 1.1      # (1.6 until #517: the high lamps give the rest)
	key.light_color = Color(0.84, 0.9, 1.0)
	key.light_cull_mask = 0xFFFFFFFF & ~SHADE_LAYER
	key.shadow_enabled = true
	key.shadow_opacity = 0.7      # the puck must still show in the boards' shadow
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	key.directional_shadow_max_distance = 70.0 * Rink.SCALE
	add_child(key)
	skater_fill(self, Color(1.0, 0.86, 0.68), Color(0.78, 0.88, 1.0))      # #327: lantern light one side, pale moonlight the other
	SkaterLight.sky(Color(0.7, 0.85, 1.0))
	_high_lamps(Color(0.86, 0.93, 1.0), 0.0, 0.0)
	# Warm pools: the four corner rotundas and the ends' lantern clusters (no shadows).
	var spots := []
	for c in _corners():
		if absf((c[0] as Vector3).z) < AVENUE + 1.0:
			continue        # (the avenue's rotundas: their lanterns glow without a light)
		spots.append([(c[0] as Vector3) - (c[1] as Vector3) * 3.0 + Vector3(0, 4.0, 0), 5.0, 17.0])
	for sz: float in [-1.0, 1.0]:
		spots.append([Vector3(0, 4.0, sz * (Rink.HALF_L + GAL_O - 1.0)), 4.6, 16.0])
	for s in spots:
		var l := OmniLight3D.new()
		l.name = "LanternLight"
		l.position = s[0]
		l.light_energy = s[1]
		l.omni_range = s[2]
		l.omni_attenuation = 1.3
		l.light_color = LANTERN_WARM
		l.shadow_enabled = false
		add_child(l)


# --- placing models ---------------------------------------------------------------------------------------------------

func _prop(model: String, node: String, at: Vector3, yaw: float, height: float, stretch := Vector3.ONE) -> void:
	if not _props.has(node):
		_props[node] = [model, []]
	var b := Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(height * stretch.x, height, height * stretch.z))
	(_props[node][1] as Array).append(Transform3D(b, at))


## The yaw that turns a model's front (+z) to face along `dir` (flat).
static func _face(dir: Vector3) -> float:
	return atan2(dir.x, dir.z)


## Is a spot on an outline round the rink (its outward normal `nrm`, the point `p`) where the galleries stand? Both ends
## and all four corners; on the far (+x) side only near the corners (the avenue opens between); never on the near side.
static func _gallery_at(p: Vector3, nrm: Vector3) -> bool:
	if nrm.x < -0.99:
		return false
	if nrm.x > 0.99:
		return absf(p.z) > AVENUE
	return true


## The rotundas: one at each corner and one at each end of the far side's galleries, where they open onto the avenue:
## [where, outward direction (flat, unit)].
static func _corners() -> Array:
	var out := []
	for sz: float in [-1.0, 1.0]:
		out.append([Vector3(Rink.HALF_W + GAL_O + ROT_H * 0.22, 0, sz * (AVENUE - 0.6)), Vector3.RIGHT])
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var c := Vector3(sx * (Rink.HALF_W - Rink.CORNER_R), 0, sz * (Rink.HALF_L - Rink.CORNER_R))
			var d := Vector3(sx, 0, sz).normalized()
			out.append([c + d * (Rink.CORNER_R + GAL_O + ROT_H * 0.22), d])
	return out


## Points every `step` metres along the outline pushed out by `o`, where `want` says: [point, outward normal].
func _along(o: float, step: float, want: Callable) -> Array:
	var ring := outline(o, 0.5, 48)
	var total: float = ring[ring.size() - 1][2]
	var out := []
	var j := 0
	var n := int(total / step)
	for m in n:
		var s := (m + 0.5) * total / n
		while j < ring.size() - 2 and float(ring[j + 1][2]) < s:
			j += 1
		var p: Vector3 = ring[j][0]
		var nrm: Vector3 = ring[j][1]
		if want.call(p, nrm):
			out.append([p, nrm])
	return out


# --- the ground and the stream ------------------------------------------------------------------------------------------

## A flat rectangle of ground [x0, x1] x [z0, z1] at y, its texture `tile` metres a repeat.
func _rect(p: Pack, x0: float, x1: float, z0: float, z1: float, y: float, tile: float, c: Color) -> void:
	if x1 - x0 < 0.01 or z1 - z0 < 0.01:
		return
	var q := [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)]
	var t := []
	for v: Vector3 in q:
		t.append(Vector2(v.x, v.z) / tile)
	p.quad(q, Vector3.UP, t, c)


## The ground in a rectangle less the stream's channel (|z| < CH outside the rink, from the pool's end to the far edge).
func _ground_rect(p: Pack, x0: float, x1: float, z0: float, z1: float, y: float, tile: float, c: Color) -> void:
	_rect(p, x0, x1, z0, minf(z1, -CH), y, tile, c)
	_rect(p, x0, x1, maxf(z0, CH), z1, y, tile, c)
	var lo := maxf(z0, -CH)
	var hi := minf(z1, CH)
	_rect(p, maxf(x0, -Rink.HALF_W + 0.3), minf(x1, Rink.HALF_W - 0.3), lo, hi, y, tile, c)
	_rect(p, x0, minf(x1, POOL_END), lo, hi, y, tile, c)


## Pale stone paving round the rink as far as the galleries' backs, lawns beyond to the woods.
func _ground(stone: Pack, grass: Pack) -> void:
	var sx := Rink.HALF_W + GAL_O + BAY_D + DEEP
	var sz := Rink.HALF_L + GAL_O + BAY_D + DEEP
	_ground_rect(stone, -sx, sx, -sz, sz, -0.01, 4.0, STONE_DIM)
	_ground_rect(grass, -EDGE, EDGE, -EDGE, -sz, -0.02, 4.0, Color.WHITE)
	_ground_rect(grass, -EDGE, EDGE, sz, EDGE, -0.02, 4.0, Color.WHITE)
	_ground_rect(grass, -EDGE, -sx, -sz, sz, -0.02, 4.0, Color.WHITE)
	_ground_rect(grass, sx, EDGE, -sz, sz, -0.02, 4.0, Color.WHITE)
	# a paved path up each side of the stream along the avenue
	for s: float in [-1.0, 1.0]:
		_rect(stone, sx, EDGE, minf(s * CH, s * (CH + 2.2)), maxf(s * CH, s * (CH + 2.2)), -0.005, 4.0, STONE_DIM)


## The stream: out of a culvert under the near boards, along its channel to the fall below the near terrace, the pool;
## on the far side in from the avenue under the archway's little fall, under the far boards. Water quads (UV v runs with
## the flow, toward -x), the fall cards, the channel's stone walls and the dark culvert mouths.
func _stream(stone: Pack, dark: Pack, water: Pack, falls: Pack) -> void:
	var near_face := -Rink.HALF_W
	var fall_x := near_face - FALL_O
	var wc := Color(0.55, 0.68, 0.88)
	# [x0, x1, water y] stretches of water, from the near end to the far
	var runs := [[POOL_END, fall_x, POOL], [fall_x, -Rink.HALF_W + 0.3, NEAR_WATER], [Rink.HALF_W - 0.3, ARCH_X, FAR_WATER],
			[ARCH_X, EDGE, AVENUE_WATER]]
	for r in runs:
		var x0: float = r[0]
		var x1: float = r[1]
		var y: float = r[2]
		var q := [Vector3(x0, y, -CH), Vector3(x1, y, -CH), Vector3(x1, y, CH), Vector3(x0, y, CH)]
		var t := []
		for v: Vector3 in q:
			t.append(Vector2(v.z, v.x) / 4.0)
		water.quad(q, Vector3.UP, t, wc)
		# the channel's walls, down from the ground to below the water
		for s: float in [-1.0, 1.0]:
			var z := s * CH
			stone.quad([Vector3(x0, 0.0, z), Vector3(x1, 0.0, z), Vector3(x1, y - 0.3, z), Vector3(x0, y - 0.3, z)],
					Vector3(0, 0, -s), [Vector2(x0 / 4.0, 0), Vector2(x1 / 4.0, 0), Vector2(x1 / 4.0, -y / 4.0 + 0.1),
					Vector2(x0 / 4.0, -y / 4.0 + 0.1)], STONE_DIM.darkened(0.15))
	# the falls: the near one (in front of the broadcast camera), the avenue's little one under the archway
	for f in [[fall_x, NEAR_WATER, POOL, -1.0], [ARCH_X, AVENUE_WATER, FAR_WATER, 1.0]]:
		var x: float = f[0]
		var top: float = f[1]
		var bot: float = f[2]
		var face := Vector3(-1, 0, 0)
		# the lip: a step of stone the water pours over, then the curtain a little in front of it
		stone.quad([Vector3(x, top, -CH), Vector3(x, top, CH), Vector3(x, bot - 0.3, CH), Vector3(x, bot - 0.3, -CH)], face,
				[Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.5), Vector2(0, 0.5)], STONE_DIM.darkened(0.2))
		for k in 2:
			var off := face * (0.08 + 0.1 * k)
			var lip := Vector3(x, top + 0.04, 0) + off
			var foot := Vector3(x, bot + 0.02, 0) + off + face * 0.25
			var span := (top - bot) / 2.0
			falls.quad([lip + Vector3(0, 0, -CH), lip + Vector3(0, 0, CH), foot + Vector3(0, 0, CH), foot + Vector3(0, 0, -CH)],
					face, [Vector2(0.1 * k, 0), Vector2(1.0 + 0.1 * k, 0), Vector2(1.0 + 0.1 * k, span), Vector2(0.1 * k, span)],
					Color(1, 1, 1, 0.9 - 0.3 * k))
		# foam at the foot: a flat card on the water, the streaks lying down
		var fx := x - 1.4
		falls.quad([Vector3(x, bot + 0.03, -CH), Vector3(x, bot + 0.03, CH), Vector3(fx, bot + 0.03, CH), Vector3(fx, bot + 0.03, -CH)],
				Vector3.UP, [Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.6), Vector2(0, 0.6)], Color(1, 1, 1, 0.55))
	# the culverts under the boards: dark mouths, stone lintels at the boards' feet
	for s: float in [-1.0, 1.0]:
		var x := s * (Rink.HALF_W - 0.3)
		var y: float = NEAR_WATER if s < 0.0 else FAR_WATER
		var face := Vector3(s, 0, 0)
		dark.quad([Vector3(x, 0.0, -CH), Vector3(x, 0.0, CH), Vector3(x, y - 0.4, CH), Vector3(x, y - 0.4, -CH)], face,
				[Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], Color(0.02, 0.03, 0.05))
		var lx := s * (Rink.HALF_W + RinkView.BOARD_T + 0.02)
		stone.quad([Vector3(lx, 0.0, -CH - 0.3), Vector3(lx, 0.0, CH + 0.3), Vector3(lx, -0.35, CH + 0.3), Vector3(lx, -0.35, -CH - 0.3)],
				face, [Vector2(0, 0), Vector2(1.2, 0), Vector2(1.2, 0.1), Vector2(0, 0.1)], STONE)
	# the pool's far end: a wall
	dark.quad([Vector3(POOL_END, 0.0, -CH), Vector3(POOL_END, 0.0, CH), Vector3(POOL_END, POOL - 0.3, CH), Vector3(POOL_END, POOL - 0.3, -CH)],
			Vector3.RIGHT, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], Color(0.04, 0.05, 0.07))


# --- the galleries ------------------------------------------------------------------------------------------------------

## The bays (and their balustrades and lanterns) round both ends and the corners, the rotundas, the floors behind
## (the upper floor with raised rows for the painted crowd), the back wall and roof.
func _galleries(stone: Pack) -> void:
	var corners := _corners()
	var bay_spots := _along(GAL_O + BAY_D * 0.5, BAY_W, func(p: Vector3, nrm: Vector3) -> bool:
		if not _gallery_at(p, nrm):
			return false
		for c in corners:
			if p.distance_to(c[0]) < ROT_H * 0.3 + BAY_W * 0.4:
				return false        # the rotunda stands here
		return true)
	for b in bay_spots:
		var p: Vector3 = b[0]
		var nrm: Vector3 = b[1]
		var yaw := _face(-nrm)
		_prop("gallery_bay", "GalleryBays", p, yaw, BAY_H)
		# the upper arch's balustrade at the slab's front edge, the lanterns in both arches
		var front := p - nrm * (BAY_D * 0.5)
		_prop("balustrade", "Balustrades", front + nrm * 0.32 + Vector3(0, UP_Y, 0), yaw, 0.95)
		_prop("hanging_lantern", "Lanterns", front + nrm * 0.7 + Vector3(0, BAY_H * 0.84 - 0.75, 0), _rng.randf() * TAU, 0.75)
		_prop("hanging_lantern", "Lanterns", front + nrm * 0.7 + Vector3(0, UP_Y - 1.55, 0), _rng.randf() * TAU, 0.75)
	for c in corners:
		_prop("gallery_corner", "Rotundas", c[0], _face(-(c[1] as Vector3)), ROT_H)
		_prop("hanging_lantern", "Lanterns", (c[0] as Vector3) + Vector3(0, ROT_H * 0.43 - 1.4, 0), 0.0, 0.9)
	# the far side's galleries end against the avenue: a wall closes their floors behind the rotunda
	var o_back := Rink.HALF_W + GAL_O + BAY_D + DEEP + 0.5
	for sz: float in [-1.0, 1.0]:
		var z := sz * (AVENUE - 0.6)
		var x0 := Rink.HALF_W + GAL_O + ROT_H * 0.3
		stone.quad([Vector3(x0, 0, z), Vector3(o_back, 0, z), Vector3(o_back, BAY_H + 0.4, z), Vector3(x0, BAY_H + 0.4, z)],
				Vector3(0, 0, -sz), [Vector2(x0 / 4.0, BAY_H / 4.0), Vector2(o_back / 4.0, BAY_H / 4.0), Vector2(o_back / 4.0, 0),
				Vector2(x0 / 4.0, 0)], STONE_DIM)
	# behind: the upper floor (and its underside), two raised rows, the back wall, the roof
	var o0 := GAL_O + BAY_D - 0.1
	var o1 := o0 + DEEP
	_band(stone, o0, o1, UP_Y, Vector3.UP, STONE)
	_band(stone, o0, o1, UP_Y - 0.25, Vector3.DOWN, STONE_DIM)
	for st in [[1.3, 0.45], [2.6, 0.9]]:
		var d0: float = st[0]
		var hh: float = st[1]
		_band(stone, o0 + d0, o1, UP_Y + hh, Vector3.UP, STONE)
		_ring_wall(stone, o0 + d0, UP_Y + hh - 0.45, UP_Y + hh, -1.0, STONE_DIM)
	_ring_wall(stone, o1, 0.0, BAY_H + 0.4, -1.0, STONE_DIM)
	_ring_wall(stone, o1 + 0.6, 0.0, BAY_H + 0.4, 1.0, STONE_DIM.darkened(0.2))
	_band(stone, o0 - 0.2, o1 + 0.6, BAY_H + 0.4, Vector3.UP, STONE)
	_band(stone, o0, o1, BAY_H - 0.2, Vector3.DOWN, STONE_DIM.darkened(0.1))


## A flat band round the outline between offsets o0 and o1 at height y, where the galleries are, facing `up`.
func _band(p: Pack, o0: float, o1: float, y: float, up: Vector3, c: Color) -> void:
	var ra := outline(o0, 2.0, 24)
	var rb := outline(o1, 2.0, 24)
	for i in ra.size() - 1:
		var a: Vector3 = ra[i][0]
		var b: Vector3 = ra[i + 1][0]
		if not _gallery_at((a + b) * 0.5, ((ra[i][1] as Vector3) + (ra[i + 1][1] as Vector3)).normalized()):
			continue
		var cc: Vector3 = rb[i + 1][0]
		var d: Vector3 = rb[i][0]
		var lift := Vector3(0, y, 0)
		var t := []
		for q: Vector3 in [a, b, cc, d]:
			t.append(Vector2(q.x, q.z) / 4.0)
		p.quad([a + lift, b + lift, cc + lift, d + lift], up, t, c)


## A wall round the outline at offset o from y0 to y1, where the galleries are, facing in (side -1) or out (+1).
func _ring_wall(p: Pack, o: float, y0: float, y1: float, side: float, c: Color) -> void:
	var r := outline(o, 2.0, 24)
	for i in r.size() - 1:
		var a: Vector3 = r[i][0]
		var b: Vector3 = r[i + 1][0]
		var na: Vector3 = r[i][1]
		var nb: Vector3 = r[i + 1][1]
		if not _gallery_at((a + b) * 0.5, (na + nb).normalized()):
			continue
		var sa: float = r[i][2]
		var sb: float = r[i + 1][2]
		p.quad([a + Vector3(0, y0, 0), b + Vector3(0, y0, 0), b + Vector3(0, y1, 0), a + Vector3(0, y1, 0)],
				[na * side, nb * side, nb * side, na * side],
				[Vector2(sa / 4.0, y1 / 4.0), Vector2(sb / 4.0, y1 / 4.0), Vector2(sb / 4.0, y0 / 4.0), Vector2(sa / 4.0, y0 / 4.0)], c)


## The terrace's balustrade all round just past the aisle (open where the stream crosses), and the near side's
## balustrade along the channel's edges down to the pool.
func _terrace() -> void:
	var piece := 3.1     # one balustrade, 0.95 m tall, is about this long
	for b in _along(BAL_O, piece, func(p: Vector3, _n: Vector3) -> bool: return absf(p.z) > CH + 1.2):
		_prop("balustrade", "Balustrades", b[0], _face(-(b[1] as Vector3)), 0.95)
	for s: float in [-1.0, 1.0]:
		var x := -Rink.HALF_W - BAL_O - piece * 0.5
		while x > POOL_END + 3.0:
			_prop("balustrade", "Balustrades", Vector3(x, 0, s * (CH + 0.25)), _face(Vector3(0, 0, -s)), 0.95)
			x -= piece
		x = Rink.HALF_W + BAL_O + piece * 0.5
		while x < ARCH_X - 3.0:
			_prop("balustrade", "Balustrades", Vector3(x, 0, s * (CH + 0.25)), _face(Vector3(0, 0, -s)), 0.95)
			x += piece


## Team banners hung down the galleries' upper tier at the bays' joins: blue on the -z half (team 0), orange on +z
## (the castle's banner.png).
func _banners(p: Pack) -> void:
	var bw := 1.5
	var bh := 4.4
	for b in _along(GAL_O - 0.12, BAY_W, func(q: Vector3, n: Vector3) -> bool: return _gallery_at(q, n) and absf(q.z) > Rink.HALF_L - Rink.CORNER_R * 0.5):
		var at: Vector3 = b[0]
		var face := -(b[1] as Vector3)
		var team := 0 if at.z < 0.0 else 1
		var right := Vector3.UP.cross(face).normalized() * (bw * 0.5)
		var top := at + Vector3(0, BAY_H - 0.35, 0)
		var bot := top - Vector3(0, bh, 0)
		var u0 := 0.5 * team
		p.quad([bot - right, bot + right, top + right, top - right], face,
				[Vector2(u0, 1), Vector2(u0 + 0.5, 1), Vector2(u0 + 0.5, 0), Vector2(u0, 0)])
		p.quad([top - right * 1.15 + face * 0.02, top + right * 1.15 + face * 0.02, top + right * 1.15 + Vector3(0, 0.1, 0) + face * 0.02,
				top - right * 1.15 + Vector3(0, 0.1, 0) + face * 0.02], face,
				[Vector2(0.25, 0.01), Vector2(0.25, 0.01), Vector2(0.25, 0.01), Vector2(0.25, 0.01)])


# --- the avenue and the woods -------------------------------------------------------------------------------------------

## The far side's avenue: the archway over the stream at its mouth, the footbridge, great trees in pairs, lantern posts
## along the paths (each with a halo).
func _avenue(glow: Pack) -> void:
	_prop("archway", "Archway", Vector3(ARCH_X, 0, 0), _face(Vector3.LEFT), 10.5)
	_prop("footbridge", "Footbridge", Vector3(BRIDGE_X, 0, 0), PI * 0.5, 2.6)
	var x := Rink.HALF_W + 20.0
	var k := 0
	while x < EDGE - 20.0:
		for s: float in [-1.0, 1.0]:
			var at := Vector3(x + _rng.randf_range(-2.0, 2.0), 0, s * _rng.randf_range(14.0, 17.0))
			_prop("great_tree", "Trees", at, _rng.randf() * TAU, _rng.randf_range(19.0, 25.0))
		x += _rng.randf_range(15.0, 19.0) + k * 1.5
		k += 1
	x = ARCH_X + 5.0
	while x < 105.0:
		for s: float in [-1.0, 1.0]:
			var at := Vector3(x, 0, s * (CH + 2.6))
			# the post's curl and lantern hang toward the path's middle: its lantern is on the model's -x side
			_prop("lantern_post", "LanternPosts", at, PI * 0.5 if s > 0.0 else -PI * 0.5, 3.4)
			_halo(glow, at + Vector3(0, 3.4 * 0.72, 0) + Vector3(0, 0, -s * 0.45), 1.6)
		x += 8.0


## Woods all round beyond the galleries (not in the avenue, not round the broadcast camera's path on the near side).
func _woods() -> void:
	var placed := 0
	var tries := 0
	var sx := Rink.HALF_W + GAL_O + BAY_D + DEEP
	var sz := Rink.HALF_L + GAL_O + BAY_D + DEEP
	while placed < 34 and tries < 2000:
		tries += 1
		var at := Vector3(_rng.randf_range(-110.0, 110.0), 0, _rng.randf_range(-120.0, 120.0))
		if absf(at.x) < sx + 8.0 and absf(at.z) < sz + 8.0:
			continue        # the arena
		if at.x > 0.0 and absf(at.z) < 24.0:
			continue        # the avenue
		if at.x < -sx and at.x > -62.0 and absf(at.z) < sz + 18.0:
			continue        # round the broadcast camera
		_prop("great_tree", "Trees", at, _rng.randf() * TAU, _rng.randf_range(20.0, 30.0))
		placed += 1


## A soft warm halo (two crossed cards) round a lantern.
func _halo(glow: Pack, at: Vector3, size: float, c := Color(1, 1, 1, 0.75)) -> void:
	for k in 2:
		var a := PI * 0.5 * k + 0.4
		var r := Vector3(cos(a), 0, sin(a)) * (size * 0.5)
		var h := Vector3(0, size * 0.5, 0)
		glow.quad([at - r - h, at + r - h, at + r + h, at - r + h], Vector3(-sin(a), 0, cos(a)),
				[Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], c)


## Halos round the galleries' hanging lanterns (the lanterns themselves are props placed in _galleries).
func _lanterns(glow: Pack) -> void:
	if not _props.has("Lanterns"):
		return
	for t: Transform3D in _props["Lanterns"][1]:
		_halo(glow, t.origin + Vector3(0, t.basis.y.length() * 0.45, 0), 1.5)


# --- the elves ----------------------------------------------------------------------------------------------------------

## Real elves at the upper balustrades, on the terrace and the near terrace, by the footbridge; painted ones on the
## rows behind, in the lower arches, on the terraces. Many hold lanterns (their halos go in `glow`).
func _elves(crowd: Pack, glow: Pack) -> void:
	var who := 0
	# upper galleries: one real elf in every other bay at the balustrade, painted ones beside and on the rows behind
	var k := 0
	for b in _along(GAL_O + 0.95, 0.9, func(p: Vector3, n: Vector3) -> bool: return _gallery_at(p, n)):
		var p: Vector3 = b[0]
		var nrm: Vector3 = b[1]
		var near_rot := false
		for c in _corners():
			if p.distance_to(c[0]) < ROT_H * 0.3 + 1.2:
				near_rot = true
		if near_rot:
			continue
		var face := -nrm
		var row1 := p + Vector3(0, UP_Y, 0)
		k += 1
		if k % 9 == 4:
			_elf(who, row1, _face(face) + _rng.randf_range(-0.3, 0.3), "lantern" if who % 2 == 0 else String(CHEERS[who % CHEERS.size()]), glow)
			who += 1
		elif k % 3 != 0:
			_sprite(crowd, row1 + Vector3(0, 0.05, 0), face, glow)
		_sprite(crowd, p + nrm * 1.4 + Vector3(0, UP_Y + 0.45, 0), face, glow)
		if k % 2 == 0:
			_sprite(crowd, p + nrm * 2.7 + Vector3(0, UP_Y + 0.9, 0), face, glow)
		if k % 3 == 1:
			_sprite(crowd, p + nrm * 0.6 + Vector3(0, 0.0, 0), face, glow)     # the lower arches
	# the terrace between the balustrade and the galleries (and the near side's): elves standing all round
	k = 0
	for b in _along(BAL_O + 1.2, 1.15, func(p: Vector3, _n: Vector3) -> bool: return absf(p.z) > CH + 1.0):
		var p: Vector3 = b[0]
		var nrm: Vector3 = b[1]
		if nrm.x > 0.99 and absf(p.z) < AVENUE:
			continue        # the avenue's lawn: nobody in front of the archway
		k += 1
		var near_side := nrm.x < -0.99
		var face := -nrm
		if k % 7 == 3 or (near_side and k % 4 == 1):
			_elf(who, p + nrm * _rng.randf_range(-0.2, 0.4), _face(face) + _rng.randf_range(-0.4, 0.4),
					"lantern" if who % 3 != 1 else String(CHEERS[who % CHEERS.size()]), glow)
			who += 1
		else:
			_sprite(crowd, p + nrm * _rng.randf_range(-0.2, 0.5), face, glow)
		if near_side or k % 2 == 0:
			_sprite(crowd, p + nrm * _rng.randf_range(1.2, 1.8), face, glow)
	# the near terrace behind, down to where the broadcast camera stands: a few more rows
	for r in 3:
		var x := -Rink.HALF_W - BAL_O - 3.6 - r * 1.4
		var z := -Rink.HALF_L + 4.0
		while z < Rink.HALF_L - 4.0:
			if absf(z) > CH + 1.3:
				_sprite(crowd, Vector3(x + _rng.randf_range(-0.3, 0.3), 0, z), Vector3.RIGHT, glow)
			z += _rng.randf_range(1.0, 1.5)
	# by the footbridge and along the avenue's paths
	for at in [Vector3(BRIDGE_X - 0.4, 0.95, 0.5), Vector3(BRIDGE_X + 6.0, 0, CH + 1.6), Vector3(ARCH_X + 4.0, 0, -CH - 1.4)]:
		_elf(who, at, _face(Vector3.LEFT) + _rng.randf_range(-0.5, 0.5), "lantern", glow)
		who += 1


## A real elf (assets/rink/elven/patrons/<kind>.glb, its own size) at `at`, turned by `yaw` (0 faces +z), playing
## `clip` looped from a random point; a lantern bearer's halo goes in `glow`.
func _elf(n: int, at: Vector3, yaw: float, clip: String, glow: Pack) -> void:
	if _real >= MAX_REAL:
		return
	var kind: String = ELVES[n % ELVES.size()]
	var path := ELV + "patrons/" + kind + ".glb"
	if not _scenes.has(kind):
		_scenes[kind] = load(path) as PackedScene if ResourceLoader.exists(path) else null
	var scene: PackedScene = _scenes[kind]
	if scene == null:
		return
	var inst := scene.instantiate() as Node3D
	if inst == null:
		return
	inst.name = "Patron"
	add_child(inst)
	_real += 1
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if g.mesh != null and g.mesh.get_surface_count() > 1:
			if _lit_mat == null:
				_lit_mat = _glowing(g.mesh.surface_get_material(1), 1.4)
			if _lit_mat != null:
				g.set_surface_override_material(1, _lit_mat)
	var ap := inst.find_children("*", "AnimationPlayer", true, false)
	if not ap.is_empty():
		var player := ap[0] as AnimationPlayer
		var cn := clip if player.has_animation(clip) else "idle"
		var anim := player.get_animation(cn)
		if anim != null:
			anim.loop_mode = Animation.LOOP_LINEAR
			player.play(cn, -1.0, _rng.randf_range(0.85, 1.15))
			player.seek(_rng.randf() * anim.length, true)
	inst.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	patrons.append(inst)
	life.add_patron(inst, clip)
	if clip == "lantern":
		# the lantern hangs out in front of the right shoulder (build_patron.py's "lantern"): the model's right is -x
		_halo(glow, at + Basis(Vector3.UP, yaw) * Vector3(-0.22, 1.5, 0.34), 0.7, Color(1, 1, 1, 0.5))


## One painted elf: a quad CROWD_W x CROWD_H (scaled a little) standing at `at`, facing `face`, a random cell of the
## sheet, sometimes mirrored; what CrowdLife's shader needs of it in UV2, a brightness in its colour. A lantern
## bearer's halo goes in `glow`.
func _sprite(crowd: Pack, at: Vector3, face: Vector3, glow: Pack) -> void:
	var f := Vector3(face.x, 0, face.z).normalized()
	var right := Vector3.UP.cross(f).normalized()
	var s := _rng.randf_range(0.92, 1.06)
	var w := right * CROWD_W * 0.5 * s
	var h := Vector3(0, CROWD_H * s, 0)
	var cell := _rng.randi() % CROWD_CELLS
	var u0 := float(cell) / CROWD_CELLS
	var u1 := float(cell + 1) / CROWD_CELLS
	var mirror := _rng.randf() < 0.5
	if mirror:
		var t := u0
		u0 = u1
		u1 = t
	var ph := CrowdLife.mark(_rng.randf(), _rng.randf(), 0)
	ph.y += CrowdLife.side_at(at.z, fmod(ph.y * 57.0, 1.0))
	var c := Color.WHITE * _rng.randf_range(0.8, 1.0)
	c.a = 1.0
	crowd.quad([at - w, at + w, at + w + h, at - w + h], f, [Vector2(u0, 0.2), Vector2(u1, 0.2), Vector2(u1, 0), Vector2(u0, 0)],
			c, [ph, ph, ph, ph])
	if cell >= CROWD_LIT:
		var across := LIT_AT.x * (-1.0 if mirror else 1.0)
		_halo(glow, at + w * across + Vector3(0, LIT_AT.y * s, 0) + f * 0.05, 0.65, Color(1, 1, 1, 0.45))


## What tools/rink/render_shot.py needs from this arena: the night sky, the fog.
func shot_env() -> Dictionary:
	return {"sky": ELV + "sky.jpg", "fog_color": FOG, "fog_density": FOG_D}
