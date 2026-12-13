extends GutTest
## The byte protocol: round-trip, the N3 hygiene drops, and who may send what.
## Invalid packets are hand-built with var_to_bytes so decode-side rejection is
## tested deterministically.

const KINDS_WITH_FIELDS := {
	Protocol.Kind.HELLO: [100, 1],
	Protocol.Kind.WELCOME: [42, 3, 2, 5, 0, 0],
	Protocol.Kind.REFUSE: [0],
	Protocol.Kind.BYE: [1],
	Protocol.Kind.PING: [1.5],
	Protocol.Kind.PONG: [1.5],
	Protocol.Kind.LOBBY_STATE: [3, 2.0, "hi"],
	Protocol.Kind.PAD: [true],
	Protocol.Kind.NIGHT_START: [42, 3, 0, Vector3(1, 2, 3), Vector3(4, 5, 6), false],
	Protocol.Kind.PLAYER_STATE: [10.0, Vector3(1, 2, 3), 0.5, 0.1, 5, 2, 0.8],
	Protocol.Kind.MONSTER_STATE: [10.0, Vector3(1, 2, 3), 0.5, 3, 0.5],
	Protocol.Kind.ACTION: [1, 7],
	Protocol.Kind.NOISE: [2, Vector3(1, 2, 3)],
	Protocol.Kind.EVENT: [4, 9],
	Protocol.Kind.MORNING: [3, 0, 0],
}


func _packet(kind: int, fields: Array) -> PackedByteArray:
	return var_to_bytes([Protocol.PROTOCOL_VERSION, kind, fields])


func test_every_kind_round_trips() -> void:
	for kind: int in KINDS_WITH_FIELDS:
		var fields: Array = KINDS_WITH_FIELDS[kind]
		var packet := Protocol.encode(kind, fields)
		assert_gt(packet.size(), 0, "kind %d encodes" % kind)
		var decoded := Protocol.decode(packet)
		assert_eq(decoded.get("kind", -1), kind, "kind %d decodes" % kind)
		assert_eq((decoded.get("fields", []) as Array).size(), fields.size(), "kind %d field count" % kind)
		for i in fields.size():
			assert_eq(decoded.fields[i], fields[i], "kind %d field %d" % [kind, i])


func test_vector_and_string_fields_survive() -> void:
	var packet := Protocol.encode(Protocol.Kind.PLAYER_STATE, [10.0, Vector3(1.5, -2.25, 3.125), 0.5, 0.1, 5, 2, 0.8])
	var decoded := Protocol.decode(packet)
	assert_almost_eq((decoded.fields[1] as Vector3).x, 1.5, 0.0001)
	assert_almost_eq((decoded.fields[1] as Vector3).y, -2.25, 0.0001)
	var msg := Protocol.encode(Protocol.Kind.LOBBY_STATE, [3, 2.0, "ready when you are"])
	assert_eq(Protocol.decode(msg).fields[2], "ready when you are")


func test_oversized_packet_is_dropped() -> void:
	var big := PackedByteArray()
	big.resize(Protocol.MAX_PACKET + 1)
	assert_eq(Protocol.decode(big), {}, "too big is dropped")


func test_encode_rejects_invalid() -> void:
	assert_eq(Protocol.encode(99, [1]), PackedByteArray(), "unknown kind")
	assert_eq(Protocol.encode(Protocol.Kind.PAD, [true, false]), PackedByteArray(), "wrong count")
	assert_eq(Protocol.encode(Protocol.Kind.PLAYER_STATE, [10.0, "nope", 0.5, 0.1, 5, 2, 0.8]), PackedByteArray(), "wrong type")
	assert_eq(Protocol.encode(Protocol.Kind.PLAYER_STATE, [10.0, Vector3.ONE, 0.5, 0.1, 5, 2, 5.0]), PackedByteArray(), "out-of-range battery")


func test_decode_rejects_wrong_version() -> void:
	var packet := var_to_bytes([Protocol.PROTOCOL_VERSION + 1, Protocol.Kind.HELLO, [100, 1]])
	assert_eq(Protocol.decode(packet), {}, "wrong version is dropped")


func test_decode_rejects_unknown_kind() -> void:
	var packet := var_to_bytes([Protocol.PROTOCOL_VERSION, 99, [1]])
	assert_eq(Protocol.decode(packet), {}, "unknown kind is dropped")


func test_decode_rejects_wrong_count() -> void:
	var packet := var_to_bytes([Protocol.PROTOCOL_VERSION, Protocol.Kind.PAD, [true, false]])
	assert_eq(Protocol.decode(packet), {}, "wrong count is dropped")


func test_decode_rejects_wrong_types() -> void:
	var packet := var_to_bytes([Protocol.PROTOCOL_VERSION, Protocol.Kind.PLAYER_STATE, ["no", "no", 0.5, 0.1, 5, 2, 0.8]])
	assert_eq(Protocol.decode(packet), {}, "wrong types are dropped")


func test_decode_rejects_out_of_range() -> void:
	var packet := var_to_bytes([Protocol.PROTOCOL_VERSION, Protocol.Kind.PLAYER_STATE, [10.0, Vector3.ONE, 0.5, 9.0, 5, 2, 0.8]])
	assert_eq(Protocol.decode(packet), {}, "out-of-range pitch is dropped")


func test_decode_rejects_non_array_packet() -> void:
	var packet := var_to_bytes({"not": "an array"})
	assert_eq(Protocol.decode(packet), {}, "a non-array packet is dropped")


func test_allowed_from_gates_world_state() -> void:
	# The guest may never send world state.
	assert_false(Protocol.allowed_from(Protocol.Kind.WELCOME, Protocol.ROLE_GUEST))
	assert_false(Protocol.allowed_from(Protocol.Kind.MONSTER_STATE, Protocol.ROLE_GUEST))
	assert_false(Protocol.allowed_from(Protocol.Kind.EVENT, Protocol.ROLE_GUEST))
	assert_false(Protocol.allowed_from(Protocol.Kind.NIGHT_START, Protocol.ROLE_GUEST))
	assert_false(Protocol.allowed_from(Protocol.Kind.MORNING, Protocol.ROLE_GUEST))
	# The guest may send its own input and actions.
	assert_true(Protocol.allowed_from(Protocol.Kind.HELLO, Protocol.ROLE_GUEST))
	assert_true(Protocol.allowed_from(Protocol.Kind.PAD, Protocol.ROLE_GUEST))
	assert_true(Protocol.allowed_from(Protocol.Kind.PLAYER_STATE, Protocol.ROLE_GUEST))
	assert_true(Protocol.allowed_from(Protocol.Kind.ACTION, Protocol.ROLE_GUEST))
	assert_true(Protocol.allowed_from(Protocol.Kind.NOISE, Protocol.ROLE_GUEST))
	# The host does not send the guest-only kinds.
	assert_false(Protocol.allowed_from(Protocol.Kind.PAD, Protocol.ROLE_HOST))
	assert_false(Protocol.allowed_from(Protocol.Kind.ACTION, Protocol.ROLE_HOST))
	assert_false(Protocol.allowed_from(Protocol.Kind.NOISE, Protocol.ROLE_HOST))
	# The host sends world state.
	assert_true(Protocol.allowed_from(Protocol.Kind.MONSTER_STATE, Protocol.ROLE_HOST))
	assert_true(Protocol.allowed_from(Protocol.Kind.EVENT, Protocol.ROLE_HOST))