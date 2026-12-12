# Code Summary - Unit 2: monster (Change Request 6, with Amendment A1 vents)

## New files (`src/monster/`)
| File | What it does |
|---|---|
| `tall_body.gd`, `skin.gdshader` | The generated body: skeleton, two-bone reach for arms and legs, head halves opening sideways with needle teeth, throat, drool, claws; stances stand, listen, stalk, run, scare, crawl |
| `senses.gd` | Hearing (H1-H5, floors, hiding, listening, vent leads) and sight (V1-V5: cone, range, crouch and run factors, beams, beam on face) as pure functions |
| `monster_brain.gd` | The state machine (ROAM, LISTEN, INVESTIGATE, SEARCH, STALK, CHASE, CUT_OFF, AMBUSH, FROZEN), alert, speeds, Gentle Sleep factors |
| `tall_one.gd` | In the world: arrival after 20 s (35 s Gentle), senses with line-of-sight rays, NavGraph routes with ladders, ramps, drops and vents (crawls at your speed, folded small), never stuck, hideout checks, catching with a 3 s grace after waking |
| `route_log.gd`, `habit_memory.gd` | What you did tonight, and what it remembers of the week (room heat with decay, hideouts, links and vents, jumps, keys, escapes, falls, flashlight use, lines said); saved with the run, damaged memory forgotten |
| `line_book.gd`, `voice.gd` | 60 lines in ten categories, facts only (themes, floors, counts), no repeats until most of a category is used, Gentle Sleep drops the cruel ones; system text-to-speech, deep and slow, with a growl and a subtitle |
| `meta_watcher.gd` | Pauses, looking away, play time, settings: at most two such lines a night, with a screen tear (none with Reduce flashing) |
| `jumpscare.gd` | Face lunge from arm's length, slit opening, screech, shake and flash; Gentle Sleep and Reduce flashing variants |

## Changed files
| File | Change |
|---|---|
| `src/night/night.gd` | Creates the Tall One, forwards noise, passes targets each tick, notes hiding, climbing, vents, keys and falls, speaks lines, plays the jumpscare and loses the night; memory learned on escape and loss |
| `src/night/run_state.gd`, `src/night/save_codec.gd` | `RunState.memory` saved in version 4 data |
| `src/shell/hud.gd` | Subtitles and the glitch tear |
| `src/shell/main.gd` | One MetaWatcher for the session |
| `tools/closeup.gd` | Viewer, plus stills of vents, the monster in a night and the jumpscare |
| `tools/autopilot.gd` | `from=N` to start at a night; no re-planning on ramps or their landings; richer trace |

## Not done yet (carried to later)
- Climb, drop, duck and hideout-check poses (it uses its walk pose there), plain-graphics detail levels for the body, and its own claw and breathing sounds (it uses existing sounds).
- "Checked before" finger marks on hideouts (HD4) and lobby messages (MW4, unit 3).

## Tests
`tests/monster/test_senses_brain.gd` (brain property test, chase, investigate, freeze, give up, Gentle speed, hearing, sight), `tests/monster/test_memory_lines.gd` (memory save round trip, damaged memory, decay, lines not repeated, slots, Gentle lines). Whole suite: 54 tests, 722 asserts passing.
