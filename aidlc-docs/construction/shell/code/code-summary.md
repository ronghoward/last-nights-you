# Shell - Code Summary

| File | Purpose |
|---|---|
| `src/shell/main.gd`, `main.tscn` | Flow between title, nights and mornings |
| `src/shell/store.gd` | Saves, profile and settings |
| `src/shell/synth.gd`, `sound.gd` | Synthesises and plays all audio |
| `src/shell/hud.gd`, `dream_map.gd`, `dream_view.gdshader` | In-night interface |
| `src/shell/screens.gd`, `ui_kit.gd`, `backdrop.gd` | Menus |
| `tests/shell/*` | Storage, and the whole application driven by key and gamepad events |
| `tools/autopilot.*` | Scripted player for end-to-end runs and screenshots |

**PBT (partial)**: file round-trips are example-tested here. The codec is property-tested in the night unit.
