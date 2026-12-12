# Unit Dependencies

| Unit | house | echo | night | shell |
|---|---|---|---|---|
| **house** | - | | | |
| **echo** | uses | - | | |
| **night** | uses | uses | - | uses Sound, Hud |
| **shell** | uses | uses | uses | - |

Build order: house, echo, night, shell. Sound and the HUD are created with the shell unit and called from the night unit, the one two-way link. It is acceptable because they ship together.

---

# Change Request 6 - Unit dependencies

| Unit | world | monster | game | co-op |
|---|---|---|---|---|
| **world** | - | | | |
| **monster** | uses (NavGraph, Player noise, Ladder, Flashlight beam) | - | | |
| **game** | uses | uses (TallOne, HabitMemory, MetaWatcher, Jumpscare) | - | |
| **co-op** | uses (Player state, PersonBody) | uses (TallOne snapshots) | uses (Night interface, Lobby, Pad, Main) | - |

**Build order**: world, then monster, then game, then co-op. Each unit uses only earlier units, so each passes its own tests before the next starts.

Accepted cross-unit touches, both downward:
- Unit 1 edits Night (removing echo wiring) and Hud (battery). These files belong to the game unit's area, but the edits are small and required to keep the game booting.
- Unit 2 adds the monster to Night in SOLO form. Unit 3 later refactors Night into its three modes without changing the monster's interface.

Boundary check: no unit needs code from a later unit to pass its own tests. CoopRules (unit 3) is pure rules with tests; its use with two real players arrives in unit 4. MetaWatcher (unit 2) produces lobby messages that unit 3 displays: unit 2 tests the messages, unit 3 tests their display.
