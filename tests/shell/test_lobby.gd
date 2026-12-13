extends GutTest
## The lobby: boots first, has the stands and pads, runs the Solo pad's
## countdown, and shows the Tall One's messages (rules L1-L8, P1-P5, S2).

const FOLDER := "user://test_lobby/"
var main: Main
var saved_settings: Dictionary


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	Store.folder = FOLDER
	Store.clear_run()
	saved_settings = Store.settings
	Store.settings = Store.DEFAULTS.duplicate()
	main = preload("res://src/shell/main.tscn").instantiate()
	add_child(main)
	await wait_physics_frames(3)


func after_each() -> void:
	get_tree().paused = false
	main.free()
	Store.clear_run()
	Store.folder = "user://"
	Store.settings = saved_settings
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _tap(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	await wait_process_frames(2)
	event.pressed = false
	Input.parse_input_event(event)
	await wait_process_frames(2)


func test_boots_into_the_lobby_not_a_title() -> void:
	assert_not_null(main.lobby, "the game opens in the lobby")
	assert_null(main.screen, "no title screen")
	assert_null(main.night, "no night yet")
	assert_not_null(main.lobby.solo, "the Solo pad is there")
	assert_not_null(main.lobby.coop, "the Co-op pad is there")


func test_stands_exist() -> void:
	var stands := main.lobby.get_tree().get_nodes_in_group(&"lobby_stand")
	assert_eq(stands.size(), 2, "Settings and Quit stands")


func test_escape_opens_the_menu() -> void:
	await _tap(KEY_ESCAPE)
	assert_true(get_tree().paused, "Esc pauses in the lobby")
	await _tap(KEY_ESCAPE)
	assert_false(get_tree().paused)


func test_solo_pad_counts_down_and_triggers() -> void:
	# The pad's own countdown, on a fresh pad, away from the lobby's loop.
	var pad := Pad.new()
	add_child_autofree(pad)
	watch_signals(pad)
	pad.set_occupied(true)
	assert_true(pad.occupied())
	for i in 3:
		pad.tick(1.0)
	assert_signal_emitted(pad, "triggered", "three seconds on the pad triggers it")


func test_stepping_off_cancels() -> void:
	var pad := Pad.new()
	add_child_autofree(pad)
	watch_signals(pad)
	pad.set_occupied(true)
	pad.tick(1.0)
	pad.set_occupied(false)
	assert_signal_emitted(pad, "cancelled", "stepping off cancels")
	pad.tick(1.0)
	assert_false(pad.occupied())


func test_lobby_pad_starts_the_night() -> void:
	# The lobby wires the Solo pad to the night: stand on it, and the night begins.
	var pad := main.lobby.solo
	pad.set_occupied(true)
	for i in 3:
		pad.tick(1.0)
	await wait_physics_frames(3)
	assert_not_null(main.night, "the Solo pad starts a week")


func test_coop_pad_opens_the_panel() -> void:
	# C1: standing on the Co-op pad opens the CoopPanel; no night starts.
	main.lobby.coop.set_occupied(true)
	for i in 3:
		main.lobby.coop.tick(1.0)
	assert_null(main.night, "the pad does not start a night")
	assert_not_null(main._coop_panel, "the CoopPanel opened")
	assert_true(main._overlay is CoopPanel, "the panel is the open overlay")


func test_coop_pad_fires_once() -> void:
	# The pad triggers once per occupancy: more ticks while still standing on it
	# must not keep re-firing (the panel would reopen every frame).
	main.lobby.coop.set_occupied(true)
	for i in 6:
		main.lobby.coop.tick(1.0)
	assert_not_null(main._coop_panel, "the panel opened on the first countdown")
	for i in 6:
		main.lobby.coop.tick(1.0)
	assert_null(main.night, "re-firing starts nothing")


func test_coop_start_begins_the_night() -> void:
	# C6: the host's both-on-pad countdown asks Main for the night. The lobby's
	# coop_start signal is wired to start_night in _build_lobby, so emitting it
	# begins a night (solo here - no session - which is what proves the wiring).
	# In the real flow the host's run exists by now: WELCOME sets it when the
	# first guest is accepted (W1), and the guest cannot reach the pad before
	# that. The test supplies one so start_night has its week.
	main.run = RunState.begin(5, false)
	main.lobby.coop_start.emit()
	await wait_physics_frames(3)
	assert_not_null(main.night, "the countdown's end starts the night")


func test_old_save_shows_a_message_then_a_fresh_week() -> void:
	# Write an old-version save, then boot.
	var old := SaveCodec.encode_run(RunState.begin(11, false))
	old.version = SaveCodec.VERSION - 1
	Store._write("run.dat", old)
	main.free()
	main = preload("res://src/shell/main.tscn").instantiate()
	add_child(main)
	await wait_physics_frames(3)
	assert_eq(Store.run_state, &"old_version", "the old save is told apart")
	assert_true(main.lobby.old_version, "the lobby knows the save is old")
	assert_not_null(main.lobby.find_child("old-version-warning", true, false), "the warning is built into the room")
	# The pad starts a fresh week.
	main.lobby.solo.set_occupied(true)
	for i in 3:
		main.lobby.solo.tick(1.0)
	await wait_physics_frames(2)
	assert_not_null(main.night, "a fresh week begins")


func test_messages_show_on_the_board() -> void:
	main.lobby.messages = ["I'll be waiting inside.", "Ready when you are."]
	main.lobby._build_board()
	assert_eq(main.lobby._board.text, "I'll be waiting inside.\nReady when you are.")
	assert_eq(main.lobby._board_text().split("\n").size(), 2)


func test_confetti_scatters_when_you_walk_through() -> void:
	var bits := main.lobby._confetti_bits
	assert_gt(bits.size(), 100, "confetti on the floor")
	# Walk the player through the bits: a driver moves them, a bit sits on the path.
	main.lobby.player.driver = func(_p: Player, _d: float) -> Dictionary:
		return {"dir": Vector3(0, 0, -1), "run": false, "crouch": false}
	var bit: Dictionary = bits[0]
	var node: MeshInstance3D = bit.node
	node.position = main.lobby.player.position + Vector3(0, 0.02, -0.4)
	bit.vel = Vector3.ZERO
	await wait_physics_frames(10)
	assert_gt(node.position.y, 0.02, "a bit near a moving player gets pushed up")