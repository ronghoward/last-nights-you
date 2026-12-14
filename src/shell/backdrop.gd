class_name Backdrop
extends Node3D
## Behind the menus: one room of the pit, a ladder going up into the dark.

## A menu backdrop is blurred and half-hidden by the menu: when true it skips
## the night's costliest effects (bounced light, volumetric fog, screen-space
## reflections and indirect light). The monster viewer keeps the full look.
var light := false

var _camera := Camera3D.new()
var _centre: Vector3
var _time := 0.0


func _ready() -> void:
	var layout := HouseLayout.generate(4)
	var room := Vector3i(1, 1, 0)
	layout.themes[room] = &"rainbow"
	layout.furniture[room] = []
	layout.gaps.erase(room)
	var builder := HouseBuilder.new()
	builder.detailed = Store.settings.detailed
	builder.build(layout, HouseLayout.CORE)
	add_child(builder)
	_centre = HouseLayout.room_centre(room)
	builder.build_now(room)
	for step: Vector3i in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1)]:
		builder.build_now(room + step)
	var pit := BallPit.new()
	pit.build(layout, Store.settings.detailed)
	add_child(pit)
	pit.follow(_centre + Vector3(0, 0, 3.2), [], 0.0, 0)
	var environment := Environment.new()
	DreamLight.adjust(environment, Store.settings, false)
	if light:
		environment.sdfgi_enabled = false
		environment.volumetric_fog_enabled = false
		environment.ssr_enabled = false
		environment.ssil_enabled = false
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
