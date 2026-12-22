extends Node
## Plays synthesised sound. Streams are made once, on a worker thread, at start-up.

const VOICES := 10

## 0 to 1. Fades the heartbeat in.
var danger := 0.0
## 0 to 1. Muffles everything, as from inside a hiding place.
var muffle := 0.0

const STEPS: Array[StringName] = [&"step", &"step_1", &"step_2", &"step_3"]
var _muffler: AudioEffectLowPassFilter
var _muffled := 0.0

var _streams: Dictionary[StringName, AudioStreamWAV] = {}
var _task := -1
var _voices: Array[AudioStreamPlayer] = []
var _playing: Dictionary[StringName, AudioStreamPlayer] = {}
var _music := AudioStreamPlayer.new()
var _dread := AudioStreamPlayer.new()
var _mood := &""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_task = WorkerThreadPool.add_task(func() -> void: _streams = Synth.all())
	for i in VOICES:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)
	add_child(_music)
	add_child(_dread)
	_dread.volume_db = -80.0
	_make_space_bus()
	set_volume(Store.settings.volume)


## A reverb on the master bus: the house keeps whatever you play in it.
func _make_space_bus() -> void:
	if AudioServer.get_bus_effect_count(0) > 0:
		return
	# A big hard room full of soft things: a long tail with the top damped out.
	var reverb := AudioEffectReverb.new()
	reverb.predelay_msec = 28.0
	reverb.predelay_feedback = 0.3
	reverb.dry = 0.75
	reverb.wet = 0.5
	reverb.room_size = 0.66
	reverb.damping = 0.55
	reverb.spread = 0.8
	reverb.hipass = 0.08
	AudioServer.add_bus_effect(0, reverb)
	_muffler = AudioEffectLowPassFilter.new()
	_muffler.cutoff_hz = 20000.0
	_muffler.resonance = 0.6
	AudioServer.add_bus_effect(0, _muffler)


## The finished stream for an id, waiting for synthesis if need be.
func stream(id: StringName) -> AudioStreamWAV:
	_finish_synthesis()
	return _streams[id]


func set_volume(level: float) -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(level, 0.0001)))


func set_mood(mood: StringName) -> void:
	_mood = mood
	danger = 0.0
	muffle = 0.0
	_finish_synthesis()
	# Silence (CR17): the music stops dead, as when the wall comes down.
	if mood == &"silence":
		_music.stop()
		_dread.stop()
		return
	_music.stream = _streams[&"title" if mood == &"title" else (&"boss" if mood == &"boss" else &"drone")]
	_music.volume_db = -9.0 if mood == &"title" else (-5.0 if mood == &"boss" else -13.0)
	_music.pitch_scale = 1.12 if mood == &"alarm" else 1.0
	_music.play()
	if mood == &"title":
		_dread.stop()
	elif not _dread.playing:
		_dread.stream = _streams[&"dread"]
		_dread.play()


func play(id: StringName, volume_db := 0.0, pitch := 1.0) -> void:
	_finish_synthesis()
	var voice := _voices[0]
	for candidate in _voices:
		if not candidate.playing:
			voice = candidate
			break
	voice.stream = _streams[_variant(id)]
	voice.volume_db = volume_db
	voice.pitch_scale = pitch
	voice.play()
	_playing[id] = voice


func is_playing(id: StringName) -> bool:
	return _playing.has(id) and _playing[id].playing and _playing[id].stream == _streams[id]


## Placed under the current night so it stops with it.
## `muffled`: a wall or furniture stands between it and you.
func play_at(id: StringName, at: Vector3, volume_db := 0.0, muffled := false) -> void:
	var parent := get_tree().get_first_node_in_group(&"sound_space")
	if parent == null:
		return
	var voice := _spatial(_variant(id), volume_db - (5.0 if muffled else 0.0), 22.0)
	if muffled:
		voice.attenuation_filter_cutoff_hz = 900.0
	voice.pitch_scale = randf_range(0.94, 1.06)
	parent.add_child(voice)
	voice.global_position = at + Vector3(0, 1, 0)
	voice.finished.connect(voice.queue_free)
	voice.play()


func loop_on(parent: Node3D, id: StringName, volume_db: float, reach: float) -> AudioStreamPlayer3D:
	var voice := _spatial(id, volume_db, reach)
	voice.autoplay = true
	parent.add_child(voice)
	return voice


func _spatial(id: StringName, volume_db: float, reach: float) -> AudioStreamPlayer3D:
	_finish_synthesis()
	var voice := AudioStreamPlayer3D.new()
	voice.stream = _streams[id]
	voice.volume_db = volume_db
	voice.max_distance = reach
	voice.unit_size = 3.5
	# Air takes the top off distant sounds.
	voice.attenuation_filter_cutoff_hz = 6500.0
	voice.attenuation_filter_db = -18.0
	return voice


## Some sounds have several takes; pick one.
func _variant(id: StringName) -> StringName:
	return STEPS[randi() % STEPS.size()] if id == &"step" else id


func _process(delta: float) -> void:
	var target := linear_to_db(clampf(danger, 0.0001, 1.0)) - 1.0 if _mood not in [&"title", &"silence"] else -80.0
	_dread.volume_db = move_toward(_dread.volume_db, maxf(target, -80.0), delta * 60.0)
	_dread.pitch_scale = lerpf(0.85, 1.6, clampf(danger, 0.0, 1.0))
	_muffled = move_toward(_muffled, clampf(muffle, 0.0, 1.0), delta * 3.0)
	if _muffler:
		_muffler.cutoff_hz = lerpf(20000.0, 650.0, pow(_muffled, 0.5))


func _finish_synthesis() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _exit_tree() -> void:
	_finish_synthesis()
