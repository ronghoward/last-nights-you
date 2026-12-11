# House - Code Summary

| File | Purpose |
|---|---|
| `src/house/house_layout.gd` | Seeded rooms, doorways, themes, furniture, clock spots |
| `src/house/nav_grid.gd` | Walkable grid and paths |
| `src/house/mesh_batch.gd`, `surface.gdshader` | One mesh per room, one material for everything |
| `src/house/furniture_models.gd` | Furniture shapes |
| `src/house/house_builder.gd` | Room geometry, collision, lamps |
| `src/house/player.gd` | The dreamer |
| `src/shell/controls.gd` | Input actions and prompt names |
| `tests/support/` | Property-test harness and generators |
| `tests/house/test_house_layout.gd` | Layout and reachability tests |

**PBT (partial)**: PBT-03, 07, 08 and 09 compliant. PBT-02 is N/A because this unit has no serialisation.
