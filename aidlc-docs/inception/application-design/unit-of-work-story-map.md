# Story Map

| Unit | Stories |
|---|---|
| house | S3, S4 |
| echo | S6, S9, S10, S11 |
| night | S5, S7, S12, S13, S14, S15 |
| shell | S1, S2, S8, S16, S17, S18 |

All 18 stories are assigned exactly once.

---

# Change Request 6 - Story map

| Unit | Stories |
|---|---|
| 1 world | S19, S20, S21, S22, S23, S24, S37, S38 |
| 2 monster | S26, S27, S28, S29, S30, S31, S32, S33, S34 |
| 3 game | S25, S35, S36, S39, S40, S41 |
| 4 co-op | S42, S43, S44, S45, S46, S47, S48, S49, S50 |

All 32 stories (S19-S50) are assigned exactly once (8 + 9 + 6 + 9 = 32).

Notes:
- **S25** (fall and come back) is owned by unit 3, because keys staying found and the death stats are game rules. Unit 1 already gives a plain respawn at the start, so the world can be played.
- **S33** (knows it's a game) is owned by unit 2; the lobby showing its messages is checked again in unit 3 (S39).
- **S29**'s co-op target choice and **S32**'s voice on the guest are checked again in unit 4's smoke test.
