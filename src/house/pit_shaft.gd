class_name PitShaft
extends Node3D
## What lies under floor 1: a dark hall of pillars falling away to balls far below.
## Only seen through the gaps; a fall into it does not end well.

const DEPTH := 44.0

var _winds: Array[AudioStreamPlayer3D] = []


func build(layout: HouseLayout, size: int) -> void:
	var span := size * HouseLayout.ROOM
	var walls := MeshBatch.new()
	var dark := Color(0.13, 0.13, 0.15)
	# Shaft walls round the edge of the house, straight down.
	for side in 4:
		var along := span / 2.0
		var centre: Vector3 = [Vector3(along, 0, -0.2), Vector3(span + 0.2, 0, along), Vector3(along, 0, span + 0.2), Vector3(-0.2, 0, along)][side]
		var extent: Vector3 = Vector3(span + 0.8, DEPTH, 0.4) if side % 2 == 0 else Vector3(0.4, DEPTH, span + 0.8)
		walls.box(centre - Vector3(0, DEPTH / 2.0 + HouseLayout.SLAB, 0), extent, dark, MeshBatch.Pattern.PANEL)
	var wall_mesh := walls.commit()
	wall_mesh.layers = HouseBuilder.ALL_LAYERS
	wall_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wall_mesh)
	# Pillars under every room corner, holding the house up over nothing.
	var pillar := MeshBatch.new()
	pillar.box(Vector3(0, -DEPTH / 2.0 - HouseLayout.SLAB, 0), Vector3(0.5, DEPTH, 0.5), Color(0.24, 0.23, 0.21), MeshBatch.Pattern.VINYL)
	var single := pillar.commit()
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = single.mesh
	many.instance_count = (size + 1) * (size + 1)
	var i := 0
	for z in size + 1:
		for x in size + 1:
			many.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(x, 0, z) * HouseLayout.ROOM))
			i += 1
	single.free()
	var pillars := MultiMeshInstance3D.new()
	pillars.multimesh = many
	pillars.layers = HouseBuilder.ALL_LAYERS
	pillars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pillars)
	# The balls at the bottom, dim and very far away; dark water in the waterpark (CR12).
	var bottom := PlaneMesh.new()
	bottom.size = Vector2(span, span)
	var sea := StandardMaterial3D.new()
	sea.albedo_color = Color(0.03, 0.08, 0.10) if layout.kind == HouseLayout.WATERPARK else Color(0.16, 0.12, 0.14)
	sea.roughness = 0.9
	bottom.material = sea
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = bottom
	floor_mesh.position = Vector3(span / 2.0, HouseLayout.PIT_BALLS, span / 2.0)
	floor_mesh.layers = HouseBuilder.ALL_LAYERS
	add_child(floor_mesh)
	# Cold air hissing up out of every deadly gap.
	for room in layout.open_rooms(size):
		var gap := layout.gap_in(room, size)
		if gap.is_empty() or not gap.deadly:
			continue
		var rect: Rect2 = gap.rect
		var wind := Sound.loop_on(self, &"wind", -14.0, 9.0)
		wind.position = HouseLayout.room_origin(room) + Vector3(rect.get_center().x, -0.6, rect.get_center().y)
		_winds.append(wind)
