class_name Pad
extends Node3D
## A floor pad you stand on. The Solo pad counts down three seconds with a
## tick, then triggers (rules P1-P3, P6). Unit 4 reuses it for the Co-op pad.

signal triggered
## Stepped off before the countdown finished.
signal cancelled

const COUNT_TIME := 3.0

## Text shown above the pad. Empty means nothing shows.
var label_text := ""
## Whether the pad counts down and triggers (P1). The Co-op pad counts down too
## (C1: standing on it opens the CoopPanel), but in the co-op lobby its
## countdown stands down while the host's both-on-pad countdown runs.
var counts := true
var _occupied := false
var _countdown := 0.0
var _last_tick := -1
var _fired := false
var _mesh: MeshInstance3D
var _label: Label3D


func _ready() -> void:
	var batch := MeshBatch.new()
	batch.cylinder(Vector3(0, 0.02, 0), 0.85, 0.04, Color(0.16, 0.18, 0.34))
	batch.cylinder(Vector3(0, 0.045, 0), 0.72, 0.02, Color(0.98, 0.80, 0.48), MeshBatch.Pattern.PLAIN, 1.2)
	_mesh = batch.commit()
	add_child(_mesh)
	_label = Label3D.new()
	_label.text = label_text
	_label.font_size = 64
	_label.pixel_size = 0.0022
	_label.outline_size = 8
	_label.modulate = Color(0.98, 0.80, 0.48)
	_label.position = Vector3(0, 1.4, 0)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(_label)


## True while someone stands on it (P1).
func occupied() -> bool:
	return _occupied


## Change the text above the pad after it is built (the co-op lobby relabels
## the pads: the Solo pad becomes the way back to solo, the Co-op pad waits).
func set_label(text: String) -> void:
	label_text = text
	if _label:
		_label.text = text


func set_occupied(on: bool) -> void:
	if on == _occupied:
		return
	_occupied = on
	if on:
		_countdown = COUNT_TIME
		_last_tick = -1
		_fired = false
		if counts:
			Sound.play(&"click", -6.0)
	else:
		_countdown = 0.0
		_last_tick = -1
		if counts:
			cancelled.emit()


## Called every frame by the lobby while occupied.
func tick(delta: float) -> void:
	if not _occupied or not counts or _fired:
		return
	_countdown -= delta
	var whole := int(ceil(_countdown))
	if whole != _last_tick and whole > 0:
		_last_tick = whole
		Sound.play(&"click", -4.0)
	if _countdown <= 0.0:
		_countdown = 0.0
		_fired = true
		triggered.emit()