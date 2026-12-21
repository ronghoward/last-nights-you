class_name NavGraph
extends RefCounted
## Walkable half-metre grids, one per floor, joined by ladders, nets, ramps
## and (one way, for those who dare) drops through gaps in the floor.
##
## A route on one floor is a grid path. A route between floors is the
## cheapest chain of links, each same-floor leg a grid path; leg lengths are
## cached for the night.

const CELL := 0.5
const BODY := 0.35
const PER_ROOM := 16
## Seconds per metre on each kind of link, as walking metres (3 m/s).
const CLIMB_COST := 2.0
const RAMP_COST := 1.15
const DROP_COST := 0.6
## Crawling a vent at 1.4 m/s, in walking metres.
const CRAWL_COST := 3.0 / 1.4
## How fast the monster rides a slide, m/s (CR14).
const RIDE_SPEED := 7.5

var layout: HouseLayout
var size := 0
var _cells := 0
var _grids: Array[AStarGrid2D] = []
## {id, kind, a: Vector3, b: Vector3, both_ways, cost, via: PackedVector3Array}
var _links: Array[Dictionary] = []
var _leg_cache := {}


static func build(new_layout: HouseLayout, new_size: int) -> NavGraph:
	var nav := NavGraph.new()
	nav.layout = new_layout
	nav.size = new_size
	nav._cells = new_size * PER_ROOM
	for level in HouseLayout.FLOORS:
		var grid := AStarGrid2D.new()
		grid.region = Rect2i(0, 0, nav._cells, nav._cells)
		grid.cell_size = Vector2(CELL, CELL)
		grid.offset = Vector2(CELL, CELL) / 2.0
		grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		grid.update()
		nav._grids.append(grid)
	for room in new_layout.open_rooms(new_size):
		nav._block_room(room)
	nav._add_links()
	return nav


static func cell_of(pos: Vector3) -> Vector2i:
	return Vector2i(floori(pos.x / CELL), floori(pos.z / CELL))


func floor_of(pos: Vector3) -> int:
	return HouseLayout.level_at(pos.y)


func is_free(pos: Vector3) -> bool:
	var grid := _grids[floor_of(pos)]
	var cell := cell_of(pos)
	return grid.is_in_boundsv(cell) and not grid.is_point_solid(cell)


## Whether a point is over a hole in the floor (a gap, hatch or ramp opening).
func is_over_gap(pos: Vector3) -> bool:
	var room := HouseLayout.room_at(pos)
	if not HouseLayout.is_open(room, size):
		return false
	var local := pos - HouseLayout.room_origin(room)
	for hole in layout.holes(room, size):
		if hole.has_point(Vector2(local.x, local.z)):
			return true
	return false


func is_reachable(from: Vector3, to: Vector3, allow_drops := false) -> bool:
	if not is_free(from) or not is_free(to):
		return false
	if floor_of(from) == floor_of(to) and cell_of(from) == cell_of(to):
		return true
	return not path(from, to, allow_drops).is_empty()


## Metres along the route, or INF when there is none.
func route_distance(from: Vector3, to: Vector3, allow_drops := false) -> float:
	var plan := _plan(from, to, allow_drops)
	return plan.cost if not plan.is_empty() else INF


func path(from: Vector3, to: Vector3, allow_drops := false) -> PackedVector3Array:
	var plan := _plan(from, to, allow_drops)
	return plan.points if not plan.is_empty() else PackedVector3Array()


## The link a route uses next from `from`, if it leaves this floor: {kind, a, b} or {}.
func next_link(from: Vector3, to: Vector3, allow_drops := false) -> Dictionary:
	var plan := _plan(from, to, allow_drops)
	return plan.get("first_link", {})


func links() -> Array[Dictionary]:
	return _links


func _plan(from: Vector3, to: Vector3, allow_drops: bool) -> Dictionary:
	var fa := floor_of(from)
	var fb := floor_of(to)
	var start := _free_near(fa, from)
	var goal := _free_near(fb, to)
	if start.x < 0 or goal.x < 0:
		return {}
	if fa == fb:
		var direct := _grids[fa].get_id_path(start, goal)
		if not direct.is_empty() or start == goal:
			return {"cost": _length(direct), "points": _points(fa, direct)}
	# Dijkstra over: 0 = start, 1 = goal, then both ends of every usable link.
	var nodes: Array[Dictionary] = [{"floor": fa, "cell": start}, {"floor": fb, "cell": goal}]
	var partner := {}
	for link in _links:
		if link.kind == HouseLayout.RAMP or link.both_ways or allow_drops:
			var ia := nodes.size()
			nodes.append({"floor": floor_of(link.a), "cell": _free_near(floor_of(link.a), link.a), "link": link, "end": 0})
			nodes.append({"floor": floor_of(link.b), "cell": _free_near(floor_of(link.b), link.b), "link": link, "end": 1})
			partner[ia] = ia + 1
			if link.both_ways:
				partner[ia + 1] = ia
	var best := {0: 0.0}
	var came := {}
	var done := {}
	while true:
		var u := -1
		var u_cost := INF
		for id: int in best:
			if not done.has(id) and best[id] < u_cost:
				u = id
				u_cost = best[id]
		if u < 0 or u == 1:
			break
		done[u] = true
		var here: Dictionary = nodes[u]
		if here.cell.x < 0:
			continue
		for v in nodes.size():
			if v == u or done.has(v):
				continue
			var there: Dictionary = nodes[v]
			var step := INF
			if partner.get(u, -1) == v:
				step = (here.link as Dictionary).cost
			elif there.floor == here.floor and there.cell.x >= 0:
				step = _leg(here.floor, here.cell, there.cell)
			if step < INF and u_cost + step < float(best.get(v, INF)):
				best[v] = u_cost + step
				came[v] = u
	if not best.has(1):
		return {}
	var chain: Array[int] = [1]
	while chain[0] != 0:
		chain.push_front(came[chain[0]])
	var points := PackedVector3Array()
	var first_link := {}
	for i in range(chain.size() - 1):
		var a: Dictionary = nodes[chain[i]]
		var b: Dictionary = nodes[chain[i + 1]]
		if partner.get(chain[i], -1) == chain[i + 1]:
			var link: Dictionary = a.link
			if first_link.is_empty():
				first_link = link
			points.append_array(link.via if a.end == 0 else _reversed(link.via))
		else:
			points.append_array(_points(a.floor, _grids[a.floor].get_id_path(a.cell, b.cell)))
	return {"cost": best[1], "points": points, "first_link": first_link}


func _leg(level: int, a: Vector2i, b: Vector2i) -> float:
	var low := a if a < b else b
	var high := b if a < b else a
	var cache_key := (((level * _cells + low.x) * _cells + low.y) * _cells + high.x) * _cells + high.y
	if _leg_cache.has(cache_key):
		return _leg_cache[cache_key]
	var route := _grids[level].get_id_path(a, b)
	var cost := INF if route.is_empty() and a != b else _length(route)
	_leg_cache[cache_key] = cost
	return cost


static func _length(cells: Array[Vector2i]) -> float:
	var total := 0.0
	for i in range(1, cells.size()):
		total += Vector2(cells[i] - cells[i - 1]).length() * CELL
	return total


func _points(level: int, cells: Array[Vector2i]) -> PackedVector3Array:
	var points := PackedVector3Array()
	var y := HouseLayout.floor_y(level)
	for cell in cells:
		points.append(Vector3(cell.x * CELL + CELL / 2.0, y, cell.y * CELL + CELL / 2.0))
	return points


static func _reversed(points: PackedVector3Array) -> PackedVector3Array:
	var back := PackedVector3Array()
	for i in range(points.size() - 1, -1, -1):
		back.append(points[i])
	return back


func _block_room(room: Vector3i) -> void:
	var grid := _grids[room.z]
	var origin := HouseLayout.room_origin(room)
	for wall in 4:
		var next := room + Vector3i(HouseLayout.STEPS[wall].x, HouseLayout.STEPS[wall].y, 0)
		var open := layout.has_door(room, next, size)
		for i in PER_ROOM:
			var along := (i + 0.5) * CELL
			if open and (layout.open_edge() or absf(along - HouseLayout.ROOM / 2.0) + BODY <= HouseLayout.DOOR_WIDTH / 2.0):
				continue
			grid.set_point_solid(cell_of(origin + HouseLayout.wall_point(wall, along, CELL / 2.0)))
	# The hall's steel columns stand at the inner crossings of the grid (CR14).
	if layout.open_edge() and room.x > 0 and room.y > 0:
		_block_rect(grid, Rect2(Vector2(origin.x, origin.z) - Vector2(0.17, 0.17), Vector2(0.34, 0.34)).grow(BODY))
	for piece: Dictionary in layout.furniture[room]:
		_block_rect(grid, Rect2(Vector2(piece.pos.x, piece.pos.z) - Vector2(piece.size.x, piece.size.z) / 2.0,
			Vector2(piece.size.x, piece.size.z)).grow(BODY))
	var flat := Vector2(origin.x, origin.z)
	for hole in layout.holes(room, size):
		_block_rect(grid, Rect2(hole.position + flat, hole.size).grow(BODY * 0.6))
	for rect in layout.vent_rects(room, size):
		_block_rect(grid, Rect2(rect.position + flat, rect.size).grow(BODY))
	var link: Dictionary = layout.link_rooms.get(room, {})
	if not link.is_empty() and link.stage <= size and link.room == room:
		for block in layout._link_blocks(room):
			_block_rect(grid, Rect2(block.position + flat, block.size).grow(BODY))


func _block_rect(grid: AStarGrid2D, rect: Rect2) -> void:
	var low := Vector2i(floori(rect.position.x / CELL), floori(rect.position.y / CELL))
	var high := Vector2i(floori(rect.end.x / CELL), floori(rect.end.y / CELL))
	for z in range(low.y, high.y + 1):
		for x in range(low.x, high.x + 1):
			var centre := Vector2(x + 0.5, z + 0.5) * CELL
			if rect.has_point(centre) and grid.is_in_bounds(x, z):
				grid.set_point_solid(Vector2i(x, z))


func _add_links() -> void:
	for link in layout.open_links(size):
		var ends := HouseLayout.link_ends(link)
		var origin := HouseLayout.room_origin(link.room)
		var via := PackedVector3Array()
		var cost := 0.0
		if link.kind == HouseLayout.RAMP:
			via.append(ends[0])
			for along: float in [HouseLayout.RAMP_FOOT, (HouseLayout.RAMP_FOOT + HouseLayout.RAMP_TOP) / 2.0, HouseLayout.RAMP_TOP, HouseLayout.RAMP_END - 0.3]:
				via.append(origin + HouseLayout.ramp_point(link, along, HouseLayout.RAMP_WIDTH * 0.5) + Vector3(0, HouseLayout.ramp_height(along), 0))
			via.append(ends[1])
			cost = (HouseLayout.RAMP_END - HouseLayout.RAMP_FOOT + 2.0) * RAMP_COST
		else:
			via.append(ends[0])
			via.append(origin + HouseLayout.wall_point(link.wall, HouseLayout.ROOM / 2.0, 0.55))
			via.append(origin + HouseLayout.wall_point(link.wall, HouseLayout.ROOM / 2.0, 0.55) + Vector3(0, HouseLayout.HEIGHT, 0))
			via.append(ends[1])
			cost = HouseLayout.HEIGHT * CLIMB_COST * (1.4 if link.kind == HouseLayout.NET else 1.0) + 2.0
		_links.append({"id": link.id, "kind": link.kind, "a": ends[0], "b": ends[1], "both_ways": true, "cost": cost, "via": via})
	# Vents: crawled both ways, mouth to mouth.
	for vent in layout.open_vents(size):
		var via: PackedVector3Array = vent.path
		_links.append({"id": 1000 + vent.id, "kind": HouseLayout.VENT, "vent": vent, "a": via[0], "b": via[via.size() - 1], "both_ways": true,
			"cost": HouseLayout.vent_length(vent) * CRAWL_COST, "via": via})
	# The waterpark's working slides (CR14 M3): one way, quick, for the monster
	# (they count as drops, which only it takes). Never the broken or jammed one.
	for slide in layout.slides:
		if slide.kind != WaterHall.OK:
			continue
		var via := PackedVector3Array([WaterHall.mouth(slide)])
		via.append_array(slide.path)
		via.append(WaterHall.landing(slide))
		_links.append({"id": 2000 + int(slide.id), "kind": &"slide", "slide": slide, "a": via[0], "b": via[via.size() - 1],
			"both_ways": false, "cost": float(slide.length) / RIDE_SPEED * 3.0 + 2.0, "via": via})
	# One-way drops through the gaps in upper floors.
	for room in layout.open_rooms(size):
		var gap := layout.gap_in(room, size)
		if gap.is_empty() or gap.deadly:
			continue
		var origin := HouseLayout.room_origin(room)
		var rect: Rect2 = gap.rect
		var centre := origin + Vector3(rect.get_center().x, 0, rect.get_center().y)
		for edge: Vector2 in [Vector2(rect.position.x - 0.7, rect.get_center().y), Vector2(rect.end.x + 0.7, rect.get_center().y),
				Vector2(rect.get_center().x, rect.position.y - 0.7), Vector2(rect.get_center().x, rect.end.y + 0.7)]:
			var top := origin + Vector3(edge.x, 0, edge.y)
			if not is_free(top):
				continue
			var landing := centre - Vector3(0, HouseLayout.HEIGHT, 0)
			var via := PackedVector3Array([top, centre, landing])
			_links.append({"id": -1 - _links.size(), "kind": &"drop", "a": top, "b": landing, "both_ways": false,
				"cost": HouseLayout.HEIGHT * DROP_COST + 1.0, "via": via})
			break


func _free_near(level: int, pos: Vector3) -> Vector2i:
	var grid := _grids[level]
	var cell := cell_of(pos).clampi(0, _cells - 1)
	if not grid.is_point_solid(cell):
		return cell
	var best := Vector2i(-1, -1)
	var best_distance := INF
	for z in range(cell.y - 4, cell.y + 5):
		for x in range(cell.x - 4, cell.x + 5):
			if grid.is_in_bounds(x, z) and not grid.is_point_solid(Vector2i(x, z)):
				var distance := Vector2(pos.x, pos.z).distance_squared_to(Vector2(x + 0.5, z + 0.5) * CELL)
				if distance < best_distance:
					best_distance = distance
					best = Vector2i(x, z)
	return best
