# Execution Plan - Change Request 6

Inputs: `../requirements/change-request-6.md` (R1-R29, N1-N7, seven approved interpretations), `../user-stories/stories.md` (S19-S50), `../user-stories/personas.md` (adds Host and Guest). The original application design, units and the CR5 code are the baseline: no reverse engineering was needed, because this workflow wrote the code and its design docs.

## Detailed Analysis Summary

### Transformation Scope
- **Transformation type**: architectural. A new networking layer with a host-authoritative world, one unit replaced (echo becomes the Tall One), a new front end (the lobby), and a world model that goes from one level plus decks to three floors over a pit at 4x size.
- **Primary changes**: world generation and building, monster body, brain and senses, player movement and death, game flow (lobby, pads, respawn), save format, and networking.
- **Related components**: GUT tests (echo tests replaced), the autopilot (drives a monster that no longer replays tracks), the closeup render tool, export presets (network permission on macOS), and the README.

### Change Impact Assessment
- **User-facing changes**: Yes. Nearly everything players see, hear and do.
- **Structural changes**: Yes. The world must run on the host and be mirrored on the guest, so the night, player, monster and interactables need a split between authority and presentation.
- **Data model changes**: Yes. Three-floor layout data, gaps, ladders, habit memory in the run save, and a save version bump with an old-save path (S41).
- **API changes**: Yes, internal only. A versioned network message protocol between two game instances. No external services.
- **NFR impact**: Yes. Frame time at 4x map size (N1), network latency and loss (N2), message hygiene (N3), accessibility (N4), and the TTS fallback (N5).

### Component Relationships
```
house  (layout, builder, nav, player, ball pit)   <-- used by everything
  ^
  |
monster (replaces echo: body, brain, senses, memory, voice)
  ^
  |
night  (rules, keys, gaps, respawn, catch, flashlight state, run/save)
  ^
  |
shell  (main, lobby, HUD, screens, settings, sound)
  ^
  |
net    (session, protocol, replication) -- wraps night and player state
```
Text alternative: house is the base. The monster depends on house. Night depends on house and monster. Shell depends on night. The new net layer sits around night and player state so the host's world can be mirrored to the guest.

| Component | Change type | Reason | Priority |
|---|---|---|---|
| house | Major | Floors, pit, ladders, obstacles, 4x size with culling | Critical |
| echo -> monster | Major (replace) | New body, AI, hearing, memory, voice, jumpscare | Critical |
| night | Major | Respawn, co-op catch rules, flashlight, Insight sources, save v-bump | Critical |
| shell | Major | Lobby replaces the title flow; pads; HUD battery; subtitles | Important |
| net (new) | New | Online co-op | Critical |
| tests, autopilot | Major | Echo-based tests and the autopilot rewritten for the Tall One | Important |

### Risk Assessment
- **Risk level**: High
- **Rollback complexity**: Moderate. Work happens on a git branch (`cr6-floors-coop`) with a commit per unit, and `main` keeps the v2.0.1 game.
- **Testing complexity**: Complex. Networking is tested between two instances on this Mac (localhost). A real internet session is a person's check.

| Risk | Response |
|---|---|
| 4x rooms times 3 floors (up to 432 rooms) tanks the frame rate | NFR design: build and light only rooms near players, chunk building over frames, measure with the autopilot against the CR5 baseline |
| Adding networking after the fact means rewriting units | Application design fixes the authority/presentation split and the message protocol first, so house, monster and night are built network-ready even before the net unit |
| "REALLY realistic" is subjective and code-only | Closeup render tool for screenshots during code generation; [P] playtest items; iterate on feedback |
| UPnP or the router blocks hosting | Clear message naming the port to forward; localhost and LAN still work for testing |
| OS text-to-speech differs between Mac and Windows, and its audio cannot be run through Godot effects | Pitch and rate through the TTS API plus a synthesized growl layer; subtitles always (N5) |
| The size of the change | Units are built and committed one at a time, each with passing tests, so the game stays playable between units |

## Workflow Visualization

```mermaid
flowchart TD
    Start(["Change Request 6"])
    subgraph INCEPTION["INCEPTION PHASE"]
        WD["Workspace Detection<br/><b>COMPLETED</b>"]
        RE["Reverse Engineering<br/><b>SKIP</b>"]
        RA["Requirements Analysis<br/><b>COMPLETED</b>"]
        US["User Stories<br/><b>COMPLETED</b>"]
        WP["Workflow Planning<br/><b>IN PROGRESS</b>"]
        AD["Application Design<br/><b>EXECUTE</b>"]
        UG["Units Generation<br/><b>EXECUTE</b>"]
    end
    subgraph CONSTRUCTION["CONSTRUCTION PHASE"]
        FD["Functional Design<br/><b>EXECUTE per unit</b>"]
        NFRA["NFR Requirements<br/><b>EXECUTE once</b>"]
        NFRD["NFR Design<br/><b>EXECUTE once</b>"]
        ID["Infrastructure Design<br/><b>SKIP</b>"]
        CG["Code Generation<br/><b>EXECUTE per unit</b>"]
        BT["Build and Test<br/><b>EXECUTE</b>"]
    end
    Start --> WD
    WD -.-> RE
    WD --> RA
    RA --> US
    US --> WP
    WP --> AD
    AD --> UG
    UG --> FD
    FD --> NFRA
    NFRA --> NFRD
    NFRD --> CG
    NFRD -.-> ID
    CG -->|Next unit| FD
    CG --> BT
    BT --> End(["Playtest"])
    style WD fill:#4CAF50,stroke:#1B5E20,stroke-width:3px,color:#fff
    style RA fill:#4CAF50,stroke:#1B5E20,stroke-width:3px,color:#fff
    style US fill:#4CAF50,stroke:#1B5E20,stroke-width:3px,color:#fff
    style WP fill:#4CAF50,stroke:#1B5E20,stroke-width:3px,color:#fff
    style CG fill:#4CAF50,stroke:#1B5E20,stroke-width:3px,color:#fff
    style BT fill:#4CAF50,stroke:#1B5E20,stroke-width:3px,color:#fff
    style AD fill:#FFA726,stroke:#E65100,stroke-width:3px,stroke-dasharray: 5 5,color:#000
    style UG fill:#FFA726,stroke:#E65100,stroke-width:3px,stroke-dasharray: 5 5,color:#000
    style FD fill:#FFA726,stroke:#E65100,stroke-width:3px,stroke-dasharray: 5 5,color:#000
    style NFRA fill:#FFA726,stroke:#E65100,stroke-width:3px,stroke-dasharray: 5 5,color:#000
    style NFRD fill:#FFA726,stroke:#E65100,stroke-width:3px,stroke-dasharray: 5 5,color:#000
    style RE fill:#BDBDBD,stroke:#424242,stroke-width:2px,stroke-dasharray: 5 5,color:#000
    style ID fill:#BDBDBD,stroke:#424242,stroke-width:2px,stroke-dasharray: 5 5,color:#000
    style Start fill:#CE93D8,stroke:#6A1B9A,stroke-width:3px,color:#000
    style End fill:#CE93D8,stroke:#6A1B9A,stroke-width:3px,color:#000
    linkStyle default stroke:#333,stroke-width:2px
```

**Text alternative**: Workspace Detection, Requirements Analysis and User Stories are complete; Workflow Planning is this step. Reverse Engineering is skipped. Next come Application Design and Units Generation. Then, for each unit, Functional Design and Code Generation. NFR Requirements and NFR Design run once, with the first unit, and cover all units. Infrastructure Design is skipped. Build and Test is last, followed by your playtest.

## Phases to Execute

### INCEPTION PHASE
- [x] Workspace Detection (COMPLETED: brownfield, code from this workflow)
- [x] Reverse Engineering (SKIPPED: the existing design docs describe the code; this workflow wrote both)
- [x] Requirements Analysis (COMPLETED, approved 2026-12-12)
- [x] User Stories (COMPLETED, approved 2026-12-12)
- [x] Execution Plan (IN PROGRESS)
- [ ] Application Design - EXECUTE
  - **Rationale**: New components (lobby, net session and protocol, Tall One brain, senses, memory, voice and meta, flashlight, ladders, pit and respawn) and one removed (echo). Above all, the host-authority split and the message protocol must be designed before any unit is built, so earlier units are network-ready
- [ ] Units Generation - EXECUTE
  - **Rationale**: The change spans every unit and adds a new one. A build order is needed so the game stays playable after each unit
  - **Expected units, to be confirmed there**: 1 house (floors, pit, ladders, obstacles, size and culling, player movement and flashlight), 2 monster (replaces echo), 3 night and shell (lobby, pads, respawn, catch rules, Insight, save v-bump, HUD), 4 net (online co-op)

### CONSTRUCTION PHASE
- [ ] Functional Design - EXECUTE (per unit)
  - **Rationale**: Real business logic in each unit: layout invariants across floors, the hearing model, AI states, habit memory, co-op catch and respawn rules, and the protocol messages
- [ ] NFR Requirements - EXECUTE (once, with unit 1)
  - **Rationale**: New performance pressure (4x map), network latency and loss targets, message hygiene, accessibility and the TTS fallback
- [ ] NFR Design - EXECUTE (once, with unit 1)
  - **Rationale**: Patterns needed: room culling and chunked building, snapshot interpolation, message validation, and the UPnP/port fallback
- [ ] Infrastructure Design - SKIP
  - **Rationale**: A desktop game with no servers or cloud. The host is a player's own computer. Port and UPnP handling is covered in NFR Design, and the macOS network permission in Code Generation
- [ ] Code Generation - EXECUTE (ALWAYS, per unit)
  - **Rationale**: Implementation, with a commit per unit on branch `cr6-floors-coop`
- [ ] Build and Test - EXECUTE (ALWAYS)
  - **Rationale**: GUT suite, autopilot week, two-instance co-op smoke test, closeup renders, macOS and Windows exports

### OPERATIONS PHASE
- [ ] Operations - PLACEHOLDER
  - **Rationale**: A GitHub release (v3.0.0) can follow on request, as for v2.0.1

## Package Change Sequence
1. **house**: everything stands on the world, and the floors and pit change what everyone walks on.
2. **monster**: needs the new world (floors, ladders, noise along routes) and replaces echo, so the game has a threat again.
3. **night and shell**: game rules and flow around the new world and monster. Lobby, respawn, catch rules, save. The solo game is complete after this unit.
4. **net**: co-op on top of a working solo game, using the authority split designed up front.

Each unit ends with GUT passing, a boot check and a commit. The autopilot returns once unit 2 lands.

## Estimated Timeline
- **Stages remaining**: Application Design, Units Generation, then for 4 units Functional Design and Code Generation, NFR Requirements and Design once, then Build and Test. That is about 13 stage gates, each stopping for your approval.
- **Effort**: the largest change so far, probably several sessions. Unit 4 (net) and the monster's realism are the biggest pieces.

## Success Criteria
- **Primary goal**: the game from the sketch. Three floors over a deadly pit, the Tall One hunting you, a confetti lobby, and a friend who can join over the internet.
- **Key deliverables**: updated game code in `src/`, new tests, an updated autopilot, CR6 design docs, and macOS and Windows builds.
- **Quality gates**:
  - GUT suite passes, including the new layout property tests (N7)
  - Autopilot solo week runs to the end with the Tall One
  - Two-instance localhost co-op smoke test passes (join, shared key, respawn next to partner, disconnect)
  - Frame time near the CR5 baseline (N1)
  - Closeup renders of the Tall One reviewed before you playtest
- **Still for a person**: realism and scare, a real internet co-op session, the Windows build, and a gamepad.

## Extension Compliance
- Security Baseline: disabled (N/A); N3 network hygiene is carried as a requirement.
- Resiliency Baseline: disabled (N/A).
- Property-based testing (partial): compliant. PBT targets are named for Functional Design (layout invariants, memory and protocol round-trips).
