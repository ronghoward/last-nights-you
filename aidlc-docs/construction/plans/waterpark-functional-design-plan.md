# Functional Design Plan - unit: waterpark (CR12)

**Approval mode**: auto-approve (AI answers and approves)
**Status**: COMPLETE

## Steps
- [x] Analyze unit context (application design + W1-W9 + extension-point analysis)
- [x] Create plan with questions
- [x] Answer questions (auto-approve)
- [x] Analyze answers for ambiguity (none - decisions are concrete)
- [x] Generate `waterpark/functional-design/business-logic-model.md`
- [x] Generate `waterpark/functional-design/business-rules.md`
- [x] Generate `waterpark/functional-design/domain-entities.md`
- [x] Present completion and approve (auto)

## Questions and answers

**Q1**: Exact night-to-map rule boundary?
[Answer]: `kind = waterpark if night % 2 == 0 else ballpit`, for night >= 1. Night 1 ball-pit, night 2 waterpark, alternating through the week and endless mode.

**Q2**: How many and which waterpark furniture pieces per room?
[Answer]: Scale with room openness like ball-pit furnishing: 0-1 `tube` (spiral slide) per room on rooms with a link or large area, 1-2 `scaffold`/`rusty_stairs` clusters, 1-3 `debris` piles. No piece may block a doorway, vent mouth or hole lip; standable pieces keep the same stand/crouch contract as ball-pit pieces.

**Q3**: Slide accent colours?
[Answer]: Blue, yellow, orange assigned per room from the existing theme rotation so the three slide colours appear across the map like the reference image.

**Q4**: What happens to keys in the waterpark?
[Answer]: Keys still bury in floor-level spots via `key_spots(room)`; hint text changes to waterpark wording. Reachability rules unchanged (PBT-03 verifies).

**Q5**: Waterpark death/respawn?
[Answer]: Identical mechanics - fall below KILL_DEPTH fires `died(&"pit")`, Night respawns. Only cosmetic strings may vary. BallSpray splash is skipped (null-guard).

**Q6**: What must stay byte-identical?
[Answer]: All ball-pit (odd-night) behaviour: generation, looks, furniture, balls, spray, text. The existing GUT suite must pass unmodified.