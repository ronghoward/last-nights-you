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

---

# Change Request 6 - Units of work

Decisions (unit plan, all option A): four units built in order; echoes removed in unit 1; each unit committed on branch `cr6-floors-coop` and merged into `main` only after Build and Test and the user's playtest; a playtest is offered after each unit; the lobby belongs to unit 3.

| # | Unit | Contents | Done when |
|---|---|---|---|
| 1 | **world** | HouseLayout (3 floors, `Vector3i` rooms, 12x12, ladders, ramps, gaps, new pieces), NavGraph (replaces NavGrid), HouseBuilder (streaming near players), PitShaft, Ladder, Player (ladders, mantle, flashlight, noise signal, fall death with a plain respawn at the start), PersonBody (own arm now, partner later), Battery, Flashlight, NightPlan (keys across floors, gap rules), Hud battery. **Removes** `src/echo/` and the echo wiring in Night, RunState tracks replay and the lantern | You can explore three floors, climb, jump onto obstacles, drop through gaps, fall into the pit and come back, and use the flashlight. No monster yet. Layout property tests pass |
| 2 | **monster** | TallOne, TallBody, MonsterBrain, Hearing, Sight, HabitMemory, RouteLog, LineBook, Voice, MetaWatcher, Jumpscare; Night (solo) wiring for the monster and catches; Hud subtitles; Hideout "checked before" fingers; RunState.memory and SaveCodec v3 encoding; closeup tool updated | The Tall One hunts you on three floors: it hears, sees the flashlight, learns your week, talks, breaks the fourth wall and jumpscares you when it catches you. Autopilot plays solo nights against it |
| 3 | **game** | Night modes refactor (SOLO, HOST, GUEST hooks; only SOLO used yet), CoopRules (pure rules), NightStats and Insight, RunState and SaveCodec old-version handling, Main flow, Lobby (confetti, stands, lobby messages), Pad, Hud death fade and messages, Screens (title removed), Store | The game boots into the lobby; the Solo pad starts or continues a week; falls, catches, Insight, Habits, morning and the end of the week all work. The solo game is complete |
| 4 | **co-op** | NetSession (ENet, handshake, UPnP), Protocol, WorldSync, Interpolator, MoveCheck, CoopPanel, Partner (PersonBody driven by the network), Night HOST and GUEST behaviour, Co-op pad wiring, read-only morning for the guest, port setting, macOS network permission in export presets, the `tools/coop_smoke` two-instance test | Two copies of the game on this Mac play a night together over localhost: join, lobby, shared keys, partner body, respawn next to partner, catches, disconnects. Ready for a real internet test by a person |

## Code organisation (existing structure, extended)
```text
src/house/     world: layout, nav graph, builder, pit, ladder, player, person body, flashlight, battery
src/monster/   the Tall One: body, brain, senses, memory, voice, meta watcher, jumpscare   (new)
src/night/     night, plan, co-op rules, stats, run state, save codec, interactables
src/shell/     main, lobby, pad, co-op panel, hud, screens, store, sound, controls
src/net/       session, protocol, world sync, interpolator, move check                    (new)
src/echo/      removed in unit 1
tests/{house,monster,night,shell,net}/   tests mirror the folders; tests/echo/ removed
tools/         autopilot (updated per unit), closeup (unit 2), coop_smoke (unit 4, new)
```
