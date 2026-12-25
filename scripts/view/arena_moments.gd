class_name ArenaMoments
extends Node3D
## What the arena does when a goal goes in (#485): the netting bulges where the puck hit it, and the arena answers with one
## clear thing (RinkView.moment, each arena its own): the castle's braziers flare and its wall banners ripple, the tavern's
## hearths, torches and lanterns flare, the elven lanterns turn the scoring team's colour. Bigger and longer for an overtime
## winner; once more, a little softer, for the winners at the end of a match (Ending). Practice: the net alone. And a goal that
## goes in high sends the goalie's waterskin flying off the top of the net (`skins`, WaterSkin, #533), in practice too.
##
## A view only, worked out from the goal event, so it is the same on the host, a client, in split screen and in a recorded
## match. Everything is a function of the seconds since the goal: Game gives it the live clock (sync) or, in the goal's
## replay, the replay's (replay), so the net bulges again in slow motion and the fires are calm before it. The brightness is
## all out in the stands: the light on the ice hardly changes. It has settled long before the faceoff, and is let down at
## once (DOWN) when a goal's pause is cut short.
##
## Cheap: nothing is drawn or worked out when nothing happens. While it does: two draws more (the flares' cards, none in the
## elven arena), and one netting (and the castle's banners) laid again each frame from their own meshes, a few hundred points.

const PEAK := {"goal": 1.0, "winner": 1.5, "end": 0.8}      # how much of it ...
const HOLD := {"goal": 1.4, "winner": 3.6, "end": 2.2}      # ... s at full ...
const LEN := {"goal": 4.2, "winner": 7.0, "end": 5.0}       # ... and s till it is over
const RISE := 0.15             # s: up to full
const UP := 12.0               # 1/s it can go up ...
const DOWN := 3.5              # ... and down (a replay starting or ending, a pause cut short)
# The bulge: how far the netting gives, by the puck's speed, and how it comes back.
const GIVE := [0.2, 0.018, 0.65]   # m at a standstill, more a m/s, at most
const GIVE_R := 0.5            # m round the hit it is pulled out
const GIVE_RISE := 0.05        # s
const GIVE_BACK := 3.6         # 1/s it dies away
const GIVE_HZ := 15.0          # rad/s it swings to and fro
const GIVE_LEN := 1.6          # s till it hangs still again
const EDGE := 0.25              # m from the frame it is tied to: less and less give

var level := 0.0               # how much of the arena's answer shows now
var team := 0
var t := -1.0                  # s since the goal, -1: none
var _how := ""                 # a key of PEAK, "" the arena keeps still
var _view: RinkView
var _net: MeshInstance3D       # the netting that was hit, and its points hanging still
var _arrays: Array = []
var _rest := PackedVector3Array()
var _off := PackedVector3Array()    # how far each point goes at the bulge's full
var _hit_t := 0.0              # s after the goal the puck gets to the netting
var give := 0.0                # m the netting is out now (the checks)
var _still := true
var skins: Array[WaterSkin] = [WaterSkin.new(-1.0), WaterSkin.new(1.0)]     # one a net


func _init() -> void:
	for s in skins:
		add_child(s)


## The arena standing now.
func setup(view: RinkView) -> void:
	clear()
	_view = view


## The puck went in: `at`, `vel` as it crossed the line; for `p_team`; how: "goal", "winner" (in overtime), "" (practice).
func goal(p_team: int, at: Vector3, vel: Vector3, how: String) -> void:
	clear()
	team = p_team
	_how = how
	t = 0.0
	var m := meets(at, vel, Vector3(0.0, 0.0, signf(at.z) * Rink.GOAL_Z))
	_hit_t = clampf(float(m[2]) / maxf(vel.length(), 1.0), 0.0, 0.12)
	if WaterSkin.high(m[0]):
		skins[1 if at.z > 0.0 else 0].fly(m[0], vel.length(), _hit_t)
	_pull(m, vel.length())


## The match is over and `p_team` won it.
func win(p_team: int) -> void:
	_calm()          # (an overtime winner's waterskin lies where it fell)
	team = p_team
	_how = "end"
	t = 0.0


## Everything still, at once.
func clear() -> void:
	_calm()
	for s in skins:
		s.rest()


func _calm() -> void:
	t = -1.0
	_how = ""
	_lay_net(0.0)
	_net = null
	if level > 0.0 and _view != null and is_instance_valid(_view):
		_view.moment(team, 0.0, 0.0)
	level = 0.0
	_still = true


## A live frame, dt s on. on: the goal's pause (or the match's end) is still on; over: the final score is up.
func sync(dt: float, on: bool, over := false) -> void:
	for s in skins:
		s.sync(dt, on or over)
	if t < 0.0:
		return
	t += dt
	_show(t, dt, on)
	if t > maxf(float(LEN.get(_how, 0.0)), GIVE_LEN) and level <= 0.0:
		_calm()


## A frame of the goal's replay, `u` s from the goal (negative before it), dt real seconds on.
func replay(u: float, dt: float) -> void:
	for s in skins:
		s.replay(u, dt)
	if t < 0.0:
		return
	t += dt
	_show(u, dt, true)


func _show(at: float, dt: float, on: bool) -> void:
	var want := envelope(_how, at) if on else 0.0
	level = move_toward(level, want, dt * (UP if want > level else DOWN))
	_lay_net(bulge(at - _hit_t))
	if _view == null or (_still and level <= 0.0):
		return
	_still = level <= 0.0
	_view.moment(team, level, maxf(at, 0.0))


## How much of the arena's answer shows `at` s after the goal.
static func envelope(how: String, at: float) -> float:
	if at <= 0.0 or not PEAK.has(how):
		return 0.0
	return float(PEAK[how]) * smoothstep(0.0, RISE, at) * (1.0 - smoothstep(float(HOLD[how]), float(LEN[how]), at))


## The netting `at` s after the puck hit it: 1 all the way out, swinging back and to and fro till it hangs still.
static func bulge(at: float) -> float:
	if at <= 0.0 or at >= GIVE_LEN:
		return 0.0
	if at < GIVE_RISE:
		return sin(at / GIVE_RISE * PI * 0.5)
	var s := at - GIVE_RISE
	return exp(-GIVE_BACK * s) * (0.72 + 0.28 * cos(GIVE_HZ * s)) * (1.0 - smoothstep(GIVE_LEN - 0.5, GIVE_LEN, at))


# --- the net ------------------------------------------------------------------------------------------------------------

## Where a puck going `vel` from `at` (inside the cage at `goal`) meets the netting: [the place, the netting's outward way, m to it].
static func meets(at: Vector3, vel: Vector3, goal: Vector3) -> Array:
	var s := signf(goal.z)
	var d := vel.normalized() if vel.length() > 0.5 else Vector3(0.0, 0.0, s)
	if d.z * s < 0.2:
		d = (d + Vector3(0.0, 0.0, s)).normalized()      # (already coming back off it: on in, as it went)
	var hw := Rink.NET_W * 0.5
	var best := [at, Vector3(0.0, 0.0, s), INF]
	for f in [[Vector3(0, 0, s), (goal.z + s * Rink.NET_DEPTH - at.z) * s], [Vector3.RIGHT, hw - at.x], [Vector3.LEFT, hw + at.x],
			[Vector3.UP, Rink.NET_H - at.y]]:
		var n: Vector3 = f[0]
		var to := d.dot(n)
		if to > 0.001:
			var dist := maxf(float(f[1]), 0.0) / to
			if dist < float(best[2]):
				best = [at + d * dist, n, dist]
	return best


## The puck meets the netting (m: meets()'s answer) at `speed`.
func _pull(m: Array, speed: float) -> void:
	if _view == null:
		return
	var goal := Vector3(0.0, 0.0, signf((m[0] as Vector3).z) * Rink.GOAL_Z)
	_net = _view.get_node_or_null("Netting" + ("Plus" if goal.z > 0.0 else "Minus")) as MeshInstance3D
	if _net == null or _net.mesh == null or _net.mesh.get_surface_count() == 0:
		_net = null
		return
	var hit: Vector3 = m[0]
	var out: Vector3 = m[1]
	var in_ := EDGE + 0.15        # (a puck in the corner of it still shows: the pull's middle a little in from the frame)
	if absf(out.x) < 0.5:
		hit.x = clampf(hit.x, -Rink.NET_W * 0.5 + in_, Rink.NET_W * 0.5 - in_)
	if absf(out.y) < 0.5:
		hit.y = clampf(hit.y, 0.2, Rink.NET_H - in_)
	if absf(out.z) < 0.5:
		hit.z = signf(goal.z) * clampf(absf(hit.z), Rink.GOAL_Z + in_, Rink.GOAL_Z + Rink.NET_DEPTH - in_)
	var most := minf(float(GIVE[0]) + float(GIVE[1]) * speed, float(GIVE[2]))
	_arrays = _net.mesh.surface_get_arrays(0)
	_rest = _arrays[Mesh.ARRAY_VERTEX]
	var nrm: PackedVector3Array = _arrays[Mesh.ARRAY_NORMAL]
	_off = PackedVector3Array()
	_off.resize(_rest.size())
	for i in _rest.size():
		if absf(nrm[i].dot(out)) < 0.7:
			continue          # (another side of the cage)
		var p := _rest[i]
		var d := p - hit
		d -= out * d.dot(out)
		_off[i] = out * most * exp(-d.length_squared() / (2.0 * GIVE_R * GIVE_R)) * _loose(p, out, goal)


## How free the netting is at p: 0 where it is tied to the frame, 1 EDGE m from it.
static func _loose(p: Vector3, out: Vector3, goal: Vector3) -> float:
	var k := 1.0
	if absf(out.x) < 0.5:
		k *= smoothstep(0.0, EDGE, Rink.NET_W * 0.5 - absf(p.x))
	if absf(out.y) < 0.5:
		k *= smoothstep(0.0, EDGE, Rink.NET_H - p.y) * lerpf(0.35, 1.0, smoothstep(0.0, EDGE, p.y))
	if absf(out.z) < 0.5:
		var past := absf(p.z) - absf(goal.z)
		k *= smoothstep(0.0, EDGE, past) * smoothstep(0.0, EDGE, Rink.NET_DEPTH - past)
	return k


func _lay_net(k: float) -> void:
	if _net == null or not is_instance_valid(_net) or (k == 0.0 and give == 0.0):
		give = 0.0
		return
	var v := _rest.duplicate()
	give = 0.0
	for i in v.size():
		if _off[i] != Vector3.ZERO:
			v[i] += _off[i] * k
			give = maxf(give, _off[i].length() * absf(k))
	relay(_net.mesh as ArrayMesh, _arrays, v)


## A mesh of one surface with its points moved to `v` (and its normals `n`; its own arrays otherwise).
static func relay(mesh: ArrayMesh, arrays: Array, v: PackedVector3Array, n := PackedVector3Array()) -> void:
	var a := arrays.duplicate()
	a[Mesh.ARRAY_VERTEX] = v
	if not n.is_empty():
		a[Mesh.ARRAY_NORMAL] = n
	var mat := mesh.surface_get_material(0)
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	mesh.surface_set_material(0, mat)
