extends GutTest
## The CoopPanel: the Join address must be a non-empty IP or host name with an
## optional ":port" (C4, H6), and the panel builds with its three choices, the
## address field and the status line (C1-C3).

var panel: CoopPanel
var session: NetSession


func before_each() -> void:
	session = NetSession.new()
	add_child_autofree(session)
	panel = CoopPanel.new()
	panel.session = session
	add_child_autofree(panel)
	await wait_physics_frames(2)


func test_address_validation() -> void:
	assert_true(CoopPanel.address_ok("192.168.1.42"), "a bare IP is fine")
	assert_true(CoopPanel.address_ok("192.168.1.42:24567"), "an IP with a port is fine")
	assert_true(CoopPanel.address_ok("friends-house.local"), "a host name is fine")
	assert_true(CoopPanel.address_ok("my-house:24567"), "a host name with a port is fine")
	assert_false(CoopPanel.address_ok(""), "empty is refused")
	assert_false(CoopPanel.address_ok("   "), "blank is refused")
	assert_false(CoopPanel.address_ok("1.2.3.4:5:6"), "two colons are refused")
	assert_false(CoopPanel.address_ok("1.2.3.4:abc"), "a non-numeric port is refused")
	assert_false(CoopPanel.address_ok(":24567"), "a port with no host is refused")
	assert_false(CoopPanel.address_ok("bad address"), "spaces are refused")
	assert_false(CoopPanel.address_ok("1.2.3.4/secret"), "slashes are refused")
	assert_true(CoopPanel.address_ok("2001:db8::5"), "a bare IPv6 address is fine (L8)")
	assert_true(CoopPanel.address_ok("[2001:db8::5]:24567"), "a bracketed IPv6 with a port is fine")
	assert_false(CoopPanel.address_ok("[2001:db8::5"), "an unclosed bracket is refused")
	assert_false(CoopPanel.address_ok("[2001:db8::5]:x"), "a bad port after brackets is refused")
	assert_false(CoopPanel.address_ok("[house]:24567"), "only IPv6 goes in brackets")


func test_panel_has_the_three_choices_and_the_fields() -> void:
	assert_not_null(panel.find_child("coop-host-button", true, false), "Host")
	assert_not_null(panel.find_child("coop-join-button", true, false), "Join")
	assert_not_null(panel.find_child("coop-cancel-button", true, false), "Cancel")
	assert_not_null(panel.find_child("coop-address-field", true, false), "the address field")
	assert_not_null(panel.find_child("coop-status-label", true, false), "the status line")
	assert_false(panel.find_child("coop-copy-button", true, false).visible, "copy waits for hosting")


func test_cancel_reports_and_does_not_touch_the_session() -> void:
	watch_signals(panel)
	panel._on_cancel()
	assert_signal_emitted(panel, "cancelled", "Cancel backs out (C2)")
	assert_eq(session.state, NetSession.State.IDLE, "nothing was connected")


func test_bad_address_shows_a_message_and_does_not_connect() -> void:
	panel.address_field.text = ""
	panel._on_join()
	assert_eq(session.state, NetSession.State.IDLE, "an empty address never attempts a connection (H6)")
	assert_ne(panel.find_child("coop-status-label", true, false).text, "Connecting", "the player is told why")


func test_host_status_shows_the_address_and_port() -> void:
	# The live host flow (server, UPnP thread, WELCOME) is exercised by the
	# two-instance coop_smoke; here the status logic is driven directly (C3).
	session.port = 12345
	panel._refresh_host_status()
	await wait_physics_frames(1)
	var status: Label = panel.find_child("coop-status-label", true, false)
	assert_true(status.text.contains(":12345"), "the port to share is shown (C3)")
	assert_true(panel._share_line().ends_with(":12345"), "the share line carries the port")

func test_found_games_become_join_buttons() -> void:
	# L3, L5: feed the panel's listener as if two hosts had announced.
	if panel.beacon.mode != LanBeacon.Mode.LISTEN:
		pending("the discovery port is busy on this computer")
		return
	var now := Time.get_ticks_msec()
	var version := NetSession.game_version_int()
	LanBeacon.record(panel.beacon.hosts, "192.168.1.20", {"game_version": version, "protocol_version": Protocol.PROTOCOL_VERSION, "port": 24567, "name": "ron"}, now, version, Protocol.PROTOCOL_VERSION)
	LanBeacon.record(panel.beacon.hosts, "192.168.1.30", {"game_version": version + 1, "protocol_version": Protocol.PROTOCOL_VERSION, "port": 24567, "name": "sam"}, now, version, Protocol.PROTOCOL_VERSION)
	panel._show_found()
	var buttons := panel.found_list.get_children()
	assert_eq(buttons.size(), 2, "one button per game")
	assert_true((buttons[0] as Button).text.contains("192.168.1.20:24567"), "the address is shown")
	assert_false((buttons[0] as Button).disabled, "same version can be joined")
	assert_true((buttons[1] as Button).disabled, "a different version cannot (L5)")
	assert_eq(panel.found_status.text, "", "no 'looking' line once games are listed")


func test_joining_a_found_game_uses_its_address() -> void:
	# L6: pressing a found game fills the address and joins like typing it.
	panel._join_found("127.0.0.1:24998")
	assert_eq(panel.address_field.text, "127.0.0.1:24998")
	assert_eq(session.state, NetSession.State.CONNECTING, "the join started")
	assert_eq(panel.beacon.mode, LanBeacon.Mode.OFF, "looking stops once joining")
	session.close()
