extends GutTest
## The waterpark hall (CR14) as property tests over random seeds (PBT-03).
## Even nights build the hall; odd nights stay exactly the ball pit (H1).
## Everything that matters is reachable on foot, without a slide (H3); the
## slides are smooth, always run downhill, stay inside the hall and come out
## where you can stand.

func _seeds(label: String, property: Callable, runs := 40) -> void:
	Prop.check(self, label, Gen.house_seed, property, runs, Prop.shrink_int)


func _hall(s: int) -> HouseLayout:
	return HouseLayout.generate(s, 2)


func test_even_nights_are_the_hall_and_odd_nights_stay_ballpit() -> void:
	_seeds("kind", func(s: int) -> String:
		for night in range(1, 13):
			var house := HouseLayout.generate(s, night)
			var want := HouseLayout.WATERPARK if night % 2 == 0 else HouseLayout.BALLPIT
			if house.kind != want:
				return "night %d built %s" % [night, house.kind]
			if HouseLayout.size_for(night) != (WaterHall.SIZE if night % 2 == 0 else HouseLayout.size_for_night(night)):
				return "night %d has the wrong size" % night
		return "", 15)


func test_the_hall_is_the_same_every_waterpark_night() -> void:
	_seeds("same hall", func(s: int) -> String:
		var a := HouseLayout.generate(s, 2)
		var b := HouseLayout.generate(s, 6)
		if a.voids != b.voids or a.doors != b.doors or a.slides.size() != b.slides.size() or a.exit_room != b.exit_room:
			return "night 6 differs from night 2"
		return "", 10)


func test_every_floored_room_is_walkable_to() -> void:
	_seeds("hall connected", func(s: int) -> String:
		var house := _hall(s)
		var floored := 0
		for room in house.open_rooms(WaterHall.SIZE):
			if not house.voids.has(room):
				floored += 1
		var count := house.room_distances(Vector3i.ZERO, WaterHall.SIZE).size()
		if count != floored:
			return "reaches %d of %d floored rooms" % [count, floored]
		return "", 20)


func test_exit_keys_and_hideouts_are_reachable_on_foot() -> void:
	_seeds("hall reachable", func(s: int) -> String:
		var house := _hall(s)
		var nav := NavGraph.build(house, WaterHall.SIZE)
		var start := HouseLayout.spawn_point(Vector3i.ZERO)
		if not nav.is_reachable(start, house.exit_point()):
			return "exit"
		for room in house.open_rooms(WaterHall.SIZE):
			for spot in house.key_spots(room):
				if not nav.is_reachable(start, spot.access):
					return "key spot in %s" % room
		for piece in house.hideouts(WaterHall.SIZE):
			if not nav.is_reachable(start, HouseLayout.hideout_access(piece)):
				return "hideout %d in %s" % [piece.id, HouseLayout.room_at(piece.pos)]
		for slide in house.slides:
			if not nav.is_reachable(start, WaterHall.mouth(slide)):
				return "the mouth of %s" % slide.name
		return "", 8)


func test_nights_have_keys_on_every_level() -> void:
	_seeds("hall keys", func(s: int) -> String:
		for night: int in [2, 4, 6]:
			var house := HouseLayout.generate(s, night)
			var plan := NightPlan.create(house, s, night)
			if plan.keys.size() != NightPlan.key_count(night):
				return "night %d has %d keys" % [night, plan.keys.size()]
			var levels := {}
			for key: Dictionary in plan.keys:
				levels[(key.room as Vector3i).z] = true
			if levels.size() < HouseLayout.FLOORS:
				return "night %d keys miss a level" % night
			if house.voids.has(plan.start) or house.towers.has(plan.start) or plan.start.z != 0:
				return "night %d starts in %s" % [night, plan.start]
		return "", 10)


func test_slides_run_smoothly_downhill_inside_the_hall() -> void:
	var house := _hall(7)
	assert_eq(house.slides.size(), 5)
	var kinds := {}
	for slide in house.slides:
		kinds[slide.kind] = int(kinds.get(slide.kind, 0)) + 1
		var path: PackedVector3Array = slide.path
		var worst_turn := 0.0
		var climbs := 0
		for i in range(1, path.size()):
			var step := path[i] - path[i - 1]
			assert_lt(step.length(), WaterHall.STEP * 1.6, "%s: no jumps in the path" % slide.name)
			if step.y > 0.001:
				climbs += 1
			if i > 1:
				worst_turn = maxf(worst_turn, step.angle_to(path[i - 1] - path[i - 2]))
			var p := path[i]
			assert_true(p.x > WaterHall.TUBE and p.z > WaterHall.TUBE and p.x < WaterHall.SIZE * HouseLayout.ROOM - WaterHall.TUBE \
				and p.z < WaterHall.SIZE * HouseLayout.ROOM - WaterHall.TUBE, "%s stays inside the hall" % slide.name)
		assert_eq(climbs, 0, "%s never runs uphill" % slide.name)
		assert_lt(worst_turn, 0.5, "%s has no kinks" % slide.name)
		assert_gt(path[0].y, path[path.size() - 1].y + 3.0, "%s drops a floor or more" % slide.name)
		# The tube never passes through a floor anyone walks on.
		for i in path.size():
			var room := HouseLayout.room_at(path[i] - Vector3(0, WaterHall.SEAT, 0))
			var height := path[i].y - HouseLayout.floor_y(room.z)
			if room.z > 0 and height < WaterHall.SEAT + 0.5 and not house.voids.has(room):
				assert_eq(room, slide.start, "%s only crosses floor in its own start room" % slide.name)
		if slide.kind == WaterHall.OK:
			var landing := WaterHall.landing(slide)
			assert_true(NavGraph.build(house, WaterHall.SIZE).is_free(landing), "%s lands on clear floor" % slide.name)
	assert_eq(kinds, {WaterHall.OK: 3, WaterHall.BROKEN: 1, WaterHall.JAMMED: 1})


func test_a_point_in_a_tube_is_found() -> void:
	var house := _hall(3)
	for slide in house.slides:
		var s: float = float(slide.end_s) * 0.5
		var at: Vector3 = WaterHall.point(slide, s)[0]
		var found := house.slide_at(at)
		assert_false(found.is_empty(), "%s found at its middle" % slide.name)
		if not found.is_empty():
			assert_eq(int(found.slide.id), int(slide.id))
			assert_almost_eq(float(found.s), s, 0.3)
	assert_true(house.slide_at(HouseLayout.spawn_point(Vector3i.ZERO)).is_empty(), "the floor is not a slide")


func test_the_monster_rides_only_the_working_slides() -> void:
	var house := _hall(5)
	var nav := NavGraph.build(house, WaterHall.SIZE)
	var rides := nav.links().filter(func(link: Dictionary) -> bool: return link.kind == &"slide")
	assert_eq(rides.size(), 3)
	for link: Dictionary in rides:
		assert_eq(link.slide.kind, WaterHall.OK)
		assert_false(link.both_ways, "one way: down")


func test_odd_nights_stay_the_ball_pit() -> void:
	_seeds("ballpit untouched", func(s: int) -> String:
		var house := HouseLayout.generate(s, 3)
		if not house.voids.is_empty() or not house.slides.is_empty() or house.open_edge():
			return "night 3 has hall parts"
		return "", 10)
