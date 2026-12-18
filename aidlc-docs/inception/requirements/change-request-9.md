# Change Request 9 - Co-op players exist independently

**Request (2026-12-18)**: "Change the game so that the co-op gues doesn't teleport to me all of the time. We should be able to independently exist in the map"

**Answers (asked in chat, 2026-12-18)**: run CR9 under **auto-approve**; after a fall or a catch, a co-op player wakes **where they were**.

## Intent analysis
| | |
|---|---|
| Request type | Bug fix + rule change to co-op nights (CR6 unit 4: N5, R1-R3) |
| Scope | `src/net/move_check.gd`, `src/night/night.gd`, `src/night/coop_rules.gd`, `src/house/player.gd` (one state flag), tests, `tools/coop_smoke.gd` |
| Complexity | Moderate |
| Depth | Standard |

## Root cause
- N5: the host runs MoveCheck on every guest PLAYER_STATE, and one failed check sends SNAP_BACK, which respawns the guest **next to the host**. PLAYER_STATE travels unreliable, so packets arrive out of order or twice (dt <= 0 fails the check); a fall drops more than the 1.5 m per-step height cap; the guest's own respawn after a fall looks like a teleport. So ordinary play triggers it often.
- R1/R2: after a catch or a fall, a co-op player wakes next to their partner by design.

## Functional requirements
| ID | Requirement |
|---|---|
| I1 | An out-of-order or repeated guest state (not newer than the last accepted one) is dropped silently, never counted as an impossible move |
| I2 | Falling is not an impossible move: the drop allowed between two states grows with the time between them (up to falling speed); climbing up keeps the 1.5 m cap |
| I3 | A single impossible move is ignored (not applied to the partner body or the Tall One's senses). The guest is corrected only when its moves stay impossible for 1.5 s with none accepted |
| I4 | A correction (SNAP_BACK) puts the guest at **its own** last safe spot (last floor it stood on that is walkable and not over a gap), never next to the host |
| I5 | A fall in co-op wakes the player at their own last safe spot (solo is unchanged: the night's start) |
| I6 | A catch in co-op wakes the player where they were caught, after the same 10 s wait; if that spot is not walkable, at their last safe spot; failing that, the night's start |
| I7 | After any respawn or correction, the player's next states carry a WOKE flag (for 0.6 s); the other side starts a fresh MoveCheck baseline and the partner body jumps there instead of sliding across the map |
| I8 | Everything else in co-op is unchanged: shared keys and door, both-caught loses the night (R4), the Tall One's catch grace after waking |

## Non-functional
- Godot 4.7.2 / GDScript / GUT. No new message kinds: WOKE is a new bit (512) in the existing PLAYER_STATE flags. The game version bump keeps mixed versions apart (HELLO refuses).

## Extensions
Security / Resiliency: off. PBT partial: MoveCheck is pure; a property test that any time-ordered legal walk/fall sequence is accepted (PBT-03 invariant).

## Stages (auto-approved)
Requirements (this) -> Workflow Planning (single unit; skip User Stories, App Design, Units, Functional/NFR/Infra design) -> Code Generation -> Build and Test.
