extends Node
## Plays the real game from title to ending, for end-to-end checks. Not exported.
## godot --headless --fixed-fps 60 res://tools/autopilot.tscn -- seed=3 nights=7 gentle=0 shots=/some/folder
## Exit code 0 when the requested nights were survived, 1 when not.

const STUCK_AFTER := 900.0

var options := {"seed": "3", "nights": "7", "gentle": "0", "shots": "", "trace": "0"}
var main: Main
var night: Night
var route := PackedVector3Array()
## The key it is going for, by index, until it has it.
var chasing := -1
var step := 0
var repath := 0.0
var shots_taken := {}
var frames := PackedFloat32Array()
var last_tick := 0
var climbs := 0
var vents := 0
var was_in_vent := false
var falls := 0
var load_ms := 0.0
var _load_start := 0
var _last_progress := Vector3.ZERO
var _still := 0.0
var climb_up := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for argument in OS.get_cmdline_user_args():
		var parts := argument.split("=")
		options[parts[0]] = parts[1]
	# Never touch the real player's saves.
	Store.folder = "user://autopilot/%s/" % options.seed
	DirAccess.make_dir_recursive_absolute(Store.folder)
	Store.clear_run()
	Store.settings = Store.DEFAULTS.duplicate()
	Store.settings.volume = 0.0
	Store.settings.gentle = options.gentle == "1"
	# fullscreen=1 / detailed=0 / fps=N: measure the game the way a player runs it.
	Store.settings.fullscreen = options.get("fullscreen", "0") == "1"
	Store.settings.detailed = options.get("detailed", "1") == "1"
	Store.settings.max_fps = int(options.get("fps", "60"))
	main = preload("res://src/shell/main.tscn").instantiate()
	add_child(main)
	await _wait(1.5)
	await _shot("01_title")
	# Settings from the title menu (T2).
	_press("title-settings-button")
	await _wait(0.5)
	if main.find_child("settings-done-button", true, false) == null:
		print("MISSING settings screen from the title")
		get_tree().quit(1)
		return
	await _shot("02_settings")
	_press("settings-done-button")
	_load_start = Time.get_ticks_usec()
	main.new_week(int(options.seed))
	# from=N: skip straight to night N, for chasing a problem on a later night.
	if options.has("from"):
		await _wait(0.5)
		main.run.night = int(options.from)
		main.start_night()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	if night and not night.over and last_tick > 0 and night.time > 3.0:
		frames.append((now - last_tick) / 1000.0)
	last_tick = now


func _physics_process(delta: float) -> void:
	if main == null:
		return
	if main.night != night:
		night = main.night
		route.clear()
		if night:
			if options.has("off"):
				_switch_off.call_deferred(str(options.off).split("+"))
			if _load_start > 0:
				load_ms = maxf(load_ms, (Time.get_ticks_usec() - _load_start) / 1000.0)
				_load_start = 0
			var built := night
			var number := night.run.night
			built.player.driver = _drive
			built.player.died.connect(func(_c: StringName) -> void:
				falls += 1
				print("night %d: fell at %s" % [number, built.player.position.snappedf(0.1)]))
			built.escaped.connect(func(stats: NightStats) -> void:
				print("night %d escaped in %s, %d keys, %d falls, %d climbs, %d vents, %d rooms built" % [number, UiKit.time_text(stats.time), stats.keys, stats.deaths, climbs, vents, built.builder.built_count()])
				climbs = 0
				vents = 0)
	# CR17: the Screamer's chase after night 3; its own bot runs it.
	if main.chase and not main.chase.driver.is_valid():
		var chase := main.chase
		chase.driver = chase.bot
		chase.player.driver = chase.bot
		chase.finished.connect(func() -> void: print("chase after night %d: through the wall after %d catches" % [main.run.nights_survived(), chase.tries]))
	if night == null and main.screen and not shots_taken.has(main.screen):
		shots_taken[main.screen] = true
		_handle_screen()
	if night and not night.over:
		_take_night_shots()
		if options.trace == "1" and Engine.get_physics_frames() % 30 == 0:
			print("%.1f me %s climb %s step %d/%d next %s driven %s vel %s" % [night.time, night.player.position.snappedf(0.1), night.player.climbing != null, step, route.size(),
				route[step].snappedf(0.1) if step < route.size() else Vector3.INF, night.player.driver.is_valid(), night.player.velocity.snappedf(0.1)] + " vent %s crouch %s floor %s frozen %s" % [night.player.in_vent(), night.player.crouching, night.player.is_on_floor(), night.player.frozen])
		_still = _still + delta if night.player.position.distance_to(_last_progress) < 0.05 else 0.0
		_last_progress = night.player.position
		if night.time > STUCK_AFTER or _still > 30.0:
			print("STUCK on night %d at %s (route %d/%d)" % [night.run.night, night.player.position, step, route.size()])
			get_tree().quit(1)


func _handle_screen() -> void:
	await _wait(1.2)
	if main.screen == null:
		return
	if main.screen.find_child("morning-sleep-button", true, false):
		await _shot("morning_%d" % main.run.night)
		if main.run.nights_survived() >= int(options.nights):
			_report(true)
			return
		for id in main.run.offers():
			if main.run.can_buy(id):
				_press("morning-buy-%s-button" % id)
				await _wait(0.2)
				break
		_load_start = Time.get_ticks_usec()
		_press("morning-sleep-button")
	elif main.screen.find_child("ending-insomnia-button", true, false):
		await _shot("victory")
		if int(options.nights) > RunState.WEEK:
			_press("ending-insomnia-button")
		else:
			_report(true)
	elif main.screen.find_child("ending-retry-button", true, false):
		await _shot("run_over")
		_report(false)


func _report(won: bool) -> void:
	frames.sort()
	print("%s: %d nights survived, caught %d, falls %d, time %s, best %s" % ["WON" if won else "LOST", main.run.nights_survived(),
		main.run.stats.caught, falls, UiKit.time_text(main.run.stats.time), Store.profile])
	print("night load ms (worst): %.0f" % load_ms)
	if frames.size() > 100:
		print("frame ms: median %.2f, 95%% %.2f, 99%% %.2f, worst %.2f" % [frames[frames.size() / 2],
			frames[int(frames.size() * 0.95)], frames[int(frames.size() * 0.99)], frames[-1]])
	get_tree().quit(0 if won else 1)


func _drive(player: Player, delta: float) -> Dictionary:
	night.bot_interact = false
	var order := {"dir": Vector3.ZERO, "run": false, "crouch": false}
	repath -= delta
	if player.climbing:
		return _climb(player, order)
	if player.in_vent():
		# Keep crawling the way it went in; plan afresh once out.
		order.vent = 1.0
		repath = 0.0
		route = PackedVector3Array()
		if not was_in_vent:
			vents += 1
		was_in_vent = true
		return order
	was_in_vent = false
	if night.door.open:
		_follow(player, night.layout.exit_point(), order)
		order.run = player.stamina > 0.4
		return order
	var goal: Dictionary = {}
	# Stick with the key it set out for (in the open waterpark hall two keys can
	# sit at the same distance, and swapping between them gets nowhere).
	if chasing >= 0 and chasing < night.keys.size() and not night.keys[chasing].found:
		goal = night.plan.keys[chasing]
		goal["index"] = chasing
	else:
		var shortest := INF
		for i in night.keys.size():
			if not night.keys[i].found:
				var access: Vector3 = night.plan.keys[i].access
				var length := night.nav.route_distance(player.position, access)
				if length == INF:
					length = access.distance_to(player.position) + absf(access.y - player.position.y) * 6.0 + 1000.0
				if length < shortest:
					shortest = length
					goal = night.plan.keys[i]
					goal["index"] = i
					chasing = i
	if goal.is_empty():
		return order
	if (goal.access as Vector3).distance_to(player.position) < 0.5:
		player.look_towards(goal.pos)
		night.bot_interact = true
		if night.keys[goal.index].progress > 0.5:
			_shot_once("dig_%d" % night.run.night)
	else:
		_follow(player, goal.access, order)
	return order


## On a ladder: climb towards the floor the route goes to next.
func _climb(player: Player, order: Dictionary) -> Dictionary:
	var ladder := player.climbing
	player.yaw = atan2(ladder.inward.x, ladder.inward.z)
	player.pitch = 0.0 if climb_up else -0.7
	player._apply_look()
	order.dir = -ladder.inward
	return order


func _follow(player: Player, goal: Vector3, order: Dictionary) -> void:
	# Part way up a ramp the planner would snap back to its foot: keep going.
	var on_ramp := not route.is_empty() and player.is_on_floor() and (absf(player.position.y - HouseLayout.floor_y(HouseLayout.level_at(player.position.y))) > 0.1 or night.nav.is_over_gap(player.position))
	if (repath <= 0.0 and not on_ramp) or route.is_empty() or route[-1].distance_to(goal) > 1.0:
		repath = 1.0
		route = night.nav.path(player.position, goal)
		step = 1 if route.size() > 1 else 0
	while step < route.size() and _flat_gap(route[step], player.position) < 0.3 and absf(route[step].y - player.position.y) < 1.5:
		step += 1
	var target := goal if step >= route.size() else route[step]
	# Next to a ladder that the route climbs: walk into it, looking down if it goes down.
	var climbing_next := step < route.size() and absf(target.y - player.position.y) > 1.5
	if climbing_next:
		for ladder in night.builder.ladders():
			if _flat_gap(ladder.bottom, target) < 0.4 or _flat_gap(ladder.bottom, player.position) < 1.2:
				order.dir = -ladder.inward
				order.climb = true
				player.yaw = atan2(ladder.inward.x, ladder.inward.z)
				climb_up = target.y > player.position.y
				if not climb_up:
					player.pitch = -0.7
					player._apply_look()
				climbs += 1
				return
	# A vent grate next: crouch and walk into it.
	if absf(target.y - HouseLayout.floor_y(HouseLayout.level_at(target.y)) - HouseLayout.VENT_Y) < 0.05:
		order.crouch = true
	var to := target - player.position
	to.y = 0.0
	order.dir = to.normalized() if to.length() > 0.1 else Vector3.ZERO
	if to.length() > 0.1:
		# Turn smoothly, so it looks like a person.
		player.yaw = lerp_angle(player.yaw, atan2(-to.x, -to.z), 0.12)
		player.pitch = lerpf(player.pitch, 0.0, 0.1)
		player._apply_look()


func _take_night_shots() -> void:
	if options.shots == "":
		return
	if night.time > 2.0:
		_shot_once("night_%d_open" % night.run.night)
	var level := HouseLayout.level_at(night.player.position.y)
	_shot_once("floor_%d" % (level + 1)) if night.time > 4.0 else null
	var here := HouseLayout.room_at(night.player.position)
	if HouseLayout.is_open(here, night.plan.size) and not night.layout.gap_in(here, night.plan.size).is_empty():
		_shot_once("gap_%s" % ("pit" if night.layout.gap_in(here, night.plan.size).deadly else "drop"))
	if night.player.climbing:
		_shot_once("climb")
	if night.player.in_vent() and night.player.velocity.length() > 0.3:
		_shot_once("vent")
	if night.time > 25.0 and not shots_taken.has("map_%d" % night.run.night):
		shots_taken["map_%d" % night.run.night] = true
		night.hud.map.visible = true
		await _shot("map_%d" % night.run.night)
		if night:
			night.hud.map.visible = false


func _shot_once(label: String) -> void:
	if not shots_taken.has(label):
		shots_taken[label] = true
		_shot(label)


func _shot(label: String) -> void:
	if options.shots == "":
		return
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [options.shots, label], 0.85)


func _press(id: String) -> void:
	var button: Button = main.find_child(id, true, false)
	if button == null:
		print("MISSING BUTTON ", id)
		get_tree().quit(1)
		return
	button.pressed.emit()


func _tap_key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	await _wait(0.15)
	event.pressed = false
	Input.parse_input_event(event)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _flat_gap(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## off=balls+fog+...: switch parts of the night off, to measure what each costs.
func _switch_off(parts: PackedStringArray) -> void:
	var env: Environment = night._environment
	for part in parts:
		match part:
			"balls": night.pit.visible = false
			"sdfgi": env.sdfgi_enabled = false
			"fog": env.volumetric_fog_enabled = false
			"ssr": env.ssr_enabled = false
			"ssao": env.ssao_enabled = false
			"ssil": env.ssil_enabled = false
			"glow": env.glow_enabled = false
			"dof": night._eye.dof_blur_far_enabled = false
			"sea":
				for mesh: MeshInstance3D in night.find_children("*", "MeshInstance3D", true, false):
					var mat := mesh.material_override as ShaderMaterial
					if mat and mat.shader and mat.shader.resource_path.ends_with("ball_sea.gdshader"):
						mesh.visible = false
			"shadows":
				for light: Light3D in night.find_children("*", "Light3D", true, false):
					light.shadow_enabled = false
	print("OFF: ", parts)
