class_name Hideout
extends Node3D
## A soft-play cube with a round hole to climb into, unless you are already in there.

const HOLE := 0.5
const HOLE_HEIGHT := 1.12

var id := -1
var room: Vector2i
var access: Vector3
var occupant: Echo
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
	_fingers = PaleBody.gripping_fingers(HOLE)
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
	_breath.volume_db = 3.0 if occupant else -60.0
	_fingers.visible = occupant != null
	if occupant:
		_fingers.position.y = HOLE_HEIGHT + sin(_time * 2.1) * 0.008
