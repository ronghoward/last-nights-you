extends GutTest
## The session's pure logic: the game-version encoding and the handshake decision.
## The live connection itself (ENet, the two-process handshake, timeouts) is
## exercised by tools/coop_smoke.gd, because Godot's multiplayer is per-tree and
## two peers cannot share one process.

func test_game_version_encodes_into_the_protocol_range() -> void:
	var v := NetSession.game_version_int()
	assert_true(v >= 1 and v <= 999, "the encoded version fits the HELLO range: %d" % v)


func test_hello_with_matching_versions_is_accepted() -> void:
	var reply := NetSession.hello_reply([201, Protocol.PROTOCOL_VERSION], false, 201)
	assert_true(reply.is_empty(), "matching versions are accepted")


func test_hello_with_a_different_game_version_is_refused() -> void:
	var reply := NetSession.hello_reply([999, Protocol.PROTOCOL_VERSION], false, 201)
	assert_eq(int(reply.get("kind", -1)), Protocol.Kind.REFUSE, "a version mismatch is refused")
	assert_eq((reply.get("fields", []) as Array)[0], 0, "the reason is 'version'")


func test_hello_with_a_different_protocol_is_refused() -> void:
	var reply := NetSession.hello_reply([201, Protocol.PROTOCOL_VERSION + 1], false, 201)
	assert_eq(int(reply.get("kind", -1)), Protocol.Kind.REFUSE, "a protocol mismatch is refused")
	assert_eq((reply.get("fields", []) as Array)[0], 0, "the reason is 'version'")


func test_second_hello_is_refused_full() -> void:
	var reply := NetSession.hello_reply([201, Protocol.PROTOCOL_VERSION], true, 201)
	assert_eq(int(reply.get("kind", -1)), Protocol.Kind.REFUSE, "a second guest is refused")
	assert_eq((reply.get("fields", []) as Array)[0], 1, "the reason is 'full'")


func test_close_with_no_peer_is_safe() -> void:
	var session := NetSession.new()
	session.close()  # never hosted or joined
	assert_eq(session.state, NetSession.State.CLOSED, "closing an idle session is safe")
	session.free()