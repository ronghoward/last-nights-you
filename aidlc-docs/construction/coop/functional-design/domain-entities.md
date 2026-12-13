# Domain Entities - Unit 4: co-op (CR6)

Pure data and the shape of each component. The scene-building and network code is in `business-logic-model.md`. Everything new lives in `src/net/` except the CoopPanel (shell) and the Partner body (house).

## NetSession (new, `src/net/session.gd`)
Owns the ENet peer and the connection lifecycle. One instance per computer; its `role` says which side it is.
| Field / signal | Kind | Meaning |
|---|---|---|
| `role` | enum HOST / GUEST | Which side this session plays |
| `peer` | ENetMultiplayerPeer | The server (host) or client (guest) peer |
| `state` | enum IDLE / LISTENING / CONNECTING / CONNECTED / CLOSED | Lifecycle stage |
| `port` | int | UDP port (default from `Store.settings.coop_port`) |
| `connected_peers` | Array[int] | Peer ids (host holds at most one) |
| `upnp_ok` | bool | Whether the router port mapping succeeded |
| `external_address` | String | The address to share (UPnP external, else local) |
| `joined(peer_id)` | signal | A guest connected (host) |
| `left(peer_id)` | signal | A peer disconnected |
| `failed(reason)` | signal | Connection refused or lost |
| `message(peer_id, kind, fields)` | signal | A decoded packet arrived |

`host()` opens a server peer on `port` and tries UPnP on a background thread. `join(address)` opens a client peer and sends HELLO. `close()` shuts the peer down.

## Protocol (new, `src/net/protocol.gd`)
Encodes and decodes the byte packets. Stateless; pure.
| Constant / function | Meaning |
|---|---|
| `PROTOCOL_VERSION := 1` | Bumped on any field change; checked in HELLO |
| `MAX_PACKET := 512` | Bytes; checked before decode |
| `encode(kind, fields) -> PackedByteArray` | `[protocol_version, kind, fields...]` |
| `decode(bytes) -> Dictionary` | `{"kind": int, "fields": Array}` or `{}` when invalid |
| `allowed_from(kind, role) -> bool` | What a role may send (N3) |
| `KINDS` | The kind table (below) |

### Message kinds (from `network-protocol.md`)
| Kind | Name | From | Channel | Rate |
|---|---|---|---|---|
| 1 | HELLO | guest | reliable | once |
| 2 | WELCOME | host | reliable | once |
| 3 | REFUSE | host | reliable | once |
| 4 | BYE | either | reliable | once |
| 5 | PING / PONG | either | unreliable | 1 Hz |
| 10 | LOBBY_STATE | host | reliable | on change |
| 11 | PAD | guest | reliable | on change |
| 20 | NIGHT_START | host | reliable | once a night |
| 21 | PLAYER_STATE | either (own) | unreliable | 30 Hz |
| 22 | MONSTER_STATE | host | unreliable | 20 Hz |
| 23 | ACTION | guest | reliable | on input |
| 24 | NOISE | guest | reliable | on event |
| 25 | EVENT | host | reliable | on event |
| 30 | MORNING | host | reliable | once a morning |

## WorldSync (new, `src/net/world_sync.gd`)
Host-authoritative shared-world state. The host owns it; the guest applies what the host broadcasts.
| Field | Meaning |
|---|---|
| `seed` | The week's seed (host decides) |
| `night` | Current night number |
| `keys_found` | Dictionary of key ids already dug (gone for both) |
| `door_open` | Whether the Waking Door is open |
| `escaped` | Dictionary of player ids that reached the door |
| `caught` | Dictionary of player ids currently caught |
| `alive` | Dictionary of player ids alive |
| `apply(EVENT)` | Fold a host EVENT into the guest's view |
| `broadcast(EVENT)` | Host emits an EVENT to the guest |

## Interpolator (new, `src/net/interpolator.gd`)
Smooths a stream of states rendered a beat behind. Pure; one per moving body (partner, monster).
| Constant / function | Meaning |
|---|---|
| `BUFFER := 0.12` | Seconds of states held (about 120 ms) |
| `push(state, time)` | Add a sampled state |
| `sample(render_time) -> state` | Linearly interpolated state at `render_time` |
| `state` | `{pos, yaw, pitch, anim, battery}` |

## MoveCheck (new, `src/net/move_check.gd`)
Validates a guest PLAYER_STATE against what the world allows. Pure.
| Constant / function | Meaning |
|---|---|
| `MAX_SPEED` | m/s the guest may be moving (walk/run cap) |
| `MAX_HEIGHT_CHANGE` | m the guest may change in one step |
| `check(state, nav) -> bool` | Speed, height change and "not inside walls"; false means ignore + snap back |

## CoopPanel (new, `src/shell/coop_panel.gd`)
The Host/Join overlay opened from the Co-op pad. UI only; drives a NetSession.
| Field | Meaning |
|---|---|
| `host_button` / `join_button` / `cancel_button` | The three choices |
| `address_field` | Join: typed IP or host name, optional `:port` |
| `status_label` | "Hosting on <address>:<port>", UPnP result, or an error |

## Partner (new, `src/house/partner.gd`)
A `PersonBody` driven by the network PLAYER_STATE of the other player. Stands in the lobby and the night.
| Field | Meaning |
|---|---|
| `name_tag` | "Host" or "Guest" above the body |
| `target` | The interpolated state from PLAYER_STATE |
| `interpolator` | Smooths the partner's movement |
| `flashlight_on` | Whether the partner's beam is lit (drives their beam) |
| `anim` | Current animation (walk, run, crouch, jump, climb, dig, hide) |

## Night HOST / GUEST additions (`src/night/night.gd`)
Unit 3 gave Night `Mode { SOLO, HOST, GUEST }` and `setup(run, mode)`. Unit 4 fills HOST and GUEST:
- **HOST**: builds the world as today, runs the Tall One, owns WorldSync, broadcasts MONSTER_STATE and EVENT, receives the guest's PLAYER_STATE/ACTION/NOISE, starts the night when both are on the pad.
- **GUEST**: receives NIGHT_START (seed, night, spawn points), builds the same world from the host's seed, applies WorldSync EVENTs, sends its own PLAYER_STATE/ACTION/NOISE, sees the host as a Partner, does not run the Tall One's brain locally (it sees MONSTER_STATE).

## Sync data shapes
- `PLAYER_STATE` fields: `time, pos (Vector3), yaw, pitch, flags (packed int: crouch/jump/climb/dig/hide/flashlight), anim (int), battery (float)`.
- `MONSTER_STATE` fields: `time, pos, yaw, state (int), pose params, mouth (float)`.
- `EVENT` fields: `kind (int), data` - kinds: key found, door open, caught, respawn, voice, ball spray, night won, night lost, partner left, snap back.
- `NIGHT_START` fields: `seed, night, mode flags, spawn points (per player), gentle`.