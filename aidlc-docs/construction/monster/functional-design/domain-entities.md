# Domain Entities - Unit 2: monster (CR6)

## TallOne (world state)
| Field | Type | Notes |
|---|---|---|
| pos, yaw | Vector3, float | Feet position and facing |
| state | MonsterBrain.State | ROAM, LISTEN, INVESTIGATE, SEARCH, STALK, CHASE, CUT_OFF, AMBUSH |
| alert | float 0..1 | How sure it is that it has found a player (replaces the echo's suspicion) |
| target_id | int | Player id it is after, or -1 |
| last_known | Vector3 | Where it last saw or heard its target |
| lost_for | float | Seconds since it last saw or heard its target |
| route | PackedVector3Array | Current NavGraph path (drops allowed) |
| link_action | none, climb, drop, ramp | What it is doing on a vertical link |
| present | bool | false until its arrival time |
| mouth | float 0..1 | Slit opening, for body and network |
| checked_hideouts | Array[int] | Hideouts it has opened this week (also in memory) |

## Senses (snapshot per tick, built by TallOne for the brain)
| Field | Notes |
|---|---|
| heard | Array of NoiseHeard |
| seen | Array of {player_id, strength 0..1, pos} |
| beam_seen | {player_id, origin} or {} : a flashlight beam in view |
| beam_on_face | bool : a beam has lit its head for 0.5 s |
| targets | {player_id: {pos, flags, floor}}, from Night |
| memory_hints | places_to_check and ambush spots near it |

## NoiseHeard
{player_id, kind, at: Vector3, strength 0..1, floors_apart}.

## Target score (co-op)
Score = 2 x seen strength + heard strength + 0.5 if nearest by route.

## RouteLog (one night)
| Entry | Fields |
|---|---|
| sample | player_id, t, pos, floor (every 0.5 s) |
| note | player_id, t, kind (hid, jumped, mantled, climbed, key, fell, flashlight_on, escaped), at, detail |

## HabitMemory (one week)
| Field | Notes |
|---|---|
| room_heat | Vector3i room -> weight. Visit time per night; last night x2, older x1, decayed x0.7 per night |
| hideouts_used | hideout id -> times |
| links_used | link id -> times |
| jump_spots | room -> count of jumps and mantles |
| key_rooms | rooms where keys were found |
| escape_rooms | rooms on the last 60 s before each escape |
| falls | count of pit deaths |
| flashlight_share | share of time with the flashlight on, 0..1 |
| favourite_floor | floor with the most time |
| nights_learned | 0..7+ |

## Line template (LineBook)
| Field | Notes |
|---|---|
| id | StringName |
| category | greet, heard, seen, lost, memory, hideout, flashlight, fall, meta, lobby |
| text | With slots like `{room}`, `{floor}`, `{count}` |
| needs | Conditions, for example `memory.hideouts_used > 0`, `heard.floors_apart == 1`, `meta.kind == pause` |
| weight | float |

## MetaNotice
{kind: pause, focus_lost, play_time, quit_mid_night, settings_changed; detail}. Store's profile keeps only `quit_mid_night` (bool) and total play minutes between sessions.
