class_name Mirrors
extends RefCounted
## The Sorcerer's with-the-puck ability (ticket 163; Skater.PUCK_ABILITIES "mirrors"). The owner: "Sorceress - make two
## mirror copies of the sorceress near her on either side, all facing the opposing net. moving LS left or right will
## switch her to that side, while moving it forward or neutral will have her remain. the mirrors copy her moves exactly,
## but only the true one has the puck."
##
## Y / V with the puck (Match._puck_ability calls cast): three of her stand in a row across the ice, GAP apart (her
## place and one each side), all turned to face the net she attacks. The left stick at that moment picks the real
## one's spot: pushed left (more to the side than forward) the left one, right the right one, forward or centred the
## middle (she stays); the two mirrors take the other spots. Over SPREAD they slide out from her to their spots (the
## real one too, when she switched sides). From then on the mirrors copy her exactly: her velocity, facing, state and
## clip, each at its fixed offset across the ice (the row's way is fixed at the cast), each with a puck on its stick (a
## fake: drawn only). Only she has the real puck: shots and passes come from her, and the pick-up rules only know her.
##
## They are illusions: a body check (an opponent's lunge reaching a mirror's body) or a stick check (the blade's path
## over a mirror's body or its fake puck) passes through it, and that mirror pops (vanishes in a shimmer, POP_FADE);
## nothing else touches them (skaters skate through them, the puck ignores them). They last TIME, or until she no longer
## has the puck (a shot, a pass, a check or a steal), is floored or killed (#301) or play stops (a whistle, a goal);
## then the ones left vanish too.
## One wait for both her moves (ability_cd): COOLDOWN after the mirrors, Match.CAST_COOLDOWN after a freeze (#303, the
## owner: "There needs to be a tradeoff between offensive and defensive use of abilities").
##
## Plain data on her Skater (mirror_* fields: VIEW, so they go online and into replays by themselves): no new Skater
## entries, so nothing that walks Match.skaters changes. Views draw the copies (scripts/view/mirror_view.gd). Bots
## defending pick one of the three to chase (chase_spot): a fair guess, the real one a little more often (REAL_PICK).
## Pure maths on the Match, as ShotDrill and DummyDrill: Match calls cast() and step(). Numbers chosen by Claude.

const GAP := 3.5              # m between neighbours in the row (her middle to a mirror's; #303, the owner: "increase the
# horizontal distance of the clones by 100%"; 1.75 before)
const SPREAD := 0.3           # s for the three to slide out from her to their spots (0.2 before they went twice as far)
const COOLDOWN := 10.0        # s from the mirrors to her next Y
const TIME := 4.0             # s they last (unless she loses the puck first)
const POP_FADE := 0.35        # s a popped (or ended) mirror shimmers away
const SIDE_MIN := 0.35        # the left stick this far to a side (and more to the side than forward) picks that side
const STICK_REACH := 0.1      # m past the stick check's STICK_R (on the fake puck) / the body (on the mirror) that pops it
const REAL_PICK := 0.4        # bots: the share of defenders that guess the real one (each mirror 0.3 while both live)
# #400 (the owner: "for sorcerer, her Y should give her an advantage too since the goalie has 3 spots to guard instead of
# 1, at least for a moment until he recognizes the true skater"): the opposing goalie guards one of the three as a
# defender bot guesses (chase_spot: the real one REAL_PICK of the time), until GOALIE_SEES s after the cast, when it
# recognizes the true one (Goalie.seen_puck). A shot she takes while it guards a mirror it reads GOALIE_LATE s late
# (Puck.read_late; Match._let_go), on top of being out of position.
const GOALIE_SEES := 1.0
const GOALIE_LATE := 0.15


## Y with the puck: the mirrors go up (returns true), or not now (false: Y then does what it did before).
static func cast(m: Match, s: Skater, it: Intent) -> bool:
	if not s.has_puck or not s.can_act() or m.phase != Match.Phase.PLAY or s.mirror_t >= 0.0:
		return false
	var to := Rink.target_goal(s.team) - s.pos
	to.y = 0.0
	if to.length() < 0.5:
		to = Vector3(0.0, 0.0, Rink.attack_sign(s.team))
	var fwd := to.normalized()
	s.facing = atan2(fwd.x, fwd.z)
	var spd := Vector2(s.vel.x, s.vel.z).length()
	s.vel = fwd * spd                       # the three skate at the net together (her speed kept)
	s.mirror_side = s.right()               # the row's way: her right as she faces the net
	s.mirror_spot = pick_spot(it, fwd, s.mirror_side)
	s.mirror_t = 0.0
	s.mirror_live = 0
	for j in [-1, 0, 1]:
		if j != s.mirror_spot:
			s.mirror_live |= bit(j)
	s.mirror_pop = Vector3(-1.0, -1.0, -1.0)
	s.mirror_seed = m.rng.randi() % 100000
	s.ability_cd = COOLDOWN
	m.events.append({"kind": "mirrors", "who": s.id, "spot": s.mirror_spot, "pos": s.pos})
	m.stats["mirrors"][s.team] += 1
	return true


## Which spot the real one takes (-1 left, 0 the middle, +1 right) from the left stick (`it.stick`, else `it.move`): to a
## side when pushed at least SIDE_MIN that way and more to the side than forward; else the middle.
static func pick_spot(it: Intent, fwd: Vector3, side: Vector3) -> int:
	var st := it.stick if it.stick != Vector3.ZERO else it.move
	var across := st.dot(side)
	if absf(across) >= SIDE_MIN and absf(across) > st.dot(fwd):
		return 1 if across > 0.0 else -1
	return 0


static func bit(spot: int) -> int:
	return 1 << (spot + 1)


## Is the mirror at `spot` up now?
static func live(s: Skater, spot: int) -> bool:
	return (s.mirror_live & bit(spot)) != 0


## Has `s` mirrors up (any still live)?
static func up(s: Skater) -> bool:
	return s.mirror_t >= 0.0 and s.mirror_live != 0


## How far the row has spread out (0 at the cast, 1 from SPREAD on), eased.
static func spread(s: Skater) -> float:
	return smoothstep(0.0, 1.0, clampf(s.mirror_t / SPREAD, 0.0, 1.0)) if s.mirror_t >= 0.0 else 0.0


## Where the copy at `spot` is now, on the ice: her place plus its offset along the row, kept inside the boards.
static func spot_pos(s: Skater, spot: int) -> Vector3:
	var p := s.pos + s.mirror_side * float(spot - s.mirror_spot) * GAP * spread(s)
	p.y = 0.0
	return Rink.keep_in(p, Rink.SKATER_R)["pos"]


## The offset from her to the copy at `spot` (the views draw it in her frame).
static func offset(s: Skater, spot: int) -> Vector3:
	return spot_pos(s, spot) - Vector3(s.pos.x, 0.0, s.pos.z)


## The mirror spots (not hers), left to right.
static func spots(s: Skater) -> Array[int]:
	var out: Array[int] = []
	for j in [-1, 0, 1]:
		if j != s.mirror_spot:
			out.append(j)
	return out


## Once a tick (Match.step, after the stick checks and before contacts): times, the spread, pops and the end.
static func step(m: Match, dt: float) -> void:
	for s in m.skaters:
		if s.mirror_t < 0.0:
			continue
		var k0 := spread(s)
		s.mirror_t += dt
		for j in [-1, 0, 1]:
			var f := _pop_t(s, j)
			if f >= 0.0:
				_set_pop(s, j, f + dt if f + dt < POP_FADE else -2.0)
		if s.mirror_live != 0:
			# She slides to her spot with the others (when she switched sides), kept inside the boards.
			var k1 := spread(s)
			if s.mirror_spot != 0 and k1 > k0:
				s.pos += s.mirror_side * float(s.mirror_spot) * GAP * (k1 - k0)
				s.pos = Rink.keep_in(s.pos, Rink.SKATER_R)["pos"]
			var why := ""
			if not s.has_puck:
				why = "puck"
			elif m.phase != Match.Phase.PLAY or s.out_of_play():
				why = "play"
			elif s.mirror_t >= TIME:
				why = "time"
			if why != "":
				end(m, s, why)
			else:
				_pops(m, s)
		if s.mirror_live == 0 and s.mirror_pop.x < 0.0 and s.mirror_pop.y < 0.0 and s.mirror_pop.z < 0.0:
			s.mirror_t = -1.0          # nothing left showing
			s.mirror_pop = Vector3(-1.0, -1.0, -1.0)


## Checks on her mirrors this tick: an opponent's body check whose body reaches a mirror's, or a stick check whose
## blade passes over a mirror's body or its fake puck, pops it; the checker goes on through (no hit).
static func _pops(m: Match, s: Skater) -> void:
	for j in spots(s):
		if not live(s, j):
			continue
		var at := spot_pos(s, j)
		var fake := m.puck.pos + (at - Vector3(s.pos.x, 0.0, s.pos.z))
		for o in m.skaters:
			if o.team == s.team or o.is_goalie() or o.out_of_play():
				continue
			var how := ""
			if o.state == Skater.State.CHECK and not o.hit_any:
				if Vector2(o.pos.x - at.x, o.pos.z - at.z).length() < Rink.SKATER_R * 2.0 + STICK_REACH:
					how = "body"
			elif o.state == Skater.State.STICK:
				var f1 := clampf(o.state_t / Match.STICK_SWEEP, 0.0, 1.0)
				var f0 := clampf((o.state_t - Match.DT) / Match.STICK_SWEEP, 0.0, 1.0)
				if f1 > f0:
					var p0 := o.pos + Match.sweep_at(o, f0)
					var p1 := o.pos + Match.sweep_at(o, f1)
					var a := Vector2(p0.x, p0.z)
					var b := Vector2(p1.x, p1.z)
					var q := Vector2(fake.x, fake.z)
					var c := Vector2(at.x, at.z)
					if q.distance_to(Geometry2D.get_closest_point_to_segment(q, a, b)) <= Match.STICK_R + STICK_REACH \
							or c.distance_to(Geometry2D.get_closest_point_to_segment(c, a, b)) <= Rink.SKATER_R + STICK_REACH:
						how = "stick"
			if how != "":
				pop(m, s, j, o.id, how)
				break


## The mirror at `spot` pops ("mirror_pop" event: who she is, by whom, how: "body" or "stick").
static func pop(m: Match, s: Skater, spot: int, by := -1, how := "") -> void:
	if not live(s, spot):
		return
	var at := spot_pos(s, spot)
	s.mirror_live &= ~bit(spot)
	_set_pop(s, spot, 0.0)
	m.events.append({"kind": "mirror_pop", "who": s.id, "by": by, "how": how, "spot": spot, "pos": at})
	if by >= 0:
		m.stats["mirror_pops"][m.skaters[by].team] += 1


## The mirrors left vanish ("mirrors_end" event: why: "puck" she no longer has it, "play" stopped, "time" ran out,
## "conc" she was floored or killed, #301: Match._conc_broken).
static func end(m: Match, s: Skater, why: String) -> void:
	for j in spots(s):
		if live(s, j):
			_set_pop(s, j, 0.0)
	s.mirror_live = 0
	m.events.append({"kind": "mirrors_end", "who": s.id, "why": why, "pos": s.pos})


## The spot an opponent bot `d` chases while carrier `c` has mirrors up: one of the live copies or the real one, a
## guess of its own (fixed for this cast: the cast's seed and its id) that picks the real one REAL_PICK of the time
## while both mirrors live (each mirror the rest, shared); a popped one is out of the guess.
static func chase_spot(c: Skater, d: Skater) -> int:
	if not up(c):
		return c.mirror_spot
	var h := ((c.mirror_seed + 1) * 2654435761 + d.id * 40503 * 97) % 4294967296
	var u := float((h >> 8) & 0xFFFF) / 65536.0
	var live_n := 0
	for j in spots(c):
		if live(c, j):
			live_n += 1
	var each := (1.0 - REAL_PICK) / 2.0
	var total := REAL_PICK + each * float(live_n)
	var acc := REAL_PICK / total
	if u < acc:
		return c.mirror_spot
	for j in spots(c):
		if live(c, j):
			acc += each / total
			if u < acc:
				return j
	return c.mirror_spot


## The spot the goalie guarding against carrier `c` watches (#400): while the mirrors are up and for GOALIE_SEES s after
## the cast, its guess (chase_spot, as a defender's: its own id); after that, or with none up, hers.
static func goalie_spot(c: Skater, g: Skater) -> int:
	if not up(c) or c.mirror_t >= GOALIE_SEES:
		return c.mirror_spot
	return chase_spot(c, g)


## Is the goalie guarding against carrier `c` watching a mirror, not her (#400)?
static func fooled(c: Skater, g: Skater) -> bool:
	return g != null and goalie_spot(c, g) != c.mirror_spot


static func _pop_t(s: Skater, spot: int) -> float:
	return float([s.mirror_pop.x, s.mirror_pop.y, s.mirror_pop.z][spot + 1])


static func _set_pop(s: Skater, spot: int, v: float) -> void:
	if v < -1.0:
		v = -1.0
	match spot:
		-1:
			s.mirror_pop.x = v
		0:
			s.mirror_pop.y = v
		1:
			s.mirror_pop.z = v
