class_name Habits
extends RefCounted
## Things you can learn about yourself, bought with Insight.

const FORGET := &"forget"
const HEAVY_SLEEPER := &"heavy_sleeper"
const OFFERS := 3

const CATALOGUE := {
	&"socks": {"name": "Soft Socks", "text": "The balls rattle less. Your noise carries 40% less far.", "cost": 6, "max": 1},
	&"breath": {"name": "Deep Breath", "text": "Run for 40% longer.", "cost": 5, "max": 2},
	&"cats_eyes": {"name": "Cat's Eyes", "text": "See better in the dark.", "cost": 4, "max": 1},
	&"quick_hands": {"name": "Quick Hands", "text": "Dig keys out 40% faster.", "cost": 5, "max": 2},
	&"key_sense": {"name": "Key Sense", "text": "Always feel where the nearest key is.", "cost": 6, "max": 1},
	&"deja_vu": {"name": "Déjà Vu", "text": "Your map shows past selves as they move.", "cost": 9, "max": 1},
	HEAVY_SLEEPER: {"name": "Heavy Sleeper", "text": "Gain 1 Lucidity.", "cost": 8, "max": 3},
	&"long_shadow": {"name": "Long Shadow", "text": "Shadow yourself from 50% farther and learn 50% faster.", "cost": 5, "max": 1},
	FORGET: {"name": "Forget", "text": "Erase your oldest past self for good.", "cost": 10, "max": 999},
}


static func available(id: StringName, owned: Dictionary, selves: int) -> bool:
	if id == FORGET and selves == 0:
		return false
	return CATALOGUE.has(id) and int(owned.get(id, 0)) < int(CATALOGUE[id].max)


static func offers(seed_value: int, night: int, owned: Dictionary, selves: int) -> Array[StringName]:
	var rng := HouseLayout.stream(seed_value, "offers/%d" % night)
	var options: Array[StringName] = []
	for id: StringName in CATALOGUE:
		if available(id, owned, selves):
			options.append(id)
	var picked: Array[StringName] = []
	while picked.size() < OFFERS and not options.is_empty():
		picked.append(options.pop_at(rng.randi_range(0, options.size() - 1)))
	return picked
