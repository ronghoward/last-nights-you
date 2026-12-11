class_name PaleBody
extends Node3D
## What is left of a past self: tall, thin, white, and mostly mouth.

const UPPER_ARM := 0.72
const FOREARM := 0.78
const THIGH := 0.62
const SHIN := 0.66
const HIP_HEIGHT := 1.32
const MOUTH := Vector3(-0.38, 0.84, 0.46)

static var _skin: ShaderMaterial
static var _bone: StandardMaterial3D
static var _meshes: Dictionary[StringName, Mesh] = {}

var _hips := Node3D.new()
var _spine := Node3D.new()
var _neck := Node3D.new()
var _head: MeshInstance3D
var _teeth := MultiMeshInstance3D.new()
var _eyes: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _elbows: Array[Node3D] = []
var _wrists: Array[Node3D] = []
var _open := 0.0
var _shown_open := -1.0
var _awake := 0.0
var _sink := 0.0
var _time := 0.0
var _stride := 0.0
## Shivers: fast full-body spasms, more often the closer it is to waking.
var _shiver := -10.0
var _shiver_axis := Vector3.ZERO
## The head snaps towards its prey instead of smoothly turning.
var _snap := 0.0
var _snap_from := Vector3.ZERO
var _torso: MeshInstance3D
var _drool: Array[Node3D] = []
var _breath := 0.0

## Where it is looking, set by its Echo each frame: the player's eyes, or INF.
var focus_point := Vector3.INF
## 0 to 1: how hard the head follows `focus_point`.
var focus := 0.0
## 0 to 1: how far the arms reach for `focus_point` (IK), on top of `_awake`.
var reach := 0.0

static var _spit: StandardMaterial3D


static func skin() -> ShaderMaterial:
	if _skin == null:
		_skin = ShaderMaterial.new()
		_skin.shader = preload("res://src/echo/skin.gdshader")
	return _skin


## Living-flesh tone for the hands: paler than the echoes'
## dead white, but warmer, so the hands read as alive.
static func hand_tone() -> Color:
	return Color(0.78, 0.71, 0.64)


func build(band: Color, phase: float) -> void:
	_time = phase
	add_child(_hips)
	_hips.position.y = HIP_HEIGHT
	_hips.add_child(_spine)
	_torso = _part(&"torso", _spine)
	_neck.position = Vector3(0, 0.83, 0.17)
	_spine.add_child(_neck)
	_head = _part(&"head", _neck)
	_head.position = Vector3(0, 0.22, 0.16)
	_head.scale = Vector3(1.32, 1.46, 1.36)
	_build_teeth()
	_build_drool()
	for side: float in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var dot := SphereMesh.new()
		dot.radius = 0.0055
		dot.height = 0.011
		var light := StandardMaterial3D.new()
		light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		light.albedo_color = Color(1.0, 0.97, 0.86) * 3.0
		dot.material = light
		eye.mesh = dot
		eye.position = _face(Vector3(side * 0.36, 0.22, 0.9).normalized(), 0.0) + Vector3(0, 0, 0.012)
		_head.add_child(eye)
		_eyes.append(eye)

		var leg := _joint(_hips, Vector3(side * 0.072, 0.03, 0.005))
		_part(&"thigh", leg)
		var knee := _joint(leg, Vector3(0, -THIGH, 0))
		_part(&"shin", knee)
		_legs.append(leg)
		_knees.append(knee)

		var arm := _joint(_spine, Vector3(side * 0.17, 0.76, 0.08))
		_part(&"upper_arm", arm)
		var elbow := _joint(arm, Vector3(0, -UPPER_ARM, 0))
		_part(&"forearm", elbow)
		var wrist := _joint(elbow, Vector3(0, -FOREARM, 0))
		_part(&"hand", wrist).scale.x = side
		_arms.append(arm)
		_elbows.append(elbow)
		_wrists.append(wrist)
	# An entry wristband, in the colour of the day it was issued.
	var strap := MeshBatch.new()
	strap.cylinder(Vector3(0, -FOREARM + 0.07, 0), 0.034, 0.045, band, MeshBatch.Pattern.PLAIN, 0.7)
	strap.cushion(Vector3(0, -FOREARM + 0.07, 0.04), Vector3(0.05, 0.055, 0.012), 0.005, band.lightened(0.4), MeshBatch.Pattern.PLAIN, 0.7)
	var worn := strap.commit()
	worn.layers = HouseBuilder.MOVING_LAYER
	_elbows[0].add_child(worn)


func hand() -> Node3D:
	return _wrists[1]


## `stirring`: 0 to 1, how close it is to waking.
func pose(delta: float, moved: float, awake: bool, stirring: float, crouched: bool) -> void:
	_time += delta
	_stride += moved / 1.7
	var speed := clampf(moved / maxf(delta, 0.001) / 3.0, 0.0, 1.4)
	_awake = lerpf(_awake, float(awake), 1.0 - exp(-delta * 7.0))
	_sink = lerpf(_sink, 0.62 if crouched and not awake else 0.0, 1.0 - exp(-delta * 5.0))
	# Spasms: a shiver runs through the limbs now and then, more often as it
	# wakes, and the neck snaps round in fits instead of easing.
	var heat := maxf(_awake, stirring * 0.7)
	if _time > _shiver + lerpf(9.0, 2.2, heat) + 4.0 * absf(sin(_time * 0.83)):
		_shiver = _time
		_shiver_axis = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized()
	if heat > 0.3 and randf() < delta * (0.8 + 2.2 * heat) and _time > _snap + 0.45:
		_snap_from = _neck.rotation
		_snap = 1.0
	var shiver := exp(-(_time - _shiver) * 7.0) * sin((_time - _shiver) * 78.0) * heat
	_snap = maxf(0.0, _snap - delta * 7.5)
	var gape := 0.82 + 0.18 * sin(_time * 17.0) if awake else stirring * 0.35 + 0.04 + 0.04 * sin(_time * 1.1)
	_open = lerpf(_open, gape, 1.0 - exp(-delta * (11.0 if awake else 4.0)))
	if absf(_open - _shown_open) > 0.004:
		_set_mouth(_open)
	for eye in _eyes:
		eye.visible = stirring > 0.35 or awake

	var cycle := _stride * TAU
	_hips.position.y = HIP_HEIGHT - 0.05 - _sink + absf(sin(cycle)) * 0.035 * speed + shiver * 0.006
	_hips.rotation.z = sin(cycle) * 0.06 * speed + shiver * _shiver_axis.z * 0.03
	_hips.rotation.x = shiver * _shiver_axis.x * 0.02
	for i in 2:
		var turn := cycle + PI * i
		var side := -1.0 if i == 0 else 1.0
		_legs[i].rotation.x = -0.12 - sin(turn) * 0.55 * speed - _sink * 1.2
		_knees[i].rotation.x = 0.2 + maxf(0.0, cos(turn)) * 0.9 * speed + _sink * 2.2
		var sway := sin(_time * 0.9 + i * 1.7) * 0.05
		var asleep_arm := 0.1 + sin(turn + PI) * 0.25 * speed + sway
		var reaching := -1.5 + sin(_time * 9.0 + i * 2.1) * 0.09 + sin(turn) * 0.16
		_arms[i].rotation = Vector3(lerpf(asleep_arm, reaching, _awake), 0.0, side * lerpf(0.07, -0.02 + 0.06 * sin(_time * 7.0 + i), _awake))
		_elbows[i].rotation.x = lerpf(-0.16 + sway, -0.28 - 0.1 * sin(_time * 8.0 + i), _awake) + shiver * 0.09
		_wrists[i].rotation.x = lerpf(0.1, 0.75, _awake)
	# It breathes: slow and deep asleep, fast and shallow when hunting.
	_breath += delta * lerpf(1.1, 3.4, heat)
	var lungs := pow(0.5 + 0.5 * sin(_breath), 1.6)
	_torso.scale = Vector3(1.0 + 0.03 * lungs, 1.0 + 0.008 * lungs, 1.0 + 0.055 * lungs)
	_reach_for(delta, speed)
	_spine.rotation = Vector3(0.2 + _awake * 0.12 + sin(_time * 1.2) * 0.015 + shiver * 0.03, sin(cycle) * 0.1 * speed, sin(_time * 0.7) * 0.03 + shiver * _shiver_axis.y * 0.02)
	# The head lolls, until it does not: when it snaps, the neck jerks to a
	# new tilt in a frame or two, then settles back into the loll.
	var twitch := (sin(_time * 31.0) * sin(_time * 4.7)) * 0.16 * maxf(_awake, stirring * 0.6)
	var loll := Vector3(lerpf(0.22, -0.3, _awake), twitch * 0.6, lerpf(0.28 + sin(_time * 0.6) * 0.08, twitch, maxf(_awake, stirring)))
	var head := loll * (1.0 - _snap * 0.7) + Vector3(0.3, sin(_time * 23.0) * 0.4, -0.45) * _snap
	_neck.rotation = head.lerp(_track_angles(head), clampf(focus, 0.0, 1.0) * (1.0 - _snap * 0.6))
	_swing_drool(delta)


## Neck angles that turn the face to `focus_point`, within what a neck can do.
func _track_angles(fallback: Vector3) -> Vector3:
	if focus_point == Vector3.INF or not is_inside_tree():
		return fallback
	var to := _spine.global_transform.affine_inverse() * focus_point - _neck.position
	var flat := Vector2(to.x, to.z).length()
	var turn := clampf(atan2(to.x, to.z), -1.2, 1.2)
	# Positive X tips the face down; aim a little under the eyes, at the throat.
	var tilt := clampf(-atan2(to.y - 0.25, maxf(flat, 0.1)), -0.9, 0.7)
	return Vector3(tilt, turn, fallback.z * 0.35)


## Arms: the swung pose, blended into a two-bone reach for `focus_point` while
## it hunts. Elbows hang down and out, like something pulling itself forward.
func _reach_for(_delta: float, _speed: float) -> void:
	var weight := clampf(reach, 0.0, 1.0) * _awake
	if weight <= 0.01 or focus_point == Vector3.INF or not is_inside_tree():
		return
	var to_local := _spine.global_transform.affine_inverse()
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var arm := _arms[i]
		# Claw at the air a little either side of the target, out of step.
		var grab := focus_point + Vector3(side * 0.22, -0.3 + 0.12 * sin(_time * 6.0 + i * 2.0), 0.0)
		var p := to_local * grab - arm.position
		# Never reach backwards through its own body.
		p.z = maxf(p.z, 0.25)
		p.x += side * 0.08
		var span := UPPER_ARM + FOREARM
		var d := clampf(p.length(), 0.25, span * 0.985)
		var dir := p.normalized()
		var across := Vector3.UP.cross(dir)
		if across.length() < 0.01:
			across = Vector3.RIGHT
		across = across.normalized()
		var bone_y := -dir
		var aim := Basis(across, bone_y, across.cross(bone_y))
		var lift := acos(clampf((UPPER_ARM * UPPER_ARM + d * d - FOREARM * FOREARM) / (2.0 * UPPER_ARM * d), -1.0, 1.0))
		var bend := PI - acos(clampf((UPPER_ARM * UPPER_ARM + FOREARM * FOREARM - d * d) / (2.0 * UPPER_ARM * FOREARM), -1.0, 1.0))
		var solved := (aim * Basis(Vector3.RIGHT, lift)).orthonormalized()
		var posed := Basis.from_euler(arm.rotation)
		arm.basis = Basis(posed.get_rotation_quaternion().slerp(solved.get_rotation_quaternion(), weight))
		_elbows[i].rotation.x = lerpf(_elbows[i].rotation.x, -bend, weight)
		# Fingers splay open as the hand closes in.
		_wrists[i].rotation.x = lerpf(_wrists[i].rotation.x, -0.25 + 0.2 * sin(_time * 11.0 + i), weight)


## Strings of spit hanging from the lips, stretching as the jaw drops.
func _build_drool() -> void:
	if _spit == null:
		_spit = StandardMaterial3D.new()
		_spit.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_spit.albedo_color = Color(0.86, 0.78, 0.74, 0.55)
		_spit.roughness = 0.04
		_spit.metallic_specular = 0.9
		_spit.clearcoat_enabled = true
		_spit.clearcoat = 1.0
		_spit.clearcoat_roughness = 0.02
		_spit.rim_enabled = true
		_spit.rim = 0.6
	for spot: Vector3 in [Vector3(-0.55, -0.72, 0.42), Vector3(0.5, -0.74, 0.45), Vector3(0.08, -0.83, 0.55)]:
		var strand := Node3D.new()
		strand.position = _face(spot.normalized(), 0.0)
		var mesh := MeshInstance3D.new()
		mesh.mesh = _tube(PackedVector3Array([Vector3(0, 0.004, 0), Vector3(0, -0.04, 0.002), Vector3(0, -0.11, 0.0), Vector3(0, -0.2, -0.004), Vector3(0, -0.24, 0)]),
			PackedVector2Array([Vector2(0.0035, 0.0035), Vector2(0.0016, 0.0016), Vector2(0.0011, 0.0011), Vector2(0.002, 0.002), Vector2(0.0045, 0.0045)]))
		mesh.material_override = _spit
		mesh.layers = HouseBuilder.MOVING_LAYER
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		strand.add_child(mesh)
		strand.set_meta(&"spot", spot.normalized())
		strand.set_meta(&"phase", spot.x * 13.0)
		_head.add_child(strand)
		_drool.append(strand)


## The strands follow the lips, stretch with the jaw, and swing as it moves.
func _swing_drool(_delta: float) -> void:
	for strand in _drool:
		var spot: Vector3 = strand.get_meta(&"spot")
		var phase: float = strand.get_meta(&"phase")
		strand.position = _face(spot, _open)
		strand.scale = Vector3(1.0, lerpf(0.35, 1.35, _open) * (0.85 + 0.15 * sin(_time * 0.7 + phase)), 1.0)
		strand.rotation = Vector3(sin(_time * 2.3 + phase) * 0.25 + _awake * 0.35, 0.0, sin(_time * 1.7 + phase) * 0.2)


## Two hands curled over the rim of a hole, for an occupied hideout.
static func gripping_fingers(hole: float) -> Node3D:
	var root := Node3D.new()
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var angle := -PI / 2.0 + side * (0.42 + i * 0.13)
			var length := 0.2 + 0.03 * sin(i * 1.3)
			var curl := PackedVector3Array([Vector3(0, 0.09, -0.16), Vector3(0, 0.055, -0.02), Vector3(0, 0.01, 0.065), Vector3(0, -length * 0.5, 0.075), Vector3(0, -length, 0.05)])
			var mesh := _tube(curl, PackedVector2Array([Vector2(0.016, 0.016), Vector2(0.018, 0.018), Vector2(0.02, 0.02), Vector2(0.014, 0.014), Vector2(0.004, 0.004)]))
			var finger := MeshInstance3D.new()
			finger.mesh = mesh
			finger.layers = HouseBuilder.ALL_LAYERS
			finger.position = Vector3(cos(angle) * hole, sin(angle) * hole, 0)
			finger.rotation.z = angle + PI / 2.0
			root.add_child(finger)
	return root


func _joint(parent: Node3D, at: Vector3) -> Node3D:
	var joint := Node3D.new()
	joint.position = at
	parent.add_child(joint)
	return joint


func _part(id: StringName, parent: Node3D) -> MeshInstance3D:
	if not _meshes.has(id):
		_meshes[id] = _make(id)
	var part := MeshInstance3D.new()
	part.mesh = _meshes[id]
	part.layers = HouseBuilder.MOVING_LAYER
	parent.add_child(part)
	return part


static func _make(id: StringName) -> Mesh:
	match id:
		&"torso":
			return _tube(PackedVector3Array([Vector3(0, -0.13, 0), Vector3(0, -0.06, 0), Vector3(0, 0.04, 0), Vector3(0, 0.2, 0.03), Vector3(0, 0.36, 0.02),
				Vector3(0, 0.52, 0.0), Vector3(0, 0.68, 0.03), Vector3(0, 0.77, 0.08), Vector3(0, 0.83, 0.13), Vector3(0, 0.92, 0.19), Vector3(0, 1.02, 0.24)]),
				PackedVector2Array([Vector2(0.02, 0.02), Vector2(0.115, 0.08), Vector2(0.132, 0.082), Vector2(0.078, 0.052), Vector2(0.115, 0.085),
				Vector2(0.14, 0.1), Vector2(0.15, 0.088), Vector2(0.155, 0.055), Vector2(0.062, 0.044), Vector2(0.036, 0.038), Vector2(0.042, 0.046)]), true)
		&"thigh":
			return _limb(THIGH, [0.055, 0.05, 0.037, 0.027, 0.035])
		&"shin":
			return _limb(SHIN, [0.036, 0.034, 0.024, 0.017, 0.021])
		&"upper_arm":
			return _limb(UPPER_ARM, [0.042, 0.032, 0.023, 0.019, 0.026])
		&"forearm":
			return _limb(FOREARM, [0.027, 0.026, 0.02, 0.0145, 0.018])
		&"hand":
			return _hand_mesh()
		_:
			return _head_mesh()


## A straight limb with a knobbly joint at each end, hanging from its top.
static func _limb(length: float, widths: Array) -> Mesh:
	var top: float = widths[0]
	var points := PackedVector3Array([Vector3(0, top * 1.5, 0), Vector3(0, top * 1.3, 0), Vector3(0, top * 0.8, 0)])
	var radii := PackedVector2Array([Vector2(0.001, 0.001), Vector2(top, top) * 0.55, Vector2(top, top) * 0.9])
	for i in widths.size():
		points.append(Vector3(0, -length * i / (widths.size() - 1.0), 0.012 * sin(PI * i / (widths.size() - 1.0))))
		radii.append(Vector2(widths[i], widths[i]))
	var end: float = widths[-1]
	points.append_array([Vector3(0, -length - end * 0.8, 0), Vector3(0, -length - end * 1.3, 0)])
	radii.append_array([Vector2(end, end) * 0.75, Vector2(0.001, 0.001)])
	return _tube(points, radii)


static func _hand_mesh() -> Mesh:
	var surface := SurfaceTool.new()
	surface.append_from(_tube(PackedVector3Array([Vector3(0, 0.02, 0), Vector3(0, -0.02, 0), Vector3(0, -0.07, 0), Vector3(0, -0.12, 0.005), Vector3(0, -0.135, 0.005)]),
		PackedVector2Array([Vector2(0.012, 0.012), Vector2(0.026, 0.018), Vector2(0.042, 0.016), Vector2(0.044, 0.015), Vector2(0.02, 0.01)])), 0, Transform3D.IDENTITY)
	for i in 4:
		var x := -0.034 + i * 0.0227
		# Longer, more skeletal fingers: knuckle, two phalanges, a clawed tip.
		var length: float = [0.3, 0.37, 0.35, 0.27][i]
		var spread := x * 1.6
		surface.append_from(_tube(PackedVector3Array([
			Vector3(x, -0.1, 0),
			Vector3(x + spread * 0.22, -0.1 - length * 0.3, 0.02),
			Vector3(x + spread * 0.5, -0.1 - length * 0.58, 0.018),
			Vector3(x + spread * 0.78, -0.1 - length * 0.84, -0.004),
			Vector3(x + spread, -0.1 - length, -0.028),
			Vector3(x + spread * 1.06, -0.112 - length, -0.05)]),
			PackedVector2Array([Vector2(0.012, 0.012), Vector2(0.0105, 0.0105), Vector2(0.008, 0.008), Vector2(0.006, 0.006), Vector2(0.0025, 0.0025), Vector2(0.0008, 0.0008)])), 0, Transform3D.IDENTITY)
	surface.append_from(_tube(PackedVector3Array([Vector3(0.035, -0.03, 0), Vector3(0.066, -0.08, 0.02), Vector3(0.08, -0.13, 0.025), Vector3(0.082, -0.17, 0.01)]),
		PackedVector2Array([Vector2(0.013, 0.013), Vector2(0.012, 0.012), Vector2(0.009, 0.009), Vector2(0.002, 0.002)])), 0, Transform3D.IDENTITY)
	surface.set_material(skin())
	return surface.commit()


## Sweeps an oval along a curve. Radii are (across, front to back).
static func _tube(points: PackedVector3Array, radii: PackedVector2Array, ribs := false) -> ArrayMesh:
	const AROUND := 22
	var between := 18 if ribs else 7
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_color(Color(0, 0, 0))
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
		var across := (Vector3.RIGHT - along * along.x).normalized()
		var front := across.cross(along)
		if front.z < 0.0:
			front = -front
		for step in AROUND:
			var angle := TAU * step / AROUND
			var swell := 1.0
			if ribs and centre.y > 0.24 and centre.y < 0.72:
				# Ribs slope down towards the front. The spine stands out behind.
				var level := centre.y + maxf(0.0, sin(angle)) * 0.05
				swell += 0.075 * sin(level * 92.0) * smoothstep(0.24, 0.34, centre.y) * smoothstep(0.72, 0.62, centre.y) * absf(cos(angle))
			if ribs and sin(angle) < -0.93:
				# A dorsal ridge of knobbly vertebrae standing out of the back.
				var vert := centre.y * 34.0
				var knob := pow(maxf(0.0, sin(vert)), 6.0)
				swell += 0.14 + 0.2 * knob + 0.1 * sin(centre.y * 95.0)
			surface.add_vertex(centre + across * cos(angle) * radius.x * swell + front * sin(angle) * radius.y * swell)
	for ring in rings - 1:
		for step in AROUND:
			var a := ring * AROUND + step
			var b := ring * AROUND + (step + 1) % AROUND
			for index: int in [a, b, a + AROUND, b, b + AROUND, a + AROUND]:
				surface.add_index(index)
	surface.generate_normals()
	surface.set_material(skin())
	return _facing_out(surface.commit())


## Normals must point away from the middle, whichever way the curve ran.
static func _facing_out(mesh: ArrayMesh) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var middle := points.size() / 2 / 22 * 22
	var centre := Vector3.ZERO
	for i in 22:
		centre += points[middle + i] / 22.0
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


## Where a point of a sphere ends up on the face, with the mouth open 0 to 1.
static func _face(d: Vector3, open: float) -> Vector3:
	var front := smoothstep(0.0, 0.35, d.z)
	var rho := Vector2(d.x / MOUTH.y, (d.y - MOUTH.x) / MOUTH.z).length()
	var height := d.y
	# Closed lips are the same skin, squeezed into a slit.
	var squeeze := (1.0 - smoothstep(0.9, 1.6, rho)) * front
	height = MOUTH.x + (height - MOUTH.x) * lerpf(1.0, lerpf(0.2, 1.12, open), squeeze)
	var jaw := smoothstep(MOUTH.x + 0.12, MOUTH.x - 0.4, d.y)
	var narrow := 1.0 - 0.28 * smoothstep(0.1, -1.0, d.y) * (1.0 - open * 0.6) + 0.06 * smoothstep(0.2, 0.8, d.y)
	var p := Vector3(d.x * 0.098 * narrow, height * 0.162, d.z * (0.122 if d.z > 0.0 else 0.14))
	p.y -= jaw * open * 0.27 * (0.4 + 0.6 * front)
	p.z -= jaw * open * 0.02
	var cavity := (1.0 - smoothstep(0.72, 1.0, rho)) * front
	p.z -= cavity * lerpf(0.03, 0.21, open)
	p.z += 0.007 * exp(-pow((rho - 1.08) * 7.0, 2.0)) * front
	for side: float in [-1.0, 1.0]:
		var gap := Vector2(d.x - side * 0.36, (d.y - 0.22) * 0.9).length()
		p.z -= 0.042 * (1.0 - smoothstep(0.08, 0.27, gap)) * front
		p.z += 0.009 * exp(-pow((gap - 0.31) * 9.0, 2.0)) * front
		var nostril := Vector2((d.x - side * 0.055) * 2.2, d.y + 0.03).length()
		p.z -= 0.01 * (1.0 - smoothstep(0.02, 0.09, nostril)) * front
		# Hollow cheeks.
		p.x -= side * 0.016 * exp(-Vector2(d.x - side * 0.85, d.y + 0.2).length_squared() * 12.0)
	return p


static func _head_mesh() -> Mesh:
	const ACROSS := 88
	const DOWN := 66
	var shapes := []
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for open: float in [0.0, 1.0]:
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		for j in DOWN + 1:
			for i in ACROSS + 1:
				var tilt := PI * clampf(float(j) / DOWN, 0.001, 0.999)
				var turn := TAU * i / ACROSS + PI
				var d := Vector3(sin(tilt) * sin(turn), cos(tilt), sin(tilt) * cos(turn))
				points.append(_face(d, open))
				var side := Vector3.UP.cross(d).normalized()
				var up := d.cross(side)
				var e := 0.012
				var slope_a := _face((d + side * e).normalized(), open) - _face((d - side * e).normalized(), open)
				var slope_b := _face((d + up * e).normalized(), open) - _face((d - up * e).normalized(), open)
				normals.append(slope_a.cross(slope_b).normalized())
				if open == 0.0:
					var front := smoothstep(0.0, 0.35, d.z)
					var rho := Vector2(d.x / MOUTH.y, (d.y - MOUTH.x) / MOUTH.z).length()
					var eye := minf(Vector2(d.x - 0.36, (d.y - 0.22) * 0.9).length(), Vector2(d.x + 0.36, (d.y - 0.22) * 0.9).length())
					colors.append(Color((1.0 - smoothstep(0.6, 1.02, rho)) * front, (1.0 - smoothstep(0.1, 0.3, eye)) * front, 0))
					if j < DOWN and i < ACROSS:
						var a := j * (ACROSS + 1) + i
						indices.append_array([a, a + 1, a + ACROSS + 1, a + 1, a + ACROSS + 2, a + ACROSS + 1])
		shapes.append([points, normals])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = shapes[0][0]
	arrays[Mesh.ARRAY_NORMAL] = shapes[0][1]
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var opened := []
	opened.resize(Mesh.ARRAY_MAX)
	opened[Mesh.ARRAY_VERTEX] = shapes[1][0]
	opened[Mesh.ARRAY_NORMAL] = shapes[1][1]
	var mesh := ArrayMesh.new()
	mesh.add_blend_shape(&"open")
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [opened])
	mesh.surface_set_material(0, skin())
	return mesh


func _build_teeth() -> void:
	if _bone == null:
		_bone = StandardMaterial3D.new()
		_bone.albedo_color = Color(0.80, 0.74, 0.58)
		_bone.roughness = 0.25
	var tooth := CylinderMesh.new()
	tooth.top_radius = 0.0006
	tooth.bottom_radius = 0.0075
	tooth.height = 1.0
	tooth.radial_segments = 7
	tooth.rings = 1
	tooth.material = _bone
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = tooth
	many.instance_count = 56
	_teeth.multimesh = many
	_teeth.layers = HouseBuilder.MOVING_LAYER
	_head.add_child(_teeth)
	_set_mouth(0.0)


func _set_mouth(open: float) -> void:
	_shown_open = open
	_head.set_blend_shape_value(0, open)
	for i in 56:
		var inner := i >= 36
		var row := i % 2
		var count := 10 if inner else 18
		var place := ((i - 36) if inner else i) / 2
		var angle := lerpf(0.1, PI - 0.1, (place + 0.5) / count) * (1.0 if row == 0 else -1.0)
		var ring := 0.74 if inner else 0.93
		var flat := Vector2(cos(angle) * ring * MOUTH.y, MOUTH.x + sin(angle) * ring * MOUTH.z)
		var d := Vector3(flat.x, flat.y, sqrt(maxf(0.0, 1.0 - flat.length_squared())))
		var root := _face(d, open)
		var ragged := 0.7 + 0.6 * absf(sin(i * 12.9898) * 43.7 - floorf(sin(i * 12.9898) * 43.7))
		var length := (0.038 if inner else 0.056) * ragged * lerpf(0.45, 1.25, open)
		var inward := Vector3(-cos(angle) * 0.35, -sin(angle), 0.28 if not inner else 0.1).normalized()
		var across := inward.cross(Vector3.BACK).normalized()
		var basis := Basis(across, inward * length, across.cross(inward))
		_teeth.multimesh.set_instance_transform(i, Transform3D(basis, root + inward * length * 0.42))
