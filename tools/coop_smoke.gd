extends Node
## Two-instance co-op smoke test (G2, N6): two headless processes on localhost play
## one night through join, the co-op room, a shared key, the partner body, a catch,
## waking next to the partner, and a disconnect. Run both, host first and wait
## for its "hosting on port" line before starting the guest (a refused join has
## no retry). No --fixed-fps: a fixed fps ticks headless scenes faster than real
## time, and the two processes' game clocks would drift apart and expire each
## other's wait windows.
##   godot --headless --path . res://tools/coop_smoke.tscn -- role=host
##   godot --headless --path . res://tools/coop_smoke.tscn -- role=guest address=127.0.0.1
## address=auto has the guest wait for the host's LAN announcement and press the
## found game's button instead of typing an address (CR8, L3-L6).
## Each exits 0 when its side of the story completes, 1 when it does not or stalls.

const TOTAL_TIMEOUT := 150.0

var options := {"role": "host", "address": "127.0.0.1", "port": "24611", "seed": "4242"}
var main: Main
var night: Night
var t := 0.0
var done := false
## SNAP_BACK EVENTs the guest received (CR9: ordinary play must not cause any).
var _snap_backs := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for argument in OS.get_cmdline_user_args():
		var parts := argument.split("=")
		options[parts[0]] = parts[1]
	# Never touch the real player's saves, and a port of our own.
	Store.folder = "user://coop_smoke/%s/" % options.role
	DirAccess.make_dir_recursive_absolute(Store.folder)
	Store.clear_run()
	Store.settings = Store.DEFAULTS.duplicate()
	Store.settings.volume = 0.0
	Store.settings.coop_port = int(options.port)
	# A fresh record for this run.
	var fresh := FileAccess.open("/tmp/coop_smoke_%s.log" % options.role, FileAccess.WRITE)
	if fresh != null:
		fresh.close()
	main = preload("res://src/shell/main.tscn").instantiate()
	add_child(main)
	await _wait(1.5)
	if options.role == "host":
		await _run_host()
	else:
		await _run_guest()


func _physics_process(delta: float) -> void:
	t += delta
	if not done and t > TOTAL_TIMEOUT:
		_fail("stalled after %.0f s" % t)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## Polls `check` on every physics frame until it is true or `seconds` run out.
func _wait_for(check: Callable, seconds: float) -> bool:
	var deadline := t + seconds
	while t < deadline:
		if check.call():
			return true
		await get_tree().physics_frame
	return check.call()


func _log(text: String) -> void:
	var line := "[%s] %s" % [options.role, text]
	print(line)
	# Also persist every line to a file. stdout is block-buffered when redirected,
	# so a killed process can lose its tail; the file records where a side stopped.
	var path := "/tmp/coop_smoke_%s.log" % options.role
	var f := FileAccess.open(path, FileAccess.READ_WRITE)
	if f == null:
		f = FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.seek_end()
		f.store_line(line)
		f.close()


func _pass() -> void:
	if done:
		return
	done = true
	_log("PASS")
	get_tree().quit(0)


func _fail(text: String) -> void:
	if done:
		return
	done = true
	_log("FAIL: %s" % text)
	get_tree().quit(1)


## Stands a dreamer at a key's access spot, looks at the key, and digs it free.
## Returns true when the key comes free within the timeout.
func _dig_key(target: Night, index: int) -> bool:
	var spot: Dictionary = target.plan.keys[index]
	target.player.place(spot.access, 0.0)
	await _wait(0.2)  # let the body settle and the camera basis catch up
	target.player.look_towards(spot.pos)
	target.bot_interact = true
	var ok := await _wait_for(func() -> bool: return target.keys[index].found, 10.0)
	target.bot_interact = false
	await _wait(0.1)  # release, so the next key can start its press
	return ok


# --- Host ---------------------------------------------------------------------

func _run_host() -> void:
	# A known week, so WELCOME and NIGHT_START carry the same seed to the guest.
	main.run = RunState.begin(int(options.seed), false)
	Store.save_run(main.run)
	main._on_coop()
	main._coop_panel.host_button.pressed.emit()
	_log("hosting on port %s" % options.port)
	if not await _wait_for(func() -> bool:
			return main.session != null and main.session.state == NetSession.State.CONNECTED \
					and main.title != null and main.title.is_in_coop(), 60.0):
		_fail("the guest never joined")
		return
	_log("the guest joined")
	# C5': the co-op room - the host waits for the guest's Ready.
	main.title.toggle_ready()
	if not await _wait_for(func() -> bool: return main.title == null or main.title.friend_ready, 20.0):
		_fail("the guest never pressed Ready")
		return
	_log("both players are ready")
	# C6': both ready; the host's countdown asks for the night.
	if not await _wait_for(func() -> bool: return main.night != null, 30.0):
		_fail("the night never started (is the guest ready?)")
		return
	night = main.night
	if night.mode != Night.Mode.HOST:
		_fail("the host is not in HOST mode")
		return
	_log("the night started as HOST from seed %d" % night.run.seed_value)
	# S46/S3: the partner body in the night, a beat behind the guest's state.
	# This runs well before the guest teleports to a key, so `_guest_pos` is
	# still the guest's spawn and the partner has converged onto it.
	if not await _wait_for(func() -> bool:
			return night.partner != null and night.partner.interp.has_states(), 10.0):
		_fail("the night partner has no states")
		return
	_log("the night partner has states")
	await _wait(1.0)  # let the partner converge onto the guest's spawn
	_log("partner body %s vs guest %s" % [night.partner.body.position, night._guest_pos])
	if night.partner.body.position.distance_to(night._guest_pos) > 1.0:
		_fail("the partner body is not where the guest stands (body %s vs guest %s)" % [
				night.partner.body.position, night._guest_pos])
		return
	_log("the partner body tracks the guest")
	# A4: the guest digs the first key; its ACTION lands here. Then the host digs the rest.
	if not await _wait_for(func() -> bool: return night.keys[0].found, 20.0):
		_fail("the guest never dug the first key")
		return
	_log("the guest's key is shared")
	for i in range(1, night.keys.size()):
		if not await _dig_key(night, i):
			_fail("could not dig key %d" % i)
			return
	if not await _wait_for(func() -> bool: return night.door.open, 10.0):
		_fail("the door never opened")
		return
	_log("all keys are shared; the Waking Door is open on both sides")
	# R1: the Tall One catches the guest; the guest wakes where it was (CR9). The
	# monster does not arrive until 20 s (TallOne.ARRIVE), so nothing catches the
	# guest by accident before this scripted catch lands.
	night.tall.caught_player.emit(WorldSync.PLAYER_GUEST)
	_log("caught the guest")
	if not await _wait_for(func() -> bool: return night.world.is_alive(WorldSync.PLAYER_GUEST), 20.0):
		_fail("the guest never woke after the catch")
		return
	_log("the guest woke after the catch")
	# D1: the guest leaves; the night goes on solo.
	if not await _wait_for(func() -> bool: return main.session == null, 15.0):
		_fail("the guest's departure never landed")
		return
	await _wait(0.5)
	if night == null or night.mode != Night.Mode.SOLO or night.partner != null:
		_fail("the night did not go on solo after the guest left")
		return
	_log("the night goes on solo")
	_pass()


# --- Guest --------------------------------------------------------------------

func _run_guest() -> void:
	main._on_coop()
	var panel: CoopPanel = main._coop_panel
	if options.address == "auto":
		# L3: wait for the host's announcement with our port, then press it (L6).
		var wanted := ":%s" % options.port
		if not await _wait_for(func() -> bool:
				for child in panel.found_list.get_children():
					if child is Button and (child as Button).text.contains(wanted + ")") and not (child as Button).disabled:
						return true
				return false, 15.0):
			_fail("never found the host on the network")
			return
		for child in panel.found_list.get_children():
			if (child as Button).text.contains(wanted + ")"):
				_log("found: %s" % (child as Button).text)
				(child as Button).pressed.emit()
				break
		_log("joining %s" % panel.address_field.text)
	else:
		panel.address_field.text = "%s:%s" % [options.address, options.port]
		panel.join_button.pressed.emit()
		_log("joining %s:%s" % [options.address, options.port])
	if not await _wait_for(func() -> bool:
			return main.session != null and main.session.state == NetSession.State.CONNECTED \
					and main.title != null and main.title.is_in_coop(), 30.0):
		_fail("never joined the host")
		return
	_log("joined")
	main.session.message.connect(func(kind: int, fields: Array) -> void:
		if kind == Protocol.Kind.EVENT and int(fields[0]) == WorldSync.Event.SNAP_BACK:
			_snap_backs += 1)
	# W1: the guest's ephemeral week comes from the host's WELCOME.
	if main.run == null or main.run.seed_value != int(options.seed):
		_fail("the guest's week did not come from WELCOME")
		return
	# C5'/C7': the guest presses Ready; the host's LOBBY_STATE says it is ready too.
	main.title.toggle_ready()
	if not await _wait_for(func() -> bool: return main.title == null or main.title.friend_ready, 20.0):
		_fail("the host never showed Ready")
		return
	_log("both players are ready")
	# C6': the host's countdown starts the night.
	if not await _wait_for(func() -> bool: return main.night != null, 30.0):
		_fail("the night never started")
		return
	night = main.night
	if night.mode != Night.Mode.GUEST:
		_fail("the guest is not in GUEST mode")
		return
	if night.run.seed_value != int(options.seed) or night.coop_spawn == Vector3.INF:
		_fail("the guest's night did not come from NIGHT_START")
		return
	_log("the night started as GUEST from seed %d" % night.run.seed_value)
	# S46/S3: the partner body in the night - the host, in the same start room.
	if not await _wait_for(func() -> bool:
			return night.partner != null and night.partner.interp.has_states(), 10.0):
		_fail("the night partner has no states")
		return
	await _wait(1.5)
	if night.partner.body.position.distance_to(night.player.position) > 6.0:
		_fail("the partner body is not near the guest")
		return
	_log("the partner body tracks the host")
	# A4: the guest digs the first key; the host marks it and tells everyone. The
	# teleport to the key would read as an impossible move to the host's MoveCheck
	# (N5) and snap the guest back, so the guest's night clock jumps once first -
	# the teleport then reads as a legal slow move. N5's logic itself is covered
	# by the pure unit tests (tests/net/test_move_check.gd).
	night.time += 60.0
	if not await _dig_key(night, 0):
		_fail("the guest never dug the first key")
		return
	_log("the guest dug the first key")
	# The host digs the rest; the guest waits for the KEY_FOUND and DOOR_OPEN EVENTs.
	if not await _wait_for(func() -> bool:
			for i in range(night.keys.size()):
				if not night.keys[i].found:
					return false
			return true, 40.0):
		_fail("not all keys came shared to the guest")
		return
	if not await _wait_for(func() -> bool: return night.door.open, 10.0):
		_fail("the door never opened on the guest")
		return
	_log("all keys are shared; the Waking Door is open")
	# R1 (CR9, I6): caught - the jumpscare, then the guest wakes where it was.
	if not await _wait_for(func() -> bool: return not night.world.is_alive(WorldSync.PLAYER_GUEST), 15.0):
		_fail("the guest was never caught")
		return
	var caught_at := night.player.position
	_log("caught by the Tall One")
	if not await _wait_for(func() -> bool: return night.world.is_alive(WorldSync.PLAYER_GUEST), 20.0):
		_fail("the guest never woke")
		return
	await _wait(0.5)
	var expected := night._wake_point(caught_at)
	if night.player.position.distance_to(expected) > 1.5:
		_fail("the guest did not wake where it was caught (I6): %s, expected %s" % [night.player.position, expected])
		return
	_log("the guest woke where it was caught, %.1f m from the host" % night.player.position.distance_to(night.partner.body.position))
	# CR9 (I1-I3): ordinary play never pulled the guest back.
	if _snap_backs > 0:
		_fail("the host corrected the guest %d time(s) during ordinary play" % _snap_backs)
		return
	_log("no corrections during the night")
	# D4: the guest leaves; the host's night goes on.
	main.session.close()
	_log("left the co-op")
	await _wait(1.0)
	_pass()