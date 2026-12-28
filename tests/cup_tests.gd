extends RefCounted
## A tournament between people (#563): scripts/sim/cup.gd, the teams, the bracket and what comes over the line. Run by
## tests/sim_tests.gd (`t`: its ok). The game around it: tools/flow_check.gd, and online python tools/net_check.py --cup.

var t: SceneTree


func _init(tests: SceneTree) -> void:
	t = tests


func run() -> void:
	_hall()
	_brackets()
	_away()
	_line()


static func p(n: int) -> Dictionary:
	return {"dev": "net%d:pad0" % n, "name": "Person %d" % n, "role": "", "hand": 0.0, "skins": {}, "here": true, "who": "w%d" % n}


## A cup of so many teams, everybody there.
static func full(teams: int, side: int, seed_ := 1) -> Cup:
	var c := Cup.new()
	c.resize(teams, side)
	for i in teams * side:
		var at := c.free_seat()
		c.sit(p(i), at.x, at.y)
	if seed_ >= 0:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_
		c.begin(rng)
	return c


func _hall() -> void:
	var c := Cup.new()
	c.resize(3, 2)
	for i in 3:
		var at := c.free_seat()
		c.sit(p(i), at.x, at.y)
	t.ok(range(3).all(func(x: int) -> bool: return c.count(x) == 1) and c.why_not() == "" and c.short_teams() == 3,
			"#563: whoever comes gets a seat in the team with the fewest people")
	t.ok(not c.sit(p(0), 1, 0) and c.sit(p(0), 1, 1) and c.count(0) == 0 and c.count(1) == 2 and c.why_not() != "" and c.people() == 3,
			"#563: a taken seat stays theirs; one who moves leaves their old seat; a team with nobody holds it up")
	t.ok(not c.sit(p(9), 3, 0) and not c.sit(p(9), 0, 2) and not c.sit(p(9), -1, 0), "#563: no seats past the number picked")
	c.resize(2, 1)
	t.ok(c.people() == 2, "#563: fewer seats: as many people as fit keep one (%d)" % c.people())
	c.resize(99, 99)
	t.ok(c.teams == 8 and c.side == 3, "#563: at most 8 teams of 3")


func _brackets() -> void:
	var bad := []
	var order_seen := {}
	for n in range(Cup.MIN_TEAMS, Cup.MAX_TEAMS + 1):
		for seed_ in 20:
			var c := full(n, 1, seed_)
			order_seen[str(c.order)] = true
			var there: Array = c.order.filter(func(x: int) -> bool: return x != Cup.BYE)
			there.sort()
			if there != range(n):
				bad.append("%d teams: %s" % [n, c.order])
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_ * 31
			var played := 0
			var met := {}
			while not c.over() and played < 20:
				var pair := c.pair()
				if pair[0] < 0 or pair[1] < 0 or pair[0] == pair[1]:
					bad.append("%d teams: %s meet" % [n, pair])
					break
				if c.settle(2, 2, true) or not c.settle(rng.randi_range(3, 5), 2 if rng.randf() < 0.5 else 6, false):
					bad.append("a draw settled it, or a win didn't")
					break
				var g: Array = [c.next()]
				met[str(g)] = true
				played += 1
			if played != n - 1 or c.champion() < 0:   # (each match sends one home)
				bad.append("%d teams: %d matches" % [n, played])
	t.ok(bad.is_empty() and order_seen.size() > 60, "#563: 2 to 8 teams, any draw: everybody is in once, a match a team less one, one winner (%s)" % [bad.slice(0, 3)])


func _away() -> void:
	var c := full(2, 2)
	t.ok(c.walks() == -1, "#563: both teams are here: it is played")
	var pair := c.pair()
	c.seats[pair[0]][0].here = false
	t.ok(c.walks() == -1, "#563: ... also with one of them short")
	c.seats[pair[0]][1].here = false
	t.ok(c.walks() == 1 and c.walkover(1) and c.champion() == pair[1] and Cup.score_text(c.results[0][0]) == "walkover",
			"#563: a team with nobody here gives its match up")


func _line() -> void:
	var c := full(5, 3)
	c.settle(3, 1, false)
	var sent: Dictionary = bytes_to_var(var_to_bytes(c.to_dict()))
	var back := Cup.from_dict(sent)
	t.ok(back != null and back.order == c.order and back.results == c.results and back.next() == c.next() and back.count(0, true) == c.count(0, true)
			and not back.seats[0][0].has("who"), "#563: the same tournament on another PC, without how the host knows its people")
	t.ok(var_to_bytes(c.to_dict()).size() < 60000, "#563: small enough to send (%d bytes)" % var_to_bytes(c.to_dict()).size())
	var broken := []
	for x in [["teams", "4"], ["side", null], ["seats", []], ["order", [0, 1]], ["order", [0, 1, 2, 3, 4, 5, 6, 77]], ["results", [[{}]]], ["results", [1, 2, 3]],
			["seats", [1, 2, 3, 4, 5, 6, 7, 8]], ["results", [[{"a": 0, "b": 1, "w": 4, "score": [1, 2]}, {}, {}, {}], [{}, {}], [{}]]]]:
		var d: Dictionary = sent.duplicate(true)
		d[x[0]] = x[1]
		if Cup.from_dict(d) != null:
			broken.append(x[0])
	t.ok(broken.is_empty() and Cup.from_dict(3) == null and Cup.from_dict({}) == null, "#563: what is no tournament is left out (%s)" % [broken])
