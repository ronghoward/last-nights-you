# Story Traceability - Unit 2: monster (CR6)

| Story | Criterion | Rule | Test |
|---|---|---|---|
| S26 | One monster with the sketch's shape | body-and-animation proportions | Scene: one TallOne per night; body height near 3 m, arms reach the floor; closeup render [P] |
| S26 | No past selves anywhere | Echo removal (unit 1) | Unit: no Echo class; scene: no echo nodes |
| S27 | Detailed body and skin | body-and-animation mesh and skin | Closeup renders at both detail levels [P] |
| S27 | Foot plant, drag, knuckle-walk, twitch, climb | animation table | Scene: feet stay within 3 cm of the floor while walking; climb pose on a ladder; run uses arms; [P] for the look |
| S27 | Breathing and joints heard | animation table | Scene: positional players exist and play; [P] for the sound |
| S28 | Hears each noise kind at its range | H1, unit 1 noise table | Unit (Hearing): range and strength per kind |
| S28 | Through floors quieter | H1 | Unit: factors 1, 0.33, 0.1 |
| S28 | Goes to the loudest recent sound | H5, B | Unit (brain): two noises, it picks the stronger |
| S29 | All eight states reachable | B | Unit (brain): scripted senses drive every transition |
| S29 | Uses links, predicts, checks hideouts | SP4, CU, HD | Scene: it climbs a ladder to reach a player; brain unit test for cut-off; hideout check scene |
| S29 | Gives up after a while | B (8 s) | Unit (brain) |
| S29 | Co-op target choice | Target score | Unit (brain) with two targets; [N] in unit 4 |
| S30 | Sees in its cone; beam from farther | V1-V4 | Unit (Sight): cone, range, crouch; beam seen at 30 m |
| S30 | Reacts to a beam on its face | V5 | Unit (brain): beam_on_face leads to a freeze then CHASE |
| S31 | Remembers routes, hideouts, jumps, keys, escapes | M1, M2 | Unit (HabitMemory): learn from a synthetic log |
| S31 | Checks those places first | Roam goals | Unit: places_to_check ranks the heaviest rooms first; autopilot week [A] |
| S31 | Fingers on checked hideouts | HD4 | Scene |
| S31 | Resets each week; survives save and load | M4 | Unit: round-trip through SaveCodec v3 (PBT-03 round-trip over random memories); new week means empty |
| S32 | Lines about actions; deep voice and growl | L1, L3, voice pipeline | Unit (LineBook) slot filling; [P] for the voice |
| S32 | Subtitles always | L6 | Scene: the Hud shows the subtitle for every line |
| S32 | Rate; Gentle Sleep rarer and gentler | L2, L5 | Unit (LineBook) timing and filtering |
| S32 | No voice installed still works | voice pipeline step 5 | Unit: has_tts false still gives a subtitle |
| S33 | Remarks on pause, focus, time, quit, settings | MW1, MW2 | Unit (MetaWatcher) with fake events |
| S33 | Lobby messages; glitch | MW3, MW4 | Unit: messages produced; [P] |
| S33 | No glitch flash with Reduce flashing | MW3 | Scene |
| S33 | Never the name or outside files | L1, MW5 | Unit: templates contain only known slots; code review: no OS user or file APIs |
| S34 | Full jumpscare | J1 | [P]; scene: the sequence runs and finishes |
| S34 | Gentle version | J2 | Scene: no lunge, shorter |
| S34 | Reduce flashing version | J3 | Scene: no shake or flash |

Every criterion of S26-S34 traces to a rule and a test or playtest.
