class_name Reports
extends RefCounted
## A report on somebody (#551), written down on this PC: a small text file with when, what was on, who (the name shown and the Steam
## id, if there is one) and why. It goes nowhere: where reports should go is the owners' to decide, and the screen says so
## before and after. `write` is the one place to add a sending to.

const DIR := "user://reports"
const WHY := ["Looks like cheating", "Spoils the game on purpose", "Offensive name", "Something else"]

static var dir := ""             # tests: this folder instead


static func folder() -> String:
	return dir if dir != "" else DIR


## The file's name, "": it couldn't be written. e: People's entry.
static func write(e: Dictionary, why: int, on: String) -> String:
	if DirAccess.make_dir_recursive_absolute(folder()) != OK:
		return ""
	var name := "report_%s" % Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var n := 1
	var file := name + ".txt"
	while FileAccess.file_exists(folder().path_join(file)):
		n += 1
		file = "%s_%d.txt" % [name, n]
	var f := FileAccess.open(folder().path_join(file), FileAccess.WRITE)
	if f == null or not f.store_string(text(e, why, on)):
		return ""
	return file


static func text(e: Dictionary, why: int, on: String) -> String:
	return "\n".join(["Frostbreak: a report, saved on this PC only. The game has not sent it to anyone.", "",
			"When:    %s" % Time.get_datetime_string_from_system(false, true),
			"During:  %s" % on,
			"Who:     %s%s" % [People.called(e), " (%s)" % e.tags if String(e.name) != "" and String(e.tags) != "" else ""],
			"Steam:   %s" % (str(e.sid) if e.sid > 0 else "not known (joined by address)"),
			"Why:     %s" % WHY[clampi(why, 0, WHY.size() - 1)],
			"Game:    build %s, online version %d" % [Net.build_text(Net.build_id()), Net.PROTO], ""])


## Shows the folder in the PC's own file window.
static func open_folder() -> void:
	if DisplayServer.get_name() != "headless":
		OS.shell_open(ProjectSettings.globalize_path(folder()))
