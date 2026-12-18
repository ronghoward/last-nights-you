# Change Request 8 - Find co-op hosts on the local network

**Request (2026-12-18)**: "Can we make a chance so the co-op version auto discovers if there are any hosts on the network so that i don't have to share the IPv6 address"

**Answers (asked in chat, 2026-12-18)**: run CR8 under **auto-approve**; scope **same network only** (no internet matchmaking).

## Intent analysis
| | |
|---|---|
| Request type | Enhancement to co-op joining (CR6 unit 4, C1-C4) |
| Scope | `src/net` (a new LAN beacon, NetSession advertises while hosting, address handling) and `src/shell/coop_panel.gd` (a list of found games). No change to the game Protocol, nights, saves or the co-op room |
| Complexity | Simple-moderate: UDP broadcast announce + listen, one list in an existing panel |
| Depth | Standard |

## Current behaviour (why the user sees an IPv6 address)
`NetSession._local_address()` returns the first non-loopback address Godot lists, which on macOS is often an IPv6 one. `CoopPanel.address_ok()` and `NetSession.join()` split on ":" and cannot take an IPv6 address back, so sharing it does not work either.

## Functional requirements
| ID | Requirement |
|---|---|
| L1 | While a host is waiting for a guest (LISTENING, nobody accepted), it announces itself on the local network about once a second: UDP broadcast on a fixed discovery port (24566), carrying the game version, protocol version, game port and a short host name |
| L2 | The host stops announcing once a guest is accepted, starts again if the guest leaves and the host is still listening (D1), and stops for good when the session closes |
| L3 | The Co-op panel listens for announcements while it is open and nothing has been started, and lists each game found as a button: "Join <name>'s game" with its address |
| L4 | A game not heard from for about 3.5 seconds drops off the list |
| L5 | A game on a different version is listed but cannot be pressed, and says so ("different version") |
| L6 | Pressing a found game joins it exactly as typing its address and pressing Join does (same handshake, timeouts, refusals; H2-H6) |
| L7 | With nothing found the panel says it is looking ("Looking for games on your network..."); if the discovery port cannot be opened it says so and typing an address still works |
| L8 | Typed addresses keep working (for internet play), and now also accept IPv6: a bare IPv6 address, or `[IPv6]:port` |
| L9 | The address shown to share while hosting prefers a private IPv4 address (192.168.x, 10.x, 172.16-31.x), then any other IPv4, then IPv6 (shown as `[addr]:port`) |

## Non-functional
- Godot 4.7.2 / GDScript / GUT. `PacketPeerUDP`, no new dependencies.
- Announcements are tiny (under 64 bytes, 1 per second) and only while hosting and waiting.
- Malformed or foreign packets on the discovery port are ignored (magic bytes + length checks), like Protocol decode hygiene.
- Broadcast goes to 255.255.255.255 and to the /24 broadcast of each private IPv4 interface, so it leaves by every interface on common home networks.
- Firewalls: the OS may ask to allow the game on the network (as for hosting today). macOS may ask for Local Network access.

## Extensions
Security / Resiliency: off (as CR6). PBT partial: the beacon encode/decode round trip is a pure function, so it gets a property test (PBT-02).

## Stages (auto-approved)
Requirements (this) -> Workflow Planning (single unit across net + shell; skip User Stories, App Design, Units, Functional/NFR/Infra design) -> Code Generation -> Build and Test.
