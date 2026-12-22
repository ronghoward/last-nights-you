# Change Request 18 - Hands you can see

**Request (2026-12-22)**: "make the player more realsitic with hand that you can see"

**Answers (asked in chat, 2026-12-22)**: **both hands, animated** (a detailed Blender model of both forearms and hands; the right grips the flashlight, the left is free; both pump when you run, sway when you walk, reach when you climb, mantle or crawl); **auto-approve, bundle** with CR17 into one release.

## Functional requirements
| ID | Requirement |
|---|---|
| A1 | A Blender build script makes the dreamer's forearms and hands from scratch: sculpted right arm (forearm, palm, knuckles, tendons, veins, four fingers, thumb, nails) mirrored for the left; a skeleton with a forearm, a hand and three bones for every finger and the thumb; baked skin colour and normal maps; previews; `.blend` and `.glb` in `art/hands-3d/` |
| A2 | The skin matches the dreamer (CR15): brown, with lighter palms and pale nails |
| A3 | In first person the right hand holds the torch in a closed grip; the left hand hangs loose, palm down and in |
| A4 | Walking swings both a little; running pumps them; climbing a ladder or net reaches hand over hand, palms to the rungs; crawling in a vent, mantling or riding a slide puts both palms down ahead |
| A5 | Hidden in a hideout: no hands |
| A6 | The torch stays visible in the hand whether it is on or off |

## Non-functional
- About 26,000 triangles a hand, two 2048 skin maps; no shadows cast; on the moving-object layer.
- The existing suite, co-op smoke and autopilot keep passing.
