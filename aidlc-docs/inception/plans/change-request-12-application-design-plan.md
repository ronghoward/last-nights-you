# Application Design Plan - CR12 The waterpark

**Approval mode**: auto-approve (AI answers design questions and approves; user said merge/push/release still need their word)
**Status**: COMPLETE - all steps checked, all [Answer]: tags filled

## Design scope
A map-kind system so the game generates either the ball-pit house (unchanged) or an abandoned waterpark (new), chosen by night number. The waterpark reuses the room grid, navigation, monster, co-op, keys and the waking door; it gets its own look table, furniture kinds (giant spiral tube slides, scaffolding, rusted stairs), a dark-water void and its own flavour text.

## Steps
- [x] Analyze requirements W1-W9 and the extension-point analysis (house_builder.gd, night.gd, void, nav_graph.gd)
- [x] Design map-kind selection (single source of truth)
- [x] Design waterpark looks and furniture
- [x] Design the dark-water void
- [x] Design Night orchestration, text variants and co-op parity
- [x] Design the night-jump test tool
- [x] Design the test strategy (PBT-03)
- [x] Generate `application-design/components.md`
- [x] Generate `application-design/component-methods.md`
- [x] Generate `application-design/services.md`
- [x] Generate `application-design/component-dependency.md`
- [x] Generate `application-design/application-design.md` (consolidated)
- [x] Validate design completeness and consistency

## Design questions and answers

**Q1**: How is the map kind chosen, and where does the decision live?
[Answer]: Derived from the night number inside `HouseLayout.generate(seed, night)` - odd nights = ball-pit, even nights = waterpark (requirement W2). `HouseLayout` stores a `kind` field; everything downstream reads `layout.kind`. `Night.setup()` and `coop_spawns()` already pass the night number, so host and guest agree without a new parameter. Single source of truth, no second switch to keep in sync.

**Q2**: Where does the waterpark look live?
[Answer]: A second look table `WATERPARK_LOOKS` in `HouseBuilder`, keyed by the same nine theme names, with grimy industrial wall/tint/lamp colours and dark-water entries where the ball-pit has ball colours. One accessor `HouseBuilder.looks_for(layout)` replaces the three direct `LOOKS` consumers (house_builder.gd room build, night.gd hideouts, night.gd `_balls_at`).

**Q3**: Are the spiral slides rideable navigation links?
[Answer]: No. Slides are decorative centrepiece furniture; navigation keeps reusing LADDER/NET/RAMP, so `NavGraph` stays untouched (the analysis confirmed it is map-agnostic apart from a hypothetical new link kind). This keeps CR12 small and testable.

**Q4**: What is the waterpark void?
[Answer]: Dark water. The existing `ball_sea.gdshader` is reused with a dark-water palette baked from the `WATERPARK_LOOKS` entries, so the horizon and the surface seen through floor holes become black-green water. `BallPit` and `BallSpray` are skipped on waterpark nights; `PitShaft` is kept (it is already industrial) with a darkened bottom. The fall/kill path (`player.gd`, `night.gd _on_died`) needs no logic change - only cosmetic strings.

**Q5**: How can the user test night 2 without playing night 1?
[Answer]: A small tool scene `tools/night_jump.tscn` that boots `Night` directly at a command-line `night=N` (pattern: the existing autopilot `from=N`). Plus the normal path: New Week, night 2.

**Q6**: What text changes?
[Answer]: Waterpark variants of `SIGNS` (wall signs), `OPENINGS` (night flavour text) and the key hints ("buried in the balls" becomes waterpark wording), all keyed by `layout.kind`. The death string stays generic.

## Mandatory artifacts
- [x] components.md - component definitions and responsibilities
- [x] component-methods.md - method signatures (business rules detailed in Functional Design)
- [x] services.md - service definitions and orchestration (no new services; Night orchestrates)
- [x] component-dependency.md - dependency matrix and communication patterns
- [x] application-design.md - consolidated doc
- [x] Validated completeness and consistency