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
	return Vector3(rng.randf_range(0.0, 48.0), 0.0, rng.randf_range(0.0, 48.0))


## A walk with plausible speeds, turns, pauses, lantern use and hiding.
static func track(rng: RandomNumberGenerator, size: float) -> EchoTrack:
	var made := EchoTrack.new()
	made.night = rng.randi_range(1, 14)
	var pos := point(rng)
	var yaw := rng.randf_range(-PI, PI)
	var state := 0
	for i in int(2 + size * size * 7000):
		if rng.randf() < 0.02:
			state = rng.randi_range(0, 15)
		if rng.randf() < 0.9 and not state & EchoTrack.HIDDEN:
			yaw = wrapf(yaw + rng.randf_range(-0.4, 0.4), -PI, PI)
			pos += Vector3(sin(yaw), 0.0, cos(yaw)) * rng.randf_range(0.0, 0.52)
		made.record(0.1, pos, yaw, state, rng.randi_range(0, 143) if state & EchoTrack.HIDDEN else -1)
	return made


static func moment(rng: RandomNumberGenerator, _size: float) -> Perception.Moment:
	var m := Perception.Moment.new()
	m.echo_pos = point(rng)
	m.echo_yaw = rng.randf_range(-PI, PI)
	m.player_pos = m.echo_pos + Vector3(rng.randf_range(-14.0, 14.0), 0.0, rng.randf_range(-14.0, 14.0))
	m.echo_lantern = rng.randf() < 0.5
	m.player_lantern = rng.randf() < 0.5
	m.player_crouching = rng.randf() < 0.5
	m.clear_line = rng.randf() < 0.8
	m.alarm = rng.randf() < 0.3
	m.noise = [0.0, 1.5, 2.5, 8.0][rng.randi_range(0, 3)]
	return m


## A run part-way through, reached only by legal actions.
static func run(rng: RandomNumberGenerator, size: float) -> RunState:
	var made := RunState.begin(rng.randi(), rng.randf() < 0.3)
	for i in int(size * 12):
		if rng.randf() < 0.2 and made.lucidity > 1:
			made.lose_lucidity(rng.randf_range(1.0, 300.0))
		made.complete_night(track(rng, rng.randf() * 0.2), rng.randf_range(0.0, 20.0), rng.randf_range(0.0, 60.0), rng.randf_range(30.0, 400.0))
		for id in made.offers():
			if rng.randf() < 0.7:
				made.buy(id)
	made.hints[&"move"] = true
	return made
