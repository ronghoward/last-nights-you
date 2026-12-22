class_name Player
extends CharacterBody3D
## The dreamer: movement, look, stance, flashlight, ladders, climbing up onto
## things, falling, and the noise all of it makes.

signal noise_made(kind: StringName, at: Vector3, loudness: float)
signal died(cause: StringName)

const RUN_FLAG := 1
const CROUCH_FLAG := 2
const HIDDEN_FLAG := 4
const FLASH_FLAG := 8
const CLIMB_FLAG := 16
const AIR_FLAG := 32
const DIG_FLAG := 64
const MANTLE_FLAG := 128
const VENT_FLAG := 256
## Just woke somewhere new (CR9, I7): the other side starts a fresh MoveCheck
## baseline and moves the partner body there at once.
const WOKE_FLAG := 512
const WOKE_SECONDS := 0.6
## In a waterpark slide (CR14).
const SLIDE_FLAG := 1024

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
## Pulling yourself up onto something in front of you.
const MANTLE_LOW := 0.35
const MANTLE_HIGH := 1.4
const MANTLE_TIME := 0.35
const MANTLE_COST := 0.08
const LADDER_SPEED := 2.2
const NET_SPEED := 1.6
const RUNG := 0.4
## Crawling a vent: normal and creeping (crouch held), the eye low in the duct.
const CRAWL := 1.4
const CREEP := 0.7
const CRAWL_EYE := 0.38
const BANG_EVERY := 0.7
## Keeping still this long in a vent hides you.
const VENT_HIDE := 1.0
## Riding a slide (CR14): top speed, how fast you start, the tube's pull and drag,
## where your feet ride below the tube's centre, and how far you can look round.
const RIDE_MAX := 11.0
const RIDE_START := 1.6
const RIDE_FRICTION := 0.22
const RIDE_DRAG := 0.012
const RIDE_DRY := 0.75
const RIDE_LOW := 0.62
const RIDE_EYE := 0.5
const RIDE_LOOK := Vector2(1.1, 0.65)
## The jammed slide: kicking until it gives, a kick every so often, climbing back.
const KICK_TIME := 2.4
const KICK_EVERY := 0.45
const CLIMB_BACK := 0.9
## Noise each thing makes: about how many metres it carries along an open route.
const LOUDNESS := {
	&"step_walk": 2.5, &"step_run": 8.0, &"jump": 3.0, &"mantle": 2.5, &"ladder": 4.0, &"net": 5.0,
	&"flash_click": 3.0, &"spray": 5.0, &"gasp": 4.0, &"breath": 3.0, &"vent": 6.0, &"vent_creep": 2.5, &"grate": 3.0,
	&"slide": 5.0, &"slide_kick": 6.5, &"splash": 7.0,
}

## Changed by Habits.
var noise_scale := 1.0
var stamina_scale := 1.0
var climb_scale := 1.0

var stamina := 1.0
var winded := false
var running := false
var crouching := false
var flashlight_on := false
var hidden := false
var frozen := false
## Set by Night while digging a key out.
var digging := false
## Into a slide at its mouth, feet first (CR14 S1).
func enter_slide(new_slide: Dictionary) -> void:
	slide = new_slide
	slide_s = 0.0
	slide_v = RIDE_START
	stuck = false
	_kicked = 0.0
	_kick_in = 0.0
	_ride_look = Vector2.ZERO
	_ride_bank = 0.0
	_ride_noise = 0.0
	climbing = null
	running = false
	crouching = false
	hidden = false
	velocity = Vector3.ZERO
	_collider.disabled = true
	Sound.play(&"slide_kick", -10.0, 1.3)
	_make_noise(&"slide", 4.0)
	if _rush == null:
		_rush = AudioStreamPlayer.new()
		_rush.stream = Sound.stream(&"slide_rush")
		add_child(_rush)
	_rush.volume_db = -30.0
	_rush.play()


func in_slide() -> bool:
	return not slide.is_empty()


## Out of the bottom: you shoot out into the pool, on your feet (S2).
func _leave_slide_bottom() -> void:
	var out := WaterHall._dir(slide.out)
	var path: PackedVector3Array = slide.path
	var end := path[path.size() - 1]
	position = Vector3(end.x, 0.02, end.z) + out * 0.5
	velocity = out * slide_v * 0.55
	yaw = atan2(-out.x, -out.z)
	pitch = 0.0
	_end_ride()
	_dip_speed -= 1.2
	Sound.play(&"splash", 0.0, randf_range(0.9, 1.1))
	_make_noise(&"splash", 7.0)


## The broken slide: where the tube ends you go through, and down (S3).
func _leave_slide_broken() -> void:
	var here := WaterHall.point(slide, slide_s)
	velocity = here[1] * minf(slide_v, 1.5) + Vector3(0, -1.0, 0)
	velocity.y = minf(velocity.y, -1.0)
	_end_ride()
	Sound.play(&"slide_kick", 0.0, 0.7)
	_make_noise(&"slide", 6.0)


## Out of the top again, climbing back from the clog (S4).
func _leave_slide_top() -> void:
	position = WaterHall.mouth(slide)
	velocity = Vector3.ZERO
	var into := WaterHall._dir(slide.wall)
	yaw = atan2(into.x, into.z)
	_end_ride()


func _end_ride() -> void:
	slide = {}
	stuck = false
	_ride_bank = 0.0
	_roll = 0.0
	_collider.disabled = false
	if _rush:
		_rush.stop()
	_apply_look()


## Riding: the drop pulls you on, the water barely holds you back; the view
## follows the tube and banks into its turns. You can look round a little (S2).
func _ride(delta: float, push: float) -> void:
	var path: PackedVector3Array = slide.path
	if stuck:
		_stuck(delta, push)
	else:
		var here := WaterHall.point(slide, slide_s)
		var down := -here[1].y
		var drag := RIDE_FRICTION * slide_v + RIDE_DRAG * slide_v * slide_v
		if slide.kind == WaterHall.BROKEN:
			drag += RIDE_DRY * slide_v
		slide_v = clampf(slide_v + (9.8 * down - drag) * delta, 0.8, RIDE_MAX)
		slide_s += slide_v * delta
		var jam: float = slide.get("jam_s", -1.0)
		if jam >= 0.0 and slide_s >= jam:
			slide_s = jam
			slide_v = 0.0
			stuck = true
			_kicked = 0.0
			Sound.play(&"slide_kick", -2.0, 0.8)
			_make_noise(&"slide_kick", 6.0)
		elif slide_s >= float(slide.end_s):
			slide_s = float(slide.end_s)
			if slide.kind == WaterHall.BROKEN:
				_leave_slide_broken()
			else:
				_leave_slide_bottom()
			return
		_ride_noise -= delta
		if _ride_noise <= 0.0:
			_ride_noise = 0.8
			_make_noise(&"slide", 3.0 + slide_v * 0.3)
	if slide.is_empty():
		return
	var at := WaterHall.point(slide, slide_s)
	var ahead := WaterHall.point(slide, minf(slide_s + 1.2, float(slide.length)))
	# Bank into the turn: the tighter and faster, the further up the wall.
	var turning := at[1].signed_angle_to(ahead[1], Vector3.UP) / 1.2
	var bank := clampf(atan(slide_v * slide_v * turning / 9.8), -0.95, 0.95)
	_ride_bank = lerpf(_ride_bank, bank, 1.0 - exp(-delta * 5.0))
	var up := Vector3.UP.rotated(at[1], -_ride_bank) if at[1].length() > 0.1 else Vector3.UP
	position = at[0] - up * RIDE_LOW
	velocity = at[1] * slide_v
	# The view: along the tube, where you have turned your head, rolled with the bank.
	_ride_look = _ride_look.lerp(Vector2.ZERO, 1.0 - exp(-delta * 0.8))
	yaw = atan2(-at[1].x, -at[1].z) + _ride_look.x
	pitch = clampf(asin(clampf(at[1].y, -1.0, 1.0)) * 0.7 + _ride_look.y, -1.2, 1.2)
	_roll = -_ride_bank * (0.4 if Store.settings.reduce_flashing else 1.0)
	_apply_look()
	if _rush:
		_rush.volume_db = lerpf(-28.0, -4.0, clampf(slide_v / RIDE_MAX, 0.0, 1.0)) if not stuck else -40.0
		_rush.pitch_scale = lerpf(0.7, 1.35, clampf(slide_v / RIDE_MAX, 0.0, 1.0))
	_refill(delta)


## Stuck at the clog: forward kicks it (loud), back climbs out.
func _stuck(delta: float, push: float) -> void:
	if push > 0.3:
		_kicked += delta
		_kick_in -= delta
		if _kick_in <= 0.0:
			_kick_in = KICK_EVERY
			Sound.play(&"slide_kick", -4.0, randf_range(0.8, 1.1))
			_make_noise(&"slide_kick", 6.5)
			_dip_speed -= 0.4
		if _kicked >= KICK_TIME:
			# It gives: the clog goes down the tube ahead of you, and you after it.
			stuck = false
			slide.jam_s = -1.0
			slide_v = 1.4
			Sound.play(&"splash", -6.0, 0.7)
	elif push < -0.3:
		slide_s = maxf(0.0, slide_s - CLIMB_BACK * delta)
		_kick_in -= delta
		if _kick_in <= 0.0:
			_kick_in = 0.6
			Sound.play(&"slide_kick", -16.0, 1.4)
			_make_noise(&"slide", 2.0)
		if slide_s <= 0.0:
			_leave_slide_top()


## Into a vent at one of its mouths: `at_start` is the end of its path you are at.
func enter_vent(new_vent: Dictionary, at_start: bool) -> void:
	vent = new_vent
	vent_s = 0.0 if at_start else HouseLayout.vent_length(vent)
	_vent_dir = 1.0 if at_start else -1.0
	vent_still = 0.0
	_bang = 0.0
	climbing = null
	running = false
	crouching = true
	velocity = Vector3.ZERO
	_collider.disabled = true
	Sound.play(&"grate", -8.0, randf_range(0.9, 1.1))
	_make_noise(&"grate")


## Out of the vent at the end you reached, crouched on the floor.
func leave_vent() -> void:
	var path: PackedVector3Array = vent.path
	position = path[0] if vent_s <= 0.0 else path[path.size() - 1]
	vent = {}
	vent_still = 0.0
	crouching = true
	velocity = Vector3.ZERO
	_collider.disabled = false
	Sound.play(&"grate", -8.0, randf_range(0.8, 0.95))
	_make_noise(&"grate")


## Where on a vent's path a distance along it is, and which way it runs there.
static func vent_point(path: PackedVector3Array, s: float) -> Array[Vector3]:
	var left := s
	for i in range(1, path.size()):
		var piece := path[i].distance_to(path[i - 1])
		if left <= piece or i == path.size() - 1:
			var t := clampf(left / maxf(piece, 0.001), 0.0, 1.0)
			return [path[i - 1].lerp(path[i], t), (path[i] - path[i - 1]).normalized()]
		left -= piece
	return [path[path.size() - 1], Vector3.FORWARD]


## Crawling: forward goes the way you face along the duct (up a shaft when
## you look up), back goes the other way; leaving at either mouth.
func _crawl(delta: float, push: float, creep: bool) -> void:
	var path: PackedVector3Array = vent.path
	var length := HouseLayout.vent_length(vent)
	var here := vent_point(path, vent_s)
	if not driver.is_valid():
		var facing := -camera.global_basis.z
		var along := facing.dot(here[1])
		if absf(along) > 0.2:
			_vent_dir = signf(along)
	var speed := (CREEP if creep else CRAWL) * climb_scale
	var step := clampf(push, -1.0, 1.0) * _vent_dir * speed * delta
	vent_s += step
	if absf(step) < 0.0001:
		vent_still += delta
	else:
		vent_still = 0.0
		_bang += absf(step)
		if _bang >= BANG_EVERY:
			_bang -= BANG_EVERY
			Sound.play(&"vent_bang", -16.0 if creep else -8.0, randf_range(0.85, 1.15))
			_make_noise(&"vent_creep" if creep else &"vent")
	if vent_s <= 0.0 or vent_s >= length:
		vent_s = clampf(vent_s, 0.0, length)
		leave_vent()
		return
	position = vent_point(path, vent_s)[0]
	velocity = Vector3.ZERO
	_refill(delta)


## Dropping into the pit: no way back.
var falling := false
var climbing: Ladder
## The vent you are crawling through, or empty; how far along its path (metres).
var vent: Dictionary = {}
var vent_s := 0.0
## The slide you are riding (CR14), how far down it, and how fast.
var slide: Dictionary = {}
var slide_s := 0.0
var slide_v := 0.0
## Stopped at the jammed slide's clog.
var stuck := false
var _kicked := 0.0
var _kick_in := 0.0
var _ride_look := Vector2.ZERO
var _ride_bank := 0.0
var _ride_noise := 0.0
var _rush: AudioStreamPlayer
## Seconds you have kept still in the vent.
var vent_still := 0.0
var _vent_dir := 1.0
var _bang := 0.0
var noise := 0.0
var yaw := 0.0
var pitch := 0.0
var sensitivity := 1.0
## Set by the scripted player: func(player, delta) -> {dir: Vector3, run: bool, crouch: bool}
var driver := Callable()

var camera := Camera3D.new()
var battery := Battery.new()
var flashlight := Flashlight.new()
## Set by Night: the night this dreamer is in.
var night: Night
var _torch_model: MeshInstance3D
var _climb_moved := 0.0
var _mantle_time := -1.0
var _woke_at_msec := -1
var _mantle_from := Vector3.ZERO
var _mantle_to := Vector3.ZERO
var _mantle_crouch := false
var _breath_noise := 0.0
var _wind: AudioStreamPlayer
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
var _breath: AudioStreamPlayer
## Camera feel: roll from strafing, a spring that dips on landing, the run's
## wider view, and a tremor when something is close.
var _roll := 0.0
var _dip := 0.0
var _dip_speed := 0.0
var _fov_kick := 0.0
var _shake := Vector2.ZERO
var _sway := Vector2.ZERO
## Your forearms and hands in view (CR18).
var arms: FirstPersonArms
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
	flashlight.setup(battery)
	flashlight.calm = Store.settings.reduce_flashing
	flashlight.position = Vector3(0.28, -0.26, -0.2)
	camera.add_child(flashlight)
	# A rubber torch, its lens glowing; it lives in your right hand (CR18).
	var batch := MeshBatch.new()
	batch.add(&"cylinder", Transform3D(Basis(Vector3.RIGHT, PI / 2) * Basis.from_scale(Vector3(0.032, 0.15, 0.032)), Vector3(0, 0, -0.035)), Color(0.12, 0.12, 0.13), MeshBatch.Pattern.PLAIN)
	batch.add(&"cylinder", Transform3D(Basis(Vector3.RIGHT, PI / 2) * Basis.from_scale(Vector3(0.046, 0.05, 0.046)), Vector3(0, 0, -0.13)), Color(0.85, 0.2, 0.12))
	batch.add(&"cylinder", Transform3D(Basis(Vector3.RIGHT, PI / 2) * Basis.from_scale(Vector3(0.038, 0.01, 0.038)), Vector3(0, 0, -0.156)), Color(1.0, 0.95, 0.85), MeshBatch.Pattern.PLAIN, 1.6)
	_torch_model = batch.commit()
	_torch_model.layers = HouseBuilder.MOVING_LAYER
	_torch_model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Your own forearms and hands (CR18), the torch in the right.
	arms = FirstPersonArms.new()
	arms.torch = _torch_model
	camera.add_child(arms)
	arms.add_child(_torch_model)
	set_flashlight(false)
	_wind = AudioStreamPlayer.new()
	_wind.stream = Sound.stream(&"wind")
	_wind.volume_db = -80.0
	add_child(_wind)
	_breath = AudioStreamPlayer.new()
	_breath.stream = Sound.stream(&"breath")
	_breath.volume_db = -60.0
	add_child(_breath)
	_breath.play()


## Dust hanging in the air around you: invisible in the dark, glinting where
## a strip light or the torch catches it.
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
	if in_slide():
		return global_position + Vector3(0, RIDE_EYE, 0)
	if in_vent():
		return global_position + Vector3(0, CRAWL_EYE, 0)
	return global_position + Vector3(0, CROUCH_EYE if crouching else STAND_EYE, 0)


func in_vent() -> bool:
	return not vent.is_empty()


## Hidden in a vent by keeping still.
func vent_hidden() -> bool:
	return in_vent() and vent_still >= VENT_HIDE


## Facing as a world direction angle, where 0 looks along +Z.
func facing_yaw() -> float:
	return wrapf(yaw + PI, -PI, PI)


func flags() -> int:
	return (RUN_FLAG if running else 0) | (CROUCH_FLAG if crouching else 0) \
		| (FLASH_FLAG if flashlight.lit else 0) | (HIDDEN_FLAG if hidden else 0) \
		| (CLIMB_FLAG if climbing else 0) | (AIR_FLAG if not is_on_floor() and not climbing else 0) \
		| (DIG_FLAG if digging else 0) | (MANTLE_FLAG if _mantle_time >= 0.0 else 0) \
		| (VENT_FLAG if in_vent() else 0) | (HIDDEN_FLAG if vent_hidden() else 0) \
		| (WOKE_FLAG if just_woke() else 0) | (SLIDE_FLAG if in_slide() else 0)


## True for WOKE_SECONDS after respawn() (I7).
func just_woke() -> bool:
	return _woke_at_msec >= 0 and Time.get_ticks_msec() - _woke_at_msec < int(WOKE_SECONDS * 1000.0)


## What someone else needs to see of this dreamer.
func state() -> Dictionary:
	return {"pos": position, "yaw": yaw, "pitch": pitch, "flags": flags(), "anim": anim(), "battery": battery.charge}


func anim() -> StringName:
	if in_slide():
		return &"slide"
	if hidden or vent_hidden():
		return &"hide"
	if in_vent():
		return &"crawl"
	if climbing:
		return &"climb"
	if _mantle_time >= 0.0:
		return &"mantle"
	if digging:
		return &"dig"
	if not is_on_floor():
		return &"jump" if velocity.y > 0.0 else &"fall"
	if Vector2(velocity.x, velocity.z).length() < 0.3:
		return &"crouch" if crouching else &"idle"
	return &"run" if running else (&"crouch" if crouching else &"walk")


## Turns the torch on or off (the battery may refuse).
func set_flashlight(on: bool) -> void:
	flashlight_on = on and battery.can_light()
	flashlight.set_on(flashlight_on and not hidden)
	_torch_model.visible = not hidden


func toggle_flashlight() -> void:
	set_flashlight(not flashlight_on)
	Sound.play(&"click")
	_make_noise(&"flash_click")


func set_hidden(on: bool) -> void:
	hidden = on
	_collider.disabled = on
	velocity = Vector3.ZERO
	running = false
	climbing = null
	set_flashlight(flashlight_on)


## Back on your feet somewhere, as if you had just woken there.
func respawn(at: Vector3, new_yaw: float) -> void:
	falling = false
	frozen = false
	climbing = null
	vent = {}
	vent_still = 0.0
	if in_slide():
		_end_ride()
	hidden = false
	_collider.disabled = false
	_mantle_time = -1.0
	_wind.volume_db = -80.0
	stamina = 1.0
	winded = false
	place(at, new_yaw)
	_woke_at_msec = Time.get_ticks_msec()


func _make_noise(kind: StringName, loudness := -1.0) -> void:
	var amount: float = loudness if loudness >= 0.0 else float(LOUDNESS.get(kind, 2.0))
	noise = maxf(noise, amount * noise_scale)
	noise_made.emit(kind, position, amount * noise_scale)


func look_towards(point: Vector3) -> void:
	var to := point - camera.global_position
	yaw = atan2(-to.x, -to.z)
	pitch = atan2(to.y, Vector2(to.x, to.z).length())
	_apply_look()


func _unhandled_input(event: InputEvent) -> void:
	if frozen:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if in_slide():
			_look_in_tube(event.relative * 0.0022 * sensitivity)
		else:
			_turn(event.relative * 0.0022 * sensitivity)
	elif event.is_action_pressed(&"crouch") and not hidden and not in_vent() and not in_slide():
		crouching = not crouching
	elif event.is_action_pressed(&"flashlight") and not hidden:
		toggle_flashlight()


func _process(delta: float) -> void:
	_time += delta
	if battery.tick(delta, flashlight_on and not hidden):
		set_flashlight(false)
		Sound.play(&"click", -6.0, 0.7)
	if not frozen:
		var stick := Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
		if in_slide():
			_look_in_tube(stick * stick.length() * 2.8 * sensitivity * delta)
		else:
			_turn(stick * stick.length() * 2.8 * sensitivity * delta)
	_eye = move_toward(_eye, RIDE_EYE if in_slide() else (CRAWL_EYE if in_vent() else (CROUCH_EYE if crouching else STAND_EYE)), delta * (8.0 if in_slide() else 3.5))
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
	noise = 0.0
	if falling:
		_fall(delta)
		return
	var wish := Vector3.ZERO
	var want_run := false
	var want_jump := false
	var want_use := false
	var push := 0.0
	if driver.is_valid():
		var order: Dictionary = driver.call(self, delta)
		wish = order.dir
		want_run = order.run
		crouching = order.crouch or in_vent()
		push = order.get(&"vent", 0.0)
		want_jump = order.get(&"jump", false)
		want_use = order.get(&"climb", false)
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
		push = -input.y
	if in_slide():
		_ride(delta, push)
		return
	if in_vent():
		_crawl(delta, push, Input.is_action_pressed(&"crouch") and not driver.is_valid())
		return
	if _mantle_time >= 0.0:
		_mantle(delta)
		return
	if climbing:
		_climb(delta, wish, want_jump)
		return
	if _try_grab(wish, want_use):
		return
	# Pulling yourself up onto something: from a standing jump, or in the air.
	var after_jump := _physics_frames - _jump_frame < 50
	if (want_jump or (after_jump and not is_on_floor())) and wish.length() > 0.1 and not winded and stamina >= MANTLE_COST and velocity.y < 2.5:
		if _try_mantle(wish):
			return
	# A jump needs floor under you, room to stand, and wind in the lungs.
	if want_jump and is_on_floor() and not crouching and stamina >= JUMP_COST:
		velocity.y = JUMP_SPEED
		stamina = maxf(0.0, stamina - JUMP_COST)
		_rest = REFILL_DELAY
		_jump_frame = _physics_frames
		Sound.play(&"jump", -10.0, randf_range(0.95, 1.1))
		_make_noise(&"jump")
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
			_make_noise(&"gasp")
	else:
		_refill(delta)
	if winded:
		_breath_noise -= delta
		if _breath_noise <= 0.0:
			_breath_noise = 2.0
			_make_noise(&"breath")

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
		velocity.y = 0.0 if is_on_floor() else maxf(velocity.y - 18.0 * delta, -45.0)
	# A fresh landing is a thud; the leap itself is the jump sound.
	if _was_airborne and is_on_floor():
		Sound.play(&"land", -8.0, randf_range(0.9, 1.1))
		_make_noise(&"land", clampf(2.0 + 0.8 * _fall_speed, 3.0, 10.0))
		# Knees take the fall: the view dips and springs back.
		_dip_speed -= clampf(_fall_speed * 0.18, 0.3, 1.6)
		if night and night.spray and _fall_speed > 3.0:
			night.spray.splash(position, clampf(_fall_speed / 5.0, 0.4, 1.4))
			_make_noise(&"spray")
	if airborne:
		_fall_speed = maxf(0.0, -velocity.y)
	_was_airborne = airborne
	_shape.height = 1.0 if crouching else 1.7
	_collider.position.y = _shape.height / 2.0
	move_and_slide()
	# Below floor 1 there is nothing to land on.
	if position.y < -1.0:
		falling = true
		running = false
		set_flashlight(flashlight_on)

	var travelled := Vector2(get_real_velocity().x, get_real_velocity().z).length()
	var before := _stride
	_stride += travelled * delta / (2.3 if running else 1.5)
	if floori(before) != floori(_stride) and is_on_floor():
		# Wading through balls on a floor; padded vinyl up on top of things.
		var on_top := position.y - HouseLayout.floor_y(HouseLayout.level_at(position.y)) > HouseLayout.BALLS
		var floor_step := &"wet_step" if night and night.waterpark else &"step"
		Sound.play(&"deck_step" if on_top else floor_step, (-20.0 if crouching else (-5.0 if running else -12.0)) + (3.0 if on_top else 0.0), randf_range(0.9, 1.1))
		if not crouching:
			_make_noise(&"step_run" if running else &"step_walk")


## Dropping into the pit: the wind roars, the view tips down, and then it is over.
func _fall(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, delta * 2.0)
	velocity.z = move_toward(velocity.z, 0.0, delta * 2.0)
	velocity.y = maxf(velocity.y - 18.0 * delta, -45.0)
	position += velocity * delta
	pitch = move_toward(pitch, -1.25, delta * 0.8)
	_apply_look()
	_wind.volume_db = lerpf(-30.0, 2.0, clampf(-velocity.y / 30.0, 0.0, 1.0))
	if not _wind.playing:
		_wind.play()
	if position.y < HouseLayout.KILL_DEPTH:
		frozen = true
		_wind.volume_db = -80.0
		died.emit(&"pit")


## Grab a ladder or net you are touching and moving into, from the bottom, or
## from the top looking down.
func _try_grab(wish: Vector3, want_use: bool) -> bool:
	if night == null or crouching:
		return false
	# Scripted players only climb when they mean to.
	if driver.is_valid() and not want_use:
		return false
	for ladder in night.builder.ladders():
		var flat := Vector2(position.x - ladder.bottom.x, position.z - ladder.bottom.z)
		var toward_wall := -ladder.inward
		var across := absf(flat.dot(Vector2(ladder.inward.z, -ladder.inward.x)))
		var out := flat.dot(Vector2(ladder.inward.x, ladder.inward.z))
		var half := 0.95 if ladder.is_net else 0.5
		if across > half or out < -0.2 or out > 1.1:
			continue
		var looking := -Basis(Vector3.UP, yaw).z
		var into := (wish.dot(toward_wall) > 0.7 and looking.dot(toward_wall) > 0.5) or want_use
		var at_bottom := absf(position.y - ladder.bottom.y) < 1.0
		var at_top := absf(position.y - ladder.top.y) < 0.6 and pitch < -0.35
		if into and (at_bottom or at_top):
			climbing = ladder
			velocity = Vector3.ZERO
			running = false
			_climb_moved = 0.0
			position = ladder.hold_point(clampf(position.y - (0.4 if at_top else 0.0), ladder.bottom.y, ladder.top.y - 0.4))
			return true
	return false


func _climb(delta: float, wish: Vector3, want_jump: bool) -> void:
	var ladder := climbing
	if not is_instance_valid(ladder):
		climbing = null
		return
	if want_jump:
		climbing = null
		velocity = ladder.inward * 2.0 + Vector3.UP * 1.5
		_jump_frame = _physics_frames
		return
	var forward := -Basis(Vector3.UP, yaw).z
	var push := wish.dot(Vector3(forward.x, 0.0, forward.z).normalized())
	var direction := push * (1.0 if pitch > -0.35 else -1.0)
	var speed := (NET_SPEED if ladder.is_net else LADDER_SPEED) * climb_scale
	var y := position.y + direction * speed * delta
	_climb_moved += absf(direction * speed * delta)
	if _climb_moved >= RUNG:
		_climb_moved -= RUNG
		Sound.play(&"rung", -12.0, randf_range(0.85, 1.15))
		_make_noise(&"net" if ladder.is_net else &"ladder")
	if y >= ladder.top.y - 0.05:
		climbing = null
		place(ladder.exit_top, yaw)
		return
	if y <= ladder.bottom.y and direction < 0.0:
		climbing = null
		position = ladder.exit_bottom
		velocity = Vector3.ZERO
		return
	position = ladder.hold_point(maxf(y, ladder.bottom.y))
	velocity = Vector3.ZERO


## A ledge between knee and chin height in front, with room to stand on top.
func _try_mantle(wish: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var ahead := Vector3(wish.x, 0.0, wish.z).normalized()
	var chest := PhysicsRayQueryParameters3D.create(position + Vector3.UP * 0.25, position + Vector3.UP * 0.25 + ahead * 0.7, 1)
	var blocked := space.intersect_ray(chest)
	var knee := PhysicsRayQueryParameters3D.create(position + Vector3.UP * (MANTLE_LOW + 0.05), position + Vector3.UP * (MANTLE_LOW + 0.05) + ahead * 0.7, 1)
	if blocked.is_empty() and space.intersect_ray(knee).is_empty():
		return false
	var probe := position + ahead * 0.65
	var down := PhysicsRayQueryParameters3D.create(probe + Vector3.UP * (MANTLE_HIGH + 0.3), probe + Vector3.UP * MANTLE_LOW, 1)
	var hit := space.intersect_ray(down)
	if hit.is_empty() or (hit.normal as Vector3).y < 0.7:
		return false
	var rise: float = hit.position.y - position.y
	if rise < MANTLE_LOW or rise > MANTLE_HIGH:
		return false
	var top: Vector3 = hit.position + ahead * 0.3
	var stand := PhysicsRayQueryParameters3D.create(top + Vector3.UP * 0.05, top + Vector3.UP * 1.75, 1)
	_mantle_crouch = not space.intersect_ray(stand).is_empty()
	if _mantle_crouch:
		var low := PhysicsRayQueryParameters3D.create(top + Vector3.UP * 0.05, top + Vector3.UP * 1.05, 1)
		if not space.intersect_ray(low).is_empty():
			return false
	_mantle_from = position
	_mantle_to = top + Vector3.UP * 0.02
	_mantle_time = 0.0
	velocity = Vector3.ZERO
	stamina = maxf(0.0, stamina - MANTLE_COST)
	_rest = REFILL_DELAY
	Sound.play(&"deck_step", -6.0, 0.8)
	_make_noise(&"mantle")
	return true


func _mantle(delta: float) -> void:
	_mantle_time += delta / MANTLE_TIME
	var t := minf(_mantle_time, 1.0)
	# Up first, then over the edge.
	var up := smoothstep(0.0, 0.65, t)
	var over := smoothstep(0.35, 1.0, t)
	position = Vector3(lerpf(_mantle_from.x, _mantle_to.x, over), lerpf(_mantle_from.y, _mantle_to.y, up), lerpf(_mantle_from.z, _mantle_to.z, over))
	velocity = Vector3.ZERO
	if t >= 1.0:
		_mantle_time = -1.0
		if _mantle_crouch:
			crouching = true
		_was_airborne = false


func _refill(delta: float) -> void:
	_rest = maxf(0.0, _rest - delta)
	if _rest == 0.0:
		stamina = minf(1.0, stamina + delta / REFILL_TIME)
	if stamina >= RECOVER:
		winded = false


## Turning your head inside a tube: a little way, and it drifts back to the way you are going.
func _look_in_tube(amount: Vector2) -> void:
	_ride_look = (_ride_look - amount).clamp(-RIDE_LOOK, RIDE_LOOK)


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
	if not in_slide():
		_roll = lerpf(_roll, (-strafe * 0.035 + sin(_stride * PI) * 0.006 * moving) * (0.0 if calm else 1.0), 1.0 - exp(-delta * 8.0))
	# Fear: a fine tremor that grows as something closes in.
	var fear := 0.0 if calm or night == null else night.nearest_pressure()
	var tremor := Vector2(sin(_time * 37.0) * sin(_time * 13.0), sin(_time * 41.0 + 1.3) * sin(_time * 7.0)) * 0.004 * fear * fear
	_shake = _shake.lerp(tremor, 1.0 - exp(-delta * 20.0))
	camera.position = Vector3(bob_side * 0.5, _eye + (0.0 if hidden else bob_up - 0.01 + idle + _dip), 0.0)
	_fov_kick = lerpf(_fov_kick, (7.0 if running and _pace > WALK else 0.0) * amount, 1.0 - exp(-delta * 4.0))
	camera.fov = Store.settings.fov + _fov_kick
	_apply_look()
	# The hands lag behind the head and swing with the stride.
	_sway = _sway.lerp(Vector2(-strafe * 0.04, -_dip * 0.4), 1.0 - exp(-delta * 6.0))
	_pose_arms(moving, idle)


## Where your hands are (CR18), in the camera's space: the torch held out in the
## right, the left loose; both pump when you run, reach when you climb, go down
## flat when you crawl, mantle or ride.
func _pose_arms(moving: float, idle: float) -> void:
	arms.visible = not hidden
	if hidden:
		return
	var swing := sin(_stride * PI)
	var lift := absf(swing)
	var sway := Vector3(_sway.x, _sway.y + idle * 0.6, 0.0)
	var down := Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1))
	if in_vent() or in_slide() or _mantle_time >= 0.0:
		# Palms down on the duct, the tube or the ledge, reaching ahead in turn.
		var reach := sin(_time * 5.0) * 0.06 * float(in_vent() and velocity.length() > 0.2)
		var low := -0.3 if not in_slide() else -0.34
		var wide := 0.2 if not in_slide() else 0.33
		arms.arrange(1, Vector3(wide, low, -0.5 - reach) + sway, Basis(Vector3.UP, 0.15) * down, Vector3(-0.15, -0.05, -1), 1.0)
		arms.arrange(-1, Vector3(wide, low, -0.5 + reach) + sway, Basis(Vector3.UP, 0.15) * down, Vector3(-0.15, -0.05, -1), 0.15, 0.5)
		return
	if climbing != null:
		# Hand over hand: palms to the rungs, fingers up.
		var up := Basis(Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, -1, 0))
		var phase := _time * 4.0 * clampf(absf(velocity.y), 0.0, 1.0)
		for side in [1, -1]:
			var reach := sin(phase + (0.0 if side > 0 else PI)) * 0.09
			arms.arrange(side, Vector3(0.17, -0.02 + reach, -0.38) + sway, up, Vector3(-0.15, 0.85, -0.5), 1.0 if side > 0 else 0.6)
		return
	# Running pumps the arms; walking swings them a little.
	var pump := (0.11 if running else 0.04) * moving
	var torch_hand := Basis(Vector3.UP, 0.12) * Basis(Vector3.RIGHT, -0.58)
	arms.arrange(1, Vector3(0.20 + swing * 0.012 * moving, -0.19 - lift * 0.018 * moving, -0.36 - swing * pump * 0.4) + sway,
		torch_hand * Basis(Vector3.RIGHT, swing * 0.05 * moving), Vector3(-0.18, 0.12, -1), 1.0)
	# The free hand hangs half turned, palm down and in, the back of it towards you.
	var loose := Basis(Vector3.UP, -0.2) * Basis(Vector3.BACK, 0.8) * Basis(Vector3.RIGHT, -0.2 - (0.4 if running else 0.0) * moving)
	arms.arrange(-1, Vector3(0.23, -0.27 + swing * pump * 0.6, -0.38 + swing * pump) + sway, loose, Vector3(-0.25, 0.2 + (0.4 if running else 0.0), -1),
		0.3 + (0.45 if running else 0.0) * minf(moving, 1.0))


## The frame a jump was taken on holds the upward velocity; from the next
## frame, gravity owns it.
func _just_jumped() -> bool:
	return _jump_frame == _physics_frames
