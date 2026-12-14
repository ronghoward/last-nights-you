class_name TitleScreen
extends Node
## Where the game opens (CR7, T1-T7): a slowly drifting 3D view of the pit
## behind a plain 2D menu. Main decides what the buttons do. Once a co-op
## session is up the menu becomes the co-op room (C5'-C7'): both players press
## Ready, the host counts down three seconds and asks Main for the night.

signal continue_pressed
signal new_week_pressed
signal coop_pressed
signal settings_pressed
signal quit_pressed
signal leave_coop_pressed
## The host's both-ready countdown finished (C6'): Main sends NIGHT_START and
## both dreamers begin the night.
signal coop_start

## Seconds both players must stay Ready before the night starts (C6').
const COUNT_TIME := 3.0
## LOBBY_STATE goes out a few times a second, only when it changes (C7').
const LOBBY_RATE := 0.25

## Set by Main before add_child: what the menu offers and says.
var can_continue := false
## Shown when the save was from an older version (T4).
var old_version := false
## Up to 3 lines from the Tall One (T5).
var messages: Array[String] = []

var backdrop: Backdrop
## The 2D layer above the backdrop; Main hides it while an overlay is open.
var menu: Control
var _layer := CanvasLayer.new()
var _buttons: VBoxContainer
var _status: Label
var _say_time := 0.0
## Seconds of glitch left: the menu jitters and a red tint flickers (T5).
var _glitch := 0.0
var _tint: ColorRect

# --- Co-op room (C5'-C7') -----------------------------------------------------
## The live session while the co-op room is shown; null in the solo menu.
var session: NetSession
var is_host := false
var you_ready := false
var friend_ready := false
var counting := false
var countdown := 0.0
var _you_label: Label
var _friend_label: Label
var _ready_button: Button
var _lobby_in := 0.0
var _coop_tick := -1
var _last_bits := -1
var _last_countdown := -99.0
var _last_msg := ""


func _ready() -> void:
	backdrop = Backdrop.new()
	backdrop.light = true
	add_child(backdrop)
	# Below Main's UI layer (10), so Settings and the Co-op panel sit on top.
	_layer.layer = 5
	add_child(_layer)
	_build_menu()
	if not messages.is_empty() and not Store.settings.reduce_flashing:
		# The screen glitches briefly when the Tall One has something to say (T5).
		_glitch = 0.35


func _build_menu() -> void:
	if menu:
		menu.queue_free()
	menu = Control.new()
	menu.name = "title-menu"
	menu.theme = UiKit.theme()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# A soft vignette so the text reads over the bright balls.
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.015, 0.05, 0.35)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(shade)
	_tint = ColorRect.new()
	_tint.color = Color(UiKit.DANGER, 0.0)
	_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(_tint)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(centre)
	var column := UiKit.column(12)
	centre.add_child(column)
	column.add_child(_outlined(UiKit.label("Last Night's You", 78, UiKit.GOLD)))
	column.add_child(_outlined(UiKit.label("Escape the pit. Something remembers how you did it.", 23, UiKit.MUTED)))
	for line in messages.slice(0, 3):
		var said := _outlined(UiKit.label(String(line), 21, UiKit.DANGER))
		said.add_to_group(&"tall_one_line")
		column.add_child(said)
	column.add_child(_gap(18))
	_buttons = UiKit.column(12)
	column.add_child(_buttons)
	if session != null:
		_fill_coop_buttons()
	else:
		_fill_solo_buttons()
	column.add_child(_gap(6))
	_status = _outlined(UiKit.label("", 20, UiKit.DANGER))
	_status.name = "title-status-label"
	column.add_child(_status)
	if old_version:
		var warn := _outlined(UiKit.label("This week was from an older version.", 18, UiKit.DANGER))
		warn.name = "old-version-warning"
		column.add_child(warn)
	if Store.profile.best_night > 0 or Store.profile.weeks > 0:
		column.add_child(_outlined(UiKit.label("Most nights survived: %d     Weeks completed: %d" % [Store.profile.best_night, Store.profile.weeks], 18, UiKit.MUTED)))
	_layer.add_child(menu)
	UiKit.focus_first(menu)


func _fill_solo_buttons() -> void:
	if can_continue:
		_add_button("title-continue-button", "Continue", continue_pressed.emit)
	_add_button("title-new-week-button", "New Week", new_week_pressed.emit)
	_add_button("title-coop-button", "Co-op", coop_pressed.emit)
	_add_button("title-settings-button", "Settings", settings_pressed.emit)
	_add_button("title-quit-button", "Quit", quit_pressed.emit)


## The co-op room (C5'): who is here, who is ready, and the way out.
func _fill_coop_buttons() -> void:
	_buttons.add_child(_outlined(UiKit.label("Co-op", 40, UiKit.GOLD)))
	_you_label = _outlined(UiKit.label("", 22))
	_you_label.name = "coop-you-label"
	_buttons.add_child(_you_label)
	_friend_label = _outlined(UiKit.label("", 22))
	_friend_label.name = "coop-friend-label"
	_buttons.add_child(_friend_label)
	_buttons.add_child(_gap(6))
	_ready_button = _add_button("coop-ready-button", "Ready", toggle_ready)
	_add_button("coop-leave-button", "Leave co-op", leave_coop_pressed.emit)
	_refresh_coop()


func _add_button(id: String, text: String, action: Callable) -> Button:
	var made := UiKit.button(id, text, action)
	made.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_buttons.add_child(made)
	return made


static func _outlined(made: Label) -> Label:
	made.add_theme_color_override(&"font_outline_color", Color(UiKit.INK, 0.8))
	made.add_theme_constant_override(&"outline_size", 10)
	return made


static func _gap(height: float) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size.y = height
	return gap


## A short status line under the menu (connection news, "Co-op closed").
func say(text: String) -> void:
	_status.text = text
	_say_time = 3.0


func focus() -> void:
	if menu:
		UiKit.focus_first(menu)


# --- Co-op room ---------------------------------------------------------------

## True while a co-op session is live on this screen (C5').
func is_in_coop() -> bool:
	return session != null and session.state == NetSession.State.CONNECTED


## The session is up: the menu becomes the co-op room.
func enter_coop(new_session: NetSession, as_host: bool) -> void:
	if is_in_coop():
		return
	session = new_session
	is_host = as_host
	_reset_coop()
	session.message.connect(_on_net_message)
	_build_menu()


## Back to the solo menu (C2, D1-D3).
func exit_coop() -> void:
	if session and session.message.is_connected(_on_net_message):
		session.message.disconnect(_on_net_message)
	session = null
	is_host = false
	_reset_coop()
	_build_menu()


func _reset_coop() -> void:
	you_ready = false
	friend_ready = false
	counting = false
	countdown = COUNT_TIME
	_coop_tick = -1
	_lobby_in = 0.0
	_last_bits = -1
	_last_countdown = -99.0
	_last_msg = ""


## The Ready button. The guest tells the host (PAD, now "ready", C7'); the
## host's own flag feeds its countdown directly.
func toggle_ready() -> void:
	you_ready = not you_ready
	if session != null and not is_host:
		session.send(Protocol.Kind.PAD, [you_ready])
	_refresh_coop()


func _refresh_coop() -> void:
	if _you_label == null or not is_instance_valid(_you_label):
		return
	var role := "host" if is_host else "guest"
	_you_label.text = "You (%s): %s" % [role, "Ready" if you_ready else "Not ready"]
	_friend_label.text = "Your friend: %s" % ("Ready" if friend_ready else "Not ready")
	_ready_button.text = "Not ready" if you_ready else "Ready"
	if counting:
		_status.text = "Starting in %d" % maxi(1, int(ceil(countdown)))
		_say_time = 0.0
	elif _say_time <= 0.0:
		_status.text = _coop_message()


## Network messages the title cares about. NIGHT_START, MORNING and BYE belong
## to Main; PLAYER_STATE is not sent before the night (C7').
func _on_net_message(kind: int, fields: Array) -> void:
	match kind:
		Protocol.Kind.PAD:
			if is_host:
				friend_ready = bool(fields[0])
				_refresh_coop()
		Protocol.Kind.LOBBY_STATE:
			if not is_host:
				apply_lobby_state(fields)


## The guest folds the host's state: bit 0 is the host's Ready, bit 1 the
## guest's as the host knows it, and the countdown (-1 when not counting).
func apply_lobby_state(fields: Array) -> void:
	var bits := int(fields[0])
	friend_ready = bits & 1 != 0
	var left := float(fields[1])
	counting = left >= 0.0
	countdown = left if counting else COUNT_TIME
	_refresh_coop()


## The host's countdown: both Ready for COUNT_TIME seconds starts the night.
func coop_tick(delta: float) -> void:
	if not is_host:
		return
	if you_ready and friend_ready:
		if not counting:
			counting = true
			countdown = COUNT_TIME
			_coop_tick = -1
		countdown -= delta
		var whole := int(ceil(countdown))
		if whole != _coop_tick and whole > 0:
			_coop_tick = whole
			Sound.play(&"click", -4.0)
		if countdown <= 0.0:
			counting = false
			_broadcast_lobby_state()
			coop_start.emit()
			return
	elif counting:
		counting = false
		countdown = COUNT_TIME
		_coop_tick = -1
	_lobby_in -= delta
	if _lobby_in <= 0.0:
		_lobby_in = LOBBY_RATE
		_broadcast_lobby_state()
	_refresh_coop()


## Keeps the guest's room in step; only sent when something changed.
func _broadcast_lobby_state() -> void:
	var bits := (1 if you_ready else 0) | (2 if friend_ready else 0)
	var left := countdown if counting else -1.0
	var msg := _coop_message()
	if bits == _last_bits and is_equal_approx(left, _last_countdown) and msg == _last_msg:
		return
	_last_bits = bits
	_last_countdown = left
	_last_msg = msg
	session.send(Protocol.Kind.LOBBY_STATE, [bits, left, msg])


func _coop_message() -> String:
	if not you_ready:
		return "Press Ready when you are."
	if not friend_ready:
		return "Waiting for your friend..."
	return ""


func _process(delta: float) -> void:
	if _glitch > 0.0:
		_glitch -= delta
		var on := _glitch > 0.0
		menu.position = Vector2(randf_range(-9, 9), randf_range(-3, 3)) if on else Vector2.ZERO
		_tint.color.a = randf_range(0.0, 0.22) if on else 0.0
	if is_in_coop():
		coop_tick(delta)
	if _say_time > 0.0:
		_say_time -= delta
		if _say_time <= 0.0 and _status:
			_status.text = _coop_message() if is_in_coop() else ""
