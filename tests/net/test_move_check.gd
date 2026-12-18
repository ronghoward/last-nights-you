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


func test_late_or_repeated_states_are_dropped_not_rejected() -> void:
	# CR9 (I1): unreliable packets arrive late or twice; that is not cheating.
	var check := MoveCheck.new()
	check.check(_state(0.0), 1.0)
	assert_false(check.check(_state(1.0), 1.0), "the same time is not accepted")
	assert_eq(check.judge(_state(1.0), 1.0), MoveCheck.Verdict.DROP, "a repeat is dropped")
	assert_eq(check.judge(_state(0.5), 0.5), MoveCheck.Verdict.DROP, "a late one is dropped")
	assert_eq(check.judge(_state(0.2), 1.1), MoveCheck.Verdict.ACCEPT, "the stream carries on")


func test_a_fall_is_not_an_impossible_move() -> void:
	# CR9 (I2): a long drop between two states is falling, not a teleport.
	var check := MoveCheck.new()
	check.check(_state(0.0, 8.0), 0.0)
	assert_true(check.check(_state(0.3, 0.0), 0.4), "8 m down in 0.4 s")
	check.reset()
	check.check(_state(0.0, 8.0), 0.0)
	assert_false(check.check(_state(0.0, 0.0), 0.05), "8 m down in 0.05 s is too fast")


func test_ordered_legal_moves_are_always_accepted() -> void:
	# PBT-03 invariant: any time-ordered walk/run/climb/fall sequence passes.
	var gen := func(rng: RandomNumberGenerator, size: float) -> Array:
		var steps: Array = []
		var t := 0.0
		var pos := Vector3(0, 10, 0)
		for i in int(2 + size * 60):
			var dt := rng.randf_range(0.02, 0.5)
			t += dt
			var dir := Vector2.from_angle(rng.randf() * TAU)
			var speed := rng.randf_range(0.0, MoveCheck.MAX_SPEED * 0.95)
			var dy := rng.randf_range(-MoveCheck.MAX_FALL_SPEED * 0.95 * dt, minf(1.4, MoveCheck.MAX_HEIGHT_CHANGE * 0.9))
			pos += Vector3(dir.x * speed * dt, dy, dir.y * speed * dt)
			steps.append([t, pos])
		return steps
	var property := func(steps: Array) -> String:
		var check := MoveCheck.new()
		for step: Array in steps:
			if not check.check({"pos": step[1]}, step[0]):
				return "rejected a legal step at t=%.2f %s" % [step[0], step[1]]
		return ""
	Prop.check(self, "legal moves accepted", gen, property)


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