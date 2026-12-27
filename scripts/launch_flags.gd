class_name LaunchFlags
extends RefCounted
## The flags a game was started with, as the parts of the game that act on them may see them (#547). Run from the project's
## folder they all count: the checks and tools need them. An exported game, what friends play, keeps only those a player has a
## use for (PLAYER) and the few the release's own checks start it with (tools/installer/try_build.py, tools/update_check.py):
## whatever is for tests alone does nothing there. A new flag is for tests unless its name is added to PLAYER.
##
## The updater's (--update-..., scripts/updater.gd) and the play log's are read by those scripts themselves.
## `--as-release` makes a run from the folder keep to an exported game's (for the checks).

const PLAYER := ["--bots", "--quick", "--practice", "--sandbox", "--shooting", "--spot", "--checking", "--goalie", "--tips",
		"--passing", "--onetimers", "--watch", "--arena", "--ice", "--difficulty", "--announcer", "--icing", "--offside",
		"--host", "--join", "--port", "--bind", "--quit-after", "--no-steam"]


## Whether this is a game as friends have it.
static func released() -> bool:
	return not OS.has_feature("editor") or "--as-release" in OS.get_cmdline_user_args()


## The flags after `--` that count.
static func user() -> PackedStringArray:
	return pick(OS.get_cmdline_user_args(), released())


## ... and those straight on the command line too (play.bat passes them that way).
static func all() -> PackedStringArray:
	return pick(OS.get_cmdline_args() + OS.get_cmdline_user_args(), released())


## Which of `args` count. Pure.
static func pick(args: PackedStringArray, release: bool) -> PackedStringArray:
	if not release:
		return args
	var out := PackedStringArray()
	for a in args:
		if a.get_slice("=", 0) in PLAYER:
			out.append(a)
	return out


## Whether other PCs' stand-ins (--humans: a bot plays for a person) are let in: only in a run started for a check.
static func stand_ins() -> bool:
	return not released() and not OS.get_cmdline_user_args().is_empty()
