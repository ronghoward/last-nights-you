class_name MetaWatcher
extends Node
## Notices the game being a game (monster rules MW1-MW5): pauses, looking away,
## play time and settings. It reads nothing outside the game: only Godot's own
## pause and focus events, its play-time clock, and the settings.

const PAUSE_LONG := 3.0
const AWAY_LONG := 2.0
const PER_NIGHT := 2
const APART := 240.0

## Line ids waiting to be said: meta_pause, meta_focus, meta_time_20, ...
var pending: Array[StringName] = []
var play_time := 0.0
var _paused_at := -1.0
var _away_at := -1.0
var _said_tonight := 0
var _last_said := -INF
var _clock := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	_clock += delta
	var paused := get_tree().paused
	if paused and _paused_at < 0.0:
		_paused_at = _clock
	elif not paused and _paused_at >= 0.0:
		if _clock - _paused_at > PAUSE_LONG:
			_queue(&"meta_pause")
		_paused_at = -1.0
	if not paused:
		var before := play_time
		play_time += delta
		for minutes: int in [20, 45]:
			if before < minutes * 60.0 and play_time >= minutes * 60.0:
				_queue(StringName("meta_time_%d" % minutes))


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_away_at = _clock
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN and _away_at >= 0.0:
		if _clock - _away_at > AWAY_LONG:
			_queue(&"meta_focus")
		_away_at = -1.0


## Settings changed (from the settings screen).
func settings_changed(gentle_turned_on: bool) -> void:
	_queue(&"meta_gentle" if gentle_turned_on else &"meta_settings")


## The last session ended in the middle of a night.
func quit_last_time() -> void:
	_queue(&"meta_quit")


func night_started() -> void:
	_said_tonight = 0


## A notice to say now, or &"" (at most 2 a night, 4 minutes apart).
func take(now: float) -> StringName:
	if pending.is_empty() or _said_tonight >= PER_NIGHT or now - _last_said < APART:
		return &""
	_said_tonight += 1
	_last_said = now
	return pending.pop_front()


func _queue(id: StringName) -> void:
	if not id in pending:
		pending.append(id)
