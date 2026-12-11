# Vertical Levels (multi-floor house) — design plan

Status: approved by user intent ("levels by heights of the map to explore"). Design-only agent report, condensed for implementation. Do not delete.

## Core decisions
- Room identity migrates `Vector2i` → `Vector3i(x, level, z)` (y = level). Compiler-checked mechanical migration.
- **Ramps only, no stairs/ladders** (Godot 4 CharacterBody3D has no step climbing; ramps < 45° floor_max_angle need zero player changes; padded ramps fit the dream aesthetic).
- `NavGrid` becomes per-floor `AStarGrid2D` + portal Dijkstra for vertical edges (AStarGrid2D has no edge API).
- Connectors: ramp connects room `(x, l, z)` to `(x, l+1, z)` — same cell, stacked. One dict entry per ramp keyed by lower room; value records wall.
- `HouseLayout.FLOOR := 4.8` (4.2 room + 0.2 ceiling slab + gap + 0.2 floor slab). `room_origin` gains `y = level * FLOOR`.
- Doors: pack two `Vector3i` rooms into one int edge key (`edge(a,b)` static func, 5 bits per coord component).
- `floors_for_night(night)`: `1 if night <= 2 else (2 if night <= 5 else 3)`.
- Connectors per transition: `mini(1 + level, 2)`.
- Exit: level 0 for nights 1–2; level 1+ from night 3 when floors >= 2.
- Key placement: from first multi-floor night, at least one key on a floor != start floor.
- `SaveCodec.VERSION = 3` (old saves refused — VERSION-2 precedent). EchoTrack gains `heights: PackedFloat32Array`; `sample()` returns y; `Echo._walk_to` drops `gap.y = 0.0`.
- Perception: level-equality check for `is_shadowing`; optionally scale heard distance across floors.
- Furniture rule: connector rooms skip CENTRE pieces and corners touching the ramp walls; `key_spots` skips connector corners.

## Ordered implementation stages (each compilable + testable)
1. **Vector3i refactor, floors = 1** — house_layout.gd (room ids, FLOOR, room_origin y, room_at, edge() int keys, hideout_id, generate(seed, floors := 1), open_level); mechanical callers: house_builder, nav_grid, night_plan, night, hideout, lost_key, echo (_find_hole), ball_pit (_palette → level 0), dream_map, tools/autopilot, all tests. No behaviour change.
2. **NavGrid structure** — `_grids` per level, Vector3i cells, path/is_free/is_reachable/_free_near rewritten; single level behaves identically.
3. **Tracks carry height** — echo_track.gd heights array, _halve resizes, sample() returns y; save_codec VERSION 3 encode/decode heights; echo.gd drops gap.y = 0.0.
4. **Multi-floor generation + nav** — _join_rooms per level, connector placement, exit level rule; nav portal Dijkstra + ramp-interpolated y. Headless reachability tests at floors 2–3.
5. **Builder renders it** — `_slab` with holes (boxes around Rect2 hole), `_build_ramp` (rotated batch box + ConvexPolygonShape3D + cushion rails), roof height, show_around floor filter, ball_pit ball surface y follows centre.
6. **Difficulty + polish** — floors_for_night, key-floor rule, night.gd passes floors, dream_map per-level filtering, perception floor checks, autopilot 3D waypoint advance on ramps; full GUT + autopilot nights 1–7.

## Key risks
- Furniture/columns piercing slabs at connector cells (exclusion rule above).
- Track replay needs Stage 3 heights before multi-floor echoes work.
- Noise/shadow leaks across floors (mitigations above).
- Upper-floor outer walls are nets with fog behind (acceptable dream-logic).

## Signature changes
| Function | New shape |
|---|---|
| `generate(seed_in, floor_count := 1)` | default 1 keeps existing calls valid |
| `room_origin(room)` | `Vector3(x*ROOM, y*FLOOR, z*ROOM)` |
| `room_at(pos) -> Vector3i` | adds `floori(pos.y / FLOOR)` |
| `open_rooms(size)` / `open_level(level, size)` | all levels / one floor |
| `edge(a: Vector3i, b: Vector3i) -> int` | replaces `_edge` |
| `connector(room)` / `has_connector(room)` | new |
| `floors_for_night(night) -> int` | new |

Test files to touch: tests/house/test_house_layout.gd, tests/night/test_night_rules.gd, tests/night/test_night_scene.gd, tests/echo/test_echo_track.gd, tests/support/gen.gd, tools/autopilot.gd.