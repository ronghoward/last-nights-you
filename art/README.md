# Art: concept and prototype

**This folder holds prototype / concept art and the Blender source of the monster.** The game does not load anything from here, and `.gdignore` keeps Godot from importing it or including it in builds.

## Monster
![Monster concept, version 1](monster-concept-v1.png)

| | |
|---|---|
| File | `monster-concept-v1.png` (1024 x 1536) |
| Status | Prototype / concept, version 1 |
| Date | 2026-12-20 |
| Made with | Qwen-Image-2.1, run locally through ComfyUI (AI-generated), seed 7302 |

### Key features
- **Smile**: the main source of the creepiness. A huge, lopsided, open grin with both corners pulled up past the sides of the face, one higher than the other.
- **Eyes**: large, hollow black sockets with wrinkled rims.
- **Head**: wide, pale, hairless and tilted to one side.
- **Body**: tall and gaunt, with exposed ribs and a ridged spine.
- **Limbs**: very long, thin arms, clawed hands, and three-toed clawed feet.

### To settle before 3D modeling
- Finger count: some fingers are hidden or overlap.
- Lower legs: there is an extra ankle-like joint above the feet, which affects the rig.
- Neck: the jaw hides most of it. An earlier draft had a longer, ribbed neck.
- Teeth: currently fairly even. Thinner, more crooked teeth may be creepier.
- Only one view exists. Front, side and back views are still needed.

### 3D prototype
![3D prototype, posed](monster-3d/preview-posed.png)

The current 3D version, in `monster-3d/`, is the **source of the monster in the game** (change request 10). The game loads its own copy, `src/monster/model/monster.glb`; after a rebuild, copy the new file there.

| File | What it is |
|---|---|
| `monster.blend` | Blender 5.3 file: mesh, teeth, claws and skeleton |
| `monster.glb` | Export for Godot. Loads in Godot with its skeleton; the game animates it in code (`src/monster/tall_body.gd`) |
| `build_monster.py` | The script that generates everything |
| `preview-*.png` | Renders: front/side/back, head close-ups, head from the side and back, upper back, feet, posed |

About 3 m tall, 55,418 triangles, 51 bones (including a `jaw` bone that opens the mouth). The skin uses two baked 4096 x 4096 textures (colour and normal map) stored inside the `.blend` and `.glb`; teeth and claws use vertex colours. This version uses four fingers (including the thumb) and three toes.

Rebuild (overwrites files in the output folder, so hand edits to `monster.blend` there are lost):
```bash
blender --background --factory-startup --python build_monster.py -- <output folder>
```

### Source note
The look was inspired by a reference drawing whose artist and license are not recorded here. Check its origin before using a close likeness in a released game.

## The Hollow (change request 13)
![The Hollow, posed](hollow-3d/preview-posed.png)

The waterpark's monster. The ball-pit nights keep the grinning monster above; even nights (the waterpark) bring the Hollow. It is our own creature, made from a reference photo used only as a mood guide: an eyeless, stooping thing about 2.6 m tall, with a long vertical gape full of needle teeth, ribs and spine showing through pale, faintly yellow skin, arms that hang to its shins with five long fingers, and four long splayed toes.

| File | What it is |
|---|---|
| `hollow-3d/build_hollow.py` | The script that generates everything (same pipeline as `build_monster.py`) |
| `hollow-3d/hollow.blend` | Blender 5.3 file: mesh, teeth, nails and skeleton |
| `hollow-3d/hollow.glb` | Export for Godot; the game loads its own copy, `src/monster/model/hollow.glb` |
| `hollow-3d/preview-*.png` | Renders: front/side/back, head front/three-quarter/side, gape open, hand, feet, posed |

About 55,800 triangles and 59 bones. The bone names match the grinning monster's, plus `finger4` and `toe4`, so `src/monster/tall_body.gd` drives both bodies. The skin uses two baked 4096 x 4096 textures (colour and normal map); teeth and nails use vertex colours. The build takes about 25 seconds.

Rebuild (overwrites files in the output folder), then copy `hollow.glb` to `src/monster/model/`:
```bash
blender --background --factory-startup --python build_hollow.py -- <output folder>
```
For a quick draft, set `HOLLOW_QUICK=1` (coarser sculpt, small textures); `HOLLOW_SHOTS=front,head-gape` renders only the named previews.

See it in the game: `godot --path . res://tools/closeup.tscn -- model=hollow` (add `night=monster` or `night=scare` to see it on a waterpark night or catching you).

## The Screamer (change request 16)
![The Screamer's face](screamer-3d/preview-head-front.png)

The third monster. Every third night (3 and 6) it hunts instead of the map's own monster. Our own creature from a reference image used as a mood guide: a starved, upright thing about 2.6 m tall with a long pale face covered in vertical smears, two black sockets that drag down the cheeks, a hole for a nose and a mouth stuck open in a scream. Lank wet black hair lies close to the skull, swept back from a bare brow. A man's arms with five bony fingers, four long gripping toes.

| File | What it is |
|---|---|
| `screamer-3d/build_screamer.py` | The script that generates everything (same pipeline as `build_hollow.py`) |
| `screamer-3d/screamer.blend` | Blender 5.3 file: mesh, hair, nails and skeleton |
| `screamer-3d/screamer.glb` | Export for Godot; the game loads its own copy, `src/monster/model/screamer.glb` |
| `screamer-3d/preview-*.png` | Renders: front/side/back, head front/three-quarter/side, scream, hand, feet, posed |

About 85,400 triangles (52,000 skin, 32,000 hair) and 59 bones with the Hollow's names. Skin: two baked 4096 x 4096 textures; hair and nails use vertex colours. The build takes about 25 seconds.

Rebuild, then copy `screamer.glb` to `src/monster/model/`:
```bash
blender --background --factory-startup --python build_screamer.py -- <output folder>
```
`SCREAMER_QUICK=1` makes a fast draft; `SCREAMER_SHOTS=front,head-front` renders only the named previews.

See it in the game: `godot --path . res://tools/closeup.tscn -- model=screamer` (add `night=scare` to be caught by it).

## Your hands (change request 18)
![Your hands](hands-3d/preview-pair.png)

The dreamer's own forearms and hands, as you see them in first person. The right arm is sculpted (forearm, palm, knuckles, tendons, veins, four fingers, thumb, nails) and mirrored for the left. The skin matches the dreamer, with lighter palms. Each hand has a forearm bone, a hand bone and three bones for every finger and the thumb (34 bones in all); the game bends every joint itself (`src/house/fp_arms.gd`).

| File | What it is |
|---|---|
| `hands-3d/build_hands.py` | The script that generates everything |
| `hands-3d/fp_arms.blend` | Blender 5.3 file |
| `hands-3d/fp_arms.glb` | Export for Godot; the game loads its own copy, `src/house/model/fp_arms.glb` |
| `hands-3d/preview-*.png` | Renders: back of the hand, palm, both arms, a fist |

About 26,000 triangles a hand and two baked 2048 skin maps. Rebuild with `blender --background --factory-startup --python build_hands.py -- <output folder>` (`HANDS_QUICK=1` for a draft), then copy `fp_arms.glb` to `src/house/model/`.

## The dreamer (change request 15)
![The dreamer](character-3d/preview-34.png)

The player character, seen by a co-op partner. The outfit and build follow a reference photo: a grey polo with a chest pocket and three buttons, dark straight-leg jeans, blue canvas low-top sneakers with white soles, short hair and a goatee. The face is a generic, original one, not a portrait of the person in the photo.

| File | What it is |
|---|---|
| `character-3d/build_dreamer.py` | The build script (sculpt, vertex colours, rig, previews) |
| `character-3d/dreamer.blend`, `dreamer.glb` | Blender file and Godot export; the game loads `src/house/model/dreamer.glb` |
| `character-3d/preview-*.png` | Front, side, back, three-quarter, face, feet, mid-stride |

About 26,000 triangles and 17 bones, one per joint that `src/house/person_body.gd` animates. The arms are sculpted separately from the body so a hand never pulls the hips with it; each part only follows its own bones. Colours are vertex colours (stored linear). Build time is about 5 seconds.

```bash
blender --background --factory-startup --python build_dreamer.py -- <output folder>
```
See it in the game: `godot --path . res://tools/closeup.tscn -- night=partner pose=walk` (also idle, run, crouch, climb, crawl, slide, hide).
