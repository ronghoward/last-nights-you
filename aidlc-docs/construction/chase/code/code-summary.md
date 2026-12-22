# CR17 code summary - the Screamer's chase

| File | Change |
|---|---|
| `src/night/chase.gd` | New `Chase` scene. Builds the hallway, obstacles, lights, brick wall (frozen `RigidBody3D`s) and the void (motes). States intro, run, caught, finale, fall, done. Pace and catch-up rubber band, lane round crates, hop over barriers, lights die behind it, danger view. Finale: `_step_aside` driver, charge, `_break_wall`, fall. `follows(survived, coop)`, `bot()` driver for tests |
| `src/shell/main.gd` | `chase` var; `_on_escaped` starts `start_chase(gained)` when `Chase.follows`; its `finished` drops a black curtain and shows the morning. Pause and clearing cover the chase |
| `src/shell/sound.gd` | Moods `boss` (the boss loop at -5 dB) and `silence` (music and heartbeat stop) |
| `src/shell/synth.gd` | `_boss()`: 6.4 s looping track, kick, snare, hats, distorted bass, brass stabs, tremolo strings |
| `tools/chase_pilot.gd/.tscn` | Runs the chase alone: `lazy=1` gets caught once, `play=1` for a person, `out=... shots=...` stills, `back=1` looks behind |
| `tools/autopilot.gd` | Drives the chase with `Chase.bot` when it appears |
| `tests/night/test_chase.gd` | When it follows, the hall and wall, every obstacle passable, pace vs sprint, the boss loop |
