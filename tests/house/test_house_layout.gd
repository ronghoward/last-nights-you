extends GutTest


func _seeds(label: String, property: Callable, runs := 60) -> void:
	Prop.check(self, label, Gen.house_seed, property, runs, Prop.shrink_int)


func test_same_seed_gives_same_house() -> void:
	_seeds("determinism", func(s: int) -> String:
		var a := HouseLayout.generate(s)
		var b := HouseLayout.generate(s)
		var same := a.doors == b.doors and a.themes == b.themes and a.furniture == b.furniture and a.exit_room == b.exit_room
		return "" if same else "two houses differ")


func test_open_rooms_are_connected_at_every_size() -> void:
	_seeds("connected", func(s: int) -> String:
		var house := HouseLayout.generate(s)
		for size in [4, 5, 6]:
			if house.room_distances(Vector2i.ZERO, size).size() != size * size:
				return "size %d is split" % size
		return "")


func test_doors_never_close_as_the_house_grows() -> void:
	_seeds("growth", func(s: int) -> String:
		var house := HouseLayout.generate(s)
		for size in [4, 5]:
			for room in house.open_rooms(size):
				for next in house.neighbours(room, size):
					if next.x >= size or next.y >= size:
						return "door leads out of the open house"
					if not house.has_door(room, next, size + 1):
						return "door closed"
		return "")


func test_neighbours_have_different_themes() -> void:
	_seeds("themes", func(s: int) -> String:
		var house := HouseLayout.generate(s)
		for room in house.open_rooms(6):
			for step: Vector2i in [Vector2i(-1, 0), Vector2i(0, -1)]:
				if house.themes.get(room + step, &"") == house.themes[room]:
					return "same theme at %s" % room
		return "")


func test_everything_is_reachable() -> void:
	_seeds("reachable", func(s: int) -> String:
		var house := HouseLayout.generate(s)
		for size in [4, 5, 6]:
			var nav := NavGrid.build(house, size)
			var start := HouseLayout.spawn_point(house.exit_room, house)
			if not nav.is_reachable(start, house.exit_point()):
				return "exit at size %d" % size
			for room in house.open_rooms(size):
				if not nav.is_reachable(start, HouseLayout.spawn_point(room, house)):
					return "room %s at size %d" % [room, size]
				var spots := house.key_spots(room)
				if spots.is_empty():
					return "no lost_key spot in %s" % room
				for spot in spots:
					if not nav.is_reachable(start, spot.access):
						return "lost_key in %s %s" % [room, house.themes[room]]
			for piece in house.hideouts(size):
				if not nav.is_reachable(start, HouseLayout.hideout_access(piece)):
					return "hideout %d" % piece.id
		return "", 12)


func test_hideout_ids_are_unique() -> void:
	var ids := {}
	var list := HouseLayout.generate(7).hideouts(6)
	for piece in list:
		ids[piece.id] = true
	assert_gt(list.size(), 5)
	assert_eq(ids.size(), list.size())


func test_house_size_by_night() -> void:
	assert_eq([1, 2, 3, 4, 5, 9].map(HouseLayout.size_for_night), [4, 4, 5, 5, 6, 6])


func test_early_nights_have_no_heights() -> void:
	for night in [1, 2, 3]:
		var house := HouseLayout.generate(12, night)
		for room in house.open_rooms(6):
			assert_eq(HouseLayout.room_floor(room, house), 0.0, "night %d raised %s" % [night, room])


func test_later_nights_raise_some_rooms() -> void:
	var raised := 0
	for night in [4, 5, 6]:
		for seed_value in range(20):
			var house := HouseLayout.generate(seed_value * 31 + 5, night)
			for room in house.open_rooms(6):
				if HouseLayout.room_floor(room, house) > 0.0:
					raised += 1
	assert_gt(raised, 0)


func test_raised_rooms_have_a_climb() -> void:
	for seed_value in range(30):
		var house := HouseLayout.generate(seed_value * 17 + 2, 5)
		for room in house.open_rooms(6):
			if HouseLayout.room_floor(room, house) <= 0.0:
				continue
			var climbs := 0
			for piece in house.furniture[room]:
				if piece.kind == &"climb":
					climbs += 1
					assert_almost_eq(piece.pos.y, 0.0, 0.0001, "climb should stand on the pit floor")
					assert_almost_eq(piece.size.y, HouseLayout.DECK, 0.0001, "climb should reach the deck")
			assert_gt(climbs, 0, "raised room %s has no climb" % room)


func test_path_goes_through_doors() -> void:
	var house := HouseLayout.generate(3)
	var nav := NavGrid.build(house, 6)
	var route := nav.path(HouseLayout.spawn_point(Vector2i.ZERO, house), HouseLayout.spawn_point(Vector2i(5, 5), house))
	assert_gt(route.size(), 80)
	for i in range(1, route.size()):
		var a := HouseLayout.room_at(route[i - 1])
		var b := HouseLayout.room_at(route[i])
		if a != b:
			assert_true(house.has_door(a, b, 6), "%s to %s" % [a, b])


func test_doorways_up_and_down_to_a_raised_room_are_blocked() -> void:
	var found := 0
	for seed_value in range(30):
		var house := HouseLayout.generate(seed_value * 23 + 7, 5)
		var nav := NavGrid.build(house, 6)
		for room in house.open_rooms(6):
			if HouseLayout.room_floor(room, house) == 0.0:
				continue
			for wall in 4:
				var neighbour := room + HouseLayout.STEPS[wall]
				if not house.has_door(room, neighbour, 6):
					continue
				var floor_delta := absf(HouseLayout.room_floor(room, house) - HouseLayout.room_floor(neighbour, house))
				if floor_delta <= 0.0:
					continue
				found += 1
				# A doorway the deck cannot walk: its cells must not be free.
				var mid := HouseLayout.room_origin(room) + HouseLayout.wall_point(wall, HouseLayout.ROOM / 2.0, NavGrid.CELL / 2.0)
				assert_true(not nav.is_free(mid), "height doorway %s->%s stayed walkable" % [room, neighbour])
	assert_gt(found, 0, "no raised-room doorway was found to check")


func test_paths_stay_within_matching_floor_heights() -> void:
	var checked := 0
	for seed_value in range(12):
		var house := HouseLayout.generate(seed_value * 23 + 7, 5)
		var nav := NavGrid.build(house, 6)
		var rooms := house.open_rooms(6)
		for i in rooms.size():
			for j in rooms.size():
				if i == j:
					continue
				var route := nav.path(HouseLayout.spawn_point(rooms[i], house), HouseLayout.spawn_point(rooms[j], house))
				if route.is_empty():
					continue
				checked += 1
				for point in route:
					assert_almost_eq(point.y, HouseLayout.room_floor(HouseLayout.room_at(point), house), 0.0001, "route crossed a height change")
	assert_gt(checked, 0)
