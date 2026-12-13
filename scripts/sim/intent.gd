class_name Intent
extends RefCounted
## What a skater wants to do this tick, from a person's controller (Controls) or a bot (Bot). "Pressed" fields last one
## tick; "held" fields are true while the button is down.

var move := Vector3.ZERO       # wanted direction on the ice (y = 0), length 0..1, already turned by the camera
var sprint := false            # held (RT / Shift): harder strides, uses stamina
var shoot := false             # held (LT / left mouse / Q): charge a shot or pass; let go to release. Without the puck:
                               # calls for a pass, and a pass arriving while held is one-timed.
var stop := false              # held (B / Ctrl / C): hockey stop
var check := false             # pressed (X / E): the hit, a body check, without the puck; a deke with it (#54)
var poke := false              # pressed (RB / right mouse): a poke check, the stick jabs at a carrier in front (#54)
var special := false           # pressed (A / Space): the class move (light: poke check / spin-o-rama; medium: shoulder
                               # / quick release; heavy: big hit / power stride) - see Skater.SPECIALS
# A person's aim: the ray from their camera through the crosshair. aim == ZERO means "not aiming" (bots): then the
# fields below say what to do.
var aim := Vector3.ZERO        # unit world direction
var aim_from := Vector3.ZERO   # where the ray starts (the camera)
# Bots (and nothing else): where a pass or shot goes when released.
var target := Vector3.ZERO     # a point to put the puck through (a teammate's stick, a spot in the net)
var power := 0.0               # 0..1: the shot's power at release (bots don't hold the button for a meter)
var lift := 0.0                # bots: radians above flat for the release (0 = along the ice)


func clear() -> void:
	move = Vector3.ZERO
	sprint = false
	shoot = false
	stop = false
	check = false
	poke = false
	special = false
	aim = Vector3.ZERO
	aim_from = Vector3.ZERO
	target = Vector3.ZERO
	power = 0.0
	lift = 0.0
