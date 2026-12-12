# Functional Design Plan - Unit 2: monster (Change Request 6)

Started early at the user's request ("keep working on the monster while i play"), alongside the pending approval of unit 1's functional design. Only design work moves earlier: the monster's code is still built after unit 1's, because it walks the new floors.

Unit: `../../inception/application-design/unit-of-work.md` (CR6, unit 2). Stories: S26-S34. Components: TallOne, TallBody, MonsterBrain, Hearing, Sight, HabitMemory, RouteLog, LineBook, Voice, MetaWatcher, Jumpscare; Night solo wiring; Hud subtitles; Hideout "checked before"; HabitMemory in save v3.

## What I'll design without asking
- **Body** from the sketch: about 3 m tall, emaciated, arms reaching the floor with hooked claws, small head. It ducks under 2.9 m doorways and hatches, and squeezes through by folding.
- **Hearing** uses the unit 1 noise table: loudness falls along the walking route, about a third through one floor and a tenth through two.
- **Lines**: about 60 templates, at most one every 45 seconds, never your name, subtitles always.
- **Jumpscare**: about 1.6 s in full. Gentle Sleep gives about 0.8 s with no lunge and quieter sound; Reduce flashing removes the shake and flash.
- **Learning**: for the current week only (requirements Q10).

## Questions
Fill in each `[Answer]:` with a letter, or say "use your recommendations".

## Question 1
How fast is the Tall One?

A) It creeps slower than you walk, and chases faster than you walk but slower than you run. Running away works until your stamina runs out, then you must hide or break its line of sight (Recommended)

B) It chases as fast as you run. You can only escape by hiding or by breaking its line of sight

C) Slow but never stops: it always walks, never runs, but always knows roughly where you are

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("all recommemdations")

## Question 2
How does it move between floors?

A) Ladders, nets and ramps, and it also drops through upper-floor gaps to ambush you from above (Recommended)

B) Ladders, nets and ramps only

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("all recommemdations")

## Question 3
When does it appear each night?

A) It starts far away from you after a 20 second head start, and you hear it arrive (Recommended)

B) It's in the house from the first second

C) It only appears after you find the first key

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("all recommemdations")

## Question 4
Are hiding places safe?

A) Mostly. It checks hideouts it heard you get into, or that you used on earlier nights. If it opens yours while you're inside, you're caught. It warns you first: breathing outside, claws on the lid (Recommended)

B) Always safe once you're inside

C) Never safe: it always finds you eventually

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("all recommemdations")

## Question 5
How often should it break the fourth wall (talk about pausing, your window, play time and so on)?

A) Now and then: 1 or 2 times a night, plus lobby messages (Recommended)

B) Often: it keeps reminding you it knows

C) Rarely: once in a while, so it's a shock

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("all recommemdations")

## Question 6
What colour is its skin?

A) Pale grey-white, like the pencil sketch, with darker veins and dirt (Recommended)

B) Charcoal black, almost invisible in the dark

C) Sickly yellow-grey

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("all recommemdations")

## Question 7
What is the dark slit on its face?

A) A vertical mouth: closed it is a thin dark line; it splits open top to bottom with rows of teeth for the jumpscare (Recommended)

B) One huge vertical eye that opens when it sees you

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("all recommemdations")

## Design checklist (after answers)
- [x] 1. `domain-entities.md`: TallOne state, Senses snapshot, NoiseHeard, Target, HabitMemory facts, RouteLog entries, Line template, Meta notice
- [x] 2. `business-rules.md`: speeds, spawn, hearing maths, sight maths and beam, brain transitions, hideout checks, catching, memory learning and use, line selection and rate, meta notices, jumpscare variants
- [x] 3. `business-logic-model.md`: brain state machine, per-tick sense-think-act loop, memory over a week, voice pipeline
- [x] 4. `body-and-animation.md`: proportions from the sketch, mesh and skeleton parts, skin layers, procedural animation (gait, drag, knuckle-walk, climb, duck, listen, mouth), detailed versus plain graphics
- [x] 5. `frontend-components.md`: subtitles, jumpscare overlay, hideout fingers, danger heartbeat
- [x] 6. Story check: every acceptance criterion of S26-S34 maps to a rule and a test
- [x] 7. Update `aidlc-state.md` and `audit.md`
