# NFR Requirements Plan - Change Request 6 (all units, done once)

Inputs: requirements N1-N7, the world and monster functional designs, the application design (net layer), and the first-build NFRs (`../house/nfr-requirements/`). Output goes to `../cr6/nfr-requirements/` and covers all four units.

## What I'll set without asking
- **Engine and tools stay the same**: Godot 4.7.2, typed GDScript, GUT, the in-project property-test harness, all art and sound made by code.
- **Built-in only for new features**: ENet for networking, Godot's UPnP class for the router, DisplayServer text-to-speech for the voice. No plugins or downloads.
- **Saves**: still under 2 MB, a bad save never crashes the game, and the rules stay the same for a given seed.
- **Network**: playable with 150 ms lag and 2% packet loss; only checked messages are accepted (N2, N3).

## Questions
Fill in each `[Answer]:` with a letter, or say "use your recommendations".

## Question 1
How smooth should the game be on your Mac with Detailed graphics on, now that the house is 4x bigger and has three floors? (For Change Request 5 you chose looks over frame rate, and later said it felt laggy.)

A) Keep it at least as smooth as now after the performance pass: median frame about 13 ms (about 75 fps), with no hitch over 50 ms when new rooms load. Looks stay as they are (Recommended)

B) A firm 60 fps or better, even if some effects get lighter when needed

C) Looks first: allow it to get slower for the bigger world

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("use your recommendations")

## Question 2
How long may a night take to load?

A) Under 3 seconds from the pad (or the morning) to playing (Recommended)

B) Under 1 second, even if the first view is a bit plainer for a moment

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("use your recommendations")

## Question 3
When someone types your address and connects, should they get in by themselves?

A) No. The host sees "Someone wants to join - Allow / Deny" and must allow it. Strangers who find your port can't wander in (Recommended)

B) Yes. Anyone with your address joins straight away

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("use your recommendations")

## Question 4
How should co-op be tested before you try it with a friend?

A) Automated: two copies on this Mac connect, with a built-in lag and packet-loss simulator (dev builds only) to prove that 150 ms and 2% loss still play smoothly (Recommended)

B) Only a basic connect-and-play test, without the lag simulator

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("use your recommendations")

## Question 5
Which computers must co-op and the monster's voice work on?

A) Mac and Windows, both directions (Mac hosts and Windows joins, and the other way). The voice uses each system's built-in speech (Recommended)

B) Mac only for now

X) Other (please describe after [Answer]: tag below)

[Answer]: A ("use your recommendations")

## Assessment checklist (after answers)
- [x] 1. Performance: frame time, streaming hitches, load time, monster tick cost, memory
- [x] 2. Network: latency, loss, bandwidth per player, timeouts, reconnect behaviour
- [x] 3. Security (network hygiene; the Security Baseline extension stays off): join approval, validation, limits, nothing executed
- [x] 4. Reliability: saves, disconnects, stuck-monster recovery, TTS fallback
- [x] 5. Usability and accessibility: subtitles, Gentle Sleep, Reduce flashing, firewall and port messages
- [x] 6. Maintainability and testability: GUT, PBT targets, autopilot, smoke and lag tests
- [x] 7. Tech stack decisions recorded
- [x] 8. Update `aidlc-state.md` and `audit.md`
