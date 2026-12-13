class_name UiText
extends RefCounted
## Every word the menus and the HUD show about classes, factions and controls, in one place. The class names come
## from the sim (Skater.ROLES[role].name: Bruiser, Sniper, Dangler); the lines about them are here.

const ROLE_ORDER := ["heavy", "medium", "light"]

const CLASSES := {
	"heavy": {"weight": "Heavy", "line": "Slow to start, hard to stop. Hits hardest, hard to knock over.",
		"move": "BIG HIT"},
	"medium": {"weight": "Medium", "line": "The hardest, longest shot.",
		"move": "SHOULDER"},
	"light": {"weight": "Light", "line": "Fastest, most stamina. The longest stick check.",
		"move": "STICK CHECK"},
	# #103: the join screen's goalie card (empty: the AI plays it)
	"goalie": {"weight": "In goal", "line": "Slide the crease, flick the right stick for a save. Empty: the AI plays it.",
		"move": "SAVE"},
}

const FACTIONS := {
	"realm": {"name": "REALM", "looks": {"heavy": "Barbarian", "medium": "Fighter", "light": "Rogue", "goalie": "Guard"}},
	"greenskins": {"name": "GREENSKINS", "looks": {"heavy": "Orc warlord", "medium": "Orc", "light": "Goblin",
		"goalie": "Troll"}},
}

## What the front menu says under the button in focus.
const MENU_TEXT := {
	"play": "Keyboard + mouse and every gamepad play one skater each. Bots fill the rest.",
	"practice": "Alone on the ice with the goalies, no clock: skate free, or the Shooting drill from between the dots.",
	"host": "Play online: friends join this PC over the internet or the home network. Bots fill the rest.",
	"join": "Play online: join a friend who picked Host. Type the address their join screen shows.",
	"settings": "Display, camera sensitivity, invert Y, volume, the online port. Developer: the shooting mode.",
	"quit": "Close the game.",
}

const ABILITY_ROW := "Class ability"   # the pause card's row; practice's columns name the skater's own ability instead,
                                       # and leave the row out for a skater without one (#62)
## The controls, [what, keyboard + mouse, gamepad] (the pause menu's card and practice's columns use them). #62, the
## owner: "rename what is currently on A to "Dash", since that's what they are for the most part. "Class ability" will
## go to Y", and the puck cam is L3 only. #75: "change LB to body check": the body check on LB / E. #77: "X becomes stick
## check": X / right mouse is the stick check without the puck (the right stick or a flick of the mouse aims it) and
## the deke with it; RB is free. #86, the owner: "get rid of the dash and switch it with pass. pass is based on LS
## input. LT is now only to shoot": LT is Shoot, A / Space is Pass.
const CONTROLS := [
	["Skate", "W A S D", "L stick"],
	["Aim", "Mouse", "R stick"],
	["Shoot (hold)", "LMB|Q", "LT"],
	["Pass (hold)", "Space", "A"],
	["Sprint", "Shift", "RT"],
	["Body check", "E", "LB"],
	["Stick check / deke", "RMB", "X"],
	["Hockey stop", "Ctrl|C", "B"],
	[ABILITY_ROW, "V", "Y"],
	["Quick turn", "R|MMB", "R3"],
	["Puck cam", "F", "L3"],
	["Pause", "Esc", "Start"],
]
## A person in goal (#103, the owner: "add a goalie mode where the user can play as the goalie"): shown instead of
## CONTROLS in practice's columns and on the pause card while they play a goalie (Controls' header lists them too).
const GOALIE_CONTROLS := [
	["Slide", "W A S D", "L stick"],
	["Glove (top left)", "Q", "RS up-left"],
	["Blocker (top right)", "E", "RS up-right"],
	["Left pad (low left)", "Z", "RS down-left"],
	["Right pad (low right)", "C", "RS down-right"],
	["Five-hole", "X", "RS down|LT+RT"],
	["Cover / freeze", "F", "X"],
	["Pass (hold)", "Space", "A"],
	["Clear", "LMB|R", "LT"],
	["Pause", "Esc", "Start"],
]
const GOALIE_SIDES := [
	["Slide", "Cover / freeze", "Pass (hold)", "Clear", "Pause"],
	["Glove (top left)", "Blocker (top right)", "Left pad (low left)", "Right pad (low right)", "Five-hole"],
]
## Practice's own controls (#85), shown in its columns but not on the pause card (a match has none of them): the
## owner, "in practice tool, pressing select brings the puck back to you" (Select is the pad's Back).
const PRACTICE_CONTROLS := [
	["Puck back", "G", "Back"],
]
## Each class ability's name on screen (Skater.ability()).
const ABILITY_NAMES := {
	"swing": "Bat swing",   # the barbarian's (#63)
}


## What the controls strip calls a skater's class ability ("" for none: the row is left out).
static func ability_name(ability: String) -> String:
	if ability == "":
		return ""
	return String(ABILITY_NAMES.get(ability, ability.capitalize()))


## Practice's two columns of controls (#57, the owner: "List buttons actions during practice mode along the left and
## right side of the screen instead of along the bottom."): CONTROLS rows by name. Left: moving and the stick (and
## practice's puck back, #85: on the shorter column, clear of the banner); right:
## the moves and the camera. Every CONTROLS row is in one of them (the flow check makes sure), and PRACTICE_CONTROLS'.
const PRACTICE_SIDES := [
	["Skate", "Sprint", "Hockey stop", "Shoot (hold)", "Pass (hold)", "Aim"],
	["Body check", "Stick check / deke", ABILITY_ROW, "Quick turn", "Puck cam", "Puck back", "Pause"],
]


## The CONTROLS row called `what` ([] when there's none).
static func control(what: String) -> Array:
	for row in CONTROLS + PRACTICE_CONTROLS + GOALIE_CONTROLS:
		if row[0] == what:
			return row
	return []


## The class's name on screen: BRUISER, SNIPER, DANGLER (the sim's own names, upper case).
static func class_name_of(role: String) -> String:
	var r: Dictionary = Skater.ROLES.get(role, Skater.ROLES["medium"])
	return String(r["name"]).to_upper()


static func class_info(role: String) -> Dictionary:
	return CLASSES.get(role, CLASSES["medium"])


static func faction_name(f: String) -> String:
	return String(FACTIONS.get(f, {"name": f.to_upper()})["name"])


## What a class looks like in a faction: "Orc warlord".
static func look_name(f: String, role: String) -> String:
	var d: Dictionary = FACTIONS.get(f, {})
	return String(d.get("looks", {}).get(role, role.capitalize()))
