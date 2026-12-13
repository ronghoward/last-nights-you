extends GutTest
## Habit memory (M1-M5) and lines (L1-L5).


func _log(rng: RandomNumberGenerator, size: float) -> RouteLog:
	var log := RouteLog.new()
	var t := 0.0
	for i in int(2 + size * 500):
		t += rng.randf_range(0.1, 0.8)
		log.sample(0, t, Gen.point(rng), rng.randi_range(0, 511))
		if rng.randf() < 0.05:
			var kinds: Array[StringName] = [&"hid", &"jumped", &"mantled", &"climbed", &"vent", &"key", &"fell"]
			log.note(0, t, kinds[rng.randi_range(0, kinds.size() - 1)], Gen.point(rng), rng.randi_range(0, 500))
	return log


func test_memory_survives_the_save() -> void:
	var gen := func(rng: RandomNumberGenerator, size: float) -> HabitMemory:
		var memory := HabitMemory.new()
		for night in rng.randi_range(0, 7):
			memory.learn(_log(rng, size), rng.randf() < 0.7)
		return memory
	Prop.check(self, "memory round trip", gen, func(memory: HabitMemory) -> String:
		var data := memory.encode()
		var back := HabitMemory.decode(bytes_to_var(var_to_bytes(data)))
		return "" if back.encode() == data else "changed", 40)


func test_damaged_memory_is_forgotten_not_fatal() -> void:
	for junk: Variant in [null, 3, "x", [], {}, {"heat": "no"}, {"heat": [[99, 0, 0, 1.0]], "hideouts": [], "links": [], "jumps": [], "keys": [], "escapes": [], "falls": 0, "flashlight": 0.0, "floor": 0, "nights": 1}]:
		var memory := HabitMemory.decode(junk)
		assert_not_null(memory)
		assert_eq(memory.nights_learned, 0)


func test_older_nights_fade() -> void:
	var memory := HabitMemory.new()
	var log := RouteLog.new()
	log.sample(0, 0.0, Vector3(4, 0, 4), 0)
	memory.learn(log, true)
	var first := memory.room_heat[Vector3i.ZERO]
	memory.learn(RouteLog.new(), true)
	assert_almost_eq(memory.room_heat[Vector3i.ZERO], first * HabitMemory.DECAY, 0.0001)


func test_lines_wait_their_turn_and_do_not_repeat_too_soon() -> void:
	var book := LineBook.new(4)
	var first := book.next_line(&"seen", {}, 0.0)
	assert_ne(first, "")
	assert_eq(book.next_line(&"seen", {}, 10.0), "", "too soon")
	var said := {first: true}
	var count := 0
	for line: Array in LineBook.LINES:
		if line[1] == &"seen" and not String(line[2]).contains("{"):
			count += 1
	for i in range(1, count):
		var text := book.next_line(&"seen", {}, 100.0 * i)
		assert_false(said.has(text), "repeated %s" % text)
		said[text] = true


func test_lines_fill_only_game_facts() -> void:
	for line: Array in LineBook.LINES:
		var text: String = line[2]
		var stripped := text.replace("{room}", "").replace("{floor}", "").replace("{count}", "")
		assert_false(stripped.contains("{"), "unknown slot in %s" % line[0])
	var book := LineBook.new(1)
	var text := book.next_line(&"memory", {"room": "rainbow", "floor": 2, "count": 3}, 0.0, true)
	assert_false(text.contains("{"))


func test_gentle_sleep_leaves_out_the_cruel_lines() -> void:
	var book := LineBook.new(2)
	book.gentle = true
	for i in 30:
		var text := book.next_line(&"hideout", {}, 1000.0 * i)
		for line: Array in LineBook.LINES:
			if line[3]:
				assert_ne(text, line[2])


func test_checked_hideouts_survive_the_save_and_stay_marked() -> void:
	var memory := HabitMemory.new()
	memory.mark_checked(7)
	memory.mark_checked(-1)
	assert_false(memory.was_checked(-1), "no hideout has id -1")
	assert_true(memory.was_checked(7))
	# As the store saves it: dictionary to bytes and back (M4).
	var back := HabitMemory.decode(bytes_to_var(var_to_bytes(memory.encode())))
	assert_true(back.was_checked(7), "the mark rides along the save (HD4)")
	assert_false(back.was_checked(8))


func test_a_damaged_checked_list_is_forgotten_not_fatal() -> void:
	for junk: Variant in [null, 3, "x", [{"a": 1}], [-1], ["7"], [{}] + [1.0]]:
		assert_not_null(HabitMemory.decode(junk), "never an error")
	# A memory whose "checked" list holds junk keeps the rest of itself.
	var good := {
		"heat": [], "hideouts": [], "checked": [7, "junk", -3, {}], "links": [], "jumps": [],
		"keys": [], "escapes": [], "falls": 0, "flashlight": 0.5, "floor": 1, "nights": 2,
	}
	var back := HabitMemory.decode(good)
	assert_true(back.was_checked(7), "the valid id survives")
	assert_false(back.was_checked(-3), "junk ids are skipped, not stored")
	assert_eq(back.nights_learned, 2, "the rest of the memory survives")
