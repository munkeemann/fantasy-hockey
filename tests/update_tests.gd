extends SceneTree
## The in-game updater's checks (scripts/updater.gd, scripts/update_install.gd, scripts/view/update_button.gd), no
## network: which build is newer (the version compare), reading GitHub's release JSON and frostbreak-build.json, a
## release-shaped zip unpacked into a fake game folder and put in place the Windows way (the old files renamed .old,
## every step undone when one fails, the .old files deleted at the next start), and the front menu's UPDATE following
## the updater's state (the restart waits for the front menu); the Steam Deck's (#237): its .tar.gz found in a release,
## unpacked and renamed over the old files, and UPDATE asking to quit instead of restarting. Since #350 also: the
## installer in a release and beside the game left alone, the checks' spacing, an old answer looked up again, the prompt's
## place on the front menu; and which games can play each other online (scripts/net/net.gd: the stamp, the rules'
## fingerprint against tools/rules_print.py (needs python), the words for both people, the join screen's UPDATE).
## tools/update_check.py runs real builds end to end.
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
	await _steam_build()
	_release_json()
	_files()
	_deck_files()
	await _menu()
	await _deck_menu()
	await _checks()
	_online_versions()
	await _turned_away()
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
	ok(Updater.parse_stamp("44 %s+changes 2026-12-17 3f2a9c01b7de\n" % a) == {"build": 44, "commit": a + "+changes",
			"date": "2026-12-17", "rules": "3f2a9c01b7de"}, "stamp: the rules' fingerprint, when there is one (#350)")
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

## A build for Steam (#559, "Let Steam handle updates in the Steam build"; tools/build_win.py --steam): its stamp says so, and
## then nothing of the updater does anything, whatever asks: no question, no button, no download, no file touched. The same
## build without the word is as it always was.
func _steam_build() -> void:
	var c := "90a5b1facfb3d401188f2de8aed0e50a9c0ba4a5"
	var plain := Updater.parse_stamp("43 %s 2026-12-26 3f2a9c01b7de" % c)
	var st := Updater.parse_stamp("43 %s 2026-12-26 3f2a9c01b7de steam\n" % c)
	ok(st.get("steam", false) and st.rules == "3f2a9c01b7de" and st.build == 43 and not plain.has("steam")
			and Updater.parse_stamp("43 %s 2026-12-26 steam" % c) == {"build": 43, "commit": c, "date": "2026-12-26", "steam": true},
			"steam: the stamp's last word says the build is Steam's, the rest reads as ever (%s)" % st)
	var out := []
	var code := OS.execute("python", ["-c", "import sys; sys.path.insert(0, sys.argv[1]); import build_win as b; "
			+ "print(b.make_stamp()); print(b.make_stamp(True))", ProjectSettings.globalize_path("res://tools")], out)
	var made: PackedStringArray = String(out[0]).strip_edges().replace("\r", "").split("\n") if code == 0 else PackedStringArray()
	ok(made.size() == 2 and made[1] == made[0] + " steam" and not Updater.parse_stamp(made[0]).has("steam")
			and Updater.parse_stamp(made[1]).get("steam", false), "steam: tools/build_win.py's stamps, a release's and --steam's (%s)" % [made])
	var game := _folder("steam", {"Frostbreak.exe": "MZ old", "Frostbreak.exe.old": "MZ older"})
	var seen := {}
	for which in [["release", plain], ["steam", st]]:
		var upd := _asker("Updater")
		var holder := Control.new()
		root.add_child(holder)
		var btn := UpdateButton.new()
		holder.add_child(btn)
		upd.setup(which[1], game.path_join("Frostbreak.exe"))
		var r := [upd.enabled(), upd.state]
		upd.check()
		r.append(upd.state)                      # (a release's asks: "checking")
		upd._stop_fetch()
		upd.state = "idle"
		upd._checked_at = upd._now() - 5000.0
		upd.look_again(0.0)
		r.append(upd.state)
		upd._stop_fetch()
		upd.headless_mode = "now"                # (--update-now asks even of a dev run)
		upd.state = "idle"
		upd.check()
		r.append(upd.state)
		upd._stop_fetch()
		upd.headless_mode = ""
		upd.state = "available"                  # (an answer that could never have come: still nothing to download)
		upd.release = {"build": 99, "asset": {"name": "Frostbreak-windows-build-99.zip", "size": 9, "url": "http://127.0.0.1:9/99.zip"}}
		upd.install()
		r.append(upd.state)
		upd._stop_fetch()
		upd.setup(which[1], game.path_join("Frostbreak.exe"))
		await process_frame
		await process_frame
		r.append(btn.summary())
		seen[which[0]] = r
		UpdateInstall.clear_stage(UpdateInstall.stage_dir(upd.target))
		holder.free()
		upd.free()
	ok(seen.steam == [false, "off", "off", "idle", "idle", "available", "nothing (hidden)"], "steam: no check, no button, no download (%s)" % [seen.steam])
	ok(seen.release == [true, "idle", "checking", "checking", "checking", "downloading", "nothing (hidden)"],
			"steam: the same build without the word checks and downloads as ever (%s)" % [seen.release])
	ok(_text(game.path_join("Frostbreak.exe")) == "MZ old" and FileAccess.file_exists(game.path_join("Frostbreak.exe.old")),
			"steam: the game's files are as they were")
	var mine := Net.stamp_build("43 %s 2026-12-26 3f2a9c01b7de steam" % c)
	var theirs := Net.stamp_build("44 %s 2026-12-27 000000000000" % c)
	var words := [Net.away_words(-1, false, mine, theirs), Net.away_words(-1, true, mine, theirs), Net.away_words(0, false, mine, theirs),
			Net.away_words(1, false, theirs, Net.read_build(mine))]
	ok(words.all(func(w): return String(w).contains("let Steam update the game") and not String(w).contains("UPDATE"))
			and Net.same_rules(mine, Net.stamp_build("43 %s 2026-12-26 3f2a9c01b7de" % c)),
			"steam: a join turned away for the version sends them to Steam, not to an UPDATE that isn't there; a release with the same rules plays with it (%s)" % [words])


func _release(tag: String, assets: Array, name: Variant = "Frostbreak build 44") -> String:
	return JSON.stringify({"tag_name": tag, "name": name, "target_commitish": "master",
			"html_url": "http://127.0.0.1:9/releases/tag/" + tag, "published_at": "2026-12-13T16:46:57Z",
			"body": "notes", "assets": assets})


func _asset(name: String, size: int, digest: Variant = null) -> Dictionary:
	return {"name": name, "size": size, "digest": digest, "browser_download_url": "http://127.0.0.1:9/download/" + name}


func _release_json() -> void:
	var sha := "fde04f2870dc8182a60574ca4a12754bac607c28bc73996e9d3040f6b3616911"
	var rel := Updater.parse_release(_release("build-44", [
			_asset("Frostbreak-Setup.exe", 80000000, "sha256:" + "ee".repeat(32)),   # (#350: the installer, never taken)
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
	ok(rel.assets.size() == 2 and Updater.parse_release(_release("build-44", [_asset("Frostbreak-Setup.exe", 9)])).asset.is_empty(),
			"release: the installer is never the updater's download, not even alone (#350)")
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
	ok(range(0, 14).all(func(r): return not Updater.net_words(r).contains("GitHub")), "network failures never speak of GitHub (#350)")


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
	# ... and, in the folder the installer makes (#350), the installer's own uninstaller.
	var game := _folder("win user/AppData/Local/Programs/Frostbreak", {"Frostbreak.exe": "MZ old exe",
			"steady_locale.dll": "MZ old dll", "README.txt": "old readme", "my notes.txt": "mine",
			"unins000.exe": "MZ uninstaller", "unins000.dat": "its list"})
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
			and _sorted(DirAccess.get_files_at(game)) == ["Frostbreak.exe", "README.txt", "my notes.txt", "steady_locale.dll",
			"unins000.dat", "unins000.exe"] and _text(game.path_join("unins000.exe")) == "MZ uninstaller",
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
	ok(seen.available.begins_with("UPDATE / ") and seen.available.contains("95 MB")
			and seen.downloading.begins_with("DOWNLOADING 50% / 48 MB of 95 MB") and seen.installing.begins_with("PUTTING IT IN PLACE")
			and seen.failed.begins_with("TRY AGAIN / ") and seen.failed.contains("nothing came for 30 s")
			and seen.failed.contains("as it was"), "menu: UPDATE, its progress, and a failure in plain words (%s)"
			% [seen])
	# #350: it fits: the whole front menu on the screen, the longest of its words beside the menu's column and not over it,
	# and up from PLAY reaches it (a gamepad, the arrows), PLAY keeping the focus until then.
	root.size = Vector2i(1600, 900)
	await process_frame
	var play: Button = menus._buttons["play"]
	var page := Rect2(0, 0, 1600, 900)
	var over := []
	for st in ["available", "downloading", "failed"]:
		upd.state = st
		upd.message = "The download stopped (nothing came for 30 s). Check the internet connection and try again." if st == "failed" else ""
		for i in 4:
			await process_frame
		var all := btn.get_global_rect()
		var column := (menus._front_text.get_parent().get_parent() as Control).get_global_rect()   # (title to last line)
		all = all.merge(column)
		if not page.encloses(all) or btn.get_global_rect().intersects(column):
			over.append("%s: %s in %s, the prompt %s" % [st, all, page, btn.get_global_rect()])
	ok(over.is_empty() and menus.state().focus == "play" and play.find_valid_focus_neighbor(SIDE_TOP) == btn.button
			and btn.button.find_valid_focus_neighbor(SIDE_BOTTOM) == play,
			"menu: the prompt fits on the front menu, up from PLAY reaches it, and it takes no focus by itself (%s; %s; %s)" % [over,
			btn.get_global_rect(), menus.state().focus])
	upd.state = "none"
	upd.updated = true
	await process_frame
	ok(btn.summary() == "(no button) / You're on the new version now (build 43).", "menu: after an update it says so (%s)" % btn.summary())
	await process_frame
	ok(play.focus_neighbor_top == NodePath(), "menu: without its button there's nothing up from PLAY to get stuck on")
	upd.updated = false
	# Installed: the restart waits until the front menu shows, then comes once.
	menus.show_screen("")
	upd.message = "The new version is in (build 44). It starts now."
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
	ok(hidden_restarts == 0 and upd.restarts == 1 and waited >= 1000 and btn.summary().begins_with("STARTING AGAIN"),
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
	upd.message = "The new version is in (build 44). Quit, then start Frostbreak again from Steam to play it."
	upd.state = "done"
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 2000:
		await process_frame
	ok(upd.enabled() and not upd.restarts_itself() and avail.begins_with("UPDATE / ") and avail.contains("from Steam")
			and btn.summary().begins_with("QUIT TO FINISH / The new version is in (build 44)") and upd.restarts == 0,
			"deck menu: UPDATE says it ends in Steam, and once installed the button asks to quit; no restart (%s | %s)"
			% [avail, btn.summary()])
	menus.queue_free()
	upd.queue_free()
	await process_frame


# --- looking for updates (#350) ---

## An updater whose checks go nowhere (this PC's port 9): only when it asks matters.
func _asker(name: String) -> Updater:
	var upd := Updater.new()
	upd.name = name
	upd.dry_run = true
	root.add_child(upd)
	upd.api_url = "http://127.0.0.1:9/latest.json"
	upd.setup({"build": 43, "commit": "90a5b1f", "date": "2026-12-12"}, _folder("asker", {"Frostbreak.exe": "MZ"}).path_join("Frostbreak.exe"))
	upd.set_process(false)
	upd.asks = true
	return upd


## Puts the updater in a state, its last check `ago` s back, with no request under way.
func _at(upd: Updater, state: String, ago: float) -> void:
	upd._stop_fetch()
	upd.state = state
	upd.wanted = false
	upd._ask_at = -1.0
	upd._checked_at = upd._now() - ago


func _checks() -> void:
	var upd := _asker("Updater")
	var menus := Menus.new()
	root.add_child(menus)
	var got := []
	# [screen, state, seconds since the last check] -> the front menu has it ask again only when it's up and it's time
	for c in [["front", "none", 1300.0], ["front", "none", 900.0], ["", "none", 5000.0], ["lobby", "none", 5000.0],
			["front", "error", 1300.0], ["front", "available", 5000.0], ["front", "done", 5000.0]]:
		menus.show_screen(c[0])
		_at(upd, c[1], c[2])
		upd.dry_run = true
		await process_frame
		await process_frame
		got.append(upd.state == "checking")
	ok(got == [true, false, false, false, true, false, false],
			"checks: the front menu asks again after %d min, also when the last try failed; not sooner, not from a match or the join screen, not over an offer (%s)"
			% [roundi(Updater.RECHECK / 60.0), got])
	ok(3600.0 / Updater.RECHECK <= 6 and 3600.0 / Updater.ASK_GAP <= 30, "checks: far under GitHub's 60 an hour")
	# A join turned away: at once when the last check is a while back, else as soon as it is.
	_at(upd, "none", 130.0)
	upd.look_again(Updater.ASK_GAP)
	var at_once := upd.state == "checking"
	_at(upd, "none", 119.0)
	upd.look_again(Updater.ASK_GAP)
	var put_off := upd.state == "none"
	menus.show_screen("lobby")
	upd.set_process(true)
	await create_timer(1.3).timeout
	var then := upd.since_check() < 1.0
	ok(at_once and put_off and then, "checks: a join turned away asks at once, or 2 minutes after the last check (%s)"
			% [[at_once, put_off, then]])
	# ... but never in the middle of a match: once the menus are back.
	menus.show_screen("")
	_at(upd, "none", 500.0)
	upd.look_again(Updater.ASK_GAP)
	await process_frame
	await process_frame
	var in_match := upd.state
	menus.show_screen("lobby")
	await process_frame
	await process_frame
	ok(in_match == "none" and upd.since_check() < 1.0, "checks: none during a match; the one put off comes with the join screen (%s, %s)"
			% [in_match, upd.state])
	upd.set_process(false)
	_at(upd, "none", 5000.0)
	upd.asks = false
	upd.look_again(0.0)
	upd.asks = true
	upd.mine = {}
	upd.look_again(0.0)
	ok(upd.state == "none", "checks: never by itself headless or in a dev run")
	upd.mine = {"build": 43, "commit": "90a5b1f"}
	# UPDATE on an answer that's 10 minutes old: looked up again first (that release may be deleted by now).
	menus.show_screen("front")
	_at(upd, "available", 600.0)
	upd.release = {"build": 44, "asset": {"name": "Frostbreak-windows-build-44.zip", "size": 9, "url": "http://127.0.0.1:9/44.zip"}}
	await process_frame
	var btn := get_first_node_in_group("update_button") as UpdateButton
	btn.press()
	var first := upd.state == "checking" and upd.wanted and upd._step == "api"
	await process_frame
	await process_frame
	var says := btn.summary()
	upd._stop_fetch()
	upd.release = Updater.parse_release(_release("build-45", [_asset("Frostbreak-windows-build-45.zip", 12)]))
	upd._judge()
	ok(first and says.begins_with("ONE MOMENT") and upd.state == "downloading" and upd._step == "download"
			and upd._url.ends_with("build-45.zip"),
			"checks: UPDATE on an old answer looks up the newest release first, then gets that one (%s, %s)" % [says, upd._url])
	# The look-up fails (GitHub's 60 an hour are used up): the version it knew is downloaded all the same, once.
	_at(upd, "available", 600.0)
	btn.press()
	upd._stop_fetch()
	upd._on_done(HTTPRequest.RESULT_SUCCESS, 403, PackedStringArray(), PackedByteArray())
	var anyway := [upd.state, upd._step, upd._url.get_file(), upd.wanted]
	upd._stop_fetch()
	upd._downloaded(HTTPRequest.RESULT_SUCCESS, 404)
	ok(anyway == ["downloading", "download", "Frostbreak-windows-build-45.zip", false] and upd.state == "failed"
			and upd.message.contains("404"), "checks: no answer to the look-up, so the version it knew is fetched; gone too, it says so and stops (%s, %s)"
			% [anyway, upd.message])
	_at(upd, "failed", 1.0)
	upd.release = {}
	btn.press()
	upd._stop_fetch()
	upd._check_failed(Updater.net_words(HTTPRequest.RESULT_CANT_CONNECT))
	ok(upd.state == "failed" and not upd.wanted and upd.message.contains("connect"),
			"checks: TRY AGAIN without a connection and with no version known says so and stays")
	upd._stop_fetch()
	UpdateInstall.clear_stage(UpdateInstall.stage_dir(upd.target))
	menus.queue_free()
	upd.queue_free()
	await process_frame


# --- online: which games can play each other (#350) ---

func _online_versions() -> void:
	var a := "90a5b1facfb3d401188f2de8aed0e50a9c0ba4a5"
	var b := "0e2e".repeat(10)
	# An exported game's stamp as the game online play knows it: the commit is the commit, not the build number.
	var st := Net.stamp_build("428 %s 2026-12-17 3f2a9c01b7de\n" % a)
	ok(st == {"commit": a, "build": "428", "rules": "3f2a9c01b7de", "dev": false} and Net.stamp_build("").is_empty()
			and Net.stamp_build("428 %s 2026-12-17" % a).rules == "", "online: a build's stamp gives its commit, number and fingerprint (%s)" % st)
	# A checkout: the fingerprint of its files, the same word as tools/rules_print.py's.
	var t0 := Time.get_ticks_msec()
	var mine := Net.build_id()
	var took := Time.get_ticks_msec() - t0
	var out := []
	var code := OS.execute("python", [ProjectSettings.globalize_path("res://tools/rules_print.py"), "--list"], out)
	var said := String(out[0]).replace("\r\n", "\n").split("\n", false) if not out.is_empty() else PackedStringArray()
	ok(code == 0 and said.size() > 10 and mine.rules == said[0] and String(mine.rules).length() == 12 and mine.dev
			and String(mine.commit).length() == 40 and took < 1500,
			"online: a checkout's fingerprint is the word tools/rules_print.py puts in a build (%s, %s; %d ms)"
			% [mine.get("rules"), said[0] if not said.is_empty() else "python said nothing", took])
	# ... line ends don't count, a word changed in the rules does, uncommitted or not, and a document doesn't.
	var copy := _root.path_join("checkout")
	for rel in said.slice(1):
		DirAccess.make_dir_recursive_absolute(copy.path_join(rel).get_base_dir())
		DirAccess.copy_absolute(ProjectSettings.globalize_path("res://" + rel), copy.path_join(rel))
	var words := [Net.rules_print(copy)]
	var sim := copy.path_join("scripts/sim/puck.gd")
	var text := FileAccess.get_file_as_string(sim).replace("\r\n", "\n")
	for v in [text, text.replace("\n", "\r\n"), text + "const MORE := 1\n"]:
		var f := FileAccess.open(sim, FileAccess.WRITE)
		f.store_buffer(String(v).to_utf8_buffer())
		f.close()
		words.append(Net.rules_print(copy))
	var doc := FileAccess.open(copy.path_join("scripts/sim/notes.md"), FileAccess.WRITE)
	doc.store_string("words")
	doc.close()
	words.append(Net.rules_print(copy))
	ok(words[0] == mine.rules and words[1] == words[0] and words[2] == words[0] and words[3] != words[0] and words[4] == words[3]
			and Net.rules_print(_root.path_join("nowhere")) == "",
			"online: the fingerprint ignores line ends and documents, and a changed rule changes it (%s)" % [words])
	# What the list covers: a folder's own scripts only, so there may be none deeper; and the sim's ticks are 1/60 s.
	var deeper := []
	for item: String in Net.RULES:
		if item.ends_with("/"):
			for d in DirAccess.get_directories_at("res://" + item):
				deeper.append(item + d)
	ok(deeper.is_empty() and ["scripts/sim/", "scripts/net/", "scripts/game.gd", "scripts/settings.gd", "scripts/view/ui_text.gd"].all(
			func(p): return p in Net.RULES) and Engine.physics_ticks_per_second == 60,
			"online: the fingerprint's list has what both ends share, and no folder in it has folders it would miss (%s)" % [deeper])
	# Who plays with whom.
	var exported := Net.stamp_build("428 %s 2026-12-17 %s" % [b, mine.rules])
	var other := Net.stamp_build("431 %s 2026-12-17 000000000000" % a)
	ok(Net.same_rules(mine, exported) and Net.same_rules(exported, mine) and not Net.same_rules(mine, other)
			and not Net.same_rules(other, exported), "online: the same rules play together whatever the commits; other rules don't")
	ok(Net.same_rules(Net.stamp_build("428 %s 2026-12-17" % a), {"commit": a, "build": "", "rules": mine.rules})
			and not Net.same_rules(Net.stamp_build("428 %s 2026-12-17" % b), {"commit": a, "rules": mine.rules})
			and Net.same_rules({}, mine), "online: without a fingerprint on both sides the commits decide, as before")
	# Messages from older games, and from anything at all.
	var old := Net.read_build({"commit": "380", "build": a})
	ok(old.commit == a and old.build == "380" and old.rules == "" and Net.read_build({"commit": a, "build": ""}).commit == a
			and Net.read_build(7).is_empty() and Net.read_build({"commit": 5, "build": [], "dev": "yes", "rules": "x".repeat(900)})
			== {"commit": "", "build": "", "dev": false, "rules": "x".repeat(64)},
			"online: an older game's HELLO still reads (its build and commit the wrong way round), and junk does no harm")
	ok(Net.older(exported, 49, other, 49) == -1 and Net.older(other, 49, exported, 49) == 1
			and Net.older(other, 49, exported, 50) == -1 and Net.older(mine, 49, exported, 49) == 0
			and Net.older(exported, 49, {}, -1) == 0, "online: whose game is older: the online version, then the build number")
	var said_all := [Net.away_words(-1, false, exported, other), Net.away_words(1, false, other, exported),
			Net.away_words(-1, true, exported, other), Net.away_words(1, true, mine, exported)]
	ok(said_all[0] == "Your game is older than the host's. Go back to the front menu and press UPDATE."
			and said_all[1].begins_with("The host's game is older than yours. Ask the host to") and said_all[1].contains("press UPDATE")
			and said_all[2].contains("your game is older than theirs") and said_all[3].contains("their game is older than yours")
			and said_all[3].contains("isn't out yet") and not Net.away_words(-1, false, mine, exported).contains("UPDATE"),
			"online: both people are told whose game is older and what to do (%s)" % [said_all])


## The game as the menus need it here: its net, and nothing else.
class StubGame extends Node:
	var players := []
	var net: Net
	func show_class_stage(_up: bool) -> void:
		pass
	func swallow() -> void:
		pass


func _turned_away() -> void:
	var upd := _asker("Updater")
	var game := StubGame.new()
	game.net = Net.new()   # (not in the tree: nothing of its own runs)
	root.add_child(game)
	var menus := Menus.new()
	menus.game = game
	root.add_child(menus)
	menus.show_screen("join")
	await process_frame
	var net := game.net
	var b428 := Net.stamp_build("428 %s 2026-12-17 111111111111" % "a".repeat(40))
	var b431 := Net.stamp_build("431 %s 2026-12-17 222222222222" % "b".repeat(40))
	net.turned_away = {"side": -1, "mine": b428, "theirs": b431}
	net.status = Net.away_words(-1, false, b428, b431)
	net.status_bad = true
	var seen := {}
	var offers := []
	for st in ["checking", "none", "error", "available"]:
		_at(upd, st, 0.0)
		upd.release = {"build": 44, "asset": {"name": "Frostbreak-windows-build-44.zip", "size": 9, "url": "http://127.0.0.1:9/44.zip"}}
		await process_frame
		await process_frame
		seen[st] = menus.state().join_status
		offers.append(menus._join_update.is_visible_in_tree())
	ok(seen.values().all(func(s): return String(s).begins_with("Your game is older than the host's. "))
			and seen.checking.contains("Looking for the update") and seen.none.contains("isn't out yet")
			and seen.available.contains("Press UPDATE") and offers == [false, false, false, true]
			and menus.state().focus == "join_update",
			"join screen: turned away, it says the game is older and what's being done; with an update out UPDATE is there and in focus (%s, focus %s)"
			% [seen, menus.state().focus])
	menus.press("join_update")
	ok(menus.screen == "front" and upd.state == "downloading", "join screen: one press of UPDATE is the front menu's UPDATE (%s, %s)"
			% [menus.screen, upd.state])
	# The host's game is the older one: no UPDATE here, the host's the one to press it.
	_at(upd, "available", 0.0)
	net.turned_away = {"side": 1, "mine": b431, "theirs": b428}
	menus.show_screen("join")
	await process_frame
	await process_frame
	var host_old: String = menus.state().join_status
	# And hosting: the join screen's line says somebody couldn't get in.
	menus.update_online({"role": "host", "line": "HOSTING", "sub": "Nobody online yet."})
	var host_sees := menus._lobby_online_sub.text
	# The host's game is the older one: what it says goes by what the updater knows.
	var host_says := {}
	for st in ["checking", "none", "available"]:
		upd.state = st
		host_says[st] = Menus.host_words({"side": -1, "mine": b428, "theirs": b431}, upd)
	ok(host_says.checking.contains("Looking for the update") and host_says.none.contains("isn't out yet")
			and not host_says.none.contains("UPDATE") and host_says.available.contains("press UPDATE"),
			"join screen: a host with the newest version out isn't sent to an UPDATE that isn't there (%s)" % [host_says])
	net.turned_away = {}
	menus.update_online({"role": "host", "line": "HOSTING", "sub": "Nobody online yet."})
	ok(host_old.begins_with("The host's game is older than yours.") and not menus._join_update.visible
			and host_sees.contains("their game is older") and menus._lobby_online_sub.text == "Nobody online yet.",
			"join screen: the host older: the words say so, no UPDATE; the host's own screen says it too ('%s' | '%s')"
			% [host_old, host_sees])
	# Both ends of a join turned away look for an update.
	menus.game = null   # (Net's own words go nowhere here)
	root.add_child(net)
	net.build = b428
	var looked := []
	_at(upd, "none", 5000.0)
	net._on_refused({"why": "x", "version": true, "proto": Net.PROTO, "build": b431})
	looked.append([upd.state, int(net.turned_away.get("side", 0))])
	_at(upd, "none", 5000.0)
	net.turned_away = {}
	net._peers[7] = {}
	net._on_hello(7, {"proto": Net.PROTO, "build": b431})
	looked.append([upd.state, int(net.turned_away.get("side", 0))])
	ok(looked == [["checking", -1], ["checking", -1]], "a join turned away: the friend's game and the host's each look for an update (%s)" % [looked])
	upd._stop_fetch()
	UpdateInstall.clear_stage(UpdateInstall.stage_dir(upd.target))
	menus.queue_free()
	await process_frame
	net.free()
	game.queue_free()
	upd.queue_free()
	await process_frame
