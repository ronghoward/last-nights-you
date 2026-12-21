# CR13 Code Generation Plan - The Hollow

Unit: hollow (single unit). Requirements: `inception/requirements/change-request-13.md`. Auto-approved.

- [x] 1. `art/hollow-3d/build_hollow.py`: sculpt (stooped torso, ribs, spine, long arms, five-finger hands, four-toe feet, eyeless head, vertical mouth), teeth and nails, skeleton with the shared bone names, weights, baked skin, previews, `.blend` and `.glb` (H1, H2)
- [x] 2. Run the build; review the previews; iterate on the look
- [x] 3. Copy `hollow.glb` to `src/monster/model/` and import it
- [x] 4. `src/monster/tall_body.gd`: model chosen by `use_model()`; per-model numbers (ball of foot, head height) read from the skeleton; finger and toe chains found from bone names; arm reach scaled (H4, H8)
- [x] 5. `src/monster/tall_one.gd`, `src/monster/jumpscare.gd`, `src/night/night.gd`: waterpark nights use the Hollow, including the catch (H3, H5, H6)
- [x] 6. `tools/closeup.gd`: `model=hollow` (H7)
- [x] 7. Tests: both bodies keep feet planted and reach property; map picks the model
- [x] 8. Verify: import, GUT suite, closeup stills of the Hollow in the game, autopilot on a waterpark night
- [x] 9. `construction/hollow/code/code-summary.md`, `art/README.md`
