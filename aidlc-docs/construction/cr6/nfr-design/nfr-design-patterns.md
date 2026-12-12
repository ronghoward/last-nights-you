# NFR Design Patterns - Change Request 6

| Pattern | Serves | Design |
|---|---|---|
| Data first, meshes later | P3, P4, P6 | The whole 3x12x12 layout is plain data built at night load; meshes, lights and collision exist only for streamed rooms |
| Time-sliced build queue | P2, S1-S4 | HouseBuilder keeps a priority queue by distance to the nearest player; builds at most 2 rooms and frees at most 2 per frame; a room under a player is built immediately |
| Merged static geometry | P1 | Each room's walls, floor, ceiling, lip and pieces go through MeshBatch by material (as today), so a room is a handful of draw calls |
| Light budget | P1 | One area light per built room (as today); shadows only on the nearest lamps; the pit void has no lights, only fog and a dim rim |
| Leg cache and re-plan throttle | P5 | NavGraph caches grid distances between link nodes per night; the monster re-plans at most every 0.25 s or when its goal moves over 1.5 m |
| Amortised senses | P5 | Sight raycasts at 10 Hz per target (interpolated alert between); hearing evaluated only for new noise events |
| Interpolation buffer | NW1 | Remote players and the monster are shown 100 ms behind, interpolated between snapshots, extrapolating at most 150 ms |
| Delta-light snapshots | NW2 | Player and monster states are small fixed arrays (quantised floats); events are sent only when they happen |
| Timeouts, no auto-reconnect | NW3, R5 | Clear outcomes on failure: the guest goes to the lobby, the host continues solo |
| Single validation gate | SE3, SE4 | Protocol.decode (size, schema, ranges), then NetSession (sender role, rate limit, invalid budget), then WorldSync |
| Allow before share | SE1 | The host sends WELCOME only after the player presses Allow |
| Atomic save, versioned codec | R1 | Temporary file and rename (as today); SaveCodec v3 tells old from damaged |
| Graceful fallbacks | R3, R4 | No TTS: subtitles and growl; UPnP on a background thread with a 5 s timeout |
| Dev-only lag simulator | MT4 | NetSession wraps sends with delay and loss only when `OS.has_feature("editor")` or the tool asks; never in exports |
