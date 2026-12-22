# Change Request 16 - The Screamer: a third monster

**Request (2026-12-22)**: "can you make another monster form, [Image #3] in blender" (reference image: a pale, smeared, streaky face fading into black, two large dark eye sockets, a dark nose hole, a tall open screaming mouth, ragged dark hair).

**Answers (asked in chat, 2026-12-22)**: role **third full monster** (hunts on its own, swapping in on some nights alongside the grinner and the Hollow); shape **face on a full body** (gaunt, walking, rigged like the other monsters); process **auto-approve**.

## Intent analysis
| | |
|---|---|
| Request type | New asset plus a small enhancement: a third monster body chosen by night |
| Scope | `art/screamer-3d/` (Blender build script, .blend, .glb, previews), `src/monster/model/screamer.glb`, `src/house/house_layout.gd` (layout remembers its night), `src/monster/tall_body.gd`, `src/monster/tall_one.gd`, `src/monster/jumpscare.gd`, `src/night/night.gd`, `src/shell/synth.gd`, `tools/closeup.gd`, tests |
| Complexity | Moderate (the model is the bulk) |
| Depth | Minimal to standard |

## The design
Our own creature built from the mood of the image:
- About 2.6 m, upright and starved: ribs, a pinched waist, knobbed spine, shoulders shrugged up round a long neck.
- A long human skull. Two big black eye sockets that drag down the cheeks, a black hole for a nose, and a long mouth stuck open in a scream that goes straight down the throat. No teeth showing. The `jaw` bone opens it wider.
- Lank, wet black hair that lies close to the skull, swept back from a bare brow and hanging to the neck at the sides and back.
- Chalk-white skin covered in thin vertical smears, brightest on the face, fading darker towards the feet. Black runs down from the eyes.
- A man's arms (to mid-thigh), five bony fingers with dark nails, four long gripping toes.

## Functional requirements
| ID | Requirement |
|---|---|
| S1 | A Blender build script makes the Screamer from scratch: sculpted mesh, hair, nails, skeleton, baked skin textures, previews, `.blend` and `.glb`, in `art/screamer-3d/` |
| S2 | Its skeleton uses the grinner's bone names and hierarchy, plus `finger4` and `toe4`, so `TallBody` drives it unchanged |
| S3 | Every third night (3 and 6 in the week: one ball-pit night, one waterpark night) the Screamer hunts instead of the map's own monster; other nights are unchanged |
| S4 | The co-op guest sees the same monster (both pick by night number, which the layout now keeps) |
| S5 | When it starts a chase it screams: a long wail at its head, jaw wide open for the length of it. The guest hears it too |
| S6 | The catch works with the Screamer, and its catch sound is the wail instead of the roar |
| S7 | The morning screen and hints name it "The Screamer" |
| S8 | The monster viewer shows it (`closeup.tscn -- model=screamer`) |
| S9 | Rules, speeds and senses are unchanged |

## Non-functional
- Blender 5.3 (`blender --background --factory-startup --python build_screamer.py -- <out>`), the same pipeline as the Hollow. About 85,000 triangles (52,000 skin, 32,000 hair), two 4096 skin textures.
- Godot 4.7.2 / GDScript / GUT. The existing test suite keeps passing.

## Workflow (auto-approved)
Requirements (this file) -> Code Generation (one unit) -> Build and Test. User stories, application design, units, functional/NFR/infrastructure design skipped: one new asset inside existing component boundaries.
