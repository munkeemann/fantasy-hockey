class_name SplitScreen
extends CanvasLayer
## Who sees what during a match. Nobody playing (bots only): the broadcast camera full screen. One person: their
## PlayerCam full screen. More: the screen is cut into cells, one SubViewport each, all rendering the main scene's
## World3D (nothing is duplicated): 2 = top / bottom, 3-4 = 2x2, 5-6 = 3x2. A cell nobody has shows the broadcast
## camera. Each person's view gets a CrossHair over it (their power meter, stamina and the name tags of everyone else);
## the broadcast views get name tags too. Hud (a higher CanvasLayer) draws the score, clock and banners once over
## the whole screen.
##
## Contract with Game: setup(m, players, broadcast, tag_texts) when a match starts (players: [{id, tag}] in cell
## order), update(skaters, dt) every rendered frame after turning the cameras (skaters: the drawn ones, interpolated),
## clear() when the match is left. A goal's replay (#89): show_replay(its camera) puts that one camera full screen for
## everyone on this PC (the cells, crosshairs and tags hidden), end_replay() puts the views back.

const SCORE_HALF_W := 300.0     # Hud's score panel: half its width and its height, with some room
const SCORE_H := 86.0

var cams := {}                  # skater id -> PlayerCam
var hairs := {}                 # skater id -> CrossHair
var broadcast: BroadcastCam
var _cells: Array[Dictionary] = []   # {id (-1: broadcast), cam, box (SubViewportContainer or null), vp, hair, tags}
var _split := false
var _bcast_tags: NameTags      # bots only: the broadcast camera's tags, full screen
var replaying := false         # a goal's replay is on screen (show_replay)
var covered := false           # #295: the scoreboard is over the views: their crosshairs and tags away (cover)


func _ready() -> void:
	layer = 0
	get_viewport().size_changed.connect(_arrange)


func _exit_tree() -> void:
	if _split:
		get_viewport().disable_3d = false


## Cells for n people on a screen of this size, in reading order (top-left first). n = 3 and 5 leave the last
## cell for the broadcast camera.
static func layout(n: int, screen: Vector2) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if n <= 0:
		return out
	var cols := 1
	var rows := 1
	if n == 2:
		rows = 2
	elif n <= 4 and n > 2:
		cols = 2
		rows = 2
	elif n > 4:
		cols = 3
		rows = 2
	for r in rows:
		var y0 := floorf(screen.y * r / rows)
		var y1 := screen.y if r == rows - 1 else floorf(screen.y * (r + 1) / rows)
		for c in cols:
			var x0 := floorf(screen.x * c / cols)
			var x1 := screen.x if c == cols - 1 else floorf(screen.x * (c + 1) / cols)
			out.append(Rect2(x0, y0, x1 - x0, y1 - y0))
	return out


## tag_texts: skater id -> its name tag ("P1", "Ranger"; goalies left out); teams: skater id -> team.
func setup(m: Match, players: Array, p_broadcast: BroadcastCam, tag_texts: Dictionary) -> void:
	clear()
	broadcast = p_broadcast
	var teams := {}
	for s in m.skaters:
		teams[s.id] = s.team
	var n := players.size()
	if n == 0:
		broadcast.make_current()
		_bcast_tags = NameTags.new()
		_bcast_tags.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(_bcast_tags)
		_bcast_tags.setup(broadcast, -1, tag_texts, teams)
		_bcast_tags.k = 0.85
		return
	_split = n > 1
	var count := layout(n, get_viewport().get_visible_rect().size).size()
	if _split:
		get_viewport().disable_3d = true   # the cells cover the screen: don't render the scene a second time under them
	for i in count:
		var id: int = players[i].id if i < n else -1
		var cell := {"id": id, "box": null, "vp": null, "hair": null, "tags": null}
		var cam: Camera3D
		if id >= 0:
			var pc := PlayerCam.new()
			pc.skater_id = id
			if m.skaters[id].is_goalie():
				pc.goalie_team = m.skaters[id].team   # #103: the goalie camera
			cams[id] = pc
			cam = pc
		else:
			cam = Camera3D.new()
			cam.near = broadcast.near
			cam.far = broadcast.far
		# #169: each camera sees only its own person's Developer overlays (none for a broadcast cell)
		cam.cull_mask = DevOverlay.mask_for(id)
		cell.cam = cam
		if _split:
			var box := SubViewportContainer.new()
			box.stretch = true
			box.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(box)
			var vp := SubViewport.new()
			_match_root(vp)
			box.add_child(vp)
			vp.add_child(cam)
			cell.box = box
			cell.vp = vp
		else:
			add_child(cam)
		cam.make_current()
		_cells.append(cell)
	# Overlays after every view so they draw on top.
	for cell in _cells:
		if cell.id < 0:
			var t := NameTags.new()
			add_child(t)
			t.setup(cell.cam, -1, tag_texts, teams)
			cell.tags = t
			continue
		var hair := CrossHair.new()
		add_child(hair)
		var s := m.skaters[cell.id]
		var tag := ""
		var dev := "kb1"
		for p in players:
			if p.id == cell.id:
				tag = p.get("called", p.tag)
				dev = String(p.get("device", ""))
		hair.setup(cell.cam, s, tag, _split, tag_texts, teams, dev)
		cell.hair = hair
		hairs[cell.id] = hair
		(cell.cam as PlayerCam).reset_behind(s)
	_arrange()


## One skater's name tag says `text` on every view, in gold when `gold`, else its team's colour (#199: practice's
## Passing drill marks its target).
func set_tag(id: int, text: String, gold: bool) -> void:
	var all: Array = [_bcast_tags]
	for cell in _cells:
		all.append(cell.tags)
		if cell.hair != null:
			all.append((cell.hair as CrossHair).tags)
	for t in all:
		if t != null:
			(t as NameTags).set_text(id, text, gold)


## A SubViewport renders like the main window does.
func _match_root(vp: SubViewport) -> void:
	var root := get_viewport()
	vp.msaa_3d = root.msaa_3d
	vp.screen_space_aa = root.screen_space_aa
	vp.use_taa = root.use_taa
	vp.use_debanding = root.use_debanding
	vp.scaling_3d_mode = root.scaling_3d_mode
	vp.scaling_3d_scale = root.scaling_3d_scale
	vp.positional_shadow_atlas_size = root.positional_shadow_atlas_size
	vp.gui_disable_input = true   # (#549: Graphics has fitted the main window; refit does the cells after a change)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS


## The graphics options changed (#549): every cell again as the main window is now.
func refit() -> void:
	for cell in _cells:
		if cell.vp != null:
			Graphics.fit(cell.vp)


## Window pixels per canvas unit (the project stretches canvas items): cells render at the real pixel count.
func _pixel_scale() -> float:
	return clampf(get_viewport().get_final_transform().get_scale().x, 0.25, 4.0)


func _arrange() -> void:
	if _cells.is_empty():
		return
	var rects := layout(hairs.size(), get_viewport().get_visible_rect().size)
	var k := _pixel_scale()
	var mid := get_viewport().get_visible_rect().size.x * 0.5
	for i in _cells.size():
		var cell: Dictionary = _cells[i]
		var r: Rect2 = rects[i]
		if cell.box != null:
			var box := cell.box as SubViewportContainer
			box.position = r.position
			box.scale = Vector2.ONE / k
			box.size = (r.size * k).round()
		for key in ["hair", "tags"]:
			if cell[key] == null:
				continue
			var c := cell[key] as Control
			c.position = r.position
			c.size = r.size
		if cell.hair != null:
			# The score panel sits over the top middle of the screen: a tag that would be under it goes below it.
			(cell.hair as CrossHair).set_top_inset(SCORE_H if (r.position.y < 1.0 and r.position.x + 16.0 < mid + SCORE_HALF_W
					and r.position.x + 330.0 > mid - SCORE_HALF_W) else 0.0)
		if cell.tags != null:
			(cell.tags as NameTags).k = clampf(minf(r.size.x / 1600.0, r.size.y / 900.0) * 1.6, 0.7, 1.0)
		if cell.cam is PlayerCam:
			(cell.cam as PlayerCam).fit_aspect(r.size.x / maxf(r.size.y, 1.0))


## Cell rectangles on screen (canvas units), in cell order.
func cell_rects() -> Array[Rect2]:
	return layout(hairs.size(), get_viewport().get_visible_rect().size)


func cells() -> Array[Dictionary]:
	return _cells


func is_split() -> bool:
	return _split


## One person full screen: their crosshair's marks (CrossHair.marks_rect); else Rect2().
func single_marks() -> Rect2:
	if _cells.size() == 1 and _cells[0].hair != null:
		return (_cells[0].hair as CrossHair).marks_rect()
	return Rect2()


## Every rendered frame: cameras follow, overlays catch up. skaters: the drawn (interpolated) ones; falling: skater id
## -> whether its meter is on the way down (Game tracks it).
func update(skaters: Array, dt: float, falling: Dictionary = {}) -> void:
	for cell in _cells:
		if cell.id >= 0:
			var s: Skater = skaters[cell.id]
			var pc := cell.cam as PlayerCam
			pc.set_hand(s.stick_side)    # over the stick side's shoulder (#88; practice's Shoots row can change it)
			if s.sitting:           # #563: off the ice: the broadcast camera's picture, no crosshair
				pc.global_transform = broadcast.global_transform
				pc.fov = broadcast.fov
				if cell.hair != null:
					(cell.hair as CrossHair).visible = false
				cell.sat = true
				continue
			if cell.get("sat", false):
				cell.sat = false
				pc.reset_behind(s)
				if cell.hair != null:
					(cell.hair as CrossHair).visible = true
			pc.follow(s.pos, s.vel, dt)
			if cell.hair != null:
				var hair := cell.hair as CrossHair
				# The shot's meter (LT), or the pass's (A, #86: it fills and stays full, never falling).
				var p := s.charge if s.charge >= 0.0 else (s.pass_charge if s.pass_charge >= 0.0 else -1.0)
				hair.bands = not s.guide_armed   # #329
				hair.set_power(p, s.charge >= 0.0 and bool(falling.get(s.id, false)), _shot_word(s))
				hair.set_stamina(s.stamina, float(s.stats().get("stamina", 1.0)))
				hair.set_cooldowns(s, dt)   # #165: the ability's and the body check's icons
				hair.tags.update(skaters, dt)
		else:
			var cam := cell.cam as Camera3D
			cam.global_transform = broadcast.global_transform
			cam.fov = broadcast.fov
			if cell.tags != null:
				(cell.tags as NameTags).update(skaters, dt)
	if _bcast_tags != null:
		_bcast_tags.update(skaters, dt)


## A faceoff: every camera behind its skater facing the way its team attacks.
## The word beside the shot's bar (#217): the shot a let-go would make now, "" when LT isn't held with the puck.
static func _shot_word(s: Skater) -> String:
	if s.slap_t >= 0.0:
		return "SLAP"
	if s.charge < 0.0 or not s.has_puck or s.charge_t < 0.0:
		return ""
	return String(Match.held_shot(s.charge_t)[0]).to_upper()


func reset_behind(m: Match, facing := false) -> void:
	for id in cams:
		(cams[id] as PlayerCam).reset_behind(m.skaters[id], facing)


## Shake the cameras near a big moment (full amount within a few metres, none past 18 m).
func kick_near(at: Vector3, amount: float) -> void:
	for id in cams:
		var pc := cams[id] as PlayerCam
		var k := clampf(1.3 - pc.pivot.distance_to(at) / 14.0, 0.0, 1.0)
		if k > 0.0:
			pc.kick(amount * k)


## A goal's replay (#89): its camera full screen on the main window, every cell and overlay hidden (in split screen the
## main window draws the scene again while it's on).
func show_replay(replay_cam: Camera3D) -> void:
	replaying = true
	for id in hairs:
		(hairs[id] as CrossHair).pops.clear()   # (#295: not left over after it)
	if _split:
		get_viewport().disable_3d = false
	for cell in _cells:
		for key in ["box", "hair", "tags"]:
			if cell[key] != null:
				(cell[key] as CanvasItem).visible = false
		if cell.vp != null:
			(cell.vp as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED   # (not drawn meanwhile)
	if _bcast_tags != null:
		_bcast_tags.visible = false
	replay_cam.make_current()


## The scoreboard is held over the views (#295), or let go: their crosshairs, icons and name tags away meanwhile.
func cover(on: bool) -> void:
	if on == covered:
		return
	covered = on
	for cell in _cells:
		for key in ["hair", "tags"]:
			if cell[key] != null:
				(cell[key] as CanvasItem).visible = not covered and not replaying
	if _bcast_tags != null:
		_bcast_tags.visible = not covered and not replaying


## The replay is over: the views as they were.
func end_replay() -> void:
	if not replaying:
		return
	replaying = false
	for cell in _cells:
		for key in ["box", "hair", "tags"]:
			if cell[key] != null and is_instance_valid(cell[key]):
				(cell[key] as CanvasItem).visible = key == "box" or not covered
		if cell.vp != null and is_instance_valid(cell.vp):
			(cell.vp as SubViewport).render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if _bcast_tags != null:
		_bcast_tags.visible = not covered
	if _split:
		get_viewport().disable_3d = true
	elif _cells.size() == 1:
		(_cells[0].cam as Camera3D).make_current()
	elif broadcast != null and broadcast.is_inside_tree():
		broadcast.make_current()


func clear() -> void:
	replaying = false
	covered = false
	for cell in _cells:
		for key in ["hair", "tags", "box", "cam"]:
			var n: Node = cell[key]
			if n != null and is_instance_valid(n) and not n.is_queued_for_deletion():
				if n.get_parent() != null:
					n.get_parent().remove_child(n)
				n.queue_free()
	_cells.clear()
	cams.clear()
	hairs.clear()
	if _bcast_tags != null:
		_bcast_tags.queue_free()
		_bcast_tags = null
	if _split:
		get_viewport().disable_3d = false
	_split = false
	if broadcast != null and broadcast.is_inside_tree():
		broadcast.make_current()
