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
			if not HouseLayout.is_open(lost_key.room, plan.size):
				return "lost_key outside the open house"
			rooms[lost_key.room] = true
		if v[1] > 1 and NightPlan.create(house, v[0], v[1] - 1).start == plan.start:
			return "same start twice"
		if plan.start.z != 0:
			return "start off floor 1"
		if plan.keys.size() >= HouseLayout.FLOORS:
			var floors := {}
			for lost_key in plan.keys:
				floors[(lost_key.room as Vector3i).z] = true
			if floors.size() < HouseLayout.FLOORS:
				return "keys miss a floor"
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
		# A damaged memory is forgotten rather than refused (M4): damage the rest.
		var keys := inner.keys().filter(func(k: Variant) -> bool: return k != "memory")
		var key: Variant = keys[rng.randi_range(0, keys.size() - 1)]
		if rng.randf() < 0.5:
			inner.erase(key)
		else:
			inner[key] = Vector3.INF
		return data
	Prop.check(self, "damage", gen, func(data: Dictionary) -> String:
		return "" if SaveCodec.decode_run(data) == null else "accepted", 80)
	for junk: Variant in [null, 3, "text", [], {}, {"version": 99}]:
		assert_null(SaveCodec.decode_run(junk))


func test_escaping_banks_insight_per_key() -> void:
	var run := RunState.begin(5, false)
	assert_eq(run.complete_night(100.0, 3, 1), RunState.ESCAPE_INSIGHT + 3 * RunState.KEY_INSIGHT)
	assert_eq([run.night, run.insight, run.stats.deaths], [2, 7, 1])


func test_being_caught_ends_at_zero() -> void:
	var run := RunState.begin(5, false)
	for i in RunState.LUCIDITY - 1:
		assert_true(run.lose_lucidity(10.0))
	assert_false(run.lose_lucidity(10.0))
	assert_eq([run.night, run.stats.caught], [1, RunState.LUCIDITY])


func test_buying() -> void:
	var run := RunState.begin(9, false)
	for i in 3:
		run.complete_night(15.0, 5, 0)
	var offers := run.offers()
	assert_gt(offers.size(), 0)
	var id: StringName = offers[0]
	var before := run.insight
	assert_true(run.buy(id))
	assert_eq(run.insight, before - int(Habits.CATALOGUE[id].cost))
	assert_false(run.buy(id), "once per morning")
