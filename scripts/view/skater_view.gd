class_name SkaterView
extends Node3D
## A skater (or goalie) on the ice: the Spoken Realms character on skates with its stick, gloves and shoulder pads
## in the team colour, a coloured ring under it, its clips driven from the sim's VIEW fields (scripts/sim/skater.gd).
##
## The models are built by tools/skaters/build_all.py (assets/skaters/<look>.glb): every clip is authored with the
## stick on the character's left (+x in model space) and the blade at Skater.blade(); a skater whose blade is on the
## other side is drawn mirrored. Missing asset: a capsule in the team colour, so the game never breaks.
##
## Clips: idle, skate_glide and skate_stride (phase-locked to Skater.stride, blended in by push), crossover /
## crossover_r (carving to its left / right), and one action at a time over the top (the state's clip, cross-faded):
## hockey_stop, shoot_windup (scrubbed by charge; also as a spin with a shot queued ends, #29), shoot_release,
## one_timer_ready, check, deke / deke_l, spin / spin_r, poke, fall, getup, celebrate, goalie_stance, goalie_butterfly,
## goalie_save / goalie_save_r.

const DIR := "res://assets/skaters/"
const LEAN_MAX := 0.30                 # radians the body tips into a full carve
const FADE := 9.0                      # blend weights move this fast (per second)
const ACT_FADE := 0.10                 # seconds to cross-fade from one action clip to the next
const RELEASE_HIT := 0.14              # where shoot_release's blade meets the puck (the sim's SHOOT starts there)
const SPIN_CLIP_TURN := 0.62 / 0.7    # the spin clip has turned the full circle this far through (skate_poses.py)
const SPIN_WINDUP := 0.6               # a spin with a shot queued (#29) shows the wind-up from this far through it
const SAVE_TIME := 0.45                # a goalie's SAVE before it settles again (goalie.gd)
const TWIN := {"spin": "spin_r", "spin_r": "spin", "deke": "deke_l", "deke_l": "deke",
		"goalie_save": "goalie_save_r", "goalie_save_r": "goalie_save"}
const RING_R := {"heavy": 0.62, "medium": 0.58, "light": 0.52, "goalie": 0.9}

var look := ""
var team := 0
var color := Color.WHITE
var fallback := false                  # true when the model could not be loaded (a capsule stands in)

var _lean_node: Node3D                 # tips into carves
var _mirror_node: Node3D               # scale.x = -1 for a blade on the other side
var _model: Node3D
var _tree: AnimationTree
var _player: AnimationPlayer
var _ring: MeshInstance3D
var _spray: CPUParticles3D
var _len := {}                         # clip -> seconds
var _w := {"move": 0.0, "stride": 0.0, "cross": 0.0, "act": 0.0, "slot": 0.0}
var _t := {"idle": 0.0, "glide": 0.0, "cross": 0.0, "loop": 0.0}
var _slot_clip := ["", ""]             # the action clip in slot a / b
var _slot_t := [0.0, 0.0]
var _slot := 0                         # the slot playing now
var _cross_clip := ""
var _mirror := 1.0
var _flipped := false                  # the stick changed sides this frame
var _goalie := false                   # a goalie look: its goalie clips hold the stick in the right (blocker) hand,
                                       # the catching glove on the left; every other clip holds it on the left
var _lean := 0.0
var _last_state := -1
var _last_action := ""

static var _team_mats := {}
static var _uniform_mats := {}


## Builds the model, stick, skates and team colour for look ("realm_heavy", "greenskins_goalie" ...).
func setup(p_look: String, p_team: int, p_color: Color) -> void:
	look = p_look
	team = p_team
	color = p_color
	_goalie = look.ends_with("goalie")
	for c in get_children():
		c.queue_free()
	_lean_node = Node3D.new()
	_lean_node.name = "Lean"
	add_child(_lean_node)
	_mirror_node = Node3D.new()
	_mirror_node.name = "Body"
	_lean_node.add_child(_mirror_node)
	_build_ring()
	_build_spray()
	var path := DIR + look + ".glb"
	var scene: PackedScene = load(path) if ResourceLoader.exists(path) else null
	if scene == null:
		_build_fallback()
		return
	_model = scene.instantiate()
	_mirror_node.add_child(_model)
	_player = _find(_model, "AnimationPlayer") as AnimationPlayer
	if _player == null:
		return
	_player.active = false
	for clip in _player.get_animation_list():
		_len[String(clip)] = _player.get_animation(clip).length
	_tint(_model)
	_build_tree()


## Every rendered frame: where it is and what it is doing, from the sim's VIEW fields.
func sync(s: Skater, dt: float) -> void:
	position = s.pos
	rotation = Vector3(0.0, s.facing, 0.0)
	var model_x := Vector3(cos(s.facing), 0.0, -sin(s.facing))      # the model's +x (its left) in the world
	var sim_x := signf(s.right().dot(model_x))                         # the sim's "right" along the model's +x
	if sim_x == 0.0:
		sim_x = 1.0
	var side := s.right().dot(model_x) * s.stick_side                # the blade's side (in a spin blade() goes round)
	var held := 1.0          # the side the clip holds the stick: +1 the character's left
	if _goalie and s.state in [Skater.State.GOALIE, Skater.State.BUTTERFLY, Skater.State.SAVE]:
		held = -1.0
	var m := -1.0 if side * held < -0.01 else 1.0
	_flipped = m != _mirror
	_mirror = m
	_mirror_node.scale = Vector3(_mirror, 1.0, 1.0)
	var lean_x := s.lean * sim_x                                       # + carving toward the model's +x
	var lean_to := lean_x if s.state == Skater.State.SKATE else 0.0
	_lean = move_toward(_lean, lean_to, dt * 4.0)
	_lean_node.rotation = Vector3(0.0, 0.0, -_lean * LEAN_MAX)
	_update_ring(s)
	if s.state != _last_state:
		if s.state == Skater.State.STOP and _spray != null:
			_spray.amount = 28
			_spray.restart()
		_last_state = s.state
	if _tree == null:
		_fallback_pose(s)
		return
	_drive(s, dt, lean_x, sim_x)
	if s.state == Skater.State.SPIN:
		# The spin clip turns the body (and the stick) round by itself; while it is still fading in (or, with a shot
		# queued, fading out under the wind-up: #29), the model turns the rest of the sim's spin_turn so the blade
		# stays on the puck.
		var shown := 0.0
		for k in 2:
			if _slot_clip[k] == "spin" or _slot_clip[k] == "spin_r":
				shown += _w.act * (_w.slot if k == 1 else 1.0 - _w.slot)
		rotation.y = s.facing + s.spin_turn() * (1.0 - shown)


# ---------------------------------------------------------------- the clips
func _drive(s: Skater, dt: float, lean_x: float, sim_x: float) -> void:
	var speed := Vector2(s.vel.x, s.vel.z).length()
	var action := ""
	var at := 0.0
	var loop_t: float = _t.loop
	_t.loop += dt
	match s.state:
		Skater.State.STOP:
			action = "hockey_stop"
			at = s.state_t
		Skater.State.SHOOT:
			action = "shoot_release"
			at = RELEASE_HIT + s.state_t * (_clip_len(action) - RELEASE_HIT) / Match.SHOOT_TIME
		Skater.State.CHECK:
			action = "check"
			at = _fit(action, s.state_t, Match.CHECK_TIME)
		Skater.State.DEKE:
			action = "deke_l" if s.deke_dir * sim_x * _mirror > 0.0 else "deke"
			at = _fit(action, s.state_t, Match.DEKE_TIME)
		Skater.State.SPIN:
			action = "spin" if s.deke_dir * sim_x * _mirror > 0.0 else "spin_r"
			at = _spin_at(action, s)
			if s.spin_shot and s.state_t >= Match.SPIN_TIME * SPIN_WINDUP and s.has_puck:
				# #29: a shot queued in the spin: the wind-up comes in as the spin finishes, so the shot (SHOOT,
				# shoot_release) visibly comes out of it; sync() turns the model the rest of the way round.
				action = "shoot_windup"
				var power := s.charge if s.charge >= 0.0 else 0.8
				at = clampf(maxf(power, Match.SPIN_SHOT_FLOOR), 0.0, 1.0) * _clip_len("shoot_windup") * 0.92
		Skater.State.POKE:
			action = "poke"
			at = _fit(action, s.state_t, Match.POKE_TIME)
		Skater.State.DOWN:
			action = "fall"
			at = s.state_t
		Skater.State.GETUP:
			action = "getup"
			at = _fit(action, s.state_t, Match.GETUP_TIME)
		Skater.State.GOALIE:
			action = "goalie_stance"
			at = fmod(loop_t, _clip_len("goalie_stance"))
		Skater.State.BUTTERFLY:
			action = "goalie_butterfly"
			at = s.state_t
		Skater.State.SAVE:
			if absf(s.save_dir) < 0.3:
				action = "goalie_butterfly"
			else:
				action = "goalie_save" if s.save_dir * sim_x * _mirror > 0.0 else "goalie_save_r"
			at = _fit(action, s.state_t, SAVE_TIME) if action != "goalie_butterfly" else s.state_t
		Skater.State.CELEBRATE:
			action = "celebrate"
			at = fmod(s.state_t, _clip_len("celebrate"))
		_:
			if s.charge >= 0.0 and s.has_puck:
				action = "shoot_windup"
				at = clampf(s.charge, 0.0, 1.0) * _clip_len("shoot_windup") * 0.92
			elif s.one_timer or (s.charge >= 0.0 and not s.has_puck):
				action = "one_timer_ready"
				at = fmod(loop_t, _clip_len("one_timer_ready"))
	if not _len.has(action):
		action = ""
	# the action: a new clip goes into the other slot and fades in
	if action != "":
		if _flipped and TWIN.get(_slot_clip[_slot], "") == action:
			_slot_clip[_slot] = action          # the same move seen in the mirror: swapped in place, no fade
			_set_slot_anim(_slot, action)
		elif action != _slot_clip[_slot]:
			_slot = 1 - _slot
			_slot_clip[_slot] = action
			_set_slot_anim(_slot, action)
			if _w.act < 0.02:
				# the last action had faded out: the new one fades in from the skating, not through the last one's
				# final frame (#38: a deke after a shot lifted the blade 20 cm off the puck on the way in)
				_w.slot = float(_slot)
		_slot_t[_slot] = clampf(at, 0.0, _clip_len(action))
	var fast := ACT_FADE * (0.5 if action == "shoot_release" else 1.0)
	_w.slot = move_toward(_w.slot, float(_slot), dt / fast)
	_w.act = move_toward(_w.act, 1.0 if action != "" else 0.0, dt / (ACT_FADE * 1.5))
	_last_action = action
	# skating underneath: idle when still, glide, the stride by push, crossovers in hard carves
	var moving := speed > 0.4 or s.push > 0.05
	_w.move = move_toward(_w.move, 1.0 if moving else 0.0, dt * 3.0)
	_w.stride = move_toward(_w.stride, clampf(s.push * 1.6, 0.0, 1.0), dt * FADE * 0.6)
	var want_cross := s.crossover and s.state == Skater.State.SKATE
	_w.cross = move_toward(_w.cross, 1.0 if want_cross else 0.0, dt * 5.0)
	if want_cross:
		var c := "crossover" if lean_x * _mirror > 0.0 else "crossover_r"
		if c != _cross_clip and _len.has(c):
			_cross_clip = c
			(_tree.tree_root as AnimationNodeBlendTree).get_node(&"cross").animation = StringName(c)
	_t.idle = fmod(_t.idle + dt, _clip_len("idle"))
	_t.glide = fmod(_t.glide + dt, _clip_len("skate_glide"))
	_t.cross = fmod(_t.cross + dt * clampf(speed / 7.0, 0.6, 1.5), _clip_len(_cross_clip if _cross_clip != "" else "crossover"))
	var p := "parameters/"
	_tree.set(p + "idle_t/seek_request", _t.idle)
	_tree.set(p + "glide_t/seek_request", _t.glide)
	# the clip's left push starts at 0; seen in the mirror that's the right foot, so it runs half a cycle on
	var phase := s.stride + (0.5 if _mirror < 0.0 else 0.0)
	_tree.set(p + "stride_t/seek_request", fposmod(phase, 1.0) * _clip_len("skate_stride"))
	_tree.set(p + "cross_t/seek_request", _t.cross)
	_tree.set(p + "act0_t/seek_request", _slot_t[0])
	_tree.set(p + "act1_t/seek_request", _slot_t[1])
	_tree.set(p + "loco/blend_amount", _w.stride)
	_tree.set(p + "turn/blend_amount", _w.cross)
	_tree.set(p + "move/blend_amount", _w.move)
	_tree.set(p + "acts/blend_amount", _w.slot)
	_tree.set(p + "out/blend_amount", _w.act)
	_tree.advance(0.0)


func _set_slot_anim(slot: int, clip: String) -> void:
	var bt := _tree.tree_root as AnimationNodeBlendTree
	(bt.get_node(StringName("act%d" % slot)) as AnimationNodeAnimation).animation = StringName(clip)


## Where in the spin clip its turn matches the sim's (Skater.spin_turn): the clip (tools/skaters/skate_poses.py spin())
## turns the full circle by SPIN_CLIP_TURN of its length, eased (smoothstep); this undoes the ease.
func _spin_at(clip: String, s: Skater) -> float:
	var f := clampf(absf(s.spin_turn()) / TAU, 0.0, 1.0)
	var u := 0.5 - sin(asin(1.0 - 2.0 * f) / 3.0)
	return u * SPIN_CLIP_TURN * _clip_len(clip)


## A clip played over the sim's length for that state.
func _fit(clip: String, t: float, sim_len: float) -> float:
	return t * _clip_len(clip) / maxf(sim_len, 0.05)


func _clip_len(clip: String) -> float:
	return maxf(_len.get(clip, 1.0), 0.001)


## The blend tree: (idle | (glide | stride) | crossover) under (action a | action b). Every clip is scrubbed by a
## TimeSeek each frame, so the pose is a pure function of the sim's fields and the view's own clocks.
func _build_tree() -> void:
	var bt := AnimationNodeBlendTree.new()
	var y := 0.0
	for pair in [["idle", "idle"], ["glide", "skate_glide"], ["stride", "skate_stride"], ["cross", "crossover"],
			["act0", "idle"], ["act1", "idle"]]:
		var a := AnimationNodeAnimation.new()
		a.animation = StringName(pair[1] if _len.has(pair[1]) else "idle")
		bt.add_node(StringName(pair[0]), a, Vector2(0, y))
		var seek := AnimationNodeTimeSeek.new()
		bt.add_node(StringName(pair[0] + "_t"), seek, Vector2(200, y))
		bt.connect_node(StringName(pair[0] + "_t"), 0, StringName(pair[0]))
		y += 120.0
	_cross_clip = "crossover"
	for b in ["loco", "turn", "move", "acts", "out"]:
		bt.add_node(StringName(b), AnimationNodeBlend2.new(), Vector2(400, y))
		y += 120.0
	bt.connect_node(&"loco", 0, &"glide_t")
	bt.connect_node(&"loco", 1, &"stride_t")
	bt.connect_node(&"turn", 0, &"loco")
	bt.connect_node(&"turn", 1, &"cross_t")
	bt.connect_node(&"move", 0, &"idle_t")
	bt.connect_node(&"move", 1, &"turn")
	bt.connect_node(&"acts", 0, &"act0_t")
	bt.connect_node(&"acts", 1, &"act1_t")
	bt.connect_node(&"out", 0, &"move")
	bt.connect_node(&"out", 1, &"acts")
	bt.connect_node(&"output", 0, &"out")
	_tree = AnimationTree.new()
	_tree.name = "SkaterTree"
	_player.add_sibling(_tree)
	for lib in _player.get_animation_library_list():
		_tree.add_animation_library(lib, _player.get_animation_library(lib))
	_tree.tree_root = bt
	_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_tree.active = true


# ---------------------------------------------------------------- dressing
func _tint(root: Node) -> void:
	var mat := team_material(color)
	var side := RinkView.TEAM_COLORS.find(color)
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			if m == null:
				continue
			if m.resource_name == "fb_team":
				mi.set_surface_override_material(i, mat)
			elif side >= 0 and m is BaseMaterial3D and (m as BaseMaterial3D).albedo_texture != null \
					and not m.resource_name.begins_with("fb_"):
				var u := uniform_material(look, side, m as BaseMaterial3D)
				if u != null:
					mi.set_surface_override_material(i, u)


## The character's own body material with its painted texture swapped for the side's (#50, the owner: "if anything,
## color should be shading on the uniforms, not blobs"): tools/skaters/team_shade.py shades the uniform's cloth
## toward each team colour and keeps its painted light and dark; the colour belongs to the side, not the faction,
## so swapping factions puts the Realm in orange. Null when the look has no team textures. Shared per look and side.
static func uniform_material(p_look: String, side: int, body: BaseMaterial3D) -> BaseMaterial3D:
	var key := "%s_team%d" % [p_look, side]
	if not _uniform_mats.has(key):
		var path := DIR + key + ".jpg"
		var u: BaseMaterial3D = null
		if ResourceLoader.exists(path):
			# mipmapped here: a plain imported picture has none, and the body is seen small across the rink
			var img := (load(path) as Texture2D).get_image()
			if img.is_compressed():
				img.decompress()
			img.generate_mipmaps()
			u = body.duplicate() as BaseMaterial3D
			u.albedo_texture = ImageTexture.create_from_image(img)
		_uniform_mats[key] = u
	return _uniform_mats[key]


## The team colour, a little lit from within so it reads in shade (shared by every skater of that colour).
static func team_material(c: Color) -> StandardMaterial3D:
	var key := c.to_html()
	if not _team_mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.55
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 0.35
		_team_mats[key] = m
	return _team_mats[key]


func _build_ring() -> void:
	var role := look.get_slice("_", 1) if look.contains("_") else "medium"
	var r: float = RING_R.get(role, 0.58)
	var tm := TorusMesh.new()
	tm.inner_radius = r - 0.07
	tm.outer_radius = r
	tm.rings = 28
	tm.ring_segments = 4
	_ring = MeshInstance3D.new()
	_ring.name = "Ring"
	_ring.mesh = tm
	_ring.scale = Vector3(1.0, 0.04, 1.0)
	_ring.position = Vector3(0.0, 0.006, 0.0)
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(color, 0.85)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring.material_override = m
	add_child(_ring)


func _update_ring(s: Skater) -> void:
	# the ring stays flat on the ice and under the body when it falls (not tipped by the lean)
	_ring.visible = true
	var sc := 1.0 + (0.15 if s.has_puck else 0.0)
	_ring.scale = Vector3(sc, 0.04, sc)


func _build_spray() -> void:
	var p := CPUParticles3D.new()
	p.name = "Spray"
	p.emitting = false
	p.one_shot = true
	p.amount = 28
	p.lifetime = 0.55
	p.explosiveness = 0.75
	p.local_coords = false
	p.position = Vector3(0.0, 0.05, 0.45)
	p.direction = Vector3(0.0, 0.5, 1.0)
	p.spread = 35.0
	p.initial_velocity_min = 2.5
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0.0, -9.8, 0.0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var q := QuadMesh.new()
	q.size = Vector2(0.06, 0.06)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color(0.93, 0.97, 1.0, 0.9)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q.material = m
	p.mesh = q
	_spray = p
	add_child(p)


func _build_fallback() -> void:
	fallback = true
	var body := MeshInstance3D.new()
	body.name = "Fallback"
	var cap := CapsuleMesh.new()
	var goalie := look.ends_with("goalie")
	cap.radius = 0.45 if goalie else 0.3
	cap.height = 2.0 if goalie else 1.8
	body.mesh = cap
	body.position = Vector3(0.0, cap.height * 0.5, 0.0)
	body.material_override = team_material(color)
	_mirror_node.add_child(body)
	var stick := MeshInstance3D.new()
	stick.name = "FallbackStick"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.04, 0.04, 1.2)
	stick.mesh = bm
	stick.position = Vector3(0.3, 0.45, 0.45)
	stick.rotation = Vector3(0.6, 0.0, 0.0)
	_mirror_node.add_child(stick)


func _fallback_pose(s: Skater) -> void:
	var down := s.state == Skater.State.DOWN
	_lean_node.rotation.x = -1.3 if down else 0.0


func _find(root: Node, cls: String) -> Node:
	var found := root.find_children("*", cls, true, false)
	return found[0] if found.size() > 0 else null
