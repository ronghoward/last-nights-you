extends Node
## Input actions, and the right key or button name for on-screen prompts.

signal device_changed

const KEYS := {
	&"move_forward": [KEY_W, KEY_UP],
	&"move_back": [KEY_S, KEY_DOWN],
	&"move_left": [KEY_A, KEY_LEFT],
	&"move_right": [KEY_D, KEY_RIGHT],
	&"run": [KEY_SHIFT],
	&"jump": [KEY_SPACE],
	&"crouch": [KEY_C, KEY_CTRL],
	&"interact": [KEY_E],
	&"flashlight": [KEY_F],
	&"map": [KEY_TAB, KEY_M],
	&"pause": [KEY_ESCAPE],
}
const BUTTONS := {
	&"run": [JOY_BUTTON_LEFT_STICK],
	&"jump": [JOY_BUTTON_A],
	&"crouch": [JOY_BUTTON_B],
	&"interact": [JOY_BUTTON_X],
	&"flashlight": [JOY_BUTTON_Y],
	&"map": [JOY_BUTTON_BACK],
	&"pause": [JOY_BUTTON_START],
	# Godot leaves these two off the gamepad.
	&"ui_accept": [JOY_BUTTON_A],
	&"ui_cancel": [JOY_BUTTON_B],
}
const AXES := {
	&"move_forward": [JOY_AXIS_LEFT_Y, -1.0],
	&"move_back": [JOY_AXIS_LEFT_Y, 1.0],
	&"move_left": [JOY_AXIS_LEFT_X, -1.0],
	&"move_right": [JOY_AXIS_LEFT_X, 1.0],
	&"look_up": [JOY_AXIS_RIGHT_Y, -1.0],
	&"look_down": [JOY_AXIS_RIGHT_Y, 1.0],
	&"look_left": [JOY_AXIS_RIGHT_X, -1.0],
	&"look_right": [JOY_AXIS_RIGHT_X, 1.0],
	&"run": [JOY_AXIS_TRIGGER_LEFT, 1.0],
}
const KEY_NAMES := {&"run": "Shift", &"jump": "Space", &"crouch": "C", &"interact": "E", &"flashlight": "F", &"map": "Tab", &"pause": "Esc"}
const PAD_NAMES := {&"run": "LT", &"jump": "A", &"crouch": "B", &"interact": "X", &"flashlight": "Y", &"map": "Back", &"pause": "Start"}

var using_pad := false


func _init() -> void:
	for table: Dictionary in [KEYS, BUTTONS, AXES]:
		for action: StringName in table:
			if not InputMap.has_action(action):
				InputMap.add_action(action, 0.2)
	for action: StringName in KEYS:
		for key: Key in KEYS[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			event.device = -1
			InputMap.action_add_event(action, event)
	for action: StringName in BUTTONS:
		for button: JoyButton in BUTTONS[action]:
			var event := InputEventJoypadButton.new()
			event.button_index = button
			event.device = -1
			InputMap.action_add_event(action, event)
	for action: StringName in AXES:
		var event := InputEventJoypadMotion.new()
		event.axis = AXES[action][0]
		event.axis_value = AXES[action][1]
		event.device = -1
		InputMap.action_add_event(action, event)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _input(event: InputEvent) -> void:
	var pad := using_pad
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		pad = true
	elif event is InputEventKey or event is InputEventMouse:
		pad = false
	if pad != using_pad:
		using_pad = pad
		device_changed.emit()


func label(action: StringName) -> String:
	return (PAD_NAMES if using_pad else KEY_NAMES).get(action, "?")
