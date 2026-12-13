extends GutTest
## MoveCheck rejects impossible guest moves (N5): teleports, speed hacks, big jumps.

func _state(x: float, y := 0.0) -> Dictionary:
	return {"pos": Vector3(x, y, 0), "yaw": 0.0, "pitch": 0.0, "anim": 0, "battery": 1.0}


func test_first_state_sets_the_baseline() -> void:
	var check := MoveCheck.new()
	assert_true(check.check(_state(1.0, 2.0), 0.0), "the first state is accepted")


func test_legal_walk_is_accepted() -> void:
	var check := MoveCheck.new()
	check.check(_state(0.0), 0.0)
	# 3 m in one second: a walk, well under the cap.
	assert_true(check.check(_state(3.0), 1.0), "a walk is legal")


func test_teleport_is_rejected() -> void:
	var check := MoveCheck.new()
	check.check(_state(0.0), 0.0)
	# 50 m in one second: 50 m/s, far over the 9 m/s cap.
	assert_false(check.check(_state(50.0), 1.0), "a teleport is rejected")


func test_speed_hack_is_rejected() -> void:
	var check := MoveCheck.new()
	check.check(_state(0.0), 0.0)
	# 8 m in 0.5 s: 16 m/s.
	assert_false(check.check(_state(8.0), 0.5), "a speed hack is rejected")


func test_big_height_jump_is_rejected() -> void:
	var check := MoveCheck.new()
	check.check(_state(0.0, 0.0), 0.0)
	# 2 m up in one step: over the 1.5 m cap (speed is fine, height is not).
	assert_false(check.check(_state(0.0, 2.0), 1.0), "a big height jump is rejected")


func test_climb_is_accepted() -> void:
	var check := MoveCheck.new()
	check.check(_state(0.0, 0.0), 0.0)
	assert_true(check.check(_state(0.0, 1.0), 1.0), "a climb step is legal")


func test_reset_clears_the_baseline() -> void:
	var check := MoveCheck.new()
	check.check(_state(0.0), 0.0)
	check.reset()
	# After a reset the next state is a fresh baseline, so a far move is accepted again.
	assert_true(check.check(_state(50.0), 5.0), "reset accepts a new baseline")


func test_non_positive_time_is_rejected() -> void:
	var check := MoveCheck.new()
	check.check(_state(0.0), 1.0)
	assert_false(check.check(_state(1.0), 1.0), "the same time is rejected")
	assert_false(check.check(_state(1.0), 0.5), "going back in time is rejected")


func test_wall_ok_rejects_an_embedded_position() -> void:
	var check := MoveCheck.new()
	check.check(_state(0.0), 0.0)
	# 2 m in one second is a legal walk, but the wall check says the spot is only
	# OK up to 1 m - past that it is inside a wall, so the callable says false.
	assert_false(check.check(_state(2.0), 1.0, null, func(at: Vector3) -> bool: return at.x < 1.0), "an embedded position is rejected")
	# The baseline is unchanged by a rejection, so the next legal move still passes.
	assert_true(check.check(_state(0.0), 2.0), "the baseline survives a rejection")


func test_wall_ok_allows_a_duct_position() -> void:
	var check := MoveCheck.new()
	check.check(_state(0.0), 0.0)
	# Night's wall check allows duct and link spaces the route grid blocks.
	assert_true(check.check(_state(1.0, 0.5), 1.0, null, func(at: Vector3) -> bool: return at.y > 0.4), "a duct position is allowed")