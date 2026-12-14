extends GutTest
## The title screen (CR7, T1-T7): a 3D backdrop behind a 2D menu, Continue /
## New Week / Co-op / Settings / Quit, the Tall One's lines, and the co-op room
## where both players press Ready (C5'-C7').

const FOLDER := "user://test_title/"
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


func _button(id: String) -> Button:
	return main.find_child(id, true, false) as Button


func _reboot() -> void:
	main.free()
	main = preload("res://src/shell/main.tscn").instantiate()
	add_child(main)
	await wait_physics_frames(3)


func test_boots_into_the_title() -> void:
	assert_not_null(main.title, "the game opens on the title")
	assert_null(main.night, "no night yet")
	assert_not_null(main.title.backdrop, "a 3D scene behind the menu (T1)")
	assert_true(main.title.menu.visible, "the 2D menu shows")
	assert_eq(Input.mouse_mode, Input.MOUSE_MODE_VISIBLE, "the mouse is free on the menu")


func test_title_is_frame_capped_and_nights_follow_the_setting() -> void:
	assert_eq(Engine.max_fps, Main.TITLE_FPS, "the menu draws at a low cap")
	assert_true(main.title.backdrop.light, "the backdrop skips the costly effects")
	Store.settings.max_fps = 120
	_button("title-new-week-button").pressed.emit()
	await wait_physics_frames(3)
	assert_eq(Engine.max_fps, 120, "a night uses the Frame rate limit")
	Engine.max_fps = 0


func test_fresh_menu_has_no_continue() -> void:
	assert_null(_button("title-continue-button"), "nothing to continue yet")
	for id in ["title-new-week-button", "title-coop-button", "title-settings-button", "title-quit-button"]:
		assert_not_null(_button(id), id)


func test_new_week_starts_the_night() -> void:
	_button("title-new-week-button").pressed.emit()
	await wait_physics_frames(3)
	assert_not_null(main.night, "New Week starts a night")
	assert_null(main.title, "the title is gone")


func test_continue_resumes_the_saved_week() -> void:
	Store.save_run(RunState.begin(23, false))
	await _reboot()
	var go := _button("title-continue-button")
	assert_not_null(go, "Continue shows with a saved week")
	go.pressed.emit()
	await wait_physics_frames(3)
	assert_not_null(main.night)
	assert_eq(main.run.seed_value, 23, "the saved week goes on")


func test_new_week_over_a_saved_week_asks_first() -> void:
	Store.save_run(RunState.begin(23, false))
	await _reboot()
	_button("title-new-week-button").pressed.emit()
	await wait_process_frames(2)
	assert_null(main.night, "nothing starts before the answer")
	assert_false(main.title.menu.visible, "the confirm sits over a hidden menu")
	_button("confirm-cancel-button").pressed.emit()
	await wait_process_frames(2)
	assert_true(main.title.menu.visible, "Go back returns to the menu")
	_button("title-new-week-button").pressed.emit()
	await wait_process_frames(2)
	_button("confirm-accept-button").pressed.emit()
	await wait_physics_frames(3)
	assert_not_null(main.night, "the new week starts")
	assert_ne(main.run.seed_value, 23, "a different week")


func test_settings_opens_over_the_menu_and_closes() -> void:
	_button("title-settings-button").pressed.emit()
	await wait_process_frames(2)
	assert_not_null(_button("settings-done-button"))
	assert_false(main.title.menu.visible)
	_button("settings-done-button").pressed.emit()
	await wait_process_frames(2)
	assert_true(main.title.menu.visible)


func test_escape_does_not_pause_the_title() -> void:
	var event := InputEventAction.new()
	event.action = &"pause"
	event.pressed = true
	Input.parse_input_event(event)
	await wait_process_frames(3)
	assert_false(get_tree().paused, "nothing to pause on the title")


func test_coop_opens_the_panel() -> void:
	_button("title-coop-button").pressed.emit()
	assert_null(main.night)
	assert_true(main._overlay is CoopPanel, "the Host/Join panel opens (C1')")
	main._on_coop_cancelled()
	assert_null(main.session, "cancel ends the pending session")
	assert_true(main.title.menu.visible)


func test_old_save_warns_then_new_week() -> void:
	var old := SaveCodec.encode_run(RunState.begin(11, false))
	old.version = SaveCodec.VERSION - 1
	Store._write("run.dat", old)
	await _reboot()
	assert_eq(Store.run_state, &"old_version", "the old save is told apart")
	assert_not_null(main.title.find_child("old-version-warning", true, false), "the warning shows (T4)")
	assert_null(_button("title-continue-button"), "an old week cannot be continued")
	_button("title-new-week-button").pressed.emit()
	await wait_physics_frames(2)
	assert_not_null(main.night, "a fresh week begins")


func test_tall_one_lines_show() -> void:
	var screen := TitleScreen.new()
	screen.messages = ["I'll be waiting inside.", "Ready when you are."]
	add_child_autofree(screen)
	await wait_process_frames(1)
	var lines := screen.get_tree().get_nodes_in_group(&"tall_one_line").filter(func(n: Node) -> bool: return screen.is_ancestor_of(n))
	assert_eq(lines.size(), 2, "two lines from the Tall One (T5)")


# --- Co-op room (pure: a fake session that records what is sent) -------------

class FakeSession extends NetSession:
	var sent: Array = []
	func send(kind: int, fields: Array, _to_peer := 0) -> bool:
		sent.append([kind, fields])
		return true


func _room(as_host: bool) -> Array:
	var fake := FakeSession.new()
	fake.state = NetSession.State.CONNECTED
	add_child_autofree(fake)
	fake.set_process(false)  # no pings or drop timer
	var screen := TitleScreen.new()
	add_child_autofree(screen)
	await wait_process_frames(1)
	screen.set_process(false)  # the test drives the clock
	screen.enter_coop(fake, as_host)
	return [screen, fake]


func test_guest_ready_tells_the_host() -> void:
	var made := await _room(false)
	var screen: TitleScreen = made[0]
	var fake: FakeSession = made[1]
	assert_not_null(screen.find_child("coop-ready-button", true, false), "the co-op room has Ready (C5')")
	screen.toggle_ready()
	assert_eq(fake.sent.back(), [Protocol.Kind.PAD, [true]], "the guest's Ready goes as PAD (C7')")
	screen.apply_lobby_state([1, 2.0, ""])
	assert_true(screen.friend_ready, "the host is ready")
	assert_true(screen.counting, "the guest sees the countdown")


func test_host_counts_down_only_when_both_ready() -> void:
	var made := await _room(true)
	var screen: TitleScreen = made[0]
	watch_signals(screen)
	screen.toggle_ready()
	for i in 5:
		screen.coop_tick(1.0)
	assert_signal_not_emitted(screen, "coop_start", "the friend is not ready")
	screen._on_net_message(Protocol.Kind.PAD, [true])
	assert_true(screen.friend_ready)
	screen.coop_tick(1.0)
	assert_true(screen.counting, "both ready: the countdown runs (C6')")
	# The friend backs out mid-countdown: it stops.
	screen._on_net_message(Protocol.Kind.PAD, [false])
	screen.coop_tick(1.0)
	assert_false(screen.counting, "un-readying cancels")
	screen._on_net_message(Protocol.Kind.PAD, [true])
	for i in 4:
		screen.coop_tick(1.0)
	assert_signal_emitted(screen, "coop_start", "three seconds both ready starts the night")


func test_coop_start_begins_the_night() -> void:
	# C6': the title's coop_start is wired to start_night (solo here - no
	# session - which proves the wiring).
	main.run = RunState.begin(5, false)
	main.title.coop_start.emit()
	await wait_physics_frames(3)
	assert_not_null(main.night, "the countdown's end starts the night")
