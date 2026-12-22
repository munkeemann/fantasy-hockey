class_name ArenaCast
extends Node3D
## One or two characters with a life of their own in each arena, worth spotting (#487; the owner on the idea: "i like all of
## those. go ahead"):
##   castle   a troll at a war drum high in the stands behind each net: his mallets rest on it in practice, a slow stroke now
##            and then at rest, faster on a rush and in a close last minute, wild at a goal, the two of them always on the
##            same beat. And a dragon that crosses the sky over both ends, once about every two minutes and after an
##            overtime winner
##   tavern   a barmaid at the rail of each end gallery: up and down with her tray, serving the row behind her; she ducks when
##            a puck hits the glass or the magic wall in front of her, and stops to watch at a goal
##   elven    two lantern bearers going slowly along the roof walk over each end's arcade, against the night sky (in the
##            gallery itself the arches, the hanging lanterns and the banners hid them); at a goal they stop, turn to the ice
##            and raise their lanterns
##
## A view only. The arena's CrowdLife has it (life.cast) and tells it what it knows: the match (watch), an event (event), a
## replay (replay), no match (rest), the time (advance). So it does the same for a client, in a replay, a recorded
## match and split screen. The arenas ask keep_off_* where nobody else may stand.
##
## Cost, an arena: castle 2 skinned figures and 2 drums (one mesh) and, while it flies, the dragon (one draw: its wings beat
## in the vertex shader); tavern 2 figures, elven 4 and their halos (one mesh), as many fewer among the arena's own patrons.

const DIR := "res://assets/rink/cast/"

# --- the castle's drummers. A stroke is half a loop of his clips (tools/rink/cast_pose.py): the right at 0, the left halfway.
const DRUM_O := 8.95           # m out from the end boards: where he stands ...
const DRUM_Y := 3.62           # ... and how high: his stage lies on the stands' fifth step
const DRUM_SIZE := 1.3         # troll and drum against their models: they are to be found from centre ice
const DRUM_HALF := 2.85        # nobody else within this of the middle, over the stage's rows
const DRUM_TINT := Vector3(2.5, 1.75, 1.15)      # against the fans' own light: warm, as by a fire, or the stands' blue air turns him a team's blue
## What he plays, by the mood: [clip, strokes a second, how loud (dB; -80: not heard)].
const PLAYS := {"quiet": ["rest", 0.5, -80.0], "rest": ["slow", 0.6, -80.0], "tense": ["beat", 1.6, -7.0], "rush": ["beat", 2.2, -10.0],
		"goal": ["wild", 3.4, -2.0]}

# --- the dragon
const FLIGHT_FIRST := 20.0     # s played before the first flight ...
const FLIGHT_EVERY := 70.0     # ... and from one to the next (on the match's clock: about two minutes with the stops)
const FLY_SPEED := 17.0        # m/s
const FLY_R := 118.0           # how far out from centre ice it passes, both ends ...
const FLY_FROM := 250.0        # ... coming from and leaving this far to the -x side, which no player's camera has ...
const FLY_UP := 43.0           # ... at this height
const FLY_WINNER := 150.0      # an overtime winner: it is already this far along, by the end the puck went in
const FADE_LEN := 45.0         # m it takes to come out of the haze
const WING_T := 2.7            # s a beat
const DRAGON_SIZE := 1.6       # against dragon.glb (26 m from wing tip to wing tip)

## The dragon: dark, a little lighter where the sky is on its back, its wings beating by their own shape. bent() is its twin.
const DRAGON_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float beat = 0.0;
uniform float amp = 0.4;
uniform float seen = 1.0;

float bayer4(vec2 fc) {
	ivec2 i = ivec2(mod(fc, 4.0));
	int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0;
}

void vertex() {
	float s = max(abs(VERTEX.x) - 0.8, 0.0);
	float a = 0.12 + amp * sin(beat - s * 0.11);
	VERTEX.y += s * sin(a) - amp * 0.9 * sin(beat - 0.5);
	VERTEX.x -= sign(VERTEX.x) * s * (1.0 - cos(a));
	float along = max(abs(VERTEX.z) - 3.0, 0.0);
	VERTEX.y += along * 0.07 * sin(beat * 0.5 - VERTEX.z * 0.22);
	NORMAL = normalize(NORMAL);
}

void fragment() {
	if (seen <= bayer4(FRAGCOORD.xy)) {
		discard;
	}
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	ALBEDO = COLOR.rgb * (0.85 + 0.9 * max(dot(NORMAL, up), 0.0));
}
"""

# --- the tavern's maid
const MAID_X := 7.6            # she goes this far either side of the middle of the end gallery ...
const MAID_IN := 0.52          # ... this far behind its edge
const MAID_STOPS := [-7.6, -2.6, 2.6, 7.6]
const MAID_LIT := 2.1           # her own colours this much lighter: the gallery is dark, and she is to be found from the ice
const MAID_PACE := 0.78        # of STRIDE
const SERVE_T := 3.0
const DUCK_R := 7.5            # m along the boards: a puck on the glass or the wall this near her end's spot ...
const DUCK_SPEED := 7.0        # ... this hard into it (m/s)
const DUCK_T := 1.5

# --- the elves
const ELF_O := 8.95            # m out from the boards: near the front of the arcade's flat roof ...
const ELF_Y := 9.4             # ... which is this high
const ELF_L := 12.0            # how far either side of the middle the two of them go
const ELF_GAP := 2.6           # one behind the other
const ELF_PACE := 0.6
const LAMP_AT := Vector3(-0.27, 1.9, 0.72)     # the lantern from her feet, carried ...
const LAMP_UP := 0.52          # ... and this much higher raised
const LAMP_GLOW := 1.9
const STRIDE := 1.15           # m/s their walks go over the ground at the clip's own pace (tools/rink/cast_pose.py's)
const TURN := 3.2              # rad/s they turn on the spot

var kind := ""                 # "castle", "tavern", "elven"
var mood := "quiet"            # what the match is doing (PLAYS)
var actors: Array = []         # {node, ap, clip, end, state, until, at, to, yaw, ...}
var hits: Array = []           # the drums' strokes since Game last asked: [where, dB]
var _quiet := false            # a replay is on: no strokes heard
var ducks := 0                 # (the checks)
var flights := 0
var dragon: MeshInstance3D = null
var u := -1.0                  # m along its way; -1: not flying
var _from := 1.0               # which end it passes first (the sign of z)
var _seen := 0.0
var _began := 0.0              # where on its way it began
var _phase := 0.0              # the drummers' loop, 0..1
var _t := 0.0
var _played := -1.0
var _wait := 0.0               # s until an overtime winner's flight
var _rng := RandomNumberGenerator.new()
var _lamp: StandardMaterial3D = null
var _mats: Array = []


func _init() -> void:
	name = "ArenaCast"
	_rng.seed = 487


# --- where nobody else may stand ----------------------------------------------------------------------------------------

## A place in the castle's row whose step begins `o` out from the boards: on a drummer's stage, or in front of his drum?
static func keep_off_castle(p: Vector3, o: float) -> bool:
	return absf(p.x) < DRUM_HALF and absf(p.z) > Rink.HALF_L and o > 4.2 and o < 10.0


## A place at the tavern's gallery rail: on the maid's way?
static func keep_off_tavern(p: Vector3) -> bool:
	return absf(p.x) < MAID_X + 0.8 and absf(p.z) > TavernView.MEZ_Z - 0.2


## The point s m along the outline from the middle of end `sz` (-1, 1), o m out, and the way out from there.
static func end_at(sz: float, o: float, s: float) -> Array:
	var h := Rink.HALF_W - Rink.CORNER_R
	if absf(s) <= h:
		return [Vector3(s, 0.0, sz * (Rink.HALF_L + o)), Vector3(0.0, 0.0, sz)]
	var a := (absf(s) - h) / (Rink.CORNER_R + o)
	var n := Vector3(signf(s) * sin(a), 0.0, sz * cos(a))
	return [Vector3(signf(s) * h, 0.0, sz * (Rink.HALF_L - Rink.CORNER_R)) + n * (Rink.CORNER_R + o), n]


# --- putting them up ----------------------------------------------------------------------------------------------------

func _figure(file: String, at: Vector3, yaw: float, clip: String) -> Dictionary:
	var scene := load(DIR + file) as PackedScene if ResourceLoader.exists(DIR + file) else null
	if scene == null:
		return {}
	var node := scene.instantiate() as Node3D
	node.name = "Cast"
	add_child(node)
	node.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ap := node.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	for c in ap.get_animation_list():
		ap.get_animation(c).loop_mode = Animation.LOOP_LINEAR
	ap.play(clip)
	var a := {"node": node, "ap": ap, "clip": clip, "end": signf(at.z), "state": "", "until": 0.0, "yaw": yaw, "speed": 0.0}
	actors.append(a)
	return a


## Their own copies of the model's materials, `tint` as light as given, on render layer `layer` (0: as it comes).
func _wear(node: Node3D, tint: Vector3, layer := 0) -> void:
	for n in node.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if layer != 0:
			mi.layers = layer
		for i in mi.mesh.get_surface_count():
			var key := [mi.mesh.surface_get_material(i), tint]
			var m: Material = null
			for k in _mats:
				if k[0] == key:
					m = k[1]
			if m == null:
				var b := (key[0] as BaseMaterial3D).duplicate() as BaseMaterial3D
				b.albedo_color = Color(tint.x, tint.y, tint.z).linear_to_srgb()
				b.roughness = 0.9
				b.metallic_specular = 0.2
				m = b
				_mats.append([key, m])
			mi.set_surface_override_material(i, m)


## The castle's: light: Callable(at) -> how light a fan is there (RinkView._fan_light).
func castle(light: Callable) -> void:
	kind = "castle"
	for sz: float in [-1.0, 1.0]:
		var at := Vector3(0.0, DRUM_Y, sz * (Rink.HALF_L + DRUM_O))
		var yaw := 0.0 if sz < 0.0 else PI
		var t: Vector3 = light.call(at) * DRUM_TINT
		var drum := (load(DIR + "drum.glb") as PackedScene).instantiate() as Node3D
		drum.name = "Drum"
		add_child(drum)
		drum.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * DRUM_SIZE), at)
		for mi in drum.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_wear(drum, t, RinkView.SHADE_LAYER)
		var troll := _figure("drummer.glb", at, yaw, "rest").node as Node3D
		troll.scale = Vector3.ONE * DRUM_SIZE
		_wear(troll, t, RinkView.SHADE_LAYER)
	var src := (load(DIR + "dragon.glb") as PackedScene).instantiate()
	var sm := src.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	dragon = MeshInstance3D.new()
	dragon.name = "Dragon"
	dragon.mesh = sm.mesh
	src.free()
	var sh := Shader.new()
	sh.code = DRAGON_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	dragon.material_override = m
	dragon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dragon.custom_aabb = AABB(Vector3(-14, -11, -15), Vector3(28, 22, 31))
	dragon.visible = false
	add_child(dragon)


func tavern() -> void:
	kind = "tavern"
	for sz: float in [-1.0, 1.0]:
		var a := _figure("maid.glb", Vector3(-MAID_X * sz, TavernView.MEZ_Y + 0.03, sz * (TavernView.MEZ_Z + MAID_IN)), 0.0, "tray")
		_wear(a.node, Vector3.ONE * MAID_LIT)
		a["at"] = -MAID_X * sz
		a["stop"] = 0 if sz > 0.0 else MAID_STOPS.size() - 1
		a["way"] = 1 if sz > 0.0 else -1
		a["state"] = "serve"
		a["until"] = 1.0 + sz
		a.yaw = 0.0 if sz > 0.0 else PI
		_turned(a)


## glow: the arena's halo material (its colour and strength are the arena's to change).
func elven(glow: Material) -> void:
	kind = "elven"
	var card := RinkView.Pack.new()
	for k in 2:
		var a := PI * 0.5 * k + 0.4
		var r := Vector3(cos(a), 0, sin(a)) * 0.95
		var h := Vector3(0, 0.95, 0)
		card.quad([-r - h, r - h, r + h, -r + h], Vector3(-sin(a), 0, cos(a)), [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)],
				Color(1, 1, 1, 0.8))
	var halo := card.commit(glow)
	for sz: float in [-1.0, 1.0]:
		for k in 2:
			var s := (k - 0.5) * ELF_GAP
			var at := end_at(sz, ELF_O, s)
			var a := _figure("bearer.glb", at[0] + Vector3(0, ELF_Y, 0), PI * 0.5, "walk_")
			a["off"] = s
			a["at"] = 0.0
			a["way"] = 1.0
			a["state"] = "walk"
			a["up"] = 0.0
			var h := MeshInstance3D.new()
			h.name = "Halo"
			h.mesh = halo
			h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			h.position = LAMP_AT
			(a.node as Node3D).add_child(h)
			a["halo"] = h
			for n in (a.node as Node3D).find_children("*", "MeshInstance3D", true, false):
				var mi := n as MeshInstance3D
				if mi == h or mi.mesh.get_surface_count() < 2:
					continue
				if _lamp == null:
					_lamp = (mi.mesh.surface_get_material(1) as StandardMaterial3D).duplicate()
					_lamp.emission_enabled = true
					var glass := Image.create(64, 64, false, Image.FORMAT_RGB8)      # (only the lantern's glass: cast_props.PAINT)
					glass.fill_rect(Rect2i(32, 32, 16, 16), Color(1.0, 0.9, 0.75))
					_lamp.emission_texture = ImageTexture.create_from_image(glass)
					lamp(ElvenView.LANTERN_WARM, 1.0)
				mi.set_surface_override_material(1, _lamp)


## The bearers' lanterns shine in colour c, `more` times as bright (ElvenView.moment).
func lamp(c: Color, more: float) -> void:
	if _lamp != null:
		_lamp.emission = c
		_lamp.emission_energy_multiplier = LAMP_GLOW * more


func _exit_tree() -> void:       # (CrowdLife._undress: a material still on a mesh as it goes prints an error)
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.material_override = null
		if mi.mesh != null:
			for i in mi.mesh.get_surface_count():
				mi.set_surface_override_material(i, null)


# --- what CrowdLife tells them ------------------------------------------------------------------------------------------

## The match as it is this frame; rush: how far along one is, 0..1; tense: the last minute of a close one, overtime.
func watch(m: Match, practice: bool, rush: float, tense: bool, scored: bool) -> void:
	_quiet = false
	if practice:
		mood = "quiet"
		return
	if scored or m.phase == Match.Phase.GOAL or (m.phase == Match.Phase.OVER and m.score[0] != m.score[1]):
		mood = "goal"
	elif rush > (0.3 if mood == "rush" else 0.5):
		mood = "rush"
	else:
		mood = "tense" if tense else "rest"
	if dragon == null:
		return
	var p := Match.LENGTH - m.clock
	if _played >= 0.0 and p > _played and p - _played < 2.0 and u < 0.0 and m.phase == Match.Phase.PLAY \
			and floorf((p - FLIGHT_FIRST) / FLIGHT_EVERY) > floorf((_played - FLIGHT_FIRST) / FLIGHT_EVERY):
		fly(1.0 if int(p / FLIGHT_EVERY) % 2 == 0 else -1.0, 0.0)
	_played = p


## No match on: at their ease, the sky empty.
func rest() -> void:
	mood = "quiet"
	_played = -1.0
	_wait = 0.0
	u = -1.0
	if dragon != null:
		dragon.visible = false


func event(e: Dictionary, m: Match, practice: bool) -> void:
	match String(e.get("kind", "")):
		"boards":
			if bool(e.get("glass", false)) and float(e.get("speed", 0.0)) >= DUCK_SPEED:
				_duck(e.get("pos", Vector3.ZERO))
		"goal":
			if dragon != null and m.overtime and not practice:
				_wait = 0.8
				_from = 1.0 if m.puck.pos.z > 0.0 else -1.0


## A goal's replay: u_ s of play from the goal.
func replay(u_: float) -> void:
	mood = "rush" if u_ < 0.0 else "goal"
	_quiet = true


func _duck(at: Vector3) -> void:
	if kind != "tavern":
		return
	for a in actors:
		if signf(at.z) == a.end and absf(at.z) > Rink.HALF_L - Rink.CORNER_R and absf(at.x - float(a.at)) < DUCK_R:
			ducks += 1
			a.state = "duck"
			a.until = _t + DUCK_T + 0.3 * _rng.randf()
			a.speed = 0.0


# --- the time -----------------------------------------------------------------------------------------------------------

## dt s on (at the replay's or the recording's pace already); rate: that pace, for the clips.
func advance(dt: float, rate: float) -> void:
	_t += dt
	match kind:
		"castle":
			_drum(dt, rate)
			_fly(dt)
		"tavern":
			for a in actors:
				_maid(a, dt, rate)
		"elven":
			for a in actors:
				_bearer(a, dt, rate)


func _play(a: Dictionary, clip: String, pace: float, blend := 0.25) -> void:
	var ap: AnimationPlayer = a.ap
	ap.speed_scale = pace
	if a.clip != clip:
		a.clip = clip
		ap.play(clip, blend)


## Both drummers on the same beat.
func _drum(dt: float, rate: float) -> void:
	var p: Array = PLAYS[mood]
	var was := _phase
	var step := dt * float(p[1]) * 0.5
	_phase = fposmod(_phase + step, 1.0)
	var stroke := mood != "quiet" and step > 0.0 and (_phase < was or (was < 0.5 and _phase >= 0.5))
	for a in actors:
		var ap: AnimationPlayer = a.ap
		var ln := ap.get_animation(p[0]).length
		if a.clip != p[0]:
			_play(a, p[0], 1.0, 0.15)
			ap.seek(_phase * ln)
		ap.speed_scale = ln * float(p[1]) * 0.5 * rate
		if stroke and not _quiet and float(p[2]) > -60.0 and hits.size() < 4:
			hits.append([a.node.position, float(p[2])])


## The strokes since the last time: [[where, dB], ...] (Game plays them; none in a replay, as nothing else of it).
func struck() -> Array:
	var h := hits
	hits = []
	return h


func _turned(a: Dictionary) -> void:
	(a.node as Node3D).rotation.y = a.yaw


## Turns toward yaw `to`; true when there.
func _turn(a: Dictionary, to: float, dt: float) -> bool:
	var d := wrapf(to - float(a.yaw), -PI, PI)
	var k := minf(absf(d), TURN * dt)
	a.yaw = wrapf(float(a.yaw) + signf(d) * k, -PI, PI)
	_turned(a)
	return absf(d) <= k + 0.001


func _maid(a: Dictionary, dt: float, rate: float) -> void:
	var ice := PI if float(a.end) > 0.0 else 0.0           # the yaw that has her face the rink
	if a.state == "duck":
		_play(a, "duck", rate, 0.12)
		if _t >= float(a.until):
			a.state = "serve"
			a.until = _t + 0.8
			a["look"] = true         # (up again, a look at what that was)
		return
	if mood == "goal":
		_stand(a, ice, "tray", dt, rate)
		if a.state == "walk":
			a.speed = 0.0
		return
	if a.state == "serve":
		if _t < float(a.until):
			_stand(a, ice if a.get("look", false) else ice + PI, "tray" if a.get("look", false) else "serve", dt, rate)
			return
		a["look"] = false
		a.state = "walk"
		if int(a.stop) + int(a.way) < 0 or int(a.stop) + int(a.way) >= MAID_STOPS.size():
			a.way = -int(a.way)
		if absf(float(a.at) - float(MAID_STOPS[a.stop])) < 0.3:       # (ducking on the way she goes on to the same stop)
			a.stop = int(a.stop) + int(a.way)
	var to: float = MAID_STOPS[a.stop]
	var left := to - float(a.at)
	if not _turn(a, PI * 0.5 * signf(left), dt) and float(a.speed) < 0.05:
		_play(a, "walk_", 0.7 * rate)
		return
	_go(a, absf(left), MAID_PACE, dt, rate)
	a.at = move_toward(float(a.at), to, float(a.speed) * dt)
	(a.node as Node3D).position.x = a.at
	if absf(to - float(a.at)) < 0.02:
		a.state = "serve"
		a.until = _t + SERVE_T
		a.speed = 0.0


## On the spot: round to `yaw` in small steps, then `clip`.
func _stand(a: Dictionary, yaw: float, clip: String, dt: float, rate: float) -> void:
	_play(a, clip if _turn(a, yaw, dt) else "walk_", rate * (1.0 if a.clip != "walk_" else 0.7))


## Walking: the feet and the ground at one speed, easing in and out.
func _go(a: Dictionary, left: float, pace: float, dt: float, rate: float) -> void:
	var v := STRIDE * pace * clampf(left / 0.35, 0.3, 1.0)
	a.speed = move_toward(float(a.speed), v, dt * 2.5)
	_play(a, "walk_", maxf(float(a.speed) / STRIDE, 0.25) * rate)


## A bearer: the two of an end keep step (they share `at` and `way`), each on its own turned to where it goes.
func _bearer(a: Dictionary, dt: float, rate: float) -> void:
	var here := end_at(a.end, ELF_O, float(a.at) + float(a.off))
	var out: Vector3 = here[1]
	var lift := 0.0
	if mood == "goal":
		a.speed = 0.0
		if _turn(a, atan2(-out.x, -out.z), dt):
			_play(a, "raise", rate, 0.45)
			lift = LAMP_UP
		else:
			_play(a, "walk_", 0.6 * rate)
	else:
		var along := Vector3(-out.z, 0.0, out.x) * float(a.end) * -float(a.way)      # (toward larger s when way is 1)
		var there := _turn(a, atan2(along.x, along.z), dt)
		if not there and float(a.speed) < 0.05:
			_play(a, "walk_", 0.6 * rate, 0.45)
		else:
			_go(a, 9.0, ELF_PACE, dt, rate)
			a.at = float(a.at) + float(a.way) * float(a.speed) * dt
			if absf(a.at) >= ELF_L and signf(a.at) == float(a.way):
				a.way = -float(a.way)
				a.speed = 0.0
			(a.node as Node3D).position = end_at(a.end, ELF_O, float(a.at) + float(a.off))[0] + Vector3(0, ELF_Y, 0)
	a.up = move_toward(float(a.up), lift, dt * 1.2)
	(a.halo as Node3D).position = LAMP_AT + Vector3(0.12 * float(a.up) / LAMP_UP, a.up, 0)


# --- the dragon ---------------------------------------------------------------------------------------------------------

## Off it goes, past the end at `first` (the sign of z) first, `at` m along its way.
func fly(first: float, at: float) -> void:
	if dragon == null:
		return
	_from = first
	u = at
	_began = at
	flights += 1
	_lay()


static func way_len() -> float:
	return FLY_FROM * 2.0 + PI * FLY_R


## Its place m along: in from -x past one end, round behind the far side, back out past the other end.
static func way(m: float, first: float) -> Vector3:
	var p: Vector3
	var arc := PI * FLY_R
	if m < FLY_FROM:
		p = Vector3(m - FLY_FROM, 0.0, FLY_R)
	elif m < FLY_FROM + arc:
		var a := (m - FLY_FROM) / FLY_R
		p = Vector3(sin(a) * FLY_R, 0.0, cos(a) * FLY_R)
	else:
		p = Vector3(-(m - FLY_FROM - arc), 0.0, -FLY_R)
	p.z *= first
	p.y = FLY_UP + 26.0 * smoothstep(60.0, FLY_FROM, -p.x) + 2.5 * sin(m * 0.02)
	return p


func _fly(dt: float) -> void:
	if _wait > 0.0:
		_wait -= dt
		if _wait <= 0.0 and u < 0.0:      # (one already up there flies on)
			fly(_from, FLY_WINNER)
	if u < 0.0:
		return
	u += FLY_SPEED * dt
	if u >= way_len():
		u = -1.0
		dragon.visible = false
		return
	_lay()


func _lay() -> void:
	var p := way(u, _from)
	var to := way(u + 1.0, _from) - p
	var on := way(u + 25.0, _from) - way(u + 24.0, _from)
	var bank := clampf(to.signed_angle_to(on, Vector3.UP) * 1.6, -0.45, 0.45)       # into its turn
	dragon.visible = true
	dragon.transform = Transform3D((Basis.looking_at(-to, Vector3.UP) * Basis(Vector3.BACK, -bank)).scaled(Vector3.ONE * DRAGON_SIZE), p)
	_seen = minf((u - _began) / FADE_LEN, (way_len() - u) / FADE_LEN)
	var m := dragon.material_override as ShaderMaterial
	if m != null:
		m.set_shader_parameter("beat", beat())
		m.set_shader_parameter("amp", amp())
		m.set_shader_parameter("seen", clampf(_seen, 0.0, 1.0))


## Where its wings are in their beat, from how far it has come; and how wide they beat: a few strokes, then a glide.
func beat() -> float:
	return u / FLY_SPEED * TAU / WING_T


func amp() -> float:
	return lerpf(0.1, 0.46, smoothstep(-0.35, 0.35, sin(u / FLY_SPEED * 0.52)))


## A point of the dragon as DRAGON_SHADER has it now.
func bent(v: Vector3) -> Vector3:
	var s := maxf(absf(v.x) - 0.8, 0.0)
	var a := 0.12 + amp() * sin(beat() - s * 0.11)
	var out := v
	out.y += s * sin(a) - amp() * 0.9 * sin(beat() - 0.5)
	out.x -= signf(v.x) * s * (1.0 - cos(a))
	out.y += maxf(absf(v.z) - 3.0, 0.0) * 0.07 * sin(beat() * 0.5 - v.z * 0.22)
	return out


## For the picture tools: every clip at its moment, the dragon's wings where the shader has them (the exporter carries none).
func bake() -> void:
	for a in actors:
		var ap: AnimationPlayer = a.ap
		var ln := ap.get_animation(a.clip).length
		ap.play(a.clip, 0.0)
		ap.seek(_phase * ln if kind == "castle" else fposmod(_t, ln), true)
	if dragon == null or not dragon.visible:
		return
	var arr := dragon.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in v.size():
		v[i] = bent(v[i])
	arr[Mesh.ARRAY_VERTEX] = v
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var flat := StandardMaterial3D.new()
	flat.vertex_color_use_as_albedo = true
	flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, flat)
	dragon.material_override = null
	dragon.mesh = mesh
