extends SceneTree
## One-timers, staged (#343): a passer feeds a bot waiting in front of their net, with only the goalie there and everyone else
## away in the far corner, 150 times a feed for the Barbarian, the Ranger (who has no one-timer there) and the Monk. Shows who is
## best at it, not how often it works in a match (nobody is in the way). About a minute:
##   godot --headless --path . --script res://tools/one_timer_sim.gd -- --x
func _go(role: String, from: Vector2, spot: Vector2, what: String, n: int) -> Array:
	var ot := 0
	var goals := 0
	var took := 0
	var otg := 0
	for k in n:
		var m := Match.new([[role, "ranger", "rogue"], Match.USUAL], ["realm", "greenskins"], {}, 5000 + k)
		m.phase = Match.Phase.PLAY
		m.clock = 100.0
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
		var one := false
		var got := false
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
					if String(e["kind"]) == "shot" and bool(e.get("one_timer", false)): one = true
					if String(e["kind"]) == "receive": got = true
			if m.phase == Match.Phase.GOAL:
				if m.score[0] == 1:
					goals += 1
					otg += 1 if one else 0
				break
			if m.phase != Match.Phase.PLAY: break
		ot += 1 if one else 0
		took += 1 if got else 0
	return [took, ot, otg, goals]
func _init() -> void:
	for f in [["across the slot", Vector2(8, 5), Vector2(-2.0, 4.0), "pass"], ["from the corner", Vector2(9, 0.5), Vector2(0.0, 4.0), "pass"], ["from the point", Vector2(4, 17), Vector2(0.5, 4.0), "pass"], ["a point shot", Vector2(3, 17), Vector2(0.5, 3.5), "shot"]]:
		for r in ["heavy", "ranger", "monk"]:
			var x := _go(r, f[1], f[2], f[3], 150)
			print("%-16s %-7s took %d, one-timed %d, %d of those in (%.0f%%), all goals %d of 150" % [f[0], r, x[0], x[1], x[2], 100.0 * x[2] / maxf(x[1], 1), x[3]])
	print("DONE")
	quit()
