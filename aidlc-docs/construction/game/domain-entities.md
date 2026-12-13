# Domain Entities - Unit 3: game (CR6)

Pure data. Everything here is RefCounted or a plain Dictionary; the scene-building code is in `business-logic-model.md`.

## NightStats (new, `src/night/night_stats.gd`)
One night's numbers, filled by Night and handed to RunState.
| Field | Type | Meaning |
|---|---|---|
| `keys` | int | Keys dug out this night |
| `unseen_near` | float | Seconds within 8 m of the Tall One while it does not see you |
| `deaths` | int | Pit deaths this night |
| `catches` | int | Times caught this night (1 in solo when it ends the night) |
| `time` | float | Seconds in the night |
| `escaped` | bool | Reached the Waking Door |

`insight()` returns `4 (escape, only if escaped) + keys + min(5, floor(unseen_near / 30))`.

## RunState (changed, `src/night/run_state.gd`)
- `complete_night(stats: NightStats) -> int` replaces `complete_night(time, keys_found, deaths)`. It adds `stats.insight()`, folds stats into `run.stats` (`time`, `caught`, `insight`, `deaths`), advances `night`, clears `bought`.
- `stats` keeps the same four keys; the end-of-week screen reads them unchanged.
- Everything else (seed, lucidity, habits, hints, bought, memory) is unchanged.

## SaveCodec version data (`src/night/save_codec.gd`)
- `VERSION := 5` (v4 was units 1-2; the version jumps so an old file is clearly old).
- `decode_run(data)` returns `{"run": RunState}` or `{"error": &"old_version"}` or `{"error": &"damaged"}`.
  - A Dictionary whose `version` is an int below `VERSION` is `&"old_version"` (never guessed at, never converted).
  - Anything else that fails validation is `&"damaged"`.
- `encode_run` writes `version: 5`.

## Night modes (`src/night/night.gd`)
`enum Mode { SOLO, HOST, GUEST }` on Night. Unit 3 uses only SOLO; HOST and GUEST are hooks for unit 4 (see business-rules MD).

## CoopRules (new, `src/night/coop_rules.gd`, pure)
| Constant / function | Meaning |
|---|---|
| `CAUGHT_RESPAWN := 10.0` | Seconds before a caught player respawns next to their partner |
| `respawn_point(dead_id, players, start, nav) -> Vector3` | Partner's position if the partner is alive, else the night's start |
| `is_night_lost(players) -> bool` | True only when every player is caught at the same time |

`players` is a Dictionary `{id: {"alive": bool, "pos": Vector3}}`. Unit 4 calls these; unit 3 tests them.

## Lobby entities (scene code in `src/shell/lobby.gd`)
| Entity | Kind | Contents |
|---|---|---|
| `Lobby` | Node3D | The cube room: floor with confetti, walls, ceiling, lights, decorations, the stands, the pads, the message board |
| `Confetti` | Node3D | Instanced paper bits lying on the floor; a scatter field driven by the player's movement through it |
| `Stand` | Node3D | A podium with a label: "Settings", "Quit", and the title text behind them; `pressed` signal |
| `Pad` | Node3D | A floor pad; `occupied` (bool), `triggered` signal; Solo pad runs a 3 s countdown |
| `LobbyMessages` | Node3D | A board on the wall showing up to 3 lines from the Tall One |
| `LobbyPlayer` | Node3D | A simple body walking the lobby (unit 4 replaces it with the network-driven Partner) |

The lobby has no save data of its own. It reads `Store` for the profile and save state.

## Profile (unchanged, `src/shell/store.gd`)
`Store.profile` keeps `best_night` and `weeks`; the lobby shows them where the title screen showed them.