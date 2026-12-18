# Co-op - Code Summary

Unit 4 of CR6. Branch `cr6-floors-coop`. Two players share one night over
localhost/LAN: the host owns the world, the guest sends input only.

## Files

| File | Purpose |
|---|---|
| `src/net/protocol.gd` | Byte packets `[version, kind, fields]`; encode/decode with hygiene drops, `allowed_from` (N3) |
| `src/net/session.gd` | ENet `SceneMultiplayer` + raw byte packets; HELLO/WELCOME/REFUSE handshake, one-peer limit, PING/PONG 1 Hz, 10 s join/drop timeouts, UPnP on a background thread; disconnect state set before `left.emit` so `close()` never sends BYE over a dead peer |
| `src/net/world_sync.gd` | Shared world state (seed, night, keys, door, caught, alive); host `broadcast`, guest `apply` (A4, A5) |
| `src/net/interpolator.gd` | ~0.12 s buffer, linear interpolation between the two newest states; `clear()` drops the buffer when a stale stream leaks in (S3, S50) |
| `src/net/move_check.gd` | Speed/height/wall sanity for guest states; rejection triggers snap-back (N5) |
| `src/house/person_body.gd` | Procedural humanoid (head, torso, arms, legs with joints); walk/run/crouch/jump/climb/dig/hide stances (R27, S46) |
| `src/house/partner.gd` | `PersonBody` driven by PLAYER_STATE through an Interpolator; name tag, flashlight beam, footsteps and breathing; clock-reversal guard drops a stale lobby stream so the body re-converges on the night stream (S4, S5) |
| `src/night/night.gd` | HOST builds the world + Tall One and owns WorldSync; GUEST builds from the host seed and applies events; MoveCheck + snap-back; caught/fall respawn next to the partner via `CoopRules` (A1-A5, R1-R4) |
| `src/shell/coop_panel.gd` | Host/Join/Cancel overlay; address field; status label (C1-C4) |
| `src/shell/lobby.gd`, `src/shell/main.gd` | Co-op pad opens the panel; guest joins the host's lobby; LOBBY_STATE keeps pads in step; both-on-pad countdown starts the night (C5, C6) |
| `src/shell/screens.gd` | Morning screen `read_only` for the guest; connection status messages (W2, W3, D1-D3) |
| `export_presets.cfg` | macOS network flags (`network_server`/`network_client` UDP) for future sandboxing |
| `tools/coop_smoke.gd`, `.tscn` | Two-instance headless smoke test: join, lobby, shared key, partner body, respawn, catch, disconnect (G2, N6) |

## Tests

| File | Covers |
|---|---|
| `tests/net/test_protocol.gd` | Round-trip, invalid packet drops, version mismatch |
| `tests/net/test_session.gd` | Pure handshake parts (`game_version_int`, `hello_reply`) |
| `tests/net/test_world_sync.gd` | World fold, keys/door/escape for both sides |
| `tests/net/test_interpolator.gd` | Buffer, interpolation smoothness |
| `tests/net/test_move_check.gd` | Impossible-move rejection, non-positive time |
| `tests/house/test_partner.gd` | Anim flags drive the body, name tag, interpolated movement |
| `tests/shell/test_coop_panel.gd` | Panel open/close, host and join flows |
| `tests/shell/test_lobby.gd` | `coop_start` wiring (added this unit) |

## Host authority (the shape of it all)

- The host owns `WorldSync`, the Tall One and the world itself; the guest
  sends only input (N4 `allowed_from`).
- The guest renders MONSTER_STATE through the Interpolator and never runs
  monster AI (`remote` flag on the Tall One).
- Guest moves pass `MoveCheck`; an impossible move resets the check and
  broadcasts SNAP_BACK (N5).
- The guest's week is ephemeral (W1/D3): the guest's save is never touched;
  MORNING folds the host's morning into the guest.
- If one player leaves, the host continues solo (D1) and the guest's night
  ends.

## Deviations from the plan

Recorded in `../plans/coop-code-generation-plan.md`: raw byte packets instead
of object RPCs, PING/PONG as two kinds, live handshake verified by the
two-process smoke test instead of single-process GUT, WELCOME field layout,
`MoveCheck` wall polarity, the two step-16 defect fixes (unconnected
`coop_start`, `partner.position` origin bug), and the two step-17 fixes:

- **`session.close()` sent BYE over a dead peer** (BYE-ordering). The
  disconnected handlers set the session state *after* `left.emit`, so the
  synchronous end-of-night handler tried to send BYE on an already-gone peer.
  The state is now set *before* the emit (host -> LISTENING for D1 solo
  continue, guest -> CLOSED), so `close()` skips the BYE.
- **The partner body was stuck at the lobby pad** (contamination). The
  guest's lobby PLAYER_STATE rides the lobby clock, which runs ahead of the
  night clock; the last lobby states leaked into the night `Interpolator`, so
  `sample()` rendered the stale lobby state at PAD_POS. A clock-reversal guard
  in `Partner.push_state` drops the buffer (`Interpolator.clear()`) when a
  state older than the newest is seen, so the body re-converges on the night
  stream.
## CR8 - finding games on the local network (2026-12-18)
- `src/net/lan_beacon.gd` (`LanBeacon`): announcement packet ("LNYH", format 1, game/protocol version, port, name <= 32 bytes) with pure `encode`/`decode`/`record`/`prune`/`broadcast_targets`; ADVERTISE mode broadcasts once a second to 255.255.255.255 and each private /24; LISTEN mode binds UDP 24566, keeps `hosts`, expires after 3.5 s, emits `hosts_changed`.
- `NetSession`: owns a LanBeacon while hosting, active only while LISTENING with no guest accepted; `split_address`, `join_line`, `best_local_address`, `is_private_ipv4` (IPv6-safe joining, private IPv4 shared first).
- `CoopPanel`: "Games on your network" list of Join buttons (disabled with "different version" on a mismatch); looking stops on Host or Join; `address_ok` takes IPv6; panel fills the screen so it centres.
- Tests: `tests/net/test_lan_beacon.gd` (round-trip property, malformed packets, expiry, version flag, targets, live loopback), `test_session.gd` and `test_coop_panel.gd` additions. `tools/coop_smoke.gd` guest accepts `address=auto`.

## CR9 - independent co-op players (2026-12-18)
- `MoveCheck.judge()` -> ACCEPT / DROP / REJECT: late or repeated states DROP; horizontal speed cap; climb cap up, falling-speed cap down. `check()` = ACCEPT.
- `Night`: `last_safe` (last walkable, non-gap floor stood on); host ignores single REJECTs and sends SNAP_BACK only after `SNAP_AFTER` (1.5 s) of them; falls, catches and corrections wake via `CoopRules.wake_point(spot, last_safe, start, is_safe)` - never next to the partner (replaces `respawn_point`).
- `Player.WOKE_FLAG` (512) for 0.6 s after `respawn()`: the host resets MoveCheck; `Partner` clears its buffer so the body jumps. `Partner.push_state` drops a late state alone (clears only on a > 1 s reversal).
- Tests: `test_move_check.gd` (drop, fall, legal-sequence property), `test_night_rules.gd` (wake_point), `test_partner.gd` (late state, waking jump), `test_world_sync.gd`. `coop_smoke.gd` checks the guest wakes where caught and receives no SNAP_BACK.
