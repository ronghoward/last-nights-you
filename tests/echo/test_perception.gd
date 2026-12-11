extends GutTest


func _ahead(distance: float) -> Perception.Moment:
	var m := Perception.Moment.new()
	m.player_pos = Vector3(0, 0, distance)
	m.clear_line = true
	return m


func test_rate_is_never_negative_and_hiding_always_works() -> void:
	Prop.check(self, "rate floor", Gen.moment, func(m: Perception.Moment) -> String:
		if Perception.suspicion_rate(m) < 0.0:
			return "negative"
		m.player_hidden = true
		return "" if Perception.suspicion_rate(m) == 0.0 else "noticed while hidden", 400)


func test_stealth_never_hurts() -> void:
	Prop.check(self, "stealth", Gen.moment, func(m: Perception.Moment) -> String:
		m.player_crouching = false
		var standing := Perception.suspicion_rate(m)
		m.player_crouching = true
		if Perception.suspicion_rate(m) > standing + 0.0001:
			return "crouching is worse"
		m.player_lantern = true
		var lit := Perception.suspicion_rate(m)
		m.player_lantern = false
		return "" if Perception.suspicion_rate(m) <= lit + 0.0001 else "darkness is worse", 400)


func test_farther_is_never_more_suspicious() -> void:
	Prop.check(self, "distance", Gen.moment, func(m: Perception.Moment) -> String:
		var near := Perception.suspicion_rate(m)
		m.player_pos = m.echo_pos + (m.player_pos - m.echo_pos) * 1.3
		return "" if Perception.suspicion_rate(m) <= near + 0.0001 else "rises with distance", 400)


func test_sight_needs_facing_range_and_clear_line() -> void:
	assert_true(Perception.sees(_ahead(7.0)))
	assert_false(Perception.sees(_ahead(9.5)))
	assert_false(Perception.sees(_ahead(-4.0)))
	var blocked := _ahead(4.0)
	blocked.clear_line = false
	assert_false(Perception.sees(blocked))


func test_running_is_heard_behind_its_back() -> void:
	var m := _ahead(-5.0)
	assert_eq(Perception.suspicion_rate(m), 0.0)
	m.noise = 8.0
	assert_gt(Perception.suspicion_rate(m), Perception.HEARD_FAR_RATE)


func test_shadowing_is_close_and_behind() -> void:
	assert_true(Perception.is_shadowing(Vector3.ZERO, 0.0, Vector3(0, 0, -3)))
	assert_false(Perception.is_shadowing(Vector3.ZERO, 0.0, Vector3(0, 0, 3)))
	assert_false(Perception.is_shadowing(Vector3.ZERO, 0.0, Vector3(0, 0, -7)))
	assert_false(Perception.is_shadowing(Vector3.ZERO, 0.0, Vector3(0, 0, -0.4)))
