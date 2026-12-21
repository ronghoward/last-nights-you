class_name HouseLayout
extends RefCounted
## The house as data: three floors of rooms over a bottomless pit, with doors,
## ladders, climbing nets, ramps, gaps in the floor, ball colours and soft play.
## Everything is decided once per week from the seed; a night only decides how
## much of it is open, so the house only ever grows.
##
## A room is Vector3i(x, z, floor): x and z across, floor 0 (Fl.1) to 2 (Fl.3).

const ROOM := 8.0
## Room height, and the distance between floors.
const HEIGHT := 4.2
const FLOORS := 3
const DOOR_WIDTH := 2.6
const DOOR_HEIGHT := 2.9
## Height of the ball surface above the floor people walk on.
const BALLS := 0.55
## Rooms per side at night 1, and at full size.
const CORE := 6
const MAX := 12
const LOOP_CHANCE := 0.6
const HIDEOUT_CHANCE := 0.6
const NET_CHANCE := 0.5
const MID_CHANCE := 0.4
## Thickness of a floor slab; the ceiling of the room below hangs under it.
const SLAB := 0.16
## Where the balls lie far below floor 1, and where a fall becomes fatal.
const PIT_BALLS := -40.0
const FADE_FROM := -12.0
const KILL_DEPTH := -30.0
## Room-local walking grid used to keep every room passable.
const CELL := 0.5
const CELLS := 16
const BODY := 0.35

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
	&"bags": Vector3(1.9, 3.0, 0.8),
	&"island": Vector3(1.7, 1.0, 1.7),
	&"beam": Vector3(3.0, 0.45, 0.3),
	&"cubes": Vector3(1.8, 1.3, 1.2),
	&"tunnel": Vector3(2.4, 1.2, 1.3),
	&"pipe": Vector3(3.0, 1.25, 1.25),
	## Waterpark (CR12): only ever placed on waterpark nights.
	&"tube": Vector3(2.6, 3.6, 2.6),
	&"scaffold": Vector3(2.0, 3.9, 2.0),
	&"rusty_stairs": Vector3(2.2, 2.4, 1.6),
	&"debris": Vector3(1.4, 0.8, 1.2),
}
const LOW: Array[StringName] = [&"block", &"steps", &"roller", &"dome", &"beam", &"cubes", &"tunnel"]
const TALL: Array[StringName] = [&"column", &"slide", &"bags"]
const CENTRE: Array[StringName] = [&"column", &"island", &"island"]
const MID: Array[StringName] = [&"pipe", &"beam", &"block", &"roller", &"tunnel"]
## Pieces with a top you can stand on.
const STANDABLE: Array[StringName] = [&"block", &"steps", &"roller", &"dome", &"island", &"beam", &"cubes", &"tunnel", &"slide", &"rusty_stairs", &"scaffold"]
## Pieces you can only get through crouching.
const CROUCH_THROUGH: Array[StringName] = [&"tunnel", &"pipe"]
## Waterpark furnish lists (CR12): picked only when kind == WATERPARK.
const WATER_TALL: Array[StringName] = [&"tube", &"scaffold", &"rusty_stairs"]
const WATER_LOW: Array[StringName] = [&"debris"]
const WATER_CENTRE: Array[StringName] = [&"tube", &"scaffold"]
const WATER_MID: Array[StringName] = [&"tube", &"scaffold", &"rusty_stairs", &"debris"]

const LADDER := &"ladder"
const NET := &"net"
const RAMP := &"ramp"
## Ramp: rises along a wall from `RAMP_FOOT` to `RAMP_TOP`, then a landing to `RAMP_END`.
const RAMP_FOOT := 1.2
const RAMP_TOP := 7.0
const RAMP_END := 7.9
const RAMP_WIDTH := 1.7

## Vents (Amendment A1): metal ducts you crawl through. The path runs at
## VENT_Y above the floor; the duct is VENT_SIZE square, VENT_OFF from the wall.
const VENT_Y := 0.5
const VENT_SIZE := 0.9
const VENT_OFF := 0.57
const VENT_MOUTH := 1.95
const VENT := &"vent"
const SHAFT := &"shaft"

const NORTH := 0
const EAST := 1
const SOUTH := 2
const WEST := 3
const STEPS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

## Map kinds (CR12): odd nights are the ball-pit house, even nights the waterpark.
const BALLPIT := &"ballpit"
const WATERPARK := &"waterpark"

var seed_value: int
## Which map this layout is (CR12), set once in generate().
var kind: StringName = BALLPIT
var exit_room: Vector3i
## Edge id -> house size at which the doorway opens.
var doors: Dictionary[int, int] = {}
var themes: Dictionary[Vector3i, StringName] = {}
## Room -> Array of {kind, pos, size, yaw, wall, corner, tall, standable, crouch, id}
var furniture: Dictionary[Vector3i, Array] = {}
## Room -> {id, room, rect: Rect2 (room-local x/z), deadly, stage}
var gaps: Dictionary[Vector3i, Dictionary] = {}
## {id, kind, room (lower), wall, flip, stage}
var links: Array[Dictionary] = []
## Lower and upper room of every link -> that link.
var link_rooms: Dictionary[Vector3i, Dictionary] = {}
## {id, kind: VENT or SHAFT, rooms: [a, b], wall (a's wall; for a shaft the grate wall), corner (shaft) or -1,
##  path: PackedVector3Array (mouth to mouth, world), stage}
var vents: Array[Dictionary] = []
## The vents touching each room.
var vent_rooms: Dictionary[Vector3i, Array] = {}


static func size_for_night(night: int) -> int:
	return clampi(5 + night, CORE, MAX)


## Night 1 is the ball-pit; every even night is the waterpark (W2). One source of
## truth: setup() and coop_spawns() both pass the night number, so host and guest agree.
static func map_kind(night: int) -> StringName:
	return WATERPARK if night % 2 == 0 else BALLPIT


## A random stream of its own for each decision, so systems never disturb each other.
static func stream(seed_in: int, label: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d/%s" % [seed_in, label])
	return rng


static func floor_y(level: int) -> float:
	return level * HEIGHT


static func room_origin(room: Vector3i) -> Vector3:
	return Vector3(room.x * ROOM, floor_y(room.z), room.y * ROOM)


static func room_floor(room: Vector3i) -> float:
	return floor_y(room.z)


static func room_centre(room: Vector3i) -> Vector3:
	return room_origin(room) + Vector3(ROOM / 2.0, 0.0, ROOM / 2.0)


## The floor a height belongs to: anything from just under a floor to just under the next.
static func level_at(y: float) -> int:
	return clampi(floori((y + 0.6) / HEIGHT), 0, FLOORS - 1)


static func room_at(pos: Vector3) -> Vector3i:
	return Vector3i(floori(pos.x / ROOM), floori(pos.z / ROOM), level_at(pos.y))


static func hideout_id(room: Vector3i, corner: int) -> int:
	return ((room.z * MAX + room.y) * MAX + room.x) * 4 + corner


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


## A room-local x/z rectangle covering an along/off range against a wall.
static func wall_rect(wall: int, a0: float, a1: float, o0: float, o1: float) -> Rect2:
	var p := wall_point(wall, a0, o0)
	var q := wall_point(wall, a1, o1)
	var low := Vector2(minf(p.x, q.x), minf(p.z, q.z))
	var high := Vector2(maxf(p.x, q.x), maxf(p.z, q.z))
	return Rect2(low, high - low)


static func generate(seed_in: int, night := 1) -> HouseLayout:
	var layout := HouseLayout.new()
	layout.seed_value = seed_in
	layout.kind = map_kind(night)
	for level in FLOORS:
		layout._join_rooms(stream(seed_in, "doors/%d" % level), level)
	layout.exit_room = Vector3i(stream(seed_in, "exit").randi_range(1, 2), 0, FLOORS - 1)
	layout._pick_themes(stream(seed_in, "themes"))
	layout._place_links()
	layout._place_vents()
	for room in layout.open_rooms(MAX):
		layout.furniture[room] = layout._furnish(room)
	for level in FLOORS:
		for room in layout.open_rooms(MAX):
			if room.z == level:
				layout._pick_gap(room)
	return layout


func open_rooms(size: int) -> Array[Vector3i]:
	var rooms: Array[Vector3i] = []
	for level in FLOORS:
		for z in size:
			for x in size:
				rooms.append(Vector3i(x, z, level))
	return rooms


static func is_open(room: Vector3i, size: int) -> bool:
	return room.x >= 0 and room.y >= 0 and room.x < size and room.y < size and room.z >= 0 and room.z < FLOORS


## The house size at which a room first opens.
static func stage_of(room: Vector3i) -> int:
	return maxi(CORE, maxi(room.x, room.y) + 1)


func has_door(a: Vector3i, b: Vector3i, size: int) -> bool:
	if a.z != b.z or not is_open(a, size) or not is_open(b, size):
		return false
	return doors.get(_edge(a, b), MAX + 1) <= size


func open_links(size: int) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for link in links:
		if link.stage <= size:
			found.append(link)
	return found


## Rooms you can walk to: through doorways, or up and down ladders, nets and ramps.
func neighbours(room: Vector3i, size: int) -> Array[Vector3i]:
	var found: Array[Vector3i] = []
	for step in STEPS:
		var next := room + Vector3i(step.x, step.y, 0)
		if has_door(room, next, size):
			found.append(next)
	var link: Dictionary = link_rooms.get(room, {})
	if not link.is_empty() and link.stage <= size:
		var lower: Vector3i = link.room
		found.append(lower + Vector3i(0, 0, 1) if room == lower else lower)
	return found


## Rooms walked or climbed from one room to every other room.
func room_distances(from: Vector3i, size: int) -> Dictionary[Vector3i, int]:
	var distance: Dictionary[Vector3i, int] = {from: 0}
	var queue: Array[Vector3i] = [from]
	while not queue.is_empty():
		var room: Vector3i = queue.pop_front()
		for next in neighbours(room, size):
			if not distance.has(next):
				distance[next] = distance[room] + 1
				queue.append(next)
	return distance


## The gap in a room's floor tonight, or an empty dictionary.
func gap_in(room: Vector3i, size: int) -> Dictionary:
	var gap: Dictionary = gaps.get(room, {})
	return gap if not gap.is_empty() and gap.stage <= size else {}


## Every hole in a room's floor: its gap, a ladder hatch or a ramp opening. Room-local rects.
func holes(room: Vector3i, size: int) -> Array[Rect2]:
	var found: Array[Rect2] = []
	var gap := gap_in(room, size)
	if not gap.is_empty():
		found.append(gap.rect)
	var link: Dictionary = link_rooms.get(room, {})
	if not link.is_empty() and link.stage <= size and link.room != room:
		found.append(link_hole(link))
	return found


## Every hole a room can ever have, whatever the size: for keeping it passable.
func _all_holes(room: Vector3i) -> Array[Rect2]:
	return holes(room, MAX)


## The opening a link leaves in the floor of its upper room.
static func link_hole(link: Dictionary) -> Rect2:
	match link.kind:
		LADDER:
			return wall_rect(link.wall, 3.4, 4.6, 0.1, 1.3)
		NET:
			return wall_rect(link.wall, 3.0, 5.0, 0.1, 1.3)
		_:
			return ramp_rect(link, RAMP_FOOT, RAMP_END, 0.1, RAMP_WIDTH)


## A part of a ramp's footprint, measured from its foot along the wall.
static func ramp_rect(link: Dictionary, a0: float, a1: float, o0: float, o1: float) -> Rect2:
	if link.flip:
		return wall_rect(link.wall, ROOM - a1, ROOM - a0, o0, o1)
	return wall_rect(link.wall, a0, a1, o0, o1)


## Room-local point along a ramp, measured from its foot.
static func ramp_point(link: Dictionary, along: float, off: float) -> Vector3:
	return wall_point(link.wall, ROOM - along if link.flip else along, off)


## The floor height of a ramp at a distance along it from the foot (0 to HEIGHT).
static func ramp_height(along: float) -> float:
	return clampf((along - RAMP_FOOT) / (RAMP_TOP - RAMP_FOOT), 0.0, 1.0) * HEIGHT


## World points where a link is used: bottom and top for climbing, foot and head for walking.
static func link_ends(link: Dictionary) -> Array[Vector3]:
	var lower: Vector3i = link.room
	var origin := room_origin(lower)
	var up := Vector3(0, HEIGHT, 0)
	match link.kind:
		RAMP:
			return [origin + ramp_point(link, RAMP_FOOT - 0.6, RAMP_WIDTH * 0.5), origin + up + ramp_point(link, RAMP_END - 0.3, RAMP_WIDTH + 0.6)]
		_:
			return [origin + wall_point(link.wall, ROOM / 2.0, 0.9), origin + up + wall_point(link.wall, ROOM / 2.0, 1.9)]


## Places a key can lie: {pos, access}. Near corners without tall furniture, clear of holes.
func key_spots(room: Vector3i) -> Array[Dictionary]:
	var tall_corners := {}
	for piece: Dictionary in furniture[room]:
		if piece.tall and piece.corner >= 0:
			tall_corners[piece.corner] = true
	var blocks := _link_blocks(room)
	var gap := gap_in(room, MAX)
	if not gap.is_empty():
		blocks.append(gap.rect)
	var grid := _room_grid(room, furniture[room], blocks)
	var reach := _component(grid, _required_cells(room))
	var above := room + Vector3i(0, 0, 1)
	var overhead: Rect2 = gaps[above].rect if gaps.has(above) else Rect2()
	var spots: Array[Dictionary] = []
	var origin := room_origin(room)
	for corner in 4:
		if tall_corners.has(corner):
			continue
		for wall in _corner_walls(corner):
			var near_start := _near_start(corner, wall)
			var local := wall_point(wall, 2.2 if near_start else ROOM - 2.2, 1.8)
			var access := wall_point(wall, 3.3 if near_start else ROOM - 3.3, 1.8)
			var flat := Vector2(local.x, local.z)
			var clear := true
			for hole in _all_holes(room):
				if hole.grow(1.2).has_point(flat) or hole.grow(0.5).has_point(Vector2(access.x, access.z)):
					clear = false
			if overhead.size != Vector2.ZERO and overhead.grow(0.5).has_point(flat):
				clear = false
			for rect in _vent_clearance(room):
				if rect.grow(0.4).has_point(flat) or rect.has_point(Vector2(access.x, access.z)):
					clear = false
			if not clear or not reach.has(_cell(access)) or not reach.has(_cell(local)):
				continue
			spots.append({
				"pos": origin + local + Vector3(0.0, BALLS + 0.2, 0.0),
				"access": origin + access,
			})
	return spots


## Whether the wall between two rooms, or a room and the endless pit outside, is only netting.
func is_net(room: Vector3i, wall: int, size: int) -> bool:
	var next := room + Vector3i(STEPS[wall].x, STEPS[wall].y, 0)
	if not is_open(next, size):
		return not (room == exit_room and wall == NORTH)
	return _interior_net(room, next)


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


## Where someone wakes in a room: always clear of furniture.
static func spawn_point(room: Vector3i, _layout: HouseLayout = null) -> Vector3:
	return room_origin(room) + Vector3(ROOM / 2.0, 0.0, 6.0)


func exit_point() -> Vector3:
	return room_origin(exit_room) + Vector3(ROOM / 2.0, 0.0, 1.0)


func open_vents(size: int) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for vent in vents:
		if vent.stage <= size:
			found.append(vent)
	return found


## Room-local rects a room's vents stand on (ducts and shaft columns), open by `size`.
func vent_rects(room: Vector3i, size: int) -> Array[Rect2]:
	var found: Array[Rect2] = []
	for vent: Dictionary in vent_rooms.get(room, []):
		if vent.stage <= size:
			found.append(vent_rect(vent, room))
	return found


## The footprint of a vent in one of its rooms.
static func vent_rect(vent: Dictionary, room: Vector3i) -> Rect2:
	var rooms: Array = vent.rooms
	if vent.kind == SHAFT:
		var along := vent_along(vent)
		return wall_rect(vent.wall, along - VENT_SIZE / 2.0, along + VENT_SIZE / 2.0, 0.12, 0.12 + VENT_SIZE)
	var wall: int = vent.wall if room == rooms[0] else (vent.wall + 2) % 4
	return wall_rect(wall, 2.5, 5.5, 0.1, 0.12 + VENT_SIZE)


## Where along its wall a shaft stands.
static func vent_along(vent: Dictionary) -> float:
	return VENT_OFF if _near_start(vent.corner, vent.wall) else ROOM - VENT_OFF


## Where you crouch to crawl into a vent in one of its rooms (on the floor).
static func vent_mouth(vent: Dictionary, room: Vector3i) -> Vector3:
	var path: PackedVector3Array = vent.path
	return path[0] if room == (vent.rooms as Array)[0] else path[path.size() - 1]


static func vent_length(vent: Dictionary) -> float:
	var path: PackedVector3Array = vent.path
	var total := 0.0
	for i in range(1, path.size()):
		total += path[i].distance_to(path[i - 1])
	return total


## Ducts through walls between rooms on a floor, and shafts up room corners, ring by ring.
func _place_vents() -> void:
	var used_walls := {}
	var used_corners := {}
	for level in FLOORS:
		var rng := stream(seed_value, "vents/%d" % level)
		for size in range(CORE, MAX + 1):
			var count := 2 if size == CORE else (1 if size % 2 == 0 else 0)
			for i in count:
				_add_duct(rng, level, size, used_walls)
	for level in FLOORS - 1:
		var rng := stream(seed_value, "shafts/%d" % level)
		for size in range(CORE, MAX + 1):
			if size == CORE or size % 2 == 0:
				_add_shaft(rng, level, size, used_corners)


func _add_duct(rng: RandomNumberGenerator, level: int, size: int, used: Dictionary) -> void:
	var options: Array[Dictionary] = []
	for z in size:
		for x in size:
			var a := Vector3i(x, z, level)
			for wall in 4:
				var b := a + Vector3i(STEPS[wall].x, STEPS[wall].y, 0)
				var back := (wall + 2) % 4
				if not is_open(b, size) or (size != CORE and maxi(stage_of(a), stage_of(b)) != size):
					continue
				if not _doorless_wall(a, wall) or not _doorless_wall(b, back):
					continue
				if used.has([a, wall]) or used.has([b, back]) or _link_wall(a) == wall or _link_wall(b) == back:
					continue
				options.append({"a": a, "b": b, "wall": wall})
	if options.is_empty():
		return
	var pick: Dictionary = options[rng.randi_range(0, options.size() - 1)]
	var a: Vector3i = pick.a
	var b: Vector3i = pick.b
	var wall: int = pick.wall
	var back := (wall + 2) % 4
	used[[a, wall]] = true
	used[[b, back]] = true
	var up := Vector3(0, VENT_Y, 0)
	var oa := room_origin(a)
	var ob := room_origin(b)
	var path := PackedVector3Array([
		oa + wall_point(wall, 3.0, VENT_MOUTH), oa + wall_point(wall, 3.0, VENT_OFF) + up, oa + wall_point(wall, 5.0, VENT_OFF) + up,
		ob + wall_point(back, 5.0, VENT_OFF) + up, ob + wall_point(back, 3.0, VENT_OFF) + up, ob + wall_point(back, 3.0, VENT_MOUTH)])
	_add_vent({"kind": VENT, "rooms": [a, b], "wall": wall, "corner": -1, "path": path, "stage": maxi(size, maxi(stage_of(a), stage_of(b)))})


func _add_shaft(rng: RandomNumberGenerator, level: int, size: int, used: Dictionary) -> void:
	var options: Array[Dictionary] = []
	for z in size:
		for x in size:
			var low := Vector3i(x, z, level)
			var high := low + Vector3i(0, 0, 1)
			if size != CORE and stage_of(low) != size:
				continue
			if link_rooms.has(low) or link_rooms.has(high) or low == exit_room or high == exit_room:
				continue
			for corner in 4:
				if used.has([low, corner]) or used.has([high, corner]):
					continue
				options.append({"low": low, "high": high, "corner": corner})
	if options.is_empty():
		return
	var pick: Dictionary = options[rng.randi_range(0, options.size() - 1)]
	var low: Vector3i = pick.low
	var high: Vector3i = pick.high
	var corner: int = pick.corner
	used[[low, corner]] = true
	used[[high, corner]] = true
	var walls := _corner_walls(corner)
	var wall: int = walls[rng.randi_range(0, 1)]
	var vent := {"kind": SHAFT, "rooms": [low, high], "wall": wall, "corner": corner, "stage": maxi(size, stage_of(low))}
	var along := vent_along(vent)
	var up := Vector3(0, VENT_Y, 0)
	var ol := room_origin(low)
	var oh := room_origin(high)
	vent.path = PackedVector3Array([
		ol + wall_point(wall, along, VENT_MOUTH), ol + wall_point(wall, along, VENT_OFF) + up,
		oh + wall_point(wall, along, VENT_OFF) + up, oh + wall_point(wall, along, VENT_MOUTH)])
	_add_vent(vent)


func _add_vent(vent: Dictionary) -> void:
	vent.id = vents.size()
	vents.append(vent)
	for room: Vector3i in vent.rooms:
		if not vent_rooms.has(room):
			vent_rooms[room] = []
		vent_rooms[room].append(vent)


## The wall a room's ladder, net or ramp stands against, or -1.
func _link_wall(room: Vector3i) -> int:
	var link: Dictionary = link_rooms.get(room, {})
	return link.wall if not link.is_empty() else -1


## Edge between two side-by-side rooms on one floor.
static func _edge(a: Vector3i, b: Vector3i) -> int:
	var low := a if (a.y < b.y or (a.y == b.y and a.x < b.x)) else b
	var high := b if low == a else a
	var direction := 0 if high.x != low.x else 1
	return ((low.z * MAX + low.y) * MAX + low.x) * 2 + direction


func _interior_net(a: Vector3i, b: Vector3i) -> bool:
	return stream(seed_value, "net/%d" % _edge(a, b)).randf() < NET_CHANCE


func _join_rooms(rng: RandomNumberGenerator, level: int) -> void:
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
			var a := Vector3i(pick.x, pick.y, level)
			var b := Vector3i(pick.z, pick.w, level)
			joined[Vector2i(pick.z, pick.w)] = true
			doors[_edge(a, b)] = maxi(stage_of(a), stage_of(b))
	for z in MAX:
		for x in MAX:
			var room := Vector3i(x, z, level)
			for step: Vector3i in [Vector3i(1, 0, 0), Vector3i(0, 1, 0)]:
				var next := room + step
				if next.x < MAX and next.y < MAX and not doors.has(_edge(room, next)) and rng.randf() < LOOP_CHANCE:
					doors[_edge(room, next)] = maxi(stage_of(room), stage_of(next))


func _pick_themes(rng: RandomNumberGenerator) -> void:
	for room in open_rooms(MAX):
		var options := THEMES.duplicate()
		options.erase(themes.get(room + Vector3i(-1, 0, 0), &""))
		options.erase(themes.get(room + Vector3i(0, -1, 0), &""))
		options.erase(themes.get(room + Vector3i(0, 0, -1), &""))
		themes[room] = options[rng.randi_range(0, options.size() - 1)]


## A wall with no doorway at any size and no netting, whose neighbour is open by `size`.
func _solid_wall(room: Vector3i, wall: int, size: int) -> bool:
	var next := room + Vector3i(STEPS[wall].x, STEPS[wall].y, 0)
	if not is_open(next, size):
		return false
	return not doors.has(_edge(room, next)) and not _interior_net(room, next)


## A wall that never has a doorway (netting is fine): a ladder or ramp can stand against it.
func _doorless_wall(room: Vector3i, wall: int) -> bool:
	if room == exit_room and wall == NORTH:
		return false
	var next := room + Vector3i(STEPS[wall].x, STEPS[wall].y, 0)
	return not is_open(next, MAX) or not doors.has(_edge(room, next))


## Ladders, nets and ramps between each pair of floors, ring by ring.
func _place_links() -> void:
	for level in FLOORS - 1:
		var rng := stream(seed_value, "links/%d" % level)
		for size in range(CORE, MAX + 1):
			var kinds: Array[StringName] = []
			if size == CORE:
				kinds = [RAMP, LADDER, LADDER, NET]
			else:
				var roll := rng.randf()
				kinds = [LADDER if roll < 0.6 else (NET if roll < 0.85 else RAMP)]
			for kind in kinds:
				_add_link(rng, level, size, kind)


func _add_link(rng: RandomNumberGenerator, level: int, size: int, kind: StringName) -> void:
	var options: Array[Dictionary] = []
	for z in size:
		for x in size:
			var room := Vector3i(x, z, level)
			var above := room + Vector3i(0, 0, 1)
			if stage_of(room) != size and size != CORE:
				continue
			if link_rooms.has(room) or link_rooms.has(above) or room == exit_room or above == exit_room:
				continue
			for wall in 4:
				# The hatch or ramp opening above sits against the same wall: neither may be a doorway.
				if _doorless_wall(room, wall) and _doorless_wall(above, wall):
					options.append({"room": room, "wall": wall})
	if options.is_empty():
		return
	var pick: Dictionary = options[rng.randi_range(0, options.size() - 1)]
	var link := {"id": links.size(), "kind": kind, "room": pick.room, "wall": pick.wall,
		"flip": rng.randf() < 0.5, "stage": size}
	links.append(link)
	link_rooms[pick.room] = link
	link_rooms[(pick.room as Vector3i) + Vector3i(0, 0, 1)] = link


func _furnish(room: Vector3i) -> Array:
	if kind == WATERPARK:
		return _furnish_waterpark(room)
	var rng := stream(seed_value, "room/%d/%d/%d" % [room.x, room.y, room.z])
	var link: Dictionary = link_rooms.get(room, {})
	var busy_wall: int = link.wall if not link.is_empty() else -1
	var closed_corners := {}
	if not link.is_empty() and link.kind == RAMP:
		for corner in 4:
			if busy_wall in _corner_walls(corner):
				closed_corners[corner] = true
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
		if kinds[i] != &"" and not closed_corners.has(corners[i]):
			pieces.append(_corner_piece(room, kinds[i], corners[i], rng, busy_wall))
	if rng.randf() < 0.35 and link.is_empty():
		var kind := _pick(rng, CENTRE)
		pieces.append(_piece(kind, room_centre(room), PIECES[kind], 0.0, -1, -1, -1))
	for wall in 4:
		var chance := rng.randf()
		var kind := _pick(rng, MID)
		if wall == busy_wall or chance >= MID_CHANCE or not _solid_wall(room, wall, MAX):
			continue
		if room == exit_room and wall == NORTH:
			continue
		var size: Vector3 = PIECES[kind]
		var footprint := size if wall == NORTH or wall == SOUTH else Vector3(size.z, size.y, size.x)
		pieces.append(_piece(kind, room_origin(room) + wall_point(wall, ROOM / 2.0, 0.12 + size.z / 2.0), footprint, wall_yaw(wall), wall, -1, -1))
	# Nothing stands on a vent or in front of its grate.
	var clear := _vent_clearance(room)
	pieces = pieces.filter(func(piece: Dictionary) -> bool: return not _overlaps(piece, room, clear))
	# Every doorway, link and the spawn point must stay connected: drop pieces until they are.
	var required := _required_cells(room)
	while not pieces.is_empty() and not _connected(_room_grid(room, pieces, _link_blocks(room)), required):
		pieces.pop_back()
	return pieces


## Waterpark furnishing (CR12): slides, scaffolding, rusted stairs and debris in place
## of soft play. Same guarantees: at most two tall corners so a key always has somewhere
## to lie in plain sight, nothing stands on a vent, and doorways and links stay connected.
func _furnish_waterpark(room: Vector3i) -> Array:
	var rng := stream(seed_value, "room/%d/%d/%d" % [room.x, room.y, room.z])
	var link: Dictionary = link_rooms.get(room, {})
	var busy_wall: int = link.wall if not link.is_empty() else -1
	var closed_corners := {}
	if not link.is_empty() and link.kind == RAMP:
		for corner in 4:
			if busy_wall in _corner_walls(corner):
				closed_corners[corner] = true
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
		kinds.append(_pick(rng, WATER_TALL))
	while kinds.size() < 4:
		kinds.append(_pick(rng, WATER_LOW) if rng.randf() < 0.75 else &"")
	var pieces := []
	for i in 4:
		if kinds[i] != &"" and not closed_corners.has(corners[i]):
			pieces.append(_corner_piece(room, kinds[i], corners[i], rng, busy_wall))
	if rng.randf() < 0.35 and link.is_empty():
		var centre_kind := _pick(rng, WATER_CENTRE)
		pieces.append(_piece(centre_kind, room_centre(room), PIECES[centre_kind], 0.0, -1, -1, -1))
	for wall in 4:
		var chance := rng.randf()
		var wall_kind := _pick(rng, WATER_MID)
		if wall == busy_wall or chance >= MID_CHANCE or not _solid_wall(room, wall, MAX):
			continue
		if room == exit_room and wall == NORTH:
			continue
		var size: Vector3 = PIECES[wall_kind]
		var footprint := size if wall == NORTH or wall == SOUTH else Vector3(size.z, size.y, size.x)
		pieces.append(_piece(wall_kind, room_origin(room) + wall_point(wall, ROOM / 2.0, 0.12 + size.z / 2.0), footprint, wall_yaw(wall), wall, -1, -1))
	# Nothing stands on a vent or in front of its grate.
	var clear := _vent_clearance(room)
	pieces = pieces.filter(func(piece: Dictionary) -> bool: return not _overlaps(piece, room, clear))
	# Every doorway, link and the spawn point must stay connected: drop pieces until they are.
	var required := _required_cells(room)
	while not pieces.is_empty() and not _connected(_room_grid(room, pieces, _link_blocks(room)), required):
		pieces.pop_back()
	return pieces


## Vent footprints and the space in front of each grate, room-local.
func _vent_clearance(room: Vector3i) -> Array[Rect2]:
	var found: Array[Rect2] = []
	var origin := room_origin(room)
	for vent: Dictionary in vent_rooms.get(room, []):
		found.append(vent_rect(vent, room))
		var mouth := vent_mouth(vent, room) - origin
		found.append(Rect2(Vector2(mouth.x, mouth.z) - Vector2(0.8, 0.8), Vector2(1.6, 1.6)))
	return found


func _overlaps(piece: Dictionary, room: Vector3i, rects: Array[Rect2]) -> bool:
	var origin := room_origin(room)
	var half := Vector2(piece.size.x, piece.size.z) / 2.0 + Vector2(0.1, 0.1)
	var box := Rect2(Vector2(piece.pos.x - origin.x, piece.pos.z - origin.z) - half, half * 2.0)
	for rect in rects:
		if rect.intersects(box):
			return true
	return false


func _piece(kind: StringName, pos: Vector3, footprint: Vector3, yaw: float, wall: int, corner: int, id: int) -> Dictionary:
	return {
		"kind": kind, "pos": pos, "size": footprint, "yaw": yaw, "wall": wall, "corner": corner,
		"tall": footprint.y > 1.5, "standable": kind in STANDABLE, "crouch": kind in CROUCH_THROUGH, "id": id,
	}


func _corner_piece(room: Vector3i, kind: StringName, corner: int, rng: RandomNumberGenerator, busy_wall: int) -> Dictionary:
	var size: Vector3 = PIECES[kind]
	var walls := _corner_walls(corner)
	var wall: int = walls[rng.randi_range(0, 1)]
	if wall == busy_wall:
		wall = walls[0] if walls[1] == busy_wall else walls[1]
	var along := 1.55 if _near_start(corner, wall) else ROOM - 1.55
	if size.x > 2.4:
		along = 0.15 + size.x / 2.0 if _near_start(corner, wall) else ROOM - 0.15 - size.x / 2.0
	var footprint := size if wall == NORTH or wall == SOUTH else Vector3(size.z, size.y, size.x)
	return _piece(kind, room_origin(room) + wall_point(wall, along, 0.12 + size.z / 2.0), footprint,
		wall_yaw(wall), wall, corner, hideout_id(room, corner) if kind == &"hideout" else -1)


## Holes and solid parts a link puts in a room: the ladder itself, the ramp, the hatch above.
func _link_blocks(room: Vector3i) -> Array[Rect2]:
	var blocks: Array[Rect2] = []
	for vent: Dictionary in vent_rooms.get(room, []):
		blocks.append(vent_rect(vent, room))
	var link: Dictionary = link_rooms.get(room, {})
	if link.is_empty():
		return blocks
	if link.room == room:
		match link.kind:
			LADDER: blocks.append(wall_rect(link.wall, 3.6, 4.4, 0.1, 0.45))
			NET: blocks.append(wall_rect(link.wall, 3.1, 4.9, 0.1, 0.45))
			_: blocks.append(ramp_rect(link, RAMP_FOOT, RAMP_END, 0.1, RAMP_WIDTH))
	else:
		blocks.append(link_hole(link))
	return blocks


## The cells that must be reachable from each other: doorways, link ends, the spawn point, the exit.
func _required_cells(room: Vector3i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = [_cell(Vector3(ROOM / 2.0, 0.0, 6.0))]
	for wall in 4:
		var next := room + Vector3i(STEPS[wall].x, STEPS[wall].y, 0)
		if is_open(next, MAX) and doors.has(_edge(room, next)):
			cells.append(_cell(wall_point(wall, ROOM / 2.0, 0.3)))
	if room == exit_room:
		cells.append(_cell(Vector3(ROOM / 2.0, 0.0, 1.0)))
	for vent: Dictionary in vent_rooms.get(room, []):
		cells.append(_cell(vent_mouth(vent, room) - room_origin(room)))
	var link: Dictionary = link_rooms.get(room, {})
	if not link.is_empty():
		var ends := link_ends(link)
		var end: Vector3 = ends[0] if link.room == room else ends[1]
		cells.append(_cell(end - room_origin(room)))
	return cells


static func _cell(local: Vector3) -> Vector2i:
	return Vector2i(clampi(floori(local.x / CELL), 0, CELLS - 1), clampi(floori(local.z / CELL), 0, CELLS - 1))


## Blocked cells of a room: walls are outside the grid; pieces (with body room) and holes inside it.
func _room_grid(room: Vector3i, pieces: Array, blocks: Array[Rect2]) -> PackedByteArray:
	var grid := PackedByteArray()
	grid.resize(CELLS * CELLS)
	var origin := room_origin(room)
	for piece: Dictionary in pieces:
		var half := Vector2(piece.size.x, piece.size.z) / 2.0 + Vector2(BODY, BODY)
		var centre := Vector2(piece.pos.x - origin.x, piece.pos.z - origin.z)
		_mark(grid, Rect2(centre - half, half * 2.0))
	for block in blocks:
		_mark(grid, block.grow(BODY * 0.6))
	# The cells along each wall are solid, as they are for anything walking
	# the house, except in a doorway.
	for wall in 4:
		var next := room + Vector3i(STEPS[wall].x, STEPS[wall].y, 0)
		var door := is_open(next, MAX) and doors.has(_edge(room, next))
		for i in CELLS:
			var along := (i + 0.5) * CELL
			if door and absf(along - ROOM / 2.0) + BODY <= DOOR_WIDTH / 2.0:
				continue
			var cell := _cell(wall_point(wall, along, CELL / 2.0))
			grid[cell.y * CELLS + cell.x] = 1
	return grid


static func _mark(grid: PackedByteArray, rect: Rect2) -> void:
	for z in CELLS:
		for x in CELLS:
			var centre := Vector2(x + 0.5, z + 0.5) * CELL
			if rect.has_point(centre):
				grid[z * CELLS + x] = 1


static func _component(grid: PackedByteArray, starts: Array[Vector2i]) -> Dictionary:
	var seen := {}
	var queue: Array[Vector2i] = []
	for start in starts:
		if grid[start.y * CELLS + start.x] == 0:
			seen[start] = true
			queue.append(start)
			break
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for step in STEPS:
			var next := cell + step
			if next.x >= 0 and next.y >= 0 and next.x < CELLS and next.y < CELLS and not seen.has(next) and grid[next.y * CELLS + next.x] == 0:
				seen[next] = true
				queue.append(next)
	return seen


static func _connected(grid: PackedByteArray, required: Array[Vector2i]) -> bool:
	var reach := _component(grid, required)
	for cell in required:
		if not reach.has(cell):
			return false
	return true


## A gap in the floor: deadly over the pit on floor 1, a drop to the floor below higher up.
func _pick_gap(room: Vector3i) -> void:
	var rng := stream(seed_value, "gap/%d/%d/%d" % [room.x, room.y, room.z])
	var chance := 1.0 / 8.0
	if room.z == 0:
		var stage := stage_of(room)
		chance = 1.0 / 6.0 if stage <= CORE else (1.0 / 5.0 if stage <= 9 else 1.0 / 4.0)
	if rng.randf() >= chance or link_rooms.has(room) or room == exit_room:
		return
	var below := room - Vector3i(0, 0, 1)
	for attempt in 5:
		var long := 3.6 if rng.randf() < 0.5 else 2.4
		var across := rng.randf() < 0.5
		var extent := Vector2(long, 2.4) if across else Vector2(2.4, long)
		var centre := Vector2(rng.randf_range(1.4 + extent.x / 2.0, ROOM - 1.4 - extent.x / 2.0),
			rng.randf_range(1.4 + extent.y / 2.0, ROOM - 1.4 - extent.y / 2.0))
		var rect := Rect2(centre - extent / 2.0, extent)
		if not _gap_fits(room, rect, below):
			continue
		var pieces: Array = furniture[room].filter(func(p: Dictionary) -> bool: return p.wall >= 0 or p.corner >= 0)
		var blocks := _link_blocks(room)
		blocks.append(rect)
		if not _connected(_room_grid(room, pieces, blocks), _required_cells(room)):
			continue
		furniture[room] = pieces
		gaps[room] = {"id": gaps.size(), "room": room, "rect": rect, "deadly": room.z == 0, "stage": stage_of(room)}
		return


func _gap_fits(room: Vector3i, rect: Rect2, below: Vector3i) -> bool:
	var origin := room_origin(room)
	for clear in _vent_clearance(room):
		if clear.grow(0.3).intersects(rect):
			return false
	if room.z > 0:
		for clear in _vent_clearance(below):
			if clear.grow(0.4).intersects(rect):
				return false
	for piece: Dictionary in furniture[room]:
		if piece.wall < 0 and piece.corner < 0:
			continue
		# A hideout must be reachable: no gap where you stand to climb in.
		if piece.kind == &"hideout":
			var access := hideout_access(piece) - origin
			if rect.grow(0.7).has_point(Vector2(access.x, access.z)):
				return false
		var half := Vector2(piece.size.x, piece.size.z) / 2.0 + Vector2(0.3, 0.3)
		var centre := Vector2(piece.pos.x - origin.x, piece.pos.z - origin.z)
		if Rect2(centre - half, half * 2.0).intersects(rect):
			return false
	if room.z == 0:
		return true
	# A drop must land on clear floor in the room below.
	if gaps.has(below) and (gaps[below].rect as Rect2).grow(0.5).intersects(rect):
		return false
	if link_rooms.has(below):
		return false
	var below_origin := room_origin(below)
	for piece: Dictionary in furniture[below]:
		var half := Vector2(piece.size.x, piece.size.z) / 2.0 + Vector2(0.4, 0.4)
		var centre := Vector2(piece.pos.x - below_origin.x, piece.pos.z - below_origin.z)
		if Rect2(centre - half, half * 2.0).intersects(rect):
			return false
	return true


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
