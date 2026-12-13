# Frontend Components - Unit 4: co-op (CR6)

The UI unit 4 adds. The lobby, stands, pads and morning screen are unit 3's; this is what sits on top.

## CoopPanel (`src/shell/coop_panel.gd`, an overlay on Screens)
Opened from the Co-op pad (C1).
| Element | Purpose |
|---|---|
| `host-button` | Start hosting; shows the address and port to share |
| `join-button` | Join a typed address |
| `cancel-button` | Close and return to the lobby (C2) |
| `address-field` | LineEdit for the guest's address (IP or host name, optional `:port`) |
| `status-label` | "Hosting on <address>:<port>", the UPnP result, or an error message |
| `copy-button` | Copy the shareable address line (host) |

**Interaction flow**: step on the Co-op pad -> panel opens -> Host or Join -> status updates as the session connects -> on CONNECTED the panel closes and the lobby/night takes over. Cancel or a refused/failed join returns to the lobby.

**Validation**: the Join address must be a non-empty IP or host name (optional `:port`); an empty or malformed address shows a clear message and does not attempt to connect (H6).

## Partner name tag (3D, `src/house/partner.gd`)
A `Label3D` billboard above the partner body reading "Host" or "Guest" (S4). It faces the local camera.

## HUD additions (`src/shell/hud.gd`)
- The partner's flashlight beam is rendered in 3D from the partner's `flashlight_on` flag (S5).
- The partner's footsteps and breathing play in 3D at the partner's position (S5).
- A connection indicator while a co-op night is live (host/guest, latency from PING/PONG).

## Morning screen (read-only for the guest)
Unit 3's morning screen gains a `read_only` flag: when set (guest), the buy buttons are inert and a note says the host is choosing (W3). The insight gained, offers and habit levels still show (W2, W4).

## Connection status messages
Short on-screen messages for the disconnect and refusal cases (D1-D3, H3, H4, H6): "Your friend left", "Your friend has a different version", "Connection lost", "Could not reach your friend". These reuse unit 3's `Screens.message`.

## API integration points
This is a local game; there are no backend endpoints. The "integration" is the ENet session: the CoopPanel drives `NetSession`, and `NetSession.message` feeds `WorldSync`, the Partner and the Night. The morning screen reads the host's `MORNING` message.