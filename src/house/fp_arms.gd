class_name FirstPersonArms
extends Node3D
## Your own forearms and hands in first person (CR18): the dreamer's brown skin,
## five fingers a hand, every joint bent by code. Model: model/fp_arms.glb, made
## by art/hands-3d/build_hands.py. The right hand holds the torch.
## Lives under the camera; `arrange()` places an arm in the camera's space.
## The hand's basis, for the right hand: x out of the back of the hand, y along
## the thumb, z back along the fingers (they point down -z). The left hand takes
## the same basis, mirrored here.

const MODEL := "res://src/house/model/fp_arms.glb"
const FINGERS: Array[String] = ["index", "middle", "ring", "pinky", "thumb"]
## The wrist at rest in the model (the elbow is the origin).
const WRIST := Vector3(0.0, 0.0, -0.255)
## Radians each joint bends at a full grip: knuckle, middle, tip. The thumb folds less.
const GRIP: Array[float] = [1.3, 1.45, 0.8]
const THUMB_GRIP: Array[float] = [0.3, 0.45, 0.5]
## Where the torch sits in the closed right hand, and the way its lens points
## (between thumb and fingers, as a torch lies across a fist): model space.
const GRIP_AT := Vector3(-0.028, 0.004, -0.325)
const TORCH_DIR := Vector3(0.0, 0.55, -0.83)

## Held in the right hand; Player builds it.
var torch: Node3D
var _skeleton: Skeleton3D
var _bone: Dictionary[StringName, int] = {}
var _rest: Array[Transform3D] = []
## Finger bone -> {rest: Quaternion, axis: Vector3 (bone space), joint, thumb}.
var _curl: Dictionary[int, Dictionary] = {}
var _torch_in_hand := Transform3D.IDENTITY


func _ready() -> void:
	var model := (load(MODEL) as PackedScene).instantiate()
	add_child(model)
	_skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.layers = HouseBuilder.MOVING_LAYER
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.extra_cull_margin = 1.0
	for i in _skeleton.get_bone_count():
		_bone[StringName(_skeleton.get_bone_name(i).replace(".", "_"))] = i
		_rest.append(_skeleton.get_bone_global_rest(i))
	for sfx: String in ["_R", "_L"]:
		# Fingers bend towards the palm: -x on the right hand, +x on its mirror.
		var palm := Vector3(-1, 0, 0) if sfx == "_R" else Vector3(1, 0, 0)
		for finger in FINGERS:
			for joint in 3:
				var bone: int = _bone[StringName("%s_%d%s" % [finger, joint + 1, sfx])]
				var along := _rest[bone].basis.y.normalized()
				var axis := along.cross(palm).normalized()
				_curl[bone] = {"rest": _skeleton.get_bone_rest(bone).basis.get_rotation_quaternion(), "joint": joint, "thumb": finger == "thumb",
					"axis": (_rest[bone].basis.orthonormalized().inverse() * axis).normalized()}
	var z := -TORCH_DIR.normalized()
	var y := (Vector3.RIGHT - z * Vector3.RIGHT.dot(z)).normalized()
	_torch_in_hand = _rest[_bone[&"hand_R"]].affine_inverse() * Transform3D(Basis(y.cross(z), y, z), GRIP_AT)


## Places an arm. `side`: 1 right, -1 left. `wrist` in this node's space; `hand`
## the hand's basis (see above); `along` from elbow to wrist; `grip` 0 open to 1
## a fist; `spread` opens the fingers a little more than rest.
func arrange(side: int, wrist: Vector3, hand: Basis, along: Vector3, grip: float, spread := 0.0) -> void:
	var sfx := "_R" if side > 0 else "_L"
	var mirror := Basis.from_scale(Vector3(-1, 1, 1))
	var h := hand.orthonormalized() if side > 0 else (mirror * hand.orthonormalized() * mirror)
	var w := wrist if side > 0 else Vector3(-wrist.x, wrist.y, wrist.z)
	var a := along if side > 0 else Vector3(-along.x, along.y, along.z)
	# The forearm points along the arm and keeps its thumb side as near the hand's as it can.
	var z := -a.normalized()
	var y := h.y - z * h.y.dot(z)
	y = y.normalized() if y.length() > 0.01 else h.x.cross(z).normalized()
	var fore := Basis(y.cross(z), y, z)
	var forearm: int = _bone[StringName("forearm" + sfx)]
	var fore_pose := Transform3D(fore, w - fore * WRIST) * _rest[forearm]
	_skeleton.set_bone_pose(forearm, fore_pose)
	var palm: int = _bone[StringName("hand" + sfx)]
	var hand_pose := Transform3D(h, w - h * WRIST) * _rest[palm]
	_skeleton.set_bone_pose(palm, fore_pose.affine_inverse() * hand_pose)
	for finger in FINGERS:
		for joint in 3:
			var bone: int = _bone[StringName("%s_%d%s" % [finger, joint + 1, sfx])]
			var info: Dictionary = _curl[bone]
			var amount: float = (THUMB_GRIP if info.thumb else GRIP)[joint] * grip - spread * (0.25 if joint == 0 else 0.1)
			_skeleton.set_bone_pose_rotation(bone, (info.rest as Quaternion) * Quaternion(info.axis, amount))
	if side > 0 and torch:
		torch.transform = hand_pose * _torch_in_hand
