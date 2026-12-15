class_name SoundPicks extends RefCounted
## The owner's favourite sounds (#247: "listen to them, choose my favorite, and have that reflected in the game"), picked
## on the design page opened with design.bat and saved by tools/design_server.py to sound_picks.json in the project
## folder (never in git; a build has none). {"sfx": {"shot": 3}, "music": 2, "music_at": 1797370000, "voices_off": [...]}
##   sfx: sound -> the set (1-4) whose take always plays, whatever Settings' Sound set says
##   music: the soundtrack picked at music_at (unix s): put into Settings once, so a later change there wins
##   voices_off: voice files not to play
## Audio looks every second whether the file changed, so a running game follows. Headless runs (checks, tools) ignore it
## unless they name a file: --sound-picks=PATH.

static var sfx := {}
static var music := 0
static var music_at := 0
static var voices_off := {}
static var _seen := -1


static func path() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sound-picks="):
			return a.substr(14)
	return "" if DisplayServer.get_name() == "headless" else "res://sound_picks.json"


## Reads the file if it changed since last time; true when the picks are new. A missing or broken file: no picks.
static func refresh(from := path()) -> bool:
	var t := int(FileAccess.get_modified_time(from)) if from != "" and FileAccess.file_exists(from) else 0
	if t == _seen:
		return false
	_seen = t
	var was := [sfx, music, music_at, voices_off]
	var j := JSON.new()
	if t > 0 and j.parse(FileAccess.get_file_as_string(from)) != OK:
		return false   # half written: the next save is read
	take(j.data if t > 0 else {})
	return was != [sfx, music, music_at, voices_off]


static func take(d: Variant) -> void:
	var o: Dictionary = d if d is Dictionary else {}
	sfx = {}
	var s: Variant = o.get("sfx", {})
	if s is Dictionary:
		for k in s:
			if s[k] is float or s[k] is int:
				sfx[String(k)] = int(s[k])
	music = int(o.music) if o.get("music") is float else 0
	music_at = int(o.music_at) if o.get("music_at") is float else 0
	voices_off = {}
	var v: Variant = o.get("voices_off", [])
	if v is Array:
		for f in v:
			voices_off[String(f)] = true


## The set (0-3) that sound plays from: the pick, else the settings' one.
static func set_for(name: String, sound_set: int) -> int:
	var k := int(sfx.get(name, 0))
	return k - 1 if k >= 1 else sound_set


static func voice_off(file: String) -> bool:
	return voices_off.has(file)
