class_name SaveCodec
extends RefCounted
## Runs to and from plain data. Anything unexpected is refused, never guessed at.

## 2: the ball pit. Older routes would lead through its walls.
## 3: routes remember the floor height of every step.
## 4: three floors, and no past selves: routes are no longer kept. The Tall
##    One's memory rides along; a damaged memory is forgotten, not refused.
const VERSION := 4
const STATS: Array[String] = ["time", "caught", "insight", "deaths"]


static func encode_run(run: RunState) -> Dictionary:
	var habits := {}
	for id in run.habits:
		habits[String(id)] = run.habits[id]
	return {
		"version": VERSION, "seed": run.seed_value, "night": run.night, "lucidity": run.lucidity,
		"insight": run.insight, "gentle": run.gentle, "habits": habits,
		"hints": run.hints.keys().map(func(id: StringName) -> String: return String(id)),
		"bought": run.bought.map(func(id: StringName) -> String: return String(id)),
		"stats": run.stats.duplicate(),
		"memory": run.memory.encode(),
	}


static func decode_run(data: Variant) -> RunState:
	if not data is Dictionary or not _is_int(data.get("version"), VERSION, VERSION):
		return null
	var d: Dictionary = data
	if not (d.get("seed") is int and _is_int(d.get("night"), 1, 100000) and _is_int(d.get("lucidity"), 1, 100)
			and _is_int(d.get("insight"), 0, 1000000) and d.get("gentle") is bool and d.get("habits") is Dictionary
			and d.get("hints") is Array and d.get("bought") is Array and d.get("stats") is Dictionary):
		return null
	var run := RunState.new()
	run.seed_value = d.seed
	run.night = d.night
	run.lucidity = d.lucidity
	run.insight = d.insight
	run.gentle = d.gentle
	for id: Variant in d.habits:
		if not id is String or not Habits.CATALOGUE.has(StringName(id)) \
				or not _is_int(d.habits[id], 1, Habits.CATALOGUE[StringName(id)].max):
			return null
		run.habits[StringName(id)] = d.habits[id]
	for id: Variant in d.hints:
		if not id is String:
			return null
		run.hints[StringName(id)] = true
	for id: Variant in d.bought:
		if not id is String or not run.habits.has(StringName(id)):
			return null
		run.bought.append(StringName(id))
	for key in STATS:
		var value: Variant = d.stats.get(key)
		if not (value is int or value is float) or not is_finite(value) or value < 0:
			return null
		run.stats[key] = value
	run.memory = HabitMemory.decode(d.get("memory"))
	return run


static func _is_int(value: Variant, low: int, high: int) -> bool:
	return value is int and value >= low and value <= high
