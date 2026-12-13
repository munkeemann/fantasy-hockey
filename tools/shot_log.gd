extends SceneTree
## Bot-only matches written as a play log (#129), so tools/shot_review.py can read bots' shots the way it reads a
## person's session: godot --headless --path . --script res://tools/shot_log.gd -- --games=10 --seed=100 --out=DIR
## Writes DIR/log.jsonl: a session line, then per match a start line (every skater a bot), the sim's events with "@p"
## (every skater's [x, z]) and "@k" (the puck), "act" lines for state changes, and an end line. No snapshots.

func _init() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var games := int(args.get("games", "10"))
	var seed0 := int(args.get("seed", "100"))
	var out := str(args.get("out", "user://shot_log"))
	DirAccess.make_dir_recursive_absolute(out)
	var f := FileAccess.open(out.path_join("log.jsonl"), FileAccess.WRITE)
	var lineup := [["heavy", "medium", "light"], ["heavy", "medium", "light"]]
	var gk := (Goalie as Script).get_script_constant_map()
	var consts := {}
	for k in ["MOVE_REACT", "REACT", "CATCH_MAX", "READ_ERR", "CUT_MAX", "NET_GREW"]:
		if gk.has(k):
			consts[k] = gk[k]
	f.store_line(JSON.stringify({"kind": "session", "t": 0.0, "v": 3, "tool": "shot_log", "games": games, "seed": seed0,
			"rink": {"NET_W": Rink.NET_W, "NET_H": Rink.NET_H, "GOAL_Z": Rink.GOAL_Z}, "goalie": consts}))
	for gi in games:
		var m := Match.new(lineup, ["realm", "greenskins"], {}, seed0 + gi)
		var lu := []
		for s in m.skaters:
			lu.append({"id": s.id, "team": s.team, "role": s.role, "person": "", "ctrl": "bot"})
		f.store_line(JSON.stringify({"kind": "start", "t": 0.0, "v": 3, "n": gi + 1, "practice": false, "drill": "",
				"seed": seed0 + gi, "lineup": lu}))
		var states := []
		for s in m.skaters:
			states.append(s.state)
		var ticks := 0
		while m.phase != Match.Phase.OVER and ticks < int((Match.LENGTH + 120.0) * 60.0):
			var intents: Array = []
			for i in m.skaters.size():
				intents.append(Bot.think(m, i))
			m.step(intents)
			ticks += 1
			var t := snappedf(ticks / 60.0, 0.001)
			var at := []
			for s in m.skaters:
				at.append([snappedf(s.pos.x, 0.001), snappedf(s.pos.z, 0.001)])
			var kp := m.puck.pos
			for e in m.events:
				if e["kind"] == "stride":
					continue
				var row := {}
				for k in e:
					row[k] = e[k]
				row["t"] = t
				row["@p"] = at
				row["@k"] = [snappedf(kp.x, 0.01), snappedf(kp.y, 0.01), snappedf(kp.z, 0.01)]
				f.store_line(JSON.stringify(row))
			for s in m.skaters:
				if s.state != states[s.id]:
					f.store_line(JSON.stringify({"kind": "act", "t": t, "who": s.id,
							"s": String(Skater.State.keys()[s.state]).to_lower(),
							"was": String(Skater.State.keys()[states[s.id]]).to_lower(), "puck": s.has_puck}))
					states[s.id] = s.state
		f.store_line(JSON.stringify({"kind": "end", "t": snappedf(ticks / 60.0, 0.001), "n": gi + 1, "score": m.score,
				"stats": m.stats}))
		print("game %d: %d-%d" % [gi + 1, m.score[0], m.score[1]])
	f.close()
	print("wrote ", out.path_join("log.jsonl"))
	quit()
