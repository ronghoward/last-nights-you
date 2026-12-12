class_name LineBook
extends RefCounted
## What the Tall One says (monster rules L1-L5, MW2). Slots are filled only
## from game facts: room themes, floors, counts, times. Never a name or a file.

const GAP := 45.0
const GENTLE_GAP := 90.0
const REUSE := 0.8

## [id, category, text, cruel]
const LINES := [
	["greet_1", &"greet", "I'm awake now.", false],
	["greet_2", &"greet", "There you are. I can hear you breathing on floor {floor}.", false],
	["greet_3", &"greet", "Another night. You keep coming back.", false],
	["greet_4", &"greet", "{count} keys. I know where you'll go.", false],
	["greet_5", &"greet", "I was waiting for you to fall asleep.", true],
	["greet_6", &"greet", "Don't turn the light on. I like the dark.", false],
	["heard_1", &"heard", "What was that?", false],
	["heard_2", &"heard", "I heard you.", false],
	["heard_3", &"heard", "Something moved upstairs.", false],
	["heard_4", &"heard", "Something moved downstairs.", false],
	["heard_5", &"heard", "The balls never lie still for me. They move for you.", false],
	["heard_6", &"heard", "Quiet now. Quieter.", true],
	["heard_7", &"heard", "In the walls? I can crawl too.", false],
	["seen_1", &"seen", "I see you.", false],
	["seen_2", &"seen", "Don't run. It's worse when you run.", true],
	["seen_3", &"seen", "Found you.", false],
	["seen_4", &"seen", "Look at me.", true],
	["seen_5", &"seen", "You're so small from up here.", true],
	["seen_6", &"seen", "Stay there.", false],
	["lost_1", &"lost", "Where did you go?", false],
	["lost_2", &"lost", "Hide, then. I'll count.", false],
	["lost_3", &"lost", "You can't stay hidden all night.", false],
	["lost_4", &"lost", "The door is on floor 3. I'll wait there.", true],
	["lost_5", &"lost", "Come out. Come out.", false],
	["memory_1", &"memory", "You like the {room} room. You always come back here.", false],
	["memory_2", &"memory", "You climbed this way last night.", false],
	["memory_3", &"memory", "You found a key here before.", false],
	["memory_4", &"memory", "You always go up to floor {floor}.", false],
	["memory_5", &"memory", "{count} nights. I'm learning you.", true],
	["memory_6", &"memory", "You jump here. Every time.", false],
	["hideout_1", &"hideout", "This one. You hid in this one before.", true],
	["hideout_2", &"hideout", "I can hear your heart in there.", true],
	["hideout_3", &"hideout", "Knock knock.", true],
	["hideout_4", &"hideout", "Is anyone inside?", false],
	["flashlight_1", &"flashlight", "Your light shows me the way.", false],
	["flashlight_2", &"flashlight", "Turn it off. Please.", false],
	["flashlight_3", &"flashlight", "You always keep the light on.", false],
	["flashlight_4", &"flashlight", "It's dying. Your little light.", true],
	["fall_1", &"fall", "There is nothing under floor 1.", false],
	["fall_2", &"fall", "You fell. I watched.", true],
	["fall_3", &"fall", "{count} times you've fallen. Careful.", false],
	["fall_4", &"fall", "The pit keeps everything.", false],
	["meta_pause", &"meta", "Where did you go just now? Everything stopped.", false],
	["meta_focus", &"meta", "You looked away from the game. I was still here.", false],
	["meta_time_20", &"meta", "Twenty minutes. Shouldn't you be asleep?", false],
	["meta_time_45", &"meta", "Forty-five minutes. Your eyes must hurt.", true],
	["meta_quit", &"meta", "You left in the middle of the night last time. That was rude.", true],
	["meta_settings", &"meta", "You changed something. I felt it.", false],
	["meta_gentle", &"meta", "Gentle Sleep? I'll be gentle.", false],
	["meta_game", &"meta", "This is only a game. Isn't it?", true],
	["lobby_1", &"lobby", "I'll be waiting inside.", false],
	["lobby_2", &"lobby", "{count} nights left this week.", false],
	["lobby_3", &"lobby", "Bring a friend. I'm hungry for two.", true],
	["lobby_4", &"lobby", "You stopped playing last time while I was close.", false],
	["lobby_5", &"lobby", "Ready when you are.", false],
	["lobby_6", &"lobby", "The confetti is for you. Enjoy it.", false],
	["seen_7", &"seen", "Tall enough to see over everything.", false],
	["lost_6", &"lost", "I'll find you on floor {floor}.", false],
	["heard_8", &"heard", "Footsteps in the {room} room.", false],
	["memory_7", &"memory", "The {room} room again. Predictable.", false],
]

var gentle := false
## Ids used this week, so lines are not repeated too soon (L4).
var used: Array[StringName] = []
var _last := -INF
var _rng := RandomNumberGenerator.new()


func _init(seed_value := 0) -> void:
	_rng.seed = seed_value


## A line for this moment, or "" if it is too soon or nothing fits.
## `facts` fills slots: room, floor, count. `needs` must all be present to use a slotted line.
func next_line(category: StringName, facts: Dictionary, now: float, force := false) -> String:
	if not force and now - _last < (GENTLE_GAP if gentle else GAP):
		return ""
	var pool: Array = []
	var total := 0
	var fresh := 0
	for line: Array in LINES:
		if line[1] != category or (gentle and line[3]):
			continue
		total += 1
		if not _fits(line[2], facts):
			continue
		pool.append(line)
		if not StringName(line[0]) in used:
			fresh += 1
	if pool.is_empty():
		return ""
	var choices := pool.filter(func(line: Array) -> bool: return not StringName(line[0]) in used)
	if choices.is_empty() or _used_share(category, total) >= REUSE and fresh == 0:
		# Most of the category has been heard: start it over.
		for line: Array in pool:
			used.erase(StringName(line[0]))
		choices = pool
	var line: Array = choices[_rng.randi_range(0, choices.size() - 1)]
	used.append(StringName(line[0]))
	_last = now
	return fill(line[2], facts)


## Whether a category still has a line it can say.
static func fill(text: String, facts: Dictionary) -> String:
	var out := text
	for key: String in facts:
		out = out.replace("{%s}" % key, str(facts[key]))
	return out


static func _fits(text: String, facts: Dictionary) -> bool:
	for key: String in ["room", "floor", "count"]:
		if text.contains("{%s}" % key) and not facts.has(key):
			return false
	return true


func _used_share(category: StringName, total: int) -> float:
	var count := 0
	for line: Array in LINES:
		if line[1] == category and StringName(line[0]) in used:
			count += 1
	return float(count) / maxf(total, 1.0)
