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
		var back: Dictionary = SaveCodec.decode_run(bytes_to_var(var_to_bytes(data)))
		if not back.has("run"):
			return "refused its own save"
		return "" if SaveCodec.encode_run(back.run) == data else "changed", 40)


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
		return "" if SaveCodec.decode_run(data).has("error") else "accepted", 80)
	for junk: Variant in [null, 3, "text", [], {}, {"version": 99}]:
		assert_eq(SaveCodec.decode_run(junk).get("error", &""), &"damaged")


func test_old_version_saves_are_told_apart() -> void:
	var data := SaveCodec.encode_run(RunState.begin(5, false))
	data.version = SaveCodec.VERSION - 1
	assert_eq(SaveCodec.decode_run(data).get("error", &""), &"old_version")
	data.version = 1
	assert_eq(SaveCodec.decode_run(data).get("error", &""), &"old_version")
	assert_eq(SaveCodec.decode_run(data).has("run"), false)


func test_escaping_banks_insight_per_key() -> void:
	var run := RunState.begin(5, false)
	var stats := NightStats.new()
	stats.escaped = true
	stats.keys = 3
	stats.deaths = 1
	stats.time = 100.0
	assert_eq(run.complete_night(stats), NightStats.ESCAPE_INSIGHT + 3 * NightStats.KEY_INSIGHT)
	assert_eq([run.night, run.insight, run.stats.deaths], [2, 7, 1])


func test_insight_sources_and_cap() -> void:
	var stats := NightStats.new()
	assert_eq(stats.insight(), 0, "nothing yet")
	stats.keys = 2
	assert_eq(stats.insight(), 2, "keys only")
	stats.unseen_near = 45.0
	assert_eq(stats.insight(), 2 + 1, "one point per 30 s")
	stats.unseen_near = 10000.0
	assert_eq(stats.insight(), 2 + int(NightStats.NEAR_CAP / NightStats.NEAR_STEP), "capped")
	stats.escaped = true
	assert_eq(stats.insight(), 2 + int(NightStats.NEAR_CAP / NightStats.NEAR_STEP) + NightStats.ESCAPE_INSIGHT, "escape added")


func test_being_caught_ends_at_zero() -> void:
	var run := RunState.begin(5, false)
	for i in RunState.LUCIDITY - 1:
		assert_true(run.lose_lucidity(10.0))
	assert_false(run.lose_lucidity(10.0))
	assert_eq([run.night, run.stats.caught], [1, RunState.LUCIDITY])


func test_buying() -> void:
	var run := RunState.begin(9, false)
	for i in 3:
		var stats := NightStats.new()
		stats.escaped = true
		stats.keys = 5
		stats.time = 15.0
		run.complete_night(stats)
	var offers := run.offers()
	assert_gt(offers.size(), 0)
	var id: StringName = offers[0]
	var before := run.insight
	assert_true(run.buy(id))
	assert_eq(run.insight, before - int(Habits.CATALOGUE[id].cost))
	assert_false(run.buy(id), "once per morning")


func test_coop_rules() -> void:
	var start := Vector3(1, 0, 1)
	var players := {0: {"alive": false, "pos": Vector3(5, 0, 5)}, 1: {"alive": false, "pos": Vector3.ZERO}}
	assert_true(CoopRules.is_night_lost(players), "lost when all are caught")
	players[0].alive = true
	assert_false(CoopRules.is_night_lost(players), "not lost while one lives")
	assert_false(CoopRules.is_night_lost({}), "empty is not lost")
	assert_eq(CoopRules.CAUGHT_RESPAWN, 10.0)


func test_morning_round_trip() -> void:
	# W4: the host's MORNING carries insight gained, offers and habit levels;
	# the guest folds them into its ephemeral week and the two stay in step.
	var host := RunState.begin(9, false)
	host.habits[&"socks"] = 1
	var stats := NightStats.new()
	stats.escaped = true
	stats.keys = 2
	var gained := host.complete_night(stats)
	var fields := host.morning_fields(gained)
	assert_eq(fields.size(), 3)
	assert_eq(int(fields[0]), gained, "the insight gained rides along")
	var guest := RunState.begin(9, false)
	guest.night = 1
	guest.apply_morning(fields)
	assert_eq(guest.night, host.night, "the nights stay in step")
	assert_eq(guest.insight, host.insight, "the insight stays in step")
	assert_eq(guest.level(&"socks"), 1, "the habit levels fold across")
	assert_eq(guest.offers(), host.offers(), "the offers come out the same")


func test_morning_packing_stays_in_range() -> void:
	# Nine habits at two bits each, and every field a plain int (N7).
	var run := RunState.begin(4, false)
	for id: StringName in Habits.CATALOGUE:
		run.habits[id] = int(Habits.CATALOGUE[id].max)
	var fields := run.morning_fields(0)
	for field: Variant in fields:
		assert_eq(typeof(field), TYPE_INT)
	assert_lt(int(fields[2]), 1 << 18, "nine habits at two bits each")
	var back := RunState.begin(4, false)
	back.apply_morning(fields)
	for id: StringName in Habits.CATALOGUE:
		assert_eq(back.level(id), run.level(id), "nothing is lost in the packing")


func test_wake_point_keeps_players_independent() -> void:
	# CR9 (I4-I6): where you were if safe, else your last safe spot, else start.
	var start := Vector3(1, 0, 1)
	var safe := func(at: Vector3) -> bool: return at.y >= 0.0
	assert_eq(CoopRules.wake_point(Vector3(9, 0, 9), Vector3(4, 0, 4), start, safe), Vector3(9, 0, 9), "where you were caught")
	assert_eq(CoopRules.wake_point(Vector3(9, -3, 9), Vector3(4, 0, 4), start, safe), Vector3(4, 0, 4), "unsafe spot: your last safe spot")
	assert_eq(CoopRules.wake_point(Vector3.INF, Vector3(4, 0, 4), start, safe), Vector3(4, 0, 4), "a fall: your last safe spot")
	assert_eq(CoopRules.wake_point(Vector3.INF, Vector3.INF, start, safe), start, "nothing known: the start")
	assert_eq(CoopRules.wake_point(Vector3(9, -3, 9), Vector3(4, -3, 4), start, safe), start, "nothing safe: the start")
