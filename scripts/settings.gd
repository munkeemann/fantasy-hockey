class_name Settings
extends RefCounted
## The player's settings: one table of values, kept in user://settings.cfg.
##
## Game calls begin() when it starts (defaults, then the file) and reads the values into the things they steer
## (Game.apply_settings). The menus change them with change(), which saves.
##
## Tests, tools and runs with user arguments (anything after `--`) never touch the file: begin() reads it only for a
## plain launch, and save() refuses to write otherwise (every such run plays with the defaults, or what it put()).

const PATH := "user://settings.cfg"
const DISPLAYS := ["windowed", "borderless"]
const DISPLAY_NAMES := {"windowed": "Window", "borderless": "Full screen"}
## #549, the VIDEO page (Graphics does what they say). "window_size": the window's, in pixels (full screen is the screen's own; the
## 3D picture's resolution there is "render_scale"). "fps_cap": frames a second at most.
const WINDOW_SIZES := ["1280x720", "1280x800", "1600x900", "1920x1080", "2560x1440"]
const FPS_CAPS := ["off", "30", "40", "60", "90", "120", "144", "165", "240"]
## What a Steam Deck starts with (on_deck) where a PC starts with SPEC's: its own chip is a small one and its screen shows 60 (or 90)
## frames a second, so anything over that only drains the battery. Claude's picks.
const DECK := {"quality": 2, "fps_cap": "60"}
## Practice's columns of controls on the HUD, "practice_keys" (#465): they fade a while after practice starts (the
## default), stay up, or are off. The HUD reads it.
const PRACTICE_KEYS := ["fade", "stay", "off"]
const PRACTICE_KEYS_NAMES := {"fade": "Fade away", "stay": "Stay", "off": "Off"}
## How the characters are drawn (#501, #503, Sean: "Make one option in the developer menu that switches out all of the skins at one
## time, instead of one button per character"): the low-poly models (Skins.DIR), the default since #527 (Sean: "Switch the default models from the original to low poly. Keep the option in the
## developer menu to swap them"), or the originals (Skins.ORIGINAL_DIR), which
## only the project has (#546): a release has no such row and draws low poly whatever its file says. It is how this PC draws everybody; nothing of it reaches the sim or another PC. (A person's own
## choice of clothes is a skin, Skins.TABLE.)
const MODELS := ["lowpoly", "original"]
const MODELS_MARK := "lowpoly_first"     # in the settings file: written since the low-poly models are the default (_models_of)
const MODELS_NAMES := {"original": "Original", "lowpoly": "Low poly"}
## The five soundtrack options, "music" 1-5 (scripts/audio.gd MUSIC, tools/make_music.py TRACKS, in that order).
## 1 is the owner's theme, the default (#250: "add this as the default option for the game music"); the others moved one
## on, so a file from before it is read through _theme_first.
const MUSIC_NAMES := ["Frostbreak Theme", "Folk rock", "War drums", "Celtic punk", "Castle rock"]
## The shooting modes, "shot_mode" 1-2 (#33, the owner: "make a setting to switch between shooting modes. Then make a
## new one where holding LT slows down how quickly you aim with RS, which makes it easier to make small adjustments").
## 1 Classic: the right stick aims at the same speed whatever LT does. 2 Precision: while LT is held (the power meter
## filling, or a one-timer readied), the right stick turns the camera at "precise_aim" of its speed. The mouse is
## unchanged in both: it is already as fine as the hand.
const SHOT_MODE_NAMES := ["Classic", "Precision"]
## Practice's drills, "drill" 1-7 (#35; chosen on the practice screen, not the settings screen): 1 Free skate (the
## whole rink, the puck, both goalies), 2 Shooting (from between the dots in front of the net, back there after each
## shot), 3 Checking (#87: three dummies to hit, scripts/sim/dummy_drill.gd), 4 Goalie (#103: the person in goal, a
## shooter firing from all over, scripts/sim/goalie_drill.gd), 5 Tip-ins, 6 Passing, 7 One-timers (#199: teammate
## dummies, scripts/sim/skill_drill.gd). The skater drills draw each shot's arc
## (scripts/view/shot_arc.gd).
const DRILL_NAMES := ["Free skate", "Shooting", "Checking", "Goalie", "Tip-ins", "Passing", "One-timers"]
## (Words in {} here, in SHOT_MODE_TEXT, DEV_TEXT, ORDER and DEVELOPER are the device in use: UiText.by_device, #465.)
const DRILL_TEXT := ["The whole rink, the puck and both goalies. Each shot's arc is drawn.",
		"From between the dots in front of the net, or the Spot below, back there after every shot. Arcs drawn.",
		"Three dummies to hit: one on the boards, one skating laps flat out, one at centre ice. They get back up.",
		"You in goal: a shooter fires from all over the zone. Saves and goals are counted.",   # #103
		"In the slot: a teammate shoots low from the point. Get your blade on it (the Monk tips; hold {shoot} to one-time it).",
		"Two teammates move each rep: pass to the one marked TARGET. Catches, misses and the pass's speed.",
		"A teammate passes across to you: hold {shoot} and it goes as the puck gets to you."]   # #199
## The arenas, "arena" 1-3 (#51, the owner: "Next, let's make a new arena. this is a rink in the middle of a giant tavern
## with two levels"): 1 Castle (scripts/view/rink_view.gd), 2 Tavern, the Rowdy Alehouse (scripts/view/tavern_view.gd),
## 3 Elven, the lantern galleries (#203, scripts/view/elven_view.gd; the owner: "i love the river running under the
## rink"). The ice, boards and nets are the same in all; only what stands round them changes. Game builds the chosen one
## (Game.build_arena; online the host's), and --arena=castle|tavern|elven picks one for a run.
const ARENA_NAMES := ["Castle", "Tavern", "Elven"]
## The ice, "ice" 1-4 (#185, the owner: "let's add all 3 and have the ice selectable in settings"): RinkView's looks,
## by ICE_LOOKS' keys (1 the painted ice of before #185, the default). Both arenas; online the host's; --ice=<key> picks
## one for a run. A change applies at once, mid-match too (only the ice's material changes; a client keeps the host's).
const ICE_NAMES := ["Classic", "Polished", "Worn", "Frozen lake"]
const ICE_KEYS := ["classic", "polished", "worn", "lake"]
## The bots' level, "difficulty" 1-4 (#271, Sean: "Add a button to select bot difficulty where the hardest difficulty is
## their current accuracy and lower the accuracy of each difficulty by 5%. Make steps expert (current accuracy), hard,
## normal, and easy."): Bot.LEVEL_NAMES, 1 Expert (the bots of before) to 4 Easy, each a little less
## accurate (Bot.AIM_ERROR). A fresh install starts on 3 Normal (#392, the owner, on onboarding defaults: "Yes"; Expert
## until then; a saved choice is kept). The join screen's BOTS plank and this row cycle it; online the host's; practice ignores it;
## --difficulty=expert|hard|normal|easy picks one for a run.
const DIFFICULTY_KEYS := ["expert", "hard", "normal", "easy"]
## The announcer, "announcer" 1-4 (#428, the owner: "let's add a few announcers. make sure each game has the same
## "announcer pack" with the same voices"): 1 the medieval English herald (the default: Claude's pick), 2 the Elvish one
## (made up, nobody understands it), 3 a random pack each match, 4 Off. A match keeps its pack to the end; online the
## host's pick (scripts/announcer.gd). Its volume is the Voices volume.
const ANNOUNCER_NAMES := ["Medieval English", "Elvish", "Random each match", "Off"]
const SHOT_MODE_TEXT := ["{The right stick aims at the same speed, {shoot} held or not.|A gamepad setting: its aim keeps its speed while a shot is held. The mouse never changes.}",
		"{Hold {shoot} and the right stick aims slower, for small adjustments before you let go.|A gamepad setting: its aim slows while a shot is held. The mouse never changes.}"]
## (Directional passing, "dir_pass", #52, went with #86: passing is A's now, always by the left stick, and LT only
## shoots. An old settings file's dir_pass is left alone and never read.)

## key -> {section, def, for numbers: lo, hi, step, for words: of (the choices)}. An int is a choice among lo..hi that wraps (music, sound set).
const SPEC := {
	"display": {"section": "video", "def": "windowed", "of": DISPLAYS},
	"window_size": {"section": "video", "def": "1600x900", "of": WINDOW_SIZES},   # #549, with the four under it
	"quality": {"section": "video", "def": 3, "lo": 1, "hi": 3},   # Graphics.LEVELS: Low, Medium, High (the game's look before #549)
	"render_scale": {"section": "video", "def": 1.0, "lo": 0.5, "hi": 1.0, "step": 0.05},
	"fps_cap": {"section": "video", "def": "off", "of": FPS_CAPS},
	"vsync": {"section": "video", "def": true},
	"arena": {"section": "video", "def": 1, "lo": 1, "hi": 3},   # ARENA_NAMES: which arena the matches are played in
	"ice": {"section": "video", "def": 1, "lo": 1, "hi": 4},     # ICE_NAMES: the ice's look (#185)
	"difficulty": {"section": "gameplay", "def": 3, "lo": 1, "hi": 4},   # Bot.LEVEL_NAMES: the bots' level (#271; Normal, #392)
	"cam_sens": {"section": "controls", "def": 1.0, "lo": 0.2, "hi": 3.0, "step": 0.1},
	"invert_y": {"section": "controls", "def": false},
	# #109, the owner: "add a toggle for puck cam on L3. I keep hitting it by accident." Off by default (Claude's pick,
	# for that reason): L3 does nothing; F on the keyboard toggles the puck cam either way (Controls.l3_cam).
	"l3_puck_cam": {"section": "controls", "def": false},
	# #394, the owner: "Yes, definitely add rumble and more sounds for in-game clarity". Rumble.RUMBLE_NAMES: 1 Off,
	# 2 Light (half strength), 3 Full (the default: Claude's pick); only this PC's people's own pads (scripts/view/rumble.gd).
	"rumble": {"section": "controls", "def": 3, "lo": 1, "hi": 3},
	"cam_kick": {"section": "controls", "def": 3, "lo": 1, "hi": 3},   # #572: how much a hit or your own shot moves your camera: 1 Off, 2 Light, 3 Full
	"hit_stop": {"section": "controls", "def": true},   # #485, #572: a big hit's bodies hang an instant (HitStop)
	"practice_keys": {"section": "controls", "def": "fade", "of": PRACTICE_KEYS},   # #465: PRACTICE_KEYS_NAMES
	"master_vol": {"section": "audio", "def": 0.8, "lo": 0.0, "hi": 1.0, "step": 0.1},
	"music": {"section": "audio", "def": 1, "lo": 1, "hi": 5},       # which soundtrack option (MUSIC_NAMES)
	"music_vol": {"section": "audio", "def": 0.7, "lo": 0.0, "hi": 1.0, "step": 0.1},
	"music_list": {"section": "audio", "def": 2, "lo": 1, "hi": 99},   # which list of tracks "music" counts in (2: the theme first)
	"music_pick": {"section": "audio", "def": 0, "lo": 0, "hi": 9999999999},   # when the design page's soundtrack pick last came in (SoundPicks)
	"sound_set": {"section": "audio", "def": 1, "lo": 1, "hi": 4},   # which take of every sound effect plays
	"sfx_vol": {"section": "audio", "def": 0.9, "lo": 0.0, "hi": 1.0, "step": 0.1},
	"voices_vol": {"section": "audio", "def": 0.9, "lo": 0.0, "hi": 1.0, "step": 0.1},   # #246: what the skaters say (0 off)
	"announcer": {"section": "audio", "def": 1, "lo": 1, "hi": 4},   # #428: ANNOUNCER_NAMES
	"net_port": {"section": "online", "def": 7777, "lo": 1024, "hi": 65535},   # online play: the port to host on and join
	# #536 (Sean: "my controller doesn't seem to be working"): Steam (SteamLink) only for who turns it on. Until Frostbreak has its
	# own number on Steam it is there as Spacewar, and Steam then puts Spacewar's layout on the pad: the game gets nothing from it.
	"steam": {"section": "online", "def": false},
	"shot_mode": {"section": "developer", "def": 1, "lo": 1, "hi": 2},   # SHOT_MODE_NAMES
	"drill": {"section": "practice", "def": 1, "lo": 1, "hi": 7},   # DRILL_NAMES (the practice screen)
	"tut_hint": {"section": "practice", "def": true},   # #398: the front menu points a new player at the tutorial till it's opened
	"precise_aim": {"section": "developer", "def": 0.4, "lo": 0.1, "hi": 0.9, "step": 0.05},   # Precision: RS speed, LT held
	# #107, the owner: "add icing and offsides as toggles in developer settings". Both off by default: the arcade game.
	"icing": {"section": "developer", "def": false},
	"offside": {"section": "developer", "def": false},
	# #169, the owner: "make a developer mode toggle that turns on indicators for passing direction (an arrow coming from
	# the players skates), a shooting arc, and a small console showing logs relevant to the players experience". Off by
	# default; on, each person's own view gets them (scripts/view/dev_overlay.gd, dev_console.gd).
	"dev_overlays": {"section": "developer", "def": false},
	"models": {"section": "developer", "def": "lowpoly", "of": MODELS},   # MODELS_NAMES (#503)
	# #212, the owner: "make a developer toggle for "Easy passing" where it aims a the teammate nearest your LS input,
	# adjusting for their trajectory". On, this PC's people's passes on A (Match.easy_aim). On by default since #392 (the
	# owner's onboarding defaults: "Easy passing on"; off before, and a saved Off is kept).
	"easy_pass": {"section": "developer", "def": true},
	# #399, the owner: "Collect play logs from every friend who installs (ask first)". Off until the person answers the
	# ask on the first launch of a build that can send (LogShare.should_ask); the Settings row changes it. DEFAULTS
	# leaves both alone (KEEP): it's a privacy choice, not a setting to reset.
	"share_logs": {"section": "privacy", "def": false},
	"share_asked": {"section": "privacy", "def": false},
}
## Kept by DEFAULTS (reset): the person's answer about sharing match logs (#399).
const KEEP := ["share_logs", "share_asked"]
const ORDER := [["arena", "Arena"], ["ice", "Ice"], ["difficulty", "Bot difficulty"], ["cam_sens", "Camera sensitivity"], ["invert_y", "Invert Y"],
		["display", "Display"], ["window_size", "Window size"], ["quality", "Quality"], ["render_scale", "3D resolution"], ["fps_cap", "Frame limit"],
		["vsync", "V-sync"],   # #549
		["l3_puck_cam", "Puck cam on {{puck_cam}|gamepad {puck_cam}}"], ["rumble", "Rumble"], ["cam_kick", "Camera moves on hits"], ["hit_stop", "Freeze on big hits"], ["practice_keys", "Practice controls"],
		["master_vol", "Master volume"], ["music", "Music"], ["music_vol", "Music volume"], ["sound_set", "Sound set"],
		["sfx_vol", "Effects volume"], ["voices_vol", "Voices volume"], ["announcer", "Announcer"], ["net_port", "Online port (host and join)"],
		["steam", "Steam invites"],   # #536
		["share_logs", "Share match logs"]]   # #399
## The settings screen's pages (#465: 17 rows on one screen left them 30 units each, the words over their borders): the
## name on its tab and ORDER's rows on it. Every ORDER row is on one page (the flow check makes sure); PAGE_ROWS is the
## most a page may have.
const PAGES := [["GAME", ["arena", "ice", "difficulty"]],
		["CONTROLS", ["cam_sens", "invert_y", "l3_puck_cam", "rumble", "cam_kick", "hit_stop", "practice_keys"]],
		["VIDEO", ["display", "window_size", "quality", "render_scale", "fps_cap", "vsync"]],
		["SOUND", ["master_vol", "music", "music_vol", "sound_set", "sfx_vol", "voices_vol", "announcer"]],
		["ONLINE", ["net_port", "steam", "share_logs"]]]
const PAGE_ROWS := 7
## The line under the rows, and the ONLINE page's: what turning Steam on does to a gamepad (#536).
const PAGE_TEXT := "Saved as you change them.   F11 or Alt+Enter switches full screen at any time."
const STEAM_TEXT := "Steam invites can stop your gamepad. To get it back: off, then restart."
## The Developer page (DEVELOPER on the settings screen, #33): ways of playing being tried out.
const DEVELOPER := [["shot_mode", "Shooting mode"], ["precise_aim", "Precision aim {speed ({shoot} held)|(gamepad)}"], ["icing", "Icing"],
		["offside", "Offside"], ["easy_pass", "Easy passing"], ["dev_overlays", "Developer overlays"],
		["models", "Character models"]]
## What the Developer page says under its rows about icing and offside (#107), as set.
const RULES_TEXT := "Icing and offside: the real rules, simplified for 3v3 (never in practice; online, the host's)."
## ... and about the Developer overlays (#169).
const DEV_TEXT := "Developer overlays: the pass arrow, the shot's arc while {shoot} is held, and a log of your plays."
## Which side each person shoots from (#44, the owner: "Let players choose if they want to be left or right handed in
## the pregame screen"), by device: each device ("kb1", "pad0" ...) is a person. +1.0 right, -1.0 left; a device that
## never chose has no entry and plays each card's usual side (Match.usual_hand). The join screen and practice change it
## (set_hand); the file keeps it in its [hands] section. DEFAULTS on the settings screen leaves it alone.
const HANDS := "hands"
## Each person's skins (#361): by device, the skin they picked for a look ({look: skin}, Skins.TABLE's looks only); a
## look never picked wears its default. The join screen's class step and practice's Look row change it (set_skin); the
## file keeps it in its [skins] section, one key "<device>/<look>" each. DEFAULTS leaves it alone.
const SKINS := "skins"

static var values := {}
static var deck_test := -1               # tools: 1 as on a Steam Deck, 0 as not (-1: as it is)
static var hands := {}                   # device -> +1.0 / -1.0
static var skin_picks := {}              # device -> {look: skin} (#361)
static var saves := 0                    # how many times the file was written (for tools)


## Settings are kept only for a plain launch: no user args (tests, tools, --bots ...) and a real display.
static func keeps_file() -> bool:
	return OS.get_cmdline_user_args().is_empty() and DisplayServer.get_name() != "headless"


## Defaults, then the saved file (plain launches only).
static func begin() -> void:
	values.clear()
	hands.clear()
	skin_picks.clear()
	Binds.clear()
	for k in SPEC:
		values[k] = default_of(k)
	if not keeps_file():
		return
	var cf := ConfigFile.new()
	if cf.load(PATH) == OK:
		read(cf)


## The values from a settings file; what it doesn't have (one of before the setting) keeps its default.
static func read(cf: ConfigFile) -> void:
	for k in SPEC:
		var s: Dictionary = SPEC[k]
		if cf.has_section_key(s.section, k):
			values[k] = _fit(k, cf.get_value(s.section, k))
	if not cf.has_section_key("audio", "music_list"):
		values.music = _theme_first(int(values.music))
	values.models = _models_of(cf)
	read_hands(cf)
	read_skins(cf)
	Binds.read(cf)   # #550


## A Steam Deck (#549)? Steam says so to every game it starts there; else by its chip's name (the LCD one's, the OLED one's).
static func on_deck() -> bool:
	if deck_test >= 0:
		return deck_test == 1
	if OS.get_environment("SteamDeck") == "1":
		return true
	return OS.get_name() == "Linux" and (OS.get_processor_name().contains("Custom APU 0405")
			or OS.get_processor_name().contains("Custom APU 0932"))


static func default_of(key: String) -> Variant:
	return DECK[key] if DECK.has(key) and on_deck() else SPEC[key].def


## "music" from a settings file of before the theme (#250): 1 was the default and becomes the new one, the theme; a track
## somebody picked (2-4) is kept, at its new number.
static func _theme_first(old: int) -> int:
	return old + 1 if old > 1 else 1


## "models" from a settings file: one of before #527 has "original" in it whether its player chose that or not, so it gets the
## new default, once; what is picked after that is kept (save marks the file).
static func _models_of(cf: ConfigFile) -> String:
	if not cf.has_section_key("developer", MODELS_MARK):
		return SPEC.models.def
	return _fit("models", cf.get_value("developer", "models", SPEC.models.def))


static func val(key: String) -> Variant:
	if values.is_empty():
		for k in SPEC:
			values[k] = default_of(k)
	return values[key]


## A value of the key's type, inside its range (a bad one becomes the default).
static func _fit(key: String, v: Variant) -> Variant:
	var s: Dictionary = SPEC[key]
	var def: Variant = default_of(key)
	if def is bool:
		return bool(v) if (v is bool or v is int) else def
	if def is int:
		return clampi(int(v), int(s.lo), int(s.hi)) if (v is int or v is float) else def
	if def is String:
		return v if (v is String and v in s.of) else def
	if not (v is float or v is int):
		return def
	return snappedf(clampf(float(v), float(s.lo), float(s.hi)), 0.01)


## Sets a value without saving (flags, tools). Returns true when it changed.
static func put(key: String, v: Variant) -> bool:
	v = _fit(key, v)
	if val(key) == v:
		return false
	values[key] = v
	return true


## A person changed a setting: sets it and saves.
static func change(key: String, v: Variant) -> bool:
	if not put(key, v):
		return false
	save()
	return true


## Writes the file (plain launches only); returns whether it wrote.
static func save() -> bool:
	if not keeps_file():
		return false
	var cf := ConfigFile.new()
	for k in SPEC:
		cf.set_value(SPEC[k].section, k, val(k))
	cf.set_value("developer", MODELS_MARK, true)
	write_hands(cf)
	write_skins(cf)
	Binds.write(cf)
	if cf.save(PATH) != OK:
		push_warning("settings: can't write %s" % PATH)
		return false
	saves += 1
	return true


static func reset() -> void:
	for k in SPEC:
		if not k in KEEP:
			put(k, default_of(k))
	save()


# --- each device's buttons (#550) ---

## A person put `code` on an action (ButtonsView): Binds.assign's answer, saved. cam_on: that was the gamepad's puck cam, which is off
## till somebody wants it (#109), so picking its button turns it on.
static func set_button(dev: String, action: String, slot: int, code: String) -> Dictionary:
	var got := Binds.assign(dev, action, slot, code)
	got["cam_on"] = bool(got.ok) and action == "puck_cam" and Binds.is_pad(dev) and put("l3_puck_cam", true)
	if got.ok:
		save()
	return got


static func clear_button(dev: String, action: String) -> void:
	if Binds.clear_second(dev, action):
		save()


static func reset_buttons(dev: String) -> void:
	Binds.reset(dev)
	save()


# --- each person's hand (#44) ---

## The side this device's person chose to shoot from: +1.0 right, -1.0 left, 0.0 never chose (the card's usual side).
static func hand(dev: String) -> float:
	return float(hands.get(dev, 0.0))


## A person picked a side (the join screen, practice): kept for next time (saved, plain launches only). True when it
## changed.
static func set_hand(dev: String, side: float) -> bool:
	if dev == "" or side == 0.0 or hand(dev) == signf(side):
		return false
	hands[dev] = signf(side)
	save()
	return true


## The hands into the file's [hands] section (save; tools check the round trip in memory).
static func write_hands(cf: ConfigFile) -> void:
	for dev in hands:
		cf.set_value(HANDS, String(dev), float(hands[dev]))


## The hands from the file's [hands] section (begin): a bad entry is left out (that device never picked).
static func read_hands(cf: ConfigFile) -> void:
	if not cf.has_section(HANDS):
		return
	for dev in cf.get_section_keys(HANDS):
		var h: Variant = cf.get_value(HANDS, dev)
		if (h is float or h is int) and absf(float(h)) > 0.5:
			hands[dev] = signf(float(h))


# --- each person's skins (#361) ---

## The skins this device's person picked, {look: skin} (a copy; empty: never picked, every look its default).
static func skins_of(dev: String) -> Dictionary:
	return (skin_picks.get(dev, {}) as Dictionary).duplicate()


## A person picked `skin` for `look` (the join screen, practice): kept for next time (saved, plain launches only). True
## when it changed. Only a look of Skins.TABLE and one of its skins.
static func set_skin(dev: String, look: String, skin: String) -> bool:
	if dev == "" or Skins.clean({look: skin}).is_empty() or String(skins_of(dev).get(look, "")) == skin:
		return false
	var d := skins_of(dev)
	d[look] = skin
	skin_picks[dev] = d
	save()
	return true


## Every device's picks, as another PC sent or the host kept them (a client keeping its own people's for next time).
static func set_skins(dev: String, picks: Variant) -> bool:
	var changed := false
	var d := Skins.clean(picks)
	for look in d:
		if String(skins_of(dev).get(look, "")) != String(d[look]):
			var mine := skins_of(dev)
			mine[look] = d[look]
			skin_picks[dev] = mine
			changed = true
	if changed:
		save()
	return changed


## The skins into the file's [skins] section (save).
static func write_skins(cf: ConfigFile) -> void:
	for dev in skin_picks:
		for look in skin_picks[dev]:
			cf.set_value(SKINS, "%s/%s" % [dev, look], String(skin_picks[dev][look]))


## The skins from the file's [skins] section (begin): an entry that isn't a skin of its look is left out.
static func read_skins(cf: ConfigFile) -> void:
	if not cf.has_section(SKINS):
		return
	for key in cf.get_section_keys(SKINS):
		var dev := String(key).get_slice("/", 0)
		var look := String(key).get_slice("/", 1)
		var d := Skins.clean({look: cf.get_value(SKINS, key)})
		if dev != "" and not d.is_empty():
			var mine := skins_of(dev)
			mine.merge(d, true)
			skin_picks[dev] = mine


# --- the window ---

static func window_mode_for(display: String) -> int:
	return DisplayServer.WINDOW_MODE_FULLSCREEN if display == "borderless" else DisplayServer.WINDOW_MODE_WINDOWED


## Puts the window in the saved mode (nothing under the headless display). sized: a person just picked the window's size; without
## it a window of the usual size is left as it stands (it may have been dragged larger).
static func apply_display(sized := false) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode := window_mode_for(val("display"))
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)
	if mode == DisplayServer.WINDOW_MODE_WINDOWED and (sized or val("window_size") != SPEC.window_size.def):
		var room := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
		var box := window_box(window_size(), room)
		DisplayServer.window_set_size(box.size)
		DisplayServer.window_set_position(box.position)


static func window_size() -> Vector2i:
	var s := String(val("window_size"))
	return Vector2i(int(s.get_slice("x", 0)), int(s.get_slice("x", 1)))


## Where a window of `want` goes on a screen with `room` (without the task bar): in the middle, and no larger than it.
static func window_box(want: Vector2i, room: Rect2i) -> Rect2i:
	var s := Vector2i(mini(want.x, room.size.x), mini(want.y, room.size.y))
	return Rect2i(room.position + (room.size - s) / 2, s)


## F11 / Alt+Enter.
static func toggle_fullscreen() -> String:
	change("display", "borderless" if val("display") == "windowed" else "windowed")
	apply_display()
	return val("display")


# --- how the menus show them ---

static func text_of(key: String) -> String:
	var v: Variant = val(key)
	match key:
		"models":
			return MODELS_NAMES.get(v, str(v))
		"display":
			return DISPLAY_NAMES.get(v, str(v))
		"window_size":
			return String(v).replace("x", " x ")
		"quality":
			return String(Graphics.LEVELS[clampi(int(v) - 1, 0, Graphics.LEVELS.size() - 1)].name)
		"render_scale":
			return "%d%%" % roundi(v * 100.0)
		"fps_cap":
			return "None" if v == "off" else "%s a second" % v
		"practice_keys":
			return PRACTICE_KEYS_NAMES.get(v, str(v))
		"cam_sens":
			return "%.1f x" % v
		"master_vol", "music_vol", "sfx_vol", "voices_vol":
			return "Off" if v <= 0.001 else "%d%%" % roundi(v * 100.0)
		"music":
			return "%d  %s" % [v, MUSIC_NAMES[clampi(int(v) - 1, 0, MUSIC_NAMES.size() - 1)]]
		"sound_set":
			return "Set %d" % v
		"announcer":
			return ANNOUNCER_NAMES[clampi(int(v) - 1, 0, ANNOUNCER_NAMES.size() - 1)]
		"cam_kick":
			return PlayerCam.KICK_NAMES[clampi(int(v) - 1, 0, PlayerCam.KICK_NAMES.size() - 1)]
		"rumble":
			return String(Rumble.RUMBLE_NAMES[clampi(int(v) - 1, 0, Rumble.RUMBLE_NAMES.size() - 1)])
		"arena":
			return ARENA_NAMES[clampi(int(v) - 1, 0, ARENA_NAMES.size() - 1)]
		"ice":
			return ICE_NAMES[clampi(int(v) - 1, 0, ICE_NAMES.size() - 1)]
		"difficulty":
			return String(Bot.LEVEL_NAMES[clampi(int(v) - 1, 0, Bot.LEVEL_NAMES.size() - 1)])
		"shot_mode":
			return SHOT_MODE_NAMES[clampi(int(v) - 1, 0, SHOT_MODE_NAMES.size() - 1)]
		"drill":
			return DRILL_NAMES[clampi(int(v) - 1, 0, DRILL_NAMES.size() - 1)]
		"precise_aim":
			return "%d%%" % roundi(v * 100.0)
		"net_port":
			return str(int(v))
	return "On" if v else "Off"


## The model this PC draws a look (or a skin) with: its original when the Developer page says so (MODELS) and it is here, else
## its low-poly one (always, in a release: #546).
static func model_of(look: String) -> String:
	if val("models") != "lowpoly" and Skins.built(look):
		return look
	var low := look + Skins.LOW
	return low if Skins.built(low) else look


## DEVELOPER's rows here: without Character models where there is only one kind of them (a release, #546).
static func developer_rows() -> Array:
	return DEVELOPER.filter(func(r): return r[0] != "models" or Skins.has_originals())


## The next value up or down (choices wrap, numbers stop at their ends).
static func stepped(key: String, dir: int) -> Variant:
	var s: Dictionary = SPEC[key]
	var v: Variant = val(key)
	if v is bool:
		return not v
	if v is String:
		return s.of[posmod((s.of as Array).find(v) + dir, (s.of as Array).size())]
	if key == "net_port":
		return clampi(int(v) + dir, int(s.lo), int(s.hi))   # a number, not a choice: it stops at its ends
	if v is int:
		return int(s.lo) + posmod(int(v) - int(s.lo) + dir, int(s.hi) - int(s.lo) + 1)
	return clampf(float(v) + dir * float(s.step), float(s.lo), float(s.hi))


## 0..1 along a number's range (-1 for choices and switches): the little bar under a setting.
static func fraction(key: String) -> float:
	var s: Dictionary = SPEC[key]
	if not s.has("lo") or s.def is int:
		return -1.0
	return inverse_lerp(float(s.lo), float(s.hi), float(val(key)))
