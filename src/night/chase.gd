class_name Chase
extends Node3D
## The Screamer's chase (CR17): after night 3, a very long hallway and the
## Screamer behind you, boss music, nowhere to go but forward. Crates block half
## the way and low barriers have to be jumped; slow down and it has you, and the
## chase starts again. At the far end the hallway stops at a brick wall. You are
## pushed aside, it charges past you, through the wall, and falls into the dark
## behind it. The music stops. Then the morning.

signal finished

const LENGTH := 250.0
const WIDTH := 4.4
const HEIGHT := 3.3
## Behind you at the start, and the distance it holds while you sprint.
const START_GAP := 10.0
const KEEP := 7.5
## Its pace: a touch under your sprint, faster when it has fallen behind.
const PACE := 4.95
const CATCH_UP := 7.2
const CHARGE := 8.5
## How close is caught.
const REACH := 1.25
const INTRO := 1.8
## Where the finale takes over, short of the end wall.
const DEAD_END := 6.0
const LIGHT_EVERY := 10.0
const BRICK := Vector3(0.55, 0.275, 0.3)
## Obstacles: crates blocking one half every so often, low barriers to jump.
const CRATE_EVERY := 23.0
const BARRIERS: Array[float] = [62.0, 131.0, 188.0]
const BARRIER_HIGH := 0.5

## The night it follows.
const AFTER_NIGHT := 3

## Gentle Sleep and Reduce flashing, from the run and settings.
var gentle := false
var calm := false
## For the test pilot: drives the player instead of the keyboard.
var driver := Callable()
var player := Player.new()
var body: TallBody
## How many times it caught you before you made it.
var tries := 0
## &"intro", &"run", &"caught", &"finale", &"fall", &"done".
var state := &"intro"
var obstacles: Array[Dictionary] = []

var _time := 0.0
var _state_time := 0.0
var _monster := Vector3.ZERO
var _fall_speed := 0.0
var _lights: Array[Dictionary] = []
var _bricks: Array[RigidBody3D] = []
var _shake := 0.0
var _environment := Environment.new()
var _eye := CameraAttributesPractical.new()
var _ui := CanvasLayer.new()
var _view := ColorRect.new()
var _title := UiKit.label("", 72, UiKit.DANGER)
var _subtitle := UiKit.label("", 25)
var _danger := 0.0
## The writing on the end wall; it goes with the brick it is on.
var _scrawl: Label3D


## Whether the chase comes now: solo, once `survived` nights are done (CR17).
static func follows(survived: int, coop: bool) -> bool:
	return survived == AFTER_NIGHT and not coop


func _ready() -> void:
	add_to_group(&"sound_space")
	_build_environment()
	_build_hallway()
	_build_wall()
	_build_void()
	add_child(player)
	player.stamina_scale = 1000.0
	if driver.is_valid():
		player.driver = driver
	body = TallBody.new(&"screamer")
	add_child(body)
	body.beat.connect(_on_beat)
	_build_ui()
	_begin()


## Back to the start: you at the near end, it standing behind you.
func _begin() -> void:
	_time = 0.0
	_set_state(&"intro")
	player.frozen = false
	player.respawn(Vector3(0.0, 0.0, 0.0), 0.0)
	player.set_flashlight(true)
	if driver.is_valid():
		player.driver = driver
	else:
		player.driver = Callable()
	_monster = Vector3(0.0, 0.0, START_GAP)
	body.position = _monster
	body.rotation = Vector3(0.0, PI, 0.0)
	body.visible = true
	body.stance = &"listen"
	for light in _lights:
		light.dead = false
	Sound.set_mood(&"boss")
	Sound.play_at(&"wail", _monster + Vector3(0, 1.4, 0), 2.0)
	_announce("RUN", "It is right behind you.")


func _set_state(new_state: StringName) -> void:
	state = new_state
	_state_time = 0.0


func _physics_process(delta: float) -> void:
	_time += delta
	_state_time += delta
	match state:
		&"intro":
			body.stance = &"listen"
			body.mouth = 1.0
			if _state_time >= INTRO:
				_set_state(&"run")
		&"run":
			_run(delta)
		&"finale":
			_finale(delta)
		&"fall":
			_fall(delta)
		&"done":
			if _state_time >= 1.6:
				_set_state(&"over")
				finished.emit()
	body.position = _monster
	body.focus_point = player.eye_position() if state in [&"intro", &"run", &"caught"] else Vector3.INF
	_update_lights(delta)
	_update_view(delta)


## Running you down: it keeps to your lane, steps round crates, leaps barriers.
func _run(delta: float) -> void:
	var gap := _monster.z - player.position.z
	var speed := CATCH_UP if gap > KEEP else PACE
	_monster.z -= speed * delta
	_monster.x = move_toward(_monster.x, _lane(_monster.z, player.position.x), 3.0 * delta)
	_monster.y = _hop(_monster.z)
	body.stance = &"run"
	body.mouth = 0.6 + 0.4 * absf(sin(_time * 1.3))
	if Vector2(_monster.x - player.position.x, _monster.z - player.position.z).length() < REACH:
		_catch()
	elif player.position.z < -LENGTH + DEAD_END:
		_set_state(&"finale")
		player.driver = _step_aside
		Sound.play_at(&"wail", _monster + Vector3(0, 1.4, 0), 3.0)


## Where it runs at depth z: towards `want_x`, but never through a crate.
func _lane(z: float, want_x: float) -> float:
	var x := clampf(want_x, -1.5, 1.5)
	for obstacle in obstacles:
		if obstacle.kind == &"crate" and z - obstacle.z < 4.0 and z - obstacle.z > -2.0:
			x = -float(obstacle.side) * 1.15
	return x


## Its height at depth z: a leap over each barrier.
func _hop(z: float) -> float:
	for at in BARRIERS:
		var d := absf(z + at) / 1.6
		if d < 1.0:
			return 0.75 * (1.0 - d * d)
	return 0.0


func _catch() -> void:
	tries += 1
	_set_state(&"caught")
	player.frozen = true
	body.visible = false
	Sound.set_mood(&"silence")
	var scare := Jumpscare.new()
	add_child(scare)
	scare.play(player.camera, gentle, calm, &"screamer")
	await scare.finished
	scare.queue_free()
	if is_inside_tree() and state == &"caught":
		_begin()


## The dead end: you are shoved to the side wall and turn to watch; it charges
## down the other side, through the bricks.
func _finale(delta: float) -> void:
	_monster.z -= CHARGE * delta
	_monster.x = move_toward(_monster.x, -1.1, 4.0 * delta)
	_monster.y = 0.0
	body.stance = &"run"
	body.mouth = 1.0
	player.look_towards(body.head_position())
	if _monster.z <= -LENGTH + 0.7:
		_break_wall()
		_set_state(&"fall")


func _step_aside(p: Player, _delta: float) -> Dictionary:
	var spot := Vector3(1.55, 0.0, -LENGTH + 3.2)
	var to := spot - p.position
	to.y = 0.0
	return {"dir": to.normalized() if to.length() > 0.15 else Vector3.ZERO, "run": to.length() > 1.0, "crouch": false}


func _break_wall() -> void:
	Sound.set_mood(&"silence")
	Sound.play_at(&"vent_bang", Vector3(0, 1.5, -LENGTH), 6.0)
	Sound.play_at(&"death", Vector3(0, 1.0, -LENGTH), 4.0)
	Sound.play_at(&"land", Vector3(0, 0.5, -LENGTH), 6.0)
	_shake = 0.0 if calm else 0.35
	for brick in _bricks:
		brick.freeze = false
		# Hardest where it hit; the whole wall goes over into the dark.
		var near := clampf(1.0 - Vector2(brick.position.x - _monster.x, brick.position.y - 1.4).length() / 3.0, 0.0, 1.0)
		brick.linear_velocity = Vector3(randf_range(-1.5, 1.5) + (brick.position.x - _monster.x) * near, randf_range(-0.5, 2.0) * near, -randf_range(3.0, 5.0) - 7.0 * near)
		brick.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	# The last lights give out.
	for light in _lights:
		if light.z < -LENGTH + 14.0 and light.z > -LENGTH + 4.0:
			light.dead = true


## Through the wall and over the edge: nothing under it but the dark.
func _fall(delta: float) -> void:
	_monster.z -= maxf(CHARGE - 2.0 * _state_time, 2.5) * delta
	if _monster.z < -LENGTH - 0.6:
		_fall_speed += 9.8 * delta
		_monster.y -= _fall_speed * delta
		body.stance = &"drop"
		body.rotation.x = minf(body.rotation.x + delta * 0.9, 1.2)
	player.look_towards(body.head_position() if _monster.y > -12.0 else Vector3(0.0, 0.4, -LENGTH - 10.0))
	if _state_time > 0.25 and _state_time - delta <= 0.25:
		Sound.play_at(&"wail", _monster + Vector3(0, 1.4, 0), 4.0)
	if _monster.y < -40.0:
		body.visible = false
	for brick in _bricks:
		if brick.visible and brick.position.y < -30.0:
			brick.visible = false
			brick.freeze = true
	if _state_time >= 4.2:
		player.driver = func(_p: Player, _d: float) -> Dictionary: return {"dir": Vector3.ZERO, "run": false, "crouch": false}
		_set_state(&"done")


## A driver for tests and the autopilot: sprints the hall, to the free side of
## the next crate, jumping each barrier.
func bot(p: Player, _delta: float) -> Dictionary:
	var want_x := 0.0
	var jump := false
	for obstacle in obstacles:
		var ahead: float = p.position.z - float(obstacle.z)
		if obstacle.kind == &"crate" and ahead > -1.0 and ahead < 9.0:
			want_x = -float(obstacle.side) * 1.15
		elif obstacle.kind == &"barrier" and ahead > 0.4 and ahead < 1.4:
			jump = true
	p.yaw = 0.0
	return {"dir": Vector3(clampf((want_x - p.position.x) * 0.8, -0.7, 0.7), 0.0, -1.0).normalized(), "run": true, "crouch": false, "jump": jump}


func _on_beat(kind: StringName) -> void:
	if kind == &"step" and state in [&"run", &"finale"]:
		Sound.play_at(&"land", _monster, -12.0)
	elif kind == &"crack":
		Sound.play_at(&"joint_crack", body.head_position(), -10.0)


## Lights go out behind it as it passes: the dark comes down the hall with it.
func _update_lights(delta: float) -> void:
	for light in _lights:
		if state == &"run" and _monster.z < float(light.z) - 3.0:
			light.dead = true
		var want := 0.0 if light.dead else float(light.energy)
		if light.flicker and not light.dead:
			want *= 0.35 if fmod(_time * 7.3 + float(light.z), 5.0) < 0.4 else 1.0
		var lamp: OmniLight3D = light.lamp
		lamp.light_energy = move_toward(lamp.light_energy, want, delta * 6.0)
		(light.glow as StandardMaterial3D).emission_energy_multiplier = lamp.light_energy * 2.2


func _update_view(delta: float) -> void:
	var gap := _monster.z - player.position.z
	var want := clampf(1.0 - (gap - 2.0) / 10.0, 0.25, 1.0) if state in [&"run", &"intro"] else (1.0 if state == &"finale" else 0.0)
	_danger = move_toward(_danger, want, delta * 1.5)
	Sound.danger = _danger * 0.8
	(_view.material as ShaderMaterial).set_shader_parameter(&"danger", _danger)
	_shake = maxf(0.0, _shake - delta * 0.25)
	player.camera.h_offset = randf_range(-1.0, 1.0) * _shake * 0.2
	player.camera.v_offset = randf_range(-1.0, 1.0) * _shake * 0.2


func _announce(title: String, subtitle: String) -> void:
	_title.text = title
	_subtitle.text = subtitle
	for text: Label in [_title, _subtitle]:
		text.modulate.a = 0.0
		var tween := create_tween()
		tween.tween_property(text, "modulate:a", 1.0, 0.25)
		tween.tween_interval(1.6)
		tween.tween_property(text, "modulate:a", 0.0, 0.8)


# ---------------------------------------------------------------- building

func _build_environment() -> void:
	DreamLight.adjust(_environment, Store.settings, false)
	DreamLight.eye(_eye, Store.settings)
	# The void is black: no haze, no sky.
	_environment.background_color = Color.BLACK
	_environment.fog_light_color = Color(0.03, 0.03, 0.04)
	_environment.fog_density = 0.02
	_environment.sdfgi_enabled = false
	var world := WorldEnvironment.new()
	world.environment = _environment
	world.camera_attributes = _eye
	add_child(world)


func _material(color: Color, rough := 0.85, grime := true) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = rough
	if grime:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.02
		noise.fractal_octaves = 5
		var texture := NoiseTexture2D.new()
		texture.noise = noise
		texture.seamless = true
		texture.width = 256
		texture.height = 256
		texture.color_ramp = Gradient.new()
		texture.color_ramp.set_color(0, Color(0.55, 0.52, 0.48))
		texture.color_ramp.set_color(1, Color(1, 1, 1))
		material.albedo_texture = texture
		material.uv1_triplanar = true
		material.uv1_scale = Vector3(0.35, 0.35, 0.35)
	return material


func _box(size: Vector3, at: Vector3, material: Material, solid := true) -> void:
	var mesh := MeshInstance3D.new()
	var shape_mesh := BoxMesh.new()
	shape_mesh.size = size
	mesh.mesh = shape_mesh
	mesh.material_override = material
	if solid:
		var block := StaticBody3D.new()
		block.position = at
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collider.shape = shape
		block.add_child(collider)
		block.add_child(mesh)
		add_child(block)
	else:
		mesh.position = at
		add_child(mesh)


func _build_hallway() -> void:
	var back := 20.0
	var long := LENGTH + back
	var middle := (back - LENGTH) / 2.0
	var floor_material := _material(Color(0.34, 0.33, 0.30), 0.55)
	var tile := _material(Color(0.42, 0.55, 0.48), 0.5)
	var plaster := _material(Color(0.62, 0.58, 0.50))
	var ceiling := _material(Color(0.22, 0.22, 0.23))
	var frame := _material(Color(0.12, 0.11, 0.10), 0.7, false)
	var door := _material(Color(0.20, 0.13, 0.09), 0.8)
	_box(Vector3(WIDTH + 0.4, 0.2, long), Vector3(0, -0.1, middle), floor_material)
	_box(Vector3(WIDTH + 0.4, 0.2, long), Vector3(0, HEIGHT + 0.1, middle), ceiling)
	for side: float in [-1.0, 1.0]:
		var x := side * (WIDTH / 2.0 + 0.1)
		_box(Vector3(0.2, 1.2, long), Vector3(x, 0.6, middle), tile)
		_box(Vector3(0.2, HEIGHT - 1.2, long), Vector3(x, 1.2 + (HEIGHT - 1.2) / 2.0, middle), plaster)
		# A dado rail between the tiles and the plaster.
		_box(Vector3(0.08, 0.08, long), Vector3(side * (WIDTH / 2.0 - 0.02), 1.22, middle), frame, false)
	_box(Vector3(WIDTH, HEIGHT, 0.3), Vector3(0, HEIGHT / 2.0, back), plaster)
	# Ribs: the hall passes in beats, which makes running feel like running.
	var z := 0.0
	while z > -LENGTH + 2.0:
		for side: float in [-1.0, 1.0]:
			_box(Vector3(0.25, HEIGHT, 0.4), Vector3(side * (WIDTH / 2.0 - 0.12), HEIGHT / 2.0, z), frame, false)
		_box(Vector3(WIDTH, 0.25, 0.4), Vector3(0, HEIGHT - 0.12, z), frame, false)
		z -= 6.0
	# Doors that never open, on alternate sides, numbered down the hall.
	var number := 101
	z = -4.0
	while z > -LENGTH + 8.0:
		var wall := 1.0 if number % 2 == 0 else -1.0
		_box(Vector3(0.06, 2.1, 1.0), Vector3(wall * (WIDTH / 2.0 - 0.03), 1.05, z), door, false)
		_box(Vector3(0.08, 2.2, 1.15), Vector3(wall * (WIDTH / 2.0 - 0.01), 1.1, z), frame, false)
		var plate := Label3D.new()
		plate.text = str(number)
		plate.font_size = 48
		plate.pixel_size = 0.004
		plate.modulate = Color(0.85, 0.8, 0.65)
		plate.position = Vector3(wall * (WIDTH / 2.0 - 0.07), 2.3, z)
		plate.rotation.y = -wall * PI / 2.0
		add_child(plate)
		number += 1
		z -= 9.0
	# Ceiling lights; a few flicker. The last one before the wall is red.
	z = -2.0
	var i := 0
	while z > -LENGTH:
		var near_end := z < -LENGTH + 12.0
		var glow := StandardMaterial3D.new()
		glow.albedo_color = Color(0.9, 0.85, 0.7)
		glow.emission_enabled = true
		glow.emission = Color(1.0, 0.25, 0.18) if near_end else Color(1.0, 0.9, 0.72)
		_box(Vector3(0.5, 0.06, 1.4), Vector3(0, HEIGHT - 0.04, z), glow, false)
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0, HEIGHT - 0.3, z)
		lamp.omni_range = 9.0
		lamp.light_color = glow.emission
		lamp.light_energy = 1.4
		lamp.shadow_enabled = false
		add_child(lamp)
		_lights.append({"lamp": lamp, "glow": glow, "z": z, "energy": 1.6 if near_end else 1.3, "flicker": i % 7 == 3, "dead": false})
		z -= LIGHT_EVERY
		i += 1
	# Crates block one half of the hall; barriers the whole width, low enough to jump.
	var crate := _material(Color(0.36, 0.27, 0.17), 0.9)
	var barrier := _material(Color(0.55, 0.42, 0.12), 0.6)
	var half := 1
	z = -18.0
	while z > -LENGTH + 16.0:
		if BARRIERS.any(func(at: float) -> bool: return absf(z + at) < 6.0):
			z -= CRATE_EVERY
			continue
		_box(Vector3(2.1, 1.5, 1.3), Vector3(half * 1.15, 0.75, z), crate)
		obstacles.append({"kind": &"crate", "z": z, "side": half})
		half = -half
		z -= CRATE_EVERY
	for at in BARRIERS:
		_box(Vector3(WIDTH, BARRIER_HIGH, 0.35), Vector3(0, BARRIER_HIGH / 2.0, -at), barrier)
		obstacles.append({"kind": &"barrier", "z": -at, "side": 0})
	# The wall at the end, a message on it.
	var scrawl := Label3D.new()
	scrawl.text = "WAKE UP"
	scrawl.font_size = 160
	scrawl.pixel_size = 0.004
	scrawl.modulate = Color(0.55, 0.04, 0.03)
	scrawl.position = Vector3(0.4, 2.0, -LENGTH + BRICK.z / 2.0 + 0.02)
	add_child(scrawl)
	_scrawl = scrawl


## The dead end: a brick wall that is only bricks, frozen until it is hit.
func _build_wall() -> void:
	var material := _material(Color(0.42, 0.20, 0.15), 0.9)
	var mesh := BoxMesh.new()
	mesh.size = BRICK - Vector3(0.01, 0.01, 0.0)
	var shape := BoxShape3D.new()
	shape.size = BRICK - Vector3(0.01, 0.01, 0.0)
	var rows := int(ceil(HEIGHT / BRICK.y))
	for row in rows:
		var offset := 0.0 if row % 2 == 0 else BRICK.x / 2.0
		var x := -WIDTH / 2.0 - offset
		while x < WIDTH / 2.0:
			var left := maxf(x, -WIDTH / 2.0)
			var right := minf(x + BRICK.x, WIDTH / 2.0)
			if right - left > 0.05:
				var brick := RigidBody3D.new()
				brick.freeze = true
				brick.mass = 2.5
				brick.position = Vector3((left + right) / 2.0, (row + 0.5) * BRICK.y, -LENGTH)
				var piece := MeshInstance3D.new()
				piece.mesh = mesh
				piece.scale.x = (right - left) / BRICK.x
				piece.material_override = material
				brick.add_child(piece)
				var collider := CollisionShape3D.new()
				var own := shape.duplicate() as BoxShape3D
				own.size.x = right - left - 0.01
				collider.shape = own
				brick.add_child(collider)
				add_child(brick)
				_bricks.append(brick)
			x += BRICK.x
	_scrawl.reparent(_bricks[_bricks.size() / 2])


## Behind the wall, nothing: no floor, no walls, a few motes drifting in the black.
func _build_void() -> void:
	var motes := CPUParticles3D.new()
	motes.position = Vector3(0, -4.0, -LENGTH - 14.0)
	motes.amount = 160
	motes.lifetime = 14.0
	motes.preprocess = 14.0
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(14, 10, 12)
	motes.direction = Vector3.UP
	motes.spread = 25.0
	motes.initial_velocity_min = 0.05
	motes.initial_velocity_max = 0.2
	motes.gravity = Vector3.ZERO
	var dot := QuadMesh.new()
	dot.size = Vector2(0.03, 0.03)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	glow.albedo_color = Color(0.4, 0.42, 0.5)
	dot.material = glow
	motes.mesh = dot
	add_child(motes)


func _build_ui() -> void:
	add_child(_ui)
	var root := Control.new()
	root.theme = UiKit.theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(root)
	var material := ShaderMaterial.new()
	material.shader = preload("res://src/shell/dream_view.gdshader")
	material.set_shader_parameter(&"distortion", 0.0 if calm else 1.0)
	_view.material = material
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_view)
	for text: Label in [_title, _subtitle]:
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.set_anchors_preset(Control.PRESET_FULL_RECT)
		text.modulate.a = 0.0
		root.add_child(text)
	_title.anchor_top = 0.26
	_title.anchor_bottom = 0.38
	_subtitle.anchor_top = 0.39
	_subtitle.anchor_bottom = 0.48
