extends "res://tools/balance/kit.gd"
## The balance suite: what each ability wins, on and off (ticket 243): one on one, two on two, loose pucks.

const PARTS := {"duel": "_part_duel", "twos": "_part_twos", "loose": "_part_loose"}
const DUELS := 80              # an attacker, a defender and a mode
const TWOS := 700              # a class, a side and a mode
const LOOSE := 500


## A rush by team `att`, bots playing it, with goalies: {goal, shot, on, lost (the defenders got it), uses}.
func _rush(m: Match, att: int, modes: Dictionary, most: int) -> Dictionary:
	var r := {"goal": false, "shot": false, "on": false, "lost": false, "uses": {}}
	var held := 0
	for i in most:
		var its := _none(m)
		for id in modes:
			its[id] = _think(m, id, modes[id])
		var cd := {}
		for id in modes:
			cd[id] = m.skaters[id].ability_cd
		_step(m, its)
		for id in modes:
			if cd[id] <= 0.0 and m.skaters[id].ability_cd > 1.0 and modes[id] != OFF:
				r["uses"][id] = int(r["uses"].get(id, 0)) + 1
		for e in m.events:
			if e["kind"] == "shot" and m.skaters[int(e["who"])].team == att:
				r["shot"] = true
				r["on"] = r["on"] or bool(e["on_target"])
			elif e["kind"] == "goal":
				r["goal"] = int(e["team"]) == att
		if m.phase != Match.Phase.PLAY:
			break
		if m.puck.holder >= 0 and m.skaters[m.puck.holder].team != att:
			held += 1
			if held >= 15 or m.skaters[m.puck.holder].is_goalie():
				r["lost"] = true
				break
		else:
			held = 0
	return r


## Places a rush for team `att`: the first of `who` has the puck near centre ice going forward, the defenders between
## him and their net.
func _rush_start(m: Match, att: int, who: Array, foes: Array) -> void:
	var sg := Rink.attack_sign(att)
	var x0 := rr.randf_range(-7.0, 7.0)
	var away := 1.0 if x0 < 0.0 else -1.0
	for j in who.size():
		var s := m.skaters[who[j]]
		s.pos = Vector3(x0 + 9.0 * away * j, 0.0, (-2.0 + rr.randf_range(-1.5, 1.5)) * sg)
		s.facing = 0.0 if sg > 0.0 else PI
		s.vel = Vector3(0.0, 0.0, 6.0 * sg)
	for j in foes.size():
		var f := m.skaters[foes[j]]
		f.pos = Vector3(x0 * 0.6 + rr.randf_range(-2.0, 2.0) + 6.0 * away * j, 0.0, rr.randf_range(8.0, 12.0) * sg)
		f.facing = PI if sg > 0.0 else 0.0
	m.give_puck(m.skaters[who[0]])


func _part_duel() -> void:
	for k in reps(DUELS):
		for a in NINE:
			for d in NINE:
				for mode in [OFF, BOT]:
					if not mine(k, 9):
						continue
					var m := _mk([a, "sniper", "sniper"], [d, "sniper", "sniper"], [1, 2, 4, 5])
					_rush_start(m, 0, [0], [3])
					var r := _rush(m, 0, {0: mode, 3: mode}, 600)
					for x in ["goal", "shot", "on", "lost"]:
						add("duel|%s|%s|%s" % [a, d, MODE[mode]], x, b01(r[x]))


## Class `c` and a Sniper against two Snipers, with goalies: `c`'s pair on the rush ("attack": c starts with the puck half
## the time) or stopping one ("defend").
func _part_twos() -> void:
	for k in reps(TWOS):
		for c in NINE:
			for mode in [OFF, BOT, EAGER]:
				if mode != OFF and c == "orc":
					continue
				for side in ["attack", "defend"]:
					if not mine(k, 10 if side == "attack" else 11):
						continue
					var m := _mk([c, "sniper", "sniper"], ["sniper", "sniper", "sniper"], [2, 5])
					var pair := [0, 1] if rr.randf() < 0.5 else [1, 0]
					if side == "attack":
						_rush_start(m, 0, pair, [3, 4])
					else:
						_rush_start(m, 1, [3, 4], pair)
					var r := _rush(m, 0 if side == "attack" else 1, {0: mode, 1: OFF, 3: OFF, 4: OFF}, 720)
					var key := "twos|%s|%s|%s" % [c, side, MODE[mode]]
					for x in ["goal", "shot", "on", "lost"]:
						add(key, x, b01(r[x]))
					add(key, "uses", float(r["uses"].get(0, 0)))


## A loose puck between class `c` and a Sniper bot, both the same distance (4 to 8 m) from it: who has it first.
func _part_loose() -> void:
	for k in reps(LOOSE):
		for c in TEN:
			for mode in [OFF, BOT, EAGER]:
				if mode != OFF and c in ["orc", "sniper"]:
					continue
				if not mine(k, 8):
					continue
				var m := _mk([c, "sniper", "sniper"], ["sniper", "sniper", "sniper"], [1, 2, 4, 5])
				m.puck.pos = Vector3(rr.randf_range(-6.0, 6.0), m.puck.rest_y(), rr.randf_range(-8.0, 8.0))
				var pa := rr.randf_range(-PI, PI)
				m.puck.vel = Vector3(sin(pa), 0.0, cos(pa)) * rr.randf_range(0.0, 6.0)
				var d := rr.randf_range(4.0, 8.0)
				for i in [0, 3]:
					var an := rr.randf_range(-PI, PI)
					var s := m.skaters[i]
					s.pos = Rink.keep_in(_flat(m.puck.pos) + Vector3(sin(an), 0.0, cos(an)) * d, 1.0)["pos"]
					_face(s, m.puck.pos)
				var won := 0.5
				for i in 480:
					var its := _none(m)
					its[0] = _think(m, 0, mode)
					its[3] = Bot.think(m, 3)
					_step(m, its)
					if m.puck.holder >= 0:
						won = 1.0 if m.puck.holder == 0 else 0.0
						break
				add("loose|%s|%s" % [c, MODE[mode]], "won", won)
