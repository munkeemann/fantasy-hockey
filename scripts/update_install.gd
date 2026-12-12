class_name UpdateInstall
extends RefCounted
## The file side of the in-game updater (scripts/updater.gd): unpacking a downloaded build, putting its files in place
## of this build's, and tidying up after. Plain static functions on paths, no network and no scene, so the Updater can
## run them on a thread and tests can run them on a fake folder. Ported from Slampipe's (Windows only for now).
##
## Everything happens in one staging folder next to the game (STAGE), so the files land on the same disk as the game
## and a rename puts them in place:
##   download.part   the zip as it downloads
##   new/            the zip unpacked
##   old.txt         after an update: the .old files the next start deletes
##
## A running .exe (and the .dll it loaded) can't be overwritten on Windows but can be renamed. Each file being replaced
## is renamed to <name>.old, the new one moved in, and if any step fails every step so far is undone, so the game is
## exactly as it was. The next start deletes the .old files (cleanup).

const STAGE := ".frostbreak-update"   # the staging folder, next to the game's executable
const PART := "download.part"
const NEW := "new"
const OLD_LIST := "old.txt"
const MAX_UNPACKED := 1 << 30        # 1 GB: a download that unpacks to more than this is refused
const BINARY := "Frostbreak.exe"     # the program in a release zip (tools/build_win.py)
const MAGIC := [0x4D, 0x5A]          # "MZ": a Windows program
const RENAME_TRIES := 12             # an antivirus may hold a fresh file for a moment: try again for about 2 s
const RENAME_WAIT_MS := 180


static func stage_dir(target: String) -> String:
	return target.get_base_dir().path_join(STAGE)


static func _err(why: String) -> Dictionary:
	return {"ok": false, "why": why}


## Before a download: the staging folder can be made and written to, and the disk has room (about four times the
## download: the zip, what it unpacks to, and the old files kept until the next start). "" or what's wrong.
static func prepare(target: String, download_size: int) -> String:
	var dir := target.get_base_dir()
	var no_write := no_write_words(dir)
	var stage := dir.path_join(STAGE)
	if not DirAccess.dir_exists_absolute(dir) or DirAccess.make_dir_recursive_absolute(stage) != OK \
			or not DirAccess.dir_exists_absolute(stage):
		return no_write
	var probe := stage.path_join("write-test")
	var f := FileAccess.open(probe, FileAccess.WRITE)
	if f == null:
		clear_stage(stage)
		return no_write
	f.store_string("ok")
	f.close()
	DirAccess.remove_absolute(probe)
	var d := DirAccess.open(dir)
	if d != null and download_size > 0:
		var left := d.get_space_left()
		if left > 0 and left < download_size * 4:
			clear_stage(stage)
			return "There isn't enough free space on the disk: the update needs about %d MB and there's %d MB free." \
					% [ceili(download_size * 4 / 1e6), floori(left / 1e6)]
	return ""


## What to say when the game's folder can't be written in (Program Files, or a folder of someone else's).
static func no_write_words(dir: String) -> String:
	var where := dir.replace("/", "\\") if OS.get_name() == "Windows" else dir
	var hint := "Move the Frostbreak folder somewhere of yours (like Documents or the Desktop) and update from there."
	return ("Frostbreak can't change its own files in Program Files (%s). %s" if "program files" in dir.to_lower()
			else "Frostbreak isn't allowed to write in its folder (%s). %s") % [where, hint]


## The SHA-256 of a file as lowercase hex ("" if it can't be read).
static func sha256_file(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	while f.get_position() < f.get_length():
		h.update(f.get_buffer(1 << 20))
	f.close()
	return h.finish().hex_encode()


## A path from inside an archive, made safe: forward slashes, no leading "./", nothing absolute and no "..".
## "" when it can't be used.
static func safe_rel(name: String) -> String:
	var p := name.replace("\\", "/")
	while p.begins_with("./"):
		p = p.substr(2)
	if p.begins_with("/") or p.contains(":"):
		return ""
	var parts := []
	for s in p.split("/", false):
		if s == "..":
			return ""
		if s != ".":
			parts.append(s)
	return "/".join(parts)


static func _write(path: String, data: PackedByteArray) -> String:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return "Couldn't write %s while unpacking: is the disk full?" % path.get_file()
	f.store_buffer(data)
	var bad := f.get_error() != OK
	f.close()
	if bad:
		return "Couldn't write %s while unpacking: is the disk full?" % path.get_file()
	return ""


## Unpacks the release zip into out_dir. {ok, files: [{path, size}]} or {ok: false, why}.
static func unpack_zip(path: String, out_dir: String) -> Dictionary:
	var z := ZIPReader.new()
	if z.open(path) != OK:
		return _err("The download is damaged: it isn't a zip file Frostbreak can open.")
	var files := []
	var total := 0
	for name in z.get_files():
		var rel := safe_rel(name)
		if rel == "":
			z.close()
			return _err("The download has a file with a bad name in it (%s)." % name)
		if name.ends_with("/"):
			DirAccess.make_dir_recursive_absolute(out_dir.path_join(rel))
			continue
		var data := z.read_file(name)
		total += data.size()
		if total > MAX_UNPACKED:
			z.close()
			return _err("The download unpacks to far more than a game build: it isn't one.")
		var why := _write(out_dir.path_join(rel), data)
		if why != "":
			z.close()
			return _err(why)
		files.append({"path": rel, "size": data.size()})
	z.close()
	if files.is_empty():
		return _err("The download is empty.")
	return {"ok": true, "files": files}


## Where each unpacked file goes: the build's program (Frostbreak.exe) onto `target` (this game's own executable,
## whatever it's called), everything else beside it under its own name. The zip's top folder ("Frostbreak/") is left
## off. {ok, moves: [[from, to], ...] (the program first)} or {ok: false, why}.
static func plan(unpacked: String, target: String) -> Dictionary:
	var root := ""
	for cand in [unpacked, unpacked.path_join("Frostbreak")]:
		if FileAccess.file_exists(cand.path_join(BINARY)):
			root = cand
			break
	if root == "" and DirAccess.dir_exists_absolute(unpacked):
		for d in DirAccess.get_directories_at(unpacked):
			if FileAccess.file_exists(unpacked.path_join(d).path_join(BINARY)):
				root = unpacked.path_join(d)
				break
	if root == "":
		return _err("The download doesn't have %s in it: it isn't a Frostbreak build for Windows." % BINARY)
	var head := FileAccess.open(root.path_join(BINARY), FileAccess.READ)
	var got := head.get_buffer(MAGIC.size()) if head != null else PackedByteArray()
	if head != null:
		head.close()
	if Array(got) != MAGIC:
		return _err("The download's %s isn't a Windows program: it isn't a Frostbreak build for Windows." % BINARY)
	var moves := [[root.path_join(BINARY), target]]
	var dir := target.get_base_dir()
	for rel in _walk(root, ""):
		if rel != BINARY:
			moves.append([root.path_join(rel), dir.path_join(rel)])
	return {"ok": true, "moves": moves}


static func _walk(base: String, rel: String) -> Array:
	var out := []
	var here := base.path_join(rel) if rel != "" else base
	for f in DirAccess.get_files_at(here):
		out.append(f if rel == "" else rel.path_join(f))
	for d in DirAccess.get_directories_at(here):
		out.append_array(_walk(base, d if rel == "" else rel.path_join(d)))
	return out


static func _rename(from: String, to: String) -> bool:
	for i in RENAME_TRIES:
		if DirAccess.rename_absolute(from, to) == OK:
			return true
		OS.delay_msec(RENAME_WAIT_MS)
	return false


## Puts the new files in place (plan()'s moves): each file being replaced becomes <name>.old, listed in the staging
## folder's old.txt for the next start to delete, and a failure undoes every step so far, so the game is exactly as it
## was. {ok, olds: [...]} or {ok: false, why}.
static func swap(moves: Array, stage: String) -> Dictionary:
	var done := []   # [{to, old}]
	var olds := []
	for i in moves.size():
		var from: String = moves[i][0]
		var to: String = moves[i][1]
		var name := to.get_file()
		DirAccess.make_dir_recursive_absolute(to.get_base_dir())
		var old := ""
		if FileAccess.file_exists(to) or DirAccess.dir_exists_absolute(to):
			old = to + ".old"
			if (FileAccess.file_exists(old) and DirAccess.remove_absolute(old) != OK) or DirAccess.dir_exists_absolute(old):
				_undo(done)
				return _err("An old copy of %s from the last update is still in use. Restart Frostbreak and try again." % name)
			if not _rename(to, old):
				_undo(done)
				return _err("Couldn't move the old %s aside (another program may have it open). The game is as it was." % name)
		if not _rename(from, to):
			if old != "":
				_rename(old, to)
			_undo(done)
			return _err("Couldn't put the new %s in place (an antivirus may be checking it). The game is as it was." % name)
		done.append({"to": to, "old": old})
		if old != "":
			olds.append(old)
	if not olds.is_empty():
		DirAccess.make_dir_recursive_absolute(stage)
		var f := FileAccess.open(stage.path_join(OLD_LIST), FileAccess.WRITE)
		if f != null:
			for o in olds:
				f.store_line(String(o).trim_prefix(stage.get_base_dir() + "/"))   # relative to the game's folder
			f.close()
	return {"ok": true, "olds": olds}


static func _undo(done: Array) -> void:
	for i in range(done.size() - 1, -1, -1):
		var d: Dictionary = done[i]
		DirAccess.remove_absolute(d.to)
		if d.old != "":
			_rename(d.old, d.to)


## Empties the staging folder of a download and its unpacked files (after an update, a failure or a cancel), keeping
## old.txt for the next start; the folder goes too when nothing is left in it.
static func clear_stage(stage: String) -> void:
	if not DirAccess.dir_exists_absolute(stage):
		return
	DirAccess.remove_absolute(stage.path_join(PART))
	DirAccess.remove_absolute(stage.path_join("write-test"))
	remove_tree(stage.path_join(NEW))
	if DirAccess.get_files_at(stage).is_empty() and DirAccess.get_directories_at(stage).is_empty():
		DirAccess.remove_absolute(stage)


static func remove_tree(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for f in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(f))
	for d in DirAccess.get_directories_at(path):
		remove_tree(path.path_join(d))
	DirAccess.remove_absolute(path)


## At every start of a release build: deletes what the last update left (the .old files old.txt lists, and <this
## program>.old in any case) and the staging folder (a download the game was closed during, too). Returns true when
## everything is gone; false when something is still in use (the old game is still closing: try again in a moment).
static func cleanup(target: String) -> bool:
	var dir := target.get_base_dir()
	var stage := dir.path_join(STAGE)
	var olds := [target + ".old"]
	if FileAccess.file_exists(stage.path_join(OLD_LIST)):
		for line in FileAccess.get_file_as_string(stage.path_join(OLD_LIST)).split("\n", false):
			var rel := safe_rel(line.strip_edges())
			if rel != "" and rel.ends_with(".old"):
				olds.append(dir.path_join(rel))
	var gone := true
	for o in olds:
		if FileAccess.file_exists(o) and DirAccess.remove_absolute(o) != OK:
			gone = false
	if gone and DirAccess.dir_exists_absolute(stage):
		DirAccess.remove_absolute(stage.path_join(OLD_LIST))
		DirAccess.remove_absolute(stage.path_join(PART))
		DirAccess.remove_absolute(stage.path_join("write-test"))
		remove_tree(stage.path_join(NEW))
		if DirAccess.get_files_at(stage).is_empty() and DirAccess.get_directories_at(stage).is_empty():
			DirAccess.remove_absolute(stage)
	return gone
