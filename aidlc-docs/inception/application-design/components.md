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
