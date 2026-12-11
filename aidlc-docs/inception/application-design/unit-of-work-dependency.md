# Unit Dependencies

| Unit | house | echo | night | shell |
|---|---|---|---|---|
| **house** | - | | | |
| **echo** | uses | - | | |
| **night** | uses | uses | - | uses Sound, Hud |
| **shell** | uses | uses | uses | - |

Build order: house, echo, night, shell. Sound and the HUD are created with the shell unit and called from the night unit, the one two-way link. It is acceptable because they ship together.
