class_name Kits
extends RefCounted
## The classes added in December's second round (#386 the Dragon-Knight, #387 the Bulwark, #389 the Riftweaver, #388 the
## Bard): one place Match, Bot and the tools call for them, so their rules live in their own files
## (scripts/sim/dragon_knight.gd ...) and match.gd and bot.gd only carry one line per hook. Each hook asks every one of
## these classes in turn; a class that has nothing to do there returns false / does nothing.
##
## Hooks in Match: y (Y pressed, with or without the puck: _actions), tick (every tick, after the stick checks: step),
## puck_sub (each puck sub-step, before the goalies' saves: _puck), on_save (a goalie stops the puck: _saves),
## let_go (a shot or pass leaves: _let_go), cant_take (a skater may not take or touch the loose puck now: _pickups,
## _sticks), cooldown (Match.ability_cooldown). In Bot: carry (with the puck) and free (without it).

## The classes (Skater.ROLES keys) these are.
const CLASSES := ["dragon", "bulwark", "riftweaver", "bard"]

## Every count these classes add to Match.stats (per team, as the others).
const STATS := ["breaths", "breath_bursts", "breath_downs", "fire_arms", "fire_shots", "fire_saves", "fire_goals",
		"scorches", "wards", "ward_deflects", "ward_shots", "storms", "chills", "absorbs", "blinks", "blink_puck", "warps",
		"chords", "inspired"]


## Y pressed with the ability ready (Match._actions, after the Cleric's silence): true when one of these classes used it
## (the rest of _actions is skipped, as for the others).
static func y(m: Match, s: Skater, it: Intent) -> bool:
	if s.has_puck:
		match s.puck_ability():
			"fire_puck":
				return DragonKnight.arm(m, s)
			"storm":
				return Bulwark.storm(m, s)
			"blink":
				return Riftweaver.blink(m, s, it)
		return false
	match s.ability():
		"breath":
			return DragonKnight.breath(m, s, it)
		"ward":
			return Bulwark.ward(m, s, it)
		"blink":
			return Riftweaver.blink(m, s, it)
		"chord":
			return Bard.chord(m, s)
	return false


## Every tick (Match.step, after the stick checks and the flurries).
static func tick(m: Match, dt: float) -> void:
	DragonKnight.tick(m, dt)
	Bulwark.tick(m, dt)
	Riftweaver.tick(m, dt)
	Bard.tick(m, dt)


## Each sub-step of a loose puck's flight (Match._puck, before the saves): true ends the tick's flight, as a save does.
static func puck_sub(m: Match) -> bool:
	return Bulwark.puck_sub(m)


## A goalie stops the puck (Match._saves, before Goalie.save): true when one of these classes' shots made its own save.
static func on_save(m: Match, g: Skater, hit: Dictionary) -> bool:
	return DragonKnight.on_save(m, g, hit)


## A shot or a pass has just left `s`'s stick (Match._let_go, the puck's fields set).
static func let_go(m: Match, s: Skater, is_shot: bool) -> void:
	DragonKnight.let_go(m, s, is_shot)
	Bard.let_go(m, s, is_shot)
	Riftweaver.let_go(m, s, is_shot)   # (last: it bends the way the puck really leaves)


## Whether skater `s` may not take or touch the loose puck now (a Bulwark's own shield is about to turn it).
static func cant_take(m: Match, s: Skater) -> bool:
	return Bulwark.cant_take(m, s)


## An ability's wait, s (0: not one of these).
static func cooldown(ability: String) -> float:
	return float({"breath": DragonKnight.BREATH_COOLDOWN, "fire_puck": DragonKnight.FIRE_COOLDOWN,
			"ward": Bulwark.WARD_COOLDOWN, "storm": Bulwark.STORM_COOLDOWN, "blink": Riftweaver.BLINK_COOLDOWN,
			"chord": Bard.CHORD_COOLDOWN}.get(ability, 0.0))


## How much faster or slower `s` skates now, times its top speed (1: as usual). (A scorched one loses speed too: DragonKnight.bite; one in a
## blizzard is braked down to it: Bulwark.chilled. A Bulwark in his own storm is faster.)
static func speed_k(s: Skater) -> float:
	var k := (1.0 - DragonKnight.SCORCH_SLOW) if s.scorch_t > 0.0 else 1.0
	if s.storm_t > 0.0:
		k *= Bulwark.STORM_SPEED
	return k * (1.0 - Bulwark.CHILL_SLOW) if s.chill_t > 0.0 else k


## Bot, with the puck (Bot._think, after the other classes' with-the-puck moves).
static func bot_carry(m: Match, s: Skater, it: Intent) -> void:
	DragonKnight.bot_carry(m, s, it)
	Bulwark.bot_carry(m, s, it)
	Riftweaver.bot_carry(m, s, it)


## Bot, without the puck (Bot._think, before the slam): true when it decided this tick.
static func bot_free(m: Match, s: Skater, it: Intent) -> bool:
	return DragonKnight.bot_free(m, s, it) or Bulwark.bot_free(m, s, it) or Riftweaver.bot_free(m, s, it) \
			or Bard.bot_free(m, s, it)
