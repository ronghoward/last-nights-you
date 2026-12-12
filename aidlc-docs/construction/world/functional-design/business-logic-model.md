# Business Logic Model - Unit 1: world (CR6)

## 1. Layout generation (`HouseLayout.generate(seed, night)`)
1. For each floor f: build the door tree and loops over the full 12x12 grid with stream `doors/<f>`, each door tagged with its stage (G3).
2. Pick the exit room on Fl.3 (G4).
3. Pick themes floor by floor, avoiding the west, north and below neighbours (G15).
4. Place vertical links per floor pair, ring by ring, with stream `links/<f>` (G6, G7). Mark link rooms and the rooms above them.
5. Furnish every room with stream `room/<x>/<z>/<f>`: corner, centre and mid-wall slots; prune until the walkable-route check passes (G12-G14).
6. Decide gaps per room with stream `gap/<x>/<z>/<f>`: Fl.1 by ring chance (G8); upper floors 1 in 8 when the room below is clear (G9); the rectangle passes the door-connectivity check (G10). Upper floors are decided after Fl.1, top-down, so the room below is already known.
7. The layout for night n exposes rooms with x, z < size_for_night(n). Because steps 1-6 use the full grid and per-room streams, smaller houses are exact subsets (I6).

The room-local nav check used in steps 5-6 is a 16x16 cell flood fill over the room alone, with doors as entry cells. It is cheap enough to run per room during generation.

## 2. NavGraph (multi-floor pathfinding)
Steps:
1. Floor grids: one AStarGrid2D per floor, 0.5 m cells, blocked by walls, non-standable pieces and gap rectangles.
2. Link graph: nodes are link endpoints (ladder and net bottom and top, ramp foot and head, drop edge and landing); edges are the links (cost = climb or walk time) plus same-floor grid distances between nodes.
3. `path(from, to)`: on the same floor and reachable on the grid, a plain grid path. Otherwise, Dijkstra over from, the link nodes and to, with same-floor legs measured on the grid (cached per pair of nodes); then stitch the grid legs and link moves together.
Text alternative: each floor has its own walking grid. Ladders, nets, ramps and drops connect fixed points between floors. A route on one floor is a plain grid path. A route across floors is a shortest path through those connecting points, with each same-floor leg a grid path; leg lengths are cached.
- `route_distance` returns the same path's length in metres (climbing counted at its time x 3 m/s), or INF.
- Default searches exclude drop links. `allow_drops = true` is for the monster in unit 2.
- Standable pieces are blocked on the grid. Walking over them is player-only movement; the monster goes round.

## 3. Room streaming (`HouseBuilder.show_around(points)`)
Each frame: compute the wanted set from all player positions (S1). Queue new rooms by distance, build up to 2 (S2), and release up to 2 unwanted beyond 3 rooms (S3). The room containing a player is built synchronously if missing (S4). Lamp shadows go to the nearest lamps, as today.

## 4. Player movement state machine
```text
            +-------- jump or fall --------+
            v                              |
  GROUND ------ ledge in reach ------> MANTLE ---> GROUND
     |  ^                                 ^
     |  +---- land ---- AIR --------------+
     |                   |
     |      below -1 in a deadly shaft
     |                   v
     |               FALLING -- below -30 --> DEAD -- respawn --> GROUND
     |
     +-- touch ladder and move into it --> CLIMB -- top, bottom or jump --> GROUND or AIR
     +-- use hideout --> HIDDEN -- use --> GROUND
```
Text alternative: on the ground you can jump or fall into the air. From the air you land, or mantle onto a ledge in reach, or, if you drop below floor 1 in a deadly gap, start falling. Falling past -30 m is death, then respawn on the ground. From the ground you can grab a ladder (climb, then step off at the top or bottom, or jump off), or hide.

Each state sets flags and anim (domain entities) and emits noise events per the N table.

## 5. Fall and respawn (unit 1 form)
1. Player enters FALLING (M6): input off, wind and tilt; Hud starts fading below -12.
2. At -30: `died(&"pit")`. Night freezes the player and holds black for 1.5 s.
3. Night calls `Player.respawn(plan.start, plan.start_yaw)`. Keys found stay found; the battery keeps its charge. Hud fades back in.

## 6. Flashlight
Battery.tick(delta, on) every physics frame. Flashlight reads charge: energy scaled by charge above 20%; below it, random dips whose frequency rises as it drops (F3). At empty: off, plus the lock-out until 10% (F4).

## 7. Night without a monster (until unit 2)
Night builds the layout, NavGraph, builder, pit and plan; runs keys, hideouts, the door and the player. Escape still ends the night and goes to the morning. No caught path.
