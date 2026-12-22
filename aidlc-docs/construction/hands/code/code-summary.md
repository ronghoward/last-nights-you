# CR18 code summary - hands you can see

| File | Change |
|---|---|
| `art/hands-3d/build_hands.py` | New. SDF sculpt of the right forearm and hand (palm ellipsoids, finger tubes along curled chains, thumb, nails, tendons, veins, knuckles), mirrored left, 34-bone rig, baked colour/normal, previews (back, palm, pair, fist). `HANDS_QUICK=1`, `HANDS_SHOTS=a,b` |
| `src/house/model/fp_arms.glb` | The game's copy |
| `src/house/fp_arms.gd` | New `FirstPersonArms`: loads the model, `arrange(side, wrist, hand basis, along, grip, spread)` poses forearm, wrist and every finger joint in camera space (left mirrored); keeps the torch in the right fist |
| `src/house/player.gd` | The old blocky hand and forearm removed; the torch rebuilt round its own origin and handed to `arms`; `_pose_arms()` replaces the old arm sway: torch hand and loose hand, walk swing, run pump, climb reach, palms-down crawl/mantle/slide, hidden |
| `tools/chase_pilot.gd` | `stand=1` |
| `tools/autopilot.gd` | A `vent` still while crawling |
| `tests/house/test_fp_arms.gd` | Bones, wrists land where asked (left mirrored), a grip folds the fingers into the palm, the torch stays in the fist |
