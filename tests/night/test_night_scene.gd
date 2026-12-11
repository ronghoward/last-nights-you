extends GutTest
## Rules working together in the real night scene.

var night: Night
var driver := {"dir": Vector3.ZERO, "run": false, "crouch": false}


## A self standing at `pos`, facing `yaw`.
func _standing(pos: Vector3, yaw: float, flags := 0, hideout := -1) -> EchoTrack:
	var track := EchoTrack.new()
	for i in 3:
		track.record(0.1, pos, yaw, flags, hideout)
	return track


func _start(tracks: Array[EchoTrack], seed_value := 8) -> void:
	var run := RunState.begin(seed_value, false)
	for track in tracks:
		run.complete_night(track, 0.0, 0.0, 0.0)
	night = Night.new()
	night.setup(run)
	night.add_to_group(&"sound_space")
	add_child_autofree(night)
	night.player.driver = func(_p: Player, _d: float) -> Dictionary: return driver
	watch_signals(night)


## The room the player begins in.
func _spawn() -> Vector3:
	var run := RunState.begin(8, false)
	var layout := HouseLayout.generate(8)
	return HouseLayout.spawn_point(NightPlan.create(layout, run.seed_value, 2).start, layout)


func _free_hideout() -> Hideout:
	for hideout: Hideout in night.hideouts.values():
		return hideout
	return null


func _use(hideout: Hideout) -> void:
	night.player.position = hideout.access
	await wait_physics_frames(2)
	night.player.look_towards(hideout.position + Vector3(0, Hideout.HOLE_HEIGHT, 0))
	await wait_physics_frames(2)
	night.bot_interact = true
	await wait_physics_frames(2)
	night.bot_interact = false


func test_self_repeats_the_recorded_route() -> void:
	var track := EchoTrack.new()
	for i in 100:
		track.record(0.1, HouseLayout.spawn_point(Vector2i.ZERO, HouseLayout.generate(8)) + Vector3(sin(i * 0.1), 0, 0), i * 0.05, 0)
	_start([track])
	await wait_physics_frames(30)
	var echo := night.echoes[0]
	var expected := track.sample(track.ping_pong(echo.time))
	assert_almost_eq(echo.position, expected.pos, Vector3.ONE * 0.01)
	assert_almost_eq(echo.yaw, expected.yaw, 0.01)


func test_noticing_goes_from_suspicion_to_capture() -> void:
	_start([_standing(_spawn() + Vector3(0, 0, -3.0), 0.0)])
	await wait_physics_frames(20)
	assert_eq(night.chasers(), 0, "there is time to react")
	assert_gt(night.highest_suspicion(), 0.1)
	await wait_physics_frames(220)
	assert_signal_emitted_with_parameters(night, "caught", [1, night.time])


func test_shadowing_earns_insight_unnoticed() -> void:
	_start([_standing(_spawn() + Vector3(0, 0, -3.0), PI)])
	await wait_physics_frames(90)
	assert_gt(night.shadow_insight, 1.0)
	assert_eq(night.highest_suspicion(), 0.0)


func test_hiding_works_and_is_recorded() -> void:
	_start([_standing(_spawn(), 0.0)])
	var hideout := _free_hideout()
	await _use(hideout)
	assert_eq(night.inside, hideout)
	await wait_physics_frames(15)
	assert_eq(night.track.flags[-1] & EchoTrack.HIDDEN, EchoTrack.HIDDEN)
	assert_eq(night.track.hideouts[-1], hideout.id)
	night.bot_interact = true
	await wait_physics_frames(2)
	assert_null(night.inside)
	assert_false(night.player.hidden)


func test_hideout_used_by_a_past_self_is_a_trap() -> void:
	var piece := HouseLayout.generate(8).hideouts(4)[0]
	_start([_standing(piece.pos, piece.yaw, EchoTrack.HIDDEN, piece.id)])
	var hideout := night.hideouts[piece.id as int]
	await wait_physics_frames(3)
	assert_not_null(hideout.occupant)
	assert_false(night.echoes[0].visible)
	await _use(hideout)
	assert_signal_emitted(night, "caught")


func test_hiding_from_a_chaser_is_pondered_before_it_is_taken() -> void:
	var piece := HouseLayout.generate(8).hideouts(4)[0]
	var access := HouseLayout.hideout_access(piece)
	_start([_standing(access + HouseLayout.facing(piece.yaw) * 3.0, piece.yaw + PI)])
	night.echoes[0].brain.wake()
	await _use(night.hideouts[piece.id as int])
	assert_not_null(night.inside)
	await wait_physics_frames(30)
	assert_false(night.over, "it stands outside and weighs the hole first")
	assert_eq(night.echoes[0].brain.state, EchoBrain.State.PONDERING)
	assert_gt(night.echoes[0].position.distance_to(night.player.position), 1.2, "still keeping its distance")
	# The weigh gives way and it lunges through the hole.
	await wait_physics_frames(700)
	assert_signal_emitted(night, "caught")


func test_winding_every_clock_opens_the_way_out() -> void:
	_start([])
	await wait_physics_frames(2)
	for i in night.keys.size():
		assert_false(night.door.open)
		night.player.position = night.plan.keys[i].access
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
	night.player.position = night.layout.exit_point()
	await wait_physics_frames(3)
	assert_signal_emitted(night, "escaped")
	assert_true(night.track.is_playable())


func test_a_felled_echo_lies_then_comes_back() -> void:
	_start([_standing(_spawn(), 0.0)])
	var echo := night.echoes[0]
	# Pin the echo where it stands so the track does not pull it back
	# between the fall and the checks.
	echo.position = night.player.position + Vector3(0, 0, -2.5)
	echo.set_process(false)
	echo.set_physics_process(false)
	assert_true(echo.hit(), "the blow lands")
	assert_true(echo.visible, "the body stays where it fell")
	# Fast-forward the wait rather than wait it out: dead_for short of the
	# deadline holds the body down; walking it past rebuilds the echo.
	echo.dead_for = 0.0
	await wait_physics_frames(12)
	assert_true(echo.dead, "not yet rebuilt")
	assert_true(echo.visible, "the corpse stays down")
	echo.dead_for = Night.ECHO_RETURN - 0.1
	await wait_physics_frames(12)
	assert_false(echo.dead, "the felled self is back")
	assert_true(echo.visible)


func test_a_dead_echo_cannot_catch_anything() -> void:
	_start([_standing(_spawn(), 0.0)])
	var echo := night.echoes[0]
	echo.position = night.player.position + Vector3(0, 0, 0.2)
	echo.hit()
	await wait_physics_frames(20)
	assert_false(night.over, "a felled self is not a threat")


func test_letting_go_loses_winding_progress() -> void:
	_start([])
	night.player.position = night.plan.keys[0].access
	await wait_physics_frames(2)
	night.player.look_towards(night.plan.keys[0].pos)
	night.bot_interact = true
	await wait_physics_frames(15)
	assert_gt(night.keys[0].progress, 0.1)
	night.bot_interact = false
	await wait_physics_frames(3)
	assert_eq(night.keys[0].progress, 0.0)
