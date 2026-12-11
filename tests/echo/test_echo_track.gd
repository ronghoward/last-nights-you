extends GutTest


func test_recording_stays_within_limit_and_bounds() -> void:
	Prop.check(self, "track limits", Gen.track, func(t: EchoTrack) -> String:
		if t.points.size() > EchoTrack.MAX_SAMPLES:
			return "%d samples" % t.points.size()
		var bounds := Rect2(t.points[0], Vector2.ZERO)
		for p in t.points:
			bounds = bounds.expand(p)
		bounds = bounds.grow(0.01)
		for i in 50:
			var pos: Vector3 = t.sample(t.ping_pong(i * 37.7)).pos
			if not bounds.has_point(Vector2(pos.x, pos.z)):
				return "left the route"
		return "", 30)


func test_farthest_point_matches_brute_force() -> void:
	var gen := func(rng: RandomNumberGenerator, size: float) -> Array: return [Gen.track(rng, size * 0.3), Gen.point(rng)]
	Prop.check(self, "farthest", gen, func(v: Array) -> String:
		var t: EchoTrack = v[0]
		var from: Vector3 = v[1]
		var best: float = t.sample(t.farthest_time_from(from)).pos.distance_to(from)
		for p in t.points:
			if Vector3(p.x, 0, p.y).distance_to(from) > best + 0.01:
				return "a farther point exists"
		return "", 30)


func test_walks_back_along_the_same_route() -> void:
	var t := EchoTrack.new()
	for i in 11:
		t.record(0.1, Vector3(i, 0, 0), 1.0, 0)
	assert_almost_eq(t.duration(), 1.0, 0.001)
	assert_almost_eq(t.sample(t.ping_pong(0.35)).pos.x, 3.5, 0.01)
	assert_almost_eq(t.sample(t.ping_pong(1.65)).pos.x, 3.5, 0.01)
	assert_almost_eq(t.sample(t.ping_pong(1.65)).yaw, 1.0, 0.001, "still faces the old way")


func test_long_pauses_are_trimmed() -> void:
	var t := EchoTrack.new()
	for i in 600:
		t.record(0.1, Vector3.ZERO, 0.0, 0)
	assert_between(t.duration(), 3.5, 4.5)
	t.record(0.1, Vector3(1, 0, 0), 0.0, 0)
	assert_eq(t.points[-1], Vector2(1, 0))


func test_small_frames_are_sampled_at_ten_per_second() -> void:
	var t := EchoTrack.new()
	for i in 600:
		t.record(1.0 / 60.0, Vector3(i * 0.05, 0, 0), 0.0, 0)
	assert_almost_eq(t.duration(), 10.0, 0.2)


func test_records_floor_heights() -> void:
	var t := EchoTrack.new()
	t.record(0.1, Vector3(0.0, 0.0, 0.0), 0.0, 0)
	t.record(0.1, Vector3(1.0, HouseLayout.DECK, 0.0), 0.0, 0)
	assert_eq(t.heights.size(), t.points.size())
	assert_almost_eq(t.heights[0], 0.0, 0.0001)
	assert_almost_eq(t.heights[1], HouseLayout.DECK, 0.0001)
	var now: Vector3 = t.sample(0.05).pos
	assert_almost_eq(now.x, 0.5, 0.0001)
	assert_almost_eq(now.y, HouseLayout.DECK / 2.0, 0.0001, "the deck is interpolated too")


func test_heights_survive_the_halving() -> void:
	var t := EchoTrack.new()
	for i in 4000:
		t.record(0.1, Vector3(i * 0.2, HouseLayout.DECK, 0.0), 0.0, 0)
	assert_eq(t.heights.size(), t.points.size())
	for height in t.heights:
		assert_almost_eq(height, HouseLayout.DECK, 0.0001)
