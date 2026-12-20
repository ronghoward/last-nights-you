# CR10 Code Generation Plan - the grinning monster (unit: monster)

Requirements: `inception/requirements/change-request-10.md`. Auto-approved (user choice, 2026-12-20). Branch `cr10-grinning-monster`.

- [x] 1. `src/monster/model/monster.glb`: the model, imported by Godot (G1)
- [x] 2. `src/monster/tall_body.gd`: rebuilt on the model's skeleton; planted steps, stances, look, idle acts, wall touch (G1-G6)
- [x] 3. `src/monster/tall_one.gd`: picks acts and pauses for them; chase posture; eye height (G4, G5, G9)
- [x] 4. `src/monster/jumpscare.gd`: grab, pull, roar (G7)
- [x] 5. `src/shell/synth.gd`: roar and sniff sounds (G5, G7)
- [x] 6. `src/net/protocol.gd`, `src/night/night.gd`: stance and act travel to the guest (G8)
- [x] 7. Tests: reach property, planted feet, acts, pose packing; existing tests kept
- [x] 8. `tools/closeup.gd`: the viewer shows the new acts
- [x] 9. Verify: GUT, coop_smoke both sides, autopilot night, pictures of every pose
- [x] 10. Docs

## Deviations
- `TallBody.skin()`, `claw_material()` and `skin.gdshader` served only the old generated body and were removed; `Night.monster_stance()` is replaced by the pose code sent by the host.
- Footsteps now sound when a foot lands, not every 1.4 m.
- He stands still during an idle act (1.6-3.8 s, every 8-17 s while calm), so he covers slightly less ground than before when nobody is noticed.
- The catch sequence is longer: 2.7 s (was 1.6 s), Gentle Sleep 1.6 s (was 0.8 s).

## Verification
- GUT 164/164 (1861 asserts), 9 new tests, incl. a property test that a limb reach never stretches a bone.
- coop_smoke: both exit 0, no corrections. autopilot seed=35 nights=1: WON, caught once.
- Filmed on a plain floor: planted feet drift 0.1 cm walking, stalking and sprinting; worst hand drift 4.4 cm on all fours.
- Frame time in one room at 1600x900: old and new both about 8.3 ms, the display's 120 fps cap, so any GPU difference below the cap was not measured. Script cost 0.06-0.09 ms a frame (was 0.02).
- Not verified: a person playing it, how the roar and sniff sound, plain graphics by eye, exported builds, two real computers.

## Follow-up: into the vents (G10)
- [x] `tall_one.gd`: routes into, along and out of ducts; follows whoever he saw go in; catches only inside the duct
- [x] `tall_body.gd`: the body tips along a shaft when crawling up or down
- [x] `night.gd`: the prompt says "It is in the vent with you"
- [x] 6 new tests; GUT 170/170 (1905 asserts), coop_smoke both exit 0, autopilot seed=35 one night WON
- Found and fixed: any height between floors counted as a duct, so he crawled up ladders and through drops at 1.4 m/s. He now climbs at 1.8 m/s and drops at 7 m/s, as the constants always said.
