class_name ClassStage
extends JoinStage
## The compendium's 3D stage: one class at a time, standing at centre ice on the left of the picture, turning slowly.
## The join screen's stage (JoinStage: models read in the background, put together once and kept, all of it gone with
## the stage) with two spots on one place: 0 the Realm's body in team 0's colour, 1 the Greenskins' in team 1's. Both
## are kept ready, and only the one picked (side) is drawn, so switching is instant.
##
## Game owns one while the compendium is open (Game.show_class_stage); Compendium says what stands there (show_class),
## and turns it by hand (turn_by: a drag of the mouse, the right stick). Left alone for a moment it turns by itself.

const EYE := Vector3(-7.8, 1.55, 2.46)   # the camera, the skater at the middle of the ice: 570 px left of the picture's middle
const EYE_FOV := 28.0          # degrees up and down on a 16:9 picture
const FEET := 0.58             # the skater's feet are this far from the picture's middle to its bottom edge
const SPIN := 0.45             # rad/s it turns by itself
const REST := 2.5              # s after a hand's turn before it does again

var side := 0                  # the faction shown: 0 the Realm's body, 1 the Greenskins'
var shown := true              # off: an empty ice (the compendium's How to play)
var yaw := -PI * 0.5 - 0.35    # which way the skater faces (-PI / 2: straight at the camera)
var _still := 0.0              # s left before it turns by itself


func _init() -> void:
	name = "ClassStage"


func _ready() -> void:
	cam = Camera3D.new()
	cam.name = "ClassCam"
	cam.near = 0.1
	cam.far = 500.0
	cam.cull_mask = DevOverlay.mask_for(-1)
	add_child(cam)
	_frame(16.0 / 9.0)
	cam.make_current()
	_lamp(EYE + Vector3(1.8, 2.4, -0.6))
	for t in 2:
		_add_spot(t, Vector3.ZERO, yaw)


func _frame(aspect: float) -> void:
	if is_equal_approx(aspect, _aspect) or aspect <= 0.0:
		return
	_aspect = aspect
	var t := tan(deg_to_rad(EYE_FOV) * 0.5)
	var pitch := atan(EYE.y / -EYE.x) - atan(FEET * t)   # (the same on every picture, as the planks keep their place)
	if aspect < 16.0 / 9.0:
		t *= (16.0 / 9.0) / aspect   # (the same width of ice, more above and below)
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.fov = rad_to_deg(atan(t)) * 2.0
	cam.position = EYE
	cam.rotation = Vector3(-pitch, -PI * 0.5, 0.0)


## The class to stand there, in both factions' bodies.
func show_class(role: String) -> void:
	var list := []
	for f in UiText.faction_ids().slice(0, 2):
		list.append({"look": "%s_%s" % [f, role], "hand": 1.0, "light": 1.0})
	set_spots(list)


## Turned by hand: radians, + turns its near side to the right of the picture.
func turn_by(rad: float) -> void:
	if rad != 0.0:
		yaw = wrapf(yaw + rad, -PI, PI)
		_still = REST


func tick(dt: float) -> void:
	_still = maxf(_still - dt, 0.0)
	if _still <= 0.0:
		yaw = wrapf(yaw + SPIN * dt, -PI, PI)
	for s in spots:
		var sk: Skater = s.sk
		sk.facing = yaw
		sk.vel = sk.forward() * IDLE_SPEED
	super(dt)
	for i in spots.size():
		var s: Dictionary = spots[i]
		var on := is_up(i) and shown and i == side
		(s.ring as Node3D).visible = on
		if s.view != null:
			(s.view as Node3D).visible = on


## Spot i's body is the class asked for (a moment after picking one, the model is still being read).
func is_up(i: int) -> bool:
	return String(spots[i].look) != "" and spots[i].shown == spots[i].look
