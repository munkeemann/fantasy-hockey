class_name Blocked
extends RefCounted
## The people this PC's person doesn't want to play with (#551): a list in a file of their own, by Steam id, which is the only thing
## here that says for sure who somebody is. Anybody may ask `Blocked.has(steam_id)`: the host's door does (People.refuses), and so do
## the friends lists, invitations and the way into a game (SteamLink). Nobody is told they are on it.
##
## The file (PATH): a line each, "<Steam id> <day> <name then>". A line that isn't one is passed over and the rest still count;
## before such a file is written again it is kept beside it (KEPT), and the screen says so (`trouble`). Only a real game reads and
## writes it: a run for a check has an empty list of its own, or the one a test names (`path`).

const PATH := "user://blocked.txt"
const KEPT := "blocked_damaged.txt"
const MOST := 1000               # people
const MOST_BYTES := 200000

static var path := ""            # tests: this file instead
static var trouble := ""         # what's wrong with the file, for the person ("": nothing)
static var _all := {}            # Steam id -> {name, day}
static var _read := false
static var _hurt := false        # the file has something in it that couldn't be read


## Whether this Steam id is blocked. 0 (nobody knows who) never is.
static func has(id: int) -> bool:
	_load()
	return _all.has(id)


## False: somebody without a Steam id can't be.
static func add(id: int, called: String) -> bool:
	_load()
	if id <= 0 or (_all.size() >= MOST and not _all.has(id)):
		return false
	_all[id] = {"name": SteamLink.clean_name(called), "day": Time.get_date_string_from_system()}
	_save()
	return true


static func remove(id: int) -> void:
	_load()
	if _all.erase(id):
		_save()


## Everybody on it, the newest first: [{id, name, day}].
static func list() -> Array:
	_load()
	var out := []
	for id in _all:
		out.push_front({"id": id, "name": _all[id].name, "day": _all[id].day})
	return out


## Tests: forget what was read.
static func again() -> void:
	_all = {}
	_read = false
	_hurt = false
	trouble = ""


static func _file() -> String:
	if path != "":
		return path
	return PATH if DisplayServer.get_name() != "headless" and (LaunchFlags.released() or OS.get_cmdline_user_args().is_empty()) else ""


static func _load() -> void:
	if _read:
		return
	_read = true
	var file := _file()
	if file == "" or not FileAccess.file_exists(file):
		return
	var f := FileAccess.open(file, FileAccess.READ)
	if f == null:
		_hurt = true
		trouble = "Your list of blocked people couldn't be opened, so nobody is blocked right now."
		return
	if f.get_length() > MOST_BYTES:
		_hurt = true
	var got := read(f.get_buffer(mini(f.get_length(), MOST_BYTES)))
	_all = got.people
	_hurt = _hurt or got.bad > 0
	if _hurt:
		trouble = "Part of your list of blocked people couldn't be read. Look through it: somebody may be missing."


## A file's bytes: {people: {id: {name, day}}, bad: lines that are none}. Pure.
static func read(bytes: PackedByteArray) -> Dictionary:
	var people := {}
	var bad := 0
	# (zeros, what a crash can leave of a file, would end the text there)
	var clean := PackedByteArray()
	for b in bytes:
		clean.append(b if b != 0 else 10)
		bad += int(b == 0)
	for line in clean.get_string_from_utf8().split("\n"):
		var s := line.strip_edges()
		if s == "":
			continue
		var w := s.split(" ", false, 2)
		if w.size() < 2 or not w[0].is_valid_int() or w[0].length() > 20 or int(w[0]) <= 0 or w[1].length() != 10 or people.size() >= MOST:
			bad += 1
			continue
		people[int(w[0])] = {"name": SteamLink.clean_name(w[2]) if w.size() > 2 else "", "day": w[1]}
	return {"people": people, "bad": bad}


static func _save() -> void:
	var file := _file()
	if file == "":
		return
	if _hurt:
		if DirAccess.copy_absolute(file, file.get_base_dir().path_join(KEPT)) != OK:
			trouble = "Your list of blocked people couldn't be saved. It counts until you close the game."
			return
		_hurt = false
	var text := ""
	for id in _all:
		text += "%d %s %s\n" % [id, _all[id].day, _all[id].name]
	# (whole or not at all: written beside it, then put in its place)
	var f := FileAccess.open(file + ".new", FileAccess.WRITE)
	var good := f != null and f.store_string(text)
	if f != null:
		f.close()
	if not good or DirAccess.rename_absolute(file + ".new", file) != OK:
		trouble = "Your list of blocked people couldn't be saved. It counts until you close the game."
	elif trouble.contains("saved"):
		trouble = ""
