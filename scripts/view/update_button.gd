class_name UpdateButton
extends PanelContainer
## The front menu's word about a new version (the in-game updater, scripts/updater.gd; made hard to miss and free of
## builds and zips for #350: friends get this game who have never heard of either): a gold-framed, slowly glowing board
## at the top right of the front menu (up or right from PLAY reaches its button). One press does it all, and nothing
## happens without it: it's a big download. Hidden unless a release build has something to say:
##   a newer release is out    A NEW VERSION IS OUT, UPDATE, and what a press does
##   pressed                   DOWNLOADING 40% with a bar, then PUTTING IT IN PLACE (menus and matches carry on)
##   installed                 STARTING AGAIN: the new build starts a moment later, once the front menu shows (a match
##                             is never cut short: after one, the restart waits for the front menu)
##   installed on the Deck     QUIT TO FINISH: the Deck's build doesn't restart itself (scripts/updater.gd says
##                             why); a press quits, and the person starts it again from Steam
##   failed                    TRY AGAIN, and why (the game is as it was)
##   just updated              "Updated ..." (no button)
## A dev run (the editor, play.bat), a quiet check that failed, or an up-to-date build: nothing shows. While it is on
## screen it also has the updater look again now and then (Updater.RECHECK), so a game left open notices a new version.

const RESTART_DELAY := 1.2     # s showing STARTING AGAIN before the new build starts
const WIDTH := 600.0
const PULSE := 2.2             # s: one slow glow of the frame

var button: Button
var line: Label
var head: Label
var bar: ProgressBar
var _frame: StyleBoxFlat
var _upd: Updater
var _shown := ""
var _restart_t := -1.0
var _pulse := 0.0


func _init() -> void:
	add_to_group("update_button")
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_frame = UiTheme.box(Color(UiTheme.OAK, 0.94), UiTheme.GOLD, 3, 8, 20)
	add_theme_stylebox_override("panel", _frame)
	var v := UiTheme.vbox(10)
	add_child(v)
	head = UiTheme.label("", "Head")
	head.add_theme_font_size_override("font_size", UiTheme.F_H2)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(head)
	button = Button.new()
	button.custom_minimum_size = Vector2(420, 66)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.set_meta("id", "update")
	button.add_theme_color_override("font_color", UiTheme.GOLD)
	button.pressed.connect(press)
	button.mouse_entered.connect(button.grab_focus)
	v.add_child(button)
	bar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(420, 14)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", UiTheme.box(UiTheme.NIGHT, Color(UiTheme.IRON, 0.8), 1, 4, 0))
	bar.add_theme_stylebox_override("fill", UiTheme.box(UiTheme.GOLD, UiTheme.GOLD, 0, 4, 0))
	v.add_child(bar)
	line = UiTheme.label("", "", UiTheme.WOOD_TEXT)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size = Vector2(WIDTH, 0)
	v.add_child(line)
	visible = false


## The updater: on the root beside the game (scripts/boot.gd), none in tools that start the game by hand.
func updater() -> Updater:
	if _upd == null or not is_instance_valid(_upd):
		_upd = get_node_or_null("/root/Updater") as Updater
	return _upd


func press() -> void:
	var u := updater()
	if u != null and u.state in ["available", "failed"]:
		Audio.ui("select")
		u.install()
	elif u != null and u.state == "done" and not u.restarts_itself() and not u.dry_run:
		get_tree().quit()


## What it shows, in one line (tests and --update-menu): "<button> / <the words under it>".
func summary() -> String:
	if not visible:
		return "nothing (hidden)"
	return "%s / %s" % [button.text if button.visible else "(no button)", line.text]


func _process(dt: float) -> void:
	var u := updater()
	if u == null:
		return
	var key := "%s|%d|%s|%s|%s" % [u.state, u.downloaded / 1000000, u.message, u.updated, u.wanted]
	if key != _shown:
		_shown = key
		refresh()
	var front := is_visible_in_tree() or (not visible and (get_parent() as Control).is_visible_in_tree())
	if front:
		u.look_again(Updater.RECHECK, false)
	if visible:
		_pulse = fmod(_pulse + dt / PULSE, 1.0)
		var glow := 0.5 - 0.5 * cos(_pulse * TAU) if u.state == "available" else 0.0
		_frame.border_color = UiTheme.GOLD.lerp(Color.WHITE, 0.45 * glow)
		_frame.shadow_color = Color(UiTheme.AMBER, 0.15 + 0.4 * glow)
		_frame.shadow_size = 4 + roundi(10.0 * glow)
	if u.state == "done" and is_visible_in_tree() and u.restarts_itself():
		if _restart_t < 0.0:
			_restart_t = RESTART_DELAY
		_restart_t -= dt
		if _restart_t <= 0.0:
			_restart_t = INF   # (once)
			u.restart()


## Follows the updater's state.
func refresh() -> void:
	var u := updater()
	var s := u.state if u != null else "off"
	if u != null and u.wanted:
		s = "looking"   # (pressed: the newest release is looked up before the download)
	var itself := u != null and u.restarts_itself()
	var after := "it starts again when you're back on this menu." if itself \
			else "once it's in, quit and start Frostbreak again from Steam."
	var show := true
	button.visible = true
	bar.visible = false
	match s:
		"available":
			head.text = "A NEW VERSION IS OUT"
			button.text = "UPDATE"
			line.text = "One press: the game downloads it (%s), then %s You can play meanwhile, and your settings stay." \
					% [Updater.size_text(int(u.asset().get("size", 0))), "starts again by itself." if itself
					else "you quit and start it again from Steam."]
		"looking":
			head.text = "GETTING THE NEW VERSION"
			button.text = "ONE MOMENT ..."
			line.text = "Looking up the newest version."
		"downloading":
			head.text = "GETTING THE NEW VERSION"
			var pct := 0 if u.total <= 0 else clampi(u.downloaded * 100 / u.total, 0, 100)
			button.text = "DOWNLOADING %d%%" % pct
			bar.visible = true
			bar.value = pct
			line.text = "%s of %s. You can keep playing: %s" % [Updater.size_text(u.downloaded), Updater.size_text(u.total),
					after]
		"installing":
			head.text = "GETTING THE NEW VERSION"
			button.text = "PUTTING IT IN PLACE ..."
			line.text = "Almost there. Please leave the game open."
		"done":
			head.text = "THE NEW VERSION IS IN"
			button.text = "STARTING AGAIN ..." if itself else "QUIT TO FINISH"
			line.text = u.message
		"failed":
			head.text = "THE UPDATE DIDN'T WORK"
			button.text = "TRY AGAIN"
			line.text = "%s Your game is as it was. The newest one is also at %s" % [u.message, Updater.PLAY_PAGE]
		_:
			show = u != null and u.updated and s in ["idle", "checking", "none"]
			button.visible = false
			head.text = "UPDATED"
			line.text = "You're on the new version now (build %d)." % int(u.mine.get("build", 0)) if show else ""
	if (not show or not button.visible) and button.has_focus():
		button.release_focus()
	visible = show
