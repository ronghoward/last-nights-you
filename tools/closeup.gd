extends Node
## Look at the Tall One: it stands in a room of the house and you walk round it.
## Drag with the mouse to orbit, wheel to zoom, keys to change what it does.
## godot --path . res://tools/closeup.tscn
## For a still picture: -- out=/some/file.jpg [stance=stand] [view=front|side|face|back] [mouth=0.5] [light=work]
## A vent instead, from outside its grate or crawling inside: -- out=/some/file.jpg vent=out|in
## The waterpark's monster instead of the grinner: model=hollow, or the Screamer: model=screamer (also with night=monster|scare).

const HELP := "Drag: orbit   Wheel: zoom   1 stand  2 listen  3 stalk  4 run  5 jumpscare  6 climb  7 drop  8 duck  9 check\nActs: Z sniff  X peek  C twitch  V stretch  B scratch\nM mouth   F flashlight   L work light   W walk   H head close-up   Esc quit"

var backdrop: Backdrop
var body := TallBody.new()
var flashlight := Flashlight.new()
var work := DirectionalLight3D.new()
var out := ""
var view := "front"
var frames := 0
var yaw := 0.3
var pitch := 0.12
var distance := 4.2
var target_height := 1.6
var walking := false
var walk_angle := 0.0
var dragging := false
var centre := Vector3.ZERO
var label := Label.new()


var vent_night: Night
var vent_view := ""
var model := &"grinner"
var shot_time := 0.0


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("vent="):
			vent_view = argument.substr(5)
		elif argument.begins_with("out="):
			out = argument.substr(4)
		elif argument.begins_with("night="):
			vent_view = argument.substr(6)
		elif argument.begins_with("model="):
			model = StringName(argument.substr(6))
	body.use_model(model)
	if vent_view in ["monster", "scare"]:
		_show_monster()
		return
	if vent_view.begins_with("hall"):
		_show_hall()
		return
	if vent_view == "partner":
		_show_partner()
		return
	if vent_view != "":
		_show_vent()
		return
	backdrop = Backdrop.new()
	add_child(backdrop)
	backdrop.set_process(false)
	centre = HouseLayout.room_centre(Vector3i(1, 1, 0))
	add_child(body)
	body.position = centre
	var camera: Camera3D = backdrop._camera
	camera.fov = 50.0
	flashlight.setup(Battery.new())
	camera.add_child(flashlight)
	flashlight.position = Vector3(0.2, -0.15, 0)
	flashlight.set_on(true)
	work.rotation = Vector3(-0.7, 0.6, 0)
	work.light_energy = 0.8
	work.visible = false
	add_child(work)
	for argument in OS.get_cmdline_user_args():
		var pair := argument.split("=", true, 1)
		if pair.size() < 2:
			continue
		match pair[0]:
			"out":
				out = pair[1]
			"stance":
				body.stance = StringName(pair[1])
			"act":
				body.start_act(StringName(pair[1]))
			"mouth":
				body.mouth = float(pair[1])
			"light":
				work.visible = pair[1] == "work"
			"view":
				view = pair[1]
	if out != "":
		match view:
			"side":
				yaw = PI * 0.5
				distance = 3.3
			"back":
				yaw = PI
			"face":
				distance = 1.0
				target_height = -1.0
				pitch = 0.02
			_:
				yaw = 0.25
	var layer := CanvasLayer.new()
	add_child(layer)
	label.text = HELP
	label.position = Vector2(16, 12)
	label.add_theme_color_override(&"font_color", Color(1, 1, 1, 0.8))
	label.visible = out == ""
	layer.add_child(label)


## A night with the player at the first vent: outside its grate, or inside it.
func _show_vent() -> void:
	vent_night = Night.new()
	vent_night.setup(RunState.begin(11, false))
	add_child(vent_night)
	var vent: Dictionary = vent_night.layout.open_vents(vent_night.plan.size)[0]
	for room: Vector3i in vent.rooms:
		vent_night.builder.build_now(room)
	var path: PackedVector3Array = vent.path
	var player := vent_night.player
	player.driver = func(_p: Player, _d: float) -> Dictionary: return {"dir": Vector3.ZERO, "run": false, "crouch": true, "vent": 0.0}
	player.set_flashlight(true)
	if vent_view == "in":
		player.place(path[0], 0.0)
		player.enter_vent(vent, true)
		player.vent_s = 2.0
		player.position = Player.vent_point(path, 2.0)[0]
		player.look_towards(path[2] + Vector3(0, 0.38, 0))
	else:
		var back := (path[0] - path[1]) * Vector3(1, 0, 1)
		player.driver = func(_p: Player, _d: float) -> Dictionary: return {"dir": Vector3.ZERO, "run": false, "crouch": false, "vent": 0.0}
		player.place(path[0] + back.normalized() * 2.2, 0.0)
		player.look_towards(path[1] + Vector3(0, -0.3, 0))


## The waterpark hall (CR14): `night=hall` from the gallery, `night=hall_floor`
## from the ground, `night=hall_ride` riding the blue slide (`at=` metres down
## it); `light=work` floods the hall to see its shape.
func _show_hall() -> void:
	vent_night = Night.new()
	var run := RunState.begin(11, false)
	run.night = 2
	vent_night.setup(run)
	add_child(vent_night)
	var player := vent_night.player
	player.driver = func(_p: Player, _d: float) -> Dictionary: return {"dir": Vector3.ZERO, "run": false, "crouch": false}
	player.set_flashlight(true)
	vent_night.tall.set_physics_process(false)
	vent_night.tall.visible = false
	var at := 0.0
	var lit := false
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("at="):
			at = float(argument.substr(3))
		elif argument == "light=work":
			lit = true
	if lit:
		var sun := DirectionalLight3D.new()
		sun.rotation = Vector3(-1.0, 0.7, 0)
		sun.light_energy = 1.2
		add_child(sun)
		var fill := DirectionalLight3D.new()
		fill.rotation = Vector3(-0.6, -2.3, 0)
		fill.light_energy = 0.6
		add_child(fill)
	match vent_view:
		"hall_floor":
			player.place(Vector3(3.0, 0.0, 44.0), 0.0)
			player.look_towards(Vector3(24.0, 3.0, 20.0))
		"hall_red":
			player.place(Vector3(28.5, 0.0, 30.5), 0.0)
			player.look_towards(Vector3(36.0, 3.0, 36.0))
		"hall_gallery":
			player.place(Vector3(44.0, 8.4, 38.0), 0.0)
			player.look_towards(Vector3(20.0, 0.0, 20.0))
		"hall_blue":
			player.place(Vector3(13.0, 0.0, 22.5), 0.0)
			player.look_towards(Vector3(12.0, 5.5, 12.0))
		"hall_ride":
			var slide: Dictionary = vent_night.layout.slides[0]
			player.place(WaterHall.mouth(slide), 0.0)
			player.enter_slide(slide)
			player.slide_s = at
			player.slide_v = 6.0
		_:
			player.place(Vector3(3.0, 8.4, 3.0), 0.0)
			player.look_towards(Vector3(26.0, 2.0, 26.0))


## The dreamer as your co-op partner sees them (CR15): `night=partner
## pose=walk|run|idle|crouch|climb|crawl|slide|hide`, in the ball-pit on night 1.
var partner_body: PersonBody
var partner_walks := false


func _show_partner() -> void:
	vent_night = Night.new()
	vent_night.setup(RunState.begin(11, false))
	add_child(vent_night)
	var player := vent_night.player
	player.driver = func(_p: Player, _d: float) -> Dictionary: return {"dir": Vector3.ZERO, "run": false, "crouch": false}
	player.set_flashlight(true)
	vent_night.tall.set_physics_process(false)
	vent_night.tall.visible = false
	var pose := &"idle"
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("pose="):
			pose = StringName(argument.substr(5))
	partner_body = PersonBody.new()
	partner_body.stance = pose
	partner_walks = pose in [&"walk", &"run", &"crouch", &"crawl"]
	var ahead := -Basis(Vector3.UP, player.yaw).z
	vent_night.add_child(partner_body)
	partner_body.position = player.position + ahead * 2.6
	partner_body.rotation.y = atan2(ahead.x, ahead.z) + PI - 0.6
	player.look_towards(partner_body.position + Vector3(0, 1.0, 0))
	var lamp := OmniLight3D.new()
	lamp.position = player.position + Vector3(0.5, 2.2, 0)
	lamp.light_energy = 1.4
	lamp.omni_range = 6.0
	vent_night.add_child(lamp)


func _walk_partner(delta: float) -> void:
	if partner_body and partner_walks:
		partner_body.moved = delta * (4.5 if partner_body.stance == &"run" else 1.4)


## A night with the Tall One standing in view, or catching you.
func _show_monster() -> void:
	vent_night = Night.new()
	var run := RunState.begin(11, false)
	# Waterpark nights (even) bring the Hollow, every third night the Screamer.
	run.night = 2 if model == &"hollow" else (3 if model == &"screamer" else run.night)
	vent_night.setup(run)
	add_child(vent_night)
	var player := vent_night.player
	player.driver = func(_p: Player, _d: float) -> Dictionary: return {"dir": Vector3.ZERO, "run": false, "crouch": false}
	player.set_flashlight(true)
	var tall := vent_night.tall
	var ahead := -Basis(Vector3.UP, player.yaw).z
	tall.time = 100.0
	tall.present = true
	tall.visible = true
	tall.position = player.position + ahead * 5.5
	tall.yaw = atan2(-ahead.x, -ahead.z)
	tall.brain.state = MonsterBrain.State.STALK
	tall.set_physics_process(false)
	tall._animate(0.0)
	player.look_towards(tall.position + Vector3(0, 2.2, 0))
	if vent_view == "scare":
		get_tree().create_timer(0.3).timeout.connect(func() -> void: vent_night._on_caught_player(0))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			dragging = button.pressed
		elif button.button_index == MOUSE_BUTTON_WHEEL_UP and button.pressed:
			distance = maxf(0.6, distance * 0.9)
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN and button.pressed:
			distance = minf(9.0, distance * 1.1)
	elif event is InputEventMouseMotion and dragging:
		var motion := event as InputEventMouseMotion
		yaw -= motion.relative.x * 0.006
		pitch = clampf(pitch + motion.relative.y * 0.004, -0.4, 1.2)
	elif event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).keycode:
			KEY_1:
				body.stance = &"stand"
			KEY_2:
				body.stance = &"listen"
			KEY_3:
				body.stance = &"stalk"
			KEY_4:
				body.stance = &"run"
				walking = true
			KEY_5:
				body.stance = &"scare"
				body.mouth = 1.0
			KEY_6:
				body.stance = &"climb"
				walking = true
			KEY_7:
				body.stance = &"drop"
				walking = false
			KEY_8:
				body.stance = &"duck"
				walking = false
			KEY_9:
				body.stance = &"check"
				walking = false
			KEY_Z:
				body.start_act(&"sniff")
			KEY_X:
				body.start_act(&"peek")
			KEY_C:
				body.start_act(&"twitch")
			KEY_V:
				body.start_act(&"stretch")
			KEY_B:
				body.start_act(&"scratch")
			KEY_M:
				body.mouth = 0.0 if body.mouth > 0.2 else (1.0 if body.stance == &"scare" else 0.45)
			KEY_F:
				flashlight.set_on(not flashlight.lit)
			KEY_L:
				work.visible = not work.visible
			KEY_W:
				walking = not walking
			KEY_H:
				target_height = -1.0 if target_height > 0.0 else 1.6
				distance = 1.0 if target_height < 0.0 else 4.2
			KEY_ESCAPE:
				get_tree().quit()


func _process(delta: float) -> void:
	_walk_partner(delta)
	frames += 1
	if vent_night:
		shot_time += delta
		var ready := shot_time > 0.75 if vent_view == "scare" else frames == 90
		if out != "" and ready:
			get_viewport().get_texture().get_image().save_jpg(out, 0.9)
			get_tree().quit()
		return
	if walking:
		var speed := 3.2 if body.stance == &"run" else 0.9
		var radius := 1.6
		walk_angle += speed * delta / radius
		body.position = centre + Vector3(sin(walk_angle), 0, cos(walk_angle)) * radius
		body.rotation.y = walk_angle + PI * 0.5
		body.moved = speed * delta
	var camera: Camera3D = backdrop._camera
	var look := body.position + Vector3(0, target_height, 0) if walking else centre + Vector3(0, target_height, 0)
	if target_height < 0.0:
		look = body.head_position()
	var around := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	camera.global_position = look + around * distance
	camera.look_at(look)
	body.focus_point = camera.global_position
	if out != "" and frames == 90:
		get_viewport().get_texture().get_image().save_jpg(out, 0.9)
		get_tree().quit()
