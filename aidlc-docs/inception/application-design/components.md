# Components - CR12 The waterpark

## HouseLayout (`src/house/house_layout.gd`) - MODIFIED
**Purpose**: Procedural room-grid data model for one night's map.
**Responsibilities (new/changed)**:
- Own the map kind: `kind` field, derived from the night number in `generate()`.
- Furnish waterpark rooms with waterpark piece kinds (spiral tube slides, scaffolding, rusted stairs, debris) instead of soft-play furniture.
- Keep links (LADDER/NET/RAMP), vents, gaps and hole rules unchanged for both kinds.
**Interfaces**: `generate(seed, night)` (sets `kind`), `map_kind(night)` static, `furniture[room]` now holds waterpark kinds on even nights.

## HouseBuilder (`src/house/house_builder.gd`) - MODIFIED
**Purpose**: Turns a HouseLayout into 3D meshes with streaming.
**Responsibilities (new/changed)**:
- Second look table `WATERPARK_LOOKS` (same nine theme keys, industrial palette, dark-water colours).
- `looks_for(layout)` accessor replacing direct `LOOKS` reads at all consumption sites.
- Waterpark room build: grimy walls, slide/scaffolding meshes via FurnitureModels, waterpark signs.
- Void look: dark-water horizon in `_build_beyond`, dark surface through floor holes; ball-sea horizon only for ball-pit.
**Interfaces**: `build(layout, size)`, `looks_for(layout) -> Dictionary`, `palette(from, level)` (kind-aware).

## FurnitureModels (`src/house/furniture_models.gd`) - MODIFIED
**Purpose**: Mesh construction for furniture pieces.
**Responsibilities (new)**:
- New kinds: `tube` (giant spiral tube slide segment, blue/yellow/orange), `scaffold` (metal scaffolding tower), `rusty_stairs` (rusted stair platform), `debris` (abandoned clutter).
- Existing kinds unchanged.
**Interfaces**: `add(batch, kind, tint, other)` gains new match arms.

## HouseBuilder._collide_piece - MODIFIED (part of HouseBuilder)
**Purpose**: Collision shapes for furniture.
**Responsibilities (new)**: match arms for `tube`/`scaffold`/`rusty_stairs`/`debris` (solid boxes; slides are climbable-looking but decorative - collision = box).

## PitShaft (`src/house/pit_shaft.gd`) - MODIFIED
**Purpose**: Shaft walls, pillars and bottom around/below the house.
**Responsibilities (new)**: darkened bottom and wind loops read `layout.kind`; industrial structure unchanged.

## BallPit / BallSpray (`src/house/ball_pit.gd`, `src/house/ball_spray.gd`) - CONDITIONAL
**Purpose**: Real ball spheres and kicked-up ball physics.
**Responsibility (new)**: created and driven only on ball-pit nights; skipped entirely on waterpark nights (guarded in Night).

## Night (`src/night/night.gd`) - MODIFIED
**Purpose**: Orchestrates one night: world generation, players, monster, keys, door, win/lose.
**Responsibilities (new/changed)**:
- Build ball-pit vs water variants according to `layout.kind` (skip BallPit/BallSpray on waterpark).
- Waterpark hint/opening/death text variants keyed by kind.
- `coop_spawns` unchanged in signature - kind derives from the same night number.
**Interfaces**: `setup(run, mode)` (unchanged signature), `_ready()` build order (kind-conditional), `_balls_at` via `looks_for`.

## NavGraph (`src/house/nav_graph.gd`) - UNCHANGED
**Purpose**: Per-floor AStar navigation from layout data.
**Note**: map-agnostic; slides are decorative so no new link kind is needed.

## Player (`src/house/player.gd`) - UNCHANGED (logic)
**Note**: fall/kill path is map-agnostic; only the splash call into `night.spray` needs a null-guard on waterpark nights (cosmetic).

## Tools (`tools/night_jump.tscn`) - NEW
**Purpose**: Boot Night directly at a command-line `night=N` so any night (e.g. the waterpark on night 2) can be tested without playing earlier nights.