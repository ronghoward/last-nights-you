# CR14 Code Generation Plan - The waterpark hall

Unit: waterpark-hall (single unit). Requirements: `inception/requirements/change-request-14.md`. Design: `inception/application-design/cr14-waterpark-hall-design.md`. Auto-approved.

- [x] 1. `src/house/water_hall.gd`: hall plan (voids, open edges, links, exit), slide geometry (`make_slide`, `point`, `mouth`, `landing`, `slide_at`), pools, collapse, furnishing
- [x] 2. `HouseLayout` hooks: `voids`, `towers`, `pools`, `slides`, `size_for`, `open_edge`, `slide_at`; doors/holes/key spots/nets aware of voids; CR12 waterpark furnishing removed
- [x] 3. `NightPlan` size and start rooms; `NavGraph` open edges, hall columns, one-way slide links
- [x] 4. `src/house/slide_tube.gd`: tube mesh, supports, fence, mouth hood and sign, wreck, clog
- [x] 5. `HouseBuilder` hall branch: no inner walls, columns, rails, pools, lamps only under a ceiling, whole hall built at once
- [x] 6. `Player` riding (`enter_slide`, `_ride`, bank, look, splash, broken drop, jam kick and climb), `SLIDE_FLAG`, `slide` anim
- [x] 7. `Night` slide prompt and stuck hint, `_wall_ok`, noise kinds; `MoveCheck` slide speed; `PersonBody` slide pose
- [x] 8. `TallOne` follow/ride/catch in slides; `TallBody` `slide` stance
- [x] 9. `Synth` sounds: `slide_rush`, `splash`, `slide_kick`
- [x] 10. Tests: `tests/house/test_waterpark.gd` (rewritten for the hall), `tests/house/test_slide_ride.gd`
- [x] 11. Tools: `closeup.tscn` hall views (`night=hall|hall_floor|hall_blue|hall_red|hall_gallery|hall_ride`); autopilot sticks with one key
- [x] 12. Verify: GUT, stills, autopilot on the hall
