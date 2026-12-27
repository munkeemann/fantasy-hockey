class_name Binds
extends RefCounted
## Which button does what (#550, "Button remapping for keyboard and controller"): each action of a match, its usual buttons,
## and what each device's person changed. Every device has its own ("kb1", "pad0", "pad1"...), so two people on one PC each
## have theirs. Controls reads its device through codes(), UiText names the buttons through label(), ButtonsView (Settings,
## BUTTONS) changes them, and Settings keeps them in its file's [buttons] section, only what differs from the usual.
##
## A button is a short text: "k87" a key (by its place on the keyboard: Godot's physical keycode), "m1" a mouse button, "b0" a
## gamepad's button, "t4" a trigger (its axis). The keyboard has two places an action, a gamepad one.
##
## A clash is a swap: put Pass on Sprint's button and Sprint gets Pass's old one. So no two actions that can be used at the
## same time are ever on one button, and none is ever without. Buttons shared by actions that can't meet stay shared, as they
## always were: a skater's and a goalie's, a match's scoreboard and practice's puck back (`ctx`).
##
## The menus aren't here, on purpose: moving about, OK, back, pause (Esc, Start), the join screen's buttons are fixed in Controls,
## so whatever a person does on this screen, every menu still works and they can come back and undo it. Fixed too: both sticks
## and the mouse's aim (a stick can't be a button), and so a gamepad's saves in goal (the right stick; LT + RT follow
## Clear and Sprint).

const MATCH := 1      # a skater in a match
const PRACTICE := 2   # ... in practice
const GOAL_MATCH := 4   # in goal
const GOAL_PRACTICE := 8
const SKATER := MATCH | PRACTICE
const GOALIE := GOAL_MATCH | GOAL_PRACTICE
const ALL := SKATER | GOALIE

## id (Controls.held's name) -> what the screen calls it, when it is used (ctx), its usual keys (kb) and gamepad button (pad; none:
## the sticks do it). pad_ctx: when a gamepad uses it, where that differs (a goalie's five-hole is Clear and Sprint together).
const ACTIONS := {
	"skate_up": {"name": "Skate up", "ctx": ALL, "kb": ["k87"]},
	"skate_down": {"name": "Skate down", "ctx": ALL, "kb": ["k83"]},
	"skate_left": {"name": "Skate left", "ctx": ALL, "kb": ["k65"]},
	"skate_right": {"name": "Skate right", "ctx": ALL, "kb": ["k68"]},
	"shoot": {"name": "Shoot", "ctx": SKATER, "kb": ["m1", "k81"], "pad": ["t4"]},
	"pass_btn": {"name": "Pass / block", "ctx": ALL, "kb": ["k32"], "pad": ["b0"]},
	"sprint": {"name": "Sprint", "ctx": SKATER, "pad_ctx": ALL, "kb": ["k4194325"], "pad": ["t5"]},
	"body": {"name": "Body check", "ctx": SKATER, "kb": ["k69"], "pad": ["b9"]},
	"check": {"name": "Stick check / deke", "ctx": SKATER, "kb": ["m2"], "pad": ["b2"]},
	"stop": {"name": "Hockey stop", "ctx": SKATER, "kb": ["k4194326", "k67"], "pad": ["b1"]},
	"backward": {"name": "Backwards / dangle", "ctx": SKATER, "kb": ["k90", "m8"], "pad": ["b10"]},
	"ability": {"name": "Class ability", "ctx": SKATER, "kb": ["k86"], "pad": ["b3"]},
	"quick_turn": {"name": "Quick turn", "ctx": SKATER, "kb": ["k82", "m3"], "pad": ["b8"]},
	"puck_cam": {"name": "Puck cam", "ctx": SKATER, "kb": ["k70"], "pad": ["b7"]},
	"scores": {"name": "Scoreboard", "ctx": MATCH | GOAL_MATCH, "kb": ["k4194306"], "pad": ["b4"]},
	"fetch": {"name": "Puck back (practice)", "ctx": PRACTICE, "kb": ["k71"], "pad": ["b4"]},
	"g_glove": {"name": "Glove", "ctx": GOALIE, "kb": ["k81"]},
	"g_blocker": {"name": "Blocker", "ctx": GOALIE, "kb": ["k69"]},
	"g_pad_l": {"name": "Left pad", "ctx": GOALIE, "kb": ["k90"]},
	"g_pad_r": {"name": "Right pad", "ctx": GOALIE, "kb": ["k67"]},
	"g_five": {"name": "Five-hole", "ctx": GOALIE, "kb": ["k88"]},
	"g_cover": {"name": "Cover / freeze", "ctx": GOALIE, "kb": ["k70"], "pad": ["b2"]},
	"g_clear": {"name": "Clear", "ctx": GOALIE, "kb": ["m1", "k82"], "pad": ["t4"]},
}
const SKATE := ["skate_up", "skate_left", "skate_down", "skate_right"]   # (as W A S D is said)
const SECTION := "buttons"
## Never an action's: they open the pause menu, the developer chat, the full screen, or are the system's.
const NEVER_KEYS := [KEY_ESCAPE, KEY_F1, KEY_F11, KEY_META, KEY_PRINT, KEY_MENU, KEY_NONE, KEY_UNKNOWN]
const NEVER_PAD := [JOY_BUTTON_START, JOY_BUTTON_GUIDE]
const MOUSE := {1: "LMB", 2: "RMB", 3: "MMB", 8: "MB4", 9: "MB5"}
const PAD_NAMES := {0: "A", 1: "B", 2: "X", 3: "Y", 4: "Back", 7: "L3", 8: "R3", 9: "LB", 10: "RB", 11: "D-pad up", 12: "D-pad down",
		13: "D-pad left", 14: "D-pad right", 15: "Share", 16: "R4", 17: "L4", 18: "R5", 19: "L5", 20: "Touchpad"}
const TRIGGERS := {JOY_AXIS_TRIGGER_LEFT: "LT", JOY_AXIS_TRIGGER_RIGHT: "RT"}
## Keys whose own names are too long for a cap.
const KEY_NAMES := {KEY_PAGEUP: "PgUp", KEY_PAGEDOWN: "PgDn", KEY_BACKSPACE: "Bksp", KEY_DELETE: "Del", KEY_INSERT: "Ins", KEY_CAPSLOCK: "Caps",
		KEY_COMMA: ",", KEY_PERIOD: ".", KEY_SLASH: "/", KEY_SEMICOLON: ";", KEY_APOSTROPHE: "'", KEY_BRACKETLEFT: "[", KEY_BRACKETRIGHT: "]",
		KEY_MINUS: "-", KEY_EQUAL: "=", KEY_BACKSLASH: "\\", KEY_QUOTELEFT: "`", KEY_KP_ENTER: "Num Enter", KEY_KP_ADD: "Num +",
		KEY_KP_SUBTRACT: "Num -", KEY_KP_MULTIPLY: "Num *", KEY_KP_DIVIDE: "Num /", KEY_KP_PERIOD: "Num ."}

static var custom := {}        # device -> {action: its codes}: what its person changed
static var version := 0        # goes up with every change (Controls and the HUD know theirs are old)


static func is_pad(dev: String) -> bool:
	return dev.begins_with("pad")


static func _kind(dev: String) -> String:
	return "pad" if is_pad(dev) else "kb"


## The actions this device has buttons for, in order.
static func actions(dev: String) -> Array:
	return ACTIONS.keys().filter(func(a: String) -> bool: return ACTIONS[a].has(_kind(dev)))


static func usual(dev: String, action: String) -> Array:
	return (ACTIONS[action] as Dictionary).get(_kind(dev), [])


## The buttons this device's person has `action` on ([]: none on this device).
static func codes(dev: String, action: String) -> Array:
	return (custom.get(dev, {}) as Dictionary).get(action, usual(dev, action))


static func changed(dev: String) -> bool:
	return not (custom.get(dev, {}) as Dictionary).is_empty()


static func _ctx(dev: String, action: String) -> int:
	var a: Dictionary = ACTIONS[action]
	return int(a.get("pad_ctx", a.ctx)) if is_pad(dev) else int(a.ctx)


# --- changing them ---

## What a press is as a code for this device; "" for one that can't be an action's button (Esc, the wheel, a stick ...).
static func code_of(e: InputEvent, dev: String) -> String:
	if is_pad(dev):
		if e is InputEventJoypadButton and "pad%d" % e.device == dev:
			return "b%d" % e.button_index if not e.button_index in NEVER_PAD and PAD_NAMES.has(int(e.button_index)) else ""
		if e is InputEventJoypadMotion and "pad%d" % e.device == dev and TRIGGERS.has(e.axis):
			return "t%d" % e.axis
		return ""
	if e is InputEventKey:
		return "k%d" % e.physical_keycode if not int(e.physical_keycode) in NEVER_KEYS else ""
	if e is InputEventMouseButton:
		return "m%d" % e.button_index if MOUSE.has(int(e.button_index)) else ""
	return ""


static func _valid(dev: String, code: String) -> bool:
	var n := code.substr(1)
	if not n.is_valid_int() or code != code[0] + str(int(n)):
		return false
	match code[0]:
		"k":
			return not is_pad(dev) and not int(n) in NEVER_KEYS and int(n) > 0
		"m":
			return not is_pad(dev) and MOUSE.has(int(n))
		"b":
			return is_pad(dev) and PAD_NAMES.has(int(n)) and not int(n) in NEVER_PAD
		"t":
			return is_pad(dev) and TRIGGERS.has(int(n))
	return false


## Puts `code` in place `slot` (0; on the keyboard 1 too) of an action, for this device. {ok, with: the actions that swapped
## (or lost their second button), why: when not ok}. Saved by the caller (Settings.set_button).
static func assign(dev: String, action: String, slot: int, code: String) -> Dictionary:
	if not action in actions(dev) or slot < 0 or slot > (0 if is_pad(dev) else 1) or code == "" or not _valid(dev, code):
		return {"ok": false, "with": [], "why": "That button can't be used."}
	var t := {}
	for a in actions(dev):
		t[a] = codes(dev, a).duplicate()
	var mine: Array = t[action]
	slot = mini(slot, mine.size())
	var old := String(mine[slot]) if slot < mine.size() else ""
	if old == code or (old == "" and code in mine):
		return {"ok": true, "with": [], "why": ""}
	var swapped := []
	if old == "":
		# A second button: whoever had it gives it up, if they have another.
		for a in t:
			if a != action and code in t[a] and _ctx(dev, a) & _ctx(dev, action):
				if (t[a] as Array).size() < 2:
					return {"ok": false, "with": [a], "why": "%s is the only button for %s." % [label(code), ACTIONS[a].name]}
				(t[a] as Array).erase(code)
				swapped.append(a)
		mine.append(code)
	else:
		# The two buttons trade places in every action that can meet this one, or one that trades with it.
		var all := [action]
		var i := 0
		while i < all.size():
			for a in t:
				if not a in all and (code in t[a] or old in t[a]) and _ctx(dev, a) & _ctx(dev, all[i]):
					all.append(a)
			i += 1
		for a in all:
			t[a] = (t[a] as Array).map(func(c: String) -> String: return old if c == code else (code if c == old else c))
			if a != action:
				swapped.append(a)
	_keep(dev, t)
	return {"ok": true, "with": swapped, "why": ""}


## Empties the second place of a keyboard action; the first always stays.
static func clear_second(dev: String, action: String) -> bool:
	if codes(dev, action).size() < 2:
		return false
	var t := {}
	for a in actions(dev):
		t[a] = codes(dev, a).duplicate()
	(t[action] as Array).resize(1)
	_keep(dev, t)
	return true


## Every button of this device as it was before anything was changed; the other devices' stay.
static func reset(dev: String) -> void:
	custom.erase(dev)
	version += 1


static func clear() -> void:
	custom.clear()
	version += 1


static func _keep(dev: String, t: Dictionary) -> void:
	var d := {}
	for a in t:
		if t[a] != usual(dev, a):
			d[a] = t[a]
	custom.erase(dev)
	if not d.is_empty():
		custom[dev] = d
	version += 1


## Two actions that can be used at once on one button (never, whatever assign does; a file edited by hand may).
static func clashes(dev: String) -> Array:
	var out := []
	var all := actions(dev)
	for i in all.size():
		for j in range(i + 1, all.size()):
			if _ctx(dev, all[i]) & _ctx(dev, all[j]):
				for c in codes(dev, all[i]):
					if c in codes(dev, all[j]):
						out.append([all[i], all[j], c])
	return out


# --- the settings file ---

static func write(cf: ConfigFile) -> void:
	for dev in custom:
		for a in custom[dev]:
			cf.set_value(SECTION, "%s/%s" % [dev, a], "|".join(PackedStringArray(custom[dev][a])))


## What a settings file has (one of before #550: nothing, so the usual buttons). An entry that means nothing is left out, and a
## device whose buttons then clash gets the usual ones back.
static func read(cf: ConfigFile) -> void:
	clear()
	if not cf.has_section(SECTION):
		return
	for key in cf.get_section_keys(SECTION):
		var dev := String(key).get_slice("/", 0)
		var a := String(key).get_slice("/", 1)
		var v: Variant = cf.get_value(SECTION, key)
		if not (dev == "kb1" or (is_pad(dev) and dev.substr(3).is_valid_int())) or not a in actions(dev) or not v is String:
			continue
		var list := Array((v as String).split("|", false))
		if list.is_empty() or list.size() > (1 if is_pad(dev) else 2) or (list.size() == 2 and list[0] == list[1]) \
				or not list.all(func(c: String) -> bool: return _valid(dev, c)):
			continue
		if list != usual(dev, a):
			if not custom.has(dev):
				custom[dev] = {}
			custom[dev][a] = list
	for dev in custom.keys():
		if not clashes(dev).is_empty():
			custom.erase(dev)


# --- their names ---

## A button as it is written on it: "LMB", "Q", "LT", "D-pad up".
static func label(code: String) -> String:
	if code == "":
		return ""
	var n := int(code.substr(1))
	match code[0]:
		"m":
			return String(MOUSE.get(n, "Mouse %d" % n))
		"b":
			return String(PAD_NAMES.get(n, "Button %d" % n))
		"t":
			return String(TRIGGERS.get(n, "Axis %d" % n))
	# (What is printed on that key here: on a French keyboard the key in W's place says Z.)
	var k := n
	if DisplayServer.get_name() != "headless" and n < KEY_SPECIAL:
		var here := int(DisplayServer.keyboard_get_keycode_from_physical(n as Key))
		k = here if here > KEY_SPACE and here < 0x250 else n
	if KEY_NAMES.has(k):
		return KEY_NAMES[k]
	return OS.get_keycode_string(k as Key).replace("Kp ", "Num ")


## ... in few letters, for the icons beside the crosshair: "D-down", "Touch".
static func short(code: String) -> String:
	return label(code).replace("D-pad ", "D-").replace("Touchpad", "Touch").replace("Num ", "N").left(7)


## The four skating keys in one: "W A S D", "Arrows".
static func skate_label(dev: String) -> String:
	var now := SKATE.map(func(a: String) -> String: return String(codes(dev, a)[0]))
	if now == ["k%d" % KEY_UP, "k%d" % KEY_LEFT, "k%d" % KEY_DOWN, "k%d" % KEY_RIGHT]:
		return "Arrows"
	return " ".join(PackedStringArray(now.map(label)))
