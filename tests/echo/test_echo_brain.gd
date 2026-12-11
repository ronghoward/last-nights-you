extends GutTest

const S := EchoBrain.State


func _run(brain: EchoBrain, seconds: float, rate: float, sees: bool, arrived := false) -> void:
	for i in int(seconds * 60):
		brain.tick(1.0 / 60.0, rate, sees, arrived)


func test_stirs_before_waking() -> void:
	var brain := EchoBrain.new()
	_run(brain, 0.5, 1.0, true)
	assert_eq(brain.state, S.STIRRING)
	_run(brain, 0.6, 1.0, true)
	assert_eq(brain.state, S.CHASING)


func test_settles_when_left_alone() -> void:
	var brain := EchoBrain.new()
	_run(brain, 0.6, 1.0, true)
	_run(brain, 2.0, 0.0, false)
	assert_eq(brain.state, S.ASLEEP)


func test_loses_searches_returns_and_sleeps() -> void:
	var brain := EchoBrain.new()
	brain.wake()
	_run(brain, 2.0, 0.0, false)
	assert_eq(brain.state, S.CHASING)
	_run(brain, 1.0, 0.0, false)
	assert_eq(brain.state, S.SEARCHING)
	_run(brain, 5.0, 0.0, false)
	assert_eq(brain.state, S.SEARCHING, "still walking there")
	_run(brain, 3.1, 0.0, false, true)
	assert_ne(brain.state, S.SEARCHING)
	_run(brain, 0.1, 0.0, false, true)
	assert_eq(brain.state, S.ASLEEP)


func test_chase_starts_with_a_pause_and_tires() -> void:
	var brain := EchoBrain.new()
	brain.wake()
	assert_eq(brain.chase_pace(), 0.0)
	_run(brain, 1.2, 1.0, true)
	assert_eq(brain.chase_pace(), 1.0)
	_run(brain, 15.0, 1.0, true)
	assert_almost_eq(brain.chase_pace(), EchoBrain.TIRED_PACE, 0.001)
	assert_lt(Echo.CHASE_SPEED * brain.chase_pace(), Player.WALK, "a tired chaser can be walked away from")


func test_seeing_the_player_while_searching_resumes_the_chase() -> void:
	var brain := EchoBrain.new()
	brain.wake()
	_run(brain, 3.5, 0.0, false)
	brain.tick(0.016, 0.1, true, false)
	assert_eq(brain.state, S.CHASING)


func test_pondering_outweighs_a_hole_before_it_gives_way() -> void:
	var brain := EchoBrain.new()
	brain.wake()
	brain.tick(0.016, 0.0, false, true, true)
	assert_eq(brain.state, S.PONDERING)
	# A quiet hole: the weigh runs its full course and ends in a lunge.
	for i in int(EchoBrain.PONDER_TIME * 60):
		brain.tick(1.0 / 60.0, 0.0, false, false)
	assert_eq(brain.state, S.CHASING, "the weighing runs out and it lunges")


func test_noise_during_pondering_ends_it_at_once() -> void:
	var brain := EchoBrain.new()
	brain.wake()
	brain.tick(0.016, 0.0, false, false, true)
	assert_eq(brain.state, S.PONDERING)
	brain.tick(0.016, 0.0, false, false, true)
	assert_eq(brain.state, S.CHASING, "a fresh noise decides it")


func test_suspicion_stays_in_range() -> void:
	var gen := func(rng: RandomNumberGenerator, size: float) -> Array:
		var steps := []
		for i in int(1 + size * 300):
			steps.append([rng.randf_range(0.0, 0.2), rng.randf_range(0.0, 8.0) if rng.randf() < 0.5 else 0.0, rng.randf() < 0.3, rng.randf() < 0.3])
		return steps
	Prop.check(self, "suspicion", gen, func(steps: Array) -> String:
		var brain := EchoBrain.new()
		for step: Array in steps:
			brain.tick(step[0], step[1], step[2], step[3])
			if brain.suspicion < 0.0 or brain.suspicion > 1.0:
				return "suspicion %f" % brain.suspicion
			if brain.state == S.CHASING and brain.suspicion != 1.0:
				return "chasing while unsure"
		return "", 60, func(steps: Array) -> Array: return [steps.slice(0, steps.size() / 2), steps.slice(0, -1)] if steps.size() > 1 else [])
