extends SceneTree
## The in-game updater's checks (scripts/updater.gd, scripts/update_install.gd, scripts/view/update_button.gd), no
## network: which build is newer (the version compare), reading GitHub's release JSON and frostbreak-build.json, a
## release-shaped zip unpacked into a fake game folder and put in place the Windows way (the old files renamed .old,
## every step undone when one fails, the .old files deleted at the next start), and the front menu's UPDATE following
## the updater's state (the restart waits for the front menu); the Steam Deck's (#237): its .tar.gz found in a release,
## unpacked and renamed over the old files, and UPDATE asking to quit instead of restarting. tools/update_check.py runs
## real builds end to end.
##   godot --headless --path . --script res://tests/update_tests.gd -- --check

var fails := 0
var passes := 0
var _root := ""


func _initialize() -> void:
	_main.call_deferred()


func ok(cond: bool, what: String) -> void:
	if cond:
		passes += 1
	else:
		fails += 1
		print("FAIL: " + what)


func _main() -> void:
	_root = OS.get_temp_dir().replace("\\", "/").path_join("frostbreak-update-test-%d" % OS.get_process_id())
	UpdateInstall.remove_tree(_root)
	DirAccess.make_dir_recursive_absolute(_root)
	_versions()
	_release_json()
	_files()
	_deck_files()
	await _menu()
	await _deck_menu()
	UpdateInstall.remove_tree(_root)
	print("update_tests: %d passed, %d failed" % [passes, fails])
	quit(1 if fails > 0 else 0)


# --- which build is newer ---

func _versions() -> void:
	var a := "90a5b1facfb3d401188f2de8aed0e50a9c0ba4a5"
	var st := Updater.parse_stamp("43 %s 2026-12-12\n" % a)
	ok(st == {"build": 43, "commit": a, "date": "2026-12-12"}, "stamp: build number, commit and day read (%s)" % st)
	ok(Updater.parse_stamp("44 %s+changes" % a) == {"build": 44, "commit": a + "+changes", "date": ""}
			and Updater.parse_stamp("").is_empty() and Updater.parse_stamp("abc def").is_empty()
			and Updater.parse_stamp("0 x 2026-12-12").is_empty() and Updater.parse_stamp("-3 x").is_empty(),
			"stamp: a +changes build reads; anything else is no stamp")
	ok(Updater.this_build().is_empty(), "stamp: a run from the editor has none (a dev run never updates)")
	var me := {"build": 43, "commit": a, "date": "2026-12-12"}
	ok(Updater.verdict({}, {"build": 50}) == "dev" and Updater.verdict({"build": 0, "commit": a}, {"build": 50}) == "dev",
			"verdict: a dev run (no build number) never sees an update")
	ok(Updater.verdict(me, {"build": 44}) == "newer" and Updater.verdict(me, {"build": 44.0}) == "newer"
			and Updater.verdict(me, {"build": 120}) == "newer",
			"verdict: a release with a higher build number is an update (a JSON float too)")
	ok(Updater.verdict(me, {"build": 43, "commit": "0e2e0e2"}) == "same" and Updater.verdict(me, {"build": 43.0}) == "same",
			"verdict: the same build number is up to date")
	ok(Updater.verdict(me, {"build": 42}) == "older" and Updater.verdict(me, {"build": 9}) == "older",
			"verdict: a release with a lower number isn't offered (this build is ahead of it)")
	ok(Updater.verdict(me, {"build": 0}) == "unknown" and Updater.verdict(me, {}) == "unknown"
			and Updater.verdict(me, {"build": "x"}) == "unknown",
			"verdict: a release that doesn't say which build it is isn't offered")
	ok(Updater.tag_build("build-43") == 43 and Updater.tag_build("BUILD-7") == 7 and Updater.tag_build("v1.0") == 0
			and Updater.tag_build("build-x") == 0 and Updater.tag_build("build--3") == 0 and Updater.tag_build("") == 0,
			"tags: build-<N> gives N, anything else nothing")
	ok(Updater.stamp_text(me) == "build 43 (90a5b1f, 2026-12-12)"
			and Updater.stamp_text({"build": 44, "commit": a + "+changes"}) == "build 44 (90a5b1f+changes)"
			and Updater.stamp_text({}) == "dev run (no build stamp)"
			and Updater.size_text(95233884) == "95 MB" and Updater.size_text(4200000) == "4.2 MB",
			"builds and sizes read plainly (%s, %s)" % [Updater.stamp_text(me), Updater.size_text(95233884)])


# --- GitHub's release JSON and the build file ---

func _release(tag: String, assets: Array, name: Variant = "Frostbreak build 44") -> String:
	return JSON.stringify({"tag_name": tag, "name": name, "target_commitish": "master",
			"html_url": "http://127.0.0.1:9/releases/tag/" + tag, "published_at": "2026-12-13T16:46:57Z",
			"body": "notes", "assets": assets})


func _asset(name: String, size: int, digest: Variant = null) -> Dictionary:
	return {"name": name, "size": size, "digest": digest, "browser_download_url": "http://127.0.0.1:9/download/" + name}


func _release_json() -> void:
	var sha := "fde04f2870dc8182a60574ca4a12754bac607c28bc73996e9d3040f6b3616911"
	var rel := Updater.parse_release(_release("build-44", [
			_asset("Frostbreak-steamdeck-build-44.tar.gz", 40000000, "sha256:" + "ab".repeat(32)),
			_asset("Frostbreak-windows-build-44.zip", 95233884, "sha256:" + sha.to_upper()),
			_asset("Frostbreak-windows-build-44-symbols.txt", 12),
			_asset("frostbreak-build.json", 300, "sha256:" + "00".repeat(32))]))
	var a: Dictionary = rel.get("asset", {})
	ok(rel.ok and rel.tag == "build-44" and rel.title == "Frostbreak build 44" and rel.build == 44
			and rel.date == "2026-12-13" and String(rel.info_url).ends_with("/frostbreak-build.json"),
			"release: tag, title, the tag's build number, day, the build file (%s)" % [rel])
	ok(a.get("name") == "Frostbreak-windows-build-44.zip" and int(a.get("size")) == 95233884
			and String(a.get("url")).ends_with(".zip") and a.get("sha256") == sha,
			"release: the Windows zip found by name, with its size and GitHub's checksum (lower case)")
	var bare := Updater.parse_release(_release("latest", [_asset("Frostbreak-windows-build-44.zip", 10)], null))
	ok(bare.ok and bare.title == "latest" and bare.build == 0 and bare.asset.sha256 == ""
			and Updater.verdict({"build": 43, "commit": "x"}, bare) == "unknown",
			"release: no name gives the tag; no build number in the tag or a file: unknown, not offered")
	var info := Updater.parse_info(JSON.stringify({"build": 44, "commit": "0e2e0e2e0e2e0e2e0e2e0e2e0e2e0e2e0e2e0e2e",
			"date": "2026-12-13", "files": {"windows": {"name": "Frostbreak-windows-build-44.zip", "size": 10,
			"sha256": "AB" + "cd".repeat(31)}}}))
	Updater.apply_info(bare, info)
	ok(info.ok and bare.build == 44 and String(bare.commit).begins_with("0e2e") and bare.date == "2026-12-13"
			and bare.asset.sha256 == "ab" + "cd".repeat(31) and Updater.verdict({"build": 43, "commit": "x"}, bare) == "newer",
			"build file: its build number, commit and day go on the release, and its checksum where GitHub gave none")
	Updater.apply_info(rel, info)
	ok(rel.asset.sha256 == sha, "build file: GitHub's own checksum stays when it gave one")
	var deck := Updater.parse_release(_release("build-44", [
			_asset("Frostbreak-windows-build-44.zip", 95233884),
			_asset("Frostbreak-steamdeck-build-44.tar.gz", 40000000)]), "linux")
	Updater.apply_info(deck, Updater.parse_info(JSON.stringify({"build": 44, "commit": "0e2e0e2", "date": "2026-12-13",
			"files": {"windows": {"sha256": "11".repeat(32)}, "linux": {"sha256": "22".repeat(32)}}})))
	ok(deck.asset.get("name") == "Frostbreak-steamdeck-build-44.tar.gz" and int(deck.asset.size) == 40000000
			and deck.asset.sha256 == "22".repeat(32) and deck.assets.windows.sha256 == "11".repeat(32)
			and Updater.parse_release(_release("build-44", [_asset("Frostbreak-windows-build-44.zip", 9)]), "linux").asset.is_empty(),
			"release: on the Steam Deck its .tar.gz is the download, with the build file's checksum; no .tar.gz, none")
	var bad := [Updater.parse_release("<html>rate limited</html>"), Updater.parse_release("{}"),
			Updater.parse_release("[1, 2]"), Updater.parse_release(JSON.stringify({"tag_name": "x", "assets": "no"}))]
	ok(bad.all(func(r): return not r.ok and String(r.why).length() > 10) and not Updater.parse_info("nope").ok
			and not Updater.parse_info("{}").ok and not Updater.parse_info(JSON.stringify({"build": 0, "commit": "x"})).ok,
			"anything but a release, or a build file without a number, is refused")
	ok(Updater.net_words(HTTPRequest.RESULT_CANT_CONNECT).contains("connect")
			and Updater.net_words(HTTPRequest.RESULT_TIMEOUT).contains("in time")
			and Updater.net_words(HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR).contains("secure connection")
			and Updater.net_words(HTTPRequest.RESULT_DOWNLOAD_FILE_WRITE_ERROR).contains("disk"),
			"network failures in plain words")


# --- the files ---

## A zip at `path` holding these files (name -> text), as tools/build_win.py packs a release (a Frostbreak folder).
func _zip(path: String, files: Dictionary) -> void:
	var z := ZIPPacker.new()
	z.open(path)
	for name in files:
		z.start_file(name)
		z.write_file(String(files[name]).to_utf8_buffer())
		z.close_file()
	z.close()


## A fake game folder: these files (name -> text) under the test folder; returns the folder.
func _folder(name: String, files: Dictionary) -> String:
	var d := _root.path_join(name)
	UpdateInstall.remove_tree(d)
	DirAccess.make_dir_recursive_absolute(d)
	for f in files:
		DirAccess.make_dir_recursive_absolute(d.path_join(f).get_base_dir())
		var fa := FileAccess.open(d.path_join(f), FileAccess.WRITE)
		fa.store_buffer(String(files[f]).to_utf8_buffer())
		fa.close()
	return d


func _text(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else "<none>"


func _sorted(names: PackedStringArray) -> Array:
	var a := Array(names)
	a.sort()
	return a


func _files() -> void:
	var zip := _root.path_join("release.zip")
	_zip(zip, {"Frostbreak/Frostbreak.exe": "MZ new exe\n", "Frostbreak/steady_locale.dll": "MZ new dll\n",
			"Frostbreak/README.txt": "new readme\n"})
	ok(UpdateInstall.safe_rel("./Frostbreak/x.txt") == "Frostbreak/x.txt" and UpdateInstall.safe_rel("a\\b") == "a/b"
			and UpdateInstall.safe_rel("../x") == "" and UpdateInstall.safe_rel("a/../../x") == ""
			and UpdateInstall.safe_rel("/etc/passwd") == "" and UpdateInstall.safe_rel("C:/x") == "",
			"files: zip paths made safe (nothing absolute, nothing climbing out with ..)")

	# The zip into a game folder of the old build's files, plus one of the player's.
	var game := _folder("win", {"Frostbreak.exe": "MZ old exe", "steady_locale.dll": "MZ old dll",
			"README.txt": "old readme", "my notes.txt": "mine"})
	var exe := game.path_join("Frostbreak.exe")
	var stage := UpdateInstall.stage_dir(exe)
	ok(UpdateInstall.prepare(exe, 1000) == "" and DirAccess.dir_exists_absolute(stage),
			"files: the staging folder goes next to the game (%s)" % stage.get_file())
	var u := UpdateInstall.unpack_zip(zip, stage.path_join("new"))
	var names: Array = u.get("files", []).map(func(f): return f.path)
	names.sort()
	ok(u.ok and names == ["Frostbreak/Frostbreak.exe", "Frostbreak/README.txt", "Frostbreak/steady_locale.dll"],
			"files: the release zip unpacks (%s)" % [names])
	var p := UpdateInstall.plan("windows", stage.path_join("new"), exe)
	var tos: Array = p.get("moves", []).map(func(mv): return String(mv[1]).get_file())
	ok(p.ok and tos.size() == 3 and tos[0] == "Frostbreak.exe" and String(p.moves[0][1]) == exe,
			"files: the plan puts the program on this game's own file first, the rest beside it (%s)" % [tos])
	var s := UpdateInstall.swap(p.moves, true, stage)
	ok(s.ok and _text(exe) == "MZ new exe\n" and _text(game.path_join("README.txt")) == "new readme\n"
			and _text(exe + ".old") == "MZ old exe" and _text(game.path_join("steady_locale.dll.old")) == "MZ old dll"
			and _text(game.path_join("my notes.txt")) == "mine" and s.olds.size() == 3
			and _text(stage.path_join("old.txt")).split("\n", false).size() == 3,
			"files: the new files in place, the old ones renamed .old and listed for the next start")
	UpdateInstall.clear_stage(stage)
	ok(UpdateInstall.cleanup(exe) and not FileAccess.file_exists(exe + ".old")
			and not FileAccess.file_exists(game.path_join("README.txt.old")) and not DirAccess.dir_exists_absolute(stage)
			and _sorted(DirAccess.get_files_at(game)) == ["Frostbreak.exe", "README.txt", "my notes.txt", "steady_locale.dll"],
			"files: the next start deletes the .old files and the staging folder, nothing else (%s)" % [
			Array(DirAccess.get_files_at(game))])

	# A step that can't be done (an old copy that can't be deleted: here a folder in its way): every step is undone.
	game = _folder("win2", {"Frostbreak.exe": "MZ old exe", "steady_locale.dll": "MZ old dll",
			"README.txt": "old readme", "steady_locale.dll.old/blocker.txt": "x"})
	exe = game.path_join("Frostbreak.exe")
	stage = UpdateInstall.stage_dir(exe)
	UpdateInstall.prepare(exe, 1000)
	UpdateInstall.unpack_zip(zip, stage.path_join("new"))
	s = UpdateInstall.swap(UpdateInstall.plan("windows", stage.path_join("new"), exe).moves, true, stage)
	UpdateInstall.clear_stage(stage)
	ok(not s.ok and String(s.why).contains("steady_locale.dll") and _text(exe) == "MZ old exe"
			and _text(game.path_join("README.txt")) == "old readme" and _text(game.path_join("steady_locale.dll")) == "MZ old dll"
			and not FileAccess.file_exists(exe + ".old") and not FileAccess.file_exists(game.path_join("README.txt.old"))
			and not DirAccess.dir_exists_absolute(stage),
			"files: a step that fails undoes the rest: the game is exactly as it was ('%s')" % s.get("why", ""))

	# What isn't a Frostbreak build for Windows, or isn't a zip at all.
	var junk := _folder("junk", {"junk.zip": "this is not a zip file at all, not even close"})
	_zip(junk.path_join("nobin.zip"), {"Frostbreak/README.txt": "no game in here\n"})
	_zip(junk.path_join("notexe.zip"), {"Frostbreak/Frostbreak.exe": "\u007fELF a linux program\n"})
	_zip(junk.path_join("evil.zip"), {"Frostbreak/../../evil.txt": "out\n"})
	var r1 := UpdateInstall.unpack_zip(junk.path_join("junk.zip"), junk.path_join("out1"))
	UpdateInstall.unpack_zip(junk.path_join("nobin.zip"), junk.path_join("out2"))
	UpdateInstall.unpack_zip(junk.path_join("notexe.zip"), junk.path_join("out3"))
	var r4 := UpdateInstall.unpack_zip(junk.path_join("evil.zip"), junk.path_join("out4"))
	ok(not r1.ok and String(r1.why).contains("isn't a zip")
			and String(UpdateInstall.plan("windows", junk.path_join("out2"), exe).why).contains("doesn't have Frostbreak.exe")
			and String(UpdateInstall.plan("windows", junk.path_join("out3"), exe).why).contains("isn't a Windows program")
			and not r4.ok and String(r4.why).contains("bad name") and not FileAccess.file_exists(_root.path_join("evil.txt")),
			"files: not a zip, no Frostbreak.exe in it, an exe that isn't a Windows program, a path climbing out: refused")
	ok(UpdateInstall.no_write_words("C:/Program Files/Frostbreak").contains("Program Files")
			and UpdateInstall.no_write_words("D:/Games/Frostbreak").contains("isn't allowed to write"),
			"files: a folder it can't write in is explained")


# --- the front menu's UPDATE ---

func _menu() -> void:
	# A dev run: the updater is off and asks nothing; the front menu shows no UPDATE.
	var upd := Updater.new()
	upd.name = "Updater"
	upd.dry_run = true
	root.add_child(upd)
	var menus := Menus.new()
	root.add_child(menus)
	menus.show_screen("front")
	await process_frame
	await process_frame
	var btn := get_first_node_in_group("update_button") as UpdateButton
	upd.check()
	ok(upd.state == "off" and btn != null and btn.summary() == "nothing (hidden)" and menus.state().focus == "play",
			"menu: a dev run is off, asks nothing, and the front menu shows no UPDATE (focus on PLAY)")
	# A release build (faked): each state as the front menu shows it.
	var game := _folder("menu", {"Frostbreak.exe": "MZ old exe"})
	upd.setup({"build": 43, "commit": "90a5b1f", "date": "2026-12-12"}, game.path_join("Frostbreak.exe"))
	upd.release = {"build": 44, "asset": {"name": "Frostbreak-windows-build-44.zip", "size": 95233884, "url": "x"}}
	upd.set_process(false)   # (its own download watch would set the bytes from a request that isn't there)
	var seen := {}
	for st in ["none", "older", "unknown", "error", "available", "downloading", "installing", "failed"]:
		upd.state = st
		upd.downloaded = 47616942
		upd.total = 95233884
		upd.message = "The download stopped (nothing came for 30 s)." if st == "failed" else ""
		await process_frame
		seen[st] = btn.summary()
	ok(seen.none == "nothing (hidden)" and seen.older == "nothing (hidden)" and seen.unknown == "nothing (hidden)"
			and seen.error == "nothing (hidden)", "menu: up to date, ahead, unknown or a failed check: nothing shows (quiet)")
	ok(seen.available.begins_with("UPDATE TO BUILD 44 / ") and seen.available.contains("95 MB")
			and seen.downloading.begins_with("DOWNLOADING 50% / ") and seen.installing.begins_with("INSTALLING")
			and seen.failed.begins_with("TRY THE UPDATE AGAIN / ") and seen.failed.contains("nothing came for 30 s")
			and seen.failed.contains("as it was"), "menu: UPDATE TO BUILD 44, its progress, and a failure in plain words (%s)"
			% [seen])
	upd.state = "none"
	upd.updated = true
	await process_frame
	ok(btn.summary() == "(no button) / Updated to build 43.", "menu: after an update it says so (%s)" % btn.summary())
	upd.updated = false
	# Installed: the restart waits until the front menu shows, then comes once.
	menus.show_screen("")
	upd.message = "Updated to build 44. Restarting ..."
	upd.state = "done"
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 1800:
		await process_frame
	var hidden_restarts := upd.restarts
	menus.show_screen("front")
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 3000 and upd.restarts == 0:
		await process_frame
	var waited := Time.get_ticks_msec() - t0
	for i in 30:
		await process_frame
	ok(hidden_restarts == 0 and upd.restarts == 1 and waited >= 1000 and btn.summary().begins_with("RESTARTING"),
			"menu: installed during a match, the restart waits for the front menu, then comes once %d ms later" % waited)
	menus.queue_free()
	upd.queue_free()
	await process_frame


# --- the Steam Deck's files (#237) ---

## A .tar.gz at `path` holding these files (name -> text), as tools/build_deck.py packs a release (mode 0755 for the
## game, 0644 for the rest; plain ustar headers).
func _tar_gz(path: String, files: Dictionary) -> void:
	var tar := PackedByteArray()
	for name in files:
		var body: PackedByteArray = String(files[name]).to_utf8_buffer()
		var h := PackedByteArray()
		h.resize(512)
		h.fill(0)
		var fields := [[0, String(name)], [100, "0000755" if String(name).ends_with(".x86_64") else "0000644"],
				[108, "0000000"], [116, "0000000"], [124, "%011o" % body.size()], [136, "00000000000"],
				[156, "0"], [257, "ustar"], [263, "00"]]
		for f in fields:
			var b: PackedByteArray = String(f[1]).to_utf8_buffer()
			for i in b.size():
				h[int(f[0]) + i] = b[i]
		for i in 8:
			h[148 + i] = 32
		var sum := 0
		for i in 512:
			sum += h[i]
		var cs := ("%06o" % sum).to_utf8_buffer()
		for i in 6:
			h[148 + i] = cs[i]
		h[154] = 0
		tar.append_array(h)
		tar.append_array(body)
		var pad := PackedByteArray()
		pad.resize((512 - body.size() % 512) % 512)
		pad.fill(0)
		tar.append_array(pad)
	var end := PackedByteArray()
	end.resize(1024)
	end.fill(0)
	tar.append_array(end)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(tar.compress(FileAccess.COMPRESSION_GZIP))
	f.close()


func _deck_files() -> void:
	var tgz := _root.path_join("release.tar.gz")
	_tar_gz(tgz, {"Frostbreak/Frostbreak.x86_64": "\u007fELF new game\n", "Frostbreak/README.txt": "new deck readme\n"})
	var game := _folder("deck", {"Frostbreak.x86_64": "\u007fELF old game", "README.txt": "old readme", "my notes.txt": "mine"})
	var bin := game.path_join("Frostbreak.x86_64")
	var stage := UpdateInstall.stage_dir(bin)
	UpdateInstall.prepare(bin, 1000)
	var u := UpdateInstall.unpack_tar_gz(tgz, stage.path_join("new"))
	var names: Array = u.get("files", []).map(func(f): return f.path)
	names.sort()
	ok(u.ok and names == ["Frostbreak/Frostbreak.x86_64", "Frostbreak/README.txt"]
			and u.files.any(func(f): return String(f.path).ends_with(".x86_64") and int(f.mode) == 493),
			"deck: the release .tar.gz unpacks, the game marked runnable (%s)" % [u])
	var p := UpdateInstall.plan("linux", stage.path_join("new"), bin)
	ok(p.ok and String(p.moves[0][1]) == bin and p.moves.size() == 2,
			"deck: the plan puts Frostbreak.x86_64 on this game's own file first")
	var s := UpdateInstall.swap(p.moves, false, stage)
	UpdateInstall.clear_stage(stage)
	ok(s.ok and _text(bin) == "\u007fELF new game\n" and _text(game.path_join("README.txt")) == "new deck readme\n"
			and _text(game.path_join("my notes.txt")) == "mine" and s.olds.is_empty()
			and _sorted(DirAccess.get_files_at(game)) == ["Frostbreak.x86_64", "README.txt", "my notes.txt"],
			"deck: the new files renamed over the old ones, nothing .old left, the player's own file kept (%s)" % [
			Array(DirAccess.get_files_at(game))])
	var junk := _folder("deckjunk", {"junk.tar.gz": "not a tar.gz at all"})
	_tar_gz(junk.path_join("win.tar.gz"), {"Frostbreak/Frostbreak.x86_64": "MZ a windows program\n"})
	_tar_gz(junk.path_join("evil.tar.gz"), {"Frostbreak/../../evil.txt": "out\n"})
	var r1 := UpdateInstall.unpack_tar_gz(junk.path_join("junk.tar.gz"), junk.path_join("o1"))
	UpdateInstall.unpack_tar_gz(junk.path_join("win.tar.gz"), junk.path_join("o2"))
	var r3 := UpdateInstall.unpack_tar_gz(junk.path_join("evil.tar.gz"), junk.path_join("o3"))
	ok(not r1.ok and String(r1.why).contains("isn't a .tar.gz")
			and String(UpdateInstall.plan("linux", junk.path_join("o2"), bin).why).contains("isn't a Linux program")
			and String(UpdateInstall.plan("linux", junk.path_join("o9"), bin).why).contains("doesn't have Frostbreak.x86_64")
			and not r3.ok and String(r3.why).contains("bad name") and not FileAccess.file_exists(_root.path_join("evil.txt")),
			"deck: not a .tar.gz, a game that isn't a Linux program, none in it, a path climbing out: refused")


func _deck_menu() -> void:
	var upd := Updater.new()
	upd.name = "Updater"
	upd.dry_run = true
	root.add_child(upd)
	var menus := Menus.new()
	root.add_child(menus)
	menus.show_screen("front")
	await process_frame
	await process_frame
	var btn := get_first_node_in_group("update_button") as UpdateButton
	var game := _folder("deckmenu", {"Frostbreak.x86_64": "\u007fELF old"})
	upd.setup({"build": 43, "commit": "90a5b1f", "date": "2026-12-12"}, game.path_join("Frostbreak.x86_64"), "linux")
	upd.release = {"build": 44, "asset": {"name": "Frostbreak-steamdeck-build-44.tar.gz", "size": 40000000, "url": "x"}}
	upd.set_process(false)
	upd.state = "available"
	await process_frame
	var avail := btn.summary()
	upd.message = "Build 44 is in place. Quit, then start Frostbreak again from Steam to play it."
	upd.state = "done"
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 2000:
		await process_frame
	ok(upd.enabled() and not upd.restarts_itself() and avail.begins_with("UPDATE TO BUILD 44 / ") and avail.contains("from Steam")
			and btn.summary().begins_with("QUIT TO FINISH / Build 44 is in place") and upd.restarts == 0,
			"deck menu: UPDATE says it ends in Steam, and once installed the button asks to quit; no restart (%s | %s)"
			% [avail, btn.summary()])
	menus.queue_free()
	upd.queue_free()
	await process_frame
