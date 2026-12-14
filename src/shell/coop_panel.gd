class_name CoopPanel
extends Control
## The Host/Join overlay opened from the title's Co-op button (C1-C4). Main owns the
## NetSession and decides what happens after a connection; the panel only drives
## the session and reports its state: Host shows the address and port to share
## (and the UPnP result, P3), Join connects to a typed address (C4), Cancel
## backs out to the title (C2). A refused, unreachable or timed-out join is
## reported, and Main returns the player to the title (H3, H4, H6).

## The handshake completed on this machine (host: a guest was accepted; guest:
## WELCOME arrived). Main closes the panel and takes over from here.
signal connected
## The player backed out (C2).
signal cancelled
## The session could not connect, or the friend refused (H3, H4, H6).
signal failed(reason: String)

var session: NetSession

var host_button: Button
var join_button: Button
var cancel_button: Button
var address_field: LineEdit
var status_label: Label
var copy_button: Button

var _upnp_shown := false


func _ready() -> void:
	theme = UiKit.theme()
	var column := UiKit.column(12)
	column.add_child(UiKit.label("Co-op", 46, UiKit.GOLD))
	status_label = UiKit.label("Host a game, or join a friend.", 20, UiKit.MUTED)
	status_label.name = "coop-status-label"
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.custom_minimum_size = Vector2(440, 56)
	column.add_child(status_label)
	host_button = UiKit.button("coop-host-button", "Host a game", _on_host)
	column.add_child(host_button)
	var join_row := HBoxContainer.new()
	join_row.add_theme_constant_override(&"separation", 12)
	address_field = LineEdit.new()
	address_field.name = "coop-address-field"
	address_field.placeholder_text = "Your friend's address"
	address_field.custom_minimum_size = Vector2(270, 42)
	join_row.add_child(address_field)
	join_button = UiKit.button("coop-join-button", "Join", _on_join)
	join_button.custom_minimum_size = Vector2(150, 0)
	join_row.add_child(join_button)
	column.add_child(join_row)
	copy_button = UiKit.button("coop-copy-button", "Copy the address", _on_copy)
	copy_button.visible = false
	column.add_child(copy_button)
	cancel_button = UiKit.button("coop-cancel-button", "Cancel", _on_cancel)
	column.add_child(cancel_button)
	_wrap(column)
	if session:
		session.joined.connect(func(_peer_id: int) -> void: connected.emit())
		session.failed.connect(func(reason: String) -> void: failed.emit(reason))


func _process(_delta: float) -> void:
	# The UPnP thread reports after host() (P2); show the result once (P3).
	if session and session.state == NetSession.State.LISTENING and session.upnp_resolved and not _upnp_shown:
		_upnp_shown = true
		_refresh_host_status()


## C4/H6: an IP or host name, with an optional ":port". Empty or malformed is
## refused before any connection is attempted.
static func address_ok(address: String) -> bool:
	var parts := address.split(":")
	if parts.size() > 2:
		return false
	if parts[0].is_empty():
		return false
	if parts.size() == 2 and not parts[1].is_valid_int():
		return false
	var allowed := "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-"
	for i in parts[0].length():
		if not allowed.contains(parts[0][i]):
			return false
	return true


func _on_host() -> void:
	if session == null:
		return
	session.host(Store.settings.coop_port)
	if session.state == NetSession.State.CLOSED:
		return  # session.failed carries the reason; Main takes it from here
	host_button.disabled = true
	join_button.disabled = true
	address_field.editable = false
	copy_button.visible = true
	_refresh_host_status()


func _on_join() -> void:
	if session == null:
		return
	var address := address_field.text.strip_edges()
	if not address_ok(address):
		_set_status("Type your friend's address first: an IP or a name, optionally with :port.")
		return
	session.join(address)
	if session.state == NetSession.State.CLOSED:
		return  # session.failed carries the reason
	host_button.disabled = true
	join_button.disabled = true
	address_field.editable = false
	cancel_button.text = "Give up"
	_set_status("Connecting to %s..." % address)


func _on_cancel() -> void:
	cancelled.emit()


func _on_copy() -> void:
	DisplayServer.clipboard_set(_share_line())


func _refresh_host_status() -> void:
	if session.upnp_ok:
		_set_status("Hosting on %s:%d - your friend can join." % [session.external_address, session.port])
	else:
		_set_status("Hosting on %s:%d - if your friend cannot join, forward UDP port %d to this computer." % [session.share_address(), session.port, session.port])


func _share_line() -> String:
	return "%s:%d" % [session.share_address(), session.port]


func _set_status(text: String) -> void:
	if status_label:
		status_label.text = text


# The panel is a full-screen overlay like every other screen (Screens._wrap's
# shape): a dimmed ColourRect with the column centred in a panel frame.
func _wrap(content: Control) -> void:
	var root := ColorRect.new()
	root.color = Color(0.01, 0.015, 0.05, 0.7)
	root.theme = UiKit.theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(centre)
	var frame := PanelContainer.new()
	frame.add_child(content)
	centre.add_child(frame)
	add_child(root)