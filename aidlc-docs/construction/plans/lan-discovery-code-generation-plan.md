# CR8 Code Generation Plan - find co-op hosts on the network (unit: net + shell)

Requirements: `inception/requirements/change-request-8.md`. Auto-approved (user choice, 2026-12-18).

- [x] 1. `src/net/lan_beacon.gd` (new `LanBeacon`): pure `encode`/`decode` of the announcement (magic "LNYH", format 1, game version, protocol version, port, name), `advertise()` (broadcast once a second), `listen()` (bind 24566, poll, keep `hosts`, expire after 3.5 s, `hosts_changed` signal), `stop()` (L1, L3, L4)
- [x] 2. `src/net/session.gd`: the host owns a LanBeacon, active only while LISTENING and nobody accepted, freed on close (L1, L2); `split_address()` for IPv4 / host names / bare IPv6 / `[IPv6]:port` used by `join()` (L8); `_local_address()` prefers private IPv4; `share_line()` brackets IPv6 (L9)
- [x] 3. `src/shell/coop_panel.gd`: "Games on your network" list fed by a listening LanBeacon; buttons join through the same path as typed addresses; version-mismatch rows disabled; looking / cannot-look status; listening stops once Host or Join is pressed (L3-L7); `address_ok()` accepts IPv6 (L8)
- [x] 4. Tests: `tests/net/test_lan_beacon.gd` (round trip property, malformed packets, expiry, version flag); `test_session.gd` (split_address, address preference); `test_coop_panel.gd` (IPv6 addresses, found-game buttons, joining from a found game)
- [x] 5. Tools: `coop_smoke.gd` guest takes `address=auto` and joins the first game it finds
- [x] 6. Verify: GUT, coop_smoke with `address=auto` both sides, windowed panel screenshot with a host found
- [x] 7. Docs (README, code summary, state) + commit

## Deviations
- Found during verification: the Co-op panel never filled the screen (its root Control kept a zero size), so the frame sat in the top-left corner with no dimming. It now uses `set_anchors_and_offsets_preset(FULL_RECT)` and is centred like the other screens. Pre-existing since CR6.
- `NetSession.join()` could not take IPv6 (it split on ":"), and `_local_address()` could pick an IPv6 address to share - the cause of the user's "share the IPv6 address". Fixed under L8/L9.

## Verification
- GUT 150/150 (1239 asserts), including a live listener/advertiser test on this Mac.
- coop_smoke with `address=auto`: the guest found "howaro01's game (192.168.178.117:24611)" by broadcast and played the full story; host and guest exit 0. Typed `address=127.0.0.1` re-run: both exit 0.
- Windowed screenshot: the panel lists the found game as a button, centred.
- Not verified here: two different computers on a real network, Windows firewall, and the exported macOS app's Local Network permission prompt.
