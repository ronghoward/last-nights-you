# Application Design Plan

## Questions
### Question 1
How should game rules relate to the Godot scene tree?

A) Rules in plain RefCounted classes, with nodes as a thin layer on top (Recommended)

B) Rules inside node scripts

X) Other (please describe after [Answer]: tag below)

[Answer]: A - Allows fast tests of the rules without scenes.

### Question 2
How should components communicate?

A) Parents call down, children signal up, few autoloads (Recommended)

B) A global event bus

X) Other (please describe after [Answer]: tag below)

[Answer]: A

### Question 3
How should a past self be reproduced?

A) Record sampled state, 10 per second, and interpolate (Recommended)

B) Record inputs and re-simulate

X) Other (please describe after [Answer]: tag below)

[Answer]: A - Input replay drifts between machines and cannot run backwards.

### Question 4
How should chasing selves find their way?

A) A* on a 0.5 m grid made from the layout data (Recommended)

B) A baked navigation mesh

X) Other (please describe after [Answer]: tag below)

[Answer]: A - The same grid proves reachability in tests.

### Question 5
How should scenes be authored?

A) Built in code from data, with one small main scene (Recommended)

B) Hand-made scene files

X) Other (please describe after [Answer]: tag below)

[Answer]: A - The house is procedural, and there are no imported assets.

**Answer analysis**: no ambiguities.

## Steps
- [x] Generate components.md
- [x] Generate component-methods.md
- [x] Generate services.md
- [x] Generate component-dependency.md
- [x] Generate application-design.md
- [x] Validate completeness and consistency
