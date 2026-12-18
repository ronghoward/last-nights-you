# CR9 Code Generation Plan - co-op players exist independently (unit: night + net)

Requirements: `inception/requirements/change-request-9.md`. Auto-approved (user choice, 2026-12-18).

- [x] 1. `src/net/move_check.gd`: `judge()` -> ACCEPT / DROP / REJECT; stale or repeated states DROP (I1); drops allowed up to falling speed x dt (I2); `check()` kept as `judge() == ACCEPT`
- [x] 2. `src/house/player.gd`: WOKE_FLAG (512) for 0.6 s after `respawn()` (I7)
- [x] 3. `src/night/coop_rules.gd`: `respawn_point` replaced by pure `wake_point(spot, last_safe, start, is_safe)` (I4-I6)
- [x] 4. `src/night/night.gd`: track the player's last safe spot; host ignores single rejects and sends SNAP_BACK only after 1.5 s of rejects (I3); WOKE resets the baseline and the partner interpolation (I7); fall, catch and snap-back wake points from `wake_point` (I4-I6)
- [x] 5. Tests: `test_move_check.gd` (stale drop, fall allowed, climb cap, property), `test_night_rules.gd` + `test_world_sync.gd` (wake_point), WOKE flag
- [x] 6. Tools: `coop_smoke.gd` checks the guest wakes where it was caught, not next to the host
- [x] 7. Verify: GUT, coop_smoke both sides, autopilot solo night
- [x] 8. Docs + commit

## Deviations
- Found while tracing: `Partner.push_state` wiped its whole interpolation buffer whenever a state arrived older than the newest one (a guard from the removed walkable lobby). Unreliable packets reorder, so ordinary play made the partner body jump. A late state is now dropped alone; only a reversal of more than 1 s clears the buffer.
- MoveCheck's speed check now uses horizontal distance only; height has its own rules (climb cap up, falling speed down), so a fall is no longer read as a teleport.

## Verification
- GUT 155/155 (1249 asserts), incl. a property test that any time-ordered legal walk/run/climb/fall sequence is accepted.
- coop_smoke (address=auto): both exit 0; the guest woke where it was caught, 40.3 m from the host; no SNAP_BACK received all night.
- autopilot seed=35 nights=1: solo WON, 0 falls (solo unchanged).
- Not verified: two people actually walking around on two computers over Wi-Fi (packet reordering and loss are covered by unit tests only).
