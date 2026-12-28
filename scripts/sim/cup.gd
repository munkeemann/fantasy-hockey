class_name Cup
extends RefCounted
## A tournament between people (#563, Sean: "a new play mode where players can set up their own tournaments with no bots. They
## should be able to select number of teams and invite teams of players to set it up"). The pure part: the teams, who sits where,
## the bracket and its results. CupRun (scripts/net/cup_run.gd) holds one, keeps it the same on every PC and plays its matches;
## CupView draws it.
##
## Bots (#566, Sean: "I want to be able to set bots for the tournament mode"): `bots` is their level, 0 while there are none. With
## some, a seat nobody has is played by a bot of the class in `fill` ("": it stays empty), and one whose PC is gone by a stand-in.
##
## Before begin() the hall is open: teams and seats can change. begin() draws the bracket: 2, 4 or 8 places, and with 3, 5, 6 or 7
## teams some go through the first round without a match (a bye). Matches are played one at a time, in order.

const MIN_TEAMS := 2
const MAX_TEAMS := 8
const MAX_SIDE := 3                  # people a team
const BYE := -1                      # a place in the first round nobody is in
const OPEN := -2                     # a place whose match isn't played yet
const SPOTS := [1, 0, 2]             # a team's seats on the ice: the first is the centre (faceoffs), then left, then right
const LEVELS := [0, 4, 3, 2, 1]     # the bots' levels as they are picked: none, then Easy to Expert (Settings' "difficulty")
const FIRST := ["ranger", "heavy", "rogue"]   # what each seat starts as

var teams := 4
var side := 3
## Every team's MAX_SIDE seats: {} or {dev, name, role, hand, skins, here (their PC is in the game)}.
var seats := []
var bots := 0
var fill := default_fill()           # every team's MAX_SIDE seats: the class of the bot there while nobody has it, "": none
var order := []                      # the first round's places: a team or BYE. []: the hall is still open
var results := []                    # [round][match]: {} (to come) or {a, b, w, score, ot, how}; how: "", "bye", "walkover"


func _init() -> void:
	for t in MAX_TEAMS:
		seats.append([{}, {}, {}])


## A bot for every seat, no class twice on a team.
static func default_fill() -> Array:
	var all := UiText.classes()
	return range(MAX_TEAMS).map(func(t: int) -> Array: return range(MAX_SIDE).map(func(k: int) -> String:
		return FIRST[k] if t == 0 else String(all[(t * MAX_SIDE + k) % all.size()])))


# --- the hall ---

func begun() -> bool:
	return not order.is_empty()


func resize(p_teams: int, p_side: int) -> void:
	if begun():
		return
	teams = clampi(p_teams, MIN_TEAMS, MAX_TEAMS)
	side = clampi(p_side, 1, MAX_SIDE)
	# Whoever's seat is gone gets another, as far as there are any.
	var homeless := []
	for t in MAX_TEAMS:
		for k in MAX_SIDE:
			if (t >= teams or k >= side) and not seats[t][k].is_empty():
				homeless.append(seats[t][k])
				seats[t][k] = {}
	for p in homeless:
		var at := free_seat()
		if at.x < 0:
			return
		seats[at.x][at.y] = p


## [team, seat] of a device, (-1, -1): it has none.
func seat_of(dev: String) -> Vector2i:
	if dev != "":
		for t in teams:
			for k in side:
				if String(seats[t][k].get("dev", "")) == dev:
					return Vector2i(t, k)
	return Vector2i(-1, -1)


func person(dev: String) -> Dictionary:
	var at := seat_of(dev)
	return {} if at.x < 0 else seats[at.x][at.y]


## The seat somebody new gets: in the team with the fewest people.
func free_seat() -> Vector2i:
	var best := Vector2i(-1, -1)
	var least := 99
	for t in teams:
		var n := count(t)
		if n >= side or n >= least:
			continue
		least = n
		for k in side:
			if seats[t][k].is_empty():
				best = Vector2i(t, k)
				break
	return best


## Sits somebody down there; they leave the seat they had. False: it is taken, or the bracket is drawn.
func sit(p: Dictionary, t: int, k: int) -> bool:
	if begun() or t < 0 or t >= teams or k < 0 or k >= side or not seats[t][k].is_empty():
		return false
	leave(String(p.dev))
	seats[t][k] = p
	if not String(p.get("role", "")) in UiText.classes():
		p["role"] = FIRST[k]
	return true


func leave(dev: String) -> void:
	var at := seat_of(dev)
	if at.x >= 0 and not begun():
		seats[at.x][at.y] = {}


## People on a team (`here`: whose PC is in the game now).
func count(t: int, here := false) -> int:
	return seats[t].filter(func(p: Dictionary) -> bool: return not p.is_empty() and (not here or bool(p.here))).size()


func people() -> int:
	var n := 0
	for t in teams:
		n += count(t)
	return n


## The class of the bot that plays this seat now, "": none does.
func bot_at(t: int, k: int) -> String:
	if bots == 0:
		return ""
	var p: Dictionary = seats[t][k]
	if p.is_empty():
		return fill[t][k]
	return "" if p.here else String(p.role)


## Seats of a team somebody has, a bot counted (`here`: only those who can play now).
func manned(t: int, here := false) -> int:
	return range(side).filter(func(k: int) -> bool:
		return bot_at(t, k) != "" or (not seats[t][k].is_empty() and (not here or bool(seats[t][k].here)))).size()


## The bots' level; the first bots take every free seat.
func set_bots(level: int) -> void:
	if begun():
		return
	if level == 0 or bots == 0:
		fill = default_fill()
	bots = clampi(level, 0, 4)


## One seat's bot, a step on: nobody, then each class. The first one set so comes alone, at `level`. False: somebody has the seat.
func step_bot(t: int, k: int, dir: int, level: int) -> bool:
	if begun() or t < 0 or t >= teams or k < 0 or k >= side or not seats[t][k].is_empty():
		return false
	if bots == 0:
		for f in fill:
			f.fill("")
		bots = clampi(level, 1, 4)
	var all := [""] + UiText.classes()
	fill[t][k] = all[wrapi(all.find(fill[t][k]) + dir, 0, all.size())]
	if not range(teams).any(func(x: int) -> bool: return range(side).any(func(y: int) -> bool: return bot_at(x, y) != "")):
		set_bots(0)
	return true


## Why it can't begin, "": it can.
func why_not() -> String:
	var none := 0
	for t in teams:
		none += int(manned(t) == 0)
	return "" if none == 0 else ("One team has nobody yet" if none == 1 else "%d teams have nobody yet" % none)


## Teams that would play with fewer than the others can have.
func short_teams() -> int:
	return range(teams).filter(func(t: int) -> bool: return manned(t) < side).size()


# --- the bracket ---

static func places_for(p_teams: int) -> int:
	return 2 if p_teams <= 2 else (4 if p_teams <= 4 else 8)


## Draws who meets whom. The byes are spread so that no two of them meet, and as evenly over the halves as they go.
func begin(rng: RandomNumberGenerator) -> void:
	var left := range(teams)
	for i in range(left.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var was: int = left[i]
		left[i] = left[j]
		left[j] = was
	var n := places_for(teams)
	order = []
	order.resize(n)
	order.fill(BYE)
	for i in n / 2:
		order[i * 2] = left.pop_back()
	for i in ([0] if n == 2 else ([0, 1] if n == 4 else [0, 2, 1, 3])):
		if not left.is_empty():
			order[i * 2 + 1] = left.pop_back()
	results = []
	while n > 1:
		n /= 2
		var r := []
		for i in n:
			r.append({})
		results.append(r)
	for i in results[0].size():
		if int(order[i * 2 + 1]) == BYE:
			results[0][i] = {"a": order[i * 2], "b": BYE, "w": order[i * 2], "score": [0, 0], "ot": false, "how": "bye"}


func rounds() -> int:
	return results.size()


## The teams in a round's places (round rounds(): the winner's one).
func places(r: int) -> Array:
	if r == 0:
		return order
	return results[r - 1].map(func(g: Dictionary) -> int: return OPEN if g.is_empty() else int(g.w))


## The next match, [round, number in it], []: it is over (or not begun).
func next() -> Array:
	for r in rounds():
		for i in results[r].size():
			if results[r][i].is_empty():
				return [r, i]
	return []


## The next match's teams, [] when there's none.
func pair() -> Array:
	var at := next()
	if at.is_empty():
		return []
	var p := places(at[0])
	return [int(p[at[1] * 2]), int(p[at[1] * 2 + 1])]


func over() -> bool:
	return begun() and next().is_empty()


func champion() -> int:
	return int(results[-1][0].w) if over() else -1


## The next match was played: the score as [first, second]. False: a draw settles nothing.
func settle(a: int, b: int, ot: bool) -> bool:
	var at := next()
	if at.is_empty() or a == b:
		return false
	var p := pair()
	results[at[0]][at[1]] = {"a": p[0], "b": p[1], "w": p[0] if a > b else p[1], "score": [a, b], "ot": ot, "how": ""}
	return true


## The next match isn't played (to its end): `side_` of it (0, 1) goes through.
func walkover(side_: int) -> bool:
	var at := next()
	if at.is_empty() or not side_ in [0, 1]:
		return false
	var p := pair()
	results[at[0]][at[1]] = {"a": p[0], "b": p[1], "w": p[side_], "score": [0, 0], "ot": false, "how": "walkover"}
	return true


## Which side of the next match goes through without playing, since the other has nobody here: 0, 1 (nobody on either: the first);
## -1: it is played.
func walks() -> int:
	var p := pair()
	if p.is_empty():
		return -1
	var here := [manned(p[0], true) > 0, manned(p[1], true) > 0]
	return -1 if here[0] and here[1] else (1 if here[1] else 0)


## The next match is one between bots alone.
func bots_only() -> bool:
	var p := pair()
	return not p.is_empty() and walks() < 0 and count(p[0], true) == 0 and count(p[1], true) == 0


## Such a match without playing it: either wins, by a score like any.
func toss(rng: RandomNumberGenerator) -> bool:
	if not bots_only():
		return false
	var low := rng.randi_range(0, 3)
	var high := low + rng.randi_range(1, 3)
	return settle(high, low, false) if rng.randf() < 0.5 else settle(low, high, false)


static func round_name(r: int, of: int) -> String:
	return ["The final", "Semi-finals", "Quarter-finals"][clampi(of - 1 - r, 0, 2)]


static func team_name(t: int) -> String:
	return Tournament.team_name(t)


## "3 - 2", "2 - 1 OT", "walkover".
static func score_text(g: Dictionary) -> String:
	if String(g.how) != "":
		return String(g.how)
	return "%d - %d%s" % [maxi(g.score[0], g.score[1]), mini(g.score[0], g.score[1]), " OT" if g.ot else ""]


# --- between PCs ---

func to_dict() -> Dictionary:
	return {"teams": teams, "side": side, "bots": bots, "fill": fill.duplicate(true), "seats": seats.duplicate(true), "order": order.duplicate(), "results": results.duplicate(true)}


## From another PC: null when it is none, everything in it made fit to show.
static func from_dict(d: Variant) -> Cup:
	if not d is Dictionary or not d.get("teams") is int or not d.get("side") is int or not d.get("seats") is Array \
			or not d.get("order") is Array or not d.get("results") is Array or d.seats.size() != MAX_TEAMS:
		return null
	if not d.get("bots") is int or not d.get("fill") is Array or d.fill.size() != MAX_TEAMS:
		return null
	var c := Cup.new()
	c.bots = clampi(d.bots, 0, 4)
	c.teams = clampi(d.teams, MIN_TEAMS, MAX_TEAMS)
	c.side = clampi(d.side, 1, MAX_SIDE)
	for t in MAX_TEAMS:
		if not d.seats[t] is Array or d.seats[t].size() != MAX_SIDE \
				or not d.fill[t] is Array or d.fill[t].size() != MAX_SIDE:
			return null
		for k in MAX_SIDE:
			var b := str(d.fill[t][k])
			c.fill[t][k] = b if b in UiText.classes() else ""
			var p: Variant = d.seats[t][k]
			if not p is Dictionary:
				return null
			if p.is_empty():
				continue
			var role := str(p.get("role", ""))
			var hand: Variant = p.get("hand", 0.0)
			c.seats[t][k] = {"dev": str(p.get("dev", "")).left(24), "name": SteamLink.clean_name(str(p.get("name", ""))),
					"role": role if role in UiText.classes() else FIRST[k], "hand": signf(hand) if hand is float else 0.0,
					"skins": Skins.clean(p.skins) if p.get("skins") is Dictionary else {}, "here": p.get("here") is bool and p.here}
	if d.order.is_empty():
		return c
	var n := places_for(c.teams)
	if d.order.size() != n or d.order.any(func(x: Variant) -> bool: return not x is int or x < BYE or x >= c.teams):
		return null
	c.order = d.order.duplicate()
	for rnd in d.results:
		n /= 2
		if not rnd is Array or rnd.size() != n or n < 1:
			return null
		var r := []
		for g in rnd:
			if not g is Dictionary:
				return null
			if g.is_empty():
				r.append({})
				continue
			for x in ["a", "b", "w"]:
				if not g.get(x) is int or g[x] < BYE or g[x] >= c.teams:
					return null
			var s: Variant = g.get("score")
			if not s is Array or s.size() != 2 or not s[0] is int or not s[1] is int or not int(g.w) in [int(g.a), int(g.b)] or int(g.w) < 0:
				return null
			var how := str(g.get("how", ""))
			r.append({"a": g.a, "b": g.b, "w": g.w, "score": [clampi(s[0], 0, 999), clampi(s[1], 0, 999)], "ot": g.get("ot") is bool and g.ot,
					"how": how if how in ["bye", "walkover"] else ""})
		c.results.append(r)
	return c if n == 1 else null
