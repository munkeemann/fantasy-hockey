class_name MatchMaker
extends RefCounted
## Who plays whom in UNRANKED (#553): the parties looking for a match -> matches. Pure: no scene, no network, no clock of its own.
## MatchSearch asks it on every leader's PC, each with the parties it sees; whatever order they come in, the same parties and
## the same time give the same answer, so two leaders who see the same never decide something different. (When they see
## different things, MatchSearch's handshake keeps them from acting on it.)
##
## A party: {id: its leader's Steam id, n: people (1..3), key: the version it can play with, since: when it began to look (s),
## region: "" when not known, ids: its people's Steam ids, blocked: ids none of them will play with}.
##
## Full matches come first, then whoever has waited longest is served: they get the match with the most people in it that is
## left, and among those the one with who has waited longest. A party is always whole, on one side; blocked people are never in one match, not even
## as opponents. A match that isn't full waits till one of its parties has waited FILL seconds; bots take what's empty.

const SIDE := 3
const FILL := 30.0          # s a party waits for a full match before bots take the empty places
const WIDEN := 15.0         # s after which somebody from another region will do, if they've waited as long
const NEAR := 14            # how many of those who waited longest are looked at for one match


## Every match there is among `parties` at `now`: [{host: the id of the party that hosts, sides: [[ids], [ids]] (the host's is
## the first), n: people, go: it can start}]. `fill`: FILL (tests: sooner).
static func plan(parties: Array, now: float, fill: float = FILL) -> Array:
	var line := _in_line(parties)
	var out := []
	for p in line.duplicate():   # the full ones first: nobody in one has to wait for somebody who can't be
		var group := _group(line, p, now, SIDE * 2) if p in line else []
		if not group.is_empty():
			_take(line, group)
			out.append(_match(group, now, fill))
	while not line.is_empty():
		var group := []
		var want := SIDE * 2
		while group.is_empty():
			want -= 1
			group = _group(line, line[0], now, want)
		_take(line, group)
		out.append(_match(group, now, fill))
	return out


static func _take(line: Array, group: Array) -> void:
	for p in group:
		line.erase(p)


## The match of `plan` that party `id` is in, {}: none.
static func of(matches: Array, id: int) -> Dictionary:
	for m in matches:
		if id in m.sides[0] or id in m.sides[1]:
			return m
	return {}


## Those that count, who has waited longest first. A person who is in two (one is out of date) counts in the first.
static func _in_line(parties: Array) -> Array:
	var line := parties.filter(func(p: Dictionary) -> bool: return int(p.id) > 0 and int(p.n) >= 1 and int(p.n) <= SIDE)
	line.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _rank(a) < _rank(b))
	var seen := {}
	var out := []
	for p in line:
		var ids := _people(p)
		if ids.any(func(i: int) -> bool: return seen.has(i)):
			continue
		for i in ids:
			seen[i] = true
		out.append(p)
	return out


## Where a party stands in the line: no two the same, but for the same party twice.
static func _rank(p: Dictionary) -> Array:
	return [float(p.since), int(p.id), int(p.n), String(p.get("key", ""))]


static func _people(p: Dictionary) -> Array:
	var out := [int(p.id)]
	for i in p.get("ids", []):
		if not int(i) in out:
			out.append(int(i))
	return out


## Whether two parties can be in one match.
static func fit(a: Dictionary, b: Dictionary, now: float) -> bool:
	if String(a.get("key", "")) != String(b.get("key", "")):
		return false
	var ra := String(a.get("region", ""))
	var rb := String(b.get("region", ""))
	if ra != rb and ra != "" and rb != "" and minf(now - float(a.since), now - float(b.since)) < WIDEN:
		return false
	return not _blocks(a, b) and not _blocks(b, a)


static func _blocks(a: Dictionary, b: Dictionary) -> bool:
	var ids := _people(b)
	return a.get("blocked", []).any(func(i: int) -> bool: return i in ids)


## A match of `want` people with `first` in it, and who has waited longest; []: there is none.
static func _group(line: Array, first: Dictionary, now: float, want: int) -> Array:
	if int(first.n) > want:
		return []
	var near := []
	for p in line:
		if near.size() < NEAR and p != first and fit(first, p, now):
			near.append(p)
	return _fill(near, 0, [first], want - int(first.n), now)


## `with` and parties of near[from...] that make exactly `left` people more, the earliest in the line; []: none.
static func _fill(near: Array, from: int, with: Array, left: int, now: float) -> Array:
	if left == 0:
		return with if sides_of(with) != [] else []
	for i in range(from, near.size()):
		var p: Dictionary = near[i]
		if int(p.n) > left or not with.all(func(q: Dictionary) -> bool: return fit(q, p, now)):
			continue
		var got := _fill(near, i + 1, with + [p], left - int(p.n), now)
		if not got.is_empty():
			return got
	return []


## Parties on two sides as even as they get, [[parties], [parties]]; []: they don't go (three pairs).
static func sides_of(group: Array) -> Array:
	var by_size := group.duplicate()
	by_size.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.n) > int(b.n) if int(a.n) != int(b.n) else _rank(a) < _rank(b))
	var sides := [[], []]
	var n := [0, 0]
	for p in by_size:   # (the biggest first, each to the side with fewer people)
		var t := 0 if n[0] <= n[1] else 1
		if n[t] + int(p.n) > SIDE:
			return []
		sides[t].append(p)
		n[t] += int(p.n)
	return sides


## The host is the biggest party (the fewest people move), of those who has waited longest; its side is the first.
static func _match(group: Array, now: float, fill: float) -> Dictionary:
	var sides := sides_of(group)
	var n := 0
	var longest := 0.0
	for p in group:
		n += int(p.n)
		longest = maxf(longest, now - float(p.since))
	return {"host": int(sides[0][0].id), "n": n, "go": n == SIDE * 2 or longest >= fill,
			"sides": sides.map(func(s: Array) -> Array: return s.map(func(p: Dictionary) -> int: return int(p.id)))}
