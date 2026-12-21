class_name HatShower
extends Node3D
## Hats for a hat trick (#300, the owner: "Let's also add hats for a hat trick."): a skater's third goal of the match
## (and the sixth, the ninth ...) and the crowd throws its hats on the ice: they arc in over the glass from the stands
## all round, most of them toward the goal's end, tumbling, land, hop once, slide a little and lie there.
##
## A view only. The sim counts (Match.goals_by) and the goal event carries the scorer's goal number `n`, so an online
## client's hats fall for the same goal as the host's; nothing here goes back into the sim, the hats touch nothing.
## The timing, in seconds of the goal's pause (Match.phase_t):
##   0      GOAL!, the horn; from FIRST the hats leave the stands (Hud.hat_trick: HAT TRICK! at 0.9 s)
##   1.3 on they come down, most of them by LEAD
##   LEAD   the goal replay (or once the scorer's celebration is over, when that's later: Replay.lead, #436): no hats in it, they weren't there yet
##   after it (or after a person skips it) TAIL s of live ice with the hats lying about, the last FADE s of them
##          shrinking away: gone when the skaters line up for the faceoff
## So a hat trick's pause is longer than another goal's (hold()); online the host's pause is everyone's, as always.
##
## Cheap: CAP hats, one MultiMesh a kind (KINDS) and one for their soft shadows: 6 draws, built as the match starts
## (nothing to load when the goal goes in) and hidden until then; each hat's whole flight is worked out when it's
## thrown, and once they all lie still a frame costs nothing. The shapes are built here, their paint is one sheet
## (assets/fx/hats.png, tools/make_hats.py). Medieval hats only, in neither team's colour, no green (the Greenskins').

const EVERY := 3               # a hat trick: this many goals by one skater (and every so many after)
const CAP := 120               # hats, shared out evenly over KINDS
const KINDS := ["wizard", "cap", "straw", "jester", "kettle"]
const SIZE := 1.5              # drawn this much bigger than life (a brim 0.8-1.1 m across): seen from the player's camera
const LEAD := 3.0              # s of the live goal before a hat trick's replay, at least (another goal's: Replay.lead) ...
const TAIL := 1.0              # ... and of live ice after it (Replay.TAIL)
const FADE := 0.35             # s at the very end over which the hats shrink away
const A_FRAME := 8             # flights worked out a frame
const FIRST := 0.1             # s into the goal the first hat is thrown ...
const LAST := 1.5              # ... and the last
const FLIGHT := 1.1            # s in the air at least (longer where the glass has to be cleared) ...
const LONGEST := 1.9           # ... and at most (a throw that would need longer is thrown from somewhere else)
const FALL := 8.5              # m/s2: a hat is light
const CLEAR := Rink.GLASS_H + 0.7   # m up where it crosses the boards
const HOP_T := 0.26            # s: one small hop as it lands ...
const HOP := 0.16              # ... this high
const SLIDE_T := 0.75          # s it slides after landing
const APART := 0.95            # m between two lying, where there is room
const NEAR := 2.2              # m from a camera: closer, a hat fades out
const ROWS := 6                # the paint sheet's rows: KINDS, then the lining, the feather and the bell
const SEGS := 20               # sides round a hat

static var _meshes: Array = []         # a mesh a kind, built once
static var _rests: Array = []          # a kind's ways of lying: [[basis, height of its origin], ...]

var t := -1.0                  # s since the goal, -1: no hats
var landed := 0                # hats down so far (the checks)
var _mms: Array[MultiMesh] = []
var _shadows: MultiMesh
var _ring: Array = []          # the boards' outline, where a hat comes over
var _arena := 1
var _hats: Array = []          # see _throw
var now: Array[Transform3D] = []      # each hat as it is drawn now, and its shadow (headless keeps no MultiMesh)
var now_sh: Array[Transform3D] = []
var _rng := RandomNumberGenerator.new()
var _focus := Vector3.ZERO
var _still := false            # every hat lies still and full size: nothing to write


## n goals by one skater so far: is the one just scored a hat trick?
static func is_trick(n: int) -> bool:
	return n > 0 and n % EVERY == 0


## A goal's replay starts this long into its pause; live ice after it; Match.goal_hold for it (n: the scorer's goal,
## how: their celebration, Skater.cheer).
static func lead(n: int, how: int) -> float:
	return maxf(LEAD, Replay.lead(how)) if is_trick(n) else Replay.lead(how)


static func tail(n: int) -> float:
	return TAIL if is_trick(n) else Replay.TAIL


static func hold(n: int, how: int) -> float:
	return Replay.hold(how) + lead(n, how) - Replay.lead(how) + tail(n) - Replay.TAIL


func _init() -> void:
	name = "HatShower"
	visible = false
	if _meshes.is_empty():
		_build()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/fx/hats.png")
	mat.roughness = 0.85
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER   # (one flying past a camera never fills its picture)
	mat.distance_fade_min_distance = 0.7
	mat.distance_fade_max_distance = NEAR
	var box := AABB(Vector3(-Rink.HALF_W - 12.0, -0.5, -Rink.HALF_L - 12.0),
			Vector3(Rink.HALF_W * 2.0 + 24.0, 16.0, Rink.HALF_L * 2.0 + 24.0))
	for k in KINDS.size():
		_mms.append(_multi(_meshes[k], mat, ceili(float(CAP) / KINDS.size()), "Hats_" + String(KINDS[k]), box))
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	var dark := StandardMaterial3D.new()
	dark.albedo_texture = load("res://assets/rink/blob.png")
	dark.albedo_color = Color(0.1, 0.13, 0.22, 0.6)
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.render_priority = -1
	_shadows = _multi(quad, dark, CAP, "HatShadows", box)
	now.resize(CAP)
	now_sh.resize(CAP)
	_ring = RinkView.outline(0.0, 0.6, 18)


func _multi(mesh: Mesh, mat: Material, n: int, nm: String, box: AABB) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = n
	var mi := MultiMeshInstance3D.new()
	mi.name = nm
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # (the soft shadows under them instead, in every arena)
	mi.custom_aabb = box
	add_child(mi)
	return mm


## The arena standing (Settings "arena": 1 castle, 2 tavern, 3 elven): where its crowd is.
func setup(arena: int) -> void:
	_arena = arena


## The goal just went in: the crowd throws. at: between the scorer and the net (most hats land round there); seed_value: the
## same one throws the same hats.
func start(at: Vector3, seed_value: int) -> void:
	_rng.seed = seed_value
	_focus = Vector3(clampf(at.x, -6.0, 6.0), 0.0, signf(at.z) * minf(absf(at.z), Rink.GOAL_Z - 7.0))
	_hats.clear()
	_more(A_FRAME)
	t = 0.0
	landed = 0
	_still = false
	visible = true
	_place(1.0)


## Works out the next n hats' flights (a few a frame, ahead of their throws: all at once would be a hitch at the goal).
func _more(n: int) -> void:
	while n > 0 and _hats.size() < CAP:
		_hats.append(_throw(_rng, _hats.size(), _focus))
		n -= 1


func clear() -> void:
	t = -1.0
	_hats.clear()
	visible = false


## A live frame: dt s on; left: s until the goal's pause ends (they shrink away over the last FADE).
func sync(dt: float, left := INF) -> void:
	if t < 0.0:
		return
	t += dt
	visible = true
	_more(A_FRAME)
	var size := clampf(left / FADE, 0.0, 1.0)
	if not _still or size < 1.0:
		_place(size)


## A frame of the goal's replay: out of it, coming down meanwhile all the same.
func hide_for_replay(dt: float) -> void:
	if t >= 0.0:
		t += dt
	visible = false


## How many are in the air now, and how many lie (or slide) on the ice (the checks, tools).
func flying() -> int:
	return _hats.filter(func(h): return t > float(h.t0) and t < float(h.t0) + float(h.dur)).size() if t >= 0.0 else 0


func on_ice() -> int:
	return _hats.filter(func(h): return t >= float(h.t0) + float(h.dur)).size() if t >= 0.0 else 0


## Where each lies in the end (the checks).
func spots() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for h in _hats:
		out.append(h.lie)
	return out


# --- the flight ---------------------------------------------------------------------------------------------------------

## One hat: where from, where to and how it turns: {kind, t0 (thrown), dur (in the air), from, to (lands), lie (stops),
## rest (its basis lying), up (its origin's height then), axis, turns, yaw, yaw1, vy}.
func _throw(rng: RandomNumberGenerator, i: int, focus: Vector3) -> Dictionary:
	var kind := i % KINDS.size()
	var rest: Array = _rests[kind][rng.randi() % _rests[kind].size()]
	var up: float = rest[1]
	var fly := []
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var lie := Vector3.ZERO
	var good := false
	for go in 120:      # (the last of them anywhere on the ice, on another hat if need be)
		var r: Array = _ring[rng.randi() % _ring.size()]
		var nrm: Vector3 = r[1]
		from = _hand(rng, r[0], nrm)
		if from == Vector3.INF:
			continue
		var across := Vector3(-nrm.z, 0.0, nrm.x)
		to = (r[0] as Vector3) - nrm * rng.randf_range(2.0, 13.5) + across * rng.randf_range(-3.5, 3.5)
		if go < 80 and rng.randf() > 0.12 + exp(-pow(to.distance_to(focus) / 11.0, 2.0)):
			continue
		var way := to - from
		way.y = 0.0
		lie = to + way.normalized() * rng.randf_range(0.5, 1.9)
		if go < 80 and _hats.any(func(h): return (h.lie as Vector3).distance_squared_to(lie) < APART * APART):
			continue   # (not on another)
		fly = _flight(rng, from, to, up)
		good = _free(to) and _free(lie) and fly[1] <= LONGEST
		if good:
			break
	if not good:
		from = Vector3(Rink.HALF_W + 5.0, 5.0, focus.z) * Vector3(-1.0 if i % 2 == 0 else 1.0, 1.0, 1.0)
		to = focus
		lie = focus
		fly = _flight(rng, from, to, up)
	var a := rng.randf_range(0.0, TAU)
	return {"kind": kind, "t0": lerpf(FIRST, LAST, pow(float(i) / CAP, 1.2)) + rng.randf_range(0.0, 0.1), "dur": fly[1],
			"from": from, "to": to, "lie": lie, "rest": rest[0], "up": up,
			"axis": Vector3(cos(a), rng.randf_range(-0.3, 0.3), sin(a)).normalized(),
			"turns": rng.randf_range(0.8, 2.2) * (1.0 if rng.randf() < 0.5 else -1.0),
			"yaw": rng.randf_range(0.0, TAU), "yaw1": rng.randf_range(-2.2, 2.2), "vy": fly[0]}


## [its speed upward, s in the air]: high enough to come over the glass, so longer in the air until it does.
static func _flight(rng: RandomNumberGenerator, from: Vector3, to: Vector3, up: float) -> Array:
	var out := maxf(Rink.board_sd(from), 0.0)
	var over := out / maxf(out - Rink.board_sd(to), 0.1)      # (how far along it crosses the boards)
	var dur := FLIGHT + rng.randf_range(0.0, 0.25)
	while true:
		var vy := (up - from.y) / dur + 0.5 * FALL * dur
		var tc := over * dur
		if from.y + vy * tc - 0.5 * FALL * tc * tc >= CLEAR or dur > LONGEST:
			return [vy, dur]
		dur += 0.05
	return []


## A hand in the crowd behind the boards at p (nrm: outward): a row of the castle's stands; the tavern's ground floor or
## its gallery's rail; the elven terraces or upper gallery. INF: nobody there.
func _hand(rng: RandomNumberGenerator, p: Vector3, nrm: Vector3) -> Vector3:
	var off := 0.0
	var y := 0.0
	match _arena:
		2:
			if rng.randf() < 0.35:
				off = 4.4
				y = 2.4
			else:
				off = 6.6
				y = TavernView.MEZ_Y + 1.6
				var q := p + nrm * off
				while absf(q.x) < TavernView.MEZ_X and absf(q.z) < TavernView.MEZ_Z:   # (its gallery is square in the corners)
					off += 0.5
					q = p + nrm * off
		3:
			var gallery := ElvenView._gallery_at(p, nrm)
			if not gallery and nrm.x > 0.99:
				return Vector3.INF       # the avenue: trees
			if gallery and rng.randf() < 0.6:
				off = ElvenView.GAL_O + 0.4
				y = ElvenView.UP_Y + 1.7
			else:
				off = ElvenView.BAL_O + 1.2
				y = 2.2
		_:
			var k := rng.randi_range(0, 7)
			off = RinkView.WALK + 0.85 + k * RinkView.ROW_D
			y = RinkView.PARAPET_H + k * RinkView.ROW_RISE + 1.9
	return p + nrm * off + Vector3(0.0, y, 0.0)


## Room to lie at p: off the boards, not on or in a net.
static func _free(p: Vector3) -> bool:
	if Rink.board_sd(p) > -0.9:
		return false
	var z := absf(p.z)
	return not (absf(p.x) < Rink.NET_W * 0.5 + 0.8 and z > Rink.GOAL_Z - 0.8 and z < Rink.GOAL_Z + Rink.NET_DEPTH + 0.8)


## Every hat where it is at t, `size` of its full size.
func _place(size: float) -> void:
	var at: Array[int] = []
	at.resize(KINDS.size())
	at.fill(0)
	landed = 0
	var moving := false
	var gone := Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0.0, -5.0, 0.0))
	for i in CAP:
		var h: Dictionary = _hats[i] if i < _hats.size() else {}
		var kind := i % KINDS.size()
		var s: float = t - float(h.get("t0", INF))
		var dur: float = h.get("dur", 0.0)
		var xf := gone
		var sh := gone
		if s > 0.0 and size > 0.001:
			var pos: Vector3
			var turn: Basis
			var grow := size * minf(s / 0.12, 1.0)
			if s < dur:
				var k := s / dur
				pos = (h.from as Vector3).lerp(h.to, k)
				pos.y = (h.from as Vector3).y + float(h.vy) * s - 0.5 * FALL * s * s
				turn = Basis(h.axis, float(h.turns) * TAU * (1.0 - k)) * Basis(Vector3.UP, float(h.yaw)) * (h.rest as Basis)
				moving = true
			else:
				landed += 1
				var after := s - dur
				var k := clampf(after / SLIDE_T, 0.0, 1.0)
				var ease := 1.0 - (1.0 - k) * (1.0 - k)
				pos = (h.to as Vector3).lerp(h.lie, ease)
				pos.y = h.up
				var rock := 0.0
				if after < HOP_T:
					var b := after / HOP_T
					pos.y += 4.0 * HOP * b * (1.0 - b)
					rock = sin(b * PI) * 0.35 * signf(float(h.turns))
				turn = Basis(h.axis, rock) * Basis(Vector3.UP, float(h.yaw) + float(h.yaw1) * ease) * (h.rest as Basis)
				moving = moving or k < 1.0
			pos.y = pos.y * grow if s >= dur else pos.y
			xf = Transform3D(turn.scaled(Vector3.ONE * grow), pos)
			if Rink.board_sd(pos) < -0.1:      # (its shadow on the ice, smaller the higher it is)
				var w := 1.15 * grow * clampf(1.15 - pos.y / 7.0, 0.25, 1.0)
				sh = Transform3D(Basis.from_scale(Vector3(w, 1.0, w)), Vector3(pos.x, 0.012 + 0.00005 * i, pos.z))
		else:
			moving = moving or s <= 0.0
		now[i] = xf
		now_sh[i] = sh
		_mms[kind].set_instance_transform(at[kind], xf)
		_shadows.set_instance_transform(i, sh)
		at[kind] += 1
	_still = not moving


## The hats as they are now, as plain meshes: for the picture tools' glTF export. Not those within NEAR of cams (there
## the game's fade out).
func bake(cams: Array = []) -> Node3D:
	var out := Node3D.new()
	out.name = "HatsBaked"
	if t < 0.0:
		return out
	for c in get_children():
		var mi := c as MultiMeshInstance3D
		var m: Mesh = mi.multimesh.mesh.duplicate()
		if m is PrimitiveMesh:
			m.material = mi.material_override
		else:
			m.surface_set_material(0, mi.material_override)
		var k := _mms.find(mi.multimesh)
		for i in CAP:
			if k >= 0 and i % KINDS.size() != k:
				continue
			var xf := now[i] if k >= 0 else now_sh[i]
			if xf.origin.y < -1.0 or cams.any(func(c): return xf.origin.distance_to(c) < NEAR):
				continue
			var one := MeshInstance3D.new()
			one.name = "%s_%d" % [mi.name, i]
			one.mesh = m
			one.transform = xf
			out.add_child(one)
	return out


## One of each kind as it sits, and behind it lying its last way, in a row across at p (tools/match_shot.gd --kinds).
static func row(p: Vector3) -> Node3D:
	var out := Node3D.new()
	out.name = "HatRow"
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/fx/hats.png")
	mat.roughness = 0.85
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for k in KINDS.size():
		for way in 2:
			var rest: Array = _rests[k][0 if way == 0 else -1]
			var mi := MeshInstance3D.new()
			mi.name = "Hat_%s_%d" % [KINDS[k], way]
			mi.mesh = _meshes[k]
			mi.material_override = mat
			mi.transform = Transform3D(Basis(Vector3.UP, 2.6) * (rest[0] as Basis), p + Vector3(1.25 * (k - 2), rest[1], 1.2 * way))
			out.add_child(mi)
	return out


# --- the hats themselves ------------------------------------------------------------------------------------------------

## Each kind's mesh and the ways it can lie on the ice.
static func _build() -> void:
	for k in KINDS.size():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var pts := PackedVector3Array()
		var ways := [0.0]      # degrees it's tipped over as it lies
		match String(KINDS[k]):
			"wizard":          # a floppy brim, a tall cone, its tip bent over
				_turned(st, pts, k, [[0.36, 0.0, 0.0], [0.28, 0.012, 0.14], [0.19, 0.03, 0.3], [0.172, 0.06, 0.36],
						[0.16, 0.12, 0.45], [0.132, 0.21, 0.58], [0.1, 0.31, 0.72], [0.066, 0.41, 0.85], [0.034, 0.49, 0.94],
						[0.0, 0.54, 1.0]], func(p: Vector3, a: float) -> Vector3:
							var b := maxf(p.y - 0.2, 0.0) / 0.34
							var brim := smoothstep(0.19, 0.36, Vector2(p.x, p.z).length()) if p.y < 0.04 else 0.0
							return p + Vector3(0.2 * b * b, 0.035 * brim * sin(2.0 * a) - 0.12 * b * b * b, 0.0))
				_lining(st, pts, 0.165, 0.2)
				ways = [0.0, 0.0, 121.0, -116.0]
			"cap":             # felt, a peak in front, the brim turned up behind, a long feather
				var bend := func(p: Vector3, a: float) -> Vector3:
					var e := smoothstep(0.17, 0.27, Vector2(p.x, p.z).length()) if p.y < 0.1 else 0.0
					var front := 0.5 + 0.5 * cos(a)
					return Vector3(p.x * (1.0 + 0.5 * e * front * front) * 1.12, p.y + 0.12 * e * (1.0 - front), p.z * (1.0 - 0.12 * e))
				_turned(st, pts, k, [[0.27, 0.01, 0.0], [0.22, 0.0, 0.16], [0.17, 0.005, 0.33], [0.176, 0.05, 0.45],
						[0.17, 0.11, 0.6], [0.14, 0.165, 0.78], [0.08, 0.2, 0.9], [0.0, 0.205, 1.0]], bend)
				_lining(st, pts, 0.168, 0.14, 0.006, 1.13)
				_feather(st, pts)
				ways = [0.0, 0.0, 0.0, 180.0]
			"straw":           # a wide flat brim, a low crown
				_turned(st, pts, k, [[0.4, 0.0, 0.0], [0.3, 0.022, 0.2], [0.175, 0.02, 0.46], [0.175, 0.06, 0.55],
						[0.168, 0.12, 0.66], [0.13, 0.155, 0.8], [0.0, 0.165, 1.0]], func(p: Vector3, a: float) -> Vector3:
							var brim := smoothstep(0.2, 0.4, Vector2(p.x, p.z).length())
							return p + Vector3(0.0, 0.03 * brim * sin(3.0 * a + 0.6), 0.0))
				_lining(st, pts, 0.165, 0.1)
				ways = [0.0, 0.0, 180.0]
			"jester":          # a cream cuff and three horns, a bell on each
				_turned(st, pts, k, [[0.178, 0.0, 0.0], [0.19, 0.035, 0.1], [0.178, 0.075, 0.22], [0.17, 0.13, 0.4],
						[0.13, 0.18, 0.6], [0.0, 0.2, 0.9]], func(p: Vector3, _a: float) -> Vector3: return p)
				_lining(st, pts, 0.168, 0.07)
				for h in 3:
					var a := TAU * h / 3.0
					var out := Vector3(cos(a), 0.0, sin(a))
					_horn(st, pts, k, [out * 0.07 + Vector3.UP * 0.155, out * 0.15 + Vector3.UP * 0.23, out * 0.27 + Vector3.UP * 0.27,
							out * 0.37 + Vector3.UP * 0.2, out * 0.42 + Vector3.UP * 0.08], [0.1, 0.105, 0.075, 0.045, 0.014],
							h / 3.0)
					_bell(st, pts, out * 0.425 + Vector3.UP * 0.045, 0.042)
				ways = [0.0, 0.0, 180.0]
			"kettle":          # an iron brim sloping down, a round skull with a ridge
				_turned(st, pts, k, [[0.31, 0.0, 0.0], [0.3, 0.012, 0.07], [0.19, 0.065, 0.38], [0.18, 0.1, 0.46],
						[0.172, 0.16, 0.6], [0.135, 0.22, 0.76], [0.07, 0.255, 0.9], [0.0, 0.265, 1.0]],
						func(p: Vector3, _a: float) -> Vector3: return p)
				_lining(st, pts, 0.175, 0.16, 0.05)
				ways = [0.0, 0.0, 138.0, 180.0]
		st.index()
		_meshes.append(st.commit())
		var rests := []
		for w in ways:
			var b := Basis(Vector3.BACK, deg_to_rad(-float(w)))   # (over toward +x: the way the wizard's tip bends)
			var low := INF
			for p in pts:
				low = minf(low, (b * p).y)
			rests.append([b, -low * SIZE])
		_rests.append(rests)


## A shape turned round the upright axis: rings [radius, height, how far down the paint row], brim to top; bend moves
## each point (p, its angle). inside: facing in (a lining), from the sheet's last row.
static func _turned(st: SurfaceTool, pts: PackedVector3Array, row: int, rings: Array, bend: Callable, inside := false) -> void:
	var grid := []
	for r in rings:
		var line := []
		for j in SEGS + 1:
			var a := TAU * j / SEGS
			line.append(bend.call(Vector3(cos(a) * float(r[0]), float(r[1]), sin(a) * float(r[0])), a))
		grid.append(line)
	_skin(st, pts, grid, func(i: int, j: int) -> Vector2:
		var u := float(j) / SEGS
		return _uv(row, u * 0.48 + 0.01 if inside else u, float(rings[i][2])), -1.0 if inside else 1.0)


static func _uv(row: int, u: float, v: float) -> Vector2:
	return Vector2(u, (row + 0.03 + 0.94 * v) / ROWS)


## Triangles over a grid of points [ring][round], closed round; side: -1 turns it inside out.
static func _skin(st: SurfaceTool, pts: PackedVector3Array, grid: Array, uv: Callable, side: float) -> void:
	var n := grid.size()
	var m: int = grid[0].size() - 1
	var nrms := []
	for i in n:
		var line := []
		for j in m + 1:
			var du: Vector3 = grid[i][(j + 1) % m] - grid[i][(j + m - 1) % m]
			if du.length() < 1e-5:     # (the top, all one point: the ring before it says which way round)
				du = grid[maxi(i - 1, 0)][(j + 1) % m] - grid[maxi(i - 1, 0)][(j + m - 1) % m]
			var dv: Vector3 = grid[mini(i + 1, n - 1)][j] - grid[maxi(i - 1, 0)][j]
			if i == n - 1 and (grid[i][0] as Vector3).distance_to(grid[i][1]) < 1e-5:
				line.append(((grid[i][0] as Vector3) - (grid[i - 1][0] as Vector3 + grid[i - 1][m / 2]) * 0.5).normalized() * side)
			else:
				line.append(dv.cross(du).normalized() * side)
		nrms.append(line)
	for i in n - 1:
		for j in m:
			for tri in [[[i, j], [i + 1, j], [i, j + 1]], [[i, j + 1], [i + 1, j], [i + 1, j + 1]]]:
				var p: Array = tri.map(func(q): return grid[q[0]][q[1]])
				var face: Vector3 = (p[2] - p[0]).cross(p[1] - p[0])
				if face.length() < 1e-9:
					continue
				var order := [0, 1, 2] if face.dot(nrms[tri[0][0]][tri[0][1]] + nrms[tri[1][0]][tri[1][1]]) > 0.0 else [0, 2, 1]
				for q in order:
					st.set_normal(nrms[tri[q][0]][tri[q][1]])
					st.set_uv(uv.call(tri[q][0], tri[q][1]))
					st.add_vertex(p[q] * SIZE)
					pts.append(p[q])


## The dark inside of a crown r wide (long: longer front to back), h deep, from y0 up.
static func _lining(st: SurfaceTool, pts: PackedVector3Array, r: float, h: float, y0 := 0.004, long := 1.0) -> void:
	_turned(st, pts, ROWS - 1, [[r, y0, 0.1], [r * 0.95, y0 + h * 0.7, 0.5], [r * 0.6, y0 + h, 0.8], [0.0, y0 + h, 0.95]],
			func(p: Vector3, _a: float) -> Vector3: return p * Vector3(long, 1.0, 1.0), true)


## A jester's horn: a tube along path, narrowing by radii, two of the sheet's six panels from u0.
static func _horn(st: SurfaceTool, pts: PackedVector3Array, row: int, path: Array, radii: Array, u0: float) -> void:
	var sides := 10
	var grid := []
	var flat := Vector3((path[2] as Vector3).x, 0.0, (path[2] as Vector3).z).normalized()
	var across := Vector3.UP.cross(flat)
	for i in path.size():
		var along: Vector3 = ((path[mini(i + 1, path.size() - 1)] as Vector3) - path[maxi(i - 1, 0)]).normalized()
		var up := across.cross(along)
		var line := []
		for j in sides + 1:
			var a := TAU * j / sides
			line.append((path[i] as Vector3) - across * cos(a) * float(radii[i]) + up * sin(a) * float(radii[i]))
		grid.append(line)
	_skin(st, pts, grid, func(i: int, j: int) -> Vector2:
		return _uv(row, u0 + (absf(float(j) / sides * 2.0 - 1.0)) * 0.32 + 0.005, 0.3 + 0.65 * i / (path.size() - 1.0)), 1.0)


static func _bell(st: SurfaceTool, pts: PackedVector3Array, at: Vector3, r: float) -> void:
	var grid := []
	for i in 5:
		var b := PI * i / 4.0
		var line := []
		for j in 9:
			var a := TAU * j / 8.0
			line.append(at + Vector3(cos(a) * sin(b), -cos(b), sin(a) * sin(b)) * r)
		grid.append(line)
	_skin(st, pts, grid, func(i: int, j: int) -> Vector2: return _uv(ROWS - 1, 0.76 + 0.22 * j / 8.0, i / 4.0), 1.0)


## The cap's feather: from its band on one side, up and back, curling over at the end; two thin sheets, both lit from above.
static func _feather(st: SurfaceTool, pts: PackedVector3Array) -> void:
	var n := 9
	var mid := []
	for i in n:
		var k := float(i) / (n - 1)
		mid.append(Vector3(0.07 - 0.6 * k, 0.03 + 0.46 * k - 0.36 * k * k, 0.19 + 0.05 * sin(k * PI) - 0.05 * k))
	for face in [1.0, -1.0]:
		for i in n - 1:
			var quad := []
			for q in [[i, -1.0], [i, 1.0], [i + 1, 1.0], [i + 1, -1.0]]:
				var k := float(q[0]) / (n - 1)
				var along: Vector3 = ((mid[mini(q[0] + 1, n - 1)] as Vector3) - mid[maxi(q[0] - 1, 0)]).normalized()
				var flat := Vector3(0.0, 0.45, 1.0).normalized()
				var side := along.cross(flat).normalized()
				var wide := 0.01 + 0.062 * pow(sin(pow(k, 0.75) * PI), 0.6) * (0.75 + 0.25 * k)
				quad.append([(mid[q[0]] as Vector3) + side * wide * float(q[1]) + flat * 0.003 * float(face),
						_uv(ROWS - 1, 0.51 + 0.23 * k, 0.5 + 0.48 * float(q[1]))])
			var nrm := ((quad[2][0] - quad[0][0]) as Vector3).cross(quad[1][0] - quad[0][0])
			for j in ([0, 1, 2, 0, 2, 3] if nrm.z * float(face) > 0.0 else [0, 2, 1, 0, 3, 2]):
				st.set_normal(Vector3(0.0, 0.85, 0.52 * float(face)))
				st.set_uv(quad[j][1])
				st.add_vertex((quad[j][0] as Vector3) * SIZE)
				pts.append(quad[j][0])
