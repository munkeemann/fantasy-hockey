extends SceneTree
## Bot matches counted by size (#511: the puck rides further out on the bigger ones): who loses it to stick checks, from in
## front and from behind, who scores, who wins. Python: tools/balance/size_play.py runs it in parts and adds them up.
## godot --headless --path . --script res://tools/balance/size_play.gd -- --part=0/8 --games=120
const BY := {"light": ["light", "rogue", "sorcerer", "cleric", "riftweaver", "bard"], "medium": ["ranger", "monk", "druid"],
		"heavy": ["heavy", "paladin", "dragon", "bulwark"]}
const NEAR := 3.0              # m: a stick check at a carrier at most this far off is a try at him


func _initialize() -> void:
	var part := [0, 1]
	var games := 120
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			part = [int(a.get_slice("=", 1).get_slice("/", 0)), int(a.get_slice("/", 1))]
		elif a.begins_with("--games="):
			games = int(a.get_slice("=", 1))
	var out := {"win": {}, "size": {}}
	for w in BY:
		out.size[w] = {"games": 0, "carry": 0.0, "goals": 0, "steals": 0, "lost_stick": 0, "lost_hit": 0, "lost_other": 0, "tried_front": 0, "hit_front": 0,
				"tried_behind": 0, "hit_behind": 0, "behind_by": {}}
	var pairs := [["light", "medium"], ["medium", "heavy"], ["light", "heavy"]]
	for g in games:
		if g % int(part[1]) != int(part[0]):
			continue
		var teams := [[], []]
		var pair: Array = []
		if g % 2 == 0:                    # one of each size a side
			for t in 2:
				for w in BY:
					teams[t].append(BY[w][(g / 2 + t * 2) % (BY[w] as Array).size()])
		else:                             # three of a size against three of another, each from both ends
			pair = (pairs[(g / 4) % 3] as Array).duplicate()
			if (g / 2) % 2 == 1:
				pair.reverse()
			for t in 2:
				for k in 3:
					teams[t].append(BY[pair[t]][(g / 12 + k) % (BY[pair[t]] as Array).size()])
		_play(teams, 1000 + g / 4, pair, out)
	print("SIZEPLAY " + JSON.stringify(out))
	quit()


func _play(teams: Array, sd: int, pair: Array, out: Dictionary) -> void:
	var m := Match.new(teams, ["realm", "greenskins"], {}, sd)
	var tries := {}                       # checker -> [carrier's size, from behind, checker's size]
	for s in m.skaters:
		if not s.is_goalie():
			out.size[Skater.weight_of(s.role)].games += 1
	var ticks := 0
	while m.phase != Match.Phase.OVER and ticks < int((Match.LENGTH + 120.0) * 60.0):
		var its: Array = []
		for i in m.skaters.size():
			its.append(Bot.think(m, i))
		m.step(its)
		ticks += 1
		if m.phase == Match.Phase.PLAY and m.puck.holder >= 0 and not m.skaters[m.puck.holder].is_goalie():
			out.size[Skater.weight_of(m.skaters[m.puck.holder].role)].carry += Match.DT
		for e in m.events:
			match String(e["kind"]):
				"stick":
					tries.erase(int(e["who"]))
					var by: Skater = m.skaters[int(e["who"])]
					var c: Skater = m.skaters[m.puck.holder] if m.puck.holder >= 0 else null
					if c != null and c.team != by.team and not c.is_goalie() and by.pos.distance_to(c.pos) <= NEAR:
						var behind := (by.pos - c.pos).dot(c.forward()) < 0.0
						var row: Dictionary = out.size[Skater.weight_of(c.role)]
						row["tried_behind" if behind else "tried_front"] += 1
						tries[by.id] = behind
						if behind:
							var k := Skater.weight_of(by.role)
							row.behind_by[k] = [int((row.behind_by.get(k, [0, 0]) as Array)[0]) + 1, int((row.behind_by.get(k, [0, 0]) as Array)[1])]
				"steal":
					var c: Skater = m.skaters[int(e["from"])]
					if c.is_goalie():
						continue
					var row: Dictionary = out.size[Skater.weight_of(c.role)]
					row[{"stick": "lost_stick", "hit": "lost_hit"}.get(e["by"], "lost_other")] += 1
					var by: Skater = m.skaters[int(e["who"])]
					if not by.is_goalie():
						out.size[Skater.weight_of(by.role)].steals += 1
					if e["by"] == "stick" and tries.has(by.id):
						row["hit_behind" if tries[by.id] else "hit_front"] += 1
						if tries[by.id]:
							var k := Skater.weight_of(by.role)
							if row.behind_by.has(k):
								row.behind_by[k][1] += 1
						tries.erase(by.id)
				"goal":
					if int(e["who"]) >= 0 and not m.skaters[int(e["who"])].is_goalie():
						out.size[Skater.weight_of(m.skaters[int(e["who"])].role)].goals += 1
	if not pair.is_empty():
		var k := "%s v %s" % (pair if pair[0] < pair[1] else [pair[1], pair[0]])
		if not out.win.has(k):
			out.win[k] = [0, 0, 0]
		var d: int = int(m.score[0]) - int(m.score[1])
		if pair[0] > pair[1]:
			d = -d
		out.win[k][0 if d > 0 else (2 if d < 0 else 1)] += 1
