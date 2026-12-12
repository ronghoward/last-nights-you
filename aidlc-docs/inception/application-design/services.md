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

---

# Change Request 6 - Services and orchestration

- **Main** orchestrates. It shows exactly one of the Lobby, a Night or the Morning screen; pause and settings overlay them. It owns the RunState (solo and host) and the NetSession.
- **NetSession** (owned by Main, lives across lobby and nights) is the only network access. **WorldSync** is re-bound to whatever Main is showing.
- **MetaWatcher** (owned by Main) watches pause, focus, settings and play time all session, and feeds the Tall One's lines and the lobby messages.
- **Store**, **Sound** and **Controls** remain autoloads; Store is still the only file access.

## Boot and lobby
1. Main loads the settings and the saved run (SaveCodec v3). If the save is from an older version, the lobby greets you with that message and the week starts fresh (S41).
2. Main shows the Lobby. There is no title screen.
3. **Solo pad**: countdown, burst, `solo_chosen`, then Main starts the night in SOLO mode.
4. **Co-op pad**: the CoopPanel opens.
   - **Host**: NetSession.host(port), with UPnP tried. The panel shows the address, the port and whether the port opened. When the guest connects, the handshake (version) runs and the guest appears in the lobby. When both stand on the pad, `night_requested`, and Main starts a HOST night and sends NIGHT_START.
   - **Join**: NetSession.join(address, port). Handshake, then WELCOME (seed, night, run summary). The guest's Main shows the host's lobby state (it builds its own copy of the lobby and stands in it). On NIGHT_START it starts a GUEST night.

## A night, by mode
| Step | SOLO / HOST | GUEST |
|---|---|---|
| Build | Layout, NavGraph, NightPlan from the seed; HouseBuilder streams rooms near every player | Same layout from the same seed (deterministic) |
| Each physics tick | Local Player moves. Guest state is applied (after MoveCheck). Noise from both players reaches TallOne.hear. TallOne.set_targets, brain update, move. Keys, hideouts, gaps, door checked for both. RouteLog records both. | Local Player moves. Partner and TallOne are puppets driven through the Interpolator |
| Network out | 30 Hz own PLAYER_STATE; 20 Hz MONSTER_STATE; EVENTs when they happen | 30 Hz own PLAYER_STATE; ACTIONs (dig, hide, flashlight); NOISE |
| Decisions | Everything | Nothing. Asks by ACTION, and the host answers by EVENT |

## Fall and respawn
1. A player passes PitShaft.KILL_DEPTH. On host or solo this happens directly; for the guest, the host sees it in the guest's state.
2. The host's Night counts the death in NightStats and picks CoopRules.respawn_point. It sends EVENT respawn (id, pos).
3. That player's screen shows a fall, fade and "you fell" sting, then Player.respawn. Keys stay found.

## Caught
1. The host's TallOne emits `caught_player(id)`. Night sends EVENT caught(id).
2. The caught player's game plays the Jumpscare (Gentle Sleep and Reduce flashing variants).
3. Solo: Night emits `lost`, and Main does as today (lose Lucidity, restart the night or end the run).
4. Co-op: the caught player loses Lucidity and respawns next to the partner after CoopRules.CAUGHT_RESPAWN seconds. If CoopRules.is_night_lost (both caught at once), `lost` follows.

## Escape and morning
1. Both players at the open Waking Door: Night emits `escaped(stats, log)`.
2. Host: RunState.complete_night (Insight from NightStats; HabitMemory.learn(log)), save, MORNING sent. Guest: shows the morning read-only.
3. The host buys Habits (BUY is host-local; the guest's view updates via MORNING), then "Sleep" sends NIGHT_START again.

## Disconnects
- Guest leaves: the host's Night calls `partner_left()` (Partner removed, monster targets the host only), with a HUD message.
- Host leaves or times out: the guest's Main drops the night and shows the Lobby with "Your friend left the game".
- Version mismatch or a full game: REFUSE(reason), and the guest's CoopPanel shows the reason.

## The Tall One speaking
TallOne asks the LineBook for a line when its state changes or a MetaWatcher notice arrives (at most one every 45 s or so, rarer in Gentle Sleep). On host or solo the line is chosen and spoken; to the guest it goes as EVENT voice(id, slots), so both hear the same words. Voice speaks through OS TTS plus a growl, and the Hud shows the subtitle.
