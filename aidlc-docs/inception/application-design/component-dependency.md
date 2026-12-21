# Component Dependencies - CR12 The waterpark

## Dependency matrix

| Component | Depends on | Change type | Priority |
|---|---|---|---|
| HouseLayout | (none - pure data) | Minor: kind field, waterpark furnish | Critical (first) |
| HouseBuilder | HouseLayout, FurnitureModels, shaders | Major: look table, slide meshes, void look | Critical |
| FurnitureModels | (mesh builders) | Minor: four new kinds | Critical |
| PitShaft | HouseLayout | Minor: kind-aware bottom | Important |
| BallPit / BallSpray | HouseBuilder.palette | Conditional: ball-pit nights only | Important |
| Night | HouseLayout, NightPlan, NavGraph, HouseBuilder, PitShaft, BallPit, BallSpray, Player, WakingDoor, LostKeys, Hideouts, TallOne | Major: kind-conditional build, text variants | Critical |
| NavGraph | HouseLayout | None (map-agnostic) | - |
| Player | Night (spray null-guard only) | Patch: null-guard | Optional |
| WorldSync / Session | Night (coop_spawns) | None | - |
| tools/night_jump | Night, Run | New tool | Important (test path) |

## Communication patterns
- **Data, not signals**: the kind flows as a field on `HouseLayout`; every consumer reads `layout.kind` directly (no event bus needed - the existing pattern).
- **Deterministic regeneration**: host and guest each call `HouseLayout.generate(seed, night)`; identical (seed, night) yields identical kind and layout, so co-op stays in sync without protocol changes.
- **Conditional construction**: Night decides which world objects exist based on kind; absent objects (BallPit/BallSpray on waterpark) must be null-guarded at their call sites (`_physics_process`, player splash).

## Update sequence
1. HouseLayout (kind + furnish) - everything else reads it
2. FurnitureModels + HouseBuilder (looks, slides, scaffolding, void)
3. PitShaft (dark bottom)
4. Night (conditional build, text, co-op parity)
5. tools/night_jump (test path)
6. Tests (PBT-03 waterpark validity) + full suite

## Rollback
Single branch `cr12-waterpark`; the ball-pit path is preserved behind the kind flag, so reverting the branch restores today's game exactly.