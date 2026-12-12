# Code Generation Plan - Unit 1: world (Change Request 6)

Single source of truth for unit 1 code generation. Approved by the AI under the user's authorisation of 2026-12-12T15:35:00Z ("approve your recommendations until the world is playable").

## Context
- **Stories**: S19, S20, S21, S22, S23, S24, S37, S38 (S25 partial: plain respawn at start).
- **Design**: `../world/functional-design/` (rules G, I, M, F, N, S), `../cr6/nfr-requirements/`, `../cr6/nfr-design/`.
- **Workspace**: Godot project at the repo root; code in `src/`, tests in `tests/`, tools in `tools/`. Brownfield: modify files in place, no duplicates.
- **Branch**: `cr6-floors-coop`. One commit for the unit (docs and code), excluding files this workflow did not write (`claude-qwen4.sh`, `kill-ollama.sh`).
- **Depends on**: nothing later. **Used by**: monster (NavGraph, noise, links, beam), game, co-op.

## Deviations from the unit definition (recorded)
- **PersonBody** moves to unit 4 (co-op), where it is first needed for the partner. The player's existing first-person arm is kept and re-dressed for the flashlight.
- **SaveCodec v4** (the old code already used the number 3 for its own track format): unit 1 writes version 4 without tracks. Any older version starts a fresh week. Unit 2 adds HabitMemory to v4.
- **Habits**: Déjà Vu, Long Shadow and Forget referred to past selves. Long Shadow and Forget are replaced by **Long Battery** (flashlight lasts 50% longer) and **Climber** (ladders and nets 40% faster). Déjà Vu is kept but has no effect until unit 2 ("your map shows the Tall One").
- **Day names and colours** move from `Echo` to a new `Days` helper, because menus and the map still use them.

## Steps
- [x] 1. Create branch `cr6-floors-coop`
- [x] 2. `src/night/days.gd` (new): DAYS, day_index, day_name, day_color (moved from Echo)
- [x] 3. `src/house/house_layout.gd`: three floors, `Vector3i` rooms, size 6 to 12, per-floor doors, exit on Fl.3, themes avoiding the room below, vertical links (ladders, nets, ramps) with ring stages, pieces with mid-wall slots and new kinds (beam, cubes, tunnel, pipe), standable flags, deadly and drop gaps with door-connectivity checks, key spots avoiding gaps (G1-G16)
- [x] 4. `src/house/nav_graph.gd` (new, replaces `nav_grid.gd`): one AStarGrid2D per floor, gaps and non-walkable pieces blocked, link graph (ladder, net, ramp, drop), cross-floor `path`, `route_distance`, `is_reachable`, `floor_of`, `is_over_gap`, leg cache
- [x] 5. `src/house/battery.gd` (new): drain, recharge, low, lock-out (F2-F4)
- [x] 6. `src/house/flashlight.gd` (new): cone, fill, flicker from the battery, `beam()` (F1-F6)
- [x] 7. `src/house/ladder.gd` (new): climbable Area3D for ladders and nets, with mesh and hatch frame
- [x] 8. `src/house/pit_shaft.gd` (new): void under Fl.1 with pillars, far ball floor, wind sound near deadly gaps
- [x] 9. `src/house/furniture_models.gd`: models for beam, cubes, tunnel, pipe
- [x] 10. `src/house/house_builder.gd`: rooms per floor at their height, floors with gap holes and striped lips, ceilings with hatches and ramp openings, ramps, ladders, time-sliced streaming around several players (S1-S5), beyond-pillars for three floors
- [x] 11. `src/house/ball_pit.gd`: balls follow the player's floor; sea per floor height; palette per floor; no balls over gaps
- [x] 12. `src/house/player.gd`: flashlight replaces lantern; ladders (M3); mantle (M2); falling and pit death (M6); `noise` signal with the N table; `respawn`; `state()`; new flags
- [x] 13. `src/night/night_plan.gd`: start on Fl.1 away from gaps and links, keys across floors (G16)
- [x] 14. `src/night/night.gd`: echo code removed; NavGraph; pit death and respawn (M7); streaming for the player; Insight per key; ladders for the player; key and hideout finding by `Vector3i` room
- [x] 15. `src/night/run_state.gd`, `src/night/save_codec.gd` (v4), `src/night/habits.gd`, `src/night/hideout.gd`, `src/night/lost_key.gd`: tracks removed, new habits, rooms as `Vector3i`, fingers from a simple local model
- [x] 16. Delete `src/echo/` and `tests/echo/`
- [x] 17. `src/shell/hud.gd`, `dream_map.gd`, `screens.gd`, `main.gd`, `backdrop.gd`, `controls.gd`, `src/house/dream_light.gd`: battery meter, fall fade, floor map, flashlight naming, echo text removed, backdrop without selves
- [x] 17a. Vents (Amendment A1), part 1: `house_layout.gd` places ducts and shafts (VT2-VT4), keeps pieces, keys and gaps off them, keeps grates reachable (checked: seeds 11, 21, 35, 23 vents each, every grate reachable)
- [x] 17b. Vents, part 2: NavGraph VENT links (VT8), duct and shaft meshes and collision built per room in `house_builder.gd` (no separate vent file), player crawling, entering, leaving and hiding (VT5-VT7), Night prompt, map grates, metal sounds in `synth.gd`
- [x] 18. Tests: `tests/house/test_house_layout.gd` (I1-I7 as property tests, links, gaps, pieces), `tests/house/test_battery.gd` (new, PBT bounds), scene checks in `tests/night/test_night_scene.gd` (pit death and respawn, vent crawl and hiding, flashlight battery; ladder and mantle are covered by the autopilot), `tests/night/*`, `tests/shell/*`, `tests/support/gen.gd` updated
- [x] 19. `tools/autopilot.gd`: drive by NavGraph across floors to keys and the exit, climbing ladders; frame report with worst frame; `tools/closeup.gd` disabled until unit 2
- [x] 20. Run GUT, the boot check and the autopilot; fix what fails
- [x] 21. `aidlc-docs/construction/world/code/code-summary.md`; update `aidlc-state.md`, `audit.md`; commit on the branch
- [ ] 22. Launch the game for the user's playtest
