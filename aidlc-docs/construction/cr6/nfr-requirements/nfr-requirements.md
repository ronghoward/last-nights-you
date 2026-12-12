# NFR Requirements - Change Request 6 (all units)

Answers (NFR plan, all A): keep post-performance-pass smoothness; nights load in under 3 s; the host approves each join; automated co-op tests with a lag and loss simulator; Mac and Windows both ways.
Reference machine: Apple M5 Max, 1600x900 window, Detailed graphics on, MetalFX Temporal (as measured after commit df56cb4).

## P - Performance
| ID | Requirement | Verified by |
|---|---|---|
| P1 | Median frame time 13.5 ms or less (about 75 fps) on the reference machine during an autopilot night, with the 4x house and the monster awake | Autopilot frame report (median, 99th percentile, worst) |
| P2 | No frame over 50 ms after the first 3 s of a night, including when rooms stream in or out | Autopilot worst-frame report |
| P3 | Night load: from the pad or the morning to playing in under 3 s (layout as data for all 432 rooms, NavGraph, first rooms built) | Timed in the autopilot and a GUT scene test |
| P4 | Layout generation for 3 x 12 x 12 rooms with every check: under 400 ms; NavGraph build: under 500 ms | GUT timing test (warning threshold) |
| P5 | Monster tick (senses, brain, re-plan amortised): under 1.5 ms average; cross-floor path queries cached; at most one full re-plan per 0.25 s | Profiler sample in the autopilot |
| P6 | Built rooms at once: about 25 to 45 per player (S1 streaming); memory under 2.5 GB for the game | Autopilot memory print |
| P7 | Detailed graphics off keeps the existing fallback (no SDFGI, SSR, volumetrics, DOF, physics balls) and a plain monster mesh | Settings test |

## NW - Network
| ID | Requirement | Verified by |
|---|---|---|
| NW1 | Smooth with 150 ms round-trip and 2% packet loss: partner and monster shown through a 100 ms interpolation buffer, no visible teleports in normal play | Lag-simulator smoke test (dev builds) |
| NW2 | Bandwidth under 64 kbit/s each way (player state 30 Hz, monster 20 Hz, events) | Smoke test byte counters |
| NW3 | Connection attempt times out after 10 s with a clear message; silence for 8 s during play counts as a disconnect | Smoke test |
| NW4 | Guest-reported moves are checked (MoveCheck); a rejected move snaps the guest back within 200 ms | Unit test plus smoke test |
| NW5 | Interoperable both ways between macOS and Windows builds of the same version | Person check (two real computers) |

## SE - Security (network hygiene; the Security Baseline extension stays disabled)
| ID | Requirement | Verified by |
|---|---|---|
| SE1 | **Join approval**: after the handshake the host is asked "Someone wants to join - Allow / Deny" (30 s timeout = Deny). Nothing about the host's world is sent before Allow | Smoke test |
| SE2 | One guest at most; later attempts are refused (full) | Smoke test |
| SE3 | Every packet is size-checked (512 bytes max) and schema-checked before use; objects are never decoded; unknown or malformed messages are dropped and counted; 20 invalid packets in 10 s disconnects the guest | Protocol unit tests and PBT round-trip |
| SE4 | Per-kind rate limits (for example 40 player states a second); excess is dropped | Unit test |
| SE5 | No file names, paths, scripts or resources are ever sent or loaded from the network | Code review against the protocol table |
| SE6 | The monster reads nothing outside the game's own data and its settings (MW5); no OS user name | Code review; LineBook slot test |

## R - Reliability
| ID | Requirement | Verified by |
|---|---|---|
| R1 | Saves: v3, under 2 MB with a full week of memory; written atomically (temporary file and rename, as now); a damaged or old save never crashes the game | Store and SaveCodec tests with damaged data |
| R2 | Monster never stuck (SP5); the never-stuck rule is exercised in the autopilot | Autopilot stuck counter is 0 |
| R3 | Text-to-speech missing or failing: subtitles and growl still play, no error | Unit test with TTS disabled |
| R4 | UPnP failure or timeout (5 s, background thread) never blocks the game; the port message is shown | Smoke test with UPnP disabled |
| R5 | Disconnects at any moment (lobby, night, morning) leave both games in a usable state (host continues, guest returns to the lobby) | Smoke test kills each side at each phase |

## U - Usability and accessibility
| ID | Requirement | Verified by |
|---|---|---|
| U1 | Subtitles for every monster line; readable size and contrast | Scene test, person check |
| U2 | Gentle Sleep softens the voice, the jumpscare and the speed; Reduce flashing removes shake, flash and glitch flashing | Scene tests |
| U3 | Clear co-op messages: your address and port, whether the port opened, how to forward it, why a join failed (timeout, refused, version, denied) | CoopPanel tests |
| U4 | The macOS and Windows firewall prompts on first host are expected and explained in the README | Person check |

## MT - Maintainability and testability
| ID | Requirement | Verified by |
|---|---|---|
| MT1 | GUT suite green after every unit; echo tests replaced by world and monster tests | GUT |
| MT2 | Property tests (PBT-02, 03, 07, 08, 09): layout invariants I1-I7, battery bounds, HabitMemory and save round-trips, Protocol encode and decode round-trips, with domain generators and shrinking | GUT with the prop harness |
| MT3 | Autopilot plays a solo night per unit from unit 2 on, reporting frames, stuck count, catches and escapes | Tool run |
| MT4 | `tools/coop_smoke` runs two headless instances over localhost, with an optional lag and loss simulator (dev builds only, never in exports) | Tool run |
| MT5 | Rules stay node-free and deterministic for a seed | Existing principle, PBT |
