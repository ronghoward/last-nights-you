class_name HouseBuilder
extends Node3D
## Turns the open part of a HouseLayout into padded rooms, netting, collision and lamps.
## Only the rooms near someone exist as meshes; they are built and freed a few a frame.

const P := MeshBatch.Pattern
const WALL := 0.1
## Render layers: each room lights only its own geometry (four parities on each of three
## floors, bits 0-11) plus things that move between rooms (bit 12).
const MOVING_LAYER := 1 << 12
const ALL_LAYERS := (1 << 13) - 1
const BEYOND := 7
## Streaming: rooms within this many of someone on their floor, and one on the floors above and below.
const NEAR := 2
const FAR := 3
const PER_FRAME := 2

const R := Color(0.80, 0.07, 0.06)
const Y := Color(0.95, 0.72, 0.06)
const B := Color(0.06, 0.24, 0.74)
const G := Color(0.10, 0.52, 0.16)
const W := Color(0.88, 0.87, 0.83)
const STRIPE := Color(0.92, 0.74, 0.08)
const STRIPE_DARK := Color(0.08, 0.08, 0.08)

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
	"MIND THE GAP", "ALL FLOORS\nARE THE SAME FLOOR",
]

## Abandoned waterpark palette (CR12): grimy industrial walls under dim, moody lamps.
## The "balls" entries feed the ball-sea shader as dark water instead of balls, and
## "slide" carries the tube-slide accent (blue / yellow / orange across the themes).
const WATER := Color(0.05, 0.14, 0.16)
const DEEP := Color(0.03, 0.09, 0.11)
const SLUDGE := Color(0.08, 0.17, 0.15)
const GRIME := Color(0.34, 0.33, 0.29)
const RUST := Color(0.48, 0.28, 0.16)
const STEEL := Color(0.42, 0.44, 0.47)
const ORANGE := Color(0.92, 0.40, 0.06)

const WATERPARK_LOOKS := {
	&"rainbow": {"wall": Color(0.30, 0.31, 0.33), "wp": P.PANEL, "tint": STEEL, "other": GRIME, "lamp": Color(0.55, 0.62, 0.70), "balls": [WATER, DEEP, SLUDGE, Color(0.04, 0.11, 0.13)], "slide": B},
	&"lemon": {"wall": Color(0.33, 0.32, 0.28), "wp": P.TILES, "tint": GRIME, "other": RUST, "lamp": Color(0.62, 0.55, 0.42), "balls": [DEEP, WATER, Color(0.06, 0.13, 0.12), SLUDGE], "slide": Y},
	&"ocean": {"wall": Color(0.27, 0.30, 0.33), "wp": P.TILES, "tint": STEEL, "other": Color(0.24, 0.30, 0.34), "lamp": Color(0.48, 0.58, 0.66), "balls": [WATER, Color(0.04, 0.12, 0.16), DEEP, SLUDGE], "slide": ORANGE},
	&"mint": {"wall": Color(0.29, 0.32, 0.30), "wp": P.TILES, "tint": Color(0.36, 0.42, 0.38), "other": GRIME, "lamp": Color(0.50, 0.60, 0.55), "balls": [SLUDGE, WATER, DEEP, Color(0.06, 0.15, 0.13)], "slide": B},
	&"rose": {"wall": Color(0.34, 0.30, 0.30), "wp": P.PANEL, "tint": Color(0.46, 0.34, 0.32), "other": RUST, "lamp": Color(0.60, 0.50, 0.48), "balls": [DEEP, SLUDGE, WATER, Color(0.07, 0.12, 0.12)], "slide": Y},
	&"bone": {"wall": Color(0.35, 0.34, 0.31), "wp": P.TILES, "tint": Color(0.52, 0.50, 0.45), "other": GRIME, "lamp": Color(0.58, 0.60, 0.62), "balls": [WATER, Color(0.05, 0.12, 0.14), DEEP, SLUDGE], "slide": ORANGE},
	&"midnight": {"wall": Color(0.16, 0.17, 0.22), "wp": P.PANEL, "tint": Color(0.14, 0.15, 0.20), "other": STEEL, "lamp": Color(0.42, 0.48, 0.62), "balls": [DEEP, Color(0.03, 0.07, 0.10), WATER, SLUDGE], "slide": B},
	&"tangerine": {"wall": Color(0.36, 0.30, 0.26), "wp": P.PANEL, "tint": RUST, "other": GRIME, "lamp": Color(0.62, 0.52, 0.40), "balls": [SLUDGE, DEEP, WATER, Color(0.06, 0.11, 0.10)], "slide": Y},
	&"violet": {"wall": Color(0.26, 0.24, 0.30), "wp": P.TILES, "tint": Color(0.34, 0.30, 0.40), "other": STEEL, "lamp": Color(0.50, 0.48, 0.60), "balls": [WATER, DEEP, SLUDGE, Color(0.05, 0.10, 0.14)], "slide": ORANGE},
}

const WATERPARK_SIGNS: Array[String] = [
	"NO SWIMMING", "POOL CLOSED\nINDEFINITELY", "DRAIN CLEANING\nIN PROGRESS", "NO LIFEGUARD\nON DUTY",
	"SHOWER FIRST\n(NEVER DID)", "DEPTH: UNKNOWN", "LAST ENTRY:\nYESTERDAY", "DO NOT DIG",
	"MIND THE GAP", "ALL FLOORS\nARE THE SAME FLOOR",
]

## The look table for this layout's map kind (CR12).
static func looks_for(layout: HouseLayout) -> Dictionary:
	return WATERPARK_LOOKS if layout.kind == HouseLayout.WATERPARK else LOOKS

var layout: HouseLayout
var size: int
var detailed := true
var _rooms: Dictionary[Vector3i, Node3D] = {}
var _lamps: Dictionary[Vector3i, AreaLight3D] = {}
var _lamp_tubes: Dictionary[Vector3i, MeshInstance3D] = {}
var _hums: Dictionary[Vector3i, AudioStreamPlayer3D] = {}
var _ladders: Dictionary = {}
var _net := ShaderMaterial.new()
var _cobweb_mat: ShaderMaterial
var _tube_mat: ShaderMaterial
var _ramp_mat: StandardMaterial3D
## One ball-surface material per floor, each with that floor's colours.
var _seas: Array[ShaderMaterial] = []
var _shadow_rooms: Dictionary[Vector3i, bool] = {}


func build(new_layout: HouseLayout, new_size: int) -> void:
	layout = new_layout
	size = new_size
	_net.shader = preload("res://src/house/net.gdshader")
	_cobweb_mat = _cobweb_material()
	for level in HouseLayout.FLOORS:
		var sea := ShaderMaterial.new()
		sea.shader = preload("res://src/house/ball_sea.gdshader")
		sea.set_shader_parameter(&"palette", palette(layout, level))
		_seas.append(sea)
	_build_beyond()
	# The waterpark hall's slides (CR14): one node each, built with the hall.
	for slide in layout.slides:
		var tube := SlideTube.new()
		tube.setup(slide, detailed)
		add_child(tube)


## Builds every open room at once: for small scenes and tests, not for a night.
func build_all() -> void:
	for room in layout.open_rooms(size):
		build_now(room)


func build_now(room: Vector3i) -> void:
	if _rooms.has(room) or not HouseLayout.is_open(room, size):
		return
	var node := _build_room(room)
	_rooms[room] = node
	add_child(node)


func is_room_built(room: Vector3i) -> bool:
	return _rooms.has(room)


func built_count() -> int:
	return _rooms.size()


## Four ball colours per room of a floor.
static func palette(from: HouseLayout, level: int) -> ImageTexture:
	var image := Image.create_empty(HouseLayout.MAX * 4, HouseLayout.MAX, false, Image.FORMAT_RGB8)
	for z in HouseLayout.MAX:
		for x in HouseLayout.MAX:
			var colors: Array = looks_for(from)[from.themes[Vector3i(x, z, level)]].balls
			for i in 4:
				image.set_pixel(x * 4 + i, z, colors[i])
	return ImageTexture.create_from_image(image)


static func light_layer(room: Vector3i) -> int:
	return 1 << ((room.x % 2) + 2 * (room.y % 2) + 4 * room.z)


## Builds what is near anyone in `points`, a couple of rooms a frame, and frees what nobody is near.
func show_around(points: Variant) -> void:
	var people: Array[Vector3] = []
	if points is Vector3:
		people.append(points)
	else:
		people.assign(points)
	if layout.open_edge():
		# The hall is one open space you can see across: all of it, once (CR14).
		if _rooms.is_empty():
			build_all()
		_update_shadows(people)
		return
	var wanted := {}
	for pos in people:
		var here := HouseLayout.room_at(pos)
		for level in range(here.z - 1, here.z + 2):
			var reach := NEAR if level == here.z else 1
			for dz in range(-reach, reach + 1):
				for dx in range(-reach, reach + 1):
					var room := Vector3i(here.x + dx, here.y + dz, level)
					if not HouseLayout.is_open(room, size):
						continue
					var priority := Vector2(dx, dz).length() + absi(level - here.z) * 1.5
					wanted[room] = minf(float(wanted.get(room, INF)), priority)
		# The floor under someone's feet is never missing.
		if HouseLayout.is_open(here, size):
			build_now(here)
	var missing: Array = wanted.keys().filter(func(room: Vector3i) -> bool: return not _rooms.has(room))
	missing.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return wanted[a] < wanted[b])
	for i in mini(PER_FRAME, missing.size()):
		build_now(missing[i])
	var freed := 0
	for room in _rooms.keys():
		if freed >= PER_FRAME:
			break
		if not _still_wanted(room, people):
			_free_room(room)
			freed += 1
	_update_shadows(people)


func _still_wanted(room: Vector3i, people: Array[Vector3]) -> bool:
	for pos in people:
		var here := HouseLayout.room_at(pos)
		var gap := Vector2i(absi(room.x - here.x), absi(room.y - here.y))
		var reach := FAR if room.z == here.z else (1 if absi(room.z - here.z) == 1 else -1)
		if maxi(gap.x, gap.y) <= reach:
			return true
	return false


func _free_room(room: Vector3i) -> void:
	_rooms[room].queue_free()
	_rooms.erase(room)
	_lamps.erase(room)
	_lamp_tubes.erase(room)
	_hums.erase(room)
	_shadow_rooms.erase(room)
	for id in _ladders.keys():
		var ladder: Variant = _ladders[id]
		if not is_instance_valid(ladder) or (ladder as Ladder).link.room == room:
			_ladders.erase(id)


## Shadows only for the lamps next to someone: they are the costly part.
func _update_shadows(people: Array[Vector3]) -> void:
	var want: Dictionary[Vector3i, bool] = {}
	if detailed:
		for pos in people:
			var here := HouseLayout.room_at(pos)
			for room in _lamps:
				if room.z == here.z and absi(room.x - here.x) + absi(room.y - here.y) <= 1:
					want[room] = true
	if want == _shadow_rooms:
		return
	_shadow_rooms = want
	for room in _lamps:
		_lamps[room].shadow_enabled = want.has(room)


func ladders() -> Array[Ladder]:
	var found: Array[Ladder] = []
	for ladder: Variant in _ladders.values():
		if is_instance_valid(ladder):
			found.append(ladder)
	return found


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


func _build_room(room: Vector3i) -> Node3D:
	var node := Node3D.new()
	node.position = HouseLayout.room_origin(room)
	var waterpark := layout.kind == HouseLayout.WATERPARK
	var look: Dictionary = looks_for(layout)[layout.themes[room]]
	var label := "%d/%d/%d" % [room.x, room.y, room.z]
	var rng := HouseLayout.stream(layout.seed_value, "decor/" + label)
	var web_rng := HouseLayout.stream(layout.seed_value, "webs/" + label)
	var batch := MeshBatch.new()
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	node.add_child(body)

	var r := HouseLayout.ROOM
	var h := HouseLayout.HEIGHT
	var slab := HouseLayout.SLAB
	var holes := layout.holes(room, size)
	var hall := layout.open_edge()
	var void_room := layout.voids.has(room)
	# The floor, with its holes; the ceiling under the floor above, with that floor's holes.
	# Waterpark slabs are grimier concrete (CR12); the hall floor is old tiles (CR14).
	if not void_room:
		_slab(batch, body, holes, -slab, 0.0, Color(0.32, 0.31, 0.29) if waterpark else Color(0.52, 0.50, 0.47), P.TILES if hall else P.PANEL, true)
	if room.z < HouseLayout.FLOORS - 1:
		var above := layout.holes(room + Vector3i(0, 0, 1), size)
		_slab(batch, null, above, h - slab - 0.04, h - slab, Color(0.38, 0.37, 0.35) if waterpark else Color(0.66, 0.65, 0.61), P.PANEL, false)
	else:
		batch.box(Vector3(r / 2, h + 0.1, r / 2), Vector3(r, 0.2, r), Color(0.38, 0.37, 0.35) if waterpark else Color(0.66, 0.65, 0.61), P.PANEL)
		_collide(body, Vector3(r / 2, h + 0.1, r / 2), Vector3(r, 0.2, r))
	if hall:
		_pool(node, room)
		# One steel column at every inner crossing of the grid, floor to roof.
		if room.x > 0 and room.y > 0:
			batch.box(Vector3(0, h / 2, 0), Vector3(0.34, h, 0.34), look.tint, P.METAL)
			_collide(body, Vector3(0, h / 2, 0), Vector3(0.34, h, 0.34))
	else:
		_balls_surface(node, room, holes)
		for x: float in [0.0, r]:
			for z: float in [0.0, r]:
				batch.box(Vector3(clampf(x, 0.09, r - 0.09), h / 2, clampf(z, 0.09, r - 0.09)), Vector3(0.18, h, 0.18), look.tint, P.PLAIN)
	for wall in 4:
		var neighbour := room + Vector3i(HouseLayout.STEPS[wall].x, HouseLayout.STEPS[wall].y, 0)
		if hall:
			if not HouseLayout.is_open(neighbour, size):
				_wall_box(batch, body, wall, r / 2, r, 0.0, h, WALL, look.wall, look.wp)
				var hall_link: Dictionary = layout.link_rooms.get(room, {})
				if rng.randf() < 0.4 and not void_room and not (not hall_link.is_empty() and hall_link.wall == wall) and not (room == layout.exit_room and wall == HouseLayout.NORTH):
					_hang_sign(node, wall, WATERPARK_SIGNS[rng.randi_range(0, WATERPARK_SIGNS.size() - 1)], room)
			elif not void_room and layout.voids.has(neighbour):
				_rail(batch, body, room, wall, look)
			continue
		if layout.has_door(room, neighbour, size):
			_build_opening(batch, body, wall, look)
		elif layout.is_net(room, wall, size):
			_build_net(node, batch, body, wall, look, room)
		else:
			_wall_box(batch, body, wall, r / 2, r, 0.0, h, WALL, look.wall, look.wp)
			var link: Dictionary = layout.link_rooms.get(room, {})
			var busy: bool = not link.is_empty() and link.wall == wall
			if rng.randf() < 0.5 and not busy and not (room == layout.exit_room and wall == HouseLayout.NORTH):
				var signs := WATERPARK_SIGNS if waterpark else SIGNS
				_hang_sign(node, wall, signs[rng.randi_range(0, signs.size() - 1)], room)

	for piece: Dictionary in layout.furniture[room]:
		var local: Vector3 = piece.pos - HouseLayout.room_origin(room)
		_collide_piece(body, piece, local)
		if piece.kind != &"hideout":
			# Waterpark tube slides carry their accent (blue / yellow / orange) from the theme (BR7).
			var accent: Color = look.get("slide", look.tint)
			var slide: bool = waterpark and piece.kind == &"tube"
			batch.at = Transform3D(Basis(Vector3.UP, piece.yaw), local)
			FurnitureModels.add(batch, piece.kind, accent if slide else look.tint, accent.darkened(0.35) if slide else look.other)
			batch.at = Transform3D.IDENTITY

	var gap := layout.gap_in(room, size)
	if not gap.is_empty():
		_lip(batch, gap.rect, true, gap.deadly)
	var link: Dictionary = layout.link_rooms.get(room, {})
	if not link.is_empty() and link.stage <= size:
		if link.room == room:
			if link.kind == HouseLayout.RAMP:
				_build_ramp(batch, body, link, look)
			else:
				var ladder := Ladder.new()
				ladder.setup(link)
				ladder.position -= node.position
				ladder.add_to_group(&"ladders")
				node.add_child(ladder)
				_ladders[link.id] = ladder
		else:
			_build_opening_above(batch, body, link, look)

	for vent: Dictionary in layout.vent_rooms.get(room, []):
		if vent.stage <= size:
			_build_vent(batch, body, vent, room)

	_hang_webs(node, room, web_rng)
	# Clutter sits at ball height; waterpark debris furniture covers the grime instead (CR12).
	if not waterpark:
		var clutter_rng := HouseLayout.stream(layout.seed_value, "clutter/" + label)
		var clutter_pieces: Array = layout.furniture[room].duplicate()
		for hole in holes:
			clutter_pieces.append({"pos": HouseLayout.room_origin(room) + Vector3(hole.get_center().x, 0, hole.get_center().y), "size": Vector3(hole.size.x + 0.6, 0.1, hole.size.y + 0.6)})
		Clutter.scatter(batch, clutter_rng, clutter_pieces, node.position, HouseLayout.BALLS - 0.03)

	# The hall (CR14): lamps only under a real ceiling, and big dim floods in the roof.
	var roof := room.z == HouseLayout.FLOORS - 1
	if hall and void_room and not roof:
		var bare := batch.commit()
		bare.layers = light_layer(room)
		node.add_child(bare)
		return node
	# Waterpark nights are dimmer and moodier: fewer lights work, and they burn lower (W5).
	var lit := rng.randf() > ((0.6 if roof else 0.5) if hall else (0.45 if waterpark else 0.12))
	var across := rng.randf() < 0.5
	var tube_glow := (0.9 if waterpark else 2.6) if lit else 0.12
	var ceiling := h - (slab + 0.04 if room.z < HouseLayout.FLOORS - 1 else 0.0)
	# Housing joins the room batch; the glowing tubes join theirs, so the whole
	# ceiling flickers at once and nothing can drop out behind a moving lamp.
	var turn := Basis.IDENTITY if across else Basis(Vector3.UP, PI / 2)
	batch.at = Transform3D(turn, Vector3(r / 2, ceiling, r / 2))
	batch.box(Vector3(0, -0.03, 0), Vector3(2.8, 0.06, 1.2), Color(0.8, 0.8, 0.78))
	batch.at = Transform3D.IDENTITY

	var lamp := AreaLight3D.new()
	lamp.area_size = Vector2(2.6, 1.0) if across else Vector2(1.0, 2.6)
	lamp.area_range = 9.0
	lamp.position = Vector3(r / 2, ceiling - 0.12, r / 2)
	lamp.rotation.x = -PI / 2
	lamp.light_color = look.lamp
	lamp.light_energy = (rng.randf_range(2.0, 3.5) if waterpark else rng.randf_range(7.5, 9.5)) if lit else 1.0
	if hall and roof:
		lamp.area_range = 17.0
		lamp.light_energy = rng.randf_range(5.0, 7.0) if lit else 0.0
	lamp.light_cull_mask = light_layer(room) | MOVING_LAYER
	lamp.shadow_bias = 0.15
	lamp.shadow_normal_bias = 2.5
	# Shafts of light hanging under each strip, and plenty of bounce.
	lamp.light_volumetric_fog_energy = 0.4 if waterpark else 0.9
	lamp.light_indirect_energy = 0.6 if waterpark else 1.25
	# A wide blur is a wide penumbra to compute; 0.8 reads the same under fog.
	lamp.shadow_blur = 0.8
	lamp.set_meta(&"energy", lamp.light_energy)
	lamp.set_meta(&"flicker", rng.randf_range(0.0, TAU))
	if hall and not lit:
		# A dead lamp in the hall gives no light at all.
		lamp.free()
	else:
		_lamps[room] = lamp
		node.add_child(lamp)
	if lit:
		var hum := Sound.loop_on(node, &"hum", -19.0, 7.5)
		hum.position = lamp.position
		_hums[room] = hum

	var tubes := MeshBatch.new()
	tubes.at = Transform3D(turn, Vector3(r / 2, ceiling, r / 2))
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


const DUCT := Color(0.56, 0.58, 0.6)


## A vent's part in one room: a metal duct along the foot of a wall, or a
## shaft up a corner, with its grate hanging open. Thin plates, so it can be
## seen from inside as well as out.
func _build_vent(batch: MeshBatch, body: StaticBody3D, vent: Dictionary, room: Vector3i) -> void:
	var t := 0.04
	var o0 := 0.13
	var o1 := 0.12 + HouseLayout.VENT_SIZE
	var y0 := HouseLayout.VENT_Y - 0.04
	var y1 := HouseLayout.VENT_Y + 0.86
	if vent.kind == HouseLayout.VENT:
		var rooms: Array = vent.rooms
		var wall: int = vent.wall if room == rooms[0] else (vent.wall + 2) % 4
		var a0 := 2.55
		var a1 := 5.45
		_plate(batch, wall, a0, a1, o0, o1, y0, y0 + t)
		_plate(batch, wall, a0, a1, o0, o1, y1 - t, y1)
		# Wall side, open where the duct goes through the wall.
		_plate(batch, wall, a0, 4.58, o0, o0 + t, y0, y1)
		_plate(batch, wall, 5.42, a1, o0, o0 + t, y0, y1)
		# Room side, open at the grate.
		_plate(batch, wall, a0, 2.6, o1 - t, o1, y0, y1)
		_plate(batch, wall, 3.4, a1, o1 - t, o1, y0, y1)
		_plate(batch, wall, a0, a0 + t, o0, o1, y0, y1)
		_plate(batch, wall, a1 - t, a1, o0, o1, y0, y1)
		# Through the wall (or netting) to the wall line: each room builds its half.
		_plate(batch, wall, 4.58, 5.42, -0.01, o0, y0, y0 + t)
		_plate(batch, wall, 4.58, 5.42, -0.01, o0, y1 - t, y1)
		_plate(batch, wall, 4.58, 4.62, -0.01, o0, y0, y1)
		_plate(batch, wall, 5.38, 5.42, -0.01, o0, y0, y1)
		_seams(batch, wall, a0, a1, o1, y0, y1)
		_grate(batch, wall, 2.6, o1, 1.0)
		var centre := HouseLayout.wall_point(wall, 4.0, (o0 + o1) / 2.0) + Vector3(0, (y0 + y1) / 2.0, 0)
		var across := wall == HouseLayout.NORTH or wall == HouseLayout.SOUTH
		_collide(body, centre, Vector3(a1 - a0, y1 - y0, o1 - o0) if across else Vector3(o1 - o0, y1 - y0, a1 - a0))
		return
	var wall: int = vent.wall
	var along := HouseLayout.vent_along(vent)
	var b0 := along - HouseLayout.VENT_SIZE / 2.0
	var b1 := along + HouseLayout.VENT_SIZE / 2.0
	var lower: bool = room == (vent.rooms as Array)[0]
	var top := HouseLayout.HEIGHT if lower else y1
	if lower:
		_plate(batch, wall, b0, b1, o0, o1, y0, y0 + t)
	else:
		_plate(batch, wall, b0, b1, o0, o1, y1 - t, y1)
	_plate(batch, wall, b0, b1, o0, o0 + t, y0 if lower else 0.0, top)
	_plate(batch, wall, b0, b0 + t, o0, o1, y0 if lower else 0.0, top)
	_plate(batch, wall, b1 - t, b1, o0, o1, y0 if lower else 0.0, top)
	# The room side: open at the grate, solid above it.
	if lower:
		_plate(batch, wall, b0, b1, o1 - t, o1, y1, top)
	_plate(batch, wall, b0, b0 + 0.05, o1 - t, o1, y0, y1)
	_plate(batch, wall, b1 - 0.05, b1, o1 - t, o1, y0, y1)
	var hinge := b1 - 0.05 if along < HouseLayout.ROOM / 2.0 else b0 + 0.05
	_grate(batch, wall, hinge, o1, 1.0 if hinge < along else -1.0)
	var centre := HouseLayout.wall_point(wall, along, (o0 + o1) / 2.0) + Vector3(0, ((y0 if lower else 0.0) + top) / 2.0, 0)
	_collide(body, centre, Vector3(HouseLayout.VENT_SIZE, top - (y0 if lower else 0.0), HouseLayout.VENT_SIZE))


## A box given by ranges along and out from a wall, and in height.
## A steel railing along the edge of a balcony over the atrium (CR14), open in
## front of a slide's mouth; you cannot climb it (it collides higher than it looks).
func _rail(batch: MeshBatch, body: StaticBody3D, room: Vector3i, wall: int, look: Dictionary) -> void:
	var r := HouseLayout.ROOM
	var cuts: Array[Vector2] = []
	for slide in layout.slides:
		if slide.start == room and slide.wall == wall:
			var local: Vector3 = (slide.path as PackedVector3Array)[0] - HouseLayout.room_origin(room)
			var along := local.x if wall == HouseLayout.NORTH or wall == HouseLayout.SOUTH else local.z
			cuts.append(Vector2(along - 1.0, along + 1.0))
	var from := 0.0
	var spans: Array[Vector2] = []
	cuts.sort()
	for cut in cuts:
		spans.append(Vector2(from, cut.x))
		from = cut.y
	spans.append(Vector2(from, r))
	var steel: Color = look.tint
	for span in spans:
		if span.y - span.x < 0.1:
			continue
		var mid := (span.x + span.y) / 2.0
		var length := span.y - span.x
		for y: float in [1.06, 0.58]:
			var at := HouseLayout.wall_point(wall, mid, 0.1) + Vector3(0, y, 0)
			batch.box(at, Vector3(length, 0.06, 0.06) if wall == HouseLayout.NORTH or wall == HouseLayout.SOUTH else Vector3(0.06, 0.06, length), steel, P.METAL)
		var plate := HouseLayout.wall_point(wall, mid, 0.1) + Vector3(0, 0.08, 0)
		batch.box(plate, Vector3(length, 0.16, 0.04) if wall == HouseLayout.NORTH or wall == HouseLayout.SOUTH else Vector3(0.04, 0.16, length), steel.darkened(0.3), P.METAL)
		var posts := maxi(1, int(length / 1.6))
		for k in posts + 1:
			var post := HouseLayout.wall_point(wall, span.x + length * k / posts, 0.1) + Vector3(0, 0.55, 0)
			batch.box(post, Vector3(0.07, 1.1, 0.07), steel, P.METAL)
	_collide(body, HouseLayout.wall_point(wall, r / 2.0, 0.08) + Vector3(0, 0.8, 0),
		Vector3(r, 1.6, 0.1) if wall == HouseLayout.NORTH or wall == HouseLayout.SOUTH else Vector3(0.1, 1.6, r))


## A splash pool where a slide comes out (CR14): dark water in a tiled basin; dry and
## full of junk under the jammed slide.
func _pool(node: Node3D, room: Vector3i) -> void:
	if not layout.pools.has(room):
		return
	var rect: Rect2 = layout.pools[room]
	var wet := true
	for slide in layout.slides:
		if slide.kind != WaterHall.OK and HouseLayout.room_at(WaterHall.landing(slide)) == room:
			wet = false
	var batch := MeshBatch.new()
	var centre := Vector3(rect.get_center().x, 0.0, rect.get_center().y)
	for side in 4:
		var dir := Vector3(HouseLayout.STEPS[side].x, 0, HouseLayout.STEPS[side].y)
		var half := Vector3(rect.size.x, 0, rect.size.y) / 2.0
		var edge := centre + dir * (absf(dir.x) * half.x + absf(dir.z) * half.z)
		var size := Vector3(0.18, 0.03, rect.size.y + 0.18) if absf(dir.x) > 0.5 else Vector3(rect.size.x + 0.18, 0.03, 0.18)
		batch.box(edge + Vector3(0, 0.015, 0), size, Color(0.62, 0.66, 0.66), P.TILES)
	if not wet:
		var rng := HouseLayout.stream(layout.seed_value, "pool/%d/%d" % [room.x, room.y])
		for k in 5:
			batch.box(centre + Vector3(rng.randf_range(-1.2, 1.2), 0.08, rng.randf_range(-1.0, 1.0)), Vector3(rng.randf_range(0.2, 0.6), 0.16, rng.randf_range(0.2, 0.5)), Color(0.20, 0.19, 0.17), P.PLAIN)
	var rim := batch.commit()
	rim.layers = light_layer(room)
	node.add_child(rim)
	if wet:
		var water := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = rect.size
		water.mesh = plane
		water.position = centre + Vector3(0, 0.04, 0)
		var look := StandardMaterial3D.new()
		look.albedo_color = Color(0.03, 0.09, 0.10, 0.86)
		look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		look.roughness = 0.04
		look.metallic_specular = 0.9
		water.material_override = look
		water.layers = light_layer(room)
		node.add_child(water)


func _plate(batch: MeshBatch, wall: int, a0: float, a1: float, o0: float, o1: float, y0: float, y1: float) -> void:
	var centre := HouseLayout.wall_point(wall, (a0 + a1) / 2.0, (o0 + o1) / 2.0) + Vector3(0, (y0 + y1) / 2.0, 0)
	var across := wall == HouseLayout.NORTH or wall == HouseLayout.SOUTH
	batch.box(centre, Vector3(a1 - a0, y1 - y0, o1 - o0) if across else Vector3(o1 - o0, y1 - y0, a1 - a0), DUCT, P.METAL)


## Folded seams round the duct every 0.6 m.
func _seams(batch: MeshBatch, wall: int, a0: float, a1: float, o1: float, y0: float, y1: float) -> void:
	var a := a0 + 0.6
	while a < a1 - 0.2:
		if absf(a - 3.0) > 0.45:
			_plate(batch, wall, a - 0.02, a + 0.02, o1, o1 + 0.015, y0, y1)
		_plate(batch, wall, a - 0.02, a + 0.02, 0.13, o1, y1, y1 + 0.015)
		a += 0.6


## The grate, hanging open on its hinge: a frame with slats.
func _grate(batch: MeshBatch, wall: int, hinge: float, off: float, side: float) -> void:
	var inward := HouseLayout.facing(HouseLayout.wall_yaw(wall))
	var along_dir := (HouseLayout.wall_point(wall, 1.0, 0.0) - HouseLayout.wall_point(wall, 0.0, 0.0)).normalized()
	var pivot := HouseLayout.wall_point(wall, hinge, off) + Vector3(0, HouseLayout.VENT_Y, 0)
	# Swung open into the room, folded back away from the opening.
	var swing := (inward - along_dir * side * 0.35).normalized()
	var yaw := atan2(swing.x, swing.z)
	var turn := Basis(Vector3.UP, yaw)
	var frame := Color(0.5, 0.52, 0.55)
	for k in 2:
		batch.add(&"box", Transform3D(turn * Basis.from_scale(Vector3(0.03, 0.82, 0.04)), pivot + swing * (0.02 + k * 0.76) + Vector3(0, 0.41, 0)), frame, P.METAL)
	for i in 7:
		var y := 0.06 + i * 0.12
		batch.add(&"box", Transform3D(turn * Basis.from_scale(Vector3(0.02, 0.035, 0.78)), pivot + swing * 0.39 + Vector3(0, y, 0)), frame, P.METAL)


## A horizontal slab over the room, with rectangular holes cut out of it.
func _slab(batch: MeshBatch, body: StaticBody3D, holes: Array[Rect2], y0: float, y1: float, color: Color, pattern: int, collide: bool) -> void:
	var r := HouseLayout.ROOM
	var xs: Array[float] = [0.0, r]
	var zs: Array[float] = [0.0, r]
	for hole in holes:
		for x: float in [hole.position.x, hole.end.x]:
			if x > 0.0 and x < r and not xs.has(x):
				xs.append(x)
		for z: float in [hole.position.y, hole.end.y]:
			if z > 0.0 and z < r and not zs.has(z):
				zs.append(z)
	xs.sort()
	zs.sort()
	for j in zs.size() - 1:
		var run_start := -1
		for i in xs.size():
			var solid := false
			if i < xs.size() - 1:
				var middle := Vector2((xs[i] + xs[i + 1]) / 2.0, (zs[j] + zs[j + 1]) / 2.0)
				solid = not holes.any(func(hole: Rect2) -> bool: return hole.has_point(middle))
			if solid and run_start < 0:
				run_start = i
			elif not solid and run_start >= 0:
				var centre := Vector3((xs[run_start] + xs[i]) / 2.0, (y0 + y1) / 2.0, (zs[j] + zs[j + 1]) / 2.0)
				var extent := Vector3(xs[i] - xs[run_start], y1 - y0, zs[j + 1] - zs[j])
				batch.box(centre, extent, color, pattern as P)
				if collide and body:
					_collide(body, centre, extent)
				run_start = -1


## The flat stand-in for the balls over this room's floor, holes left open.
func _balls_surface(node: Node3D, room: Vector3i, holes: Array[Rect2]) -> void:
	var r := HouseLayout.ROOM
	var y := HouseLayout.BALLS - 0.14
	var xs: Array[float] = [0.0, r]
	var zs: Array[float] = [0.0, r]
	for hole in holes:
		xs.append_array([clampf(hole.position.x, 0.0, r), clampf(hole.end.x, 0.0, r)])
		zs.append_array([clampf(hole.position.y, 0.0, r), clampf(hole.end.y, 0.0, r)])
	xs.sort()
	zs.sort()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	var any := false
	for j in zs.size() - 1:
		for i in xs.size() - 1:
			if xs[i + 1] - xs[i] < 0.001 or zs[j + 1] - zs[j] < 0.001:
				continue
			var middle := Vector2((xs[i] + xs[i + 1]) / 2.0, (zs[j] + zs[j + 1]) / 2.0)
			if holes.any(func(hole: Rect2) -> bool: return hole.grow(0.05).has_point(middle)):
				continue
			var a := Vector3(xs[i], y, zs[j])
			var b := Vector3(xs[i + 1], y, zs[j])
			var c := Vector3(xs[i + 1], y, zs[j + 1])
			var d := Vector3(xs[i], y, zs[j + 1])
			for v: Vector3 in [a, b, c, a, c, d]:
				tool.add_vertex(v)
			any = true
	if not any:
		return
	var surface := MeshInstance3D.new()
	surface.mesh = tool.commit()
	surface.material_override = _seas[room.z]
	surface.layers = light_layer(room) | MOVING_LAYER
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(surface)


## A padded lip round a hole, with faded warning stripes on a gap.
func _lip(batch: MeshBatch, rect: Rect2, striped: bool, deep := false) -> void:
	var y := HouseLayout.BALLS + 0.02
	var edges := [
		[Vector3(rect.get_center().x, y, rect.position.y - 0.12), Vector3(rect.size.x + 0.5, 0.15, 0.25), true],
		[Vector3(rect.get_center().x, y, rect.end.y + 0.12), Vector3(rect.size.x + 0.5, 0.15, 0.25), true],
		[Vector3(rect.position.x - 0.12, y, rect.get_center().y), Vector3(0.25, 0.15, rect.size.y), false],
		[Vector3(rect.end.x + 0.12, y, rect.get_center().y), Vector3(0.25, 0.15, rect.size.y), false],
	]
	for edge: Array in edges:
		var centre: Vector3 = edge[0]
		var extent: Vector3 = edge[1]
		batch.cushion(centre, extent, 0.05, Color(0.5, 0.48, 0.44))
		if not striped:
			continue
		# Stripes along the top of the lip, worn pale with years of feet.
		var length: float = extent.x if edge[2] else extent.z
		var count := int(length / 0.3)
		for i in count:
			var t := (i + 0.5) / count - 0.5
			var at: Vector3 = centre + (Vector3(t * length, 0.08, 0) if edge[2] else Vector3(0, 0.08, t * length))
			var piece: Vector3 = Vector3(0.15, 0.01, 0.2) if edge[2] else Vector3(0.2, 0.01, 0.15)
			batch.box(at, piece, (STRIPE if i % 2 == 0 else STRIPE_DARK).lerp(Color(0.6, 0.58, 0.5), 0.3))
	# The walls of the hole itself, so it reads as a hole and not a missing floor.
	var depth := 1.2 if deep else HouseLayout.SLAB + 0.04
	for side: Array in [[Vector3(rect.get_center().x, -depth / 2.0, rect.position.y), Vector3(rect.size.x, depth, 0.04)],
			[Vector3(rect.get_center().x, -depth / 2.0, rect.end.y), Vector3(rect.size.x, depth, 0.04)],
			[Vector3(rect.position.x, -depth / 2.0, rect.get_center().y), Vector3(0.04, depth, rect.size.y)],
			[Vector3(rect.end.x, -depth / 2.0, rect.get_center().y), Vector3(0.04, depth, rect.size.y)]]:
		batch.box(side[0], side[1], Color(0.18, 0.17, 0.16), P.PANEL)


## A ramp up one wall to the floor above: a ribbed padded slope and a landing.
func _build_ramp(batch: MeshBatch, body: StaticBody3D, link: Dictionary, look: Dictionary) -> void:
	var h := HouseLayout.HEIGHT
	var w := HouseLayout.RAMP_WIDTH
	var foot := HouseLayout.RAMP_FOOT
	var top := HouseLayout.RAMP_TOP
	var end := HouseLayout.RAMP_END
	var points := PackedVector3Array()
	for off: float in [0.1, w]:
		points.append(HouseLayout.ramp_point(link, foot, off))
		points.append(HouseLayout.ramp_point(link, top, off) + Vector3(0, h, 0))
		points.append(HouseLayout.ramp_point(link, end, off) + Vector3(0, h, 0))
		points.append(HouseLayout.ramp_point(link, end, off))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	# Slope: a thick board tilted between foot and top.
	var a := HouseLayout.ramp_point(link, foot, w / 2.0 + 0.05)
	var b := HouseLayout.ramp_point(link, top, w / 2.0 + 0.05) + Vector3(0, h, 0)
	var run := b - a
	var along := run.normalized()
	var side := along.cross(Vector3.UP).normalized()
	var up := side.cross(along).normalized()
	var board := Basis(along, up, side)
	batch.add(&"box", Transform3D(board * Basis.from_scale(Vector3(run.length(), 0.12, w - 0.1)), (a + b) / 2.0 - up * 0.06), look.tint, P.VINYL)
	for i in 9:
		var t := (i + 0.5) / 9.0
		batch.add(&"box", Transform3D(board * Basis.from_scale(Vector3(0.06, 0.04, w - 0.3)), a.lerp(b, t) + up * 0.01), look.other)
	# Landing at the top, and a padded skirt down the open side.
	var land := HouseLayout.ramp_point(link, (top + end) / 2.0, w / 2.0 + 0.05)
	var land_size := HouseLayout.ramp_rect(link, top, end, 0.1, w).size
	batch.box(land + Vector3(0, h - 0.06, 0), Vector3(land_size.x, 0.12, land_size.y), look.tint, P.VINYL)
	var skirt_mid := HouseLayout.ramp_point(link, (foot + end) / 2.0, w)
	var skirt := HouseLayout.ramp_rect(link, foot, end, w - 0.04, w).size
	batch.box(skirt_mid + Vector3(0, h * 0.35, 0), Vector3(maxf(skirt.x, 0.04), h * 0.7, maxf(skirt.y, 0.04)), look.wall.darkened(0.25), P.PANEL)
	for t: float in [0.35, 0.7]:
		var post := HouseLayout.ramp_point(link, lerpf(foot, end, t), w - 0.1)
		var post_h := HouseLayout.ramp_height(lerpf(foot, end, t))
		batch.box(post + Vector3(0, post_h / 2.0, 0), Vector3(0.14, post_h, 0.14), look.other)


## The open side of a ramp, a ladder hatch or a climbing net, seen from the floor above.
func _build_opening_above(batch: MeshBatch, body: StaticBody3D, link: Dictionary, look: Dictionary) -> void:
	var hole := HouseLayout.link_hole(link)
	if link.kind != HouseLayout.RAMP:
		_lip(batch, hole, false)
		return
	# Guard rail along the open edge, leaving the landing end free to step on.
	var foot := HouseLayout.RAMP_FOOT
	var top := HouseLayout.RAMP_TOP
	var w := HouseLayout.RAMP_WIDTH
	var rails := [HouseLayout.ramp_rect(link, foot, top - 0.4, w, w + 0.08), HouseLayout.ramp_rect(link, foot - 0.08, foot, 0.1, w + 0.08)]
	for rail: Rect2 in rails:
		var centre := Vector3(rail.get_center().x, 0.5, rail.get_center().y)
		var extent := Vector3(maxf(rail.size.x, 0.08), 1.0, maxf(rail.size.y, 0.08))
		batch.cushion(centre, extent, 0.03, look.other)
		_collide(body, centre, extent)


func _collide_piece(body: StaticBody3D, piece: Dictionary, local: Vector3) -> void:
	var s: Vector3 = piece.size
	var turn := Basis(Vector3.UP, piece.yaw)
	var model: Vector3 = HouseLayout.PIECES[piece.kind]
	match piece.kind:
		&"tunnel", &"pipe":
			# Two side walls and a roof: only someone crouching gets through.
			for z: float in [-1.0, 1.0]:
				_collide(body, local + turn * Vector3(0, 0.55, z * (model.z / 2.0 - 0.07)), (turn * Vector3(model.x, 1.1, 0.14)).abs())
			_collide(body, local + turn * Vector3(0, model.y - 0.1, 0), (turn * Vector3(model.x, 0.2, model.z)).abs())
		&"cubes":
			_collide(body, local + turn * Vector3(-0.45, 0.325, 0), (turn * Vector3(0.9, 0.65, model.z)).abs())
			_collide(body, local + turn * Vector3(0.45, 0.65, 0), (turn * Vector3(0.9, 1.3, model.z)).abs())
		&"steps":
			for i in 3:
				var tall := model.y * (1.0 - 0.27 * i)
				_collide(body, local + turn * Vector3(-0.7 + i * 0.7, tall / 2.0, 0), (turn * Vector3(0.7, tall, model.z)).abs())
		&"slide":
			_collide(body, local + turn * Vector3(-0.75, 1.1, 0), (turn * Vector3(0.7, 2.2, model.z)).abs())
			_collide(body, local + turn * Vector3(-0.75, 0.55, 0.72), (turn * Vector3(0.7, 1.1, 0.4)).abs())
			_collide(body, local + turn * Vector3(0.45, 0.6, 0), (turn * Vector3(1.5, 1.2, model.z)).abs())
		_:
			_collide(body, local + Vector3(0, s.y / 2, 0), s)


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


func _build_opening(batch: MeshBatch, body: StaticBody3D, wall: int, look: Dictionary) -> void:
	var r := HouseLayout.ROOM
	var gap := HouseLayout.DOOR_WIDTH
	var top := HouseLayout.DOOR_HEIGHT
	var side := (r - gap) / 2.0
	for along: float in [side / 2.0, r - side / 2.0]:
		_wall_box(batch, body, wall, along, side, 0.0, HouseLayout.HEIGHT, WALL, look.wall, look.wp)
	_wall_box(batch, body, wall, r / 2, gap, top, HouseLayout.HEIGHT, WALL, look.wall, look.wp)
	# Padding round the edge.
	batch.at = Transform3D(Basis(Vector3.UP, HouseLayout.wall_yaw(wall)), HouseLayout.wall_point(wall, r / 2, 0.0))
	for x: float in [-gap / 2, gap / 2]:
		batch.cushion(Vector3(x, top / 2, 0.06), Vector3(0.2, top + 0.1, 0.24), 0.08, look.tint)
	batch.cushion(Vector3(0, top, 0.06), Vector3(gap + 0.2, 0.2, 0.24), 0.08, look.other)
	batch.at = Transform3D.IDENTITY


func _build_net(node: Node3D, batch: MeshBatch, body: StaticBody3D, wall: int, look: Dictionary, room: Vector3i) -> void:
	var r := HouseLayout.ROOM
	var h := HouseLayout.HEIGHT
	var across := wall == HouseLayout.NORTH or wall == HouseLayout.SOUTH
	_collide(body, HouseLayout.wall_point(wall, r / 2, WALL / 2) + Vector3(0, h / 2, 0),
		Vector3(r, h, WALL) if across else Vector3(WALL, h, r))
	batch.at = Transform3D(Basis(Vector3.UP, HouseLayout.wall_yaw(wall)), HouseLayout.wall_point(wall, r / 2, 0.0))
	for y: float in [0.78, h - 0.14]:
		# The padded rail stops where a duct passes through the netting, or
		# it pokes into the duct. Only the low rail (0.78) is near a duct.
		var spans: Array = [[0.0, r]]
		if y < 1.2:
			for cut: Vector2 in _rail_cuts(wall, room):
				var next_spans: Array = []
				for span: Array in spans:
					if cut.x > span[0] and cut.y < span[1]:
						if cut.x > span[0] + 0.05:
							next_spans.append([span[0], cut.x])
						if cut.y < span[1] - 0.05:
							next_spans.append([cut.y, span[1]])
					else:
						next_spans.append(span)
				spans = next_spans
		for span: Array in spans:
			var length: float = span[1] - span[0]
			if length > 0.1:
				batch.add(&"cylinder", Transform3D(Basis(Vector3.BACK, PI / 2) * Basis.from_scale(Vector3(0.2, length, 0.2)), Vector3((span[0] + span[1]) / 2.0, y, 0.02)), look.other)
	batch.at = Transform3D.IDENTITY
	# One net between two rooms is enough.
	var next := Vector3i(HouseLayout.STEPS[wall].x, HouseLayout.STEPS[wall].y, 0)
	if (next.x < 0 or next.y < 0) and HouseLayout.is_open(room + next, size):
		return
	var quad := QuadMesh.new()
	quad.size = Vector2(r, h - 0.8)
	quad.material = _net
	var net := MeshInstance3D.new()
	net.mesh = quad
	net.position = HouseLayout.wall_point(wall, r / 2, 0.02) + Vector3(0, 0.8 + (h - 0.8) / 2, 0)
	net.rotation.y = HouseLayout.wall_yaw(wall)
	net.layers = ALL_LAYERS
	net.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(net)


## Along-the-wall spans where a duct crosses this netting wall, so the padded
## rail can stop short of them. A duct runs 2.5 to 5.5 along the wall it
## passes through (see HouseLayout.vent_rect); a shaft stands at its corner.
func _rail_cuts(wall: int, room: Vector3i) -> Array[Vector2]:
	var found: Array[Vector2] = []
	for vent: Dictionary in layout.vent_rooms.get(room, []):
		if vent.stage > size:
			continue
		var rooms: Array = vent.rooms
		var crosses: int = 0
		if vent.kind == HouseLayout.VENT:
			# The duct passes through `vent.wall` from one room to the next.
			var duct_wall: int = vent.wall if room == rooms[0] else (vent.wall + 2) % 4
			crosses = 1 if duct_wall == wall else 0
		else:
			# A shaft stands in a corner of this room; its column can meet the wall.
			crosses = 1 if vent.wall == wall else 0
		if crosses == 0:
			continue
		var a0 := 2.5 if vent.kind == HouseLayout.VENT else HouseLayout.vent_along(vent) - HouseLayout.VENT_SIZE / 2.0
		var a1 := 5.5 if vent.kind == HouseLayout.VENT else HouseLayout.vent_along(vent) + HouseLayout.VENT_SIZE / 2.0
		found.append(Vector2(a0, a1))
	return found


## Pillars and lights repeating into the fog on every floor, with balls at the bottom.
func _build_beyond() -> void:
	var h := HouseLayout.HEIGHT
	var floors := HouseLayout.FLOORS
	# Waterpark beyond: dark steel pillars, dim panels, black water and blackness (CR12).
	var waterpark := layout.kind == HouseLayout.WATERPARK
	var pillar := MeshBatch.new()
	pillar.box(Vector3(0, h * floors / 2.0, 0), Vector3(0.36, h * floors, 0.36), Color(0.24, 0.25, 0.27) if waterpark else Color(0.62, 0.58, 0.48), P.METAL if waterpark else P.VINYL)
	var panel := MeshBatch.new()
	for level in floors:
		_light_panel(panel, Vector3(0, h * (level + 1), 0), true, Color(0.5, 0.58, 0.66) if waterpark else Color(1.0, 0.95, 0.84), 0.5 if waterpark else 1.5)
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
	# Balls out to the horizon round the house, at floor 1.
	var sea_y := HouseLayout.BALLS - 0.14
	var inner := size * r
	var outer := (size + BEYOND) * r
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	for band: Rect2 in [Rect2(-BEYOND * r, -BEYOND * r, outer + BEYOND * r, BEYOND * r), Rect2(-BEYOND * r, inner, outer + BEYOND * r, BEYOND * r),
			Rect2(-BEYOND * r, 0, BEYOND * r, inner), Rect2(inner, 0, BEYOND * r, inner)]:
		var a := Vector3(band.position.x, sea_y, band.position.y)
		var b := Vector3(band.end.x, sea_y, band.position.y)
		var c := Vector3(band.end.x, sea_y, band.end.y)
		var d := Vector3(band.position.x, sea_y, band.end.y)
		for v: Vector3 in [a, b, c, a, c, d]:
			tool.add_vertex(v)
	var sea := MeshInstance3D.new()
	sea.mesh = tool.commit()
	sea.material_override = _seas[0]
	sea.layers = ALL_LAYERS
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)
	# Past the last pillar, plain haze instead of nothing.
	var shell := BoxMesh.new()
	shell.flip_faces = true
	shell.size = Vector3(span, h * floors + 30.0, span)
	var haze := StandardMaterial3D.new()
	haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	haze.albedo_color = Color(0.06, 0.07, 0.08) if waterpark else Color(0.21, 0.22, 0.22)
	shell.material = haze
	var horizon := MeshInstance3D.new()
	horizon.mesh = shell
	horizon.position = Vector3(size * r / 2, h * floors / 2.0 - 8.0, size * r / 2)
	horizon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	horizon.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(horizon)
	var roof := MeshBatch.new()
	roof.box(Vector3(size * r / 2, h * floors + 0.35, size * r / 2), Vector3(span, 0.2, span), Color(0.22, 0.22, 0.23) if waterpark else Color(0.60, 0.59, 0.55), P.PANEL)
	var mesh := roof.commit()
	mesh.layers = ALL_LAYERS
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)


func _light_panel(batch: MeshBatch, at: Vector3, across: bool, color: Color, glow: float) -> void:
	var turn := Basis.IDENTITY if across else Basis(Vector3.UP, PI / 2)
	batch.at = Transform3D(turn, at)
	batch.box(Vector3(0, -0.03, 0), Vector3(2.8, 0.06, 1.2), Color(0.8, 0.8, 0.78))
	for side: float in [-0.28, 0.28]:
		batch.add(&"cylinder", Transform3D(Basis(Vector3.BACK, PI / 2) * Basis.from_scale(Vector3(0.09, 2.5, 0.09)),
			Vector3(0, -0.1, side)), color, P.PLAIN, glow)
	batch.at = Transform3D.IDENTITY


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
func _hang_webs(node: Node3D, room: Vector3i, rng: RandomNumberGenerator) -> void:
	var r := HouseLayout.ROOM
	var h := HouseLayout.HEIGHT - (HouseLayout.SLAB + 0.04 if room.z < HouseLayout.FLOORS - 1 else 0.0)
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


func _web_sheet(sheet_size: float) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(sheet_size, sheet_size)
	quad.material = _cobweb_mat
	var web := MeshInstance3D.new()
	web.mesh = quad
	web.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return web


func _hang_sign(node: Node3D, wall: int, text: String, room: Vector3i) -> void:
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
