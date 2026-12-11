# Services

- **Main** orchestrates. It owns the RunState and shows exactly one of: a screen, or a Night. Pause and settings overlay them.
- **Store** (autoload) is the only file access. It writes to a temporary file and renames it.
- **Sound** (autoload) synthesises streams once at start-up, then plays them.
- **Controls** (autoload) registers input actions and names the right key or button for prompts.

## A night
1. Main creates a Night with the run.
2. Night derives the layout, navigation grid and plan, then builds the world.
3. Each physics tick: the Player moves, the Night records it, Echoes sense and move, the HUD updates.
4. On `escaped`, Main adds the track to the run, saves, and shows Morning or victory.
5. On `caught`, Main removes one Lucidity, then restarts the night or ends the run.
