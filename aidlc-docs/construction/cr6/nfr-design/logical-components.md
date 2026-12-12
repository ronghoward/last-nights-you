# Logical Components - Change Request 6

| Component | Lives in | Responsibility |
|---|---|---|
| BuildQueue | HouseBuilder | Wanted set from player positions, priority by distance, 2 builds and 2 frees per frame |
| PathCache | NavGraph | Grid-leg lengths between link nodes, cleared per night |
| FrameReport | tools/autopilot | Median, 99th percentile and worst frame time, load time, stuck count, memory |
| Interpolator | src/net | Timed snapshot buffer, 100 ms behind, 150 ms extrapolation cap |
| MoveCheck | src/net | Speed, height-change and wall checks on guest moves |
| RateLimiter | NetSession | Per-kind token buckets |
| InvalidBudget | NetSession | Counts rejected packets; 20 in 10 s disconnects |
| JoinGate | NetSession and CoopPanel | Holds a handshaken guest until the host allows or denies (30 s) |
| LagSimulator | NetSession (dev only) | Delays and drops outgoing packets for tests |
| TtsAdapter | Voice | Wraps DisplayServer TTS, detects no voice, applies pitch, rate and volume |

No queues, caches or services outside the game process; no servers.
