# Code Summary - Unit 1: world (Change Request 6, with Amendment A1 vents)

## New files
| File | What it does |
|---|---|
| `src/night/days.gd` | Day names and colours (moved out of the removed echo code) |
| `src/house/nav_graph.gd` | Replaces `nav_grid.gd`: one grid per floor, joined by ladders, nets, ramps, vents (both ways) and drops (one way); cached legs |
| `src/house/battery.gd` | Flashlight charge: drain, recharge, low, lock-out |
| `src/house/flashlight.gd` | The torch: cone, fill, flicker when low, `beam()` for watchers |
| `src/house/ladder.gd` | Climbable ladders and nets through hatches |
| `src/house/pit_shaft.gd` | The void under floor 1: pillars, a far ball floor, wind at deadly gaps |

## Changed files (main points)
| File | Change |
|---|---|
| `src/house/house_layout.gd` | 3 floors of `Vector3i` rooms, 6 to 12 square; per-floor doors; exit on floor 3; links ring by ring; new pieces; gaps (deadly on floor 1, drops above); **vents**: ducts through doorless walls and corner shafts between floors, 2 ducts per floor and 1 shaft per floor pair in the core, more as the house grows; pieces, keys and gaps kept off vents and their mouths; gaps kept off hideout access points |
| `src/house/house_builder.gd` | Streaming rooms near players; floors with holes and striped lips; ramps, hatches, ladders; **vent ducts and shafts** of thin metal plates (seen from inside and out), seams, an open grate, collision |
| `src/house/player.gd` | Flashlight with battery; ladders; mantling; jumping; falling to death; noise signal; **crawling vents** (forward follows your view along the duct, crouch held creeps quietly, keeping still 1 s hides you, metal bangs as noise) |
| `src/night/night.gd` | No echoes; NavGraph; pit death and respawn; **vent prompt** ("Crawl in", crouch-walk in), vent hint, muffled sound in ducts |
| `src/shell/dream_map.gd` | Current floor only; links; **vent mouths** ("vent", "vent up", "vent down") |
| `src/shell/synth.gd` | Wind, rungs, **sheet-metal bangs and grate creaks** |
| `tools/autopilot.gd` | Routes over floors; climbs ladders; **crawls vents**; reports climbs and vents per night |
| others | `ball_pit`, `ball_spray`, `balls` shaders, `furniture_models`, `hud`, `screens`, `main`, `controls`, `backdrop`, `run_state`, `save_codec` (v4), `habits`, `hideout`, `lost_key`, `night_plan` as planned |

## Removed
`src/echo/`, `tests/echo/`, `src/house/nav_grid.gd`.

## Tests
`tests/house/test_house_layout.gd` (property tests: determinism, floors connected, doors never close, themes, gaps, reachability of rooms, keys, hideouts and exit, vent invariants I8, vents growing), `tests/house/test_battery.gd` (new), `tests/night/test_night_rules.gd`, `tests/night/test_night_scene.gd` (keys and escape, hiding, pit death and respawn, vent crawl end to end, vent hiding, battery drain), `tests/shell/*`, `tests/support/gen.gd`. Result: 40/40 tests, 137 asserts passing.
