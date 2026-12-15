class_name Controls
extends RefCounted
## Reads one input device (the keyboard and mouse, or a gamepad) into an Intent each physics tick, its menu presses,
## and how far its player turned their camera. Devices: "kb1" (keyboard + mouse: one player), "pad0", "pad1", ...
## The controls are docs/DESIGN.md's:
##
##             keyboard + mouse        gamepad
##   skate     W A S D                 left stick          (camera-relative)
##   aim       mouse                   right stick
##   shoot     left mouse or Q         LT                  held: the power meter; let go to shoot exactly at the
##                                                         crosshair (#86: only shoots; the left stick has no say)
##   sprint    Shift                   RT
##   body      E                       LB                  the body check (#75; Sean's hit, moved from X), no puck
##   stick     right mouse             X                   with the puck a deke; without it the stick check (#77),
##                                                         aimed by the right stick / a flick of the mouse
##   backwards Z or mouse back button RB             held, without the puck: skate backwards (#216): the body keeps its facing, the
##                                                         left stick moves it any way without turning; slower, no
##                                                         sprint. With the puck the dangles (#218, Match._dangle_input):
##                                                         a tap by the left stick (back: toe drag; a side: the puck
##                                                         across; ahead: between the legs, light classes), held: the
##                                                         shield. (RB was Sean's poke check, #54, until #77)
##   stop      Ctrl or C               B                   hockey stop
##   pass      Space                   A                   with the puck, held: the pass's meter; let go to pass along
##                                                         the ice the way the left stick points (relative to the
##                                                         skater; ahead when centred). Without it, held: the block,
##                                                         down on one knee (#154; it was a call for a pass).
##                                                         (#86: it was the Dash, the class's quick move, #62)
##   ability   V                       Y                   the class ability (#62): a fantasy move of the character's
##                                                         own (the barbarian's bat swing, #63; the others none yet)
##   turn      R or middle mouse       R3 (right stick in) quick turn: the camera swings round 180 degrees
##   puck cam  F                       L3 (left stick in)  toggle: the camera follows the puck (#62: no longer Y). L3
##                                                         only with Settings' "Puck cam on L3" on (#109, off by
##                                                         default: l3_cam); F works either way
##   pause     Esc                     Start (or Back; in practice Start only)
##   puck      G                       Back (Select)       practice only (#85): the puck onto your stick wherever you are
## In goal (#103, the owner: "add a goalie mode where the user can play as the goalie"; `goalie`, set by Game for a
## person playing a goalie; Goalie.person_step does what they mean):
##   slide     W A S D                 left stick          in and round the crease (camera behind the net: up is up-ice)
##   glove     Q                       right stick flicked up-left       (top left)
##   blocker   E                       right stick flicked up-right      (top right)
##   left pad  Z                       right stick flicked down-left     (bottom left)
##   right pad C                       right stick flicked down-right    (bottom right)
##   five-hole X                       right stick flicked straight down, or LT + RT together
##   cover     F                       X                   cover a loose puck in reach / freeze the one you hold
##   pass      Space                   A                   with the puck: hold and let go, the left stick's way (up-ice
##                                                         when centred); a slow loose puck in reach: onto your stick
##   clear     left mouse or R         LT                  with the puck: a hard lifted clear the left stick's way
##   pause     Esc                     Start
##   A flick fires once, past FLICK_FIRE; the stick must come back inside FLICK_REARM before the next. The goalie's left
##   is the screen's left (the camera is behind it). The camera doesn't turn: no aim, no crosshair, no quick turn.
## Join screen:
##   join      Space                   A
##   team      Q / E (A / D)           LB / RB (stick or d-pad left / right; in a match E / LB: body check)
##   class     W / S                   stick or d-pad up / down
##   factions  F                       Y                   swap the teams' factions (in a match F: puck cam, Y: ability)
##   hand      H                       X                   shoot left or right (#44; practice too; in a match X: stick)
##   start     Enter                   Start
##   back      Esc                     B                   leave your card (or the screen, without one)
##
## The camera turns with the mouse (Game feeds it mouse motion while the mouse is captured) or the right stick; the shot
## goes along the crosshair (Game puts the camera's ray in Intent.aim / aim_from). No aim help of any kind.
## Shooting mode Precision (Settings "shot_mode" 2, #33): while LT is held the right stick turns the camera at
## `precise` of its speed, eased in and out over PRECISE_EASE, for small adjustments while the meter fills.
## The stick check (#77): the right stick also aims it (Intent.rs, every tick); the keyboard's is a flick of the mouse
## (FLICK_*). While it waits for that aim or sweeps (aim_hold, Game sets it from the skater), the right stick and the
## mouse don't turn the camera.

const DEADZONE := 0.2          # left stick, radial; rescaled so just past it is a slow glide
const AIM_DEADZONE := 0.15     # right stick, radial
const AIM_OUTER := 0.95        # right stick: full speed from here out
const AIM_CURVE := 2.0         # right stick response: deflection^2, fine aim near the centre
const AIM_YAW_RATE := 2.8      # radians per second at full tilt
const AIM_PITCH_RATE := 1.8
const MOUSE_SENS := 0.0025     # radians per pixel
const TRIGGER_ON := 0.35
const PRECISE_EASE := 0.08     # seconds for the right stick to slow down (LT pressed) or speed back up (let go)
const FLICK_MIN := 4.0         # px of mouse motion in a tick (decaying, FLICK_KEEP) before it aims a stick check (#77)
const FLICK_FULL := 16.0       # px: a flick this big is the stick pushed all the way
const FLICK_KEEP := 0.5        # of the flick kept to the next tick (a flick spreads over a few ticks)
const SAVE_FIRE := 0.6         # #103, in goal: the right stick pushed this far is a save move's flick ...
const SAVE_REARM := 0.3        # ... and it must come back inside this before the next one fires

var device := "kb1"
var pad := -1
var invert_y := false
var sens := 1.0                # the camera sensitivity setting: x the mouse's and the right stick's turn
var l3_cam := false            # #109: L3 toggles the puck cam only with Settings "l3_puck_cam" on (Game sets it)
var precise := 1.0             # the right stick's speed while LT is held: 1 in Classic, Settings "precise_aim" in Precision
var _slow := 1.0               # the right stick's speed now (eases toward `precise` while LT is held, else 1)
var _was := {}                 # control name -> held last tick, for presses
var _mouse := Vector2.ZERO     # mouse motion since the last look()
var _hold_off := {}            # controls held when a menu button was used: ignored until let go (swallow)
var back_pauses := true        # the pad's Back pauses as Start does; not in practice, where Back is the puck (#85; Game)
var captured_for_tests := false   # tools/flow_check.gd: headless Godot can't capture the mouse; read its buttons anyway
var aim_hold := false          # the stick check is waiting for its aim or sweeping (#77): the camera holds still
var since_check := 9.0         # s since X / right mouse went down (#77: Game holds the camera from the press, even online)
var _flick := Vector2.ZERO     # recent mouse motion, decaying: the keyboard's right stick for the stick check (#77)
var goalie := false            # #103: this device's person plays a goalie (Game sets it): fill() reads the goalie's controls
var _save_armed := true        # #103: the right stick is back near the middle, so the next flick fires a save move


func _init(dev: String) -> void:
	device = dev
	if dev.begins_with("pad"):
		pad = int(dev.substr(3))


static func label_for(dev: String) -> String:
	if dev == "kb1":
		return "Keyboard + mouse"
	if dev.begins_with("pad"):
		return "Gamepad %d" % (int(dev.substr(3)) + 1)
	return "Bot"


func _key(k: Key) -> bool:
	return Input.is_physical_key_pressed(k)


func _btn(b: JoyButton) -> bool:
	return Input.is_joy_button_pressed(pad, b)


func _trigger(axis: JoyAxis) -> bool:
	return Input.get_joy_axis(pad, axis) > TRIGGER_ON


func _mouse_btn(b: MouseButton) -> bool:
	return (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or captured_for_tests) and Input.is_mouse_button_pressed(b)


## Raw held state of each named control.
func held() -> Dictionary:
	var h := {}
	if device == "kb1":
		h.shoot = _key(KEY_Q) or _mouse_btn(MOUSE_BUTTON_LEFT)
		h.sprint = _key(KEY_SHIFT)
		h.body = _key(KEY_E)                        # #75: the body check (E was Sean's hit)
		h.check = _mouse_btn(MOUSE_BUTTON_RIGHT)    # as X: the deke with the puck, the stick check without it (#77)
		h.stop = _key(KEY_CTRL) or _key(KEY_C)
		# #216: skate backwards. Z: free for a skater (a goalie's left pad), under Shift beside the WASD hand; the mouse's
		# back side button too (Claude's picks)
		h.backward = _key(KEY_Z) or _mouse_btn(MOUSE_BUTTON_XBUTTON1)
		h.pass_btn = _key(KEY_SPACE)   # #86: the pass (Space was the Dash)
		h.ability = _key(KEY_V)    # #62: free, between C (stop) and Space; V is melee in many games
		h.pause = _key(KEY_ESCAPE)
		h.fetch = _key(KEY_G)   # #85: practice's puck back. G: free, by F (puck cam) and R (turn); "get the puck"
		h.back = _key(KEY_ESCAPE)
		h.start = _key(KEY_ENTER) or _key(KEY_KP_ENTER)
		h.join = _key(KEY_SPACE)
		h.left = _key(KEY_A)
		h.right = _key(KEY_D)
		h.up = _key(KEY_W)
		h.down = _key(KEY_S)
		h.team_prev = _key(KEY_Q)
		h.team_next = _key(KEY_E)
		h.factions = _key(KEY_F)
		h.hand = _key(KEY_H)
		h.quick_turn = _key(KEY_R) or _mouse_btn(MOUSE_BUTTON_MIDDLE)
		h.puck_cam = _key(KEY_F)
		# #103, in goal (Q / E / Z / C / X: the corners of the net as they sit on the keyboard, X the middle):
		h.g_glove = _key(KEY_Q)
		h.g_blocker = _key(KEY_E)
		h.g_pad_l = _key(KEY_Z)
		h.g_pad_r = _key(KEY_C)
		h.g_five = _key(KEY_X)
		h.g_cover = _key(KEY_F)
		h.g_clear = _mouse_btn(MOUSE_BUTTON_LEFT) or _key(KEY_R)
	else:
		var st := _stick()
		h.shoot = _trigger(JOY_AXIS_TRIGGER_LEFT)
		h.sprint = _trigger(JOY_AXIS_TRIGGER_RIGHT)
		h.body = _btn(JOY_BUTTON_LEFT_SHOULDER)     # #75, the owner: "change LB to body check"
		h.check = _btn(JOY_BUTTON_X)                # the deke with the puck; without it the stick check (#77)
		h.stop = _btn(JOY_BUTTON_B)
		h.backward = _btn(JOY_BUTTON_RIGHT_SHOULDER)   # #216, held: skate backwards (on the join screen RB is team_next)
		h.pass_btn = _btn(JOY_BUTTON_A)   # #86, the owner: "get rid of the dash and switch it with pass"
		h.ability = _btn(JOY_BUTTON_Y)   # #62, the owner: ""Class ability" will go to Y". On the join screen Y is factions.
		h.pause = _btn(JOY_BUTTON_START) or (back_pauses and _btn(JOY_BUTTON_BACK))
		# #85, the owner: "in practice tool, pressing select brings the puck back to you" (Select is Back).
		h.fetch = _btn(JOY_BUTTON_BACK)
		h.start = _btn(JOY_BUTTON_START)
		h.back = _btn(JOY_BUTTON_BACK)
		h.cancel = _btn(JOY_BUTTON_B)
		h.join = _btn(JOY_BUTTON_A)
		h.left = st.x < -0.6 or _btn(JOY_BUTTON_DPAD_LEFT)
		h.right = st.x > 0.6 or _btn(JOY_BUTTON_DPAD_RIGHT)
		h.up = st.y < -0.6 or _btn(JOY_BUTTON_DPAD_UP)
		h.down = st.y > 0.6 or _btn(JOY_BUTTON_DPAD_DOWN)
		h.team_prev = _btn(JOY_BUTTON_LEFT_SHOULDER)
		h.team_next = _btn(JOY_BUTTON_RIGHT_SHOULDER)
		h.factions = _btn(JOY_BUTTON_Y)
		h.hand = _btn(JOY_BUTTON_X)   # the join screen and practice: shoot left / right (#44); in a match X: the stick
		h.quick_turn = _btn(JOY_BUTTON_RIGHT_STICK)
		# L3 only (#62, the owner: "remove focus on puck from Y, keep it on L3"; Y had it since #15).
		# #109, the owner: "add a toggle for puck cam on L3. I keep hitting it by accident." Off: L3 does nothing.
		h.puck_cam = l3_cam and _btn(JOY_BUTTON_LEFT_STICK)
		# #103, in goal: X covers / freezes, LT clears, LT + RT together the five-hole (the right stick's flicks: fill).
		h.g_cover = _btn(JOY_BUTTON_X)
		h.g_clear = h.shoot
		h.g_five = h.shoot and h.sprint
	for k in _hold_off.keys():
		if h.get(k, false):
			h[k] = false
		else:
			_hold_off.erase(k)
	return h


## A menu button was just used (A, Space, Enter or a click): whatever is held now counts as not held until it's let go,
## so the same press doesn't also skate, shoot or join.
func hold_off() -> void:
	_hold_off.clear()
	var h := held()
	for k in h:
		if h[k]:
			_hold_off[k] = true
	if device == "kb1" and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_hold_off["shoot"] = true
	_was = h


## Radial deadzone, rescaled so the stick's range past `inner` maps onto 0..1.
static func shape(v: Vector2, inner: float, outer: float = 1.0) -> Vector2:
	var l := v.length()
	if l <= inner:
		return Vector2.ZERO
	return v / l * clampf((l - inner) / (outer - inner), 0.0, 1.0)


func _stick() -> Vector2:
	var v := Vector2(Input.get_joy_axis(pad, JOY_AXIS_LEFT_X), Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y))
	return shape(v, DEADZONE)


## Screen-space skating: x right, y down (like a stick).
func stick() -> Vector2:
	if pad >= 0:
		return _stick()
	var v := Vector2(float(_key(KEY_D)) - float(_key(KEY_A)), float(_key(KEY_S)) - float(_key(KEY_W)))
	return v.normalized() if v.length() > 0.0 else v


## Mouse motion (screen pixels) while the mouse is captured; Game forwards it from _input.
func add_mouse(rel: Vector2) -> void:
	_mouse += rel
	_flick += rel


## The right stick as the stick check reads it (#77): x right, y down, 0..1 past its deadzone; the keyboard's is the
## mouse's recent flick (FLICK_*), straight up the screen being up the stick.
func right_stick() -> Vector2:
	if pad >= 0:
		return shape(Vector2(Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X), Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y)),
				AIM_DEADZONE)
	var f := _flick
	_flick *= FLICK_KEEP
	if f.length() < FLICK_MIN:
		return Vector2.ZERO
	return f / f.length() * clampf(f.length() / FLICK_FULL, 0.0, 1.0)


## How far to turn the camera this frame, in radians: x = yaw to the right, y = pitch up.
func look(dt: float) -> Vector2:
	var d := Vector2.ZERO
	if aim_hold:
		_mouse = Vector2.ZERO      # (the mouse's motion aims the stick check instead: _flick)
		return d
	if pad >= 0:
		var v := shape(Vector2(Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X), Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y)),
				AIM_DEADZONE, AIM_OUTER)
		var l := v.length()
		if l > 0.0:
			v = v / l * pow(l, AIM_CURVE)
		var want := precise if _trigger(JOY_AXIS_TRIGGER_LEFT) else 1.0
		_slow = move_toward(_slow, want, dt / PRECISE_EASE) if dt > 0.0 else want
		d = Vector2(v.x * AIM_YAW_RATE, -v.y * AIM_PITCH_RATE) * dt * sens * _slow
	else:
		d = Vector2(_mouse.x, -_mouse.y) * MOUSE_SENS * sens
		_mouse = Vector2.ZERO
	if invert_y:
		d.y = -d.y
	return d


## Drop mouse motion gathered while nobody was looking (pause, menus).
func reset_look() -> void:
	_mouse = Vector2.ZERO
	_flick = Vector2.ZERO


## Names of the controls pressed this tick (held now, not held last tick).
func presses() -> Array[String]:
	var h := held()
	var out: Array[String] = []
	for k in h:
		if h[k] and not _was.get(k, false):
			out.append(k)
	_was = h
	return out


## The stick (screen-space: x right, y down) as a way to skate on the ice, from the camera's ground-plane axes: pushed
## straight up is the way the camera looks. Length 0..1.
static func stick_move(st: Vector2, right: Vector3, forward: Vector3) -> Vector3:
	var mv := right * st.x + forward * (-st.y)
	mv.y = 0.0
	return mv.limit_length(1.0)


## Fills a skater's intent for this tick. right / forward are the player's camera's ground-plane axes. The aim ray
## (intent.aim / aim_from) is Game's job: it comes from the player's camera.
func fill(it: Intent, pressed: Array[String], right: Vector3, forward: Vector3) -> void:
	var h := held()
	it.clear()
	it.move = stick_move(stick(), right, forward)
	if goalie:
		_fill_goalie(it, h, pressed)
		return
	it.sprint = h.sprint
	it.shoot = h.shoot
	it.stop = h.stop
	it.backward = h.backward
	it.body = "body" in pressed
	it.check = "check" in pressed
	it.rs = right_stick()
	since_check = 0.0 if it.check else since_check + Match.DT
	it.pass_held = h.pass_btn
	it.ability = "ability" in pressed
	it.fetch = "fetch" in pressed


## A person in goal (#103): the left stick slides (it.move, already set), A passes, LT clears, X / F covers, and a save
## move from its key or the right stick's flick (flick_move).
func _fill_goalie(it: Intent, h: Dictionary, pressed: Array[String]) -> void:
	it.shoot = bool(h.get("g_clear", false))
	it.pass_held = bool(h.get("pass_btn", false))
	it.cover = "g_cover" in pressed
	var mv := Goalie.Move.NONE
	for pair in [["g_glove", Goalie.Move.GLOVE], ["g_blocker", Goalie.Move.BLOCKER], ["g_pad_l", Goalie.Move.PAD_L],
			["g_pad_r", Goalie.Move.PAD_R], ["g_five", Goalie.Move.FIVE]]:
		if String(pair[0]) in pressed:
			mv = int(pair[1])
	if pad >= 0:
		var rs := shape(Vector2(Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X), Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y)),
				AIM_DEADZONE)
		var f := flick(rs)
		if f != Goalie.Move.NONE:
			mv = f
	it.save = mv
	since_check += Match.DT


## The right stick's save move (#103): fires once when pushed past SAVE_FIRE (flick_move), again only after it came
## back inside SAVE_REARM.
func flick(rs: Vector2) -> int:
	if rs.length() < SAVE_REARM:
		_save_armed = true
		return Goalie.Move.NONE
	if not _save_armed or rs.length() < SAVE_FIRE:
		return Goalie.Move.NONE
	_save_armed = false
	return flick_move(rs)


## Which save move a right stick flick `rs` (x right, y down) means (#103): up-left the glove (top left), up-right the
## blocker (top right), down-left the left pad, down-right the right pad, straight down (within 25 degrees) the
## five-hole; straight up (within 20 degrees) nothing. The goalie's left is the screen's left.
static func flick_move(rs: Vector2) -> int:
	if rs.length() < 0.01:
		return Goalie.Move.NONE
	var a := rad_to_deg(atan2(rs.x, -rs.y))   # 0 up, +90 right, +-180 down
	if absf(a) < 20.0:
		return Goalie.Move.NONE
	if absf(a) > 155.0:
		return Goalie.Move.FIVE
	if a > 0.0:
		return Goalie.Move.BLOCKER if a <= 90.0 else Goalie.Move.PAD_R
	return Goalie.Move.GLOVE if a >= -90.0 else Goalie.Move.PAD_L
