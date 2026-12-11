# Units of Work

| Unit | Contents | Done when |
|---|---|---|
| **house** | HouseLayout, NavGrid, HouseBuilder, Player, Controls | You can explore a generated house |
| **echo** | EchoTrack, Perception, EchoBrain, Echo | A recording walks, notices, chases and gives up |
| **night** | NightPlan, interactables, RunState, Habits, SaveCodec, Night | A week can be won or lost |
| **shell** | Main, Store, Sound, Hud, DreamMap, Screens, exports | It is a finished application |

## Code organisation
One Godot project at the workspace root.

```text
project.godot, export_presets.cfg
src/{house,echo,night,shell}/    game code and shaders
tests/{house,echo,night,shell}/  unit and property tests
tests/support/                   property-test harness and generators
tools/                           scripted playthrough and screenshots
addons/gut/                      test runner (not exported)
```
