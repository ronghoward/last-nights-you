# Business Rules - Unit 3: game (CR6)

Rule IDs are cited by the tests and the story check.

## I - Insight (S35, interpretation 3)
| ID | Rule |
|---|---|
| I1 | Insight comes from three sources: escaping a night (+4), each key dug out (+1), and time spent near the Tall One unseen (+1 per 30 s, capped at 150 s per night, so at most +5) |
| I2 | "Near and unseen" means within 8 m of the Tall One while it does not see the player (its sight rules V1-V3). Hiding does not count as being near |
| I3 | The unseen-near seconds only count while the Tall One is present and the night is not over |
| I4 | Insight never goes below zero; a night with no escape still banks keys and unseen time |
| I5 | The Habits shop is unchanged: offers, costs, one purchase per habit per morning, HEAVY_SLEEPER adds a Lucidity |

## S - Saves (S41, the save constraint)
| ID | Rule |
|---|---|
| S1 | A save file whose version is below the current VERSION is an old version: it is never decoded into a run |
| S2 | An old version shows "this week was from an older version" once, on the lobby screen, then the week starts fresh from the pad; the old file is replaced by the new week's save |
| S3 | A damaged file (bad digest, bad data, wrong shape) stays silently ignored, exactly as today: no run, no message |
| S4 | Old-version and damaged handling never crash the game; the lobby is always reachable |
| S5 | Encode and decode round-trip: a run encoded by v5 decodes back to the same run |

## P - Pads (S40, R23)
| ID | Rule |
|---|---|
| P1 | Standing on the Solo pad starts a 3-second countdown with a ticking sound |
| P2 | Stepping off cancels the countdown |
| P3 | At the end: a confetti burst, then the night starts - the saved week continues when one exists and is not old or damaged, otherwise a new week begins |
| P4 | Continuing a saved week goes straight into the night; the morning screen is not shown (nothing was bought since the last save) |
| P5 | The Co-op pad, until unit 4, shows "Co-op is not open yet" when stepped on |
| P6 | A pad's countdown and burst work for any pad; unit 4 reuses them for the Co-op pad |

## L - Lobby (S39, R22, MW4)
| ID | Rule |
|---|---|
| L1 | The game boots straight into the lobby; there is no title menu |
| L2 | The lobby is a cube-shaped room with confetti on the floor; confetti scatters when the player walks or jumps through it |
| L3 | The title text, the Settings and Quit options, and lights and decorations are part of the room |
| L4 | Esc opens the usual menu (pause), where Settings and Save and quit live; quitting from the lobby saves the run first if one exists |
| L5 | The profile record (best nights, weeks completed) shows in the lobby where the title screen showed it |
| L6 | Lobby messages: up to 3 at boot, from last session's meta notices and memory facts, shown on a board on the wall |
| L7 | When a lobby message appears, the screen glitches briefly; with Reduce flashing on, no glitch |
| L8 | The confetti burst, the pad countdown and the stands exist in unit 3 for the solo flow; unit 4 adds the partner and the Host/Join panel |

## C - Co-op hooks (pure rules for unit 4; R25-R29 behaviour arrives there)
| ID | Rule |
|---|---|
| C1 | Night has a `mode` (SOLO, HOST, GUEST); unit 3 uses SOLO only |
| C2 | `CoopRules.respawn_point`: a caught player respawns next to their partner if the partner is alive, otherwise at the night's start |
| C3 | `CoopRules.is_night_lost`: the night is lost only when every player is caught at once |
| C4 | `CAUGHT_RESPAWN` is 10 seconds |
| C5 | CoopRules is pure: no nodes, no network, no globals; tested on its own |

## F - Fall and catch story rules (S25, S36)
| ID | Rule |
|---|---|
| F1 | Falling below the kill depth: short fall, fade to black, "You fell" sting, respawn at the night's start after a 1.5 s pause (unit 1's rule; unit 3 checks it feeds the stats) |
| F2 | Keys already dug up stay dug up after a death (unchanged) |
| F3 | Deaths count in `NightStats.deaths` and in the end-of-week stats (unchanged behaviour, now through NightStats) |
| F4 | Being caught in solo: the jumpscare plays, one Lucidity is lost, the night ends as it does today (S36); no rule change, checked by the story map |
| F5 | The catch grace after a respawn (TallOne.GRACE) is unchanged |

## M - Night modes (MD hooks)
| ID | Rule |
|---|---|
| M1 | `Night.setup(run, mode)`; SOLO builds the world as today |
| M2 | In HOST and GUEST the same setup runs; only the input and sync differ, which unit 4 adds. Unit 3 asserts SOLO is the only mode that plays |
| M3 | `escaped` and `caught` signals keep their meaning; their payloads move to NightStats where the design says so |

## G - General
| ID | Rule |
|---|---|
| G1 | No new settings beyond the co-op port (default 24567), which Settings gains now and unit 4 uses |
| G2 | The autopilot keeps working: it drives Main directly, so the lobby flow must not break it |
| G3 | Nothing in this unit touches the network; unit 4 owns `src/net/` |