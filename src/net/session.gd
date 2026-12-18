class_name NetSession
extends Node
## One end of a two-player co-op connection over ENet (UDP). The host runs the
## world; the guest sends only its own input (N3). Messages travel as Protocol byte
## packets on raw ENet packets: reliable kinds on the reliable transfer mode, the
## state and PING kinds on the unreliable one. Godot 4.7 carries them through a
## SceneMultiplayer whose peer_packet signal delivers every incoming packet.

signal joined(peer_id: int)
signal left(peer_id: int)
signal failed(reason: String)
signal message(kind: int, fields: Array)

enum Role { HOST, GUEST }
enum State { IDLE, LISTENING, CONNECTING, CONNECTED, CLOSED }

const JOIN_TIMEOUT := 10.0  # seconds to wait for an answer before giving up (H6)
const DROP_TIMEOUT := 10.0  # seconds of silence before a connection counts as dropped (D4)
const PING_INTERVAL := 1.0  # PING goes out once a second (the outline's 1 Hz)

var role: Role = Role.HOST
var state: State = State.IDLE
var port: int = 24567
var upnp_ok := false
## True once the UPnP thread has reported (P2): upnp_ok then says whether the
## router port was opened. The panel waits on this before showing the result.
var upnp_resolved := false
var external_address := ""
var ping_ms := -1.0
var peer_id := -1  # the other player's peer id
var accepted := false  # the host has said WELCOME to its one guest (H4)
## Set by the game layer before host(): a Callable returning WELCOME's six fields.
var welcome_fields: Callable
## The guest keeps the host's WELCOME fields here ([seed, night, lucidity,
## insight, total_habit_levels, lobby_bits]) so Main can build the guest's
## ephemeral week (W1) once `joined` fires.
var welcome_data: Array = []

var _mp: SceneMultiplayer
var _peer: ENetMultiplayerPeer
var _join_timer := 0.0
var _last_packet_millis := 0
var _next_ping_millis := 0
var _upnp_thread: Thread
var _upnp_mutex: Mutex
var _upnp_done := false
var _upnp_applied := false
var _upnp_result := {}
var _beacon: LanBeacon


## Open a server on `port` and try to open the router port (H1, P2).
func host(open_port: int) -> void:
	role = Role.HOST
	port = open_port
	state = State.LISTENING
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_server(port, 1)  # at most one guest (H4)
	if err != OK:
		failed.emit("Could not host: %s" % error_string(err))
		state = State.CLOSED
		return
	_mp = SceneMultiplayer.new()
	_mp.set_multiplayer_peer(_peer)
	get_tree().set_multiplayer(_mp, NodePath("/root"))
	_mp.peer_connected.connect(_on_peer_connected)
	_mp.peer_disconnected.connect(_on_peer_disconnected)
	_mp.peer_packet.connect(_on_peer_packet)
	_last_packet_millis = Time.get_ticks_msec()
	_try_upnp()
	# L1: tell the local network a game is waiting. Best effort: a failure only
	# means nobody finds it automatically; the address still works.
	_beacon = LanBeacon.new()
	_beacon.name = "LanBeacon"
	add_child(_beacon)
	if _beacon.advertise(port) != OK:
		push_warning("Could not announce the game on the local network")


## Connect to `address` (IP or host name, optional ":port") and say HELLO (H2).
func join(address: String) -> void:
	role = Role.GUEST
	state = State.CONNECTING
	var target := split_address(address, port)
	var host_part: String = target[0]
	var guest_port: int = target[1]
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_client(host_part, guest_port)
	if err != OK:
		failed.emit("Could not join: %s" % error_string(err))
		state = State.CLOSED
		return
	_mp = SceneMultiplayer.new()
	_mp.set_multiplayer_peer(_peer)
	get_tree().set_multiplayer(_mp, NodePath("/root"))
	_mp.connected_to_server.connect(_on_connected)
	_mp.connection_failed.connect(_on_connection_failed)
	_mp.server_disconnected.connect(_on_server_disconnected)
	_mp.peer_packet.connect(_on_peer_packet)
	_join_timer = JOIN_TIMEOUT


## Shut the connection down, saying BYE first (D4).
func close() -> void:
	if state == State.CONNECTED:
		send(Protocol.Kind.BYE, [0])
	if _beacon:
		_beacon.stop()  # L2: a closed session is no longer findable
	if _peer:
		_peer.close()
	if _mp:
		_mp.set_multiplayer_peer(null)
	state = State.CLOSED
	peer_id = -1
	accepted = false


func _process(delta: float) -> void:
	var now := Time.get_ticks_msec()
	# The guest gives up if the host never answers (H6).
	if state == State.CONNECTING:
		_join_timer -= delta
		if _join_timer <= 0.0:
			failed.emit("Could not reach your friend")
			close()
			return
	# PING once a second while connected, and treat 10 s of silence as a drop (D4).
	if state == State.CONNECTED:
		if now >= _next_ping_millis:
			send(Protocol.Kind.PING, [float(now) / 1000.0])
			_next_ping_millis = now + int(PING_INTERVAL * 1000.0)
		if now - _last_packet_millis > int(DROP_TIMEOUT * 1000.0):
			left.emit(peer_id)
			close()
			return
	# L2: announce only while waiting for a guest (and again if the guest leaves
	# and the host carries on listening, D1).
	if _beacon and role == Role.HOST:
		var waiting := state == State.LISTENING and not accepted
		if waiting and _beacon.mode == LanBeacon.Mode.OFF:
			_beacon.advertise(port)
		elif not waiting and _beacon.mode != LanBeacon.Mode.OFF:
			_beacon.stop()
	# Pick up the UPnP result once the background thread has it (P2).
	if _upnp_done and not _upnp_applied:
		_upnp_applied = true
		upnp_ok = bool(_upnp_result.get("ok", false))
		external_address = str(_upnp_result.get("address", ""))
		upnp_resolved = true
		if _upnp_thread:
			_upnp_thread.wait_to_finish()


# --- Transport -----------------------------------------------------------------

## Send one Protocol packet. Reliable kinds go on the reliable transfer mode,
## state and PING kinds on the unreliable one. id 0 broadcasts (two players, so
## broadcast is the same as addressing the other peer).
func send(kind: int, fields: Array, to_peer := 0) -> bool:
	var bytes := Protocol.encode(kind, fields)
	if bytes.is_empty():
		return false
	var mode := ENetMultiplayerPeer.TRANSFER_MODE_RELIABLE
	if kind == Protocol.Kind.PLAYER_STATE or kind == Protocol.Kind.MONSTER_STATE \
			or kind == Protocol.Kind.PING or kind == Protocol.Kind.PONG:
		mode = ENetMultiplayerPeer.TRANSFER_MODE_UNRELIABLE
	var err := _mp.send_bytes(bytes, to_peer, mode, 0)
	return err == OK


## Every incoming packet: decode, honour who may send what (N4), then either run
## the handshake or hand the message to the game layer.
func _on_peer_packet(id: int, bytes: PackedByteArray) -> void:
	_last_packet_millis = Time.get_ticks_msec()
	var decoded := Protocol.decode(bytes)
	if decoded.is_empty():
		return
	var kind: int = decoded.kind
	var fields: Array = decoded.fields
	# N4: allowed_from is the sender's gate - what may arrive here is what the
	# OTHER role may send (the guest never sends world state; the host never
	# sends guest-only input kinds). Checking this session's own role would
	# drop every legitimate packet the other side sends.
	var sender := Protocol.ROLE_GUEST if role == Role.HOST else Protocol.ROLE_HOST
	if not Protocol.allowed_from(kind, sender):
		return
	match kind:
		Protocol.Kind.HELLO:
			_handle_hello(id, fields)
		Protocol.Kind.WELCOME:
			_handle_welcome(id, fields)
		Protocol.Kind.REFUSE:
			_handle_refuse(fields)
		Protocol.Kind.PING:
			send(Protocol.Kind.PONG, [fields[0]])
		Protocol.Kind.PONG:
			ping_ms = (float(Time.get_ticks_msec()) / 1000.0 - float(fields[0])) * 1000.0
		_:
			message.emit(kind, fields)


# --- Handshake ---------------------------------------------------------------

## Pure: what the host answers a HELLO with. {} means accept (then send WELCOME);
## otherwise {"kind": REFUSE, "fields": [reason]} - 0 version, 1 full (H3, H4).
static func hello_reply(fields: Array, accepted: bool, game_version: int) -> Dictionary:
	if int(fields[1]) != Protocol.PROTOCOL_VERSION or int(fields[0]) != game_version:
		return {"kind": Protocol.Kind.REFUSE, "fields": [0]}
	if accepted:
		return {"kind": Protocol.Kind.REFUSE, "fields": [1]}
	return {}


## The host checks the guest's versions and peer count, then says WELCOME or
## REFUSE (H3, H4).
func _handle_hello(id: int, fields: Array) -> void:
	if role != Role.HOST:
		return
	var reply := hello_reply(fields, accepted, game_version_int())
	if not reply.is_empty():
		send(int(reply.kind), reply.fields)
		if int(reply.fields[0]) == 0:
			close()  # a version mismatch can never play together
		return
	peer_id = id
	accepted = true
	var welcome: Array = welcome_fields.call() if welcome_fields.is_valid() else [0, 1, 0, 0, 0, 0]
	send(Protocol.Kind.WELCOME, welcome, id)
	state = State.CONNECTED
	_next_ping_millis = Time.get_ticks_msec() + int(PING_INTERVAL * 1000.0)
	joined.emit(id)


## The guest accepts the host's week (W1) and enters the lobby.
func _handle_welcome(id: int, fields: Array) -> void:
	if role != Role.GUEST:
		return
	state = State.CONNECTED
	peer_id = id  # the host's peer id, as seen from here
	welcome_data = fields
	_next_ping_millis = Time.get_ticks_msec() + int(PING_INTERVAL * 1000.0)
	joined.emit(id)


## REFUSE reasons: 0 version, 1 full, 2 busy.
func _handle_refuse(fields: Array) -> void:
	var reason := int(fields[0])
	var text := "Your friend is already playing"
	if reason == 0:
		text = "You and your friend are not on the same version"
	elif reason == 2:
		text = "Your friend is busy"
	failed.emit(text)
	close()


# --- Connection events ---------------------------------------------------------

func _on_peer_connected(id: int) -> void:
	if role == Role.HOST:
		peer_id = id


func _on_peer_disconnected(id: int) -> void:
	# State first, emit second: `left` synchronously drives Main's session-end,
	# which calls close(), and close() sends BYE only while CONNECTED. Emitting
	# first would have close() try to send BYE to a peer that is already gone.
	if role == Role.HOST:
		peer_id = -1
		accepted = false
		state = State.LISTENING  # the host may continue solo (D1)
	else:
		state = State.CLOSED  # the peer is gone; close() must not send BYE
	left.emit(id)


func _on_connected() -> void:
	# ENet is up; the guest now says HELLO and waits for WELCOME (still CONNECTING).
	send(Protocol.Kind.HELLO, [game_version_int(), Protocol.PROTOCOL_VERSION])


func _on_connection_failed() -> void:
	failed.emit("Could not reach your friend")
	state = State.CLOSED


func _on_server_disconnected() -> void:
	state = State.CLOSED  # before the emit, so close() does not send BYE on a dead peer
	left.emit(peer_id)


## "2.1.0" -> 201, so the HELLO version fits the protocol's int range.
static func game_version_int() -> int:
	var v := str(ProjectSettings.get_setting("application/config/version", "1.0.0"))
	var parts := v.split(".")
	var major := 1
	var minor := 0
	if parts.size() > 0 and parts[0].is_valid_int():
		major = int(parts[0])
	if parts.size() > 1 and parts[1].is_valid_int():
		minor = int(parts[1])
	return major * 100 + minor


# --- UPnP ----------------------------------------------------------------------

## Try to open the router port on a background thread and report the result (P2).
## Best effort: if nothing answers, the panel says to forward the port by hand.
func _try_upnp() -> void:
	_upnp_done = false
	_upnp_applied = false
	_upnp_result = {}
	_upnp_mutex = Mutex.new()
	_upnp_thread = Thread.new()
	var local_ip := _local_address()
	_upnp_thread.start(_upnp_work.bind(local_ip))


func _upnp_work(local_ip: String) -> void:
	var upnp := UPNP.new()
	upnp.discover(4, 2, "")
	var gateway := upnp.get_gateway()
	var ok := false
	var ext := ""
	if gateway != null and gateway.is_valid_gateway():
		var err: Error = gateway.add_port_mapping(port, port, "Last Night's You co-op", "udp", 0)
		if err == OK:
			ok = true
			ext = gateway.query_external_address()
			if ext == "":
				ext = local_ip
	_upnp_mutex.lock()
	_upnp_result = {"ok": ok, "address": ext}
	_upnp_done = true
	_upnp_mutex.unlock()


func _local_address() -> String:
	return best_local_address(Array(IP.get_local_addresses()))


## L9: the address a friend is most likely to reach: a private IPv4 (home
## networks), then any other usable IPv4, then a global IPv6, else loopback.
static func best_local_address(addresses: Array) -> String:
	var other_ipv4 := ""
	var ipv6 := ""
	for a: Variant in addresses:
		var address := str(a)
		if is_private_ipv4(address):
			return address
		if address.is_valid_ip_address() and not ":" in address:
			if other_ipv4 == "" and not address.begins_with("127.") and not address.begins_with("169.254."):
				other_ipv4 = address
		elif ":" in address and ipv6 == "":
			var lower := address.to_lower()
			if lower != "::1" and not lower.begins_with("fe80") and not "%" in lower:
				ipv6 = address
	if other_ipv4 != "":
		return other_ipv4
	if ipv6 != "":
		return ipv6
	return "127.0.0.1"


static func is_private_ipv4(address: String) -> bool:
	if not address.is_valid_ip_address() or ":" in address:
		return false
	var parts := address.split(".")
	var a := int(parts[0])
	var b := int(parts[1])
	return a == 10 or (a == 192 and b == 168) or (a == 172 and b >= 16 and b <= 31)


## L8: [host, port] from "host", "host:port", a bare IPv6 address or
## "[IPv6]:port". A missing or unreadable port gives `default_port`.
static func split_address(address: String, default_port: int) -> Array:
	var text := address.strip_edges()
	if text.begins_with("["):
		var close_at := text.find("]")
		if close_at < 0:
			return [text.substr(1), default_port]
		var host_part := text.substr(1, close_at - 1)
		var rest := text.substr(close_at + 1)
		if rest.begins_with(":") and rest.substr(1).is_valid_int():
			return [host_part, int(rest.substr(1))]
		return [host_part, default_port]
	if text.count(":") > 1:
		return [text, default_port]  # a bare IPv6 address has no port
	if ":" in text:
		var parts := text.split(":")
		return [parts[0], int(parts[1]) if parts[1].is_valid_int() else default_port]
	return [text, default_port]


## "address:port", with IPv6 in brackets so it can be typed back in (L9).
static func join_line(address: String, at_port: int) -> String:
	if ":" in address:
		return "[%s]:%d" % [address, at_port]
	return "%s:%d" % [address, at_port]


## The address to share with a friend: the UPnP external address once it is
## known, else the local one (P3).
func share_address() -> String:
	return external_address if external_address != "" else _local_address()