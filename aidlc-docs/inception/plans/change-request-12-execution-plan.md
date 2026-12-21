# Execution Plan - CR12 The waterpark

## Detailed Analysis Summary

### Transformation Scope
- **Transformation Type**: Single feature addition within existing units (no architectural transformation)
- **Primary Changes**: Add a map-kind system (ball-pit vs waterpark) to `HouseLayout` generation, `HouseBuilder` looks/render, and `Night` void/effects/text
- **Related Components**: house (`house_layout.gd`, `house_builder.gd`, `furniture_models.gd`, `pit_shaft.gd`, `ball_pit.gd`, `ball_spray.gd`), night (`night.gd`)

### Change Impact Assessment
- **User-facing changes**: Yes - a whole new map (abandoned waterpark with giant spiral tube slides) on even nights
- **Structural changes**: No - stays within existing units; adds a second look table and new furniture kinds
- **Data model changes**: Yes - `HouseLayout` gains a map kind; new furniture piece kinds (spiral slide, scaffolding, rusted stairs)
- **API changes**: No external APIs; internal `generate()`/`build()` paths gain a kind argument derived from the night number
- **NFR impact**: Yes (minor) - slide geometry must batch and stream like existing furniture; GPU performance work stays parked

### Component Relationships
- **Primary**: `house_layout.gd` - map kind, waterpark furniture placement, per-kind furnish rules
- **Direct dependents**: `house_builder.gd` (waterpark look table, slide/scaffolding meshes, dark-water void look), `night.gd` (map choice at setup/coop_spawns, ball-vs-water effects, hint/opening text)
- **Unchanged**: `nav_graph.gd` (map-agnostic - slides are decorative, navigation reuses LADDER/NET/RAMP), monster, net, shell, player fall/kill mechanics

### Risk Assessment
- **Risk Level**: Medium - touches the core generation/render path shared with the ball-pit
- **Rollback Complexity**: Easy - single branch `cr12-waterpark`; the ball-pit path stays behind the kind flag
- **Testing Complexity**: Moderate - new PBT tests for waterpark validity plus the full GUT suite plus autopilot

| Risk | Response |
|---|---|
| Ball-pit regressions | Kind defaults to ball-pit; existing GUT suite must stay green unchanged |
| Unwinnable waterpark night | PBT-03: validity, navigability, keys reachable across even-night seeds |
| Slide geometry frame cost | Slides batched and streamed like existing furniture; GPU notes remain parked |
| Co-op map mismatch | `coop_spawns` derives the kind from the same night number as `setup()` |

## Workflow Visualization

```mermaid
flowchart TD
    Start(["User Request"])
    subgraph INCEPTION["INCEPTION PHASE"]
        WD["Workspace Detection<br/><b>COMPLETED</b>"]
        RE["Reverse Engineering<br/><b>SKIP</b>"]
        RA["Requirements Analysis<br/><b>COMPLETED</b>"]
        US["User Stories<br/><b>SKIP</b>"]
        WP["Workflow Planning<br/><b>COMPLETED</b>"]
        AD["Application Design<br/><b>EXECUTE</b>"]
        UG["Units Generation<br/><b>SKIP</b>"]
    end
    subgraph CONSTRUCTION["CONSTRUCTION PHASE"]
        FD["Functional Design<br/><b>EXECUTE</b>"]
        NFRA["NFR Requirements<br/><b>SKIP</b>"]
        NFRD["NFR Design<br/><b>SKIP</b>"]
        ID["Infrastructure Design<br/><b>SKIP</b>"]
        CG["Code Generation<br/><b>EXECUTE</b>"]
        BT["Build and Test<br/><b>EXECUTE</b>"]
    end
    Start --> WD
    WD -.-> RE
    WD --> RA
    RA -.-> US
    RA --> WP
    WP --> AD
    AD -.-> UG
    AD --> FD
    FD -.-> NFRA
    FD -.-> ID
    FD --> CG
    CG --> BT
    BT --> End(["Complete"])
    style WD fill:#4CAF50,stroke:#1B5E20,stroke-width:3px,color:#fff
    style RA fill:#4CAF50,stroke:#1B5E20,stroke-width:3px,color:#fff
    style WP fill:#4CAF50,stroke:#1B5E20,stroke-width:3px,color:#fff
    style CG fill:#4CAF50,stroke:#1B5E20,stroke-width:3px,color:#fff
    style BT fill:#4CAF50,stroke:#1B5E20,stroke-width:3px,color:#fff
    style AD fill:#FFA726,stroke:#E65100,stroke-width:3px,stroke-dasharray: 5 5,color:#000
    style FD fill:#FFA726,stroke:#E65100,stroke-width:3px,stroke-dasharray: 5 5,color:#000
    style RE fill:#BDBDBD,stroke:#424242,stroke-width:2px,stroke-dasharray: 5 5,color:#000
    style US fill:#BDBDBD,stroke:#424242,stroke-width:2px,stroke-dasharray: 5 5,color:#000
    style UG fill:#BDBDBD,stroke:#424242,stroke-width:2px,stroke-dasharray: 5 5,color:#000
    style NFRA fill:#BDBDBD,stroke:#424242,stroke-width:2px,stroke-dasharray: 5 5,color:#000
    style NFRD fill:#BDBDBD,stroke:#424242,stroke-width:2px,stroke-dasharray: 5 5,color:#000
    style ID fill:#BDBDBD,stroke:#424242,stroke-width:2px,stroke-dasharray: 5 5,color:#000
    style Start fill:#CE93D8,stroke:#6A1B9A,stroke-width:3px,color:#000
    style End fill:#CE93D8,stroke:#6A1B9A,stroke-width:3px,color:#000
```

**Text alternative**: Workspace Detection, Requirements Analysis and Workflow Planning are complete. Reverse Engineering, User Stories and Units Generation are skipped. Application Design executes next, then Functional Design, Code Generation and Build and Test for the single waterpark unit. NFR and Infrastructure stages are skipped.

## Phases to Execute

### INCEPTION PHASE
- [x] Workspace Detection (COMPLETED)
- [x] Reverse Engineering (SKIPPED - the codebase is understood from CR2-CR11 work; no new artifacts needed)
- [x] Requirements Analysis (COMPLETED - `inception/requirements/change-request-12.md`, W1-W9, auto-approved)
- [ ] User Stories - SKIP
  - **Rationale**: W1-W9 already carry the user-facing acceptance criteria; one map addition with no multi-persona or collaboration complexity; the established CR pattern uses requirements docs directly.
- [x] Workflow Planning (this document)
- [ ] Application Design - EXECUTE
  - **Rationale**: New business rules need definition - map-kind selection, the waterpark look table, slide/scaffolding furniture, the dark-water void, and text variants.
- [ ] Units Generation - SKIP
  - **Rationale**: One cohesive unit ("waterpark"); changes stay within the existing house and night units; decomposition adds no value.

### CONSTRUCTION PHASE
- [ ] Functional Design - EXECUTE (unit: waterpark)
  - **Rationale**: New business rules - map selection by night, waterpark furnish rules, void handling, co-op parity.
- [ ] NFR Requirements - SKIP
  - **Rationale**: No new NFR categories; same engine and rendering approach; slide geometry follows the existing streaming/batching pattern; GPU performance work is parked.
- [ ] NFR Design - SKIP (follows NFR Requirements skip)
- [ ] Infrastructure Design - SKIP (no servers)
- [ ] Code Generation - EXECUTE (ALWAYS)
  - **Rationale**: Implementation planning and code generation needed.
- [ ] Build and Test - EXECUTE (ALWAYS)
  - **Rationale**: Build, GUT suite, PBT tests, autopilot and co-op smoke needed.

### OPERATIONS PHASE
- [ ] Operations - PLACEHOLDER

## Unit of Work
Single unit: **waterpark** - the map-kind system spanning `house_layout.gd`, `house_builder.gd`, `furniture_models.gd`, `pit_shaft.gd`, `night.gd`, plus tests and a night-jump tool.

## How to test the waterpark (answers "can i test the new map")
- **Play**: start a New Week; night 1 = ball-pit, night 2 = waterpark (odd = ball-pit, even = waterpark).
- **Direct jump**: a small tool scene will be added so night 2 can be launched without playing night 1 (pattern: the existing autopilot `from=N`).
- **Autopilot**: `godot --headless --path . res://tools/autopilot.tscn -- seed=35 nights=7 from=2`.
- **Tests**: `godot --headless --path . -s addons/gut/gut_cmdln.gd` (run `--import` first if new `class_name` files are added).

## Estimated Timeline
- **Total Phases**: 4 execute (Application Design, Functional Design, Code Generation, Build and Test)
- **Estimated Duration**: one build session under auto-approve

## Success Criteria
- **Primary Goal**: an abandoned waterpark map on even nights, matching the reference image (giant spiral tube slides in blue/yellow/orange, dark industrial interior, scaffolding, cobwebs, grime, dim flashlight lighting), playable end to end.
- **Key Deliverables**: map-kind generation; waterpark look table; slide/scaffolding furniture; dark-water void; waterpark text variants; night-jump test tool; PBT tests for waterpark validity.
- **Quality Gates**:
  - Ball-pit unchanged - the existing GUT suite stays green without modification
  - Waterpark nights valid, navigable, keys reachable (PBT-03)
  - Co-op spawns match the host map kind
  - GUT suite green, autopilot wins from night 2, coop_smoke passes
  - Never-commit files (`claude-qwen4.sh`, `kill-ollama.sh`, `claude-qwen4-omlx.sh`) stay out of any commit