# Code Summary - Unit 2: monster (Change Request 6, with Amendment A1 vents)

## New files (`src/monster/`)
| File | What it does |
|---|---|
| `tall_body.gd`, `skin.gdshader` | The generated body: skeleton, two-bone reach for arms and legs, head halves opening sideways with needle teeth, throat, drool, claws; stances stand, listen, stalk, run, scare, crawl, climb, drop, duck, check; plain-graphics detail level (`detailed` off: ~8k vs ~40k triangles, relief left to the shader) |
| `senses.gd` | Hearing (H1-H5, floors, hiding, listening, vent leads) and sight (V1-V5: cone, range, crouch and run factors, beams, beam on face) as pure functions |
| `monster_brain.gd` | The state machine (ROAM, LISTEN, INVESTIGATE, SEARCH, STALK, CHASE, CUT_OFF, AMBUSH, FROZEN), alert, speeds, Gentle Sleep factors |
| `tall_one.gd` | In the world: arrival after 20 s (35 s Gentle), senses with line-of-sight rays, NavGraph routes with ladders, ramps, drops and vents (crawls at your speed, folded small), never stuck, hideout checks with the `hideout_checking` signal (HD2/HD4), cut-off 6-12 m ahead by a route that misses the target (CU), ambush at the nearest remembered link end (AM), own sounds (claw scrape, breath loop, joint cracks, landing), catching with a 3 s grace after waking |
| `route_log.gd`, `habit_memory.gd` | What you did tonight, and what it remembers of the week (room heat with decay, hideouts, links and vents, jumps, keys, escapes, falls, flashlight use, lines said, hideout ids it has checked - HD4); saved with the run, damaged memory forgotten |
| `line_book.gd`, `voice.gd` | 60 lines in ten categories, facts only (themes, floors, counts), no repeats until most of a category is used, Gentle Sleep drops the cruel ones; system text-to-speech, deep and slow, with a growl and a subtitle |
| `meta_watcher.gd` | Pauses, looking away, play time, settings: at most two such lines a night, with a screen tear (none with Reduce flashing) |
| `jumpscare.gd` | Face lunge from arm's length, slit opening, screech, shake and flash; Gentle Sleep and Reduce flashing variants |

## Changed files
| File | Change |
|---|---|
| `src/night/night.gd` | Creates the Tall One, forwards noise, passes targets each tick, notes hiding, climbing, vents, keys and falls, speaks lines, plays the jumpscare and loses the night; memory learned on escape and loss; hideouts show checked-before fingers on load and when a check lands (HD4), with the "Hide (it checked here before)" prompt |
| `src/night/run_state.gd`, `src/night/save_codec.gd` | `RunState.memory` saved in version 4 data |
| `src/shell/synth.gd` | Monster's own sounds: `claw_scrape` (hooked nails on hard floor), `monster_breath` (deep wet rasp, distinct from the player's), `joint_crack` (dry snap) |
| `src/shell/hud.gd` | Subtitles and the glitch tear |
| `src/shell/main.gd` | One MetaWatcher for the session |
| `src/house/house_builder.gd` | The netting wall's padded rail stops where a duct passes through it (`_rail_cuts`), so it no longer pokes into the duct |
| `tools/closeup.gd` | Viewer, plus stills of vents, the monster in a night and the jumpscare; keys 6-9 for the climb, drop, duck and check poses |
| `tools/autopilot.gd` | `from=N` to start at a night; no re-planning on ramps or their landings; richer trace |

## Not done yet (carried to later)
- Lobby messages (MW4, unit 3).
- The monster's pose for a jumpscare in the closeup viewer is the `scare` stance; no separate lobby poses.

## Tests
`tests/monster/test_senses_brain.gd` (brain property test, chase, investigate, freeze, give up, Gentle speed, hearing, sight), `tests/monster/test_memory_lines.gd` (memory save round trip, damaged memory, checked-hideout marks surviving the save, decay, lines not repeated, slots, Gentle lines), `tests/monster/test_tall_one.gd` (hideout check and its HD4 mark, one check per night, checked hideouts show fingers across nights, cut-off route misses the target, pose per activity, ambush at a remembered link end). Whole suite: 62 tests, 893 asserts passing.