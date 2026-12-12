# Application Design Plan - Change Request 6

Inputs: `../requirements/change-request-6.md`, `../user-stories/stories.md` (S19-S50), `change-request-6-execution-plan.md`, and the current design in `../application-design/`. The CR6 design is written as a new section in each design file, so the first-build design stays readable.

## Questions
Fill in each `[Answer]:` with a letter, or say "use your recommendations".

## Question 1
How should the two games talk to each other over the internet?

A) Godot's built-in networking (ENet), with one session object that sends explicit, size-checked and type-checked messages ("player moved", "key dug", "monster state"). Easy to test and to keep safe (Recommended)

B) Godot's automatic replication nodes, which copy chosen properties for you. Less code, but harder to control what is sent, and harder to validate

C) Our own UDP protocol from scratch. Full control, much more work

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("use your recommendations")

## Question 2
Who moves the guest's body?

A) The guest's own game moves it, so it feels instant, and sends the position to the host. The host rejects impossible moves, such as teleporting or flying (Recommended)

B) The host moves everyone; the guest only sends key presses. Fair, but every step lags by the connection delay

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("use your recommendations")

## Question 3
What should happen to the old past-self (echo) code?

A) Delete it. Git history keeps it if it is ever wanted back (Recommended)

B) Move it to an unused archive folder in the project

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("use your recommendations")

## Question 4
Where should the new code live?

A) New folders `src/monster/` (the Tall One) and `src/net/` (co-op). The lobby goes in `src/shell/`; floors, pit, ladders and flashlight stay in `src/house/`. Tests mirror the folders (Recommended)

B) Reuse `src/echo/` for the monster, and put networking inside `src/shell/`

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("use your recommendations")

## Question 5
How should the Tall One's spoken lines be made?

A) A written library of about 60 line templates filled in with what you did ("You hid in the {room} room again", "Two floors up. I heard you"), picked so lines never repeat soon (Recommended)

B) Lines built from word parts for endless variety. More surprising, but sometimes clumsy

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("use your recommendations")

## Question 6
How should the 4x house (up to 432 rooms) be handled?

A) The whole layout is worked out as data at the start of the night, but meshes, lights and collision are built only for rooms near either player, and built or removed a few at a time as you move (Recommended)

B) Build everything at the start and rely on the renderer to skip what you can't see. Simpler, but slow to load and heavy on memory

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("use your recommendations")

## Design checklist (after answers and approval)
- [x] 1. `components.md`: CR6 section with new, changed and removed components and their responsibilities
- [x] 2. `component-methods.md`: CR6 method signatures for new and changed components (business rules come later, in Functional Design)
- [x] 3. `services.md`: CR6 orchestration. Lobby flow, a solo night, a co-op night (host and guest ticks), fall and respawn, catch, disconnect
- [x] 4. `component-dependency.md`: CR6 dependency matrix, the host-authority split, and data flow with a text alternative
- [x] 5. Network protocol outline: message list, direction, rate and validation (detail comes in net Functional Design)
- [x] 6. `application-design.md`: CR6 consolidated summary
- [x] 7. Check consistency: every story S19-S50 has an owning component; the rules-never-depend-on-nodes principle is kept
- [x] 8. Update `aidlc-state.md` and `audit.md`
