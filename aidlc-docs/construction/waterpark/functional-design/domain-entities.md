# Domain Entities - unit: waterpark (CR12)

## MapKind (new, value)
- Values: `ballpit`, `waterpark`.
- Derived from night number (BR1). Immutable once the layout is generated.

## HouseLayout (extended)
- New field: `kind: MapKind`.
- Existing entities unchanged: Room (Vector3i x/z/floor), doors, themes, gaps, links, vents, hideouts, exit_room.
- `furniture[room]` entries now carry waterpark piece kinds on even nights.

## Piece (extended kinds)
- New kinds: `tube` (giant spiral tube slide segment), `scaffold` (metal scaffolding tower), `rusty_stairs` (rusted stair platform), `debris` (abandoned clutter).
- Each piece keeps: position, kind, accent colour (slide colours), standable/crouch-through flags per existing contract.

## LookTable (new concept, two instances)
- `LOOKS` (ball-pit, unchanged) and `WATERPARK_LOOKS` (new): keyed by the same nine theme names.
- Entry fields: wall, wp pattern, tint, other, lamp, balls (ball-pit: ball colours; waterpark: dark-water colours fed to the ball-sea shader).

## NightRun (unchanged)
- seed_value, night, mode - the kind rides inside the generated layout, not the run.

## Relationships
- NightRun -> HouseLayout (generate) -> kind field read by HouseBuilder, Night, PitShaft.
- HouseLayout.furniture -> FurnitureModels (mesh per kind) -> HouseBuilder._collide_piece (collision per kind).
- LookTable -> ball-sea shader (palette texture) -> horizon + hole surfaces.
- NavGraph consumes HouseLayout only; kind never enters navigation.