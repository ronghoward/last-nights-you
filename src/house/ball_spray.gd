class_name BallSpray
extends Node3D
## Real balls kicked up by anyone wading, running or landing in the pit. They
## arc, bounce off the surface and each other, then settle back into the sea.
## A fixed pool, so nothing is made or freed mid-night.

const POOL := 48
const RADIUS := 0.082
const LIFE := 3.2
## Physics layer of the invisible ball-sea surface. Only spray balls touch it.
const SEA_LAYER := 1 << 3

var _balls: Array[RigidBody3D] = []
var _age: PackedFloat32Array = []
var _next := 0
var _materials: Dictionary[Color, StandardMaterial3D] = {}
var _palette: Callable
var _owed := 0.0
var _rng := RandomNumberGenerator.new()
var _floor_body: StaticBody3D
var _level := 0


## `palette`: func(position: Vector3) -> Array of Colors, the balls of that room.
func build(palette: Callable) -> void:
	_palette = palette
	_rng.seed = 77
	var floor_body := StaticBody3D.new()
	_floor_body = floor_body
	floor_body.collision_layer = SEA_LAYER
	floor_body.collision_mask = 0
	var surface := CollisionShape3D.new()
	var plane := WorldBoundaryShape3D.new()
	surface.shape = plane
	floor_body.position.y = HouseLayout.BALLS - 0.06
	floor_body.add_child(surface)
	var give := PhysicsMaterial.new()
	give.bounce = 0.35
	give.friction = 0.9
	floor_body.physics_material_override = give
	add_child(floor_body)
	var mesh := SphereMesh.new()
	mesh.radius = RADIUS
	mesh.height = RADIUS * 2.0
	mesh.radial_segments = 20
	mesh.rings = 10
	var shape := SphereShape3D.new()
	shape.radius = RADIUS
	var plastic := PhysicsMaterial.new()
	plastic.bounce = 0.55
	plastic.friction = 0.4
	for i in POOL:
		var ball := RigidBody3D.new()
		ball.collision_layer = SEA_LAYER
		ball.collision_mask = 1 | SEA_LAYER
		ball.mass = 0.025
		ball.physics_material_override = plastic
		ball.linear_damp = 0.15
		ball.angular_damp = 0.4
		ball.continuous_cd = true
		var collider := CollisionShape3D.new()
		collider.shape = shape
		ball.add_child(collider)
		var look := MeshInstance3D.new()
		look.mesh = mesh
		look.layers = HouseBuilder.ALL_LAYERS
		ball.add_child(look)
		_park(ball)
		add_child(ball)
		_balls.append(ball)
		_age.append(LIFE)


## Wading at `speed` m/s for `delta` seconds throws up a few balls ahead of `at`.
func wade(at: Vector3, heading: Vector3, speed: float, delta: float) -> void:
	var base := _follow_floor(at)
	if at.y - base > HouseLayout.BALLS + 0.4 or speed < 0.6:
		return
	_owed += delta * clampf(speed - 0.4, 0.0, 6.0) * 1.6
	while _owed >= 1.0:
		_owed -= 1.0
		var flat := Vector3(heading.x, 0.0, heading.z).normalized()
		var side := flat.cross(Vector3.UP)
		var spot := Vector3(at.x, base + HouseLayout.BALLS, at.z) + flat * _rng.randf_range(0.2, 0.45) + side * _rng.randf_range(-0.3, 0.3)
		var push := flat * speed * _rng.randf_range(0.35, 0.8) + side * _rng.randf_range(-0.6, 0.6) + Vector3.UP * _rng.randf_range(0.8, 0.6 + speed * 0.45)
		_throw(spot, push)


## A body dropping into the pit: a ring of balls bursts outward.
func splash(at: Vector3, strength: float) -> void:
	var base := _follow_floor(at)
	if at.y - base > HouseLayout.BALLS + 0.6:
		return
	for i in int(6 + 10 * clampf(strength, 0.0, 1.5)):
		var angle := _rng.randf() * TAU
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var spot := Vector3(at.x, base + HouseLayout.BALLS, at.z) + out * _rng.randf_range(0.25, 0.5)
		_throw(spot, out * _rng.randf_range(0.6, 1.8) * strength + Vector3.UP * _rng.randf_range(1.2, 2.6) * strength)


func _throw(spot: Vector3, push: Vector3) -> void:
	var ball := _balls[_next]
	_age[_next] = 0.0
	_next = (_next + 1) % POOL
	var colors: Array = _palette.call(spot)
	var color: Color = colors[_rng.randi_range(0, colors.size() - 1)]
	(ball.get_child(1) as MeshInstance3D).material_override = _material(color)
	ball.freeze = false
	ball.visible = true
	ball.scale = Vector3.ONE
	ball.global_position = spot
	ball.linear_velocity = push
	ball.angular_velocity = Vector3(_rng.randf_range(-9, 9), _rng.randf_range(-9, 9), _rng.randf_range(-9, 9))


func _physics_process(delta: float) -> void:
	for i in POOL:
		if _age[i] >= LIFE:
			continue
		_age[i] += delta
		var ball := _balls[i]
		# Once it has settled on top, it sinks back in among the others.
		var sink := clampf((_age[i] - (LIFE - 0.8)) / 0.8, 0.0, 1.0)
		if sink > 0.0:
			ball.freeze = true
			ball.position.y -= delta * 0.25
			ball.scale = Vector3.ONE * (1.0 - sink * 0.5)
		if _age[i] >= LIFE:
			_park(ball)


func _park(ball: RigidBody3D) -> void:
	ball.freeze = true
	ball.visible = false
	ball.position = Vector3(0, -50, 0)


func _material(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var plastic := StandardMaterial3D.new()
		plastic.albedo_color = color
		plastic.roughness = 0.32
		plastic.clearcoat_enabled = true
		plastic.clearcoat = 0.5
		plastic.clearcoat_roughness = 0.2
		plastic.rim_enabled = true
		plastic.rim = 0.15
		_materials[color] = plastic
	return _materials[color]


## The invisible ball surface the spray bounces on moves to the floor in use.
func _follow_floor(at: Vector3) -> float:
	var level := HouseLayout.level_at(at.y)
	if level != _level and _floor_body:
		_level = level
		_floor_body.position.y = HouseLayout.floor_y(level) + HouseLayout.BALLS - 0.06
	return HouseLayout.floor_y(level)
