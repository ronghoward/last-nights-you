extends Node
## Renders a past self up close, awake and staring at the camera, for visual
## checks of skin, mouth and drool. Not exported.
## godot --path . res://tools/closeup.tscn -- out=/some/file.jpg

var frames := 0
var backdrop: Backdrop
var out := "user://closeup.jpg"


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("out="):
			out = argument.substr(4)
	backdrop = Backdrop.new()
	add_child(backdrop)


func _process(delta: float) -> void:
	frames += 1
	if frames < 3:
		return
	backdrop.set_process(false)
	var echo: Echo = backdrop._echoes[0]
	var head := echo.global_position + Vector3(0, 2.2, 0)
	var cam: Camera3D = backdrop._camera
	cam.fov = 45.0
	var front := HouseLayout.facing(echo.yaw)
	cam.global_position = echo.global_position + front * 1.5 + Vector3(0.35, 1.9, 0)
	cam.look_at(head - Vector3(0, 0.15, 0))
	echo._body.focus_point = cam.global_position
	echo._body.focus = 1.0
	echo._body.reach = 1.0
	echo.idle(delta, 1.0 if frames > 60 else 0.6)
	if frames == 150:
		get_viewport().get_texture().get_image().save_jpg(out, 0.9)
		get_tree().quit()
