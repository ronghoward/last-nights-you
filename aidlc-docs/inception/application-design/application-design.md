# Application Design (consolidated)

**Style**: a single Godot application in two layers. Rules are plain classes driven by data and seeds. The world and UI are nodes built in code that read those rules.

**Key decisions**
| Decision | Why |
|---|---|
| Sampled recordings, not input replay | No drift, can run backwards, small |
| Layout only grows during a run | Old routes always stay walkable |
| One navigation grid for chasing and for tests | What is proven reachable is what the game uses |
| Saves hold the seed and recordings, not the world | Small saves, deterministic rebuild |

Details: [components](components.md), [methods](component-methods.md), [services](services.md), [dependencies](component-dependency.md).

---

# Change Request 6 - Application design summary

Detail: the CR6 sections of `components.md`, `component-methods.md`, `services.md`, `component-dependency.md`, and the new `network-protocol.md`.

- **Three modes, one code path.** A night runs as SOLO, HOST or GUEST. Solo is a host without a guest. Only solo or host decides anything; the guest builds the same world from the seed, moves itself, and mirrors the rest.
- **Night stays network-free.** WorldSync is the only bridge between Night or Lobby and NetSession, so tests and solo play don't touch networking.
- **World**: HouseLayout goes to three floors of `Vector3i` rooms (up to 12x12 each) with ladders, ramps, drop gaps and deadly pit gaps. NavGraph links floors. HouseBuilder builds only rooms near players. PitShaft has the kill plane.
- **The Tall One** (`src/monster/`) replaces the echoes: TallOne (world), TallBody (procedural sketch body), MonsterBrain, Hearing, Sight, HabitMemory and RouteLog (week memory), LineBook, Voice and MetaWatcher (self-aware), Jumpscare.
- **Player**: ladders, mantle, Flashlight with Battery, falling death and respawn. PersonBody gives the partner (and your own arm) an animated human body.
- **Lobby** replaces the title: confetti room, Solo and Co-op pads, CoopPanel for host or join.
- **Net** (`src/net/`): NetSession (ENet, handshake, UPnP), Protocol (validated messages), WorldSync, Interpolator, MoveCheck. The guest moves itself; the host checks moves.
- **Save v3**: HabitMemory and deaths in RunState; old saves are recognised and replaced with a message.
- **Removed**: `src/echo/` (git history keeps it), Screens.title, the lantern.

## Story ownership (consistency check)
| Stories | Owning components |
|---|---|
| S19, S22, S23 | HouseLayout, NavGraph, HouseBuilder |
| S20 | HouseBuilder (streaming), HouseLayout (size) |
| S21 | Player (mantle), HouseLayout (standable tops) |
| S24 | PitShaft, NightPlan, HouseLayout |
| S25, S47 | Player, Night, CoopRules, Hud |
| S26, S27 | TallOne, TallBody |
| S28 | Hearing, Player noise, NavGraph.route_distance |
| S29 | MonsterBrain, TallOne |
| S30 | Sight, Flashlight.beam |
| S31 | HabitMemory, RouteLog, Hideout, RunState |
| S32 | LineBook, Voice, Hud.subtitle |
| S33 | MetaWatcher, LineBook, Lobby |
| S34 | Jumpscare |
| S35 | NightStats, RunState |
| S36 | Night, Main |
| S37, S38 | Flashlight, Battery, Ladder, Player, Hud |
| S39, S40 | Lobby, Pad, Main |
| S41 | SaveCodec, Main, Lobby |
| S42, S43, S44 | CoopPanel, NetSession |
| S45, S46 | WorldSync, Night, Partner, PersonBody |
| S48 | Main, Screens (read-only morning), WorldSync |
| S49 | NetSession, Main, Night.partner_left |
| S50 | Interpolator, Protocol, MoveCheck |

Every story S19-S50 has an owner. Rules still never depend on nodes.
