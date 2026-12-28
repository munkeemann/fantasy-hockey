class_name Credits
extends RefCounted
## The credits (#554): who made Frostbreak and with what, and the notices the fonts, GodotSteam and Godot with its own
## parts ask every copy of the game to carry. They are here because a release leaves out the repo's .md and .txt license
## files (export_presets.cfg). The list of every asset and its license is the owners'.
##
## CREDITS under Settings' buttons opens it (Menus screen "credits", from a match's pause too). The sections are down
## the left: the one in focus shows on the right, a page at a time. LB / RB, Q / E, Page Up / Down, the wheel or the
## arrows by the page's number turn it.
##
## Godot's words are asked from the engine itself (Engine.get_license_text, get_copyright_info, get_license_info), so
## they are always the ones of the Godot in use. No emails in here (tools/privacy_check.py; the flow check looks too).

const SECTIONS := [["game", "FROSTBREAK"], ["fonts", "FONTS"], ["steam", "STEAM"], ["godot", "GODOT"],
		["parts", "GODOT'S PARTS"], ["licenses", "LICENSES"]]
const PAGE := Vector2(1000, 572)   # the words' place, canvas units
const ROWS := 22                   # lines on a page, at UiTheme.F_SMALL
const BREAK := "\f"                # in a section's words: the rest starts on a new page

const GAME_TEXT := """A 3 v 3 fantasy hockey game by munkeemann and Sean.
The code, the skaters and most of their sticks: made with Claude (Anthropic), the models in Blender.

MADE WITH AI TOOLS
Voices, sound effects and four of the music tracks: ElevenLabs.
The Frostbreak Theme: a Google AI music tool.
The first skaters, the crowd and many props: Meshy.
Many of those come from the owner's own D&D game, Spoken Realms.
Painted pictures (the logo, the menus' wood, the camp and its cards): Google Gemini.

ANIMATION
KayKit character animations by Kay Lousberg (kaylousberg.com), given to everyone under CC0.

TOOLS
Godot Engine (godotengine.org), Blender (blender.org), GodotSteam (godotsteam.com).

Thank you to everyone who has played it, and to the people who make free tools and fonts."""

const FONTS_TEXT := """These fonts are under the SIL Open Font License, version 1.1. Its words follow.

FIRA SANS
Copyright (c) 2012-2015, The Mozilla Foundation and Telefonica S.A.

ALEGREYA
Copyright 2011 The Alegreya Project Authors (https://github.com/huertatipografica/Alegreya)

IM FELL ENGLISH SC
Copyright (c) 2010, Igino Marini"""

const STEAM_TEXT := """STEAM
Steam and the Steamworks libraries belong to Valve Corporation. Frostbreak is not made or endorsed by Valve.

GODOTSTEAM
Copyright (c) 2015-Current, GP Garcia, Chris Ridenour, and Contributors

"""

const GODOT_TEXT := """This game uses Godot Engine, available under the following license:

%s

Portions of this software are copyright The FreeType Project (www.freetype.org). All rights reserved."""

var menus: Menus
var section := ""
var page := 0
var _pages := {}               # section -> its pages' words, laid out when first opened
var _words: Label
var _count: Label


func _init(m: Menus) -> void:
	menus = m


func build() -> void:
	var v := menus._screen("credits", 0.7)
	var inner := UiTheme.vbox(12)
	inner.add_child(menus._header("CREDITS"))
	var across := UiTheme.hbox(28)
	inner.add_child(across)
	var list := UiTheme.vbox(8)
	across.add_child(list)
	for s in SECTIONS:
		var b := menus._button("credits_" + s[0], s[1], 280)
		b.custom_minimum_size.y = 54
		b.focus_entered.connect(show_section.bind(s[0]))
		list.add_child(b)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list.add_child(gap)
	list.add_child(menus._button("credits_back", "BACK", 280))
	var right := UiTheme.vbox(8)
	across.add_child(right)
	_words = UiTheme.label("", "Small", UiTheme.TEXT)
	_words.custom_minimum_size = PAGE
	_words.add_theme_constant_override("line_spacing", 0)
	right.add_child(_words)
	var turn := UiTheme.hbox(14)
	turn.alignment = BoxContainer.ALIGNMENT_CENTER
	turn.add_child(_arrow("credits_page_prev", "<"))
	_count = menus._title("", "Small")
	_count.custom_minimum_size.x = 160
	turn.add_child(_count)
	turn.add_child(_arrow("credits_page_next", ">"))
	right.add_child(turn)
	inner.add_child(UiTheme.vbox(0))   # (clear of the painted frame)
	v.add_child(menus._panel(inner))
	menus._first["credits"] = menus._buttons["credits_game"]
	menus._footer("credits", [["Section", "W S", "D-pad"], ["Page", "Q|E", "LB|RB"], ["Back", "Esc", "B"]])


func _arrow(id: String, text: String) -> Button:
	var b := menus._button(id, text, 56, false)   # (never in focus: LB / RB are a gamepad's)
	b.custom_minimum_size.y = 40
	return b


func show_section(s: String) -> void:
	if s != section:
		section = s
		page = 0
	_show()


## On `by` pages, stopping at the ends. True if it turned.
func turn_page(by: int) -> bool:
	var to := clampi(page + by, 0, pages(section).size() - 1)
	if to == page:
		return false
	page = to
	_show()
	return true


func _show() -> void:
	var all := pages(section)
	_words.text = all[page]
	_count.text = "Page %d of %d" % [page + 1, all.size()]
	for it in [["credits_page_prev", page > 0], ["credits_page_next", page < all.size() - 1]]:
		(menus._buttons[it[0]] as Button).disabled = not it[1]


## What turns the pages, any device's. True if it was that.
func input(e: InputEvent) -> bool:
	if Controls.muted or not e.is_pressed():   # (muted: typing an F1 note)
		return false
	var way := 0
	if e is InputEventJoypadButton:
		way = int(e.button_index == JOY_BUTTON_RIGHT_SHOULDER) - int(e.button_index == JOY_BUTTON_LEFT_SHOULDER)
	elif e is InputEventKey:   # (held: it goes on, the licenses are long)
		way = int(e.physical_keycode in [KEY_E, KEY_PAGEDOWN]) - int(e.physical_keycode in [KEY_Q, KEY_PAGEUP])
	elif e is InputEventMouseButton:
		way = int(e.button_index == MOUSE_BUTTON_WHEEL_DOWN) - int(e.button_index == MOUSE_BUTTON_WHEEL_UP)
	if way == 0:
		return false
	if turn_page(way):
		Audio.ui("move")
	return true


## A section's words, before they are laid out in pages.
static func text_of(s: String) -> String:
	var texts := Engine.get_license_info()
	match s:
		"game":
			return GAME_TEXT
		"fonts":
			return FONTS_TEXT + BREAK + "SIL OPEN FONT LICENSE Version 1.1 - 26 February 2007\n\n" + String(texts["OFL-1.1"])
		"steam":
			return STEAM_TEXT + String(texts["Expat"])
		"godot":
			return GODOT_TEXT % Engine.get_license_text().strip_edges()
		"parts":
			var out := PackedStringArray(["Godot is built from these. LICENSES has the words of each license named here.\n"])
			for c in Engine.get_copyright_info():
				for p in c.parts:
					out.append("%s   (%s)" % [c.name, p.license])
					for who in p.copyright:
						out.append("    Copyright (c) %s" % who)
			return "\n".join(out)
		"licenses":
			var out := PackedStringArray()
			for k in texts:
				out.append("%s%s\n\n%s" % [String(k).to_upper(), "  (THE MIT LICENSE)" if k == "Expat" else "",
						String(texts[k]).strip_edges()])
			return BREAK.join(out)
	return ""


func pages(s: String) -> PackedStringArray:
	if _pages.has(s):
		return _pages[s]
	var font := _words.get_theme_font("font")
	var px := _words.get_theme_font_size("font_size")
	var out := PackedStringArray()
	for part in text_of(s).replace("\r", "").split(BREAK):   # (a checkout with Windows' line ends has them in the words above)
		var rows := PackedStringArray()
		for line in part.strip_edges().split("\n"):
			if line == "":
				rows.append("")
				continue
			var para := TextParagraph.new()
			para.width = PAGE.x
			para.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
			para.add_string(line, font, px)
			for i in para.get_line_count():
				var r := para.get_line_range(i)
				rows.append(line.substr(r.x, r.y - r.x).rstrip(" "))
		var at := 0
		while at < rows.size():
			while at < rows.size() and rows[at] == "":
				at += 1   # (no page starts with an empty line)
			out.append("\n".join(rows.slice(at, at + ROWS)))
			at += ROWS
	_pages[s] = out
	return out
