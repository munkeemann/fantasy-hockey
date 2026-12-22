class_name BoxScore
extends RefCounted
## The box score (#295, the owner: "Let's add some rocket league style scoreboard and box score to the game. track
## things like shots, shots on goal, goals, assists, kills, blocks, and steals. All of these contribute to a total score
## (not the game score) to show your impact on the game."): one line per skater and goalie, bots too. Match.box; the
## match hands it each tick's events (step), it reads them and never changes the play or touches the match's RNG. Not in
## practice. Online the host's is sent in every snapshot (NetSnap, pack / unpack); a client never steps its own.
##
## What counts (docs/DESIGN.md, "Box score"):
##   goals    the scorer the game names (Match.last_scorer); an own goal is nobody's
##   assists  up to MAX_ASSISTS teammates, the last to have had the puck before the scorer with no opponent having had it
##            since (knocked loose, blocked or rebounding off a goalie isn't having it)
##   shots    every shot that leaves the skater's stick, a tip too
##   on_goal  a shot on target (#55) that reached the goalie or went in; a goal with no shot (a pass, a knocked puck) is
##            a shot on goal too, as in hockey, so on_goal = the goalie's saves + goals, always
##   kills    an opponent's head off (the bat, the smite) or burst (a check, the blast shot, an arrow)
##   blocks   an opponent's shot stopped by a skater on its way: it bounces off them (or a Bulwark's ward), they go down on a knee for it, knock it
##            away with the stick, freeze it, or take it while it was on target. Not one back off the boards or a post
##   steals   the puck taken or knocked off a carrier (the `steal` events)
##   saves    a goalie's, of shots on goal

## The columns, in order (GOALS ... on the board: ScoreBoard.HEADS).
enum { GOALS, ASSISTS, SHOTS, ON_GOAL, KILLS, BLOCKS, STEALS, SAVES }
const STATS := ["goals", "assists", "shots", "on_goal", "kills", "blocks", "steals", "saves"]
## What each is worth in the total score, in STATS' order. Claude's numbers, set on bot matches (docs/DESIGN.md).
const POINTS := {"goals": 100, "assists": 50, "shots": 10, "on_goal": 10, "kills": 30, "blocks": 30, "steals": 15,
		"saves": 25}
const MAX_ASSISTS := 2         # at most this many a goal, as in hockey
const ROWS := 8                # Match.skaters: six skaters, then the goalies (6, 7)
const PACKED := ROWS * 2       # ints pack() makes: four counts of 8 bits each

var rows: Array[PackedInt32Array] = []   # skater id -> its counts, in STATS' order
var _chain: Array[int] = []    # who has had the puck in this possession, in order (one team's ids)
var _shot := {}                # the last shot: {who, team, on (target), goal (counted on goal), saved, off (the boards, a
                               # post), spoiled (a defender's stick met it), done (its shot_end came)}
var _went_in := false          # this tick's shot_end said "goal"
var _stopped := {}             # this tick's shot ended by a skater: waiting to see who and how


func _init() -> void:
	for i in ROWS:
		var r := PackedInt32Array()
		r.resize(STATS.size())
		rows.append(r)


func count(id: int, stat: int) -> int:
	return rows[id][stat]


func add(id: int, stat: int, n: int = 1) -> void:
	if id >= 0 and id < ROWS:
		rows[id][stat] = maxi(rows[id][stat] + n, 0)


## Skater `id`'s total score: its impact on the match.
func points(id: int) -> int:
	var sum := 0
	for i in STATS.size():
		sum += rows[id][i] * int(POINTS[STATS[i]])
	return sum


## Team `team`'s ids, the most points first (a tie: more goals, then more assists, then the line-up's order).
func order(team: int) -> Array[int]:
	var out: Array[int] = [team * 3, team * 3 + 1, team * 3 + 2, 6 + team]
	out.sort_custom(_ahead)
	return out


func _ahead(a: int, b: int) -> bool:
	for pair in [[points(a), points(b)], [rows[a][GOALS], rows[b][GOALS]], [rows[a][ASSISTS], rows[b][ASSISTS]]]:
		if pair[0] != pair[1]:
			return pair[0] > pair[1]
	return a < b


## The match's best: the most points on the team that won (order's rule for a tie); with no winner, of everyone. -1 when
## nobody has any.
func mvp(winner: int) -> int:
	var best := -1
	for t in 2:
		if winner >= 0 and t != winner:
			continue
		var top := order(t)[0]
		if best < 0 or _ahead(top, best):
			best = top
	return best if points(best) > 0 else -1


# --- one tick ---------------------------------------------------------------------------------------------------------

## Reads the tick `m` has just stepped.
func step(m: Match) -> void:
	_went_in = false
	_stopped = {}
	for e in m.events:
		var who := int(e.get("who", -1))
		match String(e["kind"]):
			"shot":
				_had(m, who)
				add(who, SHOTS)
				_shot = {"who": who, "team": m.skaters[who].team, "on": bool(e["on_target"]), "goal": false, "saved": false,
						"off": false, "spoiled": false, "done": false}
			"shot_end":
				_shot_end(String(e["result"]))
			"save":
				_save(m.skaters[who].team)
			"boards", "post":
				if not _shot.is_empty():
					_shot["off"] = true
			"goal":
				_goal(m, who)
			"pass", "goalie_play":
				_had(m, who)
			"receive":
				_had(m, who)
				# taken off the shot: on target, or down on a knee for it
				if not _stopped.is_empty() and (bool(_stopped["on"]) or m.skaters[who].state == Skater.State.BLOCK):
					_block(m, who, _stopped)
			"block", "ward_hit", "absorb":      # (#470: off the Bulwark's ward or his big body)
				_block(m, who, _stopped)
			"stick_hit", "flurry_hit":
				if int(e.get("from", -1)) < 0 and not _shot.is_empty() and not bool(_shot["done"]):
					_block(m, who, _shot)
			"freeze":
				if not m.skaters[who].is_goalie() and int(e.get("from", -1)) < 0:
					_block(m, who, _stopped)
			"cover":
				_had(m, who)
			"steal":
				add(who, STEALS)
				if String(e["by"]) in ["legs", "pickpocket"]:
					_had(m, who)              # (the others knock it loose)
			"head_off", "burst":
				add(who, KILLS)
			"arrow_hit":
				if String(e["tier"]) == "explode":
					add(who, KILLS)
			"faceoff":
				_chain.clear()
				_shot = {}


## Skater `id` has the puck: on the possession's list; an opponent's possession is over.
func _had(m: Match, id: int) -> void:
	if not _chain.is_empty() and m.skaters[_chain[-1]].team != m.skaters[id].team:
		_chain.clear()
	if _chain.is_empty() or _chain[-1] != id:
		_chain.append(id)
	if not _shot.is_empty() and bool(_shot["done"]):
		_shot = {}                     # that shot is history


func _shot_end(result: String) -> void:
	if _shot.is_empty():
		return
	_shot["done"] = true
	match result:
		"goal":
			_went_in = true
		"save":
			_save(1 - int(_shot["team"]))    # (covered or played out of the net, with no `save` event)
		_:
			if not bool(_shot["saved"]):
				_stopped = _shot


## Team `team`'s goalie met the last shot: on target, it's a shot on goal and a save.
func _save(team: int) -> void:
	if _shot.is_empty() or int(_shot["team"]) == team or not bool(_shot["on"]) or bool(_shot["saved"]) \
			or bool(_shot["spoiled"]):
		return
	_shot["saved"] = true
	_shot["goal"] = true
	add(int(_shot["who"]), ON_GOAL)
	add(6 + team, SAVES)


## Skater `who` got in the way of shot `sh`: a block when it was the other team's, still on its way.
func _block(m: Match, who: int, sh: Dictionary) -> void:
	if sh.is_empty() or int(sh["team"]) == m.skaters[who].team or bool(sh["off"]) or bool(sh["saved"]) \
			or bool(sh["spoiled"]) or m.skaters[who].is_goalie():
		return
	sh["spoiled"] = true
	_stopped = {}
	add(who, BLOCKS)


func _goal(m: Match, who: int) -> void:
	if who < 0:
		return                           # an own goal: nobody's
	add(who, GOALS)
	if not _shot.is_empty() and int(_shot["who"]) == who and not (bool(_shot["saved"]) and not _went_in):
		if bool(_shot["saved"]):
			add(6 + 1 - int(_shot["team"]), SAVES, -1)    # it went in off the goalie: no save after all
		elif not bool(_shot["goal"]):
			add(who, ON_GOAL)
	else:
		add(who, SHOTS)                  # no shot of the scorer's own (a pass, a knock): a goal is a shot on goal
		add(who, ON_GOAL)
	_shot = {}
	if _chain.is_empty() or m.skaters[_chain[-1]].team != m.skaters[who].team:
		return
	var helped: Array[int] = []
	for i in range(_chain.size() - 1, -1, -1):
		var id := _chain[i]
		if id != who and not id in helped:
			helped.append(id)
			add(id, ASSISTS)
			if helped.size() >= MAX_ASSISTS:
				return


# --- online and logs --------------------------------------------------------------------------------------------------

## The counts as PACKED ints for a snapshot (NetSnap), and back.
func pack() -> Array:
	var out := []
	for r in rows:
		for half in 2:
			var v := 0
			for i in 4:
				v |= mini(r[half * 4 + i], 255) << (8 * i)
			out.append(v if v < 0x80000000 else v - 0x100000000)   # (as a signed 32-bit int reads back)
	return out


func unpack(v: Array) -> void:
	for id in ROWS:
		for half in 2:
			for i in 4:
				rows[id][half * 4 + i] = (int(v[id * 2 + half]) >> (8 * i)) & 0xFF


## Every line as plain data, for the play log: [{id, goals, ... , points}].
func lines() -> Array:
	var out := []
	for id in ROWS:
		var d := {"id": id}
		for i in STATS.size():
			d[STATS[i]] = rows[id][i]
		d["points"] = points(id)
		out.append(d)
	return out


## For tools and tests: what doesn't add up after a match of `m` ("" when all does): on goal = the other goalie's saves +
## goals, no more goals than the score, and the steals the match counted.
func wrong(m: Match) -> String:
	for t in 2:
		var sum := {}
		for i in STATS.size():
			sum[STATS[i]] = 0
			for id in order(t):
				sum[STATS[i]] += rows[id][i]
		if sum.on_goal != rows[6 + 1 - t][SAVES] + sum.goals:
			return "team %d: %d on goal, %d saved and %d in" % [t, sum.on_goal, rows[6 + 1 - t][SAVES], sum.goals]
		if sum.goals > m.score[t] or sum.assists > sum.goals * MAX_ASSISTS or sum.shots < sum.on_goal:
			return "team %d: %s at a score of %s" % [t, str(sum), str(m.score)]
		if sum.steals != int(m.stats["steals"][t]):
			return "team %d: %d steals, the match counted %d" % [t, sum.steals, m.stats["steals"][t]]
	return ""
