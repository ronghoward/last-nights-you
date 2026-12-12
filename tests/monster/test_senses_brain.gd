extends GutTest
## The Tall One's senses and mind (rules H, V, B) as property and example tests.


func _ticks(rng: RandomNumberGenerator, size: float) -> Array:
	var ticks := []
	for i in int(5 + size * 600):
		var tick := {"heard": [], "seen": [], "arrived": rng.randf() < 0.05, "roam_goal": Gen.point(rng), "search_spot": Gen.point(rng)}
		if rng.randf() < 0.2:
			tick.heard.append({"player_id": 0, "at": Gen.point(rng), "strength": rng.randf(), "kind": &"step"})
		if rng.randf() < 0.2:
			tick.seen.append({"player_id": 0, "pos": Gen.point(rng), "strength": rng.randf(), "distance": rng.randf_range(0.5, 18.0), "facing": rng.randf_range(-PI, PI)})
		if rng.randf() < 0.01:
			tick.beam_on_face = 0
		if rng.randf() < 0.05:
			tick.intercept = Gen.point(rng)
		ticks.append(tick)
	return ticks


func test_alert_stays_in_bounds_and_full_alert_means_a_chase() -> void:
	Prop.check(self, "brain", _ticks, func(ticks: Array) -> String:
		var brain := MonsterBrain.new(3)
		for tick: Dictionary in ticks:
			var state := brain.update(0.05, tick)
			if brain.alert < 0.0 or brain.alert > 1.0:
				return "alert %f" % brain.alert
			if brain.speed() < 0.0 or brain.speed() > 4.8:
				return "speed %f" % brain.speed()
			if brain.alert >= 1.0 and state not in [MonsterBrain.State.CHASE, MonsterBrain.State.CUT_OFF, MonsterBrain.State.FROZEN, MonsterBrain.State.SEARCH]:
				return "sure but %s" % MonsterBrain.State.keys()[state]
		return "", 60)


func test_seen_up_close_it_chases() -> void:
	var brain := MonsterBrain.new(1)
	var you := {"player_id": 0, "pos": Vector3(2, 0, 0), "strength": 1.0, "distance": 2.0, "facing": 0.0}
	for i in 40:
		brain.update(0.05, {"seen": [you]})
	assert_eq(brain.state, MonsterBrain.State.CHASE)
	assert_eq(brain.goal, Vector3(2, 0, 0))


func test_a_noise_is_investigated_then_searched() -> void:
	var brain := MonsterBrain.new(1)
	brain.update(0.05, {"heard": [{"player_id": 0, "at": Vector3(9, 0, 9), "strength": 0.3, "kind": &"step"}]})
	assert_eq(brain.state, MonsterBrain.State.INVESTIGATE)
	assert_eq(brain.goal, Vector3(9, 0, 9))
	brain.update(0.05, {"arrived": true, "search_spot": Vector3(10, 0, 9)})
	assert_eq(brain.state, MonsterBrain.State.SEARCH)


func test_a_beam_in_its_face_freezes_it_then_it_comes() -> void:
	var brain := MonsterBrain.new(1)
	brain.update(0.05, {"beam_on_face": 0})
	assert_eq(brain.state, MonsterBrain.State.FROZEN)
	for i in 14:
		brain.update(0.05, {})
	assert_eq(brain.state, MonsterBrain.State.CHASE)
	assert_gt(brain.alert, 0.95)


func test_it_gives_up_a_chase_it_cannot_sense() -> void:
	var brain := MonsterBrain.new(1)
	brain.alert = 1.0
	brain.update(0.05, {"seen": [{"player_id": 0, "pos": Vector3.ZERO, "strength": 1.0, "distance": 2.0, "facing": 0.0}]})
	for i in int(MonsterBrain.GIVE_UP / 0.05) + 2:
		brain.update(0.05, {})
	assert_eq(brain.state, MonsterBrain.State.SEARCH)


func test_gentle_sleep_is_slower() -> void:
	var brain := MonsterBrain.new(1)
	brain.state = MonsterBrain.State.CHASE
	var fast := brain.speed()
	brain.gentle = true
	assert_almost_eq(brain.speed(), fast * 0.8, 0.001)


func test_hearing_fades_with_floors_and_hiding() -> void:
	var here := Vector3(4, 0, 4)
	var same := Senses.hearing(here, Vector3(8, 0, 4), 8.0, 4.0, false, false)
	var above := Senses.hearing(here, Vector3(8, HouseLayout.HEIGHT, 4), 8.0, 4.0, false, false)
	var hidden := Senses.hearing(here, Vector3(8, 0, 4), 8.0, 4.0, true, false)
	assert_gt(same, above)
	assert_gt(same, hidden)
	assert_eq(Senses.hearing(here, Vector3(40, 0, 4), 2.5, 36.0, false, false), 0.0)
	assert_gt(Senses.hearing(here, Vector3(8, 0, 4), 6.0, 4.0, false, false, true), Senses.hearing(here, Vector3(8, 0, 4), 6.0, 4.0, false, false))


func test_sight_needs_the_cone_and_a_clear_line() -> void:
	var eye := Vector3(0, 2.5, 0)
	assert_gt(Senses.sight(eye, 0.0, Vector3(0, 1.5, 8), true, false, false, false, false), 0.0)
	assert_eq(Senses.sight(eye, 0.0, Vector3(0, 1.5, -8), true, false, false, false, false), 0.0, "behind it")
	assert_eq(Senses.sight(eye, 0.0, Vector3(0, 1.5, 8), false, false, false, false, false), 0.0, "wall between")
	assert_eq(Senses.sight(eye, 0.0, Vector3(0, 1.5, 8), true, false, false, false, true), 0.0, "hidden")
	assert_gt(Senses.sight(eye, PI, Vector3(0, 1.5, 1.0), true, false, false, false, false), 0.0, "too close to miss")
