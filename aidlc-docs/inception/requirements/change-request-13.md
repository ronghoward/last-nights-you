# Change Request 13 - The Hollow: a second monster for the waterpark

**Request (2026-12-21)**: "Lets model this monster in blender so we can use it in the game" (with a reference photo: a gaunt, eyeless, pale humanoid with a long gaping mouth, arms hanging to its ankles and long splayed fingers and toes, in a yellow corridor).

**Answers (asked in chat, 2026-12-21)**: role **second monster, waterpark** (the grinning monster stays on ball-pit nights; the new one hunts the waterpark nights, same rules and animation code, its own body); process **auto-approve**.

## Intent analysis
| | |
|---|---|
| Request type | New asset plus a small enhancement: a second monster body chosen by map |
| Scope | `art/hollow-3d/` (new Blender build script, .blend, .glb, previews), `src/monster/model/hollow.glb`, `src/monster/tall_body.gd` (model chosen per map, finger and toe counts read from the skeleton, arm reach scaled), `src/monster/tall_one.gd`, `src/monster/jumpscare.gd`, `src/night/night.gd`, `tools/closeup.gd`, tests |
| Complexity | Moderate (the model is the bulk; the code change is small) |
| Depth | Standard |

## The design (our own take on the reference)
The reference photo is a mood guide, not a model to copy. The Hollow is our own creature with the same feeling:
- About 2.7 m when it straightens, but it stoops: shoulders rolled forward, head carried low and ahead of the chest.
- An eyeless head: a long, smooth, hairless skull with the eye sockets skinned over as shallow hollows.
- A long, vertical, gaping mouth that runs from under the nose ridge to the chin, black inside, with a ring of thin needle teeth set deep in. The `jaw` bone stretches it wider still.
- Emaciated body: ribs, a sunken belly, knobbed spine, sharp hips.
- Arms that hang to its shins, with five long, thin, many-jointed fingers that splay on the floor.
- Long feet with four long, splayed toes.
- Pale, sickly skin: a cold ivory with a faint yellow-grey, darker in the creases.

## Functional requirements
| ID | Requirement |
|---|---|
| H1 | A Blender build script makes the Hollow from scratch: sculpted mesh, teeth, nails, skeleton, baked skin textures, previews, `.blend` and `.glb`, in `art/hollow-3d/` |
| H2 | Its skeleton uses the same bone names and hierarchy as the grinning monster (root, hips, spine, chest, neck, head, jaw, shoulder/upper_arm/forearm/hand, thigh/shin/foot, finger and toe chains), so `TallBody` drives it unchanged. It may have more fingers (`finger4`) and toes (`toe4`) |
| H3 | Waterpark nights (even nights, `HouseLayout.map_kind`) use the Hollow; ball-pit nights keep the grinning monster, unchanged |
| H4 | `TallBody` reads finger and toe counts from the skeleton, and scales the hanging-arm reach to the model's arm length, so the long arms hang rather than bend |
| H5 | The catch (grab, pull to face, roar) works with the Hollow: its face, not its chest, comes up to the camera |
| H6 | The co-op guest sees the same monster as the host (both pick by night number) |
| H7 | The monster viewer (`tools/closeup.tscn`) can show either monster (`model=hollow`) |
| H8 | Rules, speeds, senses and the jaw/stance/act behaviour are unchanged |

## Non-functional
- Blender 5.3 (`blender --background --factory-startup --python build_hollow.py -- <out>`), same pipeline as `art/monster-3d/build_monster.py`.
- Game mesh about 50,000 triangles with automatic lower levels of detail; two 4096 skin textures (colour, normal), as before.
- Godot 4.7.2 / GDScript / GUT. The existing test suite keeps passing.

## Extensions
Security / Resiliency: off. PBT partial: the existing limb reach property test covers both bodies (PBT-03 invariant).

## Stages (auto-approved)
Requirements (this) -> Workflow Planning (single unit; User Stories, Application Design, Units, Functional/NFR/Infra design skipped: no new components, an existing body gains a model choice) -> Code Generation -> Build and Test.
