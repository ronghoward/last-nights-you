# Change Request 17 - The Screamer's chase

**Request (2026-12-22)**: "can you make a new level where i need to run from the monster we just created wit boss music and a very long hallway eventualy i will come to a dead end and watch the monster run into the wall revealing a dark void"

**Answers (asked in chat, 2026-12-22)**: when **after night 3** (the Screamer's first night); ending **it falls into the void** (it runs through, the wall crumbles, it falls screaming into the dark, the music cuts out, you wake to the next morning); danger **yes, restart the chase** (caught: jumpscare, the chase starts again); process **auto-approve**.

## Intent analysis
| | |
|---|---|
| Request type | New feature: a scripted chase level between night 3 and its morning |
| Scope | New `src/night/chase.gd`; `src/shell/main.gd` (flow, pause), `src/shell/sound.gd` (boss and silence moods), `src/shell/synth.gd` (boss music), `tools/chase_pilot.*` (new), `tools/autopilot.gd`, tests |
| Complexity | Moderate |
| Depth | Standard |

## Functional requirements
| ID | Requirement |
|---|---|
| C1 | After escaping night 3 in solo play, the Screamer's chase starts instead of the morning. Co-op skips it. |
| C2 | A very long hallway (250 m): tiled and plastered, ribbed every 6 m, numbered doors that never open, ceiling lights (some flicker). |
| C3 | The Screamer starts 10 m behind you, screams, and gives chase. "RUN" is shown. Its pace is just under your sprint and it closes in when it falls behind, so only a steady sprint keeps it off. Stamina does not run out in the chase. |
| C4 | Obstacles: crates that block one half of the hall (swerve), and three low barriers across the whole width (jump). The Screamer runs round crates and leaps barriers. |
| C5 | Boss music: a driving loop (150 bpm, D minor) plays for the whole chase. The danger view and heartbeat rise as it gets close. The lights go out behind it as it passes. |
| C6 | Caught: the Screamer's jumpscare plays, then the chase starts again from the beginning. No lucidity is lost. |
| C7 | The dead end: a brick wall with "WAKE UP" on it, under red light. Reaching it, you are pushed to the side and turned to watch; it charges past you down the other side and through the wall. The bricks fly out into a black void with nothing behind it, the music stops dead, and it falls screaming into the dark. Then the morning. |
| C8 | Pause works during the chase. Gentle Sleep and Reduce flashing apply (jumpscare, no shake). |

## Non-functional
- Built in code from boxes, lights and rigid-body bricks: no new assets. The Screamer is `TallBody` driven directly (no navigation needed).
- A headless pilot (`tools/chase_pilot.tscn`) and the autopilot run it end to end.

## Workflow (auto-approved)
Requirements (this file) -> Code Generation (one unit) -> Build and Test. Stories and design stages skipped: one self-contained scene with a simple hand-off from Main.
