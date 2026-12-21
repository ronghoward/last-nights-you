extends GutTest
## Waterpark (CR12) validity as property tests over random seeds (BR13, BR14,
## PBT-03). Even nights build the abandoned waterpark; odd nights must stay
## exactly the ball pit they always were (BR3).

func _seeds(label: String, property: Callable, runs := 40) -> void:
	Prop.check(self, label, Gen.house_seed, property, runs, Prop.shrink_int)


func test_even_nights_are_the_waterpark_and_odd_nights_stay_ballpit() -> void:
	_seeds("kind", func(s: int) -> String:
		for night in range(1, 13):
			var house := HouseLayout.generate(s, night)
			var want := HouseLayout.WATERPARK if night % 2 == 0 else HouseLayout.BALLPIT
			if house.kind != want:
				return "night %d built %s" % [night, house.kind]
		return "", 15)


func test_waterpark_reaches_every_room_at_every_size() -> void:
	_seeds("waterpark connected", func(s: int) -> String:
		var house := HouseLayout.generate(s, 2)
		for size in [6, 9, 12]:
			var count := house.room_distances(Vector3i.ZERO, size).size()
			if count != size * size * HouseLayout.FLOORS:
				return "size %d reaches %d rooms" % [size, count]
		return "", 20)


func test_waterpark_exit_keys_and_hideouts_are_reachable() -> void:
	_seeds("waterpark reachable", func(s: int) -> String:
		var house := HouseLayout.generate(s, 2)
		for size in [6, 12]:
			var nav := NavGraph.build(house, size)
			var start := HouseLayout.spawn_point(Vector3i.ZERO)
			if not nav.is_reachable(start, house.exit_point()):
				return "exit at size %d" % size
			for room in house.open_rooms(size):
				for spot in house.key_spots(room):
					if not nav.is_reachable(start, spot.access):
						return "key spot in %s at size %d" % [room, size]
			for piece in house.hideouts(size):
				if not nav.is_reachable(start, HouseLayout.hideout_access(piece)):
					return "hideout %d at size %d" % [piece.id, size]
		return "", 6)


func test_waterpark_nights_still_have_keys_to_find() -> void:
	_seeds("waterpark keys", func(s: int) -> String:
		var house := HouseLayout.generate(s, 2)
		var plan := NightPlan.create(house, s, 2)
		if plan.keys.is_empty():
			return "no keys on night 2"
		var nav := NavGraph.build(house, plan.size)
		var start := HouseLayout.spawn_point(plan.start)
		for key: Dictionary in plan.keys:
			if not nav.is_reachable(start, key.access):
				return "a key is unreachable"
		return "", 10)


func test_waterpark_furniture_stays_clear_of_vents_and_gaps() -> void:
	_seeds("waterpark clearance", func(s: int) -> String:
		var house := HouseLayout.generate(s, 2)
		for room: Vector3i in house.open_rooms(HouseLayout.MAX):
			var origin := HouseLayout.room_origin(room)
			var gap := house.gap_in(room, HouseLayout.MAX)
			for piece: Dictionary in house.furniture[room]:
				var half := Vector2(piece.size.x, piece.size.z) / 2.0
				var rect := Rect2(Vector2(piece.pos.x - origin.x, piece.pos.z - origin.z) - half, half * 2.0)
				if not gap.is_empty() and rect.intersects(gap.rect):
					return "a %s stands on the gap in %s" % [piece.kind, room]
				for clear in house.vent_rects(room, HouseLayout.MAX):
					if rect.intersects(clear):
						return "a %s stands on a vent in %s" % [piece.kind, room]
		return "", 10)


func test_waterpark_only_places_waterpark_and_hideout_pieces() -> void:
	_seeds("waterpark kinds", func(s: int) -> String:
		var house := HouseLayout.generate(s, 2)
		var allowed := HouseLayout.WATER_MID.duplicate()
		allowed.append(&"hideout")
		for room: Vector3i in house.open_rooms(HouseLayout.MAX):
			for piece: Dictionary in house.furniture[room]:
				if not allowed.has(piece.kind):
					return "%s in %s" % [piece.kind, room]
		return "", 10)


func test_odd_nights_keep_their_ballpit_pieces() -> void:
	_seeds("ballpit kept", func(s: int) -> String:
		for night in [1, 3, 5]:
			var house := HouseLayout.generate(s, night)
			if house.kind != HouseLayout.BALLPIT:
				return "night %d is %s" % [night, house.kind]
			for room: Vector3i in house.open_rooms(HouseLayout.MAX):
				for piece: Dictionary in house.furniture[room]:
					if HouseLayout.WATER_MID.has(piece.kind):
						return "a %s on odd night %d" % [piece.kind, night]
		return "", 10)


func test_waterpark_keeps_hideouts_sometimes() -> void:
	var found := 0
	for seed in [3, 5, 7, 11, 13, 17]:
		if HouseLayout.generate(seed, 2).hideouts(HouseLayout.MAX).size() > 0:
			found += 1
	assert_gt(found, 0)