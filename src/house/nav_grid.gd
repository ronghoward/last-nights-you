class_name NavGrid
extends RefCounted
## Walkable half-metre grid for the open part of the house.
##
## A doorway between rooms at different floor heights is impassable for a
## past self: the opening in a raised room starts at its deck, so nothing
## can walk from the pit floor through it. Those doorways are blocked here,
## and the echo never routes through them.

const CELL := 0.5
const BODY := 0.35
const PER_ROOM := 16

var _grid := AStarGrid2D.new()
var _cells: int
## Floor height of every room the grid knows about.
var _levels: Dictionary[Vector2i, float] = {}
## The house this grid was built from, for callers that need room floors.
var layout: HouseLayout


static func build(layout: HouseLayout, size: int) -> NavGrid:
	var nav := NavGrid.new()
	nav._cells = size * PER_ROOM
	nav._levels = layout.levels
	nav.layout = layout
	nav._grid.region = Rect2i(0, 0, nav._cells, nav._cells)
	nav._grid.cell_size = Vector2(CELL, CELL)
	nav._grid.offset = Vector2(CELL, CELL) / 2.0
	nav._grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav._grid.update()
	for room in layout.open_rooms(size):
		nav._block_walls(layout, room, size)
		for piece: Dictionary in layout.furniture[room]:
			# The climbing frame stands in the pit below the deck: it is not
			# walkable floor, only a solid to get around.
			if piece.kind == &"climb":
				continue
			nav._block_box(piece.pos, piece.size)
	return nav


func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var start := _free_near(from)
	var goal := _free_near(to)
	var points := PackedVector3Array()
	if start.x < 0 or goal.x < 0:
		return points
	for cell in _grid.get_id_path(start, goal):
		points.append(Vector3(cell.x * CELL + CELL / 2.0, floor_at(cell), cell.y * CELL + CELL / 2.0))
	return points


## The floor a cell stands on: the raised deck of its room, or the pit floor.
func floor_at(cell: Vector2i) -> float:
	var centre := Vector3(cell.x * CELL + CELL / 2.0, 0.0, cell.y * CELL + CELL / 2.0)
	return _levels.get(HouseLayout.room_at(centre), 0.0)


func is_reachable(from: Vector3, to: Vector3) -> bool:
	var a := cell_of(from)
	var b := cell_of(to)
	return is_free(from) and is_free(to) and (a == b or not _grid.get_id_path(a, b).is_empty())


func is_free(pos: Vector3) -> bool:
	var cell := cell_of(pos)
	return _grid.is_in_boundsv(cell) and not _grid.is_point_solid(cell)


static func cell_of(pos: Vector3) -> Vector2i:
	return Vector2i(floori(pos.x / CELL), floori(pos.z / CELL))


func _block_walls(layout: HouseLayout, room: Vector2i, size: int) -> void:
	for wall in 4:
		var neighbour := room + HouseLayout.STEPS[wall]
		var open: bool = layout.has_door(room, neighbour, size)
		# Doorways up to a raised room, or down into one, are impassable
		# for anything that walks the floor: block the wall behind them.
		var passable: bool = open and _levels.get(room, 0.0) == _levels.get(neighbour, 0.0)
		for i in PER_ROOM:
			var along := (i + 0.5) * CELL
			if passable and absf(along - HouseLayout.ROOM / 2.0) + BODY <= HouseLayout.DOOR_WIDTH / 2.0:
				continue
			var local := HouseLayout.wall_point(wall, along, CELL / 2.0)
			_grid.set_point_solid(cell_of(HouseLayout.room_origin(room) + local))


func _block_box(pos: Vector3, size: Vector3) -> void:
	var half := Vector2(size.x, size.z) / 2.0 + Vector2(BODY, BODY)
	var low := cell_of(pos - Vector3(half.x, 0.0, half.y))
	var high := cell_of(pos + Vector3(half.x, 0.0, half.y))
	for y in range(low.y, high.y + 1):
		for x in range(low.x, high.x + 1):
			var centre := Vector2(x + 0.5, y + 0.5) * CELL
			if absf(centre.x - pos.x) < half.x and absf(centre.y - pos.z) < half.y and _grid.is_in_bounds(x, y):
				_grid.set_point_solid(Vector2i(x, y))


func _free_near(pos: Vector3) -> Vector2i:
	var cell := cell_of(pos).clampi(0, _cells - 1)
	if not _grid.is_point_solid(cell):
		return cell
	var best := Vector2i(-1, -1)
	var best_distance := INF
	for y in range(cell.y - 4, cell.y + 5):
		for x in range(cell.x - 4, cell.x + 5):
			if _grid.is_in_bounds(x, y) and not _grid.is_point_solid(Vector2i(x, y)):
				var distance := Vector2(pos.x, pos.z).distance_squared_to(Vector2(x + 0.5, y + 0.5) * CELL)
				if distance < best_distance:
					best_distance = distance
					best = Vector2i(x, y)
	return best
