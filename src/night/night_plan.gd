class_name NightPlan
extends RefCounted
## Where tonight starts and where its keys lie. Depends only on the seed and night.

const MIN_START_DISTANCE := 3

var night: int
var size: int
var start: Vector2i
## {pos, access, room}
var keys: Array[Dictionary] = []


static func key_count(on_night: int) -> int:
	return mini(3 + (on_night - 1) / 2, 5)


static func create(layout: HouseLayout, seed_value: int, on_night: int) -> NightPlan:
	var plan := NightPlan.new()
	plan.night = on_night
	plan.size = HouseLayout.size_for_night(on_night)
	plan.start = _start_room(layout, seed_value, on_night)
	var rng := HouseLayout.stream(seed_value, "keys/%d" % on_night)
	var free := layout.open_rooms(plan.size)
	free.erase(plan.start)
	free.erase(layout.exit_room)
	var taken: Array[Vector2i] = [plan.start]
	for i in key_count(on_night):
		var best := free[0]
		var best_gap := -1
		for attempt in 4:
			var room := free[rng.randi_range(0, free.size() - 1)]
			var distances := layout.room_distances(room, plan.size)
			var gap := 99
			for other in taken:
				gap = mini(gap, distances[other])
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


static func _start_room(layout: HouseLayout, seed_value: int, on_night: int) -> Vector2i:
	var previous := Vector2i(-1, -1)
	# Each start must differ from the one before it, so work forward from the first.
	for night_number in range(1, on_night + 1):
		var distances := layout.room_distances(layout.exit_room, HouseLayout.size_for_night(night_number))
		var options: Array[Vector2i] = []
		for room in layout.open_rooms(HouseLayout.size_for_night(night_number)):
			# Raised rooms are reached by climbing, so the player never starts on one.
			if distances[room] >= MIN_START_DISTANCE and room != previous and HouseLayout.room_floor(room, layout) == 0.0:
				options.append(room)
		previous = options[HouseLayout.stream(seed_value, "start/%d" % night_number).randi_range(0, options.size() - 1)]
	return previous
