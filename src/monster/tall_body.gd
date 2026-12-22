class_name TallBody
extends Node3D
## The Tall One's body, moved entirely by code. Two models share one skeleton
## layout: the grinner (model/monster.glb: three metres of grey skin over bone,
## hollow eyes and a grin that never closes) on ball-pit nights, and the Hollow
## (model/hollow.glb: eyeless and stooping, a long gape, arms to its shins) on
## waterpark nights (CR13), and the Screamer (model/screamer.glb: a pale smeared
## face, black sockets and a mouth stuck open in a scream, lank black hair) on
## every third night, whichever map it is (CR16).
## Feet, and hands when they carry weight, are planted in the world: they stay
## where they land and lift to step, so it never slides. Spine, head, arms and
## the idle acts are layered on top. Faces +Z. Its owner sets `stance`, `mouth`
## and `focus_point`, and may start an act.

## Something worth a sound: &"step", &"crack", &"sniff" or &"scrape".
signal beat(kind: StringName)

## Each body and what the code needs to know about it that its skeleton does not say.
## ball: the ball of the left foot at rest. head: the middle of the head at rest.
## tint: multiplies the baked skin. name: what the morning calls it.
const MODELS := {
	&"grinner": {"path": "res://src/monster/model/monster.glb", "ball": Vector3(0.232, 0.095, 0.0),
		"head": Vector3(0, 2.72, 0.1), "tint": Color(0.6, 0.59, 0.575), "name": "The Tall One"},
	&"hollow": {"path": "res://src/monster/model/hollow.glb", "ball": Vector3(0.18, 0.052, 0.105),
		"head": Vector3(0, 2.42, 0.17), "tint": Color(0.82, 0.81, 0.79), "name": "The Hollow"},
	&"screamer": {"path": "res://src/monster/model/screamer.glb", "ball": Vector3(0.16, 0.05, 0.095),
		"head": Vector3(0, 2.47, 0.08), "tint": Color(0.86, 0.86, 0.86), "name": "The Screamer"},
}
## The Screamer takes every night divisible by this: night 3 in the ball pit, night 6 in the waterpark.
const SCREAMER_EVERY := 3
## The stance table below was made for the grinner: its hip height and arm length.
const HIP_BASE := 1.62
const ARM_BASE := 1.042
## Every stance, in the order they travel to a co-op guest.
const STANCE_IDS: Array[StringName] = [&"stand", &"listen", &"stalk", &"run", &"scare", &"crawl", &"climb", &"drop", &"duck", &"check", &"slide"]
## Idle acts and how long each lasts. The order travels to a co-op guest too.
const ACT_IDS: Array[StringName] = [&"", &"sniff", &"peek", &"twitch", &"stretch", &"scratch"]
const ACT_TIME := {&"sniff": 3.8, &"peek": 3.4, &"twitch": 1.6, &"stretch": 3.6, &"scratch": 3.6}

## How each stance holds and moves the body.
## hip: hip height. lean: how far the chest tips forward. back: hips behind the middle.
## cycle: metres per full stride. duty: share of the stride a foot is down. lift: step height.
## quad: 1 when the hands carry weight. arm: wrist from shoulder (out, up, forward).
## dir / palm: where the fingers point and the palm faces (out, up, forward).
const HOLD := {
	&"stand": {"hip": 1.5, "lean": 0.34, "back": 0.08, "cycle": 1.75, "duty": 0.63, "lift": 0.2, "quad": 0.0,
		"arm": Vector3(0.1, -0.97, 0.08), "dir": Vector3(0.0, -1.0, 0.2), "palm": Vector3(-1.0, 0.0, 0.3)},
	&"listen": {"hip": 1.54, "lean": 0.22, "back": 0.05, "cycle": 1.6, "duty": 0.65, "lift": 0.16, "quad": 0.0,
		"arm": Vector3(0.16, -0.95, 0.02), "dir": Vector3(0.1, -1.0, 0.2), "palm": Vector3(-1.0, 0.0, 0.3)},
	&"stalk": {"hip": 1.27, "lean": 0.78, "back": 0.22, "cycle": 1.5, "duty": 0.7, "lift": 0.3, "quad": 0.0,
		"arm": Vector3(0.05, -0.66, 0.46), "dir": Vector3(0.0, -0.5, 0.9), "palm": Vector3(-0.2, -0.9, -0.5)},
	&"run": {"hip": 1.36, "lean": 0.62, "back": 0.1, "cycle": 3.3, "duty": 0.36, "lift": 0.36, "quad": 0.0,
		"arm": Vector3(-0.02, -0.38, 0.78), "dir": Vector3(0.0, 0.1, 1.0), "palm": Vector3(-0.3, -1.0, 0.1)},
	&"gallop": {"hip": 1.1, "lean": 1.78, "back": 0.4, "cycle": 2.8, "duty": 0.31, "lift": 0.28, "quad": 1.0,
		"arm": Vector3(0.0, -0.9, 0.2), "dir": Vector3(0.1, -0.15, 1.0), "palm": Vector3(0.0, -1.0, -0.15)},
	&"crawl": {"hip": 1.02, "lean": 1.7, "back": 0.4, "cycle": 1.3, "duty": 0.62, "lift": 0.12, "quad": 1.0,
		"arm": Vector3(0.0, -0.9, 0.2), "dir": Vector3(0.1, -0.15, 1.0), "palm": Vector3(0.0, -1.0, -0.15)},
	&"climb": {"hip": 1.42, "lean": 0.14, "back": 0.02, "cycle": 1.3, "duty": 0.62, "lift": 0.16, "quad": 1.0,
		"arm": Vector3(0.0, 0.5, 0.4), "dir": Vector3(0.0, 1.0, 0.25), "palm": Vector3(0.0, -0.2, 1.0)},
	&"drop": {"hip": 1.3, "lean": 0.45, "back": 0.1, "cycle": 1.5, "duty": 0.6, "lift": 0.1, "quad": 0.0,
		"arm": Vector3(0.5, 0.25, 0.5), "dir": Vector3(0.4, 0.6, 0.7), "palm": Vector3(0.0, -0.4, 1.0)},
	&"duck": {"hip": 0.92, "lean": 1.05, "back": 0.25, "cycle": 1.4, "duty": 0.66, "lift": 0.14, "quad": 0.0,
		"arm": Vector3(0.2, -0.72, 0.35), "dir": Vector3(0.1, -0.5, 0.9), "palm": Vector3(0.0, -1.0, -0.3)},
	&"check": {"hip": 1.12, "lean": 1.0, "back": 0.3, "cycle": 1.3, "duty": 0.68, "lift": 0.14, "quad": 0.0,
		"arm": Vector3(0.02, -0.5, 0.62), "dir": Vector3(0.0, -0.45, 0.9), "palm": Vector3(0.0, -0.95, -0.3)},
	## Down a waterpark slide head first (CR14 M4): flat out, claws reaching ahead.
	&"slide": {"hip": 0.8, "lean": 1.6, "back": 0.3, "cycle": 1.3, "duty": 0.62, "lift": 0.05, "quad": 0.0,
		"arm": Vector3(0.1, -0.1, 0.95), "dir": Vector3(0.05, 0.0, 1.0), "palm": Vector3(0.0, -1.0, 0.0)},
	&"scare": {"hip": 1.5, "lean": 0.45, "back": 0.1, "cycle": 1.5, "duty": 0.65, "lift": 0.14, "quad": 0.0,
		"arm": Vector3(0.0, 0.02, 0.8), "dir": Vector3(-0.15, 0.25, 1.0), "palm": Vector3(-1.0, 0.0, 0.1)},
}
## When each limb lands in the stride: feet, then hands.
const WALK_BEAT: Array[float] = [0.0, 0.5, 0.5, 0.0]
const GALLOP_BEAT: Array[float] = [0.0, 0.13, 0.5, 0.63]
## It goes down on all fours this close to whoever it chases.
const DOWN_AT := 6.5
const UPRIGHT_FOR := 0.9
const TELEPORT := 1.5

## One of STANCE_IDS.
var stance := &"stand"
## 0 to 1: how far the jaw opens (0.1 trembles, 0.4 chasing, 1 roaring).
var mouth := 0.0
## Where it turns its head, or INF.
var focus_point := Vector3.INF
## Metres walked this frame; only needed when nobody moves the node itself.
var moved := 0.0
## World points its hands close on, left then right (the catch). Empty: none.
var grab := PackedVector3Array()
## The act it is doing now, and which side it favours (-1 or 1).
var act := &""
var act_side := 1.0
## Plain graphics (Store's Detailed off) use lighter versions of the model.
var detailed := true
## Which of MODELS it wears. Change it with use_model().
var kind := &"grinner"


## A foot or hand that can carry weight.
class Limb:
	var side := 1.0
	var hand := false
	var at := Vector3.ZERO
	var from := Vector3.ZERO
	## 0 to 1 while it is in the air, -1 while planted.
	var swing := -1.0
	var facing := 0.0
	var heel := 0.0
	var last_phase := 0.0


var _model: Node3D
var _skeleton: Skeleton3D
var _bone: Dictionary[StringName, int] = {}
var _rest: Array[Transform3D] = []
var _now: Array[Transform3D] = []
var _parent := PackedInt32Array()
var _fingers: Array[Dictionary] = []
var _limbs: Array[Limb] = []
var _leg := Vector3.ZERO
var _arm := Vector2.ZERO
var _hock := Vector3.ZERO
var _ball := Vector3.ZERO
var _thigh := Vector3.ZERO
var _toes := 0
## Stance heights and arm reach, scaled from the grinner's to this body's.
var _hip_scale := 1.0
var _arm_scale := 1.0

var _hold: Dictionary = {}
var _time := 0.0
var _phase := 0.0
var _speed := 0.0
var _walking := 0.0
var _heading := Vector3.ZERO
var _last_at := Vector3.INF
var _sink := 0.0
var _breath := 0.0
var _open := 0.05
var _run_for := 0.0
var _down := false
var _hand_at: Array[Vector3] = [Vector3(-0.35, 1.3, 0.1), Vector3(0.35, 1.3, 0.1)]
var _hand_dir: Array[Vector3] = [Vector3.DOWN, Vector3.DOWN]
var _hand_palm: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT]
var _curl: Array[float] = [0.4, 0.4]
var _look := Vector3.ZERO
var _act_time := 0.0
var _act_beat := 0
var _ease_in := 0.0
## What each hand can touch: {point, normal} in the world, or empty.
var _wall: Array[Dictionary] = [{}, {}]
var _touch: Array[float] = [0.0, 0.0]
var _wall_side := 0
var _scraped := 0.0
var _snap_at := 2.0
var _snap := Vector3.ZERO
var _snap_until := 0.0


func _init(id: StringName = &"grinner") -> void:
	detailed = Store.settings.detailed
	_hold = (HOLD[&"stand"] as Dictionary).duplicate()
	kind = id if MODELS.has(id) else &"grinner"
	_build()


## The monster for a map: the Hollow haunts the waterpark, the grinner the ball-pit (CR13 H3).
static func model_for_map(map_kind: StringName) -> StringName:
	return &"hollow" if map_kind == HouseLayout.WATERPARK else &"grinner"


## The monster for a night (CR16): the Screamer every third night, else the map's own.
## Host and guest both build the layout from the night number, so they agree.
static func model_for_night(night: int) -> StringName:
	if night % SCREAMER_EVERY == 0:
		return &"screamer"
	return model_for_map(HouseLayout.map_kind(night))


## Swaps the body for another of MODELS. Stance, act and mouth carry over.
func use_model(id: StringName) -> void:
	if id == kind or not MODELS.has(id):
		return
	kind = id
	_model.free()
	_bone.clear()
	_rest.clear()
	_parent.clear()
	_fingers.clear()
	_limbs.clear()
	_build()
	if is_inside_tree():
		_plant_all()


## What the morning calls it.
func display_name() -> String:
	return MODELS[kind].name


func _ready() -> void:
	detailed = Store.settings.detailed
	_set_detail()
	_plant_all()


func _build() -> void:
	var info: Dictionary = MODELS[kind]
	_model = (load(info.path) as PackedScene).instantiate()
	add_child(_model)
	_skeleton = _model.find_children("*", "Skeleton3D", true, false)[0]
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mesh.layers = HouseBuilder.MOVING_LAYER
		mesh.extra_cull_margin = 1.5
		_dress(mesh)
	_set_detail()
	for i in _skeleton.get_bone_count():
		# Importers may write "thigh.L" as "thigh_L".
		_bone[StringName(_skeleton.get_bone_name(i).replace(".", "_"))] = i
		_parent.append(_skeleton.get_bone_parent(i))
		_rest.append(_skeleton.get_bone_global_rest(i))
	_now = _rest.duplicate()
	_ball = info.ball
	_thigh = _at(&"thigh_L") - _at(&"hips")
	_hip_scale = _at(&"hips").y / HIP_BASE
	var hip := _at(&"thigh_L")
	var knee := _at(&"shin_L")
	var hock := _at(&"foot_L")
	_hock = hock - _ball_rest(1.0)
	_leg = Vector3(hip.distance_to(knee), knee.distance_to(hock), _hock.length())
	_arm = Vector2(_at(&"upper_arm_L").distance_to(_at(&"forearm_L")), _at(&"forearm_L").distance_to(_at(&"hand_L")))
	_arm_scale = (_arm.x + _arm.y) / ARM_BASE
	_toes = 0
	while _bone.has(StringName("toe%d_L" % (_toes + 1))):
		_toes += 1
	for i in 4:
		var limb := Limb.new()
		limb.side = -1.0 if i % 2 == 0 else 1.0
		limb.hand = i >= 2
		_limbs.append(limb)
	for side: float in [-1.0, 1.0]:
		var axis := _finger_dir(side).cross(Vector3.BACK).normalized()
		for finger: String in ["finger1", "finger2", "finger3", "finger4", "thumb"]:
			if not _bone.has(StringName("%s_1%s" % [finger, _suffix(side)])):
				continue
			for joint in 3:
				var bone: int = _bone[StringName("%s_%d%s" % [finger, joint + 1, _suffix(side)])]
				_fingers.append({"bone": bone, "side": 0 if side < 0.0 else 1, "joint": joint, "thumb": finger == "thumb",
					"rest": _skeleton.get_bone_rest(bone).basis.get_rotation_quaternion(),
					"axis": (_rest[bone].basis.orthonormalized().inverse() * axis).normalized()})


## Godot takes the paint on teeth and claws only when told to, and the skin was
## made for a darker studio than the pit.
func _dress(mesh: MeshInstance3D) -> void:
	var material := mesh.mesh.surface_get_material(0) as BaseMaterial3D
	if material == null:
		return
	if material.albedo_texture != null:
		material.albedo_color = MODELS[kind].tint
		material.roughness = 0.7
		material.metallic_specular = 0.25
	else:
		material.vertex_color_use_as_albedo = true
		material.albedo_color = Color(0.74, 0.69, 0.58) if String(mesh.name).begins_with("Teeth") else Color.WHITE
		if String(mesh.name).begins_with("Hair"):
			# Thin strands catch the light edge-on: keep the Screamer's hair matte and black.
			material.roughness = 1.0
			material.metallic_specular = 0.05


func _set_detail() -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.lod_bias = 1.0 if detailed else 0.3


static func _suffix(side: float) -> String:
	return "_R" if side < 0.0 else "_L"


func _at(bone: StringName) -> Vector3:
	return _rest[_bone[bone]].origin


## The ball of the foot in the model's own pose: where the toes meet.
func _ball_rest(side: float) -> Vector3:
	return Vector3(side * _ball.x, _ball.y, _ball.z)


func _finger_dir(side: float) -> Vector3:
	return (_at(StringName("finger2_1" + _suffix(side))) - _at(StringName("hand" + _suffix(side)))).normalized()


# --- What its owner can ask ------------------------------------------------

## Starts an idle act. `side` is the hand it uses or the way it leans.
func start_act(id: StringName, side := 1.0) -> void:
	if not ACT_TIME.has(id):
		return
	act = id
	act_side = -1.0 if side < 0.0 else 1.0
	_act_time = 0.0
	_act_beat = 0


## Lets go of the act; the body eases back by itself.
func stop_act() -> void:
	act = &""


## The side with a wall in reach (-1 or 1), or 0.
func wall_side() -> float:
	if not _wall[0].is_empty() and (_wall[1].is_empty() or act_side < 0.0):
		return -1.0
	return 0.0 if _wall[1].is_empty() else 1.0


## True while the hands carry its weight.
func is_down() -> bool:
	return _down or stance == &"crawl"


## Stance and act in one number (0 to 255), for the co-op wire.
func pose_code() -> int:
	return maxi(0, STANCE_IDS.find(stance)) + 16 * maxi(0, ACT_IDS.find(act)) + (128 if act_side < 0.0 else 0)


func apply_pose_code(code: int) -> void:
	stance = STANCE_IDS[mini(code & 15, STANCE_IDS.size() - 1)]
	var wanted := ACT_IDS[mini((code >> 4) & 7, ACT_IDS.size() - 1)]
	if wanted == &"":
		stop_act()
	elif wanted != act:
		start_act(wanted, -1.0 if code & 128 else 1.0)


## The middle of the head, in world space.
func head_position() -> Vector3:
	var head: int = _bone[&"head"]
	return global_transform * (_now[head] * (_rest[head].affine_inverse() * (MODELS[kind].head as Vector3)))


# --- Every frame -----------------------------------------------------------

func _process(delta: float) -> void:
	animate(delta)


## Feels for a wall beside each shoulder, one side per tick.
func _physics_process(_delta: float) -> void:
	_wall_side = 1 - _wall_side
	_wall[_wall_side] = {}
	if not is_visible_in_tree() or stance not in [&"stand", &"listen", &"stalk"]:
		return
	var out := global_basis.x.normalized() * (-1.0 if _wall_side == 0 else 1.0)
	var from := global_transform * Vector3(0, 1.45, 0.12)
	var query := PhysicsRayQueryParameters3D.create(from, from + out * 1.05, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	# Only upright surfaces, and never one it is already inside.
	if not hit.is_empty() and absf((hit.normal as Vector3).y) < 0.3 and from.distance_to(hit.position) > 0.42:
		_wall[_wall_side] = {"point": hit.position, "normal": hit.normal}


## Moves every joint for this frame.
func animate(delta: float) -> void:
	if not is_inside_tree() or delta <= 0.0:
		return
	_time += delta
	_choose_posture(delta)
	_run_act(delta)
	_step(delta)
	_pose_trunk(delta)
	_pose_legs(delta)
	_pose_arms(delta)
	_pose_fingers(delta)


func _choose_posture(delta: float) -> void:
	if stance == &"run":
		_run_for += delta
		if not _down and _run_for > UPRIGHT_FOR and focus_point != Vector3.INF and focus_point.distance_to(global_position) < DOWN_AT:
			_down = true
	else:
		_run_for = 0.0
		_down = false
	var want: Dictionary = HOLD.get(&"gallop" if _down else stance, HOLD[&"stand"])
	var ease := 1.0 - exp(-delta * (9.0 if stance in [&"drop", &"duck", &"scare"] else 5.5))
	for key: String in want:
		_hold[key] = lerp(_hold[key], want[key], ease)


func _run_act(delta: float) -> void:
	var playing := act != &""
	_ease_in = move_toward(_ease_in, 1.0 if playing else 0.0, delta * (2.4 if playing else 4.0))
	if not playing:
		return
	_act_time += delta
	# Beats are the moments a sound belongs to.
	var beats: Array = {&"sniff": [0.7, 1.5, 2.3, 3.0], &"twitch": [0.2, 0.62, 1.0], &"stretch": [1.1, 1.9], &"scratch": [0.7, 1.6, 2.5], &"peek": [1.2]}[act]
	if _act_beat < beats.size() and _act_time >= float(beats[_act_beat]):
		_act_beat += 1
		beat.emit(&"sniff" if act == &"sniff" else (&"scrape" if act == &"scratch" else &"crack"))
	if _act_time >= float(ACT_TIME[act]):
		stop_act()


# --- Steps -----------------------------------------------------------------

## Where a limb rests under the body, in the body's own space.
func _spot(limb: Limb) -> Vector3:
	if stance == &"climb":
		return Vector3(limb.side * 0.27, 2.4, 0.42) if limb.hand else Vector3(limb.side * 0.17, 0.5, 0.3)
	var quad: float = _hold.quad
	if limb.hand:
		return Vector3(limb.side * 0.25, 0.1, 0.3)
	return Vector3(limb.side * lerpf(0.17, 0.27, quad), _ball.y, lerpf(0.02, -0.6, quad))


func _plant_all() -> void:
	for limb in _limbs:
		limb.at = global_transform * _spot(limb)
		limb.swing = -1.0
		limb.facing = global_rotation.y
	_last_at = global_position


func _step(delta: float) -> void:
	var travel := global_position - _last_at if _last_at != Vector3.INF else Vector3.ZERO
	var distance := travel.length()
	if _last_at == Vector3.INF or distance > TELEPORT:
		_plant_all()
		travel = Vector3.ZERO
		distance = 0.0
	_last_at = global_position
	if distance < 0.0001 and moved > 0.0:
		distance = moved
		travel = global_basis.z.normalized() * moved
	moved = 0.0
	if distance > 0.0001:
		_heading = _heading.lerp(travel / distance, 1.0 - exp(-delta * 14.0))
	_speed = lerpf(_speed, distance / delta, 1.0 - exp(-delta * 9.0))
	# Crawling up or down a shaft, the whole body tips along it.
	var steep := -asin(clampf(_heading.y, -0.97, 0.97)) if stance in [&"crawl", &"slide"] else 0.0
	rotation.x = lerpf(rotation.x, steep, 1.0 - exp(-delta * 7.0))
	var scaled := global_basis.y.length()
	_walking = lerpf(_walking, clampf(_speed / (0.7 * scaled), 0.0, 1.0), 1.0 - exp(-delta * 7.0))
	var cycle := float(_hold.cycle) * scaled
	var duty: float = _hold.duty
	_phase = fposmod(_phase + distance / cycle, 1.0)
	var beats := GALLOP_BEAT if _down else WALK_BEAT
	var moving := _speed > 0.12 * scaled
	for i in _limbs.size():
		var limb := _limbs[i]
		var phase := fposmod(_phase - beats[i], 1.0)
		var home := global_transform * _spot(limb)
		if stance in [&"drop", &"scare", &"slide"] or (limb.hand and float(_hold.quad) < 0.5):
			# In the air, or a hand with nothing to carry.
			limb.at = home
			limb.swing = -1.0
			limb.facing = global_rotation.y
			limb.last_phase = phase
			continue
		if limb.swing < 0.0:
			var away := limb.at.distance_to(home) / scaled
			var due := moving and limb.last_phase < duty and phase >= duty
			# A limb pulled to its full length lets go early rather than slide.
			due = due or (moving and phase > duty * 0.5 and _stretched(limb))
			# Standing still it shuffles a foot that is left behind, one at a time.
			var stray := not moving and away > 0.2 and _limbs.all(func(other: Limb) -> bool: return other.swing < 0.0)
			if due or stray or away > 1.0:
				limb.swing = 0.0
				limb.from = limb.at
		if limb.swing >= 0.0:
			var share := distance / ((1.0 - duty) * cycle)
			limb.swing += maxf(share, delta / 0.55 if not moving else 0.0)
			var left := maxf(0.0, 1.0 - limb.swing)
			var land := home
			if moving:
				land += _heading * ((left * (1.0 - duty) + duty * 0.5) * cycle)
			var u := clampf(limb.swing, 0.0, 1.0)
			var lift := Vector3(0, 0, -1) if stance == &"climb" else Vector3.UP
			limb.at = limb.from.lerp(land, u * u * (3.0 - 2.0 * u)) + global_basis * lift * (sin(PI * u) * float(_hold.lift))
			limb.facing = lerp_angle(limb.facing, global_rotation.y, clampf(u * 1.4, 0.0, 1.0))
			limb.heel = lerpf(limb.heel, lerpf(0.7, -0.15, smoothstep(0.2, 0.95, u)), 1.0 - exp(-delta * 18.0))
			if limb.swing >= 1.0:
				limb.at = land
				limb.swing = -1.0
				limb.facing = global_rotation.y
				beat.emit(&"step")
		else:
			# Down: the heel peels off as the body passes over the foot.
			var peel := pow(clampf(phase / duty, 0.0, 1.0), 2.5) * 0.65 * _walking if moving else 0.0
			limb.heel = lerpf(limb.heel, peel, 1.0 - exp(-delta * 14.0))
		limb.last_phase = phase


func _stretched(limb: Limb) -> bool:
	var root := _now[_bone[StringName(("upper_arm" if limb.hand else "thigh") + _suffix(limb.side))]].origin
	var end := global_transform.affine_inverse() * limb.at + (Vector3.ZERO if limb.hand else _hock_offset(limb))
	return root.distance_to(end) > (_arm.x + _arm.y if limb.hand else _leg.x + _leg.y) * 0.99


# --- Pose ------------------------------------------------------------------

## Turns a bone to `turn` (a rotation of the model's own pose) and places it
## after its parent.
func _turn(bone: int, turn: Basis) -> void:
	var parent := _parent[bone]
	var base := _now[parent] if parent >= 0 else Transform3D.IDENTITY
	var rest := _rest[parent] if parent >= 0 else Transform3D.IDENTITY
	_now[bone] = Transform3D(turn * _rest[bone].basis, base * (rest.affine_inverse() * _rest[bone].origin))
	_skeleton.set_bone_pose_rotation(bone, (base.basis.inverse() * _now[bone].basis).get_rotation_quaternion())


static func _euler(x: float, y: float, z: float) -> Basis:
	return Basis(Vector3.UP, y) * Basis(Vector3.RIGHT, x) * Basis(Vector3.BACK, z)


func _pose_trunk(delta: float) -> void:
	var quad: float = _hold.quad
	var lean: float = _hold.lean
	var hip: float = _hold.hip * _hip_scale
	var back: float = _hold.back
	var e := smoothstep(0.0, 1.0, _ease_in)
	var t := _act_time
	var roll := 0.0
	var shift := 0.0
	var gaze := Vector3.ZERO
	var gaze_mix := 0.0
	var shrug := 0.0
	match act:
		&"sniff":
			hip -= 0.42 * e
			lean = lerpf(lean, 1.22, e)
			back += 0.16 * e
			gaze = Vector3(0.75 + 0.07 * sin(t * 21.0) * maxf(0.0, sin(t * 4.0)), 0.6 * sin(t * 1.7) * act_side, 0.15 * sin(t * 1.1))
			gaze_mix = e
		&"peek":
			hip -= 0.16 * e
			roll = 0.42 * act_side * e
			shift = 0.2 * act_side * e
			gaze = Vector3(0.05, act_side * (0.35 + 0.55 * sin(t * 1.9)), -0.95 * act_side * smoothstep(0.5, 1.3, t))
			gaze_mix = e
		&"twitch":
			var jerk := 1.0 if t < 0.5 else (-1.0 if t < 0.95 else 0.35)
			gaze = Vector3(-0.1, 0.25 * jerk * act_side, 0.95 * jerk * act_side)
			gaze_mix = e
			shrug = 0.22 * absf(jerk) * e * (0.6 + 0.4 * sin(t * 37.0))
		&"stretch":
			var rise := smoothstep(0.1, 1.3, t) * (1.0 - smoothstep(2.6, 3.5, t))
			hip += 0.1 * rise
			lean = lerpf(lean, -0.16, rise)
			gaze = Vector3(-0.55 * rise, 0.12 * sin(t * 2.0), 0.2 * sin(t * 1.3))
			gaze_mix = rise
		&"scratch":
			lean += 0.1 * e
			gaze = Vector3(-0.05, 0.95 * act_side, 0.35 * act_side)
			gaze_mix = e * (0.0 if _wall_for_act().is_empty() else 1.0)

	# Breathing: slow and deep at rest, a fast rasp when it runs.
	_breath += delta * lerpf(1.3, 5.0, _walking * float(stance == &"run"))
	var lungs := sin(_breath)
	var turn := TAU * _phase
	var bob := 0.0
	var yaw := 0.0
	var sway := 0.0
	if _down:
		# The gallop: the back coils and stretches, the hips kick.
		lean += 0.15 * sin(turn + 0.6) * _walking
		bob = 0.07 * sin(turn + 2.2) * _walking
		roll += 0.05 * sin(turn) * _walking
	else:
		bob = -0.03 * cos(2.0 * turn) * _walking * (2.0 if stance == &"run" else 1.0)
		yaw = 0.15 * cos(turn) * _walking
		sway = -0.05 * cos(turn - PI * float(_hold.duty)) * _walking
	# Never quite still.
	sway += 0.02 * sin(_time * 0.6) * (1.0 - _walking)
	roll += 0.02 * sin(_time * 0.47)

	var hips := Vector3(shift + sway, hip + bob, -back - 0.1 * sin(clampf(lean, 0.0, 1.5)) * (1.0 - quad))
	hips.y -= _overreach(hips, delta)
	var hips_turn := _euler(lean * lerpf(0.35, 0.66, quad if stance != &"climb" else 0.0), yaw, roll * 0.35 + sway * 0.8)
	var spine_turn := _euler(lean * 0.78, -yaw * 0.2, roll * 0.7)
	var chest_turn := _euler(lean + lungs * 0.014, -yaw * 1.1, roll)
	_skeleton.set_bone_pose_position(_bone[&"hips"], _rest[_bone[&"root"]].affine_inverse() * hips)
	_now[_bone[&"root"]] = _rest[_bone[&"root"]]
	var pelvis: int = _bone[&"hips"]
	_now[pelvis] = Transform3D(hips_turn * _rest[pelvis].basis, hips)
	_skeleton.set_bone_pose_rotation(pelvis, (_rest[_bone[&"root"]].basis.inverse() * _now[pelvis].basis).get_rotation_quaternion())
	_turn(_bone[&"spine"], spine_turn)
	_turn(_bone[&"chest"], chest_turn)
	for side: float in [-1.0, 1.0]:
		var lifted := 0.03 * lungs + shrug + (0.25 * smoothstep(0.3, 1.2, t) * e if act == &"stretch" else 0.0)
		_turn(_bone[StringName("shoulder" + _suffix(side))], chest_turn * Basis(Vector3.BACK, side * lifted))
	_pose_head(delta, chest_turn, gaze, gaze_mix)


## The head looks where it wants, whatever the back is doing under it.
func _pose_head(delta: float, chest_turn: Basis, gaze: Vector3, gaze_mix: float) -> void:
	if _time > _snap_at:
		var nervous := stance == &"listen"
		_snap_at = _time + (randf_range(0.6, 1.7) if nervous else randf_range(2.0, 5.5))
		_snap = Vector3(randf_range(-0.1, 0.1), randf_range(-0.3, 0.3), randf_range(-0.35, 0.35))
		_snap_until = _time + 0.1 + randf() * 0.5
	# Nothing to look at: it searches the room.
	var want := Vector3(0.08 + 0.1 * sin(_time * 0.53), 0.55 * sin(_time * 0.41) + 0.2 * sin(_time * 1.07), 0.12 * sin(_time * 0.33))
	if stance == &"listen":
		want = Vector3(-0.06, 0.5 * sin(_time * 0.8), 0.5 * signf(sin(_time * 0.8 + 0.4)))
	if focus_point != Vector3.INF:
		var to := global_transform.affine_inverse() * focus_point - _now[_bone[&"neck"]].origin - Vector3(0, 0.25, 0)
		want = Vector3(clampf(-atan2(to.y, maxf(Vector2(to.x, to.z).length(), 0.15)), -0.75, 0.9),
			clampf(atan2(to.x, to.z), -1.25, 1.25), 0.22 * sin(_time * 0.7) if stance == &"stalk" else 0.05 * sin(_time * 1.3))
	want = want.lerp(gaze, gaze_mix)
	# Snaps are quick, everything else is slow and deliberate.
	_look = _look.lerp(want, 1.0 - exp(-delta * (22.0 if act == &"twitch" else 6.0)))
	var look := _look + (_snap if _time < _snap_until and act == &"" and stance != &"scare" else Vector3.ZERO)
	if stance == &"scare":
		look += Vector3(0.03 * sin(_time * 41.0), 0.04 * sin(_time * 33.0), 0.07 * sin(_time * 27.0)) * mouth
	var head_turn := _euler(look.x, look.y, look.z)
	var neck_turn := Basis(chest_turn.get_rotation_quaternion().slerp(head_turn.get_rotation_quaternion(), 0.5))
	_turn(_bone[&"neck"], neck_turn)
	_turn(_bone[&"head"], head_turn)
	# The jaw never closes on the grin; it trembles, and drops when it means it.
	var gape := maxf(mouth, 0.75 * smoothstep(0.7, 1.5, _act_time) * (1.0 - smoothstep(2.3, 3.2, _act_time)) if act == &"stretch" else 0.0)
	_open = lerpf(_open, gape + (0.02 * sin(_time * 19.0) if gape < 0.2 else 0.04 * sin(_time * 23.0)), 1.0 - exp(-delta * 12.0))
	_turn(_bone[&"jaw"], head_turn * Basis(Vector3.RIGHT, maxf(0.0, _open) * 0.6))


## How far the hips must sink so both planted feet stay in reach.
func _overreach(hips: Vector3, delta: float) -> float:
	var need := 0.0
	if stance not in [&"drop", &"scare"]:
		var into := global_transform.affine_inverse()
		for i in 2:
			var limb := _limbs[i]
			if limb.swing >= 0.0:
				continue
			var joint := hips + Vector3(limb.side * _thigh.x, _thigh.y, _thigh.z)
			var hock := into * limb.at + _hock_offset(limb)
			var flat := Vector2(hock.x - joint.x, hock.z - joint.z).length()
			var reach := (_leg.x + _leg.y) * 0.985
			need = maxf(need, joint.y - hock.y - sqrt(maxf(reach * reach - flat * flat, 0.04)))
		# The hands too, when they carry weight: from where the shoulders were.
		if float(_hold.quad) > 0.5 and stance != &"climb":
			for i in [2, 3]:
				var limb := _limbs[i]
				if limb.swing >= 0.0:
					continue
				var joint := _now[_bone[StringName("upper_arm" + _suffix(limb.side))]].origin
				var palm := into * limb.at
				var flat := Vector2(palm.x - joint.x, palm.z - joint.z).length()
				var reach := (_arm.x + _arm.y) * 0.985
				need = maxf(need, _sink + joint.y - palm.y - sqrt(maxf(reach * reach - flat * flat, 0.04)))
	_sink = lerpf(_sink, clampf(need, 0.0, 0.5), 1.0 - exp(-delta * 30.0))
	return _sink


func _hock_offset(limb: Limb) -> Vector3:
	var offset := Vector3(0, _hock.y, _hock.z)
	return Basis(Vector3.UP, _foot_yaw(limb)) * (Basis(Vector3.RIGHT, limb.heel) * offset)


func _foot_yaw(limb: Limb) -> float:
	return clampf(angle_difference(global_rotation.y, limb.facing), -0.7, 0.7) + limb.side * 0.08


func _pose_legs(_delta: float) -> void:
	var quad: float = _hold.quad
	var into := global_transform.affine_inverse()
	for i in 2:
		var limb := _limbs[i]
		var tail := _suffix(limb.side)
		var thigh: int = _bone[StringName("thigh" + tail)]
		var ball := into * limb.at
		if stance == &"drop":
			# Legs tucked, then reaching for the floor.
			ball = _now[_bone[&"hips"]].origin + Vector3(limb.side * 0.2, -0.95, 0.28 - 0.3 * i)
			limb.heel = 0.5
		var yaw := _foot_yaw(limb)
		var hock := ball + _hock_offset(limb)
		var joint := _now[_bone[&"hips"]] * (_rest[_bone[&"hips"]].affine_inverse() * _rest[thigh].origin)
		# Knees point ahead and a little up, so they never flip when the foot
		# reaches far forward; on all fours they splay out past the ribs.
		var pole := Basis(Vector3.UP, yaw) * Vector3(limb.side * lerpf(0.22, 0.5, _hold.quad if stance != &"climb" else 0.0), lerpf(0.5, 0.15, quad), 0.9)
		var bent := reach(joint, hock, _leg.x, _leg.y, pole)
		_aim(thigh, _at(StringName("shin" + tail)) - _at(StringName("thigh" + tail)), bent[0] - joint, Vector3.BACK, pole)
		_aim(_bone[StringName("shin" + tail)], _at(StringName("foot" + tail)) - _at(StringName("shin" + tail)), bent[1] - bent[0], Vector3.BACK, pole)
		var ahead := Basis(Vector3.UP, yaw) * Vector3.BACK
		_aim(_bone[StringName("foot" + tail)], _ball_rest(limb.side) - _at(StringName("foot" + tail)), ball - bent[1], Vector3.BACK, ahead)
		# Toes lie flat while the foot is down and hang when it lifts.
		var droop := 0.55 * sin(PI * clampf(limb.swing, 0.0, 1.0)) if limb.swing >= 0.0 else 0.0
		for toe in _toes:
			_turn(_bone[StringName("toe%d%s" % [toe + 1, tail])], Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, droop + (0.6 if stance == &"drop" else 0.0)))


func _wall_for_act() -> Dictionary:
	return _wall[0 if act_side < 0.0 else 1]


func _pose_arms(delta: float) -> void:
	var into := global_transform.affine_inverse()
	var quad: float = _hold.quad
	var e := smoothstep(0.0, 1.0, _ease_in)
	var t := _act_time
	var travelled := _speed * delta
	for i in 2:
		var limb := _limbs[i + 2]
		var side := limb.side
		var tail := _suffix(side)
		var out := Vector3(side, 1, 1)
		var upper: int = _bone[StringName("upper_arm" + tail)]
		var shoulder: int = _bone[StringName("shoulder" + tail)]
		var joint := _now[shoulder] * (_rest[shoulder].affine_inverse() * _rest[upper].origin)
		var beat_at := TAU * _phase + PI * i
		# Hanging or held out, swinging against the legs.
		var want := joint + (_hold.arm as Vector3) * out * _arm_scale
		var dir := (_hold.dir as Vector3) * out
		var palm := (_hold.palm as Vector3) * out
		var curl := 0.32 + 0.08 * sin(_time * 1.3 + i)
		var pace := 9.0
		if stance == &"run" and not _down:
			# The sprint: clawing the air in front, one arm after the other.
			want += Vector3(0, 0.22 * sin(beat_at), -0.3 * cos(beat_at)) * _walking
			curl = 0.2
		else:
			want += Vector3(0, 0.05 * absf(cos(beat_at)), -0.3 * cos(beat_at)) * _walking * (0.45 if stance == &"stalk" else 1.0)
		want += Vector3(0.02 * sin(_time * 0.8 + i * 1.9), 0.015 * sin(_time * 0.9 + i), 0.025 * sin(_time * 0.6 + i * 2.3))
		if stance == &"check":
			# Claws working at the lid.
			want += Vector3(0.05 * sin(_time * 7.0 + i * 2.0), 0.03 * sin(_time * 9.0 + i), 0.09 * sin(_time * 5.0 + i * PI))
			curl = 0.45 + 0.3 * sin(_time * 8.0 + i * 2.0)
		elif stance == &"stalk":
			curl = 0.5 + 0.18 * sin(_time * 1.9 + i * 2.0)

		match act:
			&"sniff":
				if side == act_side:
					# One hand sweeps through the balls in front of it.
					want = want.lerp(Vector3(side * 0.12 + 0.46 * sin(t * 2.3), 0.5 + 0.06 * sin(t * 4.6), 0.95), e)
					dir = dir.lerp(Vector3(0.3 * cos(t * 2.3), -0.25, 1.0), e)
					palm = palm.lerp(Vector3(0, -1.0, -0.2), e)
					curl = lerpf(curl, 0.55, e)
				else:
					want = want.lerp(Vector3(side * 0.36, 0.2, 0.42), e)
					dir = dir.lerp(Vector3(side * 0.2, -0.2, 1.0), e)
					palm = palm.lerp(Vector3(0, -1.0, -0.2), e)
			&"stretch":
				var rise := smoothstep(0.2, 1.4, t) * (1.0 - smoothstep(2.6, 3.5, t))
				want = want.lerp(joint + Vector3(side * 0.72, 0.5, -0.1), rise)
				dir = dir.lerp(Vector3(side * 0.7, 1.0, 0.0), rise)
				palm = palm.lerp(Vector3(0, 0.1, 1.0), rise)
				curl = lerpf(curl, -0.12 + 0.1 * sin(t * 9.0), rise)
			&"twitch":
				want += Vector3(side * 0.1, 0.12, 0.0) * e * (0.5 + 0.5 * sin(t * 31.0 + i * 2.0))
				curl = lerpf(curl, 0.1 + 0.8 * absf(sin(t * 9.0 + i)), e)
				pace = 20.0
			&"peek":
				if side == act_side:
					want = want.lerp(joint + Vector3(side * 0.3, -0.35, 0.5), e)
					dir = dir.lerp(Vector3(0, 0.6, 0.8), e)
					palm = palm.lerp(Vector3(side, -0.2, 0.4), e)

		# A wall beside it: the claws trail along, or rake down it.
		var wall := _wall[i]
		var raking := act == &"scratch" and side == act_side
		var touching := not wall.is_empty() and quad < 0.3 and (raking or (act == &"" and _walking > 0.4))
		_touch[i] = move_toward(_touch[i], 1.0 if touching else 0.0, delta * 2.6)
		if not wall.is_empty() and _touch[i] > 0.0:
			var normal := (into.basis * (wall.normal as Vector3)).normalized()
			var on := into * (wall.point as Vector3) + normal * 0.05
			var blend := smoothstep(0.0, 1.0, _touch[i])
			if raking:
				var pull := fposmod(t / 0.9, 1.0)
				on.y = lerpf(2.15, 1.15, smoothstep(0.25, 1.0, pull))
				on += normal * 0.14 * (1.0 - smoothstep(0.0, 0.25, pull))
				on.z += 0.25
				dir = dir.lerp(Vector3(0, 1.0, 0.25), blend)
				pace = 16.0
			else:
				on.y = 1.5 + 0.08 * sin(_time * 1.1)
				on.z += 0.22
				dir = dir.lerp(Vector3(0, 0.3, 1.0), blend)
				_scraped += travelled
				if _scraped > 1.1:
					_scraped = 0.0
					beat.emit(&"scrape")
			want = want.lerp(on, blend)
			palm = palm.lerp(-normal, blend)
			curl = lerpf(curl, 0.22, blend)

		_hand_at[i] = _hand_at[i].lerp(want, 1.0 - exp(-delta * pace))
		_hand_dir[i] = _hand_dir[i].lerp(dir.normalized(), 1.0 - exp(-delta * pace))
		_hand_palm[i] = _hand_palm[i].lerp(palm.normalized(), 1.0 - exp(-delta * pace))
		var hand := _hand_at[i].lerp(into * limb.at, smoothstep(0.3, 0.95, quad))
		if quad > 0.5 and stance != &"climb":
			curl = 0.12 if limb.swing < 0.0 else 0.6
		elif stance == &"climb":
			curl = 0.95 if limb.swing < 0.0 else 0.3
		if grab.size() == 2:
			hand = into * grab[i]
			curl = 0.75
		_curl[i] = lerpf(_curl[i], curl, 1.0 - exp(-delta * 14.0))
		# Elbows go back when the hand hangs, out and down when it is raised.
		var pole := Vector3(side * 0.75, -0.1, -0.8) if quad < 0.5 else Vector3(side * 0.8, 0.3, -0.7)
		pole = pole.lerp(Vector3(side * 0.9, -0.75, -0.1), smoothstep(-0.35, 0.15, hand.y - joint.y))
		var bent := reach(joint, hand, _arm.x, _arm.y, pole)
		_aim(upper, _at(StringName("forearm" + tail)) - _at(StringName("upper_arm" + tail)), bent[0] - joint, Vector3.FORWARD, pole)
		_aim(_bone[StringName("forearm" + tail)], _at(StringName("hand" + tail)) - _at(StringName("forearm" + tail)), bent[1] - bent[0], Vector3.FORWARD, pole)
		_aim(_bone[StringName("hand" + tail)], _finger_dir(side), _hand_dir[i], Vector3.BACK, _hand_palm[i])


func _pose_fingers(_delta: float) -> void:
	for n in _fingers.size():
		var finger := _fingers[n]
		var i: int = finger.side
		var amount := _curl[i] * (0.55 if finger.thumb else 1.0) + 0.05 * sin(_time * 2.1 + n * 1.7)
		_skeleton.set_bone_pose_rotation(finger.bone, (finger.rest as Quaternion) * Quaternion(finger.axis as Vector3, amount * (0.7 if finger.joint == 0 else 1.0)))


## Turns a bone so `was` (its direction in the model's pose) points along `now`,
## with `was_side` facing `now_side` as closely as it can.
func _aim(bone: int, was: Vector3, now: Vector3, was_side: Vector3, now_side: Vector3) -> void:
	_turn(bone, _frame(now, now_side) * _frame(was, was_side).transposed())


static func _frame(along: Vector3, side: Vector3) -> Basis:
	var y := along.normalized() if along.length() > 0.0001 else Vector3.DOWN
	var z := side - y * side.dot(y)
	if z.length() < 0.01:
		z = Vector3.BACK - y * y.z if absf(y.z) < 0.9 else Vector3.UP - y * y.y
	z = z.normalized()
	return Basis(y.cross(z), y, z)


## Two bones of length `a` and `b` from `root` towards `target`, bending towards
## `pole`. Returns the middle joint and the end (the target, or as near as they reach).
static func reach(root: Vector3, target: Vector3, a: float, b: float, pole: Vector3) -> PackedVector3Array:
	var to := target - root
	var along := to.normalized() if to.length() > 0.0001 else Vector3.DOWN
	var d := clampf(to.length(), absf(a - b) + 0.02, (a + b) * 0.999)
	var bend := pole - along * pole.dot(along)
	if bend.length() < 0.001:
		bend = Vector3.BACK - along * along.z if absf(along.z) < 0.9 else Vector3.UP - along * along.y
	var angle := acos(clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0))
	return PackedVector3Array([root + along * (cos(angle) * a) + bend.normalized() * (sin(angle) * a), root + along * d])
