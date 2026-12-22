extends GutTest
## The Tall One's body (CR10): joints keep their length, planted feet stay put,
## the chase goes down on all fours up close, acts come and go, and a pose
## survives the trip to a co-op guest. CR13: the same holds for the Hollow,
## the waterpark's body, and each map gets its own monster.

const TICK := 1.0 / 60.0


func _body(kind := &"grinner") -> TallBody:
	var body := TallBody.new(kind)
	add_child_autofree(body)
	body.set_process(false)
	body.set_physics_process(false)
	return body


func _walk(body: TallBody, speed: float, seconds: float, each := Callable()) -> void:
	for i in int(seconds / TICK):
		body.position.z += speed * TICK
		body.animate(TICK)
		if each.is_valid():
			each.call()


## Where the ball of a foot (or a wrist) of the model really is.
func _tip(body: TallBody, limb: TallBody.Limb) -> Vector3:
	var bone: int = body._bone[StringName(("hand" if limb.hand else "foot") + TallBody._suffix(limb.side))]
	var at: Transform3D = body.global_transform * body._now[bone]
	return at.origin if limb.hand else at * (body._rest[bone].affine_inverse() * body._ball_rest(limb.side))


func test_a_reach_never_stretches_a_bone() -> void:
	var gen := func(rng: RandomNumberGenerator, size: float) -> Array:
		var spread := 0.01 + 4.0 * size
		var point := func() -> Vector3: return Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * spread
		return [point.call(), point.call(), rng.randf_range(0.2, 1.2), rng.randf_range(0.2, 1.2), point.call()]
	var property := func(v: Array) -> String:
		var found := TallBody.reach(v[0], v[1], v[2], v[3], v[4])
		if not found[0].is_finite() or not found[1].is_finite():
			return "not a number"
		if absf(found[0].distance_to(v[0]) - float(v[2])) > 0.002:
			return "upper bone is %f, not %f" % [found[0].distance_to(v[0]), v[2]]
		if absf(found[1].distance_to(found[0]) - float(v[3])) > 0.002:
			return "lower bone is %f, not %f" % [found[1].distance_to(found[0]), v[3]]
		var d := (v[0] as Vector3).distance_to(v[1])
		if d > absf(v[2] - v[3]) + 0.03 and d < (v[2] + v[3]) * 0.99 and found[1].distance_to(v[1]) > 0.002:
			return "missed a target in reach by %f" % found[1].distance_to(v[1])
		return ""
	Prop.check(self, "reach", gen, property, 300)


func test_planted_feet_do_not_slide() -> void:
	_feet_stay_planted(&"grinner")


func test_the_hollows_planted_feet_do_not_slide() -> void:
	_feet_stay_planted(&"hollow")


func test_the_screamers_planted_feet_do_not_slide() -> void:
	_feet_stay_planted(&"screamer")


func _feet_stay_planted(kind: StringName) -> void:
	for gait: Array in [[&"stand", 1.6, 0.01], [&"stalk", 1.2, 0.01], [&"run", 4.4, 0.02]]:
		var body := _body(kind)
		body.stance = gait[0]
		_walk(body, gait[1], 1.5)
		var held := {}
		var worst := [0.0, 0]
		_walk(body, gait[1], 3.0, func() -> void:
			for i in 2:
				var limb: TallBody.Limb = body._limbs[i]
				if limb.swing >= 0.0:
					held.erase(i)
				elif held.has(i):
					worst[0] = maxf(worst[0], _tip(body, limb).distance_to(held[i]))
				else:
					held[i] = _tip(body, limb)
					worst[1] += 1)
		assert_gt(worst[1], 2, "%s %s takes steps" % [kind, gait[0]])
		assert_lt(worst[0], gait[2], "%s %s: a planted foot stays where it landed" % [kind, gait[0]])


func test_the_chase_drops_to_all_fours_only_up_close() -> void:
	var body := _body()
	body.stance = &"run"
	for i in 120:
		body.position.z += 4.4 * TICK
		body.focus_point = body.position + Vector3(0, 1.6, 15.0)
		body.animate(TICK)
	assert_false(body.is_down(), "far away it sprints upright")
	for i in 60:
		body.position.z += 4.4 * TICK
		body.focus_point = body.position + Vector3(0, 1.6, 4.0)
		body.animate(TICK)
	assert_true(body.is_down(), "up close it goes down")
	body.focus_point = body.position + Vector3(0, 1.6, 15.0)
	body.animate(TICK)
	assert_true(body.is_down(), "and stays down while the chase lasts")
	body.stance = &"stalk"
	body.animate(TICK)
	assert_false(body.is_down(), "the chase over, it stands")


func test_every_act_ends_by_itself() -> void:
	for id: StringName in TallBody.ACT_TIME:
		var body := _body()
		body.start_act(id)
		assert_eq(body.act, id)
		for i in int((float(TallBody.ACT_TIME[id]) + 0.1) / TICK):
			body.animate(TICK)
		assert_eq(body.act, &"", "%s is over" % id)
	var other := _body()
	other.start_act(&"cartwheel")
	assert_eq(other.act, &"", "an unknown act is ignored")


func test_a_pose_survives_the_wire() -> void:
	var host := _body()
	var guest := _body()
	for stance in TallBody.STANCE_IDS:
		for id in TallBody.ACT_IDS:
			for side: float in [-1.0, 1.0]:
				host.stance = stance
				host.stop_act()
				host.start_act(id, side)
				var packet := Protocol.encode(Protocol.Kind.MONSTER_STATE, [1.0, Vector3.ZERO, 0.0, MonsterBrain.State.FROZEN | (host.pose_code() << 4), 0.5])
				assert_false(packet.is_empty(), "%s with %s fits the packet" % [stance, id])
				var field := int(Protocol.decode(packet).fields[3])
				assert_eq(field & 15, MonsterBrain.State.FROZEN)
				guest.stop_act()
				guest.apply_pose_code(field >> 4)
				assert_eq(guest.stance, stance)
				assert_eq(guest.act, id)
				if id != &"":
					assert_eq(guest.act_side, side)


func test_a_teleport_replants_the_feet() -> void:
	var body := _body()
	_walk(body, 1.6, 1.0)
	body.position += Vector3(30, 4.2, -12)
	body.animate(TICK)
	for i in 2:
		assert_lt(body._limbs[i].at.distance_to(body.global_position), 0.6, "the feet came along")


func test_the_hands_close_on_what_they_grab() -> void:
	for kind: StringName in TallBody.MODELS:
		var body := _body(kind)
		body.stance = &"scare"
		var high := 2.3 if kind == &"grinner" else 2.0
		body.grab = PackedVector3Array([Vector3(-0.3, high, 0.8), Vector3(0.3, high, 0.8)])
		for i in 30:
			body.animate(TICK)
		for i in [2, 3]:
			assert_lt(_tip(body, body._limbs[i]).distance_to(body.grab[i - 2]), 0.01, "%s: the wrist is where it grabs" % kind)


func test_each_map_has_its_own_monster() -> void:
	assert_eq(TallBody.model_for_map(HouseLayout.WATERPARK), &"hollow")
	assert_eq(TallBody.model_for_map(HouseLayout.BALLPIT), &"grinner")
	for night in range(1, 8):
		var want := &"hollow" if night % 2 == 0 else &"grinner"
		assert_eq(TallBody.model_for_map(HouseLayout.map_kind(night)), want, "night %d" % night)


func test_every_third_night_is_the_screamers() -> void:
	var want: Array[StringName] = [&"grinner", &"hollow", &"screamer", &"hollow", &"grinner", &"screamer", &"grinner"]
	for night in range(1, 8):
		assert_eq(TallBody.model_for_night(night), want[night - 1], "night %d" % night)
	assert_eq(HouseLayout.generate(5, 6).night, 6, "the layout remembers its night, so the guest picks the same monster")


func test_the_screamer_is_built_from_its_own_skeleton() -> void:
	var screamer := _body(&"screamer")
	var hollow := _body(&"hollow")
	assert_eq(screamer._fingers.size(), 2 * 5 * 3, "five fingers a hand, three joints each")
	assert_eq(screamer._toes, 4)
	assert_true(screamer._bone.has(&"jaw"), "its scream opens a jaw")
	assert_lt(screamer._arm.x + screamer._arm.y, hollow._arm.x + hollow._arm.y, "a man's arms, not the Hollow's")
	assert_eq(screamer.display_name(), "The Screamer")
	for i in 60:
		screamer.animate(TICK)
	assert_between(screamer.head_position().y, 1.9, 2.7)


func test_the_screamer_has_a_scream() -> void:
	assert_true(Synth.all().has(&"wail"))


func test_the_hollow_is_built_from_its_own_skeleton() -> void:
	var hollow := _body(&"hollow")
	var grinner := _body()
	assert_eq(hollow._fingers.size(), 2 * 5 * 3, "five long fingers a hand, three joints each")
	assert_eq(grinner._fingers.size(), 2 * 4 * 3, "the grinner keeps four")
	assert_eq(hollow._toes, 4)
	assert_eq(grinner._toes, 3)
	assert_gt(hollow._arm.x + hollow._arm.y, (grinner._arm.x + grinner._arm.y) * 1.2, "its arms are longer")
	assert_ne(hollow.display_name(), grinner.display_name())
	# Standing still, its head is where its model says, and lower than the grinner's: it stoops.
	for i in 60:
		hollow.animate(TICK)
		grinner.animate(TICK)
	assert_lt(hollow.head_position().y, grinner.head_position().y)
	assert_between(hollow.head_position().y, 1.7, 2.6)


func test_use_model_swaps_the_body_and_keeps_working() -> void:
	var body := _body()
	_walk(body, 1.6, 0.5)
	body.use_model(&"hollow")
	assert_eq(body.kind, &"hollow")
	assert_eq(body._toes, 4)
	assert_eq(body.find_children("*", "Skeleton3D", true, false).size(), 1, "the old body is gone")
	_walk(body, 1.6, 1.0)
	for i in 2:
		assert_lt(body._limbs[i].at.distance_to(body.global_position), 1.2, "its feet are under it")
	body.use_model(&"nobody")
	assert_eq(body.kind, &"hollow", "an unknown model is ignored")
