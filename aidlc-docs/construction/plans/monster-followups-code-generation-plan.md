# Code Generation Plan - Unit 2 monster follow-ups (CR6)

Scope the user approved 2026-12-12 ("go with your recommendation"): all six follow-ups from the
monster code summary's "Not done yet" list plus the known gaps, then verification, on branch
`cr6-floors-coop`. Never commit `claude-qwen4.sh` or `kill-ollama.sh`.

## Context
- **Design**: `../monster/functional-design/` (rules HD, SP, AM, CU, M; `body-and-animation.md`
  pose table and detail levels).
- **Covers**: monster plan steps 2 (rest) and 11; known gaps in `aidlc-state.md`.
- **Depends on**: units 1-2 as released (v2.1.0). **Used by**: unit 3 game (lobby) - untouched here.

## Steps
- [x] 1. `src/monster/synth` sounds in `src/shell/synth.gd`: `claw_scrape` (hooked nails on hard
  floor), `monster_breath` (deep wet rasp, distinct from the player's `breath`), `joint_crack`
  (dry snap); wire into `tall_one.gd` (scrape on hard-floor steps and hideout checks, breath loop
  while present, cracks on state changes and drop landings)
- [x] 2. Poses in `src/monster/tall_body.gd` (`climb`, `drop`, `duck`, `check` stances) and
  `src/monster/tall_one.gd` (`_animate` mapping): hand-over-hand climb on ladders and nets, fold
  and drop through gaps landing in a crouch then straightening, duck low under lintels and
  hatches, lean over a hideout with claws on the lid while checking
- [x] 3. HD4: `HabitMemory.checked` (hideout ids checked by the Tall One, week scope, saved in v4
  data, forgotten with damaged memory); `Hideout.checked` set on load and when a check lands;
  night prompt "Hide (it checked here before)"
- [x] 4. Ambush and cut-off tuning per CU/AM: intercept 6-12 m ahead along the target's heading,
  picked from nearest unfound key room, exit or next link, on a route not through the target;
  ambush springs when the target is below or beside the spot
- [x] 5. Netting-duct fix in `src/house/house_builder.gd`: cut the padded rail where a duct
  passes through a netting wall
- [x] 6. Plain-graphics detail levels in `tall_body.gd`: fewer tube rings and teeth when
  `Store.settings.detailed` is off (about 8k vs 40k triangles), relief left to the shader
- [x] 7. `tools/closeup.gd`: keys for the new stances (6 climb, 7 drop, 8 duck, 9 check)
- [x] 8. Tests in `tests/monster/`: checked-hideout persistence and prompt data, intercept and
  ambush behaviour, body pose selection per activity
- [x] 9. Verify: GUT suite, boot check, full seed-35 week autopilot; fix what fails
- [x] 10. Update `monster/code/code-summary.md`, `aidlc-state.md`, `audit.md`; commit on the branch

## Deviations (recorded)
- One commit for the batch instead of one per item (all are unit 2 polish; the user approved the
  batch as one).