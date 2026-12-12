class_name Hud
extends CanvasLayer
## In-night information. Quiet until something matters.

var night: Night
var prompt := ""
var map := DreamMap.new()

var _view := ColorRect.new()
var _art := Control.new()
var _prompt := UiKit.label("", 22)
var _hint := UiKit.label("", 23)
var _hint_panel := PanelContainer.new()
var _title := UiKit.label("", 64, UiKit.GOLD)
var _subtitle := UiKit.label("", 25)
var _warning := UiKit.label("", 28, UiKit.DANGER)
## What the Tall One says: always subtitled, low on the screen.
var _voice := UiKit.label("", 26, Color(0.86, 0.84, 0.80))
var _voice_time := 0.0
var _glitch := 0.0
var _hint_time := 0.0
var _warning_time := 0.0
var _key_pulse := 0.0
var _eye := 0.0
var _hiding := 0.0
var _glow := 0.0
var _danger := 0.0
var _last_look := Vector2.INF
var _blur := Vector2.ZERO
var _black := ColorRect.new()
var _death_text := UiKit.label("", 40, UiKit.PAPER)
## Seconds the battery stays on screen after the flashlight is touched.
var _battery_shown := 0.0
var _was_lit := false
var _dead := false


func _ready() -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://src/shell/dream_view.gdshader")
	_view.material = material
	var root := Control.new()
	root.theme = UiKit.theme()
	add_child(root)
	_fill(root)
	for layer: Control in [_view, _art]:
		root.add_child(layer)
		_fill(layer)
	_art.draw.connect(_draw_art)
	_place(root, _prompt, 0.64, 0.7)
	_hint_panel.add_theme_stylebox_override(&"panel", UiKit.box(Color(UiKit.INK, 0.88), Color(0.35, 0.40, 0.66), 14))
	_hint_panel.add_child(_hint)
	var holder := CenterContainer.new()
	holder.add_child(_hint_panel)
	_place(root, holder, 0.74, 0.84)
	_place(root, _title, 0.26, 0.36)
	_place(root, _subtitle, 0.37, 0.48)
	_place(root, _warning, 0.15, 0.2)
	_place(root, _voice, 0.86, 0.94)
	_voice.add_theme_constant_override(&"outline_size", 12)
	_black.color = Color(0.0, 0.0, 0.0, 0.0)
	root.add_child(_black)
	_fill(_black)
	_place(root, _death_text, 0.44, 0.56)
	_death_text.modulate.a = 0.0
	root.add_child(map)
	_fill(map)
	map.night = night
	map.visible = false
	_hint_panel.visible = false


func announce(title: String, subtitle: String) -> void:
	_title.text = title
	_subtitle.text = subtitle
	for text: Label in [_title, _subtitle]:
		text.modulate.a = 0.0
		var tween := create_tween()
		tween.tween_property(text, "modulate:a", 1.0, 0.8)
		tween.tween_interval(2.4)
		tween.tween_property(text, "modulate:a", 0.0, 1.2)


func hint(text: String, seconds: float) -> void:
	_hint.text = text
	_hint_time = seconds
	_hint_panel.visible = true


## The Tall One's words, held for `seconds`.
func subtitle(text: String, seconds: float) -> void:
	_voice.text = text
	_voice_time = seconds


## A torn moment when it speaks about the game itself (none with Reduce flashing).
func glitch() -> void:
	if not Store.settings.reduce_flashing:
		_glitch = 0.3


func is_hinting() -> bool:
	return _hint_time > 0.0


## The night is over: nothing more to say.
func go_quiet() -> void:
	prompt = ""
	_hint_time = 0.0
	_warning_time = 0.0
	map.visible = false


func flash_warning(text: String) -> void:
	_warning.text = text
	_warning_time = 2.5


## After a fall: hold black with a word, until `wake`.
func fade_death(text: String) -> void:
	_dead = true
	_death_text.text = text
	var tween := create_tween()
	tween.tween_property(_black, "color:a", 1.0, 0.15)
	tween.tween_property(_death_text, "modulate:a", 1.0, 0.3)


func wake() -> void:
	_dead = false
	var tween := create_tween()
	tween.tween_property(_death_text, "modulate:a", 0.0, 0.3)
	tween.tween_property(_black, "color:a", 0.0, 0.8)


func pulse_keys() -> void:
	_key_pulse = 1.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"map") and not night.over:
		map.visible = not map.visible
		Sound.play(&"click", -8.0)


func _process(delta: float) -> void:
	_prompt.text = prompt
	_hint_time -= delta
	_hint_panel.visible = _hint_time > 0.0
	_warning_time -= delta
	_warning.visible = _warning_time > 0.0
	_voice_time -= delta
	_voice.visible = _voice_time > 0.0
	if _voice.visible and not Store.settings.reduce_flashing:
		_voice.position.x = randf_range(-1.5, 1.5)
	_glitch = maxf(0.0, _glitch - delta)
	_view.position.x = randf_range(-24.0, 24.0) if _glitch > 0.0 else 0.0
	_key_pulse = move_toward(_key_pulse, 0.0, delta)
	var suspicion := night.highest_suspicion()
	_eye = lerpf(_eye, suspicion, 1.0 - exp(-delta * 10.0))
	_hiding = move_toward(_hiding, float(night.inside != null), delta * 4.0)
	_glow = 0.0
	# Falling into the pit: the dark closes in long before the bottom.
	if not _dead:
		var depth := night.player.position.y
		_black.color.a = clampf(inverse_lerp(-1.0, HouseLayout.FADE_FROM - 6.0, depth), 0.0, 1.0) if night.player.falling else 0.0
	var lit := night.player.flashlight_on
	if lit != _was_lit:
		_battery_shown = 3.0
		_was_lit = lit
	_battery_shown = maxf(0.0, _battery_shown - delta)
	_danger = move_toward(_danger, maxf(1.0 if night.chasers() > 0 else suspicion * 0.45, night.nearest_pressure() * 0.8), delta * 1.5)
	Sound.danger = _danger
	var material: ShaderMaterial = _view.material
	material.set_shader_parameter(&"danger", _danger)
	material.set_shader_parameter(&"hiding", _hiding)
	material.set_shader_parameter(&"insight", _glow)
	material.set_shader_parameter(&"distortion", 0.0 if Store.settings.reduce_flashing else 1.0)
	_update_turn_blur(material, delta)
	_art.queue_redraw()


func _draw_art() -> void:
	var size := _art.size
	# Day and keys.
	_text(Vector2(36, 52), Days.day_name(night.run.night), 26, UiKit.PAPER)
	_text(Vector2(size.x - 120, 52), "Fl.%d" % (HouseLayout.level_at(night.player.position.y) + 1), 26, UiKit.PAPER)
	for i in night.keys.size():
		var found := i < night.keys.size() - night.keys_left()
		draw_key(_art, Vector2(50 + i * 34, 88), 1.0 + _key_pulse * 0.35 * float(found), UiKit.GOLD if found else Color(UiKit.MUTED, 0.75), found)
	# Lucidity and Insight.
	_text(Vector2(36, size.y - 72), "Lucidity", 17, UiKit.MUTED)
	for i in night.run.lucidity:
		var at := Vector2(124 + i * 26, size.y - 78)
		_art.draw_circle(at, 9.0, UiKit.PAPER)
		_art.draw_circle(at + Vector2(5, -3), 8.0, UiKit.INK)
	_text(Vector2(36, size.y - 38), "Insight", 17, UiKit.MUTED)
	_text(Vector2(116, size.y - 37), str(night.run.insight), 20, UiKit.GOLD)
	# The eye, once something is watching.
	if night.highest_suspicion() > 0.01 or night.chasers() > 0:
		_draw_eye(Vector2(size.x / 2, 56))
	_draw_battery(Vector2(36, size.y - 120))
	# Stamina.
	var stamina := night.player.stamina
	if stamina < 0.995:
		var bar := Rect2(size.x / 2 - 110, size.y - 46, 220, 7)
		_art.draw_rect(bar, Color(UiKit.INK, 0.8))
		_art.draw_rect(Rect2(bar.position, Vector2(220 * stamina, 7)), UiKit.DANGER if night.player.winded else UiKit.PAPER)
		if night.player.winded:
			_centred(Vector2(size.x / 2, size.y - 56), "out of breath", 16, UiKit.DANGER)
	var centre := size / 2
	if night.inside == null:
		_art.draw_circle(centre, 2.5, Color(1, 1, 1, 0.55))
	if night.target is LostKey and night.target.progress > 0.0:
		_art.draw_arc(centre, 30, 0, TAU, 48, Color(UiKit.INK, 0.9), 12, true)
		_art.draw_arc(centre, 30, -PI / 2, -PI / 2 + TAU * minf(1.0, night.target.progress), 48, Color.WHITE, 6, true)
	if night.shows_key_direction():
		var to := night.nearest_key().position - night.player.position
		var turn := night.player.yaw + atan2(to.x, -to.z)
		var way := Vector2(sin(turn), -cos(turn))
		var tip := centre + way * 74
		_art.draw_colored_polygon(PackedVector2Array([tip + way * 13, tip + way.orthogonal() * 7, tip - way.orthogonal() * 7]), Color(UiKit.GOLD, 0.8))


## Solid once found, an outline until then.
static func draw_key(on: CanvasItem, at: Vector2, scale: float, color: Color, found: bool) -> void:
	var top := at + Vector2(0, -8) * scale
	on.draw_circle(top, 10.0 * scale, Color(UiKit.INK, 0.75))
	if found:
		on.draw_circle(top, 7.5 * scale, color)
		on.draw_circle(top, 2.8 * scale, UiKit.INK)
	else:
		on.draw_arc(top, 6.5 * scale, 0, TAU, 24, color, 2.0, true)
	var width := (4.0 if found else 2.0) * scale
	on.draw_line(top + Vector2(0, 7) * scale, top + Vector2(0, 24) * scale, color, width, true)
	for y: float in [18.0, 23.0]:
		on.draw_line(top + Vector2(0, y) * scale, top + Vector2(6, y) * scale, color, width, true)


## The flashlight's battery: shown while it is lit or charging, and just after it is touched.
func _draw_battery(at: Vector2) -> void:
	var battery := night.player.battery
	if not night.player.flashlight_on and _battery_shown <= 0.0 and battery.charge >= 0.999:
		return
	var color := UiKit.PAPER
	if battery.locked_out:
		var blink: bool = Store.settings.reduce_flashing or fmod(night.time, 0.8) < 0.5
		color = UiKit.DANGER if blink else Color(UiKit.DANGER, 0.3)
	elif battery.is_low():
		color = Color(0.95, 0.66, 0.2)
	var body := Rect2(at, Vector2(64, 24))
	_art.draw_rect(body.grow(2), Color(UiKit.INK, 0.8))
	_art.draw_rect(body, color, false, 2.0)
	_art.draw_rect(Rect2(at + Vector2(64, 7), Vector2(5, 10)), color)
	_art.draw_rect(Rect2(at + Vector2(3, 3), Vector2(58 * battery.charge, 18)), color)
	_text(at + Vector2(78, 19), "torch", 16, UiKit.MUTED)


func _draw_eye(at: Vector2) -> void:
	var lid := 2.0 + _eye * 17.0
	var awake := night.chasers() > 0
	var color := UiKit.DANGER if awake else UiKit.PAPER.lerp(UiKit.GOLD, _eye)
	var upper := PackedVector2Array()
	var lower := PackedVector2Array()
	for i in 21:
		var t := i / 20.0
		upper.append(at + Vector2(lerpf(-36, 36, t), -sin(t * PI) * lid))
		lower.append(at + Vector2(lerpf(-36, 36, t), sin(t * PI) * (lid * 0.75 + 3.0)))
	if _eye > 0.08:
		var radius := minf(lid * 0.8, 13.0)
		_art.draw_circle(at, radius, color)
		_art.draw_circle(at, radius * 0.45, UiKit.INK)
	_art.draw_polyline(upper, color, 3.0, true)
	_art.draw_polyline(lower, color, 3.0, true)
	if _eye < 0.2:
		for i in 5:
			var x := -22.0 + i * 11.0
			_art.draw_line(at + Vector2(x, 5), at + Vector2(x * 1.15, 12), Color(color, 0.8), 2.0, true)


func _text(at: Vector2, text: String, size: int, color: Color) -> void:
	_art.draw_string_outline(UiKit.serif(), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(UiKit.INK, 0.8))
	_art.draw_string(UiKit.serif(), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _centred(at: Vector2, text: String, size: int, color: Color) -> void:
	_text(at - Vector2(UiKit.serif().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2, 0), text, size, color)


func _fill(control: Control) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _place(root: Control, control: Control, top: float, bottom: float) -> void:
	root.add_child(control)
	control.set_anchor_and_offset(SIDE_LEFT, 0.0, 0.0)
	control.set_anchor_and_offset(SIDE_RIGHT, 1.0, 0.0)
	# Bottom first: an edge cannot be moved past its opposite.
	control.set_anchor_and_offset(SIDE_BOTTOM, bottom, 0.0)
	control.set_anchor_and_offset(SIDE_TOP, top, 0.0)
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if control is Label:
		control.add_theme_color_override(&"font_outline_color", Color(UiKit.INK, 0.85))
		control.add_theme_constant_override(&"outline_size", 8)


## Motion blur from turning the head: how far the view swept this frame,
## as a fraction of the screen, at roughly half a frame of shutter.
func _update_turn_blur(material: ShaderMaterial, delta: float) -> void:
	var player := night.player
	var look := Vector2(player.yaw, player.pitch)
	var target := Vector2.ZERO
	if _last_look != Vector2.INF and delta > 0.0 and Store.settings.detailed and not Store.settings.reduce_flashing:
		var swept := Vector2(-angle_difference(_last_look.x, look.x), angle_difference(_last_look.y, look.y))
		var half_fov := deg_to_rad(player.camera.fov) * 0.5
		var aspect := get_viewport().get_visible_rect().size.aspect()
		# Screen fraction per radian, across and up.
		target = Vector2(swept.x / (tan(half_fov) * 2.0 * aspect), swept.y / (tan(half_fov) * 2.0)) * 0.22
		target = target.limit_length(0.018)
	_last_look = look
	_blur = _blur.lerp(target, 0.6)
	material.set_shader_parameter(&"turn_blur", _blur)
	material.set_shader_parameter(&"lens", 0.0 if Store.settings.reduce_flashing else 1.0)
