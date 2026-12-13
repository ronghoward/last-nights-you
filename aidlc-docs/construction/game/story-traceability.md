# Story Traceability - Unit 3: game (CR6)

Every acceptance criterion of S25, S35, S36, S39, S40 and S41 maps to a rule and a test.

| Story | Criterion | Rule | Test |
|---|---|---|---|
| S25 | Falling below the kill depth: short fall, fade to black, "you fell" sting | F1 (unit 1's rule) | `tests/night/test_night_scene.gd` pit-death path (existing, kept passing) |
| S25 | Solo: respawn at the night's start; keys already dug stay dug | F1, F2 | same |
| S25 | Deaths count in the end-of-week stats | F3 | new: NightStats.deaths folds into run.stats; `tests/night/test_night_rules.gd` |
| S35 | Insight from keys dug up, nights escaped, and time near the Tall One unseen, up to a nightly cap | I1, I2, I3 | new: `tests/night/test_night_rules.gd` - insight() sources, cap, never below zero |
| S35 | The Habits shop still works as before | I5 | existing shop tests kept passing |
| S36 | Jumpscare, one Lucidity lost, and the night ends as it does today | F4 | existing catch tests kept passing; no rule change |
| S39 | The game boots straight into a cube-shaped lobby with confetti; no title menu first | L1, L2 | new: `tests/shell/test_lobby.gd` - lobby exists at boot, no title screen |
| S39 | Confetti scatters when I walk or jump through it | L2 | playtest [P]; scatter field unit-checked in `tests/shell/test_lobby.gd` |
| S39 | The title, Settings and Quit are part of the room; Esc opens the usual menu | L3, L4 | new: `tests/shell/test_lobby.gd` - stands exist, Esc pauses |
| S39 | Lobby messages from the Tall One can appear here | L6, L7 | new: `tests/shell/test_lobby.gd` - board shows up to 3 lines, glitch honours Reduce flashing |
| S40 | Standing on the Solo pad starts a 3-second countdown; stepping off cancels it | P1, P2 | new: `tests/shell/test_lobby.gd` - countdown state machine |
| S40 | Countdown end: confetti burst, then the night starts (new week, or the saved one continues) | P3, P4 | new: `tests/shell/test_lobby.gd` - pad triggers night; saved week continues |
| S41 | A pre-CR6 save shows "this week was from an older version" and starts a fresh week | S1, S2 | new: `tests/night/test_night_rules.gd` - decode_run returns &"old_version"; lobby shows the label |
| S41 | A damaged save is still ignored, not fatal | S3, S4 | existing damaged-save tests kept passing; &"damaged" path |

## Notes
- S33's lobby-message production belongs to unit 2 (MetaWatcher, already built); unit 3 only displays them (L6, L7) and tests the display.
- S42-S50 (co-op) are unit 4; unit 3 lands the pure CoopRules and the mode hooks so unit 4 has nothing to refactor.