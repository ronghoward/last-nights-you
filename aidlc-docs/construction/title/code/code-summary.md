# CR7 code summary - title screen

| File | Change |
|---|---|
| `src/shell/title_screen.gd` | New. `TitleScreen`: `Backdrop` (3D pit room, drifting camera) + 2D menu. Signals `continue_pressed`, `new_week_pressed`, `coop_pressed`, `settings_pressed`, `quit_pressed`, `leave_coop_pressed`, `coop_start`. Co-op room: `enter_coop`/`exit_coop`, `toggle_ready` (guest sends PAD=ready), `apply_lobby_state` (guest), `coop_tick` (host countdown, LOBBY_STATE bits 1=host ready, 2=guest ready) |
| `src/shell/main.gd` | Builds `TitleScreen` instead of `Lobby`; Continue/New Week handlers (confirm before losing a week); `_sync_title_menu` hides the menu under screens and overlays; pause only during a night |
| `src/shell/lobby.gd`, `src/shell/pad.gd` | Removed |
| `src/shell/coop_panel.gd`, `screens.gd`, `src/night/night.gd`, `src/monster/line_book.gd` | Wording only |
| `tests/shell/test_title.gd` | New, 13 tests; replaces `test_lobby.gd` |
| `tests/shell/test_input_flow.gd`, `tools/autopilot.gd`, `tools/coop_smoke.gd` | Drive the title buttons / Ready |

Protocol unchanged (PAD and LOBBY_STATE re-used). No PLAYER_STATE before the night now.
