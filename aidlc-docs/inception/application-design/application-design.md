# Application Design (consolidated) - CR12 The waterpark

## Goal
Keep the ball-pit house and add ONE new map - an abandoned waterpark matching the reference image (giant spiral tube slides in blue/yellow/orange winding through a dark industrial interior with metal scaffolding, rusty stair platforms, cobwebs, grime and dim flashlight lighting). The map is chosen by night: odd = ball-pit, even = waterpark (W2). The waterpark reuses the room grid, navigation, monster, co-op, keys and the waking door (W7), gets its own dark-water void (W6), and must be playable end to end (W8) with co-op (W9).

## Design in one paragraph
`HouseLayout.generate(seed, night)` derives a `kind` field (`ballpit` for odd nights, `waterpark` for even) - the single source of truth, so host and co-op guests agree automatically because they regenerate from the same (seed, night). `HouseBuilder` gains a second look table (`WATERPARK_LOOKS`, same nine theme keys, grimy industrial palette, dark-water colours) behind one accessor `looks_for(layout)` that replaces all three direct `LOOKS` reads. Waterpark rooms are furnished with new furniture kinds - `tube` (giant spiral slide segments), `scaffold`, `rusty_stairs`, `debris` - built in `FurnitureModels` with collision arms in `_collide_piece`. The void becomes dark water: the existing ball-sea shader is reused with dark-water palettes, `BallPit`/`BallSpray` are skipped on waterpark nights, `PitShaft` keeps its industrial structure with a darkened bottom, and the fall/kill logic in `Player`/`Night` stays unchanged (cosmetic strings only). Slides are decorative; navigation keeps reusing LADDER/NET/RAMP, so `NavGraph` is untouched. A new `tools/night_jump` scene boots Night at a command-line `night=N` so the waterpark can be tested directly.

## Components
See `components.md` (definitions and responsibilities) and `component-methods.md` (interface contracts). Components changed: HouseLayout, HouseBuilder, FurnitureModels, PitShaft, Night (+ conditional BallPit/BallSpray, Player null-guard). Unchanged: NavGraph, monster, net, shell, WorldSync/Session.

## Services
See `services.md`. No new services; Night remains the orchestrator with a kind-conditional build list; generation stays deterministic from (seed, night).

## Dependencies
See `component-dependency.md`. Update sequence: HouseLayout -> FurnitureModels/HouseBuilder -> PitShaft -> Night -> night_jump tool -> tests. Rollback is trivial (single branch, ball-pit preserved behind the kind flag).

## Risks and mitigations
| Risk | Mitigation |
|---|---|
| Ball-pit regressions | Kind flag defaults to ball-pit; existing GUT suite must stay green unchanged |
| Unwinnable waterpark night | PBT-03 property tests: validity, navigability, keys reachable across even-night seeds |
| Slide geometry frame cost | Slides batched and streamed like existing furniture; GPU work stays parked |
| Co-op map mismatch | `coop_spawns` derives kind from the same night number as `setup()` |
| Null spray on waterpark | Player splash call site null-guarded |

## Test path (answers "can i test the new map")
- New Week -> night 2 is the waterpark.
- `tools/night_jump.tscn` with `night=2` boots the waterpark directly.
- Autopilot: `godot --headless --path . res://tools/autopilot.tscn -- seed=35 nights=7 from=2`.
- GUT suite + new PBT waterpark tests.