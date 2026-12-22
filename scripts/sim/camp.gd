class_name Camp
extends RefCounted
## The camp (#312, step 2 of the campaign): the night between two rounds of the tournament. "Gold depends on in-game
## performance and strength of team beaten. make it like everyone else is betting on games and we make more for winning
## as the underdog." (the owner). Plain data and rules: the cards, the crowd's odds, what a win pays, the cards on offer,
## what a card does to a skater. Tournament keeps the run's purse and cards; CampView is the screen.
##
## The crowd bets on every match. Its odds come from Tournament.chance() (the two teams' stars, and the cards each has);
## your lord has STAKE gold on you, so a win pays STAKE x (1 + the odds): long odds, a fat purse. Then the crowd throws
## coins for your own play: TIP gold a point of your total score (BoxScore), BEST more for the best on the ice.
##
## Cards: three for you and three for your teammates a night (each of those says whose it is); one of each page can be
## bought, what isn't spent is kept, DRAW gold deals new ones. They last until the run ends. Ranks: common (a small help),
## fine (a bigger one), royal (another class's passive). Every number here is Claude's first guess.

enum { COMMON, FINE, ROYAL }
const PRICE := [60, 100, 160]
const DRAW := 25               # gold for three new cards on every page with none bought
const WEIGHTS := [5.0, 3.5, 1.7]    # how often each rank is dealt (a common one is always among the three)

const STAKE := 50
const TIP := 0.2               # gold a point
const BEST := 25
## The odds the crowd gives, n to d against.
const LADDER := [[1, 5], [1, 4], [1, 3], [1, 2], [2, 3], [1, 1], [3, 2], [2, 1], [3, 1], [4, 1], [5, 1], [6, 1], [8, 1]]

## What a card is worth to a team, as Tournament.WORTH's log odds (a star of strength is 0.4); a rival picks cards every
## night too: NIGHT each, and NIGHT_FORM on its skaters' basic stats (Tournament.prepare).
const WORTH := [0.07, 0.12, 0.17]
const NIGHT := 0.11
const NIGHT_FORM := 0.012

## Words in {}: the device in use (UiText.by_device, #465).
## id: {brief (on the card), rank, name, line (what it does, in full), and what it does: "x" (the class's stats times this), "get" (stats it hasn't got: another class's
## passive; never offered to a class that has it), "boon" (Skater.boon: wait, hands, breath)}.
const CARDS := {
	"whetstone": {"brief": "4% faster", "rank": COMMON, "name": "Whetstone", "line": "Skates 4% faster.", "x": {"top": 1.04, "sprint": 1.04}},
	"hide": {"brief": "15% heavier", "rank": COMMON, "name": "Ox-hide Guard", "line": "15% heavier: harder hits, harder to knock down.", "x": {"weight": 1.15}},
	"waterskin": {"brief": "sprints 30% longer", "rank": COMMON, "name": "Full Waterskin", "line": "Sprints 30% longer.", "x": {"stamina": 1.3}},
	"hare": {"brief": "quicker start", "rank": COMMON, "name": "Hare's Foot", "line": "Gets up to speed 15% quicker.", "x": {"push": 1.15}},
	"edges": {"brief": "tighter turns", "rank": COMMON, "name": "Keen Edges", "line": "Turns 15% tighter.", "x": {"turn": 1.15}},
	"shaft": {"brief": "8% harder shots", "rank": COMMON, "name": "Oaken Shaft", "line": "Shoots 8% harder.", "x": {"shot": 1.08, "full_shot": 1.08}},
	"hourglass": {"brief": "{ability} ready 25% sooner", "rank": FINE, "name": "Sands of Haste", "line": "The {ability} ability is ready 25% sooner.", "boon": {"wait": 0.75}},
	"gauntlets": {"brief": "checks 35% sooner", "rank": FINE, "name": "Quicksilver Grips", "line": "Stick and body checks are ready 35% sooner.",
		"boon": {"hands": 0.65}},
	"boots": {"brief": "sprints 9% faster", "rank": FINE, "name": "Winged Skates", "line": "Sprints 9% faster.", "x": {"sprint": 1.09}},
	"tankard": {"brief": "heavier, harder shots", "rank": FINE, "name": "Giant's Draught", "line": "30% heavier, and shoots 5% harder.",
		"x": {"weight": 1.3, "shot": 1.05, "full_shot": 1.05}},
	"dragonstick": {"brief": "15% harder full shots", "rank": FINE, "name": "Dragon's Breath", "line": "Full-power shots fly 15% harder.", "x": {"full_shot": 1.15}},
	"lungs": {"brief": "breath back quicker", "rank": FINE, "name": "Smith's Bellows", "line": "Gets its breath back 70% quicker.", "boon": {"breath": 1.7}},
	"magnet": {"brief": "draws loose pucks", "rank": ROYAL, "name": "Calling Gauntlet", "line": "Loose pucks nearby slide to the stick.",
		"get": {"attract": 2.2}},
	"thorns": {"brief": "tangles stick checks", "rank": ROYAL, "name": "Bramble Shield", "line": "Stick checks on the carrier tangle the checker's stick.",
		"get": {"thorns": true}},
	"ring": {"brief": "picks pockets", "rank": ROYAL, "name": "Thief's Ring", "line": "Can pickpocket a carrier from beside or behind.",
		"get": {"pickpocket": true}},
	"beads": {"brief": "tips in shots", "rank": ROYAL, "name": "Prayer Beads", "line": "Tips teammates' shots in front of the net.", "get": {"tip": 1.3}},
	"oath": {"brief": "can't be pinned", "rank": ROYAL, "name": "Oath of the Wall", "line": "Can't be pinned to the boards, and 10% heavier.",
		"get": {"steadfast": true}, "x": {"weight": 1.1}},
	"veil": {"brief": "silences {ability} nearby", "rank": ROYAL, "name": "Veil of Silence", "line": "Opponents within 10 ft can't use their {ability} ability.", "get": {"silence": 3.0}},
}


# --- the crowd ---

## The crowd's odds on a team whose chance to win is p: [n, d], n to d against.
static func odds(p: float) -> Array:
	var want := log((1.0 - p) / p)
	var best: Array = LADDER[0]
	for o in LADDER:
		if absf(log(float(o[0]) / o[1]) - want) < absf(log(float(best[0]) / best[1]) - want):
			best = o
	return best.duplicate()


static func odds_text(o: Array) -> String:
	if int(o[0]) == int(o[1]):
		return "even money"
	return "%d to %d against you" % [o[0], o[1]] if int(o[0]) > int(o[1]) else "%d to %d on you" % [o[1], o[0]]


## What a win at these odds pays, in fives.
static func pays(o: Array) -> int:
	return roundi(STAKE * (1.0 + float(o[0]) / float(o[1])) / 5.0) * 5


static func tips(points: int) -> int:
	return roundi(maxi(points, 0) * TIP)


# --- the cards ---

static func price(id: String) -> int:
	return PRICE[int(CARDS[id].rank)]


static func worth(ids: Array) -> float:
	var out := 0.0
	for id in ids:
		out += float(WORTH[int(CARDS[id].rank)])
	return out


## Whether a class can use a card: not one that lends what it has by itself.
static func fits(id: String, role: String) -> bool:
	for k in (CARDS[id] as Dictionary).get("get", {}):
		if Skater.ROLES[role].has(k):
			return false
	return true


## Three cards for the skaters `who` (an index each into roles and owned), all different, the first a common one, none a
## skater has already: [[skater, card id], ...].
static func deal(r: RandomNumberGenerator, who: Array, roles: Array, owned: Array) -> Array:
	var out := []
	var dealt := {}
	for i in who.size():
		var k: int = who[i]
		var pool := []
		var sum := 0.0
		for id in CARDS:
			var rank: int = CARDS[id].rank
			if dealt.has(id) or id in owned[k] or not fits(id, String(roles[k])) or (i == 0 and rank != COMMON):
				continue
			pool.append(id)
			sum += WEIGHTS[rank]
		var at := r.randf() * sum
		for id in pool:
			at -= WEIGHTS[int(CARDS[id].rank)]
			if at <= 0.0 or id == pool[-1]:
				out.append([k, id])
				dealt[id] = true
				break
	return out


## What the cards do: skater `s` in its match, from its class's stats.
static func equip(s: Skater, ids: Array) -> void:
	if ids.is_empty():
		return
	s.form = {"own": changed(Skater.ROLES[s.role], ids), "penguin": changed(Skater.penguin_stats(s.role), ids)}
	s.boon = {}
	for id in ids:
		for k in (CARDS[id] as Dictionary).get("boon", {}):
			s.boon[k] = float(s.boon.get(k, 1.0)) * float(CARDS[id].boon[k])


static func changed(stats: Dictionary, ids: Array) -> Dictionary:
	var out := stats.duplicate()
	for id in ids:
		var c: Dictionary = CARDS[id]
		if (c.get("x", {}) as Dictionary).has("full_shot") and not out.has("full_shot"):
			out["full_shot"] = out["shot"]   # (only the Ranger has one of her own: Match.shot_speed_for)
		for k in c.get("x", {}):
			out[k] = float(out[k]) * float(c.x[k])
		out.merge(c.get("get", {}))
	return out
