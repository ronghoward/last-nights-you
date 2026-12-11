class_name UiKit
extends RefCounted
## Shared look for every screen.

const INK := Color(0.045, 0.055, 0.13)
const PAPER := Color(0.93, 0.91, 0.86)
const MUTED := Color(0.66, 0.68, 0.80)
const GOLD := Color(0.98, 0.80, 0.48)
const DANGER := Color(1.0, 0.50, 0.44)

static var _theme: Theme
static var _serif: SystemFont


static func serif() -> SystemFont:
	if _serif == null:
		_serif = SystemFont.new()
		_serif.font_names = PackedStringArray(["Georgia", "Palatino", "Times New Roman", "serif"])
	return _serif


static func theme() -> Theme:
	if _theme == null:
		_theme = Theme.new()
		_theme.default_font = serif()
		_theme.default_font_size = 22
		_theme.set_color(&"font_color", &"Label", PAPER)
		var looks := {
			&"normal": [Color(0.12, 0.15, 0.31, 0.85), Color(0.35, 0.40, 0.66), PAPER],
			&"hover": [Color(0.19, 0.23, 0.45, 0.95), GOLD, Color.WHITE],
			&"pressed": [Color(0.30, 0.27, 0.36), GOLD, Color.WHITE],
			&"disabled": [Color(0.08, 0.09, 0.18, 0.7), Color(0.2, 0.22, 0.36), Color(0.50, 0.52, 0.64)],
		}
		for state: StringName in looks:
			_theme.set_stylebox(state, &"Button", box(looks[state][0], looks[state][1], 14))
		_theme.set_color(&"font_color", &"Button", PAPER)
		_theme.set_color(&"font_hover_color", &"Button", Color.WHITE)
		_theme.set_color(&"font_focus_color", &"Button", Color.WHITE)
		_theme.set_color(&"font_disabled_color", &"Button", looks[&"disabled"][2])
		var focus := box(Color.TRANSPARENT, GOLD, 14)
		focus.set_border_width_all(3)
		_theme.set_stylebox(&"focus", &"Button", focus)
		for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed"]:
			_theme.set_stylebox(state, &"CheckButton", box(Color.TRANSPARENT, Color.TRANSPARENT, 6))
		_theme.set_stylebox(&"focus", &"CheckButton", focus)
		_theme.set_stylebox(&"panel", &"PanelContainer", box(Color(INK, 0.93), Color(0.30, 0.34, 0.58), 34))
	return _theme


static func box(fill: Color, border: Color, padding: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(padding)
	return style


static func label(text: String, size := 22, color := PAPER, centred := true) -> Label:
	var made := Label.new()
	made.text = text
	made.add_theme_font_size_override(&"font_size", size)
	made.add_theme_color_override(&"font_color", color)
	if centred:
		made.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return made


static func button(id: String, text: String, action: Callable) -> Button:
	var made := Button.new()
	made.name = id
	made.text = text
	made.custom_minimum_size = Vector2(340, 0)
	made.pressed.connect(func() -> void: Sound.play(&"click", -4.0))
	made.pressed.connect(action)
	return made


static func column(gap := 14) -> VBoxContainer:
	var made := VBoxContainer.new()
	made.add_theme_constant_override(&"separation", gap)
	made.alignment = BoxContainer.ALIGNMENT_CENTER
	return made


static func focus_first(root: Node) -> void:
	for child in root.find_children("*", "Button", true, false):
		if not child.disabled:
			child.grab_focus.call_deferred()
			return


static func time_text(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]
