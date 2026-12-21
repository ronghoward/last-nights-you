# Code Summary - unit: waterpark (CR12)

Change request 12 adds one new map - an abandoned waterpark - on even nights, keeping
the ball-pit house on odd nights. Night 1 = ball pit, night 2 = waterpark, and so on.

## Modified files

| File | What changed |
|---|---|
| `src/house/house_layout.gd` | `kind` field + `map_kind(night)` (even = waterpark, odd = ballpit); `generate(seed, night)` derives kind from the night; waterpark piece kinds `tube`/`scaffold`/`rusty_stairs`/`debris` added to PIECES/STANDABLE; `WATER_TALL`/`WATER_LOW`/`WATER_CENTRE`/`WATER_MID` tables; `_furnish_waterpark(room)` mirroring ball-pit furnishing (same rng stream, corner shuffle, hideout chance, vent clearance, connectivity drop loop). |
| `src/house/furniture_models.gd` | Four new meshes: `tube` (giant spiral slide helix round an iron column), `scaffold` (steel posts, cross braces, plank platforms), `rusty_stairs` (rusted step stack with rails), `debris` (grime mound, broken tiles, iron pipe). |
| `src/house/house_builder.gd` | `WATERPARK_LOOKS` (nine theme keys: grimy industrial walls, dim lamps, dark-water `balls`, per-theme slide accent blue/yellow/orange) and `WATERPARK_SIGNS`; `looks_for(layout)`; kind-aware `palette()` (dark-water sea texture); `_build_room` waterpark branch (grimy slabs, waterpark signs, tube-slide accent colours, clutter scatter skipped); dimmer lighting (lit threshold 0.45, energy 2.0-3.5, tube glow 0.9, fog/indirect lowered); `_build_beyond` darkened (steel pillars, dim panels, black haze, dark roof). |
| `src/house/pit_shaft.gd` | Bottom plane darkened to dark water on waterpark nights; shaft walls and pillars unchanged (BR10). |
| `src/night/night.gd` | `waterpark` field set in `setup()`; BallPit/BallSpray skipped and `pit.set_holes`/`pit.follow` guarded on waterpark nights (BR8); hideout setup and `_balls_at` via `HouseBuilder.looks_for(layout)`; `WATERPARK_OPENINGS` with night-parity selection; waterpark death text ("You fell into the dark water") and gap hint. `coop_spawns` untouched (BR12 - kind derives from the same night number). |
| `src/shell/dream_map.gd` | Room tone via `HouseBuilder.looks_for(night.layout)` (dark-water tones on the map). |

## Created files

| File | What it is |
|---|---|
| `tools/night_jump.gd` + `tools/night_jump.tscn` | Test tool: boots the real game straight to `night=N` (default 2) with a human player at the keyboard; prints which map the night is. Mirrors the autopilot `from=N` pattern; never touches real saves. |
| `tests/house/test_waterpark.gd` | PBT-03 property tests (8 tests): kind parity over nights 1-12, waterpark connectivity at sizes 6/9/12, exit/key-spots/plan-keys/hideouts reachable, furniture clear of vents and gaps, only waterpark/hideout piece kinds, odd-night ball-pit regression guard, hideouts kept sometimes. |

## Deviations from the plan

1. `_collide_piece`: no new match arms - the existing default arm gives full-box collision, which matches the `_room_grid` connectivity validation exactly.
2. `_balls_surface`: no change needed - the kind-aware `palette()` bakes dark-water colours into the existing ball-sea shader material.
3. Player splash guard: no change needed - `src/house/player.gd:558` already guards with `if night and night.spray`, and spray is null on waterpark nights.
4. The "buried in the balls" key hint is night-1 only (ball-pit), so no waterpark variant was added.
5. A fourth `LOOKS` read was found beyond the planned three: `src/shell/dream_map.gd:33` - wired to `looks_for` as well.
6. Waterpark death text and gap hint were added (beyond the planned OPENINGS/sign variants) for BR11 wording consistency.
7. One fix during verification: the slide-accent flag needed an explicit `bool` type (`piece.kind` is Variant, so `:=` inference failed).

## Verification results

- `godot --headless --path . --import`: clean (0 script errors).
- Full GUT suite: **All tests passed** - including the unmodified existing tests (BR3 ball-pit preservation).
- Waterpark suite: 8/8 passed.
- Autopilot smoke `from=2`: "night 2 escaped in 1:28, 3 keys, 0 falls, 0 climbs, 1 vents, 23 rooms built" - WON, exit 0.

## How to test the waterpark

- Interactive: `godot --path . res://tools/night_jump.tscn -- night=2 seed=3` (even nights are the waterpark; odd nights the ball pit).
- Or play normally: survive night 1, sleep, wake on night 2 - the waterpark.
- Automated smoke: `godot --headless --fixed-fps 60 --path . res://tools/autopilot.tscn -- seed=3 from=2 nights=1`.