class_name Units
extends RefCounted
## What a player reads is in American units (#382, the owner: "i want shots in MPH"): speeds in mph, distances in feet.
## The game itself stays in metres and m/s; only the words on screen go through here.

const MPH_PER_MPS := 2.23694
const FT_PER_M := 3.28084


## m/s as mph, a whole number: 40 -> 89.
static func mph_of(mps: float) -> int:
	return roundi(mps * MPH_PER_MPS)


## m/s as shown: "89 mph".
static func mph(mps: float) -> String:
	return "%d mph" % mph_of(mps)


## Metres as feet: a whole number from 10 ft up, one place under (3.3, 9.8; 5 not 5.0).
static func feet_num(m: float) -> String:
	var f := m * FT_PER_M
	if f >= 9.95:
		return str(roundi(f))
	var s := "%.1f" % f
	return s.trim_suffix(".0")


## Metres as shown: "12 ft", "3.5 ft".
static func feet(m: float) -> String:
	return feet_num(m) + " ft"
