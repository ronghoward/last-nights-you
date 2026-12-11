class_name DreamMap
extends Control
## What you remember of the pit, with every route you have taken through it.

const ROOM_PIXELS := 100.0

var night: Night


## Rooms seen tonight or crossed on any remembered night.
static func known_rooms(visited: Dictionary[Vector2i, bool], tracks: Array[EchoTrack]) -> Dictionary[Vector2i, bool]:
	var known := visited.duplicate()
	for track in tracks:
		for point in track.points:
			known[HouseLayout.room_at(Vector3(point.x, 0, point.y))] = true
	return known


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	if night == null:
		return
	var font := UiKit.serif()
	var span := night.plan.size * ROOM_PIXELS
	var corner := (size - Vector2(span, span)) / 2.0
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.015, 0.05, 0.72))
	draw_rect(Rect2(corner, Vector2(span, span)).grow(26), Color(UiKit.INK, 0.95))
	var known := known_rooms(night.visited, night.run.tracks)
	for room in known:
		if room.x < 0 or room.y < 0 or room.x >= night.plan.size or room.y >= night.plan.size:
			continue
		var rect := Rect2(corner + Vector2(room) * ROOM_PIXELS, Vector2.ONE * ROOM_PIXELS).grow(-3)
		var theme_name: StringName = night.layout.themes[room]
		var tone: Color = HouseBuilder.LOOKS[theme_name].balls[0].lerp(Color(0.5, 0.5, 0.5), 0.25)
		draw_rect(rect, tone.darkened(0.45))
		draw_rect(rect, tone.lightened(0.15), false, 2.0)
		draw_string(font, rect.position + Vector2(7, 17), String(theme_name), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.6))
		for next in night.layout.neighbours(room, night.plan.size):
			var middle := corner + (Vector2(room) + Vector2(next) + Vector2.ONE) / 2.0 * ROOM_PIXELS
			draw_rect(Rect2(middle - Vector2(9, 9), Vector2(18, 18)), tone.darkened(0.2))
	for old in night.run.tracks:
		var color := Echo.day_color(old.night)
		var line := PackedVector2Array()
		for i in range(0, old.points.size(), 4):
			line.append(corner + old.points[i] / HouseLayout.ROOM * ROOM_PIXELS)
		if line.size() >= 2:
			draw_polyline(line, Color(color, 0.8), 2.5, true)
		_tag(line[0], Echo.DAYS[Echo.day_index(old.night)], color)
	if known.has(night.layout.exit_room):
		var at := corner + (Vector2(night.layout.exit_room) + Vector2(0.5, 0.05)) * ROOM_PIXELS
		_tag(at, "DOOR OPEN" if night.door.open else "DOOR", UiKit.GOLD)
	for lost_key in night.keys:
		if night.visited.has(lost_key.room):
			var at := corner + Vector2(lost_key.position.x, lost_key.position.z) / HouseLayout.ROOM * ROOM_PIXELS
			Hud.draw_key(self, at, 0.7, Color(UiKit.GOLD, 0.45) if lost_key.found else UiKit.GOLD, lost_key.found)
	if night.run.level(&"deja_vu") > 0:
		for echo in night.echoes:
			var at := corner + Vector2(echo.position.x, echo.position.z) / HouseLayout.ROOM * ROOM_PIXELS
			draw_circle(at, 8.0, Color.WHITE)
			draw_circle(at, 6.0, Echo.day_color(echo.track.night))
	var me := corner + Vector2(night.player.position.x, night.player.position.z) / HouseLayout.ROOM * ROOM_PIXELS
	var facing := night.player.facing_yaw()
	var ahead := Vector2(sin(facing), cos(facing))
	draw_colored_polygon(PackedVector2Array([me + ahead * 14, me - ahead * 8 + ahead.orthogonal() * 8, me - ahead * 8 - ahead.orthogonal() * 8]), Color.WHITE)


func _tag(at: Vector2, text: String, color: Color) -> void:
	var font := UiKit.serif()
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	draw_rect(Rect2(at - Vector2(width / 2 + 5, 10), Vector2(width + 10, 20)), Color(UiKit.INK, 0.95))
	draw_rect(Rect2(at - Vector2(width / 2 + 5, 10), Vector2(width + 10, 20)), color, false, 1.5)
	draw_string(font, at + Vector2(-width / 2, 5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, color)
