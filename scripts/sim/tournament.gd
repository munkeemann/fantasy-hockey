class_name Tournament
extends RefCounted
## The tournament (#306, the owner: "Go ahead and make a barebones version of the tournament."; "a 32-team, 5-round
## hockey tournament. Each team belongs to a different lord, and the winner becomes king of the realm."): the 32 teams,
## the draw, every result and how far it has come, as plain data. No screens here (scripts/view/tournament_view.gd) and no
## match either (Game plays it): what this knows of a match is how to make a rival weaker or stronger in it (prepare).
##
## The same seed and the same picks give the same teams, draw and results every time: each thing drawn has a generator of
## its own (_rng), so the order it is asked in, or a save in between, changes nothing. to_dict / from_dict are a plain
## Dictionary and back (user://tournament.json, Game).
##
## A team: {lord (its row of LORDS), roles (three classes), strength, skill, teamwork (1-5 stars each)}. The draw is not
## rigged: the strong teams are anywhere, and win their way to the later rounds by themselves.
##
## What the stars are in a match (prepare):
## - strength: the class's basic stats (STATS) times FORM.
## - skill: how well its bots play (WITS): how far their shots stray, how quickly they use a stick check, a body check or
##   Y, and how long they go on with what they were doing after the puck changes hands (dull).
## - teamwork: the three classes themselves; nothing is added.
## 3 stars is the plain game: Expert bots (#271) on the class's own numbers. The person and the teammates play at that.
## The run's bot difficulty (#330, `difficulty`, picked on the start screen) comes on top, as in any match: every bot's
## aim, both sides' (Bot.aim_error), while the stars still say how one rival differs from the next.
## Games nobody plays are drawn from the same stars by chance(), whose weights were measured with bot matches
## (tools/tournament_sim.gd): a star is worth the same in both.

const TEAMS := 32
const ROUNDS := ["Round of 32", "Round of 16", "Quarter-final", "Semi-final", "Final"]
const ARENAS := [2, 3, 2, 3, 1]   # each round's arena (Settings "arena": 1 Castle, 2 Tavern, 3 Elven): the final in the castle
const PICKS := 8                  # the first this many LORDS are the ones a person can play for
const VERSION := 1
const PATH := "user://tournament.json"

## [title, name, the team's nickname, symbol (Heraldry), shield colour, symbol colour]. Invented for this game.
const LORDS := [
	["Lady", "Ashwyn", "Embers", "flame", "8c1f1c", "f5b642"],
	["Lord", "Brackwater", "Pikes", "fish", "1d4f7a", "dfe9f2"],
	["Lord", "Stonehallow", "Towers", "tower", "5c6470", "f2ead2"],
	["Lady", "Rimewell", "Frosts", "snow", "2e7fa8", "ffffff"],
	["Lord", "Elmsgate", "Oaks", "tree", "d9b13b", "24502c"],
	["Lady", "Moonfallow", "Owls", "moon", "3a2a63", "e8dfb0"],
	["Lord", "Cragmoor", "Hammers", "hammer", "2b2b30", "d08a3a"],
	["Lady", "Suncotte", "Larks", "sun", "c8641c", "fbe9a3"],
	["Lord", "Wexhollow", "Keepers", "key", "1f5c46", "e6c25a"],
	["Lady", "Thistlewick", "Stars", "star", "6a2c6e", "f0e4f5"],
	["Lord", "Grimsedge", "Blades", "sword", "701a2a", "e3e6ea"],
	["Lady", "Varnholt", "Axes", "axe", "394a2a", "e9dcb8"],
	["Lord", "Bellchester", "Ringers", "bell", "20365f", "e8bd4d"],
	["Lady", "Highscar", "Peaks", "mountain", "a8b4c2", "2a3850"],
	["Lord", "Saltmarrow", "Tides", "wave", "0f5f66", "e9f5ef"],
	["Lady", "Farrowmere", "Archers", "arrow", "d8cfb4", "7c2320"],
	["Lord", "Cinderbeck", "Coals", "flame", "26262b", "e8602c"],
	["Lady", "Perchmoor", "Perches", "fish", "c9a640", "30455a"],
	["Lord", "Keepstead", "Wardens", "tower", "7a2430", "e8d9b0"],
	["Lady", "Hoarwick", "Icicles", "snow", "e4edf3", "2f5f8f"],
	["Lord", "Alderfen", "Alders", "tree", "2c5a35", "e7dc9c"],
	["Lady", "Duskerley", "Bats", "moon", "d7c48a", "3b2350"],
	["Lord", "Forgeholt", "Smiths", "hammer", "a3461d", "f3e3c4"],
	["Lady", "Dawnhurst", "Cockerels", "sun", "2d6ea3", "f6d25c"],
	["Lord", "Lockmarsh", "Jailers", "key", "4b3524", "d9d9d2"],
	["Lady", "Merrivane", "Wanderers", "star", "173a5c", "f2c84b"],
	["Lord", "Keenholt", "Duellists", "sword", "d5ccb6", "39424f"],
	["Lady", "Timberleigh", "Woodcutters", "axe", "b5852f", "3d2413"],
	["Lord", "Tollgrave", "Sextons", "bell", "4a4f57", "d9c9a0"],
	["Lady", "Cairnwick", "Goats", "mountain", "3f6b3a", "eef0e4"],
	["Lord", "Driftholm", "Gulls", "wave", "e3ddc9", "1f5577"],
	["Lady", "Fletchburn", "Fletchers", "arrow", "34603f", "f0e6c6"],
]

## The job each class does for a team (teamwork). A class that isn't here does none.
const JOBS := {"heavy": "front", "paladin": "front", "monk": "front", "ranger": "range", "cleric": "range",
		"rogue": "puck", "sorcerer": "puck", "druid": "puck"}
const JOB_WORDS := {"front": "someone in front of the net", "range": "a shooter from range", "puck": "someone who wins pucks"}

# --- in the match ---
const STATS := ["top", "sprint", "push", "turn", "shot", "full_shot", "stamina", "weight"]
const FORM := [0.95, 0.975, 1.0, 1.045, 1.09]    # strength's 1-5 stars: the basic stats times this
## skill's 1-5 stars. aim: a shot's stray (radians, as Bot.AIM_ERROR); keen: the chance a tick that a check or Y it wants is
## pressed; late: s it goes on skating as it was after the puck changes hands. miss: how far off the spot it picks in the net it shoots, times
## a bot's usual; dangle: the chance a tick that a carrier pulls the puck from a stick check (Bot.DANGLE_CHANCE 0.15).
## {}: plays as Expert bots do.
const WITS := [{"aim": 0.013, "keen": 0.3, "late": 0.1}, {"aim": 0.007, "keen": 0.55, "late": 0.05}, {},
		{"miss": 0.6, "dangle": 0.3}, {"miss": 0.25, "dangle": 0.6}]

# --- the games nobody plays ---
## What a star over another team's is worth, as the log of the odds (1 / (1 + e^-x) the chance to win).
const WORTH := {"strength": 0.4, "skill": 0.22, "teamwork": 0.05}

var seed_ := 1
var my_lord := 0
var faction := "realm"         # the person's bodies; every rival wears the other faction's
var my_roles: Array = ["ranger", "heavy", "rogue"]   # the person's class, then the two teammates' (#330: set_role between matches)
var difficulty := 1            # #330: the bots' level for every match of the run (Settings "difficulty": 1 Expert ... 4 Easy)
var teams: Array = []          # 32 of them; team 0 is the person's
var draw: Array = []           # the 32 places of the first round, top to bottom: a team each (places 2k and 2k + 1 meet)
var results: Array = []        # a round each, its games from the top: {a, b (teams), score [a's, b's], ot, w (the winner)}
var out_by := -1               # the team that knocked the person out, -1: not yet
var out_round := -1
# The camp (#312; its rules are Camp's):
var gold := 0
var cards: Array = [[], [], []]   # the cards bought for the person and the two teammates (Camp.CARDS' ids)
var night := {}                # the camp after the last win: {round (the one to come), beat (a lord), odds [n, d], pay, points,
                               # tips, best (gold), draws, you, mates (three [skater, card] each), bought [on you, on mates] (which
                               # of the three, -1)}; {} before the first win


static func begin(p_seed: int, p_roles: Array, p_lord: int, p_faction: String = "realm", p_difficulty: int = 1) -> Tournament:
	var t := Tournament.new()
	t.seed_ = p_seed
	t.difficulty = clampi(p_difficulty, 1, Bot.LEVEL_NAMES.size())
	t.my_roles = p_roles.duplicate()
	t.my_lord = clampi(p_lord, 0, TEAMS - 1)
	t.faction = p_faction
	t._make_teams()
	return t


## A generator for one thing: `what` and the numbers after it say which.
func _rng(what: String, a: int = 0, b: int = 0) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash("%d %s %d %d" % [seed_, what, a, b])
	return r


## #330 (Sean: "everyone should be able to select characters when in hosted tournament mode"): skater `k` (0 the
## person's, 1 and 2 the teammates) plays `role` from the next match on; the team's teamwork follows its classes. Its
## cards stay with it. False: not a class shown, or no change.
func set_role(k: int, role: String) -> bool:
	if k < 0 or k > 2 or not role in UiText.classes() or my_roles[k] == role:
		return false
	my_roles[k] = role
	teams[0].roles = my_roles.duplicate()
	teams[0].teamwork = teamwork(my_roles)
	return true


func _make_teams() -> void:
	var names := range(TEAMS)
	names.erase(my_lord)
	teams = [{"lord": my_lord, "roles": my_roles.duplicate(), "strength": 3, "skill": 3, "teamwork": teamwork(my_roles)}]
	for i in range(1, TEAMS):
		teams.append(_rival(int(names[i - 1]), _rng("team", i)))
	draw = range(TEAMS)
	var r := _rng("draw")
	for i in range(TEAMS - 1, 0, -1):
		var j := r.randi_range(0, i)
		var was: int = draw[i]
		draw[i] = draw[j]
		draw[j] = was


## A rival: first how good it is on the whole (as many weak teams as strong ones), then each star near that, so one is a
## bunch of weaklings and another three elite players who fit, and most are something in between.
static func _rival(lord: int, r: RandomNumberGenerator) -> Dictionary:
	var level: int = [1, 2, 2, 3, 3, 3, 4, 4, 5][r.randi_range(0, 8)]
	var near := func() -> int: return clampi(level + [-1, 0, 0, 1][r.randi_range(0, 3)], 1, 5)
	var strength: int = near.call()
	var skill: int = near.call()
	var want: int = near.call()
	var best := []
	for k in 12:
		var roles := []
		var all := UiText.classes()
		for p in 3:
			roles.append(all[r.randi_range(0, all.size() - 1)])
		if best.is_empty() or absi(teamwork(roles) - want) < absi(teamwork(best) - want):
			best = roles
	return {"lord": lord, "roles": best, "strength": strength, "skill": skill, "teamwork": teamwork(best)}


# --- teamwork ---

## The rule, 1-5 stars: a team wants someone in front of the net (the Barbarian, the Paladin, the Monk who tips), a shooter
## from range (the Ranger, the Cleric) and someone who wins pucks (the Rogue, the Sorcerer, the Druid). All three jobs 5; a
## front man with a shooter 4; any other two 3; one job three times over 2; a star less with the same class twice.
static func teamwork(roles: Array) -> int:
	var has := {}
	var classes := {}
	for r in roles:
		has[String(JOBS.get(r, ""))] = true
		classes[r] = true
	has.erase("")
	var stars := 2
	if has.size() >= 3:
		stars = 5
	elif has.size() == 2:
		stars = 4 if has.has("front") and has.has("range") else 3
	return clampi(stars - (1 if classes.size() < roles.size() else 0), 1, 5)


## What a team's teamwork comes from, in words.
static func teamwork_line(roles: Array) -> String:
	var missing := []
	for job in JOB_WORDS:
		if not roles.any(func(r): return JOBS.get(r, "") == job):
			missing.append(JOB_WORDS[job])
	var classes := {}
	for r in roles:
		classes[r] = true
	var line := "Every job done: net front, range shots, winning pucks."
	if not missing.is_empty():
		line = "Missing: %s." % " and ".join(PackedStringArray(missing))
	return line + (" The same class twice." if classes.size() < roles.size() else "")


# --- names ---

static func lord_name(lord: int) -> String:
	return "%s %s" % [LORDS[lord][0], LORDS[lord][1]]


static func team_name(lord: int) -> String:
	return "%s %s" % [LORDS[lord][1], LORDS[lord][2]]


static func is_lady(lord: int) -> bool:
	return String(LORDS[lord][0]) == "Lady"


func lord_of(team: int) -> int:
	return int(teams[team].lord)


# --- where it stands ---

## The round being played, 0-4 (5: the crown is won).
func round_now() -> int:
	return results.size()


func over() -> bool:
	return results.size() >= ROUNDS.size()


func alive() -> bool:
	return out_by < 0


func champion() -> int:
	return int(results[-1][0].w) if over() else -1


func won() -> bool:
	return champion() == 0


## The teams in round `r`'s places from the top (32, 16, 8, 4, 2; 1: the champion), [] while it isn't known.
func places(r: int) -> Array:
	if r == 0:
		return draw.duplicate()
	if r > results.size():
		return []
	var out := []
	for g in results[r - 1]:
		out.append(int(g.w))
	return out


## The person's next opponent (a team), -1 when there is none.
func rival() -> int:
	if not alive() or over():
		return -1
	var p := places(round_now())
	var i := p.find(0)
	return int(p[i + 1 if i % 2 == 0 else i - 1])


## The person's game of round `r` ({} if they had none), and the others'.
func my_game(r: int) -> Dictionary:
	if r >= 0 and r < results.size():
		for g in results[r]:
			if int(g.a) == 0 or int(g.b) == 0:
				return g
	return {}


## "4 - 2", the winner's goals first; "after overtime" is the caller's.
static func score_text(g: Dictionary) -> String:
	return "%d - %d" % [maxi(int(g.score[0]), int(g.score[1])), mini(int(g.score[0]), int(g.score[1]))]


static func loser(g: Dictionary) -> int:
	return int(g.b) if int(g.w) == int(g.a) else int(g.a)


## The person's match is over, mine to theirs: the round's other games are played too. Knocked out, the rest of the
## tournament is played at once (who takes the crown). False, and nothing happens, for a draw (there are none: sudden
## death) or with no match to play.
## points and best (#312): the person's total score and whether they were the best on the ice, for the purse of a win.
func settle(mine: int, theirs: int, ot: bool, points: int = 0, best: bool = false) -> bool:
	if rival() < 0 or mine == theirs:
		return false
	var o := odds()
	var foe := lord_of(rival())
	_play_round({"mine": mine, "theirs": theirs, "ot": ot})
	if not alive():
		while not over():
			_play_round({})
	night = {}
	if alive() and not over():
		night = {"round": round_now(), "beat": foe, "odds": o, "pay": Camp.pays(o), "points": points, "tips": Camp.tips(points),
				"best": Camp.BEST if best else 0, "draws": 0, "you": [], "mates": [], "bought": [-1, -1]}
		gold += int(night.pay) + int(night.tips) + int(night.best)
		_deal()
	return true


func _play_round(my: Dictionary) -> void:
	var r := round_now()
	var p := places(r)
	var games := []
	for k in p.size() / 2:
		var a: int = p[k * 2]
		var b: int = p[k * 2 + 1]
		if not my.is_empty() and (a == 0 or b == 0):
			var s: Array = [my.mine, my.theirs] if a == 0 else [my.theirs, my.mine]
			games.append({"a": a, "b": b, "score": s, "ot": my.ot, "w": a if int(s[0]) > int(s[1]) else b})
			if int(games[-1].w) != 0:
				out_by = int(games[-1].w)
				out_round = r
		else:
			games.append(simulate(a, b, _rng("game", r, k)))
	results.append(games)


# --- games nobody plays ---

static func power(team: Dictionary) -> float:
	var out := 0.0
	for k in WORTH:
		out += float(WORTH[k]) * (float(team[k]) - 3.0)
	return out


## The chance that a beats b.
static func chance(a: Dictionary, b: Dictionary) -> float:
	return 1.0 / (1.0 + exp(power(b) - power(a)))


## A game drawn from the two teams' stars: who wins by chance(), then a score to go with it: the loser's goals as in a
## 3-minute match, the winner's lead wider the surer the win was; one game in six goes to sudden death.
func simulate(a: int, b: int, r: RandomNumberGenerator) -> Dictionary:
	var pa := chance(teams[a], teams[b])
	var a_won := r.randf() < pa
	var sure := pa if a_won else 1.0 - pa
	var low := 0
	for k in 6:
		low += 1 if r.randf() < lerpf(0.5, 0.25, sure) else 0
	var ot := r.randf() < 0.16
	var lead := 1
	while not ot and lead < 6 and r.randf() < lerpf(0.3, 0.72, sure):
		lead += 1
	var s := [low + lead, low] if a_won else [low, low + lead]
	return {"a": a, "b": b, "score": s, "ot": ot, "w": a if a_won else b}


# --- the camp (#312) ---

## The crowd's chance for the person in the next match: the stars, their cards, and the rival's (one night's a round).
func my_chance() -> float:
	var foe := power(teams[rival()]) + Camp.NIGHT * round_now()
	var mine := power(teams[0])
	for c in cards:
		mine += Camp.worth(c)
	return 1.0 / (1.0 + exp(foe - mine))


func odds() -> Array:
	return Camp.odds(my_chance()) if rival() >= 0 else [1, 1]


## The night's three for the person and three for the teammates (two for one of them, one for the other), on every page
## with none bought yet.
func _deal() -> void:
	var r := _rng("camp", int(night.round), int(night.draws))
	var bought: Array = night.bought
	if int(bought[0]) < 0:
		night.you = Camp.deal(r, [0, 0, 0], my_roles, cards)
	if int(bought[1]) < 0:
		var one := r.randi_range(1, 2)
		night.mates = Camp.deal(r, [one, 3 - one, r.randi_range(1, 2)], my_roles, cards)


func page(p: int) -> Array:
	return night.get("you" if p == 0 else "mates", [])


## "" when card `i` of page `p` (0 yours, 1 the teammates') can be bought now, else why not.
func cannot_buy(p: int, i: int) -> String:
	if night.is_empty() or i < 0 or i >= page(p).size():
		return "No camp tonight."
	if int(night.bought[p]) >= 0:
		return "One card a night for %s." % ("you" if p == 0 else "your teammates")
	var short := Camp.price(String(page(p)[i][1])) - gold
	return "You are %d gold short." % short if short > 0 else ""


func buy(p: int, i: int) -> bool:
	if cannot_buy(p, i) != "":
		return false
	var c: Array = page(p)[i]
	gold -= Camp.price(String(c[1]))
	(cards[int(c[0])] as Array).append(String(c[1]))
	night.bought[p] = i
	return true


func can_redeal() -> bool:
	return not night.is_empty() and gold >= Camp.DRAW and (int(night.bought[0]) < 0 or int(night.bought[1]) < 0)


func redeal() -> bool:
	if not can_redeal():
		return false
	gold -= Camp.DRAW
	night.draws = int(night.draws) + 1
	_deal()
	return true


# --- in the match ---

## Makes side `t` of match `m` the team given: its strength and its skill (teamwork is its classes); nights: how often it
## has camped (#312), each a little on its strength.
static func prepare(m: Match, t: int, team: Dictionary, nights: int = 0) -> void:
	var f: float = FORM[clampi(int(team.strength), 1, 5) - 1] * (1.0 + Camp.NIGHT_FORM * nights)
	for s in m.skaters:
		if s.team == t and not s.is_goalie() and f != 1.0:
			s.form = {"own": scaled(Skater.ROLES[s.role], f), "penguin": scaled(Skater.penguin_stats(s.role), f)}
	var w: Dictionary = WITS[clampi(int(team.skill), 1, 5) - 1]
	m.wits[t] = w.duplicate()


static func scaled(stats: Dictionary, f: float) -> Dictionary:
	var out := stats.duplicate()
	for k in STATS:
		if out.has(k):
			out[k] = float(out[k]) * f
	return out


## Bot.think's last word for a team with wits of its own: `it` as a slower head would have it. What the bot keeps in
## mind sits in the match (m.wits), so two matches never mix.
static func dull(m: Match, s: Skater, it: Intent) -> void:
	var w: Dictionary = m.wits[s.team]
	var keen := float(w.get("keen", 1.0))
	if keen < 1.0:
		if it.check and m.rng.randf() >= keen:
			it.check = false
		if it.body and m.rng.randf() >= keen:
			it.body = false
		if it.ability and m.rng.randf() >= keen:
			it.ability = false
	var late := float(w.get("late", 0.0))
	if late <= 0.0 or m.phase != Match.Phase.PLAY:
		return
	var mind: Dictionary = w.get_or_add(s.id, {"has": -2, "t": 0.0, "move": Vector3.ZERO, "sprint": false})
	var has := -1 if m.puck.holder < 0 else m.skaters[m.puck.holder].team
	if has != int(mind.has):
		mind.has = has
		mind.t = late
	if float(mind.t) > 0.0 and not s.has_puck:
		mind.t = float(mind.t) - Match.DT
		it.move = mind.move
		it.sprint = mind.sprint
	else:
		mind.move = it.move
		mind.sprint = it.sprint


# --- keeping it ---

func to_dict() -> Dictionary:
	return {"version": VERSION, "seed": seed_, "lord": my_lord, "faction": faction, "roles": my_roles.duplicate(),
			"teams": teams.duplicate(true), "draw": draw.duplicate(), "results": results.duplicate(true),
			"out_by": out_by, "out_round": out_round, "gold": gold, "cards": cards.duplicate(true), "night": night.duplicate(true),
			"difficulty": difficulty}


## A run back from to_dict's Dictionary (JSON's floats and all), null when it isn't one this version can play.
static func from_dict(d: Variant) -> Tournament:
	if not d is Dictionary or int(d.get("version", 0)) != VERSION:
		return null
	var t := Tournament.new()
	t.seed_ = int(d.get("seed", 1))
	t.my_lord = int(d.get("lord", -1))
	t.faction = String(d.get("faction", ""))
	t.my_roles = d.get("roles", [])
	t.difficulty = clampi(int(d.get("difficulty", 1)), 1, Bot.LEVEL_NAMES.size())   # (#330; a run from before it: Expert)
	t.out_by = int(d.get("out_by", -1))
	t.out_round = int(d.get("out_round", -1))
	for x in d.get("teams", []):
		t.teams.append({"lord": int(x.lord), "roles": x.roles, "strength": int(x.strength), "skill": int(x.skill),
				"teamwork": int(x.teamwork)})
	for x in d.get("draw", []):
		t.draw.append(int(x))
	for round_ in d.get("results", []):
		var games := []
		for g in round_:
			games.append({"a": int(g.a), "b": int(g.b), "score": [int(g.score[0]), int(g.score[1])], "ot": bool(g.ot), "w": int(g.w)})
		t.results.append(games)
	t._camp_from(d)
	var known := UiText.classes()
	var fits := t.teams.size() == TEAMS and t.draw.size() == TEAMS and t.faction in UiText.faction_ids()
	for x in t.teams:
		fits = fits and (x.roles as Array).size() == 3 and x.roles.all(func(r): return r in known) \
				and x.lord >= 0 and x.lord < TEAMS
	return t if fits else null


## The purse, the cards and the night out of to_dict's Dictionary (a run from before #312 has none; a card this version
## doesn't know is left out).
func _camp_from(d: Dictionary) -> void:
	gold = int(d.get("gold", 0))
	var all: Array = d.get("cards", [])
	for k in 3:
		cards[k] = (all[k] as Array).filter(func(id): return Camp.CARDS.has(id)) if k < all.size() else []
	var n: Dictionary = d.get("night", {})
	if n.is_empty():
		return
	for p in ["you", "mates"]:
		if not (n[p] as Array).all(func(c): return Camp.CARDS.has(c[1])):
			return
	for k in ["round", "beat", "pay", "points", "tips", "best", "draws"]:
		night[k] = int(n[k])
	for k in ["odds", "bought"]:
		night[k] = [int(n[k][0]), int(n[k][1])]
	for p in ["you", "mates"]:
		night[p] = (n[p] as Array).map(func(c): return [int(c[0]), String(c[1])])


func write(path: String = PATH) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(to_dict()))
	return true


static func read(path: String = PATH) -> Tournament:
	if not FileAccess.file_exists(path):
		return null
	return from_dict(JSON.parse_string(FileAccess.get_file_as_string(path)))


static func forget(path: String = PATH) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
