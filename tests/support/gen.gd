class_name Gen
extends RefCounted
## Shared generators for domain values. Edge cases come first.


static func house_seed(rng: RandomNumberGenerator, size: float) -> int:
	if size == 0.0:
		return 0
	return rng.randi() if size < 0.9 else -rng.randi()


static func night(rng: RandomNumberGenerator) -> int:
	return rng.randi_range(1, 12)


static func point(rng: RandomNumberGenerator) -> Vector3:
	return Vector3(rng.randf_range(0.0, 96.0), HouseLayout.floor_y(rng.randi_range(0, HouseLayout.FLOORS - 1)), rng.randf_range(0.0, 96.0))


## A run part-way through, reached only by legal actions.
static func run(rng: RandomNumberGenerator, size: float) -> RunState:
	var made := RunState.begin(rng.randi(), rng.randf() < 0.3)
	for i in int(size * 12):
		if rng.randf() < 0.2 and made.lucidity > 1:
			made.lose_lucidity(rng.randf_range(1.0, 300.0))
		var stats := NightStats.new()
		stats.escaped = rng.randf() < 0.8
		stats.keys = rng.randi_range(0, 5)
		stats.deaths = rng.randi_range(0, 3)
		stats.catches = rng.randi_range(0, 2)
		stats.unseen_near = rng.randf_range(0.0, 400.0)
		stats.time = rng.randf_range(30.0, 400.0)
		made.complete_night(stats)
		for id in made.offers():
			if rng.randf() < 0.7:
				made.buy(id)
	made.hints[&"move"] = true
	return made
