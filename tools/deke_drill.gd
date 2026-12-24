extends SceneTree
## One on one (#390): a carrier comes up the ice at a set bot defender 14 m out from his net, and either goes wide round
## him (no deke) or dekes once he is nearly in reach, then cuts to the slot. Prints, per bots' level, how often each way
## gets a chance (the slot with the puck, the defender a step off), how often the puck is lost, and how long it took.
## godot --headless --path . --script res://tools/deke_drill.gd -- [--tries=200] [--seed=1] [--levels=3,1] [--way=wide|deke]
## [--sprint] (#412: the carrier sprints) [--trace]
## The carrier is driven here (the same Intent a person's pad gives), the defender by Bot.think at the level.

const LINEUP := [["heavy", "medium", "light"], ["heavy", "medium", "light"]]
const CARRIER := 1        # team 0's medium
const DEFENDER := 4       # team 1's medium
const LIMIT := 4.5        # s a try lasts
const SLOT_D := 9.0       # m from the net's middle ...
const SLOT_X := 4.5       # ... and this far either side of the middle: the slot
const FREE := 1.5         # m: the defender no nearer

var force_side := 0.0     # --side=1 / -1: always that side (the carrier's right / left), 2: either at random
var lost_by := {}         # how the pucks were lost: stick (a stick check), hit (a body check), pickup (he skated onto it)
var sprint := false       # --sprint: the carrier sprints all the way (a person would, going wide)
var trace := false        # --trace: a line every 0.2 s and every check, deke_beat and steal
var beats := 0            # deke_beat events (#390): the defender a step behind


func _init() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var tries := int(args.get("tries", "200"))
	force_side = float(args.get("side", "0"))
	trace = args.has("trace")
	sprint = args.has("sprint")
	var rng := RandomNumberGenerator.new()
	rng.seed = int(args.get("seed", "1"))
	for lv in str(args.get("levels", "3,1")).split(","):
		for way in (["wide", "deke"] if not args.has("way") else [str(args["way"])]):
			lost_by = {}
			beats = 0
			var got := {"chance": 0, "lost": 0, "stuck": 0, "t": 0.0, "n_t": 0}
			for k in tries:
				var r := _try(int(lv), way, rng)
				got[r[0]] += 1
				if r[1] > 0.0:
					got.t += r[1]
					got.n_t += 1
			print("DRILL %-6s %-4s a chance %3d%%  lost %3d%%  stuck %3d%%  in the slot after %.2f s  (%d tries)" % [
					Bot.LEVEL_NAMES[int(lv) - 1], way, 100 * got.chance / tries, 100 * got.lost / tries,
					100 * got.stuck / tries, got.t / maxf(got.n_t, 1), tries] + ("  lost by %s" % str(lost_by) if not lost_by.is_empty() else "") + ("  beaten %d times" % beats if beats > 0 else ""))
	quit(0)


## One try: [outcome "chance" / "lost" / "stuck", seconds to the chance (0: none)]. A chance: the carrier in the slot
## (within SLOT_D of the net's middle, |x| under SLOT_X) with the puck, the defender no nearer than FREE m.
func _try(level: int, way: String, rng: RandomNumberGenerator) -> Array:
	var m := Match.new(LINEUP, ["realm", "greenskins"], {}, rng.randi())
	m.difficulty = level
	m.offside = false
	m.icing = false
	m.phase = Match.Phase.PLAY
	m.puck = Puck.new()
	var sg := Rink.attack_sign(0)
	var dir := Vector3(0, 0, sg)
	var net := Rink.target_goal(0)
	for s in m.skaters:
		if not s.is_goalie():
			s.pos = Vector3(-12.0 + s.id * 1.5, 0.0, -sg * 20.0)     # out of the way, behind the play
			s.vel = Vector3.ZERO
	var c := m.skaters[CARRIER]
	var d := m.skaters[DEFENDER]
	c.pos = Vector3(rng.randf_range(-0.4, 0.4), 0.0, net.z - sg * 24.0)
	c.facing = atan2(dir.x, dir.z)
	m.give_puck(c)
	c.vel = dir * c.top_speed(false) * rng.randf_range(0.8, 0.95)
	d.pos = Vector3(0.0, 0.0, net.z - sg * 14.0)      # set, between him and the net
	d.vel = Vector3.ZERO
	d.facing = atan2(-dir.x, -dir.z)
	# both ways go to the side away from him (his body a little to one side of the carrier's line), as Bot's carrier does
	var side := -signf((d.pos - c.pos).dot(c.right()))
	if side == 0.0:
		side = 1.0
	if force_side != 0.0:
		side = (1.0 if rng.randf() < 0.5 else -1.0) if force_side > 1.0 else force_side
	var away := c.right() * side         # (fixed at the start: c.right() turns as he does)
	var deke_at := rng.randf_range(2.7, 3.4)   # body to body: just outside his stick's reach (Match.DEKE_BEAT_R 3.5)
	var turned := false
	var how := "pickup"
	var t := 0.0
	while t < LIMIT:
		var its: Array = []
		for i in m.skaters.size():
			its.append(Intent.new() if i != DEFENDER else Bot.think(m, i))
		var it: Intent = its[CARRIER]
		it.sprint = sprint
		var to := d.pos - c.pos
		to.y = 0.0
		var ahead := to.dot(dir)
		var slot := net - dir * 5.0
		it.move = Vector3(slot.x - c.pos.x, 0.0, slot.z - c.pos.z).normalized()   # at the slot ...
		if ahead > 0.3 and absf(to.dot(away)) < 2.5:                               # ... unless he's in the way
			if way == "wide" and ahead < 7.0:
				it.move = (dir + away * 0.9).normalized()
			elif way == "deke" and to.length() < deke_at and not turned:
				it.move = away
				it.check = true
				turned = true
		m.step(its)
		t += Match.DT
		if trace and int(round(t / Match.DT)) % 12 == 0:
			var di: Intent = its[DEFENDER]
			print("  %s t %.2f c %s d %s dv %s back %s move %s gap %s" % [way, t, c.pos.snapped(Vector3.ONE * 0.1), d.pos.snapped(Vector3.ONE * 0.1), d.vel.snapped(Vector3.ONE * 0.1), di.backward, di.move.snapped(Vector3.ONE * 0.1), Bot.is_gapping(d, c)])
		for e in m.events:
			if e["kind"] == "deke_beat":
				beats += 1
			if trace and e["kind"] in ["deke_beat", "stick", "steal", "check"]:
				print("  t %.2f %s dist %.2f" % [t, e["kind"], (c.pos - d.pos).length()])
			if e["kind"] == "steal" or e["kind"] == "check" and int(e.get("target", -1)) == CARRIER:
				how = str(e.get("by", e["kind"]))
		if not c.has_puck:
			lost_by[how] = int(lost_by.get(how, 0)) + 1
			return ["lost", 0.0]
		var at := Vector3(c.pos.x - net.x, 0.0, c.pos.z - net.z)
		if at.length() < SLOT_D and absf(c.pos.x) < SLOT_X and (c.pos - d.pos).length() > FREE:
			return ["chance", t]
	return ["stuck", 0.0]
