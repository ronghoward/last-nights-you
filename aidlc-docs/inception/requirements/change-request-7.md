# Change Request 7 - A 2D title screen instead of the 3D lobby

**Request (2026-12-14)**: "I don't like the game lobby being 3d. It would be best to keep it simpler so that when we start the game we get the title screen a cool 3d scene in he background and a 2d menu to choose options."

**Answers (asked in chat, 2026-12-14)**: run CR7 under **auto-approve**; co-op starts when **both players press Ready**.

## Intent analysis
| | |
|---|---|
| Request type | Enhancement / simplification of the front end (reverses CR6 unit 3's walkable lobby) |
| Scope | Shell only (`src/shell`), plus the tests and tools that drove the lobby. No change to nights, the monster, saves or the wire protocol |
| Complexity | Moderate: one screen replaced, the co-op start re-expressed as Ready buttons |
| Depth | Standard |

## Functional requirements
| ID | Requirement |
|---|---|
| T1 | The game opens on a title screen: a slowly moving 3D scene of the pit (the existing `Backdrop`: a rainbow ball-pit room, drifting camera, depth of field) behind a 2D menu |
| T2 | The menu shows the title "Last Night's You", a tagline, and buttons: **Continue** (only when a saved week can be continued), **New Week**, **Co-op**, **Settings**, **Quit** |
| T3 | New Week with a saved week asks to confirm ("Your current week will be lost") before starting |
| T4 | The profile record (most nights survived, weeks completed) shows under the menu when there is one; the "this week was from an older version" warning shows when the save is old (replaces L5 and S2's in-room labels) |
| T5 | The Tall One's lines (up to 3, MW4) show on the title in its colour, with the brief screen glitch when there are any (unless Reduce flashing is on) - replaces the 3D message board (L6, L7) |
| T6 | Keyboard, mouse and gamepad all work on the menu (focus starts on the first button) |
| T7 | The walkable room, confetti, stands, pads and in-lobby player are removed |

### Co-op on the title screen
| ID | Requirement |
|---|---|
| C1' | Co-op opens the existing Host/Join panel (unchanged) |
| C5' | Once connected, the menu becomes a co-op room: both players listed (You / Your friend) with their Ready state, a **Ready** / **Not ready** toggle and **Leave co-op** |
| C6' | When both are Ready the host runs a 3-second countdown shown to both; either un-readying cancels it; at zero the host sends NIGHT_START as before |
| C7' | No PLAYER_STATE is sent before the night (there is no body to show). The wire protocol is unchanged: the guest's PAD bool now means "ready", LOBBY_STATE bits mean host-ready (1) / guest-ready (2) |

## Non-functional
- Godot 4.7.2 / GDScript / GUT as before. Title must hold frame rate as the old title did (the Backdrop builds 6 rooms only).
- Existing behaviours preserved: Continue resumes the saved week (P3), an old save starts a fresh week (P4), disconnect / refuse handling (D1-D3, H3-H6) returns to the title with the same messages.

## Extensions
Security / Resiliency: off (as CR6). PBT partial: no new pure logic worth properties; N/A.

## Stages (auto-approved)
Requirements (this) -> Workflow Planning (shell-only, single unit; skip User Stories, App Design, Units, Functional/NFR/Infra design) -> Code Generation -> Build and Test.
