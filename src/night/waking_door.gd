class_name WakingDoor
extends Node3D
## The way out. Locked until every key is found.

var open := false
var _hinge := Node3D.new()
var _light := OmniLight3D.new()
var _beyond: MeshInstance3D
var _bulbs: Array[MeshInstance3D] = []


func _ready() -> void:
	var frame := MeshBatch.new()
	var wood := Color(0.84, 0.80, 0.72)
	for side: float in [-0.72, 0.72]:
		frame.box(Vector3(side, 1.25, 0.1), Vector3(0.16, 2.5, 0.2), wood)
	frame.box(Vector3(0, 2.52, 0.1), Vector3(1.7, 0.18, 0.24), wood)
	_show(frame, self)
	var glow := MeshBatch.new()
	glow.box(Vector3(0, 1.2, 0.02), Vector3(1.3, 2.4, 0.02), Color(1.0, 0.93, 0.78), MeshBatch.Pattern.PLAIN, 3.5)
	_beyond = _show(glow, self)
	_beyond.visible = false
	_hinge.position = Vector3(-0.64, 0, 0.1)
	add_child(_hinge)
	var leaf := MeshBatch.new()
	var paint := Color(0.70, 0.27, 0.24)
	leaf.box(Vector3(0.64, 1.2, 0), Vector3(1.28, 2.4, 0.07), paint, MeshBatch.Pattern.WOOD)
	for level: float in [0.55, 1.25, 1.95]:
		for side: float in [0.34, 0.94]:
			leaf.box(Vector3(side, level, 0.04), Vector3(0.44, 0.54, 0.02), paint.darkened(0.2))
	leaf.ball(Vector3(1.14, 1.08, 0.09), Vector3.ONE * 0.1, FurnitureModels.BRASS, MeshBatch.Pattern.METAL, 0.0)
	_show(leaf, _hinge)
	_light.position = Vector3(0, 1.6, 1.0)
	_light.light_color = Color(1.0, 0.86, 0.6)
	_light.light_energy = 0.5
	_light.omni_range = 4.0
	add_child(_light)


## One bulb over the door for each key, lit as it is found.
func show_keys(found: int, total: int) -> void:
	for bulb in _bulbs:
		bulb.queue_free()
	_bulbs.clear()
	for i in total:
		var lamp := MeshBatch.new()
		var lit := i < found
		lamp.cylinder(Vector3(0, -0.07, 0), 0.06, 0.05, FurnitureModels.IRON, MeshBatch.Pattern.METAL)
		lamp.ball(Vector3.ZERO, Vector3.ONE * (0.15 if lit else 0.11), Color(0.45, 1.0, 0.5) if lit else Color(0.4, 0.07, 0.05), MeshBatch.Pattern.PLAIN, 3.0 if lit else 0.15)
		var bulb := _show(lamp, self)
		bulb.position = Vector3((i - (total - 1) / 2.0) * 0.28, 2.78, 0.12)
		_bulbs.append(bulb)


func unlock() -> void:
	open = true
	_beyond.visible = true
	_light.light_energy = 4.0
	_light.omni_range = 9.0
	Sound.loop_on(self, &"alarm", 2.0, 60.0)
	create_tween().tween_property(_hinge, "rotation:y", -1.75, 1.2).set_trans(Tween.TRANS_CUBIC)


func _show(batch: MeshBatch, parent: Node3D) -> MeshInstance3D:
	var mesh := batch.commit()
	mesh.layers = HouseBuilder.ALL_LAYERS
	parent.add_child(mesh)
	return mesh
