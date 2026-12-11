class_name HouseBuilder
extends Node3D
## Turns the open part of a HouseLayout into padded rooms, netting, collision and lamps.

const P := MeshBatch.Pattern
const WALL := 0.1
## Render layer (bit 5) for things that move between rooms and are lit by every lamp.
const MOVING_LAYER := 1 << 4
const ALL_LAYERS := 0b11111
const SEE_ROOMS := 3
const BEYOND := 7

const R := Color(0.80, 0.07, 0.06)
const Y := Color(0.95, 0.72, 0.06)
const B := Color(0.06, 0.24, 0.74)
const G := Color(0.10, 0.52, 0.16)
const W := Color(0.88, 0.87, 0.83)

const LOOKS := {
	&"rainbow": {"wall": Color(0.80, 0.66, 0.30), "wp": P.VINYL, "tint": R, "other": B, "lamp": Color(1.0, 0.94, 0.82), "balls": [R, Y, B, G]},
	&"lemon": {"wall": Color(0.82, 0.78, 0.62), "wp": P.TILES, "tint": Y, "other": W, "lamp": Color(1.0, 0.92, 0.72), "balls": [Y, Color(0.96, 0.84, 0.36), W, Y]},
	&"ocean": {"wall": Color(0.62, 0.74, 0.76), "wp": P.TILES, "tint": B, "other": Color(0.40, 0.72, 0.84), "lamp": Color(0.84, 0.95, 1.0), "balls": [B, Color(0.10, 0.46, 0.80), Color(0.42, 0.74, 0.86), W]},
	&"mint": {"wall": Color(0.64, 0.76, 0.66), "wp": P.TILES, "tint": G, "other": W, "lamp": Color(0.90, 1.0, 0.88), "balls": [G, Color(0.46, 0.78, 0.56), Color(0.70, 0.88, 0.74), W]},
	&"rose": {"wall": Color(0.78, 0.50, 0.52), "wp": P.VINYL, "tint": Color(0.86, 0.36, 0.48), "other": W, "lamp": Color(1.0, 0.88, 0.84), "balls": [Color(0.88, 0.34, 0.48), Color(0.94, 0.62, 0.68), W, R]},
	&"bone": {"wall": Color(0.80, 0.79, 0.74), "wp": P.TILES, "tint": W, "other": Color(0.62, 0.60, 0.56), "lamp": Color(0.95, 0.98, 1.0), "balls": [W, W, Color(0.78, 0.76, 0.70), Color(0.92, 0.90, 0.84)]},
	&"midnight": {"wall": Color(0.26, 0.28, 0.40), "wp": P.VINYL, "tint": Color(0.12, 0.13, 0.26), "other": Color(0.50, 0.52, 0.66), "lamp": Color(0.74, 0.82, 1.0), "balls": [Color(0.09, 0.10, 0.22), Color(0.16, 0.16, 0.36), Color(0.30, 0.32, 0.56), B]},
	&"tangerine": {"wall": Color(0.74, 0.48, 0.28), "wp": P.VINYL, "tint": Color(0.92, 0.40, 0.06), "other": Y, "lamp": Color(1.0, 0.88, 0.70), "balls": [Color(0.92, 0.40, 0.06), Color(0.95, 0.58, 0.16), Y, R]},
	&"violet": {"wall": Color(0.54, 0.46, 0.66), "wp": P.VINYL, "tint": Color(0.40, 0.18, 0.60), "other": Color(0.72, 0.60, 0.84), "lamp": Color(0.95, 0.88, 1.0), "balls": [Color(0.38, 0.16, 0.58), Color(0.60, 0.40, 0.78), Color(0.80, 0.70, 0.90), B]},
}

const SIGNS: Array[String] = [
	"NO RUNNING", "PLEASE SUPERVISE\nYOURSELF", "SOCKS MUST\nBE WORN", "LAST ENTRY:\nYESTERDAY",
	"HAVE YOU LEFT\nANYONE BEHIND?", "ONE CHILD\nAT A TIME", "DO NOT DIG", "YOU MUST BE\nTHIS TALL",
]

var layout: HouseLayout
var size: int
var detailed := true
var _rooms: Dictionary[Vector2i, Node3D] = {}
var _lamps: Dictionary[Vector2i, AreaLight3D] = {}
var _lamp_tubes: Dictionary[Vector2i, MeshInstance3D] = {}
var _hums: Dictionary[Vector2i, AudioStreamPlayer3D] = {}
var _current := Vector2i(-99, -99)
var _net := ShaderMaterial.new()
var _cobweb_mat: ShaderMaterial
var _tube_mat: ShaderMaterial


func build(new_layout: HouseLayout, new_size: int) -> void:
	layout = new_layout
	size = new_size
	_net.shader = preload("res://src/house/net.gdshader")
	_cobweb_mat = _cobweb_material()
	for room in layout.open_rooms(size):
		var node := _build_room(room)
		_rooms[room] = node
		add_child(node)
	_build_beyond()


static func light_layer(room: Vector2i) -> int:
	return 1 << ((room.x % 2) + 2 * (room.y % 2))


## Hides rooms that fog would cover anyway, and gives shadows to the nearest lamps.
func show_around(pos: Vector3) -> void:
	var room := HouseLayout.room_at(pos)
	if room == _current:
		return
	_current = room
	for key in _rooms:
		var gap := (key - room).abs()
		_rooms[key].visible = maxi(gap.x, gap.y) <= SEE_ROOMS
		_lamps[key].shadow_enabled = detailed and gap.x + gap.y <= 1


## Dips and buzzes every lamp a little, on its own clock, like failing strip lights.
## The tubes' glow sags with the light. `alarm` replaces the dips with one pulse.
var flicker := 0.25
var flicker_on := false
var alarm_pulse := false
var _flicker_time := 0.0


func _process(delta: float) -> void:
	_flicker_time += delta
	var t := _flicker_time
	for room in _lamps:
		var lamp := _lamps[room] as AreaLight3D
		var tubes := _lamp_tubes[room] as MeshInstance3D
		var phase := float(lamp.get_meta(&"flicker"))
		var energy := float(lamp.get_meta(&"energy"))
		var scale := 1.0
		if alarm_pulse:
			scale = 0.75 + 0.35 * sin(t * 5.0)
		elif flicker_on:
			var slow := 0.5 + 0.5 * sin(t * 7.3 + phase) * sin(t * 2.9 + phase * 1.7)
			var dip := clampf((slow - 0.45) / 0.55, 0.0, 1.0)
			var buzz := 0.05 * sin(t * 53.0 + phase * 3.0)
			scale = 1.0 - clampf(dip * flicker + buzz, 0.0, 1.0)
		lamp.light_energy = energy * scale
		if _hums.has(room):
			# The ballast buzzes harder as the tube struggles.
			var hum := _hums[room]
			hum.volume_db = -19.0 + 9.0 * clampf(1.0 - scale, 0.0, 1.0)
			hum.pitch_scale = 1.0 + 0.04 * clampf(1.0 - scale, 0.0, 1.0)


func _build_room(room: Vector2i) -> Node3D:
	var node := Node3D.new()
	node.position = HouseLayout.room_origin(room)
	var look: Dictionary = LOOKS[layout.themes[room]]
	var rng := HouseLayout.stream(layout.seed_value, "decor/%d/%d" % [room.x, room.y])
	var web_rng := HouseLayout.stream(layout.seed_value, "webs/%d/%d" % [room.x, room.y])
	var batch := MeshBatch.new()
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	node.add_child(body)

	var r := HouseLayout.ROOM
	var h := HouseLayout.HEIGHT
	var fy := HouseLayout.room_floor(room, layout)
	# The room's deck: at floor height for raised rooms, the pit floor otherwise.
	_collide(body, Vector3(r / 2, fy - 0.1, r / 2), Vector3(r, 0.2, r))
	batch.box(Vector3(r / 2, fy + h + 0.1, r / 2), Vector3(r, 0.2, r), Color(0.66, 0.65, 0.61), P.PANEL)
	_collide(body, Vector3(r / 2, fy + h + 0.1, r / 2), Vector3(r, 0.2, r))
	for x: float in [0.0, r]:
		for z: float in [0.0, r]:
			batch.box(Vector3(clampf(x, 0.09, r - 0.09), fy + h / 2, clampf(z, 0.09, r - 0.09)), Vector3(0.18, h, 0.18), look.tint, P.PLAIN)
	for wall in 4:
		var step := HouseLayout.STEPS[wall]
		var neighbour := room + step
		var open := (neighbour.x >= 0 and neighbour.y >= 0) and (layout.has_door(room, neighbour, size) or layout.is_net(room, wall, size))
		if layout.has_door(room, neighbour, size):
			_build_opening(batch, body, wall, look, fy)
		elif layout.is_net(room, wall, size):
			_build_net(node, batch, body, wall, look)
		else:
			# No opening here: a raised room stands on its deck over the pit,
			# so its wall drops all the way to the floor.
			_wall_box(batch, body, wall, r / 2, r, fy, fy + h, WALL, look.wall, look.wp)
			if fy == 0.0 and rng.randf() < 0.5 and not (room == layout.exit_room and wall == HouseLayout.NORTH):
				_hang_sign(node, wall, SIGNS[rng.randi_range(0, SIGNS.size() - 1)], room)

	for piece: Dictionary in layout.furniture[room]:
		var local: Vector3 = piece.pos - node.position
		if piece.kind == &"climb":
			# The climbing frame stands in the pit under the deck edge.
			_collide(body, local + Vector3(0, piece.size.y / 2, 0), piece.size)
			batch.at = Transform3D(Basis(Vector3.UP, piece.yaw), local)
			FurnitureModels.add(batch, piece.kind, look.tint, look.other)
			batch.at = Transform3D.IDENTITY
			continue
		_collide(body, local + Vector3(0, fy + piece.size.y / 2, 0), piece.size)
		if piece.kind != &"hideout":
			batch.at = Transform3D(Basis(Vector3.UP, piece.yaw), local + Vector3(0, fy, 0))
			FurnitureModels.add(batch, piece.kind, look.tint, look.other)
			batch.at = Transform3D.IDENTITY

	_hang_webs(node, room, web_rng)
	var clutter_rng := HouseLayout.stream(layout.seed_value, "clutter/%d/%d" % [room.x, room.y])
	Clutter.scatter(batch, clutter_rng, layout.furniture[room], node.position, fy + (HouseLayout.BALLS - 0.03 if fy == 0.0 else 0.0))

	var lit := rng.randf() > 0.12
	var across := rng.randf() < 0.5
	var tube_glow := 2.6 if lit else 0.12
	# Housing joins the room batch; the glowing tubes join theirs, so the whole
	# ceiling flickers at once and nothing can drop out behind a moving lamp.
	var turn := Basis.IDENTITY if across else Basis(Vector3.UP, PI / 2)
	batch.at = Transform3D(turn, Vector3(r / 2, fy + h, r / 2))
	batch.box(Vector3(0, -0.03, 0), Vector3(2.8, 0.06, 1.2), Color(0.8, 0.8, 0.78))
	batch.at = Transform3D.IDENTITY

	var lamp := AreaLight3D.new()
	lamp.area_size = Vector2(2.6, 1.0) if across else Vector2(1.0, 2.6)
	lamp.area_range = 9.0
	lamp.position = Vector3(r / 2, fy + h - 0.12, r / 2)
	lamp.rotation.x = -PI / 2
	lamp.light_color = look.lamp
	lamp.light_energy = (rng.randf_range(7.5, 9.5) if lit else 1.0)
	lamp.light_cull_mask = light_layer(room) | MOVING_LAYER
	lamp.shadow_bias = 0.15
	lamp.shadow_normal_bias = 2.5
	# Shafts of light hanging under each strip, and plenty of bounce.
	lamp.light_volumetric_fog_energy = 0.9
	lamp.light_indirect_energy = 1.25
	# A wide blur is a wide penumbra to compute; 0.8 reads the same under fog.
	lamp.shadow_blur = 0.8
	lamp.set_meta(&"energy", lamp.light_energy)
	lamp.set_meta(&"flicker", rng.randf_range(0.0, TAU))
	_lamps[room] = lamp
	node.add_child(lamp)
	if lit:
		var hum := Sound.loop_on(node, &"hum", -19.0, 7.5)
		hum.position = lamp.position
		_hums[room] = hum

	var tubes := MeshBatch.new()
	tubes.at = Transform3D(turn, Vector3(r / 2, fy + h, r / 2))
	for side: float in [-0.28, 0.28]:
		tubes.add(&"cylinder", Transform3D(Basis(Vector3.BACK, PI / 2) * Basis.from_scale(Vector3(0.09, 2.5, 0.09)),
			Vector3(0, -0.1, side)), look.lamp, P.PLAIN, tube_glow)
	var tube_mesh := tubes.commit()
	tube_mesh.layers = MOVING_LAYER
	tube_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tube_mesh.material_override = _tube_material()
	_lamp_tubes[room] = tube_mesh
	node.add_child(tube_mesh)

	var mesh := batch.commit()
	mesh.layers = light_layer(room)
	node.add_child(mesh)
	return node


func _light_panel(batch: MeshBatch, at: Vector3, across: bool, color: Color, glow: float) -> void:
	var turn := Basis.IDENTITY if across else Basis(Vector3.UP, PI / 2)
	batch.at = Transform3D(turn, at)
	batch.box(Vector3(0, -0.03, 0), Vector3(2.8, 0.06, 1.2), Color(0.8, 0.8, 0.78))
	for side: float in [-0.28, 0.28]:
		batch.add(&"cylinder", Transform3D(Basis(Vector3.BACK, PI / 2) * Basis.from_scale(Vector3(0.09, 2.5, 0.09)),
			Vector3(0, -0.1, side)), color, P.PLAIN, glow)
	batch.at = Transform3D.IDENTITY


## The tubes are one mesh per room but share the room's batch shader, dimming
## together with the lamp they hang under.
func _tube_material() -> ShaderMaterial:
	if _tube_mat == null:
		_tube_mat = MeshBatch.material()
	return _tube_mat


## Grey cobweb threads on a transparent sheet, for corners and ceilings.
func _cobweb_material() -> ShaderMaterial:
	if _cobweb_mat == null:
		_cobweb_mat = ShaderMaterial.new()
		_cobweb_mat.shader = preload("res://src/house/cobweb.gdshader")
		_cobweb_mat.render_priority = 1
	return _cobweb_mat


func _build_opening(batch: MeshBatch, body: StaticBody3D, wall: int, look: Dictionary, fy: float) -> void:
	var r := HouseLayout.ROOM
	var gap := HouseLayout.DOOR_WIDTH
	var top := HouseLayout.DOOR_HEIGHT + fy
	var side := (r - gap) / 2.0
	for along: float in [side / 2.0, r - side / 2.0]:
		_wall_box(batch, body, wall, along, side, fy, fy + HouseLayout.HEIGHT, WALL, look.wall, look.wp)
	_wall_box(batch, body, wall, r / 2, gap, top, fy + HouseLayout.HEIGHT, WALL, look.wall, look.wp)
	# Padding round the edge.
	batch.at = Transform3D(Basis(Vector3.UP, HouseLayout.wall_yaw(wall)), HouseLayout.wall_point(wall, r / 2, 0.0))
	for x: float in [-gap / 2, gap / 2]:
		batch.cushion(Vector3(x, fy + top / 2, 0.06), Vector3(0.2, top + 0.1, 0.24), 0.08, look.tint)
	batch.cushion(Vector3(0, top, 0.06), Vector3(gap + 0.2, 0.2, 0.24), 0.08, look.other)
	batch.at = Transform3D.IDENTITY


func _build_net(node: Node3D, batch: MeshBatch, body: StaticBody3D, wall: int, look: Dictionary) -> void:
	var r := HouseLayout.ROOM
	var h := HouseLayout.HEIGHT
	var fy := HouseLayout.room_floor(HouseLayout.room_at(node.position + Vector3.ONE), layout)
	var across := wall == HouseLayout.NORTH or wall == HouseLayout.SOUTH
	_collide(body, HouseLayout.wall_point(wall, r / 2, WALL / 2) + Vector3(0, fy + h / 2, 0),
		Vector3(r, h, WALL) if across else Vector3(WALL, h, r))
	batch.at = Transform3D(Basis(Vector3.UP, HouseLayout.wall_yaw(wall)), HouseLayout.wall_point(wall, r / 2, 0.0))
	for y: float in [fy + 0.78, fy + h - 0.14]:
		batch.add(&"cylinder", Transform3D(Basis(Vector3.BACK, PI / 2) * Basis.from_scale(Vector3(0.2, r - 0.1, 0.2)), Vector3(0, y, 0.02)), look.other)
	batch.at = Transform3D.IDENTITY
	# One net between two rooms is enough.
	var next := HouseLayout.STEPS[wall]
	if (next.x < 0 or next.y < 0) and layout.open_rooms(size).has(HouseLayout.room_at(node.position + Vector3.ONE) + next):
		return
	var quad := QuadMesh.new()
	quad.size = Vector2(r, h - 0.8)
	quad.material = _net
	var net := MeshInstance3D.new()
	net.mesh = quad
	net.position = HouseLayout.wall_point(wall, r / 2, 0.02) + Vector3(0, fy + 0.8 + (h - 0.8) / 2, 0)
	net.rotation.y = HouseLayout.wall_yaw(wall)
	net.layers = ALL_LAYERS
	net.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(net)


## Pillars and lights repeating into the fog, with no walls at all.
func _build_beyond() -> void:
	var pillar := MeshBatch.new()
	var h := HouseLayout.HEIGHT
	pillar.box(Vector3(0, h / 2, 0), Vector3(0.36, h, 0.36), Color(0.62, 0.58, 0.48), P.VINYL)
	var panel := MeshBatch.new()
	_light_panel(panel, Vector3(0, h, 0), true, Color(1.0, 0.95, 0.84), 1.5)
	var pillars: Array[Vector3] = []
	var panels: Array[Vector3] = []
	var r := HouseLayout.ROOM
	for x in range(-BEYOND, size + BEYOND + 1):
		for z in range(-BEYOND, size + BEYOND + 1):
			if x < 0 or z < 0 or x > size or z > size:
				pillars.append(Vector3(x, 0, z) * r)
			if (x < 0 or z < 0 or x >= size or z >= size) and posmod(x * 7 + z * 3, 5) != 0:
				panels.append(Vector3(x + 0.5, 0, z + 0.5) * r)
	_repeat(pillar, pillars)
	_repeat(panel, panels)
	var span := (size + BEYOND * 2) * r
	# Past the last pillar, plain haze instead of nothing.
	var shell := BoxMesh.new()
	shell.flip_faces = true
	shell.size = Vector3(span, 12.0, span)
	var haze := StandardMaterial3D.new()
	haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	haze.albedo_color = Color(0.21, 0.22, 0.22)
	shell.material = haze
	var horizon := MeshInstance3D.new()
	horizon.mesh = shell
	horizon.position = Vector3(size * r / 2, 2.0, size * r / 2)
	horizon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	horizon.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(horizon)
	var roof := MeshBatch.new()
	roof.box(Vector3(size * r / 2, h + 0.35, size * r / 2), Vector3(span, 0.2, span), Color(0.60, 0.59, 0.55), P.PANEL)
	var mesh := roof.commit()
	mesh.layers = ALL_LAYERS
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)


func _repeat(batch: MeshBatch, spots: Array[Vector3]) -> void:
	var single := batch.commit()
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = single.mesh
	many.instance_count = spots.size()
	for i in spots.size():
		many.set_instance_transform(i, Transform3D(Basis.IDENTITY, spots[i]))
	single.free()
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.layers = ALL_LAYERS
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## Cobwebs in the corners that nobody has dusted: a sheet sagging down and
## outward from each ceiling corner.
func _hang_webs(node: Node3D, room: Vector2i, rng: RandomNumberGenerator) -> void:
	var r := HouseLayout.ROOM
	var h := HouseLayout.HEIGHT
	for corner in 4:
		if rng.randf() > 0.55:
			continue
		var cx := 0.3 if corner % 2 == 0 else r - 0.3
		var cz := 0.3 if corner < 2 else r - 0.3
		var web := _web_sheet(rng.randf_range(0.8, 1.2))
		web.position = Vector3(cx, h - 0.12, cz)
		# Sag down and away from the corner, like it grew there.
		var out := (Vector3(r / 2, 0, r / 2) - Vector3(cx, 0, cz)).normalized()
		web.basis = Basis.looking_at((out * 0.55 + Vector3(0, -0.8, 0)).normalized(), Vector3.UP)
		web.layers = light_layer(room)
		node.add_child(web)


func _web_sheet(size: float) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = _cobweb_mat
	var web := MeshInstance3D.new()
	web.mesh = quad
	web.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return web


func _hang_sign(node: Node3D, wall: int, text: String, room: Vector2i) -> void:
	var plate := MeshBatch.new()
	plate.cushion(Vector3(0, 0, 0.015), Vector3(1.3, 0.8, 0.03), 0.012, Color(0.86, 0.84, 0.76))
	plate.box(Vector3(0, 0.33, 0.031), Vector3(1.22, 0.08, 0.004), Color(0.72, 0.12, 0.10))
	var board := plate.commit()
	board.position = HouseLayout.wall_point(wall, HouseLayout.ROOM / 2, WALL + 0.045) + Vector3(0, 2.1, 0)
	board.rotation.y = HouseLayout.wall_yaw(wall)
	board.layers = light_layer(room)
	var words := Label3D.new()
	words.text = text
	words.font_size = 72
	words.pixel_size = 0.0019
	words.outline_size = 0
	words.modulate = Color(0.10, 0.09, 0.09)
	words.shaded = true
	words.double_sided = false
	words.position = Vector3(0, -0.05, 0.036)
	words.layers = light_layer(room)
	board.add_child(words)
	node.add_child(board)


func _wall_box(batch: MeshBatch, body: StaticBody3D, wall: int, along: float, length: float,
		bottom: float, top: float, depth: float, color: Color, pattern: int) -> void:
	var centre := HouseLayout.wall_point(wall, along, depth / 2.0) + Vector3(0, (bottom + top) / 2.0, 0)
	var across := wall == HouseLayout.NORTH or wall == HouseLayout.SOUTH
	var box_size := Vector3(length, top - bottom, depth) if across else Vector3(depth, top - bottom, length)
	batch.box(centre, box_size, color, pattern as P)
	_collide(body, centre, box_size)


func _collide(body: StaticBody3D, centre: Vector3, box_size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = box_size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = centre
	body.add_child(collider)
