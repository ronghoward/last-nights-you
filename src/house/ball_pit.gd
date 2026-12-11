class_name BallPit
extends Node3D
## An endless sea of balls: real ones around the player, a matching surface beyond.

const SPACING := 0.15
const ROW := 0.12990381
const WADERS := 12
const TRAIL := 5
const SEA_SIZE := 260.0

var reach := 9.0
var _balls := Node3D.new()
var _ball_material := ShaderMaterial.new()
var _trail: Array[Vector4] = []
var _since := 0.0


func build(layout: HouseLayout, detailed: bool) -> void:
	reach = 9.0 if detailed else 5.5
	var palette := _palette(layout)
	_ball_material.shader = preload("res://src/house/balls.gdshader")
	_ball_material.set_shader_parameter(&"palette", palette)
	_ball_material.set_shader_parameter(&"reach", reach)
	add_child(_balls)
	# Smooth balls close up, simpler ones where nobody can tell.
	var close := 3.2 if detailed else 2.2
	_balls.add_child(_ring(0.0, close, 16, 8))
	_balls.add_child(_ring(close, reach, 8, 4))

	var sea_material := ShaderMaterial.new()
	sea_material.shader = preload("res://src/house/ball_sea.gdshader")
	sea_material.set_shader_parameter(&"palette", palette)
	var plane := PlaneMesh.new()
	plane.size = Vector2(SEA_SIZE, SEA_SIZE)
	plane.material = sea_material
	var sea := MeshInstance3D.new()
	sea.mesh = plane
	sea.position = Vector3(24.0, HouseLayout.BALLS - 0.14, 24.0)
	sea.layers = HouseBuilder.ALL_LAYERS
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)
	follow(Vector3.ZERO, [], 0.0)


func _ring(from: float, to: float, around: int, rings: int) -> MultiMeshInstance3D:
	var ball := SphereMesh.new()
	ball.radius = 0.082
	ball.height = 0.164
	ball.radial_segments = around
	ball.rings = rings
	ball.material = _ball_material
	var spots := PackedVector3Array()
	var rows := int(to / ROW) + 1
	for row in range(-rows, rows + 1):
		for column in range(-int(to / SPACING) - 1, int(to / SPACING) + 2):
			var at := Vector3((column + 0.5 * posmod(row, 2)) * SPACING, 0.0, row * ROW)
			if at.length() >= from and at.length() < to:
				spots.append(at)
	var field := MultiMesh.new()
	field.transform_format = MultiMesh.TRANSFORM_3D
	field.mesh = ball
	field.instance_count = spots.size()
	for i in spots.size():
		field.set_instance_transform(i, Transform3D(Basis.IDENTITY, spots[i]))
	field.custom_aabb = AABB(Vector3(-to, -1, -to), Vector3(to * 2, 2, to * 2))
	var node := MultiMeshInstance3D.new()
	node.multimesh = field
	node.layers = HouseBuilder.ALL_LAYERS
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## `others`: anyone else wading nearby.
func follow(centre: Vector3, others: Array[Vector3], delta: float) -> void:
	# Move in whole steps of the lattice, so no ball ever slides.
	_balls.position = Vector3(snappedf(centre.x, SPACING), HouseLayout.BALLS - 0.08, snappedf(centre.z, ROW * 2.0))
	_since += delta
	if _since > 0.16:
		_since = 0.0
		_trail.push_front(Vector4(centre.x, centre.z, 0.85, 0.42))
		if _trail.size() > TRAIL:
			_trail.pop_back()
	for i in _trail.size():
		_trail[i].z = maxf(0.0, _trail[i].z - delta * 1.05)
	var waders := PackedVector4Array()
	waders.resize(WADERS)
	waders[0] = Vector4(centre.x, centre.z, 1.0, 0.5)
	var next := 1
	for mark in _trail:
		waders[next] = mark
		next += 1
	for other in others:
		if next < WADERS:
			waders[next] = Vector4(other.x, other.z, 0.9, 0.42)
			next += 1
	_ball_material.set_shader_parameter(&"waders", waders)
	_ball_material.set_shader_parameter(&"middle", Vector2(_balls.position.x, _balls.position.z))


static func _palette(layout: HouseLayout) -> ImageTexture:
	var image := Image.create_empty(HouseLayout.MAX * 4, HouseLayout.MAX, false, Image.FORMAT_RGB8)
	for room in layout.open_rooms(HouseLayout.MAX):
		var colors: Array = HouseBuilder.LOOKS[layout.themes[room]].balls
		for i in 4:
			image.set_pixel(room.x * 4 + i, room.y, colors[i])
	return ImageTexture.create_from_image(image)
