extends RefCounted
## A client's notes on the match its host shows it (#548, scripts/net/host_watch.gd). Run by tests/sim_tests.gd (`t`: its ok).

var t: SceneTree


func _init(tests: SceneTree) -> void:
	t = tests


## A client's notes on the host: none on matches as they are played, whatever the line loses; and a match that can't be is noted.
func run() -> void:
	var lines := [["heavy", "ranger", "rogue"], ["paladin", "sorcerer", "druid"], ["cleric", "monk", "dragon"], ["bulwark", "riftweaver", "bard"]]
	var ways := ["", "", "", "", "score", "puck", "clock", "box", "goal"]
	for n in ways.size():
		var way: String = ways[n]
		var m := Match.new([lines[n % 4], lines[(n + 1) % 4]], ["realm", "greenskins"], {}, 548 + n)
		m.clock = 40.0
		var c := Match.new([lines[n % 4], lines[(n + 1) % 4]], ["realm", "greenskins"], {}, 1)
		NetSnap.apply(c, NetSnap.grab(m))
		var w := HostWatch.new()
		w.begin(c, 0)
		var evs := []
		var goals := 0
		for k in range(1, 60 * (50 if way == "" else 13)):
			var its := []
			for s in m.skaters:
				its.append(Intent.new() if s.is_goalie() else Bot.think(m, s.id))
			m.step(its)
			evs.append_array(m.events.duplicate(true))
			if way != "" and k % 300 == 200 and m.phase == Match.Phase.PLAY and m.score[0] + m.score[1] < 3:
				match way:
					"score":
						m.score[0] += 1
					"puck":
						m.puck.holder = -1
						for s in m.skaters:
							s.has_puck = false
						m.puck.pos.z = -m.puck.pos.z + (30.0 if absf(m.puck.pos.z) < 8.0 else 0.0)
					"clock":
						m.clock += 10.0
					"box":
						m.box.add(3, BoxScore.SHOTS, 9)
					"goal":
						evs.append({"kind": "goal", "team": 0 if m.puck.pos.z * Rink.target_goal(0).z < 0.0 else 1, "who": 0})
			goals = maxi(goals, m.score[0] + m.score[1])
			if k % 23 in [4, 5, 6]:
				continue      # (three ticks never drawn: their events come with the next)
			NetSnap.apply(c, NetSnap.grab(m))
			w.step(k, evs)
			evs = []
			if m.phase == Match.Phase.OVER:
				break
		var d := w.finish()
		var want: String = {"score": "the score isn't the goals seen", "puck": "the puck jumped", "clock": "the clock jumped", "box": "the box score isn't what was seen",
				"goal": "goal far from the net"}.get(way, "")
		if way == "":
			t.ok(d.is_empty() and w.finish().is_empty(), "#548: a match of %s v %s as it was played, %d goals: nothing to note (%s)" % [lines[n % 4], lines[(n + 1) % 4], goals, d])
		else:
			t.ok(not d.is_empty() and (d.flags as Dictionary).has(want), "#548: %s: noted (%s)" % [want, d.get("flags")])
