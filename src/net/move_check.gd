class_name MoveCheck
extends RefCounted
## Validates a guest PLAYER_STATE against what the world allows (N5). The host runs
## this on every guest state; a false result means "ignore it and snap the guest back
## with an EVENT". Pure: it tracks the last accepted state but touches no nodes.

const MAX_SPEED := 9.0  # m/s: run (5.2) plus room for a jump, mantle or fall burst
## m/s down a waterpark slide (CR14 C1): its top speed plus the splash out.
const MAX_SLIDE_SPEED := 14.0
const MAX_HEIGHT_CHANGE := 1.5  # m per step at ~30 Hz: climb, jump and drop, with margin
## m/s a body can drop (I2): falls are not impossible moves, however far apart the
## two states are.
const MAX_FALL_SPEED := 46.0

## ACCEPT: a legal move (now the baseline). DROP: out of order or repeated, so
## ignore it quietly (I1). REJECT: an impossible move.
enum Verdict { ACCEPT, DROP, REJECT }

var _last_pos := Vector3.INF
var _last_time := -1.0


## True when the state at `time` is a legal move from the last accepted one.
func check(state: Dictionary, time: float, nav: NavGraph = null, wall_ok: Callable = Callable()) -> bool:
	return judge(state, time, nav, wall_ok) == Verdict.ACCEPT


## The verdict on the state at `time`. `nav` (NavGraph) is optional: without it
## the wall check is skipped. `wall_ok` is an optional Callable(Vector3) -> bool
## replacing the grid check: it returns true when the spot is a space a player
## can legitimately be in. Night passes one that also allows the spaces the
## route grid blocks (vents, ladders, ramps, gaps, hideouts, furniture tops).
func judge(state: Dictionary, time: float, nav: NavGraph = null, wall_ok: Callable = Callable()) -> Verdict:
	var pos: Vector3 = state.get("pos", Vector3.ZERO)
	if _last_time < 0.0:
		if not _open(pos, nav, wall_ok):
			return Verdict.REJECT
		_last_pos = pos
		_last_time = time
		return Verdict.ACCEPT
	var dt := time - _last_time
	if dt <= 0.0:
		return Verdict.DROP  # I1: unreliable packets arrive late or twice
	var flat := Vector2(pos.x - _last_pos.x, pos.z - _last_pos.z).length()
	var riding := (int(state.get("flags", 0)) & Player.SLIDE_FLAG) != 0
	if flat / dt > (MAX_SLIDE_SPEED if riding else MAX_SPEED):
		return Verdict.REJECT
	var rise := pos.y - _last_pos.y
	if rise > MAX_HEIGHT_CHANGE:
		return Verdict.REJECT
	if -rise > maxf(MAX_HEIGHT_CHANGE, MAX_FALL_SPEED * dt):
		return Verdict.REJECT  # I2: a drop faster than falling
	if not _open(pos, nav, wall_ok):
		return Verdict.REJECT
	_last_pos = pos
	_last_time = time
	return Verdict.ACCEPT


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