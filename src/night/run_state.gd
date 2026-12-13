class_name RunState
extends RefCounted
## Everything that carries over from one night to the next.

const WEEK := 7
const LUCIDITY := 4
const GENTLE_LUCIDITY := 6

var seed_value := 0
var night := 1
var lucidity := LUCIDITY
var insight := 0
var gentle := false
var habits: Dictionary[StringName, int] = {}
var hints: Dictionary[StringName, bool] = {}
## Habits already bought this morning, so they leave the table.
var bought: Array[StringName] = []
var stats := {"time": 0.0, "caught": 0, "insight": 0, "deaths": 0}
## What the Tall One has learned of you this week.
var memory := HabitMemory.new()


static func begin(new_seed: int, is_gentle: bool) -> RunState:
	var run := RunState.new()
	run.seed_value = new_seed
	run.gentle = is_gentle
	run.lucidity = GENTLE_LUCIDITY if is_gentle else LUCIDITY
	return run


func level(id: StringName) -> int:
	return habits.get(id, 0)


func is_insomnia() -> bool:
	return night > WEEK


func nights_survived() -> int:
	return night - 1


## Returns the Insight gained.
func complete_night(night_stats: NightStats) -> int:
	var gained := night_stats.insight()
	insight += gained
	# Fold the night into the week's stats.
	night_stats.time = maxi(0.0, night_stats.time)
	night_stats.deaths = maxi(0, night_stats.deaths)
	stats.time += night_stats.time
	stats.caught += night_stats.catches
	stats.deaths += night_stats.deaths
	stats.insight += gained
	night += 1
	bought.clear()
	return gained


## Returns false when the run is over.
func lose_lucidity(time: float) -> bool:
	lucidity = maxi(0, lucidity - 1)
	stats.caught += 1
	stats.time += time
	return lucidity > 0


func offers() -> Array[StringName]:
	# Stock is fixed at dawn: work it out as if nothing had been bought yet.
	var before := habits.duplicate()
	for id in bought:
		before[id] = before.get(id, 0) - 1
	return Habits.offers(seed_value, night, before)


func can_buy(id: StringName) -> bool:
	return id in offers() and id not in bought and Habits.available(id, habits) \
		and insight >= int(Habits.CATALOGUE[id].cost)


func buy(id: StringName) -> bool:
	if not can_buy(id):
		return false
	insight -= int(Habits.CATALOGUE[id].cost)
	habits[id] = level(id) + 1
	bought.append(id)
	if id == Habits.HEAVY_SLEEPER:
		lucidity += 1
	return true
