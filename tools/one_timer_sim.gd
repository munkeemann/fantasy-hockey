extends SceneTree
## One-timers, staged (#343, #348). Two reports, about two minutes together:
##   godot --headless --path . --script res://tools/one_timer_sim.gd -- --x
## 1. The hold (#375; #348's window is the bots' now): a person waits 4.5 m in front of the net with LT held and lets go a set
##    number of ticks early or late of the puck's coming to his stick (held then: the one-timer as it comes; let go before:
##    nothing, he takes it); what came of it, by the pass's speed, where it comes from and the class. Online: LT pressed a set
##    number of ticks after the puck came on the host.
## 2. Bots: a passer feeds a bot waiting in front of their net, with only the goalie there and everyone else away in the far
##    corner, 150 times a feed for the Barbarian, the Ranger (who has no one-timer there) and the Monk, then the Barbarian and the
##    Monk at the four levels. Shows who is best at it, not how often it works in a match (nobody is in the way).
##    --window only the first, --bots only the second.


## One pass to a person, LT let go `off` ticks after it would come to him (below 0 before); `press` >= 0: LT up instead, pressed that
## many ticks after it came. [result, the shot's power, how long LT-held it takes to come (ticks)].
func _person(role: String, way: Vector2, speed: float, off: int, arrive: int, offset := 0.0, lag := 0, press := -1) -> Array:
	var m := Match.new([[role, "ranger", "rogue"], Match.USUAL], ["realm", "greenskins"], {0: 0}, 11)
	m.phase = Match.Phase.PLAY
	m.practice = true
	var net := Rink.target_goal(0)
	var sg := signf(net.z)
	for s in m.skaters:
		if not s.is_goalie():
			s.pos = Vector3(-12.0 + s.id * 0.6, 0.0, -sg * 28.0)
	var c: Skater = m.skaters[0]
	c.pos = Vector3(0.0, 0.0, net.z - sg * 4.5)
	c.facing = atan2(0.0, sg)
	var it := Intent.new()
	it.aim = Vector3(0.1, 0.02, sg).normalized()
	it.aim_from = c.pos + Vector3(0.0, 1.5, 0.0)
	it.shoot = true
	it.lag = lag * Match.DT
	var its: Array = []
	for s in m.skaters:
		its.append(Intent.new())
	its[0] = it
	for k in 30:
		m.step(its)
	var d := Vector3(way.x, 0.0, way.y * sg).normalized()
	m.puck.holder = -1
	m.puck.pos = c.blade() - d * 6.0 + Vector3(-d.z, 0.0, d.x) * offset
	m.puck.pos.y = m.puck.rest_y()
	m.puck.vel = d * speed
	m.puck.last_team = 0
	m.puck.last_touch = 1
	for k in 200:
		if press >= 0:
			it.shoot = k >= arrive + press
		elif arrive >= 0 and k == arrive + off + lag:
			it.shoot = false
		m.step(its)
		for e in m.events:
			if int(e.get("who", -1)) != 0:
				continue
			if arrive < 0 and e["kind"] == "receive":
				return ["", 0.0, k]
			if e["kind"] == "shot":
				return ["one-timer" if e["one_timer"] else "an ordinary shot", float(e.get("timed", 0.0)), k]
			if e["kind"] == "whiff":
				return [String(e["why"]), 0.0, k]
	return ["nothing", 0.0, 200]


func _window() -> void:
	print("THE HOLD (#375): the power of the one-timer by the ticks (1/60 s) LT is let go before (-) or after (+) the puck comes to")
	print("his stick; n: nothing (let go before it came: he just took it), e/f: a whiff (should never show), s: an ordinary shot")
	for role in ["heavy", "monk"]:
		for w in [["from the side", Vector2(1, 0)], ["from behind the net", Vector2(-0.6, -0.8)], ["from behind him", Vector2(0, 1)]]:
			for v in [5.0, 10.0, 15.0, 20.0, 24.0, 30.0]:
				var arrive := int(_person(role, w[1], v, 0, -1)[2])
				var row := ""
				var n := 0
				for off in range(-11, 12):
					var r := _person(role, w[1], v, off, arrive)
					if r[0] == "one-timer":
						n += 1
						row += " %3d" % roundi(float(r[1]) * 100.0)
					else:
						row += "   " + {"early": "e", "late": "l", "far": "f", "an ordinary shot": "s", "nothing": "n"}.get(r[0], "?")
				print("%-6s %-20s %2d m/s: -11%s  +11 | %d ticks, %.2f s" % [role, w[0], int(v), row, n, n / 60.0])
	print("a pass %s" % ", ".join(PackedStringArray([0.5, 0.7, 1.0, 1.5].map(func(o): return "%.1f m wide: %s" % [o, _person("heavy", Vector2(1, 0), 18.0, -2,
			int(_person("heavy", Vector2(1, 0), 18.0, 0, -1)[2]), o)[0]]))))
	for lag in [0, 6, 9, 15, 20]:
		var ar := int(_person("heavy", Vector2(1, 0), 18.0, 0, -1)[2])
		var row := ""
		for off in range(-9, 10):
			var r := _person("heavy", Vector2(1, 0), 18.0, off, ar, 0.0, lag, off if off > 0 else -1)
			row += " %3d" % roundi(float(r[1]) * 100.0) if r[0] == "one-timer" else "   " + {"early": "e", "late": "l", "far": "f", "an ordinary shot": "s", "nothing": "n"}.get(r[0], "?")
		print("online, %2d ticks behind (%3d ms), 18 m/s from the side, let go -9..0 / pressed 1..9 after: -9%s  +9" % [lag, roundi(lag * 1000.0 / 60.0), row])


func _go(role: String, from: Vector2, spot: Vector2, what: String, n: int, level := 1) -> Dictionary:
	var out := {"took": 0, "hit": 0, "whiff": 0, "held": 0, "in": 0, "goals": 0}
	for k in n:
		var m := Match.new([[role, "ranger", "rogue"], Match.USUAL], ["realm", "greenskins"], {}, 5000 + k)
		m.phase = Match.Phase.PLAY
		m.clock = 100.0
		m.difficulty = level
		var net := Rink.target_goal(0)
		var sg := signf(net.z)
		for s in m.skaters:
			if not s.is_goalie():
				s.pos = Vector3(-12.0 + s.id * 0.6, 0.0, -sg * 28.0)
				s.state = Skater.State.SKATE
		var c: Skater = m.skaters[0]
		var p: Skater = m.skaters[1]
		var rr := RandomNumberGenerator.new()
		rr.seed = 77 + k
		var side := 1.0 if k % 2 == 0 else -1.0
		c.pos = Vector3(side * (spot.x + rr.randf_range(-0.6, 0.6)), 0.0, net.z - sg * (spot.y + rr.randf_range(-0.4, 0.4)))
		p.pos = Vector3(side * (from.x + rr.randf_range(-0.8, 0.8)), 0.0, net.z - sg * (from.y + rr.randf_range(-0.8, 0.8)))
		c.facing = atan2(p.pos.x - c.pos.x, p.pos.z - c.pos.z)
		p.facing = atan2(c.pos.x - p.pos.x, c.pos.z - p.pos.z)
		m.give_puck(p)
		var got := {}
		for t in 200:
			var its: Array = []
			for s in m.skaters: its.append(Intent.new())
			for g in [0, 1]: its[m.goalie(g).id] = Bot.think(m, m.goalie(g).id)
			var b: Intent = Bot.think(m, 0)
			b.move = Vector3.ZERO
			b.pass_held = false
			b.ability = false
			b.check = false
			its[0] = b
			if t == 30:
				if what == "pass": m.pass_puck(p, (c.blade() - p.blade()).normalized(), 0.6)
				else: m.release(p, Vector3(c.blade().x, 0.1, c.blade().z) + (c.blade() - p.blade()).normalized() * 3.0, 30.0, true, -1)
			m.step(its)
			for e in m.events:
				if int(e.get("who", -1)) == 0:
					match String(e["kind"]):
						"shot":
							if bool(e.get("one_timer", false)): got["hit"] = true
						"receive": got["took"] = true
						"whiff": got["whiff"] = true
						"swing_held": got["held"] = true
			if m.phase == Match.Phase.GOAL:
				if m.score[0] == 1:
					out["goals"] += 1
					out["in"] += 1 if got.has("hit") else 0
				break
			if m.phase != Match.Phase.PLAY: break
		for g in got:
			out[g] += 1
	return out


func _bots() -> void:
	var feeds := [["across the slot", Vector2(8, 5), Vector2(-2.0, 4.0), "pass"], ["from the corner", Vector2(9, 0.5), Vector2(0.0, 4.0), "pass"],
			["from the point", Vector2(4, 17), Vector2(0.5, 4.0), "pass"], ["a point shot", Vector2(3, 17), Vector2(0.5, 3.5), "shot"]]
	for f in feeds:
		for r in ["heavy", "ranger", "monk"]:
			_row(f, r, 1, 150)
	print("BY LEVEL")
	for level in [1, 2, 3, 4]:
		for r in ["heavy", "monk"]:
			_row(feeds[0], r, level, 300)


func _row(f: Array, r: String, level: int, n: int) -> void:
	var x := _go(r, f[1], f[2], f[3], n, level)
	var tries: int = x["hit"] + x["whiff"] + x["held"]
	print("%-16s %-7s %-7s took %d, one-timed %d, whiffed %d, too late %d (met %.0f%% of the swings, %.0f%% of the tries); %d of those in (%.0f%%), all goals %d of %d" % [
			f[0], r, Bot.LEVEL_NAMES[level - 1], x["took"], x["hit"], x["whiff"], x["held"], 100.0 * x["hit"] / maxf(x["hit"] + x["whiff"], 1),
			100.0 * x["hit"] / maxf(tries, 1), x["in"], 100.0 * x["in"] / maxf(x["hit"], 1), x["goals"], n])


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if not "--bots" in a:
		_window()
	if not "--window" in a:
		_bots()
	print("DONE")
	quit()
