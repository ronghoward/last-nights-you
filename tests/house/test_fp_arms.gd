extends GutTest
## CR18: your own forearms and hands in first person.


func _arms() -> FirstPersonArms:
	var arms := FirstPersonArms.new()
	add_child_autofree(arms)
	return arms


func _wrist(arms: FirstPersonArms, sfx: String) -> Vector3:
	var skeleton: Skeleton3D = arms._skeleton
	skeleton.force_update_all_bone_transforms()
	return skeleton.get_bone_global_pose(arms._bone[StringName("hand" + sfx)]).origin


func test_two_arms_with_every_finger_joint() -> void:
	var arms := _arms()
	for sfx: String in ["_R", "_L"]:
		assert_true(arms._bone.has(StringName("forearm" + sfx)))
		for finger in FirstPersonArms.FINGERS:
			for joint in 3:
				assert_true(arms._bone.has(StringName("%s_%d%s" % [finger, joint + 1, sfx])), "%s %d%s" % [finger, joint + 1, sfx])


func test_each_wrist_goes_where_it_is_put() -> void:
	var arms := _arms()
	var hand := Basis(Vector3.UP, 0.3) * Basis(Vector3.RIGHT, -0.5)
	arms.arrange(1, Vector3(0.2, -0.2, -0.4), hand, Vector3(-0.2, 0.1, -1), 1.0)
	arms.arrange(-1, Vector3(0.25, -0.3, -0.35), hand, Vector3(-0.2, 0.1, -1), 0.2)
	assert_lt(_wrist(arms, "_R").distance_to(Vector3(0.2, -0.2, -0.4)), 0.002)
	assert_lt(_wrist(arms, "_L").distance_to(Vector3(-0.25, -0.3, -0.35)), 0.002, "the left is the mirror")


func test_a_grip_closes_the_fingers_towards_the_palm() -> void:
	var arms := _arms()
	var skeleton: Skeleton3D = arms._skeleton
	var tip: int = arms._bone[&"middle_3_R"]
	arms.arrange(1, Vector3(0.2, -0.2, -0.4), Basis.IDENTITY, Vector3(0, 0, -1), 0.0)
	skeleton.force_update_all_bone_transforms()
	var open := skeleton.get_bone_global_pose(tip).origin
	arms.arrange(1, Vector3(0.2, -0.2, -0.4), Basis.IDENTITY, Vector3(0, 0, -1), 1.0)
	skeleton.force_update_all_bone_transforms()
	var closed := skeleton.get_bone_global_pose(tip).origin
	# Fingers forward (-z), palm to -x: a fist pulls the fingertips back and in.
	assert_gt(closed.z, open.z + 0.03, "the fingers fold back")
	assert_lt(closed.x, open.x - 0.02, "into the palm")


func test_the_torch_stays_in_the_right_hand() -> void:
	var arms := _arms()
	arms.torch = Node3D.new()
	arms.add_child(arms.torch)
	arms.arrange(1, Vector3(0.2, -0.2, -0.4), Basis(Vector3.RIGHT, -0.6), Vector3(-0.2, 0.1, -1), 1.0)
	assert_lt(arms.torch.position.distance_to(_wrist(arms, "_R")), 0.12, "in the fist, near the wrist")
