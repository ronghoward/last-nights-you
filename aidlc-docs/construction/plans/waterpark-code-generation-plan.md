# Code Generation Plan - unit: waterpark (CR12)

**Approval mode**: auto-approve
**Single source of truth** for Code Generation of this unit. Workspace root: `/Users/howaro01/Code/games/dreamhouse`. Application code in `src/` and `tools/`; tests in `tests/`; documentation summaries in `aidlc-docs/construction/waterpark/code/`.

## Unit context and dependencies
- Brownfield: all files below exist except `tools/night_jump.*` and `tests/house/test_waterpark.gd`. Modify in place; never create copies.
- Dependencies: HouseLayout first (kind), then FurnitureModels/HouseBuilder, PitShaft, Night, Player guard, tool, tests.
- Contract: ball-pit (odd-night) behaviour must stay identical - the existing GUT suite passes unmodified (BR3).

## Steps

### Step 1 - HouseLayout: map kind + waterpark furnishing (W1, W2, W3, W4, W7)
- [x] Add `var kind: StringName` field and `static func map_kind(night: int) -> StringName` (BR1: even = waterpark, odd = ballpit).
- [x] Derive `kind` inside `generate(seed, night)` using the previously unused night parameter (BR2).
- [x] Add waterpark piece kinds to PIECES: `tube`, `scaffold`, `rusty_stairs`, `debris` with standable/crouch flags per BR6.
- [x] Branch `_furnish(room)` on kind: waterpark places tube/scaffold/rusty_stairs/debris per BR5; never blocks doors, vents or lips (BR6); slide accent colours from theme rotation (BR7 - colour assignment lives in the builder's WATERPARK_LOOKS, Step 3).
- [x] Verify odd-night generation output is unchanged (BR3 - ball-pit `_furnish` body untouched; verified by the unmodified GUT suite in Step 9).

### Step 2 - FurnitureModels: new piece meshes (W3, W4)
- [x] Add `tube` builder: giant spiral tube slide segment (helix of tube segments), accent colour blue/yellow/orange (accent arrives via tint/other from the builder's look table).
- [x] Add `scaffold` builder: metal scaffolding tower with platforms.
- [x] Add `rusty_stairs` builder: rusted stair platform.
- [x] Add `debris` builder: abandoned clutter (broken tiles, pipes, grime piles).

### Step 3 - HouseBuilder: waterpark look, slides, void (W3, W4, W5, W6)
- [x] Add `WATERPARK_LOOKS` (nine theme keys; grimy industrial wall/tint/other/lamp; dark-water `balls` colours) and `WATERPARK_SIGNS`.
- [x] Add `static func looks_for(layout) -> Dictionary`; replace the three direct LOOKS reads (room build done here; Night hideouts / Night `_balls_at` wired in Step 5).
- [x] Make `palette(from, level)` kind-aware (dark-water palette for waterpark).
- [x] `_build_room`: waterpark branch - industrial walls/floor, slide/scaffold meshes, waterpark signs; cobwebs and vents already fit.
- [x] `_collide_piece`: new match arms for tube/scaffold/rusty_stairs/debris (solid boxes). Deviation: the existing default arm already gives full-box collision, which matches the `_room_grid` connectivity validation - no new arms needed.
- [x] `_balls_surface` + `_build_beyond`: dark-water horizon/surface for waterpark (BR9). Deviation: `_balls_surface` needs no change - the dark-water palette baked by kind-aware `palette()` covers it; `_build_beyond` pillars/panels/haze/roof darkened.
- [x] Dimmer, moodier lighting values for waterpark lamp colours (W5).

### Step 4 - PitShaft: dark bottom (W6)
- [x] `build(layout, size)`: darken bottom plane and ambience when `layout.kind == waterpark`; shaft walls/pillars unchanged (BR10).

### Step 5 - Night: kind-conditional world + text (W5, W6, W7, W9)
- [x] `_ready()`: skip BallPit/BallSpray creation on waterpark nights (BR8).
- [x] `_physics_process`: guard ball calls by kind/spray presence.
- [x] Hideout setup and `_balls_at` via `HouseBuilder.looks_for(layout)`. Also wired the fourth read: `src/shell/dream_map.gd` room tone.
- [x] Waterpark text variants: OPENINGS lines (new `WATERPARK_OPENINGS`), death text, gap hint, wall signs (Step 3). Deviation: the "buried in the balls" key hint is night-1 only (ball-pit), so no waterpark variant needed.
- [x] `coop_spawns` unchanged - kind derives from the same night number (BR12).

### Step 6 - Player: splash null-guard (W8)
- [x] Guard the `night.spray.splash(...)` call for waterpark nights (spray absent). Deviation: no change needed - `src/house/player.gd:558` already guards with `if night and night.spray`, which is null on waterpark nights.

### Step 7 - tools/night_jump: direct night test tool (test path)
- [x] Create `tools/night_jump.gd` + `tools/night_jump.tscn`: boot Night at command-line `night=N` (default 2), mirroring the autopilot `from=N` pattern.

### Step 8 - Tests: PBT-03 waterpark validity (BR13, BR14)
- [x] Create `tests/house/test_waterpark.gd`: even-night seeds -> kind waterpark, all open rooms reachable, exit reachable, key spots and plan keys reachable, hideout reachability, furniture clear of vents and gaps, only waterpark/hideout piece kinds.
- [x] Odd-night seeds -> kind ballpit, generation contract unchanged (regression guard).

### Step 9 - Verification: import, full suite, autopilot (W8, W9)
- [x] `godot --headless --path . --import` (new class_name files). Clean after one fix: explicit `bool` type on the slide accent flag (Variant inference error).
- [x] Full GUT suite green, including the unmodified existing tests (BR3): "All tests passed!" - house 3/3 + 12/12 + 7/7 + waterpark 8/8.
- [x] Autopilot smoke from night 2 (`from=2`) completes without errors: "night 2 escaped in 1:28, 3 keys, 0 falls, 0 climbs, 1 vents, 23 rooms built" - WON, exit 0.

### Step 10 - Code summary
- [x] Write `aidlc-docs/construction/waterpark/code/code-summary.md` (modified vs created files, deviations).

## Traceability
| Requirement | Steps |
|---|---|
| W1 two maps | 1, 3 |
| W2 map by night | 1, 5 |
| W3 industrial look | 2, 3 |
| W4 spiral slides | 2, 3 |
| W5 dim light | 3, 5 |
| W6 dark-water void | 3, 4, 5, 6 |
| W7 reuse systems | 1, 5 |
| W8 playable end to end | 5-9 |
| W9 co-op | 5 (BR12), 9 |
| PBT-03 | 8 |