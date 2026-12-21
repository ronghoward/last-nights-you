# CR14 Application Design - The waterpark hall and its slides

## Approach
The hall is built on the existing 8 m room grid (`HouseLayout`), so `NavGraph`, `NightPlan`, keys, hideouts, the waking door, co-op and the dream map keep working. What is new is expressed as data on the layout plus three small additions: void rooms, open edges, and slides.

```text
HouseLayout.generate(seed, night)
  kind == WATERPARK -> _generate_hall()   (fixed plan, HALL = 6 rooms a side)
      voids     : rooms with no floor (the atrium, and Fl.3 where there is no gallery)
      doors     : every edge between two floored rooms on a level (open edges, no wall)
      links     : hand-placed stairs, ladders and a net on the outer walls
      slides    : five, each {id, color, kind ok|broken|jammed, start (room), wall,
                  column (ground room the spiral stands in), out (run-out room),
                  path (dense centre line), length, end_s, jam_s}
      gaps      : the flooded collapse under the broken slide (deadly)
      furniture : waterpark pieces on floored rooms; none on voids or slide towers
```

## Components
| Component | Change |
|---|---|
| `HouseLayout` | `HALL`, `size_for(kind, night)`, `is_void()`, `open_edge()`; `has_door` false into a void; `holes()` of a void is the whole room; `key_spots` and furnishing skip voids and towers; slide geometry (`slide_point(slide, s)` -> position, tangent, bank; `slide_at(pos)`); `_generate_hall()` |
| `NightPlan` | size from `size_for(kind, night)`; start rooms skip towers and pools |
| `NavGraph` | open edges leave no wall cells; slides become one-way links (`kind = slide`, via = path) usable with drops, never the broken one |
| `HouseBuilder` | hall branch: no inner walls; rails between floored rooms and voids (gap at slide mouths); void rooms build only their roof lamp; lamps only under a real ceiling; pools; builds every room at once |
| `SlideTube` (new, `src/house/slide_tube.gd`) | Mesh of one slide: swept tube with seams, supports, mouth platform, sign, broken end or clog; collision from outside |
| `Player` | slide mode: `enter_slide()`, `_ride()` (gravity, friction, bank, look), `leave_slide()` (splash), broken drop, jam (kick or climb), `SLIDE_FLAG`, anim `slide` |
| `Night` | slide prompt and entry; `_wall_ok` accepts tubes; noises; waterpark text |
| `TallOne` | follows into a slide it saw you enter; routes through slides (ride pace and stance); catches only inside the same tube |
| `TallBody` | stance `slide` (head first, folded) |
| `MoveCheck` | accepts slide speed when `SLIDE_FLAG` is set |
| `PersonBody` | partner `slide` pose |
| `Synth` | `slide_rush` (loop), `splash`, `slide_kick` |

## Slide geometry
Mouth on the start room's wall, at `along = 4 -+ R` so the straight entry meets the spiral tangentially; spiral of radius R = 2.6 m round the column centre, falling about 3.4 m a turn; it leaves tangentially toward the run-out room and runs out straight, levelling into the pool. The centre line is sampled every 0.25 m. Bank angle comes from the curvature and the speed.

## Riding
`v' = g * sin(slope) - 0.22 * v - 0.012 * v^2` (water), v starts at 1.6 m/s, capped at 11 m/s. The broken slide ends at `end_s` and you fall (straight down mostly) into the deadly gap. The jammed slide stops you at `jam_s`: forward kicks (2.4 s of kicking, a loud bang every 0.45 s) clear it; back climbs at 0.9 m/s to the mouth.
