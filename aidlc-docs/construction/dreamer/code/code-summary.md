# CR15 Code Summary - The dreamer

## Created
- `art/character-3d/build_dreamer.py` (+ `.blend`, `.glb`, previews): the dreamer, sculpted as two distance fields (body, arms), coloured by nearest part, 17-bone rig with per-part bone limits.
- `src/house/model/dreamer.glb`.
- `tests/house/test_person_body.gd`: every bone tied to a joint; no stance stretches a bone; head height.

## Modified
- `src/house/person_body.gd`: the primitive figure is replaced by the model; each bone follows its joint (`_dress`, `_pose_bones`); `SHOULDER` 0.17 -> 0.20 to match the model; dead primitive-mesh code removed.
- `src/house/player.gd`: first-person hand and forearm in the dreamer's skin, no pyjama sleeve.
- `tools/closeup.gd`: `night=partner pose=...`.

## Verification
- GUT 193/193 (3841 asserts). Co-op smoke (host + guest on localhost): both PASS, no corrections.
- Stills: the partner walking and crawling in the ball-pit; first-person brown hand.

## Still to check by a person
- The partner in a real two-computer co-op night; how the face reads up close.
