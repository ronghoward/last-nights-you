extends GutTest
## Auto resolution (CR7 follow-up): holds the Frame rate limit with the GPU
## about 75% busy, by probing a frame's real cost with the cap lifted.

const FPS := 60
const BUDGET := 1.0 / 60.0
## The display refresh caps even an uncapped probe (vsync).
const VSYNC := 1.0 / 120.0


func _governor(fps := FPS) -> ResolutionGovernor:
	var made := ResolutionGovernor.new()
	# A 2160-line window, 900-2160 lines of 3D, 90-line steps.
	made.configure(2160.0, 900.0, 2160.0, 90.0, fps)
	return made


## A pretend GPU: a frame costs `fixed` plus `per_pixel` times scale squared.
## Capped frames take at least the budget; a probe takes the real cost.
func _play(gov: ResolutionGovernor, fixed: float, per_pixel: float, seconds: float, budget := BUDGET) -> Dictionary:
	var t := 0.0
	var busy := 0.0
	var capped_time := 0.0
	var changes := 0
	while t < seconds:
		var cost := fixed + per_pixel * gov.scale * gov.scale
		var frame := maxf(cost, VSYNC) if gov.probing else maxf(cost, budget)
		if not gov.probing:
			busy += cost
			capped_time += frame
		if gov.update(frame):
			changes += 1
		t += frame
	return {"changes": changes, "load": busy / maxf(capped_time, 0.001)}


func test_a_heavy_scene_comes_down_to_about_three_quarters_busy() -> void:
	var gov := _governor()
	# Full resolution costs 40 ms (the measured 25 fps), mostly pixels.
	_play(gov, 0.004, 0.036, 60.0)
	var last := _play(gov, 0.004, 0.036, 20.0)
	assert_lt(gov.scale, 1.0, "the resolution came down")
	assert_between(last.load, 0.55, 0.88, "the GPU is no longer pinned")


func test_a_light_scene_stays_sharp() -> void:
	var gov := _governor()
	_play(gov, 0.002, 0.006, 30.0)
	assert_almost_eq(gov.scale, 1.0, 0.001, "plenty of headroom: full resolution")


func test_it_climbs_back_when_the_room_gets_lighter() -> void:
	var gov := _governor()
	_play(gov, 0.004, 0.036, 40.0)
	var low := gov.scale
	_play(gov, 0.002, 0.008, 40.0)
	assert_gt(gov.scale, low, "a lighter room is drawn sharper again")


func test_never_below_the_floor() -> void:
	var gov := _governor()
	_play(gov, 0.030, 0.050, 60.0)
	assert_almost_eq(gov.scale, gov.min_scale, 0.001)
	assert_almost_eq(gov.min_scale, 900.0 / 2160.0, 0.001)


func test_settles_instead_of_hunting() -> void:
	var gov := _governor()
	_play(gov, 0.004, 0.036, 60.0)
	var later := _play(gov, 0.004, 0.036, 60.0)
	assert_lte(later.changes, 1, "a steady scene keeps its resolution")


func test_a_missed_second_steps_down_before_the_next_probe() -> void:
	var gov := _governor()
	_play(gov, 0.002, 0.006, 10.0)  # settled sharp, between probes
	var before := gov.scale
	assert_false(gov.probing)
	var changed := false
	for i in 120:
		changed = gov.update(BUDGET * 1.6) or changed
		if gov.probing:
			break
	assert_true(changed or gov.probing, "a slow second acts at once (or the probe takes over)")
	if changed:
		assert_lt(gov.scale, before)


func test_unlimited_means_full_resolution() -> void:
	var gov := _governor(0)
	assert_false(gov.active())
	_play(gov, 0.03, 0.03, 5.0, 0.0)
	assert_almost_eq(gov.scale, 1.0, 0.001)
	assert_false(gov.probing)


func test_small_window_has_nothing_to_govern() -> void:
	var gov := ResolutionGovernor.new()
	gov.configure(800.0, 900.0, 2160.0, 90.0, 60)
	assert_false(gov.active(), "a window under 900 lines is drawn at full size")
	assert_almost_eq(gov.max_scale, 1.0, 0.001)
