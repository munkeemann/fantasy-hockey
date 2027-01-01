class_name RinkView
extends Node3D
## The rink and the arena round it: a frozen courtyard inside a mountain fortress at dusk (docs/rink/README.md has the
## concept and the pictures). Every size on the ice comes from Rink (scripts/sim/rink.gd); the markings are painted
## into assets/rink/ice.jpg by tools/rink/make_rink_textures.py from the same constants.
##
##   ice         one flat rounded rectangle (y = 0), the painted markings, fine scratches up close (detail texture)
##   boards      oak planks round the rounded rectangle, BOARD_H tall, a kick plate in the defending team's colour
##               (team 0 blue in the -z half, team 1 orange in the +z half), a dark wooden cap
##   glass       from the boards to GLASS_H, iron posts every few metres and a slim iron rail along the top (from there up
##               the walls are magic: scripts/view/ward_wall.gd, put up by Game, #484)
##   nets        red posts and crossbar exactly at Rink.posts() / NET_H (centres), white frame round the back on the
##               ice and at the top, white netting on the sides, back and top (Rink.net_box)
##   arena       a flagstone walkway, a bowl of stone stands (a crowd on every row, blue round the -z end and orange
##               round the +z one; how it lives through the match: crowd_life.gd), braziers on the parapet,
##               the fortress wall with merlons and team banners, four corner towers and a keep (-z, blue roofs) and a
##               gatehouse (+z, orange roofs) behind the ends (Spoken Realms Meshy models), a dusk sky with peaks
##   lights      one key, the last warm sun over the wall (the only shadows: boards, nets and whatever the skaters cast);
##               it stops at the ice, so the stands lie in the dusk (SHADE_LAYER) with the braziers' firelight baked into
##               them; four warm omni lights by the corner braziers, a cool ambient; flames are emission. How and why:
##               docs/rink/README.md, "Lighting"
##
## Static meshes are merged by material, so the whole arena is about 20 draws. Only the boards and the nets cast
## shadows. build() makes everything; calling it again rebuilds.
##
## set_wall_fade(true) (the game turns it on; the picture tools leave it off, so the GLB exports keep plain materials):
## the boards, their trim, the glass and its posts get shader overrides that thin out the stretch of wall near a camera
## that is outside the rink (a player camera can swing out over the walkway): FADE_KEEP of the pixels stay (an ordered
## dither, so it stays opaque and sorts like before), the glass's alpha drops the same way. The shader works from the
## camera of whatever viewport draws it, so each split-screen cell fades only the wall in front of its own camera.

const TEX := "res://assets/rink/"
const PROPS := "res://assets/rink/props/"

const BOARD_T := 0.22          # the boards' thickness (the inner face is Rink's outline)
const KICK_H := 0.28           # the kick plate along the bottom of the boards
const CAP_IN := 0.03           # the cap overhangs the inner face this little (the puck's line stays the face)
const GLASS_O := 0.02          # the glass stands this far behind the boards' inner face
const POST_STEP := 2.4         # glass posts about this far apart
const WALK := 3.2              # walkway from the boards to the stands' parapet
const PARAPET_H := 1.6         # the stands' front wall above the walkway
const ROWS := 10
const ROW_D := 0.95            # each row's depth...
const ROW_RISE := 0.5          # ...and rise
const ICE_RINGS := [0.0, 0.3, 0.5, 0.65, 0.77, 0.86, 0.93, 1.0]      # the ice's mesh, as shares of the way to the boards
const AISLE_W := 1.3           # the aisles up the stands
const FAN_CELL := Vector2(1.5, 3.0)    # a fan's cell on assets/rink/fans/crowd.png, metres (tools/rink/fan_assets.py) ...
const FAN_FEET := 0.5          # ... and how far above its bottom a standing one's feet are
const FAN_STEP := 0.84         # m from one fan to the next
const EMPTY_SEAT := 0.05
const BANNERS := 0.05          # this many of them hold a hand banner
const FRONT_EACH := 13         # every so many in the front row: an animated fan
const REALM_FRONT := ["human_f", "dwarf_m", "human_m", "elf_m", "guard", "elf_f"]
const GREEN_FRONT := ["goblin_f", "orc_m", "goblin_m", "orc_f"]
const WALL_T := 1.2            # the fortress wall behind the top row
const WALL_H := 11.0
const MERLON := 1.1            # merlons this wide and tall, one every 2.2 m
const BRAZIER_STEP := 14.0
const SUN_ENERGY := 1.1        # (1.5 until #517: the high lamps give the rest, from every side)
const SUN_COLOR := Color(1.0, 0.93, 0.82)        # warm, against the dusk's blue shade: the ice comes out white
const DUSK := Color(0.46, 0.5, 0.78)              # the ambient light
const DUSK_ENERGY := 0.55
const LAMP_ENERGY := 3.5       # each corner brazier's lamp
const SKY_ENERGY := 0.4        # the painted sky, down so that the ice is what the eye goes to
const WALL_STONE := Color(0.38, 0.38, 0.47)          # the fortress wall ...
const TOWER_TINT := Color(0.72, 0.72, 0.78)          # ... and the towers and gates on it, down with the sky
const BACK_ROWS := 1.2         # the top row's fans this much lighter than the bottom row's (the sky reaches them)
const FILMIC_WHITE := 5.0      # what counts as white in the film curve, every arena (6 left the ice grey)
# What the key light leaves out (#472): rinks light the ice and let the seats fall dark, so the puck and the skaters are
# what the eye goes to. Meshes put on this render layer by themselves get the ambient light and the lamps only.
const SHADE_LAYER := 1 << 18
# The braziers' firelight on the stands (#472), worked into the vertex colours as they are built: it costs nothing in
# play. STANDS_SHADE away from them all, FIRE_AMOUNT * FIRE_COLOR more beside one, falling off over FIRE_R metres.
# Vertex colours stop at 1, so they hold a share of BAKE_MAX and the material's colour brings it back.
const STANDS_SHADE := Color(0.72, 0.74, 0.95)
const FIRE_COLOR := Color(1.0, 0.58, 0.24)
const FIRE_AMOUNT := 15.0
const FIRE_R := 2.2
const BAKE_MAX := 8.0
# The skater fill (#327, Sean: "The lighting on all the characters is very desaturated"): the sun is high, so a standing
# skater's sides got half the light the ice does and the night's lilac ambient made up much of the rest, greying their
# own colours. Two soft lights, one from each end, light only the skaters (SkaterView.LIGHT_LAYER): no shadows, little
# shine, the ice and the arena untouched.
# #517 (Sean: "I still feel that the characters have too many shadows on them. I think having bright lights high above the
# stadium, along with highly light-reflective ice is the key"): the two come from high up on opposite sides, as strong as
# each other (they were 1.35 and 0.5: a lit side and a shadow side), a third is the ice throwing the light back up, and
# no shadow falls on a skater (SkaterView.lit_by_fill). Its own shadow on the ice stays.
const FILL_WARM := 1.5
const FILL_COOL := 1.5
const FILL_ICE := 2.1
const FILL_WARM_FROM := Vector3(-0.7, 0.9, 0.5)      # from the skater toward each
const FILL_COOL_FROM := Vector3(0.7, 0.9, -0.5)
const ICE_GLOW := Color(0.93, 0.96, 1.0)
# The four great lamps over the ice (#517), every arena: real lights without shadows, and what the glossy ice mirrors. Far
# enough up the rink that a player sees their glints on the ice ahead.
const HIGH_GROUP := &"high_lamp"
const HIGH_AT := Vector3(6.5, 11.4, 29.0)
const HIGH_ENERGY := 2.8
const HIGH_RANGE := 42.0
const HIGH_SHINE := 0.2        # (0.8 burnt white holes in the ice beside the puck, and so did 0.4 on the real card, #570)
const CONTRAST := 1.06         # every arena's picture, after the film curve (it washed the ice and the team colours out, #570)
const COLOUR := 1.08
const LAMP_BRIGHT := 2.4       # the lamps' own brightness: over the glow's threshold, or they are white discs
const FILL_SPECULAR := 0.2

const FADE_KEEP := 0.3         # how much of the wall stays in front of a camera outside the rink
const FADE_R := 7.5            # m (on the ice plane) round that camera: full fade inside FADE_R * 0.55, none past FADE_R
const FADE_FROM := -0.3        # the camera's distance past the boards' face where the fade starts ...
const FADE_FULL := 0.4         # ... and where it is full

const FADE_SHADER := """
shader_type spatial;
render_mode %s;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_tex = false;
uniform vec4 tint : source_color = vec4(1.0);
uniform float rough = 0.7;
uniform float metal = 0.0;
uniform float spec = 0.5;
uniform float keep = 0.3;
uniform float radius = 7.5;
uniform vec2 cam_band = vec2(-0.3, 0.4);
uniform vec3 rink = vec3(4.5, 21.5, 8.5);   // half width and half length less the corner radius, the corner radius

float board_sd(vec2 p) {
	vec2 q = abs(p) - rink.xy;
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - rink.z;
}

float bayer4(vec2 fc) {
	ivec2 i = ivec2(mod(fc, 4.0));
	int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0;
}

void fragment() {
	vec4 c = tint * COLOR;
	if (use_tex) {
		c *= texture(albedo_tex, UV);
	}
	ALBEDO = c.rgb;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float outside = smoothstep(cam_band.x, cam_band.y, board_sd(cam.xz));
	float near = 1.0 - smoothstep(radius * 0.55, radius, distance(wp.xz, cam.xz));
	float k = mix(1.0, keep, outside * near);
	%s
}
"""

const TEAM_COLORS := [Color(0.2, 0.55, 1.0), Color(1.0, 0.45, 0.1)]
const FOG_COLOR := Color(0.24, 0.17, 0.33)
const FOG_DENSITY := 0.0025
const IRON := Color(0.16, 0.16, 0.18)
const CAP_WOOD := Color(0.30, 0.19, 0.12)
const NET_RED := Color(0.78, 0.07, 0.10)

## The ice's look (#185, the owner: better looking ice, then "let's add all 3 and have the ice selectable in settings").
## "classic" is the painted ice.jpg under a StandardMaterial3D (the look until #185, still the default); the others are
## assets/rink/ice.gdshader with ICE_LOOKS' settings over the layers that tools/rink/make_rink_textures.py paints
## (ice_marks, ice_layers, ice_snow). Settings' Ice row picks one (Game sets ice_pick and calls set_ice, mid-match too);
## --ice=<look> picks one for a run (the game and the picture tools alike). The numbers are Claude's.
const ICE_LOOK := "classic"
static var ice_pick := ""      # the game's pick (Settings "ice", online the host's); "" = --ice or ICE_LOOK
const ICE_LOOKS := {
	# Polished arena ice: a fresh flood. Near-white, a strong glossy clear coat that throws back the sun and the braziers,
	# the boards and kick plates faintly mirrored, a few fine scuffs.
	"polished": {"pool_amt": 0.6, "ice_col": Color(0.86, 0.92, 0.98), "cloud_col": Color(0.78, 0.86, 0.94), "scratch_amt": 0.18,
		"scratch_col": Color(0.74, 0.8, 0.86), "rough": 0.05, "scratch_rough": 0.25, "coat": 0.6, "coat_rough": 0.02,
		"spec": 0.6, "refl_amt": 1.0, "stands_amt": 0.85},
	# Worn game ice: late in the period. Dense skate cuts, snow shaved up along the boards (thickest in the corners) and
	# in the creases, matte.
	"worn": {"ice_col": Color(0.68, 0.76, 0.84), "cloud_col": Color(0.6, 0.69, 0.78), "scratch_amt": 1.0,
		"scratch_patch": 1.0, "scratch_m": 4.0,
		"scratch_col": Color(0.99, 1.0, 1.0), "snow_amt": 1.0, "rough": 0.42, "scratch_rough": 0.5, "coat": 0.15,
		"coat_rough": 0.3, "spec": 0.45, "refl_amt": 0.06},
	# Frozen-lake fantasy: deep blue-green water under a clear layer, cracks and trapped bubbles down in it (parallax),
	# the lines and the crest painted on top, white skate cuts on the surface, a little snow at the boards.
	"lake": {"pool_amt": 0.3, "ice_col": Color(0.6, 0.78, 0.82), "cloud_col": Color(0.5, 0.7, 0.75), "depth_amt": 1.0, "depth_m": 0.3,
		"deep_col": Color(0.03, 0.2, 0.25), "deep_light": Color(0.12, 0.42, 0.46), "crack_amt": 0.8,
		"bubble_amt": 0.45, "layer_m": 10.0, "scratch_amt": 0.3, "scratch_col": Color(0.85, 0.94, 0.97), "snow_amt": 0.45,
		"rough": 0.1, "scratch_rough": 0.3, "coat": 0.9, "coat_rough": 0.03, "spec": 0.55, "refl_amt": 0.3},
}

var env_node: WorldEnvironment
var life: CrowdLife            # the crowd's moods, the fans at the glass (#483); every arena has one
var _mats := {}
var _texs := {}
var _flames: Array[MeshInstance3D] = []
# The light pool on the ice (#472, _pool): what is left of the light at the boards, and the warm patches by the fires.
# It is in the ice's vertex colours, so it costs nothing to draw. Each arena sets its own before _ice().
var _pool_edge := Color(0.34, 0.4, 0.56)
var _pool_warm := Color(0.55, 0.24, 0.044)
var _pool_r := 2.6
var _pool_fires: Array[Vector3] = []
var _fires: Array[Vector3] = []       # where the castle's braziers burn (_fire_spots)
# A goal's moment (#485, ArenaMoments): how much of it shows now, and what of the arena it works on.
var _moment := 0.0
var _flares: Flares = null            # the fires leaping up (_flare_spots), made the first time
var _lamps: Array = []                # [[an arena's lamp, its energy, its colour], ...]
var _cloth: Array = []                # the banners' mesh arrays, hanging still
const LAMP_MORE := 0.45               # each lamp by this share more at a goal: the ice near it hardly notices
const FLAME_MORE := 0.3               # ... and the small flames
const RIPPLE := 0.75                   # m the foot of a banner swings, the scoring side's; the other side's (where the scorer looks) OTHER_SIDE of it
const OTHER_SIDE := 0.85
const BANNER_H := 4.6


## Team colour (as in docs/CONTRACTS.md).
static func team_color(team: int) -> Color:
	return TEAM_COLORS[clampi(team, 0, 1)]


# --- a small mesh builder ---------------------------------------------------------------------------------------------

## Quads, tubes and boxes gathered into one surface. Quads come as four corners going round; each is wound so that its
## front faces the normal given (Godot's fronts are clockwise), so callers never think about winding.
class Pack:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()

	## `c`: one colour, or four, a corner each.
	func quad(p: Array, nrm, t: Array, c = Color.WHITE, t2: Array = []) -> void:
		var b := v.size()
		var face := (p[1] - p[0]).cross(p[2] - p[0]) as Vector3
		if face.length_squared() < 1e-12:
			face = (p[2] - p[0]).cross(p[3] - p[0])
		var avg := Vector3.ZERO
		for i in 4:
			var ni: Vector3 = nrm[i] if nrm is Array else nrm
			avg += ni
			v.append(p[i])
			n.append(ni)
			uv.append(t[i])
			uv2.append(t2[i] if t2.size() == 4 else t[i])
			col.append(c[i] if c is Array else c)
		if face.dot(avg) > 0.0:
			idx.append_array([b, b + 2, b + 1, b, b + 3, b + 2])
		else:
			idx.append_array([b, b + 1, b + 2, b, b + 2, b + 3])

	## A box at `center`, turned by `basis`, faces box-mapped `scale` UV units a metre.
	func box(center: Vector3, size: Vector3, basis := Basis.IDENTITY, c := Color.WHITE, scale := 0.25, bottom := false) -> void:
		var h := size * 0.5
		var axes := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
		for a in 3:
			for s in [-1.0, 1.0]:
				if a == 1 and s < 0.0 and not bottom:
					continue
				var nn: Vector3 = axes[a] * s
				var r: Vector3 = axes[(a + 1) % 3]
				var u: Vector3 = axes[(a + 2) % 3]
				var hn := absf(nn.dot(h))
				var hr := absf(r.dot(h))
				var hu := absf(u.dot(h))
				var mid := center + basis * (nn * hn)
				var wr := basis * r
				var wu := basis * u
				var p := [mid - wr * hr - wu * hu, mid + wr * hr - wu * hu, mid + wr * hr + wu * hu, mid - wr * hr + wu * hu]
				var t := []
				for q: Vector3 in p:
					t.append(Vector2(q.dot(wr), q.dot(wu)) * scale)
				quad(p, basis * nn, t, c)

	## A round tube of radius r from a to b (smooth sides, flat ends when `caps`).
	func tube(a: Vector3, b: Vector3, r: float, sides := 12, c := Color.WHITE, caps := true) -> void:
		var y := b - a
		var ln := y.length()
		if ln < 1e-5:
			return
		y /= ln
		var x := (Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT).cross(y).normalized()
		var z := x.cross(y)
		for i in sides:
			var a0 := TAU * i / sides
			var a1 := TAU * (i + 1) / sides
			var d0 := x * cos(a0) + z * sin(a0)
			var d1 := x * cos(a1) + z * sin(a1)
			quad([a + d0 * r, a + d1 * r, b + d1 * r, b + d0 * r], [d0, d1, d1, d0],
					[Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], c)
			if caps:
				quad([a, a + d0 * r, a + d1 * r, a], -y, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], c)
				quad([b, b + d0 * r, b + d1 * r, b], y, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], c)

	## A sphere-ish ball (for the frame's corner joints).
	func ball(at: Vector3, r: float, c := Color.WHITE) -> void:
		var rings := 6
		var sides := 10
		for j in rings:
			var t0 := PI * j / rings - PI * 0.5
			var t1 := PI * (j + 1) / rings - PI * 0.5
			for i in sides:
				var a0 := TAU * i / sides
				var a1 := TAU * (i + 1) / sides
				var dirs := [Vector3(cos(t0) * cos(a0), sin(t0), cos(t0) * sin(a0)), Vector3(cos(t0) * cos(a1), sin(t0), cos(t0) * sin(a1)),
						Vector3(cos(t1) * cos(a1), sin(t1), cos(t1) * sin(a1)), Vector3(cos(t1) * cos(a0), sin(t1), cos(t1) * sin(a0))]
				var p := []
				for d: Vector3 in dirs:
					p.append(at + d * r)
				quad(p, dirs, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], c)

	func commit(mat: Material) -> ArrayMesh:
		var mesh := ArrayMesh.new()
		if v.is_empty():
			return mesh
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		arr[Mesh.ARRAY_COLOR] = col
		arr[Mesh.ARRAY_INDEX] = idx
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_material(0, mat)
		return mesh


# --- the outline ------------------------------------------------------------------------------------------------------

## Points round the boards' outline pushed out by `o` metres (o = 0 is the boards' inner face, Rink.board_sd = 0),
## once round: straight sides cut about every `step` metres, corners in `corner_seg` pieces. Each entry is
## [point (y = 0), outward normal, distance along the outline]. The first point is repeated at the end.
static func outline(o: float, step := 2.0, corner_seg := 16) -> Array:
	var hx := Rink.HALF_W - Rink.CORNER_R
	var hz := Rink.HALF_L - Rink.CORNER_R
	var rr := Rink.CORNER_R + o
	var centres := [Vector3(hx, 0, hz), Vector3(-hx, 0, hz), Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz)]
	var pts := []
	for q in 4:
		var c: Vector3 = centres[q]
		var a_start := PI * 0.5 * q
		# The straight run into this corner, from the last corner's end.
		var prev: Vector3 = centres[(q + 3) % 4]
		var nrm := Vector3(cos(a_start), 0, sin(a_start))
		var from := prev + nrm * rr
		var to := c + nrm * rr
		var run := from.distance_to(to)
		# An even count, so the sides' runs have a point at z = 0 (the kick plates change colour on the centre line).
		var k := 2 * maxi(1, int(ceil(run / (2.0 * step)))) if run > 1e-4 else 0
		for i in k:
			pts.append([from.lerp(to, float(i) / k), nrm])
		for i in corner_seg:
			var a := a_start + PI * 0.5 * i / corner_seg
			var d := Vector3(cos(a), 0, sin(a))
			pts.append([c + d * rr, d])
	pts.append(pts[0])
	var s := 0.0
	for i in pts.size():
		if i > 0:
			s += (pts[i][0] as Vector3).distance_to(pts[i - 1][0])
		pts[i] = [pts[i][0], pts[i][1], s]
	return pts


# --- materials and textures -------------------------------------------------------------------------------------------

func _tex(file: String) -> Texture2D:
	if _texs.has(file):
		return _texs[file]
	var path := TEX + file
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path) as Texture2D
	if t == null and FileAccess.file_exists(path):       # not imported yet (a fresh checkout): read the file itself
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null and not img.is_empty():
			img.generate_mipmaps()
			t = ImageTexture.create_from_image(img)
	_texs[file] = t
	return t


func _mat(key: String) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	match key:
		"ice":
			m.albedo_texture = _tex("ice.jpg")
			m.vertex_color_use_as_albedo = true      # the light pool (_pool)
			m.roughness = 0.22              # glossy: the high lamps show in it (#517) as long soft streaks (0.15: small burnt spots, #570)
			m.metallic_specular = 0.7
			m.detail_enabled = true
			m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
			m.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
			m.detail_albedo = _tex("ice_detail.png")
		"boards":
			m.albedo_texture = _tex("boards.jpg")
			m.vertex_color_use_as_albedo = true
			m.roughness = 0.7
		"paint":            # kick plates, the cap, iron: plain colours from the vertices
			m.vertex_color_use_as_albedo = true
			m.roughness = 0.55
		"iron":
			m.vertex_color_use_as_albedo = true
			m.roughness = 0.4
			m.metallic = 0.6
		"glass":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(0.82, 0.9, 1.0, 0.09)
			m.roughness = 0.04
			m.metallic_specular = 0.9
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		"frame":            # the nets' tubes
			m.vertex_color_use_as_albedo = true
			m.roughness = 0.35
			m.metallic = 0.3
		"netting":
			m.albedo_texture = _tex("net.png")
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.4
			m.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.roughness = 0.8
			m.emission_enabled = true          # a little self-light so the netting stays white in the end shadows
			m.emission = Color(0.35, 0.37, 0.4)
		"stone":
			m.albedo_texture = _tex("stone.jpg")
			m.vertex_color_use_as_albedo = true
			m.roughness = 0.9
		"stands":          # the stone again, its vertex colours holding the firelight (_firelit)
			m.albedo_texture = _tex("stone.jpg")
			m.vertex_color_use_as_albedo = true
			m.albedo_color = _baked(Color.WHITE)
			m.roughness = 0.9
		"flags":
			m.albedo_texture = _tex("flags.jpg")
			m.roughness = 0.85
		"crowd":
			m.albedo_texture = _tex_mipped("fans/crowd.png")
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.5
			m.cull_mode = BaseMaterial3D.CULL_BACK
			m.roughness = 1.0
			m.vertex_color_use_as_albedo = true
			m.albedo_color = _baked(Color(0.92, 0.9, 0.98))     # the fans stay a step darker than the ice (_firelit), the far rows still to be seen
		"banner":
			m.albedo_texture = _tex("banner.png")
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.5
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.roughness = 0.9
			m.emission_enabled = true           # the dusk would make them murky: a little of their own colour
			m.emission_texture = _tex("banner.png")
			m.emission_energy_multiplier = 0.35
		"flame":
			m.albedo_texture = _tex("flame.png")
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.albedo_color = Color(1.6, 1.25, 0.9)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.55, 0.2)
			m.emission_energy_multiplier = 2.0
			m.billboard_keep_scale = true
		"halo":            # the glow round a fire leaping up (Flares), as the tavern's lanterns'
			m.albedo_texture = load("res://assets/rink/elven/glow.png") as Texture2D
			m.vertex_color_use_as_albedo = true
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"coals":
			m.albedo_color = Color(1.0, 0.45, 0.1)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.4, 0.08)
			m.emission_energy_multiplier = 3.0
	_mats[key] = m
	return m


func _emit(p: Pack, mat_key: String, node_name: String, shadow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = p.commit(_mat(mat_key))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Which of WardWall.LOOKS the magic walls over the glass wear here (#484; Game puts them up).
func ward_look() -> String:
	return "castle"


## Wall fade overrides for the boards, the trim, the glass and its posts (see the top), or back to the plain materials.
func set_wall_fade(on: bool) -> void:
	for pair in [["Boards", "boards"], ["BoardTrim", "paint"], ["GlassPosts", "iron"], ["Glass", "glass"]]:
		var mi := get_node_or_null(String(pair[0])) as MeshInstance3D
		if mi != null:
			mi.material_override = _fade_mat(String(pair[1])) if on else null
	var crowd := get_node_or_null("Crowd") as MeshInstance3D
	if crowd != null:
		if on and not _mats.has("crowd_live"):
			_mats["crowd_live"] = _crowd_live()
		crowd.material_override = _mats["crowd_live"] if on else null
	if life != null:
		life.set_live(on)


## The painted crowd as its shader draws it now, for the picture tools (the exporter carries no shader).
func bake_crowd() -> void:
	life.bake(get_node("Crowd") as MeshInstance3D, _crowd_rows())


## How many rows the arena's crowd sheet has: the castle's holds every pose in both teams' colours.
func _crowd_rows() -> int:
	return CrowdLife.POSES * 2


## The painted crowd's shader in the game (each arena its own sheet and light).
func _crowd_live() -> ShaderMaterial:
	var c := _mat("crowd").albedo_color.srgb_to_linear()
	return life.painted(_tex_mipped("fans/crowd.png"), _crowd_rows(), Vector3(c.r, c.g, c.b), true)


func _fade_mat(key: String) -> ShaderMaterial:
	var fk := "fade_" + key
	if _mats.has(fk):
		return _mats[fk]
	var base := _mat(key)
	var glass := key == "glass"
	var sh := Shader.new()
	if glass:
		sh.code = FADE_SHADER % ["blend_mix, cull_disabled, depth_draw_opaque", "ALPHA = c.a * k;"]
	else:
		sh.code = FADE_SHADER % ["cull_back", "if (k < 0.999 && k < bayer4(FRAGCOORD.xy)) { discard; }"]
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("use_tex", base.albedo_texture != null)
	if base.albedo_texture != null:
		m.set_shader_parameter("albedo_tex", base.albedo_texture)
	# Vertex colours only where the plain material uses them (the glass has none: white).
	m.set_shader_parameter("tint", base.albedo_color)
	m.set_shader_parameter("rough", base.roughness)
	m.set_shader_parameter("metal", base.metallic)
	m.set_shader_parameter("spec", base.metallic_specular)
	m.set_shader_parameter("keep", FADE_KEEP)
	m.set_shader_parameter("radius", FADE_R)
	m.set_shader_parameter("cam_band", Vector2(FADE_FROM, FADE_FULL))
	m.set_shader_parameter("rink", Vector3(Rink.HALF_W - Rink.CORNER_R, Rink.HALF_L - Rink.CORNER_R, Rink.CORNER_R))
	_mats[fk] = m
	return m


## The ice look this run (#185): the game's pick, else --ice=<look>, else ICE_LOOK; anything not in ICE_LOOKS is the
## classic ice.jpg.
static func ice_look() -> String:
	if ice_pick != "":
		return ice_pick
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ice="):
			return a.get_slice("=", 1)
	return ICE_LOOK


## ICE_LOOKS[look] as ice.gdshader's parameters, the rink's box for the boards' reflection included.
static func ice_params(look: String) -> Dictionary:
	var d: Dictionary = (ICE_LOOKS.get(look, {}) as Dictionary).duplicate()
	d["rink"] = Vector4(Rink.HALF_W, Rink.HALF_L, Rink.BOARD_H, KICK_H)
	d["kick0"] = team_color(0).darkened(0.1)
	d["kick1"] = team_color(1).darkened(0.1)
	d["cap_col"] = CAP_WOOD.darkened(0.4)
	return d


## A texture with mipmaps for sure (the fine scratches and lines shimmer without them; the import's defaults may skip
## them): made here once, from the imported picture, when it has none.
func _tex_mipped(file: String) -> Texture2D:
	var t := _tex(file)
	if t == null or _texs.has("mip_" + file):
		return _texs.get("mip_" + file, t)
	var img := t.get_image()
	if img != null and not img.is_empty() and not img.has_mipmaps():
		if img.is_compressed():
			img.decompress()
		img.generate_mipmaps()
		t = ImageTexture.create_from_image(img)
	_texs["mip_" + file] = t
	return t


## Puts ice look `look` on the ice standing (#185: Settings' Ice row, at once, mid-match too): only its material changes.
func set_ice(look: String) -> void:
	var mi := get_node_or_null("Ice") as MeshInstance3D
	if mi == null or not (mi.mesh is ArrayMesh) or mi.mesh.get_surface_count() == 0:
		return
	(mi.mesh as ArrayMesh).surface_set_material(0, _ice_mat(look) if ICE_LOOKS.has(look) else _mat("ice"))


## Which look the ice standing has: "classic" or a key of ICE_LOOKS (for the checks).
func ice_now() -> String:
	var mi := get_node_or_null("Ice") as MeshInstance3D
	if mi == null or mi.mesh == null or mi.mesh.get_surface_count() == 0:
		return ""
	var mat := mi.mesh.surface_get_material(0)
	for k in ICE_LOOKS:
		if _mats.get("ice_" + k) == mat:
			return k
	return "classic"


func _ice_mat(look: String) -> ShaderMaterial:
	var key := "ice_" + look
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = load(TEX + "ice.gdshader") as Shader
	m.set_shader_parameter("marks_tex", _tex_mipped("ice_marks.png"))
	m.set_shader_parameter("layers_tex", _tex_mipped("ice_layers.png"))
	m.set_shader_parameter("snow_tex", _tex("ice_snow.png"))
	var prm := ice_params(look)
	for k in prm:
		m.set_shader_parameter(k, prm[k])
	_mats[key] = m
	return m


# --- build ------------------------------------------------------------------------------------------------------------

func build() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_flames.clear()
	_moment_reset()
	_new_life()
	_environment()
	_fires = _fire_spots()
	_pool_fires = _fires
	_ice()
	_boards()
	_glass()
	for team in 2:
		_net(Rink.own_goal(team))
	_walkway()
	_stands()
	_wall()
	_braziers()
	_buildings()
	_new_cast().castle(_fan_light)


## The arena's own characters (#487), told what CrowdLife knows.
func _new_cast() -> ArenaCast:
	life.cast = ArenaCast.new()
	add_child(life.cast)
	return life.cast


func _new_life() -> void:
	_mats.erase("crowd_live")
	life = CrowdLife.new()
	add_child(life)


func _process(_dt: float) -> void:
	# The fire cards flicker (cheap: the flame material's brightness wobbles).
	if _flames.is_empty():
		return
	var t := Time.get_ticks_msec() * 0.001
	var k := 1.0 + 0.1 * sin(t * 9.0) + 0.06 * sin(t * 23.0 + 1.3)
	_mat("flame").albedo_color = Color(1.6, 1.25, 0.9) * k * (1.0 + FLAME_MORE * _moment)


# --- a goal's moment (#485) -------------------------------------------------------------------------------------------

## The arena answers a goal (ArenaMoments, every frame while it does): team scored; level 0 (as ever) to 1, 1.5 for an
## overtime winner; t s since. Here the castle's: the braziers flare and the banners ripple. Others say their own.
func moment(team: int, level: float, t: float) -> void:
	_lamps_up(level)
	_flare_up(level, t)
	_ripple(team, level, t)


## The lamps (the omni lights round the rink) brighter by LAMP_MORE; `tint`: turned to that colour by as much.
func _lamps_up(level: float, tint := Color.TRANSPARENT) -> void:
	_moment = level
	if _lamps.is_empty():
		for l in find_children("*", "OmniLight3D", false, false):
			if (l as Node).is_in_group(HIGH_GROUP):
				continue                  # (the light to play by stays as it is)
			_lamps.append([l, (l as OmniLight3D).light_energy, (l as OmniLight3D).light_color])
	for l in _lamps:
		(l[0] as OmniLight3D).light_energy = float(l[1]) * (1.0 + LAMP_MORE * level)
		(l[0] as OmniLight3D).light_color = (l[2] as Color).lerp(tint, minf(level, 1.0)) if tint.a > 0.0 else l[2]


func _flare_up(level: float, t: float) -> void:
	if _flares == null:
		var spots := _flare_spots()
		if spots.is_empty():
			return
		_flares = Flares.new(spots, _mat("flame"), _mat("halo"))
		add_child(_flares)
	_flares.show_at(level, t)


## The fires that leap up at a goal: [[the fire's foot, how tall, how wide], ...].
func _flare_spots() -> Array:
	return _fires.map(func(f: Vector3) -> Array: return [f - Vector3(0.0, 0.5, 0.0), 3.0, 1.7])


## The banners swing from their poles, a wave running down each, the scoring side's most.
func _ripple(team: int, level: float, t: float) -> void:
	var mi := get_node_or_null("Banners") as MeshInstance3D
	if mi == null:
		return
	if _cloth.is_empty():
		if level <= 0.0:
			return
		_cloth = mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = (_cloth[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	var lit := PackedVector3Array()
	if level > 0.0:
		var n: PackedVector3Array = _cloth[Mesh.ARRAY_NORMAL]
		lit = n.duplicate()
		var uv: PackedVector2Array = _cloth[Mesh.ARRAY_TEX_UV]
		for i in v.size():
			var down := uv[i].y
			if down <= 0.02:
				continue
			var amp := RIPPLE * level * (1.0 if (v[i].z < 0.0) == (team == 0) else OTHER_SIDE) * down
			var at := v[i].x * 0.8 + v[i].z * 0.8
			var wave := t * 8.0 - down * 6.0 + at
			v[i] += n[i] * amp * (1.0 + sin(wave)) + Vector3.UP.cross(n[i]) * amp * 0.45 * sin(t * 5.0 - down * 3.0 + at * 0.4)
			v[i].y += amp * 0.35
			var steep := amp / down * (1.0 + sin(wave)) - 6.0 * amp * cos(wave)      # (the way it leans there, for the light on it)
			lit[i] = (n[i] * BANNER_H + Vector3.UP * steep).normalized()
	ArenaMoments.relay(mi.mesh as ArrayMesh, _cloth, v, lit)


## The last touch on an arena's picture. It costs nothing: the film curve's own pass does it.
static func _grade(env: Environment) -> void:
	env.adjustment_enabled = true
	env.adjustment_contrast = CONTRAST
	env.adjustment_saturation = COLOUR


func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.1, 0.07, 0.16)
	var pano := _tex("sky.jpg")
	if pano != null:
		var sky_mat := PanoramaSkyMaterial.new()
		sky_mat.panorama = pano
		var sky := Sky.new()
		sky.sky_material = sky_mat
		sky.radiance_size = Sky.RADIANCE_SIZE_64
		env.sky = sky
		env.background_mode = Environment.BG_SKY
		env.background_energy_multiplier = SKY_ENERGY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = DUSK
	env.ambient_light_energy = DUSK_ENERGY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = FILMIC_WHITE
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = FOG_COLOR
	env.fog_density = FOG_DENSITY
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.4      # over the lit ice and a white fur in the sun: the fires glow, not them
	_grade(env)
	env_node = WorldEnvironment.new()
	env_node.name = "Environment"
	env_node.environment = env
	add_child(env_node)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	# High and warm, from over the -x, -z corner (behind the side broadcast camera and team 0's view up the ice): the ice
	# is the brightest thing in the picture. It passes over the stands (SHADE_LAYER) and catches the wall and the towers.
	sun.rotation_degrees = Vector3(-62, -150, 0)
	sun.light_energy = SUN_ENERGY
	sun.light_color = SUN_COLOR
	sun.light_cull_mask = 0xFFFFFFFF & ~SHADE_LAYER
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 70.0 * Rink.SCALE
	add_child(sun)
	skater_fill(self, Color(1.0, 0.88, 0.7), Color(0.85, 0.92, 1.0))
	SkaterLight.sky(Color(0.75, 0.8, 1.0))      # the dusk sky along their edges
	_high_lamps(Color(1.0, 0.95, 0.86), WALL_H + MERLON + 1.0, Rink.HALF_L + WALK + ROWS * ROW_D)
	# Warm pools of light by the corner braziers (no shadows): they tint the boards and the near ice at the corners.
	var hx := Rink.HALF_W - Rink.CORNER_R
	var hz := Rink.HALF_L - Rink.CORNER_R
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var d := Vector3(sx, 0, sz).normalized()
			var l := OmniLight3D.new()
			l.name = "BrazierLight"
			l.position = Vector3(sx * hx, 0, sz * hz) + d * (Rink.CORNER_R + WALK + 0.3) + Vector3(0, PARAPET_H + 1.6, 0)
			l.omni_range = 16.0
			l.omni_attenuation = 1.2
			l.light_energy = LAMP_ENERGY
			l.light_color = Color(1.0, 0.6, 0.3)
			l.shadow_enabled = false
			add_child(l)


## The four great lamps high over the ice (#517), a wheel of candles each (the elves': a globe of light), and their light in `col`.
## `chain_y`, `end_z`: they hang on two long chains strung down the rink from wall to wall at that height and that far
## out; end_z 0: from a beam straight above them at chain_y; chain_y 0: nothing holds them (the elves' float). `high`: how
## high they hang, m.
func _high_lamps(col: Color, chain_y: float, end_z: float, high := HIGH_AT.y) -> void:
	var iron := Pack.new()
	var glass := Pack.new()
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var at := Vector3(HIGH_AT.x * sx, high, HIGH_AT.z * sz)
			if chain_y == 0.0:
				_globe(glass, at, Vector3.ONE * 0.5)
			else:
				_chandelier(iron, glass, at)
			if chain_y > 0.0:
				if end_z == 0.0:
					iron.tube(at + Vector3(0, 0.95, 0), Vector3(at.x, chain_y, at.z), 0.03, 5, IRON, false)
				else:
					iron.tube(at + Vector3(0, 0.95, 0), Vector3(at.x, chain_y, sz * end_z), 0.03, 5, IRON, false)
			var l := OmniLight3D.new()
			l.name = "HighLamp"
			l.add_to_group(HIGH_GROUP)
			l.position = at
			l.omni_range = HIGH_RANGE
			l.omni_attenuation = 0.8
			l.light_energy = HIGH_ENERGY
			l.light_specular = HIGH_SHINE * pow(high / HIGH_AT.y, 2.0)      # (nearer the ice, as in the tavern, it burns sooner)
			l.light_color = col
			l.light_cull_mask = 0xFFFFFFFF & ~SHADE_LAYER      # the stands stay dim round the bright ice
			l.shadow_enabled = false
			add_child(l)
		if chain_y > 0.0 and end_z > 0.0:      # the stretch between its two lamps, sagging a little
			var last := Vector3(sx * HIGH_AT.x, high + 0.95, -HIGH_AT.z)
			for i in 10:
				var k := (i + 1) / 10.0
				var p := Vector3(sx * HIGH_AT.x, high + 0.95 - 1.2 * 4.0 * k * (1.0 - k), lerpf(-HIGH_AT.z, HIGH_AT.z, k))
				iron.tube(last, p, 0.03, 5, IRON, false)
				last = p
	if not iron.v.is_empty():
		_emit(iron, "paint", "HighLampIron").layers = SHADE_LAYER      # (or their own light burns them white)
	var mi := MeshInstance3D.new()
	mi.name = "HighLampGlass"
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var flame := col if chain_y == 0.0 else Color(1.0, 0.78, 0.42)
	m.albedo_color = Color(flame.r * LAMP_BRIGHT, flame.g * LAMP_BRIGHT, flame.b * LAMP_BRIGHT)    # (an unshaded material leaves its emission out: #570)
	mi.mesh = glass.commit(m)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_lamp_halos(flame, high, 5.0, 0.5 if chain_y == 0.0 else 0.22)


## A soft round of light about each great lamp, always facing the camera: `size` m across, `k` how strong.
func _lamp_halos(col: Color, high: float, size: float, k: float) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/rink/elven/glow.png") as Texture2D
	var c := col.srgb_to_linear() * k
	m.albedo_color = Color(c.r, c.g / 0.515, c.b / 0.156).linear_to_srgb()      # (the picture is amber: that taken out again)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.disable_fog = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	q.material = m
	for i in 4:
		var mi := MeshInstance3D.new()
		mi.name = "HighLampHalo%d" % i
		mi.mesh = q
		mi.position = Vector3(HIGH_AT.x * (1.0 if i < 2 else -1.0), high + 0.2, HIGH_AT.z * (1.0 if i % 2 == 0 else -1.0))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


## An iron wheel of twelve candles and a smaller one of six over it, on four stays from the chain's end.
func _chandelier(iron: Pack, flames: Pack, at: Vector3) -> void:
	for tier: Array in [[0.0, 1.25, 12], [0.5, 0.65, 6]]:
		var n: int = tier[2]
		for i in n:
			var a := at + Vector3(cos(TAU * i / n) * tier[1], tier[0], sin(TAU * i / n) * tier[1])
			var b := at + Vector3(cos(TAU * (i + 1) / n) * tier[1], tier[0], sin(TAU * (i + 1) / n) * tier[1])
			iron.tube(a, b, 0.06, 6, IRON, false)
			iron.tube(a, a + Vector3(0, 0.24, 0), 0.06, 6, Color(0.9, 0.84, 0.7))
			_globe(flames, a + Vector3(0, 0.4, 0), Vector3(0.085, 0.19, 0.085))
		for i in 2:
			var d := Vector3(tier[1], 0.0, 0.0).rotated(Vector3.UP, PI * 0.5 * i)
			iron.tube(at + Vector3(0, tier[0], 0) - d, at + Vector3(0, tier[0], 0) + d, 0.045, 5, IRON, false)
	for i in 4:
		iron.tube(at + Vector3(1.25, 0.0, 0.0).rotated(Vector3.UP, PI * 0.5 * i), at + Vector3(0, 0.95, 0), 0.02, 5, IRON, false)


func _globe(p: Pack, at: Vector3, r: Vector3) -> void:
	for i in 6:
		for j in 10:
			var pts := []
			var nrm := []
			for c: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
				var up := PI * c.x / 6.0
				var n := Vector3(sin(up) * cos(TAU * c.y / 10.0), cos(up), sin(up) * sin(TAU * c.y / 10.0))
				nrm.append(n)
				pts.append(at + n * r)
			p.quad(pts, nrm, [Vector2.ZERO, Vector2.DOWN, Vector2.ONE, Vector2.RIGHT])


## A rebuilt arena: a goal's moment finds its things afresh.
func _moment_reset() -> void:
	_moment = 0.0
	_flares = null
	_lamps.clear()
	_cloth.clear()


## Puts everything built since `lit` (get_children() before it) where the key light doesn't reach (SHADE_LAYER).
func _in_shade(lit: Array[Node]) -> void:
	for c in get_children():
		if lit.has(c):
			continue
		var all := c.find_children("*", "GeometryInstance3D", true, false)
		if c is GeometryInstance3D:
			all.append(c)
		for g in all:
			(g as GeometryInstance3D).layers = SHADE_LAYER


func _ice() -> void:
	var p := Pack.new()
	var ring := outline(0.06, 1.5, 16)     # a hair under the boards so no seam shows
	for i in ring.size() - 1:
		var a: Vector3 = ring[i][0]
		var b: Vector3 = ring[i + 1][0]
		for k in ICE_RINGS.size() - 1:     # rings out to the boards, closer together there: the pool's shape is in them
			var pts := [a * ICE_RINGS[k], a * ICE_RINGS[k + 1], b * ICE_RINGS[k + 1], b * ICE_RINGS[k]]
			var t := []
			var t2 := []
			var cols := []
			for q: Vector3 in pts:
				t.append(Vector2((q.x + Rink.HALF_W) / (2.0 * Rink.HALF_W), (q.z + Rink.HALF_L) / (2.0 * Rink.HALF_L)))
				t2.append(Vector2(q.x, q.z) / 4.0)
				cols.append(_pool(q))
			p.quad(pts, Vector3.UP, t, cols, t2)
	var look := ice_look()
	var mi: MeshInstance3D
	if ICE_LOOKS.has(look):
		mi = MeshInstance3D.new()
		mi.name = "Ice"
		mi.mesh = p.commit(_ice_mat(look))
		add_child(mi)
	else:
		mi = _emit(p, "ice", "Ice")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## How much of the key light the ice at `p` keeps (#472): all of it over the middle, falling off to `_pool_edge` at the
## boards and some way down to the ends, with a warm patch by each fire. Never over 1: it only takes light away.
func _pool(p: Vector3) -> Color:
	var qx := absf(p.x) - (Rink.HALF_W - Rink.CORNER_R)
	var qz := absf(p.z) - (Rink.HALF_L - Rink.CORNER_R)
	var inside := Rink.CORNER_R - Vector2(maxf(qx, 0.0), maxf(qz, 0.0)).length() - minf(maxf(qx, qz), 0.0)
	var k := smoothstep(0.0, 10.5, inside) * (1.0 - 0.35 * smoothstep(0.45, 1.0, absf(p.z) / Rink.HALF_L))
	var f := 0.0
	for b in _pool_fires:
		f += pow(1.0 + Vector2(p.x - b.x, p.z - b.z).length_squared() / (_pool_r * _pool_r), -1.5)
	var c := _pool_edge.lerp(Color.WHITE, k) + _pool_warm * f
	return Color(minf(c.r, 1.0), minf(c.g, 1.0), minf(c.b, 1.0))


func _boards() -> void:
	var face := Pack.new()     # planks: inner face, outer face
	var paint := Pack.new()    # kick plates and the cap
	var ring := outline(0.0, 2.0, 16)
	var H := Rink.BOARD_H
	for i in ring.size() - 1:
		var a: Vector3 = ring[i][0]
		var b: Vector3 = ring[i + 1][0]
		var na: Vector3 = ring[i][1]
		var nb: Vector3 = ring[i + 1][1]
		var sa: float = ring[i][2]
		var sb: float = ring[i + 1][2]
		var mid := (a + b) * 0.5
		var team := 0 if mid.z < 0.0 else 1
		var kick := team_color(team).darkened(0.1)
		var up := Vector3.UP
		# Inner face (planks above the kick plate), facing the ice.
		face.quad([a + up * KICK_H, b + up * KICK_H, b + up * H, a + up * H], [-na, -nb, -nb, -na],
				[Vector2(sa / 4.0, (H - KICK_H) / H), Vector2(sb / 4.0, (H - KICK_H) / H), Vector2(sb / 4.0, 0), Vector2(sa / 4.0, 0)])
		paint.quad([a, b, b + up * KICK_H, a + up * KICK_H], [-na, -nb, -nb, -na],
				[Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], kick)
		# A thin dark line on top of the kick plate.
		var lo := up * KICK_H
		paint.quad([a + lo - na * 0.001, b + lo - nb * 0.001, b + lo + up * 0.03 - nb * 0.001, a + lo + up * 0.03 - na * 0.001],
				[-na, -nb, -nb, -na], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], CAP_WOOD)
		# Outer face, toward the stands.
		var oa := a + na * BOARD_T
		var ob := b + nb * BOARD_T
		face.quad([oa, ob, ob + up * H, oa + up * H], [na, nb, nb, na],
				[Vector2(sa / 4.0, 1), Vector2(sb / 4.0, 1), Vector2(sb / 4.0, 0), Vector2(sa / 4.0, 0)], Color(0.8, 0.8, 0.8))
		# Cap: a dark wooden rail over the top, a hair proud of the inner face.
		var ci_a := a - na * CAP_IN + up * H
		var ci_b := b - nb * CAP_IN + up * H
		var co_a := a + na * (BOARD_T + CAP_IN) + up * H
		var co_b := b + nb * (BOARD_T + CAP_IN) + up * H
		var ct := up * 0.07
		paint.quad([ci_a + ct, ci_b + ct, co_b + ct, co_a + ct], up, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], CAP_WOOD)
		paint.quad([ci_a, ci_b, ci_b + ct, ci_a + ct], [-na, -nb, -nb, -na], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], CAP_WOOD)
		paint.quad([co_a, co_b, co_b + ct, co_a + ct], [na, nb, nb, na], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], CAP_WOOD)
	_emit(face, "boards", "Boards", true)
	_emit(paint, "paint", "BoardTrim", true)


func _glass() -> void:
	var glass := Pack.new()
	var iron := Pack.new()
	var y0 := Rink.BOARD_H + 0.07
	var y1 := Rink.GLASS_H
	var ring := outline(GLASS_O, POST_STEP, 8)
	for i in ring.size() - 1:
		var a: Vector3 = ring[i][0]
		var b: Vector3 = ring[i + 1][0]
		var na: Vector3 = ring[i][1]
		var nb: Vector3 = ring[i + 1][1]
		glass.quad([a + Vector3(0, y0, 0), b + Vector3(0, y0, 0), b + Vector3(0, y1, 0), a + Vector3(0, y1, 0)],
				[-na, -nb, -nb, -na], [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
		# The top rail, just behind the glass's top edge.
		iron.tube(a + na * 0.035 + Vector3(0, y1, 0), b + nb * 0.035 + Vector3(0, y1, 0), 0.035, 6, IRON, false)
	# Posts at the straight sides' joints and round the corners (every point of a coarser outline), behind the glass.
	var posts := outline(GLASS_O, POST_STEP, 4)
	for i in posts.size() - 1:
		var a: Vector3 = posts[i][0]
		var na: Vector3 = posts[i][1]
		var base := a + na * 0.05
		iron.box(base + Vector3(0, (y0 + y1) * 0.5, 0), Vector3(0.07, y1 - y0 + 0.06, 0.07),
				Basis.looking_at(na, Vector3.UP), IRON)
	var gm := _emit(glass, "glass", "Glass")
	gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_emit(iron, "iron", "GlassPosts")


## One net at the goal line centre `goal`: posts and crossbar (red, centres exactly at Rink.posts() and NET_H), the
## white frame round the back at the ice and at the top, netting over Rink.net_box's sides, back and top.
func _net(goal: Vector3) -> void:
	var s := signf(goal.z)         # the cage reaches toward the end boards
	var hw := Rink.NET_W * 0.5
	var r := Rink.POST_R
	var H := Rink.NET_H
	var D := Rink.NET_DEPTH
	var frame := Pack.new()
	var white := Color(0.95, 0.95, 0.97)
	var posts := Rink.posts(goal)
	var pl: Vector3 = posts[0]
	var pr: Vector3 = posts[1]
	# No end caps: the feet stand on the ice and the tops end inside the corner balls.
	frame.tube(pl, pl + Vector3(0, H, 0), r, 14, NET_RED, false)
	frame.tube(pr, pr + Vector3(0, H, 0), r, 14, NET_RED, false)
	frame.tube(pl + Vector3(0, H, 0), pr + Vector3(0, H, 0), r, 14, NET_RED, false)
	frame.ball(pl + Vector3(0, H, 0), r, NET_RED)
	frame.ball(pr + Vector3(0, H, 0), r, NET_RED)
	# The back: a white tube on the ice from each post back and across, uprights at the back corners, and the same
	# shape at the top (so the cage is Rink.net_box: everything solid in the sim is drawn).
	var fr := 0.03
	var zb := goal.z + s * (D - fr)
	var xb := hw + r - fr
	var corners := [Vector3(-xb, 0, goal.z), Vector3(-xb, 0, zb), Vector3(xb, 0, zb), Vector3(xb, 0, goal.z)]
	for level in [fr, H + r - fr]:
		var lift := Vector3(0, level, 0)
		for k in 3:
			frame.tube(corners[k] + lift, corners[k + 1] + lift, fr, 8, white)
		for k in [1, 2]:
			frame.ball(corners[k] + lift, fr, white)
	frame.tube(corners[1], corners[1] + Vector3(0, H + r, 0), fr, 8, white)
	frame.tube(corners[2], corners[2] + Vector3(0, H + r, 0), fr, 8, white)
	var mi := MeshInstance3D.new()
	mi.name = "NetFrame%s" % ("Plus" if s > 0 else "Minus")
	mi.mesh = frame.commit(_mat("frame"))
	add_child(mi)
	# Netting: sides, back, top; 0.4 m a texture tile. In small squares, so a puck can bulge it (ArenaMoments).
	var net := Pack.new()
	var top := H + r - fr
	var xs := hw + r - fr * 1.5
	var z0 := goal.z
	var z1 := zb
	var k := 1.0 / 0.4
	for side in [-1.0, 1.0]:
		var x: float = side * xs
		_cut_quad(net, [Vector3(x, 0, z0), Vector3(x, 0, z1), Vector3(x, top, z1), Vector3(x, top, z0)], Vector3(side, 0, 0),
				[Vector2(0, 0), Vector2(D * k, 0), Vector2(D * k, top * k), Vector2(0, top * k)], 6, 7)
	_cut_quad(net, [Vector3(-xs, 0, z1), Vector3(xs, 0, z1), Vector3(xs, top, z1), Vector3(-xs, top, z1)], Vector3(0, 0, s),
			[Vector2(0, 0), Vector2(2 * xs * k, 0), Vector2(2 * xs * k, top * k), Vector2(0, top * k)], 14, 7)
	_cut_quad(net, [Vector3(-xs, top, z0), Vector3(xs, top, z0), Vector3(xs, top, z1), Vector3(-xs, top, z1)], Vector3.UP,
			[Vector2(0, 0), Vector2(2 * xs * k, 0), Vector2(2 * xs * k, D * k), Vector2(0, D * k)], 14, 6)
	var nm := MeshInstance3D.new()
	nm.name = "Netting%s" % ("Plus" if s > 0 else "Minus")
	nm.mesh = net.commit(_mat("netting"))
	add_child(nm)


## The flagstone walkway between the boards and the stands, and the courtyard floor under everything.
## A quad cut into `cols` by `rows` smaller ones (corner 0 to 1 are the columns, 0 to 3 the rows).
static func _cut_quad(p: Pack, at: Array, nrm: Vector3, t: Array, cols: int, rows: int) -> void:
	var spot := func(q: Array, u: float, v: float) -> Variant:
		return lerp(lerp(q[0], q[1], u), lerp(q[3], q[2], u), v)
	for j in rows:
		for i in cols:
			var four := [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]].map(func(c: Array) -> Vector2:
				return Vector2(float(c[0]) / cols, float(c[1]) / rows))
			p.quad(four.map(func(c: Vector2) -> Vector3: return spot.call(at, c.x, c.y)), nrm,
					four.map(func(c: Vector2) -> Vector2: return spot.call(t, c.x, c.y)))


func _walkway() -> void:
	var p := Pack.new()
	var inner := outline(BOARD_T, 3.0, 16)
	var outer := outline(WALK, 3.0, 16)
	for i in inner.size() - 1:
		var a: Vector3 = inner[i][0]
		var b: Vector3 = inner[i + 1][0]
		var c: Vector3 = outer[i + 1][0]
		var d: Vector3 = outer[i][0]
		var t := []
		for q: Vector3 in [a, b, c, d]:
			t.append(Vector2(q.x, q.z) / 6.0)
		p.quad([a, b, c, d], Vector3.UP, t)
	# The courtyard beyond the walls (seen from up high and through gaps).
	var e := 90.0
	var y := -0.02
	p.quad([Vector3(-e, y, -e), Vector3(e, y, -e), Vector3(e, y, e), Vector3(-e, y, e)], Vector3.UP,
			[Vector2(-e, -e) / 6.0, Vector2(e, -e) / 6.0, Vector2(e, e) / 6.0, Vector2(-e, e) / 6.0])
	_emit(p, "flags", "Walkway").layers = SHADE_LAYER


## The bowl of stands: a parapet wall at the walkway's edge, then ROWS stepped rows of stone, a crowd on each.
func _stands() -> void:
	var stone := Pack.new()
	var crowd := Pack.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var o0 := WALK
	# Parapet: inner face, top.
	var pa := outline(o0, 1.5, 24)      # (short enough pieces for the firelight to show its shape)
	var pb := outline(o0 + 0.5, 1.5, 24)
	for i in pa.size() - 1:
		var a: Vector3 = pa[i][0]
		var b: Vector3 = pa[i + 1][0]
		var na: Vector3 = pa[i][1]
		var nb: Vector3 = pa[i + 1][1]
		var sa: float = pa[i][2]
		var sb: float = pa[i + 1][2]
		var h := Vector3(0, PARAPET_H, 0)
		_lit_quad(stone, [a, b, b + h, a + h], [-na, -nb, -nb, -na],
				[Vector2(sa, PARAPET_H) / 4.0, Vector2(sb, PARAPET_H) / 4.0, Vector2(sb, 0) / 4.0, Vector2(sa, 0) / 4.0], Color(0.92, 0.9, 0.92))
		var c: Vector3 = pb[i + 1][0]
		var d: Vector3 = pb[i][0]
		_lit_quad(stone, [a + h, b + h, c + h, d + h], Vector3.UP,
				[Vector2(a.x, a.z) / 4.0, Vector2(b.x, b.z) / 4.0, Vector2(c.x, c.z) / 4.0, Vector2(d.x, d.z) / 4.0], Color(1.05, 1.03, 1.05))
	# Rows.
	for k in ROWS:
		var y0 := PARAPET_H + (k - 1) * ROW_RISE if k > 0 else 0.0
		var y1 := PARAPET_H + k * ROW_RISE
		var oa := o0 + 0.5 + k * ROW_D
		var ob := oa + ROW_D
		var ra := outline(oa, 1.5, 24)
		var rb := outline(ob, 1.5, 24)
		var shade := Color(0.78, 0.76, 0.8) if k % 2 == 0 else Color(0.7, 0.68, 0.73)
		for i in ra.size() - 1:
			var a: Vector3 = ra[i][0]
			var b: Vector3 = ra[i + 1][0]
			var na: Vector3 = ra[i][1]
			var nb: Vector3 = ra[i + 1][1]
			var sa: float = ra[i][2]
			var sb: float = ra[i + 1][2]
			var c: Vector3 = rb[i + 1][0]
			var d: Vector3 = rb[i][0]
			# Riser (only above the parapet's top: row 0's riser is the parapet's back, unseen).
			if k > 0:
				_lit_quad(stone, [a + Vector3(0, y0, 0), b + Vector3(0, y0, 0), b + Vector3(0, y1, 0), a + Vector3(0, y1, 0)],
						[-na, -nb, -nb, -na], [Vector2(sa, y1) / 4.0, Vector2(sb, y1) / 4.0, Vector2(sb, y0) / 4.0, Vector2(sa, y0) / 4.0], shade.darkened(0.15))
			# Tread.
			_lit_quad(stone, [a + Vector3(0, y1, 0), b + Vector3(0, y1, 0), c + Vector3(0, y1, 0), d + Vector3(0, y1, 0)], Vector3.UP,
					[Vector2(a.x, a.z) / 4.0, Vector2(b.x, b.z) / 4.0, Vector2(c.x, c.z) / 4.0, Vector2(d.x, d.z) / 4.0], shade)
		_row_of_fans(crowd, k, oa, y1, rng)
	life.at_glass([CrowdLife.REALM, CrowdLife.GREEN], _fan_light, SHADE_LAYER)
	_emit(stone, "stands", "Stands").layers = SHADE_LAYER
	_emit(crowd, "crowd", "Crowd").layers = SHADE_LAYER


## The fans of row k (#483), whose tread's front edge is `o` out from the boards at height y: shoulder to shoulder, a
## gap for the aisles and here and there an empty place. They sit on the edge of their step with their feet on the one
## below; the front row stands at the parapet, and every FRONT_EACH-th there is an animated one. Neighbours stand a hand's
## breadth one behind the other, so that their pictures never fight over a pixel.
func _row_of_fans(crowd: Pack, k: int, o: float, y: float, rng: RandomNumberGenerator) -> void:
	var ring := outline(o, 0.5, 48)
	var total: float = ring[ring.size() - 1][2]
	var light := Color.WHITE * (1.0 + BACK_ROWS * k / (ROWS - 1.0))
	var s := rng.randf() * FAN_STEP
	var j := 0
	var n := 0
	while s < total - FAN_STEP * 0.5:
		while j < ring.size() - 2 and float(ring[j + 1][2]) < s:
			j += 1
		var here := (s - float(ring[j][2])) / maxf(float(ring[j + 1][2]) - float(ring[j][2]), 1e-4)
		var p := (ring[j][0] as Vector3).lerp(ring[j + 1][0], here)
		var out := (ring[j][1] as Vector3).lerp(ring[j + 1][1], here).normalized()
		var right := Vector3.UP.cross(-out)
		s += FAN_STEP * rng.randf_range(0.88, 1.12)
		n += 1
		if _in_aisle(p, ring[j][1], o) or _in_aisle(p + right * 0.4, ring[j][1], o) or _in_aisle(p - right * 0.4, ring[j][1], o) \
				or rng.randf() < EMPTY_SEAT or ArenaCast.keep_off_castle(p, o):
			continue
		if k == 0:
			var by_fire := false
			for f in _fires:
				if Vector2(f.x - p.x, f.z - p.z).length() < 0.8:
					by_fire = true
			if by_fire:
				continue
			if n % FRONT_EACH == FRONT_EACH / 2:
				var at := p + out * 0.3 + Vector3(0, y, 0)
				life._place(at, atan2(-out.x, -out.z), ["idle", "talk", "idle_b", "wave"][n % 4], [REALM_FRONT, GREEN_FRONT],
						_fan_light(at), SHADE_LAYER, false)
				continue
		var side := CrowdLife.side_at(p.z, rng.randf())
		var cell := 7 if rng.randf() < BANNERS else rng.randi() % 7      # (the eighth of each half holds a banner)
		var big := rng.randf_range(0.94, 1.06)
		var foot := p + out * ((0.1 if k == 0 else -0.05) - (0.12 if n % 2 == 0 else 0.0) - rng.randf() * 0.03) + Vector3(0, y - FAN_FEET * big, 0)
		var w := right * FAN_CELL.x * 0.5 * big
		var h := Vector3(0, FAN_CELL.y * big, 0)
		var u0 := (cell + 8 * side) / 16.0
		var u1 := u0 + 1.0 / 16.0
		var v0 := 0.5 * side
		var v1 := v0 + 0.5 / CrowdLife.POSES
		if cell != 7 and rng.randf() < 0.5:
			var u := u0
			u0 = u1
			u1 = u
		var pts := [foot - w, foot + w, foot + w + h, foot - w + h]
		var c := light * rng.randf_range(0.8, 1.0)
		var cols := []
		for q: Vector3 in pts:
			cols.append(_firelit(q, c))
		var mark := CrowdLife.mark(rng.randf(), rng.randf(), side, k == 0, side == 1)
		crowd.quad(pts, -out, [Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, v0), Vector2(u0, v0)], cols, [mark, mark, mark, mark])


## How light it is for an animated fan at `at`, as for the painted ones.
func _fan_light(at: Vector3) -> Vector3:
	var c := _firelit(at + Vector3(0, 1.2, 0), Color.WHITE)
	var t := _mat("crowd").albedo_color.srgb_to_linear()
	return Vector3(c.r * t.r, c.g * t.g, c.b * t.b)


## A material colour that brings vertex colours held as a share of BAKE_MAX back up (they are linear light, a
## material's colour is not).
static func _baked(c: Color) -> Color:
	return (c.srgb_to_linear() * Color(BAKE_MAX, BAKE_MAX, BAKE_MAX)).linear_to_srgb()


## A quad of the stands with the braziers' firelight in its corners' colours (FIRE_*).
func _lit_quad(p: Pack, pts: Array, nrm, t: Array, c := Color.WHITE) -> void:
	var cols := []
	for q: Vector3 in pts:
		cols.append(_firelit(q, c))
	p.quad(pts, nrm, t, cols)


func _firelit(at: Vector3, c: Color) -> Color:
	var f := 0.0
	for b in _fires:
		f += pow(1.0 + at.distance_squared_to(b) / (FIRE_R * FIRE_R), -1.5)
	var k := STANDS_SHADE + FIRE_COLOR * (FIRE_AMOUNT * f)
	return Color(minf(c.r * k.r / BAKE_MAX, 1.0), minf(c.g * k.g / BAKE_MAX, 1.0), minf(c.b * k.b / BAKE_MAX, 1.0))


## The braziers' fires: spread evenly along the parapet's top, all round.
func _fire_spots() -> Array[Vector3]:
	var ring := outline(WALK + 0.25, 0.5, 48)
	var total: float = ring[ring.size() - 1][2]
	var count := int(round(total / BRAZIER_STEP))
	var out: Array[Vector3] = []
	var j := 0
	for m in count:
		var want := (m + 0.5) * total / count
		while j < ring.size() - 2 and float(ring[j + 1][2]) < want:
			j += 1
		out.append((ring[j][0] as Vector3) + Vector3(0, PARAPET_H + 1.0, 0))
	return out


## Is this point on an outline pushed out by `o` in one of the stands' aisles? They run straight up the bowl: at a few
## z on the sides, at x = 0 on the ends (up to the keep and the gatehouse), at 45 degrees round the corners.
static func _in_aisle(p: Vector3, nrm: Vector3, o: float) -> bool:
	var half := AISLE_W * 0.5
	if absf(nrm.x) > 0.999:
		for z in [-14.0, 0.0, 14.0]:                        # along the sides' straight runs, which grow with the rink
			if absf(p.z - z * Rink.SCALE) < half:
				return true
		return false
	if absf(nrm.z) > 0.999:
		return absf(p.x) < half
	var a := fposmod(atan2(nrm.z, nrm.x), PI * 0.5)
	return absf(a - PI * 0.25) * (Rink.CORNER_R + o) < half


## The fortress wall behind the top row: inner face, top walk, merlons, outer face; banners hung on the inner face.
func _wall() -> void:
	var stone := Pack.new()
	var banners := Pack.new()
	var o0 := WALK + 0.5 + ROWS * ROW_D
	var top_row := PARAPET_H + (ROWS - 1) * ROW_RISE
	var ia := outline(o0, 3.0, 16)
	var ib := outline(o0 + WALL_T, 3.0, 16)
	var dark := WALL_STONE
	for i in ia.size() - 1:
		var a: Vector3 = ia[i][0]
		var b: Vector3 = ia[i + 1][0]
		var na: Vector3 = ia[i][1]
		var nb: Vector3 = ia[i + 1][1]
		var sa: float = ia[i][2]
		var sb: float = ia[i + 1][2]
		var c: Vector3 = ib[i + 1][0]
		var d: Vector3 = ib[i][0]
		var y0 := Vector3(0, top_row, 0)
		var y1 := Vector3(0, WALL_H, 0)
		stone.quad([a + y0, b + y0, b + y1, a + y1], [-na, -nb, -nb, -na],
				[Vector2(sa, WALL_H) / 4.0, Vector2(sb, WALL_H) / 4.0, Vector2(sb, top_row) / 4.0, Vector2(sa, top_row) / 4.0], dark)
		stone.quad([a + y1, b + y1, c + y1, d + y1], Vector3.UP,
				[Vector2(a.x, a.z) / 4.0, Vector2(b.x, b.z) / 4.0, Vector2(c.x, c.z) / 4.0, Vector2(d.x, d.z) / 4.0], dark)
		stone.quad([d, c, c + y1, d + y1], [na, nb, nb, na],
				[Vector2(sa, WALL_H) / 4.0, Vector2(sb, WALL_H) / 4.0, Vector2(sb, 0) / 4.0, Vector2(sa, 0) / 4.0], dark.darkened(0.2))
	# Merlons on the inner half of the wall's top, one every 2 * MERLON.
	var ring := outline(o0 + WALL_T * 0.5, 0.5, 48)
	var total: float = ring[ring.size() - 1][2]
	var count := int(total / (MERLON * 2.0))
	var j := 0
	for m in count:
		var want := (m + 0.5) * total / count
		while j < ring.size() - 2 and float(ring[j + 1][2]) < want:
			j += 1
		var p: Vector3 = ring[j][0]
		var nrm: Vector3 = ring[j][1]
		stone.box(p + Vector3(0, WALL_H + MERLON * 0.5, 0), Vector3(MERLON, MERLON, WALL_T), Basis.looking_at(-nrm, Vector3.UP), dark, 0.25)
	# Banners on the straight runs of the wall's inner face: blue on the -z half (team 0's end), orange on +z.
	var bw := 2.6
	var bh := BANNER_H
	var btop := WALL_H - 0.4
	var spots := []
	for z in [-17.0, -9.0, -1.0 - 3.0, 3.0 + 1.0, 9.0, 17.0]:
		for side in [-1.0, 1.0]:
			spots.append([Vector3(side * (Rink.HALF_W + o0 - 0.06), 0, z * Rink.SCALE), Vector3(-side, 0, 0)])
	for x in [-3.4, 0.0, 3.4]:
		for side in [-1.0, 1.0]:
			spots.append([Vector3(x * Rink.SCALE, 0, side * (Rink.HALF_L + o0 - 0.06)), Vector3(0, 0, -side)])
	for sp in spots:
		var at: Vector3 = sp[0]
		var face: Vector3 = sp[1]
		var team := 0 if at.z < 0.0 else 1
		var right := Vector3.UP.cross(face).normalized() * (bw * 0.5)
		var u0 := 0.5 * team
		var top := at + Vector3(0, btop, 0)
		var bot := at + Vector3(0, btop - bh, 0)
		_cut_quad(banners, [bot - right, bot + right, top + right, top - right], face,      # (in strips: a goal makes them ripple)
				[Vector2(u0, 1), Vector2(u0 + 0.5, 1), Vector2(u0 + 0.5, 0), Vector2(u0, 0)], 2, 8)
		# The iron pole the banner hangs from.
		banners.quad([top - right * 1.1 + face * 0.02, top + right * 1.1 + face * 0.02, top + right * 1.1 + Vector3(0, 0.12, 0) + face * 0.02,
				top - right * 1.1 + Vector3(0, 0.12, 0) + face * 0.02], face, [Vector2(0.25, 0.01), Vector2(0.25, 0.01), Vector2(0.25, 0.01), Vector2(0.25, 0.01)])
	_emit(stone, "stone", "Wall")
	_emit(banners, "banner", "Banners")


## Braziers on the parapet all round (a Spoken Realms model, merged into one mesh) with fire cards over them.
func _braziers() -> void:
	var xforms: Array[Transform3D] = []
	var fires := Pack.new()
	var size := 0.8
	for f in _fire_spots():
		var p: Vector3 = f - Vector3(0, 1.0, 0)
		xforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), p))
		# Two crossed fire cards, set in the bowl.
		var base := p + Vector3(0, size * 0.62, 0)
		for k in 2:
			var a := PI * 0.5 * k + 0.4
			var r := Vector3(cos(a), 0, sin(a)) * 0.42
			var h := Vector3(0, 1.05, 0)
			fires.quad([base - r, base + r, base + r + h, base - r + h], Vector3(-sin(a), 0, cos(a)),
					[Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	var model := _merge_model(PROPS + "brazier.glb", xforms, "Braziers", false)
	if model == null:
		# No model: an iron bowl on a stand and glowing coals.
		var iron := Pack.new()
		var coals := Pack.new()
		for t in xforms:
			iron.tube(t.origin, t.origin + Vector3(0, 0.45, 0), 0.06, 8, IRON)
			iron.tube(t.origin + Vector3(0, 0.45, 0), t.origin + Vector3(0, 0.62, 0), 0.32, 10, IRON)
			coals.tube(t.origin + Vector3(0, 0.6, 0), t.origin + Vector3(0, 0.63, 0), 0.28, 10, Color.WHITE)
		_emit(iron, "iron", "Braziers")
		_emit(coals, "coals", "Coals")
	var fm := _emit(fires, "flame", "Fires")
	_flames.append(fm)


## The corner towers and the two end buildings: Spoken Realms Meshy models, each merged with its copies.
func _buildings() -> void:
	var o := WALK + 0.5 + ROWS * ROW_D + WALL_T * 0.5
	var hx := Rink.HALF_W - Rink.CORNER_R
	var hz := Rink.HALF_L - Rink.CORNER_R
	var towers: Array[Transform3D] = []
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var d := Vector3(sx, 0, sz).normalized()
			var at := Vector3(sx * hx, 0, sz * hz) + d * (Rink.CORNER_R + o + 1.5)
			# The model's front (its banner) faces +z: turn it to face centre ice.
			var yaw := atan2(-d.x, -d.z)
			towers.append(_place(at, yaw, 17.0))
	_dimmed(_merge_model(PROPS + "tower.glb", towers, "Towers", false))
	var back := Rink.HALF_L + o + WALL_T * 0.5
	_dimmed(_merge_model(PROPS + "keep.glb", [_place(Vector3(0, 0, -back - 6.0), 0.0, 23.0)], "Keep", false))
	_dimmed(_merge_model(PROPS + "gatehouse.glb", [_place(Vector3(0, 0, back + 7.0), PI, 21.0)], "Gatehouse", false))


## TOWER_TINT on a merged model, on copies of its materials (the file's own are shared with whatever else loads it).
static func _dimmed(mi: MeshInstance3D) -> void:
	if mi == null:
		return
	for i in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(i) as BaseMaterial3D
		if m != null:
			m = m.duplicate() as BaseMaterial3D
			m.albedo_color *= TOWER_TINT
			mi.mesh.surface_set_material(i, m)


## A placement for a model: stood at `at`, turned by `yaw`, scaled to `height` metres tall (the model's own size is read
## when merging: see _merge_model, which takes the scale as a target height in the basis' y column).
func _place(at: Vector3, yaw: float, height: float) -> Transform3D:
	var t := Transform3D(Basis(Vector3.UP, yaw), at)
	t = t.scaled_local(Vector3.ONE * height)
	return t


## Loads a GLB model and merges every placement of it into one mesh (one draw). Each placement's basis carries the
## wanted height as its scale: the model is first set on the ground and scaled to 1 m tall. Returns null if the
## model isn't there.
func _merge_model(path: String, xforms: Array[Transform3D], node_name: String, shadow: bool) -> MeshInstance3D:
	if not ResourceLoader.exists(path):
		return null
	var scene := load(path) as PackedScene
	if scene == null:
		return null
	var root := scene.instantiate() as Node3D
	var parts := []     # [arrays, material, transform]
	var box := AABB()
	var first := true
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var t := _rel_xform(mi, root)
		for s in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(s)
			var mat := mi.get_active_material(s)
			parts.append([arr, mat, t])
			for p: Vector3 in arr[Mesh.ARRAY_VERTEX]:
				var q := t * p
				if first:
					box = AABB(q, Vector3.ZERO)
					first = false
				else:
					box = box.expand(q)
	root.free()
	if parts.is_empty():
		return null
	var norm := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE / maxf(box.size.y, 1e-4)),
			Vector3.ZERO) * Transform3D(Basis.IDENTITY, -Vector3(box.get_center().x, box.position.y, box.get_center().z))
	var mesh := ArrayMesh.new()
	for part in parts:
		var arr: Array = part[0]
		var src_v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var src_n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var src_uv = arr[Mesh.ARRAY_TEX_UV]
		var src_i = arr[Mesh.ARRAY_INDEX]
		var out_v := PackedVector3Array()
		var out_n := PackedVector3Array()
		var out_uv := PackedVector2Array()
		var out_i := PackedInt32Array()
		for x in xforms:
			var full: Transform3D = x * norm * (part[2] as Transform3D)
			var nb := full.basis.inverse().transposed()
			var base := out_v.size()
			for k in src_v.size():
				out_v.append(full * src_v[k])
				out_n.append((nb * src_n[k]).normalized())
			if src_uv != null:
				out_uv.append_array(src_uv)
			if src_i != null and (src_i as PackedInt32Array).size() > 0:
				for k in (src_i as PackedInt32Array):
					out_i.append(base + k)
			else:
				for k in src_v.size():
					out_i.append(base + k)
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = out_v
		a[Mesh.ARRAY_NORMAL] = out_n
		if out_uv.size() == out_v.size():
			a[Mesh.ARRAY_TEX_UV] = out_uv
		a[Mesh.ARRAY_INDEX] = out_i
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		mesh.surface_set_material(mesh.get_surface_count() - 1, part[1])
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


static func _rel_xform(n: Node3D, root: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != root:
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t


## For tools/rink/rink_shot.gd: what tools/rink/render_shot.py needs to draw the scene as the game does besides the
## lights: the sky picture, the fog and the meshes that cast no shadow (glTF can't say so).
static func shot_info(world: Node) -> Dictionary:
	var no_shadow := []
	var shade := []
	for n in world.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if String(g.name).begins_with("HighLampHalo"):
			g.visible = false      # (glTF has neither its added light nor its turning to the camera: a brown disc)
			continue
		if g.layers == SHADE_LAYER:
			shade.append(String(g.name))
		if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			no_shadow.append(String(g.name))
	var c := FOG_COLOR
	var density := FOG_DENSITY
	var sky := TEX + "sky.jpg"
	# Another arena (the tavern, #51) says its own: shot_env() -> {sky (a res:// path or ""), fog_color, fog_density}.
	for n in world.find_children("*", "RinkView", true, false):
		if n.has_method("shot_env"):
			var e: Dictionary = n.call("shot_env")
			sky = String(e.get("sky", ""))
			c = e.get("fog_color", c)
			density = float(e.get("fog_density", density))
	# The environment's picture settings and the skaters' edge light (#472), for tools/rink/light_shot.py.
	var look := {}
	for n in world.find_children("*", "WorldEnvironment", true, false):
		var e := (n as WorldEnvironment).environment
		look = {"tone": "agx" if e.tonemap_mode == Environment.TONE_MAPPER_AGX else "filmic", "white": e.tonemap_white,
			"exposure": e.tonemap_exposure, "glow": e.glow_intensity, "glow_bloom": e.glow_bloom,
			"glow_threshold": e.glow_hdr_threshold, "edge": SkaterLight.info(), "shaded": 0.0,
			"sky": e.background_energy_multiplier, "contrast": e.adjustment_contrast if e.adjustment_enabled else 1.0,
					"saturation": e.adjustment_saturation if e.adjustment_enabled else 1.0, "back": [e.background_color.r, e.background_color.g, e.background_color.b]}
	return {"shade": shade, "look": look, "sky": ProjectSettings.globalize_path(sky) if sky != "" and FileAccess.file_exists(sky) else "",
		"far": 500.0, "no_shadow": no_shadow,
		"fog": {"color": [c.r, c.g, c.b], "density": density, "height": -1000.0, "height_density": 0.0},
		"ice": _ice_info()}


## The lights of `world` for the picture tools' json, taken out of the scene (the exporter would write them too): what
## tools/rink/render_shot.py and tools/rink/light_shot.py rebuild. An effect's light that is off is left out (#173).
static func shot_lights(world: Node) -> Array:
	var lights := []
	for n in world.find_children("*", "Light3D", true, false):
		var l := n as Light3D
		if not l.is_visible_in_tree():
			continue
		var d := {"name": String(l.name), "pos": [l.global_position.x, l.global_position.y, l.global_position.z],
			"color": [l.light_color.r, l.light_color.g, l.light_color.b], "energy": l.light_energy,
			"specular": l.light_specular, "shadow": l.shadow_enabled, "shadow_opacity": l.shadow_opacity}
		var f := -l.global_basis.z
		if l is DirectionalLight3D:
			d["type"] = "sun"
			d["dir"] = [f.x, f.y, f.z]
			if l.light_cull_mask == SkaterView.LIGHT_LAYER:
				d["skaters"] = true     # #327: the skater fill, lights only the skaters
		elif l is SpotLight3D:
			d["type"] = "spot"
			d["dir"] = [f.x, f.y, f.z]
			d["range"] = (l as SpotLight3D).spot_range
			d["angle"] = (l as SpotLight3D).spot_angle
		else:
			d["type"] = "omni"
			d["range"] = (l as OmniLight3D).omni_range
			d["decay"] = (l as OmniLight3D).omni_attenuation
		lights.append(d)
		l.get_parent().remove_child(l)
		l.free()
	return lights


## The skater fill (#327; FILL_*): directional lights, a warm and a cool side and the ice's from below, that only light what is on
## SkaterView.LIGHT_LAYER. Every arena adds them under its own sun, each in its own colour.
static func skater_fill(parent: Node, warm: Color, cool: Color) -> void:
	for f in [[FILL_WARM_FROM, warm, FILL_WARM], [FILL_COOL_FROM, cool, FILL_COOL], [Vector3.DOWN, ICE_GLOW, FILL_ICE]]:
		var l := DirectionalLight3D.new()
		l.name = "SkaterFill"
		l.basis = Basis.looking_at(-(f[0] as Vector3), Vector3.UP if absf((f[0] as Vector3).x) > 0.1 else Vector3.BACK)
		l.light_color = f[1]
		l.light_energy = f[2]
		l.light_specular = FILL_SPECULAR
		l.light_cull_mask = SkaterView.LIGHT_LAYER
		l.shadow_enabled = false
		parent.add_child(l)


## For render_shot.py (#185): the ice look and its parameters (colours as linear [r, g, b], as the shader sees them),
## so tools/rink/ice_bake.py can paint what ice.gdshader draws.
static func _ice_info() -> Dictionary:
	var look := ice_look()
	if not ICE_LOOKS.has(look):
		return {"look": "classic"}
	var prm := {}
	var src := ice_params(look)
	for k in src:
		var v = src[k]
		if v is Color:
			var l := (v as Color).srgb_to_linear()
			prm[k] = [l.r, l.g, l.b]
		elif v is Vector4:
			prm[k] = [v.x, v.y, v.z, v.w]
		else:
			prm[k] = float(v)
	return {"look": look, "params": prm, "tex": ProjectSettings.globalize_path(TEX)}
