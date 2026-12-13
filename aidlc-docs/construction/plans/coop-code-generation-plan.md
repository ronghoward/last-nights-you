# Code Generation Plan - Unit 4: co-op (CR6)

Single source of truth for building unit 4. Branch `cr6-floors-coop`; one commit at the end.
Never commit `claude-qwen4.sh`, `kill-ollama.sh` or `claude-qwen4-omlx.sh`.

## Context
- **Design**: `../coop/functional-design/` (domain-entities, business-rules H/A/S/R/W/D/N/P/C, business-logic-model, frontend-components, story-traceability). Protocol outline: `../../inception/application-design/network-protocol.md`.
- **Stories**: S42, S43, S44, S45, S46, S47, S48, S49, S50.
- **Depends on**: unit 3 as built (`Night.Mode`, pure `CoopRules`, `coop_port` setting, lobby + pads).
- **Rules**: G1 (autopilot keeps working), G2 (coop_smoke two-instance test), G3 (use unit 3's CoopRules/Mode hooks).

## Steps

### Pure net core (no nodes, fully testable)
- [x] 1. `src/net/protocol.gd`: `PROTOCOL_VERSION`, `MAX_PACKET` 512, `KINDS` table (1-30), `encode(kind, fields) -> PackedByteArray`, `decode(bytes) -> Dictionary` (empty when invalid: size, unknown kind, wrong count/type/range), `allowed_from(kind, role)` (N3)
- [x] 2. `src/net/interpolator.gd`: `BUFFER` ~0.12 s, `push(state, time)`, `sample(render_time) -> state` linear interpolation between the two newest (S3, S50)
- [x] 3. `src/net/move_check.gd`: `MAX_SPEED`, `MAX_HEIGHT_CHANGE`, `check(state, nav) -> bool` (speed, height, not inside walls; N5)
- [x] 4. `tests/net/test_protocol.gd`, `test_interpolator.gd`, `test_move_check.gd`: round-trip, hygiene drops, version mismatch, interpolation smoothness, impossible-move rejection

### Session and world sync
- [x] 5. `src/net/session.gd`: ENetMultiplayerPeer; `host(port)` (server + UPnP on a background thread), `join(address)` (client + HELLO), `close()`; states IDLE/LISTENING/CONNECTING/CONNECTED/CLOSED; signals joined/left/failed/message; handshake (HELLO -> WELCOME/REFUSE), one-peer limit, PING/PONG 1 Hz, join timeout 10 s
- [x] 6. `src/net/world_sync.gd`: shared-world state (seed, night, keys_found, door_open, escaped, caught, alive); `apply(EVENT)` for the guest, `broadcast(EVENT)` for the host; keys gone for both, door + win for both (A4, A5)
- [x] 7. `tests/net/test_session.gd`, `test_world_sync.gd`: localhost handshake, version/full refusal, timeout, world fold

### Partner body
- [x] 8. `src/house/person_body.gd`: procedural humanoid body (head, torso, arms, legs with joints) modelled on `TallBody`; stance/anim states for walk, run, crouch, jump, climb, dig, hide; name-tag hook; R27/S46
- [x] 9. `src/house/partner.gd`: a `PersonBody` driven by the network PLAYER_STATE through an `Interpolator`; "Host"/"Guest" name tag; `flashlight_on` drives their beam; 3D footsteps and breathing (S4, S5)
- [x] 10. `tests/house/test_partner.gd`: anim flags drive the body, name tag, interpolated movement

### Night and shell wiring
- [x] 11. `src/night/night.gd`: HOST builds the world + Tall One, owns WorldSync, broadcasts MONSTER_STATE/EVENT, receives guest PLAYER_STATE/ACTION/NOISE, MoveCheck + snap back; GUEST builds from the host seed, applies EVENTs, sees MONSTER_STATE, sends its own state; night starts when both on the pad, won when both reach the door; caught/fall respawn via CoopRules next to partner (A1-A5, R1-R4)
- [x] 12. `src/shell/coop_panel.gd`: Host/Join/Cancel overlay; address field; status label (address:port, UPnP result, errors); drives a NetSession (C1-C4)
- [x] 13. `src/shell/lobby.gd` + `src/shell/main.gd`: Co-op pad opens the CoopPanel (replaces "not open yet"); on connect the guest joins the host's lobby; LOBBY_STATE keeps pads in step; night starts when both on the pad (C5, C6)
- [x] 14. `src/shell/screens.gd`: morning screen `read_only` flag for the guest (buy inert, note that the host chooses); connection status messages (W2, W3, D1-D3)

### Export and smoke test
- [x] 15. `export_presets.cfg`: macOS network permission (client/server UDP) so the builds can send (`app_sandbox/network_server=true`, `network_client=true`; the builds are not sandboxed, so UDP needs no entitlement today - the flags keep co-op working if sandboxing is ever enabled; verified with a codesign check at export time)
- [x] 16. `tools/coop_smoke.gd` + `.tscn`: two instances on localhost headless - join, lobby, shared key, partner body, respawn next to partner, catch, disconnect (G2, N6). Also added `test_lobby.gd::test_coop_start_begins_the_night` for the C6 wiring.

### Verify and commit
- [x] 17. GUT suite green; boot check; autopilot solo still WON (G1); coop_smoke passes
- [x] 18. Update `coop/code/code-summary.md`, `aidlc-state.md`, `audit.md`; commit on the branch

## Story traceability
| Story | Steps |
|---|---|
| S42 open co-op from the pad | 12, 13 |
| S43 host a game | 5, 12, 15 |
| S44 join a friend | 5, 12 |
| S45 share one night | 6, 11 |
| S46 see my partner | 8, 9 |
| S47 fall or be caught in co-op | 6, 11 (CoopRules from unit 3) |
| S48 the week is the host's | 11, 14 |
| S49 when someone leaves | 5, 11, 14 |
| S50 play through lag | 2, 3, 6 |

## Deviations (recorded as they happen)
- **PING/PONG are two kinds** (5 PING, 6 PONG). The outline lumped them as "5 | PING / PONG"; the protocol schema gives each its own kind so the unreliable stream stays unambiguous.
- **Session transport is raw ENet packets, not object RPCs.** Godot 4.7's `MultiplayerAPI.rpc` is object-based (`rpc(peer, object, method, args)`); the Protocol's byte packets ride `SceneMultiplayer.send_bytes` out and the `peer_packet(id, bytes)` signal in. Verified across two headless processes: reliable guest->host and unreliable host->guest both deliver. Peer ids are unique 32-bit values (not sequential ENet ids), and the multiplayer root path must be absolute (`/root`).
- **Live handshake/timeout is verified by `coop_smoke` (two processes), not single-process GUT.** Godot's multiplayer is per-tree, so two peers cannot share one process. `test_session.gd` covers the pure parts (`game_version_int`, `hello_reply`); connect, join/drop timeout and the full handshake are exercised by the two-instance smoke test.
- **WELCOME fields** are `[seed, night, lucidity, insight, total_habit_levels, lobby_bits]`. The guest's week is ephemeral (W1/D3: the guest's own save is never touched); exact habit levels are refined by MORNING (W4).
- **MoveCheck's `wall_ok` polarity** is "true = this spot is OK" (step 11). Night's `_wall_ok` returns true for every space a player can legitimately occupy (vents, ladders, ramps, gaps, hideouts, furniture tops - spaces the route grid blocks), so `_open` honours that polarity instead of treating true as "blocked". The plan's `check(state, nav)` grew a `time` argument and the optional `wall_ok` callable so N5's snap-back and the non-positive-time rejection live in one pure function.
- **Step 11 also touched two unit-3 files**: `tall_one.gd` gained a `remote` flag (A1: the guest's body is driven by MONSTER_STATE, `_physics_process` stands down) and `lost_key.gd` gained `mark_found` (A4: the non-digging side sees the key go through the same tween and sound).
- **`lobby.coop_start` was never connected** (found while writing the smoke test, step 16). The lobby's both-on-pad countdown emits `coop_start`, but `_build_lobby` connected only the four pad buttons — so the host's countdown completed and nothing ever called `start_night`, and the co-op night could never begin. `_build_lobby` now connects `lobby.coop_start` to `start_night` (C6). `test_lobby.gd` gained a wiring test.
- **`_coop_positions` read `partner.position`, which is always the origin** (found while writing the smoke test, step 16). The `Partner` node never moves — its child `body` does — so the guest's respawn point was world origin, and `_safe_respawn` silently degraded to `start_point` instead of "next to the partner" (R1/R3). It now reads `partner.body.position`.
- **N4's gate had the wrong polarity on the receive path** (found by the step 17 smoke run). `ALLOWED` is the sender-side table ("what each role may send"), but `_on_peer_packet` checked it against the *receiver's* role — so the guest silently dropped every host packet (WELCOME first: the guest could never finish the handshake) and the host dropped guest input. The receive path now checks the *other* role's send permission. The pure `allowed_from` tests were right; only the caller was wrong.
- **`Thread.wait()` does not exist** (found by the step 17 smoke run). Session's UPnP result pickup called `_upnp_thread.wait()`; the method is `wait_to_finish()`. The runtime error aborted `_process` for the frame it happened on. Fixed.
- **`_on_coop_connected` took 0 arguments but `session.joined` emits one** (found by the step 17 smoke run). The signal call errored, so the handler never ran from that connection; the host only reached the co-op lobby via the panel's 0-arg `connected` path, and the guest had no fallback — it timed out. The handler now takes an optional `_peer_id`, which keeps both connection shapes legal; the `is_in_coop` guard takes it once.
- **The smoke test must run without `--fixed-fps`** (found by the step 17 smoke run). A fixed fps ticks headless scenes faster than real time (the lobby-only host raced its 30 s join window in ~1 s of real time), so the two processes' game clocks drift apart and expire each other's wait windows. The script header now says so, the host runs first (a refused join has no retry), and the host's join window is 60 s.
- **`session.close()` could send BYE over an already-dead peer** (found by the step 17 smoke run). `_on_peer_disconnected`/`_on_server_disconnected` set the session state *after* `left.emit`, so the synchronous end-of-night handler (`main` -> `session.close()`) still tried to send BYE on a peer that was already gone ("Trying to send a raw packet via a multiplayer peer which is not connected"). The state is now set *before* `left.emit` (host -> LISTENING for D1 solo continue, guest -> CLOSED), so `close()` sees a dead session and skips the BYE.
- **The partner body was stuck at the lobby pad** (found by the step 17 smoke run). The guest's lobby sends PLAYER_STATE on the *lobby* clock until `queue_free` completes at night-start, and the lobby clock runs *ahead* of the night clock; the last few lobby states leaked into the host's/guest's night `Interpolator`, so `_latest_time` became the lobby clock and `sample()` rendered the stale lobby state at PAD_POS (the partner body never moved off the pad and the proximity check failed). Fixed with a clock-reversal guard in `Partner.push_state`: a state older than the newest one seen means a stale stream arrived after a fresh one, so the buffer is dropped (`Interpolator.clear()`) and the body re-converges on the night stream. Added `Interpolator.clear()` for this. Covers both sides (both call `push_state`).