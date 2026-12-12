# Business Rules - Unit 1: world (CR6)

Answers applied (world functional design plan, all A): Waking Door on Fl.3; ramp rooms; Fl.1 gaps about 1 in 6 rising to about 1 in 4; visible gap lips; the "net bridge" is a climbing cargo net; balls on every floor.

## G - Generation
| ID | Rule |
|---|---|
| G1 | House size per night: 6, 7, 8, 9, 10, 11, then 12 from night 7 (Insomnia stays at 12). All three floors exist from night 1 at the same size |
| G2 | **Only grows.** Everything about a room (doors, pieces, gap, links, theme) is decided once per week from the seed and the room, never by the night. A night only decides which rooms are open (by size) |
| G3 | Doors: per floor, a spanning tree from (0,0) built ring by ring as today (CORE 6), plus loops at LOOP_CHANCE 0.6. Each floor uses its own random stream (`doors/<floor>`), so floors differ |
| G4 | Exit: Fl.3, room (1 or 2, 0), Waking Door in its north wall |
| G5 | Start: Fl.1, chosen by NightPlan as today (far from the exit horizontally), never a gap room or a link room |
| G6 | Vertical links per floor pair (Fl.1-2, Fl.2-3), in rooms open at size 6: 1 ramp, 2 ladders, 1 cargo net. Each further ring adds one more link (ladder 60%, net 25%, ramp 15%). A link room and the room above it are never the exit, the start, or a gap room |
| G7 | A ladder or net stands against a wall of the lower room with no door, net wall or other link, with a hatch in the ceiling directly above (1.2 x 1.2 m). A ramp runs along one wall of the lower room, 7 m long, rising 4.2 m (31 degrees, padded with grip ribs); the room above has an opening over the ramp and a guard rail on its open sides |
| G8 | Deadly gaps (Fl.1): each room decides once. Chance by ring: core rooms (size 6) 1 in 6, rings 7-9 1 in 5, rings 10-12 1 in 4, so the share rises over the week from about 1 in 6 to about 1 in 4.5 |
| G9 | Drop gaps (Fl.2, Fl.3): 1 room in 8. Allowed only if the matching rectangle in the room below is clear floor: no gap, piece, link or key spot |
| G10 | Gap rectangle: 2.4 x 2.4 m to 2.4 x 3.6 m, at least 1.4 m from every wall. It must keep all of the room's doors walkable to each other (nav check); otherwise try up to 4 other rectangles, then no gap |
| G11 | Gap lip: a 0.25 m padded rim, 0.15 m high, with faded yellow-black stripes. Cold air sound and occasional balls trickling over the edge (deadly gaps only) |
| G12 | Pieces: 4 corner slots and a centre slot as today; plus up to 2 mid-wall slots (40% each) on walls with no door, net wall or link. New kinds join the pools: LOW adds beam and cubes; TALL adds pipe (crouch-through) and tunnel (crouch-through, standable top) |
| G13 | Standable tops: block, steps, roller, dome, island, beam, cubes, tunnel, and the slide's top deck (reached by the steps built into the slide's back). Not standable: hideout, column, bags, pipe |
| G14 | Walkable route: after furnishing, every pair of the room's doors and its centre region (or ramp foot or link base) must be connected on the nav grid; drop the latest piece until true |
| G15 | Themes: differ from the west, north and **below** neighbour |
| G16 | Keys (NightPlan): count as today. With 3 or more keys, at least one key per floor; never within 1.2 m of a gap edge; key access reachable from the start without drop links |

## Invariants (property-based tests, PBT-02/03)
| ID | Invariant |
|---|---|
| I1 | Every open room on every floor is reachable from the start through doors, ladders, nets and ramps (no drops) |
| I2 | The exit is reachable from the start without drops |
| I3 | Every key access is reachable from the start without drops, and no key lies within 1.2 m of a gap |
| I4 | No gap in the start, exit or link rooms; every drop gap lands on clear floor |
| I5 | Within every room, all its doors are connected on the nav grid (gaps and pieces never cut a room) |
| I6 | Only grows: for size s < s+1, every room open at s is identical (doors, pieces, gap, links, theme) at s+1 |
| I7 | Deterministic: the same seed and night give an identical layout |

## M - Movement
| ID | Rule |
|---|---|
| M1 | Walk 3.0, run 5.2, crouch 1.6 m/s, stamina and jump as today (JUMP_SPEED 4.6, peak about 0.6 m) |
| M2 | Mantle: airborne or taking off, moving forward, with a ledge 0.35-1.4 m above your feet within 0.6 m ahead and at least 1.75 m of headroom above it (1.05 m if you are crouching, and you arrive crouched). Lift up and 0.5 m forward over 0.35 s; costs 0.08 stamina; noise "mantle". Not while winded |
| M3 | Ladder or net: grab by touching it while moving towards it (or by pressing Use). Forward climbs up if you look level or up, and down if you look down; back reverses. Speed: ladder 2.2 m/s, net 1.6 m/s. At the top you step off onto the floor above; at the bottom you let go when your feet touch. Jump lets go with a 2 m/s push back. No running or crouching while climbing; the flashlight still works |
| M4 | Ramps are ordinary floor (slope limit raised to 35 degrees) |
| M5 | Drop gap: an ordinary fall to the floor below with no harm; the landing is loud (see N) |
| M6 | Pit: once you are below Fl.1's floor (y < -1) inside a deadly gap's shaft, you are **falling**: movement input is ignored, wind roars, the view tilts down. Below -12 the screen fades; at -30 the player emits `died(&"pit")` |
| M7 | Respawn (unit 1 form): Player.respawn(start, start_yaw) after a 1.5 s black pause; keys already found stay found; the flashlight keeps its charge. Unit 3 adds stats and co-op placement |

## F - Flashlight
| ID | Rule |
|---|---|
| F1 | F or gamepad Y toggles. Click sound on each toggle (noise "flash_click") |
| F2 | While on: charge drops 1/180 per second (about 3 minutes from full). While off: rises 1/360 per second (about 6 minutes to full) |
| F3 | Below 20%: the beam flickers and dims, more often as it drops |
| F4 | At 0: switches off by itself with a dying click. It can't be switched on again until the charge is back to 10% |
| F5 | Beam: spot cone 28 degrees, range 18 m, warm-white; a soft fill near the player as the lantern had. Habits that improved the lantern now improve the flashlight's range |
| F6 | Flag FLASH is set while it is lit; `Flashlight.beam()` exposes origin, direction, range and angle (for the monster's Sight in unit 2) |

## N - Noise events (loudness is about the metres it carries on the same floor along an open route)
| Kind | When | Loudness |
|---|---|---|
| step_walk | each walking stride | 2.5 x noise_scale |
| step_run | each running stride | 8.0 x noise_scale |
| (crouch) | crouched movement | none |
| jump | take-off | 3.0 |
| land | landing | 2 + 0.8 x fall speed, clamped 3-10 |
| mantle | lift onto a ledge | 2.5 |
| ladder | each 0.4 m climbed | 4.0 (net 5.0) |
| dig | each second of digging | 2.0 |
| flash_click | toggle | 3.0 |
| spray | balls sprayed by a landing or a run | 5.0 |
| gasp | becoming winded | 4.0 |
| breath | every 2 s while winded | 3.0 |

Player emits `noise(kind, at, loudness)` for each. No listener in unit 1; the monster listens from unit 2.

## S - Streaming (what exists as meshes)
| ID | Rule |
|---|---|
| S1 | Built: open rooms within 2 rooms (horizontally) of any player on their floor, plus rooms within 1 on the floors directly above and below (seen through gaps, hatches and ramps) |
| S2 | Built 2 rooms a frame at most, nearest first; the room a player stands in or is entering is always built first, that frame |
| S3 | A room is released when it is more than 3 rooms from every player (hysteresis), at most 2 a frame |
| S4 | Collision exists only in built rooms; the room under a player and its neighbours are always built, so nobody ever stands on missing floor |
| S5 | Fog hides everything past the built area, as today |

## VT - Vents (Amendment A1)
| ID | Rule |
|---|---|
| VT1 | Duct: 0.8 m square inside, galvanised metal with seams and rivets, lit only by your flashlight. A grate at each end swings in when someone enters and stays open |
| VT2 | Horizontal vent: from a grate at the foot of a doorless wall section, it runs along the wall for 1 to 3 m, through the wall, and along the wall on the other side to a grate in the neighbouring room (same floor). Length 3 to 8 m |
| VT3 | Vertical shaft: in a room corner, from a floor-level grate up through the ceiling into the room above (grate at floor level there too). Climbing up or down at 1.4 m/s; it never opens over a gap |
| VT4 | Count: in the core, 2 horizontal vents per floor and 1 vertical shaft per floor pair; each ring of growth adds 1 horizontal per floor and 1 vertical shaft (rings at sizes 8, 10, 12). Vent ends avoid gaps, links, hideouts, key spots, the start and the exit, and pieces are not placed in front of grates |
| VT5 | Entering: walk into a grate while crouched, or press Interact within 1 m facing it. Inside you crawl at 1.4 m/s (no running, no jumping), camera at 0.45 m; turning round takes 0.6 s. Leaving: crawl out of either grate |
| VT6 | Noise: crawling makes metal bangs (loudness 6, carries along the duct and out of both grates); holding Walk-slow (crouch held) crawls at 0.7 m/s with loudness 2.5 |
| VT7 | Hiding: keeping still in a duct for 1 s counts as hidden for sight (nobody sees in from the grates), and noise in the duct counts at x0.4, as in a hideout. Moving ends it |
| VT8 | NavGraph: each vent is a link (kind VENT, both ways) with its length as cost at crawl speed; open for the monster and the autopilot |
| VT9 | Invariant I8 (property test): every vent's two grates are reachable on foot from the start, no grate cell is a gap, and no two vents share a grate cell |

## Echo removal (this unit)
Past selves are deleted in unit 1 (unit plan Q2). Rules that change here:
- Night runs with no monster: no catches, suspicion or chasers. HUD danger and heartbeat are idle until unit 2.
- RunState no longer stores tracks. SaveCodec moves to version 3 now (tracks removed); a version 2 save starts a fresh week (the message about it comes in unit 3). Unit 2 adds HabitMemory to version 3.
- Insight from shadowing is gone. Unit 1 keeps Insight from keys (1 per key), so Habits stay usable; unit 3 adds the full sources.
- The map shows the current floor, your position, found keys and tonight's route only.
