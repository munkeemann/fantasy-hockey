class_name PartyStage
extends JoinStage
## The party screen's 3D stage (#542): three slots at centre ice, facing the camera, all in side 0's colour. 0 is the middle
## one, this PC's own person; 1 the left, 2 the right. An open slot is only a faint ring. The rest is JoinStage's.

const AT := [[7.3, 0.0], [8.3, -0.56], [8.3, 0.56]]   # metres from the camera; across: 0 the middle, 1 the picture's edge
const IN := 0.3                # radians the outer two turn inward


func _init() -> void:
	name = "PartyStage"


func _ready() -> void:
	cam = Camera3D.new()
	cam.name = "StageCam"
	cam.near = 0.1
	cam.far = 500.0
	cam.cull_mask = DevOverlay.mask_for(-1)
	add_child(cam)
	_frame(16.0 / 9.0)
	cam.make_current()
	_lamp(Vector3(CAM_X + 2.0, 4.2, 0.0))
	var half_w := tan(deg_to_rad(FOV) * 0.5) * 16.0 / 9.0
	for a in AT:
		var x := float(a[1])
		_add_spot(0, Vector3(CAM_X + float(a[0]), 0.0, float(a[0]) * half_w * x), -PI * 0.5 + signf(x) * IN - (0.25 if x == 0.0 else 0.0))


func tick(dt: float) -> void:
	super(dt)
	for s in spots:
		if s.look == "":
			s["empty"] = true
			s.top = 0.0
		elif s.shown == s.look:
			s["empty"] = false
		if s.view != null:
			(s.view as Node3D).visible = not bool(s.get("empty", true))   # (no last one's body while the next is read)


func feet_of(i: int) -> Vector2:
	return cam.unproject_position((spots[i].sk as Skater).pos)


func head_of(i: int) -> Vector2:
	var top := float(spots[i].top)
	return cam.unproject_position((spots[i].sk as Skater).pos + Vector3(0.0, top if top > 0.0 else 2.1, 0.0))
