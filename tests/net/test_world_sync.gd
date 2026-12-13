extends GutTest
## WorldSync folds the host's EVENTs into the guest's copy (A4, A5, R1-R4) and
## hands CoopRules the players view it needs. Pure state, no connection.

func _world() -> WorldSync:
	var world := WorldSync.new()
	world.setup(12345, 3, [WorldSync.PLAYER_HOST, WorldSync.PLAYER_GUEST])
	return world


func test_setup_marks_both_players_alive() -> void:
	var world := _world()
	assert_true(world.is_alive(WorldSync.PLAYER_HOST), "the host starts alive")
	assert_true(world.is_alive(WorldSync.PLAYER_GUEST), "the guest starts alive")
	assert_eq(world.seed_value, 12345, "the seed is the host's")
	assert_eq(world.night, 3, "the night is the host's")


func test_key_found_is_gone_for_both() -> void:
	var world := _world()
	world.apply(WorldSync.Event.KEY_FOUND, 2)
	assert_true(world.keys_found.has(2), "the dug key is marked")
	assert_eq(world.keys_left(5), 4, "one of five keys is gone")


func test_door_open_folds() -> void:
	var world := _world()
	assert_false(world.door_open, "the door starts locked")
	world.apply(WorldSync.Event.DOOR_OPEN, 0)
	assert_true(world.door_open, "the door opens for both")


func test_caught_then_respawn() -> void:
	var world := _world()
	world.apply(WorldSync.Event.CAUGHT, WorldSync.PLAYER_GUEST)
	assert_true(world.is_caught(WorldSync.PLAYER_GUEST), "the guest is caught")
	assert_false(world.is_alive(WorldSync.PLAYER_GUEST), "a caught guest is not alive")
	assert_true(world.is_alive(WorldSync.PLAYER_HOST), "the host is still alive")
	world.apply(WorldSync.Event.RESPAWN, WorldSync.PLAYER_GUEST)
	assert_false(world.is_caught(WorldSync.PLAYER_GUEST), "the guest respawned")
	assert_true(world.is_alive(WorldSync.PLAYER_GUEST), "the guest is alive again")


func test_presentation_events_change_no_state() -> void:
	var world := _world()
	world.apply(WorldSync.Event.VOICE, 0)
	world.apply(WorldSync.Event.BALL_SPRAY, WorldSync.PLAYER_GUEST)
	world.apply(WorldSync.Event.NIGHT_WON, 0)
	assert_true(world.is_alive(WorldSync.PLAYER_GUEST), "voice and spray change nothing")
	assert_false(world.door_open, "night won does not open the door here")


func test_broadcast_with_no_session_is_a_noop() -> void:
	var world := _world()
	world.session = null
	world.broadcast(WorldSync.Event.KEY_FOUND, 1)  # must not crash
	assert_true(world.keys_found.is_empty(), "broadcast alone does not mark state")


func test_players_view_feeds_coop_rules() -> void:
	var world := _world()
	var positions := {
		WorldSync.PLAYER_HOST: Vector3(1, 0, 1),
		WorldSync.PLAYER_GUEST: Vector3(2, 0, 2),
	}
	var view := world.players_view(positions)
	assert_eq(view.size(), 2, "both players are in the view")
	assert_true(view[WorldSync.PLAYER_GUEST].alive, "the guest is alive in the view")
	assert_eq(view[WorldSync.PLAYER_HOST].pos, Vector3(1, 0, 1), "positions carry through")
	# The lost-night check: the night is lost only when both are caught.
	assert_false(CoopRules.is_night_lost(view), "one alive player means the night goes on")
	world.mark_caught(WorldSync.PLAYER_HOST)
	world.mark_caught(WorldSync.PLAYER_GUEST)
	assert_true(CoopRules.is_night_lost(world.players_view(positions)), "both caught means lost")
	# Respawn lands next to the living partner.
	world.mark_respawn(WorldSync.PLAYER_HOST)
	var spot := CoopRules.respawn_point(WorldSync.PLAYER_GUEST, world.players_view(positions), Vector3.ZERO)
	assert_eq(spot, Vector3(1, 0, 1), "the guest respawns next to the living host")