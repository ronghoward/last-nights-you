# Unit of Work Plan - Change Request 6

Inputs: the approved CR6 application design (`../application-design/`), stories S19-S50, and the execution plan's expected units. This is a monolith (one Godot project), so units are logical modules built and committed in order, not separately deployed services.

## Questions
Fill in each `[Answer]:` with a letter, or say "use your recommendations".

## Question 1
How should the work be split into units?

A) Four units, in order: **1 world** (floors, pit, ladders, obstacles, size, player movement and flashlight, partner body), **2 monster** (the Tall One, all of it), **3 game** (night rules, respawn, catches, Insight, save v3, lobby and pads, HUD), **4 co-op** (net session, protocol, sync, host and join panel) (Recommended)

B) Five units: as A, but split the lobby and HUD (shell) from the night rules

C) Three units: world, monster, and everything else including co-op

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("use recommendations")

## Question 2
Unit 1 changes rooms to three floors, which breaks the old past selves (they only know one level). What happens between unit 1 and unit 2?

A) Unit 1 removes the past selves straight away. The game is playable but has no monster until unit 2 lands (Recommended: no throwaway work)

B) Unit 1 also patches the past selves to work on floors, so there is still a threat, then unit 2 replaces them anyway

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("use recommendations")

## Question 3
How should finished units reach the main game?

A) Commit each unit on branch `cr6-floors-coop`, and merge into `main` only after Build and Test and your playtest. `main` stays v2.0.1 until then (Recommended)

B) Merge each unit into `main` as it finishes

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("use recommendations")

## Question 4
Do you want to try the game between units?

A) Yes. After each unit I launch the game for you to try (optional; you can say "skip" and continue) (Recommended)

B) No. Only at the end

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("use recommendations")

## Question 5
Which unit should the lobby belong to?

A) Unit 3 (game), so the lobby, pads and solo start work before co-op exists. Unit 4 then wires up the Co-op pad (Recommended)

B) Unit 4 (co-op), all lobby work together

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("use recommendations")

## Generation checklist (after answers and approval)
- [x] 1. `unit-of-work.md`: CR6 section with each unit's contents, folders and "done when"
- [x] 2. `unit-of-work-dependency.md`: CR6 dependency matrix and build order
- [x] 3. `unit-of-work-story-map.md`: every story S19-S50 assigned to exactly one unit
- [x] 4. Code organisation: CR6 folder and test layout (brownfield: the existing structure, extended)
- [x] 5. Validate boundaries: no unit needs code from a later unit to pass its own tests
- [x] 6. Update `aidlc-state.md` and `audit.md`
