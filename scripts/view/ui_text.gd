class_name UiText
extends RefCounted
## Every word the menus and the HUD show about classes, factions and controls, in one place. The class names come
## from the sim (Skater.ROLES[role].name: Barbarian, Ranger ...); the lines about them are here.

const ROLE_ORDER := ["heavy", "ranger", "paladin", "sorcerer", "druid",
	"cleric",   # the Cleric (#175)
	"rogue",    # the Rogue (#174)
	"monk",     # the Monk (#173)
	"dragon",   # the Dragon-Knight (#386)
	"bulwark",  # the Bulwark (#387)
	"riftweaver",  # the Riftweaver (#389)
	"bard",  # the Bard (#388)
]   # practice's class cards (#115, #123, #126, #141); the hidden classes have none (#242)

## The two beginner-friendly classes (#392, the owner: "don't limit to 2 classes. Have two classes that are beginner
## friendly."). Every class stays open; these two carry a "Beginner friendly" tag on the join screen's class panel, on
## practice's class cards and on their compendium page. Claude's picks, from docs/classes: neither asks for aim or timing.
## The Paladin's smite hits all round him (no aim) and with the puck his holy light shrugs off every hit for 2 s (just
## skate); the Cleric's shield finds the nearest teammate by itself, her armed shot curves into the corner on its own,
## and her silence works by standing near.
const BEGINNER := ["paladin", "cleric"]
const BEGINNER_TAG := "BEGINNER FRIENDLY"

## The classes' weights and lines. Words in {}: the device in use (class_line, #465).
const CLASSES := {
	"heavy": {"weight": "Heavy", "line": "Slow to start, hard to stop. Hits hardest, hard to knock over.",
		"move": "BIG HIT"},
	"medium": {"weight": "Medium", "line": "The hardest, longest shot.",
		"move": "SHOULDER"},
	"light": {"weight": "Light", "line": "Fastest, most stamina. The quickest stick check.",
		"move": "STICK CHECK"},
	"ranger": {"weight": "Medium", "line": "{ability}: an arrow off the bow-stick. With the puck: arms a rocket shot, deadly from range.",
		"move": "ARROW"},
	"sorcerer": {"weight": "Light", "line": "{ability}: freeze the puck near her. Nobody can take it till it thaws. Loose pucks slide to her stick.",
		"move": "FREEZE"},
	"paladin": {"weight": "Heavy", "line": "{ability}: smite the ice, throwing back all round. Can't be pinned to the boards.",
		"move": "SMITE"},
	"druid": {"weight": "Medium", "line": "{ability}: a line of roots where you aim holds opponents in place. Stick checks on you tangle.",
		"move": "ROOTS"},
	"rogue": {"weight": "Light", "line": "{ability}: a smoke bomb at your crosshair hides the puck. With the puck, behind their net: a wrap-around. Picks pockets.",
		"move": "SMOKE"},
	"cleric": {"weight": "Light", "line": "{ability}: a holy shield on a teammate. With the puck: her next shot curves to the corner. Silences {ability} near her.",
		"move": "SHIELD"},
	"monk": {"weight": "Medium", "line": "{ability}: a flurry of stick checks all round in front. With the puck: a burst of speed. Tips shots on net, facing it or not.",
		"move": "FLURRY"},
	"dragon": {"weight": "Heavy", "line": "{ability}: fire breath bursts lights and mediums, floors heavies. With the puck: a fire shot that staggers the goalie. Leaves burning ice.",
		"move": "BREATH"},
	"bulwark": {"weight": "Heavy", "line": "{ability}: a shield of light that turns with your aim and bounces pucks away. With the puck: a pass no one can steal. Pucks die on him.",
		"move": "WARD"},
	"riftweaver": {"weight": "Light", "line": "{ability}: blinks 10 ft the way you steer, with or without the puck. Pucks slingshot round him.",
		"move": "BLINK"},
	"bard": {"weight": "Light", "line": "Teammates near him are 10% better at everything. {ability}: a power chord, further and stronger.",
		"move": "CHORD"},
	# #103: the join screen's goal spot (empty: the AI plays it)
	"goalie": {"weight": "In goal", "line": "Slide the crease, {flick the right stick|press {saves}} for a save. Empty: the AI plays it.",
		"move": "SAVE"},
}

const FACTIONS := {
	"realm": {"name": "REALM", "looks": {"heavy": "Human barbarian", "medium": "Fighter", "light": "Rogue", "ranger": "Elf ranger", "paladin": "Knight",
		"sorcerer": "Gnome sorceress", "druid": "Elf druid", "goalie": "Guard",
		"cleric": "Halfling cleric", "rogue": "Halfling rogue", "monk": "Human monk", "dragon": "Dragon knight", "bulwark": "Old wizard", "riftweaver": "Star mage", "bard": "Bard"}},
	"greenskins": {"name": "GREENSKINS", "looks": {"heavy": "Orc warlord", "medium": "Orc", "light": "Goblin", "ranger": "Orc huntress",
		"paladin": "Orc berserker", "sorcerer": "Goblin sorceress", "druid": "Frog druid", "goalie": "Troll",
		"cleric": "Goblin monk", "rogue": "Goblin cutpurse", "monk": "Orc monk", "dragon": "Dragon knight", "bulwark": "Goblin warlock", "riftweaver": "Goblin riftweaver", "bard": "Goblin bard"}},
}

## What the front menu says under the button in focus.
const MENU_TEXT := {
	"play": "Every way to play, on one screen: with bots, with friends, a tournament.",
	"practice": "Alone on the ice with the goalies, no clock: skate free, or pick a drill.",
	"tutorial": "Six short lessons, a minute each: skating, shooting, passing, checking, defense, faceoffs.",
	"join": "Play online: into a friend's match or tournament. Type the address their screen shows.",
	"learn": "The tutorial, every class and how to play, and a match to watch.",
	"compendium": "Every class up close, what it does and what beats it, and how the game is played.",
	"watch": "Perfect team v perfect team: six skaters who look ahead before every move.",
	"settings": "Arena, bots, controls, picture, sound, playing online. Developer: ways of playing being tried out.",
	"quit": "Close the game.",
}

## What the join screen's rows do (#568).
const LOBBY_TEXT := {
	"lobby_arena": "Where you play. The ice is the same size in all of them.",
	"lobby_bots": "How well every bot in the match plays.",
}

## What PLAY's cards say (#540, #562), and the ones that aren't made yet. Two lines on a card at most.
const PLAY_TEXT := {
	"play_ranked": "Matches that count aren't open yet. You can gather your party.",
	"play_unranked": "You and up to two friends on one side, for now against bots.",
	"play_unranked_open": "You and up to two friends look for a match, just for fun.",   # (#553: MatchSearch is open)
	"play_bots": "You, and anyone else on this PC. Bots fill the rest.",
	"host": "Friends join your game from their own PCs. Bots fill the rest.",
	"tournament": "You and bots: 32 lords, five rounds, one crown.",
	"player_cup": "Your own tournament: pick the teams, invite friends and let bots fill in.",
}

## The ones that aren't open yet (#540, #564, Sean: "Set the "unranked" and "ranked" options back to "coming soon" as they were
## before. I think the party system looks good with what we have for now and I can test more when we get closer to release."). Take one
## out of here and its card opens the party again; the checks open it with Game.open_party.
const TO_COME := ["play_ranked", "play_unranked"]
const SOON := "Coming in a later version."

## #553: the party's screen. Why UNRANKED can't look for other players (MatchSearch.WHY), said before START; and what RANKED says.
const PARTY_WHY := {
	"closed": "Finding other players isn't open yet. START plays right away, against bots.",
	"steam": "Finding other players needs Steam, and it isn't connected. START plays right away, against bots.",
	"address": "Finding other players needs everyone here to come in through Steam. START plays right away, against bots.",
}
const RANKED_CLOSED := "Ranked matches aren't open yet. UNRANKED plays right away."
const PARTY_LOOKS := "After half a minute, bots take the empty places."
const PARTY_FOUND := "Waiting until everybody is there ..."
const PARTY_HOME := "Getting your party back together ..."
const PARTY_WAITS := "Waiting for your friends to come back ..."
const PARTY_NO_MATCH := "That match didn't come together. Looking again."
const PARTY_LEFT := "Somebody left the queue."
const PARTY_SHORT := "Not everybody came back. INVITE asks them in again."
const PARTY_GONE := "The leader's game couldn't be reached any more."
const PARTY_FULL := "That party is full."


## PLAY's line for one of its buttons; open: UNRANKED can look for other players.
static func play_text(id: String, open: bool) -> String:
	if id in TO_COME:
		return SOON
	return PLAY_TEXT.get(id + "_open" if open else id, PLAY_TEXT.get(id, ""))


## #398: PLAY's line on the front menu till the tutorial has been opened once (Settings "tut_hint").
const TUT_HINT := "New here? Try the TUTORIAL first, under LEARN: six lessons, a minute each."

## A recorded match's buttons (#349, WatchBar): what Game does, the words, the keys, the pad. (Left / right, A / D and the d-pad jump too;
## up / down change the speed.)
const WATCH_CONTROLS := [
	["pause", "Pause", "Space", "A"],
	["back", "Back 10 s", "Left", "LB"],
	["on", "On 10 s", "Right", "RB"],
	["speed", "Normal speed", "Up|Down", "Y"],
	["leave", "Leave", "Esc", "B"],
]
const WATCH_PLAY := "Play"
const WATCH_OVER := [["Watch again", "Enter", "Start"], ["Select", "Space", "A"], ["Menu", "Esc", "B"]]

## LT's row (#217, the three shots: Match.held_shot): a tap is a snap, held part way a wrist shot, to the top a slap.
const SHOOT_ROW := "Shoot (tap snap, hold wrist, full slap)"
const ABILITY_ROW := "Class ability"   # the pause card's row; practice's columns name the skater's own ability instead,
                                       # and leave the row out for a skater without one (#62)
## The usual controls, [what, keyboard + mouse, gamepad]; what a person really has is keys() (#550). (The pause menu's card and practice's columns use them.) #62, the
## owner: "rename what is currently on A to "Dash", since that's what they are for the most part. "Class ability" will
## go to Y", and the puck cam is L3 only. #75: "change LB to body check": the body check on LB / E. #77: "X becomes stick
## check": X / right mouse is the stick check without the puck (the left stick aims it, #294) and
## the deke with it; RB is free. #86, the owner: "get rid of the dash and switch it with pass. pass is based on LS
## input. LT is now only to shoot": LT is Shoot, A / Space is Pass. #216: RB (Z or the mouse's back button) held skates
## backwards, without the puck only (#344: facing the other team's end). #218, the owner: "and this one for when you have the puck": RB with the puck
## dangles (a tap by the left stick: the toe drag, the puck across, between the legs; held, the shield).
## #154, Sean: "Implement a blocking action that crouches your character down to one knee": A / Space held without
## the puck is the Block, on the Pass row (a row of its own made practice's left column too tall for a split-screen cell).
const CONTROLS := [
	["Skate", "W A S D", "L stick"],
	["Aim", "Mouse", "R stick"],
	[SHOOT_ROW, "LMB|Q", "LT"],
	["Pass (hold) / Block", "Space", "A"],
	["Sprint", "Shift", "RT"],
	["Body check", "E", "LB"],
	["Stick check / deke", "RMB", "X"],
	["Hockey stop", "Ctrl|C", "B"],
	["Backwards (no puck)", "Z|MB4", "RB"],
	["Dangle (with puck)", "Z|MB4", "RB"],
	[ABILITY_ROW, "V", "Y"],
	["Quick turn", "R|MMB", "R3"],
	["Puck cam", "F", "L3"],
	["Pause", "Esc", "Start"],
]
## A match's own controls (#295): on the pause card of a match under CONTROLS or GOALIE_CONTROLS, never in practice (its
## Back is the puck back).
const MATCH_CONTROLS := [
	["Scoreboard (hold)", "Tab", "Back"],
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
## Rows a practice drill adds to the left column (#199: LT without the puck in the Tip-ins and One-timers drills: hold it
## and the puck goes as it gets to you, #375).
const DRILL_CONTROLS := [
	["One-timer (hold)", "LMB|Q", "LT"],
]
## Practice's own controls (#85), shown in its columns but not on the pause card (a match has none of them): the
## owner, "in practice tool, pressing select brings the puck back to you" (Select is the pad's Back).
const PRACTICE_CONTROLS := [
	["Puck back", "G", "Back"],
]
## Each class ability's name on screen (Skater.ability()).
const ABILITY_NAMES := {
	"swing": "Bat swing",   # the barbarian's (#63)
	"arrow": "Bow shot",    # the Ranger's (#115)
	"freeze": "Freeze",     # the Sorcerer's (#159; #126's ice wall before it)
	"smite": "Smite",       # the Paladin's (#123)
	"roots": "Roots",       # the Druid's (#141)
	"smoke": "Smoke bomb",  # the Rogue's (#174; with the puck his sneak attack)
	"shield": "Holy shield",   # the Cleric's (#175; with the puck, the guided shot)
	"flurry": "Flurry",     # the Monk's (#173)
	"breath": "Fire breath",   # the Dragon-Knight's (#386; with the puck his fire shot)
	"ward": "Ward",            # the Bulwark's (#387; with the puck his blizzard)
	"blink": "Blink",          # the Riftweaver's (#389; the same with the puck)
	"chord": "Power chord",    # the Bard's (#388; nothing with the puck)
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
	["Skate", "Sprint", "Hockey stop", "Backwards (no puck)", SHOOT_ROW, "Pass (hold) / Block", "Aim"],
	["Body check", "Stick check / deke", "Dangle (with puck)", ABILITY_ROW, "Quick turn", "Puck cam", "Puck back", "Pause"],
]

## What practice's columns call a row, where its own name is too long for them (#464: the longest set the whole column's
## width): on two lines.
const PRACTICE_WORDS := {SHOOT_ROW: "Shoot (tap snap,\nhold wrist, full slap)"}


static func practice_words(what: String) -> String:
	return String(PRACTICE_WORDS.get(what, what))


## Which of Binds.ACTIONS a row is (a row that isn't here is the same for everyone). "skate": the four keys in one.
const ROW_ACTIONS := {"Skate": "skate", "Slide": "skate", SHOOT_ROW: "shoot", "One-timer (hold)": "shoot", "Pass (hold) / Block": "pass_btn",
	"Pass (hold)": "pass_btn", "Sprint": "sprint", "Body check": "body", "Stick check / deke": "check", "Hockey stop": "stop",
	"Backwards (no puck)": "backward", "Dangle (with puck)": "backward", ABILITY_ROW: "ability", "Quick turn": "quick_turn", "Puck cam": "puck_cam",
	"Scoreboard (hold)": "scores", "Puck back": "fetch", "Glove (top left)": "g_glove", "Blocker (top right)": "g_blocker",
	"Left pad (low left)": "g_pad_l", "Right pad (low right)": "g_pad_r", "Five-hole": "g_five", "Cover / freeze": "g_cover", "Clear": "g_clear"}


## Whose buttons: a device ("kb1", "pad1"). (A tool may say true for the first gamepad, false for the keyboard.)
static func device_of(dev: Variant) -> String:
	return ("pad0" if dev else "kb1") if dev is bool else String(dev)


static func is_pad(dev: Variant) -> bool:
	return Binds.is_pad(device_of(dev))


## The buttons of a controls row as this device's person has them (#550), "LMB|Q": every place that names a match's button asks
## here (short_button, by_device and CompendiumText.button do too). "" when it is switched off in Settings (#109: the gamepad's
## puck cam); there the pause card and practice's columns say cam_off instead of a button.
static func keys(row: Array, dev: Variant) -> String:
	if row.is_empty():
		return ""
	var d := device_of(dev)
	var pad := Binds.is_pad(d)
	var usual := String(row[2 if pad else 1])
	match String(ROW_ACTIONS.get(row[0], "")):
		"":
			return usual
		"skate":
			return usual if pad else Binds.skate_label(d)
		"puck_cam" when pad and not bool(Settings.val("l3_puck_cam")):
			return ""
		"g_five" when pad:
			return "RS down|%s+%s" % [Binds.label(Binds.codes(d, "g_clear")[0]), Binds.label(Binds.codes(d, "sprint")[0])]
		var action:
			var mine := Binds.codes(d, action)
			return "|".join(PackedStringArray(mine.map(Binds.label))) if not mine.is_empty() else usual


## #109: in place of the puck cam's gamepad button while Settings has it off: "L3 off".
static func cam_off(dev: Variant = "pad0") -> String:
	return Binds.label(Binds.codes(device_of(dev), "puck_cam")[0]) + " off"


## The CONTROLS row called `what` ([] when there's none).
static func control(what: String) -> Array:
	for row in CONTROLS + PRACTICE_CONTROLS + GOALIE_CONTROLS + DRILL_CONTROLS + MATCH_CONTROLS:
		if row[0] == what:
			return row
	return []


## The class's name on screen: BARBARIAN, RANGER, ROGUE (the sim's own names, upper case).
static func class_name_of(role: String) -> String:
	var r: Dictionary = Skater.ROLES.get(role, Skater.ROLES["medium"])
	return String(r["name"]).to_upper()


## Every class a person or a bot can be given, in the sim's own order (Skater.ROLES, the goalie and the hidden classes,
## #242, left out): the join screen's class step (#114) and its bots (#200) walk this list, so a class added to
## Skater.ROLES shows up there by itself.
static func classes() -> Array[String]:
	var out: Array[String] = []
	for r in all_classes():
		if not bool(Skater.ROLES[r].get("hidden", false)):
			out.append(r)
	return out


## Every class there is, the hidden ones too (#242: the Sniper and the Dangler, which only tools and tests ask for).
static func all_classes() -> Array[String]:
	var out: Array[String] = []
	for r in Skater.ROLES:
		if String(r) != "goalie":
			out.append(String(r))
	return out


## Everything a person can play (#103): the classes, then the goalie (on the join screen a side's goal spot, #251).
static func picks() -> Array[String]:
	var out := classes()
	out.append("goalie")
	return out


## A class's SPD / SHOT / HIT bars on the join screen (#251), 1..BAR_MAX notches each, from the sim's own numbers
## (Skater.ROLES: its sprint and shot speeds and its weight, what a check is made of) set between the lowest and the
## highest of the classes a person can pick. The goalie has none ({}).
const BAR_MAX := 4
const BARS := {"spd": "sprint", "shot": "shot", "hit": "weight"}


static func bars(role: String) -> Dictionary:
	var out := {}
	if role == "goalie" or not Skater.ROLES.has(role):
		return out
	for b in BARS:
		var lo := INF
		var hi := -INF
		for r in classes():
			var v := float(Skater.ROLES[r][BARS[b]])
			lo = minf(lo, v)
			hi = maxf(hi, v)
		var t := clampf(inverse_lerp(lo, hi, float(Skater.ROLES[role][BARS[b]])), 0.0, 1.0) if hi > lo else 1.0
		out[b] = 1 + roundi(t * (BAR_MAX - 1))
	return out


## #392: a beginner-friendly class (BEGINNER)?
static func beginner(role: String) -> bool:
	return role in BEGINNER


## The class's line for a person on this device (device_of).
static func class_line(role: String, dev: Variant) -> String:
	return by_device(String(class_info(role).line), dev)


## Words with the buttons of the device in use (#465: keyboard players were told "Y" and "the left stick"). In them:
## "{ability}" and "{shoot}": that control's button as they have it ("Y" / "V", "LT" / "left mouse"); "{skate}", "{back}", "{saves}": the
## keyboard's skating keys, the one for back, a goalie's five; "{puck_cam}": the gamepad's (theirs, or the first one's);
## "{gamepad words|keyboard words}": the ones for this device (those two may be inside).
static func by_device(text: String, dev: Variant) -> String:
	if not text.contains("{"):
		return text
	var d := device_of(dev)
	var pad := Binds.is_pad(d)
	text = text.replace("{ability}", short_button(ABILITY_ROW, d)).replace("{shoot}", short_button(SHOOT_ROW, d)) \
			.replace("{skate}", Binds.skate_label("kb1" if pad else d)).replace("{back}", Binds.label(Binds.codes("kb1" if pad else d, "skate_down")[0])) \
			.replace("{puck_cam}", Binds.label(Binds.codes(d if pad else "pad0", "puck_cam")[0]))
	if text.contains("{saves}"):
		var five := ["g_glove", "g_blocker", "g_pad_l", "g_pad_r", "g_five"].map(func(a: String) -> String: return Binds.label(Binds.codes("kb1" if pad else d, a)[0]))
		text = text.replace("{saves}", "%s, %s, %s, %s or %s" % five)
	var bits := text.split("{")
	var out := bits[0]
	for i in range(1, bits.size()):
		var ways := bits[i].get_slice("}", 0)
		out += ways.get_slice("|", 0 if pad else 1) + bits[i].substr(ways.length() + 1)
	return out


## The mouse's buttons in a sentence.
const MOUSE_WORDS := {"LMB": "left mouse", "RMB": "right mouse", "MMB": "middle mouse", "MB4": "the mouse's back button", "MB5": "the mouse's forward button"}


## A control's first button in a sentence: "LT", "left mouse" (CompendiumText.button gives them all).
static func short_button(row: String, dev: Variant) -> String:
	var k := keys(control(row), dev).get_slice("|", 0)
	return String(MOUSE_WORDS.get(k, k))


## A class's weight and line. A class with no entry in CLASSES yet gets its weight from its size (Skater.ROLES) and
## no line, rather than another class's words. (The line as it is here: class_line has the device's buttons in.)
static func class_info(role: String) -> Dictionary:
	if CLASSES.has(role):
		return CLASSES[role]
	var size := int(Skater.ROLES.get(role, {}).get("size", 1))
	return {"weight": ["Light", "Medium", "Heavy"][clampi(size, 0, 2)], "line": "", "move": ""}


## The factions a side can pick on the join screen (#114), in FACTIONS' order. Today the Realm and the Greenskins; a
## new faction is a new FACTIONS entry (and its skaters' looks, Looks in docs/CONTRACTS.md).
static func faction_ids() -> Array[String]:
	var out: Array[String] = []
	for f in FACTIONS:
		out.append(String(f))
	return out


static func faction_name(f: String) -> String:
	return String(FACTIONS.get(f, {"name": f.to_upper()})["name"])


## What a class looks like in a faction: "Orc warlord"; a class with skins (#361) by its default one's name.
static func look_name(f: String, role: String) -> String:
	var skin := Skins.name_of(Skins.default_of("%s_%s" % [f, role]))
	if skin != "":
		return skin
	var d: Dictionary = FACTIONS.get(f, {})
	return String(d.get("looks", {}).get(role, role.capitalize()))
