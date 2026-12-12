class_name Ladder
extends Area3D
## A padded ladder or a climbing net up to the floor above, through a hatch.

var link: Dictionary
var bottom: Vector3
var top: Vector3
## Where you step off at the top, and where you stand at the bottom.
var exit_top: Vector3
var exit_bottom: Vector3
var inward := Vector3.ZERO
var is_net := false


func setup(new_link: Dictionary) -> void:
	link = new_link
	is_net = link.kind == HouseLayout.NET
	var origin := HouseLayout.room_origin(link.room)
	var along := HouseLayout.ROOM / 2.0
	bottom = origin + HouseLayout.wall_point(link.wall, along, 0.55)
	top = bottom + Vector3(0, HouseLayout.HEIGHT, 0)
	inward = HouseLayout.facing(HouseLayout.wall_yaw(link.wall))
	var ends := HouseLayout.link_ends(link)
	exit_bottom = ends[0]
	exit_top = ends[1]
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	var width := 1.8 if is_net else 0.8
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, HouseLayout.HEIGHT + 1.2, 0.9)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = Vector3(0, (HouseLayout.HEIGHT + 1.2) / 2.0, 0.1)
	add_child(collider)
	position = bottom
	rotation.y = HouseLayout.wall_yaw(link.wall)


func _ready() -> void:
	var batch := MeshBatch.new()
	var rail := Color(0.86, 0.22, 0.14)
	var rung := Color(0.96, 0.78, 0.18)
	var h := HouseLayout.HEIGHT + 1.0
	if is_net:
		for x: float in [-0.9, 0.9]:
			batch.cylinder(Vector3(x, h / 2.0, -0.32), 0.05, h, Color(0.2, 0.32, 0.72))
		var rope := Color(0.82, 0.78, 0.66)
		for i in 15:
			var y := 0.2 + i * 0.32
			batch.add(&"cylinder", Transform3D(Basis(Vector3.BACK, PI / 2) * Basis.from_scale(Vector3(0.025, 1.8, 0.025)), Vector3(0, y, -0.3)), rope)
		for i in 7:
			var x := -0.9 + i * 0.3
			batch.cylinder(Vector3(x, h / 2.0, -0.3), 0.022, h, rope)
	else:
		for x: float in [-0.28, 0.28]:
			batch.cushion(Vector3(x, h / 2.0, -0.3), Vector3(0.09, h, 0.09), 0.03, rail)
		for i in int(h / 0.32):
			batch.add(&"cylinder", Transform3D(Basis(Vector3.BACK, PI / 2) * Basis.from_scale(Vector3(0.035, 0.56, 0.035)), Vector3(0, 0.25 + i * 0.32, -0.3)), rung)
	var mesh := batch.commit()
	mesh.layers = HouseBuilder.ALL_LAYERS
	add_child(mesh)


## Height along the ladder of a body standing at `pos`: 0 at the bottom, 1 at the top.
func progress(pos: Vector3) -> float:
	return clampf((pos.y - bottom.y) / HouseLayout.HEIGHT, 0.0, 1.0)


## Where a climber's feet sit at a height on the ladder.
func hold_point(y: float) -> Vector3:
	return Vector3(bottom.x, y, bottom.z) + inward * 0.2
