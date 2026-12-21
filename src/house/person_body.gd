class_name PersonBody
extends Node3D
## A dreamer's body, seen by the partner: the modelled dreamer (CR15,
## model/dreamer.glb - grey polo, dark jeans, blue canvas sneakers) skinned to a
## joint hierarchy the code animates: it walks, runs, crouches, jumps, climbs,
## mantles, digs, hides, crawls and slides. Each bone follows its joint. Faces +Z.
## Its owner sets `stance` and `moved`; `name_anchor` is where the partner hangs
## the name tag.

const HIP := 0.92
const TORSO := 0.55
const NECK := 0.08
const HEAD_R := 0.105
const SHOULDER := 0.20
const MODEL := "res://src/house/model/dreamer.glb"
const UPPER_ARM := 0.27
const FOREARM := 0.25
const THIGH := 0.42
const SHIN := 0.40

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
var _ankles: Array[Node3D] = []
var _wrists: Array[Node3D] = []
## The model's skeleton, and for each bone: {bone, joint, from} where `from`
## turns the joint's pose into the bone's (both in this body's space).
var _skeleton: Skeleton3D
var _model: Node3D
var _bones: Array[Dictionary] = []
var _skeleton_from := Transform3D.IDENTITY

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
	_ankles = []
	_wrists = []
	_bones = []
	_skeleton = null
	_build()


func _build() -> void:
	add_child(_hips)
	_hips.position.y = HIP
	_hips.add_child(_spine)
	_spine.add_child(_chest)
	_chest.position = Vector3(0, TORSO, 0)
	_chest.add_child(_neck)
	_neck.position = Vector3(0, 0.02, 0)
	_neck.add_child(_head)
	_head.position = Vector3(0, NECK, 0)
	name_anchor.position = Vector3(0, HEAD_R * 2.2, 0)
	_head.add_child(name_anchor)
	for side: float in [-1.0, 1.0]:
		var leg := _joint(_hips, Vector3(side * 0.09, -0.02, 0))
		var knee := _joint(leg, Vector3(0, -THIGH, 0))
		var ankle := _joint(knee, Vector3(0, -SHIN, 0))
		_legs.append(leg)
		_knees.append(knee)
		_ankles.append(ankle)

		var arm := _joint(_chest, Vector3(side * SHOULDER, -0.02, 0))
		var elbow := _joint(arm, Vector3(0, -UPPER_ARM, 0))
		var wrist := _joint(elbow, Vector3(0, -FOREARM, 0))
		_arms.append(arm)
		_elbows.append(elbow)
		_wrists.append(wrist)
	_dress()


## Puts on the model and ties each of its bones to a joint (CR15 D2).
func _dress() -> void:
	_model = (load(MODEL) as PackedScene).instantiate()
	add_child(_model)
	_skeleton = _model.find_children("*", "Skeleton3D", true, false)[0]
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mesh.layers = HouseBuilder.MOVING_LAYER
		mesh.lod_bias = 1.0 if detailed else 0.3
		mesh.extra_cull_margin = 1.0
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
			if material:
				material.vertex_color_use_as_albedo = true
				material.albedo_color = Color.WHITE
	var joints := {&"hips": _hips, &"spine": _spine, &"chest": _chest, &"neck": _neck, &"head": _head}
	for i in 2:
		var tail := "_L" if i == 1 else "_R"
		joints[StringName("thigh" + tail)] = _legs[i]
		joints[StringName("shin" + tail)] = _knees[i]
		joints[StringName("foot" + tail)] = _ankles[i]
		joints[StringName("upper_arm" + tail)] = _arms[i]
		joints[StringName("forearm" + tail)] = _elbows[i]
		joints[StringName("hand" + tail)] = _wrists[i]
	_skeleton_from = _in_body(_skeleton)
	var order: Array[int] = []
	for bone in _skeleton.get_bone_count():
		order.append(bone)
	# Parents before children, so each bone's pose is set after its parent's.
	order.sort_custom(func(a: int, b: int) -> bool: return _depth(a) < _depth(b))
	for bone in order:
		var key := StringName(_skeleton.get_bone_name(bone).replace(".", "_"))
		if not joints.has(key):
			continue
		var joint: Node3D = joints[key]
		var rest := _skeleton_from * _skeleton.get_bone_global_rest(bone)
		_bones.append({"bone": bone, "joint": joint, "from": _in_body(joint).affine_inverse() * rest})


func _depth(bone: int) -> int:
	var depth := 0
	var parent := _skeleton.get_bone_parent(bone)
	while parent >= 0:
		depth += 1
		parent = _skeleton.get_bone_parent(parent)
	return depth


## A node's transform in this body's own space.
func _in_body(node: Node3D) -> Transform3D:
	var at := node.transform
	var parent := node.get_parent() as Node3D
	while parent != null and parent != self:
		at = parent.transform * at
		parent = parent.get_parent() as Node3D
	return at


## Every bone where its joint now is.
func _pose_bones() -> void:
	if _skeleton == null:
		return
	var into := _skeleton_from.affine_inverse()
	for tie: Dictionary in _bones:
		var pose := into * _in_body(tie.joint) * (tie.from as Transform3D)
		_skeleton.set_bone_global_pose(int(tie.bone), pose)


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
	_pose_bones()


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
