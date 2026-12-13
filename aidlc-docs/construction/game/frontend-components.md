# Frontend Components - Unit 3: game (CR6)

## Lobby (3D scene, `src/shell/lobby.gd`)
- **Room**: cube, warm corner lights, procedural decorations (banners, balloons, a small stage).
- **Confetti**: instanced quads on the floor; scatters when the player walks or jumps through it (L2). No physics body; a velocity field that settles.
- **Stands**: "Settings" and "Quit" podiums with labels; the title text is part of the room behind them. Interact or click fires `pressed` (L3).
- **Pads**: floor pads with a glowing rim. The Solo pad shows a countdown ("3... 2... 1...") while occupied and bursts confetti at the end (P1-P3). The Co-op pad shows "Co-op is not open yet" (P5).
- **Message board**: a wall panel with up to 3 Tall One lines; glitches briefly on appear unless Reduce flashing (L6, L7).
- **Profile record**: best nights and weeks completed, shown where the title screen showed them (L5).
- **Old-version label**: "this week was from an older version", shown once under the title when the save was old (S2).

## Player controls in the lobby
- WASD to walk, mouse to look, Space to jump (confetti scatters on the jump).
- Esc opens the pause menu (L4): Resume, Settings, Save and quit.
- Interact on a stand or pad fires it.

## HUD (unchanged pieces checked)
- `fade_death("You fell")` and `wake()` for the pit death (F1) - already built in unit 1; unit 3 checks the story.
- `subtitle`, `hint`, `announce`, `glitch` reused by the lobby message board (L7).
- Battery, keys, eye and map stay as units 1-2 built them.

## Screens (changed)
- `Screens.title` is removed (L1); its record and buttons live in the lobby.
- `Screens.settings` gains the co-op port (G1).
- `Screens.morning`, `Screens.ending`, `Screens.pause`, `Screens.message`, `Screens.confirm` are unchanged.

## Interaction flows
1. **Boot** -> lobby -> (walk, look) -> solo pad -> countdown -> night.
2. **Boot** (old save) -> lobby with "older version" label -> solo pad -> fresh week.
3. **Boot** -> quit stand -> save -> quit.
4. **Night** -> escaped -> morning -> sleep -> next night (unchanged).
5. **Night** -> caught -> jumpscare -> message -> same night or ending (unchanged).