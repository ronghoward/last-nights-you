# Component Methods

Detailed rules are in each unit's functional design.

## Rules
```gdscript
# HouseLayout
static func generate(seed_value: int) -> HouseLayout
static func size_for_night(night: int) -> int
func has_door(a: Vector2i, b: Vector2i, size: int) -> bool
func open_rooms(size: int) -> Array[Vector2i]
func room_distances(from: Vector2i, size: int) -> Dictionary

# NavGrid
static func build(layout: HouseLayout, size: int) -> NavGrid
func path(from: Vector3, to: Vector3) -> PackedVector3Array
func is_reachable(from: Vector3, to: Vector3) -> bool

# NightPlan
static func create(layout: HouseLayout, seed_value: int, night: int) -> NightPlan

# EchoTrack
func record(delta: float, pos: Vector3, yaw: float, flags: int, wardrobe: int) -> void
func sample(time: float) -> Dictionary
func ping_pong(time: float) -> float
func farthest_time_from(point: Vector3) -> float

# Perception
static func suspicion_rate(ctx: Dictionary) -> float
static func is_shadowing(echo_pos: Vector3, echo_yaw: float, player_pos: Vector3, reach: float) -> bool

# EchoBrain
func tick(delta: float, rate: float, sees_player: bool, arrived: bool) -> State

# Habits
static func offers(seed_value: int, night: int, owned: Dictionary) -> Array[StringName]

# RunState
func complete_night(track: EchoTrack, stats: Dictionary) -> void
func lose_lucidity() -> bool
func buy(id: StringName) -> bool

# SaveCodec
static func encode_run(run: RunState) -> Dictionary
static func decode_run(data: Variant) -> RunState   # null when invalid
```

## World and services
```gdscript
func Night.setup(run: RunState) -> void         # signals: escaped(track, stats), caught(day)
func HouseBuilder.build(layout, size) -> void
func Store.save_run(run) / load_run() / clear_run()
func Sound.play(id) / play_at(id, position)
```

---

# Change Request 6 - Component methods

GDScript signatures. Business rules (numbers, thresholds, state transitions) come in each unit's Functional Design. `Room` means `Vector3i(x, z, floor)`.

## House
```gdscript
# HouseLayout (RefCounted)
const FLOORS := 3
const FLOOR_GAP := 4.2
const MAX := 12
static func generate(seed: int, night := 1) -> HouseLayout
static func size_for_night(night: int) -> int
static func room_origin(room: Vector3i) -> Vector3
static func room_at(pos: Vector3) -> Vector3i
func open_rooms(size: int) -> Array[Vector3i]
func neighbours(room: Vector3i, size: int) -> Array[Vector3i]        # includes ladder/ramp links
func ladders(size: int) -> Array[Dictionary]                          # {id, bottom: Vector3, top: Vector3, room}
func ramps(size: int) -> Array[Dictionary]
func gaps(size: int) -> Array[Dictionary]                             # {id, room, rect: Rect2, floor, deadly: bool}
func key_spots(room: Vector3i) -> Array[Dictionary]
func hideouts(size: int) -> Array[Dictionary]
func pieces(room: Vector3i) -> Array[Dictionary]                      # furniture incl. standable tops
static func spawn_point(room: Vector3i, layout: HouseLayout) -> Vector3
func exit_point() -> Vector3

# NavGraph (RefCounted)
static func build(layout: HouseLayout, size: int) -> NavGraph
func path(from: Vector3, to: Vector3) -> PackedVector3Array          # crosses floors via links
func route_distance(from: Vector3, to: Vector3) -> float             # INF if unreachable
func is_reachable(from: Vector3, to: Vector3) -> bool
func is_free(pos: Vector3) -> bool
func floor_of(pos: Vector3) -> int
func is_over_gap(pos: Vector3) -> bool

# HouseBuilder (Node3D)
func build(layout: HouseLayout, size: int) -> void                    # data only, no meshes yet
func show_around(points: PackedVector3Array) -> void                  # queue near rooms, release far ones
func is_room_built(room: Vector3i) -> bool

# PitShaft (Node3D)
signal fell_in(body: Node3D)
func setup(layout: HouseLayout, size: int) -> void
const KILL_DEPTH := -30.0

# Ladder (Area3D)
func setup(spec: Dictionary) -> void
func grab_point(from: Vector3) -> Vector3
func climb_axis() -> Vector3

# Player (CharacterBody3D)
signal noise(kind: StringName, at: Vector3, loudness: float)
signal died(cause: StringName)
func place(pos: Vector3, yaw: float) -> void
func state() -> Dictionary                    # pos, yaw, pitch, flags, anim, battery: what the network sends
func flags() -> int                           # RUN, CROUCH, HIDDEN, FLASH, CLIMB, AIR, DIG
func set_flashlight(on: bool) -> void
func set_hidden(on: bool) -> void
func respawn(at: Vector3, yaw: float) -> void
func look_towards(point: Vector3) -> void
var frozen: bool

# PersonBody (Node3D)
func pose(anim: StringName, speed: float, delta: float) -> void
func hold_flashlight(on: bool) -> void
func hand() -> Node3D

# Partner (Node3D)
func push_state(state: Dictionary, time: float) -> void      # from the network
func current_state() -> Dictionary                            # interpolated
func set_label(text: String) -> void

# Battery (RefCounted)
func tick(delta: float, on: bool) -> void
func charge() -> float                        # 0..1
func is_low() -> bool
func is_empty() -> bool

# Flashlight (SpotLight3D)
func setup(battery: Battery) -> void
func set_on(on: bool) -> void
func beam() -> Dictionary                     # origin, direction, range, angle: for Sight
```

## Monster
```gdscript
# TallOne (Node3D)
signal caught_player(player_id: int)
signal spoke(line: String)
func setup(nav: NavGraph, memory: HabitMemory, mode: int, gentle: bool) -> void
func hear(kind: StringName, at: Vector3, loudness: float) -> void
func set_targets(targets: Array[Dictionary]) -> void       # [{id, pos, flags, beam}], each tick (host)
func snapshot() -> Dictionary                              # pos, yaw, state, pose params (host -> guest)
func apply_snapshot(snap: Dictionary) -> void              # guest puppet
func state_name() -> StringName
func pressure_on(pos: Vector3) -> float                    # for the HUD heartbeat

# TallBody (Node3D)
func build(detailed: bool) -> void
func animate(velocity: Vector3, state: StringName, look_at: Vector3, delta: float) -> void
func climb(t: float, ladder_axis: Vector3) -> void
func open_mouth(amount: float) -> void
func head() -> Node3D

# MonsterBrain (RefCounted)
enum State { ROAM, LISTEN, INVESTIGATE, SEARCH, STALK, CHASE, CUT_OFF, AMBUSH }
func update(delta: float, senses: Dictionary) -> State         # senses: heard, seen, memory hints
func goal() -> Vector3
func target_id() -> int
func speed() -> float

# Hearing (RefCounted)
static func heard(loudness: float, route_distance: float, floors_apart: int) -> float
static func loudness_of(kind: StringName) -> float

# Sight (RefCounted)
static func sees(eye: Vector3, facing: Vector3, target: Dictionary, light: float, clear: bool) -> float
static func sees_beam(eye: Vector3, beam: Dictionary, clear: bool) -> bool

# HabitMemory (RefCounted)
func learn(log: RouteLog) -> void                              # after each night
func places_to_check(from: Vector3, count: int) -> Array[Vector3]
func hideouts_checked() -> Array[int]
func facts() -> Dictionary                                     # for LineBook slots
func to_data() -> Dictionary
static func from_data(data: Variant) -> HabitMemory           # null if invalid

# RouteLog (RefCounted)
func record(player_id: int, time: float, state: Dictionary) -> void
func note(kind: StringName, at: Vector3, detail := {}) -> void  # hid, jumped, key, fell, escaped
func points(player_id: int) -> PackedVector3Array

# LineBook (RefCounted)
func next_line(context: Dictionary, now: float) -> Dictionary  # {id, text} or {} when silent
static func fill(template: String, slots: Dictionary) -> String

# Voice (Node)
func say(text: String, gentle: bool) -> void
func is_speaking() -> bool
static func has_tts() -> bool

# MetaWatcher (Node)
signal noticed(kind: StringName, detail: Dictionary)
func lobby_messages() -> Array[String]

# Jumpscare (Node)
signal finished
func play(camera: Camera3D, body: TallBody, gentle: bool, calm_visuals: bool) -> void
```

## Night
```gdscript
# Night (Node3D)
enum Mode { SOLO, HOST, GUEST }
signal escaped(stats: NightStats, log: RouteLog)
signal lost(stats: NightStats)
signal world_event(kind: StringName, data: Dictionary)        # host: forwarded to the guest
func setup(run: RunState, mode: Mode, players: int) -> void
func local_player() -> Player
func apply_remote_player(state: Dictionary, time: float) -> void   # partner moved
func apply_remote_action(kind: StringName, data: Dictionary) -> void  # host: guest asks to dig, hide...
func apply_world_event(kind: StringName, data: Dictionary) -> void    # guest: host says key found...
func apply_monster_snapshot(snap: Dictionary, time: float) -> void    # guest
func monster_snapshot() -> Dictionary                                  # host
func partner_left() -> void

# NightPlan (RefCounted)
static func create(layout: HouseLayout, seed: int, night: int) -> NightPlan
var start: Vector3; var start_yaw: float; var keys: Array[Dictionary]

# CoopRules (RefCounted)
static func respawn_point(dead_id: int, players: Dictionary, start: Vector3, nav: NavGraph) -> Vector3
static func is_night_lost(players: Dictionary) -> bool
const CAUGHT_RESPAWN := 10.0

# NightStats (RefCounted)
var keys: int; var unseen_near: float; var deaths: int; var catches: int; var time: float
func insight() -> int

# RunState (RefCounted)
static func begin(seed: int, gentle: bool) -> RunState
func complete_night(stats: NightStats, log: RouteLog) -> int    # returns Insight gained
func lose_lucidity(time: float) -> bool
var memory: HabitMemory; var deaths: int

# SaveCodec (RefCounted)
const VERSION := 3
static func encode_run(run: RunState) -> Dictionary
static func decode_run(data: Variant) -> Dictionary              # {run} or {error: &"old_version" | &"damaged"}
```

## Shell
```gdscript
# Main (Node)
func show_lobby(message := "") -> void
func start_night() -> void
func show_morning(gained: int) -> void

# Lobby (Node3D)
signal solo_chosen
signal coop_chosen
signal night_requested           # both players on the pad (co-op)
func setup(session: NetSession, watcher: MetaWatcher) -> void
func show_partner(on: bool) -> void

# Pad (Area3D)
signal triggered
func setup(label: String, needed: int) -> void
func occupants() -> int

# CoopPanel (Control)
signal host_pressed(port: int)
signal join_pressed(address: String, port: int)
signal cancelled
func show_status(text: String, is_error: bool) -> void

# Hud additions
func set_battery(charge: float, low: bool) -> void
func subtitle(text: String, seconds: float) -> void
func fade_death(text: String) -> void
func set_partner(pos: Vector3, visible: bool) -> void
```

## Net
```gdscript
# NetSession (Node)
signal connected(role: int)
signal refused(reason: StringName)
signal disconnected(reason: StringName)
signal message(kind: int, fields: Array)
enum Role { NONE, HOST, GUEST }
const DEFAULT_PORT := 24567
func host(port: int) -> Error
func join(address: String, port: int) -> Error
func leave() -> void
func send(kind: int, fields: Array) -> void             # validated, routed to the right channel
func role() -> int
func ping_ms() -> float
func port_status() -> Dictionary                        # {upnp: bool, external_ip: String, port: int}

# Protocol (RefCounted)
const VERSION := 1
static func encode(kind: int, fields: Array) -> PackedByteArray
static func decode(bytes: PackedByteArray) -> Dictionary        # {kind, fields} or {} if invalid
static func allowed_from(kind: int, role: int) -> bool
static func channel_of(kind: int) -> int                        # reliable or unreliable

# WorldSync (Node)
func bind_lobby(lobby: Lobby) -> void
func bind_night(night: Night) -> void
func unbind() -> void

# Interpolator (RefCounted)
func push(time: float, state: Dictionary) -> void
func sample(now: float) -> Dictionary

# MoveCheck (RefCounted)
static func is_plausible(prev: Dictionary, next: Dictionary, dt: float, nav: NavGraph) -> bool
```
