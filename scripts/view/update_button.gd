class_name UpdateButton
extends VBoxContainer
## The front menu's UPDATE (the in-game updater, scripts/updater.gd): a button and a line under it, at the top of the
## front menu's column (d-pad up from PLAY reaches it). Hidden unless a release build has something to say:
##   a newer release is out    UPDATE TO BUILD 43, and what a press does
##   pressed                   DOWNLOADING 40%, then INSTALLING (the menus and matches carry on meanwhile)
##   installed                 RESTARTING: the new build starts a moment later, once the front menu shows (a match
##                             is never cut short: after one, the restart waits for the front menu)
##   installed on the Deck     QUIT TO FINISH: the Deck's build doesn't restart itself (scripts/updater.gd says
##                             why); a press quits, and the person starts it again from Steam
##   failed                    TRY THE UPDATE AGAIN, and why (the game is as it was)
##   just updated              "Updated to build 43." (no button)
## A dev run (the editor, play.bat), a quiet check that failed, or an up-to-date build: nothing shows.

const RESTART_DELAY := 1.2     # s showing RESTARTING before the new build starts

var button: Button
var line: Label
var _upd: Updater
var _shown := ""
var _restart_t := -1.0


func _init() -> void:
	add_to_group("update_button")
	add_theme_constant_override("separation", 4)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button = Button.new()
	button.custom_minimum_size = Vector2(380, 60)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.set_meta("id", "update")
	button.add_theme_color_override("font_color", UiTheme.GOLD)
	button.pressed.connect(press)
	button.mouse_entered.connect(button.grab_focus)
	add_child(button)
	line = UiTheme.label("", "Small")
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size = Vector2(700, 0)
	add_child(line)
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


## What it shows, in one line (tests and --update-menu).
func summary() -> String:
	if not visible:
		return "nothing (hidden)"
	return "%s / %s" % [button.text if button.visible else "(no button)", line.text]


func _process(dt: float) -> void:
	var u := updater()
	if u == null:
		return
	var key := "%s|%d|%s|%s" % [u.state, u.downloaded / 1000000, u.message, u.updated]
	if key != _shown:
		_shown = key
		refresh()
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
	var build := int(u.release.get("build", 0)) if u != null else 0
	var show := true
	button.visible = true
	match s:
		"available":
			button.text = "UPDATE TO BUILD %d" % build
			line.text = "A newer build is out (you have build %d). UPDATE downloads it (%s), puts it in place of this " \
					% [int(u.mine.build), Updater.size_text(int(u.asset().get("size", 0)))] \
					+ ("one and restarts the game." if u.restarts_itself() else "one; then you start it again from Steam.") \
					+ " Your settings stay as they are."
		"downloading":
			var pct := 0 if u.total <= 0 else clampi(u.downloaded * 100 / u.total, 0, 100)
			button.text = "DOWNLOADING %d%%" % pct
			line.text = "Build %d: %s of %s. You can keep playing; %s" % [build, Updater.size_text(u.downloaded),
					Updater.size_text(u.total), "the game restarts when you're back on this menu." if u.restarts_itself()
					else "once it's in place, quit and start Frostbreak again from Steam."]
		"installing":
			button.text = "INSTALLING ..."
			line.text = "Putting build %d in place." % build
		"done":
			button.text = "RESTARTING ..." if u.restarts_itself() else "QUIT TO FINISH"
			line.text = u.message
		"failed":
			button.text = "TRY THE UPDATE AGAIN"
			line.text = "The update didn't work: %s Your game is as it was. The new build is also at %s" \
					% [u.message, Updater.RELEASES]
		_:
			show = u != null and u.updated and s in ["idle", "checking", "none"]
			button.visible = false
			line.text = "Updated to build %d." % int(u.mine.get("build", 0)) if show else ""
	if (not show or not button.visible) and button.has_focus():
		button.release_focus()
	visible = show
