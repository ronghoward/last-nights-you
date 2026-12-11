# Echo - Business Rules

| ID | Rule |
|---|---|
| E-1 | Pauses longer than 4 s are trimmed, or 10 s while hiding |
| E-2 | Sight reaches 7.5 m within 45 degrees of facing and needs a clear line. +2 m if the self carries a lantern, +3 m if the player does, x0.6 if the player is crouching |
| E-3 | Suspicion from sight: 1.1 per second close up, falling to 0.25 at the limit |
| E-4 | Noise is heard within its radius, or 60% of it without a clear line, adding 0.7 per second close up, falling to 0.2 |
| E-5 | Suspicion fades at 0.3 per second. At 0.4 a self stirs. At 1.0 it wakes |
| E-6 | Within 1.1 m of a visible player, a self wakes almost at once |
| E-7 | On waking, a self stands startled for 1.2 s and cannot catch. It then chases at 3.5 m/s, tiring after 5 s to 65% speed at 9 s, slower than walking. It gives up after 2 s without sight, then searches for 3 s |
| E-8 | A chasing self within 0.85 m catches the player |
| E-9 | Hiding within 1 s of being seen by a chaser does not work: it reaches into the hideout |
| E-10 | Shadowing: 0.8 to 6 m behind, clear line, self asleep and not hiding |
| E-11 | The alarm multiplies sight and hearing by 1.25 |
| E-12 | Gentle Sleep: chase speed x0.8, suspicion x0.65 |

## Tuning history
The first values (chase 4.4 m/s without tiring, no startle, suspicion 2.2 to 0.55) were changed after scripted playthroughs. A self walking backwards could bump, wake and catch the player within a tenth of a second, and no week was won in 24 attempts at Standard. With the values above the same scripted player won 4 of 24. They were eased again for change request 2, after which it won 23 of 24.
