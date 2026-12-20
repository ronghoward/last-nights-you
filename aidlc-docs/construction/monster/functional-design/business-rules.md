# Business Rules - Unit 2: monster (CR6)

Answers applied (monster functional design plan, all A): chase speed between your walk and run; ladders, nets, ramps and ambush drops; 20 s head start, heard arriving; hideouts mostly safe with warned checks; fourth wall 1-2 times a night plus lobby; pale grey-white skin; vertical mouth slit.

## SP - Speed and presence
| ID | Rule |
|---|---|
| SP1 | Speeds (m/s): stalk 1.2, roam (creep) 1.6, investigate and search 2.4, chase 4.4, cut-off burst 4.8 for at most 4 s. Ladder 1.8, net 1.4. Player walk 3.0, run 5.2 |
| SP2 | Gentle Sleep: every speed x0.8, alert builds x0.7 |
| SP3 | Arrives 20 s into the night (35 s in Gentle Sleep), in the open room farthest by route from every player, on another floor when there is one. Arrival: a distant scream and claws on a ladder, heard everywhere at low volume |
| SP4 | It takes doors, ladders, nets and ramps, and uses drop links (upper gaps) when that route is at least 4 s faster, or in AMBUSH. It never enters a deadly gap |
| SP5 | It never gets stuck: if it moves less than 0.3 m in 3 s while it has a route, it re-plans; after 3 re-plans it warps unseen (out of every player's view) to the nearest node on its route |

## H - Hearing
| ID | Rule |
|---|---|
| H1 | Floor factor: same floor 1.0, one floor apart 0.33, two apart 0.1. Range r = loudness x floor factor x HEAR (1.5; it hears 50% farther than the old past selves) |
| H2 | Distance d = NavGraph route distance with drops allowed, capped at straight-line distance x 2 (sound also leaks through walls a little) |
| H3 | Heard when d <= r; strength = 1 - d / r. A player who is hiding counts at loudness x 0.4 |
| H4 | LISTEN: hearing range x1.5 while it stands still listening |
| H5 | Strength over 0.15: INVESTIGATE (if not chasing). Strength over 0.6, or two noises within 3 s from one place: alert +0.35 and it goes at search speed |

## V - Sight
| ID | Rule |
|---|---|
| V1 | Eye at its head. View cone 110 degrees (55 each side); anything within 1.8 m is noticed in any direction |
| V2 | Range 14 m in the dark, 18 m where a lamp is lit. Crouching counts x0.6 and moving x1.3. Line of sight must be clear (walls, closed hideouts and floors block) |
| V3 | While seen, alert rises at 1.6/s close (under 3 m) down to 0.3/s at full range; while not seen or heard, it falls at 0.15/s |
| V4 | Flashlight: if any part of a lit beam (up to its 18 m) crosses its view with clear sight, it sees the beam from up to 30 m and treats the beam's origin as heard at strength 0.7 |
| V5 | Beam on its face: lit for 0.5 s or more, it freezes 0.6 s, slit trembling, then shrieks and CHASEs that player (alert set to 1) |

## B - Brain transitions
| From | To | When |
|---|---|---|
| any (not chasing) | INVESTIGATE | heard strength > 0.15 (H5) or beam seen (V4) |
| ROAM | LISTEN | every 15-25 s, for 2-4 s |
| ROAM | AMBUSH | an ambush spot within 25 m route and none used tonight (AM rules) |
| INVESTIGATE | SEARCH | reached the noise position |
| SEARCH | ROAM | 12 s without a sense |
| any | STALK | alert between 0.4 and 1, target over 9 m away, and the target not facing it (more than 30 degrees off) |
| STALK | CHASE | alert reaches 1, the target faces it within 20 degrees for 0.5 s, or the target comes within 5 m |
| any | CHASE | alert reaches 1 or a beam on its face (V5) |
| CHASE | CUT_OFF | target unseen for 2 s, and a predicted destination exists (CU rules) |
| CHASE or CUT_OFF | SEARCH | target neither seen nor heard for 8 s in total (it gives up the chase) |
| CUT_OFF | SEARCH | 10 s elapsed, or reached the intercept point |
| AMBUSH | CHASE | target within 3 m below a gap (drop) or beside it (step out) |
| AMBUSH | ROAM | 20 s with no target nearby |

### Roam goals
Weighted pick from memory: `places_to_check` (rooms with the most heat), rooms near remembered key and escape rooms, plus 30% random open rooms. On night 1 (no memory) 100% random, weighted towards the players' floor.

### Cut-off prediction (CU)
The predicted destination is the closest of: the nearest unfound key room, the exit, or the next link along the target's heading. The intercept point is on that route 6-12 m ahead of the target, reached by a route not passing the target's position. If none exists, it falls back to SEARCH.

### Ambush (AM)
Spots are a link top, or the rim above a drop gap, that the players used on 2 or more earlier nights (from memory). It waits out of view there for up to 20 s. At most once per night per spot, and never in the first 60 s after it arrives.

## HD - Hideout checks
| ID | Rule |
|---|---|
| HD1 | It checks a hideout when it is within 4 m and either it heard a "hide" noise there (rustle, loudness 3.5) in the last 30 s, or memory says that hideout was used on an earlier night and it hasn't checked it tonight |
| HD2 | Check: approach, heavy breathing (audible inside), then claws scraping the lid for 2.5 s (the warning), then it opens it |
| HD3 | A player who leaves during the warning makes the leave noise and is usually seen. A player still inside when it opens is caught |
| HD4 | A checked hideout shows fingers marks for the rest of the week ("checked before"); the hideout prompt says so |
| HD5 | At most one hideout check per 40 s, so hiding stays a real option |

## C - Catching
| ID | Rule |
|---|---|
| C1 | Catch reach 1.6 m (long arms), with clear line, the target in front within 70 degrees, and not hidden (hidden is caught only by HD3) |
| C2 | No catch within 3 s after a player respawns |
| C3 | On catch: emits `caught_player(id)`, plays the jumpscare on that player's screen (J rules), and goes to SEARCH far side: it walks away so a respawning partner (unit 4) is not caught at once |

## M - Memory (current week only)
| ID | Rule |
|---|---|
| M1 | RouteLog samples every 0.5 s and records notes (domain entities) during a night, for every player |
| M2 | After an escaped night, HabitMemory.learn(log): add room heat (last night x2), hideouts, links, jump spots, key rooms, escape rooms, falls, flashlight share and favourite floor; decay older weights x0.7 |
| M3 | Lost nights also teach it (heat and hideouts), but it doesn't learn the escape rooms |
| M4 | A new week resets memory. It is saved in RunState (save v3) and survives load within the week; corrupt memory data is ignored (fresh memory), never fatal |
| M5 | Insomnia nights keep learning, on the same decay |

## L - Lines (voice)
| ID | Rule |
|---|---|
| L1 | About 60 templates over ten categories; slots only from game facts (rooms by theme name, floors, counts, hideout colours, times). Never the player's name, account or files |
| L2 | Rate: at most one line per 45 s (90 s in Gentle Sleep), none during a jumpscare, none in the first 10 s after it arrives |
| L3 | Triggers: arrival (greet), state changes (heard, seen, lost), memory moments (entering a remembered room near the player), hideout check, flashlight seen, after a pit death (fall), meta notices |
| L4 | Choice: eligible templates whose needs are met; never repeat a line until 80% of its category has been used this week; weighted random |
| L5 | Gentle Sleep removes the 12 cruelest lines (flagged) and softens delivery (slower and quieter) |
| L6 | Subtitles always: the full line, held 1.5 s plus 0.06 s per character |

## MW - Meta (knows it's a game)
| ID | Rule |
|---|---|
| MW1 | Notices: pause (when resumed after more than 3 s), window focus lost for more than 2 s, play time (20 and 45 minutes), quit mid-night last session, settings changed (graphics, Gentle Sleep, volume) |
| MW2 | At most 2 meta lines per night, at least 4 minutes apart; a notice not used tonight can surface as a lobby message |
| MW3 | Each meta line comes with a 0.3 s screen tear and audio stutter; with Reduce flashing on, only the audio stutter |
| MW4 | Lobby messages: up to 3, written from the last session's notices and memory facts (unit 3 shows them) |
| MW5 | It reads nothing outside the game: only its own play time, the pause and focus events Godot gives it, and the settings |

## J - Jumpscare
| ID | Variant | Rule |
|---|---|---|
| J1 | Full | 1.6 s: the camera snaps to its face (0.1 s); a lunge from 1.2 m to 0.25 m (0.25 s); the slit splits open with teeth (0.3 s); a screech at full mix volume (still under the player's master volume); shake 0.08 rad for 0.8 s; a 2-frame white flash; then black |
| J2 | Gentle Sleep | 0.8 s: face appears at 1.5 m, no lunge, the mouth opens slowly, screech -12 dB, no shake, no flash |
| J3 | Reduce flashing | As Full or Gentle, but no flash and no shake |

## VM - Vents (Amendment A1)
| ID | Rule |
|---|---|
| VM1 | It uses VENT links in its routes like doors. Crawl speed 1.4 m/s, the same as yours, in every state (Gentle Sleep: x0.8, as SP2) |
| VM2 | Body: it folds into the duct on its elbows and knees, the head low, claws reaching ahead and scraping the metal (a loud positional sound, heard from both grates) |
| VM3 | Chasing into a vent: it follows the target in. If you hide still in a duct (VT7) and it did not see or hear you enter, it does not know you are there; if it did, it crawls in after you and can catch you (C1 with reach 1.2 m in a duct) | **CR10 G10**: he must be in the same duct and within reach along it; never through the metal. He knows you are in there if he saw you within 2.5 s of you going in, or shares the duct with you |
| VM4 | Hearing: noise inside a duct reaches it by route through the duct and out of the grates (H2); it treats a vent bang heard as a strong lead (strength x1.2) |
