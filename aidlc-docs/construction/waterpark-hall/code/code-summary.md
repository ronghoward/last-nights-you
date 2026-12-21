# CR14 Code Summary - The waterpark hall

## Created
- `src/house/water_hall.gd` - the hall: a fixed 6 x 6 x 3 plan on the 8 m grid (ground floor wall to wall; railed balcony ring on Fl.2; U-shaped gallery on Fl.3 with the waking door; a 4 x 4 atrium open to the 12.6 m roof); stairs, ladders and a net on the outer walls; five spiral slides (Blue, Yellow, Orange work; Red is broken over a deadly flooded collapse; Green is jammed halfway); splash pools; lockers and junk mostly on the outer walls.
- `src/house/slide_tube.gd` - one slide's look: swept tube with seams (seen from inside too), pole and struts, fence round the foot, hood and sign at the mouth, torn end and wreckage (Red), clog (Green).
- `tests/house/test_slide_ride.gd` - riding, the broken drop, kicking through and climbing back, the monster's routes and catches in tubes.

## Modified
- `src/house/house_layout.gd` - hall fields and hooks; CR12 room-grid waterpark furnishing removed.
- `src/house/nav_graph.gd` - open edges, hall columns, slide links (monster only).
- `src/house/house_builder.gd` - hall branch (no inner walls, columns, rails, pools, lamps, build all).
- `src/house/player.gd` - riding.
- `src/house/person_body.gd` - partner slide pose.
- `src/night/night.gd`, `src/night/night_plan.gd`, `src/net/move_check.gd` - prompts, start rooms, co-op.
- `src/monster/tall_one.gd`, `src/monster/tall_body.gd` - following, riding, catching; `slide` stance.
- `src/shell/synth.gd` - three sounds.
- `tests/house/test_waterpark.gd` - rewritten for the hall.
- `tools/closeup.gd`, `tools/autopilot.gd`.

## Verification
- GUT: 190/190 tests, 3645 asserts.
- Autopilot `seed=3 from=2 nights=1`: night 2 escaped in 1:28, 3 keys (one on each level), 2 climbs, 0 falls, exit 0; frame median 16.6 ms (headless).
- Stills: the hall from the floor and gallery, the spirals, inside a tube mid-ride and at the run-out, the broken slide over the collapse.
- Found and fixed while verifying: support legs through the spiral; a gap between a tower fence and a column too narrow to pass (columns now block routes); the slide mouth not known to routes; lockers walled in by junk; the autopilot swapping between two equally near keys.

## Still to check by a person
- The ride's feel (speed, banking, look-around), the splash, the jam and the broken drop, played by hand.
- The Hollow following you down a slide and coming out behind you; catching you at the clog.
- Co-op: a guest riding; the host's checks.
- Frame rate in the open hall on Detailed with a real GPU.
