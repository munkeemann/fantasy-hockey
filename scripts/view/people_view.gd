class_name PeopleView
extends RefCounted
## PLAYERS (#551): the people on the other PCs, now and earlier since the game was started, and what can be done about one of them:
## REMOVE (a host's), BLOCK, SAVE A REPORT; and the list of blocked people, to look at and unblock. Opened from the join screen,
## the party, the pause menu and JOIN; People (scripts/net/people.gd) and Blocked say what's so.
##
## One screen of Menus ("people") with pages: list, blocked, one (a person), remove / block (are you sure: the safe answer is in
## focus), report (why), saved, warn (a game hosted by somebody they blocked).

const ROWS := 8                  # names on a page, in two columns
const WIDE := 860
const TELL := "This saves a note on this PC only. It isn't sent to anyone: show it to somebody yourself if you want it looked at."

var mn: Menus
var page := "list"
var _of := {}                    # the person the page is about (People's entry)
var _rows: Array = []            # the entries on the page, by button
var _from := "front"             # the screen it was opened from
var _via := "list"               # the page "one" was opened from
var _at := 0                     # the page of names
var _saved := ""
var _host := 0                   # warn: the host's Steam id
var _drawn := ""                 # what shows, as text: drawn again only when it changes
var _title: Label
var _text: Label
var _grid: GridContainer
var _col: VBoxContainer
var _foot: HBoxContainer


func _init(menus: Menus) -> void:
	mn = menus


func build() -> void:
	var v := mn._screen("people", 0.7)
	var inner := UiTheme.vbox(14)
	_title = mn._title("PLAYERS")
	inner.add_child(Menus.on_plank(_title))
	_text = mn._title("", "Dim")
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = WIDE
	inner.add_child(mn._centered(_text))
	_grid = GridContainer.new()
	_grid.columns = 2
	for sep in ["h_separation", "v_separation"]:
		_grid.add_theme_constant_override(sep, 10)
	inner.add_child(mn._centered(_grid))
	_col = UiTheme.vbox(10)
	inner.add_child(mn._centered(_col))
	_foot = UiTheme.hbox(18)
	_foot.alignment = BoxContainer.ALIGNMENT_CENTER
	inner.add_child(_foot)
	v.add_child(mn._panel(inner))
	mn._footer("people", [["Move", "W A S D", "D-pad"], ["Select", "Enter", "A"], ["Back", "Esc", "B"]])


## The screen is opening, from this one.
func opened(from: String) -> void:
	_from = from
	_at = 0
	_drawn = ""
	_go("list")


## A game hosted by somebody they blocked (Game.steam_blocked_host).
func warn(host: int) -> void:
	mn.show_screen("people")
	_host = host
	_go("warn")


func back() -> void:
	match page:
		"list", "warn":
			mn.show_screen(_from)
			if _from in ["pause", "join"]:   # (the join screen and the party have cursors, no focus)
				mn.focus_on(_from + "_people")
		"blocked":
			_at = 0
			_go("list")
		"one":
			_go(_via)
		_:
			_go("one")


func press(id: String) -> void:
	var ppl: People = mn.game.net.people
	match id:
		"people_back", "people_no":
			back()
		"people_more":
			_at += 1
			_go(page)
		"people_blocked":
			_at = 0
			_go("blocked")
		"people_remove":
			_go("remove")
		"people_remove_yes":
			ppl.remove(_of)
			_go("one")
		"people_let_back":
			ppl.let_back(_of)
			_go("one")
		"people_block":
			_go("block")
		"people_block_yes":
			ppl.block(_of)
			_go("one")
		"people_unblock":
			Blocked.remove(int(_of.sid))
			_go("one")
		"people_report":
			_go("report")
		"people_folder":
			Reports.open_folder()
		"people_join_yes":
			mn.show_screen("join")
			var err: String = mn.game.join_game("%s%d" % [Net.STEAM, _host], 0)
			if err != "":
				mn.game.net_failed(err)
		_:
			if id.begins_with("people_why"):
				_saved = Reports.write(_of, int(id.substr(10)), _during())
				_go("saved")
			elif id.begins_with("people_p"):
				var i := int(id.substr(8))
				if i < _rows.size():
					_of = _rows[i]
					_via = page
					_go("one")


## Now and then while it's up (Menus._process): somebody may have come or gone.
func look() -> void:
	_draw()


func _go(to: String) -> void:
	page = to
	_drawn = ""
	_draw()


## What was on, for a report.
func _during() -> String:
	var g: Node = mn.game
	if g.m != null and g.in_pause():
		return "a match, %d-%d, %s left" % [g.m.score[0], g.m.score[1], "%d:%02d" % [int(g.m.clock) / 60, int(g.m.clock) % 60]]
	if g.party.on():
		return "a party (%s)" % g.party.kind
	if g.cup.cup != null:
		return "a tournament between people"
	return "the join screen" if g.in_lobby() else "the menus, after playing"


func _draw() -> void:
	var ppl: People = mn.game.net.people
	var d := {"title": "PLAYERS", "text": "", "rows": [], "col": [], "foot": [], "focus": ""}
	var names := []              # [entry, words]
	match page:
		"list":
			for e in ppl.list:
				names.append([e, "%s  -  %s" % [People.called(e), _where(e)]])
			names.sort_custom(func(a: Array, b: Array) -> bool: return a[0].here and not b[0].here)
			d.text = "Pick somebody to block them or save a report." if not ppl.net.is_host() else "Pick somebody to remove them, block them or save a report."
			if names.is_empty():
				d.text = "Players from other PCs show here, and stay on the list until you close the game."
			d.foot = [["people_blocked", "BLOCKED PEOPLE (%d)" % Blocked.list().size(), 400], ["people_back", "BACK", 240]]
		"blocked":
			d.title = "BLOCKED PEOPLE"
			for b in Blocked.list():
				names.append([_only(b), b.name if b.name != "" else "Somebody"])
			d.text = "They can't join games you host, and their invitations don't show. The list is on this PC; they aren't told." if not names.is_empty() else "Nobody is blocked."
			if Blocked.trouble != "":
				d.text += "\n" + Blocked.trouble
			d.foot = [["people_back", "BACK", 240]]
		"one":
			_draw_one(d, ppl)
		"remove":
			d.title = "REMOVE %s?" % People.called(_of).to_upper()
			d.text = "%s, and can't come back while this game is open. In a match a bot plays on for them." % (
					"Everyone on their PC (%s) leaves now" % _of.tags if ", " in String(_of.tags) else "They leave now") if _of.here \
					else "They can't come back while this game is open."
			d.foot = [["people_no", "NO", 240], ["people_remove_yes", "REMOVE", 300]]
		"block":
			d.title = "BLOCK %s?" % People.called(_of).to_upper()
			d.text = "They can't join games you host any more, their invitations don't show, and you're asked before you join one of their games. They aren't told. You can unblock them here any time."
			if _of.here:
				d.text += "\n" + ("They also leave this game now." if ppl.can_remove(_of) else "You both stay in this game: leave it if you'd rather not play on.")
			d.foot = [["people_no", "NO", 240], ["people_block_yes", "BLOCK", 300]]
		"report":
			d.title = "A REPORT ON %s" % People.called(_of).to_upper()
			d.text = "What is it about? " + TELL
			for i in Reports.WHY.size():
				d.col.append(["people_why%d" % i, String(Reports.WHY[i]).to_upper(), 520])
			d.foot = [["people_back", "BACK", 240]]
		"saved":
			d.title = "SAVED ON THIS PC" if _saved != "" else "NOT SAVED"
			d.text = "%s, in the game's \"reports\" folder. It wasn't sent to anyone." % _saved if _saved != "" else "The report couldn't be written on this PC."
			d.foot = [["people_folder", "OPEN THE FOLDER", 340]] if _saved != "" else []
			d.foot.append(["people_back", "DONE", 240])
			d.focus = "people_back"
		"warn":
			var who := "Somebody"
			for b in Blocked.list():
				if b.id == _host and b.name != "":
					who = b.name
			d.title = "%s HOSTS THIS GAME" % who.to_upper()
			d.text = "You blocked them. Do you want to join all the same?"
			d.foot = [["people_no", "NO", 240], ["people_join_yes", "JOIN ANYWAY", 340]]
	var pages := maxi(ceili(names.size() / float(ROWS)), 1)
	_at = posmod(_at, pages)
	names = names.slice(_at * ROWS, (_at + 1) * ROWS)
	for i in names.size():
		d.rows.append(["people_p%d" % i, names[i][1], 440])
	if pages > 1:
		d.foot.push_front(["people_more", "MORE", 200])
	_rows = names.map(func(x: Array) -> Dictionary: return x[0])
	var now := str(d)
	if now == _drawn:
		return
	var fresh := _drawn == ""
	_drawn = now
	_show(d, fresh)


func _draw_one(d: Dictionary, ppl: People) -> void:
	var known: bool = int(_of.sid) > 0
	var blocked := Blocked.has(int(_of.sid))
	d.title = People.called(_of)
	var words := PackedStringArray([{"REMOVED": "Removed from your game", "LEFT": "Not here any more", "HOST": "Hosts this game",
			"THROUGH STEAM": "Came through Steam", "BY ADDRESS": "Came by address"}[_where(_of)] if _via == "list" else "Blocked"])
	if _via == "list" and blocked:
		words.append("Blocked")
	if String(_of.name) != "" and String(_of.tags) != "" and _of.here:
		words.append("Playing as %s" % _of.tags)
	d.text = ".  ".join(words) + "."
	if not known:
		d.text += "\nNot through Steam, so the game couldn't tell later that it's them. That's why there is no BLOCK here."
	if ppl.can_remove(_of):
		d.col.append(["people_remove", "REMOVE FROM THE GAME" if _of.here else "KEEP OUT OF THIS GAME", 440])
	elif _of.removed and ppl.net.is_host() and not blocked:
		d.col.append(["people_let_back", "LET THEM COME BACK", 440])
	if known:
		d.col.append(["people_unblock", "UNBLOCK", 440] if blocked else ["people_block", "BLOCK", 440])
	if _via == "list":
		d.col.append(["people_report", "SAVE A REPORT", 440])
	d.foot = [["people_back", "BACK", 240]]
	d.focus = "people_back"      # (nothing done by pressing on)


func _where(e: Dictionary) -> String:
	if e.removed:
		return "REMOVED"
	if not e.here:
		return "LEFT"
	return "HOST" if e.pc == "" else ("THROUGH STEAM" if e.sid > 0 else "BY ADDRESS")


## A blocked person as an entry of People's.
static func _only(b: Dictionary) -> Dictionary:
	return {"pc": "-", "name": b.name, "tags": "", "sid": b.id, "who": "", "run": "", "here": false, "removed": false, "round": -1}


func _show(d: Dictionary, fresh: bool) -> void:
	var was := mn._focus_id()
	_title.text = d.title
	_text.text = d.text
	for it in [[_grid, d.rows], [_col, d.col], [_foot, d.foot]]:
		var box: Container = it[0]
		mn._empty(box)
		box.visible = not (it[1] as Array).is_empty()
		for r in it[1]:
			var b := mn._button(r[0], r[1], r[2])
			if box != _foot:
				b.custom_minimum_size.y = 52
				b.add_theme_font_size_override("font_size", UiTheme.F_BODY)
			b.clip_text = box == _grid
			box.add_child(b)
	_ways()
	var ids: Array = (d.rows + d.col + d.foot).map(func(r: Array) -> String: return r[0])
	var first: String = d.focus if d.focus != "" else ids[0]
	mn._first["people"] = mn._buttons[first]
	if mn.screen == "people":
		mn.focus_on(was if not fresh and was in ids else first)


## Left and right along the bottom go round; up from it and down onto it by the nearest.
func _ways() -> void:
	if _foot.get_child_count() > 1:
		Menus.side_by_side(_foot.get_children())


## (tools)
func state() -> Dictionary:
	var out := {"page": page, "title": _title.text, "text": _text.text, "buttons": {}}
	for box: Container in [_grid, _col, _foot]:
		for b in box.get_children():
			out.buttons[String(b.get_meta("id"))] = (b as Button).text
	return out
