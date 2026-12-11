class_name Night
extends Node3D
## One night, from waking in the house to leaving it or being caught.

signal escaped(track: EchoTrack, shadow_insight: float, shadowed: float, time: float)
signal caught(by_night: int, time: float)

const REACH := 2.6
const AIM := 0.82
const DIG_NOISE := 2.0
const QUICKEN_AT := 240.0
const QUICKEN_FULL := 480.0

const HELP_AFTER := 40.0

const OPENINGS: Array[String] = [
	"Nobody else is here tonight.\nRemember the way you take.",
	"Something is wading where you waded.",
	"The pit goes on further than it did.",
	"You have been here before. All of you.",
	"There is no far wall.",
	"Something is under the balls. It is only you.",
	"One more night. They all know the way to the door.",
]

var run: RunState
var layout: HouseLayout
var plan: NightPlan
var nav: NavGrid
var player := Player.new()
var builder := HouseBuilder.new()
var pit := BallPit.new()
var spray: BallSpray
var door := WakingDoor.new()
var hud := Hud.new()
var keys: Array[LostKey] = []
var hideouts: Dictionary[int, Hideout] = {}
var echoes: Array[Echo] = []
var visited: Dictionary[Vector2i, bool] = {}
var track := EchoTrack.new()
var time := 0.0
var shadow_insight := 0.0
var shadowed_time := 0.0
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
## Seconds a felled echo lies where it fell before the dream rebuilds it.
const ECHO_RETURN := 30.0


func setup(new_run: RunState) -> void:
	run = new_run
	layout = HouseLayout.generate(run.seed_value, run.night)
	plan = NightPlan.create(layout, run.seed_value, run.night)
	nav = NavGrid.build(layout, plan.size)
	track.night = run.night


func _ready() -> void:
	_build_environment()
	add_to_group(&"night_world")
	builder.detailed = Store.settings.detailed
	builder.flicker_on = not Store.settings.reduce_flashing
	builder.build(layout, plan.size)
	add_child(builder)
	pit.build(layout, Store.settings.detailed)
	add_child(pit)
	if Store.settings.detailed:
		spray = BallSpray.new()
		spray.build(_balls_at)
		add_child(spray)
	add_child(player)
	if Store.settings.detailed:
		player.add_dust()
	player.place(HouseLayout.spawn_point(plan.start, layout), _best_view())
	player.noise_scale = 0.6 if run.level(&"socks") else 1.0
	player.stamina_scale = 1.0 + 0.4 * run.level(&"breath")
	door.position = HouseLayout.room_origin(layout.exit_room) + Vector3(HouseLayout.ROOM / 2.0, HouseLayout.room_floor(layout.exit_room, layout), HouseBuilder.WALL)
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
	for old in run.tracks:
		var echo := Echo.new()
		echo.gentle = run.gentle
		echo.setup(old, nav, player)
		echo.caught_player.connect(_on_caught.bind(echo))
		echo.woke.connect(hud.flash_warning.bind(old.night))
		add_child(echo)
		echoes.append(echo)
	player.night = self
	hud.night = self
	add_child(hud)
	apply_settings()
	hud.announce(Echo.day_name(run.night), OPENINGS[run.night - 1] if run.night <= OPENINGS.size() else "You could have woken up.")
	Sound.set_mood(&"night")


func apply_settings() -> void:
	player.camera.fov = Store.settings.fov
	player.sensitivity = Store.settings.sensitivity
	DreamLight.adjust(_environment, Store.settings, run.level(&"cats_eyes") > 0)
	DreamLight.eye(_eye, Store.settings)


## Anyone who has gone a while without finding a key is shown the way.
func shows_key_direction() -> bool:
	return keys_left() > 0 and (run.level(&"key_sense") > 0 or time - _last_find > HELP_AFTER)


func keys_left() -> int:
	return keys.reduce(func(sum: int, c: LostKey) -> int: return sum + (0 if c.found else 1), 0)


func nearest_key() -> LostKey:
	var best: LostKey = null
	for lost_key in keys:
		if not lost_key.found and (best == null or lost_key.position.distance_to(player.position) < best.position.distance_to(player.position)):
			best = lost_key
	return best


func highest_suspicion() -> float:
	return echoes.reduce(func(top: float, e: Echo) -> float: return maxf(top, e.brain.suspicion), 0.0)


func chasers() -> int:
	return echoes.reduce(func(sum: int, e: Echo) -> int: return sum + int(e.is_awake()), 0)


## 0 to 1: how close the nearest echo is, for the heartbeat.
func nearest_pressure() -> float:
	var near := 999.0
	for e in echoes:
		if e.visible:
			near = minf(near, e.global_position.distance_to(player.position))
	return clampf(1.0 - near / 14.0, 0.0, 1.0)


func _physics_process(delta: float) -> void:
	if over:
		return
	time += delta
	visited[HouseLayout.room_at(player.position)] = true
	builder.show_around(player.position)
	var wading: Array[Vector3] = []
	for echo in echoes:
		if echo.visible and echo.position.distance_to(player.position) < 10.0:
			wading.append(echo.position)
	pit.follow(player.position, wading, delta)
	if spray:
		var stride := Vector3(player.velocity.x, 0.0, player.velocity.z)
		spray.wade(player.position, stride, stride.length(), delta)
		for echo in echoes:
			if echo.visible and echo.is_awake() and echo.position.distance_to(player.position) < 12.0:
				spray.wade(echo.position, HouseLayout.facing(echo.yaw), Echo.CHASE_SPEED, delta)
	track.record(delta, player.position, player.facing_yaw(), player.flags(), inside.id if inside else -1)
	for hideout: Hideout in hideouts.values():
		hideout.occupant = null
	var pace := 1.0 + 0.3 * clampf(inverse_lerp(QUICKEN_AT, QUICKEN_FULL, time), 0.0, 1.0)
	for echo in echoes:
		echo.pace = pace
		echo.alarm = alarm
		if echo.dead:
			echo.dead_for += delta
			if echo.dead_for >= ECHO_RETURN:
				echo.rebuild()
		elif echo.hideout >= 0 and hideouts.has(echo.hideout) and echo.brain.state == EchoBrain.State.ASLEEP:
			hideouts[echo.hideout].occupant = echo
	_update_shadowing(delta)
	_update_interaction(delta)
	_update_ambience(delta)
	_update_hints()
	if door.open and player.position.distance_to(layout.exit_point()) < 1.1:
		_finish()
		Sound.play(&"escape")
		escaped.emit(track, shadow_insight, shadowed_time, time)


func _process(_delta: float) -> void:
	if alarm and not Store.settings.reduce_flashing:
		builder.alarm_pulse = true


func _update_shadowing(delta: float) -> void:
	hud.shadowing = null
	var skilled := run.level(&"long_shadow") > 0
	for echo in echoes:
		if echo.shadowed and Perception.is_shadowing(echo.position, echo.yaw, player.position, Perception.SHADOW_REACH * (1.5 if skilled else 1.0)):
			hud.shadowing = echo
	if hud.shadowing:
		shadowed_time += delta
		shadow_insight = minf(RunState.SHADOW_CAP, shadow_insight + delta * (1.5 if skilled else 1.0))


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
	if target is LostKey:
		var lost_key: LostKey = target
		hud.prompt = "Hold %s  Dig out the key" % Controls.label(&"interact")
		if pressed:
			player.noise = maxf(player.noise, DIG_NOISE * player.noise_scale)
			if not Sound.is_playing(&"rattle"):
				Sound.play(&"rattle", -8.0)
			if lost_key.dig(delta, 1.0 + 0.4 * run.level(&"quick_hands")):
				_must_release = true
				_on_found()
		else:
			_release(lost_key)
	elif target is Hideout:
		var hideout: Hideout = target
		hud.prompt = ("%s  Hide" if hideout.occupant == null else "%s  Hide...  there are fingers round the edge") % Controls.label(&"interact")
		if pressed:
			_must_release = true
			_enter_hideout(hideout)
	elif not door.open and player.position.distance_to(layout.exit_point()) < 1.8:
		hud.prompt = "The Waking Door is locked. %d %s still to find." % [keys_left(), "key" if keys_left() == 1 else "keys"]
	else:
		hud.prompt = ""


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
	door.show_keys(keys.size() - keys_left(), keys.size())
	if keys_left() > 0:
		return
	alarm = true
	door.unlock()
	Sound.set_mood(&"alarm")
	hud.hint("The Waking Door is open. Run. They can all hear it.", 7.0)


func _enter_hideout(hideout: Hideout) -> void:
	hideout.rustle()
	# The climb is a noise of its own: a self that heard it can come and
	# weigh the hole, even when the player is out of its sight.
	player.noise = maxf(player.noise, 2.0 * player.noise_scale)
	if hideout.occupant:
		_on_caught(hideout.occupant)
		return
	inside = hideout
	var out := HouseLayout.facing(hideout.rotation.y)
	player.crouching = false
	player.set_hidden(true)
	player.position = hideout.position + out * 0.62
	player.yaw = hideout.rotation.y + PI
	player.pitch = 0.0
	for echo in echoes:
		echo.player_hid(hideout.id, hideout.access)


func _leave_hideout() -> void:
	inside.rustle()
	player.position = inside.access
	player.set_hidden(false)
	inside = null


func _on_caught(echo: Echo) -> void:
	if over:
		return
	_finish()
	player.look_towards(echo.global_position + Vector3(0, 1.55, 0))
	Sound.play(&"caught")
	caught.emit(echo.track.night, time)


func _finish() -> void:
	over = true
	player.frozen = true
	hud.go_quiet()


func _update_hints() -> void:
	if run.night == 1:
		if time > 5.0:
			_hint_once(&"move", "Find the keys buried in the balls. They jingle and glow. They unlock the Waking Door.")
		if time > 16.0:
			_hint_once(&"tools", "%s lantern    %s crouch    %s run    %s map" % [Controls.label(&"lantern"),
				Controls.label(&"crouch"), Controls.label(&"run"), Controls.label(&"map")])
	elif run.night == 2:
		if time > 5.0:
			_hint_once(&"self", "That thing was you on Monday. It wades Monday's route. Do not let it see or hear you.")
		if time > 14.0:
			_hint_once(&"map", "%s  Your map remembers the routes you took." % Controls.label(&"map"))
	for echo in echoes:
		if echo.clear_line and echo.visible and echo.position.distance_to(player.position) < 10.0:
			_hint_once(&"shadow", "Stay close behind a past self, unseen, to gain Insight.")
	if chasers() > 0:
		_hint_once(&"chase", "It is awake. Break its line of sight, then hide.")


func _hint_once(id: StringName, text: String) -> void:
	if not run.hints.has(id) and not hud.is_hinting():
		run.hints[id] = true
		hud.hint(text, 7.0)


## Muffled while hiding; now and then, balls settle somewhere out of sight.
func _update_ambience(delta: float) -> void:
	Sound.muffle = 1.0 if inside else 0.0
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
	for step: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1)]:
		if layout.has_door(plan.start, plan.start + step, plan.size):
			return atan2(-float(step.x), -float(step.y))
	return 0.0


func _build_environment() -> void:
	var world := WorldEnvironment.new()
	world.environment = _environment
	world.camera_attributes = _eye
	add_child(world)
