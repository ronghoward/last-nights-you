# End-to-End Test Instructions

## Solo playthrough (scripted player)

A scripted player plays the real game and exits with 0 if it survives the requested
nights. This is the G1 guard: co-op must never break solo play.

```bash
# A full week, faster than real time
godot --headless --fixed-fps 60 res://tools/autopilot.tscn -- seed=18 nights=7
# With a window and screenshots
godot res://tools/autopilot.tscn -- seed=8 nights=3 gentle=1 shots=/path/to/folder
```

Options: `seed`, `nights`, `gentle` (0 or 1), `shadow` (0 or 1), `shots`, `from=N`,
`trace` (0 or 1). It uses its own save folder (`user://autopilot/<seed>/`). A full
week takes about 15-20 minutes in real time; run one at a time.

The script is a mediocre player, so a loss is not by itself a bug. `STUCK`,
`MISSING BUTTON` or `ERROR` always is. A benign "ObjectDB instances were leaked at
exit" notice is an exit-time artifact of the test tool, not a failure.

## Co-op playthrough (two processes)

The live co-op story is the G2 guard. See integration-test-instructions.md for the
exact commands; both processes must exit 0.

## Manual checks still needed
- [ ] Windows: launch, play one night, check fullscreen and saving
- [ ] A physical gamepad
- [ ] Listen to the mix on speakers and headphones
- [ ] Watch a new player on nights 1 and 2: do they understand the twist?
- [ ] Co-op over a real LAN (the smoke test is localhost only)