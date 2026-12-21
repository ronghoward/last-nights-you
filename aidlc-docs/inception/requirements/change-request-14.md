# Change Request 14 - The waterpark hall, with slides you ride

**Request (2026-12-21)**: "the water park map needs to be a brand new map with real slides that you can slide into"

**Answers (asked in chat, 2026-12-21)**: map shape **one big open hall** (same layout every waterpark night, keys moved around); slides **some slides are risky**, **real ride feel**, and "**the monster needs to ride with you**"; process **auto-approve**; branch: **merge the Hollow (CR13) first**, then build on a new branch (`cr14-waterpark-hall`).

## Intent analysis
| | |
|---|---|
| Request type | New feature: replaces the CR12 waterpark (a reskinned room grid with decorative slides) with a new map and a new way to move |
| Scope | `src/house/` (layout, builder, new slide tube, player riding), `src/monster/` (riding, following, catching in a slide), `src/net/` + `src/night/` (co-op and prompts), `src/shell/synth.gd` (sounds), tools, tests |
| Complexity | Complex |
| Depth | Standard |

## The map
One huge indoor waterpark hall, 48 x 48 m and 12.6 m to the roof, on the game's 8 m grid so routes, keys, hideouts, co-op and the dream map keep working.
- **Ground (Fl.1)**: the whole floor, open from wall to wall, steel columns every 8 m. Splash pools where the slides end, a flooded collapse (deadly) under the broken slide, lockers to hide in, debris and scaffolding.
- **Balcony (Fl.2)**: a walkway all round the hall, railed on the inside, looking down into the open middle.
- **Gallery (Fl.3)**: a U-shaped high walkway (north side and both ends) with the waking door on the north wall.
- **The atrium**: the middle 4 x 4 cells are open from the floor to the roof. Upper rooms there have no floor.
- **Stairs, ladders and a net** join the levels along the outer walls.
- Dim and moody: a few roof floods, most dead; the torch is the main light.

## The slides
Five spiral tube slides stand in the atrium, each from a balcony or gallery mouth down to the ground.
| Slide | From | Kind |
|---|---|---|
| Blue | Gallery, west | Works: into a splash pool |
| Yellow | Gallery, east | Works: into a splash pool |
| Orange | Balcony, west | Works (shorter) |
| Red | Gallery, south-east | **Broken**: the lower tube is gone; you drop into the flooded collapse |
| Green | Balcony, south | **Jammed**: debris halfway; you stop, then kick through (loud) or climb back up |

## Functional requirements
| ID | Requirement |
|---|---|
| H1 | Even nights are the new hall (`HouseLayout.map_kind`), the same layout every waterpark night; keys and the start move from night to night. Odd nights stay the ball-pit, unchanged |
| H2 | The hall has no inner walls; balconies are railed where they overlook the atrium, with an opening at each slide mouth |
| H3 | Every key, the start, the hideouts and the waking door are reachable on foot (stairs, ladders, net) without riding a slide |
| S1 | At a slide mouth the HUD offers "Slide". Using it puts you in the tube, feet first |
| S2 | The ride is real: you speed up with the drop, the view banks into the turns, the tube rushes past, water hisses; you can look around a little; at the bottom you shoot out and splash into the pool, on your feet, with some speed |
| S3 | The broken slide (marked out of order, its jagged end visible from below) throws you out where it ends: you fall into the flooded collapse (a fall, as in the pit) |
| S4 | The jammed slide stops you at the clog. Hold forward to kick through (each kick is loud), or back to climb out at the top |
| S5 | Riding is loud enough to be heard near the tube; the splash is loud |
| M1 | If the Hollow saw you get into a slide (as with vents, CR10 G10), it gets in after you and rides down behind you; it comes out of the bottom after you |
| M2 | It can catch you in the tube if it reaches you (for example while you are stuck at the clog); it never catches you through the tube wall |
| M3 | It also uses the working slides as quick ways down when chasing; it never rides the broken one |
| M4 | It rides head first on all fours, folded into the tube |
| C1 | Co-op: the guest can ride slides; the host accepts the guest's speed and position in a tube; each sees the other (and the monster) ride |
| C2 | Host and guest build the same hall and slides from the seed and night |

## Non-functional
- Godot 4.7.2 / GDScript / GUT. Existing tests pass; CR12's waterpark tests are rewritten for the hall (same invariants: connected, keys and exit reachable).
- The hall is built at once (it is one open space you can see across); frame time stays near the ball-pit's.
- Plain graphics: simpler tube meshes and fewer lights.

## Extensions
Security / Resiliency: off. PBT partial: generated slide paths are smooth (no kinks), always descend, stay inside the hall and clear of floors (PBT-03 invariants); keys reachable without slides.

## Stages (auto-approved)
Requirements (this) -> Workflow Planning -> Application Design (short: new SlideTube, hall layout, riding) -> Code Generation (one unit, ordered steps) -> Build and Test. User Stories and Units skipped (one player-facing feature, one unit); NFR/Infra skipped.
