class_name Night
extends Node3D
## One night, from waking in the house to leaving it. Three floors over a pit
## that does not end; keys to dig out; a door on the top floor.

signal escaped(stats: NightStats)
## The Tall One caught you: who, and when.
signal caught(cause: String, stats: NightStats)

const REACH := 2.6
const AIM := 0.82
const DIG_NOISE := 2.0
const HELP_AFTER := 40.0
## Black pause after a fall, before waking again.
const FALL_PAUSE := 1.5
## Within this range of the Tall One, unseen, the night earns Insight (I2).
const NEAR_RANGE := 8.0
## Co-op send rates (S1, S2): own PLAYER_STATE at 30 Hz, MONSTER_STATE at 20 Hz.
const STATE_RATE := 1.0 / 30.0
const MONSTER_RATE := 1.0 / 20.0
## NOISE kinds carried on the wire (N4): the guest sends the kind and the spot;
## the host looks the loudness up in Player.LOUDNESS.
const NOISE_KINDS: Array[StringName] = [&"hide", &"vent", &"vent_creep", &"grate", &"jump", &"land", &"gasp", &"breath", &"flash_click", &"spray", &"slide", &"slide_kick", &"splash"]
## ACTION kinds (guest -> host, A2): dig a key free, or go into a hideout.
const ACTION_DIG := 0
const ACTION_HIDE := 1

const OPENINGS: Array[String] = [
	"Three floors tonight. The door is at the top.\nMind the gaps.",
	"The floors go on further than they did.",
	"Something under the floor is listening.",
	"You have been here before.",
	"There is no far wall. There is no bottom.",
	"Every floor is the same floor.",
	"One more night. The door is still at the top.",
]

## Waterpark openings (CR12, BR11): the same dread, different rooms.
const WATERPARK_OPENINGS: Array[String] = [
	"The water is dark and the lights are low.\nThe door is still at the top.",
	"Every pool is drained. Something else is in them.",
	"The slides go up further than they did.",
]

var run: RunState
var layout: HouseLayout
## CR12: true on even nights - the abandoned waterpark replaces the ball pit.
var waterpark := false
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
var tall := TallOne.new()
var lines: LineBook
## Set by Main: notices about the game itself, kept for the whole session.
var meta: MetaWatcher
## This night's numbers (rule M1); unit 4 fills more in HOST and GUEST.
var stats := NightStats.new()
enum Mode { SOLO, HOST, GUEST }
var mode: Mode = Mode.SOLO
## Seconds since waking, for the catch grace after a respawn (C2).
var _awake_for := 0.0
var _was_state := MonsterBrain.State.ROAM
var _was_climbing := false
var _was_in_vent := false
var _greeted := false
var _caught := false

var _environment := Environment.new()
var _eye := CameraAttributesPractical.new()
var _must_release := false
var _last_find := 0.0
var _settle_in := 3.0
var _route_in := 0.0
var _respawning := false
## CR9 (I4-I6): the last spot this player stood on that is walkable and not over
## a gap. Co-op falls and corrections wake here.
var last_safe := Vector3.INF

## Co-op (unit 4). Main sets `session` (and `coop_spawn` for the guest) before
## add_child in HOST and GUEST modes; in SOLO all of this stays null (G1).
var session: NetSession
var world := WorldSync.new()
var partner: Partner
var move_check := MoveCheck.new()
## The guest's spawn point, from NIGHT_START (GUEST only).
var coop_spawn := Vector3.INF
## The guest's latest legal state, as the host sees it (HOST only).
var _guest_pos := Vector3.INF
var _guest_yaw := 0.0
var _guest_pitch := 0.0
var _guest_flags := 0
var _guest_hideout_id := -1
var _guest_hideout_pos := Vector3.INF
var _guest_awake_for := 0.0
## I3: when the guest's run of impossible moves began (night time), or -1.
var _guest_bad_since := -1.0
## Seconds of nothing but impossible guest moves before a correction (I3).
const SNAP_AFTER := 1.5
## The guest's view of the Tall One (GUEST only): rendered from MONSTER_STATE.
var _monster_interp := Interpolator.new()
var _monster_latest := -1.0
var _guest_monster_state := MonsterBrain.State.ROAM
## The guest's own transient Lucidity count (W1: its save is never touched).
var _guest_lucidity := 0
var _caught_ids: Dictionary = {}
var _state_in := 0.0
var _monster_in := 0.0


func setup(new_run: RunState, new_mode: Mode = Mode.SOLO) -> void:
	run = new_run
	mode = new_mode
	layout = HouseLayout.generate(run.seed_value, run.night)
	waterpark = layout.kind == HouseLayout.WATERPARK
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
	# Waterpark nights have no ball pit or spray; dark water covers the rooms instead (BR8).
	if not waterpark:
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
		hideout.setup(piece, HouseBuilder.looks_for(layout)[layout.themes[HouseLayout.room_at(piece.pos)]])
		# HD4: a hideout it has checked before shows fingers for the week.
		hideout.checked = run.memory.was_checked(hideout.id)
		add_child(hideout)
		hideouts[hideout.id] = hideout
	tall.setup(nav, layout, run.memory, run.gentle, run.seed_value * 31 + run.night)
	if mode == Mode.GUEST:
		# A1: the guest never simulates the Tall One; it renders MONSTER_STATE.
		tall.remote = true
	add_child(tall)
	lines = LineBook.new(run.seed_value + run.night)
	lines.gentle = run.gentle
	lines.used = run.memory.lines_used
	tall.caught_player.connect(_on_caught_player)
	tall.hideout_checking.connect(_on_hideout_checking)
	if mode == Mode.GUEST:
		# A2: the guest's noises go to the host, not to a local Tall One.
		player.noise_made.connect(_on_guest_noise)
	else:
		player.noise_made.connect(func(kind: StringName, at: Vector3, loudness: float) -> void: tall.hear(0, kind, at, loudness))
	if meta:
		meta.night_started()
	_setup_coop()
	player.night = self
	hud.night = self
	add_child(hud)
	apply_settings()
	var opening: String
	if waterpark:
		opening = WATERPARK_OPENINGS[(run.night / 2 - 1) % WATERPARK_OPENINGS.size()]
	else:
		opening = OPENINGS[run.night - 1] if run.night <= OPENINGS.size() else "You could have woken up."
	hud.announce(Days.day_name(run.night), opening)
	Sound.set_mood(&"night")


## Two spawn points in the start room for a co-op night: the host's own and one
## offset for the guest, both walkable. Main sends them in NIGHT_START (C6).
static func coop_spawns(seed_value: int, night_number: int) -> Array[Vector3]:
	var layout := HouseLayout.generate(seed_value, night_number)
	var plan := NightPlan.create(layout, seed_value, night_number)
	var nav := NavGraph.build(layout, plan.size)
	var first := HouseLayout.spawn_point(plan.start)
	for offset: Vector3 in [Vector3(-2.2, 0, 0), Vector3(2.2, 0, 0), Vector3(0, 0, -2.2), Vector3(0, 0, 2.2)]:
		var spot := first + offset
		if nav.is_free(spot):
			return [first, spot]
	return [first, first]


func start_point() -> Vector3:
	if mode == Mode.GUEST and coop_spawn != Vector3.INF:
		return coop_spawn
	return HouseLayout.spawn_point(plan.start)


func apply_settings() -> void:
	player.camera.fov = Store.settings.fov
	player.sensitivity = Store.settings.sensitivity
	player.flashlight.calm = Store.settings.reduce_flashing
	DreamLight.adjust(_environment, Store.settings, run.level(&"cats_eyes") > 0)
	DreamLight.eye(_eye, Store.settings)


## Co-op wiring (unit 4): the shared world, the partner body and the network
## messages. Main has set `session` (and `coop_spawn` for the guest) before
## add_child; in SOLO this does nothing (G1).
func _setup_coop() -> void:
	if mode == Mode.SOLO or session == null:
		return
	world.setup(run.seed_value, run.night, [WorldSync.PLAYER_HOST, WorldSync.PLAYER_GUEST])
	if mode == Mode.HOST:
		world.session = session
		_guest_lucidity = 0
	else:
		_guest_lucidity = run.lucidity
	partner = Partner.new()
	partner.setup(&"Guest" if mode == Mode.HOST else &"Host")
	add_child(partner)
	session.message.connect(_on_net_message)
	_state_in = STATE_RATE
	_monster_in = MONSTER_RATE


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


## How sure the Tall One is of you: the eye on the Hud. The guest has no local
## brain (A1), so it reads the pressure off the monster's broadcast state.
func highest_suspicion() -> float:
	if mode == Mode.GUEST:
		return 1.0 if _guest_monster_state in [MonsterBrain.State.CHASE, MonsterBrain.State.CUT_OFF] else 0.0
	return tall.brain.alert if tall.present else 0.0


func chasers() -> int:
	if mode == Mode.GUEST:
		return 1 if _guest_monster_state in [MonsterBrain.State.CHASE, MonsterBrain.State.CUT_OFF] else 0
	return 1 if tall.present and tall.brain.state in [MonsterBrain.State.CHASE, MonsterBrain.State.CUT_OFF] else 0


func nearest_pressure() -> float:
	if mode == Mode.GUEST:
		if not tall.present:
			return 0.0
		var close := 1.0 - clampf(player.position.distance_to(tall.position) / 20.0, 0.0, 1.0)
		var hunting := 1.0 if _guest_monster_state in [MonsterBrain.State.CHASE, MonsterBrain.State.CUT_OFF] else 0.5
		return clampf(close * hunting, 0.0, 1.0)
	return tall.pressure_on(player.position)


func _physics_process(delta: float) -> void:
	if over:
		return
	time += delta
	stats.time = time
	if not player.falling and not _respawning:
		visited[HouseLayout.room_at(player.position)] = true
	builder.show_around([player.position])
	var level := HouseLayout.level_at(player.position.y)
	if not waterpark:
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
	_note_safe_spot()
	_awake_for += delta
	if mode == Mode.HOST:
		_guest_awake_for += delta
	_update_unseen_near(delta)
	if mode == Mode.GUEST:
		_update_monster_remote(delta)
	else:
		_update_monster()
	_update_coop_net(delta)
	_update_interaction(delta)
	_update_ambience(delta)
	_update_hints()
	if door.open and mode != Mode.GUEST:
		# A5: the night is won when both players reach the door; the host decides.
		var at_door := player.position.distance_to(layout.exit_point()) < 1.1
		if mode == Mode.HOST:
			if at_door and _guest_at_door():
				_win_night()
		elif at_door:
			_finish()
			stats.escaped = true
			stats.keys = keys_found()
			stats.deaths = deaths
			tall.log.note(0, time, &"escaped", player.position)
			run.memory.learn(tall.log, true)
			Sound.play(&"escape")
			escaped.emit(stats)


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
		hud.prompt = "It is in the vent with you" if tall.shares_duct(player.position) else ("Hidden in the vent" if player.vent_hidden() else "")
		return
	if player.in_slide():
		# Stuck at the clog (CR14 S4): kick through, or climb back out.
		hud.prompt = "Stuck.  Hold %s  Kick through    Hold %s  Climb back" % [Controls.label(&"move_forward"), Controls.label(&"move_back")] if player.stuck else ""
		return
	var chute := _slide_mouth_near()
	if not chute.is_empty() and target == null:
		hud.prompt = "%s  Slide%s" % [Controls.label(&"interact"), "  (out of order)" if chute.kind == WaterHall.BROKEN else ""]
		if pressed:
			_must_release = true
			player.enter_slide(chute)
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
				_on_found(keys.find(lost_key))
		else:
			_release(lost_key)
	elif target is Hideout:
		# HD4: a hideout it has checked before says so.
		hud.prompt = "%s  Hide (it checked here before)" % Controls.label(&"interact") if target.checked else "%s  Hide" % Controls.label(&"interact")
		if pressed:
			_must_release = true
			_enter_hideout(target)
	elif player.climbing:
		hud.prompt = "%s  Let go" % Controls.label(&"jump")
	elif _near_ladder():
		hud.prompt = "Walk into it to climb"
	elif not door.open and player.position.distance_to(layout.exit_point()) < 1.8:
		hud.prompt = "The Waking Door is locked. %d %s still to find." % [keys_left(), "key" if keys_left() == 1 else "keys"]
	elif mode == Mode.GUEST and door.open and player.position.distance_to(layout.exit_point()) < 1.8:
		# A5: the host decides the win; the guest waits at the door.
		hud.prompt = "The Waking Door is open. Wait for your friend."
	else:
		hud.prompt = ""


## A vent mouth you are standing at: {vent, at_start, mouth, grate}, or {}.
## The slide whose mouth you are standing at (CR14 S1), or {}.
func _slide_mouth_near() -> Dictionary:
	for slide in layout.slides:
		var at := WaterHall.mouth(slide)
		if Vector2(player.position.x - at.x, player.position.z - at.z).length() < 1.3 and absf(player.position.y - at.y) < 0.6:
			return slide
	return {}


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


func _on_found(key_index: int) -> void:
	_last_find = time
	stats.keys = keys_found()
	if mode == Mode.GUEST:
		# A4: the guest dug it; the host marks it and decides the door. The guest
		# waits for the KEY_FOUND and DOOR_OPEN EVENTs.
		if session != null and session.state == NetSession.State.CONNECTED:
			session.send(Protocol.Kind.ACTION, [ACTION_DIG, key_index])
		hud.pulse_keys()
		door.show_keys(keys_found(), keys.size())
		return
	if mode != Mode.SOLO:
		world.mark_key_found(key_index)
		world.broadcast(WorldSync.Event.KEY_FOUND, key_index)
	tall.log.note(0, time, &"key", player.position)
	hud.pulse_keys()
	door.show_keys(keys_found(), keys.size())
	if keys_left() > 0:
		return
	if mode != Mode.SOLO:
		world.open_door()
		world.broadcast(WorldSync.Event.DOOR_OPEN, 0)
	alarm = true
	door.unlock()
	Sound.set_mood(&"alarm")
	hud.hint("The Waking Door is open, up on floor 3. Run.", 7.0)


func _enter_hideout(hideout: Hideout) -> void:
	hideout.rustle()
	player.noise = maxf(player.noise, 2.0 * player.noise_scale)
	player.noise_made.emit(&"hide", hideout.position, 3.5 * player.noise_scale)
	if mode == Mode.GUEST and session != null and session.state == NetSession.State.CONNECTED:
		# The host's Tall One checks this hideout when the guest is inside it.
		session.send(Protocol.Kind.ACTION, [ACTION_HIDE, hideout.id])
	inside = hideout
	tall.log.note(0, time, &"hid", hideout.position, hideout.id)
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


## The Tall One is at a hideout's hole: it breathes there, and its fingers
## stay on the rim for the week (HD2, HD4).
func _on_hideout_checking(hideout_id: int) -> void:
	var hideout: Hideout = hideouts.get(hideout_id)
	if hideout == null:
		return
	hideout.checked = true
	hideout.breathing = true
	if inside == hideout:
		hud.flash_warning("It knows you are in here.")
	get_tree().create_timer(TallOne.CHECK_TIME + 1.0).timeout.connect(func() -> void: hideout.breathing = false)


## Fell into the pit: black for a moment, then awake again. Keys stay found.
## Solo wakes at the start; in co-op, at your own last safe spot (CR9, I5).
func _on_died(_cause: StringName) -> void:
	if over or _respawning:
		return
	_respawning = true
	deaths += 1
	stats.deaths = deaths
	tall.log.note(_own_player_id(), time, &"fell", player.position)
	Sound.play(&"death", -4.0, 0.8)
	hud.fade_death("You fell into the dark water" if waterpark else "You fell")
	await get_tree().create_timer(FALL_PAUSE).timeout
	if not is_inside_tree() or over:
		return
	var point := start_point()
	if mode != Mode.SOLO:
		point = _wake_point(Vector3.INF)  # I5: your own last safe spot
	builder.show_around([point])
	player.respawn(point, _best_view())
	_awake_for = 0.0
	_respawning = false
	hud.wake()
	_say(&"fall", {"count": deaths})


## Time spent within 8 m of the Tall One while it does not see you (rule I2).
## The guest has no local brain (A1), so it does not earn this.
func _update_unseen_near(delta: float) -> void:
	if mode == Mode.GUEST or not tall.present or over:
		return
	if player.position.distance_to(tall.position) <= NEAR_RANGE and not tall.sees_player:
		stats.unseen_near += delta


## Tells the Tall One where everyone is, notes what they do, and lets it speak.
func _update_monster() -> void:
	var hideout_pos := inside.position if inside else Vector3.INF
	var targets := {0: {"pos": player.position, "eye": player.eye_position(), "flags": player.flags(), "yaw": player.yaw,
		"beam": player.flashlight.beam() if player.flashlight.lit else {}, "hideout_pos": hideout_pos,
		"hideout_id": inside.id if inside else -1, "grace": maxf(0.0, TallOne.GRACE - _awake_for)}}
	if mode == Mode.HOST and _guest_pos != Vector3.INF:
		# The guest, as the host's Tall One senses it from its PLAYER_STATE (A1).
		targets[WorldSync.PLAYER_GUEST] = {"pos": _guest_pos, "eye": _guest_eye(), "flags": _guest_flags, "yaw": _guest_yaw,
			"beam": _guest_beam(), "hideout_pos": _guest_hideout_pos, "hideout_id": _guest_hideout_id,
			"grace": maxf(0.0, TallOne.GRACE - _guest_awake_for)}
	tall.set_targets(targets)
	if player.climbing and not _was_climbing:
		tall.log.note(0, time, &"climbed", player.position, player.climbing.link.id)
	_was_climbing = player.climbing != null
	if player.in_vent() and not _was_in_vent:
		tall.log.note(0, time, &"vent", player.position, 1000 + int(player.vent.id))
	_was_in_vent = player.in_vent()
	if not tall.present:
		return
	if not _greeted:
		_greeted = true
		_say(&"greet", {"floor": HouseLayout.level_at(player.position.y) + 1, "count": keys_left()}, true)
		return
	var state := tall.brain.state
	if state != _was_state:
		match state:
			MonsterBrain.State.INVESTIGATE:
				var room := HouseLayout.room_at(tall.brain.goal) if tall.brain.goal != Vector3.INF else HouseLayout.room_at(player.position)
				_say(&"heard", {"room": layout.themes.get(room, &"dark"), "floor": room.z + 1})
			MonsterBrain.State.CHASE, MonsterBrain.State.STALK:
				_say(&"seen", {})
			MonsterBrain.State.SEARCH:
				if _was_state in [MonsterBrain.State.CHASE, MonsterBrain.State.CUT_OFF]:
					_say(&"lost", {"floor": HouseLayout.level_at(player.position.y) + 1})
		_was_state = state
	var here := HouseLayout.room_at(player.position)
	if run.memory.room_heat.get(here, 0.0) > 6.0 and tall.position.distance_to(player.position) < 16.0:
		_say(&"memory", {"room": layout.themes.get(here, &"dark"), "floor": here.z + 1, "count": run.memory.nights_learned})
	if player.flashlight.lit and tall.brain.state == MonsterBrain.State.INVESTIGATE and run.memory.flashlight_share > 0.6:
		_say(&"flashlight", {})
	if meta:
		var notice := meta.take(time)
		if notice != &"":
			for line: Array in LineBook.LINES:
				if StringName(line[0]) == notice:
					hud.glitch()
					_speak(line[2])


## The guest's view of the Tall One (A3, S2): rendered from MONSTER_STATE, eased
## through the Interpolator so the stride stays smooth, and with the same lines
## the host hears - the wire carries no strings, so the guest says its own from
## the state transitions (S32, re-checked in coop_smoke).
func _update_monster_remote(delta: float) -> void:
	if not tall.present or over:
		return
	# Ease the position toward the newest state, a beat behind (S3, S50).
	if _monster_interp.has_states():
		var before := tall.position
		var state: Dictionary = _monster_interp.sample(_monster_latest - Interpolator.BUFFER)
		if not state.is_empty():
			tall.position = state.pos
			tall.yaw = state.yaw
			tall.rotation.y = tall.yaw
			tall.body.moved = tall.position.distance_to(before)
	tall.body.focus_point = _monster_focus()
	tall.fold()
	if not _greeted:
		_greeted = true
		_say(&"greet", {"floor": HouseLayout.level_at(player.position.y) + 1, "count": keys_left()}, true)
		return
	var state_now := _guest_monster_state
	if state_now != _was_state:
		match state_now:
			MonsterBrain.State.INVESTIGATE:
				_say(&"heard", {"room": layout.themes.get(HouseLayout.room_at(tall.position), &"dark"), "floor": HouseLayout.level_at(tall.position.y) + 1})
			MonsterBrain.State.CHASE, MonsterBrain.State.STALK:
				# The Screamer's scream comes from the host's state change too (CR16).
				if state_now == MonsterBrain.State.CHASE and _was_state != MonsterBrain.State.CUT_OFF and tall.body.kind == &"screamer":
					Sound.play_at(&"wail", tall.head_position(), 0.0)
				_say(&"seen", {})
			MonsterBrain.State.SEARCH:
				if _was_state in [MonsterBrain.State.CHASE, MonsterBrain.State.CUT_OFF]:
					_say(&"lost", {"floor": HouseLayout.level_at(player.position.y) + 1})
		_was_state = state_now
	if meta:
		var notice := meta.take(time)
		if notice != &"":
			for line: Array in LineBook.LINES:
				if StringName(line[0]) == notice:
					hud.glitch()
					_speak(line[2])


## Co-op streams (unit 4): own PLAYER_STATE at 30 Hz on both sides; the host adds
## MONSTER_STATE at 20 Hz once the Tall One has arrived (S1, S2).
func _update_coop_net(delta: float) -> void:
	if session == null or session.state != NetSession.State.CONNECTED:
		return
	_state_in -= delta
	if _state_in <= 0.0:
		_state_in = STATE_RATE
		var st := player.state()
		session.send(Protocol.Kind.PLAYER_STATE, [time, st.pos, st.yaw, st.pitch, st.flags, PersonBody.anim_id(st.anim), st.battery])
	if mode == Mode.HOST and tall.present:
		_monster_in -= delta
		if _monster_in <= 0.0:
			_monster_in = MONSTER_RATE
			session.send(Protocol.Kind.MONSTER_STATE, [time, tall.position, tall.yaw, int(tall.brain.state) | (tall.body.pose_code() << 4), tall.body.mouth])


## Says a line from a category, if it is time to talk.
func _say(category: StringName, facts: Dictionary, force := false) -> void:
	_speak(lines.next_line(category, facts, time, force))


func _speak(text: String) -> void:
	if text == "" or _caught:
		return
	var near := 1.0 - clampf(tall.position.distance_to(player.position) / 30.0, 0.0, 1.0)
	Voice.say(text, near, run.gentle, tall.head_position())
	hud.subtitle(text, Voice.hold(text))


## Caught: the jumpscare, then the night is lost (it learns from it too).
## Solo ends the night on a catch. In co-op the night goes on unless both are
## caught at once (R4), and the caught player wakes where they were after
## CAUGHT_RESPAWN (R1, CR9 I6).
func _on_caught_player(player_id: int) -> void:
	if mode == Mode.SOLO:
		_on_solo_caught()
		return
	# HOST: the guest's catch arrives here too (the guest's Tall One is remote).
	if over or _caught_ids.has(player_id):
		return
	_caught_ids[player_id] = true
	stats.catches += 1
	stats.keys = keys_found()
	stats.deaths = deaths
	world.mark_caught(player_id)
	world.broadcast(WorldSync.Event.CAUGHT, player_id)
	if player_id == WorldSync.PLAYER_HOST:
		# The host's own jumpscare; the guest sees its catch as an EVENT.
		_caught = true
		if inside:
			_leave_hideout()
		player.frozen = true
		hud.go_quiet()
		hud.visible = false
		tall.visible = false
		var scare := Jumpscare.new()
		add_child(scare)
		scare.play(player.camera, run.gentle, Store.settings.reduce_flashing, tall.body.kind)
		await scare.finished
		if not is_inside_tree() or over:
			return
		_caught = false
		tall.visible = tall.present
	if CoopRules.is_night_lost(world.players_view(_coop_positions())):
		# R4: both caught at once - the night is lost, and it learns from it.
		_finish()
		run.memory.learn(tall.log, false)
		world.broadcast(WorldSync.Event.NIGHT_LOST, 0)
		caught.emit(tall.body.display_name(), stats)
		return
	_schedule_respawn(player_id)


func _on_solo_caught() -> void:
	if over or _caught or _respawning:
		return
	_caught = true
	if inside:
		_leave_hideout()
	player.frozen = true
	hud.go_quiet()
	hud.visible = false
	tall.visible = false
	run.memory.learn(tall.log, false)
	stats.catches += 1
	stats.keys = keys_found()
	stats.deaths = deaths
	var scare := Jumpscare.new()
	add_child(scare)
	scare.play(player.camera, run.gentle, Store.settings.reduce_flashing, tall.body.kind)
	await scare.finished
	_finish()
	caught.emit(tall.body.display_name(), stats)


## R1 (CR9, I6): the caught player wakes where they were, after CAUGHT_RESPAWN.
func _schedule_respawn(player_id: int) -> void:
	get_tree().create_timer(CoopRules.CAUGHT_RESPAWN).timeout.connect(func() -> void: _respawn_player(player_id))


func _respawn_player(player_id: int) -> void:
	if over or not is_inside_tree():
		return
	world.mark_respawn(player_id)
	world.broadcast(WorldSync.Event.RESPAWN, player_id)
	if player_id != WorldSync.PLAYER_HOST:
		return  # the guest wakes on its own machine, from the RESPAWN EVENT
	_caught_ids.erase(player_id)
	_awake_for = 0.0
	var point := _wake_point(player.position)  # I6: where you were caught
	builder.show_around([point])
	player.respawn(point, _best_view())
	hud.visible = true
	hud.wake()
	tall.visible = tall.present


func _finish() -> void:
	over = true
	player.frozen = true
	hud.go_quiet()


# --- Co-op (unit 4) -----------------------------------------------------------

## Network messages this night cares about. The lobby kinds (LOBBY_STATE, PAD,
## NIGHT_START, MORNING, BYE) belong to Main and the title screen.
func _on_net_message(kind: int, fields: Array) -> void:
	match kind:
		Protocol.Kind.PLAYER_STATE:
			_on_player_state(fields)
		Protocol.Kind.MONSTER_STATE:
			_on_monster_state(fields)
		Protocol.Kind.ACTION:
			_on_action(fields)
		Protocol.Kind.NOISE:
			_on_noise(fields)
		Protocol.Kind.EVENT:
			_on_event(fields)


## A PLAYER_STATE from the other side (S46): both dreamers render each other.
## The host checks the guest's state against the world (N5) and folds it into the
## partner body and the Tall One's targets; the guest renders the host's state
## as it arrives - the host is authoritative (A1), so the guest never checks it.
func _on_player_state(fields: Array) -> void:
	if partner == null:
		return
	var t := float(fields[0])
	var pos: Vector3 = fields[1]
	var yaw := float(fields[2])
	var pitch := float(fields[3])
	var flags := int(fields[4])
	if mode == Mode.GUEST:
		# The host's body, rendered from its PLAYER_STATE (A1: no local check).
		partner.push_state(t, pos, yaw, pitch, flags, int(fields[5]), float(fields[6]))
		return
	if mode != Mode.HOST:
		return
	if (flags & Player.WOKE_FLAG) != 0:
		move_check.reset()  # I7: the guest woke somewhere new; a fresh baseline
	var st := {"pos": pos, "yaw": yaw, "pitch": pitch, "flags": flags}
	var verdict := move_check.judge(st, t, nav, _wall_ok)
	if verdict == MoveCheck.Verdict.DROP:
		return  # I1: late or repeated; nothing wrong
	if verdict == MoveCheck.Verdict.REJECT:
		# I3: ignore one impossible move; correct only a run of them.
		if _guest_bad_since < 0.0:
			_guest_bad_since = time
		elif time - _guest_bad_since >= SNAP_AFTER:
			_guest_bad_since = -1.0
			move_check.reset()
			world.broadcast(WorldSync.Event.SNAP_BACK, WorldSync.PLAYER_GUEST)
		return
	_guest_bad_since = -1.0
	_guest_pos = pos
	_guest_yaw = yaw
	_guest_pitch = pitch
	_guest_flags = flags
	partner.push_state(t, pos, yaw, pitch, flags, int(fields[5]), float(fields[6]))


## The guest renders the Tall One from the host's broadcast (A3, S2).
func _on_monster_state(fields: Array) -> void:
	if mode != Mode.GUEST:
		return
	var pos: Vector3 = fields[1]
	var yaw := float(fields[2])
	_monster_interp.push({"pos": pos, "yaw": yaw}, float(fields[0]))
	_monster_latest = maxf(_monster_latest, float(fields[0]))
	tall.position = pos
	tall.yaw = yaw
	tall.rotation.y = yaw
	tall.present = true
	tall.visible = true
	_guest_monster_state = int(fields[3]) & 15
	tall.body.apply_pose_code(int(fields[3]) >> 4)
	tall.body.mouth = float(fields[4])


## Who the guest's Tall One looks at: the nearer of the two players while it
## hunts, nobody otherwise.
func _monster_focus() -> Vector3:
	if _guest_monster_state not in [MonsterBrain.State.CHASE, MonsterBrain.State.CUT_OFF, MonsterBrain.State.STALK, MonsterBrain.State.FROZEN]:
		return Vector3.INF
	var eye := player.camera.global_position
	if partner != null and partner.global_position.distance_to(tall.position) < player.global_position.distance_to(tall.position):
		eye = partner.global_position + Vector3(0, 1.6, 0)
	return eye


## The guest's actions (A2, A4): dig a key free, or go into a hideout.
func _on_action(fields: Array) -> void:
	if mode != Mode.HOST:
		return
	match int(fields[0]):
		ACTION_DIG:
			var index := int(fields[1])
			if index >= 0 and index < keys.size() and not keys[index].found:
				keys[index].mark_found()
				world.mark_key_found(index)
				world.broadcast(WorldSync.Event.KEY_FOUND, index)
				_last_find = time
				stats.keys = keys_found()
				hud.pulse_keys()
				door.show_keys(keys_found(), keys.size())
				if keys_left() == 0:
					world.open_door()
					world.broadcast(WorldSync.Event.DOOR_OPEN, 0)
					alarm = true
					door.unlock()
					Sound.set_mood(&"alarm")
					hud.hint("The Waking Door is open, up on floor 3. Run.", 7.0)
		ACTION_HIDE:
			var hideout_id := int(fields[1])
			_guest_hideout_id = hideout_id
			var hideout: Hideout = hideouts.get(hideout_id)
			_guest_hideout_pos = hideout.position if hideout != null else Vector3.INF


## A noise the guest made (A2): the Tall One hears it from player 1.
func _on_noise(fields: Array) -> void:
	if mode != Mode.HOST:
		return
	var index := int(fields[0])
	if index < 0 or index >= NOISE_KINDS.size():
		return
	var kind := NOISE_KINDS[index]
	tall.hear(WorldSync.PLAYER_GUEST, kind, fields[1], float(Player.LOUDNESS.get(kind, 2.0)))


## The guest's own noises go to the host (A2), not to a local Tall One.
func _on_guest_noise(kind: StringName, at: Vector3, _loudness: float) -> void:
	if session == null or session.state != NetSession.State.CONNECTED:
		return
	var index := NOISE_KINDS.find(kind)
	if index >= 0:
		session.send(Protocol.Kind.NOISE, [index, at])


## The host's EVENTs (A3): shared world, catches, respawns, the door, the win.
func _on_event(fields: Array) -> void:
	if mode != Mode.GUEST:
		return
	var kind := int(fields[0])
	var data := int(fields[1])
	world.apply(kind, data)
	match kind:
		WorldSync.Event.KEY_FOUND:
			if data >= 0 and data < keys.size():
				keys[data].mark_found()
				_last_find = time
				stats.keys = keys_found()
				hud.pulse_keys()
				door.show_keys(keys_found(), keys.size())
		WorldSync.Event.DOOR_OPEN:
			alarm = true
			door.unlock()
			Sound.set_mood(&"alarm")
			hud.hint("The Waking Door is open, up on floor 3. Run.", 7.0)
		WorldSync.Event.CAUGHT:
			if data == WorldSync.PLAYER_GUEST:
				_on_guest_caught()
		WorldSync.Event.RESPAWN:
			if data == WorldSync.PLAYER_GUEST:
				_on_guest_respawn()
		WorldSync.Event.NIGHT_WON:
			_on_night_won_guest()
		WorldSync.Event.NIGHT_LOST:
			_on_night_lost_guest()
		WorldSync.Event.SNAP_BACK:
			_on_snap_back()


## The guest was caught (R1): the jumpscare, then the night goes on - the host
## wakes the guest next to them with a RESPAWN EVENT. The guest's own Lucidity
## count is transient (W1: its save is never touched).
func _on_guest_caught() -> void:
	if over or _caught or _respawning:
		return
	_caught = true
	_guest_lucidity = maxi(0, _guest_lucidity - 1)
	if inside:
		_leave_hideout()
	player.frozen = true
	hud.go_quiet()
	hud.visible = false
	tall.visible = false
	stats.catches += 1
	stats.keys = keys_found()
	stats.deaths = deaths
	var scare := Jumpscare.new()
	add_child(scare)
	scare.play(player.camera, run.gentle, Store.settings.reduce_flashing, tall.body.kind)
	await scare.finished
	if is_inside_tree() and not over:
		_caught = false


## The guest wakes after a catch (R1, CR9 I6): where it was caught.
func _on_guest_respawn() -> void:
	if over:
		return
	_caught = false
	_awake_for = 0.0
	var point := _wake_point(player.position)
	builder.show_around([point])
	player.respawn(point, _best_view())
	hud.visible = true
	hud.wake()
	tall.visible = tall.present


## N5 (CR9, I4): the guest's moves stayed impossible; it is put back at its own
## last safe spot, never next to the host.
func _on_snap_back() -> void:
	if over or _caught or _respawning:
		return
	var point := _wake_point(Vector3.INF)
	builder.show_around([point])
	player.respawn(point, _best_view())
	_awake_for = 0.0


## A5: the night is won when both players reach the door; the host decides.
func _win_night() -> void:
	stats.escaped = true
	stats.keys = keys_found()
	stats.deaths = deaths
	world.mark_escaped(WorldSync.PLAYER_HOST)
	world.mark_escaped(WorldSync.PLAYER_GUEST)
	world.broadcast(WorldSync.Event.NIGHT_WON, 0)
	tall.log.note(0, time, &"escaped", player.position)
	run.memory.learn(tall.log, true)
	Sound.play(&"escape")
	_finish()
	escaped.emit(stats)


func _guest_at_door() -> bool:
	return _guest_pos != Vector3.INF and _guest_pos.distance_to(layout.exit_point()) < 1.1


## The night is won for both; the host decided it (A5).
func _on_night_won_guest() -> void:
	if over:
		return
	_finish()
	stats.escaped = true
	stats.keys = keys_found()
	stats.deaths = deaths
	escaped.emit(stats)


## R4: both caught at once - the night is lost. The host decides what comes
## next: a new NIGHT_START, or the week is over. The guest's Main hears it as a
## catch too, so it knows the night is over and waits for the host's next
## NIGHT_START (S48: the week is the host's).
func _on_night_lost_guest() -> void:
	if over:
		return
	_finish()
	stats.catches += 1
	stats.keys = keys_found()
	stats.deaths = deaths
	hud.hint("%s caught you both. The night is lost." % tall.body.display_name(), 6.0)
	caught.emit(tall.body.display_name(), stats)


func _own_player_id() -> int:
	return WorldSync.PLAYER_GUEST if mode == Mode.GUEST else WorldSync.PLAYER_HOST


## Where both players stand, for CoopRules' respawn and loss checks (R1-R4).
func _coop_positions() -> Dictionary:
	if mode == Mode.HOST:
		return {WorldSync.PLAYER_HOST: player.position, WorldSync.PLAYER_GUEST: _guest_pos if _guest_pos != Vector3.INF else start_point()}
	# The Partner node itself never moves - the body inside it does - so the
	# rendered spot is `body.position`, not the node's.
	var partner_pos := partner.body.position if partner != null and partner.interp.has_states() else start_point()
	return {WorldSync.PLAYER_HOST: partner_pos, WorldSync.PLAYER_GUEST: player.position}


## Where this player wakes in co-op (CR9, I4-I6): `spot` if safe, else the last
## safe spot, else the night's start.
func _wake_point(spot: Vector3) -> Vector3:
	return CoopRules.wake_point(spot, last_safe, start_point(), _is_safe_spot)


func _is_safe_spot(at: Vector3) -> bool:
	return nav.is_free(at) and not nav.is_over_gap(at)


## Remember the last walkable floor this player stood on (I4, I5).
func _note_safe_spot() -> void:
	if player.falling or _respawning or _caught or player.climbing != null or not player.is_on_floor():
		return
	if player.in_vent() or inside != null:
		return
	if _is_safe_spot(player.position):
		last_safe = player.position


## N5's wall check for the guest: the walk grid, plus every space a player can
## legitimately be in. Vents, ladders, nets, ramps, gaps, hideouts, the tops of
## standable furniture and the inside of crouch-through pieces are all blocked
## cells on the route grid (the grid is for the Tall One's routes, not for
## legality), so is_free alone would snap back real co-op movement.
func _wall_ok(at: Vector3) -> bool:
	if nav.is_free(at):
		return true
	if not layout.slide_at(at + Vector3(0, Player.RIDE_LOW, 0), 1.2).is_empty():
		return true  # riding a slide (CR14 C1)
	if at.y < HouseLayout.floor_y(0) - 0.5:
		return true  # falling into the pit; the fall kills and respawns anyway
	var room := HouseLayout.room_at(at)
	if not HouseLayout.is_open(room, plan.size):
		return false
	var origin := HouseLayout.room_origin(room)
	var flat := Vector2(at.x - origin.x, at.z - origin.z)
	for rect in layout.vent_rects(room, plan.size):
		if Rect2(rect.position, rect.size).grow(0.8).has_point(flat):
			return true
	var gap: Dictionary = layout.gap_in(room, plan.size)
	if not gap.is_empty() and (gap.rect as Rect2).grow(0.8).has_point(flat):
		return true
	for hideout: Hideout in hideouts.values():
		if hideout.room == room and Vector2(at.x - hideout.position.x, at.z - hideout.position.z).length() < 1.6:
			return true
	for link in nav.links():
		if _near_link(at, link):
			return true
	for piece: Dictionary in layout.furniture[room]:
		if _on_piece(at, origin, flat, piece):
			return true
	return false


## On a ladder, net or ramp: within reach of the link's line.
func _near_link(at: Vector3, link: Dictionary) -> bool:
	var a: Vector3 = link.a
	var ab: Vector3 = link.b - a
	var t := clampf((at - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
	return (a + ab * t).distance_to(at) < 1.8


## Standing or mantled on a standable piece, or crouched through one.
func _on_piece(at: Vector3, origin: Vector3, flat: Vector2, piece: Dictionary) -> bool:
	var half := Vector2(piece.size.x, piece.size.z) / 2.0 + Vector2(0.3, 0.3)
	var box := Rect2(Vector2(piece.pos.x - origin.x, piece.pos.z - origin.z) - half, half * 2.0)
	if not box.has_point(flat):
		return false
	if bool(piece.standable) and at.y >= piece.pos.y + piece.size.y - 0.4:
		return true
	if bool(piece.crouch) and at.y <= piece.pos.y + piece.size.y:
		return true
	return false


## The guest's eye and beam as the host's Tall One senses them, from the
## PLAYER_STATE flags (the wire carries no beam, N4).
func _guest_eye() -> Vector3:
	var height := Player.STAND_EYE
	if (_guest_flags & Player.VENT_FLAG) != 0:
		height = Player.CRAWL_EYE
	elif (_guest_flags & Player.CROUCH_FLAG) != 0:
		height = Player.CROUCH_EYE
	return _guest_pos + Vector3(0, height, 0)


func _guest_beam() -> Dictionary:
	if (_guest_flags & Player.FLASH_FLAG) == 0:
		return {}
	var dir := Vector3(-sin(_guest_yaw) * cos(_guest_pitch), sin(_guest_pitch), -cos(_guest_yaw) * cos(_guest_pitch))
	return {"lit": true, "origin": _guest_eye(), "direction": dir, "range": Flashlight.RANGE, "angle": deg_to_rad(Flashlight.ANGLE)}


## D1: the guest left. The night goes on solo: the partner body goes, the
## Tall One's targets drop the guest, nothing more is sent, and the night runs
## as a solo night from here (a catch ends it, as it always did).
func partner_left() -> void:
	if partner:
		partner.queue_free()
		partner = null
	_guest_pos = Vector3.INF
	_guest_flags = 0
	_guest_hideout_id = -1
	_guest_hideout_pos = Vector3.INF
	session = null
	mode = Mode.SOLO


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
		_hint_once(&"gap", "A gap in the floor. Dark water lies far under floor 1." if waterpark else "A gap in the floor. There is nothing under floor 1.")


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


## The ball colours of the room at a point, for balls thrown up there; dark water
## colours in the waterpark (CR12).
func _balls_at(at: Vector3) -> Array:
	var theme: Variant = layout.themes.get(HouseLayout.room_at(at))
	var looks := HouseBuilder.looks_for(layout)
	return looks[theme].balls if theme != null else looks.values()[0].balls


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
