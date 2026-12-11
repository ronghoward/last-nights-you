class_name Echo
extends Node3D
## The body of a past self: replays its track, senses the player, and may wake.

signal woke
signal caught_player

const CHASE_SPEED := 3.5
const SEARCH_SPEED := 3.0
const RETURN_SPEED := 2.4
const CATCH := 0.85
const REPATH := 0.25
const FRESH := 1.0
## Where it stops to weigh its options outside a hiding place it knows about.
const PONDER_GAP := 1.45

const DAYS: Array[String] = ["MON", "TUE", "WED", "THU", "FRI", "SAT", "SUN"]
const DAY_NAMES: Array[String] = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
const DAY_COLORS: Array[Color] = [
	Color(0.48, 0.66, 0.98), Color(0.98, 0.62, 0.42), Color(0.50, 0.86, 0.60), Color(0.94, 0.52, 0.72),
	Color(0.96, 0.84, 0.42), Color(0.66, 0.54, 0.96), Color(0.44, 0.86, 0.88),
]

var track: EchoTrack
var brain := EchoBrain.new()
var nav: NavGrid
var player: Player
var alarm := false
var gentle := false
## Changed by the house growing sleepier as the night drags on.
var pace := 1.0
var yaw := 0.0
var state_flags := 0
## Hideout this self is inside right now, or -1.
var hideout := -1
var sees_player := false
var shadowed := false
var clear_line := false
var time := 0.0
## Felled by whatever force the dream allows: gone until it is rebuilt.
var dead := false
var dead_for := 0.0

var _last_known := Vector3.ZERO
var _knows_hiding := false
## Set when it heard the player climb into a hiding place it knows about.
var _heard_hiding := false
var _heard_hideout := -1
## Where it stands to ponder the fingers round the edge of the hole.
var _ponder_at := Vector3.ZERO
var _route := PackedVector3Array()
var _next := 0
var _repath := 0.0
var _arrived := false
var _steps := 0.0
var _body := PaleBody.new()
var _lantern := OmniLight3D.new()
var _rasp: AudioStreamPlayer3D
var _wet: AudioStreamPlayer3D
var _voice := 1.0
var _fall := 0.0


static func day_index(night: int) -> int:
	return (night - 1) % 7


static func day_name(night: int) -> String:
	var name_of := DAY_NAMES[day_index(night)]
	return name_of if night <= 7 else "%s (week %d)" % [name_of, (night - 1) / 7 + 1]


static func day_color(night: int) -> Color:
	return DAY_COLORS[day_index(night)]


func setup(new_track: EchoTrack, new_nav: NavGrid, new_player: Player) -> void:
	track = new_track
	nav = new_nav
	player = new_player
	time = track.farthest_time_from(player.position)
	_follow_track(0.0)


func _ready() -> void:
	_build_body()
	_voice = 0.85 + 0.05 * day_index(track.night)
	_rasp = Sound.loop_on(self, &"rasp", -5.0, 14.0)
	_wet = Sound.loop_on(self, &"wet", -60.0, 12.0)


## For the menu backdrop: silent and standing still.
func show_idle() -> void:
	_rasp.stop()
	_lantern.visible = false
	_body.rotation.y = yaw


## Lets the backdrop breathe without any senses running.
func idle(delta: float, stirring: float) -> void:
	_body.pose(delta, 0.0, stirring > 0.99, stirring, false)


func is_awake() -> bool:
	return brain.state == EchoBrain.State.CHASING


## Called when the player climbs into a hideout. An awake, close self has
## just heard the climb: it will come to the hole and ponder before deciding.
func player_hid(hideout_id := -1, spot := Vector3.ZERO) -> void:
	_knows_hiding = is_awake() and brain.unseen < FRESH
	if _knows_hiding:
		_heard_hiding = true
		_heard_hideout = hideout_id
		_ponder_at = spot


## Fells this echo. The body stays where it fell, collapsed on the floor,
## until Night rebuilds it.
func hit() -> bool:
	if dead:
		return false
	dead = true
	dead_for = 0.0
	_fall = 0.0
	shadowed = false
	visible = true
	_lantern.visible = false
	_rasp.volume_db = -80.0
	_wet.volume_db = -60.0
	Sound.play_at(&"death", global_position, 0.0)
	brain = EchoBrain.new()
	return true


## Rebuilt at the far end of the track.
func rebuild() -> void:
	dead = false
	dead_for = 0.0
	_fall = 0.0
	visible = true
	_body.rotation.x = 0.0
	_body.position = Vector3.ZERO
	brain = EchoBrain.new()
	time = track.farthest_time_from(player.position)
	_follow_track(0.0)


func _physics_process(delta: float) -> void:
	if dead:
		# The body topples where it fell and lies there until rebuilt.
		_fall = minf(_fall + delta / 1.3, 1.0)
		var ease := 1.0 - pow(1.0 - _fall, 3.0)
		_body.rotation.x = -PI / 2.0 * ease
		_body.position.y = -0.04 * ease
		return
	if player.frozen:
		return
	var moment := _look()
	sees_player = Perception.sees(moment) and hideout < 0
	var rate := 0.0 if hideout >= 0 else Perception.suspicion_rate(moment) * (0.65 if gentle else 1.0)
	# A hidden player cannot be seen, but a self that heard the climb into a
	# hideout it knows about can find it and stand outside, weighing the hole.
	if _knows_hiding and player.hidden and brain.state == EchoBrain.State.CHASING:
		if _heard_hiding:
			sees_player = true
		elif brain.unseen < 0.75:
			_find_hole()
	elif not player.hidden:
		_knows_hiding = false
		_heard_hiding = false
		_heard_hideout = -1
	var before := brain.state
	brain.tick(delta, rate, sees_player, _arrived, _heard_hiding)
	var pondering := brain.state == EchoBrain.State.PONDERING
	# The heard pulse is spent the moment it walks to the hole: from here the
	# weigh is on the clock, and only a fresh noise can cut it short.
	if pondering and before != EchoBrain.State.PONDERING:
		_heard_hiding = false
	if brain.state != before:
		_change_state(before)

	var old := position
	match brain.state:
		EchoBrain.State.ASLEEP:
			time += delta * pace
			_follow_track(delta)
		EchoBrain.State.STIRRING:
			_turn_to(player.position, delta * 2.5)
		EchoBrain.State.CHASING:
			if brain.unseen < 0.6:
				_last_known = player.position
			if brain.is_startled():
				_turn_to(player.position, delta * 6.0)
			else:
				_walk_to(_last_known, CHASE_SPEED * brain.chase_pace() * (0.8 if gentle else 1.0), delta)
				_try_catch()
		EchoBrain.State.PONDERING:
			_walk_to(_ponder_at if _ponder_at != Vector3.ZERO else player.position, SEARCH_SPEED, delta, 1.35)
			if _arrived:
				yaw += sin(Time.get_ticks_msec() * 0.002) * delta * 2.0
		EchoBrain.State.SEARCHING:
			_walk_to(_last_known, SEARCH_SPEED, delta)
			if _arrived:
				yaw += sin(Time.get_ticks_msec() * 0.002) * delta * 2.0
		EchoBrain.State.RETURNING:
			_walk_to(track.sample(track.ping_pong(time)).pos, RETURN_SPEED, delta)
	shadowed = brain.state == EchoBrain.State.ASLEEP and hideout < 0 and clear_line and not player.hidden
	_animate(position.distance_to(old), delta, pondering)


## The hole the player is in, if it can be found: the one they were last
## heading for, otherwise the nearest free one in the room.
func _find_hole() -> void:
	var night := player.night
	if night == null:
		_heard_hiding = false
		return
	var room := HouseLayout.room_at(player.position)
	if night.inside != null and _heard_hideout == -1 and night.inside.room == room:
		_heard_hideout = night.inside.id
		_ponder_at = night.inside.access
	elif _heard_hideout >= 0 and night.hideouts.has(_heard_hideout):
		_ponder_at = night.hideouts[_heard_hideout].access
	else:
		var best: Hideout = null
		for hideout: Hideout in night.hideouts.values():
			if hideout.room != room or hideout.occupant != null or (best != null and hideout.global_position.distance_to(player.position) >= best.global_position.distance_to(player.position)):
				continue
			best = hideout
		if best != null:
			_heard_hideout = best.id
			_ponder_at = best.access
	if _heard_hideout < 0:
		_heard_hiding = false


func _follow_track(_delta: float) -> void:
	var now := track.sample(track.ping_pong(time))
	position = now.pos
	yaw = now.yaw
	state_flags = now.flags
	hideout = now.hideout if now.flags & EchoTrack.HIDDEN else -1


func _look() -> Perception.Moment:
	var m := Perception.Moment.new()
	m.echo_pos = position
	m.echo_yaw = yaw
	m.echo_lantern = state_flags & EchoTrack.LANTERN != 0
	m.player_pos = player.position
	m.player_crouching = player.crouching
	m.player_lantern = player.lantern_on
	m.player_hidden = player.hidden
	m.noise = player.noise
	m.alarm = alarm
	clear_line = false
	if position.distance_to(player.position) < 20.0:
		var eye := global_position + Vector3(0, 0.95 if state_flags & EchoTrack.CROUCH and not is_awake() else 1.5, 0)
		var query := PhysicsRayQueryParameters3D.create(eye, player.eye_position(), 1)
		clear_line = get_world_3d().direct_space_state.intersect_ray(query).is_empty()
	m.clear_line = clear_line
	return m


func _change_state(from: EchoBrain.State) -> void:
	_arrived = false
	_repath = 0.0
	if is_awake():
		if from == EchoBrain.State.PONDERING:
			# The weighing is over: it has chosen to go through the hole.
			_rasp.volume_db = 9.0
			_rasp.pitch_scale = _voice * 1.9
		_last_known = player.position
		Sound.play_at(&"wake", global_position, 2.0)
		Sound.play_at(&"scream", global_position, 1.0)
		woke.emit()
	elif brain.state == EchoBrain.State.STIRRING:
		Sound.play_at(&"stir", global_position, 0.0)
	elif brain.state == EchoBrain.State.PONDERING:
		Sound.play_at(&"stir", global_position, -6.0)


func _walk_to(goal: Vector3, speed: float, delta: float, stop_gap := 0.9) -> void:
	_repath -= delta
	if _repath <= 0.0:
		_repath = REPATH
		_route = nav.path(position, goal)
		_next = 1
	var left := speed * delta
	while left > 0.0:
		var direct := position.distance_to(goal) < stop_gap and clear_line
		var target := goal if direct or _next >= _route.size() else _route[_next]
		var gap := target - position
		gap.y = 0.0
		# The goal may be inside furniture: the end of the route is close enough.
		if _next >= _route.size() and not direct and gap.length() < stop_gap:
			_arrived = true
			return
		var moved := gap.normalized() * left if gap.length() > left else gap
		position += moved
		# Walk the floor the route was built on: it rises with the deck and
		# sinks back to the pit floor where the route does.
		position.y = _floor_height()
		_turn_to(target, delta * 9.0)
		if moved.length() >= left:
			_arrived = false
			return
		left -= moved.length()
		if _next >= _route.size() or direct:
			_arrived = true
			return
		_next += 1


## The floor under the echo right now: the deck of the room it stands in, or
## the pit floor. Rooms are 8 m across, so this is exact where it matters.
func _floor_height() -> float:
	return HouseLayout.room_floor(HouseLayout.room_at(position), nav.layout)


func _turn_to(point: Vector3, amount: float) -> void:
	var to := point - position
	if Vector2(to.x, to.z).length() > 0.05:
		yaw = lerp_angle(yaw, atan2(to.x, to.z), clampf(amount, 0.0, 1.0))


## It never reaches into a hole while it is still weighing it: a hidden player
## is only taken when the pondering gives way and it lunges through the hole.
func _try_catch() -> void:
	if position.distance_to(player.position) >= CATCH or not clear_line:
		return
	if player.hidden:
		# The weigh is over and it is standing at the hole: it reaches in.
		if brain.state != EchoBrain.State.CHASING or _heard_hideout < 0:
			return
		if _in_hole(_heard_hideout):
			caught_player.emit()
		return
	caught_player.emit()


## True if the player is hidden in the hiding place `id`.
func _in_hole(id: int) -> bool:
	var night := player.night
	if night == null:
		return false
	return night.inside != null and night.inside.id == id


func _animate(moved: float, delta: float, pondering := false) -> void:
	var awake := is_awake()
	visible = hideout < 0 or brain.state != EchoBrain.State.ASLEEP
	_body.rotation.y = yaw
	# The face finds you before the body does; the arms come for you when it hunts.
	var gap := position.distance_to(player.position)
	var interest := 0.0
	if awake:
		interest = 1.0
	elif brain.state == EchoBrain.State.STIRRING:
		interest = clampf(brain.suspicion * 1.4, 0.0, 1.0)
	elif pondering:
		interest = 0.8
	_body.focus = move_toward(_body.focus, interest if gap < 18.0 else 0.0, delta * 2.5)
	_body.focus_point = (_ponder_at + Vector3(0, 0.6, 0)) if pondering and _ponder_at != Vector3.ZERO else player.eye_position()
	_body.reach = move_toward(_body.reach, clampf(inverse_lerp(7.0, 2.0, gap), 0.25, 1.0) if awake else 0.0, delta * 3.0)
	_body.pose(delta, moved, awake, brain.suspicion if brain.state != EchoBrain.State.RETURNING else 0.0, state_flags & EchoTrack.CROUCH != 0)
	var before := _steps
	_steps += moved / 0.85
	if floori(before) != floori(_steps) and visible:
		Sound.play_at(&"wet_step" if awake else &"step", global_position, 0.0 if awake else -7.0, not clear_line)
	_lantern.visible = state_flags & EchoTrack.LANTERN != 0 and visible and not awake
	# The wet drag swells while it is awake and moving, fades when still.
	_wet.volume_db = lerpf(-60.0, 2.0 if awake else -10.0, clampf(moved * 2.0, 0.0, 1.0))
	_wet.pitch_scale = _voice * (1.15 if awake else 0.9)
	# Through a wall or round a corner, it loses its edge before its volume.
	var cutoff := 20500.0 if clear_line else 1100.0
	for loop: AudioStreamPlayer3D in [_rasp, _wet]:
		loop.attenuation_filter_cutoff_hz = lerpf(loop.attenuation_filter_cutoff_hz, cutoff, 1.0 - exp(-delta * 6.0))
	if pondering:
		# Head low to the hole, breath held, the rasp a wet click.
		_body.rotation.x = 0.32
		_rasp.volume_db = 7.0
		_rasp.pitch_scale = _voice * 0.85
	else:
		_body.rotation.x = 0.0
		_rasp.volume_db = 4.0 if awake else (-14.0 if hideout >= 0 else -5.0)
		_rasp.pitch_scale = _voice * (1.5 if awake else 1.0)


func _build_body() -> void:
	add_child(_body)
	_body.build(day_color(track.night), track.night * 2.3)
	_lantern.light_color = Color(1.0, 0.78, 0.5)
	_lantern.light_energy = 0.9
	_lantern.omni_range = 6.0
	_lantern.position = Vector3(0, -0.16, 0.04)
	var lamp := MeshBatch.new()
	lamp.cylinder(Vector3.ZERO, 0.05, 0.14, Color(1.0, 0.78, 0.45), MeshBatch.Pattern.PLAIN, 1.8)
	var mesh := lamp.commit()
	mesh.layers = HouseBuilder.MOVING_LAYER
	_lantern.add_child(mesh)
	_body.hand().add_child(_lantern)
