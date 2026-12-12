# Domain Entities - Unit 1: world (CR6)

All entities are plain data built from the seed, except where marked as world state. Distances are in metres; `y` is up.

## Constants
| Name | Value | Meaning |
|---|---|---|
| ROOM | 8.0 | Room width and depth |
| FLOOR_GAP | 4.2 | Height between floors; also the room height |
| FLOORS | 3 | Fl.1 (index 0) at y 0, Fl.2 at 4.2, Fl.3 at 8.4 |
| MAX | 12 | Rooms per side per floor at full size |
| BALLS | 0.55 | Ball surface above the floor walked on (all floors) |
| PIT_BALLS | -40.0 | Ball floor far below Fl.1 |
| FADE_FROM | -12.0 | Falling below this starts the fade |
| KILL_DEPTH | -30.0 | Falling below this is death |

## Room
`Vector3i(x, z, floor)`, with 0 <= x, z < size and 0 <= floor < 3. Origin is `(x*ROOM, floor*FLOOR_GAP, z*ROOM)`.
| Field | Type | Notes |
|---|---|---|
| theme | StringName | Ball colours (as before); differs from the west, north and below neighbours |
| pieces | Array[Piece] | Soft play |
| gap | Gap or null | At most one per room |
| ramp | Ramp or null | Ramp rooms only |
| is_exit | bool | Exactly one room, on Fl.3 |

## Door
An opening between two horizontally adjacent rooms on the same floor. Key `Vector4i`-like edge plus floor, and the stage (house size) at which it opens, as today.

## Piece
| Field | Type | Notes |
|---|---|---|
| kind | StringName | hideout, block, steps, roller, dome, column, slide, bags, island, **beam**, **tunnel**, **cubes**, **pipe** |
| pos, size, yaw | Vector3, Vector3, float | As today |
| wall, corner | int | Placement slot; -1 for centre or mid-wall |
| tall | bool | Height over 1.5 m |
| standable | bool | Has a top you can stand on (see business rules) |
| crouch_through | bool | Tunnel and pipe: passable only crouching |
| id | int | Hideout id, else -1 |

## Gap
| Field | Type | Notes |
|---|---|---|
| id | int | Unique per layout |
| room | Vector3i | |
| rect | Rect2 | Room-local x/z rectangle (2.4 x 2.4 m to 2.4 x 3.6 m) |
| deadly | bool | true on Fl.1 (opens onto the pit); false above (drops one floor) |
| stage | int | House size from which it exists (gaps appear as the house grows) |

## Vertical links
| Entity | Fields | Notes |
|---|---|---|
| **Ladder** | id, room (lower), wall, along, bottom: Vector3, top: Vector3 | Against a wall without a door; a hatch in the ceiling above |
| **CargoNet** | same as Ladder, plus width 1.8 | Climbed like a ladder, wider and noisier |
| **Ramp** | id, room (lower), wall (ramp runs along it), rise from floor f to f+1 | The room above has an opening over the ramp and a landing |

## Layout
seed, size (per night), rooms, doors, gaps, ladders, nets, ramps, exit_room, start room (always Fl.1).

## NavGraph
| Part | Notes |
|---|---|
| Per-floor cell grid | 0.5 m cells, `size*16` per side, blocked by walls, non-standable pieces and gap rectangles (gaps are not walkable) |
| Links | {kind: ladder, net, ramp or drop; from cell (floor f); to cell (floor g); cost seconds; both_ways} |
| Drop link | One-way from the edge of an upper gap to the landing cell below. Used by the monster (unit 2); never by default routes for keys |

## Battery (rules)
charge 0..1; constants DRAIN 1/180 per second, RECHARGE 1/360 per second, LOW 0.2, RELIGHT 0.1; locked_out bool.

## PlayerState (what the world exposes; also what the network sends in unit 4)
pos, yaw, pitch, flags, anim, battery.

| Flag | Bit |
|---|---|
| RUN | 1 |
| CROUCH | 2 |
| HIDDEN | 4 |
| FLASH | 8 |
| CLIMB | 16 |
| AIR | 32 |
| DIG | 64 |
| MANTLE | 128 |

anim: idle, walk, run, crouch, jump, fall, climb, mantle, dig, hide.

## NoiseEvent
{kind: StringName, at: Vector3, loudness: float}. The kinds and loudness are in business-rules.md.
