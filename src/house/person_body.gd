class_name PersonBody
extends Node3D
## A dreamer's body, seen by the partner. Everything is generated from capsules,
## boxes and spheres over a joint hierarchy, the way TallBody does it - but this
## is a person, so it stays simple: a stylised figure that walks, runs, crouches,
## jumps, climbs, mantes, digs, hides and crawls. Faces +Z. Its owner sets
## `stance` and `moved`; `name_anchor` is where the partner hangs the name tag.

const HIP := 0.92
const TORSO := 0.55
const NECK := 0.08
const HEAD_R := 0.105
const SHOULDER := 0.17
const UPPER_ARM := 0.27
const FOREARM := 0.25
const THIGH := 0.42
const SHIN := 0.40
const ARM_R := 0.045
const LEG_R := 0.06

## Animation ids carried on the wire (PLAYER_STATE's `anim` field is an int).
const ANIMS := {
	&"idle": 0, &"walk": 1, &"run": 2, &"crouch": 3, &"jump": 4, &"fall": 5,
	&"climb": 6, &"mantle": 7, &"dig": 8, &"hide": 9, &"crawl": 10, &"slide": 11,
}

## How each stance holds the body: hip height, spine lean, stride length, and
## how much the knees and arms bend at rest.
const STANCES := {
	&"idle": [0.92, 0.05, 0.55, 0.10],
	&"walk": [0.90, 0.10, 0.62, 0.18],
	&"run": [0.86, 0.30, 0.95, 0.30],
	&"crouch": [0.56, 0.42, 0.42, 0.70],
	&"jump": [0.92, 0.10, 0.60, 0.55],
	&"fall": [0.92, 0.12, 0.60, 0.40],
	&"climb": [0.92, 0.18, 0.70, 0.25],
	&"mantle": [0.80, 0.60, 0.55, 0.55],
	&"dig": [0.85, 0.70, 0.50, 0.45],
	&"hide": [0.50, 0.50, 0.40, 0.80],
	&"crawl": [0.40, 1.20, 0.55, 0.90],
	## Down a waterpark slide feet first, lying back (CR14 C1).
	&"slide": [0.30, -1.15, 0.40, 0.20],
}

static var _skin: StandardMaterial3D
static var _shirt: StandardMaterial3D
static var _pants: StandardMaterial3D
static var _meshes: Dictionary[StringName, Mesh] = {}

## &"idle", &"walk", &"run", &"crouch", &"jump", &"fall", &"climb", &"mantle",
## &"dig", &"hide" or &"crawl".
var stance := &"idle"
## Metres walked this frame, for the stride.
var moved := 0.0

var detailed := true

var _hips := Node3D.new()
var _spine := Node3D.new()
var _chest := Node3D.new()
var _neck := Node3D.new()
var _head := Node3D.new()
## Where the partner's name tag sits, just above the head.
var name_anchor := Node3D.new()
var _legs: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _elbows: Array[Node3D] = []

var _time := 0.0
var _phase := 0.0
var _hip_height := HIP
var _lean := 0.05
var _walking := 0.0


func _init() -> void:
	detailed = Store.settings.detailed
	_build()


func _ready() -> void:
	if detailed != Store.settings.detailed:
		detailed = Store.settings.detailed
		_rebuild()


func _rebuild() -> void:
	for child in get_children():
		child.queue_free()
	_hips = Node3D.new()
	_spine = Node3D.new()
	_chest = Node3D.new()
	_neck = Node3D.new()
	_head = Node3D.new()
	name_anchor = Node3D.new()
	_legs = []
	_knees = []
	_arms = []
	_elbows = []
	_build()


func _build() -> void:
	add_child(_hips)
	_hips.position.y = HIP
	_hips.add_child(_spine)
	_part(&"torso", _spine, Vector3(0, TORSO * 0.5, 0))
	_spine.add_child(_chest)
	_chest.position = Vector3(0, TORSO, 0)
	_chest.add_child(_neck)
	_neck.position = Vector3(0, 0.02, 0)
	_part(&"neck", _neck, Vector3(0, NECK * 0.5, 0))
	_neck.add_child(_head)
	_head.position = Vector3(0, NECK, 0)
	_part(&"head", _head)
	name_anchor.position = Vector3(0, HEAD_R * 2.2, 0)
	_head.add_child(name_anchor)
	for side: float in [-1.0, 1.0]:
		var leg := _joint(_hips, Vector3(side * 0.09, -0.02, 0))
		_part(&"thigh", leg, Vector3(0, -THIGH * 0.5, 0))
		var knee := _joint(leg, Vector3(0, -THIGH, 0))
		_part(&"shin", knee, Vector3(0, -SHIN * 0.5, 0))
		var ankle := _joint(knee, Vector3(0, -SHIN, 0))
		_part(&"foot", ankle, Vector3(0, -0.03, 0.04))
		_legs.append(leg)
		_knees.append(knee)

		var arm := _joint(_chest, Vector3(side * SHOULDER, -0.02, 0))
		_part(&"upper_arm", arm, Vector3(0, -UPPER_ARM * 0.5, 0))
		var elbow := _joint(arm, Vector3(0, -UPPER_ARM, 0))
		_part(&"forearm", elbow, Vector3(0, -FOREARM * 0.5, 0))
		var wrist := _joint(elbow, Vector3(0, -FOREARM, 0))
		_part(&"hand", wrist)
		_arms.append(arm)
		_elbows.append(elbow)


func _process(delta: float) -> void:
	animate(delta)


## Moves every joint for this frame from `stance` and `moved`.
func animate(delta: float) -> void:
	if not is_inside_tree():
		return
	_time += delta
	var hold: Array = STANCES.get(stance, STANCES[&"idle"])
	var ease := 1.0 - exp(-delta * 6.0)
	_hip_height = lerpf(_hip_height, hold[0], ease)
	_lean = lerpf(_lean, hold[1], ease)
	var stride: float = hold[2]
	var rest_bend: float = hold[3]
	var speed := moved / maxf(delta, 0.001)
	_walking = lerpf(_walking, clampf(speed / 1.4, 0.0, 1.0), 1.0 - exp(-delta * 8.0))
	_phase += moved / stride * PI
	moved = 0.0

	var breath := 0.5 + 0.5 * sin(_time * 1.6)
	# Hips ride the stride; the spine leans with the stance and breathes.
	_hips.position = Vector3(0, _hip_height + absf(sin(_phase)) * 0.04 * _walking, 0)
	_hips.rotation = Vector3(0, sin(_phase) * 0.06 * _walking, 0)
	_spine.rotation = Vector3(_lean + 0.02 * breath, -_hips.rotation.y, 0)
	_chest.rotation = Vector3(0.03, 0, 0)

	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var step := _phase + PI * i
		_animate_leg(i, side, step, rest_bend)
		_animate_arm(i, side, step, rest_bend)

	# The head stays level and looks ahead.
	_head.rotation = Vector3(-_lean * 0.6, sin(_time * 0.7) * 0.03, 0)


func _animate_leg(i: int, side: float, step: float, rest_bend: float) -> void:
	var thigh := _legs[i]
	var knee := _knees[i]
	match stance:
		&"jump", &"fall":
			# Tucked up: knees bent high, the feet trailing.
			thigh.rotation = Vector3(-0.9 if stance == &"jump" else -0.4, 0, 0)
			knee.rotation = Vector3(1.3 if stance == &"jump" else 0.8, 0, 0)
		&"climb":
			# Knee up and down, one leg at a time.
			var lift := maxf(0.0, sin(step))
			thigh.rotation = Vector3(-0.7 * lift - 0.2, 0, 0)
			knee.rotation = Vector3(0.9 * lift + 0.3, 0, 0)
		&"crawl":
			thigh.rotation = Vector3(-0.5 + sin(step) * 0.3, 0, 0)
			knee.rotation = Vector3(0.8 + maxf(0.0, sin(step)) * 0.4, 0, 0)
		_:
			# A stride: the thigh swings, the knee folds behind it.
			thigh.rotation = Vector3(sin(step) * 0.5 * _walking + rest_bend * 0.3, 0, 0)
			knee.rotation = Vector3(maxf(0.0, -sin(step + 0.6)) * (0.7 + rest_bend) * _walking + rest_bend, 0, 0)


func _animate_arm(i: int, side: float, step: float, rest_bend: float) -> void:
	var arm := _arms[i]
	var elbow := _elbows[i]
	match stance:
		&"climb":
			# Hand over hand: one arm reaches high as the other pulls down.
			var reach := maxf(0.0, sin(step * 0.5 + PI * i))
			arm.rotation = Vector3(-1.6 * reach + 0.3, 0, side * 0.15)
			elbow.rotation = Vector3(0.5 + 0.6 * (1.0 - reach), 0, 0)
		&"dig":
			# Torso down, arms working the ground in front, alternating.
			var work := 0.5 + 0.5 * sin(_time * 6.0 + PI * i)
			arm.rotation = Vector3(-1.1 + work * 0.4, 0, side * 0.1)
			elbow.rotation = Vector3(0.7 + work * 0.5, 0, 0)
		&"hide":
			# Arms close to the chest, knees pulled up around them.
			arm.rotation = Vector3(-0.9, 0, side * 0.3)
			elbow.rotation = Vector3(1.4, 0, 0)
		&"mantle":
			# Arms pressing down on the ledge ahead.
			arm.rotation = Vector3(-1.3, 0, side * 0.2)
			elbow.rotation = Vector3(0.6, 0, 0)
		_:
			# Arms swing against the legs, elbows soft.
			arm.rotation = Vector3(-sin(step) * 0.4 * _walking - rest_bend * 0.2, 0, side * 0.08)
			elbow.rotation = Vector3(0.3 + rest_bend * 0.4 + maxf(0.0, sin(step)) * 0.3 * _walking, 0, 0)


## The middle of the head, in world space.
func head_position() -> Vector3:
	return _head.global_transform * Vector3(0, HEAD_R, 0)


static func anim_id(name: StringName) -> int:
	return ANIMS.get(name, 0)


static func anim_name(id: int) -> StringName:
	for name: StringName in ANIMS:
		if ANIMS[name] == id:
			return name
	return &"idle"


func _joint(parent: Node3D, at: Vector3) -> Node3D:
	var joint := Node3D.new()
	joint.position = at
	parent.add_child(joint)
	return joint


## A mesh part hung from `parent`. `offset` moves it so a capsule bone runs down
## -Y from the joint instead of straddling it.
func _part(id: StringName, parent: Node3D, offset := Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = _mesh(id)
	part.position = offset
	part.layers = HouseBuilder.MOVING_LAYER
	parent.add_child(part)
	return part


static func _material(id: StringName) -> StandardMaterial3D:
	match id:
		&"skin":
			if _skin == null:
				_skin = StandardMaterial3D.new()
				_skin.albedo_color = Color(0.76, 0.58, 0.48)
				_skin.roughness = 0.7
			return _skin
		&"shirt":
			if _shirt == null:
				_shirt = StandardMaterial3D.new()
				_shirt.albedo_color = Color(0.30, 0.40, 0.50)
				_shirt.roughness = 0.85
			return _shirt
		&"pants":
			if _pants == null:
				_pants = StandardMaterial3D.new()
				_pants.albedo_color = Color(0.24, 0.24, 0.30)
				_pants.roughness = 0.85
			return _pants
	return _shirt


static func _mesh(id: StringName, detailed := true) -> Mesh:
	var key := StringName("%s/%s" % [id, "hi" if detailed else "lo"])
	if not _meshes.has(key):
		_meshes[key] = _make(id, detailed)
	return _meshes[key]


static func _make(id: StringName, detailed := true) -> Mesh:
	var segments := 12 if detailed else 6
	match id:
		&"torso":
			var box := BoxMesh.new()
			box.size = Vector3(0.34, TORSO + 0.1, 0.20)
			box.material = _material(&"shirt")
			return box
		&"neck":
			var neck := CylinderMesh.new()
			neck.top_radius = 0.05
			neck.bottom_radius = 0.06
			neck.height = NECK + 0.04
			neck.radial_segments = segments
			neck.material = _material(&"skin")
			return neck
		&"head":
			var head := SphereMesh.new()
			head.radius = HEAD_R
			head.height = HEAD_R * 2.0
			head.radial_segments = segments
			head.rings = segments / 2
			head.material = _material(&"skin")
			return head
		&"thigh":
			return _capsule(THIGH, LEG_R, _material(&"pants"), segments)
		&"shin":
			return _capsule(SHIN, LEG_R * 0.85, _material(&"pants"), segments)
		&"foot":
			var box := BoxMesh.new()
			box.size = Vector3(0.09, 0.06, 0.20)
			box.material = _material(&"pants")
			return box
		&"upper_arm":
			return _capsule(UPPER_ARM, ARM_R, _material(&"shirt"), segments)
		&"forearm":
			return _capsule(FOREARM, ARM_R * 0.9, _material(&"skin"), segments)
		&"hand":
			var ball := SphereMesh.new()
			ball.radius = ARM_R * 1.1
			ball.height = ARM_R * 2.2
			ball.radial_segments = segments
			ball.rings = segments / 2
			ball.material = _material(&"skin")
			return ball
		_:
			return _capsule(0.2, ARM_R, _material(&"shirt"), segments)


## A capsule hanging from its top joint, centred so the bone runs down -Y.
static func _capsule(length: float, radius: float, mat: StandardMaterial3D, segments: int) -> CapsuleMesh:
	var cap := CapsuleMesh.new()
	cap.radius = radius
	cap.height = length + radius * 2.0
	cap.radial_segments = segments
	cap.rings = maxi(2, segments / 2)
	cap.material = mat
	return cap