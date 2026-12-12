# Components

| Component | Kind | Responsibility |
|---|---|---|
| **HouseLayout** | Rules | Rooms, doorways, themes and furniture from a seed. Which rooms are open on a night |
| **NavGrid** | Rules | Walkable 0.5 m grid, paths, reachability |
| **NightPlan** | Rules | Start room and clock positions for a seed and night |
| **EchoTrack** | Rules | Records and samples one night of player state |
| **Perception** | Rules | How fast a self grows suspicious. Whether the player is shadowing it |
| **EchoBrain** | Rules | Past-self states: asleep, stirring, chasing, searching, returning |
| **Habits** | Rules | Catalogue, offers, purchase rules, effects |
| **RunState** | Rules | Night, Lucidity, Insight, Habits, tracks, statistics |
| **SaveCodec** | Rules | Run and profile to and from validated plain data |
| **HouseBuilder** | World | Meshes, collision and lights for the open house |
| **Player** | World | Movement, look, stance, lantern, hiding, noise |
| **Echo** | World | A past self's body, senses and movement |
| **Clock, Wardrobe, WakingDoor** | World | Things the player interacts with |
| **Night** | World | Runs one night from waking to escape or capture |
| **Hud, DreamMap** | UI | In-night information |
| **Screens** | UI | Title, pause, settings, Morning, run-over, victory |
| **Main** | Service | Moves between screens and nights, owns the run |
| **Store** | Service (autoload) | Loads and saves runs, profile and settings |
| **Sound** | Service (autoload) | Synthesises and plays all audio |
| **Controls** | Service (autoload) | Input actions and prompt labels |

A past self is called an **Echo** in code.

---

# Change Request 6 - Components

Decisions (application design plan, all option A): ENet with one session sending explicit validated messages; the guest moves its own body and the host rejects impossible moves; echo code deleted; new `src/monster/` and `src/net/`; about 60 line templates; whole layout as data, with meshes built only near players.

**Authority principle.** A night always runs in one of three modes: **SOLO**, **HOST** or **GUEST**. Solo is a host with no guest (same code path, so the solo game tests most of co-op). Only SOLO and HOST decide anything: keys, gaps, monster, catches, deaths, the win. GUEST builds the same world from the same seed, moves its own player, and shows everything else from host snapshots and events.

## Removed
| Component | Replaced by |
|---|---|
| Echo, PaleBody, EchoBrain, Perception (`src/echo/`) | TallOne, TallBody, MonsterBrain, Sight, Hearing |
| EchoTrack (as a replayed track) | RouteLog (records the night) and HabitMemory (what the Tall One learned) |
| Screens.title | Lobby |
| Player lantern | Flashlight |

## House (`src/house/`)
| Component | Kind | Responsibility | Status |
|---|---|---|---|
| **HouseLayout** | Rules | Three floors of rooms addressed `Vector3i(x, z, floor)`, up to 12x12 per floor; doors, themes, furniture (with the new pieces), ladders, ramps, drop gaps (Fl.2, Fl.3) and pit gaps (Fl.1). Growth by night | Changed |
| **NavGraph** | Rules | Walkable cells per floor plus links (ladders and ramps both ways, gaps one way down). Paths, route distance, reachability. Replaces NavGrid | Changed (renamed) |
| **HouseBuilder** | World | Builds meshes, collision and lights only for rooms near any player, a few per frame; removes far rooms | Changed |
| **PitShaft** | World | The deep shaft under Fl.1 gaps: walls, the far-below ball floor, the kill plane, falling wind sound | New |
| **Ladder** | World | Climbable volume between floors; grab, climb and let-go points | New |
| **Player** | World | The locally controlled person: movement, mantle, ladders, crouch, hide, flashlight, noise events, falling death. Same for host and guest | Changed |
| **PersonBody** | World | Procedural animated human body (walk, run, crouch, jump, climb, dig, hide, hold the flashlight). Used for the partner, and for the player's own visible arm | New |
| **Partner** | World | The other player as seen locally: PersonBody driven by interpolated network state, with name tag, 3D footsteps, breathing and flashlight | New |
| **Flashlight** | World | Cone beam, click, flicker. Reads the Battery | New |
| **Battery** | Rules | Drain, recharge, low-flicker threshold | New |

## Monster (`src/monster/`)
| Component | Kind | Responsibility | Status |
|---|---|---|---|
| **TallOne** | World | The monster: moves on the NavGraph, climbs ladders and ramps, senses through Sight and Hearing, decides through MonsterBrain, catches players. On GUEST it is a puppet driven by snapshots | New |
| **TallBody** | World | Procedural body from the sketch (mesh, skeleton, skin material), foot IK, dragging claws, knuckle-walk, head twitch, ladder climb, mouth slit, jumpscare pose | New |
| **MonsterBrain** | Rules | States roam, listen, investigate, search, stalk, chase, cut off, ambush. Target choice between two players | New |
| **Hearing** | Rules | Turns noise events into heard loudness using route distance and floor difference | New |
| **Sight** | Rules | View cone, distance, light, and a far-seen flashlight beam | New |
| **HabitMemory** | Rules | For the current week: routes, hideouts used, jump spots, key spots, escape routes. Gives the brain places to check first | New |
| **RouteLog** | Rules | Records one night of a player's moves and actions for HabitMemory and the map | New (from EchoTrack) |
| **LineBook** | Rules | About 60 line templates with conditions and slots; picks the next line without repeats | New |
| **Voice** | World | Speaks a line: OS text-to-speech (low pitch, slow), a synth growl layer, and a subtitle | New |
| **MetaWatcher** | Service | Notices things outside the game world (pause, focus lost, play time, quit mid-night last time, settings changed) and offers them to LineBook and the lobby | New |
| **Jumpscare** | World | The caught sequence on the caught player's camera: lunge, screech, shake, or the Gentle Sleep and Reduce flashing versions | New |

## Night (`src/night/`)
| Component | Kind | Responsibility | Status |
|---|---|---|---|
| **Night** | World | Runs a night in SOLO, HOST or GUEST mode. Players, keys, hideouts, door, monster, deaths, respawns, catches, the win. Emits world events and accepts remote input through a narrow interface | Changed |
| **NightPlan** | Rules | Start room, key spots across floors, never on or behind a gap | Changed |
| **CoopRules** | Rules | Where to respawn, when the night is lost, the caught-respawn delay | New |
| **NightStats** | Rules | Keys, time near the Tall One unseen, deaths, catches for one night; feeds Insight | New |
| **RunState** | Rules | Night, Lucidity, Insight, Habits, HabitMemory, statistics including deaths. No tracks | Changed |
| **SaveCodec** | Rules | Version 3 format; tells an older version apart from a damaged file | Changed |
| LostKey, Hideout, WakingDoor | World | As before; Hideout can show "checked before" fingers | Minor |

## Shell (`src/shell/`)
| Component | Kind | Responsibility | Status |
|---|---|---|---|
| **Main** | Service | Lobby, night and morning flow; owns RunState and the NetSession | Changed |
| **Lobby** | World | The cube room: confetti, title, Settings and Quit stands, Solo and Co-op pads, lobby messages, the partner when connected | New |
| **Pad** | World | Who is standing on it, countdown, confetti burst, `triggered` | New |
| **CoopPanel** | UI | Host or Join, address entry, connection status and errors, the port number | New |
| **Hud** | UI | Adds battery, subtitles, partner marker, death fade, "you fell" and caught messages | Changed |
| **Screens** | UI | Title removed; settings adds the co-op port; morning is read-only for the guest | Changed |
| Store, Sound, Controls | Service | As before; Store gains the week's HabitMemory via RunState; Sound gains new sounds; Controls gains ladder and flashlight prompts | Minor |

## Net (`src/net/`)
| Component | Kind | Responsibility | Status |
|---|---|---|---|
| **NetSession** | Service | ENet host or join, handshake and version check, one guest only, UPnP port opening, ping, disconnect signals | New |
| **Protocol** | Rules | Message IDs and schemas; encode, decode and validate; who may send what | New |
| **WorldSync** | World | Bridges NetSession and Night or Lobby: sends local player state, host snapshots and events; applies what arrives | New |
| **Interpolator** | Rules | Buffers timed snapshots and returns a smoothed state about 100 ms behind | New |
| **MoveCheck** | Rules | Host-side check that a guest's reported move is possible (speed, height, not inside walls) | New |
