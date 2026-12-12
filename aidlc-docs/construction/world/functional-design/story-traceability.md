# Story Traceability and Echo Removal - Unit 1: world (CR6)

## Acceptance criteria to rules and tests
| Story | Criterion | Rule | Test |
|---|---|---|---|
| S19 | Three floors 4.2 m apart; every room reachable | G1, I1 | PBT: reachability over generated seeds and sizes |
| S19 | Ramps and ladders join each floor | G6, G7 | Unit: every floor pair has at least 1 ramp, 2 ladders, 1 net at size 6 |
| S38 | Grab, climb by look, let go by jump | M3 | Scene: player driven into a ladder climbs to the upper floor and steps off; jump releases |
| S38 | Climbing makes noise | N (ladder) | Scene: `noise` emitted with kind ladder while climbing |
| S20 | Up to 12x12, growing from night 1 to 7 | G1, I6 | Unit: size_for_night; PBT: only grows |
| S20 | Frame time near the baseline; no stall over 50 ms | S1-S5 | Autopilot frame report (NFR stage sets the exact gate) |
| S21 | Stand on the listed pieces | G13 | Scene: player placed on each standable kind stays on top |
| S21 | Mantle onto edges up to 1.4 m | M2 | Scene: jump at a 1.2 m block ends on top; a 1.6 m one does not |
| S22 | New pieces exist | G12 | Unit: pieces of each new kind appear across seeds |
| S22 | Walkable route through every room | G14, I5 | PBT: door connectivity per room |
| S23 | Upper gaps drop safely | G9, M5, I4 | PBT: landing clear; Scene: drop from Fl.2 lands on Fl.1 alive |
| S24 | Pit at least 30 m deep | M6, PIT_BALLS | Scene: falling in a deadly gap reaches -30 and emits died(pit) |
| S24 | Gap never on spawn, exit, key or only route | G5, G16, I2-I4 | PBT |
| S24 | Edge visible in the dark | G11 | Playtest [P] |
| S37 | Toggle with click | F1 | Scene: toggle sets FLASH and emits flash_click |
| S37 | Drain, recharge, flicker | F2-F4 | Unit (Battery): charge stays in 0..1; 180 s to empty; 360 s to full; lock-out until 10% (PBT-02 invariant: charge bounds under random on/off sequences) |
| S37 | HUD battery | Hud battery meter | Scene: meter visible after toggle; colours by charge |

All criteria of S19-S24, S37 and S38 trace to a rule and a test or playtest.

## Echo removal: files touched in unit 1
| File | Change |
|---|---|
| `src/echo/*` | Deleted (echo, echo_brain, echo_track, pale_body, perception, skin.gdshader). The skin shader moves to `src/monster/` in unit 2; until then it is kept in git history only |
| `src/night/night.gd` | Echo spawning, shadowing, suspicion, chasers, caught path and track recording removed; pit death and respawn added |
| `src/night/run_state.gd` | Tracks and shadow Insight removed; Insight 1 per key |
| `src/night/save_codec.gd` | Version 3 without tracks; version 2 means start fresh |
| `src/night/hideout.gd` | "Occupied by a self" logic removed (unit 2 adds "checked before") |
| `src/shell/hud.gd` | Eye, warning flash and chaser counts idle; battery meter and fall fade added |
| `src/shell/dream_map.gd` | Past routes removed; floor view |
| `src/shell/main.gd`, `screens.gd`, `backdrop.gd` | Caught-by-a-day text and pale backdrop removed; flow otherwise unchanged until unit 3 |
| `src/shell/controls.gd` | lantern renamed flashlight |
| `src/house/dream_light.gd`, `player.gd` | Lantern replaced by Flashlight |
| `tests/echo/*` | Deleted |
| `tests/night/*`, `tests/shell/*`, `tests/support/gen.gd` | Echo and track generators and assertions removed; floor-aware generators added |
| `tools/autopilot.gd` | Routes with NavGraph across floors to keys and the exit; no echo dodging |
| `tools/closeup.gd` | Disabled until unit 2 (it renders the monster) |
