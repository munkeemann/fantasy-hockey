class_name PlayLog
extends RefCounted
## Records what people play, for reading afterwards (python tools/session_report.py sums a session up), as complete as
## Slampipe's play log (#68). One folder per launch of the game: user://sessions/<YYYY-MM-DD_HH-MM-SS>/log.jsonl
## (%APPDATA%/Godot/app_userdata/Frostbreak/sessions on Windows), one JSON object a line, every match of the launch in
## it. Nothing leaves the PC unless the person said yes to sharing match logs (#399, scripts/log_share.gd): then each
## match's lines (the session line first, its args without paths) go to LogShare as the match ends.
##
## When: a match with at least one person in it (a keyboard, a gamepad, a person on another PC). Never in test and tool
## runs (anything after `--`) unless they pass --log (the sessions folder) or --log-dir=PATH (PATH/<time>/log.jsonl);
## a tool can set PlayLog.log_dir instead. Game calls open() as a match starts, tick() after every Match.step and
## close() when the match ends. The rest the log finds itself: the game node (the one whose `m` is the match) for the
## screen on show, practice's drill and the cameras; the devices' sticks through Input; Settings for the settings.
##
## Every line has "kind" (what it is) and "t" (seconds into the match: its ticks / 60; the last match's outside one).
## Positions are [x, y, z] in metres, rounded to 1 cm (x across, z along, y up; team 0 attacks +z); a left stick on
## the ice ("move") is [x, z]; headings ("hd") are degrees like a camera's yaw (0 looks down +z, 90 down +x).
## Version 3 (#86: the pass on A; its `in` edge, the releases' how / why / via for it; no special, no dir_pass). Version
## 2 (#68) and version 1 logs (one match a folder: start, events, p, all, end) are still read by the report.
##   session  first: v, date, git {commit, branch} (a build: its stamp), godot, os, display, window, args, snap (s
##            between snapshots), and the constants of the sim (rink, match, skater with ROLES, puck, goalie, aim, bot)
##            and of controls (the sticks' deadzones)
##   start    a match: v, n, wall, date, practice, drill, factions, length, seed, build, lineup [{id, team, role, look, skin (#361),
##            person (its device; "" a bot), tag (P1 ..), ctrl (keyboard / pad / online / stand-in / bot), hand (+1
##            shoots right, -1 left)}], settings (every Settings value) and text (each as the menus show it), hands
##            ({device: side}), pads [{dev, name}], rules ({icing, offside}: what the match plays by, #107; online the
##            host's); and as in version 1 shot_mode, precise_aim (version 2 also dir_pass)
##   <event>  a sim event (docs/CONTRACTS.md: faceoff, shot, pass, receive, check, steal, save, goal ...; not stride;
##            #167's faceoff draw: draw_go as the puck lands, draw_jump for a tap too soon, draw with who won, its
##            react, the seconds from the landing to the winning tap, and where it was sent (#299): way (keep / back /
##            left / right / forward) and to (the teammate, -1); its pass line carries draw true and has no release line;
##            #107's calls are whistle lines with why "icing" / "offside" and the offending team, and offside_delayed /
##            onside lines; #218's dangles: dangle (who, dangle: toe_drag / across / shield / legs, sold: a fake sold
##            it, from / to: the puck's spot on the blade [across, ahead] in m), dodge (a stick check aimed where a
##            dangled puck was missed it), shield_block, fake_bite (who bit), sold_shot, a steal by "legs"):
##            #348's one-timers: every swing is either a shot line with one_timer true (timing: s off perfect, early below
##            0; window: s either side; timed: the power that gave; d: m the puck was from the blade as LT was let go)
##            or a whiff line (why: early / late / far, t: s off perfect, d); swing_held: LT held past the window, he just took the puck;
##            its fields as the sim wrote them, plus "@p" (every skater's [x, z], by id) and "@k" (the puck)
##   in       a person's input edge, at the tick it acts in. k: shoot (down: true pressed / false let go), sprint,
##            stop and backward (RB / Z: skating backwards without the puck, #216; with it the dangles, #218) (on), pass (A / Space, #86: down true pressed / false let go), check, ability (Y: the class ability,
##            pressed; #62), puck_cam (on), quick_turn, fetch (Back / G, practice's puck back, #85; did: fetch, or ""
##            outside practice). (Version 2's special, A's Dash, went with #86.) All carry puck (had it as the tick
##            began) and state. shoot also: aim {kind, who, point} (what the crosshair was on, Aim.resolve), yaw /
##            pitch (the aim ray, degrees), move (the left stick on the ice as the sim got it), stick ([x, y]: the
##            device's stick after its deadzone, screen space, x right, y down; the keyboard's WASD) and raw (its length
##            before the deadzone); let go: meter (the meter as last shown; -1 none), falling (past full) and held (s
##            since the press). body (LB / E, the body check, #75): did (check; "": nothing, and why (#521): wait (its cooldown), puck, staggered, roots, busy, phase), dir. check (X / right mouse): did (deke / stick: the stick check, #77, where dir
##            points since #294; logs before it also said wait, and rs, the right stick; "": nothing, on its cooldown / draw: won a faceoff's draw / jump: a tap before the puck landed or
##            while locked out, #167), dir. pass: ls (the left stick, as in ls lines), move, stick, raw; pressed: did
##            (charge: a pass charging, with the puck / block: down on one knee to block, without it, #154; logs
##            before it said call, a call for a pass / "": nothing, the shot charging, busy or play stopped); let go:
##            meter (the pass's meter as last shown; -1 none), held.
##            A person in goal (#103): save (a save move asked for: move, the Goalie.MOVE_NAMES name; did: it started,
##            false while one is under way or holding the puck), cover (X / F: did cover, freeze or ""); their LT is the
##            shoot edge (it clears a held puck) and A the pass edge (with a slow loose puck in reach: did "play"); the
##            sim's events save_move, freeze, goalie_play, and the pass event's goalie / clear follow them.
##   release  a person's shot or pass, at its tick (after its event): ev (shot / pass), via (press: shoot let go;
##            pass: A let go, #86; one_timer), meter, power (what the release used), falling, held, move, istick
##            (Intent.stick, when the Shooting drill held the skater still), stick, raw, firm_ago (s since the left
##            stick was last pushed firmly with A held, Match.STICK_FIRM; null never), aim, aim_from, yaw, pitch, on
##            {kind (net / skater / ice / wall / air; none: no aim), who, point}, how ("crosshair": shoot, exactly at
##            the crosshair; "stick": a pass on A the left stick's way; "ahead": a pass on A with the stick centred,
##            straight ahead; "target": a pass with no aim, a bot's through its target), why ("shoot only shoots" for
##            every crosshair release, "no aim" without one; a pass: "stick pushed" / "stick centred", "no aim"), v (the puck after the tick), speed, hd (the puck's heading), stick_hd
##            (the way the pass was sent: Match.pass_way), aim_hd (from the blade to the crosshair's point; the ray's
##            for air), off (degrees between the puck's heading and the one `how` says; null when the puck was stopped or taken in the same tick),
##            taken, to, lifted; ls (the left stick, as in ls lines), facing (the skater's heading as it let go), ls_rel
##            (the stick's way from the skater: 0 straight ahead, +90 its right; null centred) and ls_off (degrees
##            between that way on the ice and the puck's): "pushed X, went Y"; easy (#212: the person's Easy passing
##            setting as the intent carried it) and, for a pass made with it on, easy_pass ({to: the teammate aimed at, -1
##            nobody; why: "nearest the stick's way, led 0.62 s", "nobody within 60 degrees", "out of reach"...; lead s;
##            ang degrees off the stick's way}); how is "easy" when it aimed at someone (stick_hd then the led way);
##            drop (true, only on a drop pass, #298: power 0, to the nearest teammate behind)
##   ls       a person's left stick moved (more than 0.05 since the last ls line): who, ls ([x, y] in Godot's stick axes:
##            x right, y down, up -1), worked back from the intent (Match.left_stick), so a client's on the host too
##   fake     a person's meter ran out (held to the bottom: nothing until let go): who, puck, held
##   act      a skater's state changed: who, s (skate, stop, shoot, check, deke, spin, poke, down, getup, goalie,
##            butterfly, save, celebrate), was, for (s in the old one), puck; dekes and spins side (-1 left, +1 right)
##   p        each person every 0.25 s: id, move, ls, aim, btn (S shoot, A pass (#86), R sprint, B stop, W backwards (#216) held; L body check (#75), X check, Y ability, K puck back (#85)
##            pressed that tick), stick (the device's), cam (puck cam on)
##   snap     every 0.25 s: ph (phase), clk, sc, ot, k {p, v (speed), h (holder)}, r: a row per skater by id [x, z,
##            speed, state, puck (0 / 1), stamina, meter (-1 none), sprinting (0 / 1), winded (0 / 1)]
##   set      a setting changed in a menu mid-session: key ("hand:<device>" for a side), value, was, text
##   drill    practice (the game's ShotDrill, a tick behind it): do shot {n} / pass {n} (the Shooting drill follows a
##            pass too) / result {n, result: goal, save, post, wide, short, kept, pass; secs} / reset {n}; the Goalie
##            drill (#103): result {n (its shots so far), result: goal, save, wide; spot (GoalieDrill.SPOTS), goalie};
##            the Tip-ins, Passing and One-timers drills (#199): rep {mode (SkillDrill.NAMES), n (reps ended), result
##            (SkillDrill.result), why, speed (a pass's m/s), spot}
##   screen   the screen on show changed (seen within a frame): from, to (match, pause, pause settings, over, menu
##            front ...), wall
##   focus    the window lost or got back focus: in, wall.   pad   a gamepad came or went: dev, on, name, wall
##   end      a match ended: n, how (over / left: to the menu or a rematch / quit: the game closed), score, winner (-1
##            a draw), dur (s of match), clock, overtime, real (s it took, pauses in), wall, possession [team 0's s,
##            team 1's] (on a stick in play), held {id: s}, stats (Match.stats), phase; a match: box (#295: one {id, goals,
##            assists, shots, on_goal, kills, blocks, steals, saves, points} per skater and goalie; BoxScore.lines), mvp
##            (its id, -1 none), control (#393, Match.control_lines: play s, short [s team 0 / 1 was a man down or
##            more], out s, by {id: {headless, exploded, down, getup, pinned, rooted, stunned, silenced: s}}); practice: drill {shots, goals,
##            results {result: count}}; the Checking drill (#87; the start line's drill "Checking"): dummies {ids (the
##            boards, lap and centre dummies' skater ids), knockdowns, pins (#76), turns (the lap dummy's)}; the
##            Tip-ins, Passing and One-timers drills (#199): skill_drill {mode, reps, good, saved, wide, missed}
##   fair     online (#548), for a person to look at, never proof. side "host": at a match's end, a line for each person on
##            another PC, their numbers since this game began to host: who, draws {n, mean (s from the landing on their screen
##            to their tap), spread, jumps}, perfect {n (let-goes held FairWatch.SHOT_FROM or longer), in (a gold band),
##            spread}, aim {n (shots at the net), same (through one spot), twitches}, holds {n, cut (didn't fit the lag)},
##            no_aim and far_cameras (ticks put right), rtt, behind (s), flags {what stands out: in words}; or, any time, a PC
##            that was dropped for what it sent (flags {messages}). side "client" (a guest's own log, only when something
##            doesn't add up): match, score, counted (from the goals seen), box_off, flags {what: how often}, first
##            {what: host tick}, date
##   quit     the game closed: how (window closed / exit), wall, date
## "wall": real seconds since the session began. Lines are flushed at least once a second and when a match ends.

const VERSION := 3
const SNAP_EVERY := 15         # ticks (0.25 s): every skater, and each person's controls
const FLUSH_MS := 1000
const SCREENS := ["menu", "lobby", "match", "pause", "over"]   # Game.Mode, in order
const SIM := ["rink", "match", "skater", "puck", "goalie", "aim", "bot"]   # scripts/sim/<name>.gd: constants in session

static var log_dir := ""       # tools: write the sessions here, whatever the command line says
static var _f: FileAccess = null   # this launch's log
static var _dir := ""          # its folder
static var _n := 0             # matches logged so far
static var _ms0 := 0           # msec the session began
static var _last_flush := 0
static var _live: PlayLog = null   # the match being logged
static var _last_t := 0.0      # its time (lines between matches carry the last match's)
static var _settings := {}     # the settings as last logged
static var _hands := {}
static var _game: WeakRef = null   # the game node, for its screens
static var _screen := ""
static var _watch: Node = null
static var _closing := ""      # the game is closing (the match's end says "quit")
static var _share := PackedStringArray()   # #399: the match's lines for LogShare (only while _sharing)
static var _sharing := false
static var _session_up := ""   # the session line as sent (args without paths)

var n := 0                     # this match's number in the session
var _m: Match
var _tick := 0
var _people := {}              # skater id -> device name
var _ended := false
var _ms_start := 0
var _firm := 0.5               # Match.STICK_FIRM (#67), read from Match when it has it
var _was := {}                 # person id -> what last tick ended with (edges): see _seen()
var _state := []               # each skater's state as last logged, and since when
var _state_t := []
var _pre := []                 # each skater's position as the last tick ended (where the next one starts)
var _poss := [0.0, 0.0]
var _held := {}                # skater id -> s on its stick in play
var _drill := {}               # the drill's counts as last seen
var _gdrill_n := 0             # the Goalie drill (#103): its shots ended so far, as last seen
var _sdrill_n := 0             # the Tip-ins, Passing and One-timers drills (#199): reps ended, as last seen
var _results := {}             # drill result -> count


## Whether this run logs: a plain launch does; with user args (tests, tools, --bots ...) only with --log, --log-dir=PATH
## or PlayLog.log_dir set.
static func wanted() -> bool:
	if log_dir != "":
		return true
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a == "--log" or a.begins_with("--log-dir="):
			return true
	return args.is_empty()


## Starts the log of `m` (the session's file opens with the first one), or returns null when this run doesn't log it.
## people: {skater id: device name}.
static func open(m: Match, people: Dictionary, practice := false) -> PlayLog:
	if people.is_empty() or not wanted():
		return null
	if not _open_session():
		return null
	if _live != null and _live._m != null:
		_live.close(_live._m)
	var log := PlayLog.new()
	log._m = m
	log._people = people.duplicate()
	var g := _find_game(m)
	if g != null:
		_game = weakref(g)
	_live = log
	log._start(practice, g)
	return log


## After each m.step(intents): the tick's input edges, events, releases, fakes, states, the drill, samples.
func tick(m: Match, intents: Array) -> void:
	if _f == null or _ended or m != _m:
		return
	_tick += 1
	var t := _t()
	_last_t = t
	var g := _game_node()
	for id in _people:
		_inputs(int(id), intents, t, g)
	var at := []
	if not m.events.is_empty():
		for s in m.skaters:
			at.append([s.pos.x, s.pos.z])
	for e in m.events:
		if e["kind"] == "stride":
			continue
		var row := {"kind": e["kind"], "t": t}
		for k in e:
			if k != "kind":
				row[k] = e[k]
		row["@p"] = at
		row["@k"] = m.puck.pos
		_write(row)
	for e in m.events:
		if (e["kind"] == "shot" and not e.get("ward", false) or (e["kind"] == "pass" and not e.get("draw", false))) and _people.has(int(e["who"])):
			_release(e, intents, t)
	for id in _people:
		var s := m.skaters[int(id)]
		var w := _seen(int(id))
		if s.faked and not bool(w.faked):
			_write({"kind": "fake", "t": t, "who": int(id), "puck": s.has_puck, "held": _since(t, w)})
	for s in m.skaters:
		if s.state != _state[s.id]:
			var d := {"kind": "act", "t": t, "who": s.id, "s": _sname(s.state), "was": _sname(_state[s.id]),
					"for": t - float(_state_t[s.id]), "puck": s.has_puck}
			if s.state == Skater.State.DEKE:
				d["side"] = s.deke_dir
			_write(d)
			_state[s.id] = s.state
			_state_t[s.id] = t
	if m.phase == Match.Phase.PLAY and m.puck.holder >= 0:
		var h := m.skaters[m.puck.holder]
		_poss[h.team] += Match.DT
		_held[h.id] = float(_held.get(h.id, 0.0)) + Match.DT
	_drill_lines(g, t)
	if _tick % SNAP_EVERY == 0:
		_snap(intents, t, g)
	for id in _people:
		_remember(int(id), intents, t, g)
	for s in m.skaters:
		_pre[s.id] = s.pos
	_poll_settings()
	_poll_screen()
	if Time.get_ticks_msec() - _last_flush >= FLUSH_MS:
		_flush()


## The match is over (or left, or the game is closing): the end line.
func close(m: Match) -> void:
	if _ended:
		return
	_ended = true
	if _live == self:
		_live = null
	if _f == null or m == null:
		return
	var how := "over" if m.phase == Match.Phase.OVER else ("quit" if _closing != "" else "left")
	var w := -1
	if m.score[0] != m.score[1]:
		w = 0 if m.score[0] > m.score[1] else 1
	var held := {}
	for id in _held:
		held[str(id)] = _held[id]
	var d := {"kind": "end", "t": _t(), "n": n, "how": how, "score": m.score, "winner": w, "dur": _t(), "clock": m.clock,
			"overtime": m.overtime, "real": (Time.get_ticks_msec() - _ms_start) / 1000.0, "wall": _wall(),
			"possession": _poss, "held": held, "stats": m.stats, "phase": _pname(m.phase)}
	if not bool(m.practice):
		d["box"] = m.box.lines()   # #295: everyone's box score by skater id, with the points and the match's MVP
		d["mvp"] = m.box.mvp(w)
		d["control"] = m.control_lines()   # #393: the loss-of-control budget
		var net: Variant = _prop(_game_node(), "net", null)
		if net is Net:   # #548: a line for each person on another PC, before the end's
			for f: Dictionary in (net as Net).fair_lines():
				f["t"] = _t()
				_write(f)
	if not _drill.is_empty():
		d["drill"] = {"shots": _drill.get("shots", 0), "goals": _drill.get("goals", 0), "results": _results}
	var dm: Variant = _prop(_game_node(), "dummies", null)
	if dm != null:   # the Checking drill (#87): which skaters were the dummies, how often they went down, lap turns
		d["dummies"] = {"ids": dm.ids, "knockdowns": int(dm.knockdowns), "pins": int(dm.pins), "turns": int(dm.turns)}
	var gd: Variant = _prop(_game_node(), "gdrill", null)
	if gd != null:   # the Goalie drill (#103): the shots at the person and how they ended
		d["goalie_drill"] = {"shooter": int(gd.shooter), "shots": int(gd.shots), "saves": int(gd.saves),
				"goals": int(gd.goals), "wide": int(gd.wide)}
	var sd: Variant = _prop(_game_node(), "sdrill", null)
	if sd != null:   # the Tip-ins, Passing and One-timers drills (#199): the reps and how they ended
		d["skill_drill"] = {"mode": String(SkillDrill.NAMES[int(sd.mode)]), "reps": int(sd.ended), "good": int(sd.good),
				"saved": int(sd.saved), "wide": int(sd.wide), "missed": int(sd.missed)}
	_write(d)
	_flush()
	if _sharing:   # #399: this match's lines to the developers (on quit queued now, sent next launch)
		_sharing = false
		LogShare.match_done(_share, {"n": n, "dur": _t(), "practice": bool(m.practice),
				"drill": Settings.text_of("drill") if bool(m.practice) else ""}, _closing != "")
		_share = PackedStringArray()


# --- one match ----------------------------------------------------------------------------------------------------

func _start(practice: bool, g: Node) -> void:
	_n += 1
	n = _n
	_ms_start = Time.get_ticks_msec()
	_sharing = LogShare.on()   # #399: the person said yes, and this build can send
	_share = PackedStringArray([_session_up]) if _sharing else PackedStringArray()
	_firm = float((Match as Script).get_script_constant_map().get("STICK_FIRM", 0.5))
	for s in _m.skaters:
		_state.append(s.state)
		_state_t.append(0.0)
		_pre.append(s.pos)
	var tags: Dictionary = _prop(g, "tags", {})
	var lineup := []
	for s in _m.skaters:
		var dev: String = _people.get(s.id, "")
		lineup.append({"id": s.id, "team": s.team, "role": s.role, "look": s.look, "skin": s.drawn_skin(), "person": dev,
				"tag": String(tags.get(s.id, "")), "ctrl": ctrl_of(dev), "hand": s.stick_side})
	var settings := {}
	var text := {}
	for k in Settings.SPEC:
		settings[k] = Settings.val(k)
		text[k] = Settings.text_of(k)
	_settings = settings.duplicate()
	_hands = Settings.hands.duplicate()
	var pads := []
	for p in Input.get_connected_joypads():
		pads.append({"dev": "pad%d" % p, "name": Input.get_joy_name(p)})
	_write({"kind": "start", "t": 0.0, "v": VERSION, "n": n, "wall": _wall(), "date": _date(), "practice": practice,
			"drill": Settings.text_of("drill") if practice else "", "factions": _m.factions, "length": _m.clock,
			"seed": _m.rng.seed, "build": _build(), "lineup": lineup, "settings": settings, "text": text,
			"hands": Settings.hands, "pads": pads, "shot_mode": Settings.text_of("shot_mode"),
			"precise_aim": Settings.val("precise_aim"), "rules": {"icing": _m.icing, "offside": _m.offside},
			"tournament": _prop(g, "tour_log", {}),   # #306: {} outside one, else the round and the rival's stars
			"easy_pass": bool(Settings.val("easy_pass"))})   # #212: this PC's (online each person's own: release lines)
	var dr: Variant = _prop(g, "drill", null)
	if dr != null:
		_drill = {"shots": int(dr.shots), "goals": int(dr.goals), "arcs": int(dr.arc_id), "resets": int(dr.reset_count),
				"state": int(dr.state), "t": 0.0}
	_flush()


## Why a press of the body check did nothing (#521).
func _no_check(s: Skater, w: Dictionary) -> String:
	if _m.phase != Match.Phase.PLAY:
		return "phase"
	if s.reel > 0.0:
		return "staggered"
	if bool(w.puck):
		return "puck"
	if s.rooted > 0.0:
		return "roots"
	return "busy" if not s.can_act() else "wait"


## A person's input edges this tick (against what last tick ended with).
func _inputs(id: int, intents: Array, t: float, g: Node) -> void:
	var it := _intent(intents, id)
	if it == null:
		return
	var s := _m.skaters[id]
	var w := _seen(id)
	var base := {"puck": bool(w.puck), "state": _sname(int(w.state))}
	var ls: Variant = left_stick(it)
	if ls != null and (ls as Vector2).distance_to(w.ls) > 0.05:
		_write({"kind": "ls", "t": t, "who": id, "ls": ls})
		w.ls = ls   # (the last one logged: small drifts add up to a line)
	if it.shoot != bool(w.shoot):
		var d := {"kind": "in", "t": t, "who": id, "k": "shoot", "down": it.shoot}
		d.merge(base)
		d["aim"] = _aim(s, it, true)
		_add_look(d, it)
		_add_stick(d, id, it)
		d["ls"] = left_stick(it)
		if not it.shoot:
			d["meter"] = float(w.charge)
			d["falling"] = float(w.charge_t) > Match.FILL
			d["held"] = _since(t, w)
		_write(d)
	for k in ["sprint", "stop", "backward"]:
		if bool(it.get(k)) != bool(w[k]):
			var d2 := {"kind": "in", "t": t, "who": id, "k": k, "on": bool(it.get(k))}
			d2.merge(base)
			_write(d2)
	if it.body:   # LB / E, the body check (#75)
		var db := {"kind": "in", "t": t, "who": id, "k": "body", "dir": [it.move.x, it.move.z],
				"did": "check" if s.state == Skater.State.CHECK and s.state != int(w.state) else ""}
		if db["did"] == "":
			db["why"] = _no_check(s, w)
		db.merge(base)
		_write(db)
	if it.check:
		var did := ""
		if s.state != int(w.state):
			did = {Skater.State.DEKE: "deke", Skater.State.STICK: "stick"}.get(s.state, "")
		for e in _m.events:   # #167: a faceoff's tap: it won the draw, or it was a jump (too soon, or still locked)
			if e["kind"] == "draw" and int(e["who"]) == id:
				did = "draw"
			elif e["kind"] == "draw_jump" and int(e["who"]) == id:
				did = "jump"
		var d3 := {"kind": "in", "t": t, "who": id, "k": "check", "did": did, "dir": [it.move.x, it.move.z]}
		if _m.events.any(func(e): return e["kind"] == "poke_none" and int(e["who"]) == id):
			d3["why"] = "fooled"      # (#521: a deke or a fake had him beaten)
		d3.merge(base)
		_write(d3)
	if it.pass_held != bool(w.pass):   # A / Space, the pass (#86)
		var d4 := {"kind": "in", "t": t, "who": id, "k": "pass", "down": it.pass_held, "ls": left_stick(it),
				"move": [it.move.x, it.move.z]}
		d4.merge(base)
		_add_stick(d4, id, it)
		if it.pass_held:
			var knelt := _m.events.any(func(e): return e["kind"] == "kneel" and int(e["who"]) == id)
			d4["did"] = "charge" if s.pass_t >= 0.0 else ("block" if knelt else "")
			if s.is_goalie() and _m.events.any(func(e): return e["kind"] == "goalie_play" and int(e["who"]) == id):
				d4["did"] = "play"   # #103: a slow loose puck onto a person's goalie's stick
		else:
			d4["meter"] = float(w.pass_charge)
			d4["held"] = _since_pass(t, w)
		_write(d4)
	if it.fetch:   # Back / G, practice's puck back (#85): did "fetch" when the puck came to the stick, "" nothing
		var df := {"kind": "in", "t": t, "who": id, "k": "fetch", "did": ""}
		for e in _m.events:
			if e["kind"] == "fetch" and int(e["who"]) == id:
				df["did"] = "fetch"
		df.merge(base)
		_write(df)
	if it.save > 0:   # #103: a person in goal's save move (the right stick's flick, Q / E / Z / C / X)
		var dsv := {"kind": "in", "t": t, "who": id, "k": "save", "move": Goalie.MOVE_NAMES[clampi(it.save, 0, 5)],
				"did": _m.events.any(func(e): return e["kind"] == "save_move" and int(e["who"]) == id)}
		dsv.merge(base)
		_write(dsv)
	if it.cover:   # #103: X / F in goal: drop on a loose puck in reach, or freeze the one held
		var dcv := {"kind": "in", "t": t, "who": id, "k": "cover", "did": ""}
		for e in _m.events:
			if e["kind"] in ["cover", "freeze"] and int(e["who"]) == id:
				dcv["did"] = e["kind"]
		dcv.merge(base)
		_write(dcv)
	if it.ability:   # Y / V, the class ability (#62): did is the state it started ("" nothing: none, or not ready)
		var da := {"kind": "in", "t": t, "who": id, "k": "ability", "did": _sname(s.state) if s.state != int(w.state) else "",
				"dir": [it.move.x, it.move.z]}
		if _m.events.any(func(e): return e["kind"] == "rocket" and int(e["who"]) == id):
			da["did"] = "rocket"   # the Ranger's rocket (ticket 162): a shot, not a state of its own
		da.merge(base)
		_write(da)
	var pc := _cam(g, id)
	if pc != null:
		var on := bool(pc.get("puck_cam"))
		if on != bool(w.cam):
			var d5 := {"kind": "in", "t": t, "who": id, "k": "puck_cam", "on": on}
			d5.merge(base)
			_write(d5)
		var turning := bool(pc.call("turning"))
		if turning and not bool(w.turning):
			var d6 := {"kind": "in", "t": t, "who": id, "k": "quick_turn"}
			d6.merge(base)
			_write(d6)


## A person's shot or pass (event e, this tick): what the person did and saw, and where the puck went.
func _release(e: Dictionary, intents: Array, t: float) -> void:
	var id := int(e["who"])
	var s := _m.skaters[id]
	var it := _intent(intents, id)
	if it == null:
		it = Intent.new()
	var w := _seen(id)
	var is_pass: bool = e["kind"] == "pass"
	var via := "pass" if is_pass else "press"
	if bool(e.get("one_timer", false)) or not bool(w.puck):
		via = "one_timer"   # the puck came and went in the same tick
	# The power, as Match worked it out: the meter on the tick before (let go; A's for a pass), or a one-timer's catch.
	var meter := float(w.pass_charge) if is_pass else float(w.charge)
	var power := maxf(meter, Match.MIN_POWER)
	var caught := via == "one_timer" and float(e.get("timing", 0.0)) <= 0.0   # (a late one, #348, leaves as any let-go does)
	if via == "one_timer":
		power = float(e.get("timed", 0.75))     # #348: the timing's
		meter = power
	# #217: which of the three shots it was (the shot event's type) and the power that type left with
	var shot_type := String(e.get("type", ""))
	if not is_pass and via == "press":
		if shot_type == Match.SLAP:
			power = 1.0
		elif float(w.charge_t) >= 0.0:
			power = float(Match.held_shot(float(w.charge_t))[1])
	power = clampf(power, Match.MIN_POWER, 1.0)
	var on := _aim(s, it, not caught)
	var kind := String(on.kind)
	# The pass's way as Match took it (#70, #86: in the skater's own frame, with the grace after letting go). Match turns
	# it by the skater's facing now; a pass on letting go was made with the facing the tick began with, before the body
	# turned, so turn it back to that one (else up to BODY_TURN / 60, about 7 degrees, off).
	var stick_way := _m.stick_way(s, it)
	var way := Vector3.ZERO
	var how := "crosshair"
	var why := "shoot only shoots" if it.aim != Vector3.ZERO else "no aim"
	if is_pass and it.aim == Vector3.ZERO:   # no aim: Match takes it as a bot's, a pass through its target (#86)
		how = "target"
	elif is_pass:
		way = _m.pass_way(s, it).rotated(Vector3.UP, float(w.facing) - s.facing)
		how = "stick" if stick_way != Vector3.ZERO else "ahead"
		why = "stick pushed" if how == "stick" else "stick centred"
		var ez: Dictionary = e.get("easy", {})
		if not ez.is_empty():   # #212: an easy pass, as Match aimed it (the way it was sent, on the ice)
			why = String(ez.get("why", ""))
			if int(ez.get("to", -1)) >= 0 and e.get("way") is Vector3:
				way = e["way"]
				how = "easy"
	var firm_ago: Variant = (t - float(w.firm_t)) if float(w.firm_t) >= 0.0 else null
	var v := _m.puck.vel
	var flat := Vector2(v.x, v.z)
	var taken := _m.puck.holder >= 0
	var from := _m.puck.pos if caught else _m.puck.pos - v * Match.DT
	var hd: Variant = _hd(flat) if flat.length() > 0.3 and not taken else null
	var stick_hd: Variant = _hd(Vector2(way.x, way.z)) if Vector2(way.x, way.z).length() > 0.001 else null
	var aim_hd: Variant = null
	if kind == "air":
		aim_hd = _hd(Vector2(it.aim.x, it.aim.z))
	elif kind != "none":
		var p: Vector3 = on.point
		aim_hd = _hd(Vector2(p.x - from.x, p.z - from.z))
	var want: Variant = stick_hd if is_pass else aim_hd
	var off: Variant = null
	if hd != null and want != null:
		off = absf(wrapf(float(hd) - float(want), -180.0, 180.0))
	var d := {"kind": "release", "t": t, "who": id, "ev": e["kind"], "via": via, "meter": meter, "power": power,
			"falling": not is_pass and float(w.charge_t) > Match.FILL,
			"held": _since_pass(t, w) if is_pass else _since(t, w), "move": [it.move.x, it.move.z],
			"firm_ago": firm_ago, "aim": it.aim, "aim_from": it.aim_from, "on": on,
			"how": how, "why": why, "v": v, "speed": v.length(), "hd": hd, "stick_hd": stick_hd, "aim_hd": aim_hd,
			"off": off, "taken": taken, "to": e.get("to", -1), "lifted": bool(e.get("lifted", false)),
			"easy": it.easy_pass}
	if not is_pass:
		d["shot"] = shot_type          # #217: snap, wrist, slap, one_timer ("" a tip)
		d["warn"] = float(e.get("warn", 0.0))
		d["hidden"] = bool(e.get("hidden", false))
		d["perfect"] = bool(e.get("perfect", false))   # #329: let go in the meter's gold band
	if e.has("easy"):
		d["easy_pass"] = e["easy"]
	if bool(e.get("drop", false)):   # #298: a drop pass, left where it was
		d["drop"] = true
		d["power"] = 0.0
	var ist: Variant = it.get("stick")
	if ist is Vector3 and ist != Vector3.ZERO:
		d["istick"] = [ist.x, ist.z]
	# The left stick against the skater (#70: up is where it faces, right its right): pushed this way, went that way.
	# Facing as it let go: a release on letting go happens before the tick turns the body; a one-timer's after.
	var facing := float(w.facing) if not caught else s.facing
	var ls: Variant = left_stick(it)
	d["ls"] = ls
	d["facing"] = rad_to_deg(facing)
	d["ls_rel"] = null
	d["ls_off"] = null
	if ls != null and (ls as Vector2).length() > 0.001:
		var lv: Vector2 = ls
		var rel := rad_to_deg(atan2(lv.x, -lv.y))
		d["ls_rel"] = rel
		if hd != null:
			d["ls_off"] = absf(wrapf(float(hd) - (rad_to_deg(facing) - rel), -180.0, 180.0))
	if s.is_goalie():   # #103: a person in goal's pass (A) or clear (LT): the left stick's way, up-ice when centred
		var gw := Goalie.person_way(it, Rink.attack_sign(s.team))
		d["goalie"] = true
		d["via"] = "clear" if bool(e.get("clear", false)) else "pass"
		d["how"] = "stick" if Vector2(it.move.x, it.move.z).length() >= 0.3 else "ahead"
		d["why"] = "goalie"
		d["stick_hd"] = _hd(Vector2(gw.x, gw.z))
		d["off"] = absf(wrapf(float(hd) - float(d.stick_hd), -180.0, 180.0)) if hd != null else null
	_add_look(d, it)
	_add_stick(d, id, it)
	_write(d)


## What last tick ended with for a person (defaults before their first tick).
func _seen(id: int) -> Dictionary:
	if _was.has(id):
		return _was[id]
	var s := _m.skaters[id]
	_was[id] = {"shoot": false, "sprint": false, "stop": false, "backward": false, "puck": s.has_puck, "state": s.state, "charge": s.charge,
			"charge_t": s.charge_t, "faked": s.faked, "pass": false, "pass_charge": s.pass_charge, "pass_t0": -1.0,
			"shoot_t": -1.0, "firm_t": -1.0,
			"cam": false, "turning": false, "ls": Vector2.ZERO, "facing": s.facing}
	return _was[id]


func _remember(id: int, intents: Array, t: float, g: Node) -> void:
	var s := _m.skaters[id]
	var it := _intent(intents, id)
	var w := _seen(id).duplicate()
	if it != null:
		if it.shoot and not bool(w.shoot):
			w.shoot_t = t
		if it.pass_held and not bool(w.pass):
			w.pass_t0 = t
		if it.pass_held and _stick_of(it).length() >= _firm:
			w.firm_t = t
		w.shoot = it.shoot
		w.pass = it.pass_held
		w.sprint = it.sprint
		w.stop = it.stop
		w.backward = it.backward
	w.puck = s.has_puck
	w.state = s.state
	w.charge = s.charge
	w.charge_t = s.charge_t
	w.faked = s.faked
	w.pass_charge = s.pass_charge
	w.facing = s.facing
	var pc := _cam(g, id)
	if pc != null:
		w.cam = bool(pc.get("puck_cam"))
		w.turning = bool(pc.call("turning"))
	_was[id] = w


## The left stick on the ice: Intent.stick where something holds the skater still (practice's Shooting drill), else
## move, as Match.left_stick reads it.
static func _stick_of(it: Intent) -> Vector3:
	var v: Vector3 = it.stick if it.stick != Vector3.ZERO else it.move
	return Vector3(v.x, 0.0, v.z)


## A person's left stick in Godot's stick axes ([x, y]: x right, y down, up -1), worked back from the intent
## (Match.left_stick: `move` is the stick turned by the camera, and the crosshair is the middle of the picture, so the
## aim's flat way is the camera's forward). Works on the host for a client's skater too. null without an aim (bots).
static func left_stick(it: Intent) -> Variant:
	if it == null or Vector2(it.aim.x, it.aim.z).length() < 1e-4:
		return null
	return Match.left_stick(it)


## What the crosshair is on (Aim.resolve, as the sim worked it out): with `pre`, from where everyone stood as the
## tick began (a release on letting go is worked out before anyone moves; a one-timer's after).
func _aim(s: Skater, it: Intent, pre: bool) -> Dictionary:
	if it.aim == Vector3.ZERO:
		return {"kind": "none", "who": -1, "point": null}
	var keep := []
	if pre and _pre.size() == _m.skaters.size():
		for o in _m.skaters:
			keep.append(o.pos)
			o.pos = _pre[o.id]
	var res := Aim.resolve(_m, s, it.aim_from, it.aim)
	for i in keep.size():
		_m.skaters[i].pos = keep[i]   # (put back exactly: the log never changes the match)
	return {"kind": res["kind"], "who": res["who"], "point": res["point"]}


func _add_look(d: Dictionary, it: Intent) -> void:
	if it.aim == Vector3.ZERO:
		return
	var a := it.aim.normalized()
	d["yaw"] = rad_to_deg(atan2(a.x, a.z))
	d["pitch"] = rad_to_deg(asin(clampf(a.y, -1.0, 1.0)))


## The left stick: as the sim got it (move, on the ice) and as the device has it (stick after the deadzone, raw before).
func _add_stick(d: Dictionary, id: int, it: Intent) -> void:
	d["move"] = [it.move.x, it.move.z]
	var dev := String(_people.get(id, ""))
	var raw: Variant = device_stick(dev)
	if raw == null:
		return
	var r: Vector2 = raw
	var shaped := r if dev == "kb1" else Controls.shape(r, Controls.DEADZONE)
	d["stick"] = [shaped.x, shaped.y]
	d["raw"] = r.length()


## A device's left stick this tick, before any deadzone (screen space: x right, y down): a gamepad's axes, the keyboard's
## WASD; null for anything else (online, stand-ins, bots).
static func device_stick(dev: String) -> Variant:
	if dev == "kb1":
		return Controls.skate_keys()   # (whichever keys they are, #550)
	if dev.begins_with("pad"):
		var pad := int(dev.substr(3))
		return Vector2(Input.get_joy_axis(pad, JOY_AXIS_LEFT_X), Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y))
	return null


## Practice's drill (the game's ShotDrill), as it stood after the last tick: new shots and passes, how each ended,
## the resets.
func _drill_lines(g: Node, t: float) -> void:
	var gd: Variant = _prop(g, "gdrill", null)
	if gd != null:   # the Goalie drill (#103): each shot at the person, how it ended
		var ended := int(gd.saves) + int(gd.goals) + int(gd.wide)
		if ended > int(_gdrill_n):
			_write({"kind": "drill", "t": t, "do": "result", "n": int(gd.shots), "result": String(gd.result),
					"spot": int(gd.spot_n), "goalie": true})
		_gdrill_n = ended
	var sd: Variant = _prop(g, "sdrill", null)
	if sd != null:   # the Tip-ins, Passing and One-timers drills (#199): each rep, how it ended
		if int(sd.ended) > int(_sdrill_n):
			_write({"kind": "drill", "t": t, "do": "rep", "mode": String(SkillDrill.NAMES[int(sd.mode)]),
					"n": int(sd.ended), "result": String(sd.result), "why": String(sd.why), "speed": float(sd.speed),
					"spot": int(sd.spot_n)})
		_sdrill_n = int(sd.ended)
	var dr: Variant = _prop(g, "drill", null)
	if dr == null or _drill.is_empty():
		return
	var arcs := int(dr.arc_id)
	var shots := int(dr.shots)
	if arcs > int(_drill.arcs):
		_write({"kind": "drill", "t": t, "do": "shot" if shots > int(_drill.shots) else "pass", "n": arcs})
		_drill.t = t
	var st := int(dr.state)
	if st == ShotDrill.State.OVER and int(_drill.state) != ShotDrill.State.OVER:
		var res := String(dr.result)
		_results[res] = int(_results.get(res, 0)) + 1
		_write({"kind": "drill", "t": t, "do": "result", "n": arcs, "result": res, "secs": t - float(_drill.t)})
	if int(dr.reset_count) > int(_drill.resets):
		_write({"kind": "drill", "t": t, "do": "reset", "n": int(dr.reset_count)})
	_drill.arcs = arcs
	_drill.shots = shots
	_drill.goals = int(dr.goals)
	_drill.state = st
	_drill.resets = int(dr.reset_count)


func _snap(intents: Array, t: float, g: Node) -> void:
	var r := []
	for s in _m.skaters:
		var it := _intent(intents, s.id)
		var spr := it != null and it.sprint and it.move.length() >= 0.2 and not s.sprint_lock \
				and s.state == Skater.State.SKATE
		r.append([s.pos.x, s.pos.z, Vector2(s.vel.x, s.vel.z).length(), _sname(s.state), int(s.has_puck), s.stamina,
				s.charge, int(spr), int(s.sprint_lock)])
	var pk := _m.puck
	_write({"kind": "snap", "t": t, "ph": _pname(_m.phase), "clk": snappedf(_m.clock, 0.1), "sc": _m.score,
			"ot": _m.overtime, "k": {"p": pk.pos, "v": pk.vel.length(), "h": pk.holder}, "r": r})
	for id in _people:
		var it2 := _intent(intents, int(id))
		if it2 == null:
			continue
		var b := ""
		b += "S" if it2.shoot else ""
		b += "A" if it2.pass_held else ""   # the pass (#86), held
		b += "R" if it2.sprint else ""
		b += "B" if it2.stop else ""
		b += "W" if it2.backward else ""  # skating backwards (#216), held
		b += "L" if it2.body else ""      # the body check (#75)
		b += "X" if it2.check else ""
		b += "Y" if it2.ability else ""   # the class ability (#62)
		b += "K" if it2.fetch else ""     # practice's puck back (#85)
		b += "V" if it2.save > 0 else ""  # a save move in goal (#103)
		b += "F" if it2.cover else ""     # cover / freeze in goal (#103)
		var d := {"kind": "p", "t": t, "id": int(id), "move": [it2.move.x, it2.move.z], "ls": left_stick(it2),
				"aim": it2.aim, "btn": b}
		var raw: Variant = device_stick(String(_people[id]))
		if raw != null:
			var rv: Vector2 = raw
			d["stick"] = rv if String(_people[id]) == "kb1" else Controls.shape(rv, Controls.DEADZONE)
		var pc := _cam(g, int(id))
		if pc != null:
			d["cam"] = int(bool(pc.get("puck_cam")))
		_write(d)


func _t() -> float:
	return snappedf(_tick / 60.0, 0.001)


static func _since(t: float, w: Dictionary) -> float:
	return t - float(w.shoot_t) if float(w.shoot_t) >= 0.0 else -1.0


## Seconds A has been held (#86), -1 when not.
static func _since_pass(t: float, w: Dictionary) -> float:
	return t - float(w.pass_t0) if float(w.pass_t0) >= 0.0 else -1.0


static func _intent(intents: Array, id: int) -> Intent:
	if id < 0 or id >= intents.size():
		return null
	return intents[id] as Intent


## The camera of a person's skater on this PC (a PlayerCam), or null.
static func _cam(g: Node, id: int) -> Object:
	var split: Variant = _prop(g, "split", null)
	if split == null:
		return null
	var cams: Variant = (split as Object).get("cams")
	if not (cams is Dictionary):
		return null
	var pc: Variant = (cams as Dictionary).get(id)
	return pc if pc is Object and is_instance_valid(pc) else null


func _game_node() -> Node:
	var g: Variant = _game.get_ref() if _game != null else null
	return g if g is Node and g.get("m") == _m else null


## A property of the game node, or `def` (no game node: a tool stepping the match by hand).
static func _prop(g: Node, key: String, def: Variant) -> Variant:
	if g == null or not is_instance_valid(g):
		return def
	var v: Variant = g.get(key)
	return def if v == null else v


static func _find_game(m: Match) -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	for c in tree.root.get_children():
		if c.get("m") == m:
			return c
	return null


## How a device plays: keyboard, pad, online (another PC's), stand-in (--humans), bot.
static func ctrl_of(dev: String) -> String:
	if dev == "":
		return "bot"
	if dev == "kb1":
		return "keyboard"
	if dev.begins_with("pad"):
		return "pad"
	if dev.begins_with("net"):
		return "online"
	if dev.begins_with("fake"):
		return "stand-in"
	return dev


static func _sname(s: int) -> String:
	var k := Skater.State.keys()
	return String(k[s]).to_lower() if s >= 0 and s < k.size() else str(s)


static func _pname(p: int) -> String:
	var k := Match.Phase.keys()
	return String(k[p]).to_lower() if p >= 0 and p < k.size() else str(p)


## A flat way as a heading in degrees (0 down +z, 90 down +x), like a camera's yaw.
static func _hd(v: Vector2) -> float:
	return rad_to_deg(atan2(v.x, v.y))


# --- the session --------------------------------------------------------------------------------------------------

static func _base() -> String:
	if log_dir != "":
		return log_dir
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--log-dir="):
			return a.substr(10).strip_edges().replace("\\", "/")
	return "user://sessions"


## Opens this launch's log (once): a folder named by the time, and the session line.
static func _open_session() -> bool:
	if _f != null:
		return true
	var base := _base()
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var path := base.path_join(stamp)
	var k := 2
	while DirAccess.dir_exists_absolute(path):
		path = base.path_join("%s_%d" % [stamp, k])
		k += 1
	if DirAccess.make_dir_recursive_absolute(path) != OK:
		push_warning("play log: can't make %s" % path)
		return false
	_f = FileAccess.open(path.path_join("log.jsonl"), FileAccess.WRITE)
	if _f == null:
		push_warning("play log: can't write in %s" % path)
		return false
	_dir = path
	_n = 0
	_ms0 = Time.get_ticks_msec()
	_closing = ""
	_screen = ""
	print("play log: ", ProjectSettings.globalize_path(path.path_join("log.jsonl")))
	var win := Vector2i.ZERO
	if DisplayServer.get_name() != "headless":
		win = DisplayServer.window_get_size()
	var consts := {}
	for name in SIM:
		consts[name] = _constants("res://scripts/sim/%s.gd" % name)
	consts["controls"] = _constants("res://scripts/controls.gd")
	var d := {"kind": "session", "t": 0.0, "v": VERSION, "date": _date(), "git": git_head(), "build": _build(),
			"godot": Engine.get_version_info().string, "os": OS.get_name(), "display": DisplayServer.get_name(),
			"window": win, "args": OS.get_cmdline_user_args(), "snap": SNAP_EVERY / 60.0}
	d.merge(consts)
	_write(d)
	var up := d.duplicate()
	up["args"] = LogShare.safe_args(d["args"])
	_session_up = JSON.stringify(clean(up), "", false)
	_add_watch()
	_flush()
	return true


## The session's folder (tools read the log back from it); "" before the first match.
static func session_dir() -> String:
	return _dir


static func _add_watch() -> void:
	if _watch != null and is_instance_valid(_watch):
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	var w := Watch.new()
	w.name = "PlayLogWatch"
	_watch = w
	tree.root.add_child.call_deferred(w)


## Every frame (Watch): settings changed in a menu, the screen on show, flushing.
static func _frame() -> void:
	if _f == null:
		return
	_poll_settings()
	_poll_screen()
	if Time.get_ticks_msec() - _last_flush >= FLUSH_MS:
		_flush()


static func _poll_settings() -> void:
	if _settings.is_empty():
		return
	for k in Settings.SPEC:
		var v: Variant = Settings.val(k)
		if _settings.has(k) and typeof(_settings[k]) == typeof(v) and _settings[k] == v:
			continue
		_line_now({"kind": "set", "key": k, "value": v, "was": _settings.get(k), "text": Settings.text_of(k)})
		_settings[k] = v
	if Settings.hands != _hands:
		for dev in Settings.hands:
			if float(_hands.get(dev, 0.0)) != float(Settings.hands[dev]):
				_line_now({"kind": "set", "key": "hand:%s" % dev, "value": Settings.hands[dev], "was": _hands.get(dev, 0.0),
						"text": "right" if float(Settings.hands[dev]) > 0.0 else "left"})
		_hands = Settings.hands.duplicate()


static func _poll_screen() -> void:
	var g: Variant = _game.get_ref() if _game != null else null
	if not (g is Node) or not is_instance_valid(g):
		return
	var mode := int(g.get("mode")) if g.get("mode") != null else -1
	var name: String = SCREENS[mode] if mode >= 0 and mode < SCREENS.size() else str(mode)
	var menus: Variant = g.get("menus")
	if menus is Object and (name == "pause" or name == "menu"):
		var sub := String((menus as Object).get("screen"))
		if sub != "" and sub != name:
			name += " " + sub
	if name != _screen:
		if _screen != "":
			_line_now({"kind": "screen", "from": _screen, "to": name})
		_screen = name


## A line now, between ticks (the last match's time on it, and the wall clock).
static func _line_now(d: Dictionary) -> void:
	if _f == null:
		return
	var out := {"kind": d.get("kind", ""), "t": _live._t() if _live != null else _last_t, "wall": _wall()}
	out.merge(d)
	_write(out)


## Something noticed online (#548: a "fair" line), at any time: a guest's PC has no match of its own in its log, so this may be
## what opens it. Nothing in a run that doesn't log.
static func note(d: Dictionary) -> void:
	if not wanted() or not _open_session():
		return
	d["date"] = _date()
	_line_now(d)
	_flush()


## The game is closing (Watch): the match on ends "quit", the quit line, the file shut.
static func _finish(how: String) -> void:
	if _f == null:
		return
	_closing = how
	if _live != null:
		_live.close(_live._m)
	_line_now({"kind": "quit", "how": how, "date": _date()})
	_f.close()
	_f = null


static func _set_closing(how: String) -> void:
	_closing = how


static func _wall() -> float:
	return (Time.get_ticks_msec() - _ms0) / 1000.0


static func _date() -> String:
	return Time.get_datetime_string_from_system().replace("T", " ")


static func _build() -> String:
	if FileAccess.file_exists("res://build_stamp.txt"):
		return FileAccess.get_file_as_string("res://build_stamp.txt").strip_edges()
	return ""


static func _write(d: Dictionary) -> void:
	if _f != null:
		var line := JSON.stringify(clean(d), "", false)
		_f.store_line(line)
		if _sharing and LogShare.own_line(d, _live._people if _live != null else {}):   # (#555: only this PC's people)
			_share.append(line)


static func _flush() -> void:
	if _f != null:
		_f.flush()
	_last_flush = Time.get_ticks_msec()


## Every constant a script declares (numbers, tables, enums), so the log says what the rules were.
static func _constants(path: String) -> Dictionary:
	var s := load(path) as Script
	if s == null:
		return {}
	var out := {}
	var map := s.get_script_constant_map()
	for k in map:
		var v: Variant = map[k]
		if v is Script or v is Resource:
			continue
		out[k] = v
	return out


## Anything for a line, as JSON: vectors as rounded arrays (1 cm), floats to 0.001, non-finite numbers as null.
static func clean(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			return _num(v, 0.001)
		TYPE_VECTOR3:
			return [_num(v.x), _num(v.y), _num(v.z)]
		TYPE_VECTOR2:
			return [_num(v.x), _num(v.y)]
		TYPE_VECTOR2I:
			return [v.x, v.y]
		TYPE_DICTIONARY:
			var o := {}
			for k in v:
				o[str(k)] = clean(v[k])
			return o
		TYPE_ARRAY, TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY, TYPE_PACKED_INT32_ARRAY, \
				TYPE_PACKED_INT64_ARRAY, TYPE_PACKED_STRING_ARRAY, TYPE_PACKED_VECTOR3_ARRAY, TYPE_PACKED_VECTOR2_ARRAY:
			var o := []
			for x in v:
				o.append(clean(x))
			return o
		TYPE_STRING_NAME, TYPE_NODE_PATH, TYPE_COLOR:
			return str(v)
		TYPE_OBJECT:
			return null if v == null else str(v)
	return v


static func _num(x: float, step: float = 0.01) -> Variant:
	if not is_finite(x):
		return null
	return snappedf(x, step)


## The commit the game runs from, read straight from .git (a folder, or in a worktree a file pointing at one); {} in a
## build (its stamp says which) or without git.
static func git_head() -> Dictionary:
	var root := ProjectSettings.globalize_path("res://")
	if root == "" or FileAccess.file_exists("res://build_stamp.txt"):
		return {}
	var git := root.path_join(".git")
	var gitdir := git
	if FileAccess.file_exists(git):
		var txt := FileAccess.get_file_as_string(git).strip_edges()
		if not txt.begins_with("gitdir:"):
			return {}
		gitdir = txt.substr(7).strip_edges()
		if gitdir.is_relative_path():
			gitdir = root.path_join(gitdir).simplify_path()
	elif not DirAccess.dir_exists_absolute(git):
		return {}
	if not FileAccess.file_exists(gitdir.path_join("HEAD")):
		return {}
	var head := FileAccess.get_file_as_string(gitdir.path_join("HEAD")).strip_edges()
	if not head.begins_with("ref:"):
		return {"commit": head}
	var ref := head.substr(4).strip_edges()
	var out := {"branch": ref.trim_prefix("refs/heads/")}
	var common := gitdir
	if FileAccess.file_exists(gitdir.path_join("commondir")):
		var c := FileAccess.get_file_as_string(gitdir.path_join("commondir")).strip_edges()
		common = c if c.is_absolute_path() else gitdir.path_join(c).simplify_path()
	for base in [gitdir, common]:
		if FileAccess.file_exists(base.path_join(ref)):
			out["commit"] = FileAccess.get_file_as_string(base.path_join(ref)).strip_edges()
			return out
	if FileAccess.file_exists(common.path_join("packed-refs")):
		for line in FileAccess.get_file_as_string(common.path_join("packed-refs")).split("\n"):
			if line.ends_with(" " + ref):
				out["commit"] = line.get_slice(" ", 0)
				return out
	return out


## Watches the game between ticks for the session: the screen on show and settings changed in a menu (every frame),
## the window's focus, gamepads coming and going, the game closing.
class Watch extends Node:
	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		Input.joy_connection_changed.connect(_on_joy)

	func _process(_dt: float) -> void:
		PlayLog._frame()

	func _notification(what: int) -> void:
		match what:
			NOTIFICATION_WM_CLOSE_REQUEST:
				PlayLog._set_closing("window closed")
			NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_FOCUS_OUT:
				PlayLog._line_now({"kind": "focus", "in": what == NOTIFICATION_APPLICATION_FOCUS_IN})
			NOTIFICATION_EXIT_TREE:
				PlayLog._finish("exit" if PlayLog._closing == "" else PlayLog._closing)

	func _on_joy(device: int, connected: bool) -> void:
		PlayLog._line_now({"kind": "pad", "dev": "pad%d" % device, "on": connected,
				"name": Input.get_joy_name(device) if connected else ""})
