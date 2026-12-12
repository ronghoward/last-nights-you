# Functional Design Plan - Unit 1: world (Change Request 6)

Unit: `../../inception/application-design/unit-of-work.md` (CR6, unit 1). Stories: S19, S20, S21, S22, S23, S24, S37, S38. Components: HouseLayout, NavGraph, HouseBuilder, PitShaft, Ladder, Player, PersonBody, Battery, Flashlight, NightPlan, Hud battery; removal of `src/echo/`.

## What I'll design without asking
These follow from approved requirements, or are tuning:
- **Floor 1** stands at y = 0, Fl.2 at 4.2 and Fl.3 at 8.4. Rooms stay 8 m square, addressed `Vector3i(x, z, floor)`.
- **All three floors from night 1** (Q2 of the requirements). Each floor grows over the week, from 6x6 on night 1 up to 12x12 by night 7.
- **Under floor 1**: a dark void with pillars, seen through the gaps. Balls lie at about -40 m. You die at -30 m, after a fade that starts as you drop past -12 m.
- **Upper-floor gaps** only open above clear floor in the room below, so you always land on something.
- **Flashlight**: about 3 minutes on, recharges in about 6 minutes off, flickers below 20%, can't be turned back on until 10% after running flat. The beam reaches about 18 m in a 28 degree cone.
- **Mantle**: edges up to 1.4 m, with standing room above. Hideouts, columns, slides and bags can't be stood on; everything else can.
- **Noise events**: walk, run, jump, landing (scaled by the fall), ladder, dig, flashlight click, ball spray and winded breathing, each with a loudness. The monster uses these in unit 2.
- **The map** shows the floor you are on, with a floor indicator.

## Questions
Fill in each `[Answer]:` with a letter, or say "use your recommendations".

## Question 1
Where is the Waking Door?

A) Always on the top floor (Fl.3). You wake on Fl.1, keys are spread across all three floors, and you climb to escape (Recommended)

B) On a random floor each night

C) On Fl.1, like today

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("use your recommandations")

## Question 2
How do the ramps from the sketch work?

A) Ramp rooms: a room open to the floor above, with a long padded ramp up one side. Walkable by you and the monster, so it is faster than a ladder but easy to spot (Recommended)

B) No ramps; only ladders and climbing nets

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("use your recommandations")

## Question 3
How many deadly gaps should floor 1 have?

A) About 1 room in 6 on night 1, rising to about 1 in 4 by night 7 (Recommended)

B) Rare: about 1 room in 12

C) Lots: about 1 room in 3

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("use your recommandations")

## Question 4
How easy should a gap be to see?

A) A padded lip with faded warning stripes, cold air sound from below, and balls trickling over the edge. Visible if you are paying attention, deadly if you run blind in the dark (Recommended)

B) No warning at all: only darkness. Harder and meaner

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("use your recommandations")

## Question 5
Your stories list a "net bridge between floors". Which do you mean?

A) A climbing cargo net on a wall, linking one floor to the next (another way up besides ladders and ramps) (Recommended)

B) A wobbly rope bridge across a tall, open room

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("use your recommandations")

## Question 6
Should every floor be full of balls?

A) Yes. All three floors are ball pits, like today (Recommended)

B) Only floor 1 has balls; the upper floors are padded vinyl. Quicker to draw, and gaps are easier to see up there

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("use your recommandations")

## Design checklist (after answers)
- [x] 1. `domain-entities.md`: Room, Floor, Door, Piece (with standable top), Gap, Ladder, CargoNet, Ramp, Layout, NavGraph cells and links, Battery, PlayerState and flags, NoiseEvent
- [x] 2. `business-rules.md`: generation rules (growth, doors per floor, vertical links, gaps, pieces, walkable route, exit, keys), invariants (PBT targets), movement rules (jump, mantle, ladder, drop, fall death, respawn at start), flashlight rules, noise table
- [x] 3. `business-logic-model.md`: generation pipeline, multi-floor pathfinding (per-floor grid plus link graph), room streaming near players, player movement state machine, fall and respawn flow
- [x] 4. `frontend-components.md`: Hud battery meter, map floor indicator, ladder and mantle prompts
- [x] 5. Echo removal impact list (what in night, run, save, hud, autopilot and tests changes in this unit)
- [x] 6. Story check: every acceptance criterion of S19-S24, S37 and S38 maps to a rule and a test
- [x] 7. Update `aidlc-state.md` and `audit.md`
