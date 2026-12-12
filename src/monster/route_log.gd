class_name RouteLog
extends RefCounted
## One night of every player's movements and doings, for HabitMemory (M1).

const EVERY := 0.5

## [player_id, t, pos, flags]
var samples: Array[Array] = []
## {player_id, t, kind, at, detail}
var notes: Array[Dictionary] = []
var _next := {}


## Records a player's position if half a second has passed since the last one.
func sample(player_id: int, t: float, pos: Vector3, flags: int) -> void:
	if t < float(_next.get(player_id, 0.0)):
		return
	_next[player_id] = t + EVERY
	samples.append([player_id, t, pos, flags])


## kind: hid, jumped, mantled, climbed, vent, key, fell, flashlight_on, escaped.
func note(player_id: int, t: float, kind: StringName, at: Vector3, detail: Variant = 0) -> void:
	notes.append({"player_id": player_id, "t": t, "kind": kind, "at": at, "detail": detail})
