class_name Skins
extends RefCounted
## Skins (#361, the owner: "here's the new skin for goblin rogue. Make it so the player can select other skins, and make
## hers the default for now"): another model for a class in a faction. A skater's `look` ("greenskins_rogue") stays what
## the game plays it by (its abilities, passives, voice); its `skin` (Skater.skin) is the model drawn,
## built like any look (tools/skaters/build_all.py LOOKS). Its files: file().
##
## TABLE: a look with more than one skin, its skins in order, the first the default, each with the name the menus show.
## Every other look has one skin, itself, so nothing changes for it. A skin whose model this build hasn't got is
## skipped (the next one on the list is the default), so a branch without the model plays on with the ones it has.
##
## Who wears what: a person picks their skin on the join screen's class step (L / Y) or practice's Look row; it is kept
## per device and per look in the settings file's [skins] section (Settings.skin_picks); bots and the compendium wear
## the default. Game puts each skater's on it as the match is made (dress); online START's people carry each
## person's, and the snapshots and recorded matches carry Skater.skin (a file without it: the default).

## The low-poly models (<look>_lowpoly): what a release has, and what everybody sees unless the Developer page says otherwise.
const DIR := "res://assets/skaters/"
const LOW := "_lowpoly"
## The original models (<look>), one for each of those (#546, "Keep the original models out of releases"): in the project
## only, left out of every build (export_presets.cfg; tools/build_win.py stops one that has them).
const ORIGINAL_DIR := "res://assets/skaters_original/"
const NOWHERE := "res://assets/not_in_a_release/"      # (as_release: where a check finds none of them)
const TABLE := {
	"greenskins_rogue": [["greenskins_rogue_lass", "Goblin tavern lass"], ["greenskins_rogue", "Goblin cutpurse"]],
}

static var _there := {}        # skin -> this build can draw it (asked once)
static var _built := {}        # model -> its .glb is in this build (asked once)
static var _as_release := false


## A model's file: "realm_heavy_lowpoly" -> its .glb, or with `end` its ".json" or "_team0.jpg". It may not be there (built).
static func file(model: String, end: String = ".glb") -> String:
	return (DIR if model.ends_with(LOW) else (NOWHERE if _as_release else ORIGINAL_DIR)) + model + end


## Whether this very model is in this build (a release has no originals).
static func built(model: String) -> bool:
	if not _built.has(model):
		_built[model] = model != "" and ResourceLoader.exists(file(model))
	return bool(_built[model])


## Whether the original models are here to switch to: in the project, never in a release.
static func has_originals() -> bool:
	return not _as_release and DirAccess.dir_exists_absolute(ORIGINAL_DIR)


## Checks: from here on as in a release, the originals not there (true), or as in the project again.
static func as_release(on: bool) -> void:
	_as_release = on
	_there.clear()
	_built.clear()


## Whether this build can draw the skin: its low-poly model or its original.
static func exists(skin: String) -> bool:
	if not _there.has(skin):
		_there[skin] = built(skin) or built(skin + LOW)
	return bool(_there[skin])


## Every skin the table lists for `look`, models or not (the look itself when it has none listed).
static func listed(look: String) -> Array[String]:
	var out: Array[String] = []
	for e in TABLE.get(look, []):
		out.append(String(e[0]))
	if out.is_empty():
		out.append(look)
	return out


## The skins of `look` that can be worn in this build, the default first. Never empty: a look none of whose skins has a
## model keeps its own name (what it always drew).
static func of(look: String) -> Array[String]:
	var out: Array[String] = []
	for s in listed(look):
		if s == look or exists(s):
			out.append(s)
	if out.is_empty():
		out.append(look)
	return out


static func default_of(look: String) -> String:
	return of(look)[0]


## Whether a person has more than one to pick from.
static func has_choice(look: String) -> bool:
	return of(look).size() > 1


## The skin worn: `wanted` when it is one of the look's in this build, else the default.
static func pick(look: String, wanted: String) -> String:
	return wanted if wanted != "" and wanted in of(look) else default_of(look)


## The next (dir +1) or previous (-1) skin of the look after `current`, round and round.
static func step(look: String, current: String, dir: int) -> String:
	var all := of(look)
	var i := all.find(pick(look, current))
	return all[wrapi(i + (1 if dir >= 0 else -1), 0, all.size())]


## A skin's name for the menus ("Goblin tavern lass"); "" for a look with no table entry (it goes by UiText.look_name).
static func name_of(skin: String) -> String:
	for look in TABLE:
		for e in TABLE[look]:
			if String(e[0]) == skin:
				return String(e[1])
	return ""


## A person's picks ({look: skin}) from outside (the settings file, another PC): only looks in TABLE, each with one of
## its listed skins; anything else is dropped.
static func clean(v: Variant) -> Dictionary:
	var out := {}
	if not (v is Dictionary):
		return out
	for k in (v as Dictionary):
		var look := str(k)
		var s: Variant = v[k]
		if TABLE.has(look) and (s is String or s is StringName) and String(s) in listed(look):
			out[look] = String(s)
	return out


## Every skater's skin as a match is made (Game): a person's their pick (`people`: skater id -> {skin, ...}), anyone
## else's (bots) the default; a skin this build hasn't got, or another look's, is the default too (pick).
static func dress(m: Match, people: Dictionary) -> void:
	for s in m.skaters:
		var e: Variant = people.get(s.id)
		s.skin = pick(s.look, String((e as Dictionary).get("skin", "")) if e is Dictionary else "")


## For the logs: the eight skaters' skins, "a,b,c v d,e,f / g,h" (skaters 0-2, 3-5, then the goalies).
static func text(m: Match) -> String:
	var n := PackedStringArray()
	for s in m.skaters:
		n.append(s.drawn_skin())
	return "%s v %s / %s" % [",".join(n.slice(0, 3)), ",".join(n.slice(3, 6)), ",".join(n.slice(6, 8))]
