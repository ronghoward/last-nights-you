extends GutTest
## Rules working together in the real night scene.

var night: Night
var driver := {"dir": Vector3.ZERO, "run": false, "crouch": false}


func _start(seed_value := 8) -> void:
	var run := RunState.begin(seed_value, false)
	night = Night.new()
	night.setup(run)
	night.add_to_group(&"sound_space")
	add_child_autofree(night)
	night.player.driver = func(_p: Player, _d: float) -> Dictionary: return driver
	driver = {"dir": Vector3.ZERO, "run": false, "crouch": false}
	watch_signals(night)


func _free_hideout() -> Hideout:
	for hideout: Hideout in night.hideouts.values():
		return hideout
	return null


func test_digging_every_key_opens_the_way_out() -> void:
	_start()
	await wait_physics_frames(2)
	for i in night.keys.size():
		assert_false(night.door.open)
		night.builder.build_now(night.plan.keys[i].room)
		night.player.place(night.plan.keys[i].access, 0.0)
		await wait_physics_frames(2)
		night.player.look_towards(night.plan.keys[i].pos)
		night.bot_interact = true
		await wait_physics_frames(20)
		assert_false(night.keys[i].found, "takes time")
		await wait_physics_frames(40)
		night.bot_interact = false
		await wait_physics_frames(2)
		assert_true(night.keys[i].found)
	assert_true(night.door.open)
	night.builder.build_now(night.layout.exit_room)
	night.player.place(night.layout.exit_point(), 0.0)
	await wait_physics_frames(3)
	assert_signal_emitted(night, "escaped")


func test_letting_go_loses_digging_progress() -> void:
	_start()
	night.builder.build_now(night.plan.keys[0].room)
	night.player.place(night.plan.keys[0].access, 0.0)
	await wait_physics_frames(2)
	night.player.look_towards(night.plan.keys[0].pos)
	night.bot_interact = true
	await wait_physics_frames(15)
	assert_gt(night.keys[0].progress, 0.1)
	night.bot_interact = false
	await wait_physics_frames(3)
	assert_eq(night.keys[0].progress, 0.0)


func test_hiding_and_climbing_out() -> void:
	_start()
	var hideout := _free_hideout()
	night.builder.build_now(hideout.room)
	night.player.place(hideout.access, 0.0)
	await wait_physics_frames(2)
	night.player.look_towards(hideout.position + Vector3(0, Hideout.HOLE_HEIGHT, 0))
	night.bot_interact = true
	await wait_physics_frames(2)
	night.bot_interact = false
	assert_true(night.player.hidden)
	assert_eq(night.player.flags() & Player.HIDDEN_FLAG, Player.HIDDEN_FLAG)
	await wait_physics_frames(2)
	night.bot_interact = true
	await wait_physics_frames(2)
	night.bot_interact = false
	assert_false(night.player.hidden)


func test_falling_into_the_pit_wakes_you_at_the_start() -> void:
	_start()
	await wait_physics_frames(2)
	night.player.place(night.start_point() + Vector3(0, -2.0, 0), 0.0)
	night.player.falling = true
	night.player.velocity = Vector3(0, -40.0, 0)
	await wait_seconds(Night.FALL_PAUSE + 1.5)
	assert_eq(night.deaths, 1)
	assert_false(night.player.falling)
	assert_lt(night.player.position.distance_to(night.start_point()), 0.5)


func test_crawling_through_a_vent_comes_out_the_other_end() -> void:
	_start()
	var vent: Dictionary = night.layout.open_vents(night.plan.size)[0]
	var path: PackedVector3Array = vent.path
	for room: Vector3i in vent.rooms:
		night.builder.build_now(room)
	night.player.place(path[0], 0.0)
	await wait_physics_frames(2)
	night.player.enter_vent(vent, true)
	assert_true(night.player.in_vent())
	driver = {"dir": Vector3.ZERO, "run": false, "crouch": true, "vent": 1.0}
	await wait_seconds(HouseLayout.vent_length(vent) / Player.CRAWL + 1.0)
	assert_false(night.player.in_vent(), "out of the far mouth")
	assert_lt(night.player.position.distance_to(path[path.size() - 1]), 0.3)


func test_keeping_still_in_a_vent_hides_you() -> void:
	_start()
	var vent: Dictionary = night.layout.open_vents(night.plan.size)[0]
	night.player.place((vent.path as PackedVector3Array)[0], 0.0)
	await wait_physics_frames(2)
	night.player.enter_vent(vent, true)
	driver = {"dir": Vector3.ZERO, "run": false, "crouch": true, "vent": 1.0}
	await wait_seconds(1.2)
	driver = {"dir": Vector3.ZERO, "run": false, "crouch": true, "vent": 0.0}
	assert_false(night.player.vent_hidden())
	await wait_seconds(Player.VENT_HIDE + 0.3)
	assert_true(night.player.vent_hidden())
	assert_eq(night.player.flags() & Player.HIDDEN_FLAG, Player.HIDDEN_FLAG)


func test_the_flashlight_drains_its_battery() -> void:
	_start()
	await wait_physics_frames(2)
	night.player.set_flashlight(true)
	assert_true(night.player.flashlight.lit)
	var before := night.player.battery.charge
	await wait_seconds(0.5)
	assert_lt(night.player.battery.charge, before)
