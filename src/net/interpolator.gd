class_name Interpolator
extends RefCounted
## Smooths a stream of states (the partner's or the monster's) so they render a
## beat behind and stay smooth through latency and packet loss (N2, S50). Pure.

const BUFFER := 0.12  # seconds of states held; rendered this far behind the newest

var _states: Array[Dictionary] = []  # each {"time": float, "state": Dictionary}


## Add a sampled state taken at `time` (seconds since the session started).
func push(state: Dictionary, time: float) -> void:
	_states.append({"time": time, "state": state})
	# Drop states well outside the window so the buffer cannot grow without bound.
	var cutoff := time - BUFFER * 4.0
	while _states.size() > 2 and _states[0].time < cutoff:
		_states.pop_front()


## The state to render at `render_time` (usually `now - BUFFER`), linearly
## interpolated between the two buffered states that bracket it.
func sample(render_time: float) -> Dictionary:
	if _states.is_empty():
		return {}
	if _states.size() == 1:
		return _states.back().state
	var a := 0
	for i in _states.size():
		if (_states[i].time as float) <= render_time:
			a = i
		else:
			break
	if a == _states.size() - 1:
		return _states[a].state
	var b := a + 1
	var ta: float = _states[a].time
	var tb: float = _states[b].time
	var t := 0.0 if tb <= ta else clampf((render_time - ta) / (tb - ta), 0.0, 1.0)
	return _lerp(_states[a].state, _states[b].state, t)


func _lerp(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var pa: Vector3 = a.get("pos", Vector3.ZERO)
	var pb: Vector3 = b.get("pos", Vector3.ZERO)
	return {
		"pos": pa.lerp(pb, t),
		"yaw": lerpf(a.get("yaw", 0.0), b.get("yaw", 0.0), t),
		"pitch": lerpf(a.get("pitch", 0.0), b.get("pitch", 0.0), t),
		"battery": lerpf(a.get("battery", 1.0), b.get("battery", 1.0), t),
		# Animation is discrete: whichever state the render time is closer to.
		"anim": b.get("anim", 0) if t >= 0.5 else a.get("anim", 0),
	}


func has_states() -> bool:
	return not _states.is_empty()


## Drop every buffered state. Used when a stale stream on a different clock leaks
## in (the lobby's last PLAYER_STATE arriving after the night began): the body
## re-converges on the fresh stream instead of rendering the stale states.
func clear() -> void:
	_states.clear()