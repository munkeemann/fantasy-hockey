extends SceneTree
## How skating feels, in numbers, per class: time to 90% of top speed from a standstill (skating, sprinting), the
## distance a hockey stop takes from top speed, how far a glide carries, the turning circle at top speed, and the time
## to skate the rink's length (goal line to goal line) from a standstill, sprinting.

func _init() -> void:
	for role in ["heavy", "medium", "light"]:
		var line := "%-6s" % role
		for sprint in [false, true]:
			var s := _fresh(role)
			var it := Intent.new()
			it.move = Vector3(0, 0, 1)
			it.sprint = sprint
			var t := 0.0
			var top := s.top_speed(sprint)
			while s.vel.length() < top * 0.9 and t < 10.0:
				s.skate(it, Match.DT, [])
				s.pos += s.vel * Match.DT
				t += Match.DT
			line += "  to 90%% %s %.2f s (%.1f m/s)" % ["sprint" if sprint else "skate", t, top]
		# Stop from top speed.
		var s2 := _at_speed(role)
		var it2 := Intent.new()
		it2.stop = true
		var p0 := s2.pos
		var t2 := 0.0
		while s2.vel.length() > 0.3 and t2 < 10.0:
			s2.skate(it2, Match.DT, [])
			s2.pos += s2.vel * Match.DT
			t2 += Match.DT
		line += "  stop %.1f m in %.2f s" % [s2.pos.distance_to(p0), t2]
		# Glide from top speed with no stick: distance in 3 s and speed left.
		var s3 := _at_speed(role)
		var p3 := s3.pos
		for k in 180:
			s3.skate(Intent.new(), Match.DT, [])
			s3.pos += s3.vel * Match.DT
		line += "  glide 3 s: %.1f m, %.1f m/s left" % [s3.pos.distance_to(p3), s3.vel.length()]
		# Turning circle at top speed: stick hard right.
		var s4 := _at_speed(role)
		var it4 := Intent.new()
		var minx := s4.pos.x
		var maxx := s4.pos.x
		for k in 600:
			it4.move = s4.right()
			s4.skate(it4, Match.DT, [])
			s4.pos += s4.vel * Match.DT
			minx = minf(minx, s4.pos.x)
			maxx = maxf(maxx, s4.pos.x)
		line += "  turn circle %.1f m at %.1f m/s" % [maxx - minx, s4.vel.length()]
		# The rink's length, sprinting from a standstill.
		var s5 := _fresh(role)
		var it5 := Intent.new()
		it5.move = Vector3(0, 0, 1)
		it5.sprint = true
		s5.pos = Vector3(0, 0, -Rink.GOAL_Z)
		var t5 := 0.0
		while s5.pos.z < Rink.GOAL_Z and t5 < 20.0:
			s5.skate(it5, Match.DT, [])
			s5.pos += s5.vel * Match.DT
			t5 += Match.DT
		line += "  length %.2f s" % t5
		print(line)
	quit(0)


func _fresh(role: String) -> Skater:
	var s := Skater.new()
	s.role = role
	return s


func _at_speed(role: String) -> Skater:
	var s := _fresh(role)
	s.vel = Vector3(0, 0, s.top_speed(false))
	return s
