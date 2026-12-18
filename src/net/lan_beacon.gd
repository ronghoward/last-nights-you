class_name LanBeacon
extends Node
## Finds co-op games on the local network (CR8). A host waiting for a guest
## announces itself once a second by UDP broadcast on DISCOVERY_PORT (L1); the
## Co-op panel listens there and keeps the games it hears, dropping one that has
## gone quiet (L3, L4). The announcement is separate from the game Protocol: it
## only says where to connect, and the normal HELLO/WELCOME handshake follows.
##
## Packet: "LNYH" | format u8 | game version u16 | protocol version u16 |
## port u16 | name length u8 | name UTF-8 (at most NAME_MAX bytes).

signal hosts_changed

const DISCOVERY_PORT := 24566
const MAGIC := "LNYH"
const FORMAT := 1
const NAME_MAX := 32
const ANNOUNCE_INTERVAL := 1.0
const HOST_EXPIRY := 3.5

enum Mode { OFF, ADVERTISE, LISTEN }

var mode: Mode = Mode.OFF
## Found games, keyed "address:port": {address, port, name, version_ok, seen}.
## `seen` is in Time.get_ticks_msec() milliseconds.
var hosts := {}

var _udp: PacketPeerUDP
var _game_port := 0
var _name := ""
var _next_announce_millis := 0


# --- Pure ------------------------------------------------------------------------

## The announcement bytes. Ports and versions are clamped into u16, the name is
## trimmed to NAME_MAX bytes of UTF-8 (on a character boundary).
static func encode(game_version: int, protocol_version: int, port: int, name: String) -> PackedByteArray:
	var buffer := StreamPeerBuffer.new()
	buffer.big_endian = true
	buffer.put_data(MAGIC.to_ascii_buffer())
	buffer.put_u8(FORMAT)
	buffer.put_u16(clampi(game_version, 0, 65535))
	buffer.put_u16(clampi(protocol_version, 0, 65535))
	buffer.put_u16(clampi(port, 0, 65535))
	var name_bytes := _trim_name(name)
	buffer.put_u8(name_bytes.size())
	buffer.put_data(name_bytes)
	return buffer.data_array


## {} for anything that is not a well-formed announcement, else
## {game_version, protocol_version, port, name}.
static func decode(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() < 12 or bytes.slice(0, 4).get_string_from_ascii() != MAGIC:
		return {}
	var buffer := StreamPeerBuffer.new()
	buffer.big_endian = true
	buffer.data_array = bytes
	buffer.seek(4)
	if buffer.get_u8() != FORMAT:
		return {}
	var game_version := buffer.get_u16()
	var protocol_version := buffer.get_u16()
	var port := buffer.get_u16()
	var name_length := buffer.get_u8()
	if port == 0 or name_length > NAME_MAX or bytes.size() != 12 + name_length:
		return {}
	var name := bytes.slice(12, 12 + name_length).get_string_from_utf8()
	return {"game_version": game_version, "protocol_version": protocol_version, "port": port, "name": name}


## Drop games not heard from within `expiry` seconds (L4). True if any went.
static func prune(found: Dictionary, now_millis: int, expiry := HOST_EXPIRY) -> bool:
	var gone: Array = []
	for key: String in found:
		if now_millis - int(found[key].seen) > int(expiry * 1000.0):
			gone.append(key)
	for key: String in gone:
		found.erase(key)
	return not gone.is_empty()


## Record one heard announcement (L3, L5). True if the list visibly changed
## (a new game, or a known one changed name or version).
static func record(found: Dictionary, address: String, info: Dictionary, now_millis: int,
		game_version: int, protocol_version: int) -> bool:
	var key := "%s:%d" % [address, int(info.port)]
	var entry := {
		"address": address,
		"port": int(info.port),
		"name": str(info.name),
		"version_ok": int(info.game_version) == game_version and int(info.protocol_version) == protocol_version,
		"seen": now_millis,
	}
	var before: Dictionary = found.get(key, {})
	found[key] = entry
	return before.is_empty() or before.name != entry.name or before.version_ok != entry.version_ok


## Where announcements go: the limited broadcast plus the /24 broadcast of each
## private IPv4 address, so they leave by every interface on home networks.
static func broadcast_targets(local_addresses: Array) -> Array:
	var targets := ["255.255.255.255"]
	for a: Variant in local_addresses:
		var address := str(a)
		if NetSession.is_private_ipv4(address):
			var parts := address.split(".")
			var target := "%s.%s.%s.255" % [parts[0], parts[1], parts[2]]
			if target not in targets:
				targets.append(target)
	return targets


## A short name to show for this computer's game.
static func default_name() -> String:
	for variable in ["USER", "USERNAME", "LOGNAME"]:
		var value := OS.get_environment(variable).strip_edges()
		if value != "":
			return value
	return "A friend"


static func _trim_name(name: String) -> PackedByteArray:
	var text := name.strip_edges()
	var bytes := text.to_utf8_buffer()
	while bytes.size() > NAME_MAX and text.length() > 0:
		text = text.left(text.length() - 1)
		bytes = text.to_utf8_buffer()
	return bytes


# --- Live --------------------------------------------------------------------------

## Announce a game on `game_port` once a second until stop() (L1).
func advertise(game_port: int, name := "") -> Error:
	stop()
	_udp = PacketPeerUDP.new()
	_udp.set_broadcast_enabled(true)
	var err := _udp.bind(0, "0.0.0.0")
	if err != OK:
		_udp = null
		return err
	_game_port = game_port
	_name = name if name != "" else default_name()
	_next_announce_millis = 0
	mode = Mode.ADVERTISE
	return OK


## Listen for announcements until stop() (L3). An error means the discovery port
## could not be opened (L7).
func listen() -> Error:
	stop()
	_udp = PacketPeerUDP.new()
	var err := _udp.bind(DISCOVERY_PORT, "*")
	if err != OK:
		_udp = null
		return err
	hosts.clear()
	mode = Mode.LISTEN
	return OK


func stop() -> void:
	if _udp:
		_udp.close()
		_udp = null
	var had_hosts := not hosts.is_empty()
	hosts.clear()
	mode = Mode.OFF
	if had_hosts:
		hosts_changed.emit()


## The found games, sorted by name, then address, so the list does not jump.
func host_list() -> Array:
	var list := hosts.values()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.name != b.name:
			return str(a.name).naturalnocasecmp_to(str(b.name)) < 0
		return "%s:%d" % [a.address, a.port] < "%s:%d" % [b.address, b.port])
	return list


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if mode == Mode.ADVERTISE:
		if now >= _next_announce_millis:
			_announce()
			_next_announce_millis = now + int(ANNOUNCE_INTERVAL * 1000.0)
	elif mode == Mode.LISTEN:
		var changed := false
		while _udp and _udp.get_available_packet_count() > 0:
			var bytes := _udp.get_packet()
			var address := _udp.get_packet_ip()
			var info := decode(bytes)
			if info.is_empty() or address == "":
				continue
			changed = record(hosts, _plain_ipv4(address), info, now,
				NetSession.game_version_int(), Protocol.PROTOCOL_VERSION) or changed
		changed = prune(hosts, now) or changed
		if changed:
			hosts_changed.emit()


func _announce() -> void:
	var bytes := encode(NetSession.game_version_int(), Protocol.PROTOCOL_VERSION, _game_port, _name)
	for target: String in broadcast_targets(Array(IP.get_local_addresses())):
		_udp.set_dest_address(target, DISCOVERY_PORT)
		_udp.put_packet(bytes)


## A dual-stack socket reports IPv4 senders as "::ffff:a.b.c.d".
static func _plain_ipv4(address: String) -> String:
	if address.begins_with("::ffff:") and address.count(".") == 3:
		return address.substr(7)
	return address


func _exit_tree() -> void:
	stop()
