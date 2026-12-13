class_name HabitMemory
extends RefCounted
## What the Tall One remembers of how you play, for the current week only
## (monster rules M1-M5). A night's RouteLog is learned when the night ends.

const DECAY := 0.7
const LAST_NIGHT := 2.0
const ESCAPE_WINDOW := 60.0
const MAX_ENTRIES := 400

## Room -> weight: where you spend your time.
var room_heat: Dictionary[Vector3i, float] = {}
## Hideout id -> nights it was used.
var hideouts_used: Dictionary[int, int] = {}
## Hideout ids the Tall One has checked this week (HD4): fingers stay until
## the week ends.
var checked: Dictionary[int, bool] = {}
## Link or vent id -> nights it was used.
var links_used: Dictionary[int, int] = {}
var jump_spots: Dictionary[Vector3i, int] = {}
var key_rooms: Dictionary[Vector3i, bool] = {}
var escape_rooms: Dictionary[Vector3i, int] = {}
var falls := 0
var flashlight_share := 0.0
var favourite_floor := 0
var nights_learned := 0
## Line ids said this week, so the voice does not repeat itself (L4).
var lines_used: Array[StringName] = []


## Learns one night (M2, M3). A lost night teaches all but the way out.
func learn(log: RouteLog, escaped: bool) -> void:
	for room in room_heat:
		room_heat[room] *= DECAY
	var time_on_floor := [0.0, 0.0, 0.0]
	var lit := 0
	for sample: Array in log.samples:
		var pos: Vector3 = sample[2]
		var room := HouseLayout.room_at(pos)
		room_heat[room] = room_heat.get(room, 0.0) + RouteLog.EVERY * LAST_NIGHT
		time_on_floor[room.z] += RouteLog.EVERY
		if int(sample[3]) & Player.FLASH_FLAG:
			lit += 1
	if not log.samples.is_empty():
		var share := float(lit) / log.samples.size()
		flashlight_share = share if nights_learned == 0 else lerpf(flashlight_share, share, 0.5)
		favourite_floor = time_on_floor.find(time_on_floor.max())
	var hid := {}
	var climbed := {}
	for note: Dictionary in log.notes:
		var room := HouseLayout.room_at(note.at)
		match note.kind:
			&"hid": hid[int(note.detail)] = true
			&"climbed", &"vent": climbed[int(note.detail)] = true
			&"jumped", &"mantled": jump_spots[room] = jump_spots.get(room, 0) + 1
			&"key": key_rooms[room] = true
			&"fell": falls += 1
	for id: int in hid:
		hideouts_used[id] = hideouts_used.get(id, 0) + 1
	for id: int in climbed:
		links_used[id] = links_used.get(id, 0) + 1
	if escaped and not log.samples.is_empty():
		var end: float = log.samples[-1][1]
		for sample: Array in log.samples:
			if float(sample[1]) >= end - ESCAPE_WINDOW:
				var room := HouseLayout.room_at(sample[2])
				escape_rooms[room] = escape_rooms.get(room, 0) + 1
	nights_learned += 1
	_trim()


## The rooms you spend most time in, hottest first.
func places_to_check(count: int) -> Array[Vector3i]:
	var rooms: Array[Vector3i] = []
	rooms.assign(room_heat.keys())
	rooms.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return room_heat[a] > room_heat[b])
	return rooms.slice(0, count)


## Links and vents used on two or more nights: where it may lie in wait.
func favourite_links() -> Array[int]:
	var found: Array[int] = []
	for id in links_used:
		if links_used[id] >= 2:
			found.append(id)
	return found


## The Tall One has checked this hideout (HD4): the fingers stay for the week.
func mark_checked(id: int) -> void:
	if id >= 0:
		checked[id] = true


## Has it checked this hideout before?
func was_checked(id: int) -> bool:
	return checked.has(id)


func encode() -> Dictionary:
	return {
		"heat": room_heat.keys().map(func(r: Vector3i) -> Array: return [r.x, r.y, r.z, room_heat[r]]),
		"hideouts": hideouts_used.keys().map(func(id: int) -> Array: return [id, hideouts_used[id]]),
		"checked": checked.keys().map(func(id: int) -> int: return id),
		"links": links_used.keys().map(func(id: int) -> Array: return [id, links_used[id]]),
		"jumps": jump_spots.keys().map(func(r: Vector3i) -> Array: return [r.x, r.y, r.z, jump_spots[r]]),
		"keys": key_rooms.keys().map(func(r: Vector3i) -> Array: return [r.x, r.y, r.z]),
		"escapes": escape_rooms.keys().map(func(r: Vector3i) -> Array: return [r.x, r.y, r.z, escape_rooms[r]]),
		"falls": falls, "flashlight": flashlight_share, "floor": favourite_floor, "nights": nights_learned,
		"lines": lines_used.map(func(id: StringName) -> String: return String(id)),
	}


## Memory from saved data; anything odd gives a fresh memory, never an error (M4).
static func decode(data: Variant) -> HabitMemory:
	var fresh := HabitMemory.new()
	var memory := HabitMemory.new()
	if not data is Dictionary:
		return fresh
	var d: Dictionary = data
	for key: String in ["heat", "hideouts", "links", "jumps", "keys", "escapes"]:
		if not d.get(key) is Array or (d[key] as Array).size() > MAX_ENTRIES:
			return fresh
	if not (d.get("falls") is int and d.get("flashlight") is float and d.get("floor") is int and d.get("nights") is int):
		return fresh
	for entry: Variant in d.heat:
		if not _room_entry(entry, 4):
			return fresh
		memory.room_heat[Vector3i(entry[0], entry[1], entry[2])] = float(entry[3])
	for entry: Variant in d.jumps:
		if not _room_entry(entry, 4):
			return fresh
		memory.jump_spots[Vector3i(entry[0], entry[1], entry[2])] = int(entry[3])
	for entry: Variant in d.escapes:
		if not _room_entry(entry, 4):
			return fresh
		memory.escape_rooms[Vector3i(entry[0], entry[1], entry[2])] = int(entry[3])
	for entry: Variant in d.keys:
		if not _room_entry(entry, 3):
			return fresh
		memory.key_rooms[Vector3i(entry[0], entry[1], entry[2])] = true
	for pair: Variant in d.hideouts:
		if not (pair is Array and pair.size() == 2 and pair[0] is int and pair[1] is int):
			return fresh
		memory.hideouts_used[pair[0]] = pair[1]
	# A save without "checked" keeps no marks; a damaged list is forgotten,
	# not refused (M4). Hideout ids run up to (MAX^3)*4+3, so only int-ness
	# and non-negativity are checked, and the list is capped.
	var checked_list: Variant = d.get("checked", [])
	if checked_list is Array and (checked_list as Array).size() <= MAX_ENTRIES:
		for id: Variant in checked_list:
			if not (id is int and (id as int) >= 0):
				continue
			memory.checked[int(id)] = true
	for pair: Variant in d.links:
		if not (pair is Array and pair.size() == 2 and pair[0] is int and pair[1] is int):
			return fresh
		memory.links_used[pair[0]] = pair[1]
	var share: float = d.flashlight
	if not is_finite(share) or share < 0.0 or share > 1.0 or d.falls < 0 or d.nights < 0 or d.floor < 0 or d.floor >= HouseLayout.FLOORS:
		return fresh
	memory.falls = d.falls
	memory.flashlight_share = share
	memory.favourite_floor = d.floor
	memory.nights_learned = d.nights
	var lines: Variant = d.get("lines", [])
	if not lines is Array or (lines as Array).size() > MAX_ENTRIES:
		return fresh
	for id: Variant in lines:
		if not id is String:
			return fresh
		memory.lines_used.append(StringName(id))
	return memory


static func _room_entry(entry: Variant, length: int) -> bool:
	if not (entry is Array and entry.size() == length):
		return false
	for i in 3:
		if not entry[i] is int or entry[i] < 0 or entry[i] >= HouseLayout.MAX:
			return false
	if entry[2] >= HouseLayout.FLOORS:
		return false
	if length == 4 and not (entry[3] is int or entry[3] is float):
		return false
	return length == 3 or (is_finite(float(entry[3])) and float(entry[3]) >= 0.0)


## Keeps the saved memory small: drops the coldest rooms.
func _trim() -> void:
	if room_heat.size() <= MAX_ENTRIES:
		return
	for room in places_to_check(room_heat.size()).slice(MAX_ENTRIES):
		room_heat.erase(room)
