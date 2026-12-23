class_name JoinStage
extends Node3D
## The join screen's 3D stage (#251, the owner: "have them in-game at center ice though and load the actual models. let
## players enter the game, choose a side, select a spot, then cycle between classes"): eight skaters standing on the
## arena's own ice at centre ice, team 0's on the left of the red line and team 1's on the right, facing each other, with
## a camera on them from the -x side (so the red line runs down the middle of the picture, as in the mock-up).
##
## Game owns one while the join screen is up (Game._open_stage / _close_stage) and hands it who stands where
## (set_spots, from _refresh_lobby); Menus lays the planks and tags over it (feet() and head() are where each skater is on
## the screen). Everything drawn is the match's own: SkaterView models in their faction's look and their side's colour,
## with their sticks, the ring under each (a person's gets a second, glowing one), and whatever arena Game has up.
##
## Spots: place 0, 1, 2 are the side's three skaters (the outer one nearest the camera, the inner one furthest), place 3
## its goalie, at the back on the outside.
##
## Light on the menu: a look's model and its uniform's picture are read from disk in the background (ResourceLoader's
## threads) and the picture's mipmaps made by a worker thread (which must never load or touch a texture: those wait for
## the main thread, and leaving the screen waits for the worker, so the game would hang); until it's ready the old model stays up (the planks have changed already), at
## most one model is put together a frame, and one put together once is kept (_kept) for when the class comes round
## again. The rest of the classes are read one at a time once the eight on the ice are there. All of it goes with the
## stage. Headless tools step with `now` on: everything at once.
##
## The compendium's stage (ClassStage, class_stage.gd) is this one with two spots and a camera of its own.

const PLACES := 4
## Each place's spot as [metres from the camera along the ice, where across the picture it is: 0 the red line, 1 the
## picture's edge]; team 1's are the same mirrored.
const SPOTS := [[7.4, 0.68], [8.9, 0.42], [10.7, 0.18], [11.9, 0.88]]
const CAM_X := -11.0           # the camera: inside the boards on the -x side ...
const CAM_H := 2.0             # ... at a tall skater's eye height ...
const HORIZON := 0.335         # ... the horizon this far down the picture
const FOV := 40.0              # degrees up and down on a 16:9 picture (a taller one keeps the width, a wider one the height)
const TURN := 0.5             # radians each turns from the skater across from it toward the camera
const GOALIE_TURN := 0.85
const IDLE_SPEED := 0.5        # m/s the views are told: enough for the gliding stance (knees bent, the blade on the ice)
const DIR := SkaterView.DIR

var cam: Camera3D
var now := false               # tools: load and build at once, no waiting on threads
var spots: Array[Dictionary] = []   # team * 4 + place: {look, hand, light, view, shown, sk, ring, top: its head's height}
var builds := 0                # models put together so far (tools: the cache works)
var _kept := {}                # "look|team" -> SkaterViews put together and not on the ice now (out of the tree)
var _files := {}               # path -> the model or uniform picture once read (held, so it stays in the cache)
var _reading := {}             # path -> true while it is being read
var _painting := {}            # "look|team" -> the worker task preparing its uniform
var _pictures := {}            # "look|team" -> the uniform's Image (the worker's until its task is done)
var _aspect := 0.0
var _t := 0.0
var _glow_tex: Texture2D       # the rings' picture (not static: that would outlive the renderer at exit)


func _init() -> void:
	name = "JoinStage"


func _ready() -> void:
	cam = Camera3D.new()
	cam.name = "StageCam"
	cam.near = 0.1
	cam.far = 500.0
	cam.cull_mask = DevOverlay.mask_for(-1)
	add_child(cam)
	_frame(16.0 / 9.0)
	cam.make_current()
	_lamp(Vector3(CAM_X + 2.0, 4.2, 0.0))
	for i in PLACES * 2:
		_add_spot(i / PLACES, spot_pos(i / PLACES, i % PLACES), _facing(i / PLACES, i % PLACES), i % PLACES == 3)


func _lamp(at: Vector3) -> void:
	# A soft lamp by the camera: the arenas' own light comes from high up and behind, so faces would be dark.
	var lamp := OmniLight3D.new()
	lamp.name = "StageLamp"
	lamp.position = at
	lamp.omni_range = 17.0
	lamp.omni_attenuation = 0.8
	lamp.light_color = Color(1.0, 0.95, 0.88)
	lamp.light_energy = 2.2
	lamp.light_specular = 0.2
	lamp.shadow_enabled = false
	add_child(lamp)


## One more spot to stand a skater on (its ring too): its side, where, which way it faces, in goal or not.
func _add_spot(team: int, at: Vector3, facing: float, goal: bool = false) -> void:
	var sk := Skater.new()
	sk.id = spots.size()
	sk.team = team
	sk.pos = at
	sk.facing = facing
	sk.vel = sk.forward() * IDLE_SPEED
	var ring := _glow_ring(RinkView.team_color(team))
	ring.position = sk.pos + Vector3(0.0, 0.012, 0.0)
	add_child(ring)
	spots.append({"look": "", "hand": 1.0, "light": 0.0, "view": null, "shown": "", "sk": sk, "ring": ring,
			"top": 0.0, "goal": goal})


func _exit_tree() -> void:
	for key in _painting:
		WorkerThreadPool.wait_for_task_completion(_painting[key])   # (every task has to be waited for, to free it)
	_painting.clear()
	for path in _reading:
		ResourceLoader.load_threaded_get(path)   # (one asked for and never fetched would stay in memory)
	_reading.clear()
	for key in _kept:
		for v in _kept[key]:
			(v as Node).free()   # (out of the tree, so nothing else would)
	_kept.clear()


## Where a place's skater stands, on the ice. The camera looks along +x: -z (team 0's end) is on its left.
static func spot_pos(team: int, place: int) -> Vector3:
	var s: Array = SPOTS[place]
	var half_w := tan(deg_to_rad(FOV) * 0.5) * 16.0 / 9.0
	var z: float = float(s[0]) * half_w * float(s[1])
	return Vector3(CAM_X + float(s[0]), 0.0, -z if team == 0 else z)


static func _facing(team: int, place: int) -> float:
	var turn := GOALIE_TURN if place == 3 else TURN
	return -turn if team == 0 else PI + turn


## The camera for a picture this wide to its height: pitched so the horizon sits HORIZON down it.
func _frame(aspect: float) -> void:
	if is_equal_approx(aspect, _aspect) or aspect <= 0.0:
		return
	_aspect = aspect
	var t := tan(deg_to_rad(FOV) * 0.5)
	if aspect < 16.0 / 9.0:
		t *= (16.0 / 9.0) / aspect   # (the same width of ice, more above and below)
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.fov = rad_to_deg(atan(t)) * 2.0
	cam.position = Vector3(CAM_X, CAM_H, 0.0)
	cam.rotation = Vector3(-atan((1.0 - 2.0 * HORIZON) * t), -PI * 0.5, 0.0)


## Who stands where: team * 4 + place -> {look ("realm_ranger"), hand (+1 right, -1 left), light (0..1: how bright the
## glowing ring round it is: a person's, a spot someone could take, a bot someone's cursor is on)}.
func set_spots(list: Array) -> void:
	for i in mini(list.size(), spots.size()):
		var s: Dictionary = spots[i]
		var d: Dictionary = list[i]
		s.look = String(d.look)
		s.hand = float(d.get("hand", 1.0))
		s.light = float(d.get("light", 0.0))
		if now:
			_read(DIR + Settings.model_of(s.look) + ".glb", true)
			_show(i)


## Every drawn frame: brings in what is ready, then poses the views.
func tick(dt: float) -> void:
	_t += dt
	var size := get_viewport().get_visible_rect().size
	_frame(size.x / maxf(size.y, 1.0))
	if not cam.current:
		cam.make_current()
	_load()
	for i in spots.size():
		var s: Dictionary = spots[i]
		var ring: MeshInstance3D = s.ring
		ring.visible = float(s.light) > 0.0
		if ring.visible:
			var m := ring.material_override as StandardMaterial3D
			m.albedo_color.a = float(s.light) * (0.85 + 0.15 * sin(_t * 3.0))
		var v: SkaterView = s.view
		if v == null:
			continue
		var sk: Skater = s.sk
		sk.look = v.base_look
		sk.stick_side = s.hand
		if bool(s.goal):
			sk.state = Skater.State.GOALIE
			sk.vel = Vector3.ZERO
		v.sync(sk, dt)
		var top := v.head_top()
		s.top = top if now or float(s.top) <= 0.0 else lerpf(s.top, top, minf(dt * 2.0, 1.0))   # (no bobbing tags)


## A skater's feet, or the top of its head, on the screen (canvas units).
func feet(team: int, place: int) -> Vector2:
	return cam.unproject_position(spot_pos(team, place))


func head(team: int, place: int) -> Vector2:
	var top := float(spots[team * PLACES + place].top)
	return cam.unproject_position(spot_pos(team, place) + Vector3(0.0, top if top > 0.0 else 2.1, 0.0))


# --- the models ---

func _load() -> void:
	var waiting := false
	var built := false
	for i in spots.size():
		var s: Dictionary = spots[i]
		if s.look == "" or s.shown == s.look:
			continue
		waiting = true
		if not built and _ready_to_show(String(s.look), _team(i)):
			_show(i)
			built = true   # one a frame
	for path in _reading.keys():
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_files[path] = ResourceLoader.load_threaded_get(path)
			_reading.erase(path)
	for key in _painting.keys():
		if WorkerThreadPool.is_task_completed(_painting[key]):
			WorkerThreadPool.wait_for_task_completion(_painting[key])
			_painting.erase(key)
	if waiting or not _reading.is_empty() or not _painting.is_empty() or now:
		return
	# Everyone is on the ice: read the classes nobody stands as yet, one at a time, so cycling finds them ready.
	var seen: Array[String] = []
	for i in spots.size():
		var f := String(spots[i].look).get_slice("_", 0)
		if f == "" or f in seen:
			continue
		seen.append(f)
		for role in UiText.classes():
			if not _ready_to_show(Skins.default_of("%s_%s" % [f, role]), _team(i)):   # (#361: the skin a bot wears)
				return


func _team(i: int) -> int:
	return (spots[i].sk as Skater).team


## Asks for a look's model and its uniform in this side's colour; true once both are there.
func _ready_to_show(look: String, team: int) -> bool:
	if now:
		return true
	look = Settings.model_of(look)   # (the low-poly one with the Developer page's Character models, #503)
	_read(DIR + look + ".glb", false)
	var key := "%s|%d" % [look, team]
	if not SkaterView.has_uniform(look, team):
		var path := SkaterView.uniform_path(look, team)
		if path == "":
			SkaterView.keep_uniform(look, team, null)
		elif _painting.has(key):
			return false
		elif _pictures.has(key):
			SkaterView.keep_uniform(look, team, _pictures[key])
			_pictures.erase(key)
		elif _files.get(path) is Texture2D:
			var img: Image = (_files[path] as Texture2D).get_image()
			if img == null:
				return false   # (read, but the renderer hasn't got it yet, seen headless: the next frame)
			_pictures[key] = img
			_painting[key] = WorkerThreadPool.add_task(func() -> void: SkaterView.mipmapped(img))
			_files.erase(path)
			return false
		elif _files.has(path):
			SkaterView.keep_uniform(look, team, null)   # (it couldn't be read)
		else:
			_read(path, false)
			return false
	return _files.has(DIR + look + ".glb")


func _read(path: String, at_once: bool) -> void:
	if _files.has(path) or _reading.has(path):
		return
	if not ResourceLoader.exists(path):
		_files[path] = null   # (SkaterView stands a capsule there)
	elif at_once:
		_files[path] = load(path)
	elif ResourceLoader.load_threaded_request(path) == OK:
		_reading[path] = true
	else:
		_files[path] = null


## Puts spot i's look on the ice: one put together before, else a new one. The old one is kept.
func _show(i: int) -> void:
	var s: Dictionary = spots[i]
	if s.shown == s.look or s.look == "":
		return
	var team := _team(i)
	if s.view != null:
		var old: SkaterView = s.view
		remove_child(old)
		_kept.get_or_add("%s|%d" % [s.shown, team], []).append(old)
	var pool: Array = _kept.get("%s|%d" % [s.look, team], [])
	var v: SkaterView
	if pool.is_empty():
		v = SkaterView.new()
		v.name = "SkaterView"     # (#327: the picture tools light it with the skater fill by its name)
		add_child(v)
		v.setup(s.look, team, UiTheme.team_3d(team))
		builds += 1
	else:
		v = pool.pop_back()
		add_child(v)
	s.view = v
	s.shown = s.look


## A person's ring: a flat disc of light on the ice, bright at the rim, round the ring every skater has.
func _glow_ring(c: Color) -> MeshInstance3D:
	var q := PlaneMesh.new()
	q.size = Vector2(2.5, 2.5)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = _glow()
	m.albedo_color = c.lerp(Color.WHITE, 0.25)
	var mi := MeshInstance3D.new()
	mi.name = "Glow"
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## The glow's picture: how bright it is from the middle (0) to the edge (1). Made once a stage.
func _glow() -> Texture2D:
	if _glow_tex == null:
		const N := 128
		var img := Image.create_empty(N, N, false, Image.FORMAT_RGBA8)
		for y in N:
			for x in N:
				var r := Vector2(x + 0.5 - N * 0.5, y + 0.5 - N * 0.5).length() / (N * 0.5)
				var a := 0.1 * smoothstep(0.0, 0.5, r) * (1.0 - smoothstep(0.8, 1.0, r))
				a += 0.4 * smoothstep(0.55, 0.78, r) * (1.0 - smoothstep(0.78, 1.0, r))
				a += 0.6 * clampf(1.0 - absf(r - 0.78) / 0.035, 0.0, 1.0)
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(a, 0.0, 1.0)))
		img.generate_mipmaps()
		_glow_tex = ImageTexture.create_from_image(img)
	return _glow_tex
