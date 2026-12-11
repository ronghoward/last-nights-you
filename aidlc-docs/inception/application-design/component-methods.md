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
