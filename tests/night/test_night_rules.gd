extends GutTest


func test_plan_invariants() -> void:
	var gen := func(rng: RandomNumberGenerator, size: float) -> Array: return [Gen.house_seed(rng, size), Gen.night(rng)]
	Prop.check(self, "plan", gen, func(v: Array) -> String:
		var house := HouseLayout.generate(v[0])
		var plan := NightPlan.create(house, v[0], v[1])
		var again := NightPlan.create(house, v[0], v[1])
		if plan.start != again.start or plan.keys != again.keys:
			return "not deterministic"
		if plan.keys.size() != NightPlan.key_count(v[1]):
			return "wrong number of keys"
		var rooms := {plan.start: true, house.exit_room: true}
		for lost_key in plan.keys:
			if rooms.has(lost_key.room) or HouseLayout.room_at(lost_key.pos) != lost_key.room:
				return "bad lost_key room %s" % lost_key.room
			if lost_key.room.x >= plan.size or lost_key.room.y >= plan.size:
				return "lost_key outside the open house"
			rooms[lost_key.room] = true
		if v[1] > 1 and NightPlan.create(house, v[0], v[1] - 1).start == plan.start:
			return "same start twice"
		return "", 80)


func test_clock_is_usable_from_its_access_point() -> void:
	Prop.check(self, "lost_key reach", Gen.house_seed, func(s: int) -> String:
		for lost_key in NightPlan.create(HouseLayout.generate(s), s, 6).keys:
			if (lost_key.access + Vector3(0, Player.STAND_EYE, 0)).distance_to(lost_key.pos) > Night.REACH:
				return "too far"
		return "", 60, Prop.shrink_int)


func test_run_invariants() -> void:
	Prop.check(self, "run", Gen.run, func(run: RunState) -> String:
		if run.insight < 0 or run.lucidity < 1:
			return "below zero"
		if run.tracks.size() > RunState.MAX_SELVES:
			return "too many selves"
		var offers := run.offers()
		for i in offers.size():
			if offers.find(offers[i]) != i:
				return "repeated offer"
			if run.can_buy(offers[i]) and run.insight < Habits.CATALOGUE[offers[i]].cost:
				return "unaffordable"
		return "", 40)


func test_save_round_trip() -> void:
	Prop.check(self, "save", Gen.run, func(run: RunState) -> String:
		var data := SaveCodec.encode_run(run)
		var back := SaveCodec.decode_run(bytes_to_var(var_to_bytes(data)))
		if back == null:
			return "refused its own save"
		return "" if SaveCodec.encode_run(back) == data else "changed", 40)


func test_damaged_saves_are_refused() -> void:
	var gen := func(rng: RandomNumberGenerator, _size: float) -> Dictionary:
		var data := SaveCodec.encode_run(Gen.run(rng, 0.3))
		var inner: Dictionary = data
		if rng.randf() < 0.4 and not data.tracks.is_empty():
			inner = data.tracks[0]
		var key: Variant = inner.keys()[rng.randi_range(0, inner.size() - 1)]
		if rng.randf() < 0.5:
			inner.erase(key)
		else:
			inner[key] = Vector3.INF
		return data
	Prop.check(self, "damage", gen, func(data: Dictionary) -> String:
		return "" if SaveCodec.decode_run(data) == null else "accepted", 80)
	for junk: Variant in [null, 3, "text", [], {}, {"version": 99}]:
		assert_null(SaveCodec.decode_run(junk))


func test_heights_survive_the_round_trip() -> void:
	var track := EchoTrack.new()
	track.record(0.1, Vector3(0.0, 0.0, 0.0), 0.0, 0)
	track.record(0.1, Vector3(1.0, HouseLayout.DECK, 0.0), 0.0, 0)
	track.record(0.1, Vector3(2.0, HouseLayout.DECK, 0.0), 0.0, 0)
	var run := RunState.begin(1, false)
	run.tracks.append(track)
	var back := SaveCodec.decode_run(SaveCodec.encode_run(run))
	assert_not_null(back)
	var loaded: EchoTrack = back.tracks[0]
	assert_eq(loaded.heights.size(), track.points.size())
	assert_almost_eq(loaded.heights[0], 0.0, 0.0001)
	assert_almost_eq(loaded.heights[1], HouseLayout.DECK, 0.0001)
	# Height entries that do not match the points are refused.
	var data: Dictionary = SaveCodec.encode_run(run)
	var entry: Dictionary = data.tracks[0]
	entry.heights = entry.heights.slice(0, entry.heights.size() - 1)
	assert_null(SaveCodec.decode_run(data), "short heights refused")


func test_escaping_leaves_a_self_and_banks_insight() -> void:
	var run := RunState.begin(5, false)
	var track := Gen.track(RandomNumberGenerator.new(), 0.2)
	assert_eq(run.complete_night(track, 7.9, 8.0, 100.0), 11)
	assert_eq([run.night, run.insight, run.tracks.size(), run.tracks[0].night], [2, 11, 1, 1])


func test_being_caught_leaves_nothing_and_ends_at_zero() -> void:
	var run := RunState.begin(5, false)
	for i in RunState.LUCIDITY - 1:
		assert_true(run.lose_lucidity(1.0))
	assert_false(run.lose_lucidity(1.0))
	assert_eq([run.night, run.tracks.size(), run.stats.caught], [1, 0, RunState.LUCIDITY])


func test_buying() -> void:
	var run := RunState.begin(1, false)
	for i in 3:
		run.complete_night(Gen.track(RandomNumberGenerator.new(), 0.1), 15.0, 0.0, 0.0)
	var offers := run.offers()
	var first := offers[0]
	var before := run.insight
	assert_true(run.buy(first))
	assert_eq(run.insight, before - int(Habits.CATALOGUE[first].cost))
	assert_false(run.buy(first), "once per morning")
	assert_eq(run.offers(), offers, "the table does not change after buying")


func test_forget_removes_the_oldest_self() -> void:
	for s in 200:
		var run := RunState.begin(s, false)
		run.complete_night(Gen.track(RandomNumberGenerator.new(), 0.1), 15.0, 0.0, 0.0)
		run.complete_night(Gen.track(RandomNumberGenerator.new(), 0.1), 15.0, 0.0, 0.0)
		if Habits.FORGET in run.offers():
			assert_true(run.buy(Habits.FORGET))
			assert_eq([run.tracks.size(), run.tracks[0].night], [1, 2])
			return
	fail_test("Forget was never offered")
