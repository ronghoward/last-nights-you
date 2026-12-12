class_name Jumpscare
extends Node
## When it catches you (monster rules J1-J3): its face fills your view, the
## slit splits open, it screeches; then black. Gentle Sleep: slower and
## quieter, no lunge. Reduce flashing: no flash and no shake.

signal finished

const FULL := 1.6
const GENTLE := 0.8


## Plays on `camera`. Awaitable: emits `finished` at the end.
func play(camera: Camera3D, gentle: bool, calm: bool) -> void:
	var body := TallBody.new()
	body.stance = &"scare"
	body.mouth = 0.0
	body.scale = Vector3.ONE
	camera.add_child(body)
	# Facing the camera, its head at eye height.
	var start := -1.5 if gentle else -1.2
	body.position = Vector3(0, -2.7, start)
	var light := OmniLight3D.new()
	light.light_color = Color(0.75, 0.82, 1.0)
	light.light_energy = 1.6
	light.omni_range = 4.0
	light.position = Vector3(0.6, 0.5, -0.2)
	camera.add_child(light)
	var layer := CanvasLayer.new()
	layer.layer = 50
	var cover := ColorRect.new()
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.color = Color(1, 1, 1, 0)
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(cover)
	add_child(layer)
	Sound.play(&"caught", -12.0 if gentle else 0.0, 0.8)
	var length := GENTLE if gentle else FULL
	var time := 0.0
	var flashed := false
	while time < length:
		var delta := get_process_delta_time()
		time += delta
		var lunge := clampf((time - 0.1) / 0.25, 0.0, 1.0)
		body.mouth = clampf(time / (0.6 if gentle else 0.3), 0.0, 1.0)
		# Keep the face square in view, just under the eyes.
		var face := camera.to_local(body.head_position())
		body.position.y -= face.y + 0.05
		body.position.x -= face.x
		# The lunge: its face from arm's length to a hand's breadth away.
		var wanted := start if gentle else lerpf(start, -0.3, ease(lunge, 0.4))
		body.position.z -= face.z - wanted
		if not gentle and not calm:
			var shake := 0.08 * clampf(1.0 - time / 0.8, 0.0, 1.0)
			camera.h_offset = randf_range(-shake, shake)
			camera.v_offset = randf_range(-shake, shake)
			if not flashed and time > 0.35:
				flashed = true
				cover.color = Color(1, 1, 1, 0.9)
				await get_tree().process_frame
				await get_tree().process_frame
				cover.color = Color(1, 1, 1, 0)
				continue
		# The last stretch fades to black.
		cover.color = Color(0, 0, 0, clampf((time - (length - 0.35)) / 0.35, 0.0, 1.0))
		await get_tree().process_frame
	camera.h_offset = 0.0
	camera.v_offset = 0.0
	body.queue_free()
	light.queue_free()
	layer.queue_free()
	finished.emit()
