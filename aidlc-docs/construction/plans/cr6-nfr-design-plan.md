# NFR Design Plan - Change Request 6 (all units, done once)

Answered by the AI under the user's authorisation of 2026-12-12T15:35:00Z ("approve your recommendations until the world is playable"). Each question shows the recommended option, which was taken.

## Question 1 (Performance)
How should room building stay under the frame budget?

A) A time-sliced build queue (2 rooms a frame, nearest first), with each room's static geometry merged by material through the existing MeshBatch, and lights and collision per room (Recommended)

B) Build on a background thread

X) Other (please describe after [Answer]: tag below)

[Answer]: A (AI-approved recommendation)

## Question 2 (Performance)
How should cross-floor routes stay cheap?

A) Cache grid-leg lengths between link nodes per night; the monster re-plans at most every 0.25 s; path results reused while the goal moves under 1.5 m (Recommended)

B) Recompute every query

X) Other (please describe after [Answer]: tag below)

[Answer]: A (AI-approved recommendation)

## Question 3 (Resilience)
How should network failures be handled?

A) Timeouts (10 s connect, 8 s silence), no automatic reconnect: the guest returns to the lobby with a message, the host continues solo (Recommended)

B) Automatic reconnect attempts

X) Other (please describe after [Answer]: tag below)

[Answer]: A (AI-approved recommendation)

## Question 4 (Security)
Where should network validation sit?

A) A single gate: Protocol.decode does size, schema and range checks, and NetSession enforces sender role, rate limits and the invalid-packet budget before anything reaches WorldSync (Recommended)

B) Each receiver checks its own messages

X) Other (please describe after [Answer]: tag below)

[Answer]: A (AI-approved recommendation)

## Question 5 (Logical components)
Which logical components are needed?

A) BuildQueue (in HouseBuilder), PathCache (in NavGraph), Interpolator, MoveCheck, RateLimiter and InvalidBudget (in NetSession), LagSimulator (dev only), FrameReport (autopilot). No external infrastructure (Recommended)

X) Other (please describe after [Answer]: tag below)

[Answer]: A (AI-approved recommendation)

## Checklist
- [x] 1. `nfr-design-patterns.md`
- [x] 2. `logical-components.md`
- [x] 3. Update `aidlc-state.md` and `audit.md`
