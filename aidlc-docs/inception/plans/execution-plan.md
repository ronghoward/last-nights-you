# Execution Plan

## Detailed Analysis Summary

### Change Impact Assessment
- **User-facing changes**: Yes - a complete new game
- **Structural changes**: Yes - new architecture
- **Data model changes**: Yes - recordings and run saves
- **API changes**: No external APIs
- **NFR impact**: Yes - frame rate, determinism, two platforms

### Risk Assessment
- **Risk Level**: Medium
- **Rollback Complexity**: Easy (greenfield)
- **Testing Complexity**: Moderate

| Risk | Response |
|---|---|
| An unwinnable generated night | Property tests on reachability, scripted playthrough of a whole week |
| The twist is unclear | Day names and colours, routes on the map, contextual hints |
| Six selves feel unfair | Suspicion before waking, farthest-point start, erasing Habit, Gentle Sleep |
| Windows cannot be run on this Mac | Export here, no platform-specific code, flag for a manual check |

## Workflow Visualization

```mermaid
flowchart TD
    Start(["User Request"])
    subgraph INCEPTION["INCEPTION PHASE"]
        WD["Workspace Detection<br/><b>COMPLETED</b>"]
        RE["Reverse Engineering<br/><b>SKIP</b>"]
        RA["Requirements Analysis<br/><b>COMPLETED</b>"]
        US["User Stories<br/><b>COMPLETED</b>"]
        WP["Workflow Planning<br/><b>COMPLETED</b>"]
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
    WD --> RA
    WD -.-> RE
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
    BT --> End(["Complete"])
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
```

**Text alternative**: Workspace Detection, Requirements, User Stories and Workflow Planning are complete. Application Design and Units Generation follow. Each unit then gets Functional Design and Code Generation. NFR stages run once, with the first unit. Build and Test is last.

## Phases to Execute

### INCEPTION PHASE
- [x] Workspace Detection (COMPLETED)
- [x] Reverse Engineering (SKIPPED - greenfield)
- [x] Requirements Analysis (COMPLETED)
- [x] User Stories (COMPLETED)
- [x] Execution Plan (COMPLETED)
- [x] Application Design - EXECUTE
  - **Rationale**: All components are new
- [x] Units Generation - EXECUTE
  - **Rationale**: Several systems with a clear build order

### CONSTRUCTION PHASE
- [x] Functional Design - EXECUTE for every unit
  - **Rationale**: Each unit has rules worth pinning down
- [x] NFR Requirements - EXECUTE once, with unit 1
  - **Rationale**: One executable, so the same NFRs and tech stack apply to every unit
- [x] NFR Design - EXECUTE once, with unit 1
  - **Rationale**: As above
- [x] Infrastructure Design - SKIP
  - **Rationale**: No servers or cloud resources
- [x] Code Generation - EXECUTE (ALWAYS)
- [x] Build and Test - EXECUTE (ALWAYS)

### OPERATIONS PHASE
- [ ] Operations - PLACEHOLDER

## Success Criteria
- **Primary Goal**: A complete, winnable game built around the twist
- **Key Deliverables**: Godot project, tests, macOS and Windows builds
- **Quality Gates**: All tests pass, a scripted player finishes a week, screens reviewed visually
