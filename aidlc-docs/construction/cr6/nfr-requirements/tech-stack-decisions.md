# Tech Stack Decisions - Change Request 6

Everything from the first build stays (Godot 4.7.2, typed GDScript, Forward+ with MetalFX Temporal on Apple Silicon, GUT 9.7.1, the in-project PBT harness, no imported art or audio).

| Need | Choice | Why | Rejected |
|---|---|---|---|
| Networking | `ENetMultiplayerPeer` (built in), 2 channels, one session node sending explicit messages | Built in, UDP, reliable and unreliable channels, works on Mac and Windows; explicit messages are testable and easy to check (application design Q1) | High-level auto-replication (harder to validate); custom UDP (needless work); Steam (account and SDK needed) |
| Serialisation | `var_to_bytes` without objects, plus schema checks per message kind | Compact, no object decoding, simple to validate | JSON (bigger, slower to parse each tick) |
| Router port | Godot `UPNP` class on a background thread | Built in; failure is harmless | Relay or matchmaking server (needs hosting) |
| Monster voice | `DisplayServer.tts_speak` with low pitch and slow rate, plus a synthesised growl through the existing Synth | Uses each system's own voices (macOS speech, Windows SAPI); no assets | Recorded or AI-generated audio (breaks the code-only rule) |
| Multi-floor paths | One `AStarGrid2D` per floor plus a small Dijkstra over link nodes, with leg caching | Proven grid code from the first build; links are few | NavigationServer3D meshes (baking 432 rooms at runtime costs too much) |
| Monster mesh | Lofted procedural tubes via `SurfaceTool` with displacement, Node3D joint skeleton and analytic IK (as the pale body) | Keeps the code-only rule and the CR5 skin shader | Skeleton3D with skinning (more setup for little gain at this distance) |
| Streaming | HouseBuilder queue, time-sliced (2 rooms a frame) | Bounded per-frame cost | Background-thread building (Godot scene tree is not thread-safe) |
| Lag simulation | A dev-only wrapper in NetSession that delays and drops packets on send | Tests NW1 without network tools | System network conditioners (manual, OS-specific) |
