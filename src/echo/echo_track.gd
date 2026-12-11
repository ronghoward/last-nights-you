class_name EchoTrack
extends RefCounted
## One night of the player's life, ready to be lived again by someone else.

const RUN := 1
const CROUCH := 2
const LANTERN := 4
const HIDDEN := 8

const INTERVAL := 0.1
const MAX_SAMPLES := 3000
const IDLE_LIMIT := 4.0
const HIDDEN_LIMIT := 10.0

var night := 1
var interval := INTERVAL
var points := PackedVector2Array()
var heights := PackedFloat32Array()
var yaws := PackedFloat32Array()
var flags := PackedByteArray()
var hideouts := PackedInt32Array()

var _clock := 0.0
var _idle := 0.0


## Records one sample. `pos` carries the floor height the player walked at
## (y), which the echo follows so it can live on a deck too.
func record(delta: float, pos: Vector3, yaw: float, state: int, hideout := -1) -> void:
	_clock += delta
	if not points.is_empty() and _clock < interval - 0.0001:
		return
	var step := _clock
	_clock = 0.0
	var point := Vector2(pos.x, pos.z)
	if not points.is_empty():
		var still := points[-1].distance_to(point) < 0.02 and flags[-1] == state
		_idle = _idle + step if still else 0.0
		if _idle > (HIDDEN_LIMIT if state & HIDDEN else IDLE_LIMIT):
			return
	points.append(point)
	heights.append(pos.y)
	yaws.append(yaw)
	flags.append(state)
	hideouts.append(hideout)
	if points.size() > MAX_SAMPLES:
		_halve()


func duration() -> float:
	return maxf(0.0, (points.size() - 1) * interval)


func is_playable() -> bool:
	return points.size() >= 2


## Forwards to the end, then backwards, for ever.
func ping_pong(time: float) -> float:
	return pingpong(time, duration()) if duration() > 0.0 else 0.0


func sample(time: float) -> Dictionary:
	var place := clampf(time / interval, 0.0, points.size() - 1.0)
	var i := floori(place)
	var j := mini(i + 1, points.size() - 1)
	var blend := place - i
	var point := points[i].lerp(points[j], blend)
	var height := lerpf(heights[i], heights[j], blend)
	return {
		"pos": Vector3(point.x, height, point.y),
		"yaw": lerp_angle(yaws[i], yaws[j], blend),
		"flags": flags[i],
		"hideout": hideouts[i],
	}


func farthest_time_from(pos: Vector3) -> float:
	var target := Vector2(pos.x, pos.z)
	var best := 0
	for i in points.size():
		if points[i].distance_squared_to(target) > points[best].distance_squared_to(target):
			best = i
	return best * interval


func _halve() -> void:
	var kept := 0
	for i in range(0, points.size(), 2):
		points[kept] = points[i]
		heights[kept] = heights[i]
		yaws[kept] = yaws[i]
		flags[kept] = flags[i]
		hideouts[kept] = hideouts[i]
		kept += 1
	points.resize(kept)
	heights.resize(kept)
	yaws.resize(kept)
	flags.resize(kept)
	hideouts.resize(kept)
	interval *= 2.0
