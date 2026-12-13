# Code Generation Plan - Unit 3: game (CR6)

Single source of truth for building unit 3. Branch `cr6-floors-coop`; one commit at the end.
Never commit `claude-qwen4.sh` or `kill-ollama.sh`.

## Context
- **Design**: `../game/` (domain-entities, business-rules I/S/P/L/C/F/M/G, business-logic-model, frontend-components, story-traceability).
- **Stories**: S25, S35, S36, S39, S40, S41.
- **Depends on**: units 1-2 as built (world, monster, v2.1.0 + follow-up batch).
- **Used by**: unit 4 (co-op) - the mode hooks, CoopRules and NightStats are its landing pad.
- **Rules**: G1 (co-op port setting), G2 (autopilot keeps working), G3 (no network code).

## Steps

### Rules layer (pure, no scene)
- [x] 1. `src/night/night_stats.gd`: NightStats (keys, unseen_near, deaths, catches, time, escaped; `insight()` = 4 if escaped + keys + min(5, floor(unseen_near/30)))
- [x] 2. `src/night/coop_rules.gd`: CoopRules (CAUGHT_RESPAWN 10.0, `respawn_point`, `is_night_lost`) - pure, no nodes
- [x] 3. `src/night/run_state.gd`: `complete_night(night_stats: NightStats) -> int` replaces the old signature; folds stats into run.stats; Insight from `night_stats.insight()`
- [x] 4. `src/night/save_codec.gd`: VERSION 5; `decode_run` returns `{"run"}` / `{"error": &"old_version"}` / `{"error": &"damaged"}`; old = version int below 5, never converted
- [x] 5. `src/shell/store.gd`: `load_run` uses the new decode classification; exposes the last classification for the lobby (old-version flag, damaged ignored)

### Night wiring (solo only)
- [x] 6. `src/night/night.gd`: `enum Mode { SOLO, HOST, GUEST }`, `setup(run, mode)` (SOLO behaves as today); NightStats filled as the night runs; `escaped(stats)` signal; `unseen_near` accumulation using a read-only "TallOne sees me" flag (exposed from `src/monster/tall_one.gd` or `senses.gd`); caught sets `stats.catches` before the signal
- [x] 7. `src/shell/main.gd`: boot goes to the lobby (show_title removed); lobby owns the pads and stands; night starts from the solo pad (saved week continues per P3/P4, else new week); old-version label consumed when the week starts; `_on_escaped`/`_on_caught` use NightStats; Esc pause unchanged
- [x] 8. `src/shell/screens.gd`: `title` removed; `settings` gains the co-op port (default 24567); morning/ending/pause/message/confirm unchanged

### Lobby (new scene, code-built)
- [x] 9. `src/shell/lobby.gd`: cube room, corner lights, procedural decorations; confetti field that scatters when the player walks or jumps through it; title text, Settings and Quit stands (Interact or click), profile record, message board
- [x] 10. `src/shell/pad.gd`: Pad (occupied, triggered; Solo pad 3 s countdown with tick, step-off cancels, confetti burst); Co-op pad shows "Co-op is not open yet" (P5)
- [x] 11. Lobby messages: up to 3 lines from last session's meta notices and memory facts; board shows them; glitch on appear unless Reduce flashing (L7). *Deviation: built as `Main.lobby_messages()` plus the board in `lobby.gd`, not a separate `lobby_messages.gd` file - the logic is small and lives with the lobby.*

### Tests
- [x] 12. `tests/night/test_night_rules.gd` (extend): NightStats.insight sources and cap; complete_night folds stats; old-version and damaged decode; CoopRules respawn and loss
- [x] 13. `tests/shell/test_lobby.gd` (new): lobby at boot, no title screen; stands exist; Esc pauses; pad countdown state machine; pad triggers night (saved week continues); old-version label; lobby messages honours Reduce flashing
- [x] 14. Update existing tests and the autopilot for the new `complete_night(stats)` and boot flow (G2): `tests/shell/test_input_flow.gd`, `tests/night/test_night_scene.gd`, `tools/autopilot.gd`

### Verify and commit
- [x] 15. GUT suite green; boot check (headless, lobby renders, no errors); autopilot seed=35 full week still WON
- [x] 16. Update `game/code/code-summary.md`, `aidlc-state.md`, `audit.md`; commit on the branch

## Story traceability
| Story | Steps |
|---|---|
| S25 fall and come back | 1, 3, 6, 14 (stats carry deaths; rules F1-F3 unchanged behaviour) |
| S35 Insight without selves | 1, 3, 6, 12 |
| S36 caught (solo) | 6, 7 (jumpscare, Lucidity, night ends as today) |
| S39 wake up in the lobby | 7, 8, 9, 11, 13 |
| S40 start solo from the pad | 9, 10, 13 |
| S41 old save | 4, 5, 7, 12, 13 |

## Deviations (recorded as they happen)
- Lobby messages built as `Main.lobby_messages()` plus the board in `lobby.gd`, not a separate `lobby_messages.gd` - the logic is small and lives with the lobby (step 11).
- Lobby room needed real colliders (`_build_colliders`): the room meshes are visual only, so without them the player falls through the floor (step 9).
- Stand triggers needed three fixes to fire at all: the area masks for the player's collision layer 2 (`collision_mask = 2`, matching `ladder.gd`), the area inherits the podium's position instead of doubling it, and only a `Player` body counts - the room's own StaticBody3D colliders would otherwise trigger every stand at once (step 9).
- `_build_lobby` classifies the save and gathers messages before `add_child`, because `_ready` runs inside `add_child` and the stands and board read `old_version` and `messages` (steps 7, 11).
- Pause screen quit button parameterised (`quit_label`/`quit_note`): lobby quit is "Quit" with no note, night stays "Save and quit" (step 8).
- Parsed key events take 3-6 frames to register: tests poll until the action is pressed before measuring; the jump test holds the key until the leap starts (a press+release in one input flush cancels out) (step 14).
- Autopilot drives the new flow: lobby stand to settings via a tapped E key, then `new_week`; `escaped` handler takes `NightStats` (step 14, G2).