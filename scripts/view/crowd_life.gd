class_name CrowdLife
extends Node
## The crowd's moods (#483, the owner: "bringing life to the arena ... fleshing out the crowd and arenas"): what the match
## is doing, as each side's fans feel it. The arena standing (RinkView, TavernView, ElvenView) has one (`life`); Game
## tells it the match every frame (watch), its events (event), a goal's replay (replay) and when it's over (rest). A view
## only: it reads the match and nothing here goes back into the sim, and it works from what a client has too (the
## mirror's state and the events every PC gets).
##
## A mood is six numbers a side (ARMS ...). They ease from one to the next, and each fan answers to them at its own
## point and its own pace, so the crowd comes up out of its seats in ones and twos, never all in step:
##   the painted crowd   one mesh an arena (still one draw), the whole of it in SHADER: which pose of the sheet a fan is in,
##                       how fast it changes, a hop, a lean. Eight numbers a frame go to the shader, nothing else
##   the animated fans   a clip each (cheer or roar, slump, or the one it has at rest), and its speed
##   fans at the glass   GLASS animated ones in the teams' colours standing at the boards of every arena: they bang on the
##                       glass when someone is checked into the boards near them (bang), and dissolve in front of a camera
##                       that is outside the boards itself, so they never stand in a player's way
## Calm is the rule: at rest nearly everyone sits (the castle) or stands easy, and practice stays that way (QUIET).

enum { ARMS, RISE, SLUMP, HOP, LEAN, PACE }     # shares of the fans with arms up, on their feet, hands on heads; the hop
                                                # and the lean toward the ice in metres; beats a second
const REST := [0.05, 0.12, 0.0, 0.0, 0.0, 0.45]
const QUIET := [0.0, 0.05, 0.0, 0.0, 0.0, 0.3]          # practice
const RUSH := [0.2, 0.95, 0.0, 0.0, 0.16, 1.1]          # ours are coming in ...
const DREAD := [0.0, 0.6, 0.05, 0.0, 0.13, 0.8]         # ... and theirs
const TENSE := [0.12, 0.7, 0.03, 0.0, 0.13, 1.15]       # the last minute of a close match, overtime
const WILD := [0.96, 1.0, 0.0, 0.2, 0.0, 1.9]           # we scored, we won
const SAD := [0.0, 0.45, 0.7, 0.0, -0.05, 0.35]
const ROAR := [0.6, 0.8, 0.0, 0.08, 0.05, 1.7]          # our big hit ...
const WINCE := [0.0, 0.5, 0.25, 0.0, -0.22, 0.9]        # ... theirs
const GROAN := [0.0, 0.9, 0.65, 0.0, -0.05, 0.5]        # off the post, saved
const RELIEF := [0.45, 0.7, 0.0, 0.05, 0.0, 1.5]        # our goalie's save
const UP_RATE := [4.5, 3.5, 3.5, 5.0, 7.0, 4.0]         # 1/s toward more ...
const DOWN_RATE := [1.3, 0.8, 1.2, 1.6, 3.0, 1.2]       # ... and back down
const LAST := 60.0             # s on the clock: the last minute ...
const CLOSE := 1               # ... with the score this close
const BIG_SAVE := 17.0         # m/s: a save the crowd answers
const NEAR_BOARDS := 1.3       # m: a hit this close to the boards shakes the glass ...
const BANG_R := 8.0            # ... for the fans this near
const BANG_T := 1.7            # s they bang on it
const POSES := 5               # a sheet's rows: sit (or stand easy), stand (or talk), arms up, arms up, hands on the head

const GLASS := 12              # fans at the glass, evenly round the boards
const GLASS_AT := 0.62         # m out from the boards' inner face
const FANS := "res://assets/rink/fans/"
const REALM := ["human_m", "elf_f", "guard", "human_f"]
const GREEN := ["orc_m", "orc_f", "orc_m", "orc_f"]      # (at the glass: the goblins don't see over the boards)
const ELVES := ["elf_m", "elf_f"]

## The painted crowd. UV2.x is the fan's own number; UV2.y holds its pace (the fraction) and what it is: 1 for team 1's,
## 2 if it never sits (the front row), 4 if it is in the sheet's right half (the castle's Greenskins).
const SHADER := """
shader_type spatial;
render_mode %s;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec3 tint = vec3(1.0);
uniform float row = 0.2;            // a pose's share of the sheet's height
uniform float turned = 0.0;         // 1: the factions have changed ends, so the sheet's halves swap
uniform vec4 mood0 = vec4(0.05, 0.12, 0.0, 0.0);      // team 0's fans: arms up, on their feet, hands on heads, the hop
uniform vec4 mood1 = vec4(0.05, 0.12, 0.0, 0.0);
uniform vec2 beat0 = vec2(0.0);     // the beats so far, the lean
uniform vec2 beat1 = vec2(0.0);

float roll(float x) {
	return fract(sin(x * 91.17 + 3.1) * 4375.85);
}

void vertex() {
	int what = int(UV2.y);
	bool one = (what & 1) == 1;
	vec4 mood = one ? mood1 : mood0;
	vec2 bt = one ? beat1 : beat0;
	float me = UV2.x;
	float b = bt.x * (0.75 + 0.5 * fract(UV2.y)) + me * 37.0;
	float f = fract(b);
	bool sad = roll(me * 5.7) < mood.z;
	bool up = !sad && roll(floor(b) * 0.137 + me * 7.3) < mood.x;
	bool tall = (what & 2) == 2 || roll(floor(b * 0.13) * 0.31 + me * 3.1) < mood.y;
	UV.y += row * (sad ? 4.0 : (up ? (f < 0.5 ? 2.0 : 3.0) : (tall ? 1.0 : 0.0)));
	UV.x += turned * ((what & 4) == 4 ? -0.5 : 0.5);
	float g = fract(b * 2.0);
	VERTEX.y += up ? mood.w * (0.6 + 0.8 * me) * 4.0 * g * (1.0 - g) : 0.0;
	if ((VERTEX_ID & 3) >= 2) {      // the head's end leans and sways, the feet stay
		vec3 across = normalize(cross(vec3(0.0, 1.0, 0.0), NORMAL));
		VERTEX += NORMAL * bt.y * (0.5 + me) + across * sin(b * 2.1 + me * 6.3) * 0.03;
	}
}

void fragment() {
	vec4 c = texture(tex, UV);
	if (c.a < 0.5) {
		discard;
	}
	ALBEDO = c.rgb * COLOR.rgb * tint;
	ROUGHNESS = 1.0;
	SPECULAR = 0.2;
}
"""

## A fan at the glass or in the castle's front row: its painted texture, dimmed to its place, dissolving near a camera
## that is outside the boards (RinkView.FADE_SHADER's board_sd and pattern).
const FAN_SHADER := """
shader_type spatial;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec3 tint = vec3(1.0);
uniform vec3 rink = vec3(4.5, 21.5, 8.5);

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
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gone = smoothstep(-0.6, 0.2, board_sd(cam.xz)) * (1.0 - smoothstep(6.0, 9.0, distance(wp, cam)));
	if (gone > bayer4(FRAGCOORD.xy)) {
		discard;
	}
	ALBEDO = texture(tex, UV).rgb * tint;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
"""

var now := [REST.duplicate(), REST.duplicate()]     # each side's mood as it is ...
var want := [REST, REST]                            # ... and what it is going to
var beats := [0.0, 0.0]
var cast: ArenaCast = null     # the arena's own characters (#487): told all this too
var fans: Array = []           # the animated ones: {node, ap, side, clip, me, pace, glass, own, until, y, is}
var glass: Array[Node3D] = []  # ... those at the glass
var bangs := 0                 # how often a hit has set them banging (the checks)
var turned := false            # team 0 are the Greenskins
var _mats: Array[ShaderMaterial] = []
var _places: Array = []        # where the fans in team colours stand: spawned again when the factions change ends
var _live := false             # the game's shaders on (RinkView.set_wall_fade)
var _pulse := [[], []]         # a side's answer to something that just happened: [mood, until (s), how much]
var _scored := -1              # who scored the goal being celebrated
var _rate := 1.0               # a replay's speed
var _replaying := false
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _scenes := {}
var _turn_i := 0
var _paused := false           # a goal's pause is on
var _share := 1.0              # how many of the animated ones show (#549: set_share)


func _init() -> void:
	name = "CrowdLife"
	_rng.seed = 483


## Whose fan somebody at z is: team 0's behind its own end (-z), team 1's behind the other, mixed between. r: 0..1.
static func side_at(z: float, r: float) -> int:
	return 0 if r < clampf(0.5 - z / 26.0, 0.05, 0.95) else 1


## A painted fan's UV2 (SHADER). me and pace: 0..1.
static func mark(me: float, pace: float, side: int, front := false, right_half := false) -> Vector2:
	return Vector2(me, minf(pace, 0.98) + side + (2.0 if front else 0.0) + (4.0 if right_half else 0.0))


## The painted crowd's material in the game. rows: the rows on the sheet; one_sided: not drawn from behind (the castle's,
## which the broadcast camera looks over).
func painted(tex: Texture2D, rows := POSES, tint := Vector3.ONE, one_sided := false) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = SHADER % ("cull_back" if one_sided else "cull_disabled")
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("tex", tex)
	m.set_shader_parameter("row", 1.0 / rows)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("turned", 1.0 if turned else 0.0)
	_mats.append(m)
	return m


# --- the animated fans ------------------------------------------------------------------------------------------------

## One of the arena's own animated patrons joins in. clip: what it does at rest. Those holding something (a tray, a lute,
## a lantern) or sitting on a rail keep at it, only livelier.
func add_patron(node: Node3D, clip: String) -> void:
	_add(node, clip, side_at(node.position.z, _rng.randf()), false, clip in ["sit", "tray", "lute", "lantern", "interact"])


func _add(node: Node3D, clip: String, side: int, at_glass: bool, own: bool) -> void:
	var aps := node.find_children("*", "AnimationPlayer", true, false)
	if aps.is_empty():
		return
	var ap := aps[0] as AnimationPlayer
	for c in ["cheer", "roar", "slump", "bang", "idle", clip]:
		if ap.has_animation(c):
			ap.get_animation(c).loop_mode = Animation.LOOP_LINEAR
	fans.append({"node": node, "ap": ap, "side": side, "clip": clip if ap.has_animation(clip) else "idle", "me": _rng.randf(),
			"pace": _rng.randf_range(0.85, 1.15), "glass": at_glass, "own": own, "until": 0.0, "y": node.position.y, "is": ""})


## GLASS fans in the teams' colours evenly round the boards, looking in. kinds: team 0's and team 1's; tint: Callable(at)
## -> how light it is there; layer: their render layer (0: as they come); keep_off: Callable(at) -> true where nobody
## may stand.
func at_glass(kinds: Array, tint: Callable, layer := 0, keep_off := Callable()) -> void:
	var ring := RinkView.outline(GLASS_AT, 0.25, 48)
	var total: float = ring[ring.size() - 1][2]
	var j := 0
	for i in GLASS:
		var s := (i + 0.5) * total / GLASS
		while j < ring.size() - 2 and float(ring[j + 1][2]) < s:
			j += 1
		var k := j
		while keep_off.is_valid() and k < ring.size() - 2 and bool(keep_off.call(ring[k][0])):
			k += 1
		var n: Vector3 = ring[k][1]
		_place(ring[k][0], atan2(-n.x, -n.z), ["idle", "idle_b", "talk"][i % 3], kinds, tint.call(ring[k][0]), layer, true)
	_spawn()


## A fan in team colours somewhere else (the castle's front row); _spawn() puts them up.
func _place(at: Vector3, yaw: float, clip: String, kinds: Array, tint: Vector3, layer: int, at_the_glass: bool) -> void:
	_places.append({"at": at, "yaw": yaw, "clip": clip, "kinds": kinds, "tint": tint, "layer": layer, "glass": at_the_glass,
			"side": side_at(at.z, _rng.randf_range(0.15, 0.85)), "n": _places.size()})


func _spawn() -> void:
	fans = fans.filter(func(f: Dictionary) -> bool: return not f.has("dressed"))
	glass.clear()
	_undress()
	for c in get_children():
		remove_child(c)
		c.queue_free()
	for p in _places:
		var side: int = p.side
		var list: Array = p.kinds[1 - side if turned else side]
		var kind: String = list[int(p.n) % list.size()]
		if not _scenes.has(kind):
			var path := FANS + kind + ".glb"
			_scenes[kind] = load(path) as PackedScene if ResourceLoader.exists(path) else null
		if _scenes[kind] == null:
			continue
		var node := (_scenes[kind] as PackedScene).instantiate() as Node3D
		node.name = "Fan"
		add_child(node)
		node.transform = Transform3D(Basis(Vector3.UP, p.yaw), p.at)
		for n in node.find_children("*", "MeshInstance3D", true, false):
			_dress(n as MeshInstance3D, kind, side, p)
		var before := fans.size()
		_add(node, p.clip, side, p.glass, false)
		if fans.size() > before:
			fans[before]["dressed"] = true
		if p.glass:
			glass.append(node)
	for i in fans.size():
		_act(fans[i], true)
	set_share(_share)


## Shows this share of the animated fans, spread evenly over them (#549: Graphics); the others are neither drawn nor moved.
func set_share(k: float) -> void:
	_share = k
	for i in fans.size():
		var on := floori((i + 1) * k + 0.001) > floori(i * k + 0.001)
		(fans[i].node as Node3D).visible = on
		(fans[i].ap as AnimationPlayer).active = on


## A fan's clothes: its own texture is the blue one, orange/<kind>.jpg the other. The plain material is what the picture
## tools export.
func _dress(mi: MeshInstance3D, kind: String, side: int, p: Dictionary) -> void:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if int(p.layer) != 0:
		mi.layers = int(p.layer)
	var src := mi.mesh.surface_get_material(0) as StandardMaterial3D
	if src == null:
		return
	var t: Vector3 = p.tint
	var m := src.duplicate() as StandardMaterial3D
	if side == 1:
		m.albedo_texture = load(FANS + "orange/" + kind + ".jpg") as Texture2D
	m.albedo_color = Color(t.x, t.y, t.z).linear_to_srgb()
	m.roughness = 0.9
	mi.set_surface_override_material(0, m)
	if _live:
		_glow_down(mi)


func _glow_down(mi: MeshInstance3D) -> void:
	var m := mi.get_surface_override_material(0) as StandardMaterial3D
	if m == null:
		return
	var sh := ShaderMaterial.new()
	if not _scenes.has("shader"):
		_scenes["shader"] = Shader.new()
		(_scenes["shader"] as Shader).code = FAN_SHADER
	sh.shader = _scenes["shader"]
	sh.set_shader_parameter("tex", m.albedo_texture)
	var c := m.albedo_color.srgb_to_linear()
	sh.set_shader_parameter("tint", Vector3(c.r, c.g, c.b))
	sh.set_shader_parameter("rink", Vector3(Rink.HALF_W - Rink.CORNER_R, Rink.HALF_L - Rink.CORNER_R, Rink.CORNER_R))
	mi.material_override = sh


func _exit_tree() -> void:
	_undress()


## The fans' own materials off, before they go (one still on a mesh as it goes has a headless run print an error each).
func _undress() -> void:
	for n in find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).material_override = null
		(n as MeshInstance3D).set_surface_override_material(0, null)


## The game's shaders on the fans in team colours, or the plain materials (RinkView.set_wall_fade).
func set_live(on: bool) -> void:
	_live = on
	for n in find_children("*", "MeshInstance3D", true, false):
		if on:
			_glow_down(n as MeshInstance3D)
		else:
			(n as MeshInstance3D).material_override = null


## Which faction each team is in this match: the Realm's folk stand behind the Realm's end, in that end's colour.
func turn(factions: Array) -> void:
	var t := not factions.is_empty() and String(factions[0]) == "greenskins"
	if t == turned:
		return
	turned = t
	for m in _mats:
		m.set_shader_parameter("turned", 1.0 if turned else 0.0)
	if not _places.is_empty():
		_spawn()


# --- what they feel ---------------------------------------------------------------------------------------------------

## The match as it is this frame. speed: a recorded match's (0 while it is paused).
func watch(m: Match, practice: bool, speed := 1.0) -> void:
	_watch(m, practice, speed)
	if cast != null:
		cast.watch(m, practice, rush(m).y if m.phase == Match.Phase.PLAY else 0.0, _tense(m), _scored >= 0)


static func _tense(m: Match) -> bool:
	return m.overtime or (m.clock < LAST and absi(m.score[0] - m.score[1]) <= CLOSE)


func _watch(m: Match, practice: bool, speed: float) -> void:
	_replaying = false
	_rate = speed
	turn(m.factions)
	if practice:
		want = [QUIET, QUIET]
		_pulse = [[], []]
		return
	# (a client can hear of the goal a frame before the phase changes: it is over when the pause was seen and has gone)
	if m.phase == Match.Phase.GOAL:
		_paused = true
	elif _paused or m.phase == Match.Phase.FACEOFF:
		_paused = false
		_scored = -1
	match m.phase:
		Match.Phase.GOAL:
			if _scored >= 0:
				want[_scored] = WILD
				want[1 - _scored] = SAD
			return
		Match.Phase.OVER:
			if m.score[0] != m.score[1]:
				var w := 0 if m.score[0] > m.score[1] else 1
				want[w] = WILD
				want[1 - w] = SAD
			return
	var base: Array = TENSE if _tense(m) else REST
	want = [base, base]
	if m.phase != Match.Phase.PLAY:
		return
	var r := rush(m)
	if r.y > 0.0:
		var team := int(r.x)
		want[team] = _mix(base, RUSH, r.y)
		want[1 - team] = _mix(base, DREAD, r.y)


## Who is coming in on a goal and how far along that is: (team, 0..1). 1: a shot on its way, or nobody left to beat but the
## goalie.
static func rush(m: Match) -> Vector2:
	var carrier: Skater = null
	for s in m.skaters:
		if s.has_puck and not s.is_goalie():
			carrier = s
	var z := m.puck.pos.z
	if carrier == null:
		var v := m.puck.vel
		var t := 0 if v.z * Rink.attack_sign(0) > 0.0 else 1
		var flat := Vector2(v.x, v.z).length()
		if flat > 16.0 and absf(v.z) > flat * 0.6 and z * Rink.attack_sign(t) > Rink.BLUE_Z * 0.7:
			return Vector2(t, 1.0)
		return Vector2.ZERO
	var way := Rink.attack_sign(carrier.team)
	var deep := z * way
	var beat := true
	for s in m.skaters:
		if s.team != carrier.team and not s.is_goalie() and s.state != Skater.State.DOWN and s.pos.z * way > deep - 0.5:
			beat = false
	var going := clampf(carrier.vel.z * way / 6.0, 0.0, 1.0)
	if beat and deep > 0.0 and deep < Rink.GOAL_Z:
		return Vector2(carrier.team, maxf(going, 0.6))
	return Vector2(carrier.team, smoothstep(Rink.BLUE_Z * 0.3, Rink.BLUE_Z * 1.6, deep) * (0.45 + 0.35 * going))


## Something happened.
func event(e: Dictionary, m: Match, practice: bool) -> void:
	if cast != null:
		cast.event(e, m, practice)
	if practice:
		return
	match String(e.get("kind", "")):
		"goal":
			_scored = int(e.get("team", 0))
			_pulse = [[], []]
		"post":
			var t := 0 if m.puck.pos.z * Rink.attack_sign(0) > 0.0 else 1     # whose shot: that end is being attacked
			_feel(t, GROAN, 1.5, 1.0)
			_feel(1 - t, RELIEF, 1.0, 0.5)
		"save":
			var sp := float(e.get("speed", 0.0))
			var g := int(e.get("who", -1))
			if sp >= BIG_SAVE and g >= 0 and g < m.skaters.size() and not bool(e.get("dead", false)):
				var k := clampf(0.5 + (sp - BIG_SAVE) / 20.0, 0.5, 1.0)
				_feel(m.skaters[g].team, RELIEF, 1.4, k)
				_feel(1 - m.skaters[g].team, GROAN, 1.2, k)
		"check":
			var tier := String(e.get("tier", ""))
			if bool(e.get("down", false)) or tier == "explode":
				_hit(e, m, 1.0)
			if tier not in ["nothing", "holy", "brace"]:
				_shake(m, int(e.get("target", -1)))
		"pin":
			_hit(e, m, 0.8)
			bang(e.get("pos", Vector3.ZERO))
		"head_off", "blast_hit":
			_hit(e, m, 1.0)
			_shake(m, int(e.get("target", -1)))
		"arrow_hit", "smite_hit":
			if String(e.get("tier", "")) in ["explode", "head", "down"]:
				_hit(e, m, 0.8)
				_shake(m, int(e.get("target", -1)))


func _hit(e: Dictionary, m: Match, k: float) -> void:
	var by := int(e.get("who", -1))
	if by < 0 or by >= m.skaters.size():
		return
	_feel(m.skaters[by].team, ROAR, 1.3, k)
	_feel(1 - m.skaters[by].team, WINCE, 0.8, k)


func _shake(m: Match, target: int) -> void:
	if target >= 0 and target < m.skaters.size() and Rink.board_sd(m.skaters[target].pos) > -NEAR_BOARDS:
		bang(m.skaters[target].pos)


func _feel(side: int, mood: Array, secs: float, k: float) -> void:
	if _scored < 0:
		_pulse[side] = [mood, _t + secs, k]


## Someone hit the boards at `at`: the fans at the glass there bang on it.
func bang(at: Vector3) -> void:
	bangs += 1
	for f in fans:
		if f.glass and Vector2(f.node.position.x - at.x, f.node.position.z - at.z).length() < BANG_R:
			f.until = _t + BANG_T + 0.6 * float(f.me)
			_act(f)


## A goal's replay: s of play from the goal, the replay's speed. They live through it again: coming in before the goal,
## wild after it.
func replay(u: float, speed: float) -> void:
	var team := _scored
	if team < 0:
		return
	_rate = speed
	if cast != null:
		cast.replay(u)
	if u < 0.0:
		var k := smoothstep(-2.8, -1.0, u)
		want[team] = _mix(REST, RUSH, k)
		want[1 - team] = _mix(REST, DREAD, k)
		if not _replaying:
			now = [want[0].duplicate(), want[1].duplicate()]
	else:
		want[team] = WILD
		want[1 - team] = SAD
	_replaying = true


## No match (the menus): at their ease.
func rest() -> void:
	if cast != null:
		cast.rest()
	want = [REST, REST]
	_pulse = [[], []]
	_scored = -1
	_paused = false
	_rate = 1.0
	_replaying = false


static func _mix(a: Array, b: Array, k: float) -> Array:
	var out := []
	for i in a.size():
		out.append(lerpf(a[i], b[i], k))
	return out


func _process(dt: float) -> void:
	advance(dt)


func advance(dt: float) -> void:
	dt *= _rate
	_t += dt
	if cast != null:
		cast.advance(dt, _rate)
	for side in 2:
		var to: Array = want[side]
		var p: Array = _pulse[side]
		if not p.is_empty() and not _replaying:
			if _t < float(p[1]):
				to = _mix(to, p[0], p[2])
			else:
				_pulse[side] = []
		var at: Array = now[side]
		for i in at.size():
			var more := absf(to[i]) > absf(at[i])
			at[i] = lerpf(at[i], to[i], 1.0 - exp(-dt * float(UP_RATE[i] if more else DOWN_RATE[i])))
		beats[side] += dt * float(at[PACE])
	for m in _mats:
		m.set_shader_parameter("mood0", Vector4(now[0][ARMS], now[0][RISE], now[0][SLUMP], now[0][HOP]))
		m.set_shader_parameter("mood1", Vector4(now[1][ARMS], now[1][RISE], now[1][SLUMP], now[1][HOP]))
		m.set_shader_parameter("beat0", Vector2(beats[0], now[0][LEAN]))
		m.set_shader_parameter("beat1", Vector2(beats[1], now[1][LEAN]))
	# a few of the animated ones make up their minds each frame
	if fans.is_empty():
		return
	var n := maxi(1, ceili(fans.size() / 8.0))
	for i in n:
		_turn_i = (_turn_i + 1) % fans.size()
		_act(fans[_turn_i])
	for f in fans:
		if f["is"] == "cheer" and not f.own:       # (the arenas' own patrons have no roar: their node hops)
			var g := fposmod(beats[f.side] * 2.0 * float(f.pace) + float(f.me), 1.0)
			f.node.position.y = float(f.y) + float(now[f.side][HOP]) * 4.0 * g * (1.0 - g)


## What a fan does now. at_once: from a random point of the clip, with no blend (as it is put up).
func _act(f: Dictionary, at_once := false) -> void:
	var mood: Array = now[f.side]
	var ap: AnimationPlayer = f.ap
	if not is_instance_valid(ap):
		return
	var clip: String = f.clip
	var pace := 0.8 + 0.35 * float(mood[PACE])
	if not f.own:
		if _t < float(f.until):
			clip = "bang"
			pace = 1.0
		elif float(mood[SLUMP]) > float(f.me) * 0.9:
			clip = "slump" if ap.has_animation("slump") else "idle"
			pace = 0.7
		elif float(mood[ARMS]) > 0.08 + float(f.me) * 0.8:
			clip = "roar" if ap.has_animation("roar") else "cheer"
			pace = 0.8 + 0.15 * float(mood[PACE])
	if not ap.has_animation(clip):
		clip = f.clip
	ap.speed_scale = pace * float(f.pace) * _rate
	if clip != f["is"] or at_once:
		f["is"] = clip
		f.node.position.y = float(f.y)
		ap.play(clip, 0.0 if at_once else 0.2)
		if at_once or clip != "bang":
			ap.seek(float(f.me) * ap.get_animation(clip).length, true)


# --- for the picture tools and the checks -------------------------------------------------------------------------------

static func _roll(x: float) -> float:
	var v := sin(x * 91.17 + 3.1) * 4375.85
	return v - floorf(v)


## A painted fan as SHADER draws it now, from its UV2: [pose, hop m, lean m, sway m].
func drawn(uv2: Vector2) -> Array:
	var what := int(uv2.y)
	var side := what & 1
	var mood: Array = now[side]
	var me := uv2.x
	var b: float = beats[side] * (0.75 + 0.5 * (uv2.y - what)) + me * 37.0
	var f := b - floorf(b)
	var sad := _roll(me * 5.7) < float(mood[SLUMP])
	var up := not sad and _roll(floorf(b) * 0.137 + me * 7.3) < float(mood[ARMS])
	var tall := (what & 2) == 2 or _roll(floorf(b * 0.13) * 0.31 + me * 3.1) < float(mood[RISE])
	var g := fposmod(b * 2.0, 1.0)
	return [4 if sad else ((2 if f < 0.5 else 3) if up else (1 if tall else 0)),
			float(mood[HOP]) * (0.6 + 0.8 * me) * 4.0 * g * (1.0 - g) if up else 0.0, float(mood[LEAN]) * (0.5 + me),
			sin(b * 2.1 + me * 6.3) * 0.03]


## The arena's painted crowd as it stands now, moods and all, in its plain mesh: the exporters carry no shader.
func bake(mi: MeshInstance3D, rows := POSES) -> void:
	var arr := mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var uv2: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
	for i in v.size():
		var d := drawn(uv2[i])
		uv[i].y += float(d[0]) / rows
		if turned:
			uv[i].x += -0.5 if int(uv2[i].y) & 4 else 0.5
		v[i].y += float(d[1])
		if i & 3 >= 2:
			v[i] += n[i] * float(d[2]) + Vector3.UP.cross(n[i]).normalized() * float(d[3])
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	var mat := mi.mesh.surface_get_material(0)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(0, mat)
	mi.mesh = mesh
	if cast != null:
		cast.bake()
	for f in fans:
		f["is"] = ""
		_act(f, true)
