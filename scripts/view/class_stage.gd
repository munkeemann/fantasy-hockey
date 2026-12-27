class_name ClassStage
extends JoinStage
## The compendium's 3D figure: one class at a time, turning slowly, on nothing but the page. The join screen's stage
## (JoinStage: models read in the background, put together once and kept, all of it gone with the stage) with two spots on
## one place: 0 the Realm's body in team 0's colour, 1 the Greenskins' in team 1's. Both are kept ready, and only the one
## picked (side) is drawn, so switching is instant.
##
## It is drawn in a world of its own (easel(): a see-through SubViewport with its own warm light, #286), not in the arena,
## so the book shows round it and no arena light falls on it. Compendium draws that picture over the parchment.
##
## Game owns one while the compendium is open (Game.show_class_stage); Compendium says what stands there (show_class),
## and turns it by hand (turn_by: a drag of the mouse, the right stick). Left alone for a moment it turns by itself.

const VIEW := Vector2(432, 620)   # the picture, canvas units
const EYE := Vector3(-7.8, 1.55, 0.0)   # the camera, the skater at the middle of the world
const EYE_FOV := 22.0          # degrees up and down
const FEET := 0.8              # the skater's feet are this far from the picture's middle to its bottom edge
const LEAN := 0.3             # m the skater stands behind the middle it turns round: between it and its blade, so both stay in the arch
const TALL := 1.9              # m: one shorter than this is drawn larger, up to SMALL times
const SMALL := 1.18
const SHARP := 2.0             # at most this many pixels a canvas unit
const SPIN := 0.45             # rad/s it turns by itself
const REST := 2.5              # s after a hand's turn before it does again

var side := 0                  # the faction shown: 0 the Realm's body, 1 the Greenskins'
var shown := true              # off: nobody (the compendium's How to play)
var yaw := -PI * 0.5 - 0.35    # which way the skater faces (-PI / 2: straight at the camera)
var world_env: WorldEnvironment
var _near := 1.0               # how much larger than a tall one the class is drawn
var _shade: MeshInstance3D     # the shadow at its feet
var _still := 0.0              # s left before it turns by itself


func _init() -> void:
	name = "ClassStage"


## The viewport it stands in, with a world of its own: put that in the tree, and free that.
func easel() -> SubViewport:
	var v := SubViewport.new()
	v.name = "Easel"
	v.own_world_3d = true
	v.transparent_bg = true
	Graphics.fit(v, false)   # (#549: 4x, or as the quality has it)
	v.size = Vector2i(VIEW)
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	v.add_child(self)
	return v


## k: pixels of the window a canvas unit (the picture is drawn as sharp as the window shows it).
func sharpen(k: float) -> void:
	var v := get_viewport() as SubViewport
	var want := Vector2i(VIEW * clampf(k, 0.5, SHARP))
	if v != null and v.size != want:
		v.size = want
	if v != null:
		v.render_target_update_mode = SubViewport.UPDATE_ALWAYS if shown else SubViewport.UPDATE_DISABLED


func _ready() -> void:
	cam = Camera3D.new()
	cam.name = "ClassCam"
	cam.near = 0.1
	cam.far = 500.0
	cam.cull_mask = DevOverlay.mask_for(-1)
	add_child(cam)
	_frame(VIEW.x / VIEW.y)
	cam.make_current()
	# Candlelight from the upper left, a paler light from the page itself.
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.9, 0.76)
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	world_env = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.88, 0.7)
	key.light_energy = 1.5
	add_child(key)
	key.look_at_from_position(Vector3(-5.0, 5.0, -4.0), Vector3(0.0, 1.0, 0.0))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = load(CompendiumArt.TOME + "shade.png") as Texture2D
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.7, 1.7)
	_shade = MeshInstance3D.new()
	_shade.name = "FigureShade"
	_shade.mesh = plane
	_shade.material_override = mat
	add_child(_shade)
	for t in 2:
		_add_spot(t, Vector3.ZERO, yaw)


func _frame(aspect: float) -> void:
	if is_equal_approx(aspect, _aspect) or aspect <= 0.0:
		return
	_aspect = aspect
	var t := tan(deg_to_rad(EYE_FOV) * 0.5) / _near
	var pitch := atan(EYE.y / -EYE.x) - atan(FEET * t)
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.fov = rad_to_deg(atan(t)) * 2.0
	cam.position = EYE
	cam.rotation = Vector3(-pitch, -PI * 0.5, 0.0)


## The class to stand there, in both factions' bodies (each in its default skin, #361).
func show_class(role: String) -> void:
	var list := []
	for f in UiText.faction_ids().slice(0, 2):
		list.append({"look": Skins.default_of("%s_%s" % [f, role]), "hand": 1.0, "light": 1.0})
	set_spots(list)


## Turned by hand: radians, + turns its near side to the right of the picture.
func turn_by(rad: float) -> void:
	if rad != 0.0:
		yaw = wrapf(yaw + rad, -PI, PI)
		_still = REST


func tick(dt: float) -> void:
	_still = maxf(_still - dt, 0.0)
	if _still <= 0.0:
		yaw = wrapf(yaw + SPIN * dt, -PI, PI)
	for s in spots:
		var sk: Skater = s.sk
		sk.facing = yaw
		sk.vel = sk.forward() * IDLE_SPEED
		sk.pos = sk.forward() * -LEAN
	super(dt)
	_shade.visible = false
	for i in spots.size():
		var s: Dictionary = spots[i]
		var on := is_up(i) and shown and i == side
		(s.ring as Node3D).visible = false   # (the join screen's glow: no ice here)
		if s.view == null:
			continue
		var v: SkaterView = s.view
		v.visible = on
		v._ring.visible = false   # (nor the match's ring in the team's colour)
		if on:
			_shade.visible = true
			_shade.position = (s.sk as Skater).pos + Vector3(0.0, 0.005, 0.0)
			var near := clampf(TALL / maxf(float(s.top), 0.5), 1.0, SMALL)
			if not is_equal_approx(near, _near):
				_near = near if now else lerpf(_near, near, minf(dt * 8.0, 1.0))
				_aspect = 0.0   # (framed again next frame)


## Spot i's body is the class asked for (a moment after picking one, the model is still being read).
func is_up(i: int) -> bool:
	return String(spots[i].look) != "" and spots[i].shown == spots[i].look
