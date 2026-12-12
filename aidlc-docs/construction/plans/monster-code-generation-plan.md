# Code Generation Plan - Unit 2: monster (Change Request 6)

Single source of truth for unit 2 code generation. Approved by the user 2026-12-12T22:40:00Z ("approve").

## Context
- **Stories**: S26-S36 (the Tall One: hearing, sight, flashlight, stalking, cut-offs, ambush, hideout checks, memory, voice, fourth wall, jumpscare).
- **Design**: `../monster/functional-design/` (rules SP, H, V, B, CU, AM, HD, C, M, L, MW, J; body-and-animation.md), `../cr6/nfr-requirements/`, `../cr6/nfr-design/`.
- **Workspace**: code in `src/monster/`, tests in `tests/monster/`, tools in `tools/`. Brownfield: modify in place.
- **Branch**: `cr6-floors-coop`, one commit for the unit, after unit 1's commit. Never commit `claude-qwen4.sh` or `kill-ollama.sh`.
- **Depends on**: unit 1 (NavGraph, Player noise, links, Flashlight.beam). **Used by**: game (lobby lines), co-op (sync of pos, state, mouth).

## Deviations (recorded)
- The body (step 1) was built first, at the user's request ("i want to see the monster"), and the user approved its look ("ok this is good").
- SaveCodec stays version 4 (unit 1 already uses the number 4); HabitMemory is added to it, and a v4 save without memory loads with fresh memory.

## Steps
- [x] 1. `src/monster/tall_body.gd`, `src/monster/skin.gdshader`: generated body, reach for arms and legs, sideways-opening slit with teeth and drool, claws, stances stand, listen, stalk, run, scare; `tools/closeup.gd` viewer and stills
- [ ] 2. (Partly: crawl stance done; the rest carried to later, see code summary) Body, part two: climb, drop, duck and hideout-check poses; detail levels (plain graphics: fewer rings); claw scrape, breathing and joint-crack sounds in `src/shell/synth.gd`
- [x] 3. `src/monster/hearing.gd` (H1-H5) and `src/monster/sight.gd` (V1-V5): pure functions over NavGraph, positions and beams
- [x] 4. `src/monster/monster_brain.gd`: the state machine (B), roam goals, cut-off prediction (CU), ambush (AM), Gentle Sleep factors (SP2)
- [x] 5. `src/monster/route_log.gd` and `src/monster/habit_memory.gd` (M1-M5) written and tested; `RunState.memory`; saved in version 4 data
- [x] 6. `src/monster/tall_one.gd`: per-tick loop (sense, think, plan, act, speak, animate, record), arrival (SP3), links and drops (SP4), never stuck (SP5), hideout checks (HD1-HD5), catching (C1-C3)
- [x] 7. `src/monster/line_book.gd` (about 60 lines, L1-L5), `src/monster/voice.gd` (OS text-to-speech, deep and slow, growl, falls back to subtitles only), `src/monster/meta_watcher.gd` (MW1-MW5)
- [x] 8. `src/monster/jumpscare.gd` (J1-J3): face lunge, slit opening, screech, shake, flash; Gentle Sleep and Reduce flashing variants
- [x] 9. (Hideout finger marks HD4 carried to later) Wiring: `src/night/night.gd` (create the Tall One, forward noise, targets, caught flow, route log to RunState), `src/shell/hud.gd` (subtitles, heartbeat, eye, glitch), `src/night/hideout.gd` ("checked before" fingers and prompt)
- [x] 10. Tests: `tests/monster/` (hearing, sight and brain transitions as property tests; memory decay and save round trip; line choice never repeats too soon and never uses names); `tools/autopilot.gd` plays solo nights against it
- [ ] 11. Run GUT, the boot check and the autopilot; fix what fails
- [x] 12. `aidlc-docs/construction/monster/code/code-summary.md`; update `aidlc-state.md`, `audit.md`; commit on the branch
- [ ] 13. Launch the game for the user's playtest
