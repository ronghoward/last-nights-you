class_name SlideTube
extends Node3D
## One waterpark slide (CR14): a coloured plastic tube swept along the slide's
## path, its seams every metre, on a steel pole with struts; a hood and a sign
## at the mouth. The broken one stops in mid-air on a torn edge, with tape
## across its mouth and pieces of it lying in the flooded collapse; the jammed
## one has a clog of mats and junk inside, halfway down.

const SEAM := 1.0
const STEEL := Color(0.30, 0.31, 0.33)
const RUST := Color(0.42, 0.25, 0.15)

var slide: Dictionary
var detailed := true


func setup(new_slide: Dictionary, is_detailed: bool) -> void:
	slide = new_slide
	detailed = is_detailed
	name = "Slide%s" % slide.name


func _ready() -> void:
	var tube := MeshInstance3D.new()
	tube.mesh = _tube_mesh(float(slide.end_s))
	tube.material_override = _material(slide.color)
	tube.layers = HouseBuilder.ALL_LAYERS
	add_child(tube)
	var batch := MeshBatch.new()
	_supports(batch)
	_mouth(batch)
	if slide.kind == WaterHall.BROKEN:
		_wreck(batch)
	elif slide.kind == WaterHall.JAMMED:
		_clog(batch)
	var parts := batch.commit()
	parts.layers = HouseBuilder.ALL_LAYERS
	add_child(parts)


## The tube: rings round the path every half metre, open at both ends, seen from
## inside as well as out. A torn rim where the broken one ends.
func _tube_mesh(to_s: float) -> ArrayMesh:
	var path: PackedVector3Array = slide.path
	var sides := 18 if detailed else 10
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(slide.name))
	var rings: Array[PackedVector3Array] = []
	var normals: Array[PackedVector3Array] = []
	var along: Array[float] = []
	var normal := Vector3.UP
	var s := 0.0
	var count := int(ceil(to_s / 0.5))
	for i in count + 1:
		s = minf(i * 0.5, to_s)
		var here := WaterHall.point(slide, s)
		var tangent: Vector3 = here[1]
		# Carry the ring's frame along the tube so it never twists.
		normal = (normal - tangent * normal.dot(tangent)).normalized()
		if normal.length() < 0.5:
			normal = tangent.cross(Vector3.RIGHT).normalized()
		var side := tangent.cross(normal).normalized()
		var ring := PackedVector3Array()
		var outward := PackedVector3Array()
		var torn: bool = slide.kind == WaterHall.BROKEN and i == count
		for k in sides + 1:
			var a := TAU * k / sides
			var dir := normal * cos(a) + side * sin(a)
			var r := WaterHall.TUBE
			var drop := Vector3.ZERO
			if torn and k < sides:
				# The torn edge: ragged, sagging.
				drop = tangent * rng.randf_range(-0.6, 0.15) + Vector3.DOWN * rng.randf_range(0.0, 0.25)
			ring.append(here[0] + dir * r + drop)
			outward.append(dir)
		if torn:
			ring[sides] = ring[0]
		rings.append(ring)
		normals.append(outward)
		along.append(s)
	for i in rings.size() - 1:
		for k in sides:
			var quad := [[i, k], [i + 1, k], [i + 1, k + 1], [i, k], [i + 1, k + 1], [i, k + 1]]
			for corner: Array in quad:
				var ring_index: int = corner[0]
				var side_index: int = corner[1]
				tool.set_normal(normals[ring_index][side_index])
				tool.set_uv(Vector2(float(side_index) / sides, along[ring_index] / SEAM))
				tool.add_vertex(rings[ring_index][side_index])
	tool.generate_tangents()
	return tool.commit()


## Coloured plastic: a dark seam every metre, grime and water stains, glossy where wet.
static func _material(color: Color) -> StandardMaterial3D:
	var image := Image.create(32, 128, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(color.to_html())
	for y in 128:
		for x in 32:
			var v := 1.0
			if y < 5:
				v = 0.45  # the seam and its bolts
			if y < 5 and x % 4 == 0:
				v = 0.25
			# Old water stains run along the tube; fine grime everywhere.
			var stain := 0.9 + 0.1 * sin(x * 0.7)
			v *= stain * rng.randf_range(0.92, 1.0)
			image.set_pixel(x, y, Color(color.r * v, color.g * v, color.b * v))
	var texture := ImageTexture.create_from_image(image)
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.roughness = 0.32
	material.metallic_specular = 0.6
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return material


## A steel pole up the middle of the spiral, and a strut under the tube every so often.
func _supports(batch: MeshBatch) -> void:
	var path: PackedVector3Array = slide.path
	var column: Vector2i = slide.column
	var centre := Vector3(column.x * HouseLayout.ROOM + HouseLayout.ROOM / 2.0, 0.0, column.y * HouseLayout.ROOM + HouseLayout.ROOM / 2.0)
	var top := path[0].y + 0.6
	batch.cylinder(centre + Vector3(0, top / 2.0, 0), 0.22, top, STEEL, MeshBatch.Pattern.METAL)
	var s := 3.0
	while s < float(slide.end_s) - 1.0:
		var at: Vector3 = WaterHall.point(slide, s)[0]
		var flat := Vector3(at.x - centre.x, 0, at.z - centre.z)
		if flat.length() > WaterHall.SPIRAL - 0.4 and flat.length() < WaterHall.SPIRAL + 0.4:
			# Under the tube, never through it.
			var under := at - Vector3(0, WaterHall.TUBE + 0.08, 0)
			var mid := (under + Vector3(centre.x, under.y, centre.z)) / 2.0
			var reach := flat.length()
			batch.at = Transform3D(Basis(Vector3.UP, atan2(flat.x, flat.z)), mid)
			batch.box(Vector3.ZERO, Vector3(0.08, 0.1, reach), STEEL, MeshBatch.Pattern.METAL)
			batch.at = Transform3D.IDENTITY
		s += 2.2
	# A fence round the foot of the spiral (the tower's collision is a box this size).
	if slide.kind != WaterHall.BROKEN:
		var half := 3.3
		for side in 4:
			var dir := Vector3(HouseLayout.STEPS[side].x, 0, HouseLayout.STEPS[side].y)
			var across := Vector3(-dir.z, 0, dir.x)
			for k in 6:
				var post := centre + dir * half + across * (-half + k * half * 2.0 / 5.0)
				batch.box(post + Vector3(0, 0.55, 0), Vector3(0.06, 1.1, 0.06), RUST, MeshBatch.Pattern.METAL)
			var rail_size := Vector3(half * 2.0, 0.05, 0.05) if absf(dir.z) > 0.5 else Vector3(0.05, 0.05, half * 2.0)
			batch.box(centre + dir * half + Vector3(0, 1.08, 0), rail_size, RUST, MeshBatch.Pattern.METAL)
			batch.box(centre + dir * half + Vector3(0, 0.55, 0), rail_size, RUST, MeshBatch.Pattern.METAL)


## The hood over the mouth and the slide's name; the broken one is taped across.
func _mouth(batch: MeshBatch) -> void:
	var path: PackedVector3Array = slide.path
	var into := WaterHall._dir(slide.wall)
	var across := Vector3(-into.z, 0, into.x)
	var floor_y := HouseLayout.floor_y((slide.start as Vector3i).z)
	var mouth := Vector3(path[0].x, floor_y, path[0].z)
	for side: float in [-1.0, 1.0]:
		batch.box(mouth + across * side * 0.95 + Vector3(0, 1.1, 0), Vector3(0.12, 2.2, 0.12), STEEL, MeshBatch.Pattern.METAL)
	batch.at = Transform3D(Basis(Vector3.UP, atan2(into.x, into.z)), mouth + Vector3(0, 2.25, 0))
	batch.box(Vector3.ZERO, Vector3(2.1, 0.5, 0.16), slide.color, MeshBatch.Pattern.PLAIN)
	if slide.kind == WaterHall.BROKEN:
		for k in 2:
			batch.at = Transform3D(Basis(into, 0.5 if k == 0 else -0.5), mouth + Vector3(0, 0.9, 0) - into * 0.1)
			batch.box(Vector3.ZERO, Vector3(0.05, 1.9, 0.02), Color(0.85, 0.12, 0.08), MeshBatch.Pattern.PLAIN, 0.2)
	batch.at = Transform3D.IDENTITY
	# A step up to sit in the tube.
	batch.box(mouth - into * 0.35 + Vector3(0, 0.12, 0), Vector3(1.4, 0.24, 0.6) if absf(into.z) > 0.5 else Vector3(0.6, 0.24, 1.4), STEEL, MeshBatch.Pattern.METAL)
	var sign := Label3D.new()
	sign.text = "OUT OF ORDER" if slide.kind == WaterHall.BROKEN else String(slide.name).to_upper()
	sign.font_size = 72
	sign.pixel_size = 0.004
	sign.modulate = Color(1.0, 0.25, 0.2) if slide.kind == WaterHall.BROKEN else Color(0.95, 0.93, 0.85)
	sign.outline_size = 8
	sign.position = mouth + Vector3(0, 2.25, 0) - into * 0.1
	sign.rotation.y = atan2(-into.x, -into.z)
	sign.shaded = true
	add_child(sign)


## Where the broken slide ends: torn panels hanging, and pieces of tube in the water below.
func _wreck(batch: MeshBatch) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var end := WaterHall.point(slide, float(slide.end_s))
	for k in 4:
		var at: Vector3 = end[0] + Vector3(rng.randf_range(-0.6, 0.6), -rng.randf_range(0.3, 1.2), rng.randf_range(-0.6, 0.6))
		batch.at = Transform3D(Basis(Vector3(rng.randf(), 0.3, rng.randf()).normalized(), rng.randf_range(0.4, 1.2)), at)
		batch.box(Vector3.ZERO, Vector3(0.5, 0.9, 0.04), slide.color.darkened(0.2), MeshBatch.Pattern.PLAIN)
	var column: Vector2i = slide.column
	var centre := Vector3(column.x * HouseLayout.ROOM + HouseLayout.ROOM / 2.0, 0.0, column.y * HouseLayout.ROOM + HouseLayout.ROOM / 2.0)
	for k in 2:
		batch.at = Transform3D(Basis(Vector3.BACK, rng.randf_range(0.5, 1.2)) * Basis(Vector3.UP, rng.randf() * TAU), centre + Vector3(rng.randf_range(-1.5, 1.5), -0.6, rng.randf_range(-1.5, 1.5)))
		batch.add(&"cylinder", Transform3D(Basis.from_scale(Vector3(1.4, 2.2, 1.4)), Vector3.ZERO), slide.color.darkened(0.35))
	batch.at = Transform3D.IDENTITY


## The jam: sodden mats and junk wedged in the tube halfway down.
func _clog(batch: MeshBatch) -> void:
	var at := WaterHall.point(slide, float(slide.jam_s) + 0.9)
	var along: Vector3 = at[1]
	batch.at = Transform3D(Basis.looking_at(along, Vector3.UP), at[0] - Vector3(0, 0.25, 0))
	batch.box(Vector3(0, 0, 0), Vector3(1.2, 0.7, 0.9), Color(0.16, 0.17, 0.15), MeshBatch.Pattern.VINYL)
	batch.box(Vector3(0.2, 0.35, -0.4), Vector3(0.8, 0.4, 0.6), Color(0.35, 0.12, 0.10), MeshBatch.Pattern.VINYL)
	batch.box(Vector3(-0.25, 0.4, 0.3), Vector3(0.5, 0.3, 0.5), Color(0.22, 0.24, 0.27), MeshBatch.Pattern.METAL)
	batch.at = Transform3D.IDENTITY
