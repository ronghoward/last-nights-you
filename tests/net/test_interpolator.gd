extends GutTest
## Interpolation smooths a state stream rendered a beat behind (N2, S50).

func _state(x: float, anim := 0) -> Dictionary:
	return {"pos": Vector3(x, 0, 0), "yaw": 0.0, "pitch": 0.0, "battery": 1.0, "anim": anim}


func test_empty_samples_empty() -> void:
	var interp := Interpolator.new()
	assert_false(interp.has_states())
	assert_eq(interp.sample(0.0), {})


func test_single_state_is_held() -> void:
	var interp := Interpolator.new()
	interp.push(_state(5.0), 1.0)
	assert_true(interp.has_states())
	var s := interp.sample(2.0)
	assert_almost_eq((s.pos as Vector3).x, 5.0, 0.0001)


func test_between_two_states_interpolates_linearly() -> void:
	var interp := Interpolator.new()
	interp.push(_state(0.0), 0.0)
	interp.push(_state(10.0), 1.0)
	# Render halfway between the two states.
	var mid := interp.sample(0.5)
	assert_almost_eq((mid.pos as Vector3).x, 5.0, 0.0001)
	var quarter := interp.sample(0.25)
	assert_almost_eq((quarter.pos as Vector3).x, 2.5, 0.0001)


func test_render_before_oldest_uses_oldest_and_after_newest_holds() -> void:
	var interp := Interpolator.new()
	interp.push(_state(0.0), 0.0)
	interp.push(_state(10.0), 1.0)
	# Before the oldest state: the oldest is used.
	assert_almost_eq((interp.sample(-1.0).pos as Vector3).x, 0.0, 0.0001)
	# After the newest state: the newest is held (no newer state to interpolate toward).
	assert_almost_eq((interp.sample(2.0).pos as Vector3).x, 10.0, 0.0001)
	assert_almost_eq((interp.sample(9.0).pos as Vector3).x, 10.0, 0.0001)


func test_buffer_does_not_grow_without_bound() -> void:
	var interp := Interpolator.new()
	for i in 200:
		interp.push(_state(float(i)), float(i) * 0.033)
	# The window holds about BUFFER*4 seconds (~0.48 s, ~15 states at 30 Hz), not all 200.
	assert_lt(interp._states.size(), 30, "old states are dropped")
	assert_gt(interp._states.size(), 2, "enough states remain to interpolate")


func test_anim_is_discrete() -> void:
	var interp := Interpolator.new()
	interp.push(_state(0.0, 1), 0.0)
	interp.push(_state(10.0, 2), 1.0)
	# Closer to the first state: its anim.
	assert_eq(interp.sample(0.2).get("anim"), 1)
	# Closer to the second: its anim.
	assert_eq(interp.sample(0.8).get("anim"), 2)