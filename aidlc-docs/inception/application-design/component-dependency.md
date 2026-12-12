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

---

# Change Request 6 - Component dependencies

| Component | Depends on |
|---|---|
| NavGraph, NightPlan, HouseBuilder, PitShaft | HouseLayout |
| Battery, Hearing, Sight, MonsterBrain, RouteLog, LineBook, CoopRules, NightStats, Protocol, Interpolator | nothing |
| HabitMemory | RouteLog |
| MoveCheck | NavGraph |
| RunState | Habits, HabitMemory, NightStats |
| SaveCodec | RunState, HabitMemory |
| Player | Battery, Flashlight, PersonBody (arm), Ladder |
| Partner | PersonBody, Interpolator |
| TallOne | TallBody, MonsterBrain, Hearing, Sight, HabitMemory, NavGraph, LineBook, Voice, Interpolator |
| Night | rules above, Player, Partner, TallOne, HouseBuilder, PitShaft, Jumpscare, Hud |
| Lobby | Pad, Partner |
| WorldSync | NetSession, Protocol, MoveCheck; Night and Lobby interfaces only |
| Main | RunState, SaveCodec, Lobby, Night, Screens, CoopPanel, NetSession, WorldSync, MetaWatcher, Store |

Rules never depend on nodes (kept). World components never depend on Main, Screens or the net layer: **Night does not know about the network.** It exposes `apply_remote_*` and `world_event`, and WorldSync is the only bridge. That keeps solo play and the GUT tests free of networking.

## Communication patterns
- Inside a game: direct calls downward, signals upward (as before).
- Between games: Protocol messages through NetSession. Unreliable-ordered channel for PLAYER_STATE and MONSTER_STATE; reliable channel for everything else.
- The guest never changes shared state directly: every change goes ACTION, then the host decides, then EVENT.

## Data flow
```text
seed --> HouseLayout --> NavGraph --> TallOne <-- HabitMemory <-- RunState
  |           |                         ^  |
  |           +--> HouseBuilder         |  +--> caught / voice --> Night
  |           +--> PitShaft --> death --+
  +--> NightPlan --> Night <---- Player (local)
                     |   ^
          world_event|   |apply_remote_*
                     v   |
                   WorldSync <--> NetSession <---- internet ----> guest
                     |
           escaped(stats, log) --> RunState --> SaveCodec --> Store
```
Text alternative: the seed produces the layout. The layout feeds the navigation graph, the room builder, the pit and the night plan. The Tall One walks the navigation graph and is primed by the week's habit memory from the run. The night runs the local player, the monster, deaths and catches. Its world events go out through WorldSync and NetSession to the guest, and remote input comes back the same way. When the night is escaped, its stats and route log update the run, which is saved.
