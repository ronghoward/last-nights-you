# Business Rules - Unit 4: co-op (CR6)

Rule IDs are cited by the tests and the story check. N3 hygiene rules are hard constraints.

## H - Session and handshake (R25, R29, S43, S44)
| ID | Rule |
|---|---|
| H1 | The host opens a server peer on the port (default 24567 from `Store.settings.coop_port`) and tries UPnP on a background thread |
| H2 | The guest opens a client peer to a typed address (IP or host name, optional `:port`) and sends HELLO once |
| H3 | HELLO carries the game version and `Protocol.PROTOCOL_VERSION`; a mismatch is refused with REFUSE(version) and the message "Your friend has a different version" |
| H4 | The host accepts at most one peer; a second connection gets REFUSE(full) |
| H5 | On accept the host sends WELCOME(seed, night, run summary, lobby state); the guest is then in the host's lobby |
| H6 | A wrong address or no answer: a clear message after at most 10 seconds, and the guest is back in its own lobby |
| H7 | PING/PONG at 1 Hz keeps the connection warm and measures latency |

## A - Host authority (R26, N2, N3)
| ID | Rule |
|---|---|
| A1 | The host runs the world simulation, the Tall One and the game logic; the guest never simulates them locally |
| A2 | The guest sends only its own PLAYER_STATE, ACTION and NOISE - never world state |
| A3 | The host broadcasts MONSTER_STATE (20 Hz) and EVENT; the guest applies them |
| A4 | Either player can dig a key; the host marks it found and it is gone for both |
| A5 | The Waking Door opens for both; the night is won when both players reach it (host decides, broadcasts night won) |

## S - Sync and rates (N2, S45, S46, S50)
| ID | Rule |
|---|---|
| S1 | PLAYER_STATE is sent at 30 Hz (own player only) over the unreliable channel |
| S2 | MONSTER_STATE is sent at 20 Hz over the unreliable channel |
| S3 | Partner and monster movement are interpolated through a ~120 ms buffer, rendered a beat behind, so they stay smooth at 150 ms latency and 2% loss |
| S4 | The partner is a full PersonBody: walk, run, crouch, jump, climb, dig, hide and flashlight, with a "Host"/"Guest" name tag |
| S5 | The partner's footsteps and breathing are heard in 3D, and its flashlight beam is seen in 3D |

## R - Respawn and the lost night (R7, interpretation 4, S47)
| ID | Rule |
|---|---|
| R1 | A caught player: jumpscare, one Lucidity lost, then respawn next to the partner after `CoopRules.CAUGHT_RESPAWN` (10 s) |
| R2 | A pit death: respawn next to the partner if the partner is alive, otherwise at the night's start (`CoopRules.respawn_point`) |
| R3 | "Next to the partner" means within 1.5 m of the partner's position on a walkable spot, without overlapping |
| R4 | The night is lost only when both players are caught at once (`CoopRules.is_night_lost`) |
| R5 | Keys already dug stay dug after a respawn (unchanged) |

## W - The week is the host's (R28, S48)
| ID | Rule |
|---|---|
| W1 | The host's week is loaded and saved; the guest's own save is untouched |
| W2 | The morning Habits screen shows on both computers |
| W3 | Only the host buys; the guest's morning is read-only (buy buttons inert) |
| W4 | The host's MORNING message carries insight gained, offers and habit levels to the guest |

## D - Disconnects (R29, S49)
| ID | Rule |
|---|---|
| D1 | Guest leaves: the host gets "Your friend left" and continues solo |
| D2 | Host leaves or the connection drops: the guest gets a message and returns to the lobby |
| D3 | A guest's in-progress night when the host drops: the guest returns to the lobby; its own save is untouched (it was never the host's week) |
| D4 | BYE is sent on a clean leave; a dropped connection is detected by PING timeout |

## N - Network hygiene (N3) - hard constraints
| ID | Rule |
|---|---|
| N1 | Packet size is checked against 512 bytes before decode |
| N2 | Unknown kind, wrong field count, wrong type or out-of-range value: the packet is dropped and counted |
| N3 | Too many invalid packets from the guest: disconnect |
| N4 | `Protocol.allowed_from(kind, role)`: the guest may send only HELLO, BYE, PING, PAD, PLAYER_STATE (its own), ACTION and NOISE |
| N5 | The host runs MoveCheck on each guest PLAYER_STATE (speed, height change, not inside walls); impossible moves are ignored and the guest is snapped back by an EVENT |
| N6 | Per-kind rate limits (for example at most 40 PLAYER_STATE a second) |
| N7 | No file paths, scripts, resources or objects are ever sent; nothing is deserialised as objects |
| N8 | Nothing is executed from the network |

## P - Port and UPnP (R25, S43)
| ID | Rule |
|---|---|
| P1 | Default port 24567 UDP, changeable in Settings (`coop_port`) |
| P2 | The host tries `UPNP.add_port_mapping` on a background thread |
| P3 | The CoopPanel reports UPnP success with the external address, or failure with "Forward UDP port 24567 to this computer" |
| P4 | macOS network permission is in the export presets so the builds can send UDP |

## C - CoopPanel and pad (R24, S42)
| ID | Rule |
|---|---|
| C1 | Standing on the Co-op pad opens the CoopPanel with Host, Join and Cancel |
| C2 | Cancel returns to the lobby |
| C3 | Host shows the address and port to share (and the UPnP result) |
| C4 | Join accepts an IP or host name with optional `:port` |
| C5 | Once connected, both players stand in the host's lobby; the night starts when both are on the pad |
| C6 | The night starts only when both players stand on the pad (host confirms, sends NIGHT_START) |

## G - General
| ID | Rule |
|---|---|
| G1 | The autopilot (solo) keeps working: unit 4 must not break the solo flow |
| G2 | `tools/coop_smoke` runs two instances on localhost headless and exercises join, lobby, shared key, partner body, respawn next to partner, catch and disconnect |
| G3 | Unit 3's pure `CoopRules` and `Night.Mode` hooks are used, not replaced |