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

func test_split_address_takes_ipv4_names_and_ipv6() -> void:
	assert_eq(NetSession.split_address("192.168.1.2", 24567), ["192.168.1.2", 24567])
	assert_eq(NetSession.split_address("192.168.1.2:9000", 24567), ["192.168.1.2", 9000])
	assert_eq(NetSession.split_address("house.local:9000", 24567), ["house.local", 9000])
	assert_eq(NetSession.split_address("2001:db8::5", 24567), ["2001:db8::5", 24567], "bare IPv6 (L8)")
	assert_eq(NetSession.split_address("[2001:db8::5]:9000", 24567), ["2001:db8::5", 9000], "bracketed IPv6 with port")
	assert_eq(NetSession.split_address("[2001:db8::5]", 24567), ["2001:db8::5", 24567])


func test_join_line_brackets_ipv6() -> void:
	assert_eq(NetSession.join_line("192.168.1.2", 24567), "192.168.1.2:24567")
	assert_eq(NetSession.join_line("2001:db8::5", 24567), "[2001:db8::5]:24567")


func test_best_local_address_prefers_private_ipv4() -> void:
	assert_eq(NetSession.best_local_address(["2001:db8::5", "fe80::1", "127.0.0.1", "192.168.1.20"]), "192.168.1.20", "L9")
	assert_eq(NetSession.best_local_address(["2001:db8::5", "8.8.4.4"]), "8.8.4.4", "any IPv4 before IPv6")
	assert_eq(NetSession.best_local_address(["fe80::1%en0", "2001:db8::5"]), "2001:db8::5", "link-local skipped")
	assert_eq(NetSession.best_local_address(["127.0.0.1", "169.254.3.3"]), "127.0.0.1", "nothing usable")
	assert_true(NetSession.is_private_ipv4("172.20.0.1"))
	assert_false(NetSession.is_private_ipv4("172.32.0.1"))
