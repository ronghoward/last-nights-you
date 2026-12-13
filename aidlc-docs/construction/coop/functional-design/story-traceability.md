# Story Traceability - Unit 4: co-op (CR6)

Every acceptance criterion of S42-S50 maps to a rule and a test. `[T]` = unit test, `[N]` = network/integration test (coop_smoke), `[P]` = property test.

| Story | Criterion | Rule | Test |
|---|---|---|---|
| S42 | Standing on the Co-op pad opens Host or Join; Cancel returns to the lobby | C1, C2 | test_coop_panel: pad opens panel; cancel closes |
| S43 | Host shows my address and the port (default 24567, changeable) | P1, C3, H1 | test_protocol/test_session: port from settings; panel shows address:port |
| S43 | The game tries to open the port on my router; says whether it worked, else which port to forward | P2, P3 | test_session: UPnP attempt; panel reports success/failure [P] |
| S43 | Only one guest can join; a third connection is refused | H4 | test_session: second peer gets REFUSE(full) [N] |
| S44 | Join accepts an IP or host name, with optional `:port` | C4, H2 | test_protocol: address parse [T] |
| S44 | On success I appear in the host's lobby next to them | H5 | coop_smoke: guest appears in host lobby [N] |
| S44 | Wrong address or no answer: clear message after at most 10 s, back in my lobby | H6 | test_session: join timeout message [N] |
| S44 | A different game version is refused with "Your friend has a different version" | H3 | test_protocol: version mismatch -> REFUSE [T][N] |
| S45 | The night starts only when both players stand on the pad | C6 | coop_smoke: night starts on both pads [N] |
| S45 | Both see the same house, keys, gaps, hideouts, doors, ball sprays | A1, A3 | coop_smoke: same world on both [N] |
| S45 | Either player can dig a key; it is gone for both | A4 | coop_smoke: guest digs, key gone for host [N] |
| S45 | The Waking Door opens for both; won when both reach it | A5 | coop_smoke: door + win for both [N] |
| S46 | Partner is a full body: walk, run, crouch, jump, climb, dig, hide, flashlight | S4 | test_partner: anim flags drive PersonBody [N][P] |
| S46 | A name tag shows "Host" or "Guest" | S4 | test_partner: name tag [N] |
| S46 | Hear their footsteps and breathing, see their flashlight beam, in 3D | S5 | test_partner: 3D audio + beam [P] |
| S47 | Pit fall: respawn next to partner if alive, else at start | R2, R3 | test_coop_rules (unit 3) + coop_smoke respawn [T][N] |
| S47 | Caught: jumpscare, one Lucidity lost, respawn next to partner after 10 s | R1, R4 | test_coop_rules + coop_smoke catch [T][N] |
| S47 | Night lost only if both caught at once | R4 | test_coop_rules.is_night_lost (unit 3) [T] |
| S48 | Host's week loaded and saved; guest's save untouched | W1 | coop_smoke: host save used [N] |
| S48 | Morning on both; only host buys | W2, W3 | test_morning_readonly: guest buy inert [N] |
| S49 | Guest leaves: host gets message, continues solo | D1 | coop_smoke: guest leaves [N] |
| S49 | Host leaves/drops: guest gets message, returns to lobby | D2, D3 | coop_smoke: host leaves [N] |
| S50 | 150 ms latency + 2% loss: partner/monster smooth (interpolated) | S3 | test_interpolator: smooth through latency [T][P] |
| S50 | Guest sends only own input/actions; malformed/oversized dropped | N1-N7 | test_protocol/test_move_check: hygiene [T] |

## Notes
- S29's co-op target choice and S32's voice on the guest (unit 2 stories) are re-checked in the coop_smoke test (per the story map note).
- The pure rules (respawn point, lost night, caught respawn delay) are unit 3's `CoopRules`; unit 4 calls them and the smoke test exercises them over the network.
- N7 (property-based testing): generated messages round-trip encode/decode; MoveCheck rejects impossible moves.