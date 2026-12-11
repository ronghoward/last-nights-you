class_name MeshBatch
extends RefCounted
## Merges coloured primitive shapes into one mesh that uses a single shared material.

## Must match surface.gdshader.
enum Pattern { PLAIN, VINYL, TILES, PANEL, METAL, WOOD }

static var _material: ShaderMaterial
static var _shapes: Dictionary[StringName, Array] = {}

## Applied to everything added.
var at := Transform3D.IDENTITY

var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _info := PackedVector2Array()
var _indices := PackedInt32Array()


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://src/house/surface.gdshader")
	return _material


func box(centre: Vector3, size: Vector3, color: Color, pattern := Pattern.PLAIN, glow := 0.0) -> void:
	add(&"box", Transform3D(Basis.from_scale(size), centre), color, pattern, glow)


func cylinder(centre: Vector3, radius: float, height: float, color: Color, pattern := Pattern.PLAIN, glow := 0.0) -> void:
	add(&"cylinder", Transform3D(Basis.from_scale(Vector3(radius * 2.0, height, radius * 2.0)), centre), color, pattern, glow)


func cone(centre: Vector3, radius: float, height: float, color: Color, pattern := Pattern.PLAIN, glow := 0.0) -> void:
	add(&"cone", Transform3D(Basis.from_scale(Vector3(radius * 2.0, height, radius * 2.0)), centre), color, pattern, glow)


func ball(centre: Vector3, size: Vector3, color: Color, pattern := Pattern.PLAIN, glow := 0.0) -> void:
	add(&"ball", Transform3D(Basis.from_scale(size), centre), color, pattern, glow)


## A box with soft edges, for anything stuffed or moulded.
func cushion(centre: Vector3, size: Vector3, radius: float, color: Color, pattern := Pattern.PLAIN, glow := 0.0) -> void:
	var half := size / 2.0
	var r := minf(radius, minf(half.x, minf(half.y, half.z)) * 0.98)
	var core := half - Vector3.ONE * r
	var normal_basis := at.basis.inverse().transposed()
	for face in 6:
		var axis := face / 2
		var side := 1.0 if face % 2 == 0 else -1.0
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		var first := _vertices.size()
		for j in 8:
			for i in 8:
				var spot := Vector3.ZERO
				spot[axis] = half[axis] * side
				spot[u] = _rounded_step(i, half[u], r)
				spot[v] = _rounded_step(j, half[v], r)
				var inner := spot.clamp(-core, core)
				var normal := (spot - inner).normalized()
				_vertices.append(at * (centre + inner + normal * r))
				_normals.append((normal_basis * normal).normalized())
				_colors.append(color)
				_info.append(Vector2(pattern, glow))
		for j in 7:
			for i in 7:
				var a := first + j * 8 + i
				if side > 0.0:
					_indices.append_array([a, a + 8, a + 1, a + 1, a + 8, a + 9])
				else:
					_indices.append_array([a, a + 1, a + 8, a + 1, a + 9, a + 8])


## A flat panel facing +Z with a round hole through it.
func holed_panel(centre: Vector3, size: Vector2, hole: float, color: Color, pattern := Pattern.PLAIN) -> void:
	var first := _vertices.size()
	var normal := (at.basis * Vector3.BACK).normalized()
	for i in 49:
		var way := Vector2.from_angle(TAU * i / 48.0)
		var stretch := minf(size.x / 2.0 / maxf(absf(way.x), 0.0001), size.y / 2.0 / maxf(absf(way.y), 0.0001))
		for point: Vector2 in [way * hole, way * stretch]:
			_vertices.append(at * (centre + Vector3(point.x, point.y, 0.0)))
			_normals.append(normal)
			_colors.append(color)
			_info.append(Vector2(pattern, 0.0))
		if i < 48:
			var a := first + i * 2
			_indices.append_array([a, a + 2, a + 1, a + 1, a + 2, a + 3])


static func _rounded_step(i: int, half: float, r: float) -> float:
	if i < 4:
		return -half + r * (1.0 - cos(PI / 2.0 * i / 3.0))
	return half - r * (1.0 - cos(PI / 2.0 * (7 - i) / 3.0))


func add(shape: StringName, transform: Transform3D, color: Color, pattern := Pattern.PLAIN, glow := 0.0) -> void:
	var source := _shape(shape)
	var placed := at * transform
	var normal_basis := placed.basis.inverse().transposed()
	var first := _vertices.size()
	var points: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = source[Mesh.ARRAY_NORMAL]
	var info := Vector2(pattern, glow)
	for i in points.size():
		_vertices.append(placed * points[i])
		_normals.append((normal_basis * normals[i]).normalized())
		_colors.append(color)
		_info.append(info)
	for index: int in source[Mesh.ARRAY_INDEX]:
		_indices.append(first + index)


func commit() -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV2] = _info
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material())
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	return instance


static func _shape(shape: StringName) -> Array:
	if not _shapes.has(shape):
		var mesh: PrimitiveMesh
		match shape:
			&"box":
				mesh = BoxMesh.new()
			&"ball":
				var sphere := SphereMesh.new()
				sphere.radial_segments = 32
				sphere.rings = 16
				mesh = sphere
			&"ring":
				var torus := TorusMesh.new()
				torus.inner_radius = 0.38
				torus.outer_radius = 0.5
				torus.rings = 40
				torus.ring_segments = 14
				mesh = torus
			_:
				var tube := CylinderMesh.new()
				tube.height = 1.0
				tube.top_radius = 0.0 if shape == &"cone" else 0.5
				tube.bottom_radius = 0.5
				tube.radial_segments = 32
				tube.rings = 0
				mesh = tube
		_shapes[shape] = mesh.get_mesh_arrays()
	return _shapes[shape]
