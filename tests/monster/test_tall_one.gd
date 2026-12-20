extends GutTest
## The Tall One in the world: poses, cut-off and ambush (CU, AM), hideout
## checks and their marks (HD4).


const SEED := 5


func _tall(gentle := false) -> TallOne:
	var layout := HouseLayout.generate(SEED)
	var plan := NightPlan.create(layout, SEED, 1)
	var nav := NavGraph.build(layout, plan.size)
	var tall := TallOne.new()
	tall.setup(nav, layout, HabitMemory.new(), gentle, SEED)
	return tall


func _hideout(tall: TallOne) -> Dictionary:
	var pieces: Array[Dictionary] = tall.layout.hideouts(tall.nav.size)
	assert_gt(pieces.size(), 0, "the house has a hideout")
	return pieces[0]


## A target in the shape Night builds for the Tall One.
func _target(pos: Vector3, flags: int, hideout_pos: Vector3, hideout_id: int, grace := 0.0, yaw := 0.0) -> Dictionary:
	return {"pos": pos, "eye": pos + Vector3(0, 1.6, 0), "flags": flags, "yaw": yaw,
		"beam": {}, "hideout_pos": hideout_pos, "hideout_id": hideout_id, "grace": grace}


## Where the Tall One checks a hideout: it hears you hide there, walks to the
## spot and opens it.
func test_it_checks_a_hideout_and_marks_it() -> void:
	var tall := _tall()
	var piece := _hideout(tall)
	var spot: Vector3 = piece.pos
	tall.position = spot + Vector3(2.0, 0.0, 0.0)
	tall.present = true
	watch_signals(tall)
	tall.set_targets({0: _target(spot, Player.HIDDEN_FLAG, spot, int(piece.id))})
	# It only checks where it heard you hide (HD1) or where it remembers you
	# from past nights (M3): a fresh memory needs the noise.
	tall.hear(0, &"hide", spot, 1.0)
	tall._check_hideouts(0.0)
	assert_eq(tall._checking, 0, "it starts checking")
	assert_true(tall.memory.was_checked(int(piece.id)), "the mark is learned (HD4)")
	for i in int(TallOne.CHECK_TIME / 0.05) + 2:
		tall._check_hideouts(0.05)
	assert_signal_emitted(tall, "caught_player")


func test_it_only_checks_each_hideout_once_per_night() -> void:
	var tall := _tall()
	var piece := _hideout(tall)
	var spot: Vector3 = piece.pos
	tall.position = spot + Vector3(2.0, 0.0, 0.0)
	tall.present = true
	watch_signals(tall)
	var target := _target(spot, Player.HIDDEN_FLAG, spot, int(piece.id))
	tall.set_targets({0: target})
	tall.hear(0, &"hide", spot, 1.0)
	tall._check_hideouts(0.0)
	assert_eq(tall._checking, 0)
	for i in int(TallOne.CHECK_TIME / 0.05) + 2:
		tall._check_hideouts(0.05)
	# Even with the cooldown gone, tonight's mark keeps it away (HD5).
	tall.time = TallOne.CHECK_EVERY + 1.0
	tall.hear(0, &"hide", spot, 1.0)
	tall._check_hideouts(0.0)
	assert_eq(tall._checking, 0, "not again tonight (HD5)")


func test_a_checked_hideout_shows_fingers_across_nights() -> void:
	var run := RunState.begin(SEED, false)
	# Mark the first hideout of this house as checked before the night loads.
	var layout := HouseLayout.generate(run.seed_value)
	var plan := NightPlan.create(layout, run.seed_value, run.night)
	var hideout_pieces := layout.hideouts(plan.size)
	assert_gt(hideout_pieces.size(), 0, "the house has a hideout")
	run.memory.mark_checked(int(hideout_pieces[0].id))
	var night := Night.new()
	night.setup(run)
	add_child_autofree(night)
	var found := false
	for id: int in night.hideouts:
		if night.hideouts[id].checked:
			found = true
			assert_eq(id, int(hideout_pieces[0].id), "the marked one shows fingers")
	assert_true(found, "fingers on load (HD4)")


func test_the_cut_off_lies_ahead_and_its_route_misses_the_target() -> void:
	var tall := _tall()
	var nav := tall.nav
	var rooms: Array[Vector3i] = nav.layout.open_rooms(nav.size)
	# Find two open rooms on one floor with a clear walk between them.
	var start := Vector3.ZERO
	var goal := Vector3.ZERO
	for a: Vector3i in rooms:
		for b: Vector3i in rooms:
			if a.z != b.z or a == b:
				continue
			var from := HouseLayout.room_centre(a)
			var to := HouseLayout.room_centre(b)
			if nav.is_free(from) and nav.is_free(to) and not nav.path(from, to).is_empty():
				start = from
				goal = to
	if start == Vector3.ZERO or goal == Vector3.ZERO:
		pending("no two rooms to walk between")
		return
	var mid := start.lerp(goal, 0.5)
	tall.brain.target_id = 0
	tall.brain.last_known = mid
	tall.set_targets({0: _target(mid, 0, Vector3.INF, -1, 0.0)})
	var spot := tall._intercept()
	assert_ne(spot, Vector3.INF, "it finds a cut-off point")
	if spot == Vector3.INF:
		return
	# The route to the cut-off must not pass through the target itself.
	var route := nav.path(tall.position, spot)
	for point: Vector3 in route:
		assert_gt(point.distance_to(mid), 1.0, "the route keeps its distance (CU)")


func test_the_body_takes_a_pose_for_what_it_is_doing() -> void:
	var tall := _tall()
	tall.present = true
	# In a duct: folded and crawling.
	tall._crawling = true
	tall._animate(0.0)
	assert_eq(tall.body.stance, &"crawl")
	tall._crawling = false
	# Checking a hideout: leaning over it.
	tall._checking = 0
	tall._animate(0.0)
	assert_eq(tall.body.stance, &"check")
	tall._checking = -1
	# Dropping through a gap: folded, arms out.
	tall._dropping = true
	tall._animate(0.0)
	assert_eq(tall.body.stance, &"drop")
	tall._dropping = false
	# Just landed: crouched low.
	tall._landing = true
	tall._animate(0.0)
	assert_eq(tall.body.stance, &"duck")
	tall._landing = false
	# Nothing special: the state decides.
	tall.brain.state = MonsterBrain.State.CHASE
	tall._animate(0.0)
	assert_eq(tall.body.stance, &"run")
	tall.brain.state = MonsterBrain.State.LISTEN
	tall._animate(0.0)
	assert_eq(tall.body.stance, &"listen")


func test_the_ambush_spot_is_a_link_it_remembered() -> void:
	var tall := _tall()
	var links: Array[Dictionary] = tall.nav.links()
	if links.is_empty():
		pending("no links in this house")
		return
	var link: Dictionary = links[0]
	tall.memory.links_used[int(link.id)] = 2
	tall.memory.links_used[int(link.id) + 500] = 1
	tall.position = HouseLayout.room_centre(tall.layout.open_rooms(tall.nav.size)[0])
	var spot := tall._ambush_spot()
	if spot != Vector3.INF:
		var on_a_link := false
		for candidate: Dictionary in links:
			if (candidate.a as Vector3).distance_to(spot) < 0.1 or (candidate.b as Vector3).distance_to(spot) < 0.1:
				on_a_link = true
		assert_true(on_a_link, "an ambush lies at a link end (AM)")


func test_an_act_stops_it_and_a_chase_ends_the_act() -> void:
	var tall := _tall()
	add_child_autofree(tall)
	tall.set_physics_process(false)
	tall.present = true
	tall.position = HouseLayout.room_centre(tall.layout.open_rooms(tall.nav.size)[0])
	tall.brain.state = MonsterBrain.State.ROAM
	tall._route = PackedVector3Array([tall.position, tall.position + Vector3(3, 0, 0)])
	tall._step = 1
	tall._act_in = 0.0
	tall._choose_act(0.1)
	assert_ne(tall.body.act, &"", "roaming unnoticed, it starts an act (G5)")
	var before := tall.position
	tall._act(0.5)
	assert_eq(tall.position, before, "it stands still for it")
	tall.brain.state = MonsterBrain.State.CHASE
	tall._choose_act(0.1)
	assert_eq(tall.body.act, &"", "a chase ends the act at once")
	tall._act(0.1)
	assert_gt(tall.position.distance_to(before), 0.1, "and it moves again")


func test_running_low_does_not_lower_its_eyes() -> void:
	var tall := _tall()
	add_child_autofree(tall)
	tall.set_physics_process(false)
	tall.body.set_process(false)
	tall.body.stance = &"run"
	for i in 120:
		tall.body.focus_point = tall.position + Vector3(0, 1.6, 3.0)
		tall.body.animate(1.0 / 60.0)
	assert_true(tall.body.is_down())
	assert_gte(tall.eye_position().y, tall.position.y + TallOne.EYE_LEAST - 0.001, "G9")
