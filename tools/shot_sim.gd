extends SceneTree
## The shot simulator (#170, the owner: "make a simulator to test different types of shots. snap, wrist, and slap. then
## from different angles, aimed at different "holes" on the goalie. I have some ideas about weak spots that are being
## exploited."). One shooter alone against the goalie (the goalie's AI exactly as in matches: it settles against the
## carrier for SETTLE_TICKS, cutting the angle as it would, then reads the shot), from a grid of spots at a list of holes
## round the goalie, TRIALS times each with a little jitter. Prints, per shot type, a map of goal % (spot x hole), a
## table by type and hole (save %, goals, the time the goalie had), the weakest holes and anything that scores nearly
## every time (likely exploits). Changes nothing in the game.
##
## godot --headless --path . --script res://tools/shot_sim.gd -- [flags]
##   --types=snap,wrist50,wrist100,slap,pwrist,pslap   (any of these: the game's own three shots, #217, and the perfect ones, #329; wristNN at NN% of the meter)
##   --spots=all | a list of spot names (straight-5, glove45-8, blocker-sharp-12, ...; --list prints them)
##   --holes=all | five,glove_high,glove_low,blocker_high,blocker_low,pad_l,pad_r,short,long
##   --trials=N (8)   --set (default) | --moving | --both   --class=medium (the shooter's class)   --seed=S (1)
##   --dists=8,12,18 (metres out; the default 5,8,12,18)   --ability=rocket|guided|blast (#270: the with-the-puck
##   abilities, armed before every shot by its class: the Ranger's rocket, the Cleric's guided shot, the Barbarian's
##   blast through a defender standing in the lane; --class is set for it)
##   --csv=PATH (one row per type x spot x hole x mode; keep it out of the imported folders: docs/shots has a .gdignore,
##   elsewhere Godot imports a .csv as translations)
##     --long (print every row too)   --list
##
## THE SHOT TYPES ARE THE GAME'S OWN (#217, the owner: "let's do this from the design doc next"): LT tapped is a snap
## (Match.SNAP_POWER, no wind-up for the goalie to read), held part way a wrist shot (the meter's power up to
## Match.WRIST_TOP, the goalie warned WRIST_WARN), held to the top a slap (the class's top speed after a SLAP_WINDUP
## wind-up the goalie sees: it reads and slides that much sooner and never late, Goalie.ai_move and Match._let_go). The
## shooter asks for each the way a bot does (Intent.shot_type, target and power), so every shot goes through the game's
## own code: the speed, the warning, the late read, screens (none here: the shooter is alone). wrist50 / wrist100 are
## the wrist shot at half the meter and at its top. (Before #217 this tool modelled the three itself and called today's
## one shot game35 / game70 / game100: docs/shots/shot_sim.md keeps that run.)
##
## Holes are points where the puck crosses the goalie (its own terms: x to its right, y up), placed off its parts as it
## stands at the release (Goalie.parts): just past each part's edge, where nothing covers. Short side and long side are
## the gaps between its outer edge and the near and far post, as the shooter sees them (from straight on, short is the
## glove side). Each shot is aimed at the goal line where the line from the puck through its hole meets it, kept inside
## the net (`_on_goal`): a hole that only opens on a line over the bar or wide of a post isn't there from that spot, and
## the shot goes in as close to it as the net allows. A miss (a post, the bar) is not counted in save %.

const SETTLE_TICKS := 90       # 1.5 s against the carrier before the shot (as tests/sim_tests.gd's _gap_shot)
const RUN_TICKS := 150         # 2.5 s after it at most
const AFTER_SAVE := 45         # a saved puck that trickles in within 0.75 s is a goal
const JITTER_POS := 0.25       # m: the shooter's spot, either way
const JITTER_AIM := 0.03       # m: the hole, either way
const NET_EDGE := 0.1         # m: aims stay this far inside the posts and the bar
const MOVING_SPEED := 4.0      # m/s across its crease as the shot leaves (--moving; as sim_tests' _goal_set)

# The shot types (#217, the game's: Intent.shot_type with a bot's power, the meter's share for a wrist shot).
const TYPES := {
	"snap": {"type": Match.SNAP, "power": 1.0, "say": "LT tapped: Match.SNAP_POWER of the meter, no wind-up to read"},
	"wrist50": {"type": Match.WRIST, "power": 0.5, "say": "LT let go half way up the meter (x WRIST_TOP); the puck drawn back"},
	"wrist100": {"type": Match.WRIST, "power": 1.0, "say": "LT let go at the meter's top, just before the slap (WRIST_TOP)"},
	"slap": {"type": Match.SLAP, "power": 1.0, "say": "LT held to the top: the class's top speed after the wind-up the goalie sees"},
	"pwrist": {"type": Match.WRIST, "power": 1.0, "perfect": true, "say": "#329: let go in the gold band on the way up: about the slap's speed, misread from range"},
	"pslap": {"type": Match.SLAP, "power": 1.0, "perfect": true, "say": "#329: let go in the gold band on the way down: the fastest shot, misread from range"},
}
const TYPE_ORDER := ["snap", "wrist50", "wrist100", "slap", "pwrist", "pslap"]
const LIFT := 2.0              # m: the highest a shot is aimed to cross the goal line (a person aims anywhere)
const HOLES := ["five", "glove_high", "glove_low", "blocker_high", "blocker_low", "pad_l", "pad_r", "short", "long"]
const HOLE_SHORT := {"five": "5H", "glove_high": "GH", "glove_low": "GL", "blocker_high": "BH", "blocker_low": "BL",
	"pad_l": "PL", "pad_r": "PR", "short": "SS", "long": "LS"}
# Spots: angle off straight out from the goal (degrees; + toward the goalie's glove side) and metres from the middle of
# the goal line.
const ANGLES := {"straight": 0.0, "glove45": 45.0, "blocker45": -45.0, "glove-sharp": 68.0, "blocker-sharp": -68.0}
const DISTS := [5.0, 8.0, 12.0, 18.0]

# #270: the with-the-puck abilities (--ability): the class that has it, the Skater flag that arms it.
const ABILITIES := {"rocket": "ranger", "guided": "cleric", "blast": "heavy"}
const BLAST_GAP := 3.0         # m: the defender the blast goes through stands this far out along the shot's line

var rows := {}                 # "type|spot|hole|mode" -> {n, goals, saves, misses, t}
var dists: Array = DISTS.duplicate()
var ability := ""


func _init() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("dists"):
		dists = []
		for d in str(args["dists"]).split(","):
			dists.append(float(d))
	ability = str(args.get("ability", ""))
	if ability != "" and not ABILITIES.has(ability):
		print("unknown ability %s (%s)" % [ability, ", ".join(ABILITIES.keys())])
		quit(1)
		return
	var spots := _spots()
	if args.has("list"):
		print("spots: " + ", ".join(spots.keys()))
		print("holes: " + ", ".join(HOLES))
		print("types: " + ", ".join(TYPE_ORDER))
		quit(0)
		return
	var types: Array = TYPE_ORDER.duplicate() if not args.has("types") else Array(str(args["types"]).split(","))
	var holes: Array = HOLES.duplicate() if str(args.get("holes", "all")) == "all" else Array(str(args["holes"]).split(","))
	var spot_names: Array = spots.keys() if str(args.get("spots", "all")) == "all" else Array(str(args["spots"]).split(","))
	for t in types:
		if not TYPES.has(t):
			print("unknown type %s (%s)" % [t, ", ".join(TYPE_ORDER)])
			quit(1)
			return
	for h in holes:
		if not h in HOLES:
			print("unknown hole %s (%s)" % [h, ", ".join(HOLES)])
			quit(1)
			return
	for sp in spot_names:
		if not spots.has(sp):
			print("unknown spot %s (--list)" % sp)
			quit(1)
			return
	var trials := int(args.get("trials", "8"))
	var cls := str(args.get("class", "medium")) if ability == "" else String(ABILITIES[ability])
	var seed0 := int(args.get("seed", "1"))
	var modes: Array = ["set"]
	if args.has("moving"):
		modes = ["moving"]
	if args.has("both"):
		modes = ["set", "moving"]
	var st: Dictionary = Skater.ROLES[cls]
	print("shot_sim (#170): %s shooting (top %.0f m/s)%s, %d spots x %d holes x %d types x %d trials, goalie %s" % [
			st["name"], Match.shot_speed_for(st, 1.0), "" if ability == "" else ", every shot armed: " + ability,
			spot_names.size(), holes.size(), types.size(), trials, "/".join(modes)])
	print("THE GAME'S THREE SHOTS (#217; see the header of tools/shot_sim.gd):")
	for t in types:
		var ty: Dictionary = TYPES[t]
		print("  %-8s %4.1f m/s  warning %.2f s  %s" % [t, Match.perfect_speed(st, String(ty["type"])) if ty.has("perfect") else Match.shot_speed_for(st, _power(ty)), _warn(ty), ty["say"]])
	var t0 := Time.get_ticks_msec()
	var n := 0
	for mode in modes:
		for t in types:
			for sp in spot_names:
				for h in holes:
					for k in trials:
						n += 1
						var r := _shot(cls, t, spots[sp], h, mode == "moving", seed0 * 100003 + n, k)
						var key := "%s|%s|%s|%s" % [t, sp, h, mode]
						if not rows.has(key):
							rows[key] = {"n": 0, "goals": 0, "saves": 0, "misses": 0, "t": 0.0, "tn": 0}
						var row: Dictionary = rows[key]
						row["n"] += 1
						row[{"goal": "goals", "save": "saves", "miss": "misses"}[r["res"]]] += 1
						if r["t"] >= 0.0:
							row["t"] += r["t"]
							row["tn"] += 1
	print("%d shots in %.1f s" % [n, (Time.get_ticks_msec() - t0) / 1000.0])
	for mode in modes:
		_report(types, spot_names, holes, mode, args.has("long"))
	if args.has("csv"):
		_csv(str(args["csv"]), spots)
	quit(0)


## The grid of spots: {name: {"pos": Vector2(x across, metres out), "angle", "dist"}}, inside the rink only. x is in
## the world: team 1's goalie (facing -z) has its right (the blocker) on +x, its glove on -x.
func _spots() -> Dictionary:
	var out := {}
	for d: float in dists:
		for a in ANGLES:
			var ang := deg_to_rad(float(ANGLES[a]))
			var p := Vector2(-sin(ang) * d, cos(ang) * d)
			if Rink.board_sd(Vector3(p.x, 0.0, Rink.GOAL_Z - p.y)) > -1.5:
				continue
			out["%s-%d" % [a, int(d)]] = {"pos": p, "angle": ANGLES[a], "dist": d}
	return out


## A type's power on the meter's scale as the game shoots it (Match: a snap SNAP_POWER, a wrist shot x WRIST_TOP, a slap 1).
static func _power(ty: Dictionary) -> float:
	match String(ty["type"]):
		Match.SNAP:
			return Match.SNAP_POWER
		Match.SLAP:
			return 1.0
	return Match.wrist_power(float(ty["power"]))


## The warning the goalie gets with nothing in the way (Puck.warn): a slap's shortest wind-up, a wrist shot's draw.
static func _warn(ty: Dictionary) -> float:
	match String(ty["type"]):
		Match.SLAP:
			return Match.SLAP_WINDUP
		Match.WRIST:
			return Match.WRIST_WARN
	return 0.0


## One shot. Returns {"res": "goal" | "save" | "miss", "t": s the goalie had (its warning plus the puck's flight to it),
## -1 when it never got there}.
func _shot(cls: String, type: String, spot: Dictionary, hole: String, moving: bool, seed_value: int, k: int) -> Dictionary:
	var ty: Dictionary = TYPES[type]
	var m := Match.new([["heavy", cls, "light"], ["heavy", "medium", "light"]])   # (only the shooter and the goalie play,
	# and with --ability=blast the defender in the lane)
	m.phase = Match.Phase.PLAY
	m.puck = Puck.new()
	m.rng.seed = seed_value
	for s in m.skaters:
		s.pos = Vector3(-10.0 + s.id * 2.5, 0.0, -20.0)    # out of the way
		s.vel = Vector3.ZERO
		s.state = Skater.State.GOALIE if s.is_goalie() else Skater.State.SKATE
	var jr := RandomNumberGenerator.new()
	jr.seed = seed_value * 7 + 3
	var sh := m.skaters[1]
	var p: Vector2 = spot["pos"]
	sh.pos = Vector3(p.x + jr.randf_range(-JITTER_POS, JITTER_POS), 0.0, Rink.GOAL_Z - p.y + jr.randf_range(-JITTER_POS, JITTER_POS))
	m.give_puck(sh)
	var g := m.goalie(1)
	g.pos = Vector3(0.0, 0.0, Rink.GOAL_Z - 0.8)
	g.facing = PI
	var none := _intents(m)
	var goal := Rink.own_goal(1)
	for i in SETTLE_TICKS:
		sh.facing = atan2(goal.x - sh.pos.x, goal.z - sh.pos.z)
		m.step(none)
	sh.vel = Vector3.ZERO
	sh.facing = atan2(goal.x - sh.pos.x, goal.z - sh.pos.z)
	var hp := _hole_point(m, g, sh, hole) + Vector3(jr.randf_range(-JITTER_AIM, JITTER_AIM), jr.randf_range(-JITTER_AIM, JITTER_AIM), 0.0)
	var aim := _on_goal(m.blade_spot(sh), hp, LIFT)
	if moving:
		g.vel = g.right() * MOVING_SPEED * (1.0 if k % 2 == 0 else -1.0)
	_arm(m, sh, aim)
	# The shot as the game takes it (#217): a bot's shoot with its type; a slap winds up first (the goalie sees that).
	var its := _intents(m)
	var it: Intent = its[sh.id]
	for i in 60:
		it.shoot = true
		it.target = aim
		it.power = float(ty["power"])
		it.shot_type = String(ty["type"])
		it.perfect = bool(ty.get("perfect", false))
		m.step(its)
		if m.puck.loose():
			break
	if not m.puck.loose():
		return {"res": "miss", "t": -1.0}
	var warn: float = m.puck.warn
	var res := ""
	var t_had := -1.0
	var saved_at := -1
	for i in RUN_TICKS:
		if i > 0:
			m.step(none)
		if t_had < 0.0 and m.puck.loose() and m.puck.shot_by >= 0 and (m.puck.pos - g.pos).dot(g.forward()) <= 0.0:
			t_had = (i + 1) * Match.DT + warn
		for e in m.events:
			if e["kind"] == "goal":
				res = "goal"
			elif e["kind"] in ["save", "cover"] and saved_at < 0:
				saved_at = i
				if t_had < 0.0:
					t_had = (i + 1) * Match.DT + warn
		if res == "goal":
			break
		if saved_at >= 0 and (i - saved_at > AFTER_SAVE or m.phase != Match.Phase.PLAY):
			break
		if m.phase != Match.Phase.PLAY:
			break
	if res == "":
		res = "save" if saved_at >= 0 else "miss"
	return {"res": res, "t": t_had}


## #270: arms the shooter's with-the-puck ability (--ability) for the shot at `aim`, as Y with the puck does. The blast
## also gets the light defender it goes through, standing BLAST_GAP out on the shot's line facing the shooter.
func _arm(m: Match, sh: Skater, aim: Vector3) -> void:
	match ability:
		"rocket":
			sh.rocket_armed = true
		"guided":
			sh.guide_armed = true
		"blast":
			sh.blast = true
			var d := m.skaters[5]          # team 1's light skater
			var from := m.blade_spot(sh)
			var way := Vector3(aim.x - from.x, 0.0, aim.z - from.z).normalized()
			d.pos = from + way * BLAST_GAP
			d.vel = Vector3.ZERO
			d.facing = atan2(-way.x, -way.z)


## Where the hole `hole` is, in the world: a point in the goalie's own plane (x to its right, y up) past its parts as it
## stands now (Goalie.parts), or for the short and long sides the middle of the gap between its outer edge and the post
## as the shooter sees it.
func _hole_point(m: Match, g: Skater, sh: Skater, hole: String) -> Vector3:
	var ps := Goalie.parts(g)
	var gl: Array = ps["glove"]
	var bl: Array = ps["blocker"]
	var pl: Array = ps["pad_l"]
	var pr: Array = ps["pad_r"]
	var stk: Array = ps["stick"]
	var at := Vector2.ZERO
	match hole:
		"five":
			at = Vector2((float(pl[1]) + float(pr[0])) * 0.5, (float(stk[3]) + minf(pl[3], pr[3])) * 0.5)
		"glove_high":
			at = Vector2((float(gl[0]) + float(gl[1])) * 0.5, float(gl[3]) + 0.15)
		"glove_low":
			at = Vector2((float(gl[0]) + float(gl[1])) * 0.5, float(gl[2]) - 0.1)
		"blocker_high":
			at = Vector2((float(bl[0]) + float(bl[1])) * 0.5, float(bl[3]) + 0.15)
		"blocker_low":
			at = Vector2((float(bl[0]) + float(bl[1])) * 0.5, float(bl[2]) - 0.1)
		"pad_l":
			at = Vector2(float(pl[0]) - 0.2, 0.05)
		"pad_r":
			at = Vector2(float(pr[1]) + 0.2, 0.05)
		"short", "long":
			at = _side_gap(m, g, sh, ps, hole == "short")
	return g.pos + g.right() * at.x + Vector3(0.0, at.y, 0.0)


## The point on the goal line the shot is aimed at: the line from the blade through the hole carried on to the goal line,
## kept inside the net (NET_EDGE in from the posts and the bar, at most `lift` up). When the hole is only open on a line
## that would miss the net (over the goalie's shoulder, the goalie far out), the shot goes in under the bar instead and
## the goalie is likely in the way: that hole isn't really there from that spot.
func _on_goal(from: Vector3, hole: Vector3, lift: float) -> Vector3:
	var goal_z := Rink.GOAL_Z
	var f := (goal_z - from.z) / maxf(hole.z - from.z, 0.01)
	var p := from.lerp(hole, f) if absf(hole.z - from.z) > 0.01 else hole
	var lim := Rink.NET_W * 0.5 - NET_EDGE
	p.x = clampf(p.x, -lim, lim)
	p.y = clampf(p.y, Rink.PUCK_H * 0.5, minf(Rink.NET_H - NET_EDGE, lift))
	p.z = goal_z
	return p


## The short or long side's gap at 0.85 m up: halfway between the goalie's outer edge there and where the line from
## the puck to just inside that post crosses its plane (the post itself if the goalie covers it all).
func _side_gap(m: Match, g: Skater, sh: Skater, ps: Dictionary, short: bool) -> Vector2:
	var y := 0.85
	var from := m.blade_spot(sh)
	var rel := (from - g.pos).dot(g.right())       # the shooter's side, in the goalie's terms
	var near := 1.0 if rel > 0.3 else -1.0         # straight on (within 0.3 m): the glove side is "short"
	var side := near if short else -near
	var goal := Rink.own_goal(g.team)
	var along := Vector3(signf(g.right().x), 0.0, 0.0)   # along the goal line toward the goalie's right
	var post := goal + along * side * (Rink.NET_W * 0.5 - 0.15) + Vector3(0.0, y, 0.0)
	# where the line from the puck to the post crosses the goalie's plane
	var fw := g.forward()
	var a := (from - g.pos).dot(fw)
	var b := (post - g.pos).dot(fw)
	var f := a / maxf(a - b, 0.01)
	var cross := from.lerp(post, f)
	var post_x := (cross - g.pos).dot(g.right())
	var edge := 0.0
	for n in ps:
		var r: Array = ps[n]
		if y >= float(r[2]) and y <= float(r[3]):
			edge = minf(edge, float(r[0])) if side < 0.0 else maxf(edge, float(r[1]))
	var x := (edge + post_x) * 0.5 if (post_x - edge) * side > 0.0 else post_x
	return Vector2(x, y)


func _intents(m: Match) -> Array:
	var a: Array = []
	for i in m.skaters.size():
		a.append(Intent.new())
	return a


func _sum(keys: Array) -> Dictionary:
	var s := {"n": 0, "goals": 0, "saves": 0, "misses": 0, "t": 0.0, "tn": 0}
	for k in keys:
		if not rows.has(k):
			continue
		var r: Dictionary = rows[k]
		for f in s:
			s[f] += r[f]
	return s


func _save_pct(s: Dictionary) -> String:
	var on := int(s["goals"]) + int(s["saves"])
	return "  -  " if on == 0 else "%5.1f" % (100.0 * float(s["saves"]) / float(on))


func _goal_pct(s: Dictionary) -> float:
	var on := int(s["goals"]) + int(s["saves"])
	return -1.0 if on == 0 else 100.0 * float(s["goals"]) / float(on)


func _avg_t(s: Dictionary) -> String:
	return "  -  " if int(s["tn"]) == 0 else "%.2f" % (float(s["t"]) / float(s["tn"]))


func _report(types: Array, spot_names: Array, holes: Array, mode: String, long: bool) -> void:
	print("\n==== goalie %s ====" % mode)
	print("Maps: goal % of on-target shots per spot (rows) and hole (columns); x = every shot missed (a post or the bar)")
	for t in types:
		var head := "%-8s %-18s" % [t, "spot"]
		for h in holes:
			head += " %4s" % HOLE_SHORT[h]
		print(head)
		for sp in spot_names:
			var line := "%-8s %-18s" % ["", sp]
			for h in holes:
				var gp := _goal_pct(_sum(["%s|%s|%s|%s" % [t, sp, h, mode]]))
				line += "    x" if gp < 0.0 else " %4.0f" % gp
			print(line)
	print("\nBy type and hole (all spots): save %, goals / on target, misses, the average time the goalie had (s)")
	print("%-8s %-13s %6s %11s %6s %6s" % ["type", "hole", "save%", "goals/on", "miss", "time"])
	for t in types:
		for h in holes:
			var keys: Array = []
			for sp in spot_names:
				keys.append("%s|%s|%s|%s" % [t, sp, h, mode])
			var s := _sum(keys)
			print("%-8s %-13s %6s %5d/%-5d %6d %6s" % [t, h, _save_pct(s), s["goals"], int(s["goals"]) + int(s["saves"]), s["misses"], _avg_t(s)])
		var all: Array = []
		for sp in spot_names:
			for h in holes:
				all.append("%s|%s|%s|%s" % [t, sp, h, mode])
		var s2 := _sum(all)
		print("%-8s %-13s %6s %5d/%-5d %6d %6s" % [t, "ALL", _save_pct(s2), s2["goals"], int(s2["goals"]) + int(s2["saves"]), s2["misses"], _avg_t(s2)])
	# #270: by distance (all angles and holes), per type and all types together.
	print("\nBy distance (all angles and holes): goal % of on-target shots")
	var dhead := "%-8s" % "type"
	for d in dists:
		dhead += " %8s" % ("%d m" % int(d))
	print(dhead)
	for t in types + ["ALL"]:
		var line := "%-8s" % t
		for d in dists:
			var keys: Array = []
			for t2 in (types if t == "ALL" else [t]):
				for sp in spot_names:
					if absf(float(_spots()[sp]["dist"]) - float(d)) > 0.01:
						continue
					for h in holes:
						keys.append("%s|%s|%s|%s" % [t2, sp, h, mode])
			var gp := _goal_pct(_sum(keys))
			line += "        -" if gp < 0.0 else " %7.1f%%" % gp
		print(line)
	if long:
		print("\nEvery row: type spot hole  n goals saves misses save% time")
		for t in types:
			for sp in spot_names:
				for h in holes:
					var key := "%s|%s|%s|%s" % [t, sp, h, mode]
					var s3 := _sum([key])
					print("%-8s %-18s %-13s %3d %3d %3d %3d %6s %6s" % [t, sp, h, s3["n"], s3["goals"], s3["saves"], s3["misses"], _save_pct(s3), _avg_t(s3)])
	# The weakest holes over every type and spot, then over every spot by hole and spot (all types), then exploits.
	print("\nWeakest holes (all types and spots): goal % of on-target shots")
	var by_hole: Array = []
	for h in holes:
		var keys: Array = []
		for t in types:
			for sp in spot_names:
				keys.append("%s|%s|%s|%s" % [t, sp, h, mode])
		var s := _sum(keys)
		by_hole.append([_goal_pct(s), h, s])
	by_hole.sort_custom(func(a, b): return float(a[0]) > float(b[0]))
	for e in by_hole:
		var s: Dictionary = e[2]
		print("  %-13s %5.1f%%  (%d of %d, time %s s)" % [e[1], e[0], s["goals"], int(s["goals"]) + int(s["saves"]), _avg_t(s)])
	print("\nWeakest spots and holes (all types together; at least 4 on target): the top 12")
	var cells: Array = []
	for sp in spot_names:
		for h in holes:
			var keys: Array = []
			for t in types:
				keys.append("%s|%s|%s|%s" % [t, sp, h, mode])
			var s := _sum(keys)
			if int(s["goals"]) + int(s["saves"]) >= 4:
				cells.append([_goal_pct(s), "%s at %s" % [sp, h], s])
	cells.sort_custom(func(a, b): return float(a[0]) > float(b[0]))
	for e in cells.slice(0, 12):
		var s: Dictionary = e[2]
		print("  %-32s %5.1f%%  (%d of %d, time %s s)" % [e[1], e[0], s["goals"], int(s["goals"]) + int(s["saves"]), _avg_t(s)])
	print("\nLikely exploits: a type, spot and hole that scores 90% or more (at least 4 on target)")
	var found := 0
	for t in types:
		for sp in spot_names:
			for h in holes:
				var s := _sum(["%s|%s|%s|%s" % [t, sp, h, mode]])
				var gp := _goal_pct(s)
				if gp >= 90.0 and int(s["goals"]) + int(s["saves"]) >= 4:
					found += 1
					print("  %-8s %-18s %-13s %5.1f%%  (%d of %d, time %s s)" % [t, sp, h, gp, s["goals"], int(s["goals"]) + int(s["saves"]), _avg_t(s)])
	if found == 0:
		print("  none")
	else:
		print("  %d in all" % found)


func _csv(path: String, spots: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		print("can't write %s" % path)
		return
	f.store_line("type,spot,angle_deg,dist_m,hole,goalie,n,goals,saves,misses,save_pct,goal_pct,avg_time_s")
	var keys := rows.keys()
	keys.sort()
	for key: String in keys:
		var p := key.split("|")
		var s: Dictionary = rows[key]
		var sp: Dictionary = spots[p[1]]
		var on := int(s["goals"]) + int(s["saves"])
		f.store_line("%s,%s,%.0f,%.0f,%s,%s,%d,%d,%d,%d,%s,%s,%s" % [p[0], p[1], sp["angle"], sp["dist"], p[2], p[3], s["n"],
				s["goals"], s["saves"], s["misses"], "" if on == 0 else "%.1f" % (100.0 * float(s["saves"]) / on),
				"" if on == 0 else "%.1f" % (100.0 * float(s["goals"]) / on),
				"" if int(s["tn"]) == 0 else "%.3f" % (float(s["t"]) / float(s["tn"]))])
	f.close()
	print("wrote %s (%d rows)" % [path, keys.size()])
