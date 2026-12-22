# CR16 code summary - the Screamer

| File | Change |
|---|---|
| `art/screamer-3d/build_screamer.py` | New. Signed-distance sculpt (openvdb), clinging hair strands (`strand()`), nails, 59-bone rig with the grinner's names plus finger4/toe4, vertex-colour smears baked to 4096 colour and normal maps, previews. `SCREAMER_QUICK=1` for a draft, `SCREAMER_SHOTS=a,b` to pick previews |
| `src/monster/model/screamer.glb` | The game's copy of the export |
| `src/house/house_layout.gd` | `night` stored by `generate()` |
| `src/monster/tall_body.gd` | `MODELS.screamer`, `SCREAMER_EVERY := 3`, `model_for_night(night)`; hair material made matte in `_dress()` |
| `src/monster/tall_one.gd` | `setup()` picks `model_for_night(layout.night)`; `WAIL_FOR`, `_wail_until`: at a chase start the Screamer plays `wail` and holds `mouth = 1` |
| `src/night/night.gd` | The guest plays the wail on its own state change to CHASE |
| `src/monster/jumpscare.gd` | The Screamer's catch plays `wail` instead of `roar` |
| `src/shell/synth.gd` | `_wail()`: 2.4 s rising, cracking, falling scream |
| `tools/closeup.gd` | `model=screamer` shows a night-3 house |
| `tests/monster/test_tall_body.gd` | Nights-to-monster table, the layout keeps its night, the Screamer's skeleton, planted feet, the wail exists |
