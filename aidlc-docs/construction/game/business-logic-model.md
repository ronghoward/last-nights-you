# Business Logic Model - Unit 3: game (CR6)

## 1. Boot flow (Main)
```text
boot --> lobby
          |  shows: title, profile record, settings and quit stands,
          |         solo pad, co-op pad (not open yet), message board
          |
          +-- solo pad --> countdown 3 s --> night (saved week continues,
          |                                   else new week)
          +-- settings stand --> settings overlay (Esc closes)
          +-- quit stand --> save run if one exists --> quit
          +-- Esc --> pause menu (settings, save and quit)

night --> escaped --> morning (buy) --> next night --> ... --> ending
      --> caught  --> jumpscare --> lose Lucidity --> same night again
                                  or ending at 0 Lucidity
```
Text alternative: the game opens in the lobby. The solo pad counts three seconds and starts the night - the saved week continues if there is one, otherwise a new week begins. Nights run as today: escape leads to the morning and the next night; being caught costs Lucidity and restarts the night, or ends the run at zero. The old title screen is gone; its record moves into the lobby.

## 2. Night stats pipeline
1. Night owns a `NightStats` and fills it as the night runs: `time` every tick, `keys` on each find, `deaths` on each pit death, `catches` on a catch, `escaped` at the door.
2. `unseen_near` accumulates while the Tall One is present, the player is within 8 m of it, and its sight says the player is not seen. Night asks TallOne for a "does it see me" flag each tick (it already computes sight; unit 3 exposes it as a read-only property).
3. On `escaped`, Night emits `escaped(stats)`; Main calls `run.complete_night(stats)`, which adds `stats.insight()` and folds the stats into `run.stats`.
4. On `caught`, Main calls `run.lose_lucidity(stats.time)` as today; `stats.catches` is set before the signal.
5. RunState's old `complete_night(time, keys_found, deaths)` is replaced by the stats version; the autopilot and tests are updated to the new call.

## 3. Save flow (SaveCodec + Store)
1. `Store.load_run()` reads the file and calls `SaveCodec.decode_run`.
2. `decode_run` classifies: `{"run": run}`, `{"error": &"old_version"}`, or `{"error": &"damaged"}`.
3. Main keeps the last result for the lobby: an old-version run is remembered as a flag ("older version" message, S2), a damaged one is forgotten silently (S3).
4. When the solo pad starts, the flag is consumed: the message has already shown, and a fresh `RunState.begin` replaces the file on the first save of the new week.

## 4. Lobby scene construction (Lobby, Node3D)
1. Build the cube room: floor, four walls, ceiling; a warm light per corner; soft decorations (banners, balloons, a small stage) - all procedural, like the rest of the game.
2. Confetti: instanced quads lying on the floor in a band around the room; a scatter field (positions and velocities) that the player's movement through it perturbs - bits near a moving player get a velocity away and up, then settle again. Cheap: a few hundred bits, no physics body.
3. Stands: podium meshes with labels ("Settings", "Quit"); the title text stands behind them as part of the room (3D text or a drawn panel). Stepping up to a stand and pressing Interact (or clicking) fires `pressed`.
4. Pads: floor pads with a glowing rim. `Pad` tracks who stands on it; the Solo pad runs its countdown (P1-P3) and bursts confetti at the end.
5. Message board: a panel on the wall listing up to 3 lines (L6). Lines come from `LobbyMessages.lines(meta, run)`, built from last session's meta notices (MetaWatcher's leftover `pending` and the `quit_last_time` flag) and memory facts (nights learned, remembered rooms). Glitch on appear unless Reduce flashing (L7).
6. LobbyPlayer: a simple body (PersonBody) the player walks with WASD; no monster, no night logic.

## 5. Old-version handling (S41)
1. On boot, `Store.load_run()` classifies the save.
2. Old version: the lobby shows "this week was from an older version" once (a label under the title, dismissed when the week starts); the pad starts a fresh week.
3. Damaged: nothing shown; the pad starts a fresh week.
4. Neither path crashes; the lobby is always reachable (S4).

## 6. Mode hooks for unit 4
- `Night.setup(run, mode)` stores the mode; SOLO behaves exactly as today.
- `CoopRules` is pure and tested; unit 4 calls it from Night's respawn and loss paths.
- `NightStats` already carries what the host will send (keys, deaths, catches, time); unit 4 adds the wire format.

## 7. Testable properties (PBT and GUT targets)
| Property | Category |
|---|---|
| `insight()` is monotonic in keys and unseen_near, and capped at 4+keys+5 | Invariant |
| Encode then decode returns the same run | Round-trip |
| Old version data decodes to `&"old_version"`, never a run | Invariant |
| Damaged data decodes to `&"damaged"`, never a run or an error | Invariant |
| `respawn_point` returns the partner's position when alive, else the start | Invariant |
| `is_night_lost` is true only when every player is caught | Invariant |
| Pad countdown: occupying for 3 s triggers; leaving before cancels | State machine |