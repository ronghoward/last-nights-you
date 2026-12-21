# Business Rules - unit: waterpark (CR12)

## Map selection
- **BR1**: `map_kind(night) = &"waterpark"` when `night % 2 == 0`, else `&"ballpit"`. Night >= 1. Applies in week mode and endless mode alike.
- **BR2**: The kind is derived once, inside `HouseLayout.generate`, from the night number every caller already passes. No caller may override or re-derive it.

## Ball-pit preservation
- **BR3**: All odd-night behaviour is unchanged: generation, furniture kinds, LOOKS palette, ball sea, BallPit spheres, BallSpray physics, hints, signs. The existing GUT suite must pass without modification.

## Waterpark furnishing
- **BR4**: Waterpark rooms are furnished with `tube` (spiral slide), `scaffold`, `rusty_stairs`, `debris` pieces only - no soft-play pieces.
- **BR5**: Piece counts scale with room openness (same spirit as ball-pit furnishing): 0-1 `tube` per room (rooms with a link or large area favour 1), 1-2 `scaffold`/`rusty_stairs`, 1-3 `debris`.
- **BR6**: No furniture piece may block a doorway, a vent mouth or a hole lip. Passage-blocking pieces keep the ball-pit stand/crouch contract.
- **BR7**: Slide accent colour (blue / yellow / orange) is assigned per room from the existing theme rotation so all three appear across the map.

## Waterpark void
- **BR8**: Waterpark nights create no BallPit and no BallSpray. Every call site that touches them is kind-guarded or null-guarded (including the player splash).
- **BR9**: The dark-water look reuses the existing ball-sea shader with dark-water palettes from `WATERPARK_LOOKS`; the horizon and hole surfaces render dark water.
- **BR10**: Fall mechanics unchanged: below KILL_DEPTH, `died(&"pit")` fires and Night respawns (solo: start point; co-op: last safe spot). PitShaft bottom darkens; wind loops remain under deadly gaps.

## Keys, door and win/lose
- **BR11**: Keys bury via `key_spots(room)` unchanged; only hint wording varies by kind. The waking door, win and lose conditions are identical for both kinds.

## Co-op
- **BR12**: `coop_spawns(seed, night)` derives the kind from the same night number as `setup()`, so host and guest always agree. No protocol change.

## Testing (PBT-03)
- **BR13**: For a range of even-night seeds: layout.kind is waterpark; every open room is reachable in the nav graph; the exit room is reachable; key spots are non-empty and reachable; at least one hideout exists; links/vents/gaps are valid; no furniture blocks doors, vents or lips.
- **BR14**: For odd-night seeds: layout.kind is ballpit and layout matches the pre-CR12 generation contract (regression guard).