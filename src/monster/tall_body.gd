class_name TallBody
extends Node3D
## The Tall One's body: three metres of grey skin over bone, arms so long the
## claws drag on the floor, and a small eyeless head split by a vertical slit
## that opens sideways. Everything here is generated; nothing is imported.
## Faces +Z. Its owner sets `stance`, `mouth`, `focus_point` and `moved`.

const HIP := 1.9
const SPINE := 0.64
const NECK := 0.27
const SHOULDER := 0.34
const UPPER_ARM := 1.05
const FOREARM := 1.10
const THIGH := 0.95
const SHIN := 1.0
const ANKLE := 0.1
## Head radii: narrow, tall, slightly too small for the body.
const HEAD := Vector3(0.11, 0.15, 0.13)
## Needle teeth along the slit; half that on plain graphics.
const TEETH := 30
## How the stances hold the body: hip height, spine lean, where the wrists
## hang (x out, y up, z forward), stride length.
const STANCES := {
	&"stand": [1.8, 0.42, Vector3(0.5, 0.46, 0.34), 1.5],
	&"listen": [1.84, 0.34, Vector3(0.52, 0.5, 0.26), 1.5],
	&"stalk": [1.5, 0.85, Vector3(0.46, 0.5, 0.78), 1.1],
	&"run": [1.42, 1.12, Vector3(0.42, 0.34, 0.95), 2.2],
	&"scare": [1.72, 0.5, Vector3(0.6, 2.25, 0.95), 1.5],
	# Folded into a duct on elbows and knees (it is also scaled down to fit).
	&"crawl": [0.95, 1.45, Vector3(0.38, 0.35, 1.25), 1.0],
	# Up a ladder or net: upright, close to the wall, the arms taking turns
	# high above the head (the climb cycle swings them).
	&"climb": [1.55, 0.3, Vector3(0.42, 1.5, 0.5), 1.6],
	# Down through a gap: knees bent high, arms out front, the claws spread.
	&"drop": [1.15, 0.95, Vector3(0.55, 0.55, 1.0), 1.3],
	# Under a lintel or hatch: hips low, the head and shoulders tipped through.
	&"duck": [1.25, 1.0, Vector3(0.48, 0.5, 0.72), 1.4],
	# Over a hideout: the chest low and flat, the claws on the lid.
	&"check": [1.3, 1.15, Vector3(0.5, 0.62, 0.88), 0.8],
}

static var _skin: ShaderMaterial
static var _claw: StandardMaterial3D
static var _bone: StandardMaterial3D
static var _throat: StandardMaterial3D
static var _spit: StandardMaterial3D
static var _meshes: Dictionary[StringName, Mesh] = {}

## &"stand", &"listen", &"stalk", &"run" or &"scare".
var stance := &"stand"
## 0 to 1: how far the slit opens (0.1 trembles, 0.4 chasing, 1 jumpscare).
var mouth := 0.0
## Where it turns its head, or INF.
var focus_point := Vector3.INF
## Metres walked this frame, for the stride.
var moved := 0.0

var _hips := Node3D.new()
var _spine := Node3D.new()
var _chest := Node3D.new()
var _neck := Node3D.new()
var _head := Node3D.new()
var _torso: MeshInstance3D
var _jaws: Array[Node3D] = []
var _teeth: Array[MultiMeshInstance3D] = []
var _drool: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _ankles: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _elbows: Array[Node3D] = []
var _wrists: Array[Node3D] = []
var _fingers: Array[Node3D] = []

## Plain graphics (Store's Detailed off): fewer rings per tube and half the
## teeth, so the body costs about 8k triangles instead of 40k. The relief
## stays in the shader, so it still reads as sinew from a distance.
var detailed := true

var _time := 0.0
var _phase := 0.0
var _open := 0.0
var _hip_height := 1.8
var _lean := 0.42
var _wrist := Vector3(0.5, 0.46, 0.34)
var _walking := 0.0
var _breath := 0.0
var _listen := 0.0
## Head twitches: a sudden snap to a new angle, held, then eased back.
var _snap_at := 0.0
var _snap := Vector3.ZERO
var _snap_until := 0.0


static func skin() -> ShaderMaterial:
	if _skin == null:
		_skin = ShaderMaterial.new()
		_skin.shader = preload("res://src/monster/skin.gdshader")
	return _skin


static func claw_material() -> StandardMaterial3D:
	if _claw == null:
		_claw = StandardMaterial3D.new()
		_claw.albedo_color = Color(0.07, 0.06, 0.05)
		_claw.roughness = 0.28
		_claw.clearcoat_enabled = true
		_claw.clearcoat = 0.6
		_claw.clearcoat_roughness = 0.2
	return _claw


func _init() -> void:
	detailed = Store.settings.detailed
	_build()


## Swaps the meshes when the detail setting changes mid-session.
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
	_jaws = []
	_teeth = []
	_drool = []
	_legs = []
	_knees = []
	_ankles = []
	_arms = []
	_elbows = []
	_wrists = []
	_fingers = []
	_build()


func _build() -> void:
	add_child(_hips)
	_hips.position.y = HIP
	_hips.add_child(_spine)
	_torso = _part(&"torso", _spine)
	_spine.add_child(_chest)
	_chest.position = Vector3(0, SPINE, 0)
	_part(&"yoke", _chest)
	_chest.add_child(_neck)
	_neck.position = Vector3(0, 0.03, 0.02)
	_part(&"neck", _neck)
	_neck.add_child(_head)
	_head.position = Vector3(0, NECK, 0.03)
	_build_head()
	for side: float in [-1.0, 1.0]:
		var leg := _joint(_hips, Vector3(side * 0.13, -0.02, 0))
		_part(&"thigh", leg)
		var knee := _joint(leg, Vector3(0, -THIGH, 0))
		_part(&"shin", knee)
		var ankle := _joint(knee, Vector3(0, -SHIN, 0))
		_part(&"foot", ankle)
		_legs.append(leg)
		_knees.append(knee)
		_ankles.append(ankle)

		var arm := _joint(_chest, Vector3(side * SHOULDER, -0.04, -0.01))
		_part(&"upper_arm", arm)
		var elbow := _joint(arm, Vector3(0, -UPPER_ARM, 0))
		_part(&"forearm", elbow)
		var wrist := _joint(elbow, Vector3(0, -FOREARM, 0))
		_part(&"palm", wrist)
		for i in 3:
			var finger := _joint(wrist, Vector3((i - 1) * 0.026 * side, -0.115, 0.004 * absf(i - 1)))
			finger.rotation.z = (i - 1) * 0.08 * side
			_part(&"finger", finger)
			var tip := _joint(finger, Vector3(0, -0.13, 0))
			var nail := MeshInstance3D.new()
			nail.mesh = _mesh(&"claw")
			nail.layers = HouseBuilder.MOVING_LAYER
			tip.add_child(nail)
			_fingers.append(finger)
			_fingers.append(tip)
		_arms.append(arm)
		_elbows.append(elbow)
		_wrists.append(wrist)


## The head: two halves hinged at the back, a wet dark throat between them.
func _build_head() -> void:
	if _throat == null:
		_throat = StandardMaterial3D.new()
		_throat.albedo_color = Color(0.06, 0.005, 0.008)
		_throat.roughness = 0.12
		_throat.clearcoat_enabled = true
		_throat.clearcoat = 1.0
	var throat := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.06
	ball.height = 0.12
	ball.material = _throat
	throat.mesh = ball
	throat.scale = Vector3(0.45, 1.6, 0.9)
	throat.position = Vector3(0, 0.12, -0.04)
	throat.layers = HouseBuilder.MOVING_LAYER
	_head.add_child(throat)
	var hinge := Vector3(0, 0.13, 0.03 - HEAD.z * 0.85)
	for side: float in [-1.0, 1.0]:
		var jaw := Node3D.new()
		jaw.position = hinge
		_head.add_child(jaw)
		var half := MeshInstance3D.new()
		half.mesh = _mesh(&"head_right" if side > 0.0 else &"head_left")
		half.position = Vector3(side * 0.0022, 0, HEAD.z * 0.85)
		half.layers = HouseBuilder.MOVING_LAYER
		jaw.add_child(half)
		_jaws.append(jaw)
		var teeth := _make_teeth(side)
		half.add_child(teeth)
		_teeth.append(teeth)
	_build_drool()


## Needle teeth along the front edge of each half, pointing across the slit.
func _make_teeth(side: float) -> MultiMeshInstance3D:
	if _bone == null:
		_bone = StandardMaterial3D.new()
		_bone.albedo_color = Color(0.78, 0.72, 0.58)
		_bone.roughness = 0.3
	var tooth := CylinderMesh.new()
	tooth.top_radius = 0.0004
	tooth.bottom_radius = 0.0042
	tooth.height = 1.0
	tooth.radial_segments = 6
	tooth.rings = 1
	tooth.material = _bone
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = tooth
	many.instance_count = TEETH if detailed else TEETH / 2
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = many
	shown.layers = HouseBuilder.MOVING_LAYER
	shown.set_meta(&"side", side)
	return shown


func _place_teeth(shown: MultiMeshInstance3D, open: float) -> void:
	var side: float = shown.get_meta(&"side")
	var grow := smoothstep(0.03, 0.35, open)
	shown.visible = grow > 0.0
	if not shown.visible:
		return
	var count: int = shown.multimesh.instance_count
	for i in count:
		var inner := i >= count * 3 / 5
		var place := float(i - count * 3 / 5) / float(count - count * 3 / 5) if inner else float(i) / float(count * 3 / 5)
		var tilt := lerpf(0.2, 0.86, place) * PI
		var edge := _head_point(Vector3(0.0, cos(tilt), sin(tilt)))
		var ragged := 0.7 + 0.6 * absf(sin(i * 12.9898) * 43.7 - floorf(sin(i * 12.9898) * 43.7))
		var length := (0.024 if inner else 0.036) * ragged * grow
		var dir := Vector3(-side, 0.25 * sin(i * 2.7), -0.3).normalized()
		var root := edge + Vector3(side * 0.003, 0, -(0.022 if inner else 0.006))
		var across := dir.cross(Vector3.UP).normalized()
		var basis := Basis(across, dir * length, across.cross(dir))
		shown.multimesh.set_instance_transform(i, Transform3D(basis, root + dir * length * 0.4))


## Strings of spit across the slit, stretching as it opens.
func _build_drool() -> void:
	if _spit == null:
		_spit = StandardMaterial3D.new()
		_spit.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_spit.albedo_color = Color(0.86, 0.8, 0.76, 0.55)
		_spit.roughness = 0.04
		_spit.clearcoat_enabled = true
		_spit.clearcoat = 1.0
		_spit.rim_enabled = true
		_spit.rim = 0.6
	for spot: Vector3 in [Vector3(0, -0.55, 0.83), Vector3(0, -0.2, 0.98), Vector3(0, -0.85, 0.52)]:
		var strand := Node3D.new()
		strand.position = Vector3(0, 0.13, 0.03) + _head_point(spot.normalized())
		var mesh := MeshInstance3D.new()
		mesh.mesh = _tube(PackedVector3Array([Vector3(0, 0.003, 0), Vector3(0, -0.05, 0.003), Vector3(0, -0.12, 0.0), Vector3(0, -0.2, -0.003), Vector3(0, -0.23, 0)]),
			PackedVector2Array([Vector2(0.003, 0.003), Vector2(0.0013, 0.0013), Vector2(0.001, 0.001), Vector2(0.0018, 0.0018), Vector2(0.004, 0.004)]))
		mesh.material_override = _spit
		mesh.layers = HouseBuilder.MOVING_LAYER
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		strand.add_child(mesh)
		strand.set_meta(&"phase", spot.y * 13.0)
		_head.add_child(strand)
		_drool.append(strand)


func _process(delta: float) -> void:
	animate(delta)


## Moves every joint for this frame from `stance`, `mouth`, `focus_point` and `moved`.
func animate(delta: float) -> void:
	if not is_inside_tree():
		return
	_time += delta
	var hold: Array = STANCES.get(stance, STANCES[&"stand"])
	var ease := 1.0 - exp(-delta * 4.0)
	_hip_height = lerpf(_hip_height, hold[0], ease)
	_lean = lerpf(_lean, hold[1], ease)
	_wrist = _wrist.lerp(hold[2], ease)
	var stride: float = hold[3]
	var speed := moved / maxf(delta, 0.001)
	_walking = lerpf(_walking, clampf(speed / 1.2, 0.0, 1.0), 1.0 - exp(-delta * 6.0))
	_phase += moved / stride * PI
	_listen = lerpf(_listen, 1.0 if stance == &"listen" else 0.0, 1.0 - exp(-delta * 5.0))
	moved = 0.0

	# Breathing: slow and deep at rest, a fast wet rasp when it runs.
	_breath += delta * lerpf(1.2, 4.0, _walking * float(stance == &"run") + float(stance == &"scare"))
	var lungs := pow(0.5 + 0.5 * sin(_breath), 1.6)
	_torso.scale = Vector3(1.0 + 0.035 * lungs, 1.0 + 0.01 * lungs, 1.0 + 0.06 * lungs)

	var running := stance == &"run"
	_hips.position = Vector3(0, _hip_height + absf(sin(_phase)) * 0.05 * _walking, 0)
	_hips.rotation = Vector3(0, sin(_phase) * 0.08 * _walking, sin(_phase) * 0.05 * _walking)
	_spine.rotation = Vector3(_lean + sin(_breath) * 0.012, -_hips.rotation.y * 1.4, -_hips.rotation.z * 0.8)
	_chest.rotation = Vector3(0.06 + 0.02 * sin(_time * 0.7), 0, 0.02 * sin(_time * 0.45))

	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var step := _phase + PI * i
		var foot := Vector3(side * 0.19, ANKLE, 0.04)
		foot.z += sin(step) * stride * 0.32 * _walking
		foot.y += maxf(0.0, cos(step)) * (0.22 if running else 0.14) * _walking
		_reach(_legs[i], _knees[i], THIGH, SHIN, _to_parent(_legs[i], foot), Vector3(side * 0.15, 0, 1))
		_ankles[i].basis = _ankles[i].get_parent_node_3d().global_basis.inverse() * global_basis.orthonormalized()

		var wrist := Vector3(side * _wrist.x, _wrist.y, _wrist.z)
		if running:
			# Knuckle-walking: the arms join the gait as front legs.
			var reach := step + PI * 0.5
			wrist.z += sin(reach) * 0.38 * _walking
			wrist.y += maxf(0.0, cos(reach)) * 0.22 * _walking
		elif stance == &"climb":
			# Hand over hand: one arm reaches high as the other pulls down,
			# each at its own half-pace so the hold never slips.
			var climb := _phase * 0.5 + PI * i
			wrist.y += maxf(0.0, sin(climb)) * 0.75 - 0.35
			wrist.z -= 0.15 + 0.2 * sin(climb)
		else:
			# The arms hang and drag behind the stride, claws in the balls.
			wrist.z -= sin(step) * 0.18 * _walking
		wrist.x += sin(_time * 0.8 + i * 1.9) * 0.025
		wrist.z += sin(_time * 0.6 + i * 2.3) * 0.03
		if stance == &"scare":
			wrist.y += sin(_time * 9.0 + i * 2.0) * 0.04
		_reach(_arms[i], _elbows[i], UPPER_ARM, FOREARM, _to_parent(_arms[i], wrist), Vector3(side * 0.7, 0.2, -1))
		# The hands hang plumb, palms in; in a scare they turn the claws out.
		var droop := Basis(Vector3.RIGHT, -0.15 if stance != &"scare" else -1.3) * Basis(Vector3.UP, side * -0.25)
		_wrists[i].basis = (_wrists[i].get_parent_node_3d().global_basis.orthonormalized().inverse() * (global_basis.orthonormalized() * droop)).orthonormalized()
	var curl := -0.45 + 0.08 * sin(_time * 1.3)
	if stance == &"scare":
		curl = 0.15 + 0.1 * sin(_time * 7.0)
	elif running:
		curl = -0.9
	for f in _fingers.size():
		var twitch := 0.05 * sin(_time * 2.1 + f * 1.7)
		_fingers[f].rotation.x = (curl if f % 2 == 0 else curl * 1.2) + twitch

	_animate_head(delta)


func _animate_head(delta: float) -> void:
	# Twitches: a sudden snap every few seconds, more often when it listens.
	if _time > _snap_at:
		_snap_at = _time + randf_range(0.6, 1.6) if _listen > 0.5 else _time + randf_range(1.5, 4.5)
		_snap = Vector3(randf_range(-0.12, 0.12), randf_range(-0.25, 0.25), randf_range(-0.18, 0.18))
		_snap_until = _time + 0.08 + randf() * 0.5
	var snap := _snap if _time < _snap_until else Vector3.ZERO
	var turn := 0.0
	var tilt := 0.0
	if focus_point != Vector3.INF:
		var to := _chest.global_transform.affine_inverse() * focus_point - _neck.position
		turn = clampf(atan2(to.x, to.z), -1.3, 1.3)
		var flat := Vector2(to.x, to.z).length()
		tilt = clampf(atan2(to.y - NECK, maxf(flat, 0.1)), -0.9, 0.9)
	# The neck juts forward from the hunch; the head tips back up to face ahead.
	var lean := _lean + 0.06
	_neck.rotation = Vector3(-lean * 0.35, turn * 0.6, _listen * 0.42) + snap * 0.5
	_head.rotation = Vector3(-lean * 0.55 - tilt + sin(_time * 0.9) * 0.02, turn * 0.4, _listen * 0.2) + snap
	# The slit: a tremble when nearly closed, wide when it means it.
	var want := mouth + (0.03 * sin(_time * 23.0) if mouth < 0.15 else 0.04 * sin(_time * 17.0))
	_open = lerpf(_open, maxf(0.0, want), 1.0 - exp(-delta * 10.0))
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_jaws[i].rotation = Vector3(0, side * _open * 0.62, side * _open * 0.06)
		_place_teeth(_teeth[i], _open)
	for strand in _drool:
		var phase: float = strand.get_meta(&"phase")
		strand.visible = _open > 0.08
		strand.scale = Vector3(1.0, lerpf(0.25, 1.3, _open) * (0.85 + 0.15 * sin(_time * 0.7 + phase)), 1.0)
		strand.rotation = Vector3(sin(_time * 2.3 + phase) * 0.2, 0, sin(_time * 1.7 + phase) * 0.15)


## The middle of the head, in world space.
func head_position() -> Vector3:
	return _head.global_transform * Vector3(0, 0.13, 0.03)


## A point in this body's space, moved into the space of `joint`'s parent.
func _to_parent(joint: Node3D, local: Vector3) -> Vector3:
	return joint.get_parent_node_3d().global_transform.affine_inverse() * (global_transform * local)


## Two-bone reach: turns `root` and `mid` (bones along -Y) so the end of `mid`
## lands on `target` (in the root's parent space), bending towards `pole`.
static func _reach(root: Node3D, mid: Node3D, a: float, b: float, target: Vector3, pole: Vector3) -> void:
	var p := target - root.position
	var d := clampf(p.length(), absf(a - b) + 0.02, (a + b) * 0.999)
	var dir := p.normalized()
	var bend := pole - dir * pole.dot(dir)
	if bend.length() < 0.001:
		bend = Vector3.FORWARD
	bend = bend.normalized()
	var angle := acos(clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0))
	var upper := dir * cos(angle) + bend * sin(angle)
	var lower := (dir * d - upper * a).normalized()
	var hinge := dir.cross(bend).normalized()
	var top := _along(upper, hinge)
	root.basis = top
	mid.basis = top.inverse() * _along(lower, hinge)


## A basis whose -Y runs along `v`, with X as close to `hint` as it can be.
static func _along(v: Vector3, hint: Vector3) -> Basis:
	var y := -v.normalized()
	var x := (hint - y * hint.dot(y)).normalized()
	return Basis(x, y, x.cross(y))


func _joint(parent: Node3D, at: Vector3) -> Node3D:
	var joint := Node3D.new()
	joint.position = at
	parent.add_child(joint)
	return joint


func _part(id: StringName, parent: Node3D) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = _mesh(id)
	part.layers = HouseBuilder.MOVING_LAYER
	parent.add_child(part)
	return part


## Meshes are cached per detail level, so turning Detailed off rebuilds a
## cheaper body instead of reusing the expensive one.
static func _mesh(id: StringName, detailed := true) -> Mesh:
	var key := StringName("%s/%s" % [id, "hi" if detailed else "lo"])
	if not _meshes.has(key):
		_meshes[key] = _make(id, detailed)
	return _meshes[key]


static func _make(id: StringName, detailed := true) -> Mesh:
	match id:
		&"torso":
			return _tube(PackedVector3Array([Vector3(0, -0.16, 0.0), Vector3(0, -0.1, 0), Vector3(0, 0.0, 0), Vector3(0, 0.1, 0.01), Vector3(0, 0.2, 0.02),
				Vector3(0, 0.3, 0.03), Vector3(0, 0.42, 0.03), Vector3(0, 0.53, 0.02), Vector3(0, 0.62, 0.0), Vector3(0, 0.7, 0.0)]),
				PackedVector2Array([Vector2(0.03, 0.03), Vector2(0.13, 0.09), Vector2(0.15, 0.1), Vector2(0.11, 0.08), Vector2(0.085, 0.07),
				Vector2(0.15, 0.11), Vector2(0.17, 0.125), Vector2(0.16, 0.11), Vector2(0.12, 0.085), Vector2(0.05, 0.05)]), &"ribs", Vector3.RIGHT, Vector2.ZERO, detailed)
		&"yoke":
			# Collarbones and the bony knobs of the shoulders.
			return _tube(PackedVector3Array([Vector3(-SHOULDER - 0.06, -0.05, -0.01), Vector3(-SHOULDER, -0.02, 0.0), Vector3(-0.18, 0.03, 0.04),
				Vector3(0, 0.05, 0.05), Vector3(0.18, 0.03, 0.04), Vector3(SHOULDER, -0.02, 0.0), Vector3(SHOULDER + 0.06, -0.05, -0.01)]),
				PackedVector2Array([Vector2(0.01, 0.01), Vector2(0.062, 0.062), Vector2(0.04, 0.05), Vector2(0.05, 0.06), Vector2(0.04, 0.05),
				Vector2(0.062, 0.062), Vector2(0.01, 0.01)]), &"plain", Vector3.UP, Vector2.ZERO, detailed)
		&"neck":
			return _tube(PackedVector3Array([Vector3(0, -0.06, -0.01), Vector3(0, 0.04, 0), Vector3(0, 0.14, 0.01), Vector3(0, 0.24, 0.02), Vector3(0, 0.33, 0.03)]),
				PackedVector2Array([Vector2(0.085, 0.07), Vector2(0.058, 0.052), Vector2(0.05, 0.047), Vector2(0.052, 0.05), Vector2(0.06, 0.06)]), &"tendons", Vector3.RIGHT, Vector2.ZERO, detailed)
		&"thigh":
			return _limb(THIGH, [0.08, 0.07, 0.052, 0.038, 0.046], Vector2(0.0, 0.0), detailed)
		&"shin":
			return _limb(SHIN, [0.046, 0.042, 0.03, 0.022, 0.028], Vector2(0.0, 0.5), detailed)
		&"upper_arm":
			return _limb(UPPER_ARM, [0.052, 0.042, 0.031, 0.026, 0.034], Vector2(0.0, 0.0), detailed)
		&"forearm":
			return _limb(FOREARM, [0.034, 0.031, 0.024, 0.017, 0.021], Vector2(0.05, 0.45), detailed)
		&"palm":
			return _tube(PackedVector3Array([Vector3(0, 0.02, 0), Vector3(0, -0.02, 0), Vector3(0, -0.07, 0.004), Vector3(0, -0.11, 0.004), Vector3(0, -0.125, 0)]),
				PackedVector2Array([Vector2(0.014, 0.014), Vector2(0.026, 0.018), Vector2(0.045, 0.017), Vector2(0.048, 0.016), Vector2(0.03, 0.012)]), &"plain", Vector3.RIGHT, Vector2(0.55, 0.8), detailed)
		&"finger":
			return _tube(PackedVector3Array([Vector3(0, 0.01, 0), Vector3(0, -0.03, 0.002), Vector3(0, -0.065, 0.0), Vector3(0, -0.1, 0.002), Vector3(0, -0.13, 0), Vector3(0, -0.14, 0)]),
				PackedVector2Array([Vector2(0.012, 0.012), Vector2(0.0105, 0.0105), Vector2(0.0125, 0.0125), Vector2(0.009, 0.009), Vector2(0.0105, 0.0105), Vector2(0.006, 0.006)]), &"plain", Vector3.RIGHT, Vector2(0.8, 0.9), detailed)
		&"claw":
			var hook := _tube(PackedVector3Array([Vector3(0, 0.012, -0.004), Vector3(0, -0.04, 0.0), Vector3(0, -0.1, 0.012), Vector3(0, -0.15, 0.036), Vector3(0, -0.18, 0.07), Vector3(0, -0.19, 0.1)]),
				PackedVector2Array([Vector2(0.011, 0.013), Vector2(0.009, 0.012), Vector2(0.007, 0.009), Vector2(0.005, 0.006), Vector2(0.0025, 0.003), Vector2(0.0004, 0.0004)]), &"plain", Vector3.RIGHT, Vector2.ZERO, detailed)
			hook.surface_set_material(0, claw_material())
			return hook
		&"foot":
			return _tube(PackedVector3Array([Vector3(0, 0.03, -0.02), Vector3(0, -0.03, -0.07), Vector3(0, -0.07, 0.02), Vector3(0, -0.085, 0.14), Vector3(0, -0.09, 0.26), Vector3(0, -0.095, 0.33)]),
				PackedVector2Array([Vector2(0.03, 0.03), Vector2(0.045, 0.04), Vector2(0.05, 0.03), Vector2(0.055, 0.022), Vector2(0.05, 0.016), Vector2(0.012, 0.008)]), &"plain", Vector3.RIGHT, Vector2(0.7, 0.9), detailed)
		&"head_left":
			return _head_half(-1.0, detailed)
		_:
			return _head_half(1.0, detailed)


## A straight limb with knobbly joints at each end, hanging from its top.
## `grime` is how dirty it gets from top to bottom (0 to 1).
static func _limb(length: float, widths: Array, grime: Vector2, detailed := true) -> Mesh:
	var top: float = widths[0]
	var points := PackedVector3Array([Vector3(0, top * 1.4, 0), Vector3(0, top * 1.2, 0), Vector3(0, top * 0.7, 0)])
	var radii := PackedVector2Array([Vector2(0.002, 0.002), Vector2(top, top) * 0.6, Vector2(top, top) * 0.95])
	for i in widths.size():
		var w: float = widths[i]
		points.append(Vector3(0, -length * i / (widths.size() - 1.0), 0.016 * sin(PI * i / (widths.size() - 1.0))))
		radii.append(Vector2(w, w * 0.92))
	var end: float = widths[-1]
	points.append_array([Vector3(0, -length - end * 0.8, 0), Vector3(0, -length - end * 1.3, 0)])
	radii.append_array([Vector2(end, end) * 0.8, Vector2(0.002, 0.002)])
	return _tube(points, radii, &"sinew", Vector3.RIGHT, grime, detailed)


## Sweeps an oval along a curve. Radii are (across, front to back).
## `relief`: &"plain", &"ribs" (torso), &"tendons" (neck) or &"sinew" (limbs).
## On plain graphics: fewer sides and rings, and the relief left to the shader.
static func _tube(points: PackedVector3Array, radii: PackedVector2Array, relief := &"plain", hint := Vector3.RIGHT, grime := Vector2.ZERO, detailed := true) -> ArrayMesh:
	var around := 24 if detailed else 10
	var between := (22 if relief == &"ribs" else 8) if detailed else (6 if relief == &"ribs" else 3)
	if not detailed:
		relief = &"plain"
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := (points.size() - 1) * between + 1
	for ring in rings:
		var place := float(ring) / between
		var i := mini(int(place), points.size() - 2)
		var t := place - i
		var before := maxi(i - 1, 0)
		var after := mini(i + 2, points.size() - 1)
		var centre := points[i].cubic_interpolate(points[i + 1], points[before], points[after], t)
		var ahead := points[i].cubic_interpolate(points[i + 1], points[before], points[after], minf(t + 0.05, 1.05))
		var radius := radii[i].lerp(radii[i + 1], smoothstep(0.0, 1.0, t))
		var along := (ahead - centre).normalized()
		var across := (hint - along * along.dot(hint)).normalized()
		var front := across.cross(along)
		if front.z < 0.0 or (absf(front.z) < 0.01 and front.y > 0.0):
			front = -front
		var fraction := float(ring) / (rings - 1)
		surface.set_color(Color(0, 0, lerpf(grime.x, grime.y, fraction)))
		for step in around:
			var angle := TAU * step / around
			var swell := 1.0
			if relief == &"ribs":
				if centre.y > 0.2 and centre.y < 0.6:
					# Ribs slope down towards the front; the belly sinks under them.
					var level := centre.y + maxf(0.0, sin(angle)) * 0.06
					swell += 0.08 * sin(level * 80.0) * smoothstep(0.2, 0.3, centre.y) * smoothstep(0.6, 0.5, centre.y) * absf(cos(angle) * 0.6 + 0.4)
				if sin(angle) < -0.9:
					# A ridge of vertebrae down the back.
					swell += 0.12 + 0.22 * pow(maxf(0.0, sin(centre.y * 38.0)), 6.0)
				if sin(angle) < -0.3 and centre.y > 0.35:
					# Shoulder blades standing out of the back.
					swell += 0.12 * pow(absf(cos(angle)), 2.0) * smoothstep(0.35, 0.5, centre.y) * smoothstep(0.7, 0.55, centre.y)
			elif relief == &"tendons":
				for ridge: float in [0.9, PI - 0.9]:
					swell += 0.2 * exp(-pow((angle - ridge) * 5.0, 2.0))
				if sin(angle) < -0.85:
					swell += 0.1 + 0.15 * pow(maxf(0.0, sin(centre.y * 45.0)), 6.0)
			elif relief == &"sinew":
				# Long muscles gone to cords, and a bony edge down the front.
				swell += 0.07 * pow(absf(sin(angle * 2.0 + centre.y * 1.5)), 6.0) + 0.05 * pow(maxf(0.0, sin(angle)), 12.0)
			surface.add_vertex(centre + across * cos(angle) * radius.x * swell + front * sin(angle) * radius.y * swell)
	for ring in rings - 1:
		for step in around:
			var a := ring * around + step
			var b := ring * around + (step + 1) % around
			for index: int in [a, b, a + around, b, b + around, a + around]:
				surface.add_index(index)
	surface.generate_normals()
	surface.set_material(skin())
	return _facing_out(surface.commit(), around)


## Normals must point away from the middle, whichever way the curve ran.
static func _facing_out(mesh: ArrayMesh, around: int) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var middle := points.size() / 2 / around * around
	var centre := Vector3.ZERO
	for i in around:
		centre += points[middle + i] / float(around)
	if normals[middle].dot(points[middle] - centre) >= 0.0:
		return mesh
	for i in normals.size():
		normals[i] = -normals[i]
	arrays[Mesh.ARRAY_NORMAL] = normals
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	indices.reverse()
	arrays[Mesh.ARRAY_INDEX] = indices
	var fixed := ArrayMesh.new()
	fixed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	fixed.surface_set_material(0, skin())
	return fixed


## A point on the right half of the head (x >= 0) for a unit direction.
static func _head_point(d: Vector3) -> Vector3:
	var front := smoothstep(0.0, 0.5, d.z)
	var narrow := 1.0 - 0.34 * smoothstep(0.1, -1.0, d.y) + 0.06 * smoothstep(0.3, 0.9, d.y)
	var p := Vector3(absf(d.x) * HEAD.x * narrow, d.y * HEAD.y, d.z * HEAD.z * (1.0 if d.z > 0.0 else 1.12))
	# A heavy brow ridge, sunken temples and hollow cheeks: a face with nothing in it.
	p.z += 0.012 * exp(-pow((d.y - 0.38) * 7.0, 2.0)) * front
	p.x -= 0.012 * exp(-(pow(d.y - 0.3, 2.0) * 18.0 + pow(d.z - 0.55, 2.0) * 8.0))
	p.x -= 0.014 * exp(-(pow(d.y + 0.2, 2.0) * 16.0 + pow(d.z - 0.6, 2.0) * 10.0))
	# The lips of the slit curl inwards.
	p.z -= 0.01 * exp(-d.x * d.x * 300.0) * front
	# The skull bulges a little behind, above the hinge.
	p.z -= 0.01 * smoothstep(0.0, -0.8, d.z) * smoothstep(-0.2, 0.6, d.y)
	return p


## One half of the head: the outer shell, and the wet cut face of the slit.
static func _head_half(side: float, detailed := true) -> Mesh:
	var down := 18 if not detailed else 44
	var around := 14 if not detailed else 30
	var deep := 5 if not detailed else 10
	var mesh := ArrayMesh.new()
	# The shell: from the front edge of the slit, round the side, to the back edge.
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	for j in down + 1:
		var tilt := PI * clampf(float(j) / down, 0.002, 0.998)
		for k in around + 1:
			var turn := PI * k / around
			var d := Vector3(sin(tilt) * sin(turn), cos(tilt), sin(tilt) * cos(turn))
			var p := _head_point(d)
			points.append(Vector3(p.x * side, p.y, p.z))
			var lip := exp(-d.x * d.x * 250.0) * smoothstep(0.0, 0.3, d.z)
			colors.append(Color(lip * 0.12, 0, 0))
	_add_grid(mesh, points, colors, around + 1, Vector3(side, 0, 0), down / 2 * (around + 1) + around / 2)
	# The cut face: dished into this half, dark and wet, seen when it opens.
	points = PackedVector3Array()
	colors = PackedColorArray()
	for j in down + 1:
		var tilt := PI * clampf(float(j) / down, 0.002, 0.998)
		var ahead := _head_point(Vector3(0, cos(tilt), sin(tilt)))
		var behind := _head_point(Vector3(0, cos(tilt), -sin(tilt)))
		for k in deep + 1:
			var t := float(k) / deep
			var p := ahead.lerp(behind, t)
			p.x = side * 0.045 * sin(PI * t) * sin(tilt)
			colors.append(Color(lerpf(0.45, 1.0, smoothstep(0.0, 0.3, t)), 0, 0))
			points.append(p)
	_add_grid(mesh, points, colors, deep + 1, Vector3(-side, 0, 0), down / 2 * (deep + 1) + deep / 2)
	return mesh


## Adds a grid of points as a smooth surface, wound so that the face at
## `probe` points along `outward`.
static func _add_grid(mesh: ArrayMesh, points: PackedVector3Array, colors: PackedColorArray, width: int, outward: Vector3, probe: int) -> void:
	var a := probe
	var flip := (points[a + 1] - points[a]).cross(points[a + width] - points[a]).dot(outward) > 0.0
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in points.size():
		surface.set_color(colors[i])
		surface.add_vertex(points[i])
	for row in points.size() / width - 1:
		for col in width - 1:
			var q := row * width + col
			var tri: Array[int] = [q, q + 1, q + width, q + 1, q + width + 1, q + width]
			if flip:
				tri = [q, q + width, q + 1, q + 1, q + width, q + width + 1]
			for index in tri:
				surface.add_index(index)
	surface.generate_normals()
	surface.set_material(skin())
	surface.commit(mesh)
