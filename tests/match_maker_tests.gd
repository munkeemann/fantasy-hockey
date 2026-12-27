extends RefCounted
## Who plays whom in UNRANKED (#553): scripts/net/match_maker.gd, on made-up queues. Run by tests/sim_tests.gd (`t`: its ok).
## The search itself, over the stand-in for Steam: python tools/net_check.py --match.

var t: SceneTree


func _init(tests: SceneTree) -> void:
	t = tests


func run() -> void:
	_by_hand()
	_any_mix()
	_waits()


static func p(id: int, n: int, since: float = 0.0, more := {}) -> Dictionary:
	var ids := range(n).map(func(k: int) -> int: return id if k == 0 else id * 100 + k)
	var d := {"id": id, "n": n, "key": "75-a", "since": since, "region": "", "ids": ids, "blocked": []}
	d.merge(more, true)
	return d


static func said(m: Dictionary) -> String:
	return "%s v %s, %d, host %d, %s" % [m.sides[0], m.sides[1], m.n, m.host, "go" if m.go else "wait"]


func _all(list: Array, now: float) -> Array:
	return MatchMaker.plan(list, now).map(said)


func _by_hand() -> void:
	var got := [_all([], 5.0), _all([p(4, 3)], 5.0), _all([p(4, 1)], 30.0), _all([p(4, 3, 1), p(9, 3)], 5.0), _all([p(4, 1), p(9, 2, 1)], 5.0),
			_all([p(1, 1), p(2, 2), p(3, 3)], 5.0), _all([p(1, 2), p(2, 2), p(3, 2)], 5.0),
			_all(range(1, 7).map(func(i: int) -> Dictionary: return p(i, 1, i)), 9.0)]
	var want := [[], ["[4] v [], 3, host 4, wait"], ["[4] v [], 1, host 4, go"], ["[9] v [4], 6, host 9, go"], ["[9] v [4], 3, host 9, wait"],
			["[3] v [2, 1], 6, host 3, go"], ["[1] v [2], 4, host 1, wait", "[3] v [], 2, host 3, wait"],
			["[1, 3, 5] v [2, 4, 6], 6, host 1, go"]]
	t.ok(got == want, "#553: two threes, three ones, a mix, one alone: %s" % [got])
	# a full match comes before one more person now; who waited longest comes first
	var full := _all([p(1, 2, 0), p(2, 2, 1), p(3, 3, 2), p(4, 1, 3)], 9.0)
	t.ok(full == ["[3] v [1, 4], 6, host 3, go", "[2] v [], 2, host 2, wait"], "#553: the match with the most people, for who waited longest (%s)" % [full])
	var out := _all([p(1, 1, 0), p(2, 3, 1), p(3, 3, 2)], 9.0)
	t.ok(out == ["[2] v [3], 6, host 2, go", "[1] v [], 1, host 1, wait"], "#553: ... and nobody is kept from a full match by one who can't be in it (%s)" % [out])
	# never together: another version, blocked (either way, also a friend of theirs), another region till both have waited
	var no := [[p(1, 3), p(2, 3, 0, {"key": "74-a"})], [p(1, 3, 0, {"blocked": [2]}), p(2, 3)], [p(1, 3), p(2, 3, 0, {"blocked": [101]})],
			[p(1, 3, 0, {"region": "eu"}), p(2, 3, 0, {"region": "us"})]]
	t.ok(no.all(func(x: Array) -> bool: return MatchMaker.plan(x, 40.0 if x != no[3] else 14.0).size() == 2)
			and MatchMaker.plan(no[3], 15.0).size() == 1 and MatchMaker.plan([p(1, 3, 0, {"region": "eu"}), p(2, 3)], 1.0).size() == 1,
			"#553: other versions and blocked people never meet; other regions only after a while")
	var odd := MatchMaker.plan([p(0, 1), p(-4, 1), p(5, 0), p(6, 4), p(7, 1), p(7, 1), p(8, 2, 3, {"ids": [8, 7]})], 1.0)
	t.ok(odd.size() == 1 and said(odd[0]) == "[7] v [], 1, host 7, wait", "#553: what is no party counts for nothing, nobody counts twice (%s)" % [odd])


## Many queues of any mix, each in several orders.
func _any_mix() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 553
	var bad := []
	var matches := 0
	var full := 0
	var most := 0
	for round_ in 600:
		var list := []
		for i in rng.randi_range(1, 16):
			list.append(p(i + 1, rng.randi_range(1, 3), float(rng.randi_range(0, 45)), {"key": ["a", "a", "a", "b"][rng.randi() % 4],
					"region": ["", "", "eu", "us"][rng.randi() % 4]}))
		for k in rng.randi_range(0, 6):   # (somebody blocks somebody, a leader or a friend of one)
			var a: Dictionary = list[rng.randi() % list.size()]
			var b: Dictionary = list[rng.randi() % list.size()]
			if a.id != b.id:
				a.blocked.append(b.ids[rng.randi() % b.ids.size()])
		var now := 45.0
		var began := Time.get_ticks_usec()
		var plan := MatchMaker.plan(list, now)
		most = maxi(most, Time.get_ticks_usec() - began)
		for k in 3:
			var other := list.duplicate(true)
			for i in range(other.size() - 1, 0, -1):
				var j := rng.randi_range(0, i)
				var x: Variant = other[i]
				other[i] = other[j]
				other[j] = x
			if MatchMaker.plan(other, now) != plan:
				bad.append("another order, another answer")
		var by := {}
		for q in list:
			by[q.id] = q
		var once := {}
		for m in plan:
			matches += 1
			full += int(m.n == 6)
			var all: Array = m.sides[0] + m.sides[1]
			for id in all:
				if once.has(id):
					bad.append("twice")
				once[id] = true
			for side in m.sides:
				var n := 0
				for id in side:
					n += by[id].n
				if n > 3:
					bad.append("a side of %d" % n)
			for a in all:
				for b in all:
					if a != b and not MatchMaker.fit(by[a], by[b], now):
						bad.append("don't fit")
			var longest := 0.0
			for id in all:
				longest = maxf(longest, now - by[id].since)
			if m.go != (m.n == 6 or longest >= MatchMaker.FILL):
				bad.append("starts wrong")
			if not m.host in m.sides[0] or MatchMaker.of(plan, m.host) != m:
				bad.append("the host's side")
			var line := all.map(func(id: int) -> int: return by[id].n)
			if by[m.host].n != line.max():
				bad.append("not the biggest hosts")
		if once.size() != list.size():
			bad.append("somebody left out")
	t.ok(bad.is_empty() and full > 200, "#553: %d matches of 600 random queues (%d full): a party whole, nobody twice, the same in any order (%s)" % [matches, full, bad.slice(0, 3)])
	t.ok(most < 100000, "#553: ... thought out in no time (%.1f ms at the most)" % (most / 1000.0))


## Parties coming in for ten minutes: nobody waits longer than FILL, whoever came first goes no later than one like them after them.
func _waits() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var line := []
	var waited := []
	var order := {1: [], 2: [], 3: []}
	for s in 600:
		if rng.randf() < 0.2:
			line.append(p(s + 1, rng.randi_range(1, 3), s))
		for m in MatchMaker.plan(line, s):
			if m.go:
				for q in line.duplicate():
					if q.id in m.sides[0] or q.id in m.sides[1]:
						waited.append(s - q.since)
						order[q.n].append([q.since, s])
						line.erase(q)
	var fair: bool = order.values().all(func(o: Array) -> bool:
		return o.all(func(a: Array) -> bool: return o.all(func(b: Array) -> bool: return a[0] <= b[0] or a[1] >= b[1])))
	t.ok(waited.size() > 80 and waited.max() <= MatchMaker.FILL and fair, "#553: %d parties in ten minutes: %.0f s at the longest, first come first served" % [waited.size(), waited.max()])
