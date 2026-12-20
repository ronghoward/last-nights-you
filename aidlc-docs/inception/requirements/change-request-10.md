# Change Request 10 - The grinning monster, with real movement

**Request (2026-12-20)**: "Can you now replace the monster in the game with this one. We also want to have realistic animations so it looks like he's really walking around and doing monster like activities"

**Answers (asked in chat, 2026-12-20)**: **auto-approve**; activities: sniff and search, peek and look around, twitch and stretch, scratch walls and furniture, "In addition to the above he should roar and grab us when he catches us"; chase style: **mix of both** (sprints upright, drops to all fours when he closes in).

## Intent analysis
| | |
|---|---|
| Request type | Enhancement: new monster body and animation |
| Scope | `src/monster/` (body, catch sequence, idle acts), `src/shell/synth.gd` (new sounds), `src/night/night.gd` and `src/net/protocol.gd` (the co-op guest sees the same pose), tests, viewer |
| Complexity | Moderate to complex |
| Depth | Standard |

## Functional requirements
| ID | Requirement |
|---|---|
| G1 | The Tall One's body is the Blender model (`src/monster/model/monster.glb`: skinned mesh, 51 bones). Its source and concept art stay in `art/monster-3d/` |
| G2 | Feet, and hands when they carry weight, are planted: they stay where they land and lift to step, at any speed and while turning. No sliding |
| G3 | Distinct movement: roaming walk, low stalk, upright sprint, all-fours gallop, crawl in ducts, hand-over-hand climb, drop, landing crouch, hideout check |
| G4 | A chase starts as an upright sprint and drops to all fours once he is close to the target, and stays down until the chase ends |
| G5 | Idle acts when he pauses while roaming, listening or searching: sniff and search, peek, twitch, stretch, and scratch when a wall is in reach. Noticing a player ends the act at once |
| G6 | Passing close to a wall, he trails the claws of that hand along it |
| G7 | On a catch his hands grab you, he pulls you to his face, the jaw opens wide and he roars. Gentle Sleep stays slower and quieter with no lunge; Reduce flashing keeps no flash and no shake |
| G8 | The co-op guest sees the same stance and act as the host |
| G9 | His rules are unchanged: speeds, senses, catching, routes. His eye height for sight never falls below 1.7 m in the open, so running on all fours does not blind him |
| G10 | (Added 2026-12-20: "make the monster crawl in the vents with you when it sees you insted of just killin you") If he sees you go into a vent he crawls in after you, at your crawl speed. He can only catch you by reaching you inside the duct, or at the grate once you have lain there 1.5 s; never through the metal. Crawl out of the other end and he comes out behind you. If he did not see you go in, he does not know |

## Non-functional
- Godot 4.7.2 / GDScript / GUT. The public face of `TallBody` (`stance`, `mouth`, `focus_point`, `moved`, `head_position()`) is kept.
- Plain graphics use the model's automatic lower levels of detail.

## Extensions
Security / Resiliency: off. PBT partial: limb reach is pure; a property test that any target gives joints at bone length (PBT-03 invariant).

## Stages (auto-approved)
Requirements (this) -> Workflow Planning (single unit; User Stories, App Design, Units, Functional/NFR/Infra design skipped) -> Code Generation -> Build and Test.
