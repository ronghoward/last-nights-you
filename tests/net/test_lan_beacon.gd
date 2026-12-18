extends GutTest
## CR8: the LAN announcement. Encode/decode is pure (round trip as a property,
## PBT-02), foreign bytes are ignored, found games expire (L4), a different
## version is flagged (L5). The live broadcast is exercised by coop_smoke with
## address=auto.


func test_round_trip_property() -> void:
	var gen := func(rng: RandomNumberGenerator, size: float) -> Dictionary:
		var name := ""
		var letters := "abcdefghijklmnopqrstuvwxyzÅéß日本 -_"
		for i in rng.randi_range(0, int(4 + size * 40)):
			name += letters[rng.randi_range(0, letters.length() - 1)]
		return {
			"game_version": rng.randi_range(0, 65535),
			"protocol_version": rng.randi_range(0, 65535),
			"port": rng.randi_range(1, 65535),
			"name": name,
		}
	var property := func(v: Dictionary) -> String:
		var bytes := LanBeacon.encode(v.game_version, v.protocol_version, v.port, v.name)
		if bytes.size() > 12 + LanBeacon.NAME_MAX:
			return "the packet is too long: %d" % bytes.size()
		var back := LanBeacon.decode(bytes)
		if back.is_empty():
			return "a well-formed packet did not decode"
		if back.game_version != v.game_version or back.protocol_version != v.protocol_version or back.port != v.port:
			return "the numbers changed: %s" % back
		if not str(v.name).strip_edges().begins_with(back.name):
			return "the name is not a prefix of the original: %s" % back.name
		return ""
	Prop.check(self, "beacon round trip", gen, property)


func test_foreign_and_broken_packets_are_ignored() -> void:
	var good := LanBeacon.encode(203, 1, 24567, "ron")
	assert_false(LanBeacon.decode(good).is_empty(), "a good packet decodes")
	assert_true(LanBeacon.decode(PackedByteArray()).is_empty(), "empty")
	assert_true(LanBeacon.decode("hello world!!".to_ascii_buffer()).is_empty(), "no magic")
	assert_true(LanBeacon.decode(good.slice(0, good.size() - 1)).is_empty(), "cut short")
	var longer := good.duplicate()
	longer.append(0)
	assert_true(LanBeacon.decode(longer).is_empty(), "trailing bytes")
	var other_format := good.duplicate()
	other_format[4] = 9
	assert_true(LanBeacon.decode(other_format).is_empty(), "an unknown format")
	assert_true(LanBeacon.decode(LanBeacon.encode(203, 1, 0, "x")).is_empty(), "port 0")


func test_found_games_expire() -> void:
	var found := {}
	var info := LanBeacon.decode(LanBeacon.encode(203, 1, 24567, "ron"))
	assert_true(LanBeacon.record(found, "192.168.1.20", info, 1000, 203, 1), "a new game changes the list")
	assert_false(LanBeacon.record(found, "192.168.1.20", info, 2000, 203, 1), "hearing it again does not")
	assert_false(LanBeacon.prune(found, 5000), "heard 3 s ago: still listed")
	assert_true(LanBeacon.prune(found, 6000), "heard 4 s ago: gone (L4)")
	assert_true(found.is_empty())


func test_a_different_version_is_flagged() -> void:
	var found := {}
	LanBeacon.record(found, "10.0.0.5", LanBeacon.decode(LanBeacon.encode(202, 1, 24567, "old")), 0, 203, 1)
	LanBeacon.record(found, "10.0.0.6", LanBeacon.decode(LanBeacon.encode(203, 1, 24567, "new")), 0, 203, 1)
	assert_false(found["10.0.0.5:24567"].version_ok, "older game version (L5)")
	assert_true(found["10.0.0.6:24567"].version_ok, "same version")


func test_broadcast_targets_cover_private_networks() -> void:
	var targets := LanBeacon.broadcast_targets(["127.0.0.1", "fe80::1", "192.168.1.20", "10.1.2.3", "8.8.8.8", "192.168.1.21"])
	assert_eq(targets, ["255.255.255.255", "192.168.1.255", "10.1.2.255"])


func test_listener_hears_an_advertiser_on_this_computer() -> void:
	var listener := LanBeacon.new()
	add_child_autofree(listener)
	if listener.listen() != OK:
		pending("the discovery port is busy on this computer")
		return
	var advertiser := LanBeacon.new()
	add_child_autofree(advertiser)
	assert_eq(advertiser.advertise(24999, "test host"), OK)
	for i in 60:
		await wait_physics_frames(1)
		if not listener.hosts.is_empty():
			break
	var names := listener.host_list().map(func(g: Dictionary) -> String: return g.name)
	assert_has(names, "test host", "the broadcast was heard")
	listener.stop()
	advertiser.stop()
