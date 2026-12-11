# Component Dependencies

| Component | Depends on |
|---|---|
| NavGrid, NightPlan, HouseBuilder | HouseLayout |
| EchoBrain, Perception, EchoTrack, Habits | nothing |
| RunState | EchoTrack, Habits |
| SaveCodec | RunState, EchoTrack |
| Echo | EchoTrack, EchoBrain, Perception, NavGrid |
| Night | all rules, Player, Echo, HouseBuilder, Hud |
| Main | RunState, Night, Screens, Store |

Rules never depend on nodes. World components never depend on Main or Screens.

## Data flow
```text
seed --> HouseLayout --> NavGrid, HouseBuilder
  |                          |
  +----> NightPlan --------> Night <---- Player
                             |   |
                  EchoTrack <+   +--> Echo (one per past night)
                      |
                      v
                  RunState --> SaveCodec --> Store
```
