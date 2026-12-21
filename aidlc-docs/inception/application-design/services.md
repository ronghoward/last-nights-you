# Services - CR12 The waterpark

## Service layer assessment
**No new services.** The game is a monolith with no server layer; `Night` is the existing orchestrator and keeps that role. CR12 adds a map-kind dimension inside the existing generation/render services, not a new service.

## Orchestration patterns (existing, extended)
- **Night (orchestrator)**: generates layout/plan/nav in `setup()`, builds world in `_ready()`, drives the night loop in `_physics_process`. CR12 change: the build list becomes kind-conditional - ball-pit nights build BallPit/BallSpray as today; waterpark nights skip them and rely on PitShaft + dark-water surfaces.
- **HouseLayout (generator service)**: pure data generation, deterministic from (seed, night). The kind derivation keeps determinism: same seed + night always yields the same map kind and layout.
- **HouseBuilder (render service)**: streaming stays map-agnostic (`show_around` works off `is_open`); only per-room appearance branches on kind.
- **NavGraph (navigation service)**: unchanged; consumes layout data only.
- **WorldSync / Session (co-op services)**: unchanged; guests regenerate the same world because `coop_spawns` derives the kind from the same night number.

## Data flow (unchanged shape)
`Run(seed, night)` -> `HouseLayout.generate` (kind derived) -> `NightPlan.create` -> `NavGraph.build` -> `HouseBuilder.build` -> Night scene graph. The kind field rides along inside `HouseLayout` and is read wherever ball-pit-specific assumptions used to be hardcoded.