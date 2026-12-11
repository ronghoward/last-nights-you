# End-to-End Test Instructions

A scripted player plays the real game and exits with 0 if it survives the requested nights.

```bash
# A full week, faster than real time
godot --headless --fixed-fps 60 res://tools/autopilot.tscn -- seed=18 nights=7
# With a window and screenshots
godot res://tools/autopilot.tscn -- seed=8 nights=3 gentle=1 shots=/path/to/folder
```

Options: `seed`, `nights`, `gentle` (0 or 1), `shadow` (0 or 1), `shots`, `trace` (0 or 1). It uses its own save folder.

The script is a mediocre player, so a loss is not by itself a bug. `STUCK`, `MISSING BUTTON` or `ERROR` always is.

## Manual checks still needed
- [ ] Windows: launch, play one night, check fullscreen and saving
- [ ] A physical gamepad
- [ ] Listen to the mix on speakers and headphones
- [ ] Watch a new player on nights 1 and 2: do they understand the twist?
