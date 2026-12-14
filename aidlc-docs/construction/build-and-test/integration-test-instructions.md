# Integration Test Instructions

These run with the unit tests (`tests/` recursively).

## Single-process integration

| Scenario | File |
|---|---|
| A past self repeats the recorded route and facing | `tests/night/test_night_scene.gd` |
| Suspicion builds before waking, then capture | same |
| Shadowing earns Insight unnoticed | same |
| Hiding works and is recorded | same |
| A wardrobe occupied by a past self is a trap | same |
| Hiding in a chaser's sight fails | same |
| Winding every clock opens the door, and leaving ends the night | same |
| Title, walking, pause, continue, by keyboard and gamepad events | `tests/shell/test_input_flow.gd` |

## Co-op integration (CR6 unit 4)

Godot's multiplayer is per-tree, so a live two-peer handshake cannot run in one
process. The pure parts are covered by GUT; the live handshake/timeout is covered
by the two-process smoke test below.

| Scenario | File |
|---|---|
| Protocol round-trip, invalid-packet drops, version mismatch | `tests/net/test_protocol.gd` |
| Handshake pure parts (`game_version_int`, `hello_reply`) | `tests/net/test_session.gd` |
| World fold: keys/door/escape for both sides | `tests/net/test_world_sync.gd` |
| Interpolator buffer + smoothness; `clear()` on a stale stream | `tests/net/test_interpolator.gd` |
| MoveCheck rejects impossible guest moves | `tests/net/test_move_check.gd` |
| Partner body driven by PLAYER_STATE, name tag, clock-reversal guard | `tests/house/test_partner.gd` |
| Coop panel open/close, host and join flows | `tests/shell/test_coop_panel.gd` |
| Title `coop_start` wiring and the Ready countdown (CR7) | `tests/shell/test_title.gd` |

## Two-process co-op smoke test (live handshake)

```bash
# host first (a refused join has no retry); never use --fixed-fps here
godot --headless --path . res://tools/coop_smoke.tscn -- role=host
# once the host log shows "hosting on port 24611":
godot --headless --path . res://tools/coop_smoke.tscn -- role=guest address=127.0.0.1
```

- **Expected**: both processes exit 0. The story played: join -> co-op room (both Ready) -> night ->
  shared keys -> Waking Door -> catch -> wake next to the host -> disconnect (host
  continues solo). Each side writes its story to `/tmp/coop_smoke_<role>.log`.
- `--fixed-fps` must NOT be used: a fixed fps ticks headless game time ~30x ahead
  and the two processes' clocks drift apart, expiring each other's wait windows.