class_name Player
extends CharacterBody3D
## The dreamer: movement, look, stance, lantern and noise.

const WALK := 3.0
const RUN := 5.2
const CROUCH := 1.6
const STAND_EYE := 1.55
const CROUCH_EYE := 0.9
const STAMINA_TIME := 6.5
const REFILL_TIME := 5.0
const REFILL_DELAY := 0.8
const RECOVER := 0.25
const WALK_NOISE := 2.5
const RUN_NOISE := 8.0
## A leap off padded floor: high enough to clear a low pile, short enough
## to feel like a child's jump rather than a superpower.
const JUMP_SPEED := 4.6
const JUMP_COST := 0.12

## Changed by Habits.
var noise_scale := 1.0
var stamina_scale := 1.0

var stamina := 1.0
var winded := false
var running := false
var crouching := false
var lantern_on := false
var hidden := false
var frozen := false
var noise := 0.0
var yaw := 0.0
var pitch := 0.0
var sensitivity := 1.0
## Set by the scripted player: func(player, delta) -> {dir: Vector3, run: bool, crouch: bool}
var driver := Callable()

var camera := Camera3D.new()
var lantern := SpotLight3D.new()
var lantern_fill := OmniLight3D.new()
## Set by Night: whose past selves wade its routes.
var night: Night
var _lantern_model: MeshInstance3D
var _shape := CapsuleShape3D.new()
var _collider := CollisionShape3D.new()
var _rest := 0.0
var _stride := 0.0
var _eye := STAND_EYE
var _time := 0.0
## Airborne state: the frame of the last jump, so gravity acts from the
## frame after take-off and the arc is never pinned flat.
var _was_airborne := false
var _jump_frame := -1
## Whether the jump key was held during the last physics tick, so the edge
## is found here rather than through the event system (a focused menu button
## can swallow the keypress before this node ever sees it).
var _jump_held := false
## Physics ticks, so a jump lasts exactly its take-off frame.
var _physics_frames := 0
var _lantern_energy := 3.2
var _fill_energy := 0.5
var _breath: AudioStreamPlayer
## Camera feel: roll from strafing, a spring that dips on landing, the run's
## wider view, and a tremor when something is close.
var _roll := 0.0
var _dip := 0.0
var _dip_speed := 0.0
var _fov_kick := 0.0
var _shake := Vector2.ZERO
var _sway := Vector2.ZERO
var _arm: Node3D
var _fall_speed := 0.0
## Horizontal speed this frame, for the bob.
var _pace := 0.0


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	_shape.radius = 0.3
	_shape.height = 1.7
	_collider.shape = _shape
	_collider.position.y = 0.85
	add_child(_collider)
	camera.near = 0.05
	camera.far = 170.0
	camera.position.y = STAND_EYE
	add_child(camera)
	lantern.light_color = Color(1.0, 0.80, 0.52)
	lantern.light_energy = 3.2
	_lantern_energy = lantern.light_energy
	lantern.spot_range = 13.0
	lantern.spot_angle = 42.0
	lantern.spot_angle_attenuation = 1.4
	lantern.shadow_enabled = true
	lantern.position = Vector3(0.28, -0.28, -0.1)
	camera.add_child(lantern)
	lantern_fill.light_color = Color(1.0, 0.75, 0.45)
	lantern_fill.light_energy = 0.5
	_fill_energy = lantern_fill.light_energy
	lantern_fill.omni_range = 4.0
	camera.add_child(lantern_fill)
	var batch := MeshBatch.new()
	batch.cylinder(Vector3(0, -0.07, 0), 0.05, 0.02, FurnitureModels.IRON)
	batch.cylinder(Vector3(0, 0.0, 0), 0.036, 0.12, Color(1.0, 0.78, 0.45), MeshBatch.Pattern.PLAIN, 1.3)
	batch.cone(Vector3(0, 0.085, 0), 0.055, 0.05, FurnitureModels.IRON)
	# Your own hand round the lantern, and a pyjama sleeve back to the elbow.
	var skin := Color(0.86, 0.68, 0.58)
	batch.ball(Vector3(0.0, -0.105, 0.0), Vector3(0.085, 0.07, 0.09), skin)
	for i in 4:
		batch.add(&"cylinder", Transform3D(Basis(Vector3.RIGHT, PI / 2) * Basis.from_scale(Vector3(0.019, 0.05, 0.019)), Vector3(-0.026 + i * 0.017, -0.095 + absf(i - 1.5) * 0.004, -0.04)), skin)
	batch.add(&"cylinder", Transform3D(Basis(Vector3.BACK, 0.9) * Basis.from_scale(Vector3(0.02, 0.05, 0.02)), Vector3(-0.045, -0.085, 0.015)), skin)
	var elbow := Vector3(0.16, -0.48, 0.55)
	var wrist := Vector3(0.0, -0.14, 0.02)
	var sleeve := elbow - wrist
	var along := Basis(Quaternion(Vector3.UP, sleeve.normalized()))
	batch.add(&"cylinder", Transform3D(along * Basis.from_scale(Vector3(0.062, 0.05, 0.062)), wrist + sleeve.normalized() * 0.03), skin)
	batch.add(&"cylinder", Transform3D(along * Basis.from_scale(Vector3(0.1, sleeve.length(), 0.1)), wrist + sleeve * 0.5 + sleeve.normalized() * 0.04), Color(0.46, 0.52, 0.68), MeshBatch.Pattern.WOOD)
	batch.add(&"cylinder", Transform3D(along * Basis.from_scale(Vector3(0.106, 0.025, 0.106)), wrist + sleeve.normalized() * 0.06), Color(0.82, 0.84, 0.9))
	_lantern_model = batch.commit()
	_lantern_model.layers = HouseBuilder.MOVING_LAYER
	_lantern_model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arm = Node3D.new()
	_arm.position = Vector3(0.42, -0.34, -0.72)
	camera.add_child(_arm)
	_arm.add_child(_lantern_model)
	set_lantern(false)
	_breath = AudioStreamPlayer.new()
	_breath.stream = Sound.stream(&"breath")
	_breath.volume_db = -60.0
	add_child(_breath)
	_breath.play()


## Dust hanging in the air around you: invisible in the dark, glinting where
## a strip light or the lantern catches it.
func add_dust() -> void:
	var dust := GPUParticles3D.new()
	dust.amount = 900
	dust.lifetime = 14.0
	dust.preprocess = 14.0
	dust.local_coords = false
	dust.visibility_aabb = AABB(Vector3(-8, -3, -8), Vector3(16, 8, 16))
	dust.position.y = 1.4
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = Vector3(5.0, 1.6, 5.0)
	motion.gravity = Vector3(0, -0.004, 0)
	motion.initial_velocity_min = 0.0
	motion.initial_velocity_max = 0.03
	motion.direction = Vector3(0, 1, 0)
	motion.spread = 180.0
	motion.turbulence_enabled = true
	motion.turbulence_noise_strength = 0.6
	motion.turbulence_noise_scale = 2.5
	motion.turbulence_noise_speed_random = 0.3
	motion.turbulence_influence_min = 0.02
	motion.turbulence_influence_max = 0.05
	motion.scale_min = 0.5
	motion.scale_max = 1.4
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.15, Color(1, 1, 1, 1))
	fade.add_point(0.85, Color(1, 1, 1, 1))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	motion.color_ramp = ramp
	dust.process_material = motion
	var speck := QuadMesh.new()
	speck.size = Vector2(0.007, 0.007)
	var look := StandardMaterial3D.new()
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.vertex_color_use_as_albedo = true
	look.albedo_color = Color(0.95, 0.92, 0.85, 0.7)
	look.roughness = 1.0
	look.backlight_enabled = true
	look.backlight = Color(0.6, 0.6, 0.6)
	speck.material = look
	dust.draw_pass_1 = speck
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.layers = HouseBuilder.ALL_LAYERS
	add_child(dust)


func place(pos: Vector3, new_yaw: float) -> void:
	position = pos
	velocity = Vector3.ZERO
	yaw = new_yaw
	pitch = 0.0
	_apply_look()


func eye_position() -> Vector3:
	return global_position + Vector3(0, CROUCH_EYE if crouching else STAND_EYE, 0)


## Facing as a world direction angle, where 0 looks along +Z.
func facing_yaw() -> float:
	return wrapf(yaw + PI, -PI, PI)


func flags() -> int:
	return (EchoTrack.RUN if running else 0) | (EchoTrack.CROUCH if crouching else 0) \
		| (EchoTrack.LANTERN if lantern_on else 0) | (EchoTrack.HIDDEN if hidden else 0)


func set_lantern(on: bool) -> void:
	lantern_on = on
	lantern.visible = on and not hidden
	lantern_fill.visible = on and not hidden
	_lantern_model.visible = on and not hidden


func set_hidden(on: bool) -> void:
	hidden = on
	_collider.disabled = on
	velocity = Vector3.ZERO
	running = false
	set_lantern(lantern_on)


func look_towards(point: Vector3) -> void:
	var to := point - camera.global_position
	yaw = atan2(-to.x, -to.z)
	pitch = atan2(to.y, Vector2(to.x, to.z).length())
	_apply_look()


func _unhandled_input(event: InputEvent) -> void:
	if frozen:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_turn(event.relative * 0.0022 * sensitivity)
	elif event.is_action_pressed(&"crouch") and not hidden:
		crouching = not crouching
	elif event.is_action_pressed(&"lantern"):
		set_lantern(not lantern_on)
		Sound.play(&"click")


func _process(delta: float) -> void:
	_time += delta
	# The lantern is dying: a slow sag with a fast buzz, like a failing battery.
	if lantern_on and not hidden and not Store.settings.reduce_flashing:
		var sag := 0.5 + 0.5 * sin(_time * 6.1) * sin(_time * 1.7)
		var wobble := 0.03 * sin(_time * 47.0)
		var level := 1.0 - clampf(sag * 0.18 + wobble, 0.0, 0.4)
		lantern.light_energy = _lantern_energy * level
		lantern_fill.light_energy = _fill_energy * level
	if not frozen:
		var stick := Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
		_turn(stick * stick.length() * 2.8 * sensitivity * delta)
	_eye = move_toward(_eye, CROUCH_EYE if crouching else STAND_EYE, delta * 3.5)
	_feel(delta)
	# Breathing swells with exertion: quiet standing, ragged running, a gasp
	# when the wind gives out.
	var exertion := clampf(float(running) * 0.7 + float(winded) * 0.3 + (1.0 - stamina) * 0.25, 0.0, 1.0)
	_breath.volume_db = lerpf(-60.0, -14.0, exertion) if not hidden else -60.0
	_breath.pitch_scale = lerpf(0.85, 1.35, exertion)


func _physics_process(delta: float) -> void:
	_physics_frames += 1
	if frozen or hidden:
		noise = 0.0
		running = false
		_refill(delta)
		return
	var wish := Vector3.ZERO
	var want_run := false
	var want_jump := false
	if driver.is_valid():
		var order: Dictionary = driver.call(self, delta)
		wish = order.dir
		want_run = order.run
		crouching = order.crouch
		want_jump = order.get(&"jump", false)
	else:
		var input := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
		wish = Basis(Vector3.UP, yaw) * Vector3(input.x, 0.0, input.y)
		want_run = Input.is_action_pressed(&"run")
		# The press edge is found from the held state, not the event: a focused
		# menu button can swallow the keypress before this node sees it, and a
		# press-and-release inside one frame must still leap.
		var jump_now := Input.is_action_pressed(&"jump")
		want_jump = jump_now and not _jump_held
		_jump_held = jump_now
	# A jump needs floor under you, room to stand, and wind in the lungs.
	if want_jump and is_on_floor() and not crouching and stamina >= JUMP_COST:
		velocity.y = JUMP_SPEED
		stamina = maxf(0.0, stamina - JUMP_COST)
		_rest = REFILL_DELAY
		_jump_frame = _physics_frames
		Sound.play(&"jump", -10.0, randf_range(0.95, 1.1))
	var moving := wish.length() > 0.1
	if want_run and moving and crouching:
		crouching = false
	running = want_run and moving and not winded
	if running:
		stamina = maxf(0.0, stamina - delta / (STAMINA_TIME * stamina_scale))
		_rest = REFILL_DELAY
		var was_winded := winded
		winded = stamina <= 0.0
		if winded and not was_winded:
			Sound.play(&"gasp", -6.0, randf_range(0.9, 1.05))
	else:
		_refill(delta)

	var speed := RUN if running else (CROUCH if crouching else WALK)
	var target := wish.limit_length(1.0) * speed
	# Weight: you lean into a start and take a step or two to stop, and the
	# air gives you little control.
	var grip := (16.0 if target.length() > 0.1 else 20.0) if is_on_floor() else 4.0
	velocity.x = move_toward(velocity.x, target.x, delta * grip)
	velocity.z = move_toward(velocity.z, target.z, delta * grip)
	var airborne := not is_on_floor() and not _just_jumped()
	# On the take-off frame the body is still touching the floor, so the
	# upward velocity set above must survive: gravity owns it from the next
	# frame, when the feet have left the ground.
	if _just_jumped():
		pass
	else:
		velocity.y = 0.0 if is_on_floor() else velocity.y - 18.0 * delta
	# A fresh landing is a thud; the leap itself is the jump sound.
	if _was_airborne and is_on_floor():
		Sound.play(&"land", -8.0, randf_range(0.9, 1.1))
		# Knees take the fall: the view dips and springs back.
		_dip_speed -= clampf(_fall_speed * 0.18, 0.3, 1.6)
		if night and night.spray:
			night.spray.splash(position, clampf(_fall_speed / 5.0, 0.4, 1.4))
	if airborne:
		_fall_speed = maxf(0.0, -velocity.y)
	_was_airborne = airborne
	_shape.height = 1.0 if crouching else 1.7
	_collider.position.y = _shape.height / 2.0
	move_and_slide()

	var travelled := Vector2(get_real_velocity().x, get_real_velocity().z).length()
	noise = 0.0
	if travelled > 0.4 and not crouching:
		noise = (RUN_NOISE if running else WALK_NOISE) * noise_scale
	var before := _stride
	_stride += travelled * delta / (2.3 if running else 1.5)
	if floori(before) != floori(_stride):
		# Wading through balls in the pit; padded vinyl up on a deck.
		var on_deck := position.y > HouseLayout.BALLS
		Sound.play(&"deck_step" if on_deck else &"step", (-20.0 if crouching else (-5.0 if running else -12.0)) + (3.0 if on_deck else 0.0), randf_range(0.9, 1.1))


func _refill(delta: float) -> void:
	_rest = maxf(0.0, _rest - delta)
	if _rest == 0.0:
		stamina = minf(1.0, stamina + delta / REFILL_TIME)
	if stamina >= RECOVER:
		winded = false


func _turn(amount: Vector2) -> void:
	yaw = wrapf(yaw - amount.x, -PI, PI)
	pitch = clampf(pitch - amount.y, -1.4, 1.4)
	_apply_look()


func _apply_look() -> void:
	camera.rotation = Vector3(pitch + _shake.y, yaw + _shake.x, _roll)


## Head bob, sway, roll, landing dip, run widening and fear tremor. All of it
## is gentler with Reduce flashing on, and none of it moves the eye position
## the past selves see.
func _feel(delta: float) -> void:
	var calm: bool = Store.settings.reduce_flashing
	var amount := 0.4 if calm else 1.0
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	_pace = lerpf(_pace, flat.length(), 1.0 - exp(-delta * 10.0))
	var moving := clampf(_pace / WALK, 0.0, 1.8) * float(is_on_floor() and not hidden)
	var bob_up := absf(sin(_stride * PI)) * (0.05 if running else 0.032) * moving * amount
	var bob_side := sin(_stride * PI) * 0.018 * moving * amount
	# Breathing moves the head a little even standing still.
	var idle := sin(_time * TAU / 3.0) * 0.006 * (1.0 + float(running) + (1.0 - stamina))
	# The landing dip is a damped spring.
	_dip_speed += (-_dip * 90.0 - _dip_speed * 11.0) * delta
	_dip += _dip_speed * delta
	_dip = clampf(_dip, -0.25, 0.1)
	var right := camera.global_basis.x
	var strafe := flat.dot(Vector3(right.x, 0.0, right.z).normalized()) / RUN
	_roll = lerpf(_roll, (-strafe * 0.035 + sin(_stride * PI) * 0.006 * moving) * (0.0 if calm else 1.0), 1.0 - exp(-delta * 8.0))
	# Fear: a fine tremor that grows as something closes in.
	var fear := 0.0 if calm or night == null else night.nearest_pressure()
	var tremor := Vector2(sin(_time * 37.0) * sin(_time * 13.0), sin(_time * 41.0 + 1.3) * sin(_time * 7.0)) * 0.004 * fear * fear
	_shake = _shake.lerp(tremor, 1.0 - exp(-delta * 20.0))
	camera.position = Vector3(bob_side * 0.5, _eye + (0.0 if hidden else bob_up - 0.01 + idle + _dip), 0.0)
	_fov_kick = lerpf(_fov_kick, (7.0 if running and _pace > WALK else 0.0) * amount, 1.0 - exp(-delta * 4.0))
	camera.fov = Store.settings.fov + _fov_kick
	_apply_look()
	# The lantern hand lags behind the head and swings with the stride.
	_sway = _sway.lerp(Vector2(-strafe * 0.04, -_dip * 0.4), 1.0 - exp(-delta * 6.0))
	_arm.position = Vector3(0.42 + _sway.x + sin(_stride * PI) * 0.012 * moving, -0.34 + _sway.y - absf(sin(_stride * PI)) * 0.018 * moving + idle * 0.6, -0.72)
	_arm.rotation = Vector3(sin(_stride * TAU) * 0.04 * moving, 0.0, sin(_stride * PI) * 0.06 * moving)


## The frame a jump was taken on holds the upward velocity; from the next
## frame, gravity owns it.
func _just_jumped() -> bool:
	return _jump_frame == _physics_frames
