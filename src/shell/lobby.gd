class_name Lobby
extends Node3D
## The cube-shaped room the game opens in (rules L1-L8): confetti on the
## floor, the title and the Settings and Quit stands as part of the room,
## the Solo and Co-op pads, and the Tall One's message board.

signal solo_pressed
signal coop_pressed
signal settings_pressed
signal quit_pressed
## The host's both-on-pad countdown finished (C6): Main sends NIGHT_START and
## both dreamers begin the night.
signal coop_start

const ROOM := 14.0
const WALL := 0.3
const CONFETTI := 420
## Own PLAYER_STATE goes out at 30 Hz in the co-op lobby (S1).
const STATE_RATE := 1.0 / 30.0
## LOBBY_STATE goes out a few times a second, only when it changes (C5).
const LOBBY_RATE := 0.25

## Shown once when the save was from an older version (S2).
var old_version := false
## Up to 3 lines for the message board (L6).
var messages: Array[String] = []

var player: Player
var solo: Pad
var coop: Pad
var _board: Label3D
var _confetti_bits: Array[Dictionary] = []
var _say_label: Label3D
var _say_time := 0.0
var _stand_nodes: Array[Node3D] = []

# --- Co-op (unit 4) -----------------------------------------------------------
## Set by Main on connect (C5): both dreamers stand in this room and see each
## other as a Partner. The host runs the both-on-pad countdown and asks for
## NIGHT_START; the guest follows LOBBY_STATE. Null in the solo lobby (G1).
var session: NetSession
var is_host := false
var partner: Partner
## The sender's clock for the lobby's PLAYER_STATE stream.
var lobby_time := 0.0
var _state_in := 0.0
var _lobby_in := 0.0
## The guest's pad occupancy, as the host knows it from the PAD message.
var _guest_on_pad := false
var _pad_sent := false
var _coop_counting := false
var _coop_countdown := 0.0
var _coop_tick := -1
var _last_msg := ""
var _last_bits := -1
var _last_countdown := -99.0


func _ready() -> void:
	_build_room()
	_build_colliders()
	_build_confetti()
	_build_stands()
	_build_pads()
	_build_board()
	_build_player()
	var environment := Environment.new()
	DreamLight.adjust(environment, Store.settings, false)
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)


## The cube room: floor, walls, ceiling, corner lights, decorations.
func _build_room() -> void:
	var batch := MeshBatch.new()
	var half := ROOM / 2.0
	# Floor: soft vinyl, the colour of the ball pits.
	batch.box(Vector3(0, -0.05, 0), Vector3(ROOM, 0.1, ROOM), Color(0.62, 0.66, 0.78), MeshBatch.Pattern.VINYL)
	# Walls and ceiling.
	var wall := Color(0.78, 0.76, 0.86)
	batch.box(Vector3(0, 2.5, -half), Vector3(ROOM, 5.0, WALL), wall)
	batch.box(Vector3(0, 2.5, half), Vector3(ROOM, 5.0, WALL), wall)
	batch.box(Vector3(-half, 2.5, 0), Vector3(WALL, 5.0, ROOM), wall)
	batch.box(Vector3(half, 2.5, 0), Vector3(WALL, 5.0, ROOM), wall)
	batch.box(Vector3(0, 5.0, 0), Vector3(ROOM, WALL, ROOM), Color(0.70, 0.68, 0.80))
	# A low stage at the far end, with the title above it.
	batch.box(Vector3(0, 0.15, -half + 1.6), Vector3(6.0, 0.3, 2.4), Color(0.55, 0.30, 0.42), MeshBatch.Pattern.VINYL)
	# Bunting: coloured triangles strung along the walls.
	for i in 24:
		var t := float(i) / 24.0
		var angle := t * TAU
		var spot := Vector3(cos(angle) * (half - 0.4), 3.4 + sin(angle * 3.0) * 0.25, sin(angle) * (half - 0.4))
		batch.cone(spot, 0.12, 0.3, Color.from_hsv(fmod(t * 5.0, 1.0), 0.7, 0.95))
	add_child(batch.commit())
	# Corner lights.
	for corner: Vector3 in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(1, 0, 1)]:
		var light := OmniLight3D.new()
		light.position = Vector3(corner.x * (half - 1.2), 3.6, corner.z * (half - 1.2))
		light.light_color = Color(1.0, 0.9, 0.75)
		light.omni_range = 9.0
		light.light_energy = 1.4
		add_child(light)
	# Balloons near the stage.
	for i in 5:
		var balloon := MeshBatch.new()
		var hue := float(i) / 5.0
		balloon.ball(Vector3(0, 0, 0), Vector3(0.28, 0.34, 0.28), Color.from_hsv(hue, 0.75, 0.95))
		balloon.cylinder(Vector3(0, -0.5, 0), 0.006, 0.7, Color(0.9, 0.9, 0.9))
		var node := balloon.commit()
		node.position = Vector3(-2.4 + i * 1.2, 1.6 + sin(float(i) * 2.1) * 0.3, -half + 1.0)
		add_child(node)


## The room meshes are visual only; this is what the player stands and bumps
## on (L1). Without it the player falls straight through the floor.
func _build_colliders() -> void:
	var body := StaticBody3D.new()
	var half := ROOM / 2.0
	var floor_shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(ROOM, 0.2, ROOM)
	floor_shape.shape = floor_box
	floor_shape.position = Vector3(0, -0.1, 0)
	body.add_child(floor_shape)
	# Walls, so walking off the edge of the room is not a way out.
	for wall: Array in [
			[Vector3(0, 2.5, -half), Vector3(ROOM, 5.0, WALL)],
			[Vector3(0, 2.5, half), Vector3(ROOM, 5.0, WALL)],
			[Vector3(-half, 2.5, 0), Vector3(WALL, 5.0, ROOM)],
			[Vector3(half, 2.5, 0), Vector3(WALL, 5.0, ROOM)]]:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = wall[1]
		shape.shape = box
		shape.position = wall[0]
		body.add_child(shape)
	add_child(body)


## Confetti lying on the floor; scatters when the player walks or jumps
## through it (L2). A few hundred bits, no physics body.
func _build_confetti() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in CONFETTI:
		var bit := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.09, 0.012, 0.06)
		bit.mesh = mesh
		var material := StandardMaterial3D.new()
		material.albedo_color = Color.from_hsv(rng.randf(), 0.8, 0.95)
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		bit.material_override = material
		bit.position = Vector3(rng.randf_range(-ROOM / 2 + 0.5, ROOM / 2 - 0.5), 0.02, rng.randf_range(-ROOM / 2 + 0.5, ROOM / 2 - 0.5))
		bit.rotation.y = rng.randf_range(0.0, TAU)
		add_child(bit)
		_confetti_bits.append({"node": bit, "vel": Vector3.ZERO, "spin": rng.randf_range(-3.0, 3.0)})


## The title text, and the Settings and Quit stands (L3).
func _build_stands() -> void:
	var title := Label3D.new()
	title.text = "Last Night's You"
	title.font_size = 120
	title.pixel_size = 0.004
	title.outline_size = 10
	title.modulate = Color(0.98, 0.80, 0.48)
	title.position = Vector3(0, 3.4, -ROOM / 2 + 0.4)
	add_child(title)
	_stand("Settings", Vector3(-3.2, 0, -2.0), settings_pressed)
	_stand("Quit", Vector3(3.2, 0, -2.0), quit_pressed)
	# The profile record, where the title screen showed it (L5).
	var record := Label3D.new()
	record.text = "Most nights survived: %d     Weeks completed: %d" % [Store.profile.best_night, Store.profile.weeks]
	record.font_size = 56
	record.pixel_size = 0.0022
	record.outline_size = 6
	record.modulate = Color(0.66, 0.68, 0.80)
	record.position = Vector3(0, 2.5, -ROOM / 2 + 0.4)
	add_child(record)
	if old_version:
		var warn := Label3D.new()
		warn.name = "old-version-warning"
		warn.text = "This week was from an older version."
		warn.font_size = 56
		warn.pixel_size = 0.0022
		warn.outline_size = 6
		warn.modulate = Color(1.0, 0.50, 0.44)
		warn.position = Vector3(0, 1.9, -ROOM / 2 + 0.4)
		add_child(warn)


func _stand(text: String, at: Vector3, action: Signal) -> void:
	var batch := MeshBatch.new()
	batch.box(Vector3(0, 0.5, 0), Vector3(0.5, 1.0, 0.4), Color(0.30, 0.34, 0.58))
	batch.box(Vector3(0, 1.05, 0), Vector3(0.7, 0.12, 0.5), Color(0.98, 0.80, 0.48), MeshBatch.Pattern.PLAIN, 0.8)
	var podium := batch.commit()
	podium.name = "stand-%s" % text.to_lower()
	podium.position = at
	podium.add_to_group(&"lobby_stand")
	add_child(podium)
	var label := Label3D.new()
	label.text = text
	label.font_size = 72
	label.pixel_size = 0.0024
	label.outline_size = 8
	label.modulate = Color(0.93, 0.91, 0.86)
	label.position = Vector3(0, 1.5, 0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	podium.add_child(label)
	_stand_nodes.append(podium)
	_stand_action(podium, action)


## Fires `action` when the player stands at the podium and presses Interact.
## Only the player triggers a stand: the room's own colliders are StaticBody3D
## and would otherwise count as "standing" at every stand at once.
func _stand_action(podium: Node3D, action: Signal) -> void:
	var area := Area3D.new()
	area.name = "trigger"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.2, 2.0, 1.2)
	shape.shape = box
	shape.position.y = 1.0
	area.add_child(shape)
	# The player lives on collision layer 2 (player.gd): the area must mask for
	# it, or body_entered never fires for them - and the room's own layer-1
	# colliders would be the only things it saw.
	area.collision_mask = 2
	# The area is a child of the podium: it inherits the podium's position.
	podium.add_child(area)
	area.body_entered.connect(func(body: Node3D) -> void:
		if body is Player:
			_stand_nearby = podium)
	area.body_exited.connect(func(body: Node3D) -> void:
		if body is Player and _stand_nearby == podium:
			_stand_nearby = null)
	_stand_signals[podium] = action


var _stand_nearby: Node3D
var _stand_signals: Dictionary[Node3D, Signal] = {}


## The Solo and Co-op pads (P1-P5). The Co-op pad counts down like the Solo one
## and opens the CoopPanel (C1); in the co-op lobby its own countdown stands
## down while the host's both-on-pad countdown runs.
func _build_pads() -> void:
	solo = Pad.new()
	solo.position = Vector3(-2.2, 0, 2.6)
	solo.triggered.connect(func() -> void: solo_pressed.emit())
	add_child(solo)
	coop = Pad.new()
	coop.label_text = "Co-op"
	coop.position = Vector3(2.2, 0, 2.6)
	coop.triggered.connect(func() -> void: coop_pressed.emit())
	add_child(coop)


## The Tall One's message board (L6, L7).
func _build_board() -> void:
	var plate := MeshBatch.new()
	plate.box(Vector3(0, 0, 0), Vector3(2.6, 1.6, 0.06), Color(0.10, 0.11, 0.20))
	plate.box(Vector3(0, 0.72, 0.01), Vector3(2.4, 0.1, 0.02), Color(0.98, 0.80, 0.48), MeshBatch.Pattern.PLAIN, 1.0)
	var board := plate.commit()
	board.position = Vector3(ROOM / 2 - 0.5, 2.2, 0)
	board.rotation.y = -PI / 2.0
	add_child(board)
	_board = Label3D.new()
	_board.font_size = 48
	_board.pixel_size = 0.0018
	_board.outline_size = 4
	_board.modulate = Color(0.93, 0.91, 0.86)
	_board.position = Vector3(0, -0.1, 0.05)
	_board.text = _board_text()
	board.add_child(_board)
	if not messages.is_empty() and not Store.settings.reduce_flashing:
		# The screen glitches briefly when a message appears (L7).
		var hud := Hud.new()
		hud.layer = 30
		add_child(hud)
		hud.glitch()


func _board_text() -> String:
	if messages.is_empty():
		return ""
	var lines: Array[String] = []
	for line in messages:
		lines.append(String(line))
	return "\n".join(lines.slice(0, 3))


## A simple body the player walks with (L1); unit 4 replaces it with the
## network-driven Partner.
func _build_player() -> void:
	player = Player.new()
	add_child(player)
	player.place(Vector3(0, 0, 4.0), PI)
	player.camera.fov = Store.settings.fov
	player.sensitivity = Store.settings.sensitivity
	player.camera.make_current()


## Says a short line above the room (the co-op lobby's status lines).
func say(text: String) -> void:
	if _say_label == null:
		_say_label = Label3D.new()
		_say_label.font_size = 64
		_say_label.pixel_size = 0.0024
		_say_label.outline_size = 8
		_say_label.modulate = Color(1.0, 0.50, 0.44)
		_say_label.position = Vector3(0, 2.2, 0)
		_say_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		add_child(_say_label)
	_say_label.text = text
	_say_time = 3.0


# --- Co-op lobby (unit 4) -----------------------------------------------------

## True while a co-op session is live in this lobby (C5).
func is_in_coop() -> bool:
	return session != null and session.state == NetSession.State.CONNECTED


## The session is up: both dreamers stand in this room. The Partner is the
## other dreamer, rendered from their PLAYER_STATE through the Interpolator
## (S3, S46). The host's pad countdown drives the night start (C6); the guest
## follows LOBBY_STATE.
func enter_coop(new_session: NetSession, as_host: bool) -> void:
	if is_in_coop():
		return
	session = new_session
	is_host = as_host
	lobby_time = 0.0
	_state_in = STATE_RATE
	_lobby_in = LOBBY_RATE
	_guest_on_pad = false
	_pad_sent = false
	# The Solo pad becomes the way back to solo; the Co-op pad waits for the
	# host's countdown, so its own trigger stands down.
	solo.set_label("Leave co-op")
	coop.set_label("Co-op")
	coop.counts = false
	partner = Partner.new()
	partner.setup(&"Guest" if as_host else &"Host")
	add_child(partner)
	session.message.connect(_on_net_message)


## Back to the solo lobby (C2, D1-D3): the Partner goes, the pads come back.
func exit_coop() -> void:
	if session:
		session.message.disconnect(_on_net_message)
	session = null
	is_host = false
	if partner:
		partner.queue_free()
		partner = null
	_guest_on_pad = false
	_coop_counting = false
	_coop_countdown = 0.0
	_coop_tick = -1
	_last_msg = ""
	_last_bits = -1
	_last_countdown = -99.0
	if solo:
		solo.set_label("")
	if coop:
		coop.set_label("Co-op")
		coop.counts = true


## Network messages the lobby cares about. The night kinds (PLAYER_STATE goes to
## the partner here; NIGHT_START, MORNING, BYE belong to Main).
func _on_net_message(kind: int, fields: Array) -> void:
	match kind:
		Protocol.Kind.PLAYER_STATE:
			if partner and session and session.state == NetSession.State.CONNECTED:
				partner.push_state(float(fields[0]), fields[1], float(fields[2]), float(fields[3]), int(fields[4]), int(fields[5]), float(fields[6]))
		Protocol.Kind.PAD:
			if is_host:
				# The guest's pad occupancy, as the host knows it (C5, C6).
				_guest_on_pad = bool(fields[0])
		Protocol.Kind.LOBBY_STATE:
			if not is_host:
				_apply_lobby_state(fields)


## The guest folds the host's lobby state (C5): the countdown shows on the pad,
## the status line above the room keeps both in step. Bit 0 of `bits` is the
## host's own pad occupancy - the guest watches the Partner walk onto the pad.
func _apply_lobby_state(fields: Array) -> void:
	var countdown := float(fields[1])
	var msg := str(fields[2])
	if countdown >= 0.0:
		coop.set_label("Starting in %d" % int(ceil(countdown)))
	elif coop.label_text != "Co-op":
		coop.set_label("Co-op")
	if msg != "":
		say(msg)


## The host's streams: own PLAYER_STATE at 30 Hz, the guest's pad occupancy in
## LOBBY_STATE, and the both-on-pad countdown that asks for NIGHT_START (C6).
func _coop_process(delta: float) -> void:
	lobby_time += delta
	_state_in -= delta
	if _state_in <= 0.0:
		_state_in = STATE_RATE
		var st := player.state()
		session.send(Protocol.Kind.PLAYER_STATE, [lobby_time, st.pos, st.yaw, st.pitch, st.flags, PersonBody.anim_id(st.anim), st.battery])
	if is_host:
		# The guest tells the host when they step on or off the pad.
		if coop.occupied() != _pad_sent:
			_pad_sent = coop.occupied()
		_coop_pad_tick(delta)
		_lobby_in -= delta
		if _lobby_in <= 0.0:
			_lobby_in = LOBBY_RATE
			_broadcast_lobby_state()
	else:
		# The guest sends its own pad occupancy (PAD, N4).
		if coop.occupied() != _pad_sent:
			_pad_sent = coop.occupied()
			session.send(Protocol.Kind.PAD, [_pad_sent])


## C6: the night starts only when both players stand on the pad. The host
## confirms with a three-second countdown, then asks Main for NIGHT_START.
func _coop_pad_tick(delta: float) -> void:
	var both := coop.occupied() and _guest_on_pad
	if both:
		if not _coop_counting:
			_coop_counting = true
			_coop_countdown = Pad.COUNT_TIME
			_coop_tick = -1
		_coop_countdown -= delta
		var whole := int(ceil(_coop_countdown))
		if whole != _coop_tick and whole > 0:
			_coop_tick = whole
			Sound.play(&"click", -4.0)
			coop.set_label("Starting in %d" % whole)
		if _coop_countdown <= 0.0:
			_coop_counting = false
			coop.set_label("Co-op")
			coop_start.emit()
	else:
		_coop_counting = false
		_coop_countdown = Pad.COUNT_TIME
		_coop_tick = -1
		if coop.label_text != "Co-op":
			coop.set_label("Co-op")


## The host keeps the guest's lobby in step (C5): who is on the pad, the
## countdown, and the status line. Only sent when something changed.
func _broadcast_lobby_state() -> void:
	var bits := (1 if coop.occupied() else 0) | (2 if _guest_on_pad else 0)
	var countdown := _coop_countdown if _coop_counting else -1.0
	var msg := _coop_message()
	if bits == _last_bits and countdown == _last_countdown and msg == _last_msg:
		return
	_last_bits = bits
	_last_countdown = countdown
	_last_msg = msg
	session.send(Protocol.Kind.LOBBY_STATE, [bits, countdown, msg])


func _coop_message() -> String:
	if not _guest_on_pad:
		return "Get on the Co-op pad"
	if not coop.occupied():
		return "Your friend is not on the pad yet"
	if _coop_counting:
		return "Starting..."
	return ""


func _unhandled_input(event: InputEvent) -> void:
	# Stepping up to a stand and pressing Interact fires it (L3).
	if event.is_action_pressed(&"interact") and _stand_nearby != null:
		_stand_signals[_stand_nearby].emit()


func _physics_process(delta: float) -> void:
	# Pads: who is standing on them, and the countdown (P1, P2).
	for pad: Pad in [solo, coop]:
		var flat := player.position - pad.position
		var on := Vector2(flat.x, flat.z).length() < 0.85 and absf(flat.y) < 0.4
		pad.set_occupied(on)
		if on:
			pad.tick(delta)
	# Co-op (unit 4): the state stream, the pad messages and the countdown.
	if is_in_coop():
		_coop_process(delta)
	# Confetti scatter (L2).
	_scatter_confetti(delta)
	if _say_time > 0.0:
		_say_time -= delta
		if _say_time <= 0.0 and _say_label:
			_say_label.text = ""


func _scatter_confetti(delta: float) -> void:
	if _confetti_bits.is_empty():
		return
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	for bit: Dictionary in _confetti_bits:
		var node: MeshInstance3D = bit.node
		var vel: Vector3 = bit.vel
		var pos: Vector3 = node.position
		var flat := Vector2(pos.x - player.position.x, pos.z - player.position.z)
		if flat.length() < 1.2 and (speed > 0.5 or not player.is_on_floor()):
			# A bit near a moving player gets a push away and up.
			var away := flat.normalized() if flat.length() > 0.01 else Vector2.RIGHT
			vel += Vector3(away.x * 2.0, 2.5, away.y * 2.0)
		if vel.length() > 0.01 or pos.y > 0.03:
			vel.y -= 9.8 * delta
			pos += vel * delta
			if pos.y < 0.02:
				pos.y = 0.02
				vel = Vector3.ZERO
			node.position = pos
			bit.vel = vel
			node.rotation.z += bit.spin * delta