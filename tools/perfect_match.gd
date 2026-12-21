extends SceneTree
## Two perfect teams play a whole match, and it is kept to watch in the game (#349, the owner: "Give me a way to view a bot match
## between two perfect teams"). Far too slow to play live, so it is played ahead of time, as slow as it needs, and recorded
## (MatchFile). The game's WATCH A MATCH plays it back.
##
##   godot --headless --path . --script res://tools/perfect_match.gd -- --out=FILE [--minutes=3] [--seed=1] [--parts=4]
##   ... -- --check=FILE      is the recording true? (the run leaves FILE.seen.json beside it: what the recorder saw)
##   ... -- --kind=expert --out=FILE    the same with today's Expert bots on both sides (seconds), to hold the numbers against
##   ... -- --numbers=N [--minutes=3]   N Expert matches, only counted
## --lineup=hrg --theirs=hrg (the sides' classes), --horizon=1.4 (s looked ahead), --every=0.25 --off=0.5 (s between looks, with
## and without the puck), --thin=1 (2: half the copies), --stop=S (stop after S seconds of computing; the file is whole).
##
## Each side is tools/zone_play.gd's Crew: three look-ahead players (tools/ceiling_play.gd) who share their plans, with perfect
## eyes and hands. Two things differ here:
##   - they judge by goals for and against and by how the value network likes what is left (the judge "net"), in the whole
##     rink, not by the attacking zone;
##   - in a crew's copies of the match the OTHER side plays on as Expert bots: it doesn't know what the other crew is up to. So
##     each side is a little surprised by the other, as people are, and neither is as strong as two sides that could read each
##     other would be.
## The AI goalies are the game's own. Nobody has a person's limits.
##
## --parts: the work is shared by that many processes that all play the very same match side by side (the same dice), each trying
## out its own share of every choice's copies and telling the others what they were worth (a socket on this PC only). So the
## split changes nothing in the match. If one of them ever saw another match than the rest, the run stops and says so.

const Zone := preload("res://tools/zone_play.gd")
const Ceil := preload("res://tools/ceiling_play.gd")
const SAVE_EVERY := 60.0       # s between saves
const OT_MAX := 600.0

var args := {}
var pool := Pool.new()


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("check"):
		check(str(args["check"]))
	elif args.has("numbers"):
		var all: Array = []
		for n in int(args["numbers"]):
			args["seed"] = str(1000 + n)
			all.append(play("expert", ""))
		table(all)
	elif args.has("out"):
		if not pool.open(args):
			print("the %s parts never found each other" % args.get("parts", "4"))
		else:
			var r := play(str(args.get("kind", "perfect")), str(args["out"]) if pool.part == 0 else "")
			if pool.part == 0:
				table([r])
		pool.close()
	else:
		print("needs --out=FILE, --check=FILE or --numbers=N")
	quit()


# --- the match --------------------------------------------------------------------------------------------------------

func play(kind: String, out: String) -> Dictionary:
	var sd := int(args.get("seed", "1"))
	var m := Match.new([lineup(str(args.get("lineup", "hrg"))), lineup(str(args.get("theirs", "hrg")))], ["realm", "greenskins"], {},
			hash([sd, "perfect match"]))
	m.clock = float(args.get("minutes", "3")) * 60.0
	var crews: Array = []
	if kind == "perfect":
		var brain := Ceil.Brain.new("res://tools/ceiling_play.bin")
		for t in 2:
			crews.append(Crew.new(m, t, brain, hash([sd, t]), args, pool))
	var file: MatchFile = null
	var seen: Array = []
	if out != "":
		file = MatchFile.new()
		file.begin(m, {"title": "Perfect team v perfect team" if kind == "perfect" else "Expert bots v Expert bots",
				"sides": [kind, kind], "made_by": "tools/perfect_match.gd", "seed": sd})
	var count := Count.new(m)
	var t0 := Time.get_ticks_msec()
	var saved := t0
	var said := t0
	var n := 0
	var ot := 0.0
	var after := 0
	var whole := true
	while true:
		var its: Array = [null, null, null, null, null, null, null, null]
		if crews.is_empty():
			for i in 6:
				its[i] = Bot.think(m, i)
		else:
			for c: Crew in crews:
				c.think()
			for c: Crew in crews:
				c.act(its)
		m.step(its)
		n += 1
		for e in m.events:
			if String(e["kind"]) == "goal":         # as Game does: the pause leaves room for the goal's replay
				m.goal_hold = HatShower.hold(int(e.get("n", 0)), Replay.cheer_of(m))
		count.tick()
		if file:
			file.add(m)
			seen.append(_seen(m))
		ot += Match.DT if m.overtime and m.phase == Match.Phase.PLAY else 0.0
		if m.phase == Match.Phase.OVER:
			after += 1
			if after >= 30:
				break
		elif ot >= OT_MAX:
			whole = false
			break
		if not pool.same(m, float(args.get("stop", "0"))):
			whole = false
			break
		var now := Time.get_ticks_msec()
		if file and kind == "perfect":
			if now - said > 10000:
				said = now
				print("%5.0f s of computing: clock %5.1f%s, score %d-%d, %s, %d ticks, %d copies" % [(now - t0) / 1000.0, m.clock,
						" overtime" if m.overtime else "", m.score[0], m.score[1], Match.Phase.keys()[m.phase], n, pool.tries])
			if now - saved > SAVE_EVERY * 1000.0:
				saved = now
				_write(file, seen, out, false)
	if file:
		_write(file, seen, out, whole)
		print("KEPT %s: %.1f s of play, %d-%d, %s, %d bytes, %.0f s of computing" % [out.get_file(), n / 60.0, m.score[0], m.score[1],
				"whole" if whole else "stopped early", FileAccess.get_file_as_bytes(out).size(), (Time.get_ticks_msec() - t0) / 1000.0])
	var r := count.result()
	r["cpu"] = (Time.get_ticks_msec() - t0) / 1000.0
	var picks := {}
	for c: Crew in crews:
		for k in c.picks():
			picks[k] = int(picks.get(k, 0)) + int(c.picks()[k][0])
	if not picks.is_empty() and pool.part == 0:
		print("CHOSE %s" % JSON.stringify(picks))
	return r


func _write(file: MatchFile, seen: Array, out: String, done: bool) -> void:
	var err := file.save(out, done)
	if err != OK:
		print("can't write %s: %s" % [out, error_string(err)])
	var f := FileAccess.open(out + ".seen.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(seen))
	f.close()


func lineup(code: String) -> Array:
	var l: Array = []
	for ch in code:
		l.append(Ceil.CODES[ch])
	return l


# --- is it true? -------------------------------------------------------------------------------------------------------

## What the check compares, written down by the recorder apart from the recording: the puck, the skaters, the score, the clock,
## who has the puck, and the events' kinds.
static func _seen(m: Match) -> Array:
	var p: Array = [m.puck.pos.x, m.puck.pos.y, m.puck.pos.z]
	for s in m.skaters:
		p.append_array([s.pos.x, s.pos.z, s.facing])
	for i in p.size():
		p[i] = snappedf(p[i], 0.0001)
	var kinds: Array = []
	for e in m.events:
		kinds.append(String(e["kind"]))
	var st: Array = []
	for s in m.skaters:
		st.append(s.state)
	return [p, m.score[0], m.score[1], snappedf(m.clock, 0.001), int(m.phase), m.puck.holder, st, kinds]


## Plays the file back as the game does and holds every tick against what the recorder saw.
func check(path: String) -> void:
	var f := MatchFile.new()
	var why := f.open(path)
	if why != "":
		print("CHECK failed: %s" % why)
		return
	var js: Variant = JSON.parse_string(FileAccess.get_file_as_string(path + ".seen.json"))
	var seen: Array = js if js is Array else []
	var m := f.mirror()
	var off := 0.0
	var wrong := 0
	var events := 0
	var t0 := Time.get_ticks_usec()
	for t in f.ticks:
		var evs: Variant = f.show(m, t)
		if evs == null or t >= seen.size():
			wrong += 1
			continue
		m.events.clear()
		for e in evs:
			m.events.append(e)
		events += m.events.size()
		var now := _seen(m)
		for i in now[0].size():
			off = maxf(off, absf(float(now[0][i]) - float(seen[t][0][i])))
		for k in [1, 2, 4, 5, 6, 7]:
			if str(now[k]).replace(".0", "") != str(seen[t][k]).replace(".0", ""):
				wrong += 1
				if wrong < 5:
					print("tick %d: %s, the recorder saw %s" % [t, now[k], seen[t][k]])
		if absf(float(now[3]) - float(seen[t][3])) > 0.002:
			wrong += 1
	print("CHECK %d ticks, %d events, score %d-%d: %d differ, positions within %.2f mm, %.3f ms a tick to show" % [f.ticks, events, m.score[0],
			m.score[1], wrong, off * 1000.0, (Time.get_ticks_usec() - t0) / 1000.0 / f.ticks])


# --- a crew in a whole match ---------------------------------------------------------------------------------------------

class Crew extends Zone.Crew:
	func _init(mm: Match, team: int, value: Ceil.Brain, n: int, o: Dictionary, pl: Pool) -> void:
		super(mm, team, value, false, n, o)
		heads.clear()
		for p: Zone.Hand in hands:
			var h := Head.new(m, p, value, {"seed": n, "off_puck": true})
			h.crew = self
			h.pool = pl
			h.ahead = roundi(float(o.get("horizon", "1.4")) * 60.0)
			h.judge = "net"
			h.thin = int(o.get("thin", "1"))
			h.every_on = roundi(float(o.get("every", "0.25")) * 60.0)
			h.every_off = roundi(float(o.get("off", "0.5")) * 60.0)
			h.next_at = p.id * 5
			heads.append(h)

	## The carrier makes up his mind first, then the others.
	func think() -> void:
		for first in [true, false]:
			for h: Head in heads:
				if h.p.s.has_puck == first:
					h.tick()

	func act(its: Array) -> void:
		for i in ids:
			if m.bot_minds.has(i):                # (what he does as the bot would, he does at once)
				m.bot_minds[i]["has"] = m.puck.holder
				m.bot_minds[i]["t"] = 0.0
			its[i] = hand(i).tick()


class Head extends Zone.Head:
	var pool: Pool
	var thin := 1

	## Ceil.Search.tick's, but a round's copies are shared out (Pool), and the rounds come out even for four.
	func tick() -> void:
		tick_n += 1
		if m.phase != Match.Phase.PLAY or not p.s.can_act() or p.macro != "":
			return
		var has := p.s.has_puck
		if has != was:
			next_at = mini(next_at, tick_n)
		was = has
		if tick_n < next_at:
			return
		next_at = tick_n + (every_on if has else every_off)
		p.look()
		var cs := _cand()
		if cs.size() < 2:
			return
		var by := func(a: Dictionary, b: Dictionary) -> bool: return _mean(a["r"]) > _mean(b["r"])
		var jobs: Array = cs.duplicate()
		for k in (1 + posmod(-cs.size() - 1, 4) if thin < 2 else 0):
			jobs.append(cs[0])                    # (the bot's own choice again: it starts with the better known mean)
		_round(jobs)
		for r in ([[6, 2], [4, 2]] if has else [[4, 2], [2, 2]]):
			cs.sort_custom(by)
			jobs = []
			for k in maxi(int(r[1]) / thin, 1):
				jobs.append_array(cs.slice(0, r[0]))
			_round(jobs)
		cs = cs.slice(0, 4 if has else 2)
		cs.sort_custom(by)
		var nm: String = cs[0]["nm"]
		if not picks.has(nm):
			picks[nm] = [0, 0.0, 0.0]
		picks[nm][0] += 1
		p.bot_it = null
		_do(cs[0])

	## Tries each of `jobs` once, its own dice each: this process every `parts`th of them, the rest from the others.
	func _round(jobs: Array) -> void:
		var base := rng.randi()
		var got := PackedFloat64Array()
		got.resize(jobs.size())
		for k in jobs.size():
			if k % pool.parts == pool.part:
				rng.seed = hash([base, k])
				got[k] = _try(jobs[k])
		rng.seed = hash([base, "next"])
		pool.share(got)
		for k in jobs.size():
			jobs[k]["r"].append(got[k])


# --- the processes -----------------------------------------------------------------------------------------------------

class Pool:
	var parts := 1
	var part := 0
	var tries := 0
	var bad := false
	var _server: TCPServer
	var _peers: Array = []           # part 0: the others, in order; another: part 0
	var _t0 := 0

	func open(args: Dictionary) -> bool:
		_t0 = Time.get_ticks_msec()
		parts = clampi(int(args.get("parts", "4")), 1, 4) if str(args.get("kind", "perfect")) == "perfect" else 1
		if args.has("part"):
			part = int(args["part"])
			var s := StreamPeerTCP.new()
			s.connect_to_host("127.0.0.1", int(args["port"]))
			if not _until(func() -> bool:
					s.poll()
					return s.get_status() == StreamPeerTCP.STATUS_CONNECTED, 30000):
				return false
			s.set_no_delay(true)
			s.put_32(part)
			_peers = [s]
			return true
		if parts == 1:
			return true
		_server = TCPServer.new()
		if _server.listen(0, "127.0.0.1") != OK:
			return false
		for k in range(1, parts):
			var a := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tools/perfect_match.gd", "--"])
			for q in args:
				a.append("--%s=%s" % [q, args[q]])
			a.append_array(["--parts=%d" % parts, "--part=%d" % k, "--port=%d" % _server.get_local_port()])
			if OS.get_name() == "Windows":         # (quietly behind whatever else the PC is doing)
				OS.create_process("cmd.exe", PackedStringArray(["/c", "start", "", "/b", "/belownormal", OS.get_executable_path()]) + a)
			else:
				OS.create_process("nice", PackedStringArray(["-n", "10", OS.get_executable_path()]) + a)
		_peers.resize(parts - 1)
		for k in parts - 1:
			if not _until(func() -> bool: return _server.is_connection_available(), 60000):
				return false
			var s := _server.take_connection()
			s.set_no_delay(true)
			if not _until(func() -> bool:
					s.poll()
					return s.get_available_bytes() >= 4, 10000):
				return false
			var who := s.get_32()
			if who < 1 or who >= parts or _peers[who - 1] != null:
				return false
			_peers[who - 1] = s
		return true

	func close() -> void:
		for s in _peers:
			if s != null:
				s.poll()
				s.disconnect_from_host()

	func _until(f: Callable, ms: int) -> bool:
		var t := Time.get_ticks_msec()
		var n := 0
		while not f.call():
			n += 1
			if n > 200:
				OS.delay_usec(200)
			if Time.get_ticks_msec() - t > ms:
				return false
		return true

	func _read(s: StreamPeerTCP, n: int) -> PackedByteArray:
		var ok := _until(func() -> bool:
			s.poll()
			return s.get_available_bytes() >= n or s.get_status() != StreamPeerTCP.STATUS_CONNECTED, 120000)
		if not ok or s.get_available_bytes() < n:
			bad = true
			return PackedByteArray()
		return s.get_data(n)[1]

	## Every process ends up with every result: each one's own go to part 0, all of them back.
	func share(got: PackedFloat64Array) -> void:
		tries += got.size()
		if parts == 1 or bad:
			return
		var size := got.size() * 8
		if part > 0:
			_peers[0].put_data(got.to_byte_array())
			var all := _read(_peers[0], size).to_float64_array()
			if not bad:
				for k in got.size():
					got[k] = all[k]
			return
		for i in _peers.size():
			var his := _read(_peers[i], size).to_float64_array()
			if bad:
				return
			for k in got.size():
				if k % parts == i + 1:
					got[k] = his[k]
		for s in _peers:
			s.put_data(got.to_byte_array())

	## After a tick: is everybody still in the same match? (Once a second; and part 0 says when time is up.) False: stop.
	func same(m: Match, stop: float) -> bool:
		if bad:
			print("part %d lost the others" % part)
			return false
		if roundi(m._time * 60.0) % 60 != 0:
			return true
		var late := stop > 0.0 and Time.get_ticks_msec() - _t0 > stop * 1000.0
		if parts == 1:
			return not late
		var mine := hash([m.puck.pos, m.skaters[0].pos, m.skaters[5].vel, m.rng.state, m.clock])
		if part > 0:
			_peers[0].put_64(mine)
			var said := _read(_peers[0], 1)
			return not bad and said[0] == 1
		var ok := not late
		for s in _peers:
			var b := _read(s, 8)
			if bad or b.decode_s64(0) != mine:
				print("the parts no longer play the same match: stopped")
				ok = false
		for s in _peers:
			s.put_u8(1 if ok else 0)
		return ok


# --- the numbers -------------------------------------------------------------------------------------------------------

## What the match had in it, both sides together and apart.
class Count:
	var m: Match
	var c := {}
	var play := 0.0
	var poss := [0.0, 0.0]
	var third := [0.0, 0.0, 0.0]
	var skating := 0.0             # m/s, summed over ticks and skaters
	var n := 0
	var sent := -1
	var ready := {}                # who took a pass -> when

	func _init(mm: Match) -> void:
		m = mm
		for k in ["goals", "shots", "saves", "one-timers", "one-timer goals", "passes", "passes that got there", "passes lost", "checks", "stick checks", "steals",
				"blocks", "dangles", "faceoffs won"]:
			c[k] = [0, 0]

	func inc(k: String, t: int) -> void:
		c[k][t] += 1

	var _one := [false, false]

	func tick() -> void:
		if m.phase == Match.Phase.PLAY:
			play += Match.DT
			n += 1
			var h := m.puck.holder
			if h >= 0:
				poss[m.skaters[h].team] += Match.DT
			third[0 if m.puck.pos.z < -Rink.BLUE_Z else (2 if m.puck.pos.z > Rink.BLUE_Z else 1)] += Match.DT
			for i in 6:
				skating += m.skaters[i].vel.length() / 6.0
			if sent >= 0 and h >= 0 and h != sent:
				inc("passes that got there" if m.skaters[h].team == m.skaters[sent].team else "passes lost", m.skaters[sent].team)
				sent = -1
		else:
			sent = -1
		for e in m.events:
			var who := int(e.get("who", -1))
			var t := m.skaters[who].team if who >= 0 else -1
			match String(e["kind"]):
				"goal":
					inc("goals", int(e["team"]))
					if _one[int(e["team"])]:
						inc("one-timer goals", int(e["team"]))
				"shot":
					inc("shots", t)
					_one[t] = bool(e.get("one_timer", false))
					if _one[t]:
						inc("one-timers", t)
					sent = -1
				"save":
					inc("saves", t)
				"pass":
					if not e.get("draw", false) and who < 6:
						inc("passes", t)
						sent = who
				"check":
					inc("checks", t)
				"stick_hit":
					inc("stick checks", t)
				"steal":
					inc("steals", t)
				"block":
					inc("blocks", t)
				"dangle":
					inc("dangles", t)
				"draw":
					if who >= 0:
						inc("faceoffs won", t)

	func result() -> Dictionary:
		return {"c": c, "play": play, "poss": poss, "third": third, "speed": skating / maxf(n, 1), "score": m.score.duplicate(), "ot": m.overtime}


func table(all: Array) -> void:
	var play := 0.0
	for r in all:
		play += r["play"]
	print("NUMBERS of %d match%s, %.0f s of play, scores %s" % [all.size(), "" if all.size() == 1 else "es", play,
			", ".join(all.map(func(r): return "%d-%d%s" % [r["score"][0], r["score"][1], " ot" if r["ot"] else ""]))])
	for k in all[0]["c"]:
		var a := 0
		var b := 0
		for r in all:
			a += r["c"][k][0]
			b += r["c"][k][1]
		print("  %-22s %4d and %4d   %5.1f each side in 3 minutes" % [k, a, b, (a + b) / 2.0 * 180.0 / maxf(play, 1.0)])
	var q := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	for r in all:
		for i in 2:
			q[i] += r["poss"][i]
		for i in 3:
			q[2 + i] += r["third"][i]
		q[5] += r["speed"] * r["play"]
	print("  has the puck: %.0f%% and %.0f%% of the time, nobody %.0f%%; it is at team 0's end %.0f%%, the middle %.0f%%, team 1's end %.0f%%; skating %.1f m/s" % [
			100.0 * q[0] / play, 100.0 * q[1] / play, 100.0 * (play - q[0] - q[1]) / play, 100.0 * q[2] / play, 100.0 * q[3] / play,
			100.0 * q[4] / play, q[5] / play])
