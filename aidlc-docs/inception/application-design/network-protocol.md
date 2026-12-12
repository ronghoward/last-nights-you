# Network Protocol Outline - Change Request 6

Outline only; field ranges and rates are finalised in the net unit's Functional Design. Transport: ENet (UDP) through Godot's `ENetMultiplayerPeer`, two channels. Each message is a byte packet: `[protocol version, kind, fields...]` encoded by `Protocol.encode`. **Nothing is ever deserialised as objects** (`var_to_bytes` without objects, and every field is type- and range-checked).

| Kind | Name | From | Channel | Rate | Fields (outline) |
|---|---|---|---|---|---|
| 1 | HELLO | guest | reliable | once | game version, protocol version |
| 2 | WELCOME | host | reliable | once | seed, night, run summary (night, lucidity, insight, habit levels), lobby state |
| 3 | REFUSE | host | reliable | once | reason: version, full, busy |
| 4 | BYE | either | reliable | once | reason |
| 5 | PING / PONG | either | unreliable | 1 Hz | time |
| 10 | LOBBY_STATE | host | reliable | on change | pad occupants, countdown, message |
| 11 | PAD | guest | reliable | on change | on pad: bool |
| 20 | NIGHT_START | host | reliable | once a night | seed, night, mode flags, spawn points, gentle |
| 21 | PLAYER_STATE | either (own player only) | unreliable | 30 Hz | time, pos, yaw, pitch, flags, anim, battery |
| 22 | MONSTER_STATE | host | unreliable | 20 Hz | time, pos, yaw, state, pose params, mouth |
| 23 | ACTION | guest | reliable | on input | kind (dig start/stop, hide, unhide, flashlight on/off), target id |
| 24 | NOISE | guest | reliable | on event | kind, pos |
| 25 | EVENT | host | reliable | on event | kind (key found, door open, caught, respawn, voice, ball spray, night won, night lost, partner left), data |
| 30 | MORNING | host | reliable | once a morning | insight gained, offers, habit levels |

## Validation (N3)
- Packet size limit (512 bytes) is checked before decoding. Unknown kind, wrong field count, wrong type or out-of-range value: dropped and counted. Too many invalid packets from the guest: disconnect.
- `Protocol.allowed_from(kind, role)`: the guest may send only HELLO, BYE, PING, PAD, PLAYER_STATE (its own), ACTION and NOISE.
- The host checks each guest PLAYER_STATE with MoveCheck (speed, height change, not inside walls). Impossible moves are ignored, and the guest is snapped back by an EVENT.
- Rate limits per kind (for example at most 40 PLAYER_STATE a second).
- The host accepts at most one peer. A second connection gets REFUSE(full).
- No file paths, scripts, resources or objects are ever sent.

## Ports
Default 24567 UDP, changeable in Settings. The host tries UPnP (`UPNP.add_port_mapping`) on a background thread; the CoopPanel reports success with the external address, or failure with "Forward UDP port 24567 to this computer".
