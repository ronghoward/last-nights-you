extends GutTest
## Layout invariants (world rules I1-I8) as property tests over random seeds.


func _seeds(label: String, property: Callable, runs := 40) -> void:
	Prop.check(self, label, Gen.house_seed, property, runs, Prop.shrink_int)


func test_same_seed_gives_same_house() -> void:
	_seeds("determinism", func(s: int) -> String:
		var a := HouseLayout.generate(s)
		var b := HouseLayout.generate(s)
		var same := a.doors == b.doors and a.themes == b.themes and a.furniture == b.furniture and a.exit_room == b.exit_room \
			and a.links == b.links and a.gaps == b.gaps and a.vents == b.vents
		return "" if same else "two houses differ", 15)


func test_every_room_is_connected_across_floors_at_every_size() -> void:
	_seeds("connected", func(s: int) -> String:
		var house := HouseLayout.generate(s)
		for size in [6, 9, 12]:
			var count := house.room_distances(Vector3i.ZERO, size).size()
			if count != size * size * HouseLayout.FLOORS:
				return "size %d reaches %d rooms" % [size, count]
		return "", 20)


func test_doors_never_close_as_the_house_grows() -> void:
	_seeds("growth", func(s: int) -> String:
		var house := HouseLayout.generate(s)
		for size in [6, 8, 10]:
			for room in house.open_rooms(size):
				for next in house.neighbours(room, size):
					if not HouseLayout.is_open(next, size):
						return "door leads out of the open house"
					if next.z == room.z and not house.has_door(room, next, size + 1):
						return "door closed"
		return "", 20)


func test_neighbours_and_the_room_below_have_different_themes() -> void:
	_seeds("themes", func(s: int) -> String:
		var house := HouseLayout.generate(s)
		for room in house.open_rooms(HouseLayout.MAX):
			for step: Vector3i in [Vector3i(-1, 0, 0), Vector3i(0, -1, 0), Vector3i(0, 0, -1)]:
				if house.themes.get(room + step, &"") == house.themes[room]:
					return "same theme at %s" % room
		return "", 20)


func test_gaps_follow_their_rules() -> void:
	_seeds("gaps", func(s: int) -> String:
		var house := HouseLayout.generate(s)
		for room: Vector3i in house.gaps:
			var gap: Dictionary = house.gaps[room]
			if gap.deadly != (room.z == 0):
				return "deadly gap off floor 1 in %s" % room
			if house.link_rooms.has(room) or room == house.exit_room:
				return "gap in a link or exit room %s" % room
			for rect in house.vent_rects(room, HouseLayout.MAX):
				if rect.intersects(gap.rect):
					return "gap under a vent in %s" % room
		return "", 30)


func test_everything_is_reachable_on_foot_and_by_ladder() -> void:
	_seeds("reachable", func(s: int) -> String:
		var house := HouseLayout.generate(s)
		for size in [6, 12]:
			var nav := NavGraph.build(house, size)
			var start := HouseLayout.spawn_point(Vector3i.ZERO)
			if not nav.is_reachable(start, house.exit_point()):
				return "exit at size %d" % size
			for room in house.open_rooms(size):
				if not nav.is_reachable(start, _doorway(house, room, size)):
					return "room %s at size %d" % [room, size]
				for spot in house.key_spots(room):
					if not nav.is_reachable(start, spot.access):
						return "key spot in %s" % room
			for piece in house.hideouts(size):
				if not nav.is_reachable(start, HouseLayout.hideout_access(piece)):
					return "hideout %d" % piece.id
		return "", 6)


func test_vents_join_reachable_mouths_clear_of_gaps() -> void:
	_seeds("vents", func(s: int) -> String:
		var house := HouseLayout.generate(s)
		var nav := NavGraph.build(house, HouseLayout.MAX)
		var start := HouseLayout.spawn_point(Vector3i.ZERO)
		var mouths := {}
		for vent in house.vents:
			var rooms: Array = vent.rooms
			var a: Vector3i = rooms[0]
			var b: Vector3i = rooms[1]
			if vent.kind == HouseLayout.VENT and (a.z != b.z or absi(a.x - b.x) + absi(a.y - b.y) != 1):
				return "duct %d joins rooms that are not side by side" % vent.id
			if vent.kind == HouseLayout.SHAFT and b != a + Vector3i(0, 0, 1):
				return "shaft %d does not go up one floor" % vent.id
			for room: Vector3i in rooms:
				var mouth := HouseLayout.vent_mouth(vent, room)
				if HouseLayout.room_at(mouth) != room:
					return "vent %d mouth outside its room" % vent.id
				if nav.is_over_gap(mouth):
					return "vent %d mouth over a gap" % vent.id
				if not nav.is_reachable(start, mouth):
					return "vent %d mouth in %s unreachable" % [vent.id, room]
				var cell := NavGraph.cell_of(mouth)
				var key := Vector3i(cell.x, cell.y, room.z)
				if mouths.has(key):
					return "two vents share a mouth"
				mouths[key] = true
				var origin := HouseLayout.room_origin(room)
				var rect := HouseLayout.vent_rect(vent, room)
				for piece: Dictionary in house.furniture[room]:
					var half := Vector2(piece.size.x, piece.size.z) / 2.0
					if Rect2(Vector2(piece.pos.x - origin.x, piece.pos.z - origin.z) - half, half * 2.0).intersects(rect):
						return "a %s stands on vent %d" % [piece.kind, vent.id]
		return "", 8)


func test_vents_are_added_as_the_house_grows() -> void:
	var house := HouseLayout.generate(5)
	assert_eq(house.open_vents(6).size(), 2 * HouseLayout.FLOORS + (HouseLayout.FLOORS - 1))
	assert_gt(house.open_vents(12).size(), house.open_vents(6).size())


func test_hideout_ids_are_unique() -> void:
	var ids := {}
	var list := HouseLayout.generate(7).hideouts(HouseLayout.MAX)
	for piece in list:
		ids[piece.id] = true
	assert_gt(list.size(), 20)
	assert_eq(ids.size(), list.size())


func test_house_size_by_night() -> void:
	assert_eq([1, 2, 3, 4, 7, 9].map(HouseLayout.size_for_night), [6, 7, 8, 9, 12, 12])


func test_same_floor_path_goes_through_doors() -> void:
	var house := HouseLayout.generate(3)
	var nav := NavGraph.build(house, 6)
	var route := nav.path(HouseLayout.spawn_point(Vector3i.ZERO), HouseLayout.spawn_point(Vector3i(5, 5, 0)))
	assert_gt(route.size(), 20)
	for i in range(1, route.size()):
		var a := HouseLayout.room_at(route[i - 1])
		var b := HouseLayout.room_at(route[i])
		if a != b and a.z == b.z and absf(route[i].y - route[i - 1].y) < 0.01:
			assert_true(house.has_door(a, b, 6) or _vent_between(house, a, b), "%s to %s" % [a, b])


func test_routes_between_floors_use_links_or_vents() -> void:
	var house := HouseLayout.generate(4)
	var nav := NavGraph.build(house, 6)
	var route := nav.path(HouseLayout.spawn_point(Vector3i.ZERO), house.exit_point())
	assert_false(route.is_empty())
	assert_eq(HouseLayout.level_at(route[-1].y), HouseLayout.FLOORS - 1)


func _vent_between(house: HouseLayout, a: Vector3i, b: Vector3i) -> bool:
	for vent: Dictionary in house.vent_rooms.get(a, []):
		if b in (vent.rooms as Array):
			return true
	return false


## A point just inside one of a room's doorways (every room has at least one).
func _doorway(house: HouseLayout, room: Vector3i, size: int) -> Vector3:
	for wall in 4:
		var next := room + Vector3i(HouseLayout.STEPS[wall].x, HouseLayout.STEPS[wall].y, 0)
		if house.has_door(room, next, size):
			return HouseLayout.room_origin(room) + HouseLayout.wall_point(wall, HouseLayout.ROOM / 2.0, 0.8)
	return HouseLayout.room_centre(room)
