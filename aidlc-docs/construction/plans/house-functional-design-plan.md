# House - Functional Design Plan

## Questions
### Question 1
How is reachability guaranteed?

A) By construction: a spanning tree of rooms, and furniture only where it cannot block a route (Recommended)

B) Generate, test and retry

X) Other (please describe after [Answer]: tag below)

[Answer]: A - Property tests then confirm it.

### Question 2
How maze-like should it be?

A) A tree plus about 45% of the remaining doorways, so most rooms have two ways out (Recommended)

B) A pure maze with dead ends

X) Other (please describe after [Answer]: tag below)

[Answer]: A - Escaping a chase needs loops.

### Question 3
Can the player outrun a woken self?

A) Yes when running, but only while stamina lasts (Recommended)

B) Never

X) Other (please describe after [Answer]: tag below)

[Answer]: A

**Answer analysis**: no ambiguities.

## Steps
- [x] business-logic-model.md
- [x] business-rules.md
- [x] domain-entities.md
- [x] frontend-components.md
