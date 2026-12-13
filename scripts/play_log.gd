class_name PlayLog
extends RefCounted
## A record of a match people play, for reading afterwards (tools/session_report.py): every sim event, each person's
## skater and controls four times a second, everyone once a second. One JSON object a line in
## user://sessions/<date_time>/log.jsonl. Only matches with at least one person, and never in test runs (user args),
## unless --log is given.

const EVERY_PERSON := 15       # ticks (0.25 s)
const EVERY_ALL := 60          # ticks (1 s)

var _f: FileAccess
var _tick := 0
var _people := {}              # skater id -> device name


## Starts a log for `m`, or returns null when this run shouldn't write one. people: {skater id: device name}.
static func open(m: Match, people: Dictionary, practice := false) -> PlayLog:
	if people.is_empty():
		return null
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and not "--log" in args:
		return null
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var dir := "user://sessions/%s" % stamp
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir + "/log.jsonl", FileAccess.WRITE)
	if f == null:
		return null
	var log := PlayLog.new()
	log._f = f
	log._people = people.duplicate()
	var lineup := []
	for s in m.skaters:
		lineup.append({"id": s.id, "team": s.team, "role": s.role, "look": s.look, "person": people.get(s.id, "")})
	var build := ""
	if FileAccess.file_exists("res://build_stamp.txt"):
		build = FileAccess.get_file_as_string("res://build_stamp.txt").strip_edges()
	log._line({"kind": "start", "lineup": lineup, "factions": m.factions, "practice": practice, "build": build,
		"length": m.clock, "shot_mode": Settings.text_of("shot_mode"), "precise_aim": Settings.val("precise_aim"),
		"dir_pass": Settings.text_of("dir_pass"), "drill": Settings.text_of("drill") if practice else ""})
	return log


## After each m.step(intents).
func tick(m: Match, intents: Array) -> void:
	if _f == null:
		return
	_tick += 1
	var t := _tick / 60.0
	for e in m.events:
		if e["kind"] == "stride":
			continue
		var row := {"t": t}
		for k in e:
			row[k] = _plain(e[k])
		_line(row)
	if _tick % EVERY_PERSON == 0:
		for id in _people:
			var s := m.skaters[id]
			var it: Intent = intents[id] if id < intents.size() else null
			var row := {"t": t, "kind": "p", "id": id, "pos": _plain(s.pos), "vel": _plain(s.vel),
				"state": Skater.State.keys()[s.state], "puck": s.has_puck, "charge": snappedf(s.charge, 0.01),
				"stamina": snappedf(s.stamina, 0.01), "facing": snappedf(s.facing, 0.01)}
			if it != null:
				row["move"] = _plain(it.move)
				row["aim"] = _plain(it.aim)
				var b := ""
				b += "S" if it.shoot else ""
				b += "R" if it.sprint else ""
				b += "B" if it.stop else ""
				b += "X" if it.check else ""
				b += "P" if it.poke else ""
				b += "A" if it.special else ""     # Dash (#62)
				b += "Y" if it.ability else ""     # the class ability (#62)
				row["btn"] = b
			_line(row)
	if _tick % EVERY_ALL == 0:
		var all := []
		for s in m.skaters:
			all.append([snappedf(s.pos.x, 0.1), snappedf(s.pos.z, 0.1), snappedf(s.vel.length(), 0.1), s.state])
		_line({"t": t, "kind": "all", "sk": all, "puck": _plain(m.puck.pos), "holder": m.puck.holder,
			"phase": Match.Phase.keys()[m.phase], "clock": snappedf(m.clock, 0.1), "score": m.score})


func close(m: Match) -> void:
	if _f == null:
		return
	_line({"t": _tick / 60.0, "kind": "end", "score": m.score, "stats": m.stats, "phase": Match.Phase.keys()[m.phase]})
	_f.close()
	_f = null


func _line(d: Dictionary) -> void:
	_f.store_line(JSON.stringify(d))


static func _plain(v: Variant) -> Variant:
	if v is Vector3:
		return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]
	if v is float:
		return snappedf(v, 0.001)
	return v
