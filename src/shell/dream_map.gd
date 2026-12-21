class_name DreamMap
extends Control
## What you remember of the floor you are on: rooms seen, the way between
## floors, gaps, keys, and the way you came tonight.

const ROOM_PIXELS := 64.0

var night: Night


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	if night == null:
		return
	var font := UiKit.serif()
	var level := HouseLayout.level_at(night.player.position.y)
	var span := night.plan.size * ROOM_PIXELS
	var corner := (size - Vector2(span, span)) / 2.0
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.015, 0.05, 0.72))
	draw_rect(Rect2(corner, Vector2(span, span)).grow(26), Color(UiKit.INK, 0.95))
	var title := "Floor %d" % (level + 1)
	draw_string(font, corner + Vector2(0, -34), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UiKit.GOLD)
	for room: Vector3i in night.visited:
		if room.z != level or not HouseLayout.is_open(room, night.plan.size):
			continue
		var cell := Vector2(room.x, room.y)
		var rect := Rect2(corner + cell * ROOM_PIXELS, Vector2.ONE * ROOM_PIXELS).grow(-3)
		var theme_name: StringName = night.layout.themes[room]
		var tone: Color = HouseBuilder.looks_for(night.layout)[theme_name].balls[0].lerp(Color(0.5, 0.5, 0.5), 0.25)
		draw_rect(rect, tone.darkened(0.45))
		draw_rect(rect, tone.lightened(0.15), false, 2.0)
		for next in night.layout.neighbours(room, night.plan.size):
			if next.z != room.z:
				continue
			var middle := corner + (cell + Vector2(next.x, next.y) + Vector2.ONE) / 2.0 * ROOM_PIXELS
			draw_rect(Rect2(middle - Vector2(7, 7), Vector2(14, 14)), tone.darkened(0.2))
		var gap := night.layout.gap_in(room, night.plan.size)
		if not gap.is_empty():
			var hole: Rect2 = gap.rect
			var shown := Rect2(rect.position + hole.position / HouseLayout.ROOM * ROOM_PIXELS, hole.size / HouseLayout.ROOM * ROOM_PIXELS)
			draw_rect(shown, Color(0.0, 0.0, 0.0, 0.9))
			draw_rect(shown, UiKit.DANGER if gap.deadly else UiKit.MUTED, false, 1.5)
		for vent: Dictionary in night.layout.vent_rooms.get(room, []):
			if vent.stage > night.plan.size:
				continue
			var mouth := HouseLayout.vent_mouth(vent, room)
			var spot := corner + Vector2(mouth.x, mouth.z) / HouseLayout.ROOM * ROOM_PIXELS
			draw_rect(Rect2(spot - Vector2(5, 5), Vector2(10, 10)), Color(0.75, 0.78, 0.82), false, 1.5)
			var other: Vector3i = (vent.rooms as Array)[1] if room == (vent.rooms as Array)[0] else (vent.rooms as Array)[0]
			var note := "vent" if other.z == room.z else ("vent up" if other.z > room.z else "vent down")
			draw_string(font, spot + Vector2(7, 4), note, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.75, 0.78, 0.82))
		var link: Dictionary = night.layout.link_rooms.get(room, {})
		if not link.is_empty() and link.stage <= night.plan.size:
			var going := "up" if link.room == room else "down"
			var symbol := {HouseLayout.LADDER: "H", HouseLayout.NET: "#", HouseLayout.RAMP: "/"}[link.kind] as String
			draw_string(font, rect.position + Vector2(6, ROOM_PIXELS - 12), "%s %s" % [symbol, going], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.8, 0.9, 1.0))
	if level == night.layout.exit_room.z and night.visited.has(night.layout.exit_room):
		var at := corner + (Vector2(night.layout.exit_room.x, night.layout.exit_room.y) + Vector2(0.5, 0.08)) * ROOM_PIXELS
		_tag(at, "DOOR OPEN" if night.door.open else "DOOR", UiKit.GOLD)
	for lost_key in night.keys:
		if lost_key.room.z == level and night.visited.has(lost_key.room):
			var at := corner + Vector2(lost_key.position.x, lost_key.position.z) / HouseLayout.ROOM * ROOM_PIXELS
			Hud.draw_key(self, at, 0.6, Color(UiKit.GOLD, 0.45) if lost_key.found else UiKit.GOLD, lost_key.found)
	# Tonight's way through this floor.
	var line := PackedVector2Array()
	for point in night.route:
		if HouseLayout.level_at(point.y) == level:
			line.append(corner + Vector2(point.x, point.z) / HouseLayout.ROOM * ROOM_PIXELS)
		elif line.size() >= 2:
			draw_polyline(line, Color(Days.day_color(night.run.night), 0.7), 2.0, true)
			line.clear()
		else:
			line.clear()
	if line.size() >= 2:
		draw_polyline(line, Color(Days.day_color(night.run.night), 0.7), 2.0, true)
	var me := corner + Vector2(night.player.position.x, night.player.position.z) / HouseLayout.ROOM * ROOM_PIXELS
	var facing := night.player.facing_yaw()
	var ahead := Vector2(sin(facing), cos(facing))
	draw_colored_polygon(PackedVector2Array([me + ahead * 12, me - ahead * 7 + ahead.orthogonal() * 7, me - ahead * 7 - ahead.orthogonal() * 7]), Color.WHITE)


func _tag(at: Vector2, text: String, color: Color) -> void:
	var font := UiKit.serif()
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	draw_rect(Rect2(at - Vector2(width / 2 + 5, 10), Vector2(width + 10, 20)), Color(UiKit.INK, 0.95))
	draw_rect(Rect2(at - Vector2(width / 2 + 5, 10), Vector2(width + 10, 20)), color, false, 1.5)
	draw_string(font, at + Vector2(-width / 2, 5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, color)
