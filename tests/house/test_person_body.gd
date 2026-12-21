extends GutTest
## The dreamer's body (CR15 D2): the model's bones follow the joints in every
## stance, and never stretch.


func _body() -> PersonBody:
	var body := PersonBody.new()
	add_child_autofree(body)
	body.set_process(false)
	return body


func test_every_bone_is_tied_to_a_joint() -> void:
	var body := _body()
	assert_not_null(body._skeleton, "the model is on")
	assert_eq(body._bones.size(), body._skeleton.get_bone_count(), "each bone follows a joint")


func test_every_stance_keeps_the_bones_their_length() -> void:
	for stance: StringName in PersonBody.STANCES:
		var body := _body()
		body.stance = stance
		for i in 40:
			body.moved = 0.03
			body.animate(1.0 / 60.0)
		var skeleton := body._skeleton
		for bone in skeleton.get_bone_count():
			var parent := skeleton.get_bone_parent(bone)
			if parent < 0:
				continue
			var rest := skeleton.get_bone_global_rest(bone).origin.distance_to(skeleton.get_bone_global_rest(parent).origin)
			var now := skeleton.get_bone_global_pose(bone).origin.distance_to(skeleton.get_bone_global_pose(parent).origin)
			assert_almost_eq(now, rest, 0.03, "%s: %s keeps its length" % [stance, skeleton.get_bone_name(bone)])


func test_the_head_is_at_head_height_standing() -> void:
	var body := _body()
	for i in 30:
		body.animate(1.0 / 60.0)
	assert_between(body.head_position().y, 1.6, 1.8)
	var skeleton := body._skeleton
	var head := skeleton.find_bone("head")
	assert_almost_eq((body._skeleton_from * skeleton.get_bone_global_pose(head)).origin.y, 1.57, 0.06, "the model's head sits on the neck")
