# Game (CR6 unit 3) - Code Summary

The lobby-to-ending loop: where the game opens, how a saved week is told
apart from an old one, and the pure rules co-op lands on in unit 4.

| File | Purpose |
|---|---|
| `src/night/night_stats.gd` | What one night learned: keys, unseen time, deaths, catches, time, escaped; `insight()` = 4 if escaped + keys + min(5, floor(unseen_near/30)) |
| `src/night/coop_rules.gd` | Co-op rules, pure and node-free: caught-respawn 10.0 s, respawn point, night-lost check - unit 4's landing pad |
| `src/night/run_state.gd` | `complete_night(stats)` folds a night's stats into the run; Insight from `stats.insight()` |
| `src/night/save_codec.gd` | VERSION 5; `decode_run` tells a run, an old save (`&"old_version"`) and a damaged one (`&"damaged"`) apart; old saves are never converted |
| `src/shell/store.gd` | `load_run` keeps the last classification for the lobby; co-op port setting (default 24567, G1) |
| `src/night/night.gd` | `Mode` (SOLO/HOST/GUEST); NightStats filled while the night runs; `escaped(stats)` / `caught(who, stats)` signals; `unseen_near` from the Tall One's sight flag |
| `src/monster/tall_one.gd` | Read-only "sees me" flag the night reads for `unseen_near` |
| `src/shell/lobby.gd` | The cube room (L1-L8): title, record, message board, Settings and Quit stands, confetti, colliders, the player body |
| `src/shell/pad.gd` | Solo pad: 3 s countdown with tick, step-off cancels, confetti burst; Co-op pad placeholder (P5) |
| `src/shell/main.gd` | Boot goes to the lobby (no title screen); the pad starts the saved week or a new one; old-version label consumed at week start |
| `src/shell/screens.gd` | Title removed; settings gain the co-op port; pause quit labels parameterised for lobby vs night |
| `tests/night/test_night_rules.gd` | Stats sources and cap, `complete_night` fold, decode classification, co-op rules |
| `tests/shell/test_lobby.gd` | Lobby at boot, stands, pad state machine, old-version label, board messages, confetti |
| `tests/shell/test_input_flow.gd` | Lobby-to-night keyboard flow on the new boot path |
| `tests/shell/test_store.gd` | Save classification through the store |
| `tools/autopilot.gd` | Plays lobby to ending end-to-end (G2): stand to settings, then the week |

## Deviations

- Lobby messages live in `Main.lobby_messages()` plus the board in `lobby.gd`,
  not a separate `lobby_messages.gd` - the logic is small and lives with the lobby.
- The lobby room needed real colliders (`_build_colliders`): the room meshes are
  visual only, so without them the player falls through the floor.
- Stand triggers needed three fixes to fire at all: the area masks for the
  player's collision layer 2, the area inherits the podium's position instead of
  doubling it, and only a `Player` body counts - the room's own StaticBody3D
  colliders would otherwise trigger every stand at once.
- `_build_lobby` classifies the save before `add_child`, because `_ready` runs
  inside `add_child` and the stands and board read `old_version` and `messages`.
- The pause screen's quit button takes `quit_label`/`quit_note` parameters: the
  lobby's quit is "Quit" with no note, the night's stays "Save and quit".
- Parsed key events take a few frames to register: tests poll until the action
  is pressed before measuring, and the jump test holds the key until the leap
  starts (a press and release in one input flush cancel out).
- The autopilot drives the new flow: lobby stand to settings via a tapped E
  key, then `new_week`; its `escaped` handler takes `NightStats`.

## Tests

GUT suite: 75/75. Boot check clean. Autopilot seed=35 full week: WON.