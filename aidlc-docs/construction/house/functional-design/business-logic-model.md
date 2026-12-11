# House - Logic Model

## Layout generation
1. Join the 4x4 core with a random spanning tree.
2. Add the 5x5 ring, then the 6x6 ring, joining each new room to one already joined.
3. Add 45% of the remaining neighbouring doorways. A doorway opens when both its rooms are open.
4. Pick the Waking Door's room on the north edge, which is an outside wall at every size.
5. Give each room a theme that differs from its west and north neighbours.
6. Furnish each room from its own random stream, so order of generation does not matter.

## Furnishing
Each corner may hold one piece against a wall, up to 2.2 m wide and 1.1 m deep. Some themes add a centrepiece up to 1.8 m across. That always leaves a clear ring and clear lanes to each doorway.

## Navigation
A 0.5 m grid is blocked near walls and furniture, grown by the body radius. Paths use A*. A start or end inside a blocked cell moves to the nearest free one.

## Testable Properties
| Property | Category |
|---|---|
| Same seed gives the same layout | Invariant |
| All open rooms are connected at sizes 4, 5 and 6 | Invariant |
| A doorway open at one size is open at every larger size | Invariant |
| Every room centre lane, clock access point, wardrobe and the exit is reachable on the grid | Easy verification |
| Every room has at least one clock position | Invariant |
| Neighbours to the west and north have different themes | Invariant |
