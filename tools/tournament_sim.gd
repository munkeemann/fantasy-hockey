extends SceneTree
## What a star is worth (#306): bot matches between two teams with the stars given, strength,skill,teamwork each (as
## Tournament makes them), each pair of teams played from both ends. Tournament.WORTH, FORM and WITS were set with it.
##
##   Godot_console.exe --headless --path . --script res://tools/tournament_sim.gd -- --b=1,1,1 [--a=3,3,3]
##                                                                              [--games=40] [--seed=1]
##   --b=1,3,0    teamwork 0: the same three classes as the other team, drawn at random (one star alone)
##   --random     instead: pairs of teams as the tournament draws them, and how well chance() foresaw the winners
##
## Each team's classes are drawn at random among the trios with its teamwork stars. Prints a RESULT line: a's wins, the
## goals, and what chance() says. A 3-minute match, sudden death after it.

func _initialize() -> void:
	var a := [3, 3, 3]
	var b := [3, 3, 3]
	var games := 40
	var seed0 := 1
	var random := false
	for arg in OS.get_cmdline_user_args():
		var v := arg.get_slice("=", 1)
		if arg.begins_with("--a="):
			a = Array(v.split(",")).map(func(x): return int(x))
		elif arg.begins_with("--b="):
			b = Array(v.split(",")).map(func(x): return int(x))
		elif arg.begins_with("--games="):
			games = int(v)
		elif arg.begins_with("--seed="):
			seed0 = int(v)
		elif arg == "--random":
			random = true
	var r := RandomNumberGenerator.new()
	var wins := 0
	var goals := [0, 0]
	var shots := [0, 0]
	var foreseen := 0.0
	var brier := 0.0
	var rows := []
	var ot := 0
	var ta := {}
	var tb := {}
	for g in games:
		if g % 2 == 0:
			r.seed = hash("calibrate %d %d" % [seed0, g])
			if random:
				ta = Tournament._rival(0, r)
				tb = Tournament._rival(1, r)
			else:
				ta = _team(a, r, [])
				tb = _team(b, r, ta.roles)
				if a[2] == 0:
					ta = _team(a, r, tb.roles)
		var end := g % 2
		var m := Match.new([ta.roles, tb.roles] if end == 0 else [tb.roles, ta.roles], ["realm", "greenskins"], {}, seed0 * 1000 + g)
		Tournament.prepare(m, end, ta)
		Tournament.prepare(m, 1 - end, tb)
		var ticks := 0
		while m.phase != Match.Phase.OVER and ticks < 60 * 420:
			var intents: Array = []
			for i in m.skaters.size():
				intents.append(Bot.think(m, i))
			m.step(intents)
			ticks += 1
		var won: bool = m.score[end] > m.score[1 - end]
		wins += 1 if won else 0
		ot += 1 if m.overtime else 0
		for t in 2:
			goals[t] += m.score[end if t == 0 else 1 - end]
			shots[t] += m.stats["shots"][end if t == 0 else 1 - end]
		var p := Tournament.chance(ta, tb)
		foreseen += p
		brier += pow(p - (1.0 if won else 0.0), 2.0)
		if random:
			rows.append("ROW %d %d %d %d" % [int(ta.strength) - int(tb.strength), int(ta.skill) - int(tb.skill), int(ta.teamwork) - int(tb.teamwork), 1 if won else 0])
	for row in rows:
		print(row)
	print("RESULT a %s b %s: a won %d of %d (%.0f%%), goals %.2f - %.2f, shots %.1f - %.1f, overtime %d; chance() says %.0f%%, Brier %.3f" % [
			"random" if random else str(a), "random" if random else str(b), wins, games, 100.0 * wins / games,
			float(goals[0]) / games, float(goals[1]) / games, float(shots[0]) / games, float(shots[1]) / games, ot,
			100.0 * foreseen / games, brier / games])
	quit()


## A team of these stars: a random trio with that teamwork (0: the trio given, or any).
func _team(stars: Array, r: RandomNumberGenerator, same: Array) -> Dictionary:
	var all := UiText.classes()
	var roles := same.duplicate()
	while roles.is_empty() or (int(stars[2]) > 0 and Tournament.teamwork(roles) != int(stars[2])):
		roles = []
		for p in 3:
			roles.append(all[r.randi_range(0, all.size() - 1)])
	return {"lord": 0, "roles": roles, "strength": int(stars[0]), "skill": int(stars[1]), "teamwork": Tournament.teamwork(roles)}
