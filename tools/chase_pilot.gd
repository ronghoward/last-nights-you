extends Node
## Runs the Screamer's chase (CR17) on its own. Not exported.
## godot --headless --path . res://tools/chase_pilot.tscn            a pilot sprints it, dodging crates, jumping barriers
## godot --headless --path . res://tools/chase_pilot.tscn -- lazy=1  the pilot walks: it should be caught, then sprint
## godot --path . res://tools/chase_pilot.tscn -- play=1             you play it
## stand=1: the pilot stands still (it will be caught), for a look at your own hands
## Stills (with a window): -- out=/dir shots=4,20,52 saves out/chase-<seconds>.jpg (back=1 looks behind for 8 s)

var options := {"lazy": "0", "play": "0", "out": "", "shots": "", "back": "0", "stand": "0"}
var chase: Chase
var _time := 0.0
var _shots: Array[float] = []
var _was := &""
var _lazy := false


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		var parts := argument.split("=")
		options[parts[0]] = parts[1]
	_lazy = options.lazy == "1"
	for shot in String(options.shots).split(",", false):
		_shots.append(float(shot))
	chase = Chase.new()
	if options.play != "1":
		chase.driver = _pilot
	chase.finished.connect(func() -> void:
		print("chase_pilot: finished at %.1f s after %d catches" % [_time, chase.tries])
		get_tree().quit(0))
	add_child(chase)
	if options.play == "1":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	_time += delta
	if chase.state != _was:
		print("chase_pilot: %.1f s %s (you at %.1f m, it %.1f m behind)" % [_time, chase.state, -chase.player.position.z, chase._monster.z - chase.player.position.z])
		_was = chase.state
	if not _shots.is_empty() and _time >= _shots[0] and options.out != "":
		get_viewport().get_texture().get_image().save_jpg("%s/chase-%d.jpg" % [options.out, int(_shots[0])], 0.9)
		_shots.remove_at(0)
	if _time > 240.0:
		print("chase_pilot: TIMEOUT in state %s" % chase.state)
		get_tree().quit(1)


## The chase's own bot; lazy=1 walks the first try (and is caught), then sprints.
## back=1 looks over its shoulder for the first 8 seconds.
func _pilot(p: Player, delta: float) -> Dictionary:
	var order := chase.bot(p, delta)
	if options.stand == "1":
		# stand=1: stand still in the hall (to look at your own hands).
		return {"dir": Vector3.ZERO, "run": false, "crouch": false}
	if options.back == "1" and _time < 8.0:
		p.yaw = PI
	if _lazy and chase.tries == 0:
		order.run = false
	return order
