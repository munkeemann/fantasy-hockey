extends RefCounted
## Blocking, removing and reporting (#551): scripts/net/blocked.gd, people.gd, reports.gd, and the host's door (Net._on_hello) with no
## socket. Run by tests/sim_tests.gd (`t`: its ok). The screens and Steam's side: tools/people_check.gd; over a real line: python
## tools/net_check.py --people.

const G := preload("res://tests/net_guard_tests.gd")
const MAX := 76561190000000002   # a made-up Steam id

var t: SceneTree
var _dir := ""


func _init(tests: SceneTree) -> void:
	t = tests


func run() -> void:
	_dir = OS.get_cache_dir().path_join("frostbreak_people_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(_dir)
	_blocked()
	_damaged()
	_door()
	_reports()
	Blocked.path = ""
	Blocked.again()
	for f in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(f))
	DirAccess.remove_absolute(_dir)


func _blocked() -> void:
	Blocked.path = ""
	Blocked.again()
	Blocked.add(MAX, "Max")
	t.ok(Blocked.has(MAX) and not FileAccess.file_exists(Blocked.PATH + ".new"), "#551: a run for a check keeps its blocked people to itself")
	Blocked.path = _dir.path_join("blocked.txt")
	Blocked.again()
	var none := Blocked.list().is_empty() and not Blocked.has(MAX)
	var nobody := not Blocked.add(0, "By address") and not Blocked.has(0) and Blocked.list().is_empty()
	Blocked.add(MAX, "Max\n77 2026-01-01 Trick")
	Blocked.add(12345, "")
	Blocked.again()
	var l := Blocked.list()
	t.ok(none and nobody and l.size() == 2 and l[0].id == 12345 and l[1].id == MAX and String(l[1].name).begins_with("Max") and not Blocked.has(77) and Blocked.trouble == "",
			"#551: blocked people are kept by Steam id, over a restart; one nobody can tell isn't taken (%s)" % [l])
	Blocked.remove(MAX)
	Blocked.again()
	t.ok(not Blocked.has(MAX) and Blocked.has(12345), "#551: ... and unblocked for good")


func _damaged() -> void:
	var file := _dir.path_join("blocked.txt")
	var kept := _dir.path_join(Blocked.KEPT)
	var bytes := ("%d 2026-12-26 Max\nnot a line\n-5 2026-12-26 Minus\n99999999999999999999999 2026-12-26 Huge\n" % MAX).to_utf8_buffer()
	bytes.append_array(PackedByteArray([0, 0, 0, 255, 254, 10]))
	bytes.append_array("12345 2026-12-26 Two words\n".to_utf8_buffer())
	var f := FileAccess.open(file, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()
	Blocked.again()
	var l := Blocked.list()
	t.ok(l.size() == 2 and Blocked.has(MAX) and Blocked.has(12345) and l[0].name == "Two words" and Blocked.trouble != "",
			"#551: a damaged list still blocks everybody it can read, and says so (%s)" % [l])
	Blocked.add(5, "Five")
	t.ok(FileAccess.get_file_as_bytes(kept) == bytes and FileAccess.get_file_as_string(file).split("\n", false).size() == 3,
			"#551: ... the damaged file is kept before a whole one takes its place")
	for junk: PackedByteArray in [PackedByteArray(), PackedByteArray([255, 0, 128, 7]), "{}".to_utf8_buffer(), "x".repeat(300000).to_utf8_buffer()]:
		f = FileAccess.open(file, FileAccess.WRITE)
		f.store_buffer(junk)
		f.close()
		Blocked.again()
		var empty := Blocked.list().is_empty() and (Blocked.trouble != "") == (junk.size() > 0)
		Blocked.add(MAX, "Max")
		Blocked.again()
		t.ok(empty and Blocked.has(MAX) and Blocked.trouble == "", "#551: ... nothing but junk (%d bytes): an empty list that works again" % junk.size())


class Room extends G.Stub:
	var tour = null

	func tour_shared() -> bool:
		return false

	func person_back(_j: Dictionary, _dev: String, _mate: int) -> void:
		pass


func _says(h: G.Wire) -> Array:
	var out := []
	for x in h.out:
		out.append([x[0][0], bytes_to_var((x[0] as PackedByteArray).slice(1))])
	h.out.clear()
	return out


## A game with this id of its own comes to the host's door as this peer. What the host says to it.
func _comes(h: G.Wire, peer: int, who: String, run: String) -> Array:
	h.out.clear()
	h._peers[peer] = {"ok": false, "build": {}, "kick": -1, "who": "", "run": "", "devs": [], "name": "", "at": 0}
	h._on_hello(peer, {"proto": h.proto, "build": h.build, "who": who, "run": run, "devs": ["pad0"], "name": ""})
	return _says(h)


func _door() -> void:
	Blocked.path = _dir.path_join("door.txt")
	Blocked.again()
	var h: G.Wire = G.new(t)._host()
	var old: Node = h.game
	var room := Room.new()
	room.m = old.m
	h.game = room
	old.free()
	h.build = Net.build_id()
	h.people.opened()
	h.people.look()
	var e: Dictionary = h.people.here()[0]
	h.out.clear()
	h.people.remove(e)
	var told := _says(h)
	t.ok(told[0][0] == Net.Msg.BYE and told[0][1].why == People.REMOVED and h._remote[G.ME].gone and h._seats.is_empty() and not h._peers[G.PEER].ok,
			"#551: removed in a match: told why, a bot takes the skater, no place is kept")
	h.people.look()
	t.ok(h.people.here().is_empty() and h.people.list[0].removed, "#551: ... and the list says so")
	var tries := [_comes(h, 6, "somebody", "r"), _comes(h, 7, "somebody", "started again"), _comes(h, 8, "", "r")]
	t.ok(tries.all(func(x: Array) -> bool: return x.size() == 1 and x[0][0] == Net.Msg.REFUSE and x[0][1].final == true and x[0][1].why == People.STILL_OUT)
			and not h._peers[6].ok and not h._peers[7].ok and h._remote[G.ME].gone, "#551: ... tries again, or as a game started again: it isn't let in, nor given its skater back")
	var other := _comes(h, 9, "another", "q")
	t.ok(h._peers[9].ok and other[0][0] == Net.Msg.WELCOME, "#551: ... while others come in as ever")
	# an ordinary drop: the place is kept and given back (#529)
	h._remote[G.ME].merge({"peer": 9, "dev": "net9:pad0", "gone": false}, true)
	h.game.match_people[G.ME] = {"device": "net9:pad0"}
	h._on_disconnected(9)
	var dropped: bool = h._remote[G.ME].gone and h._seats.has("another")
	_comes(h, 10, "another", "q2")
	t.ok(dropped and h._peers[10].ok and not h._remote[G.ME].gone and int(h._remote[G.ME].peer) == 10, "#551: a PC that only dropped still gets its skater back")
	# dropped first, removed after
	h.people.look()
	h._on_disconnected(10)
	h.people.look()
	var left: Dictionary = h.people.list.filter(func(x: Dictionary) -> bool: return x.who == "another")[0]
	h.people.remove(left)
	var out := _comes(h, 11, "another", "q3")
	t.ok(h._seats.is_empty() and out[0][0] == Net.Msg.REFUSE and h._remote[G.ME].gone, "#551: one whose line had dropped can be kept out too")
	h.people.let_back(left)
	_comes(h, 12, "another", "q3")
	t.ok(h._peers[12].ok and not h._peers[7].ok, "#551: LET THEM COME BACK lets that one in, no other")
	h.people.opened()
	_comes(h, 13, "somebody", "r")
	t.ok(h._peers[13].ok, "#551: the next time the host opens a game it starts afresh")
	h.game.free()
	h.free()


func _reports() -> void:
	Reports.dir = _dir.path_join("reports")
	var e := {"pc": "net5", "name": "Max", "tags": "P2", "sid": MAX, "who": "secret id", "run": "secret run", "here": true, "removed": false, "round": 1}
	var a := Reports.write(e, 2, "a match, 1-0, 2:00 left")
	var b := Reports.write(e, 99, "the join screen")
	var text := FileAccess.get_file_as_string(Reports.dir.path_join(a))
	t.ok(a != "" and b != "" and a != b and "Max (P2)" in text and str(MAX) in text and "Offensive name" in text and "1-0" in text
			and "saved on this PC only" in text and not "secret" in text, "#551: a report is a file of its own on this PC, and says it went nowhere")
	for f in DirAccess.get_files_at(Reports.dir):
		DirAccess.remove_absolute(Reports.dir.path_join(f))
	DirAccess.remove_absolute(Reports.dir)
	Reports.dir = _dir.path_join("blocked.txt").path_join("no")   # (a file is no folder)
	t.ok(Reports.write(e, 0, "x") == "", "#551: ... one that can't be written says so")
	Reports.dir = ""
