# Build and Test Summary

CR6 complete (units 1-4: world, monster, game, co-op). Version 2.2.0.

## Build Status
- **Build Tool**: Godot 4.7.2-stable (export templates installed)
- **Build Status**: Success for macOS universal and Windows x86_64
- **Build Artifacts**: `build/macos/LastNightsYou.zip` (61 MB), `build/windows/LastNightsYou.exe` (109 MB)
- **Bundle version**: macOS `CFBundleShortVersionString` / `CFBundleVersion` = 2.2.0; Windows file/product version = 2.2.0 (export preset version fields were hardcoded to 0.1 and are now set to track the release)

## Test Execution Summary

### Unit, property and integration tests (GUT 9.7.1)
- **Total**: 129 tests, **Passed**: 129, **Failed**: 0 (1158 asserts, "All tests passed!")
- Driven by `.gutconfig.json` (`tests/` recursively, `test_*.gd`). Exit code is not proof of passing; the summary is grepped for "Passing Tests" / "[Failed]".
- Property tests use a fixed seed; others explored with `PROP_SEED`.
- **Coverage**: not measured (no coverage tool for GDScript is set up)

### Co-op integration (CR6 unit 4)
- Pure net core covered by GUT: `test_protocol`, `test_session` (handshake pure parts), `test_world_sync`, `test_interpolator`, `test_move_check`, `test_partner`, `test_coop_panel`, `test_lobby` (`coop_start` wiring).
- **Live two-process smoke test** (`tools/coop_smoke.tscn`, localhost port 24611, seed 4242): **both processes exit 0**. Full story: join -> lobby -> night -> shared keys -> Waking Door -> catch -> wake next to the host -> disconnect (host continues solo). Never run with `--fixed-fps` (the two clocks drift apart).

### End-to-end (scripted player)
| Set | Result |
|---|---|
| Autopilot solo, seed=35, 7 nights (G1 guard) | WON - 7 nights escaped, caught 1, falls 0, exit 0 |
| Boot check (main.tscn lobby -> ending) | clean |
|coop_smoke two-process (G2 guard) | PASS, both exit 0 |

### Performance Tests
- Autopilot solo full week frame median ~7.3 ms (target 16.7 ms). Earlier detailed measurements on an Apple M5 Max at 1080p: 8.2 ms detailed, 5.5 ms without.
- **Status**: Pass on this machine. Not measured on the M1 or mid-range PC named in NFR-1.

### Additional Tests
- **Contract, security**: N/A
- **Exported Mac app**: zip integrity OK, bundle structure correct, signature VALID (adhoc, `com.lastnightsyou.game`)
- **Exported Windows app**: built, **not run** (no Windows machine here)

## Defects found and fixed during CR6
| Found by | Defect |
|---|---|
| coop_smoke (step 16) | `lobby.coop_start` emitted but never connected - the co-op night could never begin |
| coop_smoke (step 16) | `_coop_positions` read `partner.position` (always origin) - guest respawn degraded to start_point instead of next to the partner |
| coop_smoke (step 17) | N4 receive-polarity inverted - guest dropped every host packet, host dropped guest input |
| coop_smoke (step 17) | `Thread.wait()` does not exist (it is `wait_to_finish()`) - aborted the UPnP pickup frame |
| coop_smoke (step 17) | `_on_coop_connected` arity mismatch - handler never ran from the signal connection |
| coop_smoke (step 17) | `session.close()` sent BYE over an already-dead peer - state now set before `left.emit` |
| coop_smoke (step 17) | partner body stuck at the lobby pad - the lobby's PLAYER_STATE (lobby clock, ahead of the night clock) leaked into the night Interpolator; clock-reversal guard now drops the stale buffer |

## Overall Status
- **Build**: Success (macOS universal + Windows x86_64, version 2.2.0)
- **All Tests**: Pass (GUT 129/129, coop_smoke both exit 0, autopilot solo WON)
- **Ready for release**: Yes - release v2.2.0 with the macOS zip and Windows exe (per the memory rule, after unit 4)

## Next Steps
Release v2.2.0: merge `cr6-floors-coop` to `main`, tag, and publish the GitHub release with `LastNightsYou.zip` and `LastNightsYou.exe`.
## CR7 - title screen (2026-12-14)
| Check | Result |
|---|---|
| GUT suite | 130/130 passing, 1174 asserts (`test_lobby` replaced by `test_title`, 13 tests) |
| Windowed screenshot (autopilot `shots=`) | title over the 3D pit backdrop, Settings over it - correct |
| coop_smoke (two processes) | both exit 0: join -> both Ready -> night as HOST/GUEST -> shared keys -> door -> catch -> wake next to host -> leave |
| Autopilot seed=35 nights=1 | WON, night 1 escaped in 1:03 |
| Exports | not rebuilt (no release requested) |

## CR12 - waterpark (2026-12-21)
| Check | Result |
|---|---|
| Import | Clean, 0 script errors (one fix during verification: explicit `bool` on the slide-accent flag) |
| GUT suite | All tests passed, 1913 asserts; `test_waterpark.gd` 8/8 (PBT-03) |
| Ball-pit regression (BR3) | Existing tests unmodified and green |
| Autopilot seed=3 from=2 nights=1 | WON - night 2 (waterpark) escaped in 1:28, 3 keys, 0 falls, 0 climbs, 1 vent, 23 rooms built, exit 0 |
| Night-jump tool | `tools/night_jump.tscn` created: boots night N (default 2) with a human player; prints the map kind |
| Exports | not rebuilt (no release requested; release awaits the user's explicit word) |
