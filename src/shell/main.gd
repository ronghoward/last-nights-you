class_name Main
extends Node
## Moves between the title, nights and mornings. Owns the run.

const CAUGHT_PAUSE := 2.6
## The menu needs no more than this; nights use the Frame rate limit setting.
const TITLE_FPS := 30
## In the background the game barely needs to draw at all.
const BACKGROUND_FPS := 10
## The title backdrop is blurred: draw its 3D at this share of the night's scale.
const TITLE_SCALE := 0.5
## Auto resolution range for Detailed graphics, in lines of 3D (CR7 follow-up).
const AUTO_LOW_LINES := 900.0
const AUTO_HIGH_LINES := 2160.0
const AUTO_STEP_LINES := 90.0

var run: RunState
var night: Night
var title: TitleScreen
var screen: Control
## The Screamer's chase after night 3 (CR17), while it runs.
var chase: Chase
## Notices about the game itself, for the Tall One's lines (whole session).
var meta := MetaWatcher.new()
## Co-op (unit 4): the live session, from the CoopPanel until it ends. Null in
## the solo flow (G1).
var session: NetSession
var _coop_panel: CoopPanel
## The guest's spawn point, from NIGHT_START (C6).
var _coop_guest_spawn := Vector3.INF
## The guest's own night numbers, stashed until the host's MORNING arrives (W4).
var _guest_stats: NightStats

var _governor := ResolutionGovernor.new()
## False while another app has focus: the game drops to BACKGROUND_FPS.
var _focused := true
var _ui := CanvasLayer.new()
var _overlay: Control
var _curtain := ColorRect.new()
## Frame-time readout, off unless DREAMHOUSE_FPS=1: the game's own numbers,
## because a headless run cannot see the GPU.
var _fps_on := false
var _fps_frames := 0
var _fps_time := 0.0
var _fps_worst := 0.0


func _ready() -> void:
	_fps_on = OS.get_environment("DREAMHOUSE_FPS") == "1"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ui.layer = 10
	add_child(_ui)
	var top := CanvasLayer.new()
	top.layer = 20
	add_child(top)
	_curtain.color = Color(0.01, 0.015, 0.05)
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_curtain)
	_apply_settings()
	add_child(meta)
	get_window().size_changed.connect(_scale_rendering)
	show_title()


func _process(delta: float) -> void:
	_govern_resolution(delta)
	if not _fps_on:
		return
	_fps_frames += 1
	_fps_time += delta
	_fps_worst = maxf(_fps_worst, delta)
	if _fps_time >= 2.0:
		var view := get_viewport()
		print("FPS: %.1f fps, median frame %.2f ms, worst %.2f ms, window %s, 3D scale %.2f, GPU load %.2f" % [_fps_frames / _fps_time, 1000.0 * _fps_time / _fps_frames, 1000.0 * _fps_worst, DisplayServer.window_get_size(), view.scaling_3d_scale, _governor.load])
		_fps_frames = 0
		_fps_time = 0.0
		_fps_worst = 0.0


func show_title() -> void:
	_clear_night()
	run = null
	_build_title()
	Sound.set_mood(&"title")


func _build_title() -> void:
	if title:
		title.queue_free()
		title = null
	title = TitleScreen.new()
	# Classify the save and gather the Tall One's lines before the title builds
	# itself: _ready runs inside add_child, and the menu reads these (T2-T5).
	title.can_continue = Store.load_run() != null
	title.old_version = Store.run_state == &"old_version"
	title.messages = title_messages()
	add_child(title)
	_scale_rendering()
	title.continue_pressed.connect(_on_continue)
	title.new_week_pressed.connect(_on_new_week)
	title.coop_pressed.connect(_on_coop)
	title.settings_pressed.connect(open_settings)
	title.quit_pressed.connect(_quit)
	title.leave_coop_pressed.connect(_leave_coop)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# C6': the host's both-ready countdown asks for the night (start_night sends
	# NIGHT_START and builds the night in HOST mode).
	title.coop_start.connect(start_night)
	_lift_curtain()


## Up to 3 lines from the Tall One for the title screen (MW4, T5).
func title_messages() -> Array[String]:
	var lines: Array[String] = []
	for id: StringName in meta.pending:
		for line: Array in LineBook.LINES:
			if StringName(line[0]) == id and lines.size() < 3:
				lines.append(String(line[2]))
				break
	if lines.size() < 3 and run == null and Store.run_state != &"old_version":
		var saved := Store.load_run()
		if saved != null and saved.memory.nights_learned > 0:
			lines.append("I remember %d nights of you." % saved.memory.nights_learned)
	return lines


## Continue: the saved week goes on (P3). Without one, a new week begins.
func _on_continue() -> void:
	if session != null:
		return
	var saved := Store.load_run()
	if saved != null:
		run = saved
		start_night()
	else:
		new_week()


## New Week (T3): a saved week is lost, so ask first.
func _on_new_week() -> void:
	if session != null:
		return
	if Store.load_run() == null:
		new_week()
		return
	_open_overlay(Screens.confirm("Start a new week?\nYour current week will be lost.", "Start a new week",
			func() -> void: new_week(), _close_overlay))


func new_week(seed_value := -1) -> void:
	_close_overlay()
	run = RunState.begin(seed_value if seed_value >= 0 else randi(), Store.settings.gentle)
	Store.save_run(run)
	start_night()


## C1': the Co-op button opens the CoopPanel. A session already open means it
## backs out (panel open) or ends the session (co-op room).
func _on_coop() -> void:
	if session != null:
		if _coop_panel != null:
			_on_coop_cancelled()
		elif title != null and title.is_in_coop():
			_leave_coop()
		return
	session = NetSession.new()
	add_child(session)
	session.message.connect(_on_net_message)
	session.joined.connect(_on_coop_connected)
	session.left.connect(_on_session_left)
	# W1: the host's week is loaded and saved; WELCOME carries it to the guest.
	session.welcome_fields = func() -> Array: return _welcome_fields()
	var panel := CoopPanel.new()
	panel.session = session
	panel.connected.connect(_on_coop_connected)
	panel.cancelled.connect(_on_coop_cancelled)
	panel.failed.connect(_on_session_failed)
	_coop_panel = panel
	_open_overlay(panel)


## WELCOME's six fields (H5): the host's week, as the guest needs it. The week
## is loaded when the first guest is accepted, or begun fresh and saved (W1).
func _welcome_fields() -> Array:
	if run == null:
		var saved := Store.load_run()
		if saved != null:
			run = saved
		else:
			run = RunState.begin(randi(), Store.settings.gentle)
			Store.save_run(run)
	var levels := 0
	for value: Variant in run.habits.values():
		levels += int(value)
	return [run.seed_value, run.night, run.lucidity, run.insight, levels, 0]


## The guest's ephemeral week from the host's WELCOME (W1): seed, night,
## lucidity and insight. The guest's own save is never touched (D3).
func _guest_run(welcome: Array) -> RunState:
	var guest_run := RunState.new()
	if welcome.size() >= 4:
		guest_run.seed_value = int(welcome[0])
		guest_run.night = int(welcome[1])
		guest_run.lucidity = int(welcome[2])
		guest_run.insight = int(welcome[3])
	return guest_run


## Connected to both `session.joined(peer_id)` and the panel's 0-arg
## `connected`; the default keeps either call shape legal, and the is_in_coop
## guard takes it once.
func _on_coop_connected(_peer_id := -1) -> void:
	if session == null or title == null or title.is_in_coop():
		return  # the panel and the session signal both fire; take it once
	_close_overlay()
	_coop_panel = null
	if session.role == NetSession.Role.HOST:
		title.enter_coop(session, true)
	else:
		run = _guest_run(session.welcome_data)
		title.enter_coop(session, false)


## C2: the player backed out of the panel - nothing was connected, or the
## connection is shut down and both fall back to their own title.
func _on_coop_cancelled() -> void:
	_close_overlay()
	_coop_panel = null
	_end_coop_session()


## End the co-op session from the co-op room (C5'): both sides get the goodbye
## and fall back to their own solo menu.
func _leave_coop() -> void:
	if session:
		session.close()  # BYE (D4)
	_end_coop_session()
	if title != null:
		title.exit_coop()
		title.say("Co-op closed")


func _end_coop_session() -> void:
	if session == null:
		return
	session.close()
	session.queue_free()
	session = null
	_coop_panel = null
	_coop_guest_spawn = Vector3.INF
	_guest_stats = null


## The other side is gone (BYE, a drop, or a PING timeout) (D1-D3, S49).
func _on_session_left(_peer_id: int) -> void:
	if session == null:
		return
	if night != null and session.role == NetSession.Role.HOST:
		# D1: the host continues solo; the night goes on as it always did.
		night.partner_left()
		night.hud.hint("Your friend left. The night goes on.", 5.0)
		_end_coop_session()
	elif night != null:
		# D2/D3: the guest's in-progress night ends; the guest's own save is
		# untouched (it was never the host's week).
		_end_coop_session()
		_clear_night()
		show_title()
		_show(Screens.message("Connection lost", "Your friend left. You are back in your own title."))
		await get_tree().create_timer(4.0).timeout
		_clear_screen()
	else:
		_end_coop_session()
		if title != null:
			if title.is_in_coop():
				title.exit_coop()
			title.say("Your friend left")


## The connection could not be made, or the friend refused (H3, H4, H6): the
## player is told why and is back in their own title.
func _on_session_failed(reason: String) -> void:
	if session == null:
		return
	_end_coop_session()
	_close_overlay()
	_coop_panel = null
	show_title()
	_show(Screens.message("Co-op", reason))
	await get_tree().create_timer(4.0).timeout
	_clear_screen()


## Network messages Main owns: the night start (C6), the morning (W4) and the
## goodbye (D4). The title owns PAD (ready) and LOBBY_STATE; the night owns
## PLAYER_STATE, MONSTER_STATE, ACTION, NOISE and EVENT.
func _on_net_message(kind: int, fields: Array) -> void:
	if session == null:
		return
	match kind:
		Protocol.Kind.BYE:
			_on_session_left(-1)
		Protocol.Kind.NIGHT_START:
			_on_night_start(fields)
		Protocol.Kind.MORNING:
			_on_morning(fields)


## C6: the night begins on both machines from the host's seed and spawn points.
## Only the guest receives this - the host sends it and builds its own night.
func _on_night_start(fields: Array) -> void:
	if session.role != NetSession.Role.GUEST or fields.size() < 6:
		return
	run.seed_value = int(fields[0])
	run.night = int(fields[1])
	run.gentle = bool(fields[5])
	_coop_guest_spawn = fields[4] as Vector3
	_start_coop_night(Night.Mode.GUEST)


## W4: the host's morning - insight gained, offers and habit levels - folds into
## the guest's ephemeral week, and the guest's morning screen shows it (W2, W3).
func _on_morning(fields: Array) -> void:
	if session.role != NetSession.Role.GUEST or run == null:
		return
	run.apply_morning(fields)
	if _guest_stats != null:
		run.stats.time += _guest_stats.time
		run.stats.caught += _guest_stats.catches
		run.stats.deaths += _guest_stats.deaths
		_guest_stats = null
	var gained := maxi(0, int(fields[0]))
	await _drop_curtain(Color(1.0, 0.95, 0.84) if not Store.settings.reduce_flashing else Color(0.01, 0.015, 0.05), 0.9)
	_clear_night()
	Sound.set_mood(&"title")
	if run.nights_survived() == RunState.WEEK:
		_show(Screens.ending(true, run, "", {"insomnia": _guest_week_done, "title": _guest_week_done}))
	else:
		_show(Screens.morning(run, gained, func(_id: StringName) -> void: pass, func() -> void: pass, true))


## The guest's week is the host's (S48): after the week ends, the guest goes
## back to their own title - no new week of their own.
func _guest_week_done() -> void:
	_end_coop_session()
	show_title()


func _is_coop_guest() -> bool:
	return session != null and session.role == NetSession.Role.GUEST


func _is_coop_host() -> bool:
	return session != null and session.role == NetSession.Role.HOST and session.state == NetSession.State.CONNECTED


func _quit() -> void:
	get_tree().quit()


func start_night() -> void:
	if _is_coop_host():
		# C6: the host confirms the night and sends NIGHT_START to the guest;
		# both machines build the same world from the host's seed.
		var spawns := Night.coop_spawns(run.seed_value, run.night)
		session.send(Protocol.Kind.NIGHT_START, [run.seed_value, run.night, 1, spawns[0], spawns[1], run.gentle])
		_start_coop_night(Night.Mode.HOST)
		return
	_clear_night()
	_clear_screen()
	_clear_title()
	night = Night.new()
	night.process_mode = Node.PROCESS_MODE_PAUSABLE
	night.add_to_group(&"sound_space")
	night.setup(run)
	night.meta = meta
	night.escaped.connect(_on_escaped)
	night.caught.connect(_on_caught)
	add_child(night)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_lift_curtain()


## Build the night for a co-op session: the host runs it as HOST, the guest as
## GUEST from the host's seed and spawn point. Main has set the session (and the
## guest's spawn) before add_child, as Night's co-op wiring expects.
func _start_coop_night(new_mode: Night.Mode) -> void:
	_clear_screen()
	_clear_night()
	_clear_title()
	night = Night.new()
	night.process_mode = Node.PROCESS_MODE_PAUSABLE
	night.add_to_group(&"sound_space")
	night.setup(run, new_mode)
	night.meta = meta
	night.session = session
	if new_mode == Night.Mode.GUEST:
		night.coop_spawn = _coop_guest_spawn
	night.escaped.connect(_on_escaped)
	night.caught.connect(_on_caught)
	add_child(night)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_lift_curtain()


## The Screamer's chase (CR17): solo only, straight after night 3. Its end is
## the morning, as the night's would have been.
func start_chase(gained := 0) -> void:
	_clear_night()
	_clear_screen()
	chase = Chase.new()
	chase.process_mode = Node.PROCESS_MODE_PAUSABLE
	chase.gentle = run.gentle
	chase.calm = Store.settings.reduce_flashing
	chase.finished.connect(func() -> void:
		await _drop_curtain(Color(0.0, 0.0, 0.0), 1.2)
		show_morning(gained))
	add_child(chase)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_lift_curtain()


func show_morning(gained := 0) -> void:
	_clear_night()
	Sound.set_mood(&"title")
	_show(Screens.morning(run, gained, _on_buy.bind(gained), start_night))


func open_settings() -> void:
	_open_overlay(Screens.settings(_apply_settings, func() -> void:
		Store.save_settings()
		if night:
			pause()
		else:
			_close_overlay()))


func pause() -> void:
	if (night != null and not night.over) or chase != null:
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_open_overlay(Screens.pause({"resume": unpause, "settings": open_settings, "quit": func() -> void:
			Store.save_run(run)
			if session != null:
				# Leaving a co-op night ends the session for both (D1-D3).
				_end_coop_session()
			_close_overlay()
			show_title()}))


func unpause() -> void:
	_close_overlay()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if night != null or chase != null else Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause") or (event.is_action_pressed(&"ui_cancel") and _overlay != null):
		get_viewport().set_input_as_handled()
		if _overlay == null:
			pause()
		elif _overlay is CoopPanel:
			# ESC backs out of the Co-op panel without connecting (C2).
			_on_coop_cancelled()
		else:
			Store.save_settings()
			unpause()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = false
		Engine.max_fps = BACKGROUND_FPS
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true
		_cap_frame_rate()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and night != null and _overlay == null and not night.player.driver.is_valid():
		pause()


func _on_buy(id: StringName, gained: int) -> void:
	if run.buy(id):
		Sound.play(&"chime", -8.0)
		Store.save_run(run)
		_show(Screens.morning(run, gained, _on_buy.bind(gained), start_night))


func _on_escaped(stats: NightStats) -> void:
	if _is_coop_guest():
		# W4: the guest's morning comes from the host's MORNING message; the
		# guest's own save is never touched (W1, D3).
		_guest_stats = stats
		return
	var gained := run.complete_night(stats)
	var won := run.nights_survived() == RunState.WEEK
	if _is_coop_host():
		session.send(Protocol.Kind.MORNING, run.morning_fields(gained))
	Store.save_run(run)
	Store.note_progress(run.nights_survived(), won)
	await _drop_curtain(Color(1.0, 0.95, 0.84) if not Store.settings.reduce_flashing else Color(0.01, 0.015, 0.05), 0.9)
	if Chase.follows(run.nights_survived(), session != null):
		start_chase(gained)
		return
	if won:
		_clear_night()
		Sound.set_mood(&"title")
		_show(Screens.ending(true, run, "", {"insomnia": show_morning.bind(gained), "title": func() -> void:
			Store.clear_run()
			_end_coop_session()
			show_title()}))
	else:
		show_morning(gained)


func _on_caught(who: String, stats: NightStats) -> void:
	if _is_coop_guest():
		# S48: the week is the host's. The guest's save is untouched (W1, D3);
		# the guest waits for the host's next NIGHT_START instead of restarting
		# the night locally.
		_guest_stats = stats
		await get_tree().create_timer(0.7).timeout
		await _drop_curtain(Color(0.01, 0.015, 0.05), 0.5)
		_show(Screens.message("The night is lost", "%s caught you both.\nYour friend will start the next night." % who))
		return
	var alive := run.lose_lucidity(stats.time)
	if alive:
		Store.save_run(run)
	else:
		Store.clear_run()
	await get_tree().create_timer(0.7).timeout
	await _drop_curtain(Color(0.01, 0.015, 0.05), 0.5)
	if alive:
		_show(Screens.message("%s caught you" % who, "Lucidity left: %d\nThe night begins again." % run.lucidity))
		await get_tree().create_timer(CAUGHT_PAUSE).timeout
		start_night()
	else:
		_clear_night()
		Sound.set_mood(&"title")
		_show(Screens.ending(false, run, who, {"start": new_week, "title": func() -> void:
			_end_coop_session()
			show_title()}))


func _apply_settings() -> void:
	Sound.set_volume(Store.settings.volume)
	var mode := DisplayServer.window_get_mode()
	var full := mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if full != Store.settings.fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if Store.settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	_scale_rendering()
	if night:
		night.apply_settings()


## Text stays sharp at any size. Only the 3D view is drawn smaller on very large screens.
func _scale_rendering() -> void:
	_cap_frame_rate()
	var view := get_viewport()
	var detailed: bool = Store.settings.detailed
	view.use_debanding = true
	if detailed:
		# Up to 4K, with temporal smoothing: no shimmer on the ball lattice, the
		# nets or the monster's teeth.
		var lines := float(DisplayServer.window_get_size().y)
		# Auto resolution: every Detailed effect stays on; the 3D is drawn at
		# 900-2160 lines, as high as holds the Frame rate limit (see
		# ResolutionGovernor), and the upscaler fills the screen.
		_governor.configure(lines, AUTO_LOW_LINES, AUTO_HIGH_LINES, AUTO_STEP_LINES, int(Store.settings.max_fps))
		var scale := _governor.scale if _governor.active() else _governor.max_scale
		var upscale := scale < 1.0 or _governor.active()
		var metal := _wants_metalfx()
		if metal:
			# MetalFX Temporal replaces both TAA and FSR 2: it is the temporal
			# smoother and the upscaler in one. It cannot share 3D MSAA, so the
			# lattice and teeth get their sharpness from MetalFX instead.
			view.msaa_3d = Viewport.MSAA_DISABLED
			view.use_taa = false
			view.scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_TEMPORAL if upscale else Viewport.SCALING_3D_MODE_BILINEAR
		else:
			view.msaa_3d = Viewport.MSAA_4X
			# TAA off before FSR 2 comes on: the two cannot run together.
			view.use_taa = not upscale
			view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2 if upscale else Viewport.SCALING_3D_MODE_BILINEAR
		view.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		view.scaling_3d_scale = scale
		view.mesh_lod_threshold = 0.5
		# 8K atlas with soft-high filtering is the most expensive shadow setting
		# there is; 4K with soft-medium is indistinguishable under the fog and
		# halves the shadow pass.
		view.positional_shadow_atlas_size = 4096
		RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
		RenderingServer.environment_set_sdfgi_ray_count(RenderingServer.ENV_SDFGI_RAY_COUNT_32)
		RenderingServer.environment_set_sdfgi_frames_to_converge(RenderingServer.ENV_SDFGI_CONVERGE_IN_15_FRAMES)
		# The strip lights flicker: bounced light has to keep up with them.
		RenderingServer.environment_set_sdfgi_frames_to_update_light(RenderingServer.ENV_SDFGI_UPDATE_LIGHT_IN_2_FRAMES)
		# 160x128 fog slices are heavy; 128x96 keeps the shafts and the flashlight beam.
		RenderingServer.environment_set_volumetric_fog_volume_size(128, 96)
		RenderingServer.environment_set_volumetric_fog_filter_active(true)
	else:
		view.positional_shadow_atlas_size = 4096
		RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
		view.msaa_3d = Viewport.MSAA_DISABLED
		view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		if _wants_metalfx():
			# MetalFX Spatial is the fast upscaler; it fits the cheap path too.
			view.scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_SPATIAL
		else:
			view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
		view.use_taa = false
		view.scaling_3d_scale = clampf(800.0 / maxf(DisplayServer.window_get_size().y, 1.0), 0.4, 1.0)
		view.mesh_lod_threshold = 1.0

	if title != null:
		view.scaling_3d_scale *= TITLE_SCALE


## Auto resolution during a night (Detailed only): only while the night is
## playing at its own limit - not paused, not behind a menu, not throttled in
## the background - or a slow menu frame would read as a heavy room.
func _govern_resolution(delta: float) -> void:
	if night == null or title != null or not Store.settings.detailed or get_tree().paused or _overlay != null or not _focused:
		if _governor.probing:
			_governor.probing = false
			_cap_frame_rate()
		return
	var was_probing := _governor.probing
	if _governor.update(delta):
		get_viewport().scaling_3d_scale = _governor.scale
	if _governor.probing != was_probing:
		# The governor measures a frame's real cost with the cap lifted.
		_cap_frame_rate()


## The title is capped low; a night follows the Frame rate limit setting.
func _cap_frame_rate() -> void:
	if not _focused:
		return
	if title != null:
		Engine.max_fps = TITLE_FPS
	elif _governor.probing:
		Engine.max_fps = 0
	else:
		Engine.max_fps = int(Store.settings.max_fps)


## MetalFX needs an Apple GPU with Metal 3 and the Forward+ renderer; on every
## other machine the FSR paths above stay. Godot falls back on its own if the
## driver disagrees, but checking keeps the intent in the code. The rendering
## driver is the engine's Metal backend, not the display server's name.
func _wants_metalfx() -> bool:
	return OS.get_name() == "macOS" \
		and RenderingServer.get_current_rendering_driver_name() == "metal" \
		and RenderingServer.get_video_adapter_vendor() == "Apple" \
		and RenderingServer.get_video_adapter_api_version() >= "3.0"


func _show(next: Control) -> void:
	_clear_screen()
	screen = next
	_ui.add_child(screen)
	_sync_title_menu()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	UiKit.focus_first(screen)
	_lift_curtain()


func _clear_screen() -> void:
	_close_overlay()
	if screen:
		screen.queue_free()
		screen = null
	_sync_title_menu()


func _open_overlay(next: Control) -> void:
	if _overlay:
		_overlay.queue_free()
	_overlay = next
	_ui.add_child(_overlay)
	if screen:
		screen.visible = false
	_sync_title_menu()
	UiKit.focus_first(_overlay)


func _close_overlay() -> void:
	if _overlay:
		_overlay.queue_free()
		_overlay = null
	_sync_title_menu()
	if screen:
		screen.visible = true
		UiKit.focus_first(screen)


## The title's own menu shows only when no screen or overlay is over it.
func _sync_title_menu() -> void:
	if title == null or title.menu == null or not is_instance_valid(title.menu):
		return
	var free := screen == null and _overlay == null
	if free and not title.menu.visible:
		title.focus()
	title.menu.visible = free


func _clear_night() -> void:
	get_tree().paused = false
	if chase:
		chase.remove_from_group(&"sound_space")
		chase.queue_free()
		chase = null
	if night:
		night.remove_from_group(&"sound_space")
		night.queue_free()
		night = null


func _clear_title() -> void:
	if title:
		title.queue_free()
		title = null
		_scale_rendering()


func _drop_curtain(color: Color, seconds: float) -> void:
	_curtain.color = Color(color, 0.0)
	var tween := create_tween()
	tween.tween_property(_curtain, "color:a", 1.0, seconds)
	await tween.finished


func _lift_curtain() -> void:
	create_tween().tween_property(_curtain, "color:a", 0.0, 0.7)
