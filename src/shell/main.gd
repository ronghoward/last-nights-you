class_name Main
extends Node
## Moves between the title, nights and mornings. Owns the run.

const CAUGHT_PAUSE := 2.6

var run: RunState
var night: Night
var screen: Control
## Notices about the game itself, for the Tall One's lines (whole session).
var meta := MetaWatcher.new()

var _ui := CanvasLayer.new()
var _overlay: Control
var _curtain := ColorRect.new()
var _backdrop: Node3D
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
	if not _fps_on:
		return
	_fps_frames += 1
	_fps_time += delta
	_fps_worst = maxf(_fps_worst, delta)
	if _fps_time >= 2.0:
		print("FPS: %.1f fps, median frame %.2f ms, worst %.2f ms" % [_fps_frames / _fps_time, 1000.0 * _fps_time / _fps_frames, 1000.0 * _fps_worst])
		_fps_frames = 0
		_fps_time = 0.0
		_fps_worst = 0.0


func show_title() -> void:
	_clear_night()
	run = null
	_build_backdrop()
	Sound.set_mood(&"title")
	var saved := Store.load_run()
	_show(Screens.title(saved != null, {
		"resume": func() -> void: _resume(saved),
		"start": func() -> void: _ask_new_week() if saved != null else new_week(),
		"settings": open_settings,
		"quit": get_tree().quit,
	}))


func new_week(seed_value := -1) -> void:
	_close_overlay()
	run = RunState.begin(seed_value if seed_value >= 0 else randi(), Store.settings.gentle)
	Store.save_run(run)
	start_night()


func start_night() -> void:
	_clear_night()
	_clear_screen()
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


func show_morning(gained := 0) -> void:
	_clear_night()
	_build_backdrop()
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
	if night == null or night.over:
		return
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_open_overlay(Screens.pause({"resume": unpause, "settings": open_settings, "quit": func() -> void:
		Store.save_run(run)
		_close_overlay()
		show_title()}))


func unpause() -> void:
	_close_overlay()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause") or (event.is_action_pressed(&"ui_cancel") and _overlay != null):
		get_viewport().set_input_as_handled()
		if _overlay == null:
			pause()
		elif night == null:
			Store.save_settings()
			_close_overlay()
		else:
			Store.save_settings()
			unpause()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and night != null and _overlay == null and not night.player.driver.is_valid():
		pause()


func _resume(saved: RunState) -> void:
	run = saved
	# Night 1 has no morning before it.
	if run.night == 1:
		start_night()
	else:
		show_morning()


func _ask_new_week() -> void:
	_open_overlay(Screens.confirm("Start again and lose your saved week?", "Start a new week", new_week, _close_overlay))


func _on_buy(id: StringName, gained: int) -> void:
	if run.buy(id):
		Sound.play(&"chime", -8.0)
		Store.save_run(run)
		_show(Screens.morning(run, gained, _on_buy.bind(gained), start_night))


func _on_escaped(time: float, keys_found: int, deaths: int) -> void:
	var gained := run.complete_night(time, keys_found, deaths)
	var won := run.nights_survived() == RunState.WEEK
	Store.save_run(run)
	Store.note_progress(run.nights_survived(), won)
	await _drop_curtain(Color(1.0, 0.95, 0.84) if not Store.settings.reduce_flashing else Color(0.01, 0.015, 0.05), 0.9)
	if won:
		_clear_night()
		_build_backdrop()
		Sound.set_mood(&"title")
		_show(Screens.ending(true, run, "", {"insomnia": show_morning.bind(gained), "title": func() -> void:
			Store.clear_run()
			show_title()}))
	else:
		show_morning(gained)


func _on_caught(who: String, time: float) -> void:
	var alive := run.lose_lucidity(time)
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
		_build_backdrop()
		Sound.set_mood(&"title")
		_show(Screens.ending(false, run, who, {"start": new_week, "title": show_title}))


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
	var view := get_viewport()
	var detailed: bool = Store.settings.detailed
	view.use_debanding = true
	if detailed:
		# Full resolution up to 4K, with temporal smoothing: no shimmer on the
		# ball lattice, the nets or the monster's teeth.
		var scale := clampf(2160.0 / maxf(DisplayServer.window_get_size().y, 1.0), 0.5, 1.0)
		var metal := _wants_metalfx()
		if metal:
			# MetalFX Temporal replaces both TAA and FSR 2: it is the temporal
			# smoother and the upscaler in one. It cannot share 3D MSAA, so the
			# lattice and teeth get their sharpness from MetalFX instead.
			view.msaa_3d = Viewport.MSAA_DISABLED
			view.use_taa = false
			view.scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_TEMPORAL if scale < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
		else:
			view.msaa_3d = Viewport.MSAA_4X
			# TAA off before FSR 2 comes on: the two cannot run together.
			view.use_taa = scale >= 1.0
			view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2 if scale < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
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
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	UiKit.focus_first(screen)
	_lift_curtain()


func _clear_screen() -> void:
	_close_overlay()
	if screen:
		screen.queue_free()
		screen = null


func _open_overlay(next: Control) -> void:
	if _overlay:
		_overlay.queue_free()
	_overlay = next
	_ui.add_child(_overlay)
	if screen:
		screen.visible = false
	UiKit.focus_first(_overlay)


func _close_overlay() -> void:
	if _overlay:
		_overlay.queue_free()
		_overlay = null
	if screen:
		screen.visible = true
		UiKit.focus_first(screen)


func _clear_night() -> void:
	get_tree().paused = false
	if night:
		night.remove_from_group(&"sound_space")
		night.queue_free()
		night = null
	if _backdrop:
		_backdrop.queue_free()
		_backdrop = null


func _drop_curtain(color: Color, seconds: float) -> void:
	_curtain.color = Color(color, 0.0)
	var tween := create_tween()
	tween.tween_property(_curtain, "color:a", 1.0, seconds)
	await tween.finished


func _lift_curtain() -> void:
	create_tween().tween_property(_curtain, "color:a", 0.0, 0.7)


## A quiet room with a few past selves standing in it.
func _build_backdrop() -> void:
	if _backdrop:
		_backdrop.queue_free()
	_backdrop = Backdrop.new()
	add_child(_backdrop)
