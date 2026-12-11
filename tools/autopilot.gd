extends Node
## Plays the real game from title to ending, for end-to-end checks. Not exported.
## godot --headless --fixed-fps 60 res://tools/autopilot.tscn -- seed=3 nights=7 gentle=0 shots=/some/folder
## Exit code 0 when the requested nights were survived, 1 when not.

const STUCK_AFTER := 900.0

var options := {"seed": "3", "nights": "7", "gentle": "0", "shots": "", "shadow": "1", "trace": "0"}
var main: Main
var night: Night
var route := PackedVector3Array()
var step := 0
var repath := 0.0
var flee_to := Vector3.INF
var flee_time := 0.0
var sneak_to := Vector3.INF
var patience := 12.0
var gaps := {}
var attempt := 0
var last_number := 0
var hide_wait := 0.0
var hides := 0
var shots_taken := {}
var frames := PackedFloat32Array()
var last_tick := 0
var woken := 0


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
	main = preload("res://src/shell/main.tscn").instantiate()
	add_child(main)
	await _wait(1.5)
	await _shot("01_title")
	_press("title-settings-button")
	await _wait(0.5)
	await _shot("02_settings")
	_press("settings-done-button")
	main.new_week(int(options.seed))


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	if night and not night.over and last_tick > 0 and night.time > 1.0:
		frames.append((now - last_tick) / 1000.0)
	last_tick = now


func _physics_process(_delta: float) -> void:
	if main == null:
		return
	if main.night != night:
		night = main.night
		route.clear()
		flee_to = Vector3.INF
		if night:
			var built := night
			var number := night.run.night
			attempt = attempt + 1 if number == last_number else 0
			last_number = number
			hide_wait = 0.0
			sneak_to = Vector3.INF
			patience = 12.0
			gaps.clear()
			built.player.driver = _drive
			built.escaped.connect(func(_t: EchoTrack, insight: float, shadowed: float, time: float) -> void:
				print("night %d escaped in %s, shadowed %.0fs (+%d), woke %d" % [number, UiKit.time_text(time), shadowed, int(insight), woken])
				woken = 0)
			built.caught.connect(func(by: int, time: float) -> void:
				print("night %d caught by %s at %s" % [number, Echo.day_name(by), UiKit.time_text(time)]))
	if night == null and main.screen and not shots_taken.has(main.screen):
		shots_taken[main.screen] = true
		_handle_screen()
	if night and not night.over:
		_take_night_shots()
		if night.inside:
			_shot_once("hide")
			var calm := night.echoes.all(func(e: Echo) -> bool: return e.brain.state == EchoBrain.State.ASLEEP and (not e.clear_line or not e.visible))
			hide_wait = hide_wait - 1.0 / 60.0 if calm else 1.5
			night.bot_interact = hide_wait <= 0.0
		if options.trace == "1" and Engine.get_physics_frames() % 15 == 0:
			for echo in night.echoes:
				if echo.position.distance_to(night.player.position) < 12.0:
					print("%.2f %s %s sus %.2f line %s gap %.1f echo %s yaw %.1f | me %s run %s stam %.2f" % [night.time, Echo.DAYS[Echo.day_index(echo.track.night)],
						EchoBrain.State.keys()[echo.brain.state], echo.brain.suspicion, echo.clear_line, echo.position.distance_to(night.player.position),
						echo.position.snappedf(0.1), echo.yaw, night.player.position.snappedf(0.1), night.player.running, night.player.stamina])
		if night.time > STUCK_AFTER:
			print("STUCK on night %d at %s" % [night.run.night, night.player.position])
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
	print("%s: hid %d times, %d nights survived, caught %d, time %s, best %s" % ["WON" if won else "LOST", hides, main.run.nights_survived(),
		main.run.stats.caught, UiKit.time_text(main.run.stats.time), Store.profile])
	if frames.size() > 100:
		print("frame ms: median %.2f, 95%% %.2f, 99%% %.2f, worst %.2f" % [frames[frames.size() / 2],
			frames[int(frames.size() * 0.95)], frames[int(frames.size() * 0.99)], frames[-1]])
	get_tree().quit(0 if won else 1)


func _drive(player: Player, delta: float) -> Dictionary:
	night.bot_interact = false
	var order := {"dir": Vector3.ZERO, "run": false, "crouch": false}
	repath -= delta
	var threat: Echo = null
	for echo in night.echoes:
		if echo.brain.state != EchoBrain.State.ASLEEP and (echo.is_awake() or echo.brain.suspicion > 0.3) \
				and (threat == null or echo.position.distance_to(player.position) < threat.position.distance_to(player.position)):
			threat = echo
	if night.time < attempt * 4.0 and threat == null:
		return order
	if threat and threat.is_awake() and flee_time <= 0.0:
		woken += 1
	if threat and threat.is_awake() and not threat.clear_line and threat.brain.unseen > 1.1:
		for hideout: Hideout in night.hideouts.values():
			if hideout.occupant == null and hideout.room == HouseLayout.room_at(player.position) and hideout.access.distance_to(player.position) < 4.0:
				_follow(player, hideout.access, order)
				order.run = true
				if hideout.access.distance_to(player.position) < 0.8:
					player.look_towards(hideout.position + Vector3(0, Hideout.HOLE_HEIGHT, 0))
					night.bot_interact = true
					if night.inside == null and night.target == hideout:
						hides += 1
						hide_wait = 1.5
				return order
	if threat:
		if flee_to == Vector3.INF or player.position.distance_to(flee_to) < 0.9:
			flee_to = _safest(threat)
			repath = 0.0
		flee_time = 1.2
	flee_time -= delta
	if flee_time > 0.0 and flee_to != Vector3.INF and not (night.door.open and player.position.distance_to(night.layout.exit_point()) < 10.0):
		_follow(player, flee_to, order)
		order.run = true
		return order
	flee_to = Vector3.INF

	# Back away from anyone about to look this way.
	for echo in night.echoes:
		var to_me := player.position - echo.position
		var turned := absf(angle_difference(echo.yaw, atan2(to_me.x, to_me.z)))
		var closing := float(gaps.get(echo, INF)) - to_me.length() > 0.5 / 60.0
		gaps[echo] = to_me.length()
		if echo.clear_line and echo.visible and ((to_me.length() < 12.0 and turned < deg_to_rad(65.0)) or (closing and to_me.length() < 6.0)):
			if sneak_to == Vector3.INF or player.position.distance_to(sneak_to) < 1.0:
				sneak_to = _safest(echo)
				repath = 0.0
			_follow(player, sneak_to, order)
			order.run = to_me.length() > 8.5 or closing
			return order
	sneak_to = Vector3.INF
	for echo in night.echoes:
		var gap := echo.position.distance_to(player.position)
		if echo.clear_line and echo.visible and echo.brain.suspicion < 0.1 and gap < 7.5 and options.shadow == "1" \
				and night.shadow_insight < 10.0 and night.time < 150.0 and Perception.is_shadowing(echo.position, echo.yaw, player.position, 7.5):
			player.look_towards(echo.position + Vector3(0, 1.2, 0))
			if gap > 3.6:
				_follow(player, echo.position, order)
			return order
	if night.door.open:
		_follow(player, night.layout.exit_point(), order)
		order.run = player.stamina > 0.4 and not order.crouch
		return order
	var goal: Dictionary = {}
	var shortest := INF
	for i in night.keys.size():
		if not night.keys[i].found:
			var length := night.plan.keys[i].access.distance_to(player.position) as float
			if length < shortest:
				shortest = length
				goal = night.plan.keys[i]
				goal["index"] = i
	if shortest < 0.5:
		order.dir = Vector3.ZERO
		player.look_towards(goal.pos)
		night.bot_interact = true
		if night.keys[goal.index].progress > 0.5:
			_shot_once("dig_%d" % night.run.night)
	else:
		_follow(player, goal.access, order)
		_wait_for_gap(player, order)
	return order


## Do not walk through a doorway into someone's company.
func _wait_for_gap(player: Player, order: Dictionary) -> void:
	var here := HouseLayout.room_at(player.position)
	for i in range(step, mini(step + 7, route.size())):
		var next := HouseLayout.room_at(route[i])
		if next == here:
			continue
		for echo in night.echoes:
			if echo.visible and HouseLayout.room_at(echo.position) == next and patience > 0.0:
				patience -= 1.0 / 60.0
				order.dir = Vector3.ZERO
				return
	patience = minf(12.0, patience + 0.5 / 60.0)


func _follow(player: Player, goal: Vector3, order: Dictionary) -> void:
	if repath <= 0.0 or route.is_empty() or route[-1].distance_to(goal) > 1.0:
		repath = 1.0
		route = night.nav.path(player.position, goal)
		step = 1 if route.size() > 1 else 0
	while step < route.size() and _flat_gap(route[step], player.position) < 0.3:
		step += 1
	var target := goal if step >= route.size() else route[step]
	var to := target - player.position
	to.y = 0.0
	order.dir = to.normalized() if to.length() > 0.1 else Vector3.ZERO
	if to.length() > 0.1:
		# Turn smoothly, so recordings look like a person.
		player.yaw = lerp_angle(player.yaw, atan2(-to.x, -to.z), 0.12)
		player.pitch = lerpf(player.pitch, 0.0, 0.1)
		player._apply_look()


## The room we can reach with the biggest lead over everyone nearby.
func _safest(threat: Echo) -> Vector3:
	var me := night.player.position
	var here := HouseLayout.room_at(me)
	var best := me
	var best_score := -INF
	for room in night.layout.open_rooms(night.plan.size):
		if room == here:
			continue
		var goal := HouseLayout.spawn_point(room, night.layout)
		var mine := night.nav.path(me, goal)
		var length := mine.size() * 0.6
		if length > 34.0:
			continue
		var lead := night.nav.path(threat.position, goal).size() * 0.6 - length
		for i in range(0, mine.size(), 4):
			for echo in night.echoes:
				if echo.visible and echo.position.distance_to(mine[i]) < 2.5 + (1.0 if echo == threat else 0.0):
					lead -= 8.0
		var exits := night.layout.neighbours(room, night.plan.size).size()
		var score := lead + length * 0.35 + minf(exits, 3) * 2.0
		if score > best_score:
			best_score = score
			best = goal
	return best


func _take_night_shots() -> void:
	if options.shots == "":
		return
	if night.time > 2.0:
		_shot_once("night_%d_open" % night.run.night)
	for echo in night.echoes:
		var to := echo.position - night.player.position
		var look := -night.player.camera.global_basis.z
		if echo.clear_line and echo.visible and to.length() < 5.5 and look.dot(to.normalized()) > 0.8:
			_shot_once("echo_%d_%d_%s" % [night.run.night, echo.track.night, "awake" if echo.is_awake() else "asleep"])
	var theme: StringName = night.layout.themes.get(HouseLayout.room_at(night.player.position), &"none")
	var local := night.player.position - HouseLayout.room_origin(HouseLayout.room_at(night.player.position))
	if local.x > 1.0 and local.x < 7.0 and (local.z < 1.4 or local.z > 6.6):
		_shot_once("room_%s" % theme)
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


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _flat_gap(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
