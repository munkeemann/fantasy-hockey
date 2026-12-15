extends SceneTree
## Class balance check (ticket 78; the owner: "Create a balance checker between classes. So 3 teams of all one class vs
## each other, then different mixes. we want to make sure there's similar balance and the difference is playstyle
## rather than strength."). Bots play whole matches with chosen line-ups, in the same game loop as tools/selfplay.gd
## (Match.new, Bot.think for everyone, step), and the tool says, per match-up, who is stronger and how sure that is,
## and per class, how it plays.
##
##   $GODOT --headless --path . --script res://tools/balance_check.gd -- --quick
##
## Flags: --quick (10 games from each end per match-up, the default) or --long (50); --games=N (per end); --seed=N (game
## k of every match-up, from both ends, uses seed N + k); --set=all|single|mix|ranger (#115: RANGER, the Ranger's four match-ups, R in a line-up); --only=HHH,MMM (one match-up: H Barbarian
## (heavy), M Sniper (medium), L Dangler (light), R Ranger, G Rogue); --factions=swap|greenskins|realm (below); --length=SECONDS
## (regulation, default Match.LENGTH); --ot-max=SECONDS (overtime play before a game counts as a draw, default 120);
## --out=FILE (the JSON summary; default res://build/balance/balance_<run>_seed<N>.json, which git ignores);
## --game-lines (a line per game).
##
## Since #242 the Sniper and the Dangler are hidden (nobody picks them; the game's usual line-up is the Barbarian, the
## Ranger and the Rogue, HRG here). The single and mix sets still play H, M and L: the plainest heavy, medium and light,
## and the line-ups every earlier number was measured with.
##
## Line-ups: a code names the three skaters; they take the line's slots in the order heavy, medium, light, so the slots'
## usual hands (Match.usual_hand: right, left, right) are the usual line-up's. Goalies are as always. Every pairing is
## played from both ends with the same seeds: A as team 0, then A as team 1 (side and faceoff ties cancel).
##
## Factions: they pick the models, and one thing more: a class ability belongs to the character (Skater.ABILITIES), and
## of the heavies only the Realm's, the human barbarian, has one, the bat swing that takes heads off (#63); the Greenskins',
## the orc warlord, has none. --factions=swap (the default) plays the game as it is, Realm v Greenskins, with A's
## faction alternating from seed to seed (even k: A is the Realm), so each match-up is played both ways and the swing's
## effect is its own number: A's win share as the Realm and as the Greenskins, and the Realm's win share by how many
## barbarians its line-up has. --factions=greenskins makes both teams Greenskins (nobody can swing: the classes alone);
## --factions=realm both Realm (every Barbarian swings). Before the match-ups, two games are played twice with the factions
## swapped and compared (score, stats, every position every tick): without a Barbarian they must come out the same.
##
## Strength, per match-up, from line-up A's side: wins, losses and draws; A's win share (a draw counts half) with its
## 95% Wilson interval; goals for and against a game and the goal difference a game with its 95% interval; shots a game
## and the share scored. The verdict:
##   LOPSIDED  the win-share interval lies wholly outside 40-60%, or the goal-difference interval lies wholly beyond
##             1 goal a game (either way);
##   leans     not lopsided, but the win-share interval misses 50% or the goal-difference interval misses 0;
##   even      otherwise.
## Style, per class, over every skater of that class in every line-up (a skater's match is the unit): shots, % on target
## and scored, passes made (on A since #86), caught by a teammate and received, checks landed, knockdowns given and
## taken, dekes, stick checks (X), steals (stick checks and hits that strip the puck; the Dash's pokes went with #86),
## faceoffs won (the centre at the drop), puck time, average speed
## and distance (in play only); the barbarian and the orc warlord also apart. All of it is counted from the match's events and state each
## tick; the sim is not changed. The classes should differ here; the verdict counts the stats where the class with the
## most has 25% more than the class with the least.

const CODE := {"H": "heavy", "M": "medium", "L": "light", "R": "ranger", "G": "rogue"}   # R: the Ranger (#115); G: the Rogue
const CLASSES := ["heavy", "medium", "light", "ranger", "rogue"]
const GROUPS := ["heavy", "medium", "light", "heavy_realm", "heavy_greenskins", "ranger", "rogue"]
const SINGLE := [["HHH", "MMM"], ["HHH", "LLL"], ["MMM", "LLL"]]
const MIX := [["HML", "HHH"], ["HML", "MMM"], ["HML", "LLL"], ["HHM", "HML"], ["HHL", "HML"], ["MMH", "HML"],
	["MML", "HML"], ["LLH", "HML"], ["LLM", "HML"]]
# #115: the Ranger (a medium) against each class's team, and in the Sniper's place against the usual line-up
const RANGER := [["RRR", "HHH"], ["RRR", "MMM"], ["RRR", "LLL"], ["HRL", "HML"]]
const KEYS := ["games", "shots", "goals", "passes", "caught", "received", "checks", "knockdowns", "knocked", "dekes",
	"steals", "stolen", "fo_taken", "fo_won", "puck_t", "play_t", "dist", "swings", "heads", "headless",
	"on_target", "sticks", "stick_steals"]
# Style rows: label, count, per (games: a skater's match), scale, format.
const ROWS := [
	["shots a game", "shots", "games", 1.0, "%.2f"],
	["% of own shots on target", "on_target", "shots", 100.0, "%.1f"],
	["% of own shots scored", "goals", "shots", 100.0, "%.1f"],
	["goals a game", "goals", "games", 1.0, "%.2f"],
	["passes a game", "passes", "games", 1.0, "%.2f"],
	["% of passes caught", "caught", "passes", 100.0, "%.1f"],
	["passes received a game", "received", "games", 1.0, "%.2f"],
	["checks landed a game", "checks", "games", 1.0, "%.2f"],
	["knockdowns given a game", "knockdowns", "games", 1.0, "%.2f"],
	["knocked down a game", "knocked", "games", 1.0, "%.2f"],
	["dekes a game", "dekes", "games", 1.0, "%.2f"],
	["steals a game", "steals", "games", 1.0, "%.2f"],
	["stick checks a game", "sticks", "games", 1.0, "%.2f"],
	["of the steals, by a stick check", "stick_steals", "games", 1.0, "%.2f"],
	["puck lost to steals a game", "stolen", "games", 1.0, "%.2f"],
	["% of faceoffs won", "fo_won", "fo_taken", 100.0, "%.1f"],
	["puck time a game (s)", "puck_t", "games", 1.0, "%.1f"],
	["average speed (m/s)", "dist", "play_t", 1.0, "%.2f"],
	["distance a game (m)", "dist", "games", 1.0, "%.0f"],
]
const SWING_ROWS := [
	["bat swings a game", "swings", "games", 1.0, "%.2f"],
	["heads taken off a game", "heads", "games", 1.0, "%.2f"],
	["own head lost a game", "headless", "games", 1.0, "%.2f"],
]
const WIN_BAND := 0.1          # lopsided: the win-share interval wholly outside 50% +- this
const GD_BAND := 1.0           # ... or the goal-difference interval wholly beyond this many goals a game
const STYLE_DIFF := 1.25       # a style stat "differs" when the most is this many times the least

var length := Match.LENGTH
var ot_max := 120.0
var game_lines := false


func _init() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var run := "long" if args.has("long") else "quick"
	var games := int(args.get("games", "50" if run == "long" else "10"))
	if args.has("games"):
		run = "games%d" % games
	var seed0 := int(args.get("seed", "1"))
	length = float(args.get("length", str(Match.LENGTH)))
	ot_max = float(args.get("ot-max", "120"))
	game_lines = args.has("game-lines")
	var fmode := str(args.get("factions", "swap"))
	if not fmode in ["swap", "greenskins", "realm"]:
		print("--factions is swap, greenskins or realm")
		quit(2)
		return
	if fmode != "swap":
		run = "%s_%s" % [fmode, run]
	var list: Array = []
	if args.has("only"):
		var codes := str(args["only"]).to_upper().replace(":", ",").replace("-", ",").replace("V", ",").split(",", false)
		if codes.size() != 2 or not _valid(codes[0]) or not _valid(codes[1]):
			print("--only wants two line-ups of three letters H, M, L, R, e.g. --only=HHH,MMM")
			quit(2)
			return
		list.append([codes[0], codes[1]])
		run = "only_%s_%s_%s" % [codes[0], codes[1], run]
	else:
		var which := str(args.get("set", "all"))
		if which != "mix" and which != "ranger":
			list.append_array(SINGLE)
		if which != "single" and which != "ranger":
			list.append_array(MIX)
		if which == "all" or which == "ranger":
			list.append_array(RANGER)
		if which != "all":
			run = "%s_%s" % [which, run]
	var t0 := Time.get_ticks_msec()
	print("BALANCE CHECK (%s): %d match-ups, %d games from each end (%d in all), seeds %d-%d, %.0f s matches, overtime up to %.0f s, factions: %s" % [
		run, list.size(), games, list.size() * games * 2, seed0, seed0 + games - 1, length, ot_max,
		{"swap": "Realm v Greenskins, A's faction alternating by seed", "greenskins": "both Greenskins (nobody swings)",
		"realm": "both Realm (every Barbarian swings)"}[fmode]])

	# Factions: the same games with the factions swapped.
	var fc := _faction_check(seed0)
	print("factions: %s" % fc["line"])

	var cls := {}
	for c in GROUPS:
		cls[c] = _blank()
	var results: Array = []
	var team_tot := {}               # line-up code -> [win share sum, games]
	var realm_by := {}               # the Realm's barbarians (0-3) -> [win share sum, games, goal diffs] (swap only)
	var ot_times: Array = []
	var ends := [0, 0, 0]            # team 0 won, team 1 won, drawn
	var played := 0
	for mu in list:
		var a: String = mu[0]
		var b: String = mu[1]
		var ra := _roles(a)
		var rb := _roles(b)
		var r := {"a": a, "b": b, "games": 0, "w": 0, "l": 0, "d": 0, "ot": 0, "gf": 0, "ga": 0, "sf": 0, "sa": 0,
			"gd": [], "cls": {}, "by_faction": {"realm": [0.0, 0], "greenskins": [0.0, 0]}}
		for c in CLASSES:
			r["cls"][c] = _blank()
		var tm := Time.get_ticks_msec()
		for k in games:
			var fa := "realm" if fmode == "realm" or (fmode == "swap" and k % 2 == 0) else "greenskins"
			var fb := fa if fmode != "swap" else ("greenskins" if fa == "realm" else "realm")
			for end in 2:
				var lineup: Array = [ra, rb] if end == 0 else [rb, ra]
				var facs: Array = [fa, fb] if end == 0 else [fb, fa]
				var g := _game(lineup, facs, seed0 + k)
				var sc: Array = g["score"]
				var gf: int = sc[end]
				var ga: int = sc[1 - end]
				var shots: Array = g["shots"]
				var res := 0.5 if g["draw"] else (1.0 if gf > ga else 0.0)
				played += 1
				r["games"] += 1
				r["gf"] += gf
				r["ga"] += ga
				r["sf"] += int(shots[end])
				r["sa"] += int(shots[1 - end])
				r["gd"].append(gf - ga)
				r["by_faction"][fa][0] += res
				r["by_faction"][fa][1] += 1
				if fmode == "swap":
					var rl: Array = ra if fa == "realm" else rb
					var nb := rl.count("heavy")
					if not realm_by.has(nb):
						realm_by[nb] = [0.0, 0, []]
					realm_by[nb][0] += res if fa == "realm" else 1.0 - res
					realm_by[nb][1] += 1
					realm_by[nb][2].append(gf - ga if fa == "realm" else ga - gf)
				if g["ot"]:
					r["ot"] += 1
					ot_times.append(g["ot_t"])
				if g["draw"]:
					r["d"] += 1
					ends[2] += 1
				else:
					if gf > ga:
						r["w"] += 1
					else:
						r["l"] += 1
					ends[0 if sc[0] > sc[1] else 1] += 1
				var per: Array = g["per"]
				var roles: Array = g["roles"]
				for i in 6:
					_add_into(cls[roles[i]], per[i])
					_add_into(r["cls"][roles[i]], per[i])
					if roles[i] == "heavy":
						_add_into(cls["heavy_" + str(facs[0 if i < 3 else 1])], per[i])
				if game_lines:
					print("  %s v %s, %s as team %d (%s), seed %d: %d-%d%s%s, heads off %d" % [a, b, a, end, fa,
						seed0 + k, gf, ga, " OT" if g["ot"] else "", " (draw)" if g["draw"] else "", g["heads"]])
		_sum_up(r)
		for side in [[a, r["share"]], [b, 1.0 - float(r["share"])]]:
			if not team_tot.has(side[0]):
				team_tot[side[0]] = [0.0, 0]
			team_tot[side[0]][0] += float(side[1]) * r["games"]
			team_tot[side[0]][1] += r["games"]
		results.append(r)
		print("%s   (%.0f s)" % [_row(r, fmode == "swap"), (Time.get_ticks_msec() - tm) / 1000.0])
	var secs := (Time.get_ticks_msec() - t0) / 1000.0

	# --- Strength --------------------------------------------------------------------------------------------------
	print("")
	print("STRENGTH per match-up, from line-up A's side (a draw counts half; [95%% intervals]; %s)" % _rule())
	print(_header(fmode == "swap"))
	for r in results:
		print(_row(r, fmode == "swap"))
	var lop: Array = []
	var lean: Array = []
	for r in results:
		if str(r["verdict"]).begins_with("LOPSIDED"):
			lop.append(r)
		elif str(r["verdict"]).begins_with("leans"):
			lean.append(r)
	var ranked: Array = team_tot.keys()
	ranked.sort_custom(func(x: String, y: String) -> bool:
		return team_tot[x][0] / team_tot[x][1] > team_tot[y][0] / team_tot[y][1])
	var rank_s: Array = []
	for code in ranked:
		rank_s.append("%s %.0f%% (%d)" % [code, 100.0 * team_tot[code][0] / team_tot[code][1], team_tot[code][1]])
	print("line-ups by win share over all their games (games): " + ", ".join(PackedStringArray(rank_s)))
	ot_times.sort()
	var ot_med: float = ot_times[ot_times.size() / 2] if not ot_times.is_empty() else 0.0
	var ot_long: float = ot_times[-1] if not ot_times.is_empty() else 0.0
	print("overtime (sudden death): %d of %d games (%.0f%%), ended by the next goal after a median %.0f s of play, longest %.0f s; draws (no goal in %.0f s of overtime) %d" % [
		ot_times.size(), played, 100.0 * ot_times.size() / maxf(played, 1), ot_med, ot_long, ot_max, ends[2]])
	print("ends: team 0 won %d, team 1 won %d, drawn %d (team 0 %.0f%% of the decided games; both ends are played, so this cancels out above)" % [
		ends[0], ends[1], ends[2], 100.0 * ends[0] / maxf(ends[0] + ends[1], 1)])

	# --- Style ------------------------------------------------------------------------------------------------------
	print("")
	print("STYLE per class, a skater's match, over every line-up (* : the most is %d%%+ above the least; the Barbarian also as each faction's)" % roundi((STYLE_DIFF - 1.0) * 100.0))
	var fmt := "%-28s %9s %9s %9s   %-12s | %9s %9s | %9s %9s"
	print(fmt % ["", "Barbarian", "Sniper", "Dangler", "most/least", "human", "warlord", "Ranger", "Rogue"])
	print(fmt % ["skater-matches", cls["heavy"]["games"], cls["medium"]["games"], cls["light"]["games"], "",
		cls["heavy_realm"]["games"], cls["heavy_greenskins"]["games"], cls["ranger"]["games"], cls["rogue"]["games"]])
	var style := {}
	var differ: Array = []
	for row in ROWS:
		var vals: Array = []
		for c in GROUPS:
			vals.append(_rate(cls[c], row))
		var sp := _spread(vals.slice(0, 3))
		var cells: Array = []
		for v in vals:
			cells.append(row[4] % v if float(v) >= 0.0 else "-")
		var mark := ""
		if sp >= STYLE_DIFF:
			mark = " *"
			differ.append([row[0], sp])
		print(fmt % [row[0], cells[0], cells[1], cells[2], _spread_s(sp) + mark, cells[3], cells[4], cells[5], cells[6]])
		style[row[0]] = {"heavy": vals[0], "medium": vals[1], "light": vals[2], "barbarian": vals[3], "warlord": vals[4],
			"ranger": vals[5], "rogue": vals[6],
			"most_over_least": sp if sp < INF else -1.0}
	differ.sort_custom(func(x: Array, y: Array) -> bool: return float(x[1]) > float(y[1]))

	# --- The barbarian's swing ----------------------------------------------------------------------------------
	print("")
	print("THE BARBARIAN'S BAT SWING (of the two heavies only the Realm's has a class ability)")
	var fmt2 := "%-28s %9s %9s %9s %9s"
	print(fmt2 % ["", "human", "warlord", "Sniper", "Dangler"])
	var swing := {}
	for row in SWING_ROWS:
		var cells: Array = []
		var one := {}
		for c in ["heavy_realm", "heavy_greenskins", "medium", "light"]:
			var v := _rate(cls[c], row)
			cells.append(row[4] % v if v >= 0.0 else "-")
			one[c] = v
		swing[row[0]] = one
		print(fmt2 % [row[0], cells[0], cells[1], cells[2], cells[3]])
	var realm_s: Array = []
	var realm_j := {}
	var keys: Array = realm_by.keys()
	keys.sort()
	for nb in keys:
		var n: int = realm_by[nb][1]
		var p: float = realm_by[nb][0] / maxf(n, 1)
		var ci := _wilson(p, n)
		var gd := _mean_ci(realm_by[nb][2])
		realm_s.append("%d: %.1f%% [%.1f-%.1f], goal diff %+.2f [%+.2f, %+.2f] (%d games)" % [nb, 100.0 * p,
			100.0 * ci[0], 100.0 * ci[1], gd[0], gd[1], gd[2], n])
		realm_j[str(nb)] = {"games": n, "win_share": p, "win_share_95": ci, "goal_diff": gd[0], "goal_diff_95": [gd[1], gd[2]]}
	var swing_line := ""
	var edge := {}
	if fmode == "swap":
		print("the Realm's win share by how many barbarians its line-up has (opponents vary): " + "; ".join(PackedStringArray(realm_s)))
		# The swing's edge: in the match-ups where only one line-up has Barbarians, that line-up's win share with them as
		# humans, who swing (it is the Realm) against with them as orc warlords (it is the Greenskins); same opponents, same seeds.
		var w := [0.0, 0]
		var wo := [0.0, 0]
		var used: Array = []
		for r in results:
			var ha := _roles(r["a"]).has("heavy")
			var hb := _roles(r["b"]).has("heavy")
			if ha == hb:
				continue
			used.append("%s v %s" % [r["a"], r["b"]])
			var rr: Array = r["by_faction"]["realm"]
			var gg: Array = r["by_faction"]["greenskins"]
			if ha:
				w[0] += rr[0]
				w[1] += rr[1]
				wo[0] += gg[0]
				wo[1] += gg[1]
			else:
				w[0] += gg[1] - gg[0]
				w[1] += gg[1]
				wo[0] += rr[1] - rr[0]
				wo[1] += rr[1]
		if w[1] > 0 and wo[1] > 0:
			var p1: float = w[0] / float(w[1])
			var p0: float = wo[0] / float(wo[1])
			var c1 := _wilson(p1, w[1])
			var c0 := _wilson(p0, wo[1])
			var se := sqrt(p1 * (1.0 - p1) / w[1] + p0 * (1.0 - p0) / wo[1])
			edge = {"matchups": used, "with_barbarians": {"games": w[1], "win_share": p1, "win_share_95": c1},
				"with_warlords": {"games": wo[1], "win_share": p0, "win_share_95": c0}, "edge": p1 - p0,
				"edge_95": [p1 - p0 - 1.96 * se, p1 - p0 + 1.96 * se]}
			swing_line = "the swing: where only one line-up has Barbarians, it won %.1f%% [%.1f-%.1f] with the humans and %.1f%% [%.1f-%.1f] with orc warlords, an edge of %+.1f points [%+.1f, %+.1f] (%d match-ups, %d games each way)" % [
				100.0 * p1, 100.0 * c1[0], 100.0 * c1[1], 100.0 * p0, 100.0 * c0[0], 100.0 * c0[1], 100.0 * (p1 - p0),
				100.0 * (p1 - p0 - 1.96 * se), 100.0 * (p1 - p0 + 1.96 * se), used.size(), w[1]]
			print(swing_line + ": " + ", ".join(PackedStringArray(used)))
	else:
		print("(factions %s: no Realm-v-Greenskins split)" % fmode)

	# --- Verdict ----------------------------------------------------------------------------------------------------
	var sv: String
	if lop.is_empty():
		sv = "strength even: no match-up lopsided"
	else:
		var names: Array = []
		for r in lop:
			names.append("%s v %s %s" % [r["a"], r["b"], r["verdict"]])
		sv = "strength NOT even: %d of %d match-ups lopsided (%s)" % [lop.size(), results.size(), "; ".join(PackedStringArray(names))]
	sv += ", %d lean" % lean.size()
	var top: Array = []
	for d in differ.slice(0, 4):
		top.append("%s %s" % [d[0], _spread_s(d[1])])
	var stv := "style: the classes differ on %d of %d stats%s" % [differ.size(), ROWS.size(),
		" (most: %s)" % ", ".join(PackedStringArray(top)) if not top.is_empty() else ""]
	var vline := "%s. %s.%s" % [sv, stv, (" " + swing_line + ".") if swing_line != "" else ""]
	print("")
	print("VERDICT " + vline)
	print("%d games in %.0f s (%.1f s a game)" % [played + fc["games"], secs, secs / maxf(played + fc["games"], 1)])

	# --- JSON -------------------------------------------------------------------------------------------------------
	var out_rows: Array = []
	for r in results:
		var cs := {}
		for c in CLASSES:
			if r["cls"][c]["games"] > 0:
				var one := {}
				for row in ROWS + SWING_ROWS:
					one[row[0]] = _rate(r["cls"][c], row)
				cs[c] = one
		var byf := {}
		for f in ["realm", "greenskins"]:
			if r["by_faction"][f][1] > 0:
				byf["a_as_" + f] = {"games": r["by_faction"][f][1], "win_share": r["by_faction"][f][0] / r["by_faction"][f][1]}
		out_rows.append({"a": r["a"], "b": r["b"], "games": r["games"], "wins": r["w"], "losses": r["l"],
			"draws": r["d"], "overtime": r["ot"], "win_share": r["share"], "win_share_95": r["share_ci"],
			"goals_for_a_game": r["gf"] / float(r["games"]), "goals_against_a_game": r["ga"] / float(r["games"]),
			"goal_diff_a_game": r["gd_ci"][0], "goal_diff_95": [r["gd_ci"][1], r["gd_ci"][2]],
			"shots_for_a_game": r["sf"] / float(r["games"]), "shots_against_a_game": r["sa"] / float(r["games"]),
			"scored_for": r["gf"] / maxf(r["sf"], 1), "scored_against": r["ga"] / maxf(r["sa"], 1),
			"by_faction": byf, "verdict": r["verdict"], "style": cs})
	var summary := {"tool": "balance_check", "run": run, "factions_mode": fmode, "games_per_end": games, "seed": seed0,
		"length": length, "ot_max": ot_max, "seconds": secs, "rule": _rule(), "faction_check": fc,
		"matchups": out_rows, "lineup_win_share": team_tot, "style": style, "swing": swing,
		"realm_by_barbarians": realm_j, "swing_edge": edge, "skater_matches": {"heavy": cls["heavy"]["games"],
		"medium": cls["medium"]["games"], "light": cls["light"]["games"], "barbarian": cls["heavy_realm"]["games"],
		"warlord": cls["heavy_greenskins"]["games"]},
		"overtime": {"games": ot_times.size(), "median_s": ot_med, "longest_s": ot_long, "draws": ends[2]},
		"ends": {"team0_won": ends[0], "team1_won": ends[1], "drawn": ends[2]},
		"verdict": {"lopsided": lop.size(), "lean": lean.size(), "matchups": results.size(),
			"style_differs": differ.size(), "style_stats": ROWS.size(), "line": vline}}
	var out := str(args.get("out", "res://build/balance/balance_%s_seed%d.json" % [run, seed0]))
	var path := ProjectSettings.globalize_path(out) if out.begins_with("res://") or out.begins_with("user://") else out
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		print("could not write %s" % out)
	else:
		f.store_string(JSON.stringify(summary, "  "))
		f.close()
		print("JSON summary: %s" % out)
	quit(0)


## One bot match; returns the score, overtime, a draw (overtime past ot_max), the shots, and each skater's counts.
func _game(lineup: Array, factions: Array, seed_value: int) -> Dictionary:
	var m := Match.new(lineup, factions, {}, seed_value)
	m.clock = length
	var per: Array = []
	for i in 6:
		var d := _blank()
		d["games"] = 1
		per.append(d)
	var pass_from := -1              # the skater whose pass is on its way
	var fo_open := false             # the puck was dropped and nobody has it yet
	var ot_t := 0.0
	var sig := 0.0                   # every position every tick, summed (the faction check)
	var ticks := 0
	var backstop := int((length + ot_max + 900.0) * 60.0)
	var draw := false
	var heads := 0
	while m.phase != Match.Phase.OVER:
		if m.overtime and m.phase == Match.Phase.PLAY:
			ot_t += Match.DT
		if ot_t > ot_max or ticks > backstop:
			draw = true
			break
		var intents: Array = []
		for i in m.skaters.size():
			intents.append(Bot.think(m, i))
		m.step(intents)
		ticks += 1
		for e in m.events:
			var who := int(e.get("who", -1))
			match str(e["kind"]):
				"shot":
					_bump(per, who, "shots")
					if e.get("on_target", false):
						_bump(per, who, "on_target")
					pass_from = -1
				"goal":
					_bump(per, who, "goals")
					pass_from = -1
					fo_open = false
				"pass":
					_bump(per, who, "passes")
					pass_from = who
				"receive":
					if pass_from >= 0 and pass_from != who and m.skaters[pass_from].team == m.skaters[who].team:
						_bump(per, who, "received")
						_bump(per, pass_from, "caught")
					pass_from = -1
					if fo_open:
						fo_open = false
						for t in 2:
							var c := m.centre(t)
							_bump(per, c.id, "fo_taken")
							if t == m.skaters[who].team:
								_bump(per, c.id, "fo_won")
				"check":
					_bump(per, who, "checks")
					if e.get("down", false):
						_bump(per, who, "knockdowns")
						_bump(per, int(e["target"]), "knocked")
				"steal":
					_bump(per, who, "steals")
					if str(e.get("by", "")) == "stick":
						_bump(per, who, "stick_steals")
					_bump(per, int(e["from"]), "stolen")
					pass_from = -1
				"swing":
					_bump(per, who, "swings")
				"head_off":
					_bump(per, who, "heads")
					_bump(per, int(e["target"]), "headless")
					heads += 1
				"block", "save":
					pass_from = -1
				"whistle":
					pass_from = -1
					fo_open = false
				"faceoff":
					pass_from = -1
					fo_open = true
		var playing := m.phase == Match.Phase.PLAY
		for i in 6:
			var s := m.skaters[i]
			if s.state == Skater.State.DEKE and s.state_t <= Match.DT * 1.01:
				per[i]["dekes"] += 1
			if s.state == Skater.State.STICK and s.state_t <= Match.DT * 1.01:
				per[i]["sticks"] += 1
			if playing:
				per[i]["play_t"] += Match.DT
				per[i]["dist"] += Vector2(s.vel.x, s.vel.z).length() * Match.DT
		if playing and m.puck.holder >= 0 and m.puck.holder < 6:
			per[m.puck.holder]["puck_t"] += Match.DT
		for s in m.skaters:
			sig += s.pos.x * 1.37 + s.pos.z * 0.71
		sig += m.puck.pos.x * 0.53 + m.puck.pos.y * 0.29 + m.puck.pos.z * 0.91
	var roles: Array = []
	for i in 6:
		roles.append(m.skaters[i].role)
	return {"score": [m.score[0], m.score[1]], "ot": m.overtime, "ot_t": ot_t, "draw": draw,
		"shots": [m.stats["shots"][0], m.stats["shots"][1]], "per": per, "roles": roles, "sig": sig,
		"stats": str(m.stats), "heads": heads}


## The same games with the factions one way and then the other: one pairing without a Barbarian (must come out exactly
## the same: factions are looks only there) and one with (the barbarian's swing: expected to differ).
func _faction_check(seed0: int) -> Dictionary:
	var pairs := [["MML", "LLM"], ["HML", "HML"]]
	var same: Array = []
	var sigs: Array = []
	var heads: Array = []
	for k in pairs.size():
		var lineup: Array = [_roles(pairs[k][0]), _roles(pairs[k][1])]
		var g1 := _game(lineup, ["realm", "greenskins"], seed0 + 7000 + k)
		var g2 := _game(lineup, ["greenskins", "realm"], seed0 + 7000 + k)
		same.append(g1["sig"] == g2["sig"] and g1["score"] == g2["score"] and g1["stats"] == g2["stats"])
		sigs.append(g1["sig"])
		heads.append(int(g1["heads"]) + int(g2["heads"]))
	# The positions' sum tells games apart (else "the same" would prove nothing): the two pairings' must differ.
	var telling: bool = sigs[0] != sigs[1]
	var line: String
	if not telling:
		line = "the check can't tell games apart"
	elif same[0]:
		line = "looks only without a Barbarian (MML v LLM: the same game with the factions swapped, every position every tick); %s" % (
			"with one they differ (HML v HML, %d heads off in the two games): the Realm's Barbarian has the bat swing, the orc warlord none (Skater.ABILITIES)" % heads[1]
			if not same[1] else "with one too (HML v HML came out the same: no swing landed or was tried)")
	else:
		line = "NOT looks only: MML v LLM came out differently with the factions swapped, so the sim reads them beyond the Barbarian's ability"
	return {"games": pairs.size() * 2, "no_barbarian_same": same[0], "barbarian_same": same[1], "telling": telling,
		"heads_off": heads[1], "line": line}


func _sum_up(r: Dictionary) -> void:
	var n: int = r["games"]
	var share := (float(r["w"]) + 0.5 * float(r["d"])) / maxf(n, 1)
	r["share"] = share
	r["share_ci"] = _wilson(share, n)
	r["gd_ci"] = _mean_ci(r["gd"])
	var lo: float = r["share_ci"][0]
	var hi: float = r["share_ci"][1]
	var glo: float = r["gd_ci"][1]
	var ghi: float = r["gd_ci"][2]
	var who: String = r["a"] if share > 0.5 or (share == 0.5 and float(r["gd_ci"][0]) > 0.0) else r["b"]
	if hi < 0.5 - WIN_BAND or lo > 0.5 + WIN_BAND or glo > GD_BAND or ghi < -GD_BAND:
		r["verdict"] = "LOPSIDED to %s" % who
	elif hi < 0.5 or lo > 0.5 or glo > 0.0 or ghi < 0.0:
		r["verdict"] = "leans to %s" % who
	else:
		r["verdict"] = "even"


func _rule() -> String:
	return "LOPSIDED: win share interval wholly outside %d-%d%% or goal-difference interval wholly beyond +-%.0f a game; leans: an interval misses 50%% / 0" % [
		roundi((0.5 - WIN_BAND) * 100.0), roundi((0.5 + WIN_BAND) * 100.0), GD_BAND]


func _header(split: bool) -> String:
	return "%-10s %5s  %-9s %-18s %-12s %-22s %-12s %-10s %3s  %s%s" % ["A v B", "games", "A W-L-D", "A win % [95%]",
		"goals A-B/g", "goal diff/g [95%]", "shots A-B/g", "scored A/B", "OT", "A as R / G  " if split else "", "verdict"]


func _row(r: Dictionary, split: bool) -> String:
	var n: int = r["games"]
	var ci: Array = r["share_ci"]
	var gd: Array = r["gd_ci"]
	var fs := ""
	if split:
		var rr: Array = r["by_faction"]["realm"]
		var gg: Array = r["by_faction"]["greenskins"]
		fs = "%-12s " % ("%.0f%% / %.0f%%" % [100.0 * rr[0] / maxf(rr[1], 1), 100.0 * gg[0] / maxf(gg[1], 1)])
	return "%-10s %5d  %-9s %-18s %-12s %-22s %-12s %-10s %3d  %s%s" % ["%s v %s" % [r["a"], r["b"]], n,
		"%d-%d-%d" % [r["w"], r["l"], r["d"]],
		"%.1f [%.1f-%.1f]" % [100.0 * float(r["share"]), 100.0 * float(ci[0]), 100.0 * float(ci[1])],
		"%.2f-%.2f" % [r["gf"] / float(n), r["ga"] / float(n)],
		"%+.2f [%+.2f, %+.2f]" % [gd[0], gd[1], gd[2]],
		"%.1f-%.1f" % [r["sf"] / float(n), r["sa"] / float(n)],
		"%.0f%%/%.0f%%" % [100.0 * r["gf"] / maxf(r["sf"], 1), 100.0 * r["ga"] / maxf(r["sa"], 1)],
		r["ot"], fs, r["verdict"]]


static func _wilson(p: float, n: int) -> Array:
	if n <= 0:
		return [0.0, 1.0]
	var z2 := 1.96 * 1.96
	var den := 1.0 + z2 / n
	var mid := (p + z2 / (2.0 * n)) / den
	var half := 1.96 * sqrt(p * (1.0 - p) / n + z2 / (4.0 * n * n)) / den
	return [maxf(mid - half, 0.0), minf(mid + half, 1.0)]


## [mean, low, high]: the 95% interval of the mean (normal).
static func _mean_ci(xs: Array) -> Array:
	var n := xs.size()
	var mean := 0.0
	for x in xs:
		mean += float(x)
	mean /= maxf(n, 1)
	var v := 0.0
	for x in xs:
		v += (float(x) - mean) * (float(x) - mean)
	var half := 1.96 * sqrt(v / maxf(n - 1, 1)) / sqrt(maxf(n, 1))
	return [mean, mean - half, mean + half]


static func _rate(acc: Dictionary, row: Array) -> float:
	var den := float(acc[row[2]])
	if den <= 0.0:
		return -1.0
	return float(acc[row[1]]) / den * float(row[3])


## The most over the least of the classes' values (INF when the least is 0 and the most isn't).
static func _spread(vals: Array) -> float:
	var lo := INF
	var hi := 0.0
	for v in vals:
		if float(v) < 0.0:
			continue
		lo = minf(lo, float(v))
		hi = maxf(hi, float(v))
	if hi <= 0.0:
		return 1.0
	return hi / lo if lo > 0.0 else INF


static func _spread_s(sp: float) -> String:
	return "x%.2f" % sp if sp < 10.0 else ("one class 0" if sp == INF else "x%.0f" % sp)


static func _blank() -> Dictionary:
	var d := {}
	for k in KEYS:
		d[k] = 0
	d["puck_t"] = 0.0
	d["play_t"] = 0.0
	d["dist"] = 0.0
	return d


static func _bump(per: Array, who: int, key: String) -> void:
	if who >= 0 and who < per.size():
		per[who][key] += 1


static func _add_into(acc: Dictionary, one: Dictionary) -> void:
	for k in KEYS:
		acc[k] += one[k]


static func _valid(code: String) -> bool:
	if code.length() != 3:
		return false
	for ch in code:
		if not CODE.has(ch):
			return false
	return true


## A line-up code's roles in slot order: heavy, medium, light.
static func _roles(code: String) -> Array:
	var out: Array = []
	for ch in "HRMGL":    # (the line's order: the Ranger in the medium place, before a Sniper, #115; the Rogue in the light)
		for c in code:
			if c == ch:
				out.append(CODE[ch])
	return out
