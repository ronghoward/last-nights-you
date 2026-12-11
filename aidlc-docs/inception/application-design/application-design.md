# Application Design (consolidated)

**Style**: a single Godot application in two layers. Rules are plain classes driven by data and seeds. The world and UI are nodes built in code that read those rules.

**Key decisions**
| Decision | Why |
|---|---|
| Sampled recordings, not input replay | No drift, can run backwards, small |
| Layout only grows during a run | Old routes always stay walkable |
| One navigation grid for chasing and for tests | What is proven reachable is what the game uses |
| Saves hold the seed and recordings, not the world | Small saves, deterministic rebuild |

Details: [components](components.md), [methods](component-methods.md), [services](services.md), [dependencies](component-dependency.md).
