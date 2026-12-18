class_name Partner
extends Node3D
## The other dreamer, seen across the network. Their machine sends PLAYER_STATE at
## 30 Hz; this body renders them through the Interpolator a beat behind, so the
## movement stays smooth through latency and loss (S3, S50). It carries the
## "Host"/"Guest" name tag, the partner's flashlight beam, and 3D footsteps and
## breathing (S4, S5).

var body := PersonBody.new()
var interp := Interpolator.new()
## The name tag: &"Host" when this is the guest's partner, &"Guest" otherwise.
var who := &"Guest"
var label: Label3D
var flash: SpotLight3D

var _latest_time := -1.0
var _latest_flags := 0
var _last_pos := Vector3.INF
var _step_acc := 0.0
var _breath_timer := 2.0
var _flash_lit := false


## Hang the name tag and the flashlight on the body, and label it.
func setup(name_tag: StringName) -> void:
	who = name_tag
	add_child(body)
	_build_label()
	_build_flash()


func _build_label() -> void:
	label = Label3D.new()
	label.text = String(who)
	label.font_size = 44
	label.pixel_size = 0.0035
	label.outline_size = 6
	label.modulate = Color(0.62, 0.82, 1.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	body.name_anchor.add_child(label)


func _build_flash() -> void:
	flash = SpotLight3D.new()
	flash.light_energy = 1.4
	flash.spot_range = 16.0
	flash.spot_angle = 50.0
	flash.spot_angle_attenuation = 1.0
	# At the partner's shoulder, aimed where they look: the body faces +Z, and a
	# SpotLight3D shines down its -Z, so the light is turned half around.
	flash.position = Vector3(0.12, 1.35, 0.12)
	flash.rotation = Vector3(0, PI, 0)
	flash.visible = false
	body.add_child(flash)


## Seconds older than the newest state before a state means a clock reversal.
const STALE_RESET := 1.0


## Fold one PLAYER_STATE into the buffer. `time` is the sender's clock.
func push_state(time: float, pos: Vector3, yaw: float, pitch: float, flags: int, anim: int, battery: float) -> void:
	# Clock reversal: the lobby's last PLAYER_STATE (on the lobby clock) can leak
	# into the night buffer during the lobby->night switch, and the lobby clock runs
	# ahead of the night clock. A state older than the newest one seen means a stale
	# stream arrived after a fresh one - drop the buffer so the body re-converges on
	# the night stream instead of rendering the stale lobby states at PAD_POS.
	#
	# CR9: an ordinary late or repeated packet (unreliable transfer reorders them)
	# is only a little older; drop it alone instead of wiping the buffer, which
	# made the body jump. A real clock reversal is more than STALE_RESET old.
	if time <= _latest_time:
		if _latest_time - time > STALE_RESET:
			interp.clear()
			_latest_time = -1.0
			_last_pos = Vector3.INF
		else:
			return
	# I7: the partner just woke somewhere new - jump there, do not slide.
	if (flags & Player.WOKE_FLAG) != 0:
		interp.clear()
	interp.push({"pos": pos, "yaw": yaw, "pitch": pitch, "anim": anim, "battery": battery}, time)
	_latest_flags = flags
	_latest_time = maxf(_latest_time, time)


func _process(delta: float) -> void:
	if not interp.has_states():
		# No state yet: the partner is not in the room (the lobby and the night
		# add them on connect, before any PLAYER_STATE has arrived).
		body.visible = false
		return
	body.visible = true
	# Render a beat behind the newest state, so the buffer always brackets it.
	var state := interp.sample(_latest_time - Interpolator.BUFFER)
	if state.is_empty():
		return
	var pos: Vector3 = state.pos
	var yaw: float = state.yaw
	body.position = pos
	# The body faces +Z; the player's yaw faces -Z, so it turns half around.
	body.rotation = Vector3(0, yaw + PI, 0)
	body.stance = PersonBody.anim_name(int(state.anim))
	# Distance from the last rendered spot is the stride - unless they teleported.
	var moved := 0.0
	if _last_pos != Vector3.INF:
		moved = pos.distance_to(_last_pos)
		if moved > 2.5:
			moved = 0.0  # a respawn or snap-back: reposition, don't stride
	_last_pos = pos
	body.moved = moved
	_update_flash()
	_update_audio(moved, delta)


func _update_flash() -> void:
	var lit := (_latest_flags & Player.FLASH_FLAG) != 0
	if lit != _flash_lit:
		_flash_lit = lit
		flash.visible = lit


func _update_audio(moved: float, delta: float) -> void:
	var speed := moved / maxf(delta, 0.001)
	var stepping := body.stance == &"walk" or body.stance == &"run" or body.stance == &"crawl"
	if speed > 0.5 and stepping:
		_step_acc += moved
		if _step_acc > 0.75:
			_step_acc = 0.0
			Sound.play_at(&"step", body.position + Vector3(0, 0.1, 0), -7.0)
	else:
		_step_acc = 0.0
	_breath_timer -= delta
	if _breath_timer <= 0.0:
		_breath_timer = randf_range(1.5, 3.0) if speed > 2.0 else randf_range(3.5, 6.5)
		Sound.play_at(&"breath", body.position + Vector3(0, 1.4, 0), -10.0)