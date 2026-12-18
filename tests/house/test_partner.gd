extends GutTest
## The partner is driven entirely by network state: the name tag labels the role,
## the anim int drives the body's stance, the interpolated state places and turns
## it, and the flags light its torch (S4, S5, S46).

var partner: Partner


func before_each() -> void:
	partner = Partner.new()
	add_child(partner)
	partner.setup(&"Guest")


func after_each() -> void:
	partner.free()


func test_name_tag_shows_the_role() -> void:
	assert_eq(partner.label.text, "Guest", "the name tag labels the partner")
	assert_eq(partner.who, &"Guest", "the role is kept for the tag")


func test_states_drive_stance_and_position() -> void:
	partner.push_state(0.0, Vector3(2, 0, 3), 0.0, 0.0, Player.RUN_FLAG, PersonBody.anim_id(&"run"), 1.0)
	await wait_process_frames(2)
	assert_eq(partner.body.stance, &"run", "the anim int drives the stance")
	assert_eq(partner.body.position, Vector3(2, 0, 3), "the body stands where the state says")


func test_body_faces_where_the_player_looks() -> void:
	partner.push_state(0.0, Vector3.ZERO, 0.5, 0.0, 0, PersonBody.anim_id(&"idle"), 1.0)
	await wait_process_frames(2)
	# The body faces +Z and the player's yaw faces -Z, so it turns half around.
	assert_almost_eq(partner.body.rotation.y, 0.5 + PI, 0.001, "the body faces the player's direction")


func test_flashlight_follows_the_flag() -> void:
	partner.push_state(0.0, Vector3.ZERO, 0.0, 0.0, Player.FLASH_FLAG, PersonBody.anim_id(&"idle"), 1.0)
	await wait_process_frames(2)
	assert_true(partner.flash.visible, "the torch is on while the flag is set")
	partner.push_state(0.1, Vector3.ZERO, 0.0, 0.0, 0, PersonBody.anim_id(&"idle"), 1.0)
	await wait_process_frames(2)
	assert_false(partner.flash.visible, "the torch is off when the flag clears")


func test_movement_is_interpolated_not_snapped() -> void:
	# Five states walking forward; the render sits a beat behind the newest, so the
	# body lands between the first and the last rather than jumping to either.
	for i in 5:
		partner.push_state(float(i) * 0.05, Vector3(float(i), 0, 0), 0.0, 0.0, 0, PersonBody.anim_id(&"walk"), 1.0)
	await wait_process_frames(2)
	var x: float = partner.body.position.x
	assert_true(x > 0.0 and x < 4.0, "the body is interpolated between the states: %f" % x)

func test_a_late_state_does_not_wipe_the_movement() -> void:
	# CR9: a reordered packet is dropped alone; the buffer keeps its states.
	partner.push_state(1.0, Vector3(1, 0, 0), 0.0, 0.0, 0, PersonBody.anim_id(&"walk"), 1.0)
	partner.push_state(1.1, Vector3(2, 0, 0), 0.0, 0.0, 0, PersonBody.anim_id(&"walk"), 1.0)
	partner.push_state(1.05, Vector3(9, 0, 9), 0.0, 0.0, 0, PersonBody.anim_id(&"walk"), 1.0)
	assert_eq(partner.interp._states.size(), 2, "the late state was dropped, the rest kept")


func test_waking_jumps_instead_of_sliding() -> void:
	# CR9 (I7): after a respawn the body moves there at once.
	partner.push_state(1.0, Vector3(1, 0, 0), 0.0, 0.0, 0, PersonBody.anim_id(&"walk"), 1.0)
	partner.push_state(1.1, Vector3(2, 0, 0), 0.0, 0.0, 0, PersonBody.anim_id(&"walk"), 1.0)
	partner.push_state(1.2, Vector3(40, 0, 40), 0.0, 0.0, Player.WOKE_FLAG, PersonBody.anim_id(&"idle"), 1.0)
	assert_eq(partner.interp._states.size(), 1, "only the waking state remains")
