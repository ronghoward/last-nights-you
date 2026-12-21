class_name WaterHall
extends RefCounted
## The waterpark (CR14): one huge indoor hall on the house's 8 m grid, the same
## every waterpark night. The ground floor runs wall to wall; a railed balcony
## goes all round the first floor; a U-shaped gallery on the top floor carries
## the waking door. The middle 4 x 4 cells are an atrium open to the roof, and
## five spiral tube slides drop through it from the balconies to splash pools.
## One slide is broken (you fall into the flooded collapse under it) and one is
## jammed halfway (kick through, or climb back out).
##
## This fills a HouseLayout; the layout answers everything else (doors, holes,
## routes, keys) as it does for the ball-pit house.

## Rooms a side.
const SIZE := 6
## Slide spiral radius, tube radius, drop per turn, sample spacing.
const SPIRAL := 2.6
const TUBE := 0.72
const DROP_PER_TURN := 3.4
const STEP := 0.25
## Height of the tube's centre above the floor it starts or ends on.
const SEAT := 0.75
## How far into the run-out room the tube runs before you shoot out.
const RUN_OUT := 3.4
## The broken slide ends this high above the ground.
const BROKEN_AT := 3.6

const OK := &"ok"
const BROKEN := &"broken"
const JAMMED := &"jammed"

## The five slides: start room (and the wall the mouth is on), the column the
## spiral stands in, the wall of the column it runs out through, which way it turns.
const SLIDES: Array[Dictionary] = [
	{"name": "Blue", "color": Color(0.10, 0.34, 0.80), "kind": OK, "start": Vector3i(0, 1, 2), "wall": 1, "column": Vector2i(1, 1), "out": 1, "turn": 1.0},
	{"name": "Yellow", "color": Color(0.92, 0.70, 0.10), "kind": OK, "start": Vector3i(5, 1, 2), "wall": 3, "column": Vector2i(4, 1), "out": 3, "turn": -1.0},
	{"name": "Orange", "color": Color(0.92, 0.40, 0.08), "kind": OK, "start": Vector3i(0, 4, 1), "wall": 1, "column": Vector2i(1, 4), "out": 1, "turn": -1.0},
	{"name": "Red", "color": Color(0.72, 0.12, 0.10), "kind": BROKEN, "start": Vector3i(5, 4, 2), "wall": 3, "column": Vector2i(4, 4), "out": 3, "turn": 1.0},
	{"name": "Green", "color": Color(0.16, 0.55, 0.28), "kind": JAMMED, "start": Vector3i(3, 5, 1), "wall": 0, "column": Vector2i(3, 4), "out": 0, "turn": 1.0},
]

## Stairs, ladders and a net, all on the outer walls: {kind, room (lower), wall}.
const LINKS: Array[Dictionary] = [
	{"kind": &"ramp", "room": Vector3i(0, 2, 0), "wall": 3},
	{"kind": &"ramp", "room": Vector3i(5, 3, 0), "wall": 1},
	{"kind": &"ladder", "room": Vector3i(2, 5, 0), "wall": 2},
	{"kind": &"ladder", "room": Vector3i(3, 0, 0), "wall": 0},
	{"kind": &"ramp", "room": Vector3i(0, 3, 1), "wall": 3},
	{"kind": &"ladder", "room": Vector3i(5, 2, 1), "wall": 1},
	{"kind": &"net", "room": Vector3i(2, 0, 1), "wall": 0},
]


## Whether a room has a floor in the hall plan.
static func floored(room: Vector3i) -> bool:
	if room.x < 0 or room.y < 0 or room.x >= SIZE or room.y >= SIZE:
		return false
	var edge := room.x == 0 or room.y == 0 or room.x == SIZE - 1 or room.y == SIZE - 1
	match room.z:
		0: return true
		1: return edge
		_: return room.x == 0 or room.y == 0 or room.x == SIZE - 1


static func fill(layout: HouseLayout) -> void:
	var seed_in := layout.seed_value
	for level in HouseLayout.FLOORS:
		for z in SIZE:
			for x in SIZE:
				var room := Vector3i(x, z, level)
				if not floored(room):
					layout.voids[room] = true
	# Every edge between two floored rooms on a level is open: no wall at all.
	for level in HouseLayout.FLOORS:
		for z in SIZE:
			for x in SIZE:
				var room := Vector3i(x, z, level)
				for step: Vector3i in [Vector3i(1, 0, 0), Vector3i(0, 1, 0)]:
					var next := room + step
					if floored(room) and floored(next):
						layout.doors[HouseLayout._edge(room, next)] = HouseLayout.CORE
	var exits: Array[Vector3i] = [Vector3i(1, 0, 2), Vector3i(4, 0, 2)]
	layout.exit_room = exits[HouseLayout.stream(seed_in, "exit").randi_range(0, 1)]
	layout._pick_themes(HouseLayout.stream(seed_in, "themes"))
	var flips := HouseLayout.stream(seed_in, "links/hall")
	for spec in LINKS:
		var link := {"id": layout.links.size(), "kind": spec.kind, "room": spec.room, "wall": spec.wall,
			"flip": flips.randf() < 0.5, "stage": HouseLayout.CORE}
		layout.links.append(link)
		layout.link_rooms[spec.room] = link
		layout.link_rooms[(spec.room as Vector3i) + Vector3i(0, 0, 1)] = link
	for spec in SLIDES:
		var slide := make_slide(spec)
		slide.id = layout.slides.size()
		layout.slides.append(slide)
		var column := Vector3i(slide.column.x, slide.column.y, 0)
		if slide.kind == BROKEN:
			layout.gaps[column] = {"id": layout.gaps.size(), "room": column, "rect": Rect2(0.8, 0.8, 6.4, 6.4), "deadly": true, "stage": HouseLayout.CORE}
		else:
			layout.towers[column] = slide
			var out_room := column + Vector3i(HouseLayout.STEPS[slide.out].x, HouseLayout.STEPS[slide.out].y, 0)
			layout.pools[out_room] = pool_rect(slide)
	for level in HouseLayout.FLOORS:
		for z in SIZE:
			for x in SIZE:
				var room := Vector3i(x, z, level)
				layout.furniture[room] = _furnish(layout, room)


# --- Slides ----------------------------------------------------------------

## A slide's centre line from its mouth to where you shoot out, sampled every STEP.
static func make_slide(spec: Dictionary) -> Dictionary:
	var start: Vector3i = spec.start
	var column: Vector2i = spec.column
	var into := _dir(spec.wall)
	var out := _dir(spec.out)
	var turn: float = spec.turn
	var centre := Vector3(column.x * HouseLayout.ROOM + HouseLayout.ROOM / 2.0, 0.0, column.y * HouseLayout.ROOM + HouseLayout.ROOM / 2.0)
	var top := HouseLayout.floor_y(start.z) + SEAT
	# The straight entry meets the spiral where the spiral runs the same way.
	var angle_in := _angle_for(into, turn)
	var meet := centre + Vector3(cos(angle_in), 0, sin(angle_in)) * SPIRAL
	# The mouth stands in the start room, just inside its edge.
	var edge := HouseLayout.room_origin(start) + HouseLayout.wall_point(spec.wall, 0.0, 0.0)
	var to_edge := (meet - edge).dot(into)
	var mouth := meet - into * (to_edge + 0.7)
	var entry := mouth.distance_to(Vector3(meet.x, mouth.y, meet.z))
	var y_meet := top - 0.12 * entry
	var points := PackedVector3Array()
	for i in int(ceil(entry / STEP)):
		var t := i * STEP / entry
		points.append(Vector3(lerpf(mouth.x, meet.x, t), lerpf(top, y_meet, t), lerpf(mouth.z, meet.z, t)))
	# The spiral, down to a little above the ground, leaving the way it runs out.
	var angle_out := _angle_for(out, turn)
	var low := SEAT + 0.25
	var base := fposmod((angle_out - angle_in) * turn, TAU)
	var turns_wanted := (y_meet - low) / DROP_PER_TURN
	var extra := maxi(0, roundi(turns_wanted - base / TAU))
	var sweep := base + TAU * extra
	var arc := sweep * SPIRAL
	var count := maxi(2, int(ceil(arc / STEP)))
	for i in count:
		var t := float(i) / count
		var a := angle_in + turn * sweep * t
		points.append(centre + Vector3(cos(a) * SPIRAL, lerpf(y_meet, low, t), sin(a) * SPIRAL))
	var leave := centre + Vector3(cos(angle_out), 0, sin(angle_out)) * SPIRAL
	# The run-out: through the column's wall and on into the next room, levelling off.
	var out_edge := centre + out * HouseLayout.ROOM / 2.0
	var run := (out_edge - leave).dot(out) + RUN_OUT
	var steps := int(ceil(run / STEP))
	for i in steps + 1:
		var t := float(i) / steps
		var y := lerpf(low, SEAT - 0.2, smoothstep(0.0, 1.0, t))
		points.append(Vector3(leave.x, y, leave.z) + out * run * t)
	var slide := {"name": spec.name, "color": spec.color, "kind": spec.kind, "start": start, "wall": spec.wall,
		"column": column, "out": spec.out, "turn": turn, "path": points}
	slide.length = path_length(points)
	slide.end_s = slide.length
	slide.jam_s = -1.0
	if spec.kind == BROKEN:
		# The tube is gone below BROKEN_AT: what is left ends in mid-air.
		var s := 0.0
		for i in range(1, points.size()):
			s += points[i].distance_to(points[i - 1])
			if points[i].y < BROKEN_AT:
				slide.end_s = s
				break
	elif spec.kind == JAMMED:
		slide.jam_s = slide.length * 0.55
	var box := AABB(points[0], Vector3.ZERO)
	for p in points:
		box = box.expand(p)
	slide.box = box.grow(TUBE + 0.4)
	return slide


## The angle round the spiral where it runs along `along` (turn: +1 or -1).
static func _angle_for(along: Vector3, turn: float) -> float:
	# Running with increasing angle the tangent is (-sin, cos); with decreasing, (sin, -cos).
	if turn > 0.0:
		return atan2(-along.x, along.z)
	return atan2(along.x, -along.z)


static func _dir(wall: int) -> Vector3:
	return Vector3(HouseLayout.STEPS[wall].x, 0, HouseLayout.STEPS[wall].y)


static func path_length(points: PackedVector3Array) -> float:
	var total := 0.0
	for i in range(1, points.size()):
		total += points[i].distance_to(points[i - 1])
	return total


## Position and direction `s` metres down a slide.
static func point(slide: Dictionary, s: float) -> Array[Vector3]:
	return Player.vent_point(slide.path, s)


## Where you stand to get in (on the floor of the start room).
static func mouth(slide: Dictionary) -> Vector3:
	var p: Vector3 = (slide.path as PackedVector3Array)[0]
	return Vector3(p.x, HouseLayout.floor_y((slide.start as Vector3i).z), p.z) - _dir(slide.wall) * 0.9


## Where you land, on the ground past the end of the tube.
static func landing(slide: Dictionary) -> Vector3:
	var path: PackedVector3Array = slide.path
	var end := path[path.size() - 1]
	return Vector3(end.x, 0.0, end.z) + _dir(slide.out) * 1.2


## The splash pool past the end of a slide: room-local in the run-out room.
static func pool_rect(slide: Dictionary) -> Rect2:
	var at := landing(slide) + _dir(slide.out) * 0.6
	var room := HouseLayout.room_at(at)
	var local := at - HouseLayout.room_origin(room)
	var out := _dir(slide.out)
	var extent := Vector2(3.8, 3.2) if absf(out.x) > 0.5 else Vector2(3.2, 3.8)
	return Rect2(Vector2(local.x, local.z) - extent / 2.0, extent)


## The slide a point is inside, and how far down it: {slide, s} or {}.
static func slide_at(slides: Array[Dictionary], at: Vector3, near := 0.9) -> Dictionary:
	var best := {}
	var nearest := near
	for slide in slides:
		if not (slide.box as AABB).has_point(at):
			continue
		var path: PackedVector3Array = slide.path
		var s := 0.0
		for i in range(1, path.size()):
			var piece := path[i].distance_to(path[i - 1])
			if s > float(slide.end_s):
				break
			var on := Geometry3D.get_closest_point_to_segment(at, path[i - 1], path[i])
			var d := on.distance_to(at)
			if d < nearest:
				nearest = d
				best = {"slide": slide, "s": minf(s + on.distance_to(path[i - 1]), float(slide.end_s))}
			s += piece
	return best


# --- Furnishing --------------------------------------------------------------

## A few pieces, mostly against the outer walls, so the hall stays open.
static func _furnish(layout: HouseLayout, room: Vector3i) -> Array:
	if layout.voids.has(room):
		return []
	if layout.towers.has(room):
		var slide: Dictionary = layout.towers[room]
		var tower := layout._piece(&"slide_tower", HouseLayout.room_centre(room), Vector3(6.6, 4.0, 6.6), 0.0, -1, -1, -1)
		tower.slide = slide.id
		return [tower]
	if layout.gaps.has(room):
		return []
	var rng := HouseLayout.stream(layout.seed_value, "hall/%d/%d/%d" % [room.x, room.y, room.z])
	var link: Dictionary = layout.link_rooms.get(room, {})
	var busy_wall: int = link.wall if not link.is_empty() else -1
	var outer: Array[int] = []
	for wall in 4:
		var next := room + Vector3i(HouseLayout.STEPS[wall].x, HouseLayout.STEPS[wall].y, 0)
		if next.x < 0 or next.y < 0 or next.x >= SIZE or next.y >= SIZE:
			if wall != busy_wall and not (room == layout.exit_room and wall == HouseLayout.NORTH):
				outer.append(wall)
	var keep_clear := _keep_clear(layout, room)
	var pieces := []
	var upper := room.z > 0
	# A locker to hide in, against an outer wall.
	if not outer.is_empty() and rng.randf() < (0.45 if upper else 0.55):
		var wall: int = outer[rng.randi_range(0, outer.size() - 1)]
		var corners: Array[int] = []
		for corner in 4:
			var walls := HouseLayout._corner_walls(corner)
			# Not in a corner a ramp runs into.
			if wall in walls and not (busy_wall in walls and link.kind == HouseLayout.RAMP):
				corners.append(corner)
		if not corners.is_empty():
			var corner: int = corners[rng.randi_range(0, corners.size() - 1)]
			var walls := HouseLayout._corner_walls(corner)
			# Told the other wall is busy, it stands against this one.
			pieces.append(layout._corner_piece(room, &"hideout", corner, rng, walls[0] if walls[1] == wall else walls[1]))
	# Junk never stands in front of a locker.
	var junk_clear := keep_clear.duplicate()
	var origin := HouseLayout.room_origin(room)
	for piece: Dictionary in pieces:
		var access := HouseLayout.hideout_access(piece) - origin
		junk_clear.append(Rect2(Vector2(access.x, access.z) - Vector2(1.0, 1.0), Vector2(2.0, 2.0)))
		var half := Vector2(piece.size.x, piece.size.z) / 2.0
		junk_clear.append(Rect2(Vector2(piece.pos.x - origin.x, piece.pos.z - origin.z) - half, half * 2.0))
	var junk := []
	# Junk along the outer walls: rusted stairs, scaffolding, debris.
	for wall in outer:
		if rng.randf() < (0.35 if upper else 0.6):
			var kind: StringName = [&"debris", &"debris", &"rusty_stairs", &"scaffold"][rng.randi_range(0, 3 if not upper else 1)]
			var size: Vector3 = HouseLayout.PIECES[kind]
			var footprint := size if wall == HouseLayout.NORTH or wall == HouseLayout.SOUTH else Vector3(size.z, size.y, size.x)
			var along := rng.randf_range(2.0, HouseLayout.ROOM - 2.0)
			junk.append(layout._piece(kind, HouseLayout.room_origin(room) + HouseLayout.wall_point(wall, along, 0.12 + size.z / 2.0),
				footprint, HouseLayout.wall_yaw(wall), wall, -1, -1))
	# Out on the ground floor: now and then a heap of debris or a scaffold tower.
	if not upper and outer.is_empty() and rng.randf() < 0.45:
		var kind: StringName = &"debris" if rng.randf() < 0.65 else &"scaffold"
		var size: Vector3 = HouseLayout.PIECES[kind]
		var spot := Vector3(rng.randf_range(2.0, 6.0), 0.0, rng.randf_range(2.0, 4.6))
		junk.append(layout._piece(kind, HouseLayout.room_origin(room) + spot, size, 0.0, -1, -1, -1))
	pieces = pieces.filter(func(piece: Dictionary) -> bool: return not layout._overlaps(piece, room, keep_clear))
	pieces.append_array(junk.filter(func(piece: Dictionary) -> bool: return not layout._overlaps(piece, room, junk_clear)))
	var required := layout._required_cells(room)
	for piece: Dictionary in pieces:
		if piece.kind == &"hideout":
			required.append(HouseLayout._cell(HouseLayout.hideout_access(piece) - origin))
	for rect in keep_clear:
		required.append(HouseLayout._cell(Vector3(rect.get_center().x, 0, rect.get_center().y)))
	while not pieces.is_empty() and not HouseLayout._connected(layout._room_grid(room, pieces, layout._link_blocks(room)), required):
		pieces.pop_back()
	# Each slide's mouth: the end of the tube sits in its start room, solid from outside.
	for slide in layout.slides:
		if slide.start != room:
			continue
		var into := _dir(slide.wall)
		var lip: Vector3 = (slide.path as PackedVector3Array)[0]
		var at := Vector3(lip.x, HouseLayout.floor_y(room.z), lip.z) + into * 0.35
		var footprint := Vector3(1.5, 1.5, 0.7) if absf(into.z) > 0.5 else Vector3(0.7, 1.5, 1.5)
		var mouth_piece := layout._piece(&"slide_mouth", at, footprint, 0.0, -1, -1, -1)
		mouth_piece.slide = slide.id
		pieces.append(mouth_piece)
	# The slides' run-out tubes lie across their rooms at knee to head height.
	for slide in layout.slides:
		var path: PackedVector3Array = slide.path
		if slide.kind == BROKEN or HouseLayout.room_at(Vector3(path[path.size() - 1].x, 0.0, path[path.size() - 1].z)) != room:
			continue
		var out := _dir(slide.out)
		var end := Vector3(path[path.size() - 1].x, 0.0, path[path.size() - 1].z)
		# From inside the tower's fence to the end: no gap to squeeze into beside the column.
		var edge_at := end - out * (RUN_OUT + 0.8)
		var middle := (edge_at + end) / 2.0
		var long := RUN_OUT + 0.85
		var footprint := Vector3(long, 1.7, TUBE * 2.0 + 0.1) if absf(out.x) > 0.5 else Vector3(TUBE * 2.0 + 0.1, 1.7, long)
		var tube := layout._piece(&"slide_run", middle, footprint, 0.0, -1, -1, -1)
		tube.slide = slide.id
		pieces.append(tube)
	return pieces


## Room-local places that must stay clear: the pool, each slide mouth and landing.
static func _keep_clear(layout: HouseLayout, room: Vector3i) -> Array[Rect2]:
	var found: Array[Rect2] = []
	var origin := HouseLayout.room_origin(room)
	if layout.pools.has(room):
		found.append(layout.pools[room])
	for slide in layout.slides:
		for at: Vector3 in [mouth(slide), landing(slide)]:
			if HouseLayout.room_at(at + Vector3(0, 0.1, 0)) == room:
				var local := at - origin
				found.append(Rect2(Vector2(local.x, local.z) - Vector2(1.1, 1.1), Vector2(2.2, 2.2)))
	return found
