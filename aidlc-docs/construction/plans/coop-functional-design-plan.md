# Functional Design Plan - Unit 4: co-op (Change Request 6)

Unit: `../../inception/application-design/unit-of-work.md` (CR6, unit 4). Stories: S42, S43, S44, S45, S46, S47, S48, S49, S50. Components: NetSession (ENet, handshake, UPnP), Protocol, WorldSync, Interpolator, MoveCheck, CoopPanel, Partner (PersonBody driven by the network), Night HOST and GUEST behaviour, Co-op pad wiring, read-only morning for the guest, port setting, macOS network permission in export presets, `tools/coop_smoke`.

Requirements: R24-R29 (lobby co-op, online co-op), N2 (network rates/latency), N3 (network hygiene). Protocol outline: `../../inception/application-design/network-protocol.md`. Landing pads from unit 3: `Night.Mode { SOLO, HOST, GUEST }`, pure `CoopRules`, `coop_port` setting (default 24567).

## What I'll design without asking
These follow from the approved requirements, the protocol outline, or what unit 3 already fixed:

- **Host-authoritative** (R26, N2, N3): the host runs the world simulation, the Tall One and the game logic. The guest sends only its own input and actions - never world state. The host validates and broadcasts. This is the single most important rule of the unit.
- **The protocol** is the outline in `network-protocol.md`: byte packets `[protocol version, kind, fields...]`, two ENet channels (reliable + unreliable), never deserialised as objects, every field type- and range-checked. Kinds 1-30 as listed.
- **Rates and latency** (N2): player state at 30 Hz, monster state at 20 Hz, both interpolated; playable at 150 ms latency and 2% loss. Default port 24567, changeable (unit 3's `coop_port`).
- **Handshake** (R29, S44): HELLO carries game + protocol version; a mismatch is refused with a clear message. The host accepts at most one peer; a second connection gets REFUSE(full).
- **One shared night** (R26, S45): the night starts only when both players stand on the pad; both see the same house, keys, gaps, hideouts, doors and ball sprays; either can dig a key (gone for both); the Waking Door opens for both and the night is won when both reach it.
- **Respawn and the lost night** (R7, interpretation 4, S47): a caught or fallen player respawns next to their partner if the partner is alive, else at the start, after `CoopRules.CAUGHT_RESPAWN` (10 s). The night is lost only when both are caught at once (`CoopRules.is_night_lost`). These are unit 3's pure rules; unit 4 calls them.
- **The week is the host's** (R28, S48): the host's save is loaded and updated; the guest's own save is untouched. The morning Habits screen shows on both, but only the host buys.
- **Disconnects** (R29, S49): guest leaves -> the host gets a message and continues solo; host leaves or the connection drops -> the guest gets a message and returns to the lobby.
- **Partner body** (R27, S46): the partner is a full `PersonBody` driven by the network (walk, run, crouch, jump, climb, dig, hide, flashlight), with a "Host"/"Guest" name tag, and 3D footsteps, breathing and flashlight beam.
- **Network hygiene** (N3): 512-byte packet cap checked before decode; unknown kind, wrong field count, wrong type or out-of-range value -> dropped and counted; too many invalid from the guest -> disconnect. `Protocol.allowed_from(kind, role)` gates what the guest may send. The host runs `MoveCheck` on each guest PLAYER_STATE (speed, height change, not inside walls); impossible moves are ignored and the guest is snapped back by an EVENT. Per-kind rate limits. No file paths, scripts, resources or objects are ever sent.
- **UPnP** (R25, S43): the host tries `UPNP.add_port_mapping` on a background thread; the CoopPanel reports success with the external address, or failure with "Forward UDP port 24567 to this computer".
- **macOS network permission** goes in the export presets so the builds can send UDP.
- **`tools/coop_smoke`** (N6): a two-instance localhost test that joins, shares a lobby, digs a key, shows the partner body, respawns next to the partner, exercises a catch and a disconnect - all headless.

## Questions
Fill in each `[Answer]:` with a letter, or say "use your recommendations".

## Question 1
How should the guest's morning (Habits) screen behave (R28, S48)?

A) The guest sees the morning screen read-only: it shows the insight gained and the offers, but the buy buttons are inert and only the host's purchase advances the week (Recommended)

B) The guest never sees the morning screen; it waits in the lobby until the host starts the next night

C) The guest can buy too, and its purchases sync to the host

[Answer]: A ("use your recommendations")

## Question 2
How far "next to the partner" should a respawn be (R7, S47)?

A) Within 1.5 m of the partner's position on a walkable spot, so the two stand together without overlapping (Recommended)

B) Exactly at the partner's position (they overlap)

C) A fixed 3 m offset regardless of where the partner is

[Answer]: A ("use your recommendations")

## Question 3
What does the host show while hosting, so the guest can join (R24, R25, S43)?

A) The CoopPanel shows the local address (and the UPnP external address when it succeeds) plus the port, with a copyable line, and the UPnP result (Recommended)

B) Only the port, leaving the address to the player

C) A QR code of the address

[Answer]: A ("use your recommendations")

## Question 4
How should interpolation smooth the partner and monster (N2, S50)?

A) A small buffer (~120 ms) of recent states, rendered a beat behind with linear interpolation between the two newest, so movement stays smooth through 150 ms latency and 2% loss (Recommended)

B) Render the newest state directly (no buffer); jitter is accepted

C) A large buffer (~500 ms) for maximum smoothness at the cost of responsiveness

[Answer]: A ("use your recommendations")

## Question 5
What happens to a guest's in-progress night if the host disconnects mid-night (R29, S49)?

A) The guest gets "Your friend left" and returns to the lobby; its own save is untouched (it was never the host's week) (Recommended)

B) The guest keeps playing the night solo with the world it last saw

C) The guest restarts the night from its last save

[Answer]: A ("use your recommendations")

## Design checklist (after answers)
- [x] 1. `domain-entities.md`: NetSession, Protocol (message kinds), WorldSync, Interpolator, MoveCheck, CoopPanel, Partner, Night HOST/GUEST additions, the sync data shapes
- [x] 2. `business-rules.md`: session/handshake rules, host-authority rules, sync and rate rules, respawn and lost-night rules, host-week rules, disconnect rules, network hygiene (N3), port/UPnP rules
- [x] 3. `business-logic-model.md`: session lifecycle, handshake flow, lobby co-op flow, night start/sync/win flow, partner-body pipeline, morning read-only flow, disconnect handling
- [x] 4. `frontend-components.md`: CoopPanel (Host/Join/Cancel), partner name tag, HUD partner flashlight and 3D audio, morning read-only, connection status messages
- [x] 5. Story check: every acceptance criterion of S42-S50 maps to a rule and a test (including the coop_smoke two-instance test)
- [x] 6. Update `aidlc-state.md` and `audit.md`