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


# --- Co-op morning (unit 4, W4) ----------------------------------------------

## What the host sends the guest at morning: the insight gained, the offers and
## the habit levels, packed so the wire carries only ints (N7). The offers ride
## as catalogue indices (4 bits each); the habit levels as 2 bits each. The
## guest recomputes its offers from the folded habits - same seed, same night -
## so they come out the same as the host's.
func morning_fields(gained: int) -> Array:
	var ids := Habits.CATALOGUE.keys()
	var offers_packed := 0
	var offers := offers()
	for i in offers.size():
		if i >= 3:
			break
		offers_packed |= ids.find(offers[i]) << (4 * i)
	var habits_packed := 0
	for i in ids.size():
		habits_packed |= level(ids[i]) << (2 * i)
	return [maxi(0, gained), offers_packed, habits_packed]


## Fold the host's morning into this (display-only) run: the night is over, the
## insight is banked, the host's habit levels replace this run's, and the
## offers come out of the folded habits. The guest's own save is never touched
## (W1, D3) - this run is ephemeral.
func apply_morning(fields: Array) -> void:
	if fields.size() != 3:
		return
	insight += maxi(0, int(fields[0]))
	night += 1
	bought.clear()
	var ids := Habits.CATALOGUE.keys()
	var packed := int(fields[2])
	for i in ids.size():
		habits[ids[i]] = (packed >> (2 * i)) & 0x3
