class_name MoveCheck
extends RefCounted
## Validates a guest PLAYER_STATE against what the world allows (N5). The host runs
## this on every guest state; a false result means "ignore it and snap the guest back
## with an EVENT". Pure: it tracks the last accepted state but touches no nodes.

const MAX_SPEED := 9.0  # m/s: run (5.2) plus room for a jump, mantle or fall burst
const MAX_HEIGHT_CHANGE := 1.5  # m per step at ~30 Hz: climb, jump and drop, with margin

var _last_pos := Vector3.INF
var _last_time := -1.0


## True when the state at `time` is a legal move from the last accepted one.
## `nav` (NavGraph) is optional: without it the wall check is skipped. `wall_ok`
## is an optional Callable(Vector3) -> bool replacing the grid check: it returns
## true when the spot is a space a player can legitimately be in. Night passes
## one that also allows the spaces the route grid blocks (vents, ladders, ramps,
## gaps, hideouts, furniture tops).
func check(state: Dictionary, time: float, nav: NavGraph = null, wall_ok: Callable = Callable()) -> bool:
	var pos: Vector3 = state.get("pos", Vector3.ZERO)
	if _last_time < 0.0:
		_last_pos = pos
		_last_time = time
		return _open(pos, nav, wall_ok)
	var dt := time - _last_time
	if dt <= 0.0:
		return false
	if _last_pos.distance_to(pos) / dt > MAX_SPEED:
		return false
	if absf(pos.y - _last_pos.y) > MAX_HEIGHT_CHANGE:
		return false
	if not _open(pos, nav, wall_ok):
		return false
	_last_pos = pos
	_last_time = time
	return true


## Start over (after a snap back or a new night).
func reset() -> void:
	_last_pos = Vector3.INF
	_last_time = -1.0


func _open(pos: Vector3, nav: NavGraph, wall_ok: Callable) -> bool:
	if wall_ok.is_valid():
		# True means "this spot is OK to be in" - the same polarity as Night's
		# _wall_ok, which is true for every space a player can legitimately occupy.
		return bool(wall_ok.call(pos))
	if nav == null:
		return true
	return nav.is_free(pos)