class_name LostKey
extends Node3D
## A brass key, half buried in the balls. Find them all to unlock the Waking Door.

const DIG_TIME := 0.8

var found := false
var progress := 0.0
var room: Vector3i
var _model: Node3D
var _light := OmniLight3D.new()
var _jingle: AudioStreamPlayer3D
var _time := 0.0


func setup(spot: Dictionary) -> void:
	position = spot.pos
	room = spot.room


func _ready() -> void:
	var metal := MeshBatch.Pattern.METAL
	var brass := FurnitureModels.BRASS
	var batch := MeshBatch.new()
	batch.add(&"ring", Transform3D(Basis(Vector3.RIGHT, PI / 2) * Basis.from_scale(Vector3(0.26, 0.26, 0.26)), Vector3(0, 0.24, 0)), brass, metal, 0.25)
	batch.add(&"ring", Transform3D(Basis(Vector3.RIGHT, PI / 2) * Basis.from_scale(Vector3(0.09, 0.2, 0.09)), Vector3(0, 0.09, 0)), brass, metal, 0.25)
	batch.cylinder(Vector3(0, -0.1, 0), 0.021, 0.42, brass, metal, 0.25)
	batch.box(Vector3(0.06, -0.26, 0), Vector3(0.1, 0.035, 0.026), brass, metal, 0.25)
	batch.box(Vector3(0.05, -0.2, 0), Vector3(0.075, 0.03, 0.026), brass, metal, 0.25)
	# A cloakroom tag, so it reads as a key from across the room.
	batch.cushion(Vector3(0, 0.46, 0), Vector3(0.13, 0.2, 0.02), 0.009, Color(0.82, 0.10, 0.08), MeshBatch.Pattern.PLAIN, 0.3)
	batch.add(&"ring", Transform3D(Basis(Vector3.BACK, PI / 2) * Basis.from_scale(Vector3(0.06, 0.06, 0.06)), Vector3(0, 0.36, 0)), FurnitureModels.IRON, metal)
	_model = batch.commit()
	_model.layers = HouseBuilder.ALL_LAYERS
	add_child(_model)
	_light.light_color = Color(1.0, 0.80, 0.42)
	_light.light_energy = 1.3
	_light.omni_range = 3.2
	_light.position.y = 0.7
	add_child(_light)
	_jingle = Sound.loop_on(self, &"jingle", 0.0, 18.0)


## Returns true on the moment it comes free.
func dig(delta: float, speed: float) -> bool:
	progress += delta * speed / DIG_TIME
	if progress < 1.0 or found:
		return false
	mark_found()
	return true


## Mark the key found and play its leaving. The digger's machine already did
## this; the other side sees it go the same way (A4, co-op).
func mark_found() -> void:
	if found:
		return
	found = true
	_jingle.stop()
	Sound.play(&"chime", -2.0)
	var tween := create_tween().set_parallel()
	tween.tween_property(_model, "position:y", 1.0, 0.5).set_trans(Tween.TRANS_BACK)
	tween.tween_property(_model, "scale", Vector3.ONE * 0.01, 0.5).set_delay(0.25)
	tween.tween_property(_light, "light_energy", 0.0, 0.8)
	tween.chain().tween_callback(hide)


func _process(delta: float) -> void:
	_time += delta
	_model.rotation = Vector3(0.22 + sin(_time * 1.3) * 0.05, _time * 0.5, sin(_time * 14.0) * 0.12 * progress + 0.1)
	if not found:
		_model.position.y = sin(_time * 1.6) * 0.015 + progress * 0.15
		_light.light_energy = 1.3 + sin(_time * 2.4) * 0.35
