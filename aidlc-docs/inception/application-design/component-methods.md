# Component Methods - CR12 The waterpark

Detailed business rules are defined in Functional Design (CONSTRUCTION phase). Signatures below are the interface contract.

## HouseLayout
- `static func map_kind(night: int) -> StringName` - returns `&"ballpit"` for odd nights, `&"waterpark"` for even nights. Single source of truth for the night-to-map rule (W2).
- `static func generate(seed_in: int, night := 1) -> HouseLayout` - the previously unused `night` parameter now drives `kind`; waterpark nights furnish with waterpark piece kinds. Existing callers unaffected (ball-pit behaviour identical for odd nights).
- Field `kind: StringName` - set in `generate()`.
- `_furnish(room)` - branches on `kind`: ball-pit furnishing unchanged; waterpark places `tube`/`scaffold`/`rusty_stairs`/`debris` pieces following the same room-size/standable rules.

## HouseBuilder
- `static func looks_for(layout: HouseLayout) -> Dictionary` - returns `LOOKS[theme]` for ball-pit, `WATERPARK_LOOKS[theme]` for waterpark. Replaces direct `LOOKS` reads at: room build (line ~228), Night hideouts (line ~163), Night `_balls_at` (line ~1208).
- `const WATERPARK_LOOKS: Dictionary` - nine theme keys; grimy industrial wall/tint/other/lamp colours; `balls` entries hold dark-water colours (fed to the existing ball-sea shader to render dark water).
- `const WATERPARK_SIGNS: Array[String]` - abandoned-waterpark wall signs.
- `_build_beyond()` - branches on kind: ball-sea horizon for ball-pit; dark-water/blackness horizon for waterpark.
- `_balls_surface(node, room, holes)` - waterpark variant renders the dark-water surface through floor holes (same shader, dark palette).
- `_collide_piece(...)` - new match arms for `tube`, `scaffold`, `rusty_stairs`, `debris`.

## FurnitureModels
- `static func add(batch, kind: StringName, tint: Color, other: Color)` - new kinds:
  - `tube` - giant spiral tube slide segment (blue/yellow/orange per room theme accent).
  - `scaffold` - metal scaffolding tower with platforms.
  - `rusty_stairs` - rusted stair platform.
  - `debris` - abandoned clutter (broken tiles, pipes, grime piles).

## PitShaft
- `build(layout, size)` - reads `layout.kind`: darkened bottom plane and waterpark-appropriate ambience on waterpark nights; shaft walls/pillars unchanged.

## BallPit / BallSpray
- No signature changes. Night decides whether to create them (ball-pit nights only).

## Night
- `setup(new_run, new_mode)` - unchanged signature; `HouseLayout.generate(run.seed_value, run.night)` now yields the kind.
- `_ready()` - kind-conditional build: skip `BallPit`/`BallSpray` creation and `_physics_process` ball calls on waterpark nights; hideout setup uses `HouseBuilder.looks_for(layout)`.
- `_balls_at(at)` - via `looks_for(layout)` (waterpark returns dark-water colours; spray is skipped anyway).
- `_update_hints()` / `OPENINGS` - waterpark text variants keyed by `layout.kind`.
- `static func coop_spawns(seed_value, night_number)` - unchanged signature; kind derives from `night_number` exactly as in `setup()`.
- `_on_died(cause)` - cosmetic string only ("You fell" stays generic or gains a waterpark variant).

## Player
- No logic changes. `night.spray.splash(...)` call site gains a null-guard for waterpark nights (spray absent).

## Tools
- `tools/night_jump.tscn` + script - reads command-line `night=N` (default 2), builds a run and boots `Night` at that night; mirrors the autopilot `from=N` pattern.