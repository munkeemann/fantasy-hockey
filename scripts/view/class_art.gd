class_name ClassArt
extends RefCounted
## The December classes' art hook (#386 the Dragon-Knight, #387 the Bulwark, #389 the Riftweaver, #388 the Bard): their
## models and sticks aren't made yet (Meshy comes later). Until assets/skaters/<look>.glb exists, SkaterView draws a
## stand-in: another look's model (a body of the same weight that carries the plain built stick), with a see-through
## glaze of the class's colour over it so it can be told apart. When the real model is built (tools/skaters/build_all.py
## LOOKS, its stick in STICK_MODELS, as for every class), its file is there and this table stops mattering: delete the
## look's row then. One row per look: [the stand-in look, the glaze].

const DIR := "res://assets/skaters/"
const STAND_INS := {
	"realm_dragon": ["realm_medium", Color(1.0, 0.36, 0.08)],        # #386: ember red-orange
	"greenskins_dragon": ["greenskins_medium", Color(1.0, 0.36, 0.08)],
	"realm_bulwark": ["realm_medium", Color(0.45, 0.75, 1.0)],          # #387: ward blue
	"greenskins_bulwark": ["greenskins_medium", Color(0.45, 0.75, 1.0)],
	"realm_riftweaver": ["realm_light", Color(0.6, 0.35, 1.0)],          # #389: rift violet
	"greenskins_riftweaver": ["greenskins_light", Color(0.6, 0.35, 1.0)],
	"realm_bard": ["realm_light", Color(1.0, 0.8, 0.3)],          # #388: song gold
	"greenskins_bard": ["greenskins_light", Color(1.0, 0.8, 0.3)],
}
const GLAZE := 0.3              # how much of the glaze shows over the stand-in's own paint

static var _glazes := {}


## The model to draw for `look`: its own when it has been built, else its stand-in's.
static func model(look: String) -> String:
	if not STAND_INS.has(look) or ResourceLoader.exists(DIR + look + ".glb"):
		return look
	return String(STAND_INS[look][0])


## Whether `look` is drawn as a stand-in now.
static func standing_in(look: String) -> bool:
	return model(look) != look


## Puts the class's glaze over a stand-in's meshes (nothing for a look drawn as itself).
static func mark(root: Node, look: String) -> void:
	if not standing_in(look):
		return
	var c: Color = STAND_INS[look][1]
	var key := c.to_html()
	if not _glazes.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(c, GLAZE)
		_glazes[key] = m
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		(n as GeometryInstance3D).material_overlay = _glazes[key]
