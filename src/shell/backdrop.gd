class_name Backdrop
extends Node3D
## Behind the menus: the pit, and a few past selves standing in it with their backs to the light.

var _camera := Camera3D.new()
var _centre: Vector3
var _echoes: Array[Echo] = []
var _time := 0.0


func _ready() -> void:
	var layout := HouseLayout.generate(4)
	var room := Vector2i(1, 1)
	layout.themes[room] = &"rainbow"
	layout.furniture[room] = []
	var builder := HouseBuilder.new()
	builder.detailed = Store.settings.detailed
	builder.build(layout, 4)
	add_child(builder)
	_centre = HouseLayout.room_centre(room)
	builder.show_around(_centre)
	var pit := BallPit.new()
	pit.build(layout, Store.settings.detailed)
	add_child(pit)
	var wading: Array[Vector3] = []
	for i in 3:
		var echo := Echo.new()
		echo.track = EchoTrack.new()
		echo.track.night = i + 1
		echo.yaw = [0.55, 0.0, -0.6][i]
		echo.position = _centre + [Vector3(-2.2, 0, -0.9), Vector3(0.9, 0, -3.1), Vector3(2.5, 0, -0.5)][i]
		add_child(echo)
		echo.set_physics_process(false)
		echo.show_idle()
		_echoes.append(echo)
		wading.append(echo.position)
	pit.follow(_centre + Vector3(0, 0, 3.2), wading, 0.0)
	var environment := Environment.new()
	DreamLight.adjust(environment, Store.settings, false)
	var world := WorldEnvironment.new()
	world.environment = environment
	var eye := CameraAttributesPractical.new()
	DreamLight.eye(eye, Store.settings)
	eye.dof_blur_far_distance = 9.0
	world.camera_attributes = eye
	add_child(world)
	_camera.fov = 58.0
	add_child(_camera)
	_camera.make_current()


func _process(delta: float) -> void:
	_time += delta
	_camera.position = _centre + Vector3(sin(_time * 0.13) * 0.7, 1.5, 3.2)
	_camera.look_at(_centre + Vector3(sin(_time * 0.13) * 0.25, 1.45, -2.0))
	for i in _echoes.size():
		# Now and then one of them seems to notice the menu.
		_echoes[i].idle(delta, maxf(0.0, sin(_time * 0.35 + i * 2.1) - 0.45) * 1.5)
