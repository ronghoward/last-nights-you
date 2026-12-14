extends GutTest
## The whole application, driven by real input events.

const FOLDER := "user://test_flow/"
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


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func test_bindings_accept_any_device() -> void:
	for action: StringName in Controls.KEYS:
		for event in InputMap.action_get_events(action):
			assert_eq(event.device, -1, "%s" % action)


func _tap(code: Key) -> void:
	_key(code, true)
	await wait_process_frames(2)
	_key(code, false)
	await wait_process_frames(2)


func _pad(button: JoyButton, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = down
	Input.parse_input_event(event)


## Start a week the way the game does now: Continue on the title when there
## is a saved week, New Week otherwise (T2, P3).
func _start_week() -> void:
	var go := main.find_child("title-continue-button", true, false) as Button
	if go == null:
		go = main.find_child("title-new-week-button", true, false) as Button
	go.pressed.emit()
	var frames := 0
	while main.night == null and frames < 240:
		await wait_physics_frames(1)
		frames += 1


func test_keyboard_from_title_to_walking() -> void:
	await _start_week()
	assert_not_null(main.night, "the title starts a week")
	var player := main.night.player
	var start := player.position
	_key(KEY_W, true)
	# A parsed keypress takes a few frames to register; measure from when it lands.
	var guard := 0
	while not Input.is_action_pressed(&"move_forward") and guard < 12:
		await wait_physics_frames(1)
		guard += 1
	# Short enough to stay in the space every room keeps clear: the house is random here.
	await wait_physics_frames(15)
	_key(KEY_W, false)
	var moved := player.position - start
	var look := -player.camera.global_basis.z
	assert_gt(moved.length(), 0.3)
	assert_gt(moved.normalized().dot(Vector3(look.x, 0, look.z).normalized()), 0.95, "W walks where you look")
	await _tap(KEY_C)
	assert_true(player.crouching)
	await _tap(KEY_F)
	assert_true(player.flashlight_on)
	await _tap(KEY_TAB)
	assert_true(main.night.hud.map.visible)


func test_escape_pauses_and_resumes() -> void:
	await _start_week()
	await _tap(KEY_ESCAPE)
	assert_true(get_tree().paused)
	await _tap(KEY_ESCAPE)
	assert_false(get_tree().paused)


func test_gamepad_changes_prompts() -> void:
	await _start_week()
	assert_eq(Controls.label(&"interact"), "E")
	_pad(JOY_BUTTON_A, true)
	await wait_process_frames(2)
	_pad(JOY_BUTTON_A, false)
	await wait_process_frames(2)
	assert_eq(Controls.label(&"interact"), "X")
	await _tap(KEY_SHIFT)
	assert_eq(Controls.label(&"interact"), "E")


func test_quit_to_title_then_continue() -> void:
	await _start_week()
	var seed_value := main.run.seed_value
	await _tap(KEY_ESCAPE)
	main.find_child("pause-quit-button", true, false).pressed.emit()
	await wait_physics_frames(3)
	assert_null(main.night)
	assert_false(get_tree().paused)
	assert_not_null(main.title, "back on the title")
	await _start_week()
	assert_eq(main.run.seed_value, seed_value)
	assert_not_null(main.night)


## Space leaps from the real scene, and the flight is an arc: gravity acts
## from the frame after take-off (the bug: upward velocity was pinned for
## every airborne frame, so jumping did nothing at all).
func test_space_jumps_and_comes_back_down() -> void:
	await _start_week()
	var player := main.night.player
	await wait_physics_frames(10)
	assert_true(player.is_on_floor(), "the player should rest on the floor")
	var y0 := player.position.y
	_key(KEY_SPACE, true)
	# Hold the key until the leap actually starts: a press and a release that
	# land in one flush cancel out, and the jump never fires.
	var guard := 0
	while player.is_on_floor() and guard < 12:
		await wait_physics_frames(1)
		guard += 1
	_key(KEY_SPACE, false)
	var peak := y0
	var frames := 0
	while not player.is_on_floor() and frames < 120:
		peak = maxf(peak, player.position.y)
		frames += 1
		await wait_physics_frames(1)
	assert_gt(peak - y0, 0.3, "Space should leave the ground")
	assert_lt(peak - y0, 0.7, "the jump should stay a child's leap")
	assert_gt(frames, 8, "the leap should be an arc, not a teleport")
	assert_almost_eq(player.position.y, y0, 0.02, "the player should land again")
