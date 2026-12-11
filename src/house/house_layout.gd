class_name HouseLayout
extends RefCounted
## The endless pit as data: rooms, openings, ball colours and soft-play furniture, from a seed.
## It only ever grows during a run, so recorded routes always stay walkable.

const ROOM := 8.0
const HEIGHT := 4.2
## The upper level: rooms whose floor stands at this height, over the pit floor.
const DECK := 2.1
const DOOR_WIDTH := 2.6
const DOOR_HEIGHT := 2.9
## Nights upper rooms begin to appear. From night 4, whole rooms are raised.
const UPPER_FROM := 4
## The chance a room is raised to the upper level.
const UPPER_CHANCE := 0.35
## Height of the ball surface above the floor people walk on.
const BALLS := 0.55
const CORE := 4
const MAX := 6
const LOOP_CHANCE := 0.6
const HIDEOUT_CHANCE := 0.6
const NET_CHANCE := 0.5

## Named for the balls that fill them.
const THEMES: Array[StringName] = [
	&"rainbow", &"lemon", &"ocean", &"mint", &"rose",
	&"bone", &"midnight", &"tangerine", &"violet",
]

## Soft-play sizes before rotation: width along the wall, height, depth.
const PIECES := {
	&"hideout": Vector3(1.6, 1.9, 1.1),
	&"block": Vector3(1.9, 1.2, 1.0),
	&"steps": Vector3(2.1, 1.35, 1.1),
	&"roller": Vector3(2.1, 1.15, 0.95),
	&"dome": Vector3(1.6, 1.15, 1.1),
	&"column": Vector3(0.9, 4.2, 0.9),
	&"slide": Vector3(2.2, 2.7, 1.05),
	&"climb": Vector3(2.0, DECK, 1.5),
	&"bags": Vector3(1.9, 3.0, 0.8),
	&"island": Vector3(1.7, 1.0, 1.7),
}
const LOW: Array[StringName] = [&"block", &"steps", &"roller", &"dome"]
const TALL: Array[StringName] = [&"column", &"slide", &"bags"]
const CENTRE: Array[StringName] = [&"column", &"island", &"island"]

const NORTH := 0
const EAST := 1
const SOUTH := 2
const WEST := 3
const STEPS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

var seed_value: int
var exit_room: Vector2i
## Room -> deck floor: 0 is the pit floor, MEZZ is the upper level.
var levels: Dictionary[Vector2i, float] = {}
## Vector4i(ax, ay, bx, by), smaller room first -> house size at which it opens.
var doors: Dictionary[Vector4i, int] = {}
var themes: Dictionary[Vector2i, StringName] = {}
## Vector2i -> Array of {kind, pos, size, yaw, wall, corner, tall, id}
var furniture: Dictionary[Vector2i, Array] = {}


static func size_for_night(night: int) -> int:
	if night <= 2:
		return 4
	return 5 if night <= 4 else 6


## A random stream of its own for each decision, so systems never disturb each other.
static func stream(seed_in: int, label: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d/%s" % [seed_in, label])
	return rng


static func room_origin(room: Vector2i) -> Vector3:
	return Vector3(room.x * ROOM, 0.0, room.y * ROOM)


static func room_floor(room: Vector2i, layout: HouseLayout) -> float:
	return layout.levels.get(room, 0.0)


static func room_centre(room: Vector2i) -> Vector3:
	return room_origin(room) + Vector3(ROOM / 2.0, 0.0, ROOM / 2.0)


static func room_at(pos: Vector3) -> Vector2i:
	return Vector2i(floori(pos.x / ROOM), floori(pos.z / ROOM))


static func hideout_id(room: Vector2i, corner: int) -> int:
	return (room.y * MAX + room.x) * 4 + corner


## Yaw that turns a +Z facing model to face into the room from a wall.
static func wall_yaw(wall: int) -> float:
	return [0.0, -PI / 2.0, PI, PI / 2.0][wall]


static func facing(yaw: float) -> Vector3:
	return Vector3(sin(yaw), 0.0, cos(yaw))


## Local position against a wall: `along` runs east or south, `off` runs into the room.
static func wall_point(wall: int, along: float, off: float) -> Vector3:
	match wall:
		NORTH: return Vector3(along, 0.0, off)
		EAST: return Vector3(ROOM - off, 0.0, along)
		SOUTH: return Vector3(along, 0.0, ROOM - off)
		_: return Vector3(off, 0.0, along)


static func floors_for_night(night: int) -> int:
	return 1 if night < UPPER_FROM else 2


static func generate(seed_in: int, night := 1) -> HouseLayout:
	var layout := HouseLayout.new()
	layout.seed_value = seed_in
	layout._join_rooms(stream(seed_in, "doors"))
	layout.exit_room = Vector2i(stream(seed_in, "exit").randi_range(1, 2), 0)
	layout._pick_themes(stream(seed_in, "themes"))
	layout._pick_levels(stream(seed_in, "levels"), night)
	for room in layout.open_rooms(MAX):
		layout.furniture[room] = layout._furnish(room)
	return layout


## Which rooms stand at the upper height. Nights 1-3 are flat. From night 4,
## some rooms are raised: a deck at the upper height you climb onto from the
## soft play beside it, or walk onto through a doorway from a raised neighbour.
func _pick_levels(rng: RandomNumberGenerator, night: int) -> void:
	if night < UPPER_FROM:
		return
	for room in open_rooms(MAX):
		if room == Vector2i.ZERO:
			continue
		if rng.randf() < UPPER_CHANCE:
			levels[room] = DECK


func open_rooms(size: int) -> Array[Vector2i]:
	var rooms: Array[Vector2i] = []
	for y in size:
		for x in size:
			rooms.append(Vector2i(x, y))
	return rooms


func has_door(a: Vector2i, b: Vector2i, size: int) -> bool:
	return doors.get(_edge(a, b), MAX + 1) <= size


func neighbours(room: Vector2i, size: int) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for step in STEPS:
		if has_door(room, room + step, size):
			found.append(room + step)
	return found


## Doorways walked from one room to every other room.
func room_distances(from: Vector2i, size: int) -> Dictionary[Vector2i, int]:
	var distance: Dictionary[Vector2i, int] = {from: 0}
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty():
		var room: Vector2i = queue.pop_front()
		for next in neighbours(room, size):
			if not distance.has(next):
				distance[next] = distance[room] + 1
				queue.append(next)
	return distance


## Places a key can lie: {pos, access}. Only near corners without tall furniture.
func key_spots(room: Vector2i) -> Array[Dictionary]:
	var tall_corners := {}
	for piece: Dictionary in furniture[room]:
		if piece.tall and piece.corner >= 0:
			tall_corners[piece.corner] = true
	var spots: Array[Dictionary] = []
	var origin := room_origin(room)
	for corner in 4:
		if tall_corners.has(corner):
			continue
		for wall in _corner_walls(corner):
			var near_start := _near_start(corner, wall)
			spots.append({
				"pos": origin + wall_point(wall, 2.2 if near_start else ROOM - 2.2, 1.8) + Vector3(0.0, BALLS + 0.2, 0.0),
				"access": origin + wall_point(wall, 3.3 if near_start else ROOM - 3.3, 1.8),
			})
	return spots


## Whether the wall between two rooms, or a room and the endless pit outside, is only netting.
func is_net(room: Vector2i, wall: int, size: int) -> bool:
	var next := room + STEPS[wall]
	if next.x < 0 or next.y < 0 or next.x >= size or next.y >= size:
		return not (room == exit_room and wall == NORTH)
	var edge := _edge(room, next)
	return stream(seed_value, "net/%s" % edge).randf() < NET_CHANCE


func hideouts(size: int) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for room in open_rooms(size):
		for piece: Dictionary in furniture[room]:
			if piece.kind == &"hideout":
				found.append(piece)
	return found


## Where to stand to use a hideout.
static func hideout_access(piece: Dictionary) -> Vector3:
	return piece.pos + facing(piece.yaw) * 1.4


## Where the player wakes in a room: always clear of furniture.
static func spawn_point(room: Vector2i, layout: HouseLayout) -> Vector3:
	return room_origin(room) + Vector3(ROOM / 2.0, room_floor(room, layout), 6.0)


func exit_point() -> Vector3:
	return room_origin(exit_room) + Vector3(ROOM / 2.0, room_floor(exit_room, self), 1.0)


static func _edge(a: Vector2i, b: Vector2i) -> Vector4i:
	if b.y < a.y or (b.y == a.y and b.x < a.x):
		return Vector4i(b.x, b.y, a.x, a.y)
	return Vector4i(a.x, a.y, b.x, b.y)


static func _stage(a: Vector2i, b: Vector2i) -> int:
	return maxi(CORE, maxi(maxi(a.x, a.y), maxi(b.x, b.y)) + 1)


func _join_rooms(rng: RandomNumberGenerator) -> void:
	var joined: Dictionary[Vector2i, bool] = {Vector2i.ZERO: true}
	for size in range(CORE, MAX + 1):
		while joined.size() < size * size:
			var options: Array[Vector4i] = []
			for room in joined:
				for step in STEPS:
					var next := room + step
					if next.x >= 0 and next.y >= 0 and next.x < size and next.y < size and not joined.has(next):
						options.append(Vector4i(room.x, room.y, next.x, next.y))
			var pick := options[rng.randi_range(0, options.size() - 1)]
			var a := Vector2i(pick.x, pick.y)
			var b := Vector2i(pick.z, pick.w)
			joined[b] = true
			doors[_edge(a, b)] = _stage(a, b)
	for room in open_rooms(MAX):
		for step: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
			var next := room + step
			if next.x < MAX and next.y < MAX and not doors.has(_edge(room, next)) and rng.randf() < LOOP_CHANCE:
				doors[_edge(room, next)] = _stage(room, next)


func _pick_themes(rng: RandomNumberGenerator) -> void:
	for room in open_rooms(MAX):
		var options := THEMES.duplicate()
		options.erase(themes.get(room + Vector2i(-1, 0), &""))
		options.erase(themes.get(room + Vector2i(0, -1), &""))
		themes[room] = options[rng.randi_range(0, options.size() - 1)]


## The climbing frame of a raised room: padded holds standing on the pit floor
## beside a side with no door and no netting, reaching up to the deck edge.
func _climb(rng: RandomNumberGenerator, wall: int, floor_y: float, room: Vector2i) -> Dictionary:
	# The piece is placed in world space: y stays on the pit floor even though
	# the room's deck stands above it.
	var size: Vector3 = PIECES[&"climb"]
	var along := rng.randf_range(2.2, ROOM - 2.2)
	return {
		"kind": &"climb",
		"pos": room_origin(room) + wall_point(wall, along, size.z / 2.0 + 0.05),
		"size": size,
		"yaw": wall_yaw(wall),
		"wall": wall,
		"corner": -1,
		"tall": true,
		"id": -1,
	}


func _furnish(room: Vector2i) -> Array:
	var rng := stream(seed_value, "room/%d/%d" % [room.x, room.y])
	# A raised room stands on its deck over the pit: it gets nothing to walk
	# on below, only the climb that reaches its floor from the pit.
	var floor_y := room_floor(room, self)
	if floor_y > 0.0:
		var walls: Array[int] = []
		for wall in 4:
			var neighbour := room + STEPS[wall]
			if (neighbour.x >= 0 and neighbour.y >= 0) and (has_door(room, neighbour, MAX) or is_net(room, wall, MAX)):
				continue
			walls.append(wall)
		if walls.is_empty():
			walls.append(SOUTH)
		return [_climb(rng, walls[rng.randi_range(0, walls.size() - 1)], floor_y, room)]
	var corners := [0, 1, 2, 3]
	for i in range(3, 0, -1):
		var j := rng.randi_range(0, i)
		var swap: int = corners[i]
		corners[i] = corners[j]
		corners[j] = swap
	# At most two tall corners, so a key always has somewhere to lie in plain sight.
	var kinds: Array[StringName] = []
	if rng.randf() < HIDEOUT_CHANCE:
		kinds.append(&"hideout")
	if rng.randf() < 0.7:
		kinds.append(_pick(rng, TALL))
	while kinds.size() < 4:
		kinds.append(_pick(rng, LOW) if rng.randf() < 0.75 else &"")
	var pieces := []
	for i in 4:
		if kinds[i] != &"":
			pieces.append(_corner_piece(room, kinds[i], corners[i], rng))
	if rng.randf() < 0.35:
		var kind := _pick(rng, CENTRE)
		var size: Vector3 = PIECES[kind]
		pieces.append({"kind": kind, "pos": room_centre(room), "size": size, "yaw": 0.0,
			"wall": -1, "corner": -1, "tall": size.y > 1.5, "id": -1})
	return pieces


func _corner_piece(room: Vector2i, kind: StringName, corner: int, rng: RandomNumberGenerator) -> Dictionary:
	var size: Vector3 = PIECES[kind]
	var wall: int = _corner_walls(corner)[rng.randi_range(0, 1)]
	var along := 1.55 if _near_start(corner, wall) else ROOM - 1.55
	var footprint := size if wall == NORTH or wall == SOUTH else Vector3(size.z, size.y, size.x)
	return {
		"kind": kind,
		"pos": room_origin(room) + wall_point(wall, along, 0.12 + size.z / 2.0),
		"size": footprint,
		"yaw": wall_yaw(wall),
		"wall": wall,
		"corner": corner,
		"tall": size.y > 1.5,
		"id": hideout_id(room, corner) if kind == &"hideout" else -1,
	}


static func _pick(rng: RandomNumberGenerator, options: Array) -> StringName:
	return options[rng.randi_range(0, options.size() - 1)]


## Corners run clockwise from north-west.
static func _corner_walls(corner: int) -> Array[int]:
	var walls: Array[int] = []
	walls.assign([[NORTH, WEST], [NORTH, EAST], [SOUTH, EAST], [SOUTH, WEST]][corner])
	return walls


static func _near_start(corner: int, wall: int) -> bool:
	if wall == NORTH or wall == SOUTH:
		return corner == 0 or corner == 3
	return corner == 0 or corner == 1
