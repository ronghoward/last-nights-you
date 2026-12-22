extends GutTest
## CR17: the Screamer's chase.


func test_it_follows_night_three_solo_only() -> void:
	assert_true(Chase.follows(3, false))
	for survived in [1, 2, 4, 5, 6, 7]:
		assert_false(Chase.follows(survived, false), "not after night %d" % survived)
	assert_false(Chase.follows(3, true), "not in co-op")


func test_the_hall_is_long_and_ends_in_bricks() -> void:
	var chase := Chase.new()
	add_child_autofree(chase)
	await wait_physics_frames(2)
	assert_eq(chase.state, &"intro")
	assert_gt(Chase.LENGTH, 200.0, "a very long hallway")
	assert_gt(chase._bricks.size(), 60, "the dead end is a wall of bricks")
	assert_true(chase._bricks.all(func(b: RigidBody3D) -> bool: return b.freeze), "it stands until it is hit")
	assert_true(chase.player.position.z > -1.0 and chase._monster.z > chase.player.position.z, "it starts behind you")


func test_every_obstacle_can_be_passed() -> void:
	var chase := Chase.new()
	add_child_autofree(chase)
	await wait_physics_frames(1)
	var crates := chase.obstacles.filter(func(o: Dictionary) -> bool: return o.kind == &"crate")
	var barriers := chase.obstacles.filter(func(o: Dictionary) -> bool: return o.kind == &"barrier")
	assert_gt(crates.size(), 5)
	assert_eq(barriers.size(), Chase.BARRIERS.size())
	assert_lt(Chase.BARRIER_HIGH, 0.8, "low enough to jump")
	for crate: Dictionary in crates:
		# It runs round each crate on the free side, wherever you are.
		for want in [-1.5, 0.0, 1.5]:
			var x := chase._lane(float(crate.z) + 0.5, want)
			assert_lt(x * float(crate.side), 0.0, "the free side of the crate at %.0f" % crate.z)
		assert_true(crate.z > -Chase.LENGTH + Chase.DEAD_END + 4.0, "no crate in the dead end")
	for at in Chase.BARRIERS:
		assert_gt(chase._hop(-at), 0.5, "it leaps the barrier at %.0f" % at)


func test_its_pace_is_just_under_your_sprint() -> void:
	assert_lt(Chase.PACE, Player.RUN, "you can hold it off at a sprint")
	assert_gt(Chase.PACE, Player.WALK, "but not at a walk")
	assert_gt(Chase.CATCH_UP, Player.RUN, "and it closes in when it falls behind")


func test_the_boss_music_loops() -> void:
	var music: AudioStreamWAV = Synth.all()[&"boss"]
	assert_eq(music.loop_mode, AudioStreamWAV.LOOP_FORWARD)
