class_name Hideout
extends Node3D
## A soft-play cube with a round hole to climb into. Fingers round the hole mean
## something has looked inside it before.

const HOLE := 0.5
const HOLE_HEIGHT := 1.12

var id := -1
var room: Vector3i
var access: Vector3
## Something has checked inside: fingers show round the hole.
var checked := false
## Something is breathing at the hole right now.
var breathing := false
var _cube: MeshInstance3D
var _fingers: Node3D
var _breath: AudioStreamPlayer3D
var _look: Dictionary
var _time := 0.0
var _shake := 0.0


func setup(piece: Dictionary, look: Dictionary) -> void:
	id = piece.id
	position = piece.pos
	rotation.y = piece.yaw
	room = HouseLayout.room_at(piece.pos)
	access = HouseLayout.hideout_access(piece)
	_look = look


func _ready() -> void:
	var s: Vector3 = HouseLayout.PIECES[&"hideout"]
	var frame := MeshBatch.new()
	for x: float in [-1.0, 1.0]:
		frame.cushion(Vector3(x * (s.x / 2 - 0.08), s.y / 2, 0), Vector3(0.16, s.y, s.z), 0.07, _look.tint)
	frame.cushion(Vector3(0, s.y - 0.08, 0), Vector3(s.x, 0.16, s.z), 0.07, _look.tint)
	frame.holed_panel(Vector3(0, HOLE_HEIGHT, s.z / 2 - 0.05), Vector2(s.x - 0.2, 1.5), HOLE, _look.other)
	frame.add(&"ring", Transform3D(Basis(Vector3.RIGHT, PI / 2) * Basis.from_scale(Vector3(1.16, 1.0, 1.16)), Vector3(0, HOLE_HEIGHT, s.z / 2 - 0.04)), _look.tint)
	frame.box(Vector3(0, s.y / 2, -s.z / 2 + 0.04), Vector3(s.x - 0.1, s.y - 0.1, 0.06), Color(0.02, 0.02, 0.02))
	frame.box(Vector3(0, s.y / 2, 0), Vector3(s.x - 0.34, s.y - 0.34, s.z - 0.5), Color(0.012, 0.01, 0.012))
	_cube = frame.commit()
	_cube.layers = HouseBuilder.light_layer(room)
	add_child(_cube)
	_fingers = _gripping_fingers()
	_fingers.position = Vector3(0, HOLE_HEIGHT, s.z / 2 + 0.02)
	_fingers.visible = false
	add_child(_fingers)
	_breath = Sound.loop_on(self, &"breath", -60.0, 8.0)


func rustle() -> void:
	_shake = 1.0
	Sound.play_at(&"rattle", global_position, -2.0)


func _process(delta: float) -> void:
	_time += delta
	_shake = move_toward(_shake, 0.0, delta * 1.8)
	_cube.rotation.z = sin(_time * 22.0) * 0.012 * _shake
	_breath.volume_db = 3.0 if breathing else -60.0
	_fingers.visible = checked
	if checked:
		_fingers.position.y = HOLE_HEIGHT + sin(_time * 2.1) * 0.008 * float(breathing)


## Long grey fingers hooked over the rim of the hole.
static func _gripping_fingers() -> Node3D:
	var batch := MeshBatch.new()
	var skin := Color(0.80, 0.79, 0.76)
	for i in 4:
		var angle := lerpf(-0.9, 0.9, i / 3.0) + PI / 2.0
		var rim := Vector3(cos(angle) * HOLE, sin(angle) * HOLE, 0.0)
		var inward := -rim.normalized()
		batch.add(&"cylinder", Transform3D(Basis(Vector3.BACK, angle - PI / 2.0) * Basis(Vector3.RIGHT, 0.3) * Basis.from_scale(Vector3(0.022, 0.16, 0.022)), rim + inward * 0.04 + Vector3(0, 0, 0.03)), skin)
	var mesh := batch.commit()
	mesh.layers = HouseBuilder.ALL_LAYERS
	var holder := Node3D.new()
	holder.add_child(mesh)
	return holder
