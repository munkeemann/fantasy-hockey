class_name Skater
extends RefCounted
## One skater (or a goalie): where it is, how it moves on the ice, and its timed states. Match decides contact, the puck
## and the rules. pos is the point between the skates, on the ice (y = 0).
##
## Views read the fields marked VIEW below and nothing else (docs/CONTRACTS.md).

enum State {
	SKATE,      # skating or gliding (stride and push say which)
	STOP,       # a hockey stop: skates turned across, snow spraying, slowing hard
	SHOOT,      # the release and follow-through of a shot or pass (state_t from the release)
	CHECK,      # a body-check lunge (no puck)
	DEKE,       # a side-step with the puck (deke_dir says which way)
	SPIN,       # spin-o-rama (light, with the puck)
	POKE,       # poke check: the stick jabs out (light, no puck)
	DOWN,       # knocked over, sliding along the ice
	GETUP,      # getting back up
	GOALIE,     # a goalie in its stance (crouch, pads together)
	BUTTERFLY,  # a goalie dropped to its knees, pads out (low shots)
	SAVE,       # a goalie's lunge for a save (save_dir: -1 its left, +1 its right, 0 straight; save_high: glove side up)
	CELEBRATE,  # after a goal, the scorer's team
}

# Classes. Speeds in m/s, accelerations in m/s/s. weight: how hard it is to knock over (and how hard it hits).
const ROLES := {
	"heavy":  {"name": "Bruiser", "top": 9.0, "sprint": 11.0, "push": 9.0, "turn": 2.2, "weight": 1.6, "shot": 30.0,
		"stamina": 1.0},
	"medium": {"name": "Sniper", "top": 10.0, "sprint": 12.5, "push": 11.5, "turn": 2.8, "weight": 1.0, "shot": 38.0,
		"stamina": 1.2},
	"light":  {"name": "Dangler", "top": 11.0, "sprint": 14.0, "push": 14.0, "turn": 3.6, "weight": 0.7, "shot": 31.0,
		"stamina": 1.7},
	"goalie": {"name": "Goalie", "top": 4.0, "sprint": 4.0, "push": 20.0, "turn": 6.0, "weight": 2.5, "shot": 22.0,
		"stamina": 1.0},
}

var id := 0                    # VIEW: index in Match.skaters
var team := 0                  # VIEW: 0 or 1
var role := "medium"           # VIEW: heavy, medium, light or goalie
var look := ""                 # VIEW: the model, e.g. "realm_medium", "greenskins_goalie" (Looks in docs/CONTRACTS.md)
var name := ""                 # VIEW: shown over the head
var human := -1                # which person plays it (Controls' player index), -1 for a bot

var pos := Vector3.ZERO        # VIEW: between the skates, on the ice
var vel := Vector3.ZERO        # VIEW
var facing := 0.0              # VIEW: yaw in radians; forward is Vector3(sin(facing), 0, cos(facing))
var state := State.SKATE       # VIEW
var state_t := 0.0             # VIEW: seconds since the state began
var stride := 0.0              # VIEW: 0..1, the stride cycle: 0 = left skate starts its push, 0.5 = the right one
var push := 0.0                # VIEW: 0..1, how hard it's striding now (0 = gliding on both skates)
var lean := 0.0                # VIEW: -1..1, leaning into a carve (+ = turning to its right)
var crossover := false         # VIEW: carving hard enough to step over (crossover strides)
var has_puck := false          # VIEW
var charge := -1.0             # VIEW: 0..1 while the shoot button is held (the meter), -1 when not
var one_timer := false         # VIEW: holding shoot without the puck: stick raised, ready for a one-timer
var stick_side := 1.0          # VIEW: +1 shoots right (puck on its right side), -1 left
var stamina := 1.0             # VIEW: 0..1
var deke_dir := 0.0            # VIEW: -1 left, +1 right (DEKE, SPIN)
var save_dir := 0.0            # VIEW: goalies (SAVE)
var save_high := false         # VIEW: goalies (SAVE)
var down_dir := Vector3.ZERO   # VIEW: the way it's sliding when DOWN (the hit's direction)

var cooldown := 0.0            # until the check / special can be used again


func stats() -> Dictionary:
	return ROLES[role]


func forward() -> Vector3:
	return Vector3(sin(facing), 0.0, cos(facing))


func right() -> Vector3:
	return Vector3(cos(facing), 0.0, -sin(facing))


## Where the puck sits on this skater's stick blade (in front, a little to the shooting side).
func blade() -> Vector3:
	return pos + forward() * 0.85 + right() * 0.35 * stick_side + Vector3(0.0, Rink.PUCK_H * 0.5, 0.0)


func is_goalie() -> bool:
	return role == "goalie"


func can_act() -> bool:
	return state == State.SKATE or state == State.STOP


func set_state(s: State) -> void:
	state = s
	state_t = 0.0
