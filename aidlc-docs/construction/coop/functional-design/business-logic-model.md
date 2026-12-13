# Business Logic Model - Unit 4: co-op (CR6)

How the pieces fit together. The session lifecycle, the handshake, the lobby co-op flow, the night, the partner body and the morning.

## Session lifecycle
```
IDLE -> LISTENING (host) or CONNECTING (guest) -> CONNECTED -> CLOSED
```
- **Host**: `NetSession.host()` opens a server peer on `port`, tries UPnP on a background thread, waits for `joined`. Each guest arrival runs the handshake; the first is accepted (WELCOME), the second is REFUSE(full).
- **Guest**: `NetSession.join(address)` opens a client peer, sends HELLO, waits for WELCOME (accept) or REFUSE (refused) or a timeout (H6).
- **Closed**: either side sends BYE on a clean leave; a dropped connection is found by PING timeout. `left`/`failed` drive the disconnect rules (D).

## Handshake flow
```
guest -> HELLO(game_version, protocol_version) -> host
host checks: version match? peer count < 1?
  yes -> WELCOME(seed, night, run summary, lobby state) -> guest
  no  -> REFUSE(version|full|busy) -> guest, then host closes
```
The guest, on WELCOME, enters the host's lobby with the host's week loaded (W1). On REFUSE it shows the reason and returns to its own lobby.

## Lobby co-op flow (R24, S42-S44)
1. The player steps on the Co-op pad -> `CoopPanel` opens (Host / Join / Cancel).
2. **Host** pressed: `NetSession.host()`; the panel shows "Hosting on <address>:<port>" and the UPnP result (P3). The host's lobby now waits for a guest.
3. **Join** pressed: the guest types an address (IP or host name, optional `:port`); `NetSession.join(address)` runs the handshake.
4. On CONNECTED, the guest appears in the host's lobby next to the host. `LOBBY_STATE` (pad occupants, countdown, message) keeps both lobbies in step.
5. Both stand on the pad -> the host confirms and sends `NIGHT_START` (C6). The night begins on both.
6. **Cancel** returns to the lobby without connecting.

## Night start and sync (R26, S45)
- `NIGHT_START(seed, night, mode flags, spawn points, gentle)`: both build the same world from the host's seed. Each player spawns at their own spawn point.
- **Host** runs the world and the Tall One. It broadcasts `MONSTER_STATE` (20 Hz) and `EVENT` (key found, door open, caught, respawn, voice, ball spray, night won, night lost, partner left, snap back).
- **Guest** applies EVENTs to its `WorldSync`; it does not run the Tall One's brain locally - it sees `MONSTER_STATE` and renders the monster from it.
- Either player digs a key: the digger sends `ACTION(dig)`; the host marks the key found and broadcasts `EVENT(key found)`; it is gone for both (A4).
- The Waking Door opens for both; the night is won when both reach it - the host decides and broadcasts `EVENT(night won)` (A5).

## Partner body pipeline (R27, S46)
```
own PLAYER_STATE (30 Hz) -> network -> other side
other side: Interpolator.push(state) -> sample(render_time) -> Partner PersonBody
```
- Each side sends its own PLAYER_STATE (pos, yaw, pitch, flags, anim, battery) at 30 Hz.
- The receiving side feeds it to the Partner's Interpolator (~120 ms buffer) and renders the partner a beat behind, so movement stays smooth through latency and loss (S3).
- The Partner is a full PersonBody: walk, run, crouch, jump, climb, dig, hide, flashlight; a "Host"/"Guest" name tag; 3D footsteps and breathing; the partner's flashlight beam (S4, S5).
- The host runs MoveCheck on the guest's PLAYER_STATE; impossible moves are ignored and the guest is snapped back by an EVENT (N5).

## Morning read-only flow (R28, S48)
- After a night, the host sends `MORNING(insight gained, offers, habit levels)`.
- Both computers show the morning screen (W2). Only the host's buy buttons work (W3); the guest's are inert. The host's purchase advances the week and the host starts the next night.

## Disconnect handling (R29, S49)
- **Guest leaves**: BYE -> the host gets "Your friend left" and continues solo (D1).
- **Host leaves / drops**: BYE or PING timeout -> the guest gets a message and returns to the lobby (D2). An in-progress guest night ends the same way; the guest's own save is untouched (D3).

## CoopPanel wiring (shell)
The Co-op pad (unit 3) currently says "Co-op is not open yet". Unit 4 replaces that with: step on the pad -> `CoopPanel` opens. The panel drives a `NetSession` and reports its state. On CONNECTED as host, the lobby waits for the guest on the pad; on CONNECTED as guest, the guest is placed in the host's lobby.

## Export presets
The macOS export preset gains the network permission (client/server usage) so the builds can send UDP; the Windows preset is unchanged in this respect.