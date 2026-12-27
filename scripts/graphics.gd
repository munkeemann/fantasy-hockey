class_name Graphics
extends RefCounted
## The graphics options (#549, "Graphics options: quality, resolution, frame cap, V-sync"): what Settings' VIDEO page does to
## the renderer. Game calls apply() when it starts and after a change, dress() on every arena it builds, and SplitScreen and
## the compendium's stage fit() their own viewports, so every view has the same. All of it takes effect at once.
##
## A view only: nothing here reaches the sim. It runs in fixed 60 Hz steps whatever the picture does (Godot does as many
## steps a frame as the time asks for), so a frame cap changes how smooth the match looks, never how it plays.

## Each quality ("quality" 1-3), and what it really changes:
##   msaa      the edges: samples a pixel (-1: the project's, 4x); fxaa: the cheap filter instead
##   shadow    the arena's one shadow-casting light: its map's size in pixels (-1: the project's; 0: no cast shadows. The soft
##             dark spots under the skaters and the puck are drawn apart and always there)
##   soft      how smooth that shadow's edge is (RenderingServer.SHADOW_QUALITY_*; -1: the project's)
##   glow      the light round lamps, fires and spells
##   fans      the share of the modelled, moving fans (at the glass, the castle's front row, the tavern's guests); the painted
##             crowd behind them is always there
##   snow      the share of the flakes off the skates and in the Bulwark's blizzard
## High is the game exactly as it was before there was a choice.
const LEVELS := [
	{"name": "Low", "msaa": Viewport.MSAA_DISABLED, "fxaa": true, "shadow": 0, "soft": 0, "glow": false, "fans": 0.0, "snow": 0.4,
		"line": "Low: no cast shadows or glow, a painted crowd, less snow. The fastest."},
	{"name": "Medium", "msaa": Viewport.MSAA_2X, "fxaa": false, "shadow": 2048, "soft": 1, "glow": true, "fans": 0.5, "snow": 0.7,
		"line": "Medium: plainer shadows and edges, half the moving fans."},
	{"name": "High", "msaa": -1, "fxaa": false, "shadow": -1, "soft": -1, "glow": true, "fans": 1.0, "snow": 1.0,
		"line": "High: every shadow, the glow, the whole crowd and all the snow."},
]
## What Settings' VIDEO rows are called here: a change to one of these is apply()'s.
const KEYS := ["quality", "render_scale", "fps_cap", "vsync"]
const CAST := "gfx_casts"      # on a light or an environment: how it was built (its shadow, its glow)


static func level() -> Dictionary:
	return LEVELS[clampi(int(Settings.val("quality")), 1, LEVELS.size()) - 1]


static func names() -> Array:
	return LEVELS.map(func(l: Dictionary) -> String: return l.name)


static func _project(what: String) -> int:
	return int(ProjectSettings.get_setting_with_override("rendering/" + what))


static func msaa() -> int:
	return int(level().msaa) if int(level().msaa) >= 0 else _project("anti_aliasing/quality/msaa_3d")


## Frames a second at most (0: no cap).
static func cap() -> int:
	var c := String(Settings.val("fps_cap"))
	return int(c) if c.is_valid_int() else 0


## The whole program's: the shadow map, the cap, V-sync; and the main window's view.
static func apply(root: Viewport) -> void:
	var q := level()
	fit(root)
	var size := _project("lights_and_shadows/directional_shadow/size") if int(q.shadow) < 0 else maxi(int(q.shadow), 256)
	RenderingServer.directional_shadow_atlas_set_size(size, bool(_project("lights_and_shadows/directional_shadow/16_bits")))
	RenderingServer.directional_soft_shadow_filter_set_quality(int(q.soft) if int(q.soft) >= 0
			else _project("lights_and_shadows/directional_shadow/soft_shadow_filter_quality"))
	SnowSpray.share = float(q.snow)
	Engine.max_fps = cap()
	if DisplayServer.get_name() != "headless":
		var want := DisplayServer.VSYNC_ENABLED if bool(Settings.val("vsync")) else DisplayServer.VSYNC_DISABLED
		if DisplayServer.window_get_vsync_mode() != want:
			DisplayServer.window_set_vsync_mode(want)


## One 3D view: its edges and its render scale (the 3D picture drawn smaller and sharpened up by FSR 1; the words and menus
## stay at the window's own size). scaled: false for a view with a see-through background, which FSR can't do.
static func fit(vp: Viewport, scaled := true) -> void:
	vp.msaa_3d = msaa() as Viewport.MSAA
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if bool(level().fxaa) else Viewport.SCREEN_SPACE_AA_DISABLED
	var k := clampf(float(Settings.val("render_scale")), 0.5, 1.0) if scaled else 1.0
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if k < 0.999 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = k


## An arena (RinkView and its kin) as the quality has it: which lights cast shadows, the glow, the moving fans.
static func dress(arena: Node) -> void:
	var q := level()
	for l: Light3D in arena.find_children("*", "Light3D", true, false):
		if not l.has_meta(CAST):
			l.set_meta(CAST, l.shadow_enabled)
		l.shadow_enabled = bool(l.get_meta(CAST)) and int(q.shadow) != 0
	for w: WorldEnvironment in arena.find_children("*", "WorldEnvironment", true, false):
		if w.environment == null:
			continue
		if not w.has_meta(CAST):
			w.set_meta(CAST, w.environment.glow_enabled)
		w.environment.glow_enabled = bool(w.get_meta(CAST)) and bool(q.glow)
	for c in arena.find_children("*", "Node", true, false):
		if c is CrowdLife:
			(c as CrowdLife).set_share(float(q.fans))
