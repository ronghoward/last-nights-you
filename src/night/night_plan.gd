class_name NightPlan
extends RefCounted
## Where tonight starts and where its keys lie. Depends only on the seed and night.

const MIN_START_DISTANCE := 4

var night: int
var size: int
var start: Vector3i
## {pos, access, room}
var keys: Array[Dictionary] = []


static func key_count(on_night: int) -> int:
	return mini(3 + (on_night - 1) / 2, 5)


static func create(layout: HouseLayout, seed_value: int, on_night: int) -> NightPlan:
	var plan := NightPlan.new()
	plan.night = on_night
	plan.size = HouseLayout.size_for(on_night)
	plan.start = _start_room(layout, seed_value, on_night)
	var rng := HouseLayout.stream(seed_value, "keys/%d" % on_night)
	var reachable := layout.room_distances(plan.start, plan.size)
	var free: Array[Vector3i] = []
	for room in layout.open_rooms(plan.size):
		if room != plan.start and room != layout.exit_room and reachable.has(room) and not layout.key_spots(room).is_empty():
			free.append(room)
	var taken: Array[Vector3i] = [plan.start]
	var count := key_count(on_night)
	for i in count:
		# One key on every floor first, so the night always goes up and down.
		var wanted_floor := i if count >= HouseLayout.FLOORS and i < HouseLayout.FLOORS else -1
		var options := free.filter(func(room: Vector3i) -> bool: return wanted_floor < 0 or room.z == wanted_floor)
		if options.is_empty():
			options = free
		var best: Vector3i = options[0]
		var best_gap := -1
		for attempt in 4:
			var room: Vector3i = options[rng.randi_range(0, options.size() - 1)]
			var distances := layout.room_distances(room, plan.size)
			var gap := 99
			for other in taken:
				gap = mini(gap, distances.get(other, 99))
			if gap > best_gap:
				best_gap = gap
				best = room
		free.erase(best)
		taken.append(best)
		var spots := layout.key_spots(best)
		var spot := spots[rng.randi_range(0, spots.size() - 1)]
		spot["room"] = best
		plan.keys.append(spot)
	return plan


## Starts are on floor 1, away from gaps and ladders, and differ from the night before.
static func _start_room(layout: HouseLayout, seed_value: int, on_night: int) -> Vector3i:
	var previous := Vector3i(-1, -1, -1)
	# Each start must differ from the one before it, so work forward from the first.
	for night_number in range(1, on_night + 1):
		var size := WaterHall.SIZE if layout.kind == HouseLayout.WATERPARK else HouseLayout.size_for(night_number)
		var distances := layout.room_distances(layout.exit_room, size)
		var options: Array[Vector3i] = []
		for room in layout.open_rooms(size):
			if room.z != 0 or room == previous or layout.gaps.has(room) or layout.link_rooms.has(room) or layout.towers.has(room) or layout.pools.has(room):
				continue
			if distances.get(room, -1) >= MIN_START_DISTANCE:
				options.append(room)
		if options.is_empty():
			options.append(Vector3i(0, 0, 0))
		previous = options[HouseLayout.stream(seed_value, "start/%d" % night_number).randi_range(0, options.size() - 1)]
	return previous
