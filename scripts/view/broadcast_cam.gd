class_name BroadcastCam
extends Camera3D
## The broadcast camera: high in the stands on the -x side, looking across the ice, sliding along with the puck so the
## play stays in the middle. Team 0 attacks +z (to the left of the picture from this side). It is the view behind the
## menus and in bots-only matches, and SplitScreen mirrors it into a split cell nobody has.

## Its place grows with the rink (Rink.SCALE, #56), so it frames a bigger rink the same way.
const HEIGHT := 17.0 * Rink.SCALE
const BACK := -30.0 * Rink.SCALE   # x of the camera (the rink's sideboards are at -Rink.HALF_W)
const FOV := 42.0
const SLIDE := 0.8             # how far along with the puck it slides (of the puck's z)
const FOLLOW := 2.2            # 1/s

var focus := Vector3.ZERO
var _shake := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	fov = FOV
	near = 0.3
	far = 500.0
	_place(0.0)


func kick(amount: float) -> void:
	_shake = maxf(_shake, amount)


## Follow the puck (smoothly; the puck can fly, the camera doesn't).
func follow(target: Vector3, dt: float) -> void:
	var tz := clampf(target.z * SLIDE, -Rink.HALF_L + 12.0 * Rink.SCALE, Rink.HALF_L - 12.0 * Rink.SCALE)
	var k := 1.0 - exp(-FOLLOW * dt)
	focus = focus.lerp(Vector3(clampf(target.x, -4.0 * Rink.SCALE, 4.0 * Rink.SCALE) * 0.3, 0.8, tz), k)
	_place(dt)


## There at once (a recorded match jumped, #349).
func jump(target: Vector3) -> void:
	_shake = 0.0
	follow(target, 100.0)


## Slow drift along the ice (behind the menus).
func drift(t: float) -> void:
	focus = Vector3(0.0, 0.8, sin(t * 0.12) * 14.0 * Rink.SCALE)
	_place(0.0)


func _place(dt: float) -> void:
	var offset := Vector3.ZERO
	if _shake > 0.0:
		offset = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * _shake * 0.4
		_shake = maxf(_shake - dt * 2.5, 0.0)
	global_position = Vector3(BACK, HEIGHT, focus.z * 0.95) + offset
	look_at(focus + offset * 0.3, Vector3.UP)


## The camera's right and forward directions on the ice (a fallback for turning a stick into skating).
func ground_axes() -> Array[Vector3]:
	var r := global_basis.x
	var f := -global_basis.z
	r.y = 0.0
	f.y = 0.0
	return [r.normalized(), f.normalized()]
