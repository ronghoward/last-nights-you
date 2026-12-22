class_name Jumpscare
extends Node
## When it catches you (monster rules J1-J3, CR10 G7): its hands close on you
## from both sides, it drags you up to its face, the jaw drops and it roars;
## then black. Gentle Sleep: slower and quieter, no lunge. Reduce flashing: no
## flash and no shake.

signal finished

const FULL := 2.7
const GENTLE := 1.6
## When the hands have you, when you are at its face, when it roars.
const GRABBED := 0.22
const PULLED := 0.62


## Plays on `camera`. Awaitable: emits `finished` at the end. `kind` is the
## monster that caught you (TallBody.MODELS).
func play(camera: Camera3D, gentle: bool, calm: bool, kind := &"grinner") -> void:
	var body := TallBody.new(kind)
	body.stance = &"scare"
	body.mouth = 0.0
	body.scale = Vector3.ONE
	camera.add_child(body)
	# Facing the camera, its head at eye height, its hands already on their way.
	var start := -1.7
	var close := -0.95 if gentle else -0.62
	body.position = Vector3(0, -(TallBody.MODELS[body.kind].head as Vector3).y, start)
	body.focus_point = camera.global_position
	body.grab = PackedVector3Array([camera.to_global(Vector3(-0.8, -0.7, -0.9)), camera.to_global(Vector3(0.8, -0.7, -0.9))])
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
	Sound.play(&"joint_crack", -8.0 if gentle else 0.0, 0.8)
	var length := GENTLE if gentle else FULL
	var time := 0.0
	var flashed := false
	var roared := false
	while time < length:
		var delta := get_process_delta_time()
		time += delta
		# Its hands shut on your shoulders, at the edges of your view.
		var grip := ease(clampf(time / GRABBED, 0.0, 1.0), 0.5)
		var tremble := 0.0 if calm else 0.012 * sin(time * 47.0)
		for i in 2:
			var side := -1.0 if i == 0 else 1.0
			body.grab[i] = camera.to_global(Vector3(side * 0.8, -0.7, -0.9).lerp(Vector3(side * 0.33, -0.27 + tremble, -0.52), grip))
		body.focus_point = camera.global_position
		# The jaw drops as you reach its face, and stays open.
		body.mouth = smoothstep(PULLED - 0.12, PULLED + 0.18, time)
		# Keep the face square in view, the open mouth at eye level.
		var face := camera.to_local(body.head_position())
		body.position.y -= face.y - 0.03 * body.mouth
		body.position.x -= face.x
		# The pull: from arm's length to its teeth, then a last lean in.
		var pull := ease(clampf((time - GRABBED) / (PULLED - GRABBED), 0.0, 1.0), 0.35 if not gentle else 1.0)
		var wanted := lerpf(start, close, pull)
		if not gentle:
			wanted += 0.1 * smoothstep(PULLED + 0.4, length, time)
		body.position.z -= face.z - wanted
		if not roared and time >= PULLED - 0.06:
			roared = true
			Sound.play(&"wail" if kind == &"screamer" else &"roar", -13.0 if gentle else 2.0, 1.0)
		if not gentle and not calm:
			# You are wrenched forward, then the roar shakes everything.
			var wrench := 0.1 * clampf(1.0 - absf(time - GRABBED) / 0.2, 0.0, 1.0)
			var rattle := 0.035 * clampf((time - PULLED) / 0.15, 0.0, 1.0) * clampf((length - time) / 0.8, 0.0, 1.0)
			camera.h_offset = randf_range(-1.0, 1.0) * (wrench + rattle)
			camera.v_offset = randf_range(-1.0, 1.0) * (wrench + rattle)
			if not flashed and time > PULLED:
				flashed = true
				cover.color = Color(1, 1, 1, 0.7)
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
