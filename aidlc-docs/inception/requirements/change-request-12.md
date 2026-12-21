# Change Request 12 - The waterpark

**Request (2026-12-21)**: "i want to make it so, that each time its a new map, so first door ballpit, second abandond waterpark, third a haunted mansion etc..." — then revised: "actually i only want one map, i want the waterpark to look something like this" (reference image: an abandoned indoor waterpark with giant spiral tube slides) — then clarified: **keep ball-pit, add waterpark**.

**Answer (asked in chat, 2026-12-21)**: process **auto-approve**; scope **keep ball-pit, add waterpark** (one new map, the haunted mansion dropped); CR11 committed for safekeeping on its own branch before starting this on a clean branch.

## Intent analysis
| | |
|---|---|
| Request type | New feature: a second map (the abandoned waterpark) alongside the ball-pit |
| Scope | `src/house/` (layout + builder: map kinds, waterpark look, props, void), `src/night/` (pick the map per night), tests |
| Complexity | High — a new map with a new visual language and procedural spiral slides |
| Depth | Standard |

## What we are adding
The ball-pit house stays exactly as it is. A second map is added — an **abandoned indoor waterpark** — built to match the reference image: giant spiral tube slides (blue, yellow, orange) winding through a dark industrial interior with metal scaffolding, rusty stair platforms, cobwebs and grime, dim moody lighting where the player's flashlight beam is the main light. The waterpark plays like the ball-pit: find the keys, unlock the waking door, escape. The Tall One hunts you there too.

## Functional requirements
| ID | Requirement |
|---|---|
| W1 | The game has two maps: the ball-pit (unchanged) and the waterpark (new). The ball-pit nights keep working exactly as they do now |
| W2 | The map is chosen by night: odd nights are the ball-pit, even nights are the waterpark (night 1 ball-pit, night 2 waterpark, night 3 ball-pit, ...). The house still grows each night |
| W3 | The waterpark reads as an abandoned indoor waterpark: a dark industrial interior, metal scaffolding, rusty stair platforms, cobwebs and grime |
| W4 | Giant spiral tube slides (blue, yellow, orange) wind through the waterpark as its centrepiece |
| W5 | The waterpark is dim and moody; the flashlight is the main light, as in the ball-pit |
| W6 | The waterpark has its own void — dark water and darkness below — instead of the ball pit |
| W7 | The waterpark reuses the existing systems: the room grid, navigation, the monster, co-op, the keys and the waking door, and win/lose |
| W8 | The waterpark is playable end to end: find the keys, unlock the waking door, escape — the same loop as the ball-pit |
| W9 | Co-op works in the waterpark: the host owns the world, the guest renders the map and the monster |

## Extensions
Security / Resiliency: off. PBT partial: a generated waterpark stays valid and navigable and its keys stay reachable (PBT-03 invariant).

## Stages (auto-approved)
Requirements (this) -> Workflow Planning -> Code Generation -> Build and Test. User Stories, Application Design, Units Generation and the per-unit design stages are assessed by the plan.