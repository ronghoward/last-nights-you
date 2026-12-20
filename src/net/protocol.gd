class_name Protocol
extends RefCounted
## The co-op byte protocol: every packet is `[protocol_version, kind, fields...]`.
## Nothing is ever deserialised as objects: the packet travels as `var_to_bytes` and
## comes back with `bytes_to_var`, which never creates objects - the same safe pattern
## the save uses - and every field is type- and range-checked against the kind's schema (N3).
## Pure and stateless, so tests drive it directly.

const PROTOCOL_VERSION := 1
const MAX_PACKET := 512

# Roles for allowed_from
const ROLE_HOST := 0
const ROLE_GUEST := 1

enum Kind {
	HELLO = 1,
	WELCOME = 2,
	REFUSE = 3,
	BYE = 4,
	PING = 5,
	PONG = 6,
	LOBBY_STATE = 10,
	PAD = 11,
	NIGHT_START = 20,
	PLAYER_STATE = 21,
	MONSTER_STATE = 22,
	ACTION = 23,
	NOISE = 24,
	EVENT = 25,
	MORNING = 30,
}

## Schema per kind: {"count": n, "types": [TYPE_*], "ranges": {index: [min, max]}}.
## `ranges` is optional; a field outside its range makes the packet invalid.
const SCHEMA := {
	Kind.HELLO: {"count": 2, "types": [TYPE_INT, TYPE_INT], "ranges": {0: [1, 999], 1: [1, 999]}},
	Kind.WELCOME: {"count": 6, "types": [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_INT], "ranges": {1: [1, 99]}},
	Kind.REFUSE: {"count": 1, "types": [TYPE_INT], "ranges": {0: [0, 2]}},
	Kind.BYE: {"count": 1, "types": [TYPE_INT], "ranges": {0: [0, 3]}},
	Kind.PING: {"count": 1, "types": [TYPE_FLOAT]},
	Kind.PONG: {"count": 1, "types": [TYPE_FLOAT]},
	Kind.LOBBY_STATE: {"count": 3, "types": [TYPE_INT, TYPE_FLOAT, TYPE_STRING]},
	Kind.PAD: {"count": 1, "types": [TYPE_BOOL]},
	Kind.NIGHT_START: {"count": 6, "types": [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_BOOL], "ranges": {1: [1, 99]}},
	Kind.PLAYER_STATE: {"count": 7, "types": [TYPE_FLOAT, TYPE_VECTOR3, TYPE_FLOAT, TYPE_FLOAT, TYPE_INT, TYPE_INT, TYPE_FLOAT],
		"ranges": {3: [-1.5, 1.5], 6: [0.0, 1.0]}},
	# Field 3: the brain's state in the low 4 bits, TallBody.pose_code() above them.
	Kind.MONSTER_STATE: {"count": 5, "types": [TYPE_FLOAT, TYPE_VECTOR3, TYPE_FLOAT, TYPE_INT, TYPE_FLOAT], "ranges": {3: [0, 4095], 4: [0.0, 1.0]}},
	Kind.ACTION: {"count": 2, "types": [TYPE_INT, TYPE_INT], "ranges": {0: [0, 7]}},
	Kind.NOISE: {"count": 2, "types": [TYPE_INT, TYPE_VECTOR3], "ranges": {0: [0, 15]}},
	Kind.EVENT: {"count": 2, "types": [TYPE_INT, TYPE_INT], "ranges": {0: [0, 15]}},
	Kind.MORNING: {"count": 3, "types": [TYPE_INT, TYPE_INT, TYPE_INT], "ranges": {0: [0, 999]}},
}

## What each role may send (N4). The guest may never send world state.
const ALLOWED := {
	ROLE_HOST: [Kind.HELLO, Kind.WELCOME, Kind.REFUSE, Kind.BYE, Kind.PING, Kind.PONG,
		Kind.LOBBY_STATE, Kind.NIGHT_START, Kind.PLAYER_STATE, Kind.MONSTER_STATE,
		Kind.EVENT, Kind.MORNING],
	ROLE_GUEST: [Kind.HELLO, Kind.BYE, Kind.PING, Kind.PONG, Kind.PAD,
		Kind.PLAYER_STATE, Kind.ACTION, Kind.NOISE],
}


static func allowed_from(kind: int, role: int) -> bool:
	return (ALLOWED.get(role, []) as Array).has(kind)


## Encode one packet: `[version, kind, fields]`. Returns an empty array when the
## fields do not fit the kind's schema.
static func encode(kind: int, fields: Array) -> PackedByteArray:
	var schema: Dictionary = SCHEMA.get(kind, {})
	if schema.is_empty() or not _valid(fields, schema):
		return PackedByteArray()
	return var_to_bytes([PROTOCOL_VERSION, kind, fields])


## Decode a packet. Returns {"kind": int, "fields": Array}, or {} when the packet is
## invalid: too big, unknown kind, bad version, wrong field count, wrong type or range.
static func decode(bytes: PackedByteArray) -> Dictionary:
	if bytes.is_empty() or bytes.size() > MAX_PACKET:
		return {}
	# bytes_to_var never creates objects, so a crafted blob can only produce built-in
	# values, which the checks below then refuse.
	var decoded: Variant = bytes_to_var(bytes)
	if not (decoded is Array):
		return {}
	var packet: Array = decoded
	if packet.size() != 3:
		return {}
	if typeof(packet[0]) != TYPE_INT or int(packet[0]) != PROTOCOL_VERSION:
		return {}
	if typeof(packet[1]) != TYPE_INT:
		return {}
	var kind := int(packet[1])
	var schema: Dictionary = SCHEMA.get(kind, {})
	if schema.is_empty():
		return {}
	if not (packet[2] is Array):
		return {}
	var fields: Array = packet[2]
	if not _valid(fields, schema):
		return {}
	return {"kind": kind, "fields": fields}


static func _valid(fields: Array, schema: Dictionary) -> bool:
	if fields.size() != schema.count:
		return false
	var types: Array = schema.types
	var ranges: Dictionary = schema.get("ranges", {})
	for i in fields.size():
		if typeof(fields[i]) != types[i]:
			return false
		if ranges.has(i) and not _in_range(fields[i], ranges[i]):
			return false
	return true


static func _in_range(value: Variant, range: Array) -> bool:
	match typeof(value):
		TYPE_INT, TYPE_FLOAT:
			return value >= range[0] and value <= range[1]
		TYPE_VECTOR3:
			var v: Vector3 = value
			return absf(v.x) <= 1000.0 and absf(v.y) <= 1000.0 and absf(v.z) <= 1000.0
	return true