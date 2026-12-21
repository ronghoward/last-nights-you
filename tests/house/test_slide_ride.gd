extends GutTest
## Riding the waterpark's slides (CR14 S1-S4) and the monster that rides after
## you (M1-M3).

const TICK := 1.0 / 60.0
const SEED := 9

var _push := 0.0


func _hall() -> HouseLayout:
	return HouseLayout.generate(SEED, 2)


func _slide(house: HouseLayout, kind: StringName) -> Dictionary:
	for slide in house.slides:
		if slide.kind == kind:
			return slide
	return {}


func _rider() -> Player:
	var player := Player.new()
	player.driver = func(_p: Player, _d: float) -> Dictionary: return {"dir": Vector3.ZERO, "run": false, "crouch": false, "vent": _push}
	add_child_autofree(player)
	return player


## Rides until out of the tube or `seconds` pass; returns the time taken.
func _ride(player: Player, seconds: float) -> float:
	var time := 0.0
	while player.in_slide() and time < seconds:
		player._physics_process(TICK)
		time += TICK
	return time


func test_a_working_slide_takes_you_down_into_the_pool() -> void:
	var house := _hall()
	for slide in house.slides:
		if slide.kind != WaterHall.OK:
			continue
		var player := _rider()
		player.place(WaterHall.mouth(slide), 0.0)
		player.enter_slide(slide)
		assert_true(player.in_slide())
		assert_true((player.flags() & Player.SLIDE_FLAG) != 0, "the wire knows you are riding")
		var fastest := 0.0
		var time := 0.0
		while player.in_slide() and time < 30.0:
			player._physics_process(TICK)
			fastest = maxf(fastest, player.slide_v)
			time += TICK
		assert_false(player.in_slide(), "%s: out at the bottom" % slide.name)
		assert_between(time, 3.0, 16.0, "%s: a ride of a few seconds" % slide.name)
		assert_between(fastest, 5.0, Player.RIDE_MAX + 0.01, "%s: it gets fast" % slide.name)
		assert_lt(player.position.y, 0.2, "%s: on the ground" % slide.name)
		var pool := HouseLayout.room_at(player.position)
		assert_true(house.pools.has(pool), "%s: into the room with the pool" % slide.name)
		assert_gt(Vector2(player.velocity.x, player.velocity.z).length(), 1.0, "%s: you shoot out" % slide.name)


func test_the_broken_slide_drops_you_where_it_ends() -> void:
	var house := _hall()
	var slide := _slide(house, WaterHall.BROKEN)
	var player := _rider()
	player.place(WaterHall.mouth(slide), 0.0)
	player.enter_slide(slide)
	_ride(player, 30.0)
	assert_false(player.in_slide(), "thrown out")
	var end: Vector3 = WaterHall.point(slide, float(slide.end_s))[0]
	assert_lt(Vector2(player.position.x - end.x, player.position.z - end.z).length(), 1.5, "out where the tube ends")
	assert_lt(player.velocity.y, 0.0, "falling")
	var gap: Dictionary = house.gaps[Vector3i(slide.column.x, slide.column.y, 0)]
	assert_true(gap.deadly, "into the flooded collapse")
	var local := player.position - HouseLayout.room_origin(Vector3i(slide.column.x, slide.column.y, 0))
	assert_true((gap.rect as Rect2).has_point(Vector2(local.x, local.z)), "right over it")


func test_the_jammed_slide_stops_you_and_kicking_clears_it() -> void:
	var house := _hall()
	var slide := _slide(house, WaterHall.JAMMED)
	var player := _rider()
	player.place(WaterHall.mouth(slide), 0.0)
	player.enter_slide(slide)
	_push = 0.0
	for i in int(20.0 / TICK):
		player._physics_process(TICK)
		if player.stuck:
			break
	assert_true(player.stuck, "stopped at the clog")
	assert_almost_eq(player.slide_s, float(slide.jam_s), 0.01)
	_push = 1.0
	var kicking := 0.0
	while player.stuck and kicking < 5.0:
		player._physics_process(TICK)
		kicking += TICK
	assert_false(player.stuck, "it gives")
	assert_between(kicking, Player.KICK_TIME - 0.1, Player.KICK_TIME + 0.2, "after a few seconds of kicking")
	_push = 0.0
	_ride(player, 30.0)
	assert_false(player.in_slide(), "and on down and out")


func test_from_the_clog_you_can_climb_back_out() -> void:
	var house := _hall()
	var slide := _slide(house, WaterHall.JAMMED)
	var player := _rider()
	player.place(WaterHall.mouth(slide), 0.0)
	player.enter_slide(slide)
	_push = 0.0
	for i in int(20.0 / TICK):
		player._physics_process(TICK)
		if player.stuck:
			break
	_push = -1.0
	_ride(player, 60.0)
	_push = 0.0
	assert_false(player.in_slide(), "out at the top")
	assert_lt(player.position.distance_to(WaterHall.mouth(slide)), 0.5, "back at the mouth")


func _tall(house: HouseLayout) -> TallOne:
	var nav := NavGraph.build(house, WaterHall.SIZE)
	var tall := TallOne.new()
	tall.setup(nav, house, HabitMemory.new(), false, SEED)
	autofree(tall)
	return tall


func test_it_follows_you_down_the_slide_you_took() -> void:
	var house := _hall()
	var tall := _tall(house)
	var slide := _slide(house, WaterHall.OK)
	tall.position = WaterHall.mouth(slide) + Vector3(2.0, 0.0, 0.0)
	var you: Vector3 = WaterHall.point(slide, 20.0)[0] - Vector3(0, Player.RIDE_LOW, 0)
	var route := tall._route_by_slide(you, true)
	assert_gt(route.size(), 10, "a route into the tube")
	assert_lt(route[route.size() - 1].distance_to(WaterHall.point(slide, 20.0)[0]), 0.3, "down to where you are")
	var through_mouth := false
	for point in route:
		if point.distance_to(WaterHall.mouth(slide)) < 1.0:
			through_mouth = true
	assert_true(through_mouth, "in by the mouth")


func test_it_never_rides_the_broken_slide() -> void:
	var house := _hall()
	var tall := _tall(house)
	var slide := _slide(house, WaterHall.BROKEN)
	tall.position = WaterHall.mouth(slide) + Vector3(2.0, 0.0, 0.0)
	var you: Vector3 = WaterHall.point(slide, 6.0)[0] - Vector3(0, Player.RIDE_LOW, 0)
	var route := tall._route_by_slide(you, true)
	for point in route:
		assert_true(tall.slide_here(point).is_empty() or point.distance_to(WaterHall.mouth(slide)) < 1.5, "it stops at the mouth")


func test_in_a_tube_it_takes_you_only_within_reach() -> void:
	var house := _hall()
	var tall := _tall(house)
	var slide := _slide(house, WaterHall.JAMMED)
	tall.present = true
	var jam := float(slide.jam_s)
	var you: Vector3 = WaterHall.point(slide, jam)[0] - Vector3(0, Player.RIDE_LOW, 0)
	var target := {"pos": you, "eye": you + Vector3(0, 0.5, 0), "flags": Player.SLIDE_FLAG, "yaw": 0.0, "beam": {}, "hideout_pos": Vector3.INF, "hideout_id": -1, "grace": 0.0}
	watch_signals(tall)
	tall.set_targets({0: target})
	tall.position = WaterHall.point(slide, jam - 4.0)[0]
	tall._try_catch()
	assert_signal_not_emitted(tall, "caught_player", "too far up the tube")
	tall.position = WaterHall.point(slide, 2.0)[0] + Vector3(0, -6.0, 0)
	tall._try_catch()
	assert_signal_not_emitted(tall, "caught_player", "never through the tube wall")
	tall.position = WaterHall.point(slide, jam - 1.0)[0]
	tall._try_catch()
	assert_signal_emitted(tall, "caught_player", "within reach in the same tube")
