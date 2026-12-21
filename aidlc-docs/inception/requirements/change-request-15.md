# Change Request 15 - Our character, modelled

**Request (2026-12-21)**: "can you make me a 3d model for our character" (reference photo: a young man in a grey polo shirt with a chest pocket, dark straight-leg jeans, blue canvas low-top sneakers, short hair and a goatee).

**Answers (asked in chat, 2026-12-21)**: use it for the **co-op partner body** and the **first-person arms**; process **auto-approve**.

## Intent analysis
| | |
|---|---|
| Request type | New asset plus wiring: the dreamer's body |
| Scope | `art/character-3d/` (Blender build script, .blend, .glb, previews), `src/house/model/dreamer.glb`, `src/house/person_body.gd` (skinned model driven by its joints), `src/house/player.gd` (first-person hand and forearm), tests |
| Depth | Standard |

## The design
The outfit and build follow the reference; the face is a generic, original one (the reference is a photo of a real person, so the model is not a portrait of him).
- About 1.78 m, slim-athletic.
- Grey heather polo: collar, three-button placket, left chest pocket, short sleeves to mid upper arm, hem loose over the jeans.
- Dark indigo straight-leg jeans, hems resting on the shoes.
- Blue canvas low-top sneakers: white rubber soles and toe caps, white laces.
- Brown skin; short dark hair (a fade); a short goatee and moustache.

## Functional requirements
| ID | Requirement |
|---|---|
| D1 | A Blender build script makes the dreamer from scratch: mesh, vertex colours, skeleton, weights, previews, `.blend`, `.glb`, in `art/character-3d/` |
| D2 | Its skeleton matches the joints `PersonBody` already animates (hips, spine, chest, neck, head, thighs, shins, feet, upper arms, forearms, hands), so every stance (idle, walk, run, crouch, jump, fall, climb, mantle, dig, hide, crawl, slide) moves it |
| D3 | The co-op partner is this model instead of the block figure; the name tag, torch and head position keep working |
| D4 | The first-person hand holding the torch matches: brown skin, bare forearm |
| D5 | Plain graphics use lighter levels of detail; nothing else in the game changes |

## Non-functional
Blender 5.3, same pipeline as the monsters. About 25,000 triangles. Godot 4.7.2; existing tests pass.

## Extensions
Security / Resiliency: off. PBT: n/a beyond the existing partner tests; a test that every stance poses the skeleton without breaking bone lengths.

## Stages (auto-approved)
Requirements (this) -> Workflow Planning (single unit) -> Code Generation -> Build and Test.
