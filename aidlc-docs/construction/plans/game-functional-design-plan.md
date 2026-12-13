# Functional Design Plan - Unit 3: game (Change Request 6)

Unit: `../../inception/application-design/unit-of-work.md` (CR6, unit 3). Stories: S25, S35, S36, S39, S40, S41. Components: Night modes refactor, CoopRules (pure rules), NightStats and Insight, RunState and SaveCodec old-version handling, Main flow, Lobby (confetti, stands, lobby messages), Pad, Hud death fade and messages, Screens (title removed), Store.

## What I'll design without asking
These follow from approved requirements (R6, R7, R22, R23, interpretation 3, the save constraint) or from what units 1-2 already fixed:

- **Insight from unseen closeness** (S35, interpretation 3): time spent within 8 m of the Tall One while unseen, capped at 150 s per night, at 1 Insight per 30 s. Keys (1 each) and escape (4) stay as they are. The 30 s cap can never outweigh an escape.
- **The night's stats** live in a new `NightStats` (keys, time near the Tall One unseen, deaths, catches, time), which Night fills and hands to `RunState.complete_night`. Insight and the end-of-week stats come from it.
- **Solo respawn after a pit death** stays the plain respawn at the night's start (unit 1's rule, R7). Keys stay dug up (already true); deaths already count in the stats. Unit 3 owns the story rules around it (S25): what the HUD says and that the count feeds the end-of-week screen.
- **Being caught in solo** (S36, interpretation 4): the jumpscare plays, one Lucidity is lost, and the night ends as it does today. No rule change; the story check confirms it.
- **Co-op hooks now, co-op behaviour in unit 4**: Night gets a `mode` (SOLO, HOST, GUEST) with only SOLO used; `CoopRules` is pure rules (respawn point, caught respawn delay, when the night is lost) with tests but no network code. Unit 4 fills them in.
- **The lobby is a new 3D scene** built in code, like the rest of the game: a cube-shaped room, confetti on the floor that scatters when you walk or jump through it, lights and decorations, and part of the title text and the Settings and Quit options. Esc opens the usual pause menu (settings live there; Quit saves the run first).
- **The Solo pad** starts or continues the week: standing on it begins a 3-second countdown with a tick; stepping off cancels it; the end bursts confetti, then the night starts (saved week continues, otherwise a new week). The saved week's morning screen is skipped when continuing (nothing was bought since the last save).
- **The Co-op pad in unit 3** shows "Co-op is not open yet" - the honest stand-in until unit 4 wires Host and Join. (The pad's who-is-standing-on-it, countdown and confetti burst are designed now, so unit 4 only adds the panel.)
- **Lobby messages** (MW4, R18): up to 3 at boot, from last session's meta notices and memory facts, shown on the lobby wall on a board; the screen glitches briefly when one appears (no glitch with Reduce flashing). MetaWatcher already produces the notices; unit 3 tests their display.
- **Old saves** (S41): the save file's version is read before validation. A pre-CR6 file (v1-3) shows "this week was from an older version" once and starts a fresh week; a damaged file stays silently ignored. The old save is replaced by the fresh one.
- **The old title screen goes away** (Screens.title removed); Main boots into the lobby. The title text, best-nights record and profile stats move into the lobby.
- **Settings** gain the co-op port (default 24567) so the number exists before unit 4 needs it.

## Questions
Fill in each `[Answer]:` with a letter, or say "use your recommendations".

## Question 1
How much Insight should "time near the Tall One unseen" be worth?

A) 1 Insight per 30 s close (8 m) and unseen, capped at 150 s per night - so a full cap is worth 5, a bit more than half of an escape's 4 (Recommended)

B) No cap: it can be worth as much as you dare to stay close

C) Much smaller: 1 per 60 s, cap 120 s (max 2 per night)

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("use your recommendations")

## Question 2
The Solo pad's countdown and what it starts:

A) 3 seconds with a ticking sound; stepping off cancels; on the end, confetti bursts and the night starts - saved week continues, otherwise a new week (Recommended)

B) Same as A, but always start a new week and put "continue" behind a small confirmation (safer for old saves)

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("use your recommendations")

## Question 3
What should the Co-op pad do before unit 4 lands?

A) Show "Co-op is not open yet" when stepped on, so nobody hunts for it (Recommended)

B) Do nothing at all until unit 4

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("use your recommendations")

## Question 4
When a saved week is continued from the pad, when is the morning (Habits) screen shown?

A) Only when something happened since the last save that needs it - which today means: never. The pad goes straight into the night; the morning comes after each night as today (Recommended)

B) Always show the morning screen first, so the shop is always one step away

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("use your recommendations")

## Question 5
How should old saves be handled (S41)?

A) One clear "this week was from an older version" message on the lobby screen, then a fresh week begins from the pad; the old file is replaced (Recommended)

B) No message: silently start a fresh week

C) Message, and the old week's stats are shown on the morning screen as a keepsake

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("use your recommendations")

## Design checklist (after answers)
- [x] 1. `domain-entities.md`: NightStats, RunState additions, SaveCodec version data, Lobby entities (Room, Confetti, Stand, Pad), night modes, CoopRules data
- [x] 2. `business-rules.md`: Insight rules (sources, cap, close-unseen counting), save rules (old version, damaged file), pad and countdown rules, lobby message rules, co-op rules (pure), catch and fall story rules, mode rules
- [x] 3. `business-logic-model.md`: boot flow (lobby first), pad flow, night stats pipeline into Insight and stats, lobby scene construction, message board, mode hooks for unit 4
- [x] 4. `frontend-components.md`: Lobby stand UI (3D title, Settings and Quit stands), pad countdown text, "old version" message, morning/ending screens unchanged, HUD death fade and message checks
- [x] 5. Story check: every acceptance criterion of S25, S35, S36, S39, S40, S41 maps to a rule and a test
- [x] 6. Update `aidlc-state.md` and `audit.md`