# Build and Test Summary

## Build Status
- **Build Tool**: Godot 4.7.2-stable
- **Build Status**: Success for macOS universal and Windows x86_64
- **Build Artifacts**: `build/macos/LastNightsYou.zip` (61 MB), `build/windows/LastNightsYou.exe` (109 MB)

## Test Execution Summary

### Unit, Property and Integration Tests
- **Total**: 52, **Passed**: 52, **Failed**: 0
- Repeated with 6 other property seeds: all passed
- **Coverage**: not measured (no coverage tool for GDScript is set up)

### End-to-End (scripted player)
| Set | Result |
|---|---|
| Standard, 24 weeks | 23 won, no errors or stuck runs |
| Insomnia | 10 nights survived in one run |

### Performance Tests
- 8.2 ms per frame detailed, 5.5 ms without, at 1080p on an Apple M5 Max (target 16.7 ms)
- **Status**: Pass on this machine. Not measured on the M1 or mid-range PC named in NFR-1

### Additional Tests
- **Contract, security**: N/A
- **Exported Mac app**: launches and exits cleanly, signature valid
- **Exported Windows app**: built, **not run** (no Windows machine here)

## Defects found and fixed
| Found by | Defect |
|---|---|
| Scripted play | A self walking backwards could wake and catch the player almost instantly |
| Scripted play | Chases could not be survived once stamina ran out. Standard was not winnable in 24 attempts |
| Input tests | Gamepad A and B did nothing in menus |
| Screenshots | HUD collapsed into a corner, overexposed clocks and eyes |

## Overall Status
- **Build**: Success
- **All Tests**: Pass
- **Ready for Operations**: Yes, after the manual checks in e2e-test-instructions.md
