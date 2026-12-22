extends Node
## Jumps straight to one night, to test a map without playing the whole week.
## Not exported.
## godot --path . res://tools/night_jump.tscn -- night=2 seed=3
## The night starts with a real player at the keyboard; nothing drives it.
## Odd nights are the ball pit, even nights the waterpark (CR12).
## -- chase=1 starts with the Screamer's chase instead, then the week goes on from night 4.

var options := {"night": "2", "seed": "3"}
var main: Main


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for argument in OS.get_cmdline_user_args():
		var parts := argument.split("=")
		options[parts[0]] = parts[1]
	# Never touch the real player's saves.
	Store.folder = "user://night_jump/%s/" % options.seed
	DirAccess.make_dir_recursive_absolute(Store.folder)
	Store.clear_run()
	Store.settings = Store.DEFAULTS.duplicate()
	main = preload("res://src/shell/main.tscn").instantiate()
	add_child(main)
	await get_tree().create_timer(1.5).timeout
	main.new_week(int(options.seed))
	await get_tree().create_timer(0.5).timeout
	main.run.night = int(options.night)
	if options.get("chase", "0") == "1":
		# chase=1: straight into the Screamer's chase (CR17), as after night 3;
		# its morning leads on to night 4 and the rest of the week.
		main.run.night = Chase.AFTER_NIGHT + 1
		main.start_chase()
		print("night_jump: the Screamer's chase (seed %s), then night %d. Play it." % [options.seed, main.run.night])
		return
	main.start_night()
	await get_tree().create_timer(0.5).timeout
	if main.night == null:
		print("night_jump: night %d did not start" % int(options.night))
		get_tree().quit(1)
		return
	var kind := "the waterpark" if main.night.layout.kind == HouseLayout.WATERPARK else "the ball pit"
	print("night_jump: night %d is %s (seed %s). Play it." % [int(options.night), kind, options.seed])