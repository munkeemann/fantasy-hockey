extends SceneTree
## The goalie probe (#340, the owner: "It seems like they don't react to long shots, they get stuck in the corner, they
## don't handle the puck realistically on dump ins"). Stages the situations bot matches hardly ever produce and counts
## what the AI goalie does in each, over many seeds. A report, no pass mark: compare with docs/goalies/README.md.
## Changes nothing in the game.
##
## godot --headless --path . --script res://tools/goalie_probe.gd -- --part=long [flags]
##   --part=long    long shots by distance and type: when the goalie first moves, how far it gets, what a viewer would
##                  see before the puck arrives, goals (about 3 min at --n=6)
##   --part=speed   how fast a shot must be to beat a set goalie that reads it on time, by distance, at the four
##                  corners (for #329's faster "perfect" shot: no late read, no wind-up warning) (about 2 min)
##   --part=net     pucks at the net that are not read as shots: A's pass at a corner, the Cleric's guided shot aimed
##                  wide, a shot off a body in front (about 1 min)
##   --part=guided  the Cleric's guided shot by distance and by where the crosshair points (at the net, 70 degrees to
##                  the side, behind her and up): goals, the flight time, and how far from the puck's way in the
##                  goalie stood when it crossed the goal line (about 1 min)
##   --part=curve   the same shot from 4 to 55 m, the crosshair 0, 45, 90 and 180 degrees off the net, from in front and up
##                  to 2.5 m to the side, snaps and wrist shots, armed at once or 0.75 s before: goals at a set goalie
##                  and one sliding across (about 5 min; --dists= for some)
##   --part=stuck   a dead puck on a grid of spots round the net: does the goalie go, what does it do there, is it home
##                  10 s after the puck has gone (about 2 min)
##   --part=dump    dump-ins from the red line with six bots playing: rimmed round the boards, into the corner, at the
##                  net, hard and soft; who gets the puck, what the goalie did (about 3 min at --n=10)
##   --part=post    the puck down low: a carrier standing in the corner and near the goal line (where the goalie stands, how
##                  much of the net he sees), a carrier walking out, jams at the post, sharp-angle shots, the pass from the
##                  corner to the slot, the Rogue's wrap-around (about 2 min)
##   --part=games   bot matches: how long each goalie spends out of its net, beside it, behind its goal line, skating
##                  back, outside its posts in its stance, and goals against meanwhile (--games=6, about 2 min)
##   --part=across  a carrier skating across in front of the net (#356), with real stick and brakes: standing still, shooting
##                  on the move, after a brake, after a cut back; at the corner he is going to and the one he left, low and
##                  high, both hands, both ways (and a stop dead, standing 0.25 s; a burst across from standing, 0.45 s):
##                  goals, and where the goalie stood against the puck's line (about 21 min at
##                  --n=48; --dists=5,8,12  --speed=6  --low: the low corners only  --pool: both hands and ways together
##                  --noread: the goalie as before #356, not reading him  --hows=stop+.25,steady: only those rows)
##   --part=all     every part
##   --n=N          trials a cell (6; dump 10)      --seed=S (1)      --games=N (6)
##   --class=ranger the long shots' shooter (any Skater.ROLES key)
##   --screen=M     long shots through a screen: a teammate of the shooter's stands M m in front of the goalie, on the
##                  line from the puck to it      --types=snap,wrist,slap,rocket,pwrist,pslap   --dists=16,20,25   --corners: not the one beside the body
##   --csv=DIR      also write long.csv, stuck.csv, dump.csv there (the folder needs a .gdignore: Godot imports .csv)
##   --dumps=rim    only the dump-ins whose name begins so
##   --say          print every staged case of stuck and dump, not only the tables

const GZ := Rink.GOAL_Z
const DISTS := [8.0, 12.0, 16.0, 20.0, 25.0, 30.0, 36.0]
const TYPES := ["snap", "wrist", "slap", "rocket", "pwrist", "pslap"]   # (p: the perfect ones, #329)
const AIMS := [Vector2(-1.25, 0.03), Vector2(1.25, 0.03), Vector2(-1.25, 1.25), Vector2(1.25, 1.25), Vector2(0.75, 0.6)]
const AIM_NAMES := ["low glove", "low blocker", "high glove", "high blocker", "mid"]

var args := {}
var n := 6
var seed0 := 1
var csv := ""
var say := false
var screen_m := 0.0


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var part := str(args.get("part", "all"))
	seed0 = int(args.get("seed", "1"))
	csv = str(args.get("csv", ""))
	say = args.has("say")
	screen_m = float(args.get("screen", "0"))
	n = int(args.get("n", "6"))
	var t0 := Time.get_ticks_msec()
	if part in ["long", "all"]:
		_long()
	if part in ["speed", "all"]:
		_speed()
	if part in ["net", "all"]:
		_net()
	if part in ["guided", "all"]:
		_guided()
	if part in ["curve", "all"]:
		_curve()
	if part in ["across", "all"]:
		_across()
	if part in ["stuck", "all"]:
		_stuck()
	if part in ["dump", "all"]:
		if not args.has("n"):
			n = 10
		_dump()
	if part in ["post", "all"]:
		_post_part()
	if part in ["games", "all"]:
		_games(int(args.get("games", "6")))
	print("goalie_probe done in %.0f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	quit(0)

# --- staging ---------------------------------------------------------------------------------------------------------

## A match in play with everyone parked at team 0's end and team 1's goalie (the one probed) in its net.
func _stage(seed_value: int, lineup := [Match.USUAL, Match.USUAL]) -> Match:
	var m := Match.new(lineup, ["realm", "greenskins"], {}, seed_value)
	m.phase = Match.Phase.PLAY
	m.puck = Puck.new()
	m.rng.seed = seed_value
	for s in m.skaters:
		if s.is_goalie():
			continue
		s.pos = Vector3(-9.0 + s.id * 3.0, 0.0, -18.0)
		s.vel = Vector3.ZERO
		s.state = Skater.State.SKATE
	var g := m.goalie(1)
	g.pos = Vector3(0.0, 0.0, GZ - 0.8)
	g.facing = PI
	return m


func _none(m: Match) -> Array:
	var a: Array = []
	for i in m.skaters.size():
		a.append(Intent.new())
	return a


func _bots(m: Match, frozen := []) -> Array:
	var a: Array = []
	for i in m.skaters.size():
		a.append(Intent.new() if i in frozen else Bot.think(m, i))
	return a


func _ahead(p: Vector3) -> float:      # m out in front of team 1's goal line (negative: behind it)
	return GZ - p.z


func _med(a: Array) -> float:
	if a.is_empty():
		return -1.0
	var b := a.duplicate()
	b.sort()
	return float(b[b.size() / 2])


func _pct(a: int, b: int) -> String:
	return "  -" if b == 0 else "%3.0f" % (100.0 * a / b)


func _write(name: String, lines: Array) -> void:
	if csv == "":
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(csv) if csv.begins_with("res://") else csv)
	var f := FileAccess.open(csv.path_join(name), FileAccess.WRITE)
	if f == null:
		print("could not write %s" % csv.path_join(name))
		return
	for l in lines:
		f.store_line(l)
	f.close()

# --- long shots ------------------------------------------------------------------------------------------------------

## One shot from `dist` m out, `ang` degrees off straight, through the game's own shooting code. Returns what happened
## and what the goalie visibly did before the puck reached it.
func _long_shot(cls: String, type: String, dist: float, ang: float, aim: Vector2, seed_value: int) -> Dictionary:
	var role := "ranger" if type == "rocket" else cls
	var m := _stage(seed_value, [["heavy", role, "rogue"], Match.USUAL])
	var jr := RandomNumberGenerator.new()
	jr.seed = seed_value * 7 + 3
	var sh := m.skaters[1]
	var a := deg_to_rad(ang)
	sh.pos = Vector3(sin(a) * dist + jr.randf_range(-0.25, 0.25), 0.0, GZ - cos(a) * dist + jr.randf_range(-0.25, 0.25))
	m.give_puck(sh)
	var g := m.goalie(1)
	var goal := Rink.own_goal(1)
	var none := _none(m)
	for i in 90:
		sh.facing = atan2(goal.x - sh.pos.x, goal.z - sh.pos.z)
		m.step(none)
	sh.vel = Vector3.ZERO
	if screen_m > 0.0:
		# a teammate of the shooter's stands on the line from the puck to the goalie, screen_m out from it, facing the net
		var sc := m.skaters[2]
		sc.pos = g.pos + (Vector3(sh.pos.x, 0.0, sh.pos.z) - g.pos).normalized() * screen_m
		sc.facing = atan2(goal.x - sc.pos.x, goal.z - sc.pos.z)
		sc.no_pick = 5.0
	var target := Vector3(aim.x + jr.randf_range(-0.05, 0.05), aim.y, GZ)
	if type == "rocket":
		sh.rocket_armed = true
	var its := _none(m)
	var it: Intent = its[sh.id]
	var on_target := false
	for i in 60:
		it.shoot = true
		it.target = target
		it.power = 1.0
		it.shot_type = Match.SNAP if type == "snap" else (Match.SLAP if type.ends_with("slap") else Match.WRIST)
		it.perfect = type in ["pwrist", "pslap"]
		m.step(its)
		for e in m.events:
			if e["kind"] == "shot":
				on_target = bool(e["on_target"])
		if m.puck.loose():
			break
	var r := {"res": "miss", "late": m.puck.read_late > 0.0, "on": on_target, "speed": m.puck.vel.length(),
		"t_arr": -1.0, "t_slide": -1.0, "t_move": -1.0, "disp": 0.0, "reflex": false, "part": "", "set": g.set_t >= Goalie.SET_TIME}
	if not m.puck.loose():
		return r
	var g0 := g.pos
	var saved_at := -1
	for i in 300:
		if i > 0:
			m.step(none)
		var t := (i + 1) * Match.DT
		var done := false
		for e in m.events:
			if e["kind"] == "goal":
				r["res"] = "goal"
				done = true
			elif e["kind"] == "save" and saved_at < 0:
				saved_at = i
				r["reflex"] = bool(e["reflex"])
				r["part"] = String(e["part"])
		if float(r["t_arr"]) < 0.0:
			if saved_at >= 0 or done or _ahead(m.puck.pos) <= _ahead(g.pos) + 0.3 or m.puck.shot_by < 0:
				r["t_arr"] = t
			else:
				r["disp"] = maxf(float(r["disp"]), g.pos.distance_to(g0))
				if float(r["t_slide"]) < 0.0 and g.vel.length() > 0.5:
					r["t_slide"] = t
				if float(r["t_move"]) < 0.0 and g.move_t >= 0.0:
					r["t_move"] = t
		if done:
			break
		if saved_at >= 0 and (i - saved_at > 45 or m.phase != Match.Phase.PLAY):
			break
		if m.phase != Match.Phase.PLAY:
			break
	if r["res"] != "goal" and saved_at >= 0:
		r["res"] = "save"
	return r


func _long() -> void:
	var cls := str(args.get("class", "ranger"))
	print("\n=== LONG SHOTS (--part=long): %s shooting, %d aims x 2 angles x %d trials a cell ===" % [cls, AIMS.size(), n])
	print("on target shots only. late: read late (#270). first move: s after the release the goalie first slides (0.5 m/s);")
	print("slid: how far its body got before the puck arrived; limb: s before the puck arrived that a save move started")
	print("(0: none, or a reflex at contact); statue: nothing a viewer could see before the puck was there (slid < 0.15 m and")
	print("no limb out 0.05 s ahead); stat.save: saves made that way\n")
	print(" dist type    m/s   n  flight  goal%  late%  first move  slid m  limb s  statue%  stat.save%  goal% late / on time")
	var lines := ["dist,type,speed,n,flight_s,goal_pct,late_pct,first_move_s,slid_m,limb_lead_s,statue_pct,statue_save_pct,goal_pct_late,goal_pct_on_time"]
	var k := 0
	var by_aim := {}
	var types: Array = TYPES if not args.has("types") else Array(str(args["types"]).split(","))
	var dists: Array = DISTS
	if args.has("dists"):
		dists = []
		for ds in str(args["dists"]).split(","):
			dists.append(float(ds))
	if screen_m > 0.0:
		print(" (every shot through a screen %.1f m in front of the goalie)" % screen_m)
	for type in types:
		for dist in dists:
			var c := {"n": 0, "goal": 0, "late": 0, "statue": 0, "saves": 0, "ssave": 0, "lg": 0, "ln": 0, "og": 0, "on": 0}
			var fl: Array = []
			var first: Array = []
			var slid: Array = []
			var limb: Array = []
			var sp := 0.0
			for ang in [0.0, 30.0]:
				for ai in AIMS.size() - int(args.has("corners")):
					for tr in n:
						k += 1
						var av: Vector2 = AIMS[ai]
						var r := _long_shot(cls, type, dist, ang, av, seed0 * 100003 + k)
						if not bool(r["on"]) or r["res"] == "miss":
							continue
						c["n"] += 1
						sp += float(r["speed"])
						var goal: bool = r["res"] == "goal"
						c["goal"] += int(goal)
						var late: bool = r["late"]
						c["late"] += int(late)
						c["ln" if late else "on"] += 1
						c["lg" if late else "og"] += int(goal)
						var ta: float = r["t_arr"]
						fl.append(ta)
						var ts: float = r["t_slide"]
						first.append(ts if ts >= 0.0 else 9.0)
						slid.append(float(r["disp"]))
						var tm: float = r["t_move"]
						var lead := ta - tm if tm >= 0.0 and tm < ta else 0.0
						limb.append(lead)
						var statue := float(r["disp"]) < 0.15 and lead < 0.05
						c["statue"] += int(statue)
						if not goal:
							c["saves"] += 1
							c["ssave"] += int(statue)
						var key := "%s|%d" % [AIM_NAMES[ai], 0 if dist < 14.0 else (1 if dist < 22.0 else 2)]
						if not by_aim.has(key):
							by_aim[key] = [0, 0]
						by_aim[key][0] += 1
						by_aim[key][1] += int(goal)
			var cn: int = c["n"]
			if cn == 0:
				continue
			var fm := _med(first)
			print(" %4.0f %-7s %4.0f %3d   %4.2f   %s    %s      %s    %5.2f   %5.2f     %s        %s        %s / %s" % [dist, type, sp / cn, cn,
				_med(fl), _pct(c["goal"], cn), _pct(c["late"], cn), ("never" if fm > 8.0 else "%5.2f" % fm), _med(slid), _med(limb),
				_pct(c["statue"], cn), _pct(c["ssave"], c["saves"]), _pct(c["lg"], c["ln"]), _pct(c["og"], c["on"])])
			lines.append("%.0f,%s,%.1f,%d,%.3f,%.1f,%.1f,%.3f,%.3f,%.3f,%.1f,%.1f,%.1f,%.1f" % [dist, type, sp / cn, cn, _med(fl),
				100.0 * c["goal"] / cn, 100.0 * c["late"] / cn, fm, _med(slid), _med(limb), 100.0 * c["statue"] / cn,
				100.0 * c["ssave"] / maxi(c["saves"], 1), 100.0 * c["lg"] / maxi(c["ln"], 1), 100.0 * c["og"] / maxi(c["on"], 1)])
		print("")
	print(" goal % by aim:            8-12 m   16-20 m   25-36 m")
	for an in AIM_NAMES:
		var row := " %-22s" % an
		for b in 3:
			var v: Array = by_aim.get("%s|%d" % [an, b], [0, 0])
			row += "   %s%% of %-4d" % [_pct(v[1], v[0]), v[0]]
		print(row)
	_write("long.csv", lines)

# --- skating across (#356) ---------------------------------------------------------------------------------------------

## What he does in the last moments: name -> [brakes or cuts back for (s), cuts back]. "still" never moves.
const ACROSS := {"still": [0.0, ""], "steady": [0.0, ""], "brake .25": [0.25, "brake"], "brake .35": [0.35, "brake"],
		"cut .25": [0.25, "cut"], "cut .35": [0.35, "cut"], "stop+.25": [0.65, "stand"], "burst .45": [0.45, "burst"]}
const ACROSS_T := 1.5          # s he skates across before the shot
const ACROSS_AIM := 0.3        # s before the shot he turns to the net, the stick drawn back


## One carrier skating across (`way` +1 / -1: +x / -x) at about `speed`, then `how` (ACROSS), then a wrist shot at power 0.8
## at `aim` (x along his way: + the corner he is going to). All by intents: stick, brakes, shoot. His legs alone first, to know
## where to start so that it leaves from near the middle. Returns {goal, off (m the goalie is past the puck's line, his
## way), over (the most it was past it, from the brake on), set, x, v}.
func _across_shot(how: String, dist: float, hand: float, way: float, speed: float, aim: Vector2, seed_value: int) -> Dictionary:
	var jr := RandomNumberGenerator.new()
	jr.seed = seed_value * 7 + 5
	var end_x := jr.randf_range(-0.4, 0.4)
	var v := speed + jr.randf_range(-0.3, 0.3)
	var m := _stage(seed_value)
	var sh := m.skaters[1]
	sh.stick_side = hand
	var n_t := roundi((ACROSS_T + jr.randf_range(0.0, 0.2)) / Match.DT)
	var from := end_x
	var f0 := 0.0 if how == "still" or ACROSS[how][1] == "burst" else way * PI * 0.5
	if how != "still":
		var legs := Skater.new()
		legs.role = sh.role
		legs.has_puck = true
		legs.facing = f0
		var li := Intent.new()
		for i in n_t:
			_across_stick(li, how, (n_t - i) * Match.DT, way, v, legs)
			legs.skate(li, Match.DT, [])
			legs.pos += legs.vel * Match.DT
		from = end_x - legs.pos.x
	sh.pos = Vector3(from, 0.0, GZ - dist - Skater.HAND_Z + jr.randf_range(-0.2, 0.2))   # the puck `dist` out
	sh.facing = f0
	m.give_puck(sh)
	var g := m.goalie(1)
	var its := _none(m)
	var it: Intent = its[sh.id]
	var last: float = ACROSS[how][0]
	var target := Vector3(way * aim.x + jr.randf_range(-0.05, 0.05), aim.y, GZ)
	var over := -INF
	for i in n_t:
		var left := (n_t - i) * Match.DT
		_across_stick(it, how, left, way, v, sh)
		it.windup = 0.5 if left <= ACROSS_AIM else 0.0
		it.target = target if left <= ACROSS_AIM else Vector3.ZERO
		if args.has("noread"):
			m.goalie_read = [{}, {}]
		m.step(its)
		if left <= last + 0.001:
			over = maxf(over, _past_line(m, g) * way)
	var r := {"goal": false, "off": _past_line(m, g) * way, "over": over, "set": g.set_t >= Goalie.SET_TIME, "x": sh.pos.x, "v": sh.vel.x * way}
	it.windup = 0.0
	it.move = Vector3.ZERO
	it.stop = false
	it.target = target
	it.shoot = true
	it.shot_type = Match.WRIST
	it.power = 0.8
	if args.has("noread"):
		m.goalie_read = [{}, {}]
	m.step(its)
	var none := _none(m)
	for i in 60:
		for e in m.events:
			if e["kind"] == "goal":
				r["goal"] = true
		if m.phase != Match.Phase.PLAY:
			break
		if args.has("noread"):
			m.goalie_read = [{}, {}]
		m.step(none)
	return r


## His stick and brakes `left` s before the shot.
func _across_stick(it: Intent, how: String, left: float, way: float, v: float, sh: Skater) -> void:
	it.move = Vector3.ZERO
	it.stop = false
	if how == "still":
		return
	var then: String = ACROSS[how][1]
	if then == "burst":       # stands, then skates across for the last ACROSS[how][0] s
		if left <= float(ACROSS[how][0]) + 0.001:
			it.move = Vector3(way, 0.0, 0.0) if sh.vel.x * way < v else Vector3.ZERO
	elif left > float(ACROSS[how][0]) + 0.001:
		it.move = Vector3(way, 0.0, 0.0) if sh.vel.x * way < v else Vector3.ZERO
	elif then == "cut":
		it.move = Vector3(-way, 0.0, 0.0)
	elif then == "brake" or left > 0.25 + 0.001:    # ("stand": brakes 0.4 s, a stop, and stands the last 0.25 s)
		it.stop = true


## How far (m, +x) the goalie stands past the line from the middle of its net to the puck.
func _past_line(m: Match, g: Skater) -> float:
	var ahead := _ahead(m.puck.pos)
	return g.pos.x - m.puck.pos.x * _ahead(g.pos) / maxf(ahead, 0.1)


func _across() -> void:
	var dists: Array = [5.0, 8.0, 12.0]
	if args.has("dists"):
		dists = []
		for ds in str(args["dists"]).split(","):
			dists.append(float(ds))
	var speed := float(args.get("speed", "6"))
	var cell := n if args.has("n") else 48
	var pool := args.has("pool")
	var aims := [Vector2(1.25, 0.03), Vector2(-1.25, 0.03), Vector2(1.25, 1.25), Vector2(-1.25, 1.25)]
	if args.has("low"):
		aims = aims.slice(0, 2)
	print("\n=== SKATING ACROSS (--part=across): wrist shots, power 0.8, from %.0f m/s across, %d a cell ===" % [speed, cell])
	print("goal % at the corner he is skating to (ahead) and the one he left (back). past: where the goalie stood against the")
	print("puck's line as the shot left, + his way (- trailing him); most: the furthest past it from the brake on\n")
	print(" dist hand  going  then        ahead low  back low  ahead high  back high   past m  most m  set%  his speed")
	var lines := ["dist,hand,going,then,n,ahead_low,back_low,ahead_high,back_high,past_m,most_m,set_pct,speed"]
	var k := 0
	var hows: Array = ACROSS.keys() if not args.has("hows") else Array(str(args["hows"]).split(","))
	for dist in dists:
		for how: String in ACROSS:
			if not how in hows:
				k += 4 * aims.size() * (ceili(cell / 4.0) if pool else cell)     # (the same seeds as a whole run)
				continue
			var all := [[0, 0, 0, 0], 0, 0.0, 0.0, 0, 0.0]      # goals by aim, shots, sums: past, most, set, speed
			for hand in [1.0, -1.0]:
				for way in [1.0, -1.0]:
					var c := [[0, 0, 0, 0], 0, 0.0, 0.0, 0, 0.0]
					for ai in aims.size():
						for tr in ceili(cell / 4.0) if pool else cell:
							k += 1
							var r := _across_shot(how, dist, hand, way, speed, aims[ai], seed0 * 100003 + k)
							for a: Array in [c, all]:
								a[0][ai] += int(r["goal"])
								a[1] += 1
								a[2] += float(r["off"])
								a[3] += float(r["over"]) if float(r["over"]) > -INF else 0.0
								a[4] += int(r["set"])
								a[5] += float(r["v"])
					if not pool:
						# (facing the net, +x is his left)
						_across_row(dist, "R" if hand > 0.0 else "L", "left " if way > 0.0 else "right", how, c, aims.size(), lines)
			if pool:
				_across_row(dist, "both", "both ", how, all, aims.size(), lines)
		print("")
	_write("across.csv", lines)


func _across_row(dist: float, hand: String, going: String, how: String, c: Array, na: int, lines: Array) -> void:
	var per: int = c[1] / na
	var tot := float(c[1])
	print(" %4.0f %-4s  %s  %-10s      %s       %s         %s        %s     %5.2f   %5.2f   %s   %4.1f" % [dist, hand, going, how,
		_pct(c[0][0], per), _pct(c[0][1], per), _pct(c[0][2], per) if na > 2 else "  -", _pct(c[0][3], per) if na > 2 else "  -",
		c[2] / tot, c[3] / tot, _pct(c[4], c[1]), c[5] / tot])
	lines.append("%.0f,%s,%s,%s,%d,%.1f,%.1f,%.1f,%.1f,%.3f,%.3f,%.0f,%.2f" % [dist, hand, going.strip_edges(), how, per, 100.0 * c[0][0] / per,
		100.0 * c[0][1] / per, 100.0 * c[0][2] / per, 100.0 * c[0][3] / per, c[2] / tot, c[3] / tot, 100.0 * c[4] / tot, c[5] / tot])

# --- how fast a shot has to be -----------------------------------------------------------------------------------------

func _speed() -> void:
	var speeds := [34.0, 42.0, 50.0, 58.0, 66.0, 76.0, 90.0]
	var dists := [8.0, 12.0, 16.0, 20.0, 25.0, 30.0]
	print("\n=== HOW FAST MUST A SHOT BE (--part=speed): goal %% at the four corners, a set goalie reading it on time, %d shots a cell ===" % (n * 8))
	print("No late read, no wind-up warning (as a snap), nobody else on the ice. Under each: s of flight.\n")
	var head := " dist  "
	for sp in speeds:
		head += "  %3.0f m/s    " % sp
	print(head)
	var k := 0
	for dist in dists:
		var row := " %4.0f  " % dist
		for sp in speeds:
			var goals := 0
			var tot := 0
			var fl := 0.0
			for ang in [0.0, 30.0]:
				for ai in 4:
					for tr in n:
						k += 1
						var m := _stage(seed0 * 613 + k)
						var jr := RandomNumberGenerator.new()
						jr.seed = k
						var sh := m.skaters[1]
						var a := deg_to_rad(ang)
						sh.pos = Vector3(sin(a) * dist + jr.randf_range(-0.25, 0.25), 0.0, GZ - cos(a) * dist)
						m.give_puck(sh)
						var g := m.goalie(1)
						var goal := Rink.own_goal(1)
						var none := _none(m)
						for i in 90:
							sh.facing = atan2(goal.x - sh.pos.x, goal.z - sh.pos.z)
							m.step(none)
						var av: Vector2 = AIMS[ai]
						m.release(sh, Vector3(av.x, av.y, GZ), sp, true)
						m.puck.read_late = 0.0
						var res := _run_out(m, g, g.pos, 200)
						if bool(res["goal"]) or bool(res["save"]):
							tot += 1
							goals += int(res["goal"])
							fl += dist / sp
			row += "  %s%% (%.2f) " % [_pct(goals, tot), dist / sp]
		print(row)

# --- pucks at the net that are not read as shots ---------------------------------------------------------------------

func _net() -> void:
	print("\n=== PUCKS AT THE NET THAT ARE NOT SHOTS (--part=net), %d trials a cell ===" % (n * 4))
	print(" case                                   dist   goals / n   goalie slid (median m)")
	var k := 0
	for dist in [8.0, 12.0, 20.0, 29.0]:
		for speed in [15.0, 24.0]:
			var goals := 0
			var tot := 0
			var slid: Array = []
			var sgoals := 0
			for tr in n * 4:
				k += 1
				for as_shot in [false, true]:
					var m := _stage(seed0 * 7919 + k)
					var sh := m.skaters[1]
					var side := -1.0 if tr % 2 == 0 else 1.0
					sh.pos = Vector3(side * -2.0, 0.0, GZ - dist)
					m.give_puck(sh)
					var g := m.goalie(1)
					var none := _none(m)
					for i in 90:
						sh.facing = PI * 0.0
						m.step(none)
					var g0 := g.pos
					m.release(sh, Vector3(side * 1.3, 0.0, GZ), speed, as_shot)
					var res := _run_out(m, g, g0, 240)
					if as_shot:
						sgoals += int(res["goal"])
					else:
						goals += int(res["goal"])
						tot += 1
						slid.append(float(res["disp"]))
			print(" A's pass at the far corner, %2.0f m/s        %4.0f   %3d / %-3d    %.2f     (the same puck as a shot: %d / %d)" % [
				speed, dist, goals, tot, _med(slid), sgoals, tot])
	# The Cleric's guided shot, aimed wide of the net: it curves in; the goalie reads the way it will go (#347).
	for dist in [10.0, 16.0, 22.0]:
		for wide in [0.0, 3.0, 6.0]:
			var goals := 0
			var tot := 0
			for tr in n * 4:
				k += 1
				var m := _stage(seed0 * 7919 + k, [["heavy", "cleric", "rogue"], Match.USUAL])
				var sh := m.skaters[1]
				var side := -1.0 if tr % 2 == 0 else 1.0
				sh.pos = Vector3(0.0, 0.0, GZ - dist)
				m.give_puck(sh)
				var g := m.goalie(1)
				var none := _none(m)
				for i in 90:
					sh.facing = 0.0
					m.step(none)
				sh.guide_armed = true
				var its := _none(m)
				var it: Intent = its[sh.id]
				for i in 30:
					it.shoot = true
					it.target = Vector3(side * (1.3 + wide), 0.9, GZ)
					it.power = 1.0
					it.shot_type = Match.WRIST
					m.step(its)
					if m.puck.loose():
						break
				if not m.puck.loose():
					continue
				var res := _run_out(m, g, g.pos, 240)
				goals += int(res["goal"])
				tot += 1
			print(" guided shot aimed %.0f m wide of the post     %4.0f   %3d / %-3d" % [wide, dist, goals, tot])
	# A shot that hits a body standing in front: after the touch it is no longer a shot (Match._body_hits: shot_by = -1).
	for dist in [12.0, 20.0]:
		var goals := 0
		var tot := 0
		var off := 0
		for tr in n * 6:
			k += 1
			var m := _stage(seed0 * 7919 + k)
			var sh := m.skaters[1]
			sh.pos = Vector3(0.0, 0.0, GZ - dist)
			m.give_puck(sh)
			var jr := RandomNumberGenerator.new()
			jr.seed = k
			var body := m.skaters[2]
			body.pos = Vector3(jr.randf_range(-0.9, 0.9), 0.0, GZ - 4.0)
			body.facing = 0.0
			var g := m.goalie(1)
			var none := _none(m)
			for i in 90:
				sh.facing = 0.0
				m.step(none)
			m.release(sh, Vector3(body.pos.x + jr.randf_range(-0.5, 0.5), 0.8, GZ), 34.0, true)
			var res := _run_out(m, g, g.pos, 200)
			if bool(res["body"]):
				off += 1
				goals += int(res["goal"])
			tot += 1
		print(" shot through a teammate 4 m out             %4.0f   %3d / %-3d of the pucks that came off his body (%d shots)" % [dist, goals, off, tot])


## Steps till a goal, a whistle or `ticks`; how far the goalie got from `g0` while the puck was on its way.
func _run_out(m: Match, g: Skater, g0: Vector3, ticks: int) -> Dictionary:
	var none := _none(m)
	var r := {"goal": false, "disp": 0.0, "body": false, "save": false}
	var arrived := false
	for i in ticks:
		for e in m.events:
			if e["kind"] == "goal":
				r["goal"] = true
			elif e["kind"] == "save":
				r["save"] = true
				arrived = true
			elif e["kind"] == "block" and bool(e.get("body", false)):
				r["body"] = true
		if bool(r["goal"]) or m.phase != Match.Phase.PLAY:
			break
		if _ahead(m.puck.pos) <= _ahead(g.pos) + 0.3:
			arrived = true
		if not arrived:
			r["disp"] = maxf(float(r["disp"]), g.pos.distance_to(g0))
		m.step(none)
	for e in m.events:
		if e["kind"] == "goal":
			r["goal"] = true
	return r

# --- the Cleric's guided shot ----------------------------------------------------------------------------------------

func _guided() -> void:
	var aims := [["at the net", 0.0, 0.05], ["70 degrees to the side, up a little", 70.0, 0.2], ["behind her and up", 160.0, 0.35]]
	print("\n=== THE CLERIC'S GUIDED SHOT (--part=guided): the lone goalie, %d shots a cell (half snaps, half wrist shots) ===" % (n * 4))
	print("goals / shots that went in or were stopped; median s in flight; `off`: median m between the goalie's middle and")
	print("where the puck crossed the goal line (or was stopped), across the net\n")
	print(" from    crosshair                              goals      flight   off")
	var k := 0
	for dist in [6.0, 8.0, 12.0, 18.0, 26.0, 36.0]:
		for aim in aims:
			var goals := 0
			var tot := 0
			var fl: Array = []
			var off: Array = []
			for tr in n * 4:
				k += 1
				var m := _stage(seed0 * 9973 + k, [["heavy", "cleric", "rogue"], Match.USUAL])
				var sh := m.skaters[1]
				var side := -1.0 if tr % 2 == 0 else 1.0
				sh.pos = Vector3(side * 0.5, 0.0, GZ - dist)
				m.give_puck(sh)
				var g := m.goalie(1)
				var none := _none(m)
				for i in 90:
					sh.facing = 0.0
					m.step(none)
				sh.guide_armed = true
				var to := Vector3(-sh.pos.x, 0.0, GZ - sh.pos.z).normalized().rotated(Vector3.UP, deg_to_rad(float(aim[1])) * side)
				var target := Vector3(sh.pos.x, 2.4, sh.pos.z) + to * 45.0 + Vector3(0.0, 45.0 * tan(float(aim[2])), 0.0)
				var its := _none(m)
				var it: Intent = its[sh.id]
				# as a person shoots it: the crosshair's ray, LT held 6 ticks (a snap) or 40 (a wrist shot), then let go
				var from := Vector3(sh.pos.x, 2.4, sh.pos.z)
				var hold := 6 if tr % 4 < 2 else 40
				for i in hold + 8:
					it.aim_from = from
					it.aim = (target - from).normalized()
					it.shoot = i < hold
					m.step(its)
					if m.puck.loose():
						break
				if not m.puck.loose() or m.puck.guide_t < 0.0:
					continue
				var done := ""
				for i in 300:
					for e in m.events:
						if e["kind"] == "goal":
							done = "goal"
						elif e["kind"] == "save" and done == "":
							done = "save"
					if done != "" or m.phase != Match.Phase.PLAY:
						fl.append(i * Match.DT)
						off.append(absf(m.puck.pos.x - g.pos.x))
						break
					m.step(none)
				if done == "":
					continue
				tot += 1
				goals += int(done == "goal")
			print(" %4.0f m  %-36s  %3d / %-3d    %5.2f    %4.2f" % [dist, aim[0], goals, tot, _med(fl), _med(off)])


## Goals by distance and by how far off the net the crosshair is (#347).
func _curve() -> void:
	print("\n=== HOW CURVED, HOW FAR (--part=curve): goals / shots in or stopped, %d a cell ===" % (n * 4))
	print(" from      set:     0 deg      45       90      180       sliding:     0 deg      45       90      180")
	var ds: Array = [4.0, 6.0, 8.0, 12.0, 18.0, 25.0, 40.0, 55.0]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dists="):
			ds = Array(a.trim_prefix("--dists=").split(",")).map(func(x): return float(x))
	var r := RandomNumberGenerator.new()
	for dist: float in ds:
		var row := " %4.0f m        " % dist
		for slide in [false, true]:
			for off in 4:
				var goals := 0
				var tot := 0
				for tr in n * 4:
					r.seed = hash([seed0, dist, tr])    # the same shots for every angle, set and sliding
					var res := _curve_shot(dist, [0.0, 45.0, 90.0, 180.0][off], [0.03, 0.1, 0.2, 0.35][off], slide, tr, r)
					tot += int(res != "")
					goals += int(res == "goal")
				row += "%3d / %-3d " % [goals, tot]
			row += "           "
		print(row)


func _curve_shot(dist: float, yaw: float, up: float, slide: bool, tr: int, r: RandomNumberGenerator) -> String:
	var m := _stage(r.randi(), [["heavy", "cleric", "rogue"], Match.USUAL])
	var sh := m.skaters[1]
	var side := -1.0 if tr % 2 == 0 else 1.0
	sh.pos = Vector3(side * r.randf_range(0.0, 2.5), 0.0, GZ - dist)
	m.give_puck(sh)
	var g := m.goalie(1)
	var lead := 45 if tr % 8 < 4 else 0
	var its := _none(m)
	for i in 90:
		sh.guide_armed = i >= 90 - lead
		sh.facing = 0.0
		m.step(its)
	sh.guide_armed = true
	var from := Vector3(sh.pos.x, 2.4, sh.pos.z)
	var way := (Vector3(side * 1.1, 0.0, GZ) - Vector3(from.x, 0.0, from.z)).normalized().rotated(Vector3.UP,
			deg_to_rad(yaw + (r.randf_range(-10.0, 10.0) if yaw > 0.0 else 0.0)) * side)
	var it: Intent = its[sh.id]
	it.aim_from = from
	it.aim = (way + Vector3(0.0, up + (r.randf_range(-0.1, 0.1) if yaw > 0.0 else (0.9 - 2.4) / dist), 0.0)).normalized()
	var hold := 6 if tr % 4 < 2 else 40
	for i in hold + 8:
		it.shoot = i < hold
		if slide and i >= hold - 8:
			g.vel = g.right() * (4.0 if tr % 8 < 2 or tr % 8 > 5 else -4.0)
			g.set_t = 0.0
		m.step(its)
		if m.puck.loose():
			break
	if not m.puck.loose() or m.puck.guide_t < 0.0:
		return ""
	its[sh.id] = Intent.new()
	for i in 360:
		for e in m.events:
			if e["kind"] in ["goal", "save", "cover"]:
				return e["kind"]
		if m.phase != Match.Phase.PLAY:
			break
		m.step(its)
	return ""


# --- stuck -----------------------------------------------------------------------------------------------------------

## Where is the goalie, in words: "home" (in front of its goal line, within 2.6 m of its middle, inside the posts' width
## plus 0.35), "beside" (outside a post, less than 1 m out in front), "behind" (behind its goal line), "out".
func _where(g: Skater) -> String:
	var a := (g.pos.z - Rink.own_goal(g.team).z) * Rink.attack_sign(g.team)
	var x := absf(g.pos.x)
	if a < -0.05:
		return "behind"
	if x > Rink.NET_W * 0.5 + 0.35 and a < 1.0:
		return "beside"
	if Vector3(g.pos.x, 0.0, a).length() > 2.6:
		return "out"
	return "home"


func _stuck() -> void:
	print("\n=== STUCK (--part=stuck): a dead puck on a grid round team 1's net ===")
	print("For 8 s the puck lies there, two teammates standing in the neutral zone to pass to (a: nobody else near; b: a teammate standing 5.5 m away who never comes, as a person")
	print("might not; c: that teammate and an opponent 9 m away, both standing). Then the puck is taken to the far end and the")
	print("goalie gets 10 s to come home. x across, `ahead` m out in front of the goal line (negative: behind it).\n")
	var lines := ["case,x,ahead,went,plays,how,play_events,where_at_8s,home_after_s,where_at_18s,mode_at_18s"]
	var tot := {}
	var maps := {}
	for cs in ["a", "b", "c"]:
		tot[cs] = {"n": 0, "went": 0, "never_home": 0, "spam": 0, "away8": 0, "how": {}}
		var rows: Array = []
		for ah in [-3.0, -2.0, -1.0, -0.5, -0.2, 0.1, 0.5, 1.0, 2.0, 4.0, 7.0, 10.0]:
			var row := ""
			for x in [-11.0, -8.0, -5.5, -3.5, -2.3, 0.0, 2.3, 3.5, 5.5, 8.0, 11.0]:
				if absf(x) < 1.7 and ah < 0.0 and ah > -1.4:
					row += "  ."        # inside the cage
					continue
				var at := Vector3(x, 0.0, GZ - ah)
				if Rink.board_sd(at) > -0.4:
					row += "  ."
					continue
				var r := _stuck_case(cs, at)
				var t: Dictionary = tot[cs]
				t["n"] += 1
				t["went"] += int(r["went"])
				t["never_home"] += int(float(r["home_after"]) < 0.0)
				t["spam"] += int(int(r["plays"]) > 3)
				t["away8"] += int(r["at8"] != "home")
				for h in r["hows"]:
					t["how"][h] = int(t["how"].get(h, 0)) + 1
				var mark := "-"                                  # stayed home
				if float(r["home_after"]) < 0.0:
					mark = "X"                                   # never came home
				elif int(r["plays"]) > 3:
					mark = "S"                                   # stood over the puck, playing it every tick
				elif r["at8"] != "home":
					mark = "o"                                   # still away after 8 s
				elif bool(r["went"]):
					mark = "+"                                   # went, played it, came back
				row += "  " + mark
				lines.append("%s,%.1f,%.1f,%d,%d,%s,%d,%s,%.2f,%s,%d" % [cs, x, ah, int(r["went"]), int(not (r["hows"] as Array).is_empty()),
					"/".join(r["hows"]), int(r["plays"]), r["at8"], float(r["home_after"]), r["at18"], int(r["mode18"])])
				if say:
					print("   %s puck (%5.1f, %4.1f): went %s, %d play events %s, at 8 s %s, home %.1f s after the puck left, at 18 s %s mode %d" % [
						cs, x, ah, r["went"], r["plays"], r["hows"], r["at8"], r["home_after"], r["at18"], r["mode18"]])
			rows.append([ah, row])
		maps[cs] = rows
	for cs in ["a", "b", "c"]:
		var t: Dictionary = tot[cs]
		print(" case %s: %d spots; skated out for %d; played it %s; stood over it playing it every tick at %d; still away at 8 s at %d; NEVER HOME within 10 s of the puck leaving at %d" % [
			cs, t["n"], t["went"], t["how"], t["spam"], t["away8"], t["never_home"]])
		print("   ahead   x: -11  -8 -5.5 -3.5 -2.3  0  2.3 3.5 5.5  8  11     (- stayed, + went and came back, o away at 8 s, S stood over it, X never home, . no spot)")
		for rw in maps[cs]:
			print("   %5.1f      %s" % [float(rw[0]), String(rw[1]).replace("  ", "   ")])
	_write("stuck.csv", lines)


func _stuck_case(cs: String, at: Vector3) -> Dictionary:
	var m := _stage(seed0 * 31 + int(at.x * 10.0) * 97 + int(at.z * 10.0))
	var g := m.goalie(1)
	m.puck.pos = Vector3(at.x, m.puck.rest_y(), at.z)
	m.puck.vel = Vector3.ZERO
	m.puck.last_team = 0
	var up := (Vector3(0.0, 0.0, 0.0) - at).normalized()
	# Two teammates wait in the neutral zone (someone to pass to), standing; none of the standing skaters takes the puck.
	m.skaters[4].pos = Vector3(-8.0, 0.0, GZ - 22.0)
	m.skaters[5].pos = Vector3(8.0, 0.0, GZ - 22.0)
	if cs != "a":
		var mate := m.skaters[3]
		mate.pos = at + up * 5.5
	if cs == "c":
		var opp := m.skaters[0]
		opp.pos = at + up * 9.0
	var none := _none(m)
	var r := {"went": false, "plays": 0, "hows": [], "at8": "", "home_after": -1.0, "at18": "", "mode18": 0}
	for i in 480:
		m.skaters[3].no_pick = 1.0     # the two standing near never take it; the two in the neutral zone catch a pass
		m.skaters[0].no_pick = 1.0
		m.step(none)
		for e in m.events:
			if e["kind"] == "goalie_out":
				r["went"] = true
			elif e["kind"] == "goalie_play":
				r["plays"] += 1
				if not (r["hows"] as Array).has(e["how"]):
					(r["hows"] as Array).append(e["how"])
			elif e["kind"] == "cover":
				if not (r["hows"] as Array).has("cover"):
					(r["hows"] as Array).append("cover")
		if m.phase != Match.Phase.PLAY:
			break
	r["at8"] = _where(g)
	# The puck goes away: on an opponent's stick at the far end, play on.
	m.phase = Match.Phase.PLAY
	if g.has_puck:
		g.has_puck = false
	m.puck.holder = -1
	var far := m.skaters[1]
	far.pos = Vector3(0.0, 0.0, -20.0)
	far.no_pick = 0.0
	m.give_puck(far)
	for i in 600:
		m.step(none)
		if float(r["home_after"]) < 0.0 and _where(g) == "home" and m.goalie_roam[1] == 0:
			r["home_after"] = (i + 1) * Match.DT
	r["at18"] = _where(g)
	r["mode18"] = m.goalie_roam[1]
	return r

# --- dump-ins --------------------------------------------------------------------------------------------------------

const DUMPS := ["rim hard (LT)", "rim soft (A)", "corner hard (LT)", "corner soft (A)", "corner lifted", "at the net, LT hard",
	"at the net, LT soft", "at the net, A", "just wide, LT"]
const CHASES := ["alone", "race", "beaten"]


func _dump() -> void:
	print("\n=== DUMP-INS (--part=dump): from the red line into team 1's end, %d trials a cell ===" % n)
	print("alone: nobody chases; two teammates stand in the neutral zone to pass to (what the goalie does by itself).")
	print("race: six bots; the defenders start between their blue line and the net, off the puck's path, the attackers at the")
	print("red line at speed. beaten: the defenders start behind the attackers. 10 s each.")
	print("out: the goalie skated out for it. plays: what it did there. saves / frozen: pucks it stopped, and whistles.")
	print("round: the puck went all the way round behind the net untouched. first: who had the puck first (G goalie, D a")
	print("defender, A an attacker), median s. stuck: the goalie skating back for 4 s or more, or not home at the end.\n")
	print(" dump                  chase    n   out  pass leave cover  saves frozen  round   first G / D / A   at s   goals  away s  stuck  clear")
	var sums := {}
	var lines := ["dump,chase,n,out,pass,leave,cover_out,saves,frozen,round_behind,first_goalie,first_def,first_att,first_s,goals,away_s,stuck,clear"]
	var k := 0
	for d in DUMPS:
		if not d.begins_with(str(args.get("dumps", ""))):
			continue
		for ch in CHASES:
			var c := {"out": 0, "pass": 0, "leave": 0, "cover": 0, "clear": 0, "wh": 0, "G": 0, "D": 0, "A": 0, "goals": 0, "saves": 0, "round": 0, "stuck": 0}
			var ft: Array = []
			var away := 0.0
			for tr in n:
				k += 1
				var r := _dump_case(d, ch, seed0 * 4409 + k, tr)
				c["out"] += int(r["out"])
				for h in r["hows"]:
					c[h] += 1
				c["wh"] += int(r["whistle"])
				c["saves"] += int(r["save"])
				c["round"] += int(r["round"])
				c["stuck"] += int(r["stuck"])
				if r["first"] != "":
					c[r["first"]] += 1
					ft.append(float(r["first_t"]))
				c["goals"] += int(r["goal"])
				away += float(r["away"])
				if say:
					print("   %s / %s: %s" % [d, ch, r])
			print(" %-21s %-7s %2d   %2d    %2d    %2d    %2d     %2d     %2d     %2d       %2d / %2d / %2d     %5.1f    %2d    %4.1f    %2d     %2d" % [d, ch, n, c["out"],
				c["pass"], c["leave"], c["cover"], c["saves"], c["wh"], c["round"], c["G"], c["D"], c["A"], _med(ft), c["goals"], away / n, c["stuck"], c["clear"]])
			if not sums.has(ch):
				sums[ch] = {"n": 0}
			sums[ch]["n"] += n
			for key in c:
				sums[ch][key] = int(sums[ch].get(key, 0)) + int(c[key])
			lines.append("%s,%s,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%.2f,%d,%.2f,%d,%d" % [d, ch, n, c["out"], c["pass"], c["leave"], c["cover"], c["saves"],
				c["wh"], c["round"], c["G"], c["D"], c["A"], _med(ft), c["goals"], away / n, c["stuck"], c["clear"]])
	for ch in sums:
		var t: Dictionary = sums[ch]
		print(" all %-7s of %d: out %d, pass %d, leave %d, cover %d, clear %d, whistles %d, round %d, first G / D / A %d / %d / %d, goals %d" % [ch,
			t["n"], t["out"], t["pass"], t["leave"], t["cover"], t["clear"], t["wh"], t["round"], t["G"], t["D"], t["A"], t["goals"]])
	_write("dump.csv", lines)


func _dump_case(d: String, ch: String, seed_value: int, tr: int) -> Dictionary:
	var m := _stage(seed_value)
	var side := -1.0 if tr % 2 == 0 else 1.0
	var jr := RandomNumberGenerator.new()
	jr.seed = seed_value
	var sh := m.skaters[1]
	var rim := d.begins_with("rim")
	sh.pos = Vector3(side * (jr.randf_range(9.0, 11.0) if rim else jr.randf_range(3.0, 8.0)), 0.0, jr.randf_range(-1.0, 1.0))
	sh.facing = 0.0
	m.give_puck(sh)
	if ch == "alone":
		m.skaters[4].pos = Vector3(-8.0, 0.0, GZ - 22.0)
		m.skaters[5].pos = Vector3(8.0, 0.0, GZ - 22.0)
	else:
		m.skaters[0].pos = Vector3(-side * 6.0, 0.0, -1.0)
		m.skaters[2].pos = Vector3(side * 1.0, 0.0, -5.0)
		var dz := Rink.BLUE_Z + 4.0 if ch == "race" else -9.0
		m.skaters[3].pos = Vector3(-side * 7.0, 0.0, dz)
		m.skaters[4].pos = Vector3(-side * 1.0, 0.0, dz + 5.0)
		m.skaters[5].pos = Vector3(side * 2.0, 0.0, dz - 6.0)
		for s in m.skaters:
			if not s.is_goalie():
				s.vel = Vector3(0.0, 0.0, 6.0) if s.team == 0 else Vector3.ZERO
				s.facing = 0.0 if s.team == 0 else PI
	var g := m.goalie(1)
	for i in 30:
		m.step(_none(m))
	var p := m.blade_spot(sh)
	var a := deg_to_rad(jr.randf_range(6.0, 14.0))
	var along := p + Vector3(side * sin(a), 0.0, cos(a)) * 10.0      # into the side boards at a shallow angle: it rims
	match d:
		"rim hard (LT)":
			m.release(sh, along, 34.0, true)
		"rim soft (A)":
			m.release(sh, along, Match.PASS_MAX, false)
		"corner hard (LT)":
			m.release(sh, Vector3(side * 9.0, 0.0, Rink.HALF_L), 30.0, true)
		"corner soft (A)":
			m.release(sh, Vector3(side * 9.0, 0.0, Rink.HALF_L), 20.0, false)
		"corner lifted":
			m.release(sh, Vector3(side * 8.0, 2.0, Rink.HALF_L - 1.0), 26.0, true)
		"at the net, LT hard":
			m.release(sh, Vector3(jr.randf_range(-1.0, 1.0), 0.0, GZ), 30.0, true)
		"at the net, LT soft":
			m.release(sh, Vector3(jr.randf_range(-1.0, 1.0), 0.0, GZ), 16.0, true)
		"at the net, A":
			m.release(sh, Vector3(jr.randf_range(-1.0, 1.0), 0.0, GZ), Match.PASS_MAX, false)
		"just wide, LT":
			m.release(sh, Vector3(side * 3.0, 0.0, GZ), 24.0, true)
	var r := {"out": false, "hows": [], "whistle": false, "save": false, "first": "", "first_t": -1.0, "goal": false, "away": 0.0,
		"round": false, "stuck": false}
	var side0 := 0.0
	var touched := false
	var back_t := 0.0
	for i in 600:
		m.step(_none(m) if ch == "alone" else _bots(m))
		var t := (i + 1) * Match.DT
		for e in m.events:
			match String(e["kind"]):
				"goalie_out":
					r["out"] = true
				"goalie_play":
					touched = true
					if not (r["hows"] as Array).has(e["how"]):
						(r["hows"] as Array).append(e["how"])
				"save":
					r["save"] = true
					touched = true
				"whistle":
					r["whistle"] = true
					if r["first"] == "":
						r["first"] = "G"
						r["first_t"] = t
				"goal":
					if int(e["team"]) == 0:
						r["goal"] = true
		if _where(g) != "home":
			r["away"] = float(r["away"]) + Match.DT
		back_t = back_t + Match.DT if m.goalie_roam[1] == 2 else 0.0
		if back_t >= 4.0:
			r["stuck"] = true
		if m.puck.holder >= 0:
			touched = true
			if r["first"] == "":
				var h := m.skaters[m.puck.holder]
				r["first"] = "G" if h.is_goalie() else ("D" if h.team == 1 else "A")
				r["first_t"] = t
		# round behind the net untouched: behind the goal line on one side of the cage, then on the other
		if not touched and _ahead(m.puck.pos) < 0.0 and absf(m.puck.pos.x) > Rink.NET_W * 0.5:
			if side0 == 0.0:
				side0 = signf(m.puck.pos.x)
			elif signf(m.puck.pos.x) != side0:
				r["round"] = true
		if m.phase != Match.Phase.PLAY:
			break
	if m.phase == Match.Phase.PLAY and _where(g) != "home" and m.goalie_roam[1] != 1:
		r["stuck"] = true
	return r

# --- the post --------------------------------------------------------------------------------------------------------

const LOW_AHEAD := [0.1, 0.5, 1.0, 2.0, 3.5]      # m out in front of the goal line
const LOW_X := [2.5, 4.0, 6.0, 9.0]


## Team 0's `who` stands at (x, ahead) with the puck for `ticks`, the goalie settling.
func _low(seed_value: int, x: float, ahead: float, ticks := 90, who := 1, lineup := [Match.USUAL, Match.USUAL]) -> Match:
	var m := _stage(seed_value, lineup)
	var s := m.skaters[who]
	m.give_puck(s)
	for i in ticks:
		s.pos = Vector3(x, 0.0, GZ - ahead)
		s.vel = Vector3.ZERO
		s.facing = atan2(-x, ahead)
		m.step(_none(m))
	return m


## How much of the net the puck at `from` sees past the goalie as it stands: {"all": share of what it could see, "near":
## share of the strip 0.5 m inside the near post}. Straight lines to a grid of spots on the goal line, along the ice to
## 1.4 m up. A puck on or behind the goal line has no straight line in: {} (the table says "behind").
func _open(g: Skater, from: Vector3) -> Dictionary:
	if _ahead(from) <= 0.0:
		return {}
	var side := signf(from.x)
	var seen := 0
	var open := 0
	var nseen := 0
	var nopen := 0
	var pk := Puck.new()
	pk.shot_by = 0
	for ix in 29:
		var x := -1.4 + ix * 0.1
		for y in [0.03, 0.4, 0.8, 1.2, 1.4]:
			var to := Vector3(x, y, GZ)
			var d := to - from
			var hit := false
			var l := d.length()
			var steps := int(l / 0.05)
			for k in steps + 1:
				pk.pos = from + d * (float(k) / steps)
				if not Goalie.covers(g, pk).is_empty():
					hit = true
					break
			seen += 1
			open += int(not hit)
			if x * side > 1.0 - 0.001:
				nseen += 1
				nopen += int(not hit)
	return {"all": 100.0 * open / seen, "near": 100.0 * nopen / nseen}


## Steps `m` with nobody pressing till a goal, a save, a whistle or `ticks`: "goal", "save", "none".
func _ends(m: Match, ticks: int) -> String:
	var res := "none"
	for i in ticks:
		m.step(_none(m))
		for e in m.events:
			if e["kind"] == "goal" and int(e["team"]) == 0:
				return "goal"
			elif e["kind"] in ["save", "cover"]:
				res = "save"
		if m.phase != Match.Phase.PLAY:
			break
	return res


func _post_part() -> void:
	print("\n=== THE POST (--part=post): the puck down low ===")
	print("A carrier stands there 1.5 s. Off: how far outside the post (m, negative: inside it) the goalie's middle is, and m out in")
	print("front of the goal line; net: % of the net the puck sees past it; near: the same for the 0.5 m inside the near post\n")
	print("   ahead    x: " + "".join(LOW_X.map(func(x: float) -> String: return "        %4.1f m           " % x)))
	var k := 0
	for ah in LOW_AHEAD:
		var row := "   %4.1f m   " % ah
		for x in LOW_X:
			var m := _low(seed0 * 71, x, ah)
			var g := m.goalie(1)
			var o := _open(g, m.puck.pos)
			if o.is_empty():
				row += "  %+.2f %.2f puck behind     " % [g.pos.x - Rink.NET_W * 0.5, _ahead(g.pos)]
			else:
				row += "  %+.2f %.2f net %2.0f near %2.0f " % [g.pos.x - Rink.NET_W * 0.5, _ahead(g.pos), o["all"], o["near"]]
		print(row)
	# Walking out: from the corner along the goal line to the front of the net, then a low shot back at the near or the far side
	for sp in [5.0, 8.0]:
		for far in [false, true]:
			var goals := 0
			var tot := n * 8
			for tr in tot:
				k += 1
				var side := -1.0 if tr % 2 == 0 else 1.0
				var jr := RandomNumberGenerator.new()
				jr.seed = seed0 * 331 + k
				var m := _low(seed0 * 331 + k, side * 7.0, 1.2)
				var s := m.skaters[1]
				var to := Vector3(side * jr.randf_range(0.0, 1.5), 0.0, GZ - jr.randf_range(3.0, 4.5))
				for i in 180:
					var d := to - s.pos
					d.y = 0.0
					if d.length() < 0.3:
						break
					s.vel = d.normalized() * sp
					s.facing = atan2(d.x, d.z)
					m.step(_none(m))
				if not s.has_puck:
					continue
				s.facing = atan2(-s.pos.x, GZ - s.pos.z)
				m.release(s, Vector3(side * (-1.3 if far else 1.3), 0.05 if tr % 4 < 2 else 1.2, GZ), 26.0, true)
				goals += int(_ends(m, 60) == "goal")
			print(" walks out at %.0f m/s, shoots at the %s side:    %3d / %d goals" % [sp, "far " if far else "near", goals, tot])
	# Jams: at the post with the puck, pushed at the near corner, low
	for ah in [0.15, 0.4, 0.8]:
		var goals := 0
		var tot := 0
		for tr in n * 8:
			k += 1
			var side := -1.0 if tr % 2 == 0 else 1.0
			var jr := RandomNumberGenerator.new()
			jr.seed = seed0 * 17 + k
			var m := _low(seed0 * 17 + k, side * jr.randf_range(2.3, 3.2), ah, 60)
			m.release(m.skaters[1], Vector3(side * jr.randf_range(0.9, 1.4), jr.randf_range(0.0, 0.3), GZ + 0.1), jr.randf_range(10.0, 20.0), true)
			goals += int(_ends(m, 60) == "goal")
			tot += 1
		print(" jam at the near post from %.2f m in front of the goal line:  %3d / %d goals" % [ah, goals, tot])
	# Sharp-angle shots: the puck 8-25 degrees off the goal line
	for aim in [["near low", 1.35, 0.05], ["near high", 1.35, 1.3], ["far low", -1.3, 0.05], ["far high", -1.3, 1.3]]:
		for sp in [26.0, 36.0]:
			var goals := 0
			var tot := 0
			for tr in n * 8:
				k += 1
				var side := -1.0 if tr % 2 == 0 else 1.0
				var jr := RandomNumberGenerator.new()
				jr.seed = seed0 * 53 + k
				var a := deg_to_rad(jr.randf_range(8.0, 25.0))
				var d := jr.randf_range(4.0, 10.0)
				var m := _low(seed0 * 53 + k, side * (cos(a) * d + 0.5), sin(a) * d)
				m.release(m.skaters[1], Vector3(side * float(aim[1]), float(aim[2]), GZ), sp, true)
				var r := _ends(m, 90)
				goals += int(r == "goal")
				tot += 1
			print(" sharp angle (8-25 degrees), %-9s at %.0f m/s:   %3d / %d goals" % [aim[0], sp, goals, tot])
	# The pass from the corner to the slot and a shot at once (0.12 s)
	for spot in [[7.0, 1.0], [5.0, 2.0], [9.0, 4.0], [3.5, -1.0]]:
		var goals := 0
		var tot := 0
		for tr in n * 12:
			k += 1
			var side := -1.0 if tr % 2 == 0 else 1.0
			var jr := RandomNumberGenerator.new()
			jr.seed = seed0 * 91 + k
			var m := _low(seed0 * 91 + k, side * float(spot[0]), float(spot[1]))
			var mate := m.skaters[0]
			mate.pos = Vector3(-side * jr.randf_range(-0.5, 2.5), 0.0, GZ - jr.randf_range(4.5, 7.5))
			mate.facing = atan2(-mate.pos.x, GZ - mate.pos.z)
			m.release(m.skaters[1], m.blade_spot(mate), 18.0, false, 0)
			for i in 90:
				m.step(_none(m))
				if mate.has_puck:
					break
			if not mate.has_puck:
				continue
			for i in 7:
				m.step(_none(m))
			m.release(mate, Vector3((1.0 if tr % 4 < 2 else -1.0) * 1.3, 0.05 if tr % 8 < 4 else 1.2, GZ), 26.0, true)
			goals += int(_ends(m, 60) == "goal")
			tot += 1
		print(" pass to the slot from (%.1f, %4.1f), shot at once:  %3d / %d goals" % [spot[0], spot[1], goals, tot])
	# The Rogue's wrap-around (#283)
	for u in [-3.0, -0.3, 1.3]:
		var goals := 0
		for tr in n * 20:
			var m := _low(seed0 * 700 + tr, 0.0, -2.2, 0, 2, [["heavy", "ranger", "rogue"], Match.USUAL])
			var r := m.skaters[2]
			var side := 1.0 if tr % 4 < 2 else -1.0
			r.stick_side = 1.0 if tr % 8 < 4 else -1.0
			for i in 30:
				r.pos = Vector3(u * side, 0.0, GZ + 2.2)
				r.vel = Vector3.ZERO
				r.facing = atan2(side, 0.0)
				m.step(_none(m))
			r.vel = Vector3(side * 8.0, 0.0, 0.0)
			for i in 75:
				var its := _none(m)
				(its[2] as Intent).ability = i == 0
				m.step(its)
				if m.phase != Match.Phase.PLAY:
					break
			goals += int(m.phase == Match.Phase.GOAL)
		print(" the Rogue's wrap-around from %+.1f m:   %3d / %d goals" % [u, goals, n * 20])

# --- bot matches -----------------------------------------------------------------------------------------------------

func _games(games: int) -> void:
	print("\n=== BOT MATCHES (--part=games): %d games, seed %d, the usual line-up ===" % [games, seed0])
	var play_t := 0.0
	var where := {"out": 0.0, "beside": 0.0, "behind": 0.0}
	var roam := [0.0, 0.0, 0.0]            # s in mode 0 / 1 / 2
	var back_long := 0                    # spells skating back (mode 2) longer than 4 s
	var back_max := 0.0
	var wide := 0.0                       # s in its stance with its middle outside a post
	var wide_max := 0.0
	var spam := 0                         # goalie_play events that repeat one within 0.5 s
	var outs := 0
	var goals := 0
	var goals_away := {"out": 0, "beside": 0, "behind": 0, "wide": 0, "roam": 0}
	var eps: Array = []
	for gi in games:
		var m := Match.new([Match.USUAL, Match.USUAL], ["realm", "greenskins"], {}, seed0 + gi)
		var ticks := 0
		var back_t := [0.0, 0.0]
		var last_play := [-99.0, -99.0]
		while m.phase != Match.Phase.OVER and ticks < 300 * 60:
			var its: Array = []
			for i in m.skaters.size():
				its.append(Bot.think(m, i))
			m.step(its)
			ticks += 1
			var now := ticks * Match.DT
			for e in m.events:
				if e["kind"] == "goalie_out":
					outs += 1
				elif e["kind"] == "goalie_play":
					var tm: int = m.skaters[int(e["who"])].team
					if now - float(last_play[tm]) < 0.5:
						spam += 1
					last_play[tm] = now
				elif e["kind"] == "goal":
					goals += 1
					var dg := m.goalie(1 - int(e["team"]))
					var w := _where(dg)
					if w != "home":
						goals_away[w] += 1
					if m.goalie_roam[dg.team] != 0:
						goals_away["roam"] += 1
					if dg.state == Skater.State.GOALIE and absf(dg.pos.x) > Rink.NET_W * 0.5:
						goals_away["wide"] += 1
			if m.phase != Match.Phase.PLAY:
				back_t = [0.0, 0.0]
				continue
			play_t += Match.DT
			for t in 2:
				var g := m.goalie(t)
				var w := _where(g)
				if w != "home":
					where[w] += Match.DT
				var mode: int = m.goalie_roam[t]
				roam[mode] += Match.DT
				if mode == 2:
					back_t[t] += Match.DT
					back_max = maxf(back_max, float(back_t[t]))
					if float(back_t[t]) >= 4.0 and float(back_t[t]) - Match.DT < 4.0:
						back_long += 1
						eps.append("game %d t %.1f goalie %d at (%.1f, %.1f ahead), puck at (%.1f, %.1f)" % [gi, now, t, g.pos.x,
							(g.pos.z - Rink.own_goal(t).z) * Rink.attack_sign(t), m.puck.pos.x, m.puck.pos.z])
				else:
					back_t[t] = 0.0
				if mode == 0 and g.state == Skater.State.GOALIE and absf(g.pos.x) > Rink.NET_W * 0.5:
					wide += Match.DT
					wide_max = maxf(wide_max, absf(g.pos.x))
	var gt := play_t * 2.0
	print(" play time %.0f s (two goalies: %.0f goalie-seconds), goals %d" % [play_t, gt, goals])
	print(" away from home: out %.1f s (%.2f%%), beside the net %.1f s (%.2f%%), behind the goal line %.1f s (%.2f%%)" % [
		where["out"], 100.0 * where["out"] / gt, where["beside"], 100.0 * where["beside"] / gt, where["behind"], 100.0 * where["behind"] / gt])
	print(" skating out (mode 1) %.1f s, skating back (mode 2) %.1f s; trips out %d; skating back for 4 s or more: %d times, the longest %.1f s" % [
		roam[1], roam[2], outs, back_long, back_max])
	print(" in its stance with its middle outside a post: %.1f s (%.2f%%), furthest %.2f m from the middle (the post is at %.2f)" % [
		wide, 100.0 * wide / gt, wide_max, Rink.NET_W * 0.5])
	print(" goalie_play events repeated within 0.5 s (standing over a puck it `leaves`): %d" % spam)
	print(" goals against while: out %d, beside %d, behind %d, outside a post in its stance %d, skating out or back %d" % [
		goals_away["out"], goals_away["beside"], goals_away["behind"], goals_away["wide"], goals_away["roam"]])
	for e in eps:
		print("   long skate back: " + e)
