# CR7 Code Generation Plan - title screen (unit: shell)

Requirements: `inception/requirements/change-request-7.md`. Auto-approved (user choice, 2026-12-14).

- [x] 1. `src/shell/title_screen.gd` (new `TitleScreen`): Backdrop + 2D menu on CanvasLayer 5; Continue / New Week / Co-op / Settings / Quit (T1, T2, T6); record, old-version warning, Tall One lines + self-contained glitch (T4, T5); co-op room with Ready / Not ready / Leave co-op and the host's 3 s both-ready countdown over PAD + LOBBY_STATE (C5'-C7')
- [x] 2. `src/shell/main.gd`: `lobby` -> `title`, `show_lobby` -> `show_title`; `_on_continue`, `_on_new_week` with confirm over a saved week (T3); `_on_coop`; title menu hidden under any screen/overlay (`_sync_title_menu`); no pause menu on the title
- [x] 3. Remove `src/shell/lobby.gd`, `src/shell/pad.gd`, `tests/shell/test_lobby.gd` (T7); tidy lobby wording (coop_panel, screens, night, line_book "confetti" line)
- [x] 4. Tests: new `tests/shell/test_title.gd` (13 tests incl. a fake-session co-op room); `test_input_flow.gd` starts weeks from the title buttons
- [x] 5. Tools: `autopilot.gd` opens Settings from the title button; `coop_smoke.gd` presses Ready instead of standing on the pad
- [x] 6. Verify: GUT, windowed title screenshot, coop_smoke both sides, autopilot night
- [x] 7. Docs + commit

## Deviations
- The old lobby used `Hud.glitch()` for the Tall One's glitch; `Hud` needs a live night and errors without one, so the title has its own small jitter + red flicker.
- Esc on the title no longer opens a pause menu (Quit is on the menu); Esc/B still closes an open overlay.
- [x] 8. Follow-up (GPU at 100%): light Backdrop on the title, 30 fps title cap + half render scale, 10 fps in the background, "Frame rate limit" setting (default 60) for nights; test_store + test_title updated
- [x] 9. Follow-up 2: ResolutionGovernor (probe-based auto resolution for Detailed, 900-2160 lines, 75% GPU target); autopilot fullscreen/detailed/fps options; 8 governor tests
