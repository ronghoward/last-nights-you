# CR13 Code Summary - The Hollow

## Created
- `art/hollow-3d/build_hollow.py`: Blender build script (sculpt, teeth, nails, 59-bone rig, weights, baked skin, previews, `.blend`, `.glb`). Draft mode `HOLLOW_QUICK=1`; `HOLLOW_SHOTS` picks previews.
- `art/hollow-3d/hollow.blend`, `hollow.glb`, `preview-*.png`
- `src/monster/model/hollow.glb` (+ extracted `hollow_skin_color.jpg`, `hollow_skin_normal.jpg` on import)

## Modified
- `src/monster/tall_body.gd`: `MODELS` table (path, ball of foot, head centre, skin tint, name); `_init(id)`, `use_model()`, `model_for_map()`, `display_name()`; finger chains (incl. `finger4`) and toe count read from the skeleton; stance hip heights scaled by the hips bone height (`HIP_BASE` 1.62) and hanging-arm reach by arm length (`ARM_BASE` 1.042); hip-joint offset read from the rig. `BALL` and the hard-coded head point are gone (H2, H4, H8).
- `src/monster/tall_one.gd`: `setup()` picks the body from `layout.kind` (H3, H6).
- `src/monster/jumpscare.gd`: `play(..., kind)` builds the monster that caught you; start height from its head (H5).
- `src/night/night.gd`: the three catches pass `tall.body.kind`; morning/lost-night text uses `display_name()` ("The Hollow" on waterpark nights).
- `tools/closeup.gd`: `model=hollow`; with `night=monster|scare` it boots night 2 (H7).
- `tests/monster/test_tall_body.gd`: helper takes a model; new tests for the Hollow's planted feet, grab, skeleton (5 fingers, 4 toes, longer arms, lower head), per-map choice and model swap.

## Verification
- Import clean. GUT: 182/182 tests, 1944 asserts.
- Autopilot `seed=3 from=2 nights=1` (waterpark, the Hollow): night 2 escaped in 1:28, 3 keys, 0 falls, exit 0. Same result as CR12, so the rules are unchanged (H8).
- Closeup stills of the Hollow standing, stalking, and the catch on a waterpark night all render correctly.
- Exit-time "leaked" messages also appear with the grinning monster (they were already there before CR13).

## Still to check by a person
- How it looks and moves in play on the waterpark, in particular the long arms in the gallop, the crawl in vents and the climb.
- Plain graphics (LOD) on the new mesh.
