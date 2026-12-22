class_name TavernView
extends RinkView
## The Rowdy Alehouse (#51; the owner: "Next, let's make a new arena. this is a rink in the middle of a giant tavern with
## two levels. in the background are bars, patrons, tables, etc."; of three concepts: "#3 look amazing"): the same rink
## as the castle (RinkView's ice, boards, glass and nets, every size from Rink) in the middle of a giant timber hall.
## docs/concept/tavern_3.jpg is the look; docs/rink/README.md has the plan and the pictures.
##
##   ground floor  floorboards; a clear aisle WALK wide round the boards (the player camera's room, as in the castle);
##                 then long tables with benches all round, patrons standing on the rink-side benches; serving maids
##                 with trays of tankards; the bard on a barrel at centre ice on the near (-x, broadcast) side; a bar of
##                 planks on barrels in each corner with an innkeeper behind it; barrel racks, kegs and crates against
##                 the walls; a hearth under the far gallery and one on the near wall
##   upper level   a timber gallery (MEZ_Y up) round three sides (+x and both ends: the near side stays open so the
##                 broadcast camera sees the ground floor, as in the concept) on rough posts, a rail with patrons at it,
##                 some sitting on it, painted patrons on raised rows behind
##   hall          plank walls on a stone footing, trusses with hanging iron lanterns (their glass glows), wall torches
##                 on the posts, warm smoky light; blue banners at the -z end (team 0), orange at +z (team 1)
##
## Cost: static meshes merged by material (code-built ones and each model with all its copies: one draw each);
## REAL_PATRONS animated patrons (skinned, one draw each, no shadows) near the glass and at the gallery rail, the
## rest of the crowd sprites in one mesh; a warm key light (the only shadows: boards, nets, skaters, as in the
## castle) and LIGHTS warm omni lights at the hearths and the corner bars; flames are emission.
##
## The broadcast camera stands outside the near (-x) wall, above the eaves. The hall's walls and roof are one-sided
## (they face in), so from there they vanish; the roof timbers on the near half (CUTAWAY: rafters, purlins, braces) would
## still cross its view, so with set_wall_fade(true) (the game) they are drawn only for a camera inside the hall (each
## split-screen cell decides for its own camera); the picture tools leave them out of a view from outside instead
## (tools/rink/rink_shot.gd: a camera's "hide" list). set_wall_fade(true) also lets the crowd sprites flip between
## their two frames (arms up, arms down).

const TAV := "res://assets/rink/tavern/"
const HALL_X := Rink.HALF_W + 11.0      # the side walls' inner faces
const HALL_Z := Rink.HALF_L + 11.0      # the end walls'
const MEZ_X := Rink.HALF_W + 6.5        # the gallery's edge: a rectangle round the rink
const MEZ_Z := Rink.HALF_L + 6.5
const MEZ_Y := 4.2                      # the gallery floor
const RAIL_H := 1.0
const EAVE := 10.5                      # the walls' top, the trusses' tie beams
const RIDGE := 16.0
const BAY := 6.0                        # trusses and gallery posts this far apart along z
const TABLE_O := 4.6                    # the front tables' middle, out from the boards' face
const TABLE_STEP := 6.4                 # along the outline
const STAIR_W := 1.6
const FOG := Color(0.32, 0.22, 0.15)
const FOG_D := 0.0055
const LIGHTS := 6
const LANTERN_GLOW := 1.6
const WOOD_DARK := Color(0.56, 0.41, 0.32)    # tints of assets/rink/tavern/floor.jpg
const WOOD_MID := Color(0.88, 0.69, 0.53)
const WOOD_FLOOR := Color(1.0, 0.84, 0.67)

const CROWD_KINDS := ["human_m", "human_f", "dwarf_m", "dwarf_f", "elf_m", "elf_f", "orc_m", "orc_f", "goblin_m",
		"halfling_f", "gnome_m", "tiefling_f", "tiefling_m", "dragonborn", "villager_m", "bandit", "guard", "cleric"]
const CHEERS := ["cheer", "cheer", "wave", "drink", "talk", "idle_b", "cheer"]
const CROWD_CELLS := 16                 # crowd.png: 16 patrons across, arms up on the top half, arms down below
const CROWD_W := 1.25                   # each cell is this much of the world wide ...
const CROWD_H := 2.5                    # ... and tall (tools/rink/render_crowd.py)
## The models merged into the hall (assets/rink/tavern/props), for tools/rink/rink_check.gd.
const CUTAWAY := ["NearTimber"]
const PROP_NODES := ["LongTables", "Benches", "Tables", "Chairs", "BarCounters", "Barrels", "Kegs", "Crates",
		"Fireplaces", "Mugs", "Lanterns", "BarrelRacks", "Sconces"]

const CUTAWAY_SHADER := """
shader_type spatial;
render_mode cull_back;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 hall = vec2(24.0, 41.0);
void fragment() {
	vec3 cam = CAMERA_POSITION_WORLD;
	if (abs(cam.x) > hall.x || abs(cam.z) > hall.y) {
		discard;
	}
	ALBEDO = texture(albedo_tex, UV).rgb * COLOR.rgb;
	ROUGHNESS = 0.8;
}
"""

const CROWD_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
void vertex() {
	// UV2: x the sprite's phase, y how fast it flips (both 0..1); the lower half of the sheet is the other frame
	float f = step(0.5, fract(TIME * (0.45 + UV2.y * 0.5) + UV2.x));
	UV.y += 0.5 * f;
}
void fragment() {
	vec4 c = texture(tex, UV);
	if (c.a < 0.5) {
		discard;
	}
	ALBEDO = c.rgb * COLOR.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.2;
}
"""

var patrons: Array[Node3D] = []         # the animated ones (tools count them)
var _rng := RandomNumberGenerator.new()
var _props := {}                        # model -> Array[Transform3D], merged at the end
var _scenes := {}                       # patron -> PackedScene
const MAX_REAL := 50                    # animated patrons at most: each is a skinned draw (the rink check wants 30 to 50)
var _real := 0                          # how many are up; past MAX_REAL the rest of the places stay painted crowd only
var _crowd: MeshInstance3D = null
var _leaping: Array = []                # the hearths and torches: they leap up at a goal (_flare_spots)
const LANTERN_MORE := 1.5               # the lanterns' glass and halos by this share more at a goal


func build() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_flames.clear()
	_moment_reset()
	_leaping.clear()
	patrons.clear()
	_props.clear()
	_rng.seed = 51
	_environment()
	# The light pool on the ice (RinkView._pool): neutral shade at the boards, so the ice stays ice in the brown hall, with
	# lantern light by every other gallery lantern (and across from it), the hearths' bays among them.
	_pool_edge = Color(0.4, 0.38, 0.43)
	_pool_warm = Color(0.6, 0.33, 0.1)
	_pool_r = 2.8
	_pool_fires.clear()
	for sx: float in [-1.0, 1.0]:
		for z: float in [-24.0, -12.0, 0.0, 12.0, 24.0]:
			_pool_fires.append(Vector3(sx * (Rink.HALF_W + 2.4), 0, z))
	_ice()
	_boards()
	_glass()
	for team in 2:
		_net(Rink.own_goal(team))
	var wood := Pack.new()
	var near := Pack.new()
	var stone := Pack.new()
	var iron := Pack.new()
	var fires := Pack.new()
	var banners := Pack.new()
	var crowd := Pack.new()
	_floor()
	_walls(wood, stone)
	_roof(wood, near)
	_gallery(wood)
	_stairs(wood)
	_banners(banners)
	_ground(wood, iron, fires, crowd)
	_corners(fires)
	_walls_stock()
	_lanterns(iron, near)
	_torches(fires)
	_halos()
	_gallery_crowd(crowd)
	_hearths(stone, fires)
	_emit(wood, "wood", "Timber")
	_emit(near, "wood", "NearTimber")
	_emit(stone, "stone", "Stonework")
	_emit(iron, "iron", "Ironwork")
	_emit(banners, "banner", "Banners")
	_flames.append(_emit(fires, "flame", "Fires"))
	_crowd = _emit(crowd, "tcrowd", "Crowd")
	for model in _props:
		var xf: Array[Transform3D] = []
		xf.assign(_props[model][1])
		_merge_model(TAV + "props/" + String(_props[model][0]) + ".glb", xf, model, false)
	var lm := get_node_or_null("Lanterns") as MeshInstance3D
	if lm != null and lm.mesh.get_surface_count() > 0 and _lantern_glow(lm) != null:
		lm.mesh.surface_set_material(0, _lantern_glow(lm))     # (on the mesh, so the picture tools' export has it)


# --- materials --------------------------------------------------------------------------------------------------------

func _tav_tex(file: String) -> Texture2D:
	var key := "tav/" + file
	if _texs.has(key):
		return _texs[key]
	var path := TAV + file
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
	match key:
		"tglow":        # the lanterns' and torches' halos (#472): additive, unshaded, the elven lanterns' picture
			var g := StandardMaterial3D.new()
			g.albedo_texture = load("res://assets/rink/elven/glow.png") as Texture2D
			g.vertex_color_use_as_albedo = true
			g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			g.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			g.cull_mode = BaseMaterial3D.CULL_DISABLED
			_mats[key] = g
			return g
		"wood", "floor", "tcrowd":
			var m := StandardMaterial3D.new()
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			m.vertex_color_use_as_albedo = true
			match key:
				"wood":     # floorboards (tools/rink/make_rink_textures.py), tinted per piece
					m.albedo_texture = _tav_tex("floor.jpg")
					m.roughness = 0.8
				"floor":
					m.albedo_texture = _tav_tex("floor.jpg")
					m.roughness = 0.75
				"tcrowd":
					m.albedo_texture = _tav_tex("crowd.png")
					m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					m.alpha_scissor_threshold = 0.5
					m.cull_mode = BaseMaterial3D.CULL_DISABLED
					m.roughness = 1.0
					m.metallic_specular = 0.2
			_mats[key] = m
			return m
	return super._mat(key)


## The lanterns' own material with its glass lit: the texture shines through as emission (the iron is dark, so it
## barely does; the amber panes glow).
func _lantern_glow(mi: MeshInstance3D) -> Material:
	var src := mi.mesh.surface_get_material(0) as StandardMaterial3D
	if src == null:
		return null
	var m := src.duplicate() as StandardMaterial3D
	m.emission_enabled = true
	m.emission_texture = src.albedo_texture
	m.emission = Color(1.0, 0.62, 0.3)
	m.emission_energy_multiplier = LANTERN_GLOW
	return m


func ward_look() -> String:
	return "tavern"


## A goal's moment (#485): the hearths and torches leap up, the lanterns flare.
func moment(_team: int, level: float, t: float) -> void:
	_lamps_up(level)
	_flare_up(level, t)
	var k := 1.0 + LANTERN_MORE * level * (0.9 + 0.1 * sin(t * 12.0))
	_mat("tglow").albedo_color = Color(k, k, k)
	var lm := get_node_or_null("Lanterns") as MeshInstance3D
	if lm != null and lm.mesh.get_surface_count() > 0:
		var glass := lm.mesh.surface_get_material(0) as StandardMaterial3D
		if glass != null and glass.emission_enabled:
			glass.emission_energy_multiplier = LANTERN_GLOW * k


func _flare_spots() -> Array:
	return _leaping


func set_wall_fade(on: bool) -> void:
	super.set_wall_fade(on)
	var nt := get_node_or_null("NearTimber") as MeshInstance3D
	if nt != null:
		if on and not _mats.has("cutaway"):
			var sh := Shader.new()
			sh.code = CUTAWAY_SHADER
			var m := ShaderMaterial.new()
			m.shader = sh
			m.set_shader_parameter("albedo_tex", _tav_tex("floor.jpg"))
			m.set_shader_parameter("hall", Vector2(HALL_X, HALL_Z))
			_mats["cutaway"] = m
		nt.material_override = _mats["cutaway"] if on else null
	if _crowd == null:
		return
	if not on:
		_crowd.material_override = null
		return
	if not _mats.has("tcrowd_live"):
		var sh := Shader.new()
		sh.code = CROWD_SHADER
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("tex", _tav_tex("crowd.png"))
		_mats["tcrowd_live"] = m
	_crowd.material_override = _mats["tcrowd_live"]


# --- light --------------------------------------------------------------------------------------------------------------

func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.035, 0.03)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.45, 0.38)
	env.ambient_light_energy = 0.6
	env.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = FILMIC_WHITE
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = FOG
	env.fog_density = FOG_D
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.4      # over the lit ice (RinkView)
	env_node = WorldEnvironment.new()
	env_node.name = "Environment"
	env_node.environment = env
	add_child(env_node)
	# The key: high and warm, steep (light from the lanterns over the ice); the only shadows (boards, nets, skaters).
	var key := DirectionalLight3D.new()
	key.name = "Sun"
	key.rotation_degrees = Vector3(-70, -150, 0)
	key.light_energy = 1.5
	key.light_color = Color(1.0, 0.91, 0.77)      # (0.86, 0.68 until #472 turned the ice yellow)
	key.shadow_enabled = true
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	key.directional_shadow_max_distance = 70.0
	add_child(key)
	skater_fill(self, Color(1.0, 0.86, 0.66), Color(1.0, 0.95, 0.9))      # #327: the lanterns' warmth on the skaters, only them
	SkaterLight.sky(Color(1.0, 0.8, 0.55))
	# Warm pools: the two hearths and the four corner bars (no shadows).
	var spots := [[Vector3(HALL_X - 2.0, 1.6, 0.0), 5.8, 14.0], [Vector3(-HALL_X + 2.0, 1.6, 0.0), 5.8, 14.0]]
	for b in _bar_spots():
		spots.append([(b[0] as Vector3) + Vector3(0, 3.2, 0), 4.8, 15.0])
	for s in spots:
		var l := OmniLight3D.new()
		l.name = "HallLight"
		l.position = s[0]
		l.light_energy = s[1]
		l.omni_range = s[2]
		l.omni_attenuation = 1.3
		l.light_color = Color(1.0, 0.58, 0.28)
		l.shadow_enabled = false
		add_child(l)


# --- the building ------------------------------------------------------------------------------------------------------

## Floorboards under the whole hall, a hair under the ice (the ice and the boards cover the middle).
func _floor() -> void:
	var p := Pack.new()
	var c := Color(0.92, 0.86, 0.8)
	var q := [Vector3(-HALL_X, -0.01, -HALL_Z), Vector3(HALL_X, -0.01, -HALL_Z), Vector3(HALL_X, -0.01, HALL_Z),
			Vector3(-HALL_X, -0.01, HALL_Z)]
	var t := []
	for v: Vector3 in q:
		t.append(Vector2(v.x, v.z) / 4.0)
	p.quad(q, Vector3.UP, t, c)
	_emit(p, "floor", "Floor")


## One-sided wall quads (they face into the hall): planks over a stone footing, timber posts and plates.
func _walls(wood: Pack, stone: Pack) -> void:
	var foot := 1.4
	# [from, to, inward normal]
	var walls := [[Vector3(HALL_X, 0, -HALL_Z), Vector3(HALL_X, 0, HALL_Z), Vector3.LEFT],
			[Vector3(-HALL_X, 0, HALL_Z), Vector3(-HALL_X, 0, -HALL_Z), Vector3.RIGHT],
			[Vector3(HALL_X, 0, HALL_Z), Vector3(-HALL_X, 0, HALL_Z), Vector3.FORWARD],
			[Vector3(-HALL_X, 0, -HALL_Z), Vector3(HALL_X, 0, -HALL_Z), Vector3.BACK]]
	for w in walls:
		var a: Vector3 = w[0]
		var b: Vector3 = w[1]
		var n: Vector3 = w[2]
		var ln := a.distance_to(b)
		var dir := (b - a) / ln
		stone.quad([a, b, b + Vector3(0, foot, 0), a + Vector3(0, foot, 0)], n,
				[Vector2(0, foot / 4.0), Vector2(ln / 4.0, foot / 4.0), Vector2(ln / 4.0, 0), Vector2(0, 0)], Color(0.62, 0.55, 0.5))
		var y0 := Vector3(0, foot, 0)
		var y1 := Vector3(0, EAVE, 0)
		wood.quad([a + y0, b + y0, b + y1, a + y1], n,
				[Vector2(0, (EAVE - foot) / 4.0), Vector2(ln / 4.0, (EAVE - foot) / 4.0), Vector2(ln / 4.0, 0), Vector2(0, 0)], WOOD_MID)
		# timber posts every BAY and plates at the gallery floor and the top (flat strips just in front)
		var k := int(round(ln / BAY))
		for j in k + 1:
			var at := a + dir * (ln * j / k) + n * 0.04
			var side := dir * 0.22
			wood.quad([at - side + y0, at + side + y0, at + side + y1, at - side + y1], n,
					[Vector2(0, 2), Vector2(0.1, 2), Vector2(0.1, 0), Vector2(0, 0)], WOOD_DARK)
		for h: float in [MEZ_Y - 0.35, EAVE - 0.45]:
			var lo := Vector3(0, h, 0)
			var hi := Vector3(0, h + 0.4, 0)
			wood.quad([a + n * 0.05 + lo, b + n * 0.05 + lo, b + n * 0.05 + hi, a + n * 0.05 + hi], n,
					[Vector2(0, 0.4), Vector2(ln / 4.0, 0.4), Vector2(ln / 4.0, 0), Vector2(0, 0)], WOOD_DARK)


## The roof: two slopes of planks (facing down), the gables, trusses every BAY (a tie beam at the eaves, a king post,
## rafters, struts), purlins and a ridge beam. Everything of the frame on the near (-x) half goes into `near` (the
## CUTAWAY mesh: see the top), so from outside the hall the far half-trusses stand on their king posts.
func _roof(wood: Pack, near: Pack) -> void:
	for sx: float in [-1.0, 1.0]:
		var a := Vector3(sx * HALL_X, EAVE, -HALL_Z)
		var b := Vector3(sx * HALL_X, EAVE, HALL_Z)
		var c := Vector3(0, RIDGE, HALL_Z)
		var d := Vector3(0, RIDGE, -HALL_Z)
		var nrm := Vector3(-sx * (RIDGE - EAVE), -HALL_X, 0).normalized()
		wood.quad([a, b, c, d], nrm, [Vector2(0, 0), Vector2(HALL_Z * 2 / 4.0, 0), Vector2(HALL_Z * 2 / 4.0, 6), Vector2(0, 6)],
				WOOD_DARK.darkened(0.25))
	for sz: float in [-1.0, 1.0]:
		var z := sz * HALL_Z
		wood.quad([Vector3(-HALL_X, EAVE, z), Vector3(HALL_X, EAVE, z), Vector3(0, RIDGE, z), Vector3(0, RIDGE, z)],
				Vector3(0, 0, -sz), [Vector2(0, 1), Vector2(12, 1), Vector2(6, 0), Vector2(6, 0)], WOOD_MID.darkened(0.15))
	var n := int(round(HALL_Z * 2.0 / BAY))
	for j in n + 1:
		var z := -HALL_Z + HALL_Z * 2.0 * j / n
		if absf(z) > HALL_Z - 0.5:
			continue
		_beam(wood, Vector3(0, EAVE + 0.2, z), Vector3(0, RIDGE, z), 0.3, 0.3, WOOD_DARK)
		for sx: float in [-1.0, 1.0]:
			var p: Pack = near if sx < 0.0 else wood
			_beam(p, Vector3(sx * HALL_X, EAVE + 0.2, z), Vector3(0, EAVE + 0.2 + _rng.randf_range(-0.04, 0.04), z), 0.32, 0.42, WOOD_DARK)
			_beam(p, Vector3(sx * HALL_X, EAVE + 0.3, z), Vector3(0, RIDGE + 0.1, z), 0.26, 0.34, WOOD_DARK)
			_beam(p, Vector3(0, EAVE + 1.0, z), Vector3(sx * HALL_X * 0.5, EAVE + (RIDGE - EAVE) * 0.5, z), 0.2, 0.2, WOOD_DARK)
			# a brace in two pieces from the wall post up under the tie beam's end
			var w := Vector3(sx * HALL_X, 0, z)
			_beam(p, w + Vector3(-sx * 0.15, EAVE - 2.6, 0), w + Vector3(-sx * 0.9, EAVE - 0.9, 0), 0.18, 0.22, WOOD_DARK)
			_beam(p, w + Vector3(-sx * 0.9, EAVE - 0.9, 0), w + Vector3(-sx * 2.2, EAVE + 0.05, 0), 0.18, 0.22, WOOD_DARK)
	for f: float in [0.0, 0.33, 0.66]:
		for sx: float in [-1.0, 1.0]:
			var x := sx * HALL_X * (1.0 - f)
			var y := EAVE + (RIDGE - EAVE) * f - 0.25
			_beam(near if sx < 0.0 else wood, Vector3(x, y, -HALL_Z), Vector3(x, y, HALL_Z), 0.22, 0.24, WOOD_DARK.darkened(0.1))
	_beam(wood, Vector3(0, RIDGE - 0.25, -HALL_Z), Vector3(0, RIDGE - 0.25, HALL_Z), 0.26, 0.3, WOOD_DARK.darkened(0.1))


## A square timber from a to b (w across, h deep), its faces box-mapped.
func _beam(p: Pack, a: Vector3, b: Vector3, w: float, h: float, c: Color) -> void:
	var d := b - a
	var ln := d.length()
	if ln < 1e-4:
		return
	var y := d / ln
	var up := Vector3.UP if absf(y.y) < 0.95 else Vector3.BACK
	var x := up.cross(y).normalized()
	var z := y.cross(x).normalized()
	var basis := Basis(x, y, z)
	p.box((a + b) * 0.5, Vector3(w, ln, h), basis, c, 0.25, true)


## The gallery round three sides (+x and both ends): floor planks (a little uneven), the underside and its joists,
## the edge beam, rough posts down to the ground, the rail (posts every 2 m, a top rail and a middle one).
func _gallery(wood: Pack) -> void:
	# floor: the +x side and the two ends, in 3 m strips at slightly different heights
	var areas := [[Vector2(MEZ_X, -MEZ_Z), Vector2(HALL_X, MEZ_Z)], [Vector2(-HALL_X, MEZ_Z), Vector2(HALL_X, HALL_Z)],
			[Vector2(-HALL_X, -HALL_Z), Vector2(HALL_X, -MEZ_Z)]]
	for ar in areas:
		var lo: Vector2 = ar[0]
		var hi: Vector2 = ar[1]
		var long_z := (hi.y - lo.y) > (hi.x - lo.x)
		var span := (hi.y - lo.y) if long_z else (hi.x - lo.x)
		var k := int(ceil(span / 3.0))
		for j in k:
			var t0 := float(j) / k
			var t1 := float(j + 1) / k
			var y := MEZ_Y + _rng.randf_range(-0.03, 0.03)
			var p0: Vector3
			var p1: Vector3
			var p2: Vector3
			var p3: Vector3
			if long_z:
				var z0 := lerpf(lo.y, hi.y, t0)
				var z1 := lerpf(lo.y, hi.y, t1)
				p0 = Vector3(lo.x, y, z0)
				p1 = Vector3(hi.x, y, z0)
				p2 = Vector3(hi.x, y, z1)
				p3 = Vector3(lo.x, y, z1)
			else:
				var x0 := lerpf(lo.x, hi.x, t0)
				var x1 := lerpf(lo.x, hi.x, t1)
				p0 = Vector3(x0, y, lo.y)
				p1 = Vector3(x1, y, lo.y)
				p2 = Vector3(x1, y, hi.y)
				p3 = Vector3(x0, y, hi.y)
			var uv := []
			for q: Vector3 in [p0, p1, p2, p3]:
				uv.append(Vector2(q.z if not long_z else q.x, q.x if not long_z else q.z) / 4.0)
			wood.quad([p0, p1, p2, p3], Vector3.UP, uv, WOOD_FLOOR)
			var dn := Vector3(0, -0.3, 0)
			wood.quad([p0 + dn, p1 + dn, p2 + dn, p3 + dn], Vector3.DOWN, uv, WOOD_DARK.darkened(0.2))
	# two raised steps behind the front walk, for the rows behind (painted patrons stand on them)
	for seg in _gallery_edge():
		var a: Vector3 = seg[0]
		var b: Vector3 = seg[1]
		var dir := (b - a).normalized()
		var face := Vector3(-dir.z, 0, dir.x)
		if face.dot(-a) < 0.0:
			face = -face
		var long_z := absf(dir.z) > 0.5
		var span := HALL_Z * 2.0 if long_z else HALL_X * 2.0
		var mid := Vector3(a.x, 0, 0) if long_z else Vector3(0, 0, a.z)
		var depth := (HALL_X - MEZ_X) if long_z else (HALL_Z - MEZ_Z)
		var basis := Basis(-face, Vector3.UP, (-face).cross(Vector3.UP))
		for st in [[1.0, 0.45], [2.1, 0.9]]:
			var d0: float = st[0]
			var hh: float = st[1]
			var c := mid - face * (d0 + (depth - d0) * 0.5) + Vector3(0, MEZ_Y + hh * 0.5, 0)
			wood.box(c, Vector3(depth - d0, hh, span), basis, WOOD_FLOOR.darkened(0.1), 0.25, false)
	# the edge: a beam along it, rough posts under it, the rail on it
	var edge := _gallery_edge()
	for seg in edge:
		var a: Vector3 = seg[0]
		var b: Vector3 = seg[1]
		var ln := a.distance_to(b)
		var dir := (b - a) / ln
		_beam(wood, a + Vector3(0, MEZ_Y - 0.25, 0), b + Vector3(0, MEZ_Y - 0.25, 0), 0.36, 0.5, WOOD_DARK)
		var posts := int(round(ln / BAY))
		for j in posts + 1:
			var at := a + dir * (ln * j / posts)
			if absf(at.x) > HALL_X - 0.3 or absf(at.z) > HALL_Z - 0.3:
				continue
			var lean := Vector3(_rng.randf_range(-0.06, 0.06), 0, _rng.randf_range(-0.06, 0.06))
			_beam(wood, at, at + Vector3(0, MEZ_Y - 0.2, 0) + lean, 0.36, 0.36, WOOD_DARK)
			# a brace each way under the beam
			for s: float in [-1.0, 1.0]:
				var foot := at + Vector3(0, MEZ_Y - 1.3, 0)
				var head := at + dir * s * 1.0 + Vector3(0, MEZ_Y - 0.4, 0)
				if absf(head.x) < HALL_X - 0.2 and absf(head.z) < HALL_Z - 0.2:
					_beam(wood, foot, head, 0.16, 0.16, WOOD_DARK)
		# the rail (open where the stairs come up by the near wall)
		var ra := a
		var rb := b
		for q in 2:
			var e: Vector3 = ra if q == 0 else rb
			if e.x < -HALL_X + 0.5:
				e.x = -HALL_X + STAIR_W + 0.1
			if q == 0:
				ra = e
			else:
				rb = e
		var rl := ra.distance_to(rb)
		var rails := int(round(rl / 2.0))
		for j in rails + 1:
			var at := ra + (rb - ra) * (float(j) / rails) + Vector3(0, MEZ_Y, 0)
			var tilt := Vector3(_rng.randf_range(-0.04, 0.04), 0, _rng.randf_range(-0.04, 0.04))
			_beam(wood, at, at + Vector3(0, RAIL_H + _rng.randf_range(-0.03, 0.03), 0) + tilt, 0.13, 0.13, WOOD_DARK)
		var sag := Vector3(0, _rng.randf_range(-0.03, 0.02), 0)
		_beam(wood, ra + Vector3(0, MEZ_Y + RAIL_H, 0), rb + Vector3(0, MEZ_Y + RAIL_H, 0) + sag, 0.18, 0.12, WOOD_DARK.lightened(0.1))
		_beam(wood, ra + Vector3(0, MEZ_Y + RAIL_H * 0.5, 0), rb + Vector3(0, MEZ_Y + RAIL_H * 0.5, 0), 0.08, 0.1, WOOD_DARK)


## The gallery's edge as straight runs [a, b] on the ground (y = 0): along the -z end, down the +x side, the +z end.
func _gallery_edge() -> Array:
	return [[Vector3(-HALL_X, 0, -MEZ_Z), Vector3(MEZ_X, 0, -MEZ_Z)], [Vector3(MEZ_X, 0, -MEZ_Z), Vector3(MEZ_X, 0, MEZ_Z)],
			[Vector3(MEZ_X, 0, MEZ_Z), Vector3(-HALL_X, 0, MEZ_Z)]]


## Stairs up to the end galleries along the near (-x) wall: steps on two stringers, a hand rail.
func _stairs(wood: Pack) -> void:
	var steps := 21
	var rise := MEZ_Y / steps
	var run := 0.3
	for sz: float in [-1.0, 1.0]:
		var top_z := sz * MEZ_Z
		var x0 := -HALL_X + 0.05
		var x1 := x0 + STAIR_W
		for i in steps:
			var z := top_z - sz * run * (steps - i - 0.5)
			var y := rise * (i + 1)
			wood.box(Vector3((x0 + x1) * 0.5, y - 0.04, z), Vector3(STAIR_W, 0.08, run + 0.04), Basis.IDENTITY, WOOD_MID, 0.25, true)
		var foot := Vector3(0, 0, top_z - sz * run * steps)
		for x: float in [x0 + 0.05, x1 - 0.05]:
			_beam(wood, Vector3(x, 0.1, foot.z), Vector3(x, MEZ_Y - 0.1, top_z), 0.08, 0.3, WOOD_DARK)
		_beam(wood, Vector3(x1, 1.0, foot.z), Vector3(x1, MEZ_Y + 1.0, top_z), 0.08, 0.08, WOOD_DARK)
		_beam(wood, Vector3(x1, 0.0, foot.z), Vector3(x1, 1.0, foot.z), 0.12, 0.12, WOOD_DARK)


## Team banners: big ones on the end walls over the galleries and along the side walls near each end, smaller ones
## hung over the end galleries' rails. Blue on the -z half (team 0), orange on +z (castle's banner.png).
func _banners(p: Pack) -> void:
	var spots := []    # [bottom middle, facing, width, height]
	for sz: float in [-1.0, 1.0]:
		for x: float in [-17.0, -8.5, 0.0, 8.5, 17.0]:
			spots.append([Vector3(x, EAVE - 0.6 - 4.2, sz * (HALL_Z - 0.08)), Vector3(0, 0, -sz), 2.6, 4.2])
		for x: float in [-14.0, -4.5, 4.5, 14.0]:
			spots.append([Vector3(x, MEZ_Y + RAIL_H - 2.3, sz * (MEZ_Z - 0.2)), Vector3(0, 0, -sz), 1.5, 2.3])
		for z: float in [24.0, 30.0]:
			spots.append([Vector3(HALL_X - 0.08, EAVE - 0.6 - 3.6, sz * z), Vector3.LEFT, 2.2, 3.6])
		# the near wall's stay low, between the barrel racks: out of the broadcast camera's view (it looks over them)
		for z: float in [12.0, 20.0]:
			spots.append([Vector3(-HALL_X + 0.08, 4.4, sz * z), Vector3.RIGHT, 2.3, 3.4])
	for sp in spots:
		var at: Vector3 = sp[0]
		var face: Vector3 = sp[1]
		var w: float = sp[2]
		var h: float = sp[3]
		var team := 0 if at.z < 0.0 else 1
		var right := Vector3.UP.cross(face).normalized() * (w * 0.5)
		var u0 := 0.5 * team
		var top := at + Vector3(0, h, 0)
		p.quad([at - right, at + right, top + right, top - right], face,
				[Vector2(u0, 1), Vector2(u0 + 0.5, 1), Vector2(u0 + 0.5, 0), Vector2(u0, 0)])
		p.quad([top - right * 1.1 + face * 0.02, top + right * 1.1 + face * 0.02, top + right * 1.1 + Vector3(0, 0.12, 0) + face * 0.02,
				top - right * 1.1 + Vector3(0, 0.12, 0) + face * 0.02], face,
				[Vector2(0.25, 0.01), Vector2(0.25, 0.01), Vector2(0.25, 0.01), Vector2(0.25, 0.01)])


# --- what stands on the ground floor ------------------------------------------------------------------------------------

func _prop(model: String, node: String, at: Vector3, yaw: float, height: float, stretch := Vector3.ONE) -> void:
	if not _props.has(node):
		_props[node] = [model, []]
	var b := Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(height * stretch.x, height, height * stretch.z))
	(_props[node][1] as Array).append(Transform3D(b, at))


## The front tables all round (a bench each side; patrons stand on the rink-side bench, a few real ones, painted
## ones on the others), the maids between them, the bard on his barrel at centre ice on the near side, candles.
func _ground(wood: Pack, iron: Pack, fires: Pack, crowd: Pack) -> void:
	var ring := outline(TABLE_O, 0.25, 64)
	var total: float = ring[ring.size() - 1][2]
	var count := int(total / TABLE_STEP)
	var j := 0
	var who := 0
	for m in count:
		var want := (m + 0.5) * total / count
		while j < ring.size() - 2 and float(ring[j + 1][2]) < want:
			j += 1
		var p: Vector3 = ring[j][0]
		var nrm: Vector3 = ring[j][1]
		if p.x < -Rink.HALF_W and absf(p.z) < 3.0:
			continue    # the bard's place
		var yaw := atan2(nrm.x, nrm.z)          # the model's +z (its front) faces out; its length runs along the boards
		var along := Vector3(nrm.z, 0, -nrm.x)
		_prop("long_table", "LongTables", p, yaw, 0.82, Vector3(1.75, 1, 1.05))
		_prop("bench", "Benches", p - nrm * 0.85, yaw, 0.45, Vector3(1.9, 1, 1.2))
		_prop("bench", "Benches", p + nrm * 0.85, yaw, 0.45, Vector3(1.9, 1, 1.2))
		for k in 2:
			_prop("mug", "Mugs", p + along * _rng.randf_range(-1.0, 1.0) + nrm * _rng.randf_range(-0.2, 0.2) + Vector3(0, 0.82, 0),
					_rng.randf() * TAU, 0.16)
		_candle(fires, p + along * _rng.randf_range(-0.6, 0.6) + Vector3(0, 0.82, 0))
		# on the rink-side bench: every third table two real patrons, the others three painted ones
		var face := atan2(-nrm.x, -nrm.z)
		var bench := p - nrm * 0.85 + Vector3(0, 0.45, 0)
		if m % 3 == 0:
			for s: float in [-0.55, 0.55]:
				_patron(String(CROWD_KINDS[who % CROWD_KINDS.size()]), bench + along * (s + _rng.randf_range(-0.15, 0.15)),
						face + _rng.randf_range(-0.3, 0.3), String(CHEERS[_rng.randi() % CHEERS.size()]))
				who += 3
		else:
			for s: float in [-0.9, 0.0, 0.9]:
				_sprite(crowd, bench + along * (s + _rng.randf_range(-0.12, 0.12)), -nrm)
		# a maid with a tray at every fifth table's end
		if m % 5 == 2:
			var at := p + along * 1.9 - nrm * 0.9
			_patron("maid" if m % 10 == 2 else "maid_b", at, face + _rng.randf_range(-0.6, 0.6), "tray")
	# the bard: centre ice, near side, on a barrel
	var spot := Vector3(-Rink.HALF_W - WALK - 0.5, 0, 0.0)     # the barrel clear of the aisle
	_barrel(wood, iron, spot, 0.42, 0.95)
	_patron("bard", spot + Vector3(0, 0.95, 0), PI * 0.5, "lute")


## A barrel stood on end (the bard's): staves and two iron hoops.
func _barrel(wood: Pack, iron: Pack, at: Vector3, r: float, h: float) -> void:
	wood.tube(at, at + Vector3(0, h, 0), r, 14, WOOD_MID)
	for f: float in [0.18, 0.82]:
		iron.tube(at + Vector3(0, h * f - 0.04, 0), at + Vector3(0, h * f + 0.04, 0), r + 0.015, 14, IRON, false)


func _candle(fires: Pack, at: Vector3) -> void:
	for k in 2:
		var a := PI * 0.5 * k + 0.3
		var r := Vector3(cos(a), 0, sin(a)) * 0.07
		var h := Vector3(0, 0.2, 0)
		fires.quad([at - r, at + r, at + r + h, at - r + h], Vector3(-sin(a), 0, cos(a)),
				[Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])


## The corner bars: [where, out from the rink's corner (flat, unit)].
func _bar_spots() -> Array:
	var out := []
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var c := Vector3(sx * (Rink.HALF_W - Rink.CORNER_R), 0, sz * (Rink.HALF_L - Rink.CORNER_R))
			var d := Vector3(sx, 0, sz).normalized()
			out.append([c + d * (Rink.CORNER_R + 8.8), d])
	return out


## The four corner bars (the counter, kegs and barrels beside it, crates behind, a barkeep behind it).
func _corners(_fires: Pack) -> void:
	var k := 0
	for b in _bar_spots():
		var at: Vector3 = b[0]
		var d: Vector3 = b[1]
		var yaw := atan2(-d.x, -d.z)                # the counter's front toward the rink's corner
		var side := Vector3(-d.z, 0, d.x)
		_prop("bar_counter", "BarCounters", at, yaw, 1.15, Vector3(1.9, 1, 1.0))
		_prop("keg", "Kegs", at + side * 2.4 + d * 0.3, yaw + PI * 0.5, 0.95)
		_prop("barrels", "Barrels", at - side * 2.5 + d * 0.4, yaw, 0.9)
		_prop("crates", "Crates", at + d * 2.0 + side * 1.6, yaw + 0.4, 1.2)
		_patron("innkeeper" if k % 2 == 0 else "villager_m", at + d * 0.9, yaw, "interact")
		k += 1


## Barrel racks stacked high against the walls, round tables with chairs under the galleries, kegs and crates.
func _walls_stock() -> void:
	# the +x wall (under the gallery): racks either side of the hearth and along, round tables between
	for z: float in [-31.0, -19.0, -7.0, 7.0, 19.0, 31.0]:
		_prop("barrel_rack", "BarrelRacks", Vector3(HALL_X - 0.55, 0, z), -PI * 0.5, 3.4, Vector3(1.0, 1, 1.0))
	for z: float in [-25.0, -13.0, 13.0, 25.0]:
		_round_table(Vector3(MEZ_X + 2.2, 0, z))
	# the ends (under the galleries): racks on the end walls, round tables
	for sz: float in [-1.0, 1.0]:
		for x: float in [-12.0, -4.0, 4.0, 12.0]:
			_prop("barrel_rack", "BarrelRacks", Vector3(x, 0, sz * (HALL_Z - 0.55)), PI if sz > 0 else 0.0, 3.4)
		for x: float in [-8.0, 0.0, 8.0]:
			_round_table(Vector3(x, 0, sz * (MEZ_Z + 2.0)))
	# the near (-x) wall, open to the roof: racks stacked high, crates and kegs
	for z: float in [-24.0, -16.0, -8.0, 8.0, 16.0, 24.0]:
		_prop("barrel_rack", "BarrelRacks", Vector3(-HALL_X + 0.55, 0, z), PI * 0.5, 4.6)
		_prop("crates", "Crates", Vector3(-HALL_X + 1.0, 0, z + 3.6), _rng.randf() * TAU, 1.3)
	for z: float in [-20.0, -12.0, 12.0, 20.0]:
		_round_table(Vector3(-HALL_X + 4.2, 0, z))


func _round_table(at: Vector3) -> void:
	_prop("table", "Tables", at, _rng.randf() * TAU, 0.8, Vector3(1.4, 1, 1.4))
	for k in 3:
		var a := TAU * k / 3.0 + _rng.randf_range(-0.3, 0.3)
		var d := Vector3(cos(a), 0, sin(a))
		_prop("chair", "Chairs", at + d * 1.05, atan2(-d.x, -d.z), 1.0)     # the chair's front is its +z
	_prop("mug", "Mugs", at + Vector3(0.2, 0.8, -0.1), _rng.randf() * TAU, 0.16)


## Iron lanterns on chains from the tie beams: over the near wall's floor, over the far half of the ice, over the
## far tables and the far gallery (the broadcast camera, outside the near wall, sees the rink past them).
func _lanterns(iron: Pack, near: Pack) -> void:
	var n := int(round(HALL_Z * 2.0 / BAY))
	for j in n + 1:
		var z := -HALL_Z + HALL_Z * 2.0 * j / n
		if absf(z) > HALL_Z - 0.5:
			continue
		for x: float in [-HALL_X + 1.6, 4.0, 17.0, MEZ_X + 2.6]:
			var hang := _rng.randf_range(6.6, 8.0) if x > 0.0 else _rng.randf_range(6.2, 7.0)
			if x == 4.0:
				hang = _rng.randf_range(7.8, 8.6)
			var at := Vector3(x + _rng.randf_range(-0.3, 0.3), hang, z + _rng.randf_range(-0.4, 0.4))
			_prop("lantern", "Lanterns", at, _rng.randf() * TAU, 0.95)
			# the chain up to the tie beam (on the near half it goes with the beam: CUTAWAY)
			(near if at.x < 0.0 else iron).tube(at + Vector3(0, 0.9, 0), Vector3(at.x, EAVE, at.z), 0.018, 5, IRON, false)


## A soft amber halo round every lantern and torch: two crossed cards each, one draw for them all.
func _halos() -> void:
	var glow := Pack.new()
	for lamp in [["Lanterns", 0.45, 1.0, 0.6], ["Sconces", 1.0, 1.1, 0.45]]:      # node, how far up it, metres across, how strong
		if not _props.has(lamp[0]):
			continue
		for t: Transform3D in _props[lamp[0]][1]:
			var at := t.origin + Vector3(0, t.basis.y.length() * float(lamp[1]), 0)
			for k in 2:
				var a := PI * 0.5 * k + 0.4
				var r := Vector3(cos(a), 0, sin(a)) * float(lamp[2]) * 0.5
				var h := Vector3(0, float(lamp[2]) * 0.5, 0)
				glow.quad([at - r - h, at + r - h, at + r + h, at - r + h], Vector3(-sin(a), 0, cos(a)),
						[Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], Color(1.0, 0.62, 0.3, float(lamp[3])))
	_emit(glow, "tglow", "Halos")


## Wall torches on the gallery posts (facing the rink) and along the near wall, each with a flame.
func _torches(fires: Pack) -> void:
	var spots := []    # [where the bracket meets the post, facing]
	for seg in _gallery_edge():
		var a: Vector3 = seg[0]
		var b: Vector3 = seg[1]
		var ln := a.distance_to(b)
		var dir := (b - a) / ln
		var face := Vector3(-dir.z, 0, dir.x)     # toward the rink (the edge runs round it clockwise from above)
		if face.dot(-a) < 0.0:
			face = -face
		var posts := int(round(ln / BAY))
		for j in range(1, posts, 2):
			spots.append([a + dir * (ln * j / posts) + face * 0.2 + Vector3(0, 2.5, 0), face])
	for z: float in [-28.0, -4.0, 4.0, 28.0]:
		spots.append([Vector3(-HALL_X + 0.05, 2.6, z), Vector3.RIGHT])
	var h := 0.75
	for s in spots:
		var at: Vector3 = s[0]
		var face: Vector3 = s[1]
		# the model's back plate is at its -z (0.33 of its height behind its middle), the torch head leans to +z
		var mid := at + face * (0.31 * h)
		_prop("sconce", "Sconces", mid, atan2(face.x, face.z), h)
		var top := mid + face * (0.22 * h) + Vector3(0, 0.9 * h, 0)
		_leaping.append([top, 1.1, 0.7])
		for k in 2:
			var a := PI * 0.5 * k + 0.4
			var r := Vector3(cos(a), 0, sin(a)) * 0.2
			var up := Vector3(0, 0.5, 0)
			fires.quad([top - r, top + r, top + r + up, top - r + up], Vector3(-sin(a), 0, cos(a)),
					[Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])


## The galleries' crowd: real patrons at the rail (standing, a few sitting on it), painted ones behind on two raised
## rows; painted ones round the tables under the galleries and by the near wall.
func _gallery_crowd(crowd: Pack) -> void:
	var real := []
	var k := 0
	for seg in _gallery_edge():
		var a: Vector3 = seg[0]
		var b: Vector3 = seg[1]
		var ln := a.distance_to(b)
		var dir := (b - a) / ln
		var face := Vector3(-dir.z, 0, dir.x)
		if face.dot(-a) < 0.0:
			face = -face
		var n := int(ln / 0.95)
		for i in n:
			var at := a + dir * (ln * (i + 0.5) / n)
			if absf(at.x) > HALL_X - 0.6 or absf(at.z) > HALL_Z - 0.6:
				continue
			var near_stairs := at.x < -HALL_X + STAIR_W + 0.6
			var row1 := at - face * 0.45 + Vector3(0, MEZ_Y, 0)
			var row2 := at - face * 1.5 + Vector3(0, MEZ_Y + 0.45, 0)
			var row3 := at - face * 2.6 + Vector3(0, MEZ_Y + 0.9, 0)
			k += 1
			if k % 11 == 5 and not near_stairs:
				real.append([row1 + dir * _rng.randf_range(-0.2, 0.2), face, "stand"])
			elif k % 31 == 15 and not near_stairs:
				real.append([at + Vector3(0, MEZ_Y + RAIL_H, 0) - face * 0.05, face, "sit"])
				_sprite(crowd, row1 + dir * 0.4, face)
			elif not near_stairs:
				_sprite(crowd, row1 + dir * _rng.randf_range(-0.15, 0.15), face)
			_sprite(crowd, row2 + dir * _rng.randf_range(-0.2, 0.2), face)
			if i % 2 == 0:
				_sprite(crowd, row3 + dir * _rng.randf_range(-0.3, 0.3), face)
	var who := 1
	for r in real:
		var face: Vector3 = r[1]
		var yaw := atan2(face.x, face.z)
		if r[2] == "sit":
			_patron(String(CROWD_KINDS[who % CROWD_KINDS.size()]), r[0], yaw, "sit")
		else:
			_patron(String(CROWD_KINDS[who % CROWD_KINDS.size()]), r[0], yaw + _rng.randf_range(-0.25, 0.25),
					String(CHEERS[_rng.randi() % CHEERS.size()]))
		who += 5
	# on the ground, a standing crowd all round behind the front tables (not at the bars or round the bard)
	var ring := outline(6.9, 0.5, 48)
	var total: float = ring[ring.size() - 1][2]
	var j := 0
	var bars := _bar_spots()
	for m in int(total / 1.3):
		var want := (m + _rng.randf_range(0.2, 0.8)) * 1.3
		while j < ring.size() - 2 and float(ring[j + 1][2]) < want:
			j += 1
		var nrm: Vector3 = ring[j][1]
		var p: Vector3 = ring[j][0] + nrm * _rng.randf_range(-0.4, 0.6)
		if p.x < -Rink.HALF_W and absf(p.z) < 3.5:
			continue
		var clear := true
		for b in bars:
			if p.distance_to(b[0]) < 3.6:
				clear = false
		if clear:
			_sprite(crowd, p, -nrm)


## One painted patron: a quad CROWD_W x CROWD_H (scaled a little) standing at `at`, facing `face`, a random cell of
## the sheet, sometimes mirrored; its phase and flip speed in UV2 (the live shader), a brightness in its colour.
func _sprite(crowd: Pack, at: Vector3, face: Vector3) -> void:
	var f := Vector3(face.x, 0, face.z).normalized()
	var right := Vector3.UP.cross(f).normalized()
	var s := _rng.randf_range(0.92, 1.06)
	var w := right * CROWD_W * 0.5 * s
	var h := Vector3(0, CROWD_H * s, 0)
	var cell := _rng.randi() % CROWD_CELLS
	var u0 := float(cell) / CROWD_CELLS
	var u1 := float(cell + 1) / CROWD_CELLS
	if _rng.randf() < 0.5:
		var t := u0
		u0 = u1
		u1 = t
	var ph := Vector2(_rng.randf(), _rng.randf())
	var c := Color.WHITE * _rng.randf_range(0.78, 1.0)
	c.a = 1.0
	crowd.quad([at - w, at + w, at + w + h, at - w + h], f, [Vector2(u0, 0.5), Vector2(u1, 0.5), Vector2(u1, 0), Vector2(u0, 0)],
			c, [ph, ph, ph, ph])


## The hearths: the big fireplace under the far gallery (+x wall, centre) and one on the near wall, fires in them.
func _hearths(_stone: Pack, fires: Pack) -> void:
	for sx: float in [-1.0, 1.0]:
		var at := Vector3(sx * (HALL_X - 0.75), 0, 0.0)
		_prop("fireplace", "Fireplaces", at, -sx * PI * 0.5, 3.6)
		var fire := at + Vector3(-sx * 0.55, 0.35, 0)
		_leaping.append([fire, 3.0, 2.4])
		for k in 3:
			var a := PI / 3.0 * k
			var r := Vector3(cos(a), 0, sin(a)) * 0.55
			var h := Vector3(0, 1.2, 0)
			fires.quad([fire - r, fire + r, fire + r + h, fire - r + h], Vector3(-sin(a), 0, cos(a)),
					[Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])


# --- patrons ------------------------------------------------------------------------------------------------------------

## A real patron: the model (assets/rink/tavern/patrons/<kind>.glb, at its own size: Spoken Realms sizes its folk),
## stood at `at` turned by `yaw` (0 faces +z), playing `clip` (looped) from a random point at a slightly different
## speed. "sit" sits it with its hips at `at`.
func _patron(kind: String, at: Vector3, yaw: float, clip: String) -> void:
	if _real >= MAX_REAL:
		return      # the bigger rink (Rink.SCALE) has room for more places than the frame rate allows
	var path := TAV + "patrons/" + kind + ".glb"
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
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var k := _rng.randf_range(0.95, 1.05)
	var y := at.y
	var ap := inst.find_children("*", "AnimationPlayer", true, false)
	if not ap.is_empty():
		var player := ap[0] as AnimationPlayer
		var cn := clip if player.has_animation(clip) else "idle"
		var anim := player.get_animation(cn)
		if anim != null:
			anim.loop_mode = Animation.LOOP_LINEAR
			player.play(cn, -1.0, _rng.randf_range(0.85, 1.15))
			player.seek(_rng.randf() * anim.length, true)
			if clip == "sit":
				y -= _hips_in(inst, anim) * k
	inst.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * k), Vector3(at.x, y, at.z))
	patrons.append(inst)


## How high a clip holds the hips (at its start, from the model's feet, in the model's own size).
func _hips_in(inst: Node3D, anim: Animation) -> float:
	var sk := inst.find_children("*", "Skeleton3D", true, false)
	if sk.is_empty():
		return 0.45
	var s := sk[0] as Skeleton3D
	for i in anim.get_track_count():
		if anim.track_get_type(i) == Animation.TYPE_POSITION_3D and anim.track_get_path(i).get_concatenated_subnames() == "Hips":
			return (_rel_xform(s, inst) * anim.position_track_interpolate(i, 0.0)).y
	return 0.45


## What tools/rink/render_shot.py needs from this arena: no sky picture, the hall's fog.
func shot_env() -> Dictionary:
	return {"sky": "", "fog_color": FOG, "fog_density": FOG_D}
