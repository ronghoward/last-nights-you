# Story Generation Plan - Change Request 6

Source: `../requirements/change-request-6.md` (R1-R29, N1-N7). The existing stories (S1-S18) and personas stay; this change adds to them.

## Breakdown approaches considered
- **User journey**: lobby, then night, then fall or catch, then morning. Reads like play, but the monster and world features cut across every step.
- **Feature-based**: one group per feature. Simple, but co-op rules get scattered.
- **Persona-based**: grouped by who wants it. Weak here, because most features serve everyone.
- **Epic-based**: epics by area (World, The Tall One, Player, Lobby, Co-op), with stories under each. Lines up with the requirements tables and later with units of work.
- **Hybrid**: epics by area, with the stories inside each epic ordered along the play journey. Recommended.

## Questions
Fill in each `[Answer]:` with a letter, or say "use your recommendations".

## Question 1
Which personas should the new stories use?

A) Keep Newcomer, Planner and Light Sleeper, and add two: **Host** (sets up co-op and owns the week) and **Guest** (joins a friend's game) (Recommended)

B) Keep the three existing personas only. Co-op is covered by them

C) Start fresh with new personas for this version

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("use your recommendations")

## Question 2
How should the stories be organised?

A) Epics by area (World, The Tall One, Player, Lobby, Co-op), with stories ordered along the play journey inside each (Recommended)

B) One play journey from lobby to morning, start to finish

C) Feature by feature, with no epics

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("use your recommendations")

## Question 3
What should happen to the old stories about the past selves (S6 meet myself, S7 occupied hideouts, S10 escape a chase, S11 shadow myself, S15 endless mode with selves)?

A) Keep them in stories.md marked "Superseded by CR6" with a pointer to the new story that replaces them, so the history stays readable (Recommended)

B) Delete them and renumber

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("use your recommendations")

## Question 4
How should acceptance criteria be written?

A) Short checkable bullets, like the existing stories, plus a note of how each is checked: test, autopilot, or playtest (Recommended)

B) Given / When / Then scenarios for every story

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("use your recommendations")

## Question 5
How big should a story be?

A) Each story is something you can try in one sitting and say "yes, that works". About 25 to 30 stories in all (Recommended)

B) Bigger stories, about one per requirement group: around 10

C) Very small stories, one per requirement or smaller: 40 or more

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("use your recommendations")

## Execution checklist (Part 2, after approval)
- [x] 1. Update `personas.md` with the persona decision (Q1)
- [x] 2. Write the Change Request 6 epics and stories in `stories.md` in the approved structure (Q2, Q5)
- [x] 3. Give each story acceptance criteria in the approved format (Q4), tracing to R and N IDs
- [x] 4. Mark or remove the superseded past-self stories (Q3)
- [x] 5. Map personas to the new stories
- [x] 6. Check every R1-R29 and N1-N7 is covered by at least one story, and every story is INVEST (independent, negotiable, valuable, estimable, small, testable)
- [x] 7. Update `aidlc-state.md` and log in `audit.md`
