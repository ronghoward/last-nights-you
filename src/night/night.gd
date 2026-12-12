class_name Night
extends Node3D
## One night, from waking in the house to leaving it. Three floors over a pit
## that does not end; keys to dig out; a door on the top floor.

signal escaped(time: float, keys_found: int, deaths: int)
## Reserved for the Tall One (unit 2): who caught you, and when.
signal caught(cause: String, time: float)

const REACH := 2.6
const AIM := 0.82
const DIG_NOISE := 2.0
const HELP_AFTER := 40.0
## Black pause after a fall, before waking again.
const FALL_PAUSE := 1.5

const OPENINGS: Array[String] = [
	"Three floors tonight. The door is at the top.\nMind the gaps.",
	"The floors go on further than they did.",
	"Something under the floor is listening.",
	"You have been here before.",
	"There is no far wall. There is no bottom.",
	"Every floor is the same floor.",
	"One more night. The door is still at the top.",
]

var run: RunState
var layout: HouseLayout
var plan: NightPlan
var nav: NavGraph
var player := Player.new()
var builder := HouseBuilder.new()
var pit := BallPit.new()
var shaft := PitShaft.new()
var spray: BallSpray
var door := WakingDoor.new()
var hud := Hud.new()
var keys: Array[LostKey] = []
var hideouts: Dictionary[int, Hideout] = {}
var visited: Dictionary[Vector3i, bool] = {}
## Where you went tonight, for the map: one point every half second.
var route := PackedVector3Array()
var time := 0.0
var deaths := 0
var alarm := false
var over := false
var inside: Hideout
var target: Node3D
## Lets the scripted player hold interact.
var bot_interact := false

var _environment := Environment.new()
var _eye := CameraAttributesPractical.new()
var _must_release := false
var _last_find := 0.0
var _settle_in := 3.0
var _route_in := 0.0
var _respawning := false


func setup(new_run: RunState) -> void:
	run = new_run
	layout = HouseLayout.generate(run.seed_value, run.night)
	plan = NightPlan.create(layout, run.seed_value, run.night)
	nav = NavGraph.build(layout, plan.size)


func _ready() -> void:
	_build_environment()
	add_to_group(&"night_world")
	builder.detailed = Store.settings.detailed
	builder.flicker_on = not Store.settings.reduce_flashing
	builder.build(layout, plan.size)
	add_child(builder)
	shaft.build(layout, plan.size)
	add_child(shaft)
	pit.build(layout, Store.settings.detailed)
	add_child(pit)
	if Store.settings.detailed:
		spray = BallSpray.new()
		spray.build(_balls_at)
		add_child(spray)
	add_child(player)
	if Store.settings.detailed:
		player.add_dust()
	player.place(start_point(), _best_view())
	player.noise_scale = 0.6 if run.level(&"socks") else 1.0
	player.stamina_scale = 1.0 + 0.4 * run.level(&"breath")
	player.climb_scale = 1.4 if run.level(&"climber") else 1.0
	player.battery.capacity = 1.5 if run.level(&"long_battery") else 1.0
	player.died.connect(_on_died)
	builder.show_around([player.position])
	door.position = HouseLayout.room_origin(layout.exit_room) + Vector3(HouseLayout.ROOM / 2.0, 0.0, HouseBuilder.WALL)
	add_child(door)
	door.show_keys(0, plan.keys.size())
	for spot in plan.keys:
		var lost_key := LostKey.new()
		lost_key.setup(spot)
		add_child(lost_key)
		keys.append(lost_key)
	for piece in layout.hideouts(plan.size):
		var hideout := Hideout.new()
		hideout.setup(piece, HouseBuilder.LOOKS[layout.themes[HouseLayout.room_at(piece.pos)]])
		add_child(hideout)
		hideouts[hideout.id] = hideout
	player.night = self
	hud.night = self
	add_child(hud)
	apply_settings()
	hud.announce(Days.day_name(run.night), OPENINGS[run.night - 1] if run.night <= OPENINGS.size() else "You could have woken up.")
	Sound.set_mood(&"night")


func start_point() -> Vector3:
	return HouseLayout.spawn_point(plan.start)


func apply_settings() -> void:
	player.camera.fov = Store.settings.fov
	player.sensitivity = Store.settings.sensitivity
	player.flashlight.calm = Store.settings.reduce_flashing
	DreamLight.adjust(_environment, Store.settings, run.level(&"cats_eyes") > 0)
	DreamLight.eye(_eye, Store.settings)


## Anyone who has gone a while without finding a key is shown the way.
func shows_key_direction() -> bool:
	return keys_left() > 0 and (run.level(&"key_sense") > 0 or time - _last_find > HELP_AFTER)


func keys_left() -> int:
	return keys.reduce(func(sum: int, c: LostKey) -> int: return sum + (0 if c.found else 1), 0)


func keys_found() -> int:
	return keys.size() - keys_left()


func nearest_key() -> LostKey:
	var best: LostKey = null
	for lost_key in keys:
		if not lost_key.found and (best == null or lost_key.position.distance_to(player.position) < best.position.distance_to(player.position)):
			best = lost_key
	return best


## Nothing hunts you yet: these feed the eye and the heartbeat when something does.
func highest_suspicion() -> float:
	return 0.0


func chasers() -> int:
	return 0


func nearest_pressure() -> float:
	return 0.0


func _physics_process(delta: float) -> void:
	if over:
		return
	time += delta
	if not player.falling and not _respawning:
		visited[HouseLayout.room_at(player.position)] = true
	builder.show_around([player.position])
	var level := HouseLayout.level_at(player.position.y)
	pit.set_holes(_holes_near(player.position, level))
	pit.follow(player.position, [], delta, level)
	if spray:
		var stride := Vector3(player.velocity.x, 0.0, player.velocity.z)
		spray.wade(player.position, stride, stride.length(), delta)
	_route_in -= delta
	if _route_in <= 0.0 and not player.falling:
		_route_in = 0.5
		route.append(player.position)
	player.digging = false
	_update_interaction(delta)
	_update_ambience(delta)
	_update_hints()
	if door.open and player.position.distance_to(layout.exit_point()) < 1.1:
		_finish()
		Sound.play(&"escape")
		escaped.emit(time, keys_found(), deaths)


func _process(_delta: float) -> void:
	if alarm and not Store.settings.reduce_flashing:
		builder.alarm_pulse = true


## World rects of every hole in the rooms around a point, on its floor.
func _holes_near(pos: Vector3, level: int) -> Array[Rect2]:
	var found: Array[Rect2] = []
	var here := HouseLayout.room_at(pos)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var room := Vector3i(here.x + dx, here.y + dz, level)
			if not HouseLayout.is_open(room, plan.size):
				continue
			var origin := HouseLayout.room_origin(room)
			var cleared := layout.holes(room, plan.size)
			# No balls inside the ducts either.
			cleared.append_array(layout.vent_rects(room, plan.size))
			for hole in cleared:
				found.append(Rect2(hole.position + Vector2(origin.x, origin.z), hole.size).grow(0.12))
	# The shader takes the nearest few.
	var flat := Vector2(pos.x, pos.z)
	found.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.get_center().distance_squared_to(flat) < b.get_center().distance_squared_to(flat))
	return found


func _update_interaction(delta: float) -> void:
	var held := bot_interact or Input.is_action_pressed(&"interact")
	if not held:
		_must_release = false
	var pressed := held and not _must_release
	var before := target
	target = null if inside else _find_target()
	if before is LostKey and before != target:
		_release(before)
	if inside:
		hud.prompt = "%s  Climb out" % Controls.label(&"interact")
		if pressed:
			_must_release = true
			_leave_hideout()
		return
	if player.in_vent():
		hud.prompt = "Hidden in the vent" if player.vent_hidden() else ""
		return
	var mouth := _vent_mouth_near()
	if not mouth.is_empty() and target == null:
		hud.prompt = "%s  Crawl in" % Controls.label(&"interact")
		var into: Vector3 = mouth.grate - mouth.mouth
		var walking_in := player.crouching and Vector2(player.velocity.x, player.velocity.z).normalized().dot(Vector2(into.x, into.z).normalized()) > 0.6 \
			and Vector2(player.velocity.x, player.velocity.z).length() > 0.5
		if pressed or walking_in:
			_must_release = pressed
			player.enter_vent(mouth.vent, mouth.at_start)
		return
	if target is LostKey:
		var lost_key: LostKey = target
		hud.prompt = "Hold %s  Dig out the key" % Controls.label(&"interact")
		if pressed:
			player.digging = true
			player.noise = maxf(player.noise, DIG_NOISE * player.noise_scale)
			if not Sound.is_playing(&"rattle"):
				Sound.play(&"rattle", -8.0)
			if lost_key.dig(delta, 1.0 + 0.4 * run.level(&"quick_hands")):
				_must_release = true
				_on_found()
		else:
			_release(lost_key)
	elif target is Hideout:
		hud.prompt = "%s  Hide" % Controls.label(&"interact")
		if pressed:
			_must_release = true
			_enter_hideout(target)
	elif player.climbing:
		hud.prompt = "%s  Let go" % Controls.label(&"jump")
	elif _near_ladder():
		hud.prompt = "Walk into it to climb"
	elif not door.open and player.position.distance_to(layout.exit_point()) < 1.8:
		hud.prompt = "The Waking Door is locked. %d %s still to find." % [keys_left(), "key" if keys_left() == 1 else "keys"]
	else:
		hud.prompt = ""


## A vent mouth you are standing at: {vent, at_start, mouth, grate}, or {}.
func _vent_mouth_near() -> Dictionary:
	var here := HouseLayout.room_at(player.position)
	for vent: Dictionary in layout.vent_rooms.get(here, []):
		if vent.stage > plan.size:
			continue
		var path: PackedVector3Array = vent.path
		for at_start: bool in [true, false]:
			var mouth := path[0] if at_start else path[path.size() - 1]
			var grate := path[1] if at_start else path[path.size() - 2]
			if HouseLayout.room_at(mouth) == here and Vector2(player.position.x - mouth.x, player.position.z - mouth.z).length() < 1.1 \
					and absf(player.position.y - mouth.y) < 0.6:
				return {"vent": vent, "at_start": at_start, "mouth": mouth, "grate": grate}
	return {}


func _near_ladder() -> bool:
	for ladder in builder.ladders():
		var flat := Vector2(player.position.x - ladder.bottom.x, player.position.z - ladder.bottom.z)
		if flat.length() < 1.4 and (absf(player.position.y - ladder.bottom.y) < 1.0 or absf(player.position.y - ladder.top.y) < 0.6):
			return true
	return false


func _release(lost_key: LostKey) -> void:
	if not lost_key.found:
		lost_key.progress = 0.0


func _find_target() -> Node3D:
	var eye := player.camera.global_position
	var look := -player.camera.global_basis.z
	var here := HouseLayout.room_at(player.position)
	var best: Node3D = null
	var best_aim := AIM
	for lost_key in keys:
		if not lost_key.found and lost_key.room == here:
			var to := lost_key.global_position - eye
			if to.length() <= REACH and look.dot(to.normalized()) > best_aim:
				best_aim = look.dot(to.normalized())
				best = lost_key
	for hideout: Hideout in hideouts.values():
		if hideout.room == here:
			var to := hideout.global_position + Vector3(0, Hideout.HOLE_HEIGHT, 0) - eye
			if to.length() <= REACH and look.dot(to.normalized()) > best_aim:
				best_aim = look.dot(to.normalized())
				best = hideout
	return best


func _on_found() -> void:
	_last_find = time
	hud.pulse_keys()
	door.show_keys(keys_found(), keys.size())
	if keys_left() > 0:
		return
	alarm = true
	door.unlock()
	Sound.set_mood(&"alarm")
	hud.hint("The Waking Door is open, up on floor 3. Run.", 7.0)


func _enter_hideout(hideout: Hideout) -> void:
	hideout.rustle()
	player.noise = maxf(player.noise, 2.0 * player.noise_scale)
	player.noise_made.emit(&"hide", hideout.position, 3.5 * player.noise_scale)
	inside = hideout
	var out := HouseLayout.facing(hideout.rotation.y)
	player.crouching = false
	player.set_hidden(true)
	player.position = hideout.position + out * 0.62
	player.yaw = hideout.rotation.y + PI
	player.pitch = 0.0


func _leave_hideout() -> void:
	inside.rustle()
	player.position = inside.access
	player.set_hidden(false)
	inside = null


## Fell into the pit: black for a moment, then awake at the start again. Keys stay found.
func _on_died(_cause: StringName) -> void:
	if over or _respawning:
		return
	_respawning = true
	deaths += 1
	Sound.play(&"death", -4.0, 0.8)
	hud.fade_death("You fell")
	await get_tree().create_timer(FALL_PAUSE).timeout
	if not is_inside_tree() or over:
		return
	builder.show_around([start_point()])
	player.respawn(start_point(), _best_view())
	_respawning = false
	hud.wake()


func _finish() -> void:
	over = true
	player.frozen = true
	hud.go_quiet()


func _update_hints() -> void:
	if run.night == 1:
		if time > 5.0:
			_hint_once(&"move", "Find the keys buried in the balls. They jingle and glow. The Waking Door is on floor 3.")
		if time > 16.0:
			_hint_once(&"tools", "%s flashlight    %s jump    %s crouch    %s run    %s map" % [Controls.label(&"flashlight"),
				Controls.label(&"jump"), Controls.label(&"crouch"), Controls.label(&"run"), Controls.label(&"map")])
	if not _vent_mouth_near().is_empty():
		_hint_once(&"vent", "A vent. Crouch and walk in, or press %s. Look the way you want to crawl; hold %s to creep quietly; keep still to hide." % [Controls.label(&"interact"), Controls.label(&"crouch")])
	if _near_ladder():
		_hint_once(&"ladder", "Walk into a ladder to climb it. Look down at the top to climb back down. %s lets go." % Controls.label(&"jump"))
	if player.battery.is_low() and player.flashlight_on:
		_hint_once(&"battery", "The flashlight is dying. Switch it off for a while and it will recharge.")
	var here := HouseLayout.room_at(player.position)
	if HouseLayout.is_open(here, plan.size) and not layout.gap_in(here, plan.size).is_empty() and layout.gap_in(here, plan.size).deadly:
		_hint_once(&"gap", "A gap in the floor. There is nothing under floor 1.")


func _hint_once(id: StringName, text: String) -> void:
	if not run.hints.has(id) and not hud.is_hinting():
		run.hints[id] = true
		hud.hint(text, 7.0)


## Muffled while hiding; now and then, balls settle somewhere out of sight.
func _update_ambience(delta: float) -> void:
	Sound.muffle = 1.0 if inside else (0.5 if player.in_vent() else 0.0)
	_settle_in -= delta
	if _settle_in <= 0.0:
		_settle_in = randf_range(2.5, 9.0)
		var angle := randf() * TAU
		var spot := player.position + Vector3(cos(angle), 0.0, sin(angle)) * randf_range(5.0, 15.0)
		Sound.play_at(&"settle", spot, randf_range(-16.0, -8.0), randf() < 0.5)


## The ball colours of the room at a point, for balls thrown up there.
func _balls_at(at: Vector3) -> Array:
	var theme: Variant = layout.themes.get(HouseLayout.room_at(at))
	return HouseBuilder.LOOKS[theme].balls if theme != null else HouseBuilder.LOOKS.values()[0].balls


## Wake up facing an open doorway.
func _best_view() -> float:
	for step: Vector3i in [Vector3i(0, -1, 0), Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0)]:
		if layout.has_door(plan.start, plan.start + step, plan.size):
			return atan2(-float(step.x), -float(step.y))
	return 0.0


func _build_environment() -> void:
	var world := WorldEnvironment.new()
	world.environment = _environment
	world.camera_attributes = _eye
	add_child(world)
