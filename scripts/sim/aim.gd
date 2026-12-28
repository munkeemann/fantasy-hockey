class_name Aim
extends RefCounted
## What a person's crosshair is on, from the camera's ray (Intent.aim_from, Intent.aim). Slampipe's rule: on something
## the puck goes exactly through that point; on open air it's a real shot along the ray at the held power. No help.
##
## kinds: "net" (the net mouth or cage: a shot exactly through the point), "skater" (anyone's body: the puck goes to
## their blade), "ice" (a spot on the ice: a pass along the ice through it), "wall" (the boards or glass: through that
## point, off the boards), "air" (nothing: a real shot along the ray). A charged barbarian's crosshair looks through
## opposing skaters (#208).
##
## The crosshair looks through the goalies to the net behind them (#269, Sean: "When I try to make a shot at the left
## side of the net while it is impossible to shoot low. In addition it seems impossible to score that way."): a shot goes
## exactly to the spot on the net the crosshair covers, and the goalie stops it only if its parts are in the puck's real
## path (Match._saves). The camera sits 2-3 m up over the stick-side shoulder, 5.4 m back, the blade low on the other
## side: what the goalie hides from the camera isn't what it hides from the puck. Before, a goalie stopped the ray (an
## upright cylinder 0.7 m round, 1.7 m tall): from the slot a right shot's crosshair on the low corner to its left (the
## goalie's blocker side, the blocker hanging lower than the glove) met the goalie 0.8-0.9 m up, and the puck went
## there, into the goalie, never low; a left shot had the same on its right.

const REACH := 70.0            # metres the ray is followed


static func resolve(m: Match, me: Skater, from: Vector3, dir: Vector3) -> Dictionary:
	var best := {"kind": "air", "point": from + dir * REACH, "who": -1, "t": REACH}
	if dir.length_squared() < 0.5:
		return best
	# Bodies: upright capsules 1.8 m tall (not the goalies: looked through, #269). A barbarian with his shot charged (#208,
	# Skater.blast) sees through the other team's skaters (not its goalie): the blast goes through the first one in its
	# way, so his crosshair is on what lies behind them (the net), the line the puck flies on after the burst.
	for s in m.skaters:
		if s.id == me.id or s.is_goalie() or me.blast and s.team != me.team or m.benched.has(s.id) or s.sitting:   # (#268: off the ice)
			continue
		var t := _ray_cylinder(from, dir, s.pos, Rink.SKATER_R, 1.8)
		if t > 0.0 and t < float(best["t"]):
			best = {"kind": "skater", "point": s.blade(), "who": s.id, "t": t}
	# The nets: the mouth and the cage.
	for team in 2:
		var box := Rink.net_box(Rink.own_goal(team))
		var t2 := _ray_box(from, dir, box[0], box[1])
		if t2 > 0.0 and t2 < float(best["t"]):
			best = {"kind": "net", "point": from + dir * t2, "who": -1, "t": t2}
	# The ice.
	if dir.y < -0.001:
		var t3 := -from.y / dir.y
		var p := from + dir * t3
		if t3 > 0.0 and t3 < float(best["t"]) and Rink.board_sd(p) < -0.2:
			best = {"kind": "ice", "point": Vector3(p.x, 0.0, p.z), "who": -1, "t": t3}
	# The boards and the glass: march the ray to where it leaves the rink.
	var step := 0.5
	var t4 := step
	var was_in := Rink.board_sd(from) < 0.0
	while t4 < minf(float(best["t"]), REACH):
		var q := from + dir * t4
		if was_in and Rink.board_sd(q) >= 0.0 and q.y > 0.0 and q.y < Rink.GLASS_H:
			best = {"kind": "wall", "point": q, "who": -1, "t": t4}
			break
		t4 += step
	return best


## The first hit of a ray on an upright cylinder standing on the ice at `base` (radius r, height h); -1 on a miss.
static func _ray_cylinder(o: Vector3, d: Vector3, base: Vector3, r: float, h: float) -> float:
	var ox := o.x - base.x
	var oz := o.z - base.z
	var a := d.x * d.x + d.z * d.z
	if a < 1e-8:
		return -1.0
	var b := 2.0 * (ox * d.x + oz * d.z)
	var c := ox * ox + oz * oz - r * r
	var disc := b * b - 4.0 * a * c
	if disc < 0.0:
		return -1.0
	var t := (-b - sqrt(disc)) / (2.0 * a)
	if t <= 0.0:
		return -1.0
	var y := o.y + d.y * t
	if y < 0.0 or y > h:
		return -1.0
	return t


static func _ray_box(o: Vector3, d: Vector3, lo: Vector3, hi: Vector3) -> float:
	var tmin := -INF
	var tmax := INF
	for k in 3:
		if absf(d[k]) < 1e-8:
			if o[k] < lo[k] or o[k] > hi[k]:
				return -1.0
		else:
			var t1 := (lo[k] - o[k]) / d[k]
			var t2 := (hi[k] - o[k]) / d[k]
			tmin = maxf(tmin, minf(t1, t2))
			tmax = minf(tmax, maxf(t1, t2))
	if tmax < maxf(tmin, 0.0):
		return -1.0
	return tmin if tmin > 0.0 else -1.0
